"""CUDA experiment G2: gradient variance against noise, under three noise-budget protocols.

The claim under test is that the gradient variance of the readout is governed by the algebra
accessible inside its depth-``L`` causal cone, not by the gate count and not by the global
dynamical Lie algebra.  Two controls are needed before any variance ratio means that, because a
sparser circuit also carries *fewer noise channels*, and fewer channels alone raise the variance:

``unmatched``
    every topology carries its own ``L(2|E| + n)`` depolarising channels.  This is what the
    original notebooks measured; the ratio it produces mixes the algebraic effect with a pure
    gate-count effect and it is reported here only for comparability.
``matched``
    the sparse circuits are padded with idle depolarising channels until every topology has the
    *same* total channel count as the dense one
    (``pennylane_cmt.ansatz.matched_noise_plan``; Lean ``CMT.NoiseBudget.padded_channels_eq``).
``cone_matched``
    the padding is placed on the qubits of the readout's own cone, so the local decoherence is
    equalised exactly where the gradient can see it
    (``pennylane_cmt.ansatz.cone_matched_padding``).  This is the conservative protocol and the
    one a referee will ask for.

All topologies are evaluated at the *same* parameter draws, so the variance ratios are paired and
the bootstrap interval accounts for the correlation.  Exact density-matrix simulation is used when
the width allows it (memory 16 * 4^n bytes), otherwise the trajectory unravelling.
"""

from __future__ import annotations

import argparse
from typing import Any, Dict, List, Optional, Sequence

import numpy as np

from cmt_exp.common.designs import ensure_design_set
from cmt_exp.common.io import write_result
from cmt_exp.common.statistics import bootstrap_variance_ratio
from pennylane_cmt.ansatz import channels_per_layer, cone_matched_padding
from pennylane_cmt.cone import ball
from .backends import resolve_backend
from .circuits import encode_input, make_node, make_params, observable_support
from .gradients import component_mask, exact_gradient_variance, gradient, trajectory_gradient_variance

__all__ = ["run_variance", "main"]

PROTOCOLS = ("unmatched", "matched", "cone_matched")


def padding_for(protocol: str, n: int, edges, cone, dense_edges: int) -> int:
    """Extra depolarising channels per layer for this topology under ``protocol``."""
    if protocol == "unmatched":
        return 0
    if protocol == "matched":
        return max(0, channels_per_layer(n, dense_edges) - channels_per_layer(n, len(edges)))
    if protocol == "cone_matched":
        return cone_matched_padding(n, edges, cone)
    raise ValueError(f"unknown protocol {protocol!r}")


def run_variance(
    design_path: Optional[str] = None,
    *,
    n: int = 8,
    n_layers: int = 4,
    readout: Sequence[int] = (0,),
    families: Sequence[str] = ("cone_sparse", "cone_expressive", "chain", "star", "dense"),
    baseline: str = "dense",
    noise_levels: Sequence[float] = (0.0, 0.01, 0.05, 0.10),
    protocols: Sequence[str] = PROTOCOLS,
    samples: int = 200,
    trajectories: int = 16,
    seed: int = 0,
    require_gpu: bool = False,
    prefer_device: Optional[str] = None,
    density_max_qubits: int = 13,
    obs: str = "z0",
    force_trajectory: bool = False,
) -> Dict[str, Any]:
    design_set, design_file = ensure_design_set(design_path, n=n, n_layers=n_layers,
                                                readout=tuple(readout))
    n = design_set["n_qubits"]
    n_layers = design_set["n_layers"]
    depth = design_set["cone_depth"]
    support = observable_support(obs, n)
    dense_edges = n * (n - 1) // 2

    use_density = (not force_trajectory) and n <= density_max_qubits
    mode = "density" if use_density else "trajectory"
    backend = resolve_backend(mode, prefer=prefer_device if mode != "density" else None,
                              require_gpu=require_gpu)
    print(f"[variance] {mode} mode on {backend}")

    fams = [f for f in families if f in design_set["designs"]]
    records: Dict[str, Any] = {}

    for p in noise_levels:
        for protocol in protocols:
            if p == 0.0 and protocol != "unmatched":
                continue  # padding is a no-op without noise
            key = f"p{p:g}/{protocol}"
            rng = np.random.default_rng(seed)  # same parameter draws for every topology
            thetas = [make_params(backend, n, n_layers, rng) for _ in range(samples)]
            x = encode_input(backend, np.random.default_rng(seed + 1).uniform(0, np.pi, size=n))
            per_family: Dict[str, Any] = {}
            raw_grads: Dict[str, np.ndarray] = {}

            for fam in fams:
                rec = design_set["designs"][fam]
                edges = [tuple(e) for e in rec["edges"]]
                cone = sorted(ball(n, edges, support, depth))
                pad = padding_for(protocol, n, edges, cone, dense_edges)
                pad_wires = cone if protocol == "cone_matched" else ()
                mask = component_mask(n, n_layers, cone)

                if use_density:
                    node = make_node(backend, n, edges, n_layers, obs=obs, noise=p,
                                     pad_channels=pad, pad_wires=pad_wires)
                    g = np.array([gradient(backend, node, th, x).reshape(-1) for th in thetas])
                    stats = exact_gradient_variance(g, mask)
                    raw_grads[fam] = g[:, mask]
                    noise_floor = 0.0
                else:
                    from .circuits import noise_sites, sample_errors

                    node = make_node(backend, n, edges, n_layers, obs=obs,
                                     pad_channels=pad, pad_wires=pad_wires)
                    n_sites = noise_sites(n, edges, n_layers, pad)
                    K = 1 if p == 0.0 else trajectories
                    g3 = np.empty((samples, K, int(mask.size)))
                    for s, th in enumerate(thetas):
                        for k in range(K):
                            errs = sample_errors(rng, n_sites, p)
                            g3[s, k] = gradient(backend, node, th, x, errs).reshape(-1)
                    stats = trajectory_gradient_variance(g3, mask)
                    raw_grads[fam] = g3[:, :, mask].mean(axis=1)
                    noise_floor = stats["sampling_variance_of_estimator"]

                per_family[fam] = {
                    "n_edges": len(edges),
                    "cone_size": len(cone),
                    "cone_dla_dimension": rec["cone_dla_dimension"],
                    "global_dla_dimension": rec["global_dla_dimension"],
                    "proved_cone_bound": rec["proved_cone_bound"],
                    "padding_channels_per_layer": pad,
                    "channels_per_layer": channels_per_layer(n, len(edges)) + pad,
                    "statistics": stats,
                    "noise_floor": noise_floor,
                }

            if baseline in raw_grads:
                for fam in fams:
                    if fam == baseline:
                        continue
                    per_family[fam]["ratio_to_baseline"] = bootstrap_variance_ratio(
                        raw_grads[fam], raw_grads[baseline], seed=seed,
                        noise_a=per_family[fam]["noise_floor"],
                        noise_b=per_family[baseline]["noise_floor"],
                    )

            # does the cone predict the ordering of the measured variances?
            order_measured = sorted(fams, key=lambda f: -per_family[f]["statistics"]["variance"])
            order_cone = sorted(fams, key=lambda f: (per_family[f]["cone_size"],
                                                     per_family[f]["cone_dla_dimension"]))
            order_global = sorted(fams, key=lambda f: per_family[f]["global_dla_dimension"])
            records[key] = {
                "noise": p,
                "protocol": protocol,
                "families": per_family,
                "ordering": {
                    "measured_descending_variance": order_measured,
                    "predicted_by_cone": order_cone,
                    "predicted_by_global_dla": order_global,
                    "cone_pairs_correct": _pairs_correct(per_family, fams, "cone_size"),
                    "global_pairs_correct": _pairs_correct(per_family, fams,
                                                           "global_dla_dimension"),
                },
            }

    return {
        "experiment": "cuda/G2-gradient-variance",
        "claim": "the gradient variance of the readout tracks the algebra inside its causal cone, "
                 "under matched noise budgets",
        "design_file": design_file,
        "mode": mode,
        "backend": backend.to_dict(),
        "n_qubits": n,
        "n_layers": n_layers,
        "cone_depth": depth,
        "observable": obs,
        "samples": samples,
        "trajectories": trajectories if not use_density else None,
        "baseline": baseline,
        "seed": seed,
        "records": records,
    }


def _pairs_correct(per_family: Dict[str, Any], fams: Sequence[str], key: str) -> Dict[str, Any]:
    """Fraction of ordered pairs whose measured variance ordering matches the predictor.

    A predictor that is *smaller is better* (small cone, small algebra -> larger variance) gets
    a pair right when the topology with the smaller value has the larger measured variance.
    Pairs where the predictor is tied are counted separately: a tie is not a prediction.
    """
    correct = total = ties = 0
    for i, a in enumerate(fams):
        for b in fams[i + 1:]:
            pa, pb = per_family[a][key], per_family[b][key]
            va = per_family[a]["statistics"]["variance"]
            vb = per_family[b]["statistics"]["variance"]
            if pa == pb:
                ties += 1
                continue
            total += 1
            if (pa < pb) == (va > vb):
                correct += 1
    return {"correct": correct, "comparable_pairs": total, "ties": ties,
            "fraction": (correct / total) if total else None}


def main(argv: Optional[Sequence[str]] = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--design", default=None)
    ap.add_argument("--n", type=int, default=8)
    ap.add_argument("--layers", type=int, default=4)
    ap.add_argument("--readout", type=int, nargs="+", default=[0])
    ap.add_argument("--families", nargs="+",
                    default=["cone_sparse", "cone_expressive", "chain", "star", "dense"])
    ap.add_argument("--baseline", default="dense")
    ap.add_argument("--noise", type=float, nargs="+", default=[0.0, 0.01, 0.05, 0.10])
    ap.add_argument("--protocols", nargs="+", default=list(PROTOCOLS), choices=list(PROTOCOLS))
    ap.add_argument("--samples", type=int, default=200)
    ap.add_argument("--trajectories", type=int, default=16)
    ap.add_argument("--seed", type=int, default=0)
    ap.add_argument("--require-gpu", action="store_true")
    ap.add_argument("--device", default=None)
    ap.add_argument("--force-trajectory", action="store_true",
                    help="use the trajectory unravelling even when the density matrix would fit")
    ap.add_argument("--observable", default="z0", choices=["z0", "zlast", "z0z1"])
    ap.add_argument("--out", default="results/cuda/g2_variance.json")
    args = ap.parse_args(argv)

    payload = run_variance(
        args.design,
        n=args.n,
        n_layers=args.layers,
        readout=tuple(args.readout),
        families=args.families,
        baseline=args.baseline,
        noise_levels=args.noise,
        protocols=args.protocols,
        samples=args.samples,
        trajectories=args.trajectories,
        seed=args.seed,
        require_gpu=args.require_gpu,
        prefer_device=args.device,
        obs=args.observable,
        force_trajectory=args.force_trajectory,
    )
    write_result(args.out, payload)
    for key, rec in payload["records"].items():
        print(f"\n[{key}]")
        print(f"  {'family':<18}{'|E|':>5}{'cone':>6}{'Var':>13}  {'ratio vs ' + payload['baseline']:>26}")
        for fam, entry in rec["families"].items():
            ratio = entry.get("ratio_to_baseline")
            shown = (f"{ratio['ratio']:.3g} [{ratio['ci_low']:.3g}, {ratio['ci_high']:.3g}]"
                     if ratio else "-")
            print(f"  {fam:<18}{entry['n_edges']:>5}{entry['cone_size']:>6}"
                  f"{entry['statistics']['variance']:>13.4e}  {shown:>26}")
        print(f"  cone predicts ordering: {rec['ordering']['cone_pairs_correct']}")
        print(f"  global DLA predicts   : {rec['ordering']['global_pairs_correct']}")
    return 0


if __name__ == "__main__":  # pragma: no cover
    raise SystemExit(main())

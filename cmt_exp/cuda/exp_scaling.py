"""CUDA experiment G3: how the gradient variance scales with the number of qubits.

This is the experiment the GPU is actually needed for.  A barren-plateau claim is a statement
about the ``n``-dependence of ``Var_theta[d<Z_0>/d theta]``, and at the eight qubits a laptop can
afford, an exponential and a constant are not distinguishable.  On a statevector GPU the same
sweep runs to twenty-odd qubits, where they are.

For each width the same three regimes are compared:

* the cone-constrained design, whose readout cone is held at a fixed size independent of ``n``;
* a connected baseline (chain / ring), whose cone grows with the depth but not with ``n``;
* the dense circuit, whose cone is everything.

A geometric fit ``Var(n) = A * b^n`` is reported per family with its ``R^2``: ``b`` near 1 is a
variance that does not decay, ``b`` near 1/2 or below is a plateau.  The fit is reported with the
raw points beside it, since three or four widths cannot settle an asymptotic claim on their own —
what they can do is show the two families separating, and by how much.

Noiseless runs use the adjoint gradient on the statevector device; noisy runs use the Pauli
trajectory unravelling, which keeps the memory at one statevector per trajectory.
"""

from __future__ import annotations

import argparse
import math
from typing import Any, Dict, List, Optional, Sequence

import numpy as np

from cmt_exp.common.designs import build_design_set
from cmt_exp.common.io import write_result
from pennylane_cmt.cone import ball
from .backends import resolve_backend
from .circuits import (
    encode_input,
    make_node,
    make_params,
    noise_sites,
    observable_support,
    sample_errors,
)
from .gradients import component_mask, exact_gradient_variance, gradient, trajectory_gradient_variance

__all__ = ["run_scaling", "geometric_fit", "main"]


def geometric_fit(ns: Sequence[int], variances: Sequence[float]) -> Dict[str, Any]:
    """Least-squares fit of ``log Var = log A + n log b``, with ``R^2``."""
    xs = np.asarray(ns, dtype=float)
    vs = np.asarray(variances, dtype=float)
    ok = vs > 0
    if ok.sum() < 2:
        return {"base": None, "prefactor": None, "r_squared": None, "n_points": int(ok.sum())}
    x, y = xs[ok], np.log(vs[ok])
    slope, intercept = np.polyfit(x, y, 1)
    pred = slope * x + intercept
    ss_res = float(np.sum((y - pred) ** 2))
    ss_tot = float(np.sum((y - y.mean()) ** 2))
    return {
        "base": float(math.exp(slope)),
        "prefactor": float(math.exp(intercept)),
        "r_squared": (1.0 - ss_res / ss_tot) if ss_tot > 0 else None,
        "n_points": int(ok.sum()),
        "log_slope": float(slope),
    }


def run_scaling(
    *,
    widths: Sequence[int] = (6, 8, 10, 12, 14),
    n_layers: int = 4,
    families: Sequence[str] = ("cone_sparse", "chain", "dense"),
    readout: Sequence[int] = (0,),
    cone_budget: int = 2,
    samples: int = 100,
    noise: float = 0.0,
    trajectories: int = 8,
    seed: int = 0,
    require_gpu: bool = False,
    prefer_device: Optional[str] = None,
    dataset: str = "breastmnist",
    obs: str = "z0",
) -> Dict[str, Any]:
    mode = "statevector" if noise == 0.0 else "trajectory"
    backend = resolve_backend(mode, prefer=prefer_device, require_gpu=require_gpu)
    print(f"[scaling] {mode} mode on {backend}")

    per_family: Dict[str, Dict[str, Any]] = {f: {"points": []} for f in families}
    for n in widths:
        design_set = build_design_set(
            n=n, n_layers=n_layers, readout=tuple(readout), cone_budget=cone_budget,
            dataset=dataset, families=tuple(families), seed=seed,
        )
        support = observable_support(obs, n)
        rng = np.random.default_rng(seed)
        thetas = [make_params(backend, n, n_layers, rng) for _ in range(samples)]
        x = encode_input(backend, np.random.default_rng(seed + 1).uniform(0, np.pi, size=n))

        for fam in families:
            rec = design_set["designs"][fam]
            edges = [tuple(e) for e in rec["edges"]]
            cone = sorted(ball(n, edges, support, n_layers))
            mask = component_mask(n, n_layers, cone)
            node = make_node(backend, n, edges, n_layers, obs=obs)

            if mode == "statevector":
                g = np.array([gradient(backend, node, th, x).reshape(-1) for th in thetas])
                stats = exact_gradient_variance(g, mask)
            else:
                n_sites = noise_sites(n, edges, n_layers)
                g3 = np.empty((samples, trajectories, int(mask.size)))
                for s, th in enumerate(thetas):
                    for k in range(trajectories):
                        errs = sample_errors(rng, n_sites, noise)
                        g3[s, k] = gradient(backend, node, th, x, errs).reshape(-1)
                stats = trajectory_gradient_variance(g3, mask)

            per_family[fam]["points"].append({
                "n_qubits": n,
                "n_edges": len(edges),
                "cone_size": len(cone),
                "cone_dla_dimension": rec["cone_dla_dimension"],
                "global_dla_dimension": rec["global_dla_dimension"],
                "proved_cone_bound": rec["proved_cone_bound"],
                "variance": stats["variance"],
                "variance_clipped": stats["variance_clipped"],
                "sampling_variance_of_estimator": stats["sampling_variance_of_estimator"],
            })
            print(f"[scaling] n={n:>3} {fam:<16} cone={len(cone):>3} "
                  f"Var={stats['variance']:.4e}")

    for fam, entry in per_family.items():
        ns = [pt["n_qubits"] for pt in entry["points"]]
        vs = [pt["variance_clipped"] for pt in entry["points"]]
        entry["fit"] = geometric_fit(ns, vs)
        entry["cone_constant_in_n"] = len(set(pt["cone_size"] for pt in entry["points"])) == 1

    return {
        "experiment": "cuda/G3-scaling",
        "claim": "the readout gradient variance decays with n only as fast as the readout's cone "
                 "grows; a cone held at fixed size gives a variance that does not decay",
        "widths": list(widths),
        "n_layers": n_layers,
        "observable": obs,
        "mode": mode,
        "backend": backend.to_dict(),
        "samples": samples,
        "noise": noise,
        "trajectories": trajectories if mode == "trajectory" else None,
        "seed": seed,
        "families": per_family,
    }


def main(argv: Optional[Sequence[str]] = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--widths", type=int, nargs="+", default=[6, 8, 10, 12, 14])
    ap.add_argument("--layers", type=int, default=4)
    ap.add_argument("--families", nargs="+", default=["cone_sparse", "chain", "dense"])
    ap.add_argument("--readout", type=int, nargs="+", default=[0])
    ap.add_argument("--cone-budget", type=int, default=2)
    ap.add_argument("--samples", type=int, default=100)
    ap.add_argument("--noise", type=float, default=0.0)
    ap.add_argument("--trajectories", type=int, default=8)
    ap.add_argument("--seed", type=int, default=0)
    ap.add_argument("--require-gpu", action="store_true")
    ap.add_argument("--device", default=None)
    ap.add_argument("--dataset", default="breastmnist")
    ap.add_argument("--observable", default="z0", choices=["z0", "zlast", "z0z1"])
    ap.add_argument("--out", default="results/cuda/g3_scaling.json")
    args = ap.parse_args(argv)

    payload = run_scaling(
        widths=args.widths,
        n_layers=args.layers,
        families=args.families,
        readout=tuple(args.readout),
        cone_budget=args.cone_budget,
        samples=args.samples,
        noise=args.noise,
        trajectories=args.trajectories,
        seed=args.seed,
        require_gpu=args.require_gpu,
        prefer_device=args.device,
        dataset=args.dataset,
        obs=args.observable,
    )
    write_result(args.out, payload)
    print(f"\n{'family':<18}{'fit base b':>12}{'R^2':>8}   Var(n)")
    for fam, entry in payload["families"].items():
        fit = entry["fit"]
        pts = " ".join(f"{pt['n_qubits']}:{pt['variance_clipped']:.2e}" for pt in entry["points"])
        base = "n/a" if fit["base"] is None else f"{fit['base']:.4f}"
        r2 = "n/a" if fit["r_squared"] is None else f"{fit['r_squared']:.3f}"
        print(f"{fam:<18}{base:>12}{r2:>8}   {pts}")
    return 0


if __name__ == "__main__":  # pragma: no cover
    raise SystemExit(main())

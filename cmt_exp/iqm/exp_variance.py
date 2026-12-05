"""IQM experiment H2: gradient variance on hardware, cone against everything else.

The quantity is ``Var_theta[ d<Z_readout>/d theta_p ]`` at uniformly random parameters, measured on
the device, for topologies that differ in the size of the readout's causal cone but are otherwise
run identically: same chip, same physical qubits, same layout, same readout, same shots, same
parameter draws, same compiled gate sequence apart from the CZs the design asks for.

Three things make the number defensible.

* **The shot floor is subtracted.**  Each measured gradient is a parameter-shift difference of two
  shot estimates, so the sample variance over draws contains ``E[sigma_shot^2]`` on top of the
  gradient variance.  ``sigma_shot^2`` is known exactly from the measured expectation values —
  ``(1 - <Z>^2)/N`` per term — so it is subtracted rather than assumed negligible
  (:func:`cmt_exp.common.statistics.variance_of_means`).  Without this the comparison is biased in
  favour of whichever circuit is flatter, which is precisely the effect under test.
* **The parameters compared are the same ones.**  Only parameters acting on the readout qubit
  itself are used; they lie in every topology's cone, so no topology is being judged on a
  different set of derivatives.
* **The draws are paired.**  Every topology sees the same random parameter vectors, and the
  variance ratio carries a paired bootstrap interval.

Reported per family: the corrected variance with its shot floor, the ratio to the chosen baseline
with a 95 % interval, and whether the ordering of the measured variances matches the ordering
predicted by the cone and by the global dynamical Lie algebra.
"""

from __future__ import annotations

import argparse
from typing import Any, Dict, List, Optional, Sequence

import numpy as np

from cmt_exp.common.io import write_result
from cmt_exp.common.statistics import bootstrap_variance_ratio, variance_of_means
from .circuits import bind, parameter_wire, shifted
from .estimators import parameter_shift_gradient
from .session import open_session

__all__ = ["run_variance", "main"]


def _readout_parameters(session, family: str, max_params: int) -> List[int]:
    """Parameters acting on the readout qubit itself — in the cone of every topology."""
    compiled = session.compiled[family]
    readout_logical = set(int(r) for r in session.design_set["readout"])
    idx = [i for i in range(compiled.n_parameters)
           if parameter_wire(i, session.n_qubits) in readout_logical]
    return idx[:max_params]


def run_variance(
    backend_spec: str = "fake:apollo",
    *,
    families: Sequence[str] = ("cone_sparse", "device_all", "chain"),
    baseline: str = "device_all",
    draws: int = 24,
    max_params: int = 2,
    shots: int = 4096,
    seed: int = 0,
    **session_kwargs,
) -> Dict[str, Any]:
    session = open_session(backend_spec, families=tuple(families), shots=shots, seed=seed,
                           **session_kwargs)
    rng = np.random.default_rng(seed + 11)
    any_family = next(iter(session.compiled))
    n_params = session.compiled[any_family].n_parameters
    thetas = [rng.uniform(0.0, 2 * np.pi, size=n_params) for _ in range(draws)]

    per_family: Dict[str, Any] = {}
    grads: Dict[str, np.ndarray] = {}
    floors: Dict[str, float] = {}

    for family in families:
        if family not in session.compiled:
            continue
        compiled = session.compiled[family]
        indices = _readout_parameters(session, family, max_params)
        circuits = []
        for theta in thetas:
            for idx in indices:
                plus, minus = shifted(theta, idx)
                circuits.append(bind(compiled, plus))
                circuits.append(bind(compiled, minus))
        estimates = session.runner.expvals(
            circuits,
            n_measured=len(compiled.measured_physical),
            positions=tuple(range(len(compiled.measured_physical))),
            measured_physical=compiled.measured_physical,
        )

        g = np.empty((draws, len(indices)))
        shot_var = np.empty((draws, len(indices)))
        pos = 0
        records: List[Dict[str, float]] = []
        for s in range(draws):
            for j, idx in enumerate(indices):
                grad = parameter_shift_gradient(estimates[pos], estimates[pos + 1])
                g[s, j] = grad["gradient"]
                shot_var[s, j] = grad["stderr"] ** 2
                grad["parameter"] = int(idx)
                grad["draw"] = s
                records.append(grad)
                pos += 2

        per_component = [variance_of_means(g[:, j], shot_var[:, j]) for j in range(len(indices))]
        variance = float(np.mean([c["variance"] for c in per_component]))
        floor = float(np.mean([c["sampling_variance_of_estimator"] for c in per_component]))
        rec = session.design_set["designs"][family]
        per_family[family] = {
            "parameters": indices,
            "n_edges": rec["n_edges"],
            "cone_size": rec["cone_size"],
            "cone_dla_dimension": rec["cone_dla_dimension"],
            "global_dla_dimension": rec["global_dla_dimension"],
            "proved_cone_bound": rec["proved_cone_bound"],
            "cone_preserved_in_compiled_circuit": bool(compiled.cone["cone_preserved"]),
            "variance": variance,
            "variance_uncorrected": float(np.mean([c["variance_uncorrected"]
                                                   for c in per_component])),
            "shot_noise_floor": floor,
            "resolved_above_shot_floor": bool(variance > floor),
            "per_parameter": per_component,
            "gradients": records,
        }
        grads[family] = g
        floors[family] = floor

    if baseline in grads:
        for family in grads:
            if family == baseline:
                continue
            per_family[family]["ratio_to_baseline"] = bootstrap_variance_ratio(
                grads[family], grads[baseline], seed=seed,
                noise_a=floors[family], noise_b=floors[baseline],
            )

    fams = list(per_family)
    ordering = {
        "measured_descending_variance": sorted(fams, key=lambda f: -per_family[f]["variance"]),
        "predicted_by_cone": sorted(fams, key=lambda f: per_family[f]["cone_size"]),
        "predicted_by_global_dla": sorted(
            fams, key=lambda f: per_family[f]["global_dla_dimension"]),
        "cone_pairs_correct": _pairs(per_family, fams, "cone_size"),
        "global_pairs_correct": _pairs(per_family, fams, "global_dla_dimension"),
    }

    return {
        "experiment": "iqm/H2-gradient-variance",
        "claim": "measured gradient variance orders with the size of the readout's causal cone, "
                 "at matched shots and identical physical placement",
        **session.header(),
        "baseline": baseline,
        "draws": draws,
        "shots_per_circuit": shots,
        "seed": seed,
        "families": per_family,
        "ordering": ordering,
        "budget": session.runner.budget(),
    }


def _pairs(per_family: Dict[str, Any], fams: Sequence[str], key: str) -> Dict[str, Any]:
    correct = total = ties = 0
    for i, a in enumerate(fams):
        for b in fams[i + 1:]:
            pa, pb = per_family[a][key], per_family[b][key]
            va, vb = per_family[a]["variance"], per_family[b]["variance"]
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
    ap.add_argument("--backend", default="fake:apollo")
    ap.add_argument("--url", default=None)
    ap.add_argument("--token", default=None)
    ap.add_argument("--n", type=int, default=5)
    ap.add_argument("--layers", type=int, default=2)
    ap.add_argument("--families", nargs="+", default=["cone_sparse", "device_all", "chain"])
    ap.add_argument("--baseline", default="device_all")
    ap.add_argument("--cone-budget", type=int, default=2)
    ap.add_argument("--readout-physical", type=int, default=None)
    ap.add_argument("--design", default=None)
    ap.add_argument("--draws", type=int, default=24)
    ap.add_argument("--params", type=int, default=2, help="readout-qubit parameters per draw")
    ap.add_argument("--shots", type=int, default=4096)
    ap.add_argument("--max-batch", type=int, default=100)
    ap.add_argument("--no-mitigation", action="store_true")
    ap.add_argument("--twirl", action="store_true")
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--seed", type=int, default=0)
    ap.add_argument("--out", default="results/iqm/h2_variance.json")
    args = ap.parse_args(argv)

    payload = run_variance(
        args.backend,
        families=args.families,
        baseline=args.baseline,
        draws=args.draws,
        max_params=args.params,
        shots=args.shots,
        seed=args.seed,
        n=args.n,
        n_layers=args.layers,
        cone_budget=args.cone_budget,
        readout_physical=args.readout_physical,
        design_path=args.design,
        max_batch=args.max_batch,
        mitigate=not args.no_mitigation,
        twirl=args.twirl,
        dry_run=args.dry_run,
        url=args.url,
        token=args.token,
    )
    write_result(args.out, payload)
    print(f"\n{'family':<16}{'|E|':>5}{'cone':>6}{'Var':>12}{'shot floor':>13}"
          f"   ratio vs {payload['baseline']}")
    for fam, entry in payload["families"].items():
        ratio = entry.get("ratio_to_baseline")
        shown = (f"{ratio['ratio']:.3g} [{ratio['ci_low']:.3g}, {ratio['ci_high']:.3g}]"
                 if ratio else "-")
        print(f"{fam:<16}{entry['n_edges']:>5}{entry['cone_size']:>6}{entry['variance']:>12.4e}"
              f"{entry['shot_noise_floor']:>13.2e}   {shown}")
    print(f"cone predicts ordering : {payload['ordering']['cone_pairs_correct']}")
    print(f"global DLA predicts    : {payload['ordering']['global_pairs_correct']}")
    b = payload["budget"]
    print(f"budget: {b['circuits_submitted']} circuits, {b['shots_submitted']} shots")
    return 0


if __name__ == "__main__":  # pragma: no cover
    raise SystemExit(main())

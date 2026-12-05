"""IQM experiment H1: measuring the off-cone zeros on hardware.

The prediction is exact and parameter-free: if a rotation's generator acts on a qubit outside the
depth-``L`` causal cone of the readout, then ``d<Z_readout>/d theta = 0`` — not small, zero — and
this survives arbitrary noise acting off the cone (``CMT.Cone.suppIn_of_coneReach``,
``CMT.Channels.offcone_channel_preserves_gradients``).  On a device the measured value is not zero
but a shot-noise draw around it, so the test is whether each off-cone gradient is consistent with
zero at its own error bar while the on-cone gradients are resolved far from zero with the same
budget.  Both halves are needed: off-cone gradients that vanish because the whole circuit is dead
would prove nothing.

Design of the run:

* gradients by the parameter-shift rule, two circuits per parameter, which is exact for these
  generators — no finite differences, no simulator;
* several independent parameter draws, so the conclusion is not about one lucky point;
* readout-error mitigation and measurement twirling on by default here, because the quantity of
  interest is a small number and a ``P(1|0) != P(0|1)`` asymmetry biases it;
* every circuit in the sweep is a binding of the *same* compiled circuit, so the on-cone and
  off-cone parameters are measured on the same physical qubits with the same gate sequence.

Reported per family: the largest ``|gradient| / sigma`` over off-cone parameters (which is the
falsification statistic), the fraction of off-cone parameters consistent with zero at 3 sigma, the
mean on-cone ``|gradient| / sigma`` for contrast, and the shot budget spent.
"""

from __future__ import annotations

import argparse
import math
from typing import Any, Dict, List, Optional, Sequence

import numpy as np

from cmt_exp.common.io import write_result
from .circuits import bind, shifted
from .estimators import parameter_shift_gradient
from .session import open_session

__all__ = ["run_offcone", "main"]


def _measure_gradients(session, family: str, thetas: Sequence[np.ndarray],
                       indices: Sequence[int]) -> List[List[Dict[str, float]]]:
    """Parameter-shift gradients for every (draw, parameter) pair, in one batched submission."""
    compiled = session.compiled[family]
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
    out: List[List[Dict[str, float]]] = []
    pos = 0
    for _ in thetas:
        row = []
        for idx in indices:
            grad = parameter_shift_gradient(estimates[pos], estimates[pos + 1])
            grad["parameter"] = int(idx)
            row.append(grad)
            pos += 2
        out.append(row)
    return out


def run_offcone(
    backend_spec: str = "fake:apollo",
    *,
    families: Sequence[str] = ("cone_sparse", "pairs"),
    draws: int = 3,
    max_on_cone: int = 4,
    max_off_cone: int = 6,
    shots: int = 8192,
    seed: int = 0,
    sigma_threshold: float = 3.0,
    **session_kwargs,
) -> Dict[str, Any]:
    session = open_session(backend_spec, families=tuple(families), shots=shots,
                           seed=seed, **session_kwargs)
    rng = np.random.default_rng(seed + 7)
    results: Dict[str, Any] = {}

    for family in families:
        if family not in session.compiled:
            continue
        compiled = session.compiled[family]
        on = session.cone_parameters(family)
        off = session.off_cone_parameters(family)
        if not off:
            results[family] = {"skipped": "every parameter lies inside the cone"}
            continue
        on_sel = sorted(rng.choice(on, size=min(max_on_cone, len(on)), replace=False).tolist())
        off_sel = sorted(rng.choice(off, size=min(max_off_cone, len(off)), replace=False).tolist())
        thetas = [rng.uniform(0.0, 2 * np.pi, size=compiled.n_parameters) for _ in range(draws)]

        on_rows = _measure_gradients(session, family, thetas, on_sel)
        off_rows = _measure_gradients(session, family, thetas, off_sel)

        off_flat = [g for row in off_rows for g in row]
        on_flat = [g for row in on_rows for g in row]
        off_z = [abs(g["z_score"]) for g in off_flat]
        on_z = [abs(g["z_score"]) for g in on_flat]
        weights = np.array([1.0 / g["stderr"] ** 2 for g in off_flat])
        values = np.array([g["gradient"] for g in off_flat])
        pooled = float(np.sum(weights * values) / np.sum(weights))
        pooled_sigma = float(1.0 / math.sqrt(np.sum(weights)))

        results[family] = {
            "cone": session.design_set["designs"][family]["cone"],
            "cone_size": session.design_set["designs"][family]["cone_size"],
            "cone_preserved_in_compiled_circuit": bool(compiled.cone["cone_preserved"]),
            "on_cone_parameters": on_sel,
            "off_cone_parameters": off_sel,
            "draws": draws,
            "off_cone": {
                "gradients": off_flat,
                "max_abs_gradient": float(max(abs(g["gradient"]) for g in off_flat)),
                "max_abs_z": float(max(off_z)),
                "mean_abs_z": float(np.mean(off_z)),
                "fraction_consistent_with_zero": float(
                    np.mean([z <= sigma_threshold for z in off_z])),
                "pooled_estimate": pooled,
                "pooled_sigma": pooled_sigma,
                "pooled_z": pooled / pooled_sigma if pooled_sigma > 0 else None,
            },
            "on_cone": {
                "gradients": on_flat,
                "max_abs_gradient": float(max(abs(g["gradient"]) for g in on_flat)),
                "mean_abs_gradient": float(np.mean([abs(g["gradient"]) for g in on_flat])),
                "mean_abs_z": float(np.mean(on_z)),
                "fraction_resolved": float(np.mean([z > sigma_threshold for z in on_z])),
            },
            "verdict": {
                "off_cone_consistent_with_zero": bool(max(off_z) <= sigma_threshold),
                "on_cone_resolved": bool(np.mean(on_z) > sigma_threshold),
                "sigma_threshold": sigma_threshold,
            },
        }

    return {
        "experiment": "iqm/H1-off-cone-gradients",
        "claim": "on hardware, parameter-shift gradients of parameters outside the readout's "
                 "depth-L causal cone are consistent with zero at their shot-noise error bar, "
                 "while on-cone gradients are resolved with the same budget",
        **session.header(),
        "shots_per_circuit": shots,
        "seed": seed,
        "results": results,
        "budget": session.runner.budget(),
    }


def main(argv: Optional[Sequence[str]] = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--backend", default="fake:apollo")
    ap.add_argument("--url", default=None)
    ap.add_argument("--token", default=None)
    ap.add_argument("--n", type=int, default=5)
    ap.add_argument("--layers", type=int, default=2)
    ap.add_argument("--families", nargs="+", default=["cone_sparse", "pairs"])
    ap.add_argument("--cone-budget", type=int, default=2)
    ap.add_argument("--readout-physical", type=int, default=None)
    ap.add_argument("--design", default=None)
    ap.add_argument("--draws", type=int, default=3)
    ap.add_argument("--on-cone-params", type=int, default=4)
    ap.add_argument("--off-cone-params", type=int, default=6)
    ap.add_argument("--shots", type=int, default=8192)
    ap.add_argument("--max-batch", type=int, default=100)
    ap.add_argument("--no-mitigation", action="store_true")
    ap.add_argument("--no-twirl", action="store_true")
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--seed", type=int, default=0)
    ap.add_argument("--out", default="results/iqm/h1_offcone.json")
    args = ap.parse_args(argv)

    payload = run_offcone(
        args.backend,
        families=args.families,
        draws=args.draws,
        max_on_cone=args.on_cone_params,
        max_off_cone=args.off_cone_params,
        shots=args.shots,
        seed=args.seed,
        n=args.n,
        n_layers=args.layers,
        cone_budget=args.cone_budget,
        readout_physical=args.readout_physical,
        design_path=args.design,
        max_batch=args.max_batch,
        mitigate=not args.no_mitigation,
        twirl=not args.no_twirl,
        dry_run=args.dry_run,
        url=args.url,
        token=args.token,
    )
    write_result(args.out, payload)
    print(f"\n{'family':<16}{'cone':>6}{'max|g| off':>12}{'max z off':>11}"
          f"{'mean|g| on':>12}{'mean z on':>11}  verdict")
    for fam, entry in payload["results"].items():
        if "skipped" in entry:
            print(f"{fam:<16}  skipped: {entry['skipped']}")
            continue
        off, on = entry["off_cone"], entry["on_cone"]
        ok = "consistent with zero" if entry["verdict"]["off_cone_consistent_with_zero"] \
            else "NOT consistent with zero"
        print(f"{fam:<16}{entry['cone_size']:>6}{off['max_abs_gradient']:>12.4f}"
              f"{off['max_abs_z']:>11.2f}{on['mean_abs_gradient']:>12.4f}"
              f"{on['mean_abs_z']:>11.2f}  {ok}")
    b = payload["budget"]
    print(f"budget: {b['circuits_submitted']} circuits, {b['shots_submitted']} shots")
    return 0


if __name__ == "__main__":  # pragma: no cover
    raise SystemExit(main())

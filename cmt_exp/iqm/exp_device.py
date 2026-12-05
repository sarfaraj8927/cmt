"""IQM experiment H0: device report, layout, compiled circuits and readout calibration.

Run this first, and ship its output with every hardware result.  It records, for the day and the
calibration set the experiments ran under:

* the chip: coupling map, native gate set, per-pair CZ error, per-qubit readout error, and the
  T1/T2 figures where the backend exposes them;
* the device-native design set: which topologies were built, on which physical qubits, and what
  their cones and algebra dimensions are;
* the compiled circuits: native-gate counts, depth, the interaction graph that will actually be
  executed, and the readout's causal cone recomputed in *that* graph;
* the measured readout error rates of the qubits that will be read.

Two of these gate the rest of the session.  If a topology does not embed, the transpiler routes,
the executed cone is not the designed cone, and the run is marked as not carrying the certificate.
If the readout contrast is poor, the shots needed to resolve a given gradient grow as its inverse
square — which is worth knowing before joining a queue.
"""

from __future__ import annotations

import argparse
from typing import Any, Dict, Optional, Sequence

from cmt_exp.common.io import write_result
from .session import open_session

__all__ = ["run_device_report", "main"]


def run_device_report(
    backend_spec: str = "fake:apollo",
    **session_kwargs,
) -> Dict[str, Any]:
    session = open_session(backend_spec, **session_kwargs)
    payload = {
        "experiment": "iqm/H0-device-report",
        **session.header(),
        "budget": session.runner.budget(),
    }
    return payload


def main(argv: Optional[Sequence[str]] = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--backend", default="fake:apollo")
    ap.add_argument("--url", default=None)
    ap.add_argument("--token", default=None)
    ap.add_argument("--n", type=int, default=5)
    ap.add_argument("--layers", type=int, default=2)
    ap.add_argument("--families", nargs="+",
                    default=["cone_sparse", "device_all", "chain", "pairs"])
    ap.add_argument("--cone-budget", type=int, default=2)
    ap.add_argument("--readout-physical", type=int, default=None)
    ap.add_argument("--dataset", default="breastmnist")
    ap.add_argument("--design", default=None, help="device design set to load or write")
    ap.add_argument("--shots", type=int, default=4096)
    ap.add_argument("--no-calibration", action="store_true")
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--seed", type=int, default=0)
    ap.add_argument("--out", default="results/iqm/h0_device.json")
    args = ap.parse_args(argv)

    payload = run_device_report(
        args.backend, n=args.n, n_layers=args.layers, families=args.families,
        cone_budget=args.cone_budget, readout_physical=args.readout_physical,
        dataset=args.dataset, design_path=args.design, shots=args.shots,
        calibrate=not args.no_calibration, dry_run=args.dry_run, seed=args.seed,
        url=args.url, token=args.token, mitigate=True,
    )
    write_result(args.out, payload)

    backend = payload["backend"]
    ds = payload["design_set"]
    print(f"backend {backend['name']} ({backend['kind']}), {backend['n_qubits']} qubits, "
          f"{len(backend['coupling'])} couplings")
    print(f"layout (logical -> physical): {ds['layout']}  readout physical "
          f"{ds['readout_physical']}  path={ds['layout_is_path']}")
    print(f"{'family':<16}{'|E|':>5}{'cone':>6}{'bound':>10}{'depth':>7}{'cz':>5}{'r':>6}"
          f"{'cone kept':>11}")
    for fam, comp in payload["compiled"].items():
        rec = payload["designs"][fam]
        ops = comp["compiled_ops"]
        print(f"{fam:<16}{rec['n_edges']:>5}{rec['cone_size']:>6}{rec['proved_cone_bound']:>10}"
              f"{comp['compiled_depth']:>7}{ops.get('cz', 0):>5}{ops.get('r', 0):>6}"
              f"{str(comp['cone']['cone_preserved']):>11}")
    cal = payload["budget"]["readout_calibration"]
    if cal:
        print(f"readout P(1|0) = {[round(v, 4) for v in cal['p1_given_0']]}, "
              f"P(0|1) = {[round(v, 4) for v in cal['p0_given_1']]}, "
              f"contrast = {cal['contrast']:.4f}")
    print(f"budget so far: {payload['budget']['circuits_submitted']} circuits, "
          f"{payload['budget']['shots_submitted']} shots")
    return 0


if __name__ == "__main__":  # pragma: no cover
    raise SystemExit(main())

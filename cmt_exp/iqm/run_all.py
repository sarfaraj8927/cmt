"""Run the whole IQM suite and write ``results/iqm/``.

    # rehearse offline, no account needed, same code path as hardware
    python -m cmt_exp.iqm.run_all --backend fake:apollo --quick

    # cost the session before queueing anything
    python -m cmt_exp.iqm.run_all --backend iqm:garnet --dry-run

    # the real thing
    export IQM_TOKEN=...            # IQM Resonance API token
    python -m cmt_exp.iqm.run_all --backend iqm:garnet --shots 8192

Order: device report first (layout, compiled circuits, cone check, readout calibration), then the
off-cone test, the variance comparison, the simulator cross-check, and training last, because it
is the most expensive and the least diagnostic if the earlier steps failed.

``--dry-run`` submits nothing: circuits are still built, compiled and counted, so the printed
budget is the real one.  Divide it by the device's repetition rate for a wall-clock estimate, and
remember that a queued device charges for the job, not for the shots you used.
"""

from __future__ import annotations

import argparse
import time
import traceback
from typing import Any, Dict, Optional, Sequence

from cmt_exp.common.io import write_result
from . import exp_crosscheck, exp_device, exp_offcone, exp_training, exp_variance

__all__ = ["main"]


def _run(name: str, fn, out: str, summary: Dict[str, Any]) -> Optional[Dict[str, Any]]:
    print(f"\n=== {name} " + "=" * max(0, 60 - len(name)))
    start = time.perf_counter()
    try:
        payload = fn()
    except Exception as exc:
        traceback.print_exc()
        summary[name] = {"status": "error", "error": f"{type(exc).__name__}: {exc}"}
        return None
    write_result(out, payload)
    budget = payload.get("budget", {})
    summary[name] = {
        "status": "ok",
        "file": out,
        "seconds": time.perf_counter() - start,
        "circuits": budget.get("circuits_submitted"),
        "shots": budget.get("shots_submitted"),
    }
    return payload


def main(argv: Optional[Sequence[str]] = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--backend", default="fake:apollo")
    ap.add_argument("--url", default=None)
    ap.add_argument("--token", default=None)
    ap.add_argument("--outdir", default="results/iqm")
    ap.add_argument("--n", type=int, default=5)
    ap.add_argument("--layers", type=int, default=2)
    ap.add_argument("--cone-budget", type=int, default=2)
    ap.add_argument("--readout-physical", type=int, default=None)
    ap.add_argument("--dataset", default="breastmnist", choices=["breastmnist", "pneumoniamnist"])
    ap.add_argument("--families", nargs="+",
                    default=["cone_sparse", "device_all", "chain", "pairs"])
    ap.add_argument("--baseline", default="device_all")
    ap.add_argument("--shots", type=int, default=4096)
    ap.add_argument("--draws", type=int, default=24)
    ap.add_argument("--iterations", type=int, default=20)
    ap.add_argument("--batch", type=int, default=8)
    ap.add_argument("--max-batch", type=int, default=100)
    ap.add_argument("--seed", type=int, default=0)
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--quick", action="store_true")
    ap.add_argument("--skip", nargs="+", default=[],
                    choices=["device", "offcone", "variance", "crosscheck", "training"])
    args = ap.parse_args(argv)

    if args.quick:
        args.shots = min(args.shots, 2048)
        args.draws = min(args.draws, 8)
        args.iterations = min(args.iterations, 5)
        args.batch = min(args.batch, 6)

    design_path = f"{args.outdir}/design_{args.backend.replace(':', '_')}_n{args.n}.json"
    common = dict(
        n=args.n,
        n_layers=args.layers,
        cone_budget=args.cone_budget,
        readout_physical=args.readout_physical,
        design_path=design_path,
        max_batch=args.max_batch,
        url=args.url,
        token=args.token,
        dry_run=args.dry_run,
    )
    summary: Dict[str, Any] = {}

    if "device" not in args.skip:
        _run("device", lambda: exp_device.run_device_report(
            args.backend, families=args.families, shots=args.shots, seed=args.seed,
            dataset=args.dataset, mitigate=True, **common),
            f"{args.outdir}/h0_device.json", summary)

    if "offcone" not in args.skip:
        _run("offcone", lambda: exp_offcone.run_offcone(
            args.backend, families=[f for f in args.families if f != "device_all"],
            draws=max(2, args.draws // 8), shots=args.shots * 2, seed=args.seed,
            dataset=args.dataset, mitigate=True, twirl=True, **common),
            f"{args.outdir}/h1_offcone.json", summary)

    if "variance" not in args.skip:
        _run("variance", lambda: exp_variance.run_variance(
            args.backend, families=args.families, baseline=args.baseline, draws=args.draws,
            shots=args.shots, seed=args.seed, dataset=args.dataset, mitigate=True, **common),
            f"{args.outdir}/h2_variance.json", summary)

    if "crosscheck" not in args.skip:
        _run("crosscheck", lambda: exp_crosscheck.run_crosscheck(
            args.backend, families=args.families, draws=args.draws, shots=args.shots,
            seed=args.seed, dataset=args.dataset, mitigate=True, **common),
            f"{args.outdir}/h4_crosscheck.json", summary)

    if "training" not in args.skip:
        _run("training", lambda: exp_training.run_training(
            args.backend, families=["cone_sparse"], dataset=args.dataset,
            iterations=args.iterations, batch_size=args.batch, shots=args.shots,
            seed=args.seed, mitigate=True,
            **{k: v for k, v in common.items() if k != "design_path"},
            design_path=None),
            f"{args.outdir}/h3_training.json", summary)

    total_circuits = sum(s.get("circuits") or 0 for s in summary.values() if s["status"] == "ok")
    total_shots = sum(s.get("shots") or 0 for s in summary.values() if s["status"] == "ok")
    write_result(f"{args.outdir}/run_summary.json", {
        "experiment": "iqm/run_all",
        "arguments": vars(args),
        "steps": summary,
        "total_circuits": total_circuits,
        "total_shots": total_shots,
    })
    print("\n=== summary " + "=" * 52)
    for name, info in summary.items():
        if info["status"] == "ok":
            print(f"  OK     {name:<12} {info['seconds']:7.1f}s  "
                  f"{info['circuits']:>6} circuits  {info['shots']:>9} shots  -> {info['file']}")
        else:
            print(f"  ERROR  {name:<12} {info['error']}")
    print(f"  total: {total_circuits} circuits, {total_shots} shots"
          + ("  (dry run: nothing was submitted)" if args.dry_run else ""))
    return 0 if all(i["status"] == "ok" for i in summary.values()) else 1


if __name__ == "__main__":  # pragma: no cover
    raise SystemExit(main())

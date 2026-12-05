"""Run the whole CUDA suite and write ``results/cuda/``.

Order matters: the validation run comes first, because the scaling and training experiments rely
on the adjoint gradient and the trajectory unravelling, and a failure there invalidates them.

    python -m cmt_exp.cuda.run_all --quick                 # a few minutes, CPU or GPU
    python -m cmt_exp.cuda.run_all                         # the default publication sizes
    python -m cmt_exp.cuda.run_all --require-gpu --widths 8 12 16 20 22 --samples 500

``--require-gpu`` turns any CPU fallback into an error, which is what a cluster job should use so
that a mis-provisioned node fails instead of quietly producing a slow CPU run.
"""

from __future__ import annotations

import argparse
import json
import os
import time
import traceback
from typing import Any, Dict, List, Optional, Sequence

from cmt_exp.common.designs import build_design_set, save_design_set
from cmt_exp.common.io import write_result
from . import bench, exp_offcone, exp_scaling, exp_training, exp_variance, validate
from .backends import cuda_report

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
    summary[name] = {"status": "ok", "file": out, "seconds": time.perf_counter() - start}
    return payload


def main(argv: Optional[Sequence[str]] = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--outdir", default="results/cuda")
    ap.add_argument("--n", type=int, default=8)
    ap.add_argument("--layers", type=int, default=4)
    ap.add_argument("--readout", type=int, nargs="+", default=[0])
    ap.add_argument("--dataset", default="breastmnist", choices=["breastmnist", "pneumoniamnist"])
    ap.add_argument("--samples", type=int, default=200)
    ap.add_argument("--widths", type=int, nargs="+", default=[6, 8, 10, 12])
    ap.add_argument("--epochs", type=int, default=10)
    ap.add_argument("--noise", type=float, nargs="+", default=[0.0, 0.01, 0.05, 0.10])
    ap.add_argument("--trajectories", type=int, default=16)
    ap.add_argument("--seed", type=int, default=0)
    ap.add_argument("--require-gpu", action="store_true")
    ap.add_argument("--device", default=None)
    ap.add_argument("--quick", action="store_true", help="small sizes, for a smoke run")
    ap.add_argument("--skip", nargs="+", default=[],
                    choices=["validate", "bench", "offcone", "variance", "scaling", "training"])
    args = ap.parse_args(argv)

    if args.quick:
        args.samples = min(args.samples, 20)
        args.widths = args.widths[:3]
        args.epochs = min(args.epochs, 2)
        args.trajectories = min(args.trajectories, 4)
        args.noise = [0.0, 0.05]

    os.makedirs(args.outdir, exist_ok=True)
    summary: Dict[str, Any] = {}
    print("[stack]", json.dumps({k: v for k, v in cuda_report().items() if k != "versions"},
                                indent=2)[:2000])

    design = build_design_set(n=args.n, n_layers=args.layers, readout=tuple(args.readout),
                              dataset=args.dataset, seed=args.seed)
    design_file = os.path.join(args.outdir, f"design_n{args.n}_L{args.layers}.json")
    save_design_set(design, design_file)
    print(f"[design] {design_file}")

    if "validate" not in args.skip:
        _run("validate", lambda: validate.validate(
            n_trajectories=2000 if args.quick else 8000, seed=args.seed),
            f"{args.outdir}/g5_validation.json", summary)

    if "bench" not in args.skip:
        _run("bench", lambda: bench.benchmark(
            widths=args.widths, n_layers=args.layers, repeats=3, seed=args.seed),
            f"{args.outdir}/g0_bench.json", summary)

    if "offcone" not in args.skip:
        _run("offcone", lambda: exp_offcone.run_offcone(
            design_file, samples=args.samples, noise=0.05, trajectories=args.trajectories,
            seed=args.seed, require_gpu=args.require_gpu, prefer_device=args.device),
            f"{args.outdir}/g1_offcone.json", summary)

    if "variance" not in args.skip:
        _run("variance", lambda: exp_variance.run_variance(
            design_file, noise_levels=args.noise, samples=args.samples,
            trajectories=args.trajectories, seed=args.seed, require_gpu=args.require_gpu,
            prefer_device=args.device),
            f"{args.outdir}/g2_variance.json", summary)

    if "scaling" not in args.skip:
        _run("scaling", lambda: exp_scaling.run_scaling(
            widths=args.widths, n_layers=args.layers, samples=args.samples, seed=args.seed,
            require_gpu=args.require_gpu, prefer_device=args.device, dataset=args.dataset),
            f"{args.outdir}/g3_scaling.json", summary)

    if "training" not in args.skip:
        _run("training", lambda: exp_training.run_training(
            design_file, epochs=args.epochs, dataset=args.dataset, seed=args.seed,
            data_limit=200 if args.quick else 400,
            require_gpu=args.require_gpu, prefer_device=args.device),
            f"{args.outdir}/g4_training.json", summary)

    write_result(f"{args.outdir}/run_summary.json",
                 {"experiment": "cuda/run_all", "arguments": vars(args), "steps": summary,
                  "design_file": design_file})
    print("\n=== summary " + "=" * 52)
    for name, info in summary.items():
        state = info["status"]
        extra = f"{info['seconds']:.1f}s -> {info['file']}" if state == "ok" else info["error"]
        print(f"  {state.upper():<6} {name:<12} {extra}")
    return 0 if all(i["status"] == "ok" for i in summary.values()) else 1


if __name__ == "__main__":  # pragma: no cover
    raise SystemExit(main())

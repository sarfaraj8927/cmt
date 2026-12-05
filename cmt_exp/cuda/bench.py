"""CUDA experiment G0: what the GPU actually buys, per gradient.

Timing is reported as seconds per *gradient evaluation* of the full parameter vector, since that,
not the forward pass, is the unit of cost in every experiment here.  Each configuration is run on
every available backend so the numbers are comparable on one machine, after a warm-up call that
absorbs device initialisation and kernel compilation (cuStateVec allocates its workspace on first
use; timing that as part of the first gradient makes a GPU look slow at small ``n``).

The crossover is the useful output: below roughly a dozen qubits the CPU state fits in cache and
the GPU launch overhead dominates, above it the GPU wins and the margin grows with ``2^n``.  The
memory line is printed alongside: ``16 * 2^n`` bytes per statevector, ``16 * 4^n`` per density
matrix, which is what decides the largest experiment a given card can run.
"""

from __future__ import annotations

import argparse
import time
from typing import Any, Dict, List, Optional, Sequence

import numpy as np

from cmt_exp.common.io import write_result
from .backends import Backend, available_devices, cuda_report, resolve_backend
from .circuits import encode_input, make_node, make_params, noise_sites, sample_errors
from .gradients import gradient

__all__ = ["benchmark", "main"]


def _chain(n: int):
    return [(i, i + 1) for i in range(n - 1)]


def _time_gradient(backend: Backend, n: int, n_layers: int, repeats: int,
                   noise: float, seed: int) -> Dict[str, Any]:
    rng = np.random.default_rng(seed)
    edges = _chain(n)
    x = encode_input(backend, rng.uniform(0, np.pi, size=n))
    theta = make_params(backend, n, n_layers, rng)
    if backend.mode == "trajectory":
        node = make_node(backend, n, edges, n_layers, obs="z0")
        sites = noise_sites(n, edges, n_layers)
        extra = lambda: (sample_errors(rng, sites, noise),)
    elif backend.mode == "density":
        node = make_node(backend, n, edges, n_layers, obs="z0", noise=noise)
        extra = lambda: ()
    else:
        node = make_node(backend, n, edges, n_layers, obs="z0")
        extra = lambda: ()

    gradient(backend, node, theta, x, *extra())         # warm-up, not timed
    times: List[float] = []
    for _ in range(repeats):
        start = time.perf_counter()
        gradient(backend, node, theta, x, *extra())
        times.append(time.perf_counter() - start)
    arr = np.asarray(times)
    return {
        "n_qubits": n,
        "seconds_mean": float(arr.mean()),
        "seconds_min": float(arr.min()),
        "seconds_std": float(arr.std(ddof=1)) if len(arr) > 1 else 0.0,
        "repeats": repeats,
        "state_bytes": int(16 * 2 ** n) if backend.mode != "density" else int(16 * 4 ** n),
    }


def benchmark(
    widths: Sequence[int] = (8, 12, 16, 20),
    *,
    n_layers: int = 4,
    repeats: int = 5,
    mode: str = "statevector",
    noise: float = 0.05,
    devices: Optional[Sequence[str]] = None,
    seed: int = 0,
) -> Dict[str, Any]:
    if devices is None:
        probed = [d["name"] for d in available_devices() if d["available"]]
        devices = [d for d in probed if (d != "default.mixed") == (mode != "density")]
    out: Dict[str, Any] = {}
    for name in devices:
        try:
            backend = resolve_backend(mode, prefer=name)
        except Exception as exc:  # pragma: no cover - environment dependent
            out[name] = {"error": str(exc)}
            continue
        points = []
        for n in widths:
            try:
                points.append(_time_gradient(backend, n, n_layers, repeats, noise, seed))
                print(f"[bench] {name:<18} n={n:>3} "
                      f"{points[-1]['seconds_mean'] * 1e3:9.2f} ms/gradient")
            except Exception as exc:  # pragma: no cover - out of memory is a real outcome
                points.append({"n_qubits": n, "error": f"{type(exc).__name__}: {exc}"})
                print(f"[bench] {name:<18} n={n:>3} failed: {exc}")
                break
        out[name] = {"backend": backend.to_dict(), "points": points}

    speedups: Dict[str, Any] = {}
    gpu = next((k for k in out if k in ("lightning.gpu", "lightning.kokkos")), None)
    cpu = next((k for k in out if k in ("lightning.qubit", "default.qubit")), None)
    if gpu and cpu and "points" in out[gpu] and "points" in out[cpu]:
        for pg, pc in zip(out[gpu]["points"], out[cpu]["points"]):
            if "seconds_mean" in pg and "seconds_mean" in pc:
                speedups[str(pg["n_qubits"])] = pc["seconds_mean"] / pg["seconds_mean"]

    return {
        "experiment": "cuda/G0-benchmark",
        "mode": mode,
        "n_layers": n_layers,
        "widths": list(widths),
        "repeats": repeats,
        "devices": out,
        "gpu_over_cpu_speedup": speedups,
        "stack": cuda_report(),
    }


def main(argv: Optional[Sequence[str]] = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--widths", type=int, nargs="+", default=[8, 12, 16, 20])
    ap.add_argument("--layers", type=int, default=4)
    ap.add_argument("--repeats", type=int, default=5)
    ap.add_argument("--mode", default="statevector",
                    choices=["statevector", "density", "trajectory"])
    ap.add_argument("--noise", type=float, default=0.05)
    ap.add_argument("--devices", nargs="+", default=None)
    ap.add_argument("--seed", type=int, default=0)
    ap.add_argument("--out", default="results/cuda/g0_bench.json")
    args = ap.parse_args(argv)

    payload = benchmark(
        args.widths, n_layers=args.layers, repeats=args.repeats, mode=args.mode,
        noise=args.noise, devices=args.devices, seed=args.seed,
    )
    write_result(args.out, payload)
    if payload["gpu_over_cpu_speedup"]:
        print("\nGPU / CPU speedup per gradient:")
        for n, s in payload["gpu_over_cpu_speedup"].items():
            print(f"  n = {n:>3}: {s:6.2f}x")
    return 0


if __name__ == "__main__":  # pragma: no cover
    raise SystemExit(main())

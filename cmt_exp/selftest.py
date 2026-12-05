"""Smoke test for both stacks: run this first on a new machine.

    python -m cmt_exp.selftest              # everything that is installed
    python -m cmt_exp.selftest --cuda-only
    python -m cmt_exp.selftest --iqm-only

It checks, in a couple of minutes and without touching hardware:

* the shared design set builds and the cone/algebra numbers are self-consistent;
* the variance estimators subtract the sampling floor correctly on synthetic data with a known
  answer;
* PennyLane is importable, the best available device resolves, and the adjoint gradient agrees
  with the parameter-shift rule;
* off-cone gradients come out at the floating-point floor in simulation;
* Qiskit and the IQM client are importable, a fake backend resolves, the designed topology embeds
  in its coupling map without routing, and the compiled circuit still has the designed cone;
* counts are turned into expectation values with the right sign and the right error bar.

Exit code 0 means every check that could run passed; checks whose dependencies are missing are
reported as skipped, not as failures.
"""

from __future__ import annotations

import argparse
import math
import traceback
from typing import Any, Callable, Dict, List, Optional, Sequence, Tuple

import numpy as np

__all__ = ["main"]


def _check(name: str, fn: Callable[[], Any], results: List[Tuple[str, str, str]]) -> None:
    try:
        detail = fn()
    except ImportError as exc:
        results.append((name, "skip", f"missing dependency: {exc}"))
        return
    except Exception as exc:
        traceback.print_exc()
        results.append((name, "fail", f"{type(exc).__name__}: {exc}"))
        return
    results.append((name, "pass", "" if detail is None else str(detail)))


# ----------------------------------------------------------------------------------------------
# shared
# ----------------------------------------------------------------------------------------------

def check_designs() -> str:
    from cmt_exp.common.designs import build_design_set

    ds = build_design_set(n=6, n_layers=3, families=("cone_sparse", "chain", "star", "dense"))
    chain, star = ds["designs"]["chain"], ds["designs"]["star"]
    assert chain["global_dla_dimension"] == star["global_dla_dimension"] == 4 ** 6 - 1, \
        "chain and star must both generate the full algebra"
    assert star["cone_size"] == 6 and chain["cone_size"] <= 4, \
        "the depth-3 cone of the chain must be smaller than the star's"
    assert ds["designs"]["cone_sparse"]["cone_size"] <= 2
    for rec in ds["designs"].values():
        assert rec["proved_cone_bound"] == 2 * 4 ** rec["cone_size"]
    return (f"chain cone {chain['cone_size']} vs star cone {star['cone_size']}, "
            f"same global algebra {chain['global_dla_dimension']}")


def check_statistics() -> str:
    from cmt_exp.common.statistics import split_variance, variance_of_means

    rng = np.random.default_rng(0)
    true_var, noise_var, S, K = 0.04, 0.25, 4000, 8
    means = rng.normal(0.0, math.sqrt(true_var), size=S)
    samples = means[:, None] + rng.normal(0.0, math.sqrt(noise_var), size=(S, K))
    out = split_variance(samples)
    assert abs(out["variance"] - true_var) < 0.01, out
    assert out["variance_uncorrected"] > out["variance"]

    noisy = means + rng.normal(0.0, math.sqrt(noise_var / K), size=S)
    out2 = variance_of_means(noisy, [noise_var / K] * S)
    assert abs(out2["variance"] - true_var) < 0.01, out2
    return (f"recovered {out['variance']:.4f} and {out2['variance']:.4f} "
            f"against the true 0.0400")


# ----------------------------------------------------------------------------------------------
# CUDA stack
# ----------------------------------------------------------------------------------------------

def check_cuda_backend() -> str:
    from cmt_exp.cuda.backends import cuda_report, resolve_backend

    report = cuda_report()
    sv = resolve_backend("statevector")
    dens = resolve_backend("density")
    return (f"gpu_usable={report['gpu_usable']}, statevector on {sv.name}, density on {dens.name}")


def check_cuda_gradients() -> str:
    from cmt_exp.cuda.validate import (
        check_adjoint_vs_parameter_shift,
        check_zero_noise_consistency,
    )

    edges = [(0, 1), (1, 2), (2, 3)]
    a = check_adjoint_vs_parameter_shift(4, edges, 2, 0)
    b = check_zero_noise_consistency(4, edges, 2, 0)
    assert a["pass"], a
    assert b["pass"], b
    return f"adjoint vs shift {a['max_abs_difference']:.2e}, sv vs dm {b['absolute_difference']:.2e}"


def check_cuda_offcone() -> str:
    from cmt_exp.cuda.backends import resolve_backend
    from cmt_exp.cuda.circuits import encode_input, make_node, make_params
    from cmt_exp.cuda.gradients import component_mask, gradient

    n, n_layers = 6, 2
    edges = [(0, 1), (2, 3), (4, 5)]          # cone of Z_0 at any depth is {0, 1}
    backend = resolve_backend("statevector")
    rng = np.random.default_rng(0)
    node = make_node(backend, n, edges, n_layers, obs="z0")
    theta = make_params(backend, n, n_layers, rng)
    x = encode_input(backend, rng.uniform(0, np.pi, size=n))
    g = gradient(backend, node, theta, x).reshape(-1)
    off = component_mask(n, n_layers, [2, 3, 4, 5])
    on = component_mask(n, n_layers, [0, 1])
    assert np.max(np.abs(g[off])) < 1e-12, np.max(np.abs(g[off]))
    assert np.max(np.abs(g[on])) > 1e-3
    return f"max off-cone |g| = {np.max(np.abs(g[off])):.2e}, max on-cone |g| = {np.max(np.abs(g[on])):.3f}"


# ----------------------------------------------------------------------------------------------
# IQM stack
# ----------------------------------------------------------------------------------------------

def check_iqm_backend() -> str:
    from cmt_exp.iqm.backend import error_maps, resolve_backend

    handle = resolve_backend("fake:apollo")
    cz, ro = error_maps(handle)
    assert handle.n_qubits == 20 and len(handle.coupling) == 30
    assert len(cz) > 0 and len(ro) > 0
    return f"{handle.name}: {handle.n_qubits} qubits, {len(handle.coupling)} couplings"


def check_iqm_embedding() -> str:
    from cmt_exp.iqm.backend import resolve_backend
    from cmt_exp.iqm.circuits import compile_ansatz
    from cmt_exp.iqm.design import device_design_set

    handle = resolve_backend("fake:apollo")
    ds = device_design_set(handle, n=5, n_layers=2, families=("cone_sparse", "device_all"))
    layout = ds["layout"]
    kept = []
    for fam, rec in ds["designs"].items():
        compiled = compile_ansatz(handle, 5, [tuple(e) for e in rec["edges"]], 2,
                                  np.zeros(5), measured=(0,), depth=2, layout=layout)
        assert compiled.cone["swap_count"] == 0, "routing inserted swaps"
        assert compiled.cone["cone_preserved"], compiled.cone
        kept.append(f"{fam}:{compiled.cone['cone_size']}")
    return "cone preserved after compilation (" + ", ".join(kept) + ")"


def check_iqm_estimators() -> str:
    from cmt_exp.iqm.estimators import ReadoutCalibration, counts_to_probs, expval_from_probs

    probs = counts_to_probs({"0": 750, "1": 250}, 1)
    value = expval_from_probs(probs, (0,))
    assert abs(value - 0.5) < 1e-12, value
    stderr = math.sqrt((1 - value ** 2) / 1000)

    cal = ReadoutCalibration([0], [0.05], [0.07], 1000)
    noisy = np.array([0.75 * 0.95 + 0.25 * 0.07, 0.75 * 0.05 + 0.25 * 0.93])
    corrected = expval_from_probs(cal.correct(noisy), (0,))
    assert abs(corrected - 0.5) < 1e-9, corrected

    two = counts_to_probs({"00": 500, "11": 500}, 2)
    assert abs(expval_from_probs(two, (0, 1)) - 1.0) < 1e-12
    assert abs(expval_from_probs(two, (0,))) < 1e-12
    return f"<Z> = {value:.3f} +- {stderr:.3f}; mitigation recovers {corrected:.3f}"


def check_iqm_endtoend() -> str:
    from cmt_exp.iqm.exp_offcone import run_offcone

    payload = run_offcone("fake:apollo", families=("pairs",), draws=1, max_on_cone=1,
                          max_off_cone=2, shots=2048, n=5, n_layers=2, calibrate=True,
                          mitigate=True, twirl=False)
    entry = payload["results"]["pairs"]
    assert entry["cone_preserved_in_compiled_circuit"]
    return (f"off-cone max z = {entry['off_cone']['max_abs_z']:.2f}, "
            f"on-cone mean z = {entry['on_cone']['mean_abs_z']:.2f}, "
            f"{payload['budget']['circuits_submitted']} circuits")


def main(argv: Optional[Sequence[str]] = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--cuda-only", action="store_true")
    ap.add_argument("--iqm-only", action="store_true")
    args = ap.parse_args(argv)

    results: List[Tuple[str, str, str]] = []
    _check("shared/designs", check_designs, results)
    _check("shared/statistics", check_statistics, results)
    if not args.iqm_only:
        _check("cuda/backend", check_cuda_backend, results)
        _check("cuda/gradients", check_cuda_gradients, results)
        _check("cuda/off-cone", check_cuda_offcone, results)
    if not args.cuda_only:
        _check("iqm/backend", check_iqm_backend, results)
        _check("iqm/embedding", check_iqm_embedding, results)
        _check("iqm/estimators", check_iqm_estimators, results)
        _check("iqm/end-to-end", check_iqm_endtoend, results)

    print()
    for name, status, detail in results:
        print(f"  {status.upper():<5} {name:<20} {detail}")
    failed = [r for r in results if r[1] == "fail"]
    skipped = [r for r in results if r[1] == "skip"]
    print(f"\n{len(results) - len(failed) - len(skipped)} passed, {len(failed)} failed, "
          f"{len(skipped)} skipped")
    return 1 if failed else 0


if __name__ == "__main__":  # pragma: no cover
    raise SystemExit(main())

"""CUDA experiment G5: cross-checks that make the fast paths admissible as evidence.

The scaling and training runs use two shortcuts — the adjoint gradient instead of the
parameter-shift rule, and the Pauli-trajectory unravelling instead of a density matrix — and both
have to be validated on the very circuits they are used on, otherwise a speed-up is just an
unverified approximation.  Four checks are run, all on small instances where the exact answer is
computable:

1. **adjoint vs parameter shift** — the two gradients must agree to numerical precision.  The
   parameter-shift rule is the hardware rule, so this also ties the simulator to the IQM runs.
2. **trajectory vs density matrix** — the mean over ``N`` Pauli-error realisations must agree with
   the exact channel simulation within the Monte-Carlo error ``1/sqrt(N)``; the check reports the
   deviation in units of that error, and fails loudly above three of them.
3. **GPU vs CPU** — the same circuit on every available device must give the same expectation
   value and the same gradient; contraction order differs, so agreement is asserted at 1e-10, not
   bit-for-bit.
4. **noise-free consistency** — at ``p = 0`` the density-matrix and statevector devices must give
   identical results, which catches channel-placement mistakes.

A failure here invalidates the corresponding experiment, so ``run_all`` runs this first.
"""

from __future__ import annotations

import argparse
from typing import Any, Dict, List, Optional, Sequence

import numpy as np

from cmt_exp.common.io import write_result
from .backends import available_devices, resolve_backend
from .circuits import encode_input, make_node, make_params, noise_sites, sample_errors, to_numpy
from .gradients import gradient

__all__ = ["validate", "main"]

DEFAULT_EDGES = ((0, 1), (1, 2), (2, 3))


def _as_float(value) -> float:
    return float(np.asarray(to_numpy(value), dtype=float).reshape(-1)[0])


def check_adjoint_vs_parameter_shift(n: int, edges, n_layers: int, seed: int) -> Dict[str, Any]:
    backend = resolve_backend("statevector")
    rng = np.random.default_rng(seed)
    theta = make_params(backend, n, n_layers, rng)
    x = encode_input(backend, rng.uniform(0, np.pi, size=n))
    g_adjoint = gradient(backend, make_node(backend, n, edges, n_layers, obs="z0",
                                            diff_method=backend.diff_method), theta, x)
    g_shift = gradient(backend, make_node(backend, n, edges, n_layers, obs="z0",
                                          diff_method="parameter-shift"), theta, x)
    diff = float(np.max(np.abs(np.asarray(g_adjoint) - np.asarray(g_shift))))
    return {
        "device": backend.name,
        "max_abs_difference": diff,
        "tolerance": 1e-8,
        "pass": bool(diff <= 1e-8),
    }


def check_trajectory_vs_density(n: int, edges, n_layers: int, p: float,
                                n_trajectories: int, seed: int) -> Dict[str, Any]:
    dens = resolve_backend("density")
    traj = resolve_backend("trajectory")
    rng = np.random.default_rng(seed)
    theta_raw = rng.uniform(0, 2 * np.pi, size=(n_layers, n, 3))
    x_raw = rng.uniform(0, np.pi, size=n)

    from .circuits import to_interface

    exact = _as_float(make_node(dens, n, edges, n_layers, obs="z0", noise=p)(
        to_interface(dens, theta_raw), to_interface(dens, x_raw)))
    node = make_node(traj, n, edges, n_layers, obs="z0")
    th, xs = to_interface(traj, theta_raw), to_interface(traj, x_raw)
    sites = noise_sites(n, edges, n_layers)
    acc = 0.0
    for _ in range(n_trajectories):
        acc += _as_float(node(th, xs, sample_errors(rng, sites, p)))
    estimate = acc / n_trajectories
    mc_error = 1.0 / np.sqrt(n_trajectories)
    return {
        "noise": p,
        "n_trajectories": n_trajectories,
        "density_matrix_value": exact,
        "trajectory_estimate": estimate,
        "absolute_deviation": abs(estimate - exact),
        "monte_carlo_standard_error": float(mc_error),
        "deviation_in_sigma": float(abs(estimate - exact) / mc_error),
        "pass": bool(abs(estimate - exact) <= 3 * mc_error),
    }


def check_devices_agree(n: int, edges, n_layers: int, seed: int) -> Dict[str, Any]:
    names = [d["name"] for d in available_devices() if d["available"] and d["name"] != "default.mixed"]
    rng = np.random.default_rng(seed)
    theta_raw = rng.uniform(0, 2 * np.pi, size=(n_layers, n, 3))
    x_raw = rng.uniform(0, np.pi, size=n)
    values: Dict[str, float] = {}
    grads: Dict[str, np.ndarray] = {}
    for name in names:
        backend = resolve_backend("statevector", prefer=name)
        from .circuits import to_interface

        node = make_node(backend, n, edges, n_layers, obs="z0")
        th = to_interface(backend, theta_raw, requires_grad=True)
        xs = to_interface(backend, x_raw)
        values[name] = _as_float(node(th, xs))
        grads[name] = gradient(backend, node, th, xs)
    ref = names[0]
    spread_value = max(abs(values[k] - values[ref]) for k in names) if names else 0.0
    spread_grad = max(float(np.max(np.abs(grads[k] - grads[ref]))) for k in names) if names else 0.0
    return {
        "devices": names,
        "expectation_values": values,
        "max_expectation_spread": spread_value,
        "max_gradient_spread": spread_grad,
        "tolerance": 1e-10,
        "pass": bool(spread_value <= 1e-10 and spread_grad <= 1e-10),
    }


def check_zero_noise_consistency(n: int, edges, n_layers: int, seed: int) -> Dict[str, Any]:
    sv = resolve_backend("statevector")
    dens = resolve_backend("density")
    rng = np.random.default_rng(seed)
    theta_raw = rng.uniform(0, 2 * np.pi, size=(n_layers, n, 3))
    x_raw = rng.uniform(0, np.pi, size=n)
    from .circuits import to_interface

    a = _as_float(make_node(sv, n, edges, n_layers, obs="z0")(
        to_interface(sv, theta_raw), to_interface(sv, x_raw)))
    b = _as_float(make_node(dens, n, edges, n_layers, obs="z0", noise=0.0)(
        to_interface(dens, theta_raw), to_interface(dens, x_raw)))
    return {
        "statevector": a,
        "density_matrix": b,
        "absolute_difference": abs(a - b),
        "tolerance": 1e-10,
        "pass": bool(abs(a - b) <= 1e-10),
    }


def validate(
    *,
    n: int = 4,
    n_layers: int = 2,
    edges: Sequence = DEFAULT_EDGES,
    noise: float = 0.1,
    n_trajectories: int = 4000,
    seed: int = 0,
) -> Dict[str, Any]:
    edges = [tuple(e) for e in edges]
    checks = {
        "adjoint_vs_parameter_shift": check_adjoint_vs_parameter_shift(n, edges, n_layers, seed),
        "trajectory_vs_density_matrix": check_trajectory_vs_density(
            n, edges, n_layers, noise, n_trajectories, seed),
        "devices_agree": check_devices_agree(n, edges, n_layers, seed),
        "zero_noise_consistency": check_zero_noise_consistency(n, edges, n_layers, seed),
    }
    return {
        "experiment": "cuda/G5-validation",
        "n_qubits": n,
        "n_layers": n_layers,
        "edges": [list(e) for e in edges],
        "noise": noise,
        "checks": checks,
        "all_pass": bool(all(c["pass"] for c in checks.values())),
    }


def main(argv: Optional[Sequence[str]] = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--n", type=int, default=4)
    ap.add_argument("--layers", type=int, default=2)
    ap.add_argument("--noise", type=float, default=0.1)
    ap.add_argument("--trajectories", type=int, default=4000)
    ap.add_argument("--seed", type=int, default=0)
    ap.add_argument("--out", default="results/cuda/g5_validation.json")
    args = ap.parse_args(argv)

    payload = validate(n=args.n, n_layers=args.layers, noise=args.noise,
                       n_trajectories=args.trajectories, seed=args.seed)
    write_result(args.out, payload)
    for name, check in payload["checks"].items():
        print(f"  {'PASS' if check['pass'] else 'FAIL'}  {name}")
    print("all checks pass" if payload["all_pass"] else "SOME CHECKS FAILED")
    return 0 if payload["all_pass"] else 1


if __name__ == "__main__":  # pragma: no cover
    raise SystemExit(main())

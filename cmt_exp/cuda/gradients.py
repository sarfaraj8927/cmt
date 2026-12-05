"""Gradient sampling on the GPU, and the variance estimates built from it.

The object of study is ``Var_theta[ d<Z_readout>/d theta_p ]`` at uniformly random parameters.
Two things are easy to get wrong and are handled here.

1. **Which components.**  Averaging the per-component variance over *all* ``3nL`` parameters, not
   keeping one component, is what the barren-plateau statements are about; components can also be
   restricted to those acting on a given set of wires, which is how the off-cone experiment asks
   its question.

2. **The noise floor.**  In trajectory mode each gradient is itself an average over ``K`` error
   realisations, so the raw sample variance over draws overstates the gradient variance by
   ``E[sigma^2]/K``.  :func:`trajectory_gradient_variance` subtracts it with the law-of-total-
   variance decomposition of :mod:`cmt_exp.common.statistics`.
"""

from __future__ import annotations

import time
from typing import Any, Callable, Dict, List, Optional, Sequence, Tuple

import numpy as np
import pennylane as qml

from cmt_exp.common.statistics import split_variance
from .backends import Backend
from .circuits import make_params, param_shape, parameter_wire, sample_errors, to_numpy

__all__ = [
    "gradient",
    "gradient_samples",
    "trajectory_gradient_samples",
    "trajectory_gradient_variance",
    "component_mask",
]


def gradient(backend: Backend, node: Callable, theta, *extra) -> np.ndarray:
    """Gradient of the node with respect to ``theta``, as a NumPy array of the parameter shape."""
    if backend.interface == "torch":
        import torch

        t = theta.detach().clone().requires_grad_(True)
        value = node(t, *extra)
        if isinstance(value, (list, tuple)):
            value = torch.stack(list(value)).sum()
        value.backward()
        assert t.grad is not None
        return t.grad.detach().cpu().numpy()
    grad_fn = _autograd_grad(node)
    return np.asarray(to_numpy(grad_fn(theta, *extra)), dtype=float)


def _autograd_grad(node: Callable) -> Callable:
    """``qml.grad`` with respect to the first argument, across PennyLane's renamed keyword."""
    try:
        return qml.grad(node, argnums=0)
    except TypeError:  # pragma: no cover - PennyLane < 0.40
        return qml.grad(node, argnum=0)


def component_mask(n_qubits: int, n_layers: int, wires: Sequence[int]) -> np.ndarray:
    """Boolean mask over the flattened parameter vector selecting parameters on ``wires``."""
    total = int(np.prod(param_shape(n_qubits, n_layers)))
    keep = set(int(w) for w in wires)
    return np.array([parameter_wire(i, n_qubits) in keep for i in range(total)], dtype=bool)


def gradient_samples(
    backend: Backend,
    node: Callable,
    n_qubits: int,
    n_layers: int,
    x: Any,
    n_samples: int,
    rng: np.random.Generator,
) -> Tuple[np.ndarray, float]:
    """``n_samples`` gradients at independent uniform parameter draws.  Returns ``(S, P)``."""
    out = np.empty((n_samples, int(np.prod(param_shape(n_qubits, n_layers)))), dtype=float)
    start = time.perf_counter()
    for s in range(n_samples):
        theta = make_params(backend, n_qubits, n_layers, rng)
        out[s] = gradient(backend, node, theta, x).reshape(-1)
    return out, time.perf_counter() - start


def trajectory_gradient_samples(
    backend: Backend,
    node: Callable,
    n_qubits: int,
    edges: Sequence[Tuple[int, int]],
    n_layers: int,
    x: Any,
    *,
    p: float,
    n_samples: int,
    trajectories: int,
    rng: np.random.Generator,
    pad_channels: int = 0,
) -> Tuple[np.ndarray, float]:
    """Gradients under trajectory-unravelled depolarising noise.  Returns ``(S, K, P)``.

    The same ``K`` error realisations are *not* reused across parameter draws: independent draws
    keep the per-draw estimates independent, which is what the variance decomposition assumes.
    """
    from .circuits import noise_sites, to_interface

    n_sites = noise_sites(n_qubits, edges, n_layers, pad_channels)
    P = int(np.prod(param_shape(n_qubits, n_layers)))
    out = np.empty((n_samples, trajectories, P), dtype=float)
    start = time.perf_counter()
    for s in range(n_samples):
        theta = make_params(backend, n_qubits, n_layers, rng)
        for k in range(trajectories):
            errs = sample_errors(rng, n_sites, p)
            out[s, k] = gradient(backend, node, theta, x, errs).reshape(-1)
    return out, time.perf_counter() - start


def trajectory_gradient_variance(
    samples: np.ndarray,
    mask: Optional[np.ndarray] = None,
) -> Dict[str, Any]:
    """Shot-floor-corrected gradient variance from ``(S, K, P)`` trajectory gradients."""
    g = np.asarray(samples, dtype=float)
    if mask is not None:
        g = g[:, :, mask]
    return split_variance(g)


def exact_gradient_variance(samples: np.ndarray, mask: Optional[np.ndarray] = None) -> Dict[str, Any]:
    """Gradient variance from exact gradients ``(S, P)`` — no noise floor to subtract."""
    g = np.asarray(samples, dtype=float)
    if mask is not None:
        g = g[:, mask]
    if g.shape[0] < 2:
        raise ValueError("need at least two draws")
    per_component = np.var(g, axis=0, ddof=1)
    return {
        "n_draws": int(g.shape[0]),
        "n_components": int(g.shape[1]),
        "variance": float(per_component.mean()),
        "variance_clipped": float(per_component.mean()),
        "variance_uncorrected": float(per_component.mean()),
        "sampling_variance_of_estimator": 0.0,
        "max_abs_gradient": float(np.max(np.abs(g))),
        "mean_abs_gradient": float(np.mean(np.abs(g))),
        "per_component_variance": per_component.tolist(),
    }

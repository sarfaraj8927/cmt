"""Estimators used by both stacks, with the sampling noise subtracted rather than ignored.

The quantity every barren-plateau claim is about is the variance **over parameter draws** of a
gradient component,

    V = Var_theta[ d<Z>/d theta_p ].

Neither stack observes that gradient exactly.  On hardware each gradient is a parameter-shift
difference of two shot estimates; on the GPU trajectory simulator each gradient is an average over
K Pauli-error realisations.  In both cases the naive sample variance of the *observed* gradients
estimates

    V + E[ sigma^2 ] ,

where sigma^2 is the per-draw sampling variance of the estimate, so reporting it as the gradient
variance overstates the variance by an amount that grows as the shot or trajectory budget shrinks
— and, because a flatter circuit needs a larger budget, it flatters exactly the comparison the
experiments are about.  :func:`split_variance` and :func:`variance_of_means` subtract the term.

The law-of-total-variance decomposition used is exact:

    Var[ ghat ] = Var[ E[ghat | theta] ] + E[ Var[ghat | theta] ] ,

and both terms are estimated unbiasedly (``ddof=1`` throughout, Lean
``CMT.Estimator.sampleVar_unbiased``).  The corrected estimate can come out slightly negative when
V is tiny compared with the sampling noise; that is reported as-is, together with a clipped value
and the budget that would be needed to resolve V, rather than silently clipped.
"""

from __future__ import annotations

import math
from typing import Dict, Optional, Sequence

import numpy as np

__all__ = [
    "bootstrap_variance_ratio",
    "mean_and_sem",
    "shot_variance_of_expval",
    "shot_variance_of_parameter_shift",
    "split_variance",
    "variance_of_means",
    "budget_for_resolution",
]


def mean_and_sem(xs: Sequence[float], alpha: float = 0.05) -> Dict[str, float]:
    """Mean, unbiased standard error and a normal-approximation interval."""
    a = np.asarray(xs, dtype=float).ravel()
    n = a.size
    if n == 0:
        raise ValueError("no samples")
    mean = float(a.mean())
    if n == 1:
        return {"mean": mean, "sem": float("nan"), "lo": float("nan"), "hi": float("nan"), "n": 1}
    sem = float(np.std(a, ddof=1) / math.sqrt(n))
    z = 1.959963984540054 if abs(alpha - 0.05) < 1e-12 else _normal_quantile(1 - alpha / 2)
    return {"mean": mean, "sem": sem, "lo": mean - z * sem, "hi": mean + z * sem, "n": int(n)}


def _normal_quantile(p: float) -> float:
    """Inverse standard normal CDF (Acklam's rational approximation, |error| < 1.15e-9)."""
    if not 0.0 < p < 1.0:
        raise ValueError("p must lie in (0, 1)")
    a = [-3.969683028665376e01, 2.209460984245205e02, -2.759285104469687e02,
         1.383577518672690e02, -3.066479806614716e01, 2.506628277459239e00]
    b = [-5.447609879822406e01, 1.615858368580409e02, -1.556989798598866e02,
         6.680131188771972e01, -1.328068155288572e01]
    c = [-7.784894002430293e-03, -3.223964580411365e-01, -2.400758277161838e00,
         -2.549732539343734e00, 4.374664141464968e00, 2.938163982698783e00]
    d = [7.784695709041462e-03, 3.224671290700398e-01, 2.445134137142996e00, 3.754408661907416e00]
    plow, phigh = 0.02425, 1 - 0.02425
    if p < plow:
        q = math.sqrt(-2 * math.log(p))
        return (((((c[0] * q + c[1]) * q + c[2]) * q + c[3]) * q + c[4]) * q + c[5]) / \
               ((((d[0] * q + d[1]) * q + d[2]) * q + d[3]) * q + 1)
    if p > phigh:
        q = math.sqrt(-2 * math.log(1 - p))
        return -(((((c[0] * q + c[1]) * q + c[2]) * q + c[3]) * q + c[4]) * q + c[5]) / \
               ((((d[0] * q + d[1]) * q + d[2]) * q + d[3]) * q + 1)
    q = p - 0.5
    r = q * q
    return (((((a[0] * r + a[1]) * r + a[2]) * r + a[3]) * r + a[4]) * r + a[5]) * q / \
           (((((b[0] * r + b[1]) * r + b[2]) * r + b[3]) * r + b[4]) * r + 1)


def shot_variance_of_expval(expval: float, shots: int) -> float:
    """Variance of a shot estimate of ``<P>`` for a +-1-valued observable: ``(1 - <P>^2)/shots``."""
    if shots <= 0:
        raise ValueError("shots must be positive")
    return float(max(0.0, 1.0 - float(expval) ** 2) / shots)


def shot_variance_of_parameter_shift(plus: float, minus: float, shots: int) -> float:
    """Variance of ``(<P>_+ - <P>_-)/2`` from independent shot estimates of the two terms."""
    return 0.25 * (shot_variance_of_expval(plus, shots) + shot_variance_of_expval(minus, shots))


def split_variance(samples: np.ndarray, alpha: float = 0.05) -> Dict[str, float]:
    """Law-of-total-variance decomposition for repeated estimates of the same gradient.

    ``samples`` has shape ``(S, K)`` or ``(S, K, P)``: ``S`` parameter draws, ``K`` independent
    estimates of each gradient (trajectories, or repeated shot batches), optionally ``P``
    components, which are averaged after the per-component decomposition.
    """
    g = np.asarray(samples, dtype=float)
    if g.ndim == 2:
        g = g[:, :, None]
    if g.ndim != 3:
        raise ValueError("samples must have shape (S, K) or (S, K, P)")
    S, K, _ = g.shape
    if S < 2:
        raise ValueError("need at least two parameter draws")
    per_draw_mean = g.mean(axis=1)                      # (S, P)
    total = np.var(per_draw_mean, axis=0, ddof=1)       # (S-variance of the means), (P,)
    if K >= 2:
        within = np.var(g, axis=1, ddof=1).mean(axis=0) / K   # E[sigma^2]/K, (P,)
    else:
        within = np.zeros(g.shape[2])
    corrected = total - within
    return {
        "n_draws": int(S),
        "n_estimates_per_draw": int(K),
        "n_components": int(g.shape[2]),
        "variance_uncorrected": float(total.mean()),
        "sampling_variance_of_estimator": float(within.mean()),
        "variance": float(corrected.mean()),
        "variance_clipped": float(max(corrected.mean(), 0.0)),
        "per_component_variance": corrected.tolist(),
        "resolved": bool(corrected.mean() > 2.0 * within.mean() / math.sqrt(max(S, 1))),
        "alpha": alpha,
    }


def variance_of_means(
    means: Sequence[float], sampling_variances: Optional[Sequence[float]] = None
) -> Dict[str, float]:
    """Variance over draws of a gradient whose per-draw sampling variance is known analytically.

    This is the hardware case: ``means[s]`` is the parameter-shift gradient at draw ``s`` and
    ``sampling_variances[s]`` its shot-noise variance, computed from the measured expectation
    values, so no repeat of the circuit is needed to subtract the noise floor.
    """
    m = np.asarray(means, dtype=float).ravel()
    if m.size < 2:
        raise ValueError("need at least two parameter draws")
    total = float(np.var(m, ddof=1))
    noise = float(np.mean(np.asarray(sampling_variances, dtype=float))) if sampling_variances is not None else 0.0
    return {
        "n_draws": int(m.size),
        "variance_uncorrected": total,
        "sampling_variance_of_estimator": noise,
        "variance": total - noise,
        "variance_clipped": max(total - noise, 0.0),
        # sampling error of a variance estimate under approximate normality
        "variance_sem": total * math.sqrt(2.0 / (m.size - 1)),
    }


def bootstrap_variance_ratio(
    a: np.ndarray,
    b: np.ndarray,
    *,
    resamples: int = 4000,
    seed: int = 0,
    alpha: float = 0.05,
    noise_a: float = 0.0,
    noise_b: float = 0.0,
) -> Dict[str, float]:
    """Paired bootstrap interval for ``Var[a] / Var[b]`` with the sampling floors removed.

    Row ``i`` of ``a`` and of ``b`` must come from the *same* parameter draw: the two topologies
    are evaluated at the same theta, so the bootstrap resamples draws and keeps the pairing.  The
    arrays may be ``(S,)`` or ``(S, P)``; with ``P`` components the statistic is the average over
    components of the per-component variance.
    """
    A = np.asarray(a, dtype=float)
    B = np.asarray(b, dtype=float)
    if A.ndim == 1:
        A = A[:, None]
    if B.ndim == 1:
        B = B[:, None]
    if A.shape[0] != B.shape[0]:
        raise ValueError("paired bootstrap needs the same number of draws in both arrays")
    S = A.shape[0]
    if S < 2:
        raise ValueError("need at least two draws")

    def stat(idx: np.ndarray) -> float:
        va = max(float(np.var(A[idx], axis=0, ddof=1).mean()) - noise_a, 1e-300)
        vb = max(float(np.var(B[idx], axis=0, ddof=1).mean()) - noise_b, 1e-300)
        return va / vb

    base = stat(np.arange(S))
    rng = np.random.default_rng(seed)
    draws = np.array([stat(rng.integers(0, S, size=S)) for _ in range(resamples)])
    lo, hi = np.quantile(draws, [alpha / 2, 1 - alpha / 2])
    return {
        "ratio": float(base),
        "ci_low": float(lo),
        "ci_high": float(hi),
        "alpha": float(alpha),
        "resamples": int(resamples),
        "n_draws": int(S),
    }


def budget_for_resolution(sampling_variance_per_estimate: float, target: float) -> int:
    """Estimates per draw needed so the sampling floor sits below ``target``."""
    if target <= 0:
        raise ValueError("target must be positive")
    return int(math.ceil(max(sampling_variance_per_estimate, 0.0) / target))

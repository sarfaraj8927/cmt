"""Corrected reference implementation of the CMT-QNN pipeline.

This file implements the parts of the pipeline that the shipped notebooks implement in a way
that is not mathematically or statistically sound, and it implements them so that the
guarantees proved in Lean in this repository actually apply.  Each function names the Lean
theorem it corresponds to.

    1. `pearson_matrix`         — a *centred* correlation matrix
                                  (Lean: CMT.Corr.cov_eq_cooc_sub_mean_mul,
                                         CMT.Corr.cooc_ranking_differs_from_cov,
                                         CMT.Corr.threshold_scale_invariant)
    2. `capacitated_topology`   — a topology extractor with a *proved* cluster-size bound
                                  (Lean: CMT.Cluster.cluster, CMT.Cluster.cluster_sizeLe,
                                         CMT.Cluster.accepted_of_step)
    3. `dla_bound`              — the DLA bound the extracted topology comes with
                                  (Lean: CMT.finrank_cmtDLA_le_of_block_count,
                                         CMT.Cluster.finrank_cmtDLA_accepted_le)
    4. `matched_noise_plan`     — equal per-layer noise budget for the two ansätze
                                  (Lean: CMT.NoiseBudget.padded_channels_eq,
                                         CMT.NoiseBudget.survival_factor_split)
    5. `sample_variance`, `mean_confidence_interval`, `paired_ratio_bootstrap`
                                — an unbiased variance estimator with error bars
                                  (Lean: CMT.Estimator.sampleVar_unbiased,
                                         CMT.Estimator.mean_concentration,
                                         CMT.Estimator.samples_for_confidence)
    6. `gradient_variance_experiment`, `training_experiment`
                                — the two experiments, run under the corrected protocol.
                                  These need PennyLane/JAX and are imported lazily, so that the
                                  rest of the file runs anywhere.

Running `python3 verification/corrected_pipeline.py` executes the dependency-free parts and
checks them against the worked example that is proved in Lean
(`CMT.Corr.finrank_cmtDLA_blockData_le`).

Note: the full runnable PennyLane implementation of the corrected *experiments* — the drop-in
replacement for the notebook cells, including the exact Lie-algebra check, the data splits and
the training protocol — is the `pennylane_cmt` package (`pennylane_cmt/README.md`), with a
reference run in `RESULTS.md`.  This file remains the minimal, dependency-free reference for the
algorithms themselves.
"""

from __future__ import annotations

import math
import random
from typing import Dict, List, Sequence, Tuple

Matrix = List[List[float]]


# ----------------------------------------------------------------------------------------------
# 1. Centred correlation
# ----------------------------------------------------------------------------------------------

def covariance_matrix(data: Sequence[Sequence[float]]) -> Matrix:
    """Empirical covariance of the features (columns) of `data` (rows = samples).

    This is the statistic of `CMT.Corr.cov`.  The notebooks instead compute
    `sigmoid(X).T @ sigmoid(X) / M`, an *uncentred* second moment of squashed data, which
    `CMT.Impl.cooc_sigmoid_sub_rankOne_abs_le` shows is within 1/32 of the rank-one matrix of
    feature means; `CMT.Corr.cov_eq_cooc_sub_mean_mul` shows that centring removes exactly that
    term.
    """
    m = len(data)
    if m == 0:
        raise ValueError("no samples")
    n = len(data[0])
    means = [sum(row[j] for row in data) / m for j in range(n)]
    return [
        [sum((row[j] - means[j]) * (row[k] - means[k]) for row in data) / m for k in range(n)]
        for j in range(n)
    ]


def pearson_matrix(data: Sequence[Sequence[float]]) -> Matrix:
    """Pearson correlation matrix (covariance normalised by the feature standard deviations).

    Constant features (zero variance) get correlation 0 with everything, which is the correct
    behaviour: a constant pixel carries no information, whereas the uncentred matrix of the
    notebooks ranks a pair of bright constant pixels *highest*
    (Lean: `CMT.Corr.cooc_ranking_differs_from_cov`).
    """
    cov = covariance_matrix(data)
    n = len(cov)
    sd = [math.sqrt(cov[j][j]) for j in range(n)]
    out = [[0.0] * n for _ in range(n)]
    for j in range(n):
        for k in range(n):
            if sd[j] > 0 and sd[k] > 0:
                out[j][k] = cov[j][k] / (sd[j] * sd[k])
    return out


# ----------------------------------------------------------------------------------------------
# 2. Capacity-constrained topology extraction
# ----------------------------------------------------------------------------------------------

def capacitated_topology(
    n: int, weights: Matrix, budget: int, threshold: float | None = None
) -> Tuple[List[Tuple[int, int]], List[int]]:
    """Greedy extraction of an entangling topology with clusters of at most `budget` qubits.

    Candidate edges are the pairs `j < k` whose weight is at least `threshold` (all pairs when
    `threshold is None`), processed by decreasing weight.  An edge is kept when its endpoints
    are already in the same cluster, or when merging their clusters keeps the cluster size
    within `budget`; otherwise it is dropped.

    Returns `(edges, labels)` where `labels[q]` is the cluster of qubit `q`.

    This is exactly `CMT.Cluster.cluster` / `CMT.Cluster.accepted`.  The guarantees proved
    there are:

      * every cluster has at most `budget` qubits (`CMT.Cluster.cluster_sizeLe`), hence
      * `dim g_CMT <= 2 * K * 4 ** budget` (`CMT.Cluster.finrank_cmtDLA_accepted_le`), and
      * no candidate edge is dropped unless keeping it would exceed the budget
        (`CMT.Cluster.accepted_of_step`).

    Plain percentile thresholding, as used in the notebooks, has none of these properties: the
    graph it produces is typically connected, and then the DLA is the full 4**n - 1
    (`CMT.Impl.finrank_cmtDLA_cooc_ge`).
    """
    if budget < 1:
        raise ValueError("budget must be at least 1")
    candidates = [
        (weights[j][k], j, k)
        for j in range(n)
        for k in range(j + 1, n)
        if threshold is None or weights[j][k] >= threshold
    ]
    candidates.sort(key=lambda t: (-t[0], t[1], t[2]))

    label = list(range(n))
    size = [1] * n
    kept: List[Tuple[int, int]] = []
    for _w, j, k in candidates:
        lj, lk = label[j], label[k]
        if lj == lk:
            kept.append((j, k))
        elif size[lj] + size[lk] <= budget:
            for q in range(n):
                if label[q] == lk:
                    label[q] = lj
            size[lj] += size[lk]
            size[lk] = 0
            kept.append((j, k))
    return kept, label


def cluster_sizes(labels: Sequence[int]) -> Dict[int, int]:
    out: Dict[int, int] = {}
    for c in labels:
        out[c] = out.get(c, 0) + 1
    return out


def dla_bound(labels: Sequence[int]) -> int:
    """The bound of `CMT.finrank_cmtDLA_le_of_block_count`: `2 * K * 4 ** b`.

    `K` is the number of clusters and `b` the largest cluster size.  This is the number that the
    paper's Experiment 1 should report next to the sparsity: it is what makes the corrected
    Lemma 4.1 (and hence the variance bound of the corrected Theorem 4.1) applicable.
    """
    sizes = cluster_sizes(labels)
    return 2 * len(sizes) * 4 ** max(sizes.values())


def dense_dla_lower_bound(n: int) -> int:
    """`4 ** n - 1`: the DLA of any *connected* topology (`CMT.finrank_cmtDLA_ge_of_backwardConnected`)."""
    return 4 ** n - 1


# ----------------------------------------------------------------------------------------------
# 3. Matched noise budget
# ----------------------------------------------------------------------------------------------

def channels_per_layer(n: int, n_edges: int) -> int:
    """Depolarizing channels per layer in the notebooks' ansatz: 2 per CZ + 1 per qubit."""
    return 2 * n_edges + n


def matched_noise_plan(n: int, edges_dense: int, edges_sparse: int) -> Dict[str, int]:
    """How many idle-qubit channels the sparse circuit needs so that the budgets are equal.

    `CMT.NoiseBudget.padded_channels_eq`.  Without this padding the dense circuit receives
    `2 * (edges_dense - edges_sparse)` more channels per layer, and
    `CMT.NoiseBudget.survival_factor_split` shows the resulting bound gap is a function of the
    edge counts alone — no property of the entangling structure is being measured.
    """
    if edges_sparse > edges_dense:
        raise ValueError("the sparse topology must not have more edges")
    pad = 2 * (edges_dense - edges_sparse)
    return {
        "dense_channels_per_layer": channels_per_layer(n, edges_dense),
        "sparse_channels_per_layer": channels_per_layer(n, edges_sparse),
        "padding_channels_per_layer": pad,
        "sparse_channels_after_padding": channels_per_layer(n, edges_sparse) + pad,
    }


# ----------------------------------------------------------------------------------------------
# 4. Estimation with error bars
# ----------------------------------------------------------------------------------------------

def sample_variance(xs: Sequence[float]) -> float:
    """Unbiased (ddof = 1) sample variance — `CMT.Estimator.sampleVar`.

    `np.var(xs)` (ddof = 0) is this times `(N-1)/N`
    (`CMT.Estimator.naiveVar_eq_sampleVar`): biased low by 6.7 % at N = 15.
    """
    n = len(xs)
    if n < 2:
        raise ValueError("need at least two samples")
    m = sum(xs) / n
    return sum((x - m) ** 2 for x in xs) / (n - 1)


def mean_confidence_interval(xs: Sequence[float], delta: float = 0.05) -> Tuple[float, float, float]:
    """Chebyshev interval for the mean: valid without any distributional assumption.

    Returns `(mean, half_width, half_width_normal)`.  The Chebyshev half width is
    `sqrt(var / (N * delta))`, which is exactly the `t` for which
    `CMT.Estimator.mean_concentration` gives failure probability `delta`; the second value is
    the (weaker, asymptotic) normal-approximation half width `1.96 * sqrt(var / N)` for
    reference.
    """
    n = len(xs)
    m = sum(xs) / n
    v = sample_variance(xs)
    return m, math.sqrt(v / (n * delta)), 1.96 * math.sqrt(v / n)


def samples_for_confidence(variance: float, tolerance: float, delta: float = 0.05) -> int:
    """`N >= v / (delta * t**2)` — `CMT.Estimator.samples_for_confidence`."""
    return math.ceil(variance / (delta * tolerance ** 2))


def paired_ratio_bootstrap(
    sparse: Sequence[float], dense: Sequence[float], resamples: int = 10000, seed: int = 0
) -> Tuple[float, float, float]:
    """Bootstrap confidence interval for the variance ratio from *paired* samples.

    The notebooks report a bare quotient of two `np.var` values obtained from two independent,
    unseeded draws; two archived runs of the identical 8-qubit configuration give 2.27x and
    1.08x (`CMT.Impl.archived_ratio_runs_inconsistent`).  Pairing the draws (same seed, same
    parameter vector for both circuits) and bootstrapping the ratio gives an interval that can
    be compared with 1.
    """
    if len(sparse) != len(dense):
        raise ValueError("paired samples must have equal length")
    rng = random.Random(seed)
    n = len(sparse)
    point = sample_variance(sparse) / sample_variance(dense)
    ratios = []
    for _ in range(resamples):
        idx = [rng.randrange(n) for _ in range(n)]
        s = [sparse[i] for i in idx]
        d = [dense[i] for i in idx]
        try:
            ratios.append(sample_variance(s) / sample_variance(d))
        except ZeroDivisionError:
            continue
    ratios.sort()
    lo = ratios[int(0.025 * len(ratios))]
    hi = ratios[min(len(ratios) - 1, int(0.975 * len(ratios)))]
    return point, lo, hi


# ----------------------------------------------------------------------------------------------
# 5. The two experiments, under the corrected protocol (need PennyLane)
# ----------------------------------------------------------------------------------------------

def _build_circuit(n_qubits, edges, layers, p, pad_channels, device_name="default.mixed"):
    """The ansatz of Eqs. (11)-(13) with a *matched* per-layer noise budget.

    `pad_channels` extra depolarizing channels are spread over the qubits in each layer, so that
    a sparse and a dense circuit receive the same number of channels per layer
    (`CMT.NoiseBudget.padded_channels_eq`).
    """
    import pennylane as qml  # lazy import

    dev = qml.device(device_name, wires=n_qubits)

    @qml.qnode(dev, diff_method="parameter-shift")
    def circuit(params, x):
        for q in range(n_qubits):
            qml.RY(x[q], wires=q)
        for layer in range(layers):
            for (a, b) in edges:
                qml.CZ(wires=[a, b])
                qml.DepolarizingChannel(p, wires=a)
                qml.DepolarizingChannel(p, wires=b)
            for q in range(n_qubits):
                qml.RX(params[layer, q, 0], wires=q)
                qml.RY(params[layer, q, 1], wires=q)
                qml.RZ(params[layer, q, 2], wires=q)
                qml.DepolarizingChannel(p, wires=q)
            for i in range(pad_channels):
                qml.DepolarizingChannel(p, wires=i % n_qubits)
        return qml.expval(qml.PauliZ(0))

    return circuit


def gradient_variance_experiment(
    n_qubits: int,
    edges_sparse: Sequence[Tuple[int, int]],
    layers: int = 4,
    p: float = 0.05,
    n_samples: int = 500,
    seed: int = 0,
):
    """Paired gradient-variance benchmark under the corrected protocol.

    Differences from the notebooks:

      * the sparse topology is the *data-derived* one passed in (the notebooks use
        `hea_edges[:20%]`, which is a star at qubit 0 and, from n = 10 on, connected —
        `CMT.Impl.finrank_cmtDLA_impl_ge`);
      * the noise budget is matched by padding (`CMT.NoiseBudget.padded_channels_eq`);
      * the variance is averaged over *all* parameters, not one component;
      * the same parameter draws are used for both circuits (paired design), the seed is fixed,
        and a bootstrap confidence interval for the ratio is returned.
    """
    import numpy as np  # lazy import
    import pennylane as qml  # noqa: F401  (used by _build_circuit)

    edges_dense = [(i, j) for i in range(n_qubits) for j in range(i + 1, n_qubits)]
    plan = matched_noise_plan(n_qubits, len(edges_dense), len(edges_sparse))

    dense = _build_circuit(n_qubits, edges_dense, layers, p, 0)
    sparse = _build_circuit(n_qubits, edges_sparse, layers, p, plan["padding_channels_per_layer"])

    rng = np.random.default_rng(seed)
    x = rng.uniform(0, np.pi, size=n_qubits)

    var_dense, var_sparse = [], []
    for _ in range(n_samples):
        params = rng.uniform(0, 2 * np.pi, size=(layers, n_qubits, 3))
        gd = qml.grad(dense)(params, x)
        gs = qml.grad(sparse)(params, x)
        var_dense.append(float(np.mean(np.square(gd))))
        var_sparse.append(float(np.mean(np.square(gs))))

    point, lo, hi = paired_ratio_bootstrap(var_sparse, var_dense)
    return {
        "noise_plan": plan,
        "dense_variance": sample_variance(var_dense),
        "sparse_variance": sample_variance(var_sparse),
        "ratio": point,
        "ratio_ci95": (lo, hi),
        "dense_mean_ci": mean_confidence_interval(var_dense),
        "sparse_mean_ci": mean_confidence_interval(var_sparse),
    }


def training_experiment(*_args, **_kwargs):
    """Controlled training protocol (specification).

    The archived training runs cannot support the convergence claims: they use 10-20 training
    images, no test split, one seed, a different optimizer and learning rate from the ones
    stated in the manuscript, and compare *percentage loss reductions* from different starting
    losses (`CMT.Impl.table3_speedup_is_ratio_of_reductions`).  A protocol that would support
    them:

      * one data split (train / validation / test) shared by every method;
      * one optimizer, learning rate and epoch budget for every method;
      * >= 5 seeds; report mean +/- std of the *final test* loss and accuracy, not of the
        percentage reduction;
      * identical initialisation scheme except where the method prescribes one (BEINIT);
      * report epochs-to-target-loss if a convergence-speed claim is made.

    This function is intentionally left unimplemented: the choice of dataset split and budget is
    an experimental design decision, not a mathematical one.
    """
    raise NotImplementedError(training_experiment.__doc__)


# ----------------------------------------------------------------------------------------------
# Self-test on the example that is proved in Lean
# ----------------------------------------------------------------------------------------------

def _self_test() -> None:
    # The data of `CMT.Corr.sBlock`: features 0,1 are copies, features 2,3 are copies,
    # and the two groups are uncorrelated.
    data = [
        [1.0, 1.0, 1.0, 1.0],
        [0.0, 0.0, 1.0, 1.0],
        [1.0, 1.0, 0.0, 0.0],
        [0.0, 0.0, 0.0, 0.0],
    ]
    cov = covariance_matrix(data)
    assert abs(cov[0][1] - 0.25) < 1e-12, cov
    assert abs(cov[2][3] - 0.25) < 1e-12, cov
    assert abs(cov[0][2]) < 1e-12, cov
    print("covariance matrix of the worked example:")
    for row in cov:
        print("   ", ["%.3f" % v for v in row])

    edges, labels = capacitated_topology(4, cov, budget=2, threshold=0.1)
    assert sorted(edges) == [(0, 1), (2, 3)], edges
    assert cluster_sizes(labels) == {labels[0]: 2, labels[2]: 2}, labels
    bound = dla_bound(labels)
    assert bound == 2 * 2 * 4 ** 2 == 64, bound
    assert bound < dense_dla_lower_bound(4) == 255
    print("extracted edges       :", edges)
    print("cluster sizes         :", sorted(cluster_sizes(labels).values()))
    print("DLA bound (corrected) :", bound, "  vs  dense >=", dense_dla_lower_bound(4))
    print("   [Lean: CMT.Corr.finrank_cmtDLA_blockData_le]")

    # The uncentred statistic of the notebooks ranks the constant pair highest.
    rank_data = [[1.0, 1.0, 0.0, 0.0], [1.0, 1.0, 1.0, 1.0]]
    uncentred = [
        [sum(row[j] * row[k] for row in rank_data) / len(rank_data) for k in range(4)]
        for j in range(4)
    ]
    rcov = covariance_matrix(rank_data)
    assert uncentred[0][1] > uncentred[2][3]
    assert rcov[0][1] < rcov[2][3]
    print("uncentred ranks (0,1) above (2,3): %.3f > %.3f" % (uncentred[0][1], uncentred[2][3]))
    print("covariance  ranks (2,3) above (0,1): %.3f > %.3f" % (rcov[2][3], rcov[0][1]))
    print("   [Lean: CMT.Corr.cooc_ranking_differs_from_cov]")

    # Star topology of the notebooks at n = 8, and the noise plan that would match the budgets.
    plan = matched_noise_plan(8, 28, 5)
    assert plan["dense_channels_per_layer"] == 64
    assert plan["sparse_channels_per_layer"] == 18
    assert plan["sparse_channels_after_padding"] == 64
    print("n = 8 noise budget    :", plan)
    print("   [Lean: CMT.NoiseBudget.channels_eight, padded_channels_eq]")

    # Sample size needed to resolve a 20 % effect on a quantity with unit relative variance.
    need = samples_for_confidence(variance=1.0, tolerance=0.2, delta=0.05)
    print("Chebyshev sample size for a 20 % two-sided error at 95 % confidence:", need)
    print("   [Lean: CMT.Estimator.samples_for_confidence]  (the notebooks use 15-50)")

    print("\nall self-tests passed")


if __name__ == "__main__":
    _self_test()

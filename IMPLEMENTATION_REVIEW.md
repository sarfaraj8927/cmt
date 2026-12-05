# Is the implementation scientifically right or wrong?

This report answers the question asked in this round:

> Check whether this implementation is right or wrong from a scientific perspective.  If it does
> not match the refined mathematics but is itself mathematically correct and scientifically
> sound, treat the implementation as correct and align the manuscript to it.  Where the
> implementation lacks mathematical or scientific rigour, implement that part correctly.

Every component of the shipped code was therefore classified into one of three verdicts.

| Verdict | Meaning | What was done |
| --- | --- | --- |
| **A — sound, but different from the manuscript** | The code is mathematically correct and measures a well-defined quantity; it just is not the quantity the manuscript describes. | The statement that the code *does* support is written down and proved in Lean; the manuscript should be aligned to it. |
| **B — not rigorous** | The code (or the inference drawn from it) is not mathematically or statistically sound. | A correct implementation is provided: proved in Lean, and mirrored in runnable Python in `verification/corrected_pipeline.py`. |
| **C — correct as is** | Nothing to change. | — |

Everything marked **[Lean]** below is a machine-checked theorem in this repository (no `sorry`,
standard axioms only).  `VERIFICATION.md` contains the underlying audit of what the notebooks
do; this document is the verdict and the repair.

---

## 0. Summary table

| # | Component | Verdict | Where |
| --- | --- | --- | --- |
| 1 | Ansatz structure (RY encoding, CZ per active edge, RX/RY/RZ layer), `default.mixed` + parameter-shift, depolarizing channel | **C** | — |
| 2 | Experiment 1 arithmetic (τ = 0.3580, 24/120 edges, 80 % sparsity) | **C** | — |
| 3 | Layerwise freezing in `sota-2`, JAX/Optax loops, `vmap`, 64-bit | **C** | — |
| 4 | "CMT" topology = first 20 % of the lexicographic edge list | **A** (a well-defined sparse ansatz — but a star at qubit 0, and *not* data-derived) | §1 |
| 5 | The DLA of the topology that was actually simulated | **A** — a real reduction at `n = 4, 6, 8`, none from `n = 10` on | §1 |
| 6 | Noise attached per gate ⇒ dense circuit gets 3.5× more channels | **A** — measures the gate-count mechanism (corrected Lemma 4.2), not the algebraic one | §2 |
| 7 | Co-occurrence matrix = uncentred second moment of sigmoid-squashed data | **B** — not a correlation, and the ranking it induces is the wrong one | §3 |
| 8 | Thresholding with no control on the cluster sizes | **B** — the hypothesis of the corrected Lemma 4.1 is never established | §4 |
| 9 | Variance from 15–50 draws of a single gradient component, `ddof = 0`, no error bars, unpaired, unseeded | **B** — the estimator cannot resolve the reported effects | §5 |
| 10 | "4.6× faster convergence" as a quotient of percentage loss reductions; no test split; one seed | **B** — the inference is not supported by the data | §6 |

**Bottom line.**  The simulation code is a correct simulation.  What it simulates is a
*fixed sparse ansatz with an unmatched noise budget*, and what it measures is the gate-count
mechanism; both are mathematically sound, and §1–§2 give the theorems that describe them
exactly, so the manuscript can be aligned to them.  Four components (§3–§6) are not sound as
they stand, and corrected implementations are supplied.

---

## 1. The topology that is simulated (verdict A)

`hea_edges[:max(1, int(0.20 * len(hea_edges)))]` is the lexicographic prefix of the complete
edge list: the five-edge star `0-1, …, 0-5` at `n = 8` (**[Lean]** `CMT.Impl.cmtEdges_eight`),
with qubits 6 and 7 unentangled (**[Lean]** `CMT.Impl.qubits_six_seven_isolated`).  It is not
derived from the data.  It is, however, a perfectly well-defined sparse ansatz, and at the sizes
that were simulated it has a genuinely smaller Dynamical Lie Algebra than the dense one.

To state that precisely, the cluster bound of the corrected Lemma 4.1 had to be sharpened: the
old bound `2·(n+1)·4^b` is numerically *vacuous* at `n = 8` (`2·9·4⁶ = 73728 > 4⁸ − 1`).  The
sharpened form counts clusters instead:

* **[Lean]** `CMT.finrank_cmtDLA_le_sum_blocks` — `dim_ℝ g_CMT ≤ 2 · Σ_clusters 4^{|cluster|}`;
* **[Lean]** `CMT.finrank_cmtDLA_le_of_block_count` — with `K` clusters of at most `b` qubits,
  `dim_ℝ g_CMT ≤ 2·K·4^b`.

Applied to the topologies that were run:

| `n` | simulated topology | DLA bound **[Lean]** | dense DLA |
| --- | --- | --- | --- |
| 4 | `{(0,1)}` | `≤ 64` (`finrank_cmtDLA_impl_four_le`) | `≥ 255` |
| 6 | star on `{0,1,2,3}` | `≤ 1024` (`finrank_cmtDLA_impl_six_le`) | `≥ 4095` |
| 8 | star on `{0,…,5}` | `≤ 16384` (`finrank_cmtDLA_impl_eight_le`) | `≥ 65535` |
| ≥ 10 | connected | `= 4ⁿ − 1` (`finrank_cmtDLA_impl_ge`) | `= 4ⁿ − 1` |

**Statement for the manuscript.**  *At the register sizes simulated, the sparsified ansatz has a
strictly smaller dynamical Lie algebra than the hardware-efficient one, by a factor of at least
three at `n = 8` (`CMT.Impl.impl_dla_reduction_eight`).  The reduction is a consequence of the
cluster structure, and it disappears as soon as the entangling graph becomes connected: for
every connected topology the algebra is the full `su(2ⁿ)` (`CMT.finrank_cmtDLA_ge_of_backwardConnected`).*
The asymptotic claim ("polynomial instead of exponential scaling") is *not* supported by this
family and should be replaced by the conditional claim of §4.

---

## 2. The noise budget (verdict A)

Noise is attached per gate, so a layer costs `2|E| + n` channels
(**[Lean]** `CMT.NoiseBudget.channels`): `64` for the dense circuit at `n = 8` against `18` for
the sparse one (**[Lean]** `channels_eight`), and `8` against `6` on the measured qubit.

This is not an error — it is the mechanism of the corrected Lemma 4.2 — but it means the
experiment compares gate counts, not structures:

* **[Lean]** `CMT.NoiseBudget.survival_factor_split` — the dense survival factor is the sparse
  one times `(1−p)^{2(|E₂|−|E₁|)L}`, a function of the *edge counts alone*;
* **[Lean]** `CMT.NoiseBudget.impl_eight_ratio_unbounded` — with `64` against `18` channels per
  layer, the ratio of the two contraction bounds exceeds any prescribed factor at sufficiently
  large depth.  This is the shape of the advantage the experiments report, and it holds for
  *any* pair of topologies with 28 and 5 edges.

**Statement for the manuscript.**  *Sparsification reduces the number of noisy two-qubit gates
per layer from `2|E_HEA| + n` to `2|E_CMT| + n`; the resulting gain in the contraction bound is
a multiplicative gain in usable depth (`CMT.contraction_depth_gain`) whose ratio grows without
bound with the depth (`CMT.contraction_ratio_unbounded`).  It is not immunity to noise-induced
barren plateaus: the bound remains exponential in `n` at linear depth
(`CMT.contraction_bound_exponential`).*

If the algebraic mechanism is to be tested separately, the budgets must be matched;
`CMT.NoiseBudget.padded_channels_eq` and `matched_noise_plan` in the Python file do that
(at `n = 8`: 46 padding channels per layer).

---

## 3. The co-occurrence matrix (verdict B — corrected here)

`C = sigmoid(X).T @ sigmoid(X) / M` is an **uncentred** second moment of data that were already
in `[0,1]`; **[Lean]** `CMT.Impl.cooc_sigmoid_sub_rankOne_abs_le` shows every entry is within
`1/32` of the rank-one matrix `m_j·m_k` of feature means.  Thresholding it ranks pairs by joint
brightness.

**What was implemented correctly** (`CMT.Corr`, and `covariance_matrix` / `pearson_matrix` in
`verification/corrected_pipeline.py`):

* **[Lean]** `CMT.Corr.cov_eq_cooc_sub_mean_mul` — the covariance is exactly `C − m mᵀ`:
  centring removes precisely the rank-one artefact.  This identifies the one line to change.
* **[Lean]** `CMT.Corr.cooc_ranking_differs_from_cov` — the change is not cosmetic.  On explicit
  data the uncentred matrix ranks a pair of *constant* (perfectly uninformative) pixels above a
  pair of perfectly correlated ones, and the covariance ranks them the other way round.  The
  pipeline as written can select exactly the wrong edges.
* **[Lean]** `CMT.Corr.cov_affine`, `CMT.Corr.threshold_scale_invariant` — the corrected
  statistic is covariant under a per-feature affine renormalisation, so the extracted edge set
  does not depend on the arbitrary scaling of the pixel values.  The sigmoid squashing has no
  such invariance and should be dropped.

---

## 4. Thresholding without a cluster-size guarantee (verdict B — corrected here)

The corrected Lemma 4.1 needs bounded *cluster size*.  Percentile thresholding provides no such
bound, and for the matrix the notebooks compute the thresholded graph is a connected star, whose
algebra is the whole of `su(2ⁿ)` (**[Lean]** `CMT.Impl.finrank_cmtDLA_cooc_ge`).  So no
DLA bound is available for the 16-qubit graph of Experiment 1 either.

**What was implemented correctly** — a capacity-constrained greedy extractor
(`RequestProject/Clustering.lean`; `capacitated_topology` in the Python file).  Candidate edges
are processed by decreasing correlation; an edge is kept when its endpoints already share a
cluster, or when merging their clusters stays within the budget `b`.

* **[Lean]** `CMT.Cluster.cluster_sizeLe` — every cluster it returns has at most `b` qubits;
* **[Lean]** `CMT.Cluster.finrank_cmtDLA_accepted_le` — hence `dim_ℝ g_CMT ≤ 2·(n+1)·4^b`,
  *linear in `n`* for constant `b`, and `≤ 2·K·4^b` with `K` the number of clusters
  (`finrank_cmtDLA_accepted_le_count`);
* **[Lean]** `CMT.Cluster.gradient_variance_lower_bound_accepted` — plugged into the corrected
  Theorem 4.1, the extracted topology carries the explicit bound
  `δ[∂L] ≥ C_min / (2·(n+1)·4^b)`;
* **[Lean]** `CMT.Cluster.accepted_of_step` — the extractor is not vacuous: an edge is dropped
  only when keeping it would exceed the budget.
* **[Lean]** `CMT.Corr.finrank_cmtDLA_blockData_le` — a worked end-to-end example: for data with
  two independent feature pairs the corrected pipeline returns two clusters of two qubits and
  the bound `dim ≤ 64`, against `≥ 255` for a chain.  The same example is checked numerically by
  the self-test of `verification/corrected_pipeline.py`.

**Statement for the manuscript.**  *Extract the topology with a cluster budget `b` and report
the cluster sizes.  Then the ansatz satisfies `dim g_CMT ≤ 2·K·4^b` and
`δ[∂L] ≥ C_min/(2·(n+1)·4^b)`.  The price is explicit: correlations between qubits in different
clusters are not representable.*

---

## 5. The variance estimator (verdict B — corrected here)

Each tabulated variance is `np.var` of **one** gradient component over 15–50 unseeded draws.

* **[Lean]** `CMT.Estimator.naiveVar_eq_sampleVar` — `np.var` (`ddof = 0`) is the unbiased
  estimator times `(N−1)/N`: biased low by 6.7 % at `N = 15`.  The bias cancels in a ratio taken
  at equal `N`, but not in the absolute numbers of Table 2.
* **[Lean]** `CMT.Estimator.sampleVar_unbiased` — the `ddof = 1` estimator is unbiased for
  i.i.d. samples; this is what should be reported.
* **[Lean]** `CMT.Estimator.mean_concentration`, `samples_for_confidence` — the error bar and
  the sample size: `P(|X̄ − m| ≥ t) ≤ v/(N t²)`, so `N ≥ v/(δ t²)` draws are needed for a
  two-sided error `t` at confidence `1 − δ`.  Resolving a 20 % effect at 95 % confidence takes
  `≈ 500` draws for a unit-relative-variance quantity — an order of magnitude more than was
  used, which is consistent with the two archived runs of the identical 8-qubit configuration
  giving `2.27×` and `1.08×` (**[Lean]** `CMT.Impl.archived_ratio_runs_inconsistent`).

`verification/corrected_pipeline.py` implements the corrected estimator: `ddof = 1`, averaging
over *all* parameters, a paired design (the same parameter draws feed both circuits), a fixed
seed, and a bootstrap confidence interval for the ratio (`paired_ratio_bootstrap`).

---

## 6. The convergence comparison (verdict B — protocol specified, not run)

The archived training runs use 10–20 images, no test split, one seed, and an optimizer and
register size different from the ones stated (`n = 4` + SGD `η = 0.15`, versus `n = 16` + Adam
`η = 0.05` in Table 3).  "4.6× faster convergence" is the quotient of two percentage loss
reductions measured from different starting losses (**[Lean]**
`CMT.Impl.table3_speedup_is_ratio_of_reductions`), and on the archived numbers BEINIT reaches a
lower final loss than CMT-QNN while the layerwise baseline reaches the lowest of all.

This is a design problem, not a mathematical one, so the repair is a protocol rather than a
theorem; it is written out in `training_experiment` in `verification/corrected_pipeline.py`:
one shared train/validation/test split, one optimizer and epoch budget for all methods, ≥ 5
seeds, and comparison of *final test* loss and accuracy (plus epochs-to-target if a speed claim
is made) rather than of percentage reductions.

---

## 7. What to change in the manuscript

1. **Section 4.1 (Lemma 4.1).**  Replace the bounded-degree hypothesis by bounded cluster size,
   and state the bound as `2·K·4^b` (`CMT.finrank_cmtDLA_le_of_block_count`), noting that any
   connected topology gives the full `4ⁿ − 1`.
2. **Section 4.2 (Theorem 4.1, Corollary 4.1).**  Use the corrected statements
   (`CMT.gradient_variance_poly_lower_bound`, `CMT.shots_poly_of_block_topology`), with the
   nonnegativity of the projections `C_j` stated as a hypothesis.
3. **Section 4.4 (Lemma 4.2).**  State the depth gain and the unbounded bound-ratio
   (`CMT.contraction_depth_gain`, `CMT.contraction_ratio_unbounded`) instead of immunity.
4. **Section 5.1 (Experiment 1).**  Use the centred correlation and the capacity-constrained
   extractor; report the cluster sizes, `K` and `b`, and the resulting DLA bound next to the
   sparsity.
5. **Section 5.2–5.3 (Experiment 2).**  Either (i) keep the current runs and describe them for
   what they are — a fixed sparse ansatz at unmatched noise budget, exhibiting the gate-count
   mechanism, with the `n = 4, 6, 8` DLA reductions of §1 — or (ii) re-run with the data-derived
   topology and a matched budget.  In both cases report `ddof = 1` variances averaged over all
   parameters, with paired seeds and confidence intervals, and drop the "35×" and the
   "exponential-to-polynomial" claims, neither of which any archived output supports.
6. **Section 5.4 (Experiment 3).**  State the register size and optimizer actually used, or
   re-run at the stated setting, and compare final test losses under the protocol of §6.

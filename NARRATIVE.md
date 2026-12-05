# What problem is this work solving, what is the method, and what do the results say?

This file is the connecting narrative: **problem → method → evidence → what the evidence points
to**. It asserts nothing new. Every theorem cited is proved without `sorry` in
`RequestProject/*.lean` (index in `RequestProject/Main.lean`); every number cited is a measurement
recorded in `RESULTS.md` with its raw JSON in `results/`. Where the two disagree with the original
internal draft (`CMT.pdf`), the disagreement is stated rather than smoothed over.

**Scope note.** This is an *internal* document, written for the people who worked on the draft; it
is not the paper and its comparisons with the draft are not part of any scientific narrative. The
paper is `manuscript/cmt-qnn.tex`, and it refers to no unpublished document of ours: there, each
negative result is stated against the structural proxy as it appears in the *published*
literature — sparsity and gate count as descriptors of hardware-efficient design, the
inability of a global algebra bound to be finite-depth, graph-local and readout-specific, against
the known cost-function dependence of
barren plateaus, and the absence of noise immunity against the noise-induced barren plateau
result — with the citation given in each case.

---

## 1. The problem

### 1.1 The problem as the original draft posed it

*Noise-induced barren plateaus*: in a noisy variational circuit the gradient of the loss
concentrates exponentially in the qubit number `n`, so training needs exponentially many shots. The
draft proposed **correlation-mapped topologies (CMT)**: extract an entangling graph from the data
(co-occurrence matrix, threshold at the 80th percentile), and claimed

1. the extracted graph has bounded degree, and bounded degree ⇒ the dynamical Lie algebra (DLA)
   is polynomial in `n` (Lemma 4.1);
2. hence the gradient variance is polynomially lower-bounded (Theorem 4.1) and the shot cost is
   polynomial (Corollary 4.1);
3. hence *immunity* to noise-induced barren plateaus (Lemma 4.2);
4. empirically up to 35× larger gradient variance and 4.6× faster convergence.

Formal checking of step 1 killed the chain at its first link. A **path** (degree 2, as sparse as a
connected graph can be) already generates the whole of `su(2ⁿ)`: `CMT.pathE_degree_le_two` together
with `CMT.finrank_cmtDLA_path_ge` (dimension `≥ 4ⁿ − 1`) and `CMT.dim_not_polynomially_bounded`.
More generally *any connected* topology gives the full algebra
(`CMT.Conn.finrank_cmtDLA_ge_of_connected`) — and the draft's own extracted graph is connected
(`CMT.Impl.finrank_cmtDLA_cooc_ge`). So "80 % sparsity" and "bounded degree" certify nothing at all
about trainability. Steps 2–4 inherited the failure, and the empirical claims were separately
confounded (unmatched gate/noise budgets, one gradient component, 15–50 samples, no error bars:
`VERIFICATION.md`).

### 1.2 The problem as it must be posed to be answerable

The failure of the original argument does not make the underlying question uninteresting; it makes
it precise. The problem this project actually solves is:

> **Which structural property of an entangling topology certifies that gradients do not vanish —
> a property that (a) can be *proved* to imply a variance lower bound, (b) can be *guaranteed by
> construction* by a data-driven extractor, and (c) actually *predicts* measured gradient variance
> in controlled experiments — and what does enforcing it cost?**

That splits into four questions, and the rest of the project is organised around them:

| | question |
|---|---|
| **Q1** | What is the right structural quantity? (Degree is wrong; is global DLA dimension right?) |
| **Q2** | Can a data-derived extractor be made to satisfy the hypothesis *by construction*? |
| **Q3** | Does the predicted advantage survive an experiment in which nothing else varies? |
| **Q4** | What is the price — in expressivity, in accuracy, in depth? |

---

## 2. The method

**(a) Formal theory (Lean 4 + Mathlib, `RequestProject/`).** Statements are proved, not asserted,
so a hypothesis cannot silently go missing. The chain that replaces the draft's:

* **Clusters, not degree.** If every entangling edge lies inside a cluster of at most `b` qubits,
  then `dim g ≤ 2·Σ_c 4^{|c|} ≤ 2·K·4^b` (`CMT.finrank_cmtDLA_le_sum_blocks`,
  `CMT.finrank_cmtDLA_le_of_block_count`). Sharp: one cluster holding all qubits gives `4ⁿ − 1`
  (`CMT.dla_cluster_dichotomy`).
* **Variance and shots.** From the Eq. (25) decomposition with nonnegative projections `≥ Cmin`
  (an assumption the draft used implicitly and which is *necessary*,
  `CMT.variance_sum_needs_nonneg`): `δ[∂L] ≥ Cmin/(2·(n+1)·4^b)`
  (`CMT.gradient_variance_poly_lower_bound`) and a polynomial shot count
  (`CMT.shots_poly_of_block_topology`) — the derivation run in the correct direction.
* **Observable awareness (the causal cone).** The global algebra cannot distinguish two topologies
  with equal `dim g`, which the data demand. After `L` layers the evolved observable lives inside
  the depth-`L` ball around its support (`CMT.Cone.suppIn_of_coneReach`), giving
  `δ[∂L] ≥ Cmin/(2·4^{|ball|})` (`CMT.Cone.gradient_variance_cone_lower_bound`) and, combined with
  clusters, `δ[∂L] ≥ Cmin/(2·Σ_c 4^{|ball ∩ c|})` (`CMT.Cone.gradient_variance_coneBlock_lower_bound`)
  — this last quantity is exactly the predictor tested in Experiment 6.
* **Exact zeros.** A parameter whose generator sits outside the cone has gradient *identically* 0
  in every state at every parameter value, hence sample variance exactly 0
  (`CMT.Cone.heisGrad_eq_zero_of_coneReach`, `CMT.Cone.sampleVar_heisGrad_eq_zero`).
* **The best case, and its price.** If every edge stays inside a cluster and the observable sits
  inside one cluster, the cone never leaves that cluster at any depth, so
  `δ[∂L] ≥ Cmin/(2·4^b)` — independent of `n` *and* of `L`
  (`CMT.Cone.gradient_variance_cluster_uniform`, `CMT.Cone.shots_const_of_cluster_cone`). Bridging
  clusters destroys this: on a connected topology the cone is the whole register by depth `n − |A|`
  (`CMT.Cone.ball_eq_univ_of_connected`), and one bridge per boundary restores the full `4ⁿ − 1`
  (`CMT.Conn.cut_edges_restore_full_algebra`).
* **Noise, honestly.** Immunity is unavailable — the bound stays exponential in `n` at linear depth
  (`CMT.contraction_bound_exponential`). What sparsity buys is a multiplicative depth gain and an
  unboundedly growing ratio of bounds (`CMT.contraction_depth_gain`,
  `CMT.contraction_ratio_unbounded`).

**(b) An extractor that satisfies the hypothesis by construction (`pennylane_cmt/topology.py`).**
Centred Pearson correlation instead of the uncentred sigmoid co-occurrence — centring removes
exactly the rank-one brightness term, and the uncentred statistic provably ranks pairs wrongly
(`CMT.Corr.cov_eq_cooc_sub_mean_mul`, `CMT.Corr.cooc_ranking_differs_from_cov`) — followed by a
*capacity-constrained* merge: edges by decreasing correlation, kept only while the merged cluster
stays within budget `b`. Every cluster then has `≤ b` qubits by construction
(`CMT.Cluster.cluster_sizeLe`), so the theorems above apply to the graph the algorithm outputs
(`CMT.Cluster.finrank_cmtDLA_accepted_le`).

**(c) A controlled measurement protocol (`pennylane_cmt/`).** Matched depolarizing budgets
(a layer costs `2|E| + n` channels: 64 vs 18 at `n = 8`, `CMT.NoiseBudget.channels_eight`),
variance averaged over all `3nL` parameters with `ddof = 1` (`CMT.Estimator.sampleVar_unbiased`),
paired draws, bootstrap 95 % intervals, and the sample size the effect actually needs
(≈ 500, not 15–50, `CMT.Estimator.samples_for_confidence`). Exact DLA dimensions are computed by
Lie closure, so the theory's quantity is measured, not proxied.

---

## 3. The empirical results in one page

(Full tables, protocols and reproduction commands in `RESULTS.md`.)

1. **Exp 1, extraction, n = 16.** Capacity-constrained (b = 2): 8 edges, eight clusters of 2,
   **proved `dim g ≤ 256`** against `4¹⁶ − 1`. Percentile thresholding: 24 edges, "80 % sparse",
   but connected → the bound is *vacuous*.
2. **Exp 2, sparse vs dense, matched budgets.** Variance ratio 2.82 / 3.74 / 2.35 at n = 4/6/8, all
   intervals excluding 1 — but **no growth in n**. Unmatched: 5.87 / 15.90 / 28.17, i.e. the
   headline factors are mostly gate count, not algebra.
3. **Exp 3, noise sweep (n = 6, matched).** Ratio *decreases* monotonically, 4.65 at p = 0 down to
   2.56 at p = 0.10. No critical threshold.
4. **Exp 4, training at n = 4.** Both ansätze at the majority-class rate; inconclusive.
5. **Exp 5, iso-resource (same n, |E|, L, parameters, channels; only clusters differ).** The
   smallest algebra always has the largest variance; log–log slope −1.11 at n = 6, L = 4. **But**
   path and star have *identical* `dim g` and differ by 4.2–7.3×, and at L = 2 path and mixed give
   numerically identical gradients despite algebras differing by 3–11×.
6. **Exp 6, scaling to n = 14 (72 configurations, 2 observables).** The **cone** dimension orders
   the measured variances correctly in **316/316** comparisons; the **global** dimension in
   **55.4 %**. Off-cone parameters: largest observed variance **3.2e-29** (machine zero). The
   matching/star ratio at `Z₀`, L = 4 grows 1.34 → 17.31 over n = 4…14 (×1.66 per two qubits); for
   `Z_{n−1}` it is flat (×1.01). Slope of `log Var` on `log dim_cone` is −0.19, not −1.
7. **Exp 7, learning at n = 8 on full splits.** Every configuration beats majority and beats
   logistic regression on the same features (PneumoniaMNIST: 0.858–0.862 vs 0.645). Product ansatz
   0.833 → any entangled topology 0.858+, and **`b = 2` already captures all of the entangling
   gain** while keeping variance 5.6× the dense one. Adding bridges destroys the global bound
   (60 → 65535), costs 5× in variance, buys no accuracy.

---

## 4. What those results point to — the answers

**Q1 — the right structural quantity is the algebra inside the causal cone of the measured
observable, not the degree and not the global DLA dimension.**
This is the central finding, and it is the one the two lines of evidence agree on. Theory: the
degree criterion is refuted outright (`CMT.finrank_cmtDLA_path_ge`), and the global-DLA bound is
provably blind to where the observable sits, whereas the cone bound is not
(`CMT.Cone.cone_bound_robust_to_far_edges`). Experiment: the cone predictor orders 316/316 pairs
correctly and the global predictor 55 % — barely better than a coin — and moving the observable
from `Z₀` to `Z_{n−1}` *reverses* the ranking of topologies, which the global quantity cannot even
express. The exact-zero theorem and the machine-zero measurement (3.2e-29) are the same statement
seen from two sides.
*Consequence for the paper's claim:* the deliverable is a **design rule** — place the entangling
structure so that the algebra generated inside the observable's cone stays small — not the original
sparsity heuristic.

**Q2 — yes: a data-driven extractor can carry a non-vacuous certificate, but only if it is
capacity-constrained.** Thresholding a correlation matrix at a percentile gives a connected graph
whose certificate is worthless (Exp 1, and `CMT.Impl.finrank_cmtDLA_cooc_ge`). The capacity-
constrained variant yields `dim g ≤ 256` at n = 16 by a theorem, and its clusters are pixel pairs
that are grid-adjacent — so the constraint is compatible with the structure the data actually have.
This is what makes the guarantee usable rather than decorative.

**Q3 — the advantage is real, statistically resolved, and grows with n, but only under conditions
the original claims did not state.** Under matched budgets against the dense ansatz it is 2.3–3.7×
and *flat* in n (Exp 2): three points, no asymptotic separation. Under iso-resource comparison with
the observable at a cone-favourable position it grows ×1.66 per two qubits up to 17× at n = 14
(Exp 6); with the observable at the far end it is flat. So the honest claim is *conditional
separation*: the advantage exists relative to the observable and the depth, and the size of the
effect is set by the cone, not by the sparsity percentage. Two further corrections: the effect is
**eroded** by noise, not induced by it (Exp 3), so "immunity to noise-induced barren plateaus"
should not be claimed; and the ordering is right while the *rate* is not `1/dim` (slope −0.19), so
the variance theorems should be presented as valid but loose lower bounds — at these depths the
circuits are nowhere near the 2-design regime their hypotheses assume.

**Q4 — the price of the guarantee is small on these tasks, and it is paid in a sharp, discrete
way.** Expressivity: on BreastMNIST and PneumoniaMNIST the whole family from `b = 2` to dense spans
1.7–2.8 accuracy points while the gradient variance spans a factor of 14, and `b = 2` already
captures the product-to-entangled gain (Exp 7) — so on these tasks the constraint is close to free,
which is a statement about these tasks and not a general one. Depth: if the observable sits inside
a cluster the guarantee is uniform in both `n` and `L`
(`CMT.Cone.gradient_variance_cluster_uniform`) — the strongest form available. Connectivity: there
is **no intermediate regime** at the level of the global algebra — one bridge per cluster boundary
restores the full `4ⁿ − 1` (`CMT.Conn.cut_edges_restore_full_algebra`), and the measurement agrees
(variance falls 5× for no accuracy). Bridges are affordable only when they can be kept outside the
observable's cone.

### The single-paragraph answer

*The problem* is to identify a structural property of a variational circuit's entangling topology
that provably prevents gradient vanishing, that a data-driven extractor can guarantee, and that
predicts measured gradients. *The original answer* — sparsity/bounded degree — is false, provably:
a degree-2 chain already generates all of `su(2ⁿ)`. *The corrected answer*, and what all the
evidence points to, is that the controlling quantity is the dimension of the algebra generated
**inside the causal cone of the measured observable**: it is what the proofs can bound (uniformly
in `n` and `L` when clusters contain the observable), it is what a capacity-constrained extractor
can guarantee by construction, it is what orders 316/316 measured configurations correctly where
the global dimension manages 55 %, and it is what makes the advantage grow with `n` (×1.66 per two
qubits) when the observable is placed favourably and vanish when it is not. The cost of enforcing
it was not measurable beyond the product/entangled gap on the two datasets tested, and the effect
is eroded rather than created by noise — so the contribution is an **observable-aware topology
design rule with a machine-checked certificate**, not noise-induced-barren-plateau immunity.

---

## 5. What is *not* established (kept deliberately in view)

* The variance theorems assume the Eq. (25) decomposition and 2-design-like behaviour; the
  measured exponent (−0.19 vs −1) shows that hypothesis does not hold at these depths. The bounds
  remain valid, and loose.
* Equal cone dimension does **not** determine the variance (path vs star differ by up to 7.3× at
  equal global dimension; the projections depend on the observable's position).
* No asymptotic separation is established against the dense ansatz at matched budget: 2.3–3.7×,
  flat over n = 4, 6, 8. The growing separation (Exp 6) is between *iso-resource* topologies.
* Accuracy claims are limited to two MedMNIST binary tasks at n = 8 with a linear head and three
  seeds; nothing here supports a general expressivity-is-free claim.
* All experiments are simulations (`default.mixed` / statevector) with depolarizing or
  amplitude-damping noise; no hardware run is included.

## 6. Where to look

| | |
|---|---|
| Proofs | `RequestProject/*.lean`, index and one-line summaries in `RequestProject/Main.lean` |
| Repaired theory in prose | `REPORT.md` §8 |
| Audit of the original draft's code and numbers | `VERIFICATION.md`, `IMPLEMENTATION_REVIEW.md` |
| Measurements | `RESULTS.md`, raw JSON in `results/` |
| Paper built on the above | `manuscript/cmt-qnn-revised.tex` / `.pdf` |

import Mathlib
import RequestProject.Weyl
import RequestProject.Reach
import RequestProject.DLA
import RequestProject.Blocks
import RequestProject.Noise
import RequestProject.Sampling
import RequestProject.Corrected
import RequestProject.Implementation
import RequestProject.Cooccurrence
import RequestProject.BlockCount
import RequestProject.Clustering
import RequestProject.Correlation
import RequestProject.NoiseBudget
import RequestProject.Estimator
import RequestProject.Cone
import RequestProject.ConeBlocks
import RequestProject.Connectivity
import RequestProject.OutOfCone
import RequestProject.ClusterCone
import RequestProject.DegreeDiameter
import RequestProject.Heisenberg
import RequestProject.ConeDesign

/-!
# Verification of the theoretical analysis of the CMT-QNN manuscript

This project checks, in Lean, the theoretical claims of the manuscript *"Mitigating
Noise-Induced Barren Plateaus in Quantum Neural Networks via Correlation-Mapped Topology"*.
See `REPORT.md` for a prose summary.  The formal results are:

* `CMT.pathE_degree_le_two` — the path topology has maximum degree `2`, so it satisfies the
  manuscript's bounded-degree hypothesis `d_max ∈ O(1)`.
* `CMT.finrank_cmtDLA_path_ge` — nevertheless its Dynamical Lie Algebra has dimension at least
  `4 ^ n - 1`, i.e. it is the whole of `su(2ⁿ)`.  This **refutes Lemma 4.1 / Eq. (17)**.
* `CMT.finrank_cmtDLA_ge_of_path_subset`, `CMT.finrank_cmtDLA_complete_ge` — any topology
  containing a chain, in particular the all-to-all HEA topology of Eq. (15), has an
  exponentially large DLA.
* `CMT.dim_not_polynomially_bounded` — no polynomial dominates that dimension, so the
  polynomial DLA bound on which Theorem 4.1 rests fails for bounded-degree topologies.
* `CMT.finrank_cmtDLA_le_of_blocks`, `CMT.finrank_cmtDLA_edgeless_le` — the corrected
  criterion: a polynomial DLA bound follows from a decomposition of the topology into
  bounded-size clusters, not from bounded degree.
* `CMT.contraction_bound_exponential` — the manuscript's own noise bound stays exponential in
  `n` at linear depth for every positive effective noise rate.
* `CMT.variance_sum_lower_bound`, `CMT.variance_sum_needs_nonneg` — the variance-sum step of
  Theorem 4.1 needs the (unstated) nonnegativity of the projections `C_j`.
* `CMT.shots_bound_monotone_in_variance`, `CMT.shots_poly_of_gradient_lower_bound` — the
  derivation of Corollary 4.1 runs the wrong way; the corrected polynomial shot count is proved.

## The repaired theory (`RequestProject/Corrected.lean`)

* `CMT.finrank_cmtDLA_le_of_block_size`, `CMT.finrank_cmtDLA_cluster_le` — **corrected
  Lemma 4.1**: if the entangling graph splits into clusters of at most `b` qubits then
  `dim_ℝ g_CMT ≤ 2·(n+1)·4^b`, linear in `n` for constant `b`.
* `CMT.finrank_cmtDLA_cluster_self_ge`, `CMT.dla_cluster_dichotomy` — the criterion is sharp:
  one cluster containing every qubit already gives `4ⁿ - 1`.
* `CMT.gradient_variance_poly_lower_bound` — **corrected Theorem 4.1**: the explicit bound
  `δ[∂L] ≥ Cmin / (2·(n+1)·4^b)` from the Eq. (25) decomposition with nonnegative projections.
* `CMT.shots_le_of_variance_lower_bound`, `CMT.shots_poly_of_block_topology` — **corrected
  Corollary 4.1**: a polynomial shot count.
* `CMT.contraction_depth_gain`, `CMT.contraction_ratio_unbounded` — **corrected Lemma 4.2**:
  the quantified advantage of a lower effective noise rate (a multiplicative gain in usable
  depth and an unboundedly growing ratio of bounds), which is what sparsification buys.

## Audit of the implementation (`RequestProject/Implementation.lean`, `Cooccurrence.lean`)

See `VERIFICATION.md` for the full audit of the notebooks.

* `CMT.finrank_cmtDLA_ge_of_backwardConnected` — *any* connected topology, whatever its degree
  or edge count, has DLA dimension at least `4 ^ n - 1`.
* `CMT.Impl.cmt_eq_hea_two`, `CMT.Impl.cmtEdges_eight`, `CMT.Impl.qubits_six_seven_isolated` —
  the topologies actually simulated: identical to the dense ansatz at `n = 2`, and a five-edge
  star leaving two qubits unentangled at `n = 8`.
* `CMT.Impl.finrank_cmtDLA_impl_ge`, `CMT.Impl.impl_block_size_ge` — for `n ≥ 10` the
  implemented "80% sparse" topology is connected, so its DLA is the full `4ⁿ - 1` and no
  cluster decomposition has blocks smaller than `n`.
* `CMT.Impl.cooc_sigmoid_sub_rankOne_abs_le`, `CMT.Impl.finrank_cmtDLA_cooc_ge` — the
  co-occurrence matrix as computed is rank one up to `1/32`, and thresholding such a matrix
  yields a connected star unless features drop out entirely.

## Verdict on the implementation, and the corrected components

See `IMPLEMENTATION_REVIEW.md` for the component-by-component verdict (sound-but-different
versus not-rigorous) and `verification/corrected_pipeline.py` for the runnable counterpart of
the corrected algorithms.

* `CMT.finrank_cmtDLA_le_sum_blocks`, `CMT.finrank_cmtDLA_le_of_block_count`
  (`RequestProject/BlockCount.lean`) — the cluster bound sharpened to `2·K·4^b`, where `K` is
  the number of clusters; the earlier `2·(n+1)·4^b` is vacuous at `n = 8`.
* `CMT.Impl.finrank_cmtDLA_impl_four_le`, `finrank_cmtDLA_impl_six_le`,
  `finrank_cmtDLA_impl_eight_le`, `impl_dla_reduction_eight` — at the simulated sizes the
  implemented topology does reduce the DLA (`≤ 16384` versus `≥ 65535` at `n = 8`), although
  from `n = 10` on it does not.
* `CMT.Cluster.cluster`, `CMT.Cluster.cluster_sizeLe`,
  `CMT.Cluster.finrank_cmtDLA_accepted_le`, `CMT.Cluster.gradient_variance_lower_bound_accepted`,
  `CMT.Cluster.accepted_of_step` (`RequestProject/Clustering.lean`) — a capacity-constrained
  topology extractor whose clusters provably have at most `b` qubits, so that the corrected
  Lemma 4.1 and Theorem 4.1 apply to the graph it produces.
* `CMT.Corr.cov_eq_cooc_sub_mean_mul`, `CMT.Corr.cooc_ranking_differs_from_cov`,
  `CMT.Corr.cov_affine`, `CMT.Corr.threshold_scale_invariant`,
  `CMT.Corr.finrank_cmtDLA_blockData_le` (`RequestProject/Correlation.lean`) — centring removes
  exactly the rank-one brightness term, the uncentred statistic ranks pairs wrongly, the
  centred one is invariant under affine renormalisation, and a worked example with two
  independent feature pairs gives `dim ≤ 64` against `≥ 255`.
* `CMT.NoiseBudget.channels_eight`, `survival_factor_split`, `padded_channels_eq`,
  `impl_eight_ratio_unbounded` (`RequestProject/NoiseBudget.lean`) — the per-layer channel
  counts (`64` versus `18` at `n = 8`), the resulting confound, the padding that removes it,
  and the (gate-count) advantage the unmatched experiment does measure.
* `CMT.Estimator.naiveVar_eq_sampleVar`, `sampleVar_unbiased`, `mean_concentration`,
  `samples_for_confidence` (`RequestProject/Estimator.lean`) — the bias of `np.var`, the
  unbiasedness of the `ddof = 1` estimator, and the Chebyshev error bar and sample size the
  reported ratios require.

## The observable-aware theory (`RequestProject/Cone.lean`)

The bound of the corrected Theorem 4.1 sees only `dim g`, so it cannot distinguish two
topologies with equal algebras — which the experiments show it must.  The refinement is to
measure the algebra inside the causal cone of the observable.

* `CMT.Cone.suppIn_of_coneReach` — after `L` layers the Heisenberg-evolved observable is
  supported inside the ball of radius `L` around its support.
* `CMT.Cone.finrank_coneSpan_le`, `CMT.Cone.gradient_variance_cone_lower_bound` — the
  observable-aware bound `δ[∂L] ≥ Cmin / (2·4^|ball|)`.
* `CMT.Cone.path_variance_lower_bound_depth_only` — on the chain, whose algebra is the whole of
  `su(2ⁿ)`, the bound is `Cmin / (2·4^{L+1})`, independent of the qubit number.
* `CMT.Cone.coneReach_congr_of_agree`, `CMT.Cone.cone_bound_robust_to_far_edges` — edges outside
  the cone are invisible: the depth-conditionality of DLA-based design arguments, and the
  robustness of the cone bound to inter-cluster edges placed away from the observable.
* `CMT.Cone.card_ball_ge_of_growing`, `CMT.Cone.ball_eq_of_stable`, `CMT.Cone.path_card_ball_le`,
  `CMT.Cone.star_ball_one_eq_univ` — how fast the cone grows, and why the path and the star
  differ although their algebras do not.

## The common refinement of the cone and cluster bounds (`RequestProject/ConeBlocks.lean`)

* `CMT.Cone.coneBlock_of_coneReach` — for a cluster-respecting topology and an observable inside
  one cluster, the evolved observable stays inside the cone *and* inside that cluster.
* `CMT.Cone.finrank_coneBlockSpan_le`,
  `CMT.Cone.gradient_variance_coneBlock_lower_bound` — the resulting bound
  `δ[∂L] ≥ Cmin / (2·Σ_c 4^{|ball ∩ cluster c|})`: the clusters are counted only inside the
  causal cone.  This is precisely the predictor evaluated in the experiments.

## Connectivity without renumbering, and the cost of a cut budget
(`RequestProject/Connectivity.lean`)

* `CMT.Conn.reach_of_chainBuilt`, `CMT.Conn.finrank_cmtDLA_ge_of_chainBuilt` — every connected
  set of `s` qubits contributes the full `4^s − 1`, with no hypothesis on the numbering.
* `CMT.Conn.chainBuilt_univ_of_connected`, `CMT.Conn.finrank_cmtDLA_ge_of_connected` — the
  connectivity theorem, unconditional: the renumbering hypothesis of
  `finrank_cmtDLA_ge_of_backwardConnected` is discharged.
* `CMT.Conn.cut_edges_restore_full_algebra` — relaxing the cluster constraint to a cut budget of
  one bridge per cluster boundary restores the full `4ⁿ − 1`: there is no intermediate regime at
  the level of the algebra.

## Off-cone parameters have exactly zero gradient (`RequestProject/OutOfCone.lean`)

The experiments measure a gradient variance of machine zero for every parameter whose generator
sits outside the causal cone.  That is an exact statement, and it is proved here.

* `CMT.Cone.W_mul_comm_of_disjoint` — Pauli strings acting on disjoint qubit sets commute.
* `CMT.Cone.lie_smul_W_coneSpan_eq_zero`, `CMT.Cone.lie_W_coneReach_eq_zero` — a generator
  supported off the depth-`r` cone brackets to zero against the entire cone algebra, hence
  against every depth-`r` Heisenberg evolution of the observable.
* `CMT.Cone.heisGrad_eq_zero_of_suppOff`, `CMT.Cone.heisGrad_eq_zero_of_coneReach`,
  `CMT.Cone.sampleVar_heisGrad_eq_zero` — therefore the Heisenberg gradient
  `∂ = tr(ρ · i⁅G, O⁆)` of such a parameter is zero in every state and at every parameter value,
  and its sample variance over any number of draws is exactly `0`.
* `CMT.Cone.lie_W_ne_zero_of_symp_one` — the vanishing is a property of being off the cone, not
  of the model: an anticommuting generator has a nonzero commutator.

## Clustered topologies: a guarantee uniform in `n` *and* in the depth
(`RequestProject/ClusterCone.lean`)

* `CMT.Cone.ball_subset_cluster`, `CMT.Cone.card_ball_le_of_cluster` — if every entangling edge
  stays inside a cluster and the observable is supported inside one cluster, the causal cone
  never leaves that cluster, at any depth.
* `CMT.Cone.gradient_variance_cluster_uniform` — hence `δ[∂L] ≥ Cmin / (2·4^b)`, with no
  dependence on the qubit number and none on the circuit depth: the strongest form of the
  guarantee the cluster criterion buys, and `CMT.Cone.shots_const_of_cluster_cone` turns it into
  a shot count that is constant in both.
* `CMT.Cone.ball_eq_univ_of_connected`, `CMT.Cone.card_ball_eq_of_connected` — the contrast: on a
  connected topology the cone is the whole register by depth `n − |A|`, so the observable-aware
  bound degenerates to the global one.  This is the exact price of bridging clusters.

## Why a locality-based counting argument cannot bound the algebra
(`RequestProject/DegreeDiameter.lean`)

* `CMT.Cone.countingBound_le_poly` — the counting step (`∑_{k ≤ m} C(n,k)·3^k` Pauli strings
  supported on at most `m` qubits) really is polynomial in `n` for a fixed radius `m`.
* `CMT.Cone.countingBound_full` — but at the radius the argument itself dictates for a chain,
  `diam(G) + 1 = n`, that same sum equals `4 ^ n`: the counting step returns an exponential
  bound, consistent with `CMT.finrank_cmtDLA_path_ge`.
* `CMT.Cone.card_ball_le_of_maxDegLe`, `CMT.Cone.card_le_of_maxDegLe_of_ball_eq_univ`,
  `CMT.Cone.not_ball_eq_univ_of_maxDegLe` — a Moore-type bound: a graph of maximum degree at most
  `d` in which some qubit reaches all the others within `r` steps has at most `(d+1)^r` qubits.
  Bounded degree and bounded diameter are therefore incompatible for growing `n`, so the two
  hypotheses of the counting argument are never available together.
* `CMT.Cone.pathE_maxDegLe`, `CMT.Cone.path_ball_ne_univ`, `CMT.Cone.path_eccentricity_ge` — the
  chain is the extreme case: degree two, eccentricity `n − 1`.
-/

open scoped BigOperators
open scoped Real
open scoped Nat
open scoped Classical
open scoped Pointwise

set_option maxHeartbeats 8000000
set_option maxRecDepth 4000
set_option synthInstance.maxHeartbeats 20000
set_option synthInstance.maxSize 128

set_option relaxedAutoImplicit false
set_option autoImplicit false

set_option pp.fullNames true
set_option pp.structureInstances true
set_option pp.coercions.types true
set_option pp.funBinderTypes true
set_option pp.letVarTypes true
set_option pp.piBinderTypes true

set_option grind.warning false

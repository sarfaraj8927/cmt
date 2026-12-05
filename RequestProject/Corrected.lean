import RequestProject.Blocks
import RequestProject.Noise
import RequestProject.Sampling

/-!
# A repaired Section 4: statements of the CMT-QNN theory that *are* provable

`RequestProject/DLA.lean` shows that Lemma 4.1 of the manuscript, as stated (bounded maximum
degree ⇒ polynomially bounded DLA), is false.  This file records the corrected line of argument,
with complete proofs, so that the theory of Section 4 can be rebuilt on hypotheses that hold:

* **Corrected Lemma 4.1** (`CMT.finrank_cmtDLA_le_of_block_size`,
  `CMT.finrank_cmtDLA_cluster_le`): what bounds the DLA is not the degree but the *cluster size*.
  If the entangling graph decomposes into connected clusters of at most `b` qubits, then
  `dim_ℝ g_CMT ≤ 2 · (n+1) · 4^b`, which for `b ∈ O(1)` is *linear* in `n` (much stronger than
  the `O(n^{d_max})` claimed).  The cluster topology `clusterE b` is a concrete family realising
  this.
* **Corrected Theorem 4.1** (`CMT.gradient_variance_poly_lower_bound`): with the variance
  decomposition of Eq. (25) taken as a hypothesis, with the projections assumed nonnegative
  (the gap identified in `CMT.variance_sum_needs_nonneg`) and bounded below by `Cmin > 0`, the
  corrected Lemma 4.1 yields the explicit bound `δ[∂L] ≥ Cmin / (2·(n+1)·4^b)`, i.e. an
  inverse-linear-in-`n` lower bound.
* **Corrected Corollary 4.1** (`CMT.shots_le_of_variance_lower_bound`,
  `CMT.shots_poly_of_block_topology`): the shot count needed to resolve a gradient of size
  `g ≥ 1/A` at precision `ε = g/2` is at most `8·A²·log(2/δ)`; combined with the previous item
  this is polynomial in `n`.
* **Corrected Lemma 4.2** (`CMT.contraction_depth_gain`, `CMT.contraction_ratio_unbounded`):
  a smaller effective noise rate cannot remove the exponential decay
  (`CMT.contraction_bound_exponential`), but it does buy a *quantified* advantage: the depth at
  which a given contraction level is reached is multiplied by `log(1-q₂)/log(1-q₁) > 1`, and the
  ratio of the two bounds grows without bound in the depth.  This is the correct — and
  experimentally consistent — form of the "noise shielding" claim.
-/

open scoped BigOperators
open Matrix

namespace CMT

variable {n : ℕ}

/-! ## Corrected Lemma 4.1: cluster size, not degree, bounds the DLA -/

/-- The Pauli labels vanishing outside one block are at most `4 ^ (size of the block)` many. -/
lemma card_supported_in_block_le (B : Fin n → ℕ) (c : ℕ) :
    (Finset.univ.filter (fun p : PauliLabel n => ∀ j, B j ≠ c → p j = 0)).card
      ≤ 4 ^ (Finset.univ.filter (fun j => B j = c)).card := by
  classical
  set s : Finset (Fin n) := Finset.univ.filter (fun j => B j = c) with hs
  have hcard : Fintype.card ((↥s) → ZMod 2 × ZMod 2) = 4 ^ s.card := by
    rw [Fintype.card_fun]
    simp [Fintype.card_coe]
  rw [← hcard, ← Finset.card_univ]
  refine Finset.card_le_card_of_injOn (fun p => fun j : ↥s => p (j : Fin n))
    (fun _ _ => Finset.mem_univ _) ?_
  intro p hp q hq hpq
  simp only [Finset.mem_coe, Finset.mem_filter, Finset.mem_univ, true_and] at hp hq
  funext j
  by_cases hj : B j = c
  · exact congrFun hpq ⟨j, by simp [hs, hj]⟩
  · rw [hp j hj, hq j hj]

open Classical in
/-- The block-supported Pauli labels are at most `(n+1) · 4^b` many when every block has at most
`b` elements. -/
lemma card_blockSupported_le (B : Fin n → ℕ) (b : ℕ)
    (hB : ∀ c : ℕ, (Finset.univ.filter (fun j => B j = c)).card ≤ b) :
    (Finset.univ.filter (BlockSupported B)).card ≤ (n + 1) * 4 ^ b := by
  classical
  have hsub : (Finset.univ.filter (BlockSupported B)) ⊆
      insert (0 : PauliLabel n)
        ((Finset.univ.image B).biUnion
          (fun c => Finset.univ.filter (fun p : PauliLabel n => ∀ j, B j ≠ c → p j = 0))) := by
    intro p hp
    simp only [Finset.mem_filter, Finset.mem_univ, true_and] at hp
    obtain ⟨c, hc⟩ := hp
    by_cases hz : p = 0
    · simp [hz]
    · obtain ⟨j0, hj0⟩ : ∃ j, p j ≠ 0 := by
        by_contra hcon
        push_neg at hcon
        exact hz (funext hcon)
      refine Finset.mem_insert_of_mem (Finset.mem_biUnion.mpr ⟨B j0, ?_, ?_⟩)
      · exact Finset.mem_image.mpr ⟨j0, Finset.mem_univ _, rfl⟩
      · simp only [Finset.mem_filter, Finset.mem_univ, true_and]
        intro j hj
        by_contra hpj
        exact hj (by rw [hc j hpj, ← hc j0 hj0])
  refine le_trans (Finset.card_le_card hsub) ?_
  have h1 := Finset.card_insert_le (0 : PauliLabel n)
    ((Finset.univ.image B).biUnion
      (fun c => Finset.univ.filter (fun p : PauliLabel n => ∀ j, B j ≠ c → p j = 0)))
  have h2 : ((Finset.univ.image B).biUnion
      (fun c => Finset.univ.filter (fun p : PauliLabel n => ∀ j, B j ≠ c → p j = 0))).card
      ≤ n * 4 ^ b := by
    refine le_trans (Finset.card_biUnion_le) ?_
    have hbound : ∀ c ∈ Finset.univ.image B,
        (Finset.univ.filter (fun p : PauliLabel n => ∀ j, B j ≠ c → p j = 0)).card ≤ 4 ^ b := by
      intro c _
      exact le_trans (card_supported_in_block_le B c) (Nat.pow_le_pow_right (by norm_num) (hB c))
    refine le_trans (Finset.sum_le_sum hbound) ?_
    have : (Finset.univ.image B).card ≤ n := by
      refine le_trans (Finset.card_image_le) ?_
      simp
    simpa [Finset.sum_const, smul_eq_mul] using Nat.mul_le_mul_right (4 ^ b) this
  have h4 : 1 ≤ 4 ^ b := Nat.one_le_pow _ _ (by norm_num)
  have : (n + 1) * 4 ^ b = n * 4 ^ b + 4 ^ b := by ring
  omega

open Classical in
/-- **Corrected Lemma 4.1.**  If the entangling edges of the CMT topology all stay inside the
blocks of a partition of the qubits into clusters of size at most `b`, then the Dynamical Lie
Algebra has dimension at most `2·(n+1)·4^b`.  For `b ∈ O(1)` this is *linear* in the qubit
number, hence polynomial as the manuscript wants — the hypothesis that has to be imposed on the
data-derived graph is bounded cluster size, not bounded degree. -/
theorem finrank_cmtDLA_le_of_block_size (E : Fin n → Fin n → Prop) (B : Fin n → ℕ) (b : ℕ)
    (hE : ∀ j k, E j k → B j = B k)
    (hB : ∀ c : ℕ, (Finset.univ.filter (fun j => B j = c)).card ≤ b) :
    Module.finrank ℝ (cmtDLA E) ≤ 2 * ((n + 1) * 4 ^ b) := by
  refine le_trans (finrank_cmtDLA_le_of_blocks E B hE) ?_
  exact Nat.mul_le_mul_left 2 (card_blockSupported_le B b hB)

/-- The concrete cluster topology: qubits are grouped into consecutive blocks of `b` qubits and
`CZ` gates are allowed between any two distinct qubits of a common block. -/
def clusterE (b : ℕ) (j k : Fin n) : Prop := (j : ℕ) / b = (k : ℕ) / b ∧ j ≠ k

/-- Each cluster of `clusterE b` has at most `b` qubits. -/
lemma card_cluster_le (b : ℕ) (hb : 0 < b) (c : ℕ) :
    (Finset.univ.filter (fun j : Fin n => (j : ℕ) / b = c)).card ≤ b := by
  classical
  have : (Finset.univ.filter (fun j : Fin n => (j : ℕ) / b = c)).card
      ≤ (Finset.range b).card := by
    refine Finset.card_le_card_of_injOn (fun j => (j : ℕ) - b * c) ?_ ?_
    · intro j hj
      simp only [Finset.mem_coe, Finset.mem_filter, Finset.mem_univ, true_and] at hj
      have hdm := Nat.div_add_mod (j : ℕ) b
      have hmod := Nat.mod_lt (j : ℕ) hb
      rw [hj] at hdm
      simp only [Finset.coe_range, Set.mem_Iio]
      omega
    · intro j hj k hk hjk
      simp only [Finset.mem_coe, Finset.mem_filter, Finset.mem_univ, true_and] at hj hk
      have hdmj := Nat.div_add_mod (j : ℕ) b
      have hdmk := Nat.div_add_mod (k : ℕ) b
      have hmodj := Nat.mod_lt (j : ℕ) hb
      have hmodk := Nat.mod_lt (k : ℕ) hb
      rw [hj] at hdmj
      rw [hk] at hdmk
      simp only at hjk
      have : (j : ℕ) = (k : ℕ) := by omega
      exact Fin.ext this
  simpa using this

/-- **Corrected Lemma 4.1, concrete form.**  The DLA of the cluster topology with clusters of
`b` qubits has dimension at most `2·(n+1)·4^b`: linear in `n` for fixed cluster size. -/
theorem finrank_cmtDLA_cluster_le (b : ℕ) (hb : 0 < b) :
    Module.finrank ℝ (cmtDLA (clusterE (n := n) b)) ≤ 2 * ((n + 1) * 4 ^ b) :=
  finrank_cmtDLA_le_of_block_size _ (fun j => (j : ℕ) / b) b (fun _ _ h => h.1)
    (card_cluster_le b hb)

/-- **Sharpness of the corrected Lemma 4.1.**  With a single cluster containing all the qubits
(`b = n`) the cluster topology contains the nearest-neighbour chain, so its DLA is the whole of
`su(2ⁿ)`.  The factor `4^b` in `finrank_cmtDLA_cluster_le` is therefore genuinely needed: the
polynomial bound is bought by *cutting* the entangling graph into small pieces, and a topology
that keeps all qubits in one connected component gains nothing. -/
theorem finrank_cmtDLA_cluster_self_ge (n : ℕ) :
    4 ^ n - 1 ≤ Module.finrank ℝ (cmtDLA (clusterE (n := n) n)) := by
  refine finrank_cmtDLA_ge_of_path_subset _ (fun j k hjk => ?_)
  have hj : (j : ℕ) / n = 0 := Nat.div_eq_of_lt j.isLt
  have hk : (k : ℕ) / n = 0 := Nat.div_eq_of_lt k.isLt
  refine ⟨by rw [hj, hk], ?_⟩
  rcases hjk with h | h <;> (intro hcon; rw [hcon] at h; omega)

/-- **The dichotomy.**  For the CMT ansatz the DLA dimension is governed by the cluster
structure of the entangling graph: clusters of `b` qubits give a bound linear in `n`, while a
graph containing a spanning chain — of any degree, however sparse — gives the full `4ⁿ - 1`.
This replaces the manuscript's degree criterion by the correct one. -/
theorem dla_cluster_dichotomy (b : ℕ) (hb : 0 < b) :
    Module.finrank ℝ (cmtDLA (clusterE (n := n) b)) ≤ 2 * ((n + 1) * 4 ^ b) ∧
      4 ^ n - 1 ≤ Module.finrank ℝ (cmtDLA (pathE (n := n))) :=
  ⟨finrank_cmtDLA_cluster_le b hb, finrank_cmtDLA_path_ge n⟩

/-! ## Corrected Theorem 4.1: an explicit inverse-polynomial variance bound -/

open Classical in
/-- **Corrected Theorem 4.1.**  Assume the Lie-algebraic variance decomposition of Eq. (25),
`δ[∂L] = ∑_j C_j / dim(g_j)`, with (i) all projections nonnegative and at least `Cmin` — the
hypothesis missing from the manuscript, see `variance_sum_needs_nonneg` — and (ii) each
`dim(g_j)` positive and at most `dim(g_CMT)`.  If the topology decomposes into clusters of size
at most `b`, then
`δ[∂L] ≥ Cmin / (2·(n+1)·4^b)`,
an explicit `Ω(1/n)` bound for constant cluster size.  This is Eq. (20) with correct
hypotheses. -/
theorem gradient_variance_poly_lower_bound {ι : Type*} [Fintype ι] [Nonempty ι]
    (E : Fin n → Fin n → Prop) (B : Fin n → ℕ) (b : ℕ)
    (hE : ∀ j k, E j k → B j = B k)
    (hB : ∀ c : ℕ, (Finset.univ.filter (fun j => B j = c)).card ≤ b)
    (C d : ι → ℝ) (Cmin : ℝ) (variance : ℝ)
    (hvar : variance = ∑ i, C i / d i)
    (hCmin : ∀ i, Cmin ≤ C i) (hC : ∀ i, 0 ≤ C i)
    (hd : ∀ i, 0 < d i)
    (hdD : ∀ i, d i ≤ (Module.finrank ℝ (cmtDLA E) : ℝ)) :
    Cmin / (2 * ((n : ℝ) + 1) * 4 ^ b) ≤ variance := by
  classical
  obtain ⟨i0⟩ := ‹Nonempty ι›
  have hdim : Module.finrank ℝ (cmtDLA E) ≤ 2 * ((n + 1) * 4 ^ b) :=
    finrank_cmtDLA_le_of_block_size E B b hE hB
  have hdimR : (Module.finrank ℝ (cmtDLA E) : ℝ) ≤ 2 * ((n : ℝ) + 1) * 4 ^ b := by
    have := (Nat.cast_le (α := ℝ)).mpr hdim
    push_cast at this
    linarith
  have hD : ∀ i, d i ≤ 2 * ((n : ℝ) + 1) * 4 ^ b := fun i => le_trans (hdD i) hdimR
  have hstep : C i0 / (2 * ((n : ℝ) + 1) * 4 ^ b) ≤ ∑ i, C i / d i :=
    variance_sum_lower_bound C d _ hC hd hD i0
  have hpos : (0 : ℝ) < 2 * ((n : ℝ) + 1) * 4 ^ b := by positivity
  have hmono : Cmin / (2 * ((n : ℝ) + 1) * 4 ^ b) ≤ C i0 / (2 * ((n : ℝ) + 1) * 4 ^ b) := by
    gcongr
    exact hCmin i0
  rw [hvar]
  linarith

/-! ## Corrected Corollary 4.1: the shot count -/

/-- **Corrected Corollary 4.1.**  Resolving a gradient of magnitude `g ≥ 1/A` (`A > 0`) at
precision `ε = g/2`, for an observable of variance at most `1`, costs at most `8·A²·log(2/δ)`
shots.  With `A = 2·(n+1)·4^b / Cmin` from the corrected Theorem 4.1 this is polynomial — in
fact quadratic — in the qubit number. -/
theorem shots_le_of_variance_lower_bound (A g delta : ℝ) (hA : 0 < A) (hg : 1 / A ≤ g)
    (hlog : 0 ≤ Real.log (2 / delta)) :
    2 * 1 / (g / 2) ^ 2 * Real.log (2 / delta) ≤ 8 * A ^ 2 * Real.log (2 / delta) := by
  have hg0 : 0 < g := lt_of_lt_of_le (by positivity) hg
  have hinv : 1 / g ≤ A := by
    rw [div_le_iff₀ hg0]
    rw [div_le_iff₀ hA] at hg
    linarith
  have hsq : 1 / g ^ 2 ≤ A ^ 2 := by
    have h0 : 0 ≤ 1 / g := by positivity
    calc 1 / g ^ 2 = (1 / g) ^ 2 := by rw [div_pow, one_pow]
      _ ≤ A ^ 2 := pow_le_pow_left₀ h0 hinv 2
  have hcoef : 2 * 1 / (g / 2) ^ 2 ≤ 8 * A ^ 2 := by
    have hrw : 2 * 1 / (g / 2) ^ 2 = 8 * (1 / g ^ 2) := by field_simp; ring
    rw [hrw]; linarith
  exact mul_le_mul_of_nonneg_right hcoef hlog

/-- The two corrected results chained: under the hypotheses of `gradient_variance_poly_lower_bound`
the number of shots needed to resolve the gradient is bounded by a polynomial in `n`. -/
theorem shots_poly_of_block_topology (Cmin g delta : ℝ) (b : ℕ) (hCmin : 0 < Cmin)
    (hg : Cmin / (2 * ((n : ℝ) + 1) * 4 ^ b) ≤ g) (hlog : 0 ≤ Real.log (2 / delta)) :
    2 * 1 / (g / 2) ^ 2 * Real.log (2 / delta)
      ≤ 8 * (2 * ((n : ℝ) + 1) * 4 ^ b / Cmin) ^ 2 * Real.log (2 / delta) := by
  have hpos : (0 : ℝ) < 2 * ((n : ℝ) + 1) * 4 ^ b := by positivity
  have hA : 0 < 2 * ((n : ℝ) + 1) * 4 ^ b / Cmin := by positivity
  refine shots_le_of_variance_lower_bound _ g delta hA ?_ hlog
  refine le_trans (le_of_eq ?_) hg
  rw [one_div_div]

/-! ## Corrected Lemma 4.2: a quantified, not qualitative, noise advantage -/

/-- **Corrected Lemma 4.2 (depth gain).**  Let `q₁ < q₂` be the effective noise rates of the
sparse and the dense circuit.  The contraction level `(1-q₂)^L` reached by the dense circuit at
depth `L` is reached by the sparse circuit only at depth `L · log(1-q₂)/log(1-q₁)`, which is
strictly larger than `L`.  This is the precise form of "sparsification delays the contraction":
a multiplicative gain in usable depth, not immunity. -/
theorem contraction_depth_gain (q₁ q₂ : ℝ) (hq₁ : 0 < q₁) (h12 : q₁ < q₂) (hq₂ : q₂ < 1)
    (L : ℝ) (hL : 0 < L) :
    (1 - q₁) ^ (L * (Real.log (1 - q₂) / Real.log (1 - q₁))) = (1 - q₂) ^ L ∧
      L < L * (Real.log (1 - q₂) / Real.log (1 - q₁)) := by
  have hx0 : 0 < 1 - q₁ := by linarith
  have hx1 : 1 - q₁ < 1 := by linarith
  have hy0 : 0 < 1 - q₂ := by linarith
  have hy1 : 1 - q₂ < 1 - q₁ := by linarith
  have hlx : Real.log (1 - q₁) < 0 := Real.log_neg hx0 hx1
  have hly : Real.log (1 - q₂) < Real.log (1 - q₁) := by
    exact Real.log_lt_log hy0 hy1
  have hne : Real.log (1 - q₁) ≠ 0 := ne_of_lt hlx
  constructor
  · rw [Real.rpow_def_of_pos hx0, Real.rpow_def_of_pos hy0]
    congr 1
    field_simp
  · have hratio : 1 < Real.log (1 - q₂) / Real.log (1 - q₁) := by
      rw [lt_div_iff_of_neg hlx]
      linarith
    nlinarith

/-- **Corrected Lemma 4.2 (unbounded ratio).**  The ratio between the sparse and the dense
contraction bound grows without bound with the circuit depth: for every target factor `M` there
is a depth beyond which the sparse bound exceeds `M` times the dense one.  Together with
`contraction_bound_exponential` (the decay stays exponential in `n`) this is exactly what the
experiments show: a large but finite variance advantage, not the removal of the plateau. -/
theorem contraction_ratio_unbounded (q₁ q₂ : ℝ) (h12 : q₁ < q₂) (hq₂ : q₂ < 1)
    (M : ℝ) :
    ∃ L₀ : ℕ, ∀ L : ℕ, L₀ ≤ L → M * (1 - q₂) ^ L ≤ (1 - q₁) ^ L := by
  have hx0 : 0 < 1 - q₁ := by linarith
  have hy0 : 0 < 1 - q₂ := by linarith
  have hr : 1 < (1 - q₁) / (1 - q₂) := (one_lt_div hy0).mpr (by linarith)
  obtain ⟨L₀, hL₀⟩ :=
    (Filter.tendsto_atTop_atTop.mp (tendsto_pow_atTop_atTop_of_one_lt hr)) M
  refine ⟨L₀, fun L hL => ?_⟩
  have h := hL₀ L hL
  have hy : (0 : ℝ) < (1 - q₂) ^ L := pow_pos hy0 L
  rw [div_pow, le_div_iff₀ hy] at h
  linarith

end CMT

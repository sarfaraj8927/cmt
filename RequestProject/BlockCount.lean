import RequestProject.Corrected
import RequestProject.Implementation

/-!
# A sharper cluster bound, and what it gives for the topologies actually simulated

`CMT.finrank_cmtDLA_le_of_block_size` bounds the DLA of a clustered topology by
`2·(n+1)·4^b`, where the factor `n + 1` is a crude bound on the number of clusters.  For the
topologies that the notebooks actually simulate (one hub cluster plus a handful of isolated
qubits) that factor is far too lossy: it makes the bound *vacuous* at `n = 8`
(`2·9·4^6 = 73728 > 4^8 - 1`).

This file replaces it by the number `K` of distinct clusters
(`CMT.finrank_cmtDLA_le_of_block_count`, and the sharper
`CMT.finrank_cmtDLA_le_sum_blocks`, which sums `4^{|cluster|}` over the clusters), and applies
it to the implemented topologies:

* `CMT.Impl.finrank_cmtDLA_impl_four_le`, `finrank_cmtDLA_impl_six_le`,
  `finrank_cmtDLA_impl_eight_le` — at the sizes simulated (`n = 4, 6, 8`) the implemented
  topology *does* have a strictly smaller DLA than the dense ansatz;
* `CMT.Impl.impl_dla_reduction_eight` — quantified at `n = 8`: `≤ 16384` versus `≥ 65535`.

Together with `CMT.Impl.finrank_cmtDLA_impl_ge` (from `n = 10` on the implemented topology is
connected and its DLA is again the full `4ⁿ - 1`) this is the precise scientific status of the
implemented sparsification: a genuine constant-factor algebraic reduction at the sizes that were
run, which disappears asymptotically.
-/

open scoped BigOperators

namespace CMT

variable {n : ℕ}

/-- The block-supported Pauli labels, counted cluster by cluster: at most `4 ^ |cluster|` labels
are supported in a given cluster, and every block-supported label is supported in one of the
clusters that actually occur. -/
lemma card_blockSupported_le_sum (B : Fin n → ℕ) [DecidablePred (BlockSupported B)] (hn : 0 < n) :
    (Finset.univ.filter (BlockSupported B)).card
      ≤ ∑ c ∈ Finset.univ.image B, 4 ^ (Finset.univ.filter (fun j => B j = c)).card := by
  have hsub : (Finset.univ.filter (BlockSupported B)) ⊆
      (Finset.univ.image B).biUnion
        (fun c => Finset.univ.filter (fun p : PauliLabel n => ∀ j, B j ≠ c → p j = 0)) := by
    intro p hp
    simp only [Finset.mem_filter, Finset.mem_univ, true_and] at hp
    obtain ⟨c, hc⟩ := hp
    by_cases hz : p = 0
    · refine Finset.mem_biUnion.mpr
        ⟨B ⟨0, hn⟩, Finset.mem_image.mpr ⟨⟨0, hn⟩, Finset.mem_univ _, rfl⟩, ?_⟩
      simp [hz]
    · obtain ⟨j0, hj0⟩ : ∃ j, p j ≠ 0 := by
        by_contra hcon
        push_neg at hcon
        exact hz (funext hcon)
      refine Finset.mem_biUnion.mpr ⟨B j0, Finset.mem_image.mpr ⟨j0, Finset.mem_univ _, rfl⟩, ?_⟩
      simp only [Finset.mem_filter, Finset.mem_univ, true_and]
      intro j hj
      by_contra hpj
      exact hj (by rw [hc j hpj, ← hc j0 hj0])
  refine le_trans (Finset.card_le_card hsub) ?_
  refine le_trans (Finset.card_biUnion_le) ?_
  exact Finset.sum_le_sum fun c _ => card_supported_in_block_le B c

/-- **Sharpened corrected Lemma 4.1 (cluster-by-cluster form).**  If every entangling edge stays
inside a cluster of the partition `B`, then
`dim_ℝ g_CMT ≤ 2 · ∑_clusters 4^{|cluster|}`. -/
theorem finrank_cmtDLA_le_sum_blocks (E : Fin n → Fin n → Prop) (B : Fin n → ℕ)
    (hE : ∀ j k, E j k → B j = B k) (hn : 0 < n) :
    Module.finrank ℝ (cmtDLA E)
      ≤ 2 * ∑ c ∈ Finset.univ.image B, 4 ^ (Finset.univ.filter (fun j => B j = c)).card := by
  classical
  refine le_trans (finrank_cmtDLA_le_of_blocks E B hE) ?_
  refine Nat.mul_le_mul_left 2 ?_
  refine le_trans (le_of_eq ?_) (@card_blockSupported_le_sum n B (Classical.decPred _) hn)
  congr 1

/-- **Sharpened corrected Lemma 4.1 (cluster-count form).**  With `K` clusters of at most `b`
qubits each, `dim_ℝ g_CMT ≤ 2·K·4^b`.  Since a partition of `n` qubits into clusters of size at
most `b` has at least `n/b` clusters, this replaces the factor `n + 1` of
`finrank_cmtDLA_le_of_block_size` by the actual cluster count — the difference between a vacuous
and a useful bound at the sizes simulated in the notebooks. -/
theorem finrank_cmtDLA_le_of_block_count (E : Fin n → Fin n → Prop) (B : Fin n → ℕ) (K b : ℕ)
    (hE : ∀ j k, E j k → B j = B k)
    (hK : (Finset.univ.image B).card ≤ K)
    (hB : ∀ c : ℕ, (Finset.univ.filter (fun j => B j = c)).card ≤ b)
    (hn : 0 < n) :
    Module.finrank ℝ (cmtDLA E) ≤ 2 * (K * 4 ^ b) := by
  refine le_trans (finrank_cmtDLA_le_sum_blocks E B hE hn) ?_
  refine Nat.mul_le_mul_left 2 ?_
  calc ∑ c ∈ Finset.univ.image B, 4 ^ (Finset.univ.filter (fun j => B j = c)).card
      ≤ ∑ _c ∈ Finset.univ.image B, 4 ^ b :=
        Finset.sum_le_sum fun c _ => Nat.pow_le_pow_right (by norm_num) (hB c)
    _ = (Finset.univ.image B).card * 4 ^ b := by
        simp [Finset.sum_const, smul_eq_mul]
    _ ≤ K * 4 ^ b := Nat.mul_le_mul_right _ hK

namespace Impl

instance implE_decidable (n : ℕ) (j k : Fin n) : Decidable (implE n j k) :=
  inferInstanceAs (Decidable (((j : ℕ), (k : ℕ)) ∈ cmtEdges n ∨ ((k : ℕ), (j : ℕ)) ∈ cmtEdges n))

/-! ### The clusters of the implemented topologies

At `n = 4, 6, 8` the implemented edge list is a star centred at qubit `0` covering the qubits
`0, …, n - 3`, and the last two qubits are isolated.  The partition used below is therefore
"hub component" versus "the two isolated qubits". -/

/-- The two-cluster partition of the implemented topology: the hub component `{0, …, n-3}`
(label `0`) and the isolated pair `{n-2, n-1}` (label `1`). -/
def hubBlock (n : ℕ) : Fin n → ℕ := fun j => if (j : ℕ) + 2 < n then 0 else 1

lemma hubBlock_card_le {n b : ℕ} (hb : n ≤ b + 2) (hb2 : 2 ≤ b) (c : ℕ) :
    (Finset.univ.filter (fun j : Fin n => hubBlock n j = c)).card ≤ b := by
  by_cases hc0 : c = 0
  · subst hc0
    refine le_trans (Finset.card_le_card_of_injOn (f := fun j : Fin n => (j : ℕ))
      (t := Finset.range b) ?_ ?_) (by simp)
    · intro j hj
      simp only [Finset.coe_filter, Set.mem_setOf_eq, hubBlock] at hj
      have hj' : (j : ℕ) + 2 < n := by
        by_contra hcon
        simp [hcon] at hj
      simp only [Finset.coe_range, Set.mem_Iio]
      omega
    · intro j _ k _ h
      exact Fin.ext h
  · by_cases hc1 : c = 1
    · subst hc1
      refine le_trans (Finset.card_le_card_of_injOn (f := fun j : Fin n => (j : ℕ) + 2 - n)
        (t := Finset.range b) ?_ ?_) (by simp)
      · intro j hj
        simp only [Finset.coe_filter, Set.mem_setOf_eq, hubBlock] at hj
        have hj' : ¬ ((j : ℕ) + 2 < n) := by
          intro hcon
          simp [hcon] at hj
        simp only [Finset.coe_range, Set.mem_Iio]
        have := j.isLt
        omega
      · intro j hj k hk h
        simp only [Finset.coe_filter, Set.mem_setOf_eq, hubBlock] at hj hk
        have hj' : ¬ ((j : ℕ) + 2 < n) := by
          intro hcon
          simp [hcon] at hj
        have hk' : ¬ ((k : ℕ) + 2 < n) := by
          intro hcon
          simp [hcon] at hk
        simp only at h
        exact Fin.ext (by omega)
    · have hempty : (Finset.univ.filter (fun j : Fin n => hubBlock n j = c)) = ∅ := by
        refine Finset.filter_false_of_mem ?_
        intro j _
        simp only [hubBlock]
        split
        · exact fun h => hc0 h.symm
        · exact fun h => hc1 h.symm
      simp [hempty]

lemma hubBlock_image_card_le (n : ℕ) : (Finset.univ.image (hubBlock n)).card ≤ 2 := by
  have hsub : Finset.univ.image (hubBlock n) ⊆ ({0, 1} : Finset ℕ) := by
    intro c hc
    simp only [Finset.mem_image, Finset.mem_univ, true_and] at hc
    obtain ⟨j, rfl⟩ := hc
    simp only [hubBlock]
    split <;> simp
  exact le_trans (Finset.card_le_card hsub) (by simp)

/-- At `n = 4` the implemented edge `(0,1)` stays inside the hub cluster. -/
lemma implE_four_hub : ∀ j k, implE 4 j k → hubBlock 4 j = hubBlock 4 k := by decide

/-- At `n = 6` the three implemented edges stay inside the hub cluster `{0,1,2,3}`. -/
lemma implE_six_hub : ∀ j k, implE 6 j k → hubBlock 6 j = hubBlock 6 k := by decide

/-- At `n = 8` the five implemented edges stay inside the hub cluster `{0,…,5}`. -/
lemma implE_eight_hub : ∀ j k, implE 8 j k → hubBlock 8 j = hubBlock 8 k := by decide

/-- At `n = 4` the implemented topology has DLA dimension at most `64`, versus `≥ 255` for the
dense ansatz. -/
theorem finrank_cmtDLA_impl_four_le :
    Module.finrank ℝ (cmtDLA (implE 4)) ≤ 64 := by
  have := finrank_cmtDLA_le_of_block_count (implE 4) (hubBlock 4) 2 2 implE_four_hub
    (hubBlock_image_card_le 4) (hubBlock_card_le (by norm_num) (by norm_num)) (by norm_num)
  simpa using this

/-- At `n = 6` the implemented topology has DLA dimension at most `1024`, versus `≥ 4095` for
the dense ansatz. -/
theorem finrank_cmtDLA_impl_six_le :
    Module.finrank ℝ (cmtDLA (implE 6)) ≤ 1024 := by
  have := finrank_cmtDLA_le_of_block_count (implE 6) (hubBlock 6) 2 4 implE_six_hub
    (hubBlock_image_card_le 6) (hubBlock_card_le (by norm_num) (by norm_num)) (by norm_num)
  simpa using this

/-- At `n = 8` — the size of the two dedicated variance notebooks — the implemented topology has
DLA dimension at most `16384`, versus `≥ 65535` for the dense ansatz. -/
theorem finrank_cmtDLA_impl_eight_le :
    Module.finrank ℝ (cmtDLA (implE 8)) ≤ 16384 := by
  have := finrank_cmtDLA_le_of_block_count (implE 8) (hubBlock 8) 2 6 implE_eight_hub
    (hubBlock_image_card_le 8) (hubBlock_card_le (by norm_num) (by norm_num)) (by norm_num)
  simpa using this

/-- **The implemented sparsification is algebraically real at `n = 8`.**  The DLA of the
simulated "CMT" topology is at most `16384`, while a topology containing a chain — in particular
the dense HEA of the same run — has DLA dimension at least `4^8 - 1 = 65535`: a reduction by a
factor of at least three.  (Contrast `CMT.Impl.finrank_cmtDLA_impl_ge`: from `n = 10` on the
same construction gives no reduction at all.) -/
theorem impl_dla_reduction_eight :
    Module.finrank ℝ (cmtDLA (implE 8)) ≤ 16384 ∧
      4 ^ 8 - 1 ≤ Module.finrank ℝ (cmtDLA (pathE (n := 8))) ∧
      3 * 16384 < 4 ^ 8 - 1 :=
  ⟨finrank_cmtDLA_impl_eight_le, finrank_cmtDLA_path_ge 8, by norm_num⟩

end Impl

end CMT

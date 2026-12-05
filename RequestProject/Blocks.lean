import RequestProject.DLA

/-!
# What actually bounds the Dynamical Lie Algebra: block structure, not degree

The manuscript bounds the DLA by assuming a bounded *maximum degree* `d_max ∈ O(1)`.
`CMT.finrank_cmtDLA_path_ge` shows this is not sufficient.  The correct criterion is that the
entangling graph must decompose into small *clusters*: if the qubits carry a partition into
blocks such that every edge stays inside one block, then the DLA is contained in the span of
the Pauli strings supported inside a single block, and its dimension is bounded by twice the
number of such strings.  Blocks of bounded size therefore do give a polynomial bound
(`finrank_cmtDLA_le_of_blocks`, `finrank_cmtDLA_edgeless_le`); a connected graph — of any
degree — does not.
-/

open scoped BigOperators
open Matrix

namespace CMT

variable {n : ℕ}

variable {β : Type*}

/-- `p` is supported inside a single block of the partition described by `B`. -/
def BlockSupported (B : Fin n → β) (p : PauliLabel n) : Prop := ∃ c, ∀ j, p j ≠ 0 → B j = c

lemma BlockSupported.add {B : Fin n → β} {p q : PauliLabel n}
    (hp : BlockSupported B p) (hq : BlockSupported B q) (hpq : symp p q = 1) :
    BlockSupported B (p + q) := by
  obtain ⟨c, hc⟩ := hp
  obtain ⟨c', hc'⟩ := hq
  -- the supports must overlap, otherwise the two strings commute
  have hoverlap : ∃ j, p j ≠ 0 ∧ q j ≠ 0 := by
    by_contra hcon
    push_neg at hcon
    have : symp p q = 0 := by
      rw [symp]
      refine Finset.sum_eq_zero ?_
      intro j _
      by_cases hpj : p j = 0
      · rw [hpj]; simp
      · rw [hcon j hpj]; simp
    rw [this] at hpq
    exact absurd hpq (by decide +kernel)
  obtain ⟨j, hj, hj'⟩ := hoverlap
  have hcc : c = c' := by rw [← hc j hj, ← hc' j hj']
  refine ⟨c, fun k hk => ?_⟩
  by_cases hpk : p k = 0
  · have : q k ≠ 0 := by
      intro h
      exact hk (by simp [Pi.add_apply, hpk, h])
    rw [hcc]
    exact hc' k this
  · exact hc k hpk

open Classical in
/-- The Pauli strings supported inside a single block, together with their `i`-multiples. -/
noncomputable def blockFinset (B : Fin n → β) : Finset (Op n) :=
  ((Finset.univ.filter (BlockSupported B)).image W) ∪
    ((Finset.univ.filter (BlockSupported B)).image (fun p => Complex.I • W p))

open Classical in
/-- The real span of the block-supported Pauli strings. -/
noncomputable def blockSpan (B : Fin n → β) : Submodule ℝ (Op n) :=
  Submodule.span ℝ (blockFinset B : Set (Op n))

open Classical in
lemma W_mem_blockSpan {B : Fin n → β} {p : PauliLabel n} (hp : BlockSupported B p) :
    W p ∈ blockSpan B := by
  refine Submodule.subset_span ?_
  simp only [blockFinset, Finset.coe_union, Set.mem_union, Finset.coe_image,
    Finset.coe_filter, Set.mem_image]
  exact Or.inl ⟨p, by simpa using hp, rfl⟩

open Classical in
lemma I_smul_W_mem_blockSpan {B : Fin n → β} {p : PauliLabel n} (hp : BlockSupported B p) :
    Complex.I • W p ∈ blockSpan B := by
  refine Submodule.subset_span ?_
  simp only [blockFinset, Finset.coe_union, Set.mem_union, Finset.coe_image,
    Finset.coe_filter, Set.mem_image]
  exact Or.inr ⟨p, by simpa using hp, rfl⟩

open Classical in
lemma smul_W_mem_blockSpan {B : Fin n → β} {p : PauliLabel n} (hp : BlockSupported B p)
    (z : ℂ) : z • W p ∈ blockSpan B :=
  complex_smul_mem z _ _ (W_mem_blockSpan hp) (I_smul_W_mem_blockSpan hp)

open Classical in
/-- The span of the block-supported Pauli strings is closed under the commutator. -/
lemma blockSpan_lie_mem (B : Fin n → β) {x y : Op n}
    (hx : x ∈ blockSpan B) (hy : y ∈ blockSpan B) : ⁅x, y⁆ ∈ blockSpan B := by
  -- first reduce to generators in the `x` slot
  have hgen : ∀ p : PauliLabel n, BlockSupported B p → ∀ c : ℂ, ∀ z ∈ blockSpan B,
      ⁅c • W p, z⁆ ∈ blockSpan B := by
    intro p hp c z hz
    refine Submodule.span_induction ?_ ?_ ?_ ?_ hz
    · intro w hw
      simp only [blockFinset, Finset.coe_union, Set.mem_union, Finset.coe_image,
        Finset.coe_filter, Set.mem_image, Finset.mem_univ, true_and] at hw
      obtain ⟨q, hq, rfl⟩ | ⟨q, hq, rfl⟩ := hw
      · by_cases hs : symp p q = 1
        · rw [show W q = (1 : ℂ) • W q by rw [one_smul], lie_smul_W]
          exact smul_W_mem_blockSpan (hp.add hq hs) _
        · have hs0 : symp p q = 0 := by
            by_contra hc
            exact hs (zmod_two_ne_zero hc)
          rw [show W q = (1 : ℂ) • W q by rw [one_smul],
            lie_smul_W_of_symp_zero c 1 hs0]
          exact Submodule.zero_mem _
      · by_cases hs : symp p q = 1
        · rw [lie_smul_W]
          exact smul_W_mem_blockSpan (hp.add hq hs) _
        · have hs0 : symp p q = 0 := by
            by_contra hc
            exact hs (zmod_two_ne_zero hc)
          rw [lie_smul_W_of_symp_zero c Complex.I hs0]
          exact Submodule.zero_mem _
    · simp only [lie_zero]
      exact Submodule.zero_mem (blockSpan B)
    · intro w1 w2 _ _ h1 h2
      rw [lie_add]
      exact Submodule.add_mem _ h1 h2
    · intro a w _ h
      rw [lie_smul]
      exact Submodule.smul_mem _ a h
  refine Submodule.span_induction ?_ ?_ ?_ ?_ hx
  · intro w hw
    simp only [blockFinset, Finset.coe_union, Set.mem_union, Finset.coe_image,
      Finset.coe_filter, Set.mem_image, Finset.mem_univ, true_and] at hw
    obtain ⟨q, hq, rfl⟩ | ⟨q, hq, rfl⟩ := hw
    · rw [show W q = (1 : ℂ) • W q by rw [one_smul]]
      exact hgen q hq 1 y hy
    · exact hgen q hq Complex.I y hy
  · simp only [zero_lie]
    exact Submodule.zero_mem (blockSpan B)
  · intro w1 w2 _ _ h1 h2
    rw [add_lie]
    exact Submodule.add_mem _ h1 h2
  · intro a w _ h
    rw [smul_lie]
    exact Submodule.smul_mem _ a h

open Classical in
/-- The block span, as a Lie subalgebra. -/
noncomputable def blockLie (B : Fin n → β) : LieSubalgebra ℝ (Op n) where
  __ := blockSpan B
  lie_mem' := blockSpan_lie_mem B

open Classical in
/-- **The corrected form of the DLA bound.** If every entangling edge stays inside a block of
the partition `B`, the Dynamical Lie Algebra is contained in the span of the Pauli strings
supported inside a single block, so its dimension is at most twice the number of such
strings. -/
theorem finrank_cmtDLA_le_of_blocks (E : Fin n → Fin n → Prop) (B : Fin n → β)
    (hE : ∀ j k, E j k → B j = B k) :
    Module.finrank ℝ (cmtDLA E) ≤ 2 * (Finset.univ.filter (BlockSupported B)).card := by
  have hsub : cmtDLA E ≤ blockLie B := by
    rw [cmtDLA, LieSubalgebra.lieSpan_le]
    rintro A (⟨j, rfl⟩ | ⟨j, rfl⟩ | ⟨j, rfl⟩ | ⟨j, k, hjk, rfl⟩)
    · exact smul_W_mem_blockSpan ⟨B j, fun i hi => by
        by_cases h : i = j
        · rw [h]
        · exact absurd (sq_apply_ne h 1 0) hi⟩ _
    · rw [pauliY, smul_smul]
      exact smul_W_mem_blockSpan ⟨B j, fun i hi => by
        by_cases h : i = j
        · rw [h]
        · exact absurd (sq_apply_ne h 1 1) hi⟩ _
    · exact smul_W_mem_blockSpan ⟨B j, fun i hi => by
        by_cases h : i = j
        · rw [h]
        · exact absurd (sq_apply_ne h 0 1) hi⟩ _
    · rw [pauliZ_mul_pauliZ]
      refine smul_W_mem_blockSpan ⟨B j, fun i hi => ?_⟩ _
      by_cases h : i = j
      · rw [h]
      · by_cases h' : i = k
        · rw [h', hE j k hjk]
        · exact absurd (by simp [sq_apply_ne h, sq_apply_ne h'] : (sq j 0 1 + sq k 0 1) i = 0) hi
  have hmono : Module.finrank ℝ (cmtDLA E) ≤ Module.finrank ℝ (blockSpan B) :=
    Submodule.finrank_mono (t := blockSpan B) hsub
  have hcard : Module.finrank ℝ (blockSpan B) ≤ (blockFinset B).card := by
    have := finrank_span_le_card (R := ℝ) ((blockFinset B : Finset (Op n)) : Set (Op n))
    simpa [blockSpan] using this
  have hcard2 : (blockFinset B).card ≤ 2 * (Finset.univ.filter (BlockSupported B)).card := by
    refine le_trans (Finset.card_union_le _ _) ?_
    have h1 := Finset.card_image_le (s := Finset.univ.filter (BlockSupported B)) (f := W)
    have h2 := Finset.card_image_le (s := Finset.univ.filter (BlockSupported B))
      (f := fun p : PauliLabel n => Complex.I • W p)
    omega
  omega

open Classical in
/-- With no entangling gates at all the DLA is only `O(n)`-dimensional: the single-qubit
generators alone do give a polynomially bounded Lie algebra. -/
theorem finrank_cmtDLA_edgeless_le (n : ℕ) :
    Module.finrank ℝ (cmtDLA (fun _ _ : Fin n => False)) ≤ 2 * (4 * n + 1) := by
  refine le_trans (finrank_cmtDLA_le_of_blocks _ (fun j => j) (fun j k h => absurd h not_false)) ?_
  have hsubset : (Finset.univ.filter (BlockSupported (fun j : Fin n => j)))
      ⊆ insert (0 : PauliLabel n)
        (Finset.univ.image (fun x : Fin n × (ZMod 2 × ZMod 2) => (Pi.single x.1 x.2 : PauliLabel n))) := by
    intro p hp
    simp only [Finset.mem_filter, Finset.mem_univ, true_and] at hp
    obtain ⟨c, hc⟩ := hp
    by_cases hz : p = 0
    · simp [hz]
    · refine Finset.mem_insert_of_mem ?_
      refine Finset.mem_image.mpr ⟨(c, p c), Finset.mem_univ _, ?_⟩
      funext j
      by_cases hj : j = c
      · subst hj; simp
      · rw [Pi.single_eq_of_ne hj]
        by_contra hne
        exact hj (hc j (Ne.symm hne))
  refine le_trans (Nat.mul_le_mul_left 2 (Finset.card_le_card hsubset)) ?_
  have h1 : (insert (0 : PauliLabel n)
      (Finset.univ.image (fun x : Fin n × (ZMod 2 × ZMod 2) => (Pi.single x.1 x.2 : PauliLabel n)))).card
      ≤ 4 * n + 1 := by
    refine le_trans (Finset.card_insert_le _ _) ?_
    have := Finset.card_image_le (s := (Finset.univ : Finset (Fin n × (ZMod 2 × ZMod 2))))
      (f := fun x : Fin n × (ZMod 2 × ZMod 2) => (Pi.single x.1 x.2 : PauliLabel n))
    have hc : (Finset.univ : Finset (Fin n × (ZMod 2 × ZMod 2))).card = 4 * n := by
      simp [Finset.card_univ, Fintype.card_prod, mul_comm]
    omega
  omega

end CMT

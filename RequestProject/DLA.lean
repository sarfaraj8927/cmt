import RequestProject.Reach

/-!
# The Dynamical Lie Algebra of the CMT-QNN ansatz

We realise the CMT-QNN generator set

  `{i X_j, i Y_j, i Z_j : j} ∪ {i Z_j Z_k : (j,k) ∈ E_A}`

as concrete matrices and define its Dynamical Lie Algebra `cmtDLA E` as the real Lie subalgebra
they generate inside the matrix algebra (this is exactly Definition 4.1 of the manuscript).

The main result contradicts the manuscript's Lemma 4.1: for the *path* topology, whose maximum
degree is `2 = O(1)`, the DLA has dimension at least `4 ^ n - 1`, i.e. it is all of `su(2ⁿ)`.
-/

open scoped BigOperators
open Matrix

namespace CMT

variable {n : ℕ}

/-! ### Pauli operators -/

/-- The Pauli `X` operator acting on qubit `j`. -/
def pauliX (j : Fin n) : Op n := W (sq j 1 0)

/-- The Pauli `Z` operator acting on qubit `j`. -/
def pauliZ (j : Fin n) : Op n := W (sq j 0 1)

/-- The Pauli `Y` operator acting on qubit `j`. -/
def pauliY (j : Fin n) : Op n := (-Complex.I) • W (sq j 1 1)

lemma pauliX_sq (j : Fin n) : pauliX j * pauliX j = 1 := by
  rw [pauliX, W_mul]
  have hz : zpart (sq j (1 : ZMod 2) 0) = 0 := by
    funext k
    by_cases h : k = j
    · subst h; simp [zpart]
    · simp [zpart, sq_apply_ne h]
  rw [hz, dotB_zero_left, sgn_zero, sq_self_add, W_zero, one_smul]

lemma pauliZ_sq (j : Fin n) : pauliZ j * pauliZ j = 1 := by
  have hd : dotB (zpart (sq j (0 : ZMod 2) 1)) (xpart (sq j (0 : ZMod 2) 1)) = 0 := by
    rw [dotB]
    refine Finset.sum_eq_zero ?_
    intro i _
    by_cases h : i = j
    · subst h; simp [xpart]
    · simp [xpart, sq_apply_ne h]
  rw [pauliZ, W_mul, hd, sgn_zero, sq_self_add, W_zero, one_smul]

/-- `X_j` and `Z_j` anticommute, as they must. -/
lemma pauliX_mul_pauliZ_anticomm (j : Fin n) :
    pauliX j * pauliZ j = - (pauliZ j * pauliX j) := by
  rw [pauliX, pauliZ, W_mul, W_mul]
  have h1 : dotB (zpart (sq j (0 : ZMod 2) 1)) (xpart (sq j (1 : ZMod 2) 0)) = 1 := by
    rw [dotB, Finset.sum_eq_single j]
    · simp [zpart, xpart]
    · intro k _ hk; simp [zpart, xpart, sq_apply_ne hk]
    · intro h; exact absurd (Finset.mem_univ j) h
  have h2 : dotB (zpart (sq j (1 : ZMod 2) 0)) (xpart (sq j (0 : ZMod 2) 1)) = 0 := by
    rw [dotB, Finset.sum_eq_single j]
    · simp [zpart, xpart]
    · intro k _ hk; simp [zpart, xpart, sq_apply_ne hk]
    · intro h; exact absurd (Finset.mem_univ j) h
  rw [h1, h2, add_comm (sq j (0 : ZMod 2) 1)]
  simp [sgn]

/-- `Y_j = i X_j Z_j`, the standard Pauli identity. -/
lemma pauliY_eq (j : Fin n) : pauliY j = Complex.I • (pauliX j * pauliZ j) := by
  have h1 : dotB (zpart (sq j (0 : ZMod 2) 1)) (xpart (sq j (1 : ZMod 2) 0)) = 1 := by
    rw [dotB, Finset.sum_eq_single j]
    · simp [zpart, xpart]
    · intro k _ hk; simp [zpart, xpart, sq_apply_ne hk]
    · intro h; exact absurd (Finset.mem_univ j) h
  rw [pauliX, pauliZ, W_mul, h1, pauliY, sq_add]
  norm_num
  rw [sgn_one]
  module

/-- The entangling generator `Z_j Z_k` is the Weyl operator of the label `Z_j + Z_k`. -/
lemma pauliZ_mul_pauliZ (j k : Fin n) :
    pauliZ j * pauliZ k = W (sq j 0 1 + sq k 0 1) := by
  rw [pauliZ, pauliZ, W_mul]
  have hx : dotB (zpart (sq k (0 : ZMod 2) 1)) (xpart (sq j (0 : ZMod 2) 1)) = 0 := by
    rw [dotB]
    refine Finset.sum_eq_zero ?_
    intro i _
    by_cases h : i = j
    · subst h; simp [xpart]
    · simp [xpart, sq_apply_ne h]
  rw [hx, sgn_zero, one_smul]

/-! ### The Dynamical Lie Algebra -/

/-- The CMT-QNN generator set as anti-Hermitian matrices: single-qubit rotations on every
qubit, plus `Z_j Z_k` couplings on the edges of the data-derived topology `E`. -/
def cmtGenerators (E : Fin n → Fin n → Prop) : Set (Op n) :=
  {A | (∃ j, A = Complex.I • pauliX j) ∨ (∃ j, A = Complex.I • pauliY j) ∨
       (∃ j, A = Complex.I • pauliZ j) ∨
       (∃ j k, E j k ∧ A = Complex.I • (pauliZ j * pauliZ k))}

/-- The Dynamical Lie Algebra: the real Lie closure of the generator set. -/
def cmtDLA (E : Fin n → Fin n → Prop) : LieSubalgebra ℝ (Op n) :=
  LieSubalgebra.lieSpan ℝ (Op n) (cmtGenerators E)

/-- A Pauli label whose Weyl operator lies (up to a nonzero scalar) in the DLA. -/
def InDLA (E : Fin n → Fin n → Prop) (p : PauliLabel n) : Prop :=
  ∃ z : ℂ, z ≠ 0 ∧ z • W p ∈ cmtDLA E

lemma InDLA.of_gen {E : Fin n → Fin n → Prop} {p : PauliLabel n} (h : IsGen E p) :
    InDLA E p := by
  have hmem : ∀ A ∈ cmtGenerators E, A ∈ cmtDLA E := fun A hA =>
    LieSubalgebra.subset_lieSpan hA
  rcases h with ⟨j, rfl⟩ | ⟨j, rfl⟩ | ⟨j, rfl⟩ | ⟨j, k, hE, rfl⟩
  · exact ⟨Complex.I, Complex.I_ne_zero, hmem _ (Or.inl ⟨j, rfl⟩)⟩
  · exact ⟨Complex.I, Complex.I_ne_zero, hmem _ (Or.inr (Or.inr (Or.inl ⟨j, rfl⟩)))⟩
  · refine ⟨1, one_ne_zero, ?_⟩
    have : (1 : ℂ) • W (sq j 1 1) = Complex.I • pauliY j := by
      rw [pauliY, smul_smul]
      norm_num
    rw [this]
    exact hmem _ (Or.inr (Or.inl ⟨j, rfl⟩))
  · refine ⟨Complex.I, Complex.I_ne_zero, ?_⟩
    rw [← pauliZ_mul_pauliZ]
    exact hmem _ (Or.inr (Or.inr (Or.inr ⟨j, k, hE, rfl⟩)))

/-- The commutator of two scalar multiples of Weyl operators. -/
lemma lie_smul_W (c c' : ℂ) (p q : PauliLabel n) :
    ⁅c • W p, c' • W q⁆
      = (c * c' * (sgn (dotB (zpart q) (xpart p)) - sgn (dotB (zpart p) (xpart q)))) • W (p + q) := by
  rw [Ring.lie_def]
  have h1 : (c • W p) * (c' • W q) = (c * c') • (W p * W q) := by
    ext x y
    simp only [Matrix.mul_apply, Matrix.smul_apply, smul_eq_mul, Finset.mul_sum]
    exact Finset.sum_congr rfl fun v _ => by ring
  have h2 : (c' • W q) * (c • W p) = (c * c') • (W q * W p) := by
    ext x y
    simp only [Matrix.mul_apply, Matrix.smul_apply, smul_eq_mul, Finset.mul_sum]
    exact Finset.sum_congr rfl fun v _ => by ring
  rw [h1, h2, W_mul, W_mul, add_comm q p, smul_smul, smul_smul, ← sub_smul]
  congr 1
  ring

/-- Commuting Pauli strings have vanishing commutator. -/
lemma lie_smul_W_of_symp_zero (c c' : ℂ) {p q : PauliLabel n} (h : symp p q = 0) :
    ⁅c • W p, c' • W q⁆ = 0 := by
  have hab : dotB (zpart q) (xpart p) = dotB (zpart p) (xpart q) := by
    have := (symp_eq_dotB p q).symm.trans h
    revert this
    generalize dotB (zpart q) (xpart p) = a
    generalize dotB (zpart p) (xpart q) = b
    revert a b
    decide +kernel
  rw [lie_smul_W, hab, sub_self, mul_zero, zero_smul]

/-- A complex multiple of `A` lies in any real subspace containing `A` and `i A`. -/
lemma complex_smul_mem (z : ℂ) (A : Op n) (M : Submodule ℝ (Op n))
    (h1 : A ∈ M) (h2 : Complex.I • A ∈ M) : z • A ∈ M := by
  have hz : z • A = z.re • A + z.im • (Complex.I • A) := by
    ext x y
    simp only [Matrix.add_apply, Matrix.smul_apply, smul_eq_mul, Complex.real_smul]
    calc z * A x y = (z.re + z.im * Complex.I) * A x y := by rw [Complex.re_add_im]
      _ = (z.re : ℂ) * A x y + (z.im : ℂ) * (Complex.I * A x y) := by ring
  rw [hz]
  exact M.add_mem (M.smul_mem _ h1) (M.smul_mem _ h2)

lemma InDLA.step {E : Fin n → Fin n → Prop} {p q : PauliLabel n}
    (hp : InDLA E p) (hq : InDLA E q) (hs : symp p q = 1) : InDLA E (p + q) := by
  obtain ⟨z, hz, hzm⟩ := hp
  obtain ⟨z', hz', hz'm⟩ := hq
  have hbr : ⁅z • W p, z' • W q⁆ ∈ cmtDLA E := LieSubalgebra.lie_mem _ hzm hz'm
  set a := dotB (zpart q) (xpart p) with ha
  set b := dotB (zpart p) (xpart q) with hb
  have hab : a + b = 1 := by rw [ha, hb, ← symp_eq_dotB]; exact hs
  have hcalc : ⁅z • W p, z' • W q⁆ = (z * z' * (sgn a - sgn b)) • W (p + q) :=
    lie_smul_W z z' p q
  have hne : (z * z' * (sgn a - sgn b)) ≠ 0 := by
    have hsab : sgn a - sgn b ≠ 0 := by
      have hcases : ∀ x y : ZMod 2, x + y = 1 → (x = 0 ∧ y = 1) ∨ (x = 1 ∧ y = 0) := by
        decide +kernel
      rcases hcases a b hab with ⟨h1, h2⟩ | ⟨h1, h2⟩ <;> rw [h1, h2] <;> norm_num [sgn]
    exact mul_ne_zero (mul_ne_zero hz hz') hsab
  exact ⟨_, hne, hcalc ▸ hbr⟩

/-- Reachable labels give elements of the Dynamical Lie Algebra. -/
theorem InDLA_of_reach {E : Fin n → Fin n → Prop} {p : PauliLabel n} (h : Reach E p) :
    InDLA E p := by
  induction h with
  | gen hg => exact InDLA.of_gen hg
  | step _ _ hs ihp ihq => exact InDLA.step ihp ihq hs

/-! ### The dimension of the DLA of a bounded-degree topology -/

/-- There are `4 ^ n` Pauli labels on `n` qubits, hence `4 ^ n - 1` nontrivial ones. -/
lemma card_nonzero_labels (n : ℕ) :
    Fintype.card {p : PauliLabel n // p ≠ 0} = 4 ^ n - 1 := by
  classical
  rw [Fintype.card_subtype_compl]
  simp

/-- **Refutation of the manuscript's Lemma 4.1.**

For the path topology `0 - 1 - ⋯ - (n-1)` — a graph of maximum degree `2`, hence
`d_max ∈ O(1)` — the Dynamical Lie Algebra of the CMT-QNN generator set has dimension at
least `4 ^ n - 1`; i.e. it is the *whole* of `su(2ⁿ)` and is exponentially large.  Restricting
the two-qubit couplings to a sparse, bounded-degree edge set does **not** bound the DLA
polynomially. -/
theorem finrank_cmtDLA_ge_of_reach_all (E : Fin n → Fin n → Prop)
    (hreach : ∀ p : PauliLabel n, p ≠ 0 → Reach E p) :
    4 ^ n - 1 ≤ Module.finrank ℝ (cmtDLA E) := by
  classical
  choose z hz hmem using fun p : {p : PauliLabel n // p ≠ 0} =>
    InDLA_of_reach (hreach p.1 p.2)
  set Z : PauliLabel n → ℂ := fun p => if h : p = 0 then 1 else z ⟨p, h⟩ with hZ
  have hZne : ∀ p, Z p ≠ 0 := by
    intro p
    by_cases h : p = 0
    · simp [hZ, h]
    · simpa [hZ, h] using hz ⟨p, h⟩
  have hindep : LinearIndependent ℝ (fun p : PauliLabel n => Z p • W p) :=
    linearIndependent_W Z hZne
  have hsub : LinearIndependent ℝ
      (fun p : {p : PauliLabel n // p ≠ 0} => Z p.1 • W p.1) :=
    hindep.comp _ Subtype.val_injective
  set v : {p : PauliLabel n // p ≠ 0} → (cmtDLA E) := fun p =>
    ⟨Z p.1 • W p.1, by
      have : Z p.1 = z p := by
        simp [hZ, p.2]
      rw [this]
      exact hmem p⟩ with hv
  have hvindep : LinearIndependent ℝ v := by
    refine LinearIndependent.of_comp ((cmtDLA E).toSubmodule.subtype) ?_
    exact hsub
  have := hvindep.fintype_card_le_finrank
  rwa [card_nonzero_labels] at this

/-- **Refutation of the manuscript's Lemma 4.1** (specialised to the chain topology). -/
theorem finrank_cmtDLA_path_ge (n : ℕ) :
    4 ^ n - 1 ≤ Module.finrank ℝ (cmtDLA (pathE (n := n))) :=
  finrank_cmtDLA_ge_of_reach_all _ reach_path

/-- Any topology containing a nearest-neighbour chain — in particular the all-to-all topology
of the dense hardware-efficient ansatz, cf. Eq. (15) — has an exponentially large DLA. -/
theorem finrank_cmtDLA_ge_of_path_subset (E : Fin n → Fin n → Prop)
    (hE : ∀ j k, pathE j k → E j k) :
    4 ^ n - 1 ≤ Module.finrank ℝ (cmtDLA E) :=
  finrank_cmtDLA_ge_of_reach_all E (fun p hp => (reach_path p hp).mono hE)

/-- **Any connected topology gives the full algebra.**  If every qubit `m > 0` is joined by an
active edge to a qubit of smaller index — i.e. the graph is connected, with its qubits numbered
so that each new qubit attaches to the part already built — then the DLA has dimension at least
`4 ^ n - 1`.  Neither the degree nor the number of edges plays any role. -/
theorem finrank_cmtDLA_ge_of_backwardConnected (E : Fin n → Fin n → Prop)
    (hback : BackwardConnected E) :
    4 ^ n - 1 ≤ Module.finrank ℝ (cmtDLA E) :=
  finrank_cmtDLA_ge_of_reach_all E (reach_of_backwardConnected hback)

/-- The dense (all-to-all) hardware-efficient ansatz has `dim(g_HEA) ≥ 4ⁿ - 1`, confirming
Eq. (15) of the manuscript. -/
theorem finrank_cmtDLA_complete_ge (n : ℕ) :
    4 ^ n - 1 ≤ Module.finrank ℝ (cmtDLA (fun j k : Fin n => j ≠ k)) := by
  refine finrank_cmtDLA_ge_of_path_subset _ (fun j k hjk => ?_)
  rcases hjk with h | h <;> (intro hcon; rw [hcon] at h; omega)

/-- **No polynomial bound is possible.**  Equation (17) of the manuscript asserts
`dim(g_CMT) ∈ O(poly(n))` under the bounded-degree hypothesis.  For the (degree `≤ 2`) path
topology this fails for *every* polynomial: no `c ⬝ n ^ k` dominates the dimension. -/
theorem dim_not_polynomially_bounded (c : ℝ) (k : ℕ) :
    ∃ n : ℕ, c * (n : ℝ) ^ k < (Module.finrank ℝ (cmtDLA (pathE (n := n))) : ℝ) := by
  set c' : ℝ := max c 1 with hc'def
  have hc1 : (1 : ℝ) ≤ c' := le_max_right _ _
  have hc0 : 0 < c' := lt_of_lt_of_le one_pos hc1
  have hlo := isLittleO_pow_const_const_pow_of_one_lt (R := ℝ) k (r := 4) (by norm_num)
  have hev := hlo.def (c := 1 / (2 * c')) (by positivity)
  obtain ⟨n, hn, hn1⟩ := (hev.and (Filter.eventually_ge_atTop 1)).exists
  refine ⟨n, ?_⟩
  have hpow : (0 : ℝ) < 4 ^ n := by positivity
  have h4 : (4 : ℝ) ≤ 4 ^ n := by
    calc (4 : ℝ) = 4 ^ 1 := by norm_num
      _ ≤ 4 ^ n := by
          apply pow_le_pow_right₀ (by norm_num) hn1
  have hnk : ((n : ℝ)) ^ k ≤ (1 / (2 * c')) * 4 ^ n := by
    have h1 : ‖((n : ℝ)) ^ k‖ = ((n : ℝ)) ^ k := by
      rw [Real.norm_eq_abs, abs_of_nonneg (by positivity)]
    have h2 : ‖(4 : ℝ) ^ n‖ = (4 : ℝ) ^ n := by
      rw [Real.norm_eq_abs, abs_of_nonneg (by positivity)]
    rw [h1, h2] at hn
    exact hn
  have hmain : c * (n : ℝ) ^ k ≤ 4 ^ n / 2 := by
    have hcc : c ≤ c' := le_max_left _ _
    have h1 : c * (n : ℝ) ^ k ≤ c' * ((n : ℝ) ^ k) := by
      apply mul_le_mul_of_nonneg_right hcc (by positivity)
    have h2 : c' * ((n : ℝ) ^ k) ≤ c' * ((1 / (2 * c')) * 4 ^ n) :=
      mul_le_mul_of_nonneg_left hnk (le_of_lt hc0)
    have h3 : c' * ((1 / (2 * c')) * 4 ^ n) = 4 ^ n / 2 := by
      field_simp
    linarith
  have hstrict : (4 : ℝ) ^ n / 2 < 4 ^ n - 1 := by linarith
  have hcast : ((4 ^ n - 1 : ℕ) : ℝ) = (4 : ℝ) ^ n - 1 := by
    have : (1 : ℕ) ≤ 4 ^ n := Nat.one_le_pow _ _ (by norm_num)
    push_cast [Nat.cast_sub this]
    ring
  have hdim : ((4 ^ n - 1 : ℕ) : ℝ) ≤ (Module.finrank ℝ (cmtDLA (pathE (n := n))) : ℝ) := by
    exact_mod_cast finrank_cmtDLA_path_ge n
  rw [hcast] at hdim
  linarith

end CMT

import RequestProject.Channels

/-!
# Adaptive circuits: mid-circuit measurement, classical feedforward, and the cone

The causal-cone design rule of `RequestProject/Cone.lean` and `RequestProject/OutOfCone.lean` is
proved for circuits built out of unitary layers, where an observable's support can move by at
most one graph edge per layer.  Syndrome extraction — the basic primitive of fault tolerance —
is *not* of that form: it is mid-circuit measurement followed by a classically conditioned
correction, and a classical bit can be broadcast to a qubit arbitrarily far away in the
interaction graph.

This file settles what happens, in two halves.

**The negative half.**  `CMT.Cone.adaptive_cone_bound_fails` exhibits a two-qubit adaptive
circuit with *no* entangling edges at all — so the depth-`L` cone of the readout is the readout
qubit itself, at every depth — in which the Heisenberg image of the readout is `Z₀Z₁`, and a
parameter whose generator `X₁` lies outside the cone has a *nonzero* gradient in an explicit
density matrix.  The unitary design rule therefore fails verbatim in the adaptive setting: this
is not a matter of a loose constant.

**The positive half.**  The replacement notion is a cone taken in the *augmented* interaction
graph, in which each classically conditioned correction contributes an edge from the measured
qubit to every qubit the correction acts on (`CMT.Cone.augAdj`).  With that single change the
whole argument goes through: `CMT.Cone.layerAdj_mem_ball_succ` shows that one layer of
instructions — unitary gates, measurements, feedforward corrections, noise — moves the support
of the observable by at most one augmented edge, `CMT.Cone.runLayers_mem_pauliAlg` iterates it,
and `CMT.Cone.heisGrad_eq_zero_of_off_augCone` recovers exactly zero gradient for parameters
outside the augmented cone.  Classical fan-out is thus not an obstruction to spacetime locality
of the gradient; it is a modification of the metric in which the cone is measured.
-/

open scoped BigOperators ComplexOrder
open Matrix

namespace CMT
namespace Cone

variable {n : ℕ}

/-! ### A little more Weyl calculus -/

lemma label_add_self (p : PauliLabel n) : p + p = 0 := by
  funext j
  have h1 : ∀ a : ZMod 2, a + a = 0 := by decide +kernel
  exact Prod.ext (h1 _) (h1 _)

lemma symp_self (p : PauliLabel n) : symp p p = 0 := by
  rw [symp]
  refine Finset.sum_eq_zero fun j _ => ?_
  have h1 : ∀ a b : ZMod 2, a * b + a * b = 0 := by decide +kernel
  exact h1 _ _

lemma W_mul_self (p : PauliLabel n) :
    W p * W p = sgn (dotB (zpart p) (xpart p)) • (1 : Op n) := by
  rw [W_mul, label_add_self, W_zero]

lemma sgn_mul_self (t : ZMod 2) : sgn t * sgn t = 1 := by
  rcases sgn_eq_cases t with h | h <;> rw [h] <;> ring

/-- Weyl operators are unitary. -/
lemma W_unitary (p : PauliLabel n) : (W p)ᴴ * W p = 1 := by
  rw [W_conjTranspose, Matrix.smul_mul, W_mul_self, smul_smul, sgn_mul_self, one_smul]

/-- Conjugating a Pauli string by a *commuting* Pauli string does nothing. -/
lemma conj_W_of_symp_zero {c o : PauliLabel n} (h : symp c o = 0) :
    (W c)ᴴ * W o * W c = W o := by
  have hcomm : W c * W o = W o * W c := by
    have h0 := lie_smul_W_of_symp_zero (n := n) (1 : ℂ) (1 : ℂ) h
    simp only [one_smul, Ring.lie_def, sub_eq_zero] at h0
    exact h0
  calc (W c)ᴴ * W o * W c
      = sgn (dotB (zpart c) (xpart c)) • (W c * W o * W c) := by
        rw [W_conjTranspose, Matrix.smul_mul, Matrix.smul_mul]
    _ = sgn (dotB (zpart c) (xpart c)) • (W o * (W c * W c)) := by rw [hcomm, mul_assoc]
    _ = W o := by
        rw [W_mul_self, Matrix.mul_smul, mul_one, smul_smul, sgn_mul_self, one_smul]

/-- Conjugating a Pauli string by an *anticommuting* Pauli string flips its sign: this is the
mechanism by which a classically conditioned correction spreads support. -/
lemma conj_W_of_symp_one {c o : PauliLabel n} (h : symp c o = 1) :
    (W c)ᴴ * W o * W c = - W o := by
  have hab : dotB (zpart o) (xpart c) + dotB (zpart c) (xpart o) = 1 := by
    rw [← symp_eq_dotB]; exact h
  have hanti : W c * W o = - (W o * W c) := by
    have hlie := lie_smul_W (n := n) (1 : ℂ) (1 : ℂ) c o
    simp only [one_smul, one_mul, Ring.lie_def] at hlie
    have hcalc : W c * W o - W o * W c
        = (sgn (dotB (zpart o) (xpart c)) - sgn (dotB (zpart c) (xpart o))) • W (c + o) := hlie
    have hmul : W c * W o = sgn (dotB (zpart o) (xpart c)) • W (c + o) := W_mul c o
    have hmul' : W o * W c = sgn (dotB (zpart c) (xpart o)) • W (o + c) := W_mul o c
    have hoc : o + c = c + o := by rw [add_comm]
    have hcases : ∀ x y : ZMod 2, x + y = 1 → (x = 0 ∧ y = 1) ∨ (x = 1 ∧ y = 0) := by
      decide +kernel
    rw [hmul, hmul', hoc]
    rcases hcases _ _ hab with ⟨h1, h2⟩ | ⟨h1, h2⟩ <;> rw [h1, h2] <;>
      simp [sgn, neg_smul]
  calc (W c)ᴴ * W o * W c
      = sgn (dotB (zpart c) (xpart c)) • (W c * W o * W c) := by
        rw [W_conjTranspose, Matrix.smul_mul, Matrix.smul_mul]
    _ = sgn (dotB (zpart c) (xpart c)) • (-(W o * (W c * W c))) := by
        rw [hanti, Matrix.neg_mul, mul_assoc]
    _ = - W o := by
        rw [W_mul_self, Matrix.mul_smul, Matrix.mul_one, smul_neg, smul_smul, sgn_mul_self,
          one_smul]

/-! ### Single-qubit Pauli labels -/

/-- The label of `Z` on qubit `j`. -/
def zLabel (j : Fin n) : PauliLabel n := Pi.single j (0, 1)

/-- The label of `X` on qubit `j`. -/
def xLabel (j : Fin n) : PauliLabel n := Pi.single j (1, 0)

lemma zLabel_apply_self (j : Fin n) : zLabel j j = (0, 1) := by simp [zLabel]

lemma zLabel_apply_ne {j k : Fin n} (h : k ≠ j) : zLabel j k = 0 := by
  simp [zLabel, Pi.single_eq_of_ne h]

lemma xLabel_apply_self (j : Fin n) : xLabel j j = (1, 0) := by simp [xLabel]

lemma xLabel_apply_ne {j k : Fin n} (h : k ≠ j) : xLabel j k = 0 := by
  simp [xLabel, Pi.single_eq_of_ne h]

lemma suppIn_zLabel (j : Fin n) : SuppIn (zLabel j) {j} := by
  intro k hk
  by_cases h : k = j
  · simp [h]
  · exact absurd (zLabel_apply_ne h) hk

lemma suppIn_xLabel (j : Fin n) : SuppIn (xLabel j) {j} := by
  intro k hk
  by_cases h : k = j
  · simp [h]
  · exact absurd (xLabel_apply_ne h) hk

lemma zpart_zLabel (j : Fin n) : zpart (zLabel j) = Pi.single j 1 := by
  funext k
  by_cases h : k = j
  · subst h; simp [zpart, zLabel_apply_self]
  · simp [zpart, zLabel_apply_ne h, Pi.single_eq_of_ne h]

lemma xpart_zLabel (j : Fin n) : xpart (zLabel j) = 0 := by
  funext k
  by_cases h : k = j
  · subst h; simp [xpart, zLabel_apply_self]
  · simp [xpart, zLabel_apply_ne h]

lemma zpart_xLabel (j : Fin n) : zpart (xLabel j) = 0 := by
  funext k
  by_cases h : k = j
  · subst h; simp [zpart, xLabel_apply_self]
  · simp [zpart, xLabel_apply_ne h]

lemma xpart_xLabel (j : Fin n) : xpart (xLabel j) = Pi.single j 1 := by
  funext k
  by_cases h : k = j
  · subst h; simp [xpart, xLabel_apply_self]
  · simp [xpart, xLabel_apply_ne h, Pi.single_eq_of_ne h]

/-- `Z` on a qubit is Hermitian. -/
lemma W_zLabel_conjTranspose (j : Fin n) : (W (zLabel j))ᴴ = W (zLabel j) := by
  rw [W_conjTranspose, xpart_zLabel]
  simp [dotB]

lemma W_zLabel_mul_self (j : Fin n) : W (zLabel j) * W (zLabel j) = (1 : Op n) := by
  rw [W_mul_self, xpart_zLabel]
  simp [dotB]

/-! ### Mid-circuit measurement with classical feedforward -/

/-- The projector onto the `+1` eigenspace of `Z` on qubit `j`. -/
noncomputable def meas0 (j : Fin n) : Op n := (2⁻¹ : ℂ) • ((1 : Op n) + W (zLabel j))

/-- The projector onto the `−1` eigenspace of `Z` on qubit `j`. -/
noncomputable def meas1 (j : Fin n) : Op n := (2⁻¹ : ℂ) • ((1 : Op n) - W (zLabel j))

lemma meas0_conjTranspose (j : Fin n) : (meas0 j)ᴴ = meas0 j := by
  rw [meas0, Matrix.conjTranspose_smul, Matrix.conjTranspose_add, Matrix.conjTranspose_one,
    W_zLabel_conjTranspose]
  norm_num

lemma meas1_conjTranspose (j : Fin n) : (meas1 j)ᴴ = meas1 j := by
  rw [meas1, Matrix.conjTranspose_smul, Matrix.conjTranspose_sub, Matrix.conjTranspose_one,
    W_zLabel_conjTranspose]
  norm_num

/-- Half of `1 + H` is a projector whenever `H` is an involution. -/
lemma involutive_proj {H : Op n} (hH : H * H = 1) :
    ((2⁻¹ : ℂ) • ((1 : Op n) + H)) * ((2⁻¹ : ℂ) • ((1 : Op n) + H))
      = (2⁻¹ : ℂ) • ((1 : Op n) + H) := by
  rw [Matrix.smul_mul, Matrix.mul_smul, smul_smul, add_mul, mul_add, mul_add, hH]
  simp only [one_mul, Matrix.mul_one]
  rw [show ((1 : Op n) + H + (H + 1)) = (2 : ℂ) • ((1 : Op n) + H) by rw [two_smul]; abel,
    smul_smul]
  norm_num

lemma meas0_mul_self (j : Fin n) : meas0 j * meas0 j = meas0 j := by
  rw [meas0]
  exact involutive_proj (W_zLabel_mul_self j)

lemma meas1_mul_self (j : Fin n) : meas1 j * meas1 j = meas1 j := by
  have h : meas1 j = (2⁻¹ : ℂ) • ((1 : Op n) + (- W (zLabel j))) := by
    rw [meas1, sub_eq_add_neg]
  have hH : (- W (zLabel j)) * (- W (zLabel j)) = (1 : Op n) := by
    rw [Matrix.neg_mul, Matrix.mul_neg, neg_neg, W_zLabel_mul_self]
  rw [h]
  exact involutive_proj hH

lemma meas0_add_meas1 (j : Fin n) : meas0 j + meas1 j = 1 := by
  rw [meas0, meas1, ← smul_add]
  rw [show ((1 : Op n) + W (zLabel j) + (1 - W (zLabel j))) = (2 : ℂ) • (1 : Op n) by
    rw [two_smul]; abel]
  rw [smul_smul]
  norm_num

/-- The Kraus family of "measure `Z` on qubit `mq`; if the outcome is `−1`, apply the Pauli
correction `c`".  This is one round of syndrome extraction in miniature. -/
noncomputable def ffKraus (mq : Fin n) (c : PauliLabel n) : Fin 2 → Op n :=
  ![meas0 mq, W c * meas1 mq]

/-- The feedforward instruction is trace preserving. -/
theorem ffKraus_isTP (mq : Fin n) (c : PauliLabel n) : IsTP (ffKraus mq c) := by
  have he0 : (ffKraus mq c) 0 = meas0 mq := rfl
  have he1 : (ffKraus mq c) 1 = W c * meas1 mq := rfl
  have h1 : ((ffKraus mq c) 0)ᴴ * ((ffKraus mq c) 0) = meas0 mq := by
    rw [he0, meas0_conjTranspose, meas0_mul_self]
  have h2 : ((ffKraus mq c) 1)ᴴ * ((ffKraus mq c) 1) = meas1 mq := by
    rw [he1, Matrix.conjTranspose_mul, meas1_conjTranspose]
    calc meas1 mq * (W c)ᴴ * (W c * meas1 mq)
        = meas1 mq * ((W c)ᴴ * W c) * meas1 mq := by
          rw [mul_assoc, mul_assoc, mul_assoc]
      _ = meas1 mq := by rw [W_unitary, mul_one, meas1_mul_self]
  rw [IsTP, Fin.sum_univ_two, h1, h2, meas0_add_meas1]

/-- **Classical feedforward spreads the observable onto the measured qubit.**  If the correction
anticommutes with the readout, the Heisenberg image of the readout acquires a `Z` on the measured
qubit — a qubit that need not be adjacent to the readout in the interaction graph, and need not
be adjacent to it at any depth. -/
theorem krausAdj_ffKraus (mq : Fin n) {c o : PauliLabel n} (hco : symp c o = 1)
    (hzo : symp (zLabel mq) o = 0) :
    krausAdj (ffKraus mq c) (W o)
      = sgn (dotB (zpart (zLabel mq)) (xpart o)) • W (o + zLabel mq) := by
  have hcomm : W o * W (zLabel mq) = W (zLabel mq) * W o := by
    have h0 := lie_smul_W_of_symp_zero (n := n) (1 : ℂ) (1 : ℂ) hzo
    simp only [one_smul, Ring.lie_def, sub_eq_zero] at h0
    exact h0.symm
  have ht0 : (meas0 mq)ᴴ * W o * meas0 mq = W o * meas0 mq := by
    rw [meas0_conjTranspose]
    have : meas0 mq * W o = W o * meas0 mq := by
      rw [meas0, Matrix.smul_mul, Matrix.mul_smul, add_mul, mul_add, one_mul, mul_one, hcomm]
    rw [this, mul_assoc, meas0_mul_self]
  have ht1 : (W c * meas1 mq)ᴴ * W o * (W c * meas1 mq) = - (W o * meas1 mq) := by
    have hm : meas1 mq * W o = W o * meas1 mq := by
      rw [meas1, Matrix.smul_mul, Matrix.mul_smul, sub_mul, mul_sub, one_mul, mul_one, hcomm]
    rw [Matrix.conjTranspose_mul, meas1_conjTranspose]
    calc meas1 mq * (W c)ᴴ * W o * (W c * meas1 mq)
        = meas1 mq * ((W c)ᴴ * W o * W c) * meas1 mq := by
          rw [mul_assoc, mul_assoc, mul_assoc, mul_assoc, mul_assoc]
      _ = meas1 mq * (- W o) * meas1 mq := by rw [conj_W_of_symp_one hco]
      _ = - (W o * (meas1 mq * meas1 mq)) := by
          rw [Matrix.mul_neg, Matrix.neg_mul, hm, mul_assoc]
      _ = - (W o * meas1 mq) := by rw [meas1_mul_self]
  have he0 : (ffKraus mq c) 0 = meas0 mq := rfl
  have he1 : (ffKraus mq c) 1 = W c * meas1 mq := rfl
  have hsum : krausAdj (ffKraus mq c) (W o) = W o * meas0 mq - W o * meas1 mq := by
    rw [krausAdj, Fin.sum_univ_two, he0, he1, ht0, ht1]
    abel
  rw [hsum, meas0, meas1, Matrix.mul_smul, Matrix.mul_smul, ← smul_sub]
  rw [show (W o * ((1 : Op n) + W (zLabel mq)) - W o * (1 - W (zLabel mq)))
      = (2 : ℂ) • (W o * W (zLabel mq)) by
    rw [mul_add, mul_sub, mul_one, two_smul]; abel]
  rw [smul_smul, show (2⁻¹ : ℂ) * 2 = 1 by norm_num, one_smul, W_mul]

/-! ### A state witnessing a nonzero gradient -/

/-- The maximally-mixed-plus-one-Pauli state used as a witness below. -/
noncomputable def paulState (H : Op n) : Op n := (((2 : ℂ) ^ n)⁻¹) • ((1 : Op n) + H)

lemma paulState_posSemidef {H : Op n} (hH : Hᴴ = H) (hH2 : H * H = 1) :
    (paulState H).PosSemidef := by
  set r : ℝ := Real.sqrt (2 / (2 : ℝ) ^ n) with hr
  set P : Op n := (2⁻¹ : ℂ) • ((1 : Op n) + H) with hP
  have hPH : Pᴴ = P := by
    rw [hP, Matrix.conjTranspose_smul, Matrix.conjTranspose_add, Matrix.conjTranspose_one, hH]
    norm_num
  have hPP : P * P = P := involutive_proj hH2
  have hB : ((r : ℂ) • P)ᴴ * ((r : ℂ) • P) = paulState H := by
    rw [Matrix.conjTranspose_smul, Matrix.smul_mul, Matrix.mul_smul, hPH, hPP, smul_smul,
      paulState, hP, smul_smul]
    congr 1
    have hrr : (r : ℝ) * r = 2 / (2 : ℝ) ^ n := Real.mul_self_sqrt (by positivity)
    rw [Complex.star_def, Complex.conj_ofReal]
    have h2 : ((r : ℂ) * (r : ℂ)) = ((r * r : ℝ) : ℂ) := by push_cast; ring
    rw [h2, hrr]
    push_cast
    field_simp
  rw [← hB]
  exact Matrix.posSemidef_conjTranspose_mul_self _

lemma trace_one_op : (1 : Op n).trace = ((2 : ℂ) ^ n) := by
  rw [Matrix.trace_one]
  simp [ZMod.card]

lemma trace_paulState {H : Op n} (hH : H.trace = 0) : (paulState H).trace = 1 := by
  rw [paulState, Matrix.trace_smul, Matrix.trace_add, hH, trace_one_op]
  simp only [add_zero, smul_eq_mul]
  field_simp

lemma trace_paulState_mul {H : Op n} (hH2 : H * H = 1) (hHt : H.trace = 0) :
    (paulState H * H).trace = 1 := by
  rw [paulState, Matrix.smul_mul, Matrix.trace_smul, add_mul, one_mul, Matrix.trace_add, hH2,
    hHt, trace_one_op, zero_add, smul_eq_mul]
  field_simp

/-- **A nonzero gradient really is witnessed by a state.**  If the generator anticommutes with the
(Heisenberg-evolved) readout then there is a genuine density matrix — positive semidefinite, unit
trace — in which the gradient of that parameter is nonzero. -/
theorem exists_state_heisGrad_ne_zero {g p : PauliLabel n} (h : symp g p = 1) :
    ∃ rho : Op n, rho.PosSemidef ∧ rho.trace = 1 ∧ heisGrad rho (W g) (W p) ≠ 0 := by
  set t : PauliLabel n := g + p with ht
  set c : ℂ := sgn (dotB (zpart p) (xpart g)) - sgn (dotB (zpart g) (xpart p)) with hc
  have hlie : ⁅W g, W p⁆ = c • W t := by
    have hl := lie_smul_W (n := n) (1 : ℂ) (1 : ℂ) g p
    simpa using hl
  have hcne : c ≠ 0 := by
    have hab : dotB (zpart p) (xpart g) + dotB (zpart g) (xpart p) = 1 := by
      rw [← symp_eq_dotB]; exact h
    have hcases : ∀ x y : ZMod 2, x + y = 1 → (x = 0 ∧ y = 1) ∨ (x = 1 ∧ y = 0) := by
      decide +kernel
    rcases hcases _ _ hab with ⟨h1, h2⟩ | ⟨h1, h2⟩ <;> rw [hc, h1, h2] <;> norm_num [sgn]
  have htne : t ≠ 0 := by
    intro h0
    have hpg : p = g := by
      have hgg : g + (g + p) = g + 0 := by rw [← ht, h0]
      simpa [← add_assoc, label_add_self] using hgg
    rw [hpg, symp_self] at h
    exact absurd h (by decide +kernel)
  have htr : (W t).trace = 0 := trace_W_of_ne_zero htne
  have hsq := W_mul_self t
  obtain ⟨H, lam, hH, hH2, hHt, hlam, hWt⟩ :
      ∃ (H : Op n) (lam : ℂ), Hᴴ = H ∧ H * H = 1 ∧ H.trace = 0 ∧ lam ≠ 0 ∧ W t = lam • H := by
    rcases sgn_eq_cases (dotB (zpart t) (xpart t)) with hs | hs
    · refine ⟨W t, 1, ?_, ?_, htr, one_ne_zero, by rw [one_smul]⟩
      · rw [W_conjTranspose, hs, one_smul]
      · rw [hsq, hs, one_smul]
    · refine ⟨Complex.I • W t, -Complex.I, ?_, ?_, ?_, by simp, ?_⟩
      · rw [Matrix.conjTranspose_smul, W_conjTranspose, hs, smul_smul]
        simp [Complex.conj_I]
      · rw [Matrix.smul_mul, Matrix.mul_smul, smul_smul, hsq, hs, smul_smul]
        simp [Complex.I_mul_I]
      · rw [Matrix.trace_smul, htr, smul_zero]
      · rw [smul_smul]
        simp [Complex.I_mul_I]
  refine ⟨paulState H, paulState_posSemidef hH hH2, trace_paulState hHt, ?_⟩
  have hval : heisGrad (paulState H) (W g) (W p)
      = (Complex.I * c * lam) * (paulState H * H).trace := by
    rw [heisGrad, hlie, hWt, smul_smul, smul_smul, Matrix.mul_smul, Matrix.trace_smul,
      smul_eq_mul]
  rw [hval, trace_paulState_mul hH2 hHt, mul_one]
  simp [hcne, hlam, Complex.I_ne_zero]

/-! ### The naive cone bound fails for adaptive circuits -/

open Classical in
lemma ball_of_no_edges (A : Finset (Fin n)) (r : ℕ) :
    ball (fun _ _ => False) A r = A := by
  induction r with
  | zero => rfl
  | succ r ih =>
      ext v
      rw [mem_ball_succ, ih]
      constructor
      · rintro (hv | ⟨u, _, hadj⟩)
        · exact hv
        · exact absurd hadj (by simp [Adj])
      · exact fun hv => Or.inl hv

/-! The two-qubit counterexample: measure qubit `1`, apply `X` on qubit `0` when the outcome is
`-1`, and read out `Z` on qubit `0`. -/

lemma ffCounterexample_symp_corr : symp (xLabel (0 : Fin 2)) (zLabel (0 : Fin 2)) = 1 := by
  simp [symp, Fin.sum_univ_two, xLabel, zLabel, Pi.single_apply]

lemma ffCounterexample_symp_meas : symp (zLabel (1 : Fin 2)) (zLabel (0 : Fin 2)) = 0 := by
  simp [symp, Fin.sum_univ_two, zLabel, Pi.single_apply]

/-- The generator `X` on the *measured* qubit anticommutes with the post-feedforward observable
`Z₀Z₁`, even though it commutes with the pre-feedforward observable `Z₀`. -/
lemma ffCounterexample_symp_out :
    symp (xLabel (1 : Fin 2)) (zLabel (0 : Fin 2) + zLabel (1 : Fin 2)) = 1 := by
  simp [symp, Fin.sum_univ_two, xLabel, zLabel, Pi.single_apply]

/-- One round of measure-and-feedforward turns the readout `Z₀` into `Z₀Z₁`. -/
lemma ffCounterexample_image :
    krausAdj (ffKraus (1 : Fin 2) (xLabel 0)) (W (zLabel 0))
      = W (zLabel (0 : Fin 2) + zLabel (1 : Fin 2)) := by
  rw [krausAdj_ffKraus 1 ffCounterexample_symp_corr ffCounterexample_symp_meas,
    xpart_zLabel]
  simp [dotB]

/-- **Syndrome extraction breaks the unitary cone bound.**  There is a two-qubit adaptive circuit
whose interaction graph has no edges at all — so the depth-`L` causal cone of the readout is the
readout qubit alone, for every `L` — a trace-preserving measure-and-feedforward instruction, a
parameter whose generator is supported entirely outside that cone, and a genuine density matrix
in which the gradient of that parameter is nonzero.  The unitary design rule
(`heisGrad_eq_zero_of_suppOff`) therefore does not survive classical feedforward. -/
theorem adaptive_cone_bound_fails :
    ∃ (E : Fin 2 → Fin 2 → Prop) (A : Finset (Fin 2)) (K : Fin 2 → Op 2)
      (o g : PauliLabel 2) (rho : Op 2),
      IsTP K ∧ SuppIn o A ∧ (∀ L : ℕ, SuppOff g (ball E A L)) ∧
      rho.PosSemidef ∧ rho.trace = 1 ∧
      heisGrad rho (W g) (krausAdj K (W o)) ≠ 0 := by
  obtain ⟨rho, hpsd, htr, hne⟩ :=
    exists_state_heisGrad_ne_zero (g := xLabel (1 : Fin 2))
      (p := zLabel (0 : Fin 2) + zLabel (1 : Fin 2)) ffCounterexample_symp_out
  refine ⟨fun _ _ => False, {0}, ffKraus 1 (xLabel 0), zLabel 0, xLabel 1, rho,
    ffKraus_isTP _ _, suppIn_zLabel 0, ?_, hpsd, htr, ?_⟩
  · intro L
    rw [ball_of_no_edges]
    intro j hj
    have hj0 : j = 0 := Finset.mem_singleton.mp hj
    rw [hj0]
    exact xLabel_apply_ne (by decide)
  · rwa [ffCounterexample_image]

/-- The same failure, stated structurally: the Heisenberg image of the readout under one round of
measure-and-feedforward leaves the local algebra of the cone. -/
theorem adaptive_image_not_in_cone :
    ∃ (E : Fin 2 → Fin 2 → Prop) (A : Finset (Fin 2)) (K : Fin 2 → Op 2) (o : PauliLabel 2),
      IsTP K ∧ SuppIn o A ∧ ∀ L : ℕ, krausAdj K (W o) ∉ pauliAlg (ball E A L) := by
  refine ⟨fun _ _ => False, {0}, ffKraus 1 (xLabel 0), zLabel (0 : Fin 2),
    ffKraus_isTP _ _, suppIn_zLabel (0 : Fin 2), ?_⟩
  intro L hmem
  rw [ball_of_no_edges, ffCounterexample_image] at hmem
  have hoff : SuppOff (xLabel (1 : Fin 2)) {0} := by
    intro j hj
    rw [Finset.mem_singleton.mp hj]
    exact xLabel_apply_ne (by decide)
  have hcomm := commute_of_mem_off_mem_in (W_mem_pauliAlgOff hoff) hmem
  have hlie0 : ⁅W (xLabel (1 : Fin 2)), W (zLabel (0 : Fin 2) + zLabel (1 : Fin 2))⁆ = 0 := by
    rw [Ring.lie_def, hcomm, sub_self]
  exact lie_W_ne_zero_of_symp_one ffCounterexample_symp_out hlie0

/-! ### The replacement notion: the augmented (classical fan-out) cone -/

/-- An *instruction*: a trace-preserving Kraus family together with the set of qubits it touches.
A unitary gate, a mid-circuit measurement, a classically conditioned correction and a noise
channel are all instructions; what distinguishes the feedforward instruction is that its support
contains the measured qubit *and* the correction target. -/
structure Instr (n : ℕ) where
  /-- Number of Kraus operators. -/
  m : ℕ
  /-- The Kraus operators. -/
  op : Fin m → Op n
  /-- The qubits the instruction touches. -/
  supp : Finset (Fin n)
  /-- Each Kraus operator is supported on `supp`. -/
  mem : ∀ i, op i ∈ pauliAlg supp
  /-- The instruction is trace preserving. -/
  tp : IsTP op

/-- The Heisenberg action of an instruction. -/
noncomputable def Instr.adj (c : Instr n) (O : Op n) : Op n := krausAdj c.op O

/-- An instruction disjoint from the support of the observable does nothing at all. -/
lemma Instr.adj_eq_self_of_disjoint {c : Instr n} {S : Finset (Fin n)}
    (h : Disjoint S c.supp) {O : Op n} (hO : O ∈ pauliAlg S) : c.adj O = O :=
  krausAdj_eq_self_of_off (fun i => pauliAlg_le_pauliAlgOff_of_disjoint h (c.mem i)) c.tp hO

/-- An instruction moves the support of the observable by at most its own support. -/
lemma Instr.adj_mem {c : Instr n} {S : Finset (Fin n)} {O : Op n} (hO : O ∈ pauliAlg S) :
    c.adj O ∈ pauliAlg (S ∪ c.supp) := krausAdj_mem_pauliAlg c.mem hO

/-- Running a list of instructions, in order. -/
noncomputable def runInstrs : List (Instr n) → Op n → Op n
  | [], O => O
  | c :: cs, O => runInstrs cs (c.adj O)

@[simp] lemma runInstrs_nil (O : Op n) : runInstrs ([] : List (Instr n)) O = O := rfl

@[simp] lemma runInstrs_cons (c : Instr n) (cs : List (Instr n)) (O : Op n) :
    runInstrs (c :: cs) O = runInstrs cs (c.adj O) := rfl

/-- **Region invariance.**  If every instruction of an adaptive circuit — including its
measurements, its classically conditioned corrections and its noise — touches only qubits of a
region `S`, then the Heisenberg image of any observable supported in `S` stays in `S`. -/
theorem runInstrs_mem_pauliAlg {S : Finset (Fin n)} :
    ∀ (C : List (Instr n)), (∀ c ∈ C, c.supp ⊆ S) → ∀ {O : Op n}, O ∈ pauliAlg S →
      runInstrs C O ∈ pauliAlg S := by
  intro C
  induction C with
  | nil => intro _ O hO; exact hO
  | cons c cs ih =>
      intro h O hO
      refine ih (fun d hd => h d (by simp [hd])) ?_
      have := c.adj_mem hO
      have hsub : S ∪ c.supp = S := Finset.union_eq_left.mpr (h c (by simp))
      rwa [hsub] at this

/-- **The design rule, for adaptive circuits.**  A parameter whose generator acts only outside a
region closed under all the circuit's instructions has exactly zero gradient, mid-circuit
measurements and classical feedforward included. -/
theorem heisGrad_eq_zero_of_off_region {S : Finset (Fin n)} (C : List (Instr n))
    (hC : ∀ c ∈ C, c.supp ⊆ S) {O : Op n} (hO : O ∈ pauliAlg S)
    {g : PauliLabel n} (hg : SuppOff g S) (a : ℂ) (rho : Op n) :
    heisGrad rho (a • W g) (runInstrs C O) = 0 := by
  refine heisGrad_of_lie_eq_zero ?_
  have hcomm := commute_of_mem_off_mem_in
    (Submodule.smul_mem _ a (W_mem_pauliAlgOff hg)) (runInstrs_mem_pauliAlg C hC hO)
  rw [Ring.lie_def, hcomm, sub_self]

/-- The augmented interaction relation: the physical edges of `E` *plus* a classical edge
`F u v` from each measured qubit `u` to each qubit `v` that a correction conditioned on that
measurement may act on. -/
def augAdj (E F : Fin n → Fin n → Prop) (u v : Fin n) : Prop := E u v ∨ F u v

/-- The *feedforward cone* of the readout: the ball of radius `L` in the augmented graph. -/
noncomputable def ffCone (E F : Fin n → Fin n → Prop) (A : Finset (Fin n)) (L : ℕ) :
    Finset (Fin n) := ball (augAdj E F) A L

/-- A layer is *local* for the augmented graph when each of its instructions touches a set of
qubits that is a clique there (a one- or two-qubit gate, or a measurement together with the
targets of the correction it controls), and distinct instructions of the layer touch disjoint
qubits. -/
structure IsLayer (G : Fin n → Fin n → Prop) (l : List (Instr n)) : Prop where
  /-- Each instruction touches a clique of the augmented graph. -/
  clique : ∀ c ∈ l, ∀ u ∈ c.supp, ∀ v ∈ c.supp, u = v ∨ Adj G u v
  /-- Distinct instructions of a layer touch disjoint qubits. -/
  disj : l.Pairwise (fun c d : Instr n => Disjoint c.supp d.supp)

lemma runInstrs_append (l l' : List (Instr n)) (O : Op n) :
    runInstrs (l ++ l') O = runInstrs l' (runInstrs l O) := by
  induction l generalizing O with
  | nil => rfl
  | cons c cs ih => simpa using ih (c.adj O)

open Classical in
lemma ball_ball (G : Fin n → Fin n → Prop) (A : Finset (Fin n)) (s r : ℕ) :
    ball G (ball G A s) r = ball G A (r + s) := by
  induction r with
  | zero => simp
  | succ r ih =>
      ext v
      rw [mem_ball_succ, ih, show r + 1 + s = (r + s) + 1 by ring, mem_ball_succ]

/-- The induction behind `layerAdj_mem_ball_succ`: the instructions of a layer already processed
can only have enlarged the support inside the radius-`(r+1)` ball, and the remaining
instructions are disjoint from that enlargement. -/
lemma layerAdj_aux {G : Fin n → Fin n → Prop} {A : Finset (Fin n)} {r : ℕ} :
    ∀ (l : List (Instr n)) (T : Finset (Fin n)),
      (∀ c ∈ l, ∀ u ∈ c.supp, ∀ v ∈ c.supp, u = v ∨ Adj G u v) →
      l.Pairwise (fun c d : Instr n => Disjoint c.supp d.supp) →
      (∀ c ∈ l, Disjoint c.supp (T \ ball G A r)) →
      ball G A r ⊆ T → T ⊆ ball G A (r + 1) →
      ∀ {O : Op n}, O ∈ pauliAlg T → runInstrs l O ∈ pauliAlg (ball G A (r + 1)) := by
  classical
  intro l
  induction l with
  | nil => intro T _ _ _ _ hTsup O hO; exact pauliAlg_mono hTsup hO
  | cons c cs ih =>
      intro T hclique hpair hdisj hsub hsup O hO
      have hpair' : cs.Pairwise (fun c d : Instr n => Disjoint c.supp d.supp) :=
        (List.pairwise_cons.mp hpair).2
      have hcd : ∀ d ∈ cs, Disjoint c.supp d.supp := (List.pairwise_cons.mp hpair).1
      by_cases hc : Disjoint c.supp (ball G A r)
      · -- the instruction misses the current support entirely: it does nothing
        have hTc : Disjoint T c.supp := by
          rw [Finset.disjoint_left]
          intro x hxT hxc
          by_cases hxb : x ∈ ball G A r
          · exact (Finset.disjoint_left.mp hc hxc) hxb
          · exact (Finset.disjoint_left.mp (hdisj c (by simp)) hxc)
              (Finset.mem_sdiff.mpr ⟨hxT, hxb⟩)
        rw [runInstrs_cons, c.adj_eq_self_of_disjoint hTc hO]
        exact ih T (fun d hd => hclique d (by simp [hd])) hpair'
          (fun d hd => hdisj d (by simp [hd])) hsub hsup hO
      · -- the instruction touches the current support: it is contained in the next ball
        obtain ⟨u, hu, hub⟩ : ∃ u ∈ c.supp, u ∈ ball G A r := by
          by_contra hcon
          push_neg at hcon
          exact hc (Finset.disjoint_left.mpr fun x hx => hcon x hx)
        have hcsupp : c.supp ⊆ ball G A (r + 1) := by
          intro v hv
          rcases hclique c (by simp) u hu v hv with rfl | hadj
          · exact ball_subset_succ G A r hub
          · exact mem_ball_of_adj hub hadj
        refine ih (T ∪ c.supp) (fun d hd => hclique d (by simp [hd])) hpair' ?_ ?_ ?_
          (c.adj_mem hO)
        · intro d hd
          rw [Finset.disjoint_left]
          intro x hxd hxT
          rcases Finset.mem_union.mp (Finset.mem_sdiff.mp hxT).1 with hxT' | hxc
          · exact (Finset.disjoint_left.mp (hdisj d (by simp [hd])) hxd)
              (Finset.mem_sdiff.mpr ⟨hxT', (Finset.mem_sdiff.mp hxT).2⟩)
          · exact (Finset.disjoint_left.mp (hcd d hd) hxc) hxd
        · exact hsub.trans Finset.subset_union_left
        · exact Finset.union_subset hsup hcsupp

/-- **One layer moves the observable by at most one augmented edge.** -/
theorem layerAdj_mem_ball_succ {G : Fin n → Fin n → Prop} {A : Finset (Fin n)} {r : ℕ}
    {l : List (Instr n)} (hl : IsLayer G l) {O : Op n} (hO : O ∈ pauliAlg (ball G A r)) :
    runInstrs l O ∈ pauliAlg (ball G A (r + 1)) := by
  classical
  refine layerAdj_aux l (ball G A r) hl.clique hl.disj (fun c _ => ?_) (fun _ hx => hx)
    (ball_subset_succ G A r) hO
  simp

/-- **Depth-`L` confinement in the augmented graph.**  An adaptive circuit of `L` local layers
keeps the Heisenberg image of the readout inside the feedforward cone of radius `L`. -/
theorem runLayers_mem_pauliAlg {G : Fin n → Fin n → Prop} :
    ∀ (ls : List (List (Instr n))) {A : Finset (Fin n)}, (∀ l ∈ ls, IsLayer G l) → ∀ {O : Op n},
      O ∈ pauliAlg A → runInstrs ls.flatten O ∈ pauliAlg (ball G A ls.length) := by
  intro ls
  induction ls with
  | nil => intro A _ O hO; simpa using hO
  | cons l rest ih =>
      intro A hls O hO
      have h1 : runInstrs l O ∈ pauliAlg (ball G A 1) :=
        layerAdj_mem_ball_succ (r := 0) (hls l (by simp)) (by simpa using hO)
      have h2 := ih (A := ball G A 1) (fun d hd => hls d (by simp [hd])) h1
      rw [List.flatten_cons, runInstrs_append]
      have hlen : ball G (ball G A 1) rest.length = ball G A (l :: rest).length := by
        rw [ball_ball]
        simp [List.length_cons, Nat.add_comm]
      rwa [hlen] at h2

/-- **The corrected design rule.**  For an adaptive circuit of `L` local layers — unitary gates,
mid-circuit measurements, classically conditioned corrections and noise alike — every parameter
whose generator acts only outside the depth-`L` *feedforward* cone has exactly zero gradient.
This is the replacement for `heisGrad_eq_zero_of_suppOff` in the fault-tolerant setting: the
statement survives, with the cone taken in the augmented graph. -/
theorem heisGrad_eq_zero_of_off_ffCone {E F : Fin n → Fin n → Prop} {A : Finset (Fin n)}
    (ls : List (List (Instr n))) (hls : ∀ l ∈ ls, IsLayer (augAdj E F) l)
    {p : PauliLabel n} (hp : SuppIn p A)
    {g : PauliLabel n} (hg : SuppOff g (ffCone E F A ls.length)) (a : ℂ) (rho : Op n) :
    heisGrad rho (a • W g) (runInstrs ls.flatten (W p)) = 0 := by
  refine heisGrad_of_lie_eq_zero ?_
  have hmem := runLayers_mem_pauliAlg ls hls (W_mem_pauliAlg hp)
  have hcomm := commute_of_mem_off_mem_in
    (Submodule.smul_mem _ a (W_mem_pauliAlgOff hg)) hmem
  rw [Ring.lie_def, hcomm, sub_self]

end Cone
end CMT

import Mathlib

/-!
# Pauli / Weyl operators on `n` qubits

This file sets up a concrete matrix model of the `n`-qubit Pauli operators, which is the
algebraic backbone needed to analyse the Dynamical Lie Algebra (DLA) of a parameterised
quantum circuit.

The computational basis of `(ℂ²)^{⊗ n}` is indexed by bit strings `Bits n = Fin n → ZMod 2`.
A Pauli string is described by a *symplectic label* `p : PauliLabel n = Fin n → ZMod 2 × ZMod 2`,
where `(p j).1` records the `X`-part and `(p j).2` records the `Z`-part on qubit `j`.
The associated (Weyl) operator is

  `W p |u⟩ = (-1)^{∑ j (p j).2 * u j} |u + xpart p⟩`   (written as a matrix `W p u v`).

Up to phases these are exactly the `4 ^ n` Pauli strings; the phase convention is irrelevant for
all the dimension counting done later, so we do not fix Hermitian representatives.
-/

open scoped BigOperators
open Matrix

namespace CMT

/-- Bit strings of length `n`: the computational basis labels of an `n`-qubit register. -/
abbrev Bits (n : ℕ) := Fin n → ZMod 2

/-- Operators on the `n`-qubit register, as matrices in the computational basis. -/
abbrev Op (n : ℕ) := Matrix (Bits n) (Bits n) ℂ

/-- Symplectic labels of Pauli strings: for each qubit, an `X`-exponent and a `Z`-exponent. -/
abbrev PauliLabel (n : ℕ) := Fin n → ZMod 2 × ZMod 2

/-- The sign `(-1)^t` for `t : ZMod 2`. -/
def sgn (t : ZMod 2) : ℂ := if t = 0 then 1 else -1

@[simp] lemma sgn_zero : sgn 0 = 1 := rfl

lemma sgn_ne_zero (t : ZMod 2) : sgn t ≠ 0 := by
  fin_cases t <;> simp [sgn]

lemma sgn_add (s t : ZMod 2) : sgn (s + t) = sgn s * sgn t := by
  fin_cases s <;> fin_cases t <;> simp [sgn]
  all_goals decide +kernel

lemma sgn_one : sgn 1 = -1 := rfl

lemma sgn_eq_cases (t : ZMod 2) : sgn t = 1 ∨ sgn t = -1 := by
  fin_cases t <;> simp [sgn]

variable {n : ℕ}

/-- The `X`-part of a Pauli label, as a bit string. -/
def xpart (p : PauliLabel n) : Bits n := fun j => (p j).1

/-- The `Z`-part of a Pauli label, as a bit string. -/
def zpart (p : PauliLabel n) : Bits n := fun j => (p j).2

@[simp] lemma xpart_add (p q : PauliLabel n) : xpart (p + q) = xpart p + xpart q := rfl
@[simp] lemma zpart_add (p q : PauliLabel n) : zpart (p + q) = zpart p + zpart q := rfl
@[simp] lemma xpart_zero : xpart (0 : PauliLabel n) = 0 := rfl
@[simp] lemma zpart_zero : zpart (0 : PauliLabel n) = 0 := rfl

/-- The `ZMod 2`-valued dot product of two bit strings. -/
def dotB (u v : Bits n) : ZMod 2 := ∑ j, u j * v j

lemma dotB_add_left (u v w : Bits n) : dotB (u + v) w = dotB u w + dotB v w := by
  simp [dotB, add_mul, Finset.sum_add_distrib]

lemma dotB_add_right (u v w : Bits n) : dotB u (v + w) = dotB u v + dotB u w := by
  simp [dotB, mul_add, Finset.sum_add_distrib]

@[simp] lemma dotB_zero_left (u : Bits n) : dotB 0 u = 0 := by simp [dotB]

/-- The Weyl (Pauli string) operator attached to a symplectic label. -/
def W (p : PauliLabel n) : Op n :=
  Matrix.of fun u v => if v = u + xpart p then sgn (dotB (zpart p) u) else 0

@[simp] lemma W_apply (p : PauliLabel n) (u v : Bits n) :
    W p u v = if v = u + xpart p then sgn (dotB (zpart p) u) else 0 := rfl

@[simp] lemma W_zero : (W (0 : PauliLabel n)) = 1 := by
  ext u v
  by_cases h : v = u <;> simp [W, Matrix.one_apply, h, eq_comm]

/-- The Weyl multiplication law: `W p * W q = (-1)^{z(q)·x(p)} W (p+q)`. -/
lemma W_mul (p q : PauliLabel n) :
    W p * W q = sgn (dotB (zpart q) (xpart p)) • W (p + q) := by
  ext u w
  rw [Matrix.mul_apply]
  have : ∀ v : Bits n, W p u v * W q v w
      = if v = u + xpart p then
          (if w = u + xpart p + xpart q then
            sgn (dotB (zpart p) u) * sgn (dotB (zpart q) (u + xpart p)) else 0)
        else 0 := by
    intro v
    by_cases h : v = u + xpart p
    · subst h; simp [W]
    · simp [W, h]
  rw [Finset.sum_congr rfl (fun v _ => this v)]
  rw [Finset.sum_ite_eq' Finset.univ (u + xpart p)]
  simp only [Finset.mem_univ, if_true]
  by_cases hw : w = u + xpart (p + q)
  · have hw2 : w = u + xpart p + xpart q := by rw [hw]; simp [add_assoc]
    rw [if_pos hw2]
    simp only [Matrix.smul_apply, W_apply, smul_eq_mul, if_pos hw]
    rw [dotB_add_right, sgn_add, show zpart (p + q) = zpart p + zpart q from rfl,
      dotB_add_left, sgn_add]
    ring
  · have hw2 : ¬ w = u + xpart p + xpart q := by
      intro h; exact hw (by rw [h]; simp [add_assoc])
    rw [if_neg hw2]
    simp only [Matrix.smul_apply, W_apply, smul_eq_mul, if_neg hw]
    ring

lemma W_ne_zero (p : PauliLabel n) : W p ≠ 0 := by
  intro h
  have h0 := congrFun (congrFun h 0) (0 + xpart p)
  rw [show (W p 0 (0 + xpart p)) = W p 0 (0 + xpart p) from rfl, W_apply, if_pos rfl] at h0
  exact sgn_ne_zero _ h0

/-- In `ZMod 2`, a nonzero element is `1`. -/
lemma zmod_two_ne_zero {t : ZMod 2} (h : t ≠ 0) : t = 1 := by
  revert h; revert t; decide +kernel

/-- Character sum: `∑_u (-1)^{b·u} = 0` for `b ≠ 0`. -/
lemma sum_sgn_dotB (b : Bits n) (hb : b ≠ 0) : ∑ u : Bits n, sgn (dotB b u) = 0 := by
  obtain ⟨j, hj⟩ : ∃ j, b j ≠ 0 := by
    by_contra h
    push_neg at h
    exact hb (funext h)
  set e : Bits n := Pi.single j 1 with he
  have key : ∑ u : Bits n, sgn (dotB b u) = ∑ u : Bits n, sgn (dotB b (u + e)) :=
    (Fintype.sum_equiv (Equiv.addRight e) _ _ (fun u => rfl)).symm
  have hbe : dotB b e = 1 := by
    have hsum : dotB b e = ∑ x : Fin n, b x * (Pi.single j 1 : Bits n) x := rfl
    rw [hsum, Finset.sum_eq_single j]
    · simp [Pi.single_eq_same, zmod_two_ne_zero hj]
    · intro x _ hx; simp [Pi.single_eq_of_ne hx]
    · intro h; exact absurd (Finset.mem_univ j) h
  have step : ∀ u : Bits n, sgn (dotB b (u + e)) = - sgn (dotB b u) := by
    intro u
    rw [dotB_add_right, hbe, sgn_add, sgn_one]
    ring
  have hneg : ∑ u : Bits n, sgn (dotB b u) = - ∑ u : Bits n, sgn (dotB b u) :=
    calc ∑ u : Bits n, sgn (dotB b u) = ∑ u : Bits n, sgn (dotB b (u + e)) := key
      _ = ∑ u : Bits n, -sgn (dotB b u) := Finset.sum_congr rfl (fun u _ => step u)
      _ = - ∑ u : Bits n, sgn (dotB b u) := by simp
  have h2 : (2 : ℂ) * (∑ u : Bits n, sgn (dotB b u)) = 0 := by linear_combination hneg
  simpa using h2

/-! ### Traces and linear independence -/

lemma trace_W_zero_label : Matrix.trace (W (0 : PauliLabel n)) = (2 : ℂ) ^ n := by
  simp [Matrix.trace_one]

lemma trace_W_of_ne_zero {p : PauliLabel n} (hp : p ≠ 0) : Matrix.trace (W p) = 0 := by
  by_cases hx : xpart p = 0
  · have hz : zpart p ≠ 0 := by
      intro hz
      exact hp (funext fun j => Prod.ext (congrFun hx j) (congrFun hz j))
    have : Matrix.trace (W p) = ∑ u : Bits n, sgn (dotB (zpart p) u) := by
      refine Finset.sum_congr rfl ?_
      intro u _
      simp [W, hx]
    rw [this, sum_sgn_dotB _ hz]
  · have : Matrix.trace (W p) = ∑ _u : Bits n, (0 : ℂ) := by
      refine Finset.sum_congr rfl ?_
      intro u _
      have : ¬ u = u + xpart p := by
        intro h
        refine hx (funext fun j => ?_)
        have hj := congrFun h j
        simp only [Pi.add_apply] at hj
        show xpart p j = (0 : ZMod 2)
        revert hj
        generalize (u j) = a
        generalize (xpart p j) = b
        revert a b
        decide +kernel
      simp [W, this]
    simp [this]

lemma trace_W_mul (p q : PauliLabel n) :
    Matrix.trace (W p * W q) = sgn (dotB (zpart q) (xpart p)) * Matrix.trace (W (p + q)) := by
  rw [W_mul, Matrix.trace_smul, smul_eq_mul]

/-- Distinct Weyl operators are trace-orthogonal, hence any family of nonzero scalar
multiples of distinct Weyl operators is `ℝ`-linearly independent. -/
lemma linearIndependent_W (z : PauliLabel n → ℂ) (hz : ∀ p, z p ≠ 0) :
    LinearIndependent ℝ (fun p : PauliLabel n => z p • W p) := by
  classical
  rw [Fintype.linearIndependent_iff]
  intro g hg q
  have hmul : (∑ i : PauliLabel n, (g i : ℝ) • (z i • W i)) * W q = 0 := by
    rw [hg, Matrix.zero_mul]
  have htr : Matrix.trace ((∑ i : PauliLabel n, (g i : ℝ) • (z i • W i)) * W q) = 0 := by
    rw [hmul, Matrix.trace_zero]
  rw [Finset.sum_mul, Matrix.trace_sum] at htr
  have hterm : ∀ i : PauliLabel n,
      Matrix.trace (((g i : ℝ) • (z i • W i)) * W q)
        = if i = q then (g q : ℂ) * z q * sgn (dotB (zpart q) (xpart q)) * (2 : ℂ) ^ n else 0 := by
    intro i
    have hsm : ((g i : ℝ) • (z i • W i)) * W q = ((g i : ℂ) * z i) • (W i * W q) := by
      ext a b
      simp only [Matrix.mul_apply, Matrix.smul_apply, smul_eq_mul, Complex.real_smul,
        Finset.mul_sum]
      exact Finset.sum_congr rfl fun v _ => by ring
    rw [hsm, Matrix.trace_smul, smul_eq_mul, trace_W_mul]
    by_cases hiq : i = q
    · subst hiq
      have : i + i = 0 := by
        funext j
        have h1 : (i j).1 + (i j).1 = 0 := by
          generalize (i j).1 = t; revert t; decide +kernel
        have h2 : (i j).2 + (i j).2 = 0 := by
          generalize (i j).2 = t; revert t; decide +kernel
        exact Prod.ext h1 h2
      rw [this, trace_W_zero_label]
      simp [mul_assoc]
    · have hne : i + q ≠ 0 := by
        intro h
        apply hiq
        funext j
        have h1 := congrArg (fun r : PauliLabel n => (r j).1) h
        have h2 := congrArg (fun r : PauliLabel n => (r j).2) h
        simp only [Pi.add_apply, Prod.fst_add, Prod.snd_add, Pi.zero_apply, Prod.fst_zero,
          Prod.snd_zero] at h1 h2
        have e1 : (i j).1 = (q j).1 := by
          revert h1
          generalize (i j).1 = a
          generalize (q j).1 = b
          revert a b
          decide +kernel
        have e2 : (i j).2 = (q j).2 := by
          revert h2
          generalize (i j).2 = a
          generalize (q j).2 = b
          revert a b
          decide +kernel
        exact Prod.ext e1 e2
      rw [trace_W_of_ne_zero hne, if_neg hiq]
      ring
  rw [Finset.sum_congr rfl (fun i _ => hterm i), Finset.sum_ite_eq' Finset.univ q] at htr
  simp only [Finset.mem_univ, if_true] at htr
  have h2n : ((2 : ℂ) ^ n) ≠ 0 := pow_ne_zero _ two_ne_zero
  have hs := sgn_ne_zero (dotB (zpart q) (xpart q))
  have : (g q : ℂ) = 0 := by
    rcases mul_eq_zero.mp htr with h | h
    · rcases mul_eq_zero.mp h with h' | h'
      · rcases mul_eq_zero.mp h' with h'' | h''
        · exact h''
        · exact absurd h'' (hz q)
      · exact absurd h' hs
    · exact absurd h h2n
  exact_mod_cast this

end CMT

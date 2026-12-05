import RequestProject.Cone
import RequestProject.Estimator

/-!
# Parameters outside the causal cone have *exactly* zero gradient

`RequestProject/Cone.lean` proves that after `L` layers the Heisenberg-evolved observable is
supported inside the ball of radius `L` around the observable's support, and deduces the
observable-aware dimension and variance bounds.  The experiments record a second, sharper
phenomenon: the measured gradient variance of every parameter whose generator lies *outside*
that ball is zero to machine precision, and two topologies that differ only outside the ball
produce numerically identical gradients.

This file proves the exact statement behind those measurements, in the same concrete matrix
model.  The mechanism is that Pauli strings acting on disjoint sets of qubits commute:

* `CMT.Cone.W_mul_comm_of_disjoint` — disjointly supported Weyl operators commute;
* `CMT.Cone.lie_smul_W_coneSpan_eq_zero` — a generator supported off the cone brackets to zero
  against the *whole* cone algebra, hence against every Heisenberg-evolved observable
  (`CMT.Cone.lie_W_coneReach_eq_zero`);
* `CMT.Cone.heisGrad_eq_zero_of_suppOff`, `CMT.Cone.heisGrad_eq_zero_of_coneReach` — therefore
  the Heisenberg-picture gradient `∂ = tr(ρ · i⁅G, O⟧)` of such a parameter vanishes identically,
  in every state and at every parameter value;
* `CMT.Cone.sampleVar_heisGrad_eq_zero` — so its sample variance over any number of draws is
  exactly `0`, which is what "machine zero" measures.

The statement is not vacuous: `CMT.Cone.lie_W_ne_zero_of_symp_one` shows that a generator that
anticommutes with the evolved observable — necessarily one meeting its support, hence inside the
cone — has a nonzero commutator, so the vanishing above is a property of being off the cone and
not an artefact of the model.
-/

open scoped BigOperators
open Matrix

namespace CMT
namespace Cone

variable {n : ℕ}

/-! ### Disjointly supported Pauli strings commute -/

/-- `g` acts trivially on every qubit of `S`: its support misses `S` entirely. -/
def SuppOff (g : PauliLabel n) (S : Finset (Fin n)) : Prop := ∀ j ∈ S, g j = 0

lemma SuppOff.mono {g : PauliLabel n} {S T : Finset (Fin n)} (h : SuppOff g T) (hST : S ⊆ T) :
    SuppOff g S := fun j hj => h j (hST hj)

/-- Two Pauli strings that never act nontrivially on the same qubit commute: their symplectic
form vanishes. -/
lemma symp_eq_zero_of_disjoint {p q : PauliLabel n} (h : ∀ j, p j = 0 ∨ q j = 0) :
    symp p q = 0 := by
  rw [symp]
  refine Finset.sum_eq_zero ?_
  intro j _
  rcases h j with hj | hj <;> rw [hj] <;> simp

/-- A string supported off `S` and a string supported inside `S` commute. -/
lemma symp_eq_zero_of_suppOff {S : Finset (Fin n)} {g p : PauliLabel n}
    (hg : SuppOff g S) (hp : SuppIn p S) : symp g p = 0 := by
  refine symp_eq_zero_of_disjoint ?_
  intro j
  by_cases hj : j ∈ S
  · exact Or.inl (hg j hj)
  · exact Or.inr (by by_contra hc; exact hj (hp j hc))

/-- **Disjointly supported Weyl operators commute.** -/
lemma W_mul_comm_of_disjoint {p q : PauliLabel n} (h : ∀ j, p j = 0 ∨ q j = 0) :
    W p * W q = W q * W p := by
  have h0 := lie_smul_W_of_symp_zero (n := n) (1 : ℂ) (1 : ℂ) (symp_eq_zero_of_disjoint h)
  simp only [one_smul, Ring.lie_def, sub_eq_zero] at h0
  exact h0

/-! ### An off-cone generator brackets to zero against the whole cone algebra -/

open Classical in
/-- **Off-cone generators are invisible to the cone algebra.**  If the Pauli string `g` acts
trivially on every qubit the observable can reach in `r` layers, then `c • W g` commutes with
every element of the cone algebra. -/
theorem lie_smul_W_coneSpan_eq_zero {E : Fin n → Fin n → Prop} {A : Finset (Fin n)} {r : ℕ}
    {g : PauliLabel n} (hg : SuppOff g (ball E A r)) (c : ℂ) {x : Op n}
    (hx : x ∈ coneSpan E A r) : ⁅c • W g, x⁆ = 0 := by
  classical
  refine Submodule.span_induction ?_ ?_ ?_ ?_ hx
  · intro w hw
    simp only [coneFinset, Finset.coe_union, Set.mem_union, Finset.coe_image,
      Finset.coe_filter, Set.mem_image, Finset.mem_univ, true_and] at hw
    obtain ⟨q, hq, rfl⟩ | ⟨q, hq, rfl⟩ := hw
    · rw [show W q = (1 : ℂ) • W q by rw [one_smul]]
      exact lie_smul_W_of_symp_zero c 1 (symp_eq_zero_of_suppOff hg hq)
    · exact lie_smul_W_of_symp_zero c Complex.I (symp_eq_zero_of_suppOff hg hq)
  · exact lie_zero _
  · intro w1 w2 _ _ h1 h2
    rw [lie_add, h1, h2, add_zero]
  · intro a w _ h
    rw [lie_smul, h, smul_zero]

/-- The same statement against the depth-`r` Heisenberg evolution of the observable itself. -/
theorem lie_W_coneReach_eq_zero {E : Fin n → Fin n → Prop} {A : Finset (Fin n)} {r : ℕ}
    {g p : PauliLabel n} (hg : SuppOff g (ball E A r)) (hp : ConeReach E A r p) (c : ℂ) :
    ⁅c • W g, W p⁆ = 0 :=
  lie_smul_W_coneSpan_eq_zero hg c (W_mem_coneSpan_of_coneReach hp)

/-! ### The gradient of an off-cone parameter -/

/-- The Heisenberg-picture gradient of the expectation of the observable `O` in the state `ρ`,
with respect to a parameter whose generator is `G`:  `∂ = tr(ρ · i⁅G, O⁆)`.  This is the quantity
the parameter-shift rule estimates. -/
noncomputable def heisGrad (rho G O : Op n) : ℂ := (rho * (Complex.I • ⁅G, O⁆)).trace

@[simp] lemma heisGrad_of_lie_eq_zero {rho G O : Op n} (h : ⁅G, O⁆ = 0) :
    heisGrad rho G O = 0 := by
  rw [heisGrad, h, smul_zero, mul_zero, Matrix.trace_zero]

/-- **Off-cone parameters have identically zero gradient.**  If the generator of a parameter acts
trivially on every qubit inside the depth-`r` causal cone of the observable, its gradient vanishes
in *every* state and for *every* observable in the cone algebra — exactly, not approximately. -/
theorem heisGrad_eq_zero_of_suppOff {E : Fin n → Fin n → Prop} {A : Finset (Fin n)} {r : ℕ}
    {g : PauliLabel n} (hg : SuppOff g (ball E A r)) (c : ℂ) (rho : Op n) {O : Op n}
    (hO : O ∈ coneSpan E A r) : heisGrad rho (c • W g) O = 0 :=
  heisGrad_of_lie_eq_zero (lie_smul_W_coneSpan_eq_zero hg c hO)

/-- The same for the Heisenberg-evolved observable of a depth-`r` circuit. -/
theorem heisGrad_eq_zero_of_coneReach {E : Fin n → Fin n → Prop} {A : Finset (Fin n)} {r : ℕ}
    {g p : PauliLabel n} (hg : SuppOff g (ball E A r)) (hp : ConeReach E A r p) (c : ℂ)
    (rho : Op n) : heisGrad rho (c • W g) (W p) = 0 :=
  heisGrad_of_lie_eq_zero (lie_W_coneReach_eq_zero hg hp c)

/-- **Machine zero, exactly.**  The measured sample variance of the gradient of an off-cone
parameter, over any number of draws of the state and of the (cone-supported) evolved observable,
is exactly `0`. -/
theorem sampleVar_heisGrad_eq_zero {N : ℕ} {E : Fin n → Fin n → Prop} {A : Finset (Fin n)}
    {r : ℕ} {g : PauliLabel n} (hg : SuppOff g (ball E A r)) (c : ℂ)
    (rho O : Fin N → Op n) (hO : ∀ i, O i ∈ coneSpan E A r) :
    Estimator.sampleVar (fun i => (heisGrad (rho i) (c • W g) (O i)).re) = 0 := by
  have hz : ∀ i : Fin N, (heisGrad (rho i) (c • W g) (O i)).re = 0 := by
    intro i
    rw [heisGrad_eq_zero_of_suppOff hg c (rho i) (hO i), Complex.zero_re]
  simp [Estimator.sampleVar, hz]

/-! ### The vanishing is a property of being off the cone -/

/-- A generator that anticommutes with a Pauli string has a *nonzero* commutator with it, so the
vanishing above is not an artefact of the model.  By `CMT.Cone.symp_overlap` such a generator must
act nontrivially on a qubit in the support of the evolved observable, i.e. it lies inside the
cone. -/
theorem lie_W_ne_zero_of_symp_one {g p : PauliLabel n} (h : symp g p = 1) :
    ⁅W g, W p⁆ ≠ 0 := by
  set a := dotB (zpart p) (xpart g) with ha
  set b := dotB (zpart g) (xpart p) with hb
  have hab : a + b = 1 := by rw [ha, hb, ← symp_eq_dotB]; exact h
  have hcalc : ⁅W g, W p⁆ = (1 * 1 * (sgn a - sgn b)) • W (g + p) := by
    rw [show W g = (1 : ℂ) • W g by rw [one_smul], show W p = (1 : ℂ) • W p by rw [one_smul]]
    simpa using lie_smul_W (1 : ℂ) (1 : ℂ) g p
  have hsab : sgn a - sgn b ≠ 0 := by
    have hcases : ∀ x y : ZMod 2, x + y = 1 → (x = 0 ∧ y = 1) ∨ (x = 1 ∧ y = 0) := by
      decide +kernel
    rcases hcases a b hab with ⟨h1, h2⟩ | ⟨h1, h2⟩ <;> rw [h1, h2] <;> norm_num [sgn]
  rw [hcalc]
  simp only [one_mul, ne_eq, smul_eq_zero, not_or]
  exact ⟨hsab, W_ne_zero _⟩

/-- An off-cone generator does not merely have zero gradient for one observable: it commutes with
every Pauli string the circuit can produce in `r` layers, so no amount of state preparation can
make the parameter matter at that depth. -/
theorem heisGrad_eq_zero_forall_coneReach {E : Fin n → Fin n → Prop} {A : Finset (Fin n)} {r : ℕ}
    {g : PauliLabel n} (hg : SuppOff g (ball E A r)) (c : ℂ) :
    ∀ rho : Op n, ∀ p : PauliLabel n, ConeReach E A r p → heisGrad rho (c • W g) (W p) = 0 :=
  fun rho _ hp => heisGrad_eq_zero_of_coneReach hg hp c rho

end Cone
end CMT

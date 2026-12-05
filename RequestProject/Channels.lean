import RequestProject.OutOfCone

/-!
# Locality of quantum *channels* with respect to the causal cone

`RequestProject/OutOfCone.lean` proves that a *parameter* whose generator lies outside the
depth-`L` causal cone of the readout has identically zero gradient.  This file upgrades that
statement from generators to arbitrary completely positive trace-preserving maps, which is what
is needed to talk about *noise* and about *error correction*:

* `CMT.Cone.pauliAlg S` — the ℂ-algebra spanned by the Pauli strings supported inside `S`
  (closed under products, `pauliAlg_mul_mem`, and adjoints, `conjTranspose_mem_pauliAlg`);
* `CMT.Cone.pauliAlgOff S` — the same for strings supported *off* `S`; the two commute
  (`commute_of_mem_off_mem_in`);
* `CMT.Cone.krausAdj` — the Heisenberg (adjoint) action `O ↦ ∑ᵢ Kᵢ† O Kᵢ` of a channel given in
  Kraus form;
* `CMT.Cone.krausAdj_eq_self_of_off` — **exact insensitivity to off-cone noise**: an arbitrary
  channel whose Kraus operators are supported off `S` leaves every observable in `pauliAlg S`
  *unchanged*, hence leaves the loss (`trace_krausAdj_eq_of_off`) and every gradient
  (`heisGrad_krausAdj_eq_of_off`) exactly unchanged;
* `CMT.Cone.runAdjOff_eq_self` — the same for an arbitrary finite sequence of such channels,
  i.e. for a whole noisy circuit's worth of off-cone noise;
* `CMT.Cone.krausAdj_mem_pauliAlg` — the complementary *locality* statement, that a channel
  supported in `T` maps `pauliAlg S` into `pauliAlg (S ∪ T)`; this is the engine of the
  feedforward analysis in `RequestProject/Adaptive.lean`.

Nothing here assumes the channel is weak, unital, Pauli, or even close to the identity: the
invariance is exact and holds for arbitrary CPTP maps supported off the cone.
-/

open scoped BigOperators
open Matrix

namespace CMT
namespace Cone

variable {n : ℕ}

/-! ### The local Pauli algebras -/

/-- The ℂ-span of the Pauli strings acting only on qubits of `S`. -/
noncomputable def pauliAlg (S : Finset (Fin n)) : Submodule ℂ (Op n) :=
  Submodule.span ℂ {x : Op n | ∃ p : PauliLabel n, SuppIn p S ∧ x = W p}

/-- The ℂ-span of the Pauli strings acting only on qubits *outside* `S`. -/
noncomputable def pauliAlgOff (S : Finset (Fin n)) : Submodule ℂ (Op n) :=
  Submodule.span ℂ {x : Op n | ∃ g : PauliLabel n, SuppOff g S ∧ x = W g}

lemma W_mem_pauliAlg {S : Finset (Fin n)} {p : PauliLabel n} (hp : SuppIn p S) :
    W p ∈ pauliAlg S :=
  Submodule.subset_span ⟨p, hp, rfl⟩

lemma W_mem_pauliAlgOff {S : Finset (Fin n)} {g : PauliLabel n} (hg : SuppOff g S) :
    W g ∈ pauliAlgOff S :=
  Submodule.subset_span ⟨g, hg, rfl⟩

lemma one_mem_pauliAlg (S : Finset (Fin n)) : (1 : Op n) ∈ pauliAlg S := by
  have : SuppIn (0 : PauliLabel n) S := fun j hj => absurd rfl hj
  simpa using W_mem_pauliAlg this

lemma pauliAlg_mono {S T : Finset (Fin n)} (h : S ⊆ T) : pauliAlg S ≤ pauliAlg T := by
  refine Submodule.span_le.mpr ?_
  rintro x ⟨p, hp, rfl⟩
  exact W_mem_pauliAlg (hp.mono h)

/-- A channel supported on a set disjoint from `S` is supported off `S`. -/
lemma pauliAlg_le_pauliAlgOff_of_disjoint {S T : Finset (Fin n)} (h : Disjoint S T) :
    pauliAlg T ≤ pauliAlgOff S := by
  refine Submodule.span_le.mpr ?_
  rintro x ⟨p, hp, rfl⟩
  refine Submodule.subset_span ⟨p, ?_, rfl⟩
  intro j hj
  by_contra hpj
  exact (Finset.disjoint_left.mp h hj) (hp j hpj)

/-! ### `pauliAlg` is a `*`-algebra -/

/-- The adjoint of a Weyl operator is `± ` itself. -/
lemma W_conjTranspose (p : PauliLabel n) :
    (W p)ᴴ = sgn (dotB (zpart p) (xpart p)) • W p := by
  have hx2 : (xpart p) + (xpart p) = 0 := by
    funext j
    have h2 : ∀ a : ZMod 2, a + a = 0 := by decide +kernel
    exact h2 _
  ext u v
  rw [Matrix.conjTranspose_apply, Matrix.smul_apply, smul_eq_mul, W_apply, W_apply]
  by_cases h : u = v + xpart p
  · have h' : v = u + xpart p := by rw [h, add_assoc, hx2, add_zero]
    have hz : dotB (zpart p) v = dotB (zpart p) u + dotB (zpart p) (xpart p) := by
      rw [h', dotB_add_right]
    rw [if_pos h, if_pos h', hz, sgn_add]
    rcases sgn_eq_cases (dotB (zpart p) u) with h1 | h1 <;>
      rcases sgn_eq_cases (dotB (zpart p) (xpart p)) with h2 | h2 <;>
        rw [h1, h2] <;> simp
  · have h' : ¬ v = u + xpart p := fun hc => h (by rw [hc, add_assoc, hx2, add_zero])
    rw [if_neg h, if_neg h']
    simp

lemma W_mul_mem_pauliAlg {S : Finset (Fin n)} {p q : PauliLabel n}
    (hp : SuppIn p S) (hq : SuppIn q S) : W p * W q ∈ pauliAlg S := by
  rw [W_mul]
  exact Submodule.smul_mem _ _ (W_mem_pauliAlg (hp.add hq))

lemma pauliAlg_mul_mem {S : Finset (Fin n)} {x y : Op n}
    (hx : x ∈ pauliAlg S) (hy : y ∈ pauliAlg S) : x * y ∈ pauliAlg S := by
  induction hx using Submodule.span_induction with
  | mem u hu =>
      obtain ⟨p, hp, rfl⟩ := hu
      induction hy using Submodule.span_induction with
      | mem v hv =>
          obtain ⟨q, hq, rfl⟩ := hv
          exact W_mul_mem_pauliAlg hp hq
      | zero => simp
      | add a b _ _ ha hb => rw [mul_add]; exact Submodule.add_mem _ ha hb
      | smul c a _ ha => rw [Matrix.mul_smul]; exact Submodule.smul_mem _ _ ha
  | zero => simp
  | add a b _ _ ha hb => rw [add_mul]; exact Submodule.add_mem _ ha hb
  | smul c a _ ha => rw [Matrix.smul_mul]; exact Submodule.smul_mem _ _ ha

lemma conjTranspose_mem_pauliAlg {S : Finset (Fin n)} {x : Op n} (hx : x ∈ pauliAlg S) :
    xᴴ ∈ pauliAlg S := by
  induction hx using Submodule.span_induction with
  | mem u hu =>
      obtain ⟨p, hp, rfl⟩ := hu
      rw [W_conjTranspose]
      exact Submodule.smul_mem _ _ (W_mem_pauliAlg hp)
  | zero => simp
  | add a b _ _ ha hb => rw [Matrix.conjTranspose_add]; exact Submodule.add_mem _ ha hb
  | smul c a _ ha =>
      rw [Matrix.conjTranspose_smul]
      exact Submodule.smul_mem _ _ ha

lemma conjTranspose_mem_pauliAlgOff {S : Finset (Fin n)} {x : Op n} (hx : x ∈ pauliAlgOff S) :
    xᴴ ∈ pauliAlgOff S := by
  induction hx using Submodule.span_induction with
  | mem u hu =>
      obtain ⟨g, hg, rfl⟩ := hu
      rw [W_conjTranspose]
      exact Submodule.smul_mem _ _ (W_mem_pauliAlgOff hg)
  | zero => simp
  | add a b _ _ ha hb => rw [Matrix.conjTranspose_add]; exact Submodule.add_mem _ ha hb
  | smul c a _ ha =>
      rw [Matrix.conjTranspose_smul]
      exact Submodule.smul_mem _ _ ha

/-! ### Off-support operators commute with on-support operators -/

/-- **Spacetime locality, algebraically.**  Anything supported off `S` commutes with anything
supported inside `S`. -/
theorem commute_of_mem_off_mem_in {S : Finset (Fin n)} {x y : Op n}
    (hx : x ∈ pauliAlgOff S) (hy : y ∈ pauliAlg S) : x * y = y * x := by
  induction hx using Submodule.span_induction with
  | mem u hu =>
      obtain ⟨g, hg, rfl⟩ := hu
      induction hy using Submodule.span_induction with
      | mem v hv =>
          obtain ⟨q, hq, rfl⟩ := hv
          refine W_mul_comm_of_disjoint ?_
          intro j
          by_cases hj : j ∈ S
          · exact Or.inl (hg j hj)
          · exact Or.inr (by by_contra hc; exact hj (hq j hc))
      | zero => simp
      | add a b _ _ ha hb => rw [mul_add, add_mul, ha, hb]
      | smul c a _ ha => rw [Matrix.mul_smul, Matrix.smul_mul, ha]
  | zero => simp
  | add a b _ _ ha hb => rw [add_mul, mul_add, ha, hb]
  | smul c a _ ha => rw [Matrix.smul_mul, Matrix.mul_smul, ha]

/-! ### Channels in Kraus form -/

/-- The Heisenberg (adjoint) action of a channel given by the Kraus operators `K`:
`Φ†(O) = ∑ᵢ Kᵢ† O Kᵢ`. -/
noncomputable def krausAdj {m : ℕ} (K : Fin m → Op n) (O : Op n) : Op n :=
  ∑ i, (K i)ᴴ * O * K i

/-- Trace preservation of the channel, `∑ᵢ Kᵢ† Kᵢ = 1`. -/
def IsTP {m : ℕ} (K : Fin m → Op n) : Prop := ∑ i, (K i)ᴴ * K i = 1

@[simp] lemma krausAdj_one {m : ℕ} {K : Fin m → Op n} (h : IsTP K) :
    krausAdj K (1 : Op n) = 1 := by
  simpa [krausAdj] using h

/-- **Exact insensitivity to off-cone noise.**  An arbitrary trace-preserving channel whose Kraus
operators act only on qubits outside `S` acts as the *identity* on every observable supported
inside `S`.  No approximation, no assumption on the strength or structure of the noise. -/
theorem krausAdj_eq_self_of_off {m : ℕ} {S : Finset (Fin n)} {K : Fin m → Op n}
    (hK : ∀ i, K i ∈ pauliAlgOff S) (htp : IsTP K) {O : Op n} (hO : O ∈ pauliAlg S) :
    krausAdj K O = O := by
  have hterm : ∀ i, (K i)ᴴ * O * K i = O * ((K i)ᴴ * K i) := by
    intro i
    rw [commute_of_mem_off_mem_in (conjTranspose_mem_pauliAlgOff (hK i)) hO, mul_assoc]
  calc krausAdj K O = ∑ i, O * ((K i)ᴴ * K i) := Finset.sum_congr rfl fun i _ => hterm i
    _ = O * ∑ i, (K i)ᴴ * K i := by rw [Finset.mul_sum]
    _ = O := by rw [htp, mul_one]

/-- The loss is exactly unchanged by off-cone noise, in every state. -/
theorem trace_krausAdj_eq_of_off {m : ℕ} {S : Finset (Fin n)} {K : Fin m → Op n}
    (hK : ∀ i, K i ∈ pauliAlgOff S) (htp : IsTP K) (rho : Op n) {O : Op n}
    (hO : O ∈ pauliAlg S) : (rho * krausAdj K O).trace = (rho * O).trace := by
  rw [krausAdj_eq_self_of_off hK htp hO]

/-- Every gradient is exactly unchanged by off-cone noise. -/
theorem heisGrad_krausAdj_eq_of_off {m : ℕ} {S : Finset (Fin n)} {K : Fin m → Op n}
    (hK : ∀ i, K i ∈ pauliAlgOff S) (htp : IsTP K) (rho G : Op n) {O : Op n}
    (hO : O ∈ pauliAlg S) : heisGrad rho G (krausAdj K O) = heisGrad rho G O := by
  rw [krausAdj_eq_self_of_off hK htp hO]

/-! ### Whole noisy circuits: sequences of off-cone channels -/

/-- A finite sequence of channels, each given by its own Kraus family, applied in the Heisenberg
picture. -/
noncomputable def runAdj : List ((k : ℕ) × (Fin k → Op n)) → Op n → Op n
  | [], O => O
  | c :: cs, O => runAdj cs (krausAdj c.2 O)

@[simp] lemma runAdj_nil (O : Op n) : runAdj ([] : List ((k : ℕ) × (Fin k → Op n))) O = O := rfl

@[simp] lemma runAdj_cons (c : (k : ℕ) × (Fin k → Op n))
    (cs : List ((k : ℕ) × (Fin k → Op n))) (O : Op n) :
    runAdj (c :: cs) O = runAdj cs (krausAdj c.2 O) := rfl

/-- **An entire off-cone noise process is invisible.**  Any number of arbitrary channels, each
acting only on qubits outside `S`, together leave every observable supported in `S` unchanged. -/
theorem runAdjOff_eq_self {S : Finset (Fin n)} :
    ∀ (L : List ((k : ℕ) × (Fin k → Op n))),
      (∀ c ∈ L, (∀ i, c.2 i ∈ pauliAlgOff S) ∧ IsTP c.2) →
      ∀ {O : Op n}, O ∈ pauliAlg S → runAdj L O = O := by
  intro L
  induction L with
  | nil => intro _ O _; rfl
  | cons c cs ih =>
      intro h O hO
      obtain ⟨hc1, hc2⟩ := h c (by simp)
      rw [runAdj_cons, krausAdj_eq_self_of_off hc1 hc2 hO]
      exact ih (fun d hd => h d (by simp [hd])) hO

/-- The engineering statement of question (1): under an arbitrary off-cone noise process the
gradient of an off-cone parameter is still *exactly* zero, and the gradient of every other
parameter is exactly what it was in the noiseless circuit. -/
theorem heisGrad_runAdjOff_eq {S : Finset (Fin n)} (L : List ((k : ℕ) × (Fin k → Op n)))
    (hL : ∀ c ∈ L, (∀ i, c.2 i ∈ pauliAlgOff S) ∧ IsTP c.2)
    (rho G : Op n) {O : Op n} (hO : O ∈ pauliAlg S) :
    heisGrad rho G (runAdj L O) = heisGrad rho G O := by
  rw [runAdjOff_eq_self L hL hO]

/-! ### Locality of a channel that *is* supported on the cone -/

/-- A channel supported in `T` maps observables supported in `S` to observables supported in
`S ∪ T`. -/
theorem krausAdj_mem_pauliAlg {m : ℕ} {S T : Finset (Fin n)} {K : Fin m → Op n}
    (hK : ∀ i, K i ∈ pauliAlg T) {O : Op n} (hO : O ∈ pauliAlg S) :
    krausAdj K O ∈ pauliAlg (S ∪ T) := by
  refine Submodule.sum_mem _ fun i _ => ?_
  have h1 : (K i)ᴴ ∈ pauliAlg (S ∪ T) :=
    pauliAlg_mono Finset.subset_union_right (conjTranspose_mem_pauliAlg (hK i))
  have h2 : O ∈ pauliAlg (S ∪ T) := pauliAlg_mono Finset.subset_union_left hO
  have h3 : K i ∈ pauliAlg (S ∪ T) := pauliAlg_mono Finset.subset_union_right (hK i)
  exact pauliAlg_mul_mem (pauliAlg_mul_mem h1 h2) h3

/-! ### Bridge to the cone algebra of `Cone.lean` -/

/-- Every observable the depth-`r` circuit can produce lies in the local algebra of the ball,
so all the statements above apply to it. -/
theorem W_mem_pauliAlg_of_coneReach {E : Fin n → Fin n → Prop} {A : Finset (Fin n)} {r : ℕ}
    {p : PauliLabel n} (h : ConeReach E A r p) : W p ∈ pauliAlg (ball E A r) :=
  W_mem_pauliAlg (suppIn_of_coneReach h)

/-- **Non-uniform protection is sound.**  Take the depth-`L` cone of the readout.  An arbitrary
noise process acting only on qubits outside that cone changes neither the loss nor any gradient
of the circuit: those qubits need no protection at all. -/
theorem cone_noise_irrelevant {E : Fin n → Fin n → Prop} {A : Finset (Fin n)} {L : ℕ}
    (Noise : List ((k : ℕ) × (Fin k → Op n)))
    (hN : ∀ c ∈ Noise, (∀ i, c.2 i ∈ pauliAlgOff (ball E A L)) ∧ IsTP c.2)
    {p : PauliLabel n} (hp : ConeReach E A L p) (rho G : Op n) :
    (rho * runAdj Noise (W p)).trace = (rho * W p).trace ∧
      heisGrad rho G (runAdj Noise (W p)) = heisGrad rho G (W p) := by
  have h := runAdjOff_eq_self Noise hN (W_mem_pauliAlg_of_coneReach hp)
  exact ⟨by rw [h], by rw [h]⟩

end Cone
end CMT

import RequestProject.Cone

/-!
# From the combinatorial cone to the actual Heisenberg evolution of a circuit

`RequestProject/Cone.lean` develops the causal cone as a *combinatorial* object: `ConeReach`
(one bracket with one ansatz generator per layer) and the ball `ball E A r`, with the confinement
theorem `CMT.Cone.suppIn_of_coneReach` and the dimension bound `CMT.Cone.finrank_coneSpan_le`.
What those theorems say about a real circuit depends on one further step, which the manuscript's
companion note flagged as cited rather than derived: that the depth-`L` Heisenberg evolution of
an observable *under the actual gate exponentials* is a combination of Weyl operators with labels
in the cone.

This file proves that step, with no appeal to a formal power-series manipulation done on paper.

The gates are the physical ones: a gate is a Pauli generator label `g` together with a coefficient
`c` (physically `c = -iθ/2`), and the gate unitary is the matrix exponential
`U = exp (c • W g)`, with `U⁻¹ = exp (-(c • W g))` (`CMT.Heis.Gate.Uinv_mul_U`).  The Heisenberg
move is `O ↦ U⁻¹ O U` (`CMT.Heis.Gate.conj`), a layer conjugates by its gates in order
(`CMT.Heis.layerConj`, equal to conjugation by the layer unitary,
`CMT.Heis.layerConj_eq_conj`), and a circuit is a list of layers (`CMT.Heis.circuitConj`).

The three results are:

* `CMT.Heis.gate_conj_mem_coneReachSpan` — one gate, one layer: conjugating a combination of Weyl
  operators with labels in `ConeReach E A r` by `exp (c • W g)`, `g` a generator of the ansatz,
  gives a combination of Weyl operators with labels in `ConeReach E A (r+1)`.  This is the exact
  correspondence with `ConeReach`, whose rule adds one bracket per layer; it is proved from the
  closed form `exp (c • W g) = a·1 + b·W g`, which is itself derived here
  (`CMT.Heis.exp_smul_W_mem_pair`) rather than assumed.
* `CMT.Heis.circuitConj_mem_weylSpan` — the general layered statement: for a depth-`L` circuit
  whose gates are ansatz generators and whose gates *within a layer act on disjoint qubits* (the
  standard meaning of a layer), the evolved observable is a combination of Weyl operators
  supported inside `ball E A L`.  Gates outside the cone are not assumed to be absent: they are
  shown to act trivially, because they commute with everything the observable has become.
* `CMT.Heis.circuitConj_mem_coneSpan` — the same conclusion phrased in the cone algebra
  `CMT.Cone.coneSpan` of the manuscript, so that `CMT.Cone.finrank_coneSpan_le` and the variance
  bound built on it apply to the evolved observable of an actual circuit.

Note on the two statements.  `ConeReach` charges one bracket per layer, so the exact
`ConeReach`-level statement is the one for circuits applying one gate per layer; a layer of
several disjointly supported gates can add several labels, and for those the ball-level statement
is the sharp one.  Both are proved; neither is assumed.
-/

open Matrix NormedSpace
open scoped BigOperators

namespace CMT
namespace Heis

open Cone (SuppIn Adj ball ConeReach coneSpan)

variable {n : ℕ}

/-! ### Weyl operators supported in a set: the algebra they span -/

lemma label_add_self (p : PauliLabel n) : p + p = 0 := by
  funext j
  exact Prod.ext (zmod2_add_self _) (zmod2_add_self _)

lemma suppIn_zero (S : Finset (Fin n)) : SuppIn (0 : PauliLabel n) S := by
  intro j hj; exact absurd rfl hj

/-- A span of a set of matrices closed under multiplication is closed under multiplication. -/
lemma mul_mem_span_of_pairwise {s : Set (Op n)}
    (hs : ∀ x ∈ s, ∀ y ∈ s, x * y ∈ Submodule.span ℂ s)
    {x y : Op n} (hx : x ∈ Submodule.span ℂ s) (hy : y ∈ Submodule.span ℂ s) :
    x * y ∈ Submodule.span ℂ s := by
  induction hx using Submodule.span_induction with
  | mem a ha =>
      induction hy using Submodule.span_induction with
      | mem b hb => exact hs a ha b hb
      | zero => simp
      | add u v _ _ hu hv => rw [mul_add]; exact Submodule.add_mem _ hu hv
      | smul c u _ hu => rw [Matrix.mul_smul]; exact Submodule.smul_mem _ _ hu
  | zero => simp
  | add u v _ _ hu hv => rw [add_mul]; exact Submodule.add_mem _ hu hv
  | smul c u _ hu => rw [Matrix.smul_mul]; exact Submodule.smul_mem _ _ hu

open scoped Matrix.Norms.Operator in
/-- **The exponential of an operator stays inside any multiplicatively closed subspace.**  The
partial sums of the exponential series lie in the subspace, and a subspace of a finite-dimensional
space is closed.  This is the only analytic ingredient in the file. -/
lemma exp_mem_of_mul_closed (V : Submodule ℂ (Op n)) (h1 : (1 : Op n) ∈ V)
    (hmul : ∀ x ∈ V, ∀ y ∈ V, x * y ∈ V) {x : Op n} (hx : x ∈ V) : exp x ∈ V := by
  have hpow : ∀ k : ℕ, x ^ k ∈ V := by
    intro k
    induction k with
    | zero => simpa using h1
    | succ k ih => rw [pow_succ]; exact hmul _ ih _ hx
  have hsum : HasSum (fun k : ℕ => (expSeries ℂ (Op n) k) fun _ => x) (exp x) :=
    expSeries_hasSum_exp x
  refine V.closed_of_finiteDimensional.mem_of_tendsto hsum.tendsto_sum_nat ?_
  filter_upwards with N
  refine Submodule.sum_mem _ fun k _ => ?_
  rw [expSeries_apply_eq]
  exact Submodule.smul_mem _ _ (hpow k)

/-- The `ℂ`-span of the Weyl operators supported inside `S`. -/
noncomputable def weylSpan (S : Finset (Fin n)) : Submodule ℂ (Op n) :=
  Submodule.span ℂ {A : Op n | ∃ p : PauliLabel n, SuppIn p S ∧ A = W p}

lemma W_mem_weylSpan {S : Finset (Fin n)} {p : PauliLabel n} (h : SuppIn p S) :
    W p ∈ weylSpan S :=
  Submodule.subset_span ⟨p, h, rfl⟩

lemma one_mem_weylSpan (S : Finset (Fin n)) : (1 : Op n) ∈ weylSpan S := by
  have h := W_mem_weylSpan (S := S) (suppIn_zero S)
  rwa [W_zero] at h

lemma weylSpan_mono {S T : Finset (Fin n)} (h : S ⊆ T) : weylSpan S ≤ weylSpan T := by
  rw [weylSpan, Submodule.span_le]
  rintro A ⟨p, hp, rfl⟩
  exact W_mem_weylSpan (hp.mono h)

lemma mul_mem_weylSpan {S : Finset (Fin n)} {x y : Op n}
    (hx : x ∈ weylSpan S) (hy : y ∈ weylSpan S) : x * y ∈ weylSpan S := by
  refine mul_mem_span_of_pairwise ?_ hx hy
  rintro a ⟨p, hp, rfl⟩ b ⟨q, hq, rfl⟩
  rw [W_mul]
  exact Submodule.smul_mem _ _ (W_mem_weylSpan (hp.add hq))

/-- The exponential of an operator supported in `S` is again supported in `S`. -/
lemma exp_mem_weylSpan {S : Finset (Fin n)} {x : Op n} (hx : x ∈ weylSpan S) :
    exp x ∈ weylSpan S :=
  exp_mem_of_mul_closed _ (one_mem_weylSpan S) (fun _ hx _ hy => mul_mem_weylSpan hx hy) hx

/-! ### The closed form of a gate exponential -/

/-- **A gate unitary is a combination of the identity and its own Pauli string.**  This is the
closed form `exp(-iθP/2) = cos(θ/2)·1 - i sin(θ/2)·P` in the only form it is needed here: the
exponential lies in the two-dimensional span of `1` and `W q`.  It is derived from `W q · W q =
±1` and the exponential series, not assumed. -/
lemma exp_smul_W_mem_pair (c : ℂ) (q : PauliLabel n) :
    ∃ a b : ℂ, exp (c • W q) = a • (1 : Op n) + b • W q := by
  have hone : (1 : Op n) ∈ ({1, W q} : Set (Op n)) := by simp
  have hWq : W q ∈ ({1, W q} : Set (Op n)) := by simp
  have hsq : W q * W q = sgn (dotB (zpart q) (xpart q)) • (1 : Op n) := by
    rw [W_mul, label_add_self, W_zero]
  have hmul : ∀ x ∈ ({1, W q} : Set (Op n)), ∀ y ∈ ({1, W q} : Set (Op n)),
      x * y ∈ Submodule.span ℂ ({1, W q} : Set (Op n)) := by
    rintro x (rfl | rfl) y (rfl | rfl)
    · rw [one_mul]; exact Submodule.subset_span hone
    · rw [one_mul]; exact Submodule.subset_span hWq
    · rw [mul_one]; exact Submodule.subset_span hWq
    · rw [hsq]; exact Submodule.smul_mem _ _ (Submodule.subset_span hone)
  have hV : exp (c • W q) ∈ Submodule.span ℂ ({1, W q} : Set (Op n)) :=
    exp_mem_of_mul_closed _ (Submodule.subset_span hone)
      (fun x hx y hy => mul_mem_span_of_pairwise hmul hx hy)
      (Submodule.smul_mem _ _ (Submodule.subset_span hWq))
  obtain ⟨a, b, hab⟩ := Submodule.mem_span_pair.mp hV
  exact ⟨a, b, hab.symm⟩

/-! ### Gates, layers, circuits -/

/-- A gate of the ansatz: a Pauli generator label together with a coefficient.  The gate unitary
is `exp (coeff • W label)`; physically `coeff = -iθ/2` with `W label` the Pauli string of the
generator. -/
structure Gate (n : ℕ) where
  /-- The Pauli string generating the gate. -/
  label : PauliLabel n
  /-- The coefficient in the exponent (physically `-iθ/2`). -/
  coeff : ℂ

/-- The gate unitary. -/
noncomputable def Gate.U (g : Gate n) : Op n := exp (g.coeff • W g.label)

/-- The inverse (adjoint) gate unitary. -/
noncomputable def Gate.Uinv (g : Gate n) : Op n := exp (-(g.coeff • W g.label))

lemma Gate.Uinv_mul_U (g : Gate n) : g.Uinv * g.U = 1 := by
  rw [Gate.Uinv, Gate.U, ← Matrix.exp_add_of_commute _ _
    (Commute.neg_left (Commute.refl (g.coeff • W g.label))), neg_add_cancel, exp_zero]

lemma Gate.U_mul_Uinv (g : Gate n) : g.U * g.Uinv = 1 := by
  rw [Gate.Uinv, Gate.U, ← Matrix.exp_add_of_commute _ _
    (Commute.neg_right (Commute.refl (g.coeff • W g.label))), add_neg_cancel, exp_zero]

/-- The Heisenberg move of one gate: `O ↦ U⁻¹ O U`. -/
noncomputable def Gate.conj (g : Gate n) (O : Op n) : Op n := g.Uinv * O * g.U

/-- A layer conjugates the observable by its gates, in order. -/
noncomputable def layerConj (l : List (Gate n)) (O : Op n) : Op n :=
  l.foldl (fun O g => g.conj O) O

/-- The unitary of a layer. -/
noncomputable def layerU (l : List (Gate n)) : Op n := (l.map Gate.U).prod

/-- The inverse unitary of a layer. -/
noncomputable def layerUinv (l : List (Gate n)) : Op n := (l.reverse.map Gate.Uinv).prod

/-- `layerConj` really is conjugation by the layer unitary. -/
lemma layerConj_eq_conj (l : List (Gate n)) (O : Op n) :
    layerConj l O = layerUinv l * O * layerU l := by
  induction l generalizing O with
  | nil => simp [layerConj, layerUinv, layerU]
  | cons g l ih =>
      have h1 : layerConj (g :: l) O = layerConj l (g.conj O) := rfl
      rw [h1, ih]
      simp only [layerUinv, layerU, List.reverse_cons, List.map_append, List.prod_append,
        List.map_cons, List.prod_cons, List.map_nil, List.prod_nil, mul_one, Gate.conj]
      simp [mul_assoc]

lemma layerUinv_mul_layerU (l : List (Gate n)) : layerUinv l * layerU l = 1 := by
  induction l with
  | nil => simp [layerUinv, layerU]
  | cons g l ih =>
      simp only [layerUinv, layerU, List.reverse_cons, List.map_append, List.prod_append,
        List.map_cons, List.prod_cons, List.map_nil, List.prod_nil, mul_one]
      calc (l.reverse.map Gate.Uinv).prod * g.Uinv * (g.U * (l.map Gate.U).prod)
          = (l.reverse.map Gate.Uinv).prod * (g.Uinv * g.U) * (l.map Gate.U).prod := by
            simp [mul_assoc]
        _ = 1 := by rw [g.Uinv_mul_U, mul_one]; exact ih

/-- A circuit is a list of layers; the Heisenberg picture applies them in the given order. -/
noncomputable def circuitConj (ls : List (List (Gate n))) (O : Op n) : Op n :=
  ls.foldl (fun O l => layerConj l O) O

/-! ### Gates that do not touch the observable act trivially -/

/-- Two labels with disjoint supports. -/
def SuppDisjoint (p q : PauliLabel n) : Prop := ∀ j, p j ≠ 0 → q j = 0

lemma symp_eq_zero_of_suppDisjoint {p q : PauliLabel n} (h : SuppDisjoint p q) :
    symp p q = 0 := by
  rw [symp]
  refine Finset.sum_eq_zero fun j _ => ?_
  by_cases hpj : p j = 0
  · rw [hpj]; simp
  · rw [h j hpj]; simp

lemma commute_W_of_symp_zero {p q : PauliLabel n} (h : symp p q = 0) :
    Commute (W p) (W q) := by
  have hlie := lie_smul_W_of_symp_zero (n := n) 1 1 h
  rw [one_smul, one_smul, Ring.lie_def, sub_eq_zero] at hlie
  exact hlie

/-- A Weyl operator whose support misses `S` commutes with everything supported in `S`. -/
lemma commute_W_of_mem_weylSpan {S : Finset (Fin n)} {q : PauliLabel n}
    (hq : ∀ j, q j ≠ 0 → j ∉ S) {O : Op n} (hO : O ∈ weylSpan S) : Commute (W q) O := by
  induction hO using Submodule.span_induction with
  | mem a ha =>
      obtain ⟨p, hp, rfl⟩ := ha
      refine commute_W_of_symp_zero (symp_eq_zero_of_suppDisjoint ?_)
      intro j hj
      by_contra hpj
      exact hq j hj (hp j hpj)
  | zero => exact Commute.zero_right _
  | add u v _ _ hu hv => exact hu.add_right hv
  | smul c u _ hu => exact hu.smul_right c

/-- A gate whose Pauli string commutes with the observable leaves it unchanged. -/
lemma gate_conj_eq_of_commute {g : Gate n} {O : Op n} (h : Commute (W g.label) O) :
    g.conj O = O := by
  have hX : Commute (g.coeff • W g.label) O := h.smul_left _
  have hU : Commute g.U O := hX.exp_left
  have hUinv : Commute g.Uinv O := (hX.neg_left).exp_left
  calc g.conj O = g.Uinv * O * g.U := rfl
    _ = O * (g.Uinv * g.U) := by rw [hUinv.eq, mul_assoc]
    _ = O := by rw [g.Uinv_mul_U, mul_one]

/-! ### One gate: the exact `ConeReach` step -/

/-- The `ℂ`-span of the Weyl operators whose labels are reachable in the depth-`r` cone. -/
noncomputable def coneReachSpan (E : Fin n → Fin n → Prop) (A : Finset (Fin n)) (r : ℕ) :
    Submodule ℂ (Op n) :=
  Submodule.span ℂ {X : Op n | ∃ p : PauliLabel n, ConeReach E A r p ∧ X = W p}

lemma W_mem_coneReachSpan {E : Fin n → Fin n → Prop} {A : Finset (Fin n)} {r : ℕ}
    {p : PauliLabel n} (h : ConeReach E A r p) : W p ∈ coneReachSpan E A r :=
  Submodule.subset_span ⟨p, h, rfl⟩

/-- Every product `U' · W p · U` with `U, U'` in the span of `1` and `W q` is a combination of
`W p` and `W (p+q)`.  This is the nested-commutator expansion of a conjugation by a gate
exponential, in closed form: the only labels it can produce are the original one and the sum with
the gate's label. -/
lemma conj_pair_mem {M : Submodule ℂ (Op n)} {p q : PauliLabel n}
    (hp : W p ∈ M) (hpq : W (p + q) ∈ M) (a b a' b' : ℂ) :
    (a' • (1 : Op n) + b' • W q) * W p * (a • (1 : Op n) + b • W q) ∈ M := by
  have hpqq : p + q + q = p := by rw [add_assoc, label_add_self, add_zero]
  have e1 : W p * W q = sgn (dotB (zpart q) (xpart p)) • W (p + q) := W_mul p q
  have e2 : W q * W p = sgn (dotB (zpart p) (xpart q)) • W (p + q) := by
    rw [W_mul q p, add_comm q p]
  have e3 : W q * (W p * W q)
      = (sgn (dotB (zpart q) (xpart p)) * sgn (dotB (zpart (p + q)) (xpart q))) • W p := by
    rw [e1, Matrix.mul_smul, W_mul, add_comm q (p + q), hpqq, smul_smul]
  have expand : (a' • (1 : Op n) + b' • W q) * W p * (a • (1 : Op n) + b • W q)
      = (a * a') • W p + (a * b') • (W q * W p) + (b * a') • (W p * W q)
        + (b * b') • (W q * (W p * W q)) := by
    simp only [add_mul, mul_add, Matrix.smul_mul, Matrix.mul_smul, one_mul, mul_one, smul_smul,
      mul_assoc]
    abel
  rw [expand, e3, e1, e2, smul_smul, smul_smul, smul_smul]
  exact M.add_mem (M.add_mem (M.add_mem (M.smul_mem _ hp) (M.smul_mem _ hpq))
    (M.smul_mem _ hpq)) (M.smul_mem _ hp)

/-- **One layer of one gate, at the level of labels.**  Conjugating a combination of Weyl
operators with labels reachable in the depth-`r` cone by an actual gate exponential of an ansatz
generator produces a combination of Weyl operators with labels reachable in the depth-`(r+1)`
cone.  This is the physical content of the `ConeReach` step rule. -/
theorem gate_conj_mem_coneReachSpan {E : Fin n → Fin n → Prop} {A : Finset (Fin n)} {r : ℕ}
    {g : Gate n} (hg : IsGen E g.label) {O : Op n} (hO : O ∈ coneReachSpan E A r) :
    g.conj O ∈ coneReachSpan E A (r + 1) := by
  obtain ⟨a, b, hab⟩ := exp_smul_W_mem_pair g.coeff g.label
  obtain ⟨a', b', hab'⟩ := exp_smul_W_mem_pair (-g.coeff) g.label
  have hUinv : g.Uinv = a' • (1 : Op n) + b' • W g.label := by
    rw [Gate.Uinv, ← neg_smul]; exact hab'
  have hU : g.U = a • (1 : Op n) + b • W g.label := hab
  induction hO using Submodule.span_induction with
  | mem x hx =>
      obtain ⟨p, hp, rfl⟩ := hx
      by_cases hsymp : symp p g.label = 0
      · have hcomm : Commute (W g.label) (W p) := (commute_W_of_symp_zero hsymp).symm
        rw [gate_conj_eq_of_commute hcomm]
        exact W_mem_coneReachSpan (ConeReach.idle hp)
      · have hone : symp p g.label = 1 := zmod_two_ne_zero hsymp
        show g.Uinv * W p * g.U ∈ _
        rw [hUinv, hU]
        exact conj_pair_mem (W_mem_coneReachSpan (ConeReach.idle hp))
          (W_mem_coneReachSpan (ConeReach.step hp hg hone)) a b a' b'
  | zero => simp only [Gate.conj, Matrix.mul_zero, Matrix.zero_mul]; exact Submodule.zero_mem _
  | add u v _ _ hu hv =>
      have : g.conj (u + v) = g.conj u + g.conj v := by
        simp [Gate.conj, mul_add, add_mul]
      rw [this]; exact Submodule.add_mem _ hu hv
  | smul c u _ hu =>
      have : g.conj (c • u) = c • g.conj u := by
        simp [Gate.conj]
      rw [this]; exact Submodule.smul_mem _ _ hu

/-! ### A full layer: supports -/

open Classical in
/-- The support of a label, as a finite set. -/
noncomputable def suppFinset (p : PauliLabel n) : Finset (Fin n) :=
  Finset.univ.filter (fun j => p j ≠ 0)

open Classical in
lemma mem_suppFinset {p : PauliLabel n} {j : Fin n} : j ∈ suppFinset p ↔ p j ≠ 0 := by
  simp [suppFinset]

lemma suppIn_suppFinset (p : PauliLabel n) : SuppIn p (suppFinset p) := by
  intro j hj; exact mem_suppFinset.mpr hj

/-- One gate supported in `S` keeps the observable inside `S`. -/
lemma gate_conj_mem_weylSpan {S : Finset (Fin n)} {g : Gate n} (hg : SuppIn g.label S)
    {O : Op n} (hO : O ∈ weylSpan S) : g.conj O ∈ weylSpan S := by
  have hX : g.coeff • W g.label ∈ weylSpan S :=
    Submodule.smul_mem _ _ (W_mem_weylSpan hg)
  exact mul_mem_weylSpan
    (mul_mem_weylSpan (exp_mem_weylSpan (Submodule.neg_mem _ hX)) hO) (exp_mem_weylSpan hX)

/-- A generator that is not contained in the ball of radius `r+1` cannot touch the ball of
radius `r`: its support is either a single qubit or the two endpoints of an active edge, and an
endpoint inside `ball r` would put the other endpoint inside `ball (r+1)`. -/
lemma isGen_disjoint_ball {E : Fin n → Fin n → Prop} {A : Finset (Fin n)} {r : ℕ}
    {q : PauliLabel n} (hg : IsGen E q) {j₀ : Fin n} (hj₀ : q j₀ ≠ 0)
    (hout : j₀ ∉ ball E A (r + 1)) : ∀ j, q j ≠ 0 → j ∉ ball E A r := by
  intro j hj hmem
  have hj1 : j ∈ ball E A (r + 1) := Cone.ball_subset_succ E A r hmem
  rcases Cone.isGen_supp hg with ⟨v, hv⟩ | ⟨u, v, hE, huv⟩
  · have h1 : j = v := hv j hj
    have h2 : j₀ = v := hv j₀ hj₀
    exact hout (h2 ▸ h1 ▸ hj1)
  · by_cases hjj : j = j₀
    · exact hout (hjj ▸ hj1)
    · have hju := huv j hj
      have hj0u := huv j₀ hj₀
      have hadj : Adj E j j₀ := by
        rcases hju with rfl | rfl
        · rcases hj0u with h | h
          · exact absurd h.symm hjj
          · subst h; exact Or.inl hE
        · rcases hj0u with h | h
          · subst h; exact Or.inr hE
          · exact absurd h.symm hjj
      exact hout (Cone.mem_ball_of_adj hmem hadj)

/-- **One layer.**  Auxiliary form, carrying the set `S` the observable currently lives in: it
starts as `ball r`, grows only by the supports of the gates that touch it, and never leaves
`ball (r+1)`.  The hypothesis on the gates still to be applied is that they meet `S` only inside
`ball r`, which is what pairwise disjointness of the layer's gates preserves. -/
lemma layerConj_mem_aux (E : Fin n → Fin n → Prop) (A : Finset (Fin n)) (r : ℕ) :
    ∀ (l : List (Gate n)) (S : Finset (Fin n)) (O : Op n),
      (∀ g ∈ l, IsGen E g.label) →
      l.Pairwise (fun g h => SuppDisjoint g.label h.label) →
      S ⊆ ball E A (r + 1) →
      (∀ g ∈ l, ∀ j, g.label j ≠ 0 → j ∈ S → j ∈ ball E A r) →
      O ∈ weylSpan S →
      layerConj l O ∈ weylSpan (ball E A (r + 1)) := by
  classical
  intro l
  induction l with
  | nil =>
      intro S O _ _ hS _ hO
      exact weylSpan_mono hS hO
  | cons g l ih =>
      intro S O hgen hpair hS htouch hO
      have hstep : layerConj (g :: l) O = layerConj l (g.conj O) := rfl
      rw [hstep]
      by_cases hin : ∀ j, g.label j ≠ 0 → j ∈ ball E A (r + 1)
      · refine ih (S ∪ suppFinset g.label) (g.conj O)
          (fun h hh => hgen h (List.mem_cons_of_mem _ hh)) hpair.of_cons ?_ ?_ ?_
        · intro j hj
          rcases Finset.mem_union.mp hj with hj | hj
          · exact hS hj
          · exact hin j (mem_suppFinset.mp hj)
        · intro h hh j hjl hjS
          rcases Finset.mem_union.mp hjS with hjS | hjg
          · exact htouch h (List.mem_cons_of_mem _ hh) j hjl hjS
          · have hgj : g.label j ≠ 0 := mem_suppFinset.mp hjg
            have hdisj : SuppDisjoint g.label h.label :=
              (List.pairwise_cons.mp hpair).1 h hh
            exact absurd (hdisj j hgj) hjl
        · refine gate_conj_mem_weylSpan ?_
            (weylSpan_mono Finset.subset_union_left hO)
          intro j hj
          exact Finset.mem_union_right _ (mem_suppFinset.mpr hj)
      · push_neg at hin
        obtain ⟨j₀, hj₀, hout⟩ := hin
        have hdisjball := isGen_disjoint_ball (hgen g List.mem_cons_self) hj₀ hout
        have hdisjS : ∀ j, g.label j ≠ 0 → j ∉ S := by
          intro j hj hjS
          exact hdisjball j hj (htouch g List.mem_cons_self j hj hjS)
        have hcomm : Commute (W g.label) O := commute_W_of_mem_weylSpan hdisjS hO
        rw [gate_conj_eq_of_commute hcomm]
        exact ih S O (fun h hh => hgen h (List.mem_cons_of_mem _ hh)) hpair.of_cons hS
          (fun h hh => htouch h (List.mem_cons_of_mem _ hh)) hO

/-- **One layer of a real circuit moves the observable by at most one edge.**  If every gate of
the layer is an ansatz generator and the gates act on pairwise disjoint qubits, then an observable
supported inside `ball r` becomes a combination of Weyl operators supported inside
`ball (r+1)`. -/
theorem layerConj_mem_weylSpan (E : Fin n → Fin n → Prop) (A : Finset (Fin n)) (r : ℕ)
    (l : List (Gate n)) (hgen : ∀ g ∈ l, IsGen E g.label)
    (hpair : l.Pairwise (fun g h => SuppDisjoint g.label h.label))
    {O : Op n} (hO : O ∈ weylSpan (ball E A r)) :
    layerConj l O ∈ weylSpan (ball E A (r + 1)) :=
  layerConj_mem_aux E A r l (ball E A r) O hgen hpair (Cone.ball_subset_succ E A r)
    (fun _ _ _ _ hj => hj) hO

/-- **The depth-`L` Heisenberg evolution of a real circuit stays inside the causal cone.**  For a
circuit of `L` layers of ansatz generators, with the gates of each layer acting on disjoint
qubits, the evolved observable is a `ℂ`-combination of Weyl operators supported inside
`ball E A L`, where `A` is the support of the observable. -/
theorem circuitConj_mem_weylSpan (E : Fin n → Fin n → Prop) (A : Finset (Fin n)) :
    ∀ (ls : List (List (Gate n))) (r : ℕ) (O : Op n),
      (∀ l ∈ ls, ∀ g ∈ l, IsGen E g.label) →
      (∀ l ∈ ls, l.Pairwise (fun g h => SuppDisjoint g.label h.label)) →
      O ∈ weylSpan (ball E A r) →
      circuitConj ls O ∈ weylSpan (ball E A (r + ls.length)) := by
  intro ls
  induction ls with
  | nil => intro r O _ _ hO; simpa [circuitConj] using hO
  | cons l ls ih =>
      intro r O hgen hpair hO
      have hstep : circuitConj (l :: ls) O = circuitConj ls (layerConj l O) := rfl
      have h1 : layerConj l O ∈ weylSpan (ball E A (r + 1)) :=
        layerConj_mem_weylSpan E A r l (hgen l List.mem_cons_self)
          (hpair l List.mem_cons_self) hO
      have h2 := ih (r + 1) (layerConj l O)
        (fun m hm => hgen m (List.mem_cons_of_mem _ hm))
        (fun m hm => hpair m (List.mem_cons_of_mem _ hm)) h1
      rw [hstep]
      have : r + 1 + ls.length = r + (l :: ls).length := by simp [List.length_cons]; omega
      rwa [this] at h2

/-! ### The bridge to the cone algebra of the manuscript -/

lemma coneSpan_I_smul {E : Fin n → Fin n → Prop} {A : Finset (Fin n)} {r : ℕ} {x : Op n}
    (hx : x ∈ coneSpan E A r) : Complex.I • x ∈ coneSpan E A r := by
  classical
  induction hx using Submodule.span_induction with
  | mem y hy =>
      simp only [Cone.coneFinset, Finset.coe_union, Set.mem_union, Finset.coe_image,
        Finset.coe_filter, Set.mem_image, Finset.mem_univ, true_and] at hy
      obtain ⟨q, hq, rfl⟩ | ⟨q, hq, rfl⟩ := hy
      · exact Cone.I_smul_W_mem_coneSpan hq
      · have : Complex.I • Complex.I • W q = (-1 : ℝ) • W q := by
          rw [smul_smul]
          norm_num
        rw [this]
        exact Submodule.smul_mem _ _ (Cone.W_mem_coneSpan hq)
  | zero => simp
  | add u v _ _ hu hv => rw [smul_add]; exact Submodule.add_mem _ hu hv
  | smul c u _ hu =>
      have : Complex.I • (c • u) = c • (Complex.I • u) := by
        rw [smul_comm]
      rw [this]; exact Submodule.smul_mem _ _ hu

/-- Everything in the `ℂ`-span of the Weyl operators supported in the cone lies in the cone
algebra `CMT.Cone.coneSpan` of the manuscript. -/
lemma mem_coneSpan_of_mem_weylSpan {E : Fin n → Fin n → Prop} {A : Finset (Fin n)} {r : ℕ}
    {x : Op n} (hx : x ∈ weylSpan (ball E A r)) : x ∈ coneSpan E A r := by
  induction hx using Submodule.span_induction with
  | mem y hy =>
      obtain ⟨p, hp, rfl⟩ := hy
      exact Cone.W_mem_coneSpan hp
  | zero => exact Submodule.zero_mem _
  | add u v _ _ hu hv => exact Submodule.add_mem _ hu hv
  | smul c u _ hu => exact complex_smul_mem c u _ hu (coneSpan_I_smul hu)

/-- **The physical reading of the cone theorems.**  The depth-`L` Heisenberg evolution of an
observable supported on `A`, under the actual gate exponentials of a layered circuit whose gates
are ansatz generators acting on disjoint qubits within each layer, lies in the cone algebra
`CMT.Cone.coneSpan E A L`.  Combined with `CMT.Cone.finrank_coneSpan_le` this says that the
evolved observable lives in a space of real dimension at most `2 · 4 ^ |ball E A L|`, which is
the hypothesis under which the observable-aware variance bound
`CMT.Cone.gradient_variance_cone_lower_bound` is stated. -/
theorem circuitConj_mem_coneSpan (E : Fin n → Fin n → Prop) (A : Finset (Fin n))
    (ls : List (List (Gate n))) (O : Op n)
    (hgen : ∀ l ∈ ls, ∀ g ∈ l, IsGen E g.label)
    (hpair : ∀ l ∈ ls, l.Pairwise (fun g h => SuppDisjoint g.label h.label))
    (hO : O ∈ weylSpan A) :
    circuitConj ls O ∈ coneSpan E A ls.length := by
  have h0 : O ∈ weylSpan (ball E A 0) := by simpa using hO
  have := circuitConj_mem_weylSpan E A ls 0 O hgen hpair h0
  rw [zero_add] at this
  exact mem_coneSpan_of_mem_weylSpan this

/-! ### The hypotheses are satisfiable: a worked instance -/

/-- A depth-one circuit consisting of a single entangling gate `exp(c · Z_j Z_k)` on an active
edge, applied to the observable `Z_j`.  The evolved observable lies in the depth-one cone algebra
of the observable's support.  This records that the hypotheses of
`circuitConj_mem_coneSpan` are satisfiable, so that the theorem is not vacuous. -/
lemma depth_one_edge_gate_mem_coneSpan {E : Fin n → Fin n → Prop} {j k : Fin n} (hE : E j k)
    (c : ℂ) :
    circuitConj [[⟨sq j 0 1 + sq k 0 1, c⟩]] (W (sq j 0 1)) ∈ coneSpan E {j} 1 := by
  have h := circuitConj_mem_coneSpan E {j} [[⟨sq j 0 1 + sq k 0 1, c⟩]] (W (sq j 0 1))
    (by
      intro l hl g hg
      simp only [List.mem_singleton] at hl
      subst hl
      simp only [List.mem_singleton] at hg
      subst hg
      exact Or.inr (Or.inr (Or.inr ⟨j, k, hE, rfl⟩)))
    (by
      intro l hl
      simp only [List.mem_singleton] at hl
      subst hl
      simp)
    (W_mem_weylSpan (by
      intro i hi
      rw [Finset.mem_singleton]
      by_contra hij
      exact hi (sq_apply_ne hij 0 1)))
  simpa using h

end Heis
end CMT

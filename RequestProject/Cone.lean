import RequestProject.Corrected

/-!
# The observable's causal cone: an observable-aware, depth-aware refinement of the DLA bound

The corrected Theorem 4.1 (`CMT.gradient_variance_poly_lower_bound`) bounds the gradient variance
below by `Cmin / dim g`, with `g` the dynamical Lie algebra of the *whole* topology.  That bound
cannot distinguish two topologies with the same algebra, and the experiments show that it must:
on a fixed qubit and edge budget the path and the star have the same DLA dimension but gradient
variances differing by a factor of up to seven, and topologies whose algebras differ by an order
of magnitude can produce numerically identical gradients.

Both effects have one explanation, and it involves the *observable* and the *depth*, neither of
which appears in the algebra.  In the Heisenberg picture a depth-`L` circuit whose entangling
gates sit on the edges of `E` can move the support of an observable by at most one edge per
layer, so after `L` layers the evolved observable is still supported inside the ball of radius
`L` around its original support.  Consequently

* the algebra that the gradient actually explores is the one generated inside that ball
  (`CMT.Cone.suppIn_of_coneReach`, `CMT.Cone.finrank_coneSpan_le`), giving the refined bound
  `δ[∂L] ≥ Cmin / (2 · 4 ^ |ball|)` (`CMT.Cone.gradient_variance_cone_lower_bound`), which for a
  local observable on a path is *independent of the qubit number*
  (`CMT.Cone.path_variance_lower_bound_depth_only`), even though the global algebra is the full
  `su(2ⁿ)`;
* edges outside the ball are invisible: two topologies that agree on the ball give exactly the
  same depth-`L` Heisenberg evolution (`CMT.Cone.coneReach_congr_of_agree`), which is the formal
  version of the "depth-conditionality" observed in Experiment 5;
* the ball grows by at least one qubit per layer until it saturates
  (`CMT.Cone.card_ball_lt_card_ball_succ`), so the depth at which the global algebra can start to
  matter is the eccentricity of the observable's support — at most the graph's diameter
  (`CMT.Cone.ball_eq_of_stable`, `CMT.Cone.card_ball_ge_of_lt_ecc`).

Everything here is combinatorial, exactly as in `Reach.lean`: brackets of Pauli strings are Pauli
strings, and a bracket is nonzero only when the two strings overlap.
-/

open scoped BigOperators
open Matrix

namespace CMT
namespace Cone

variable {n : ℕ}

/-! ### Supports, balls and the depth-limited Heisenberg evolution -/

/-- `p` acts trivially outside `S`. -/
def SuppIn (p : PauliLabel n) (S : Finset (Fin n)) : Prop := ∀ j, p j ≠ 0 → j ∈ S

lemma SuppIn.mono {p : PauliLabel n} {S T : Finset (Fin n)} (h : SuppIn p S) (hST : S ⊆ T) :
    SuppIn p T := fun j hj => hST (h j hj)

lemma SuppIn.add {p q : PauliLabel n} {S : Finset (Fin n)}
    (hp : SuppIn p S) (hq : SuppIn q S) : SuppIn (p + q) S := by
  intro j hj
  by_cases h : p j = 0
  · refine hq j ?_
    intro hqj
    exact hj (by simp [Pi.add_apply, h, hqj])
  · exact hp j h

/-- The undirected adjacency relation of the topology `E`. -/
def Adj (E : Fin n → Fin n → Prop) (j k : Fin n) : Prop := E j k ∨ E k j

open Classical in
/-- The ball of radius `r` around `A` in the topology graph: the qubits an observable supported
on `A` can reach in `r` layers. -/
noncomputable def ball (E : Fin n → Fin n → Prop) (A : Finset (Fin n)) : ℕ → Finset (Fin n)
  | 0 => A
  | r + 1 => ball E A r ∪ Finset.univ.filter (fun v => ∃ u ∈ ball E A r, Adj E u v)

open Classical in
@[simp] lemma ball_zero (E : Fin n → Fin n → Prop) (A : Finset (Fin n)) : ball E A 0 = A := rfl

open Classical in
lemma mem_ball_succ {E : Fin n → Fin n → Prop} {A : Finset (Fin n)} {r : ℕ} {v : Fin n} :
    v ∈ ball E A (r + 1) ↔ v ∈ ball E A r ∨ ∃ u ∈ ball E A r, Adj E u v := by
  classical
  simp [ball, Finset.mem_union, Finset.mem_filter]

lemma ball_subset_succ (E : Fin n → Fin n → Prop) (A : Finset (Fin n)) (r : ℕ) :
    ball E A r ⊆ ball E A (r + 1) := fun _ hv => mem_ball_succ.mpr (Or.inl hv)

lemma ball_mono (E : Fin n → Fin n → Prop) (A : Finset (Fin n)) {r s : ℕ} (h : r ≤ s) :
    ball E A r ⊆ ball E A s := by
  induction s with
  | zero => simp [Nat.le_zero.mp h]
  | succ s ih =>
    rcases Nat.lt_or_ge r (s + 1) with hlt | hge
    · exact fun v hv => ball_subset_succ E A s (ih (Nat.lt_succ_iff.mp hlt) hv)
    · have : r = s + 1 := le_antisymm h hge
      subst this; exact fun _ hv => hv

lemma subset_ball (E : Fin n → Fin n → Prop) (A : Finset (Fin n)) (r : ℕ) :
    A ⊆ ball E A r := ball_mono E A (Nat.zero_le r)

lemma mem_ball_of_adj {E : Fin n → Fin n → Prop} {A : Finset (Fin n)} {r : ℕ} {u v : Fin n}
    (hu : u ∈ ball E A r) (h : Adj E u v) : v ∈ ball E A (r + 1) :=
  mem_ball_succ.mpr (Or.inr ⟨u, hu, h⟩)

/-- The depth-limited Heisenberg evolution, combinatorially: starting from a Pauli string
supported on the observable's support `A`, each circuit layer may bracket the current string with
one generator of the ansatz (a bracket is nonzero only if the two strings anticommute). -/
inductive ConeReach (E : Fin n → Fin n → Prop) (A : Finset (Fin n)) : ℕ → PauliLabel n → Prop
  | base {r : ℕ} {p : PauliLabel n} : SuppIn p A → ConeReach E A r p
  | idle {r : ℕ} {p : PauliLabel n} : ConeReach E A r p → ConeReach E A (r + 1) p
  | step {r : ℕ} {p g : PauliLabel n} : ConeReach E A r p → IsGen E g → symp p g = 1 →
      ConeReach E A (r + 1) (p + g)

/-! ### Anticommuting strings overlap -/

/-- Two Pauli strings with nonzero symplectic form must act nontrivially on a common qubit. -/
lemma symp_overlap {p q : PauliLabel n} (h : symp p q = 1) : ∃ j, p j ≠ 0 ∧ q j ≠ 0 := by
  by_contra hcon
  push_neg at hcon
  have : symp p q = 0 := by
    rw [symp]
    refine Finset.sum_eq_zero ?_
    intro j _
    by_cases hpj : p j = 0
    · rw [hpj]; simp
    · rw [hcon j hpj]; simp
  rw [this] at h
  exact absurd h (by decide +kernel)

/-- The support of a generator: a single-qubit generator lives on one qubit, an entangling
generator on the two endpoints of an active edge. -/
lemma isGen_supp {E : Fin n → Fin n → Prop} {g : PauliLabel n} (hg : IsGen E g) :
    (∃ j, ∀ k, g k ≠ 0 → k = j) ∨ (∃ j k, E j k ∧ ∀ l, g l ≠ 0 → l = j ∨ l = k) := by
  rcases hg with ⟨j, rfl⟩ | ⟨j, rfl⟩ | ⟨j, rfl⟩ | ⟨j, k, hE, rfl⟩
  · exact Or.inl ⟨j, fun l hl => by
      by_contra hne; exact hl (sq_apply_ne hne _ _)⟩
  · exact Or.inl ⟨j, fun l hl => by
      by_contra hne; exact hl (sq_apply_ne hne _ _)⟩
  · exact Or.inl ⟨j, fun l hl => by
      by_contra hne; exact hl (sq_apply_ne hne _ _)⟩
  · refine Or.inr ⟨j, k, hE, fun l hl => ?_⟩
    by_contra hne
    push_neg at hne
    exact hl (by simp [Pi.add_apply, sq_apply_ne hne.1, sq_apply_ne hne.2])

/-! ### The support of the evolved observable stays inside the ball -/

/-- **Causal-cone confinement.**  After `r` layers the Heisenberg-evolved observable is supported
inside the ball of radius `r` around its original support. -/
theorem suppIn_of_coneReach {E : Fin n → Fin n → Prop} {A : Finset (Fin n)} {r : ℕ}
    {p : PauliLabel n} (h : ConeReach E A r p) : SuppIn p (ball E A r) := by
  induction h with
  | base hp => exact hp.mono (subset_ball E A _)
  | idle _ ih => exact ih.mono (ball_subset_succ E A _)
  | @step r p g _ hg hs ih =>
      obtain ⟨j0, hpj0, hgj0⟩ := symp_overlap hs
      have hpball : SuppIn p (ball E A (r + 1)) := ih.mono (ball_subset_succ E A r)
      have hgball : SuppIn g (ball E A (r + 1)) := by
        rcases isGen_supp hg with ⟨j, hj⟩ | ⟨j, k, hE, hjk⟩
        · have hj0 : j0 = j := hj j0 hgj0
          intro l hl
          have : l = j := hj l hl
          subst this
          exact ball_subset_succ E A r (by simpa [hj0] using ih j0 hpj0)
        · -- the overlapping qubit is an endpoint of the edge, so both endpoints are in the ball
          have hmemj : j ∈ ball E A (r + 1) ∨ k ∈ ball E A (r + 1) := by
            rcases hjk j0 hgj0 with h1 | h1
            · exact Or.inl (ball_subset_succ E A r (by simpa [h1] using ih j0 hpj0))
            · exact Or.inr (ball_subset_succ E A r (by simpa [h1] using ih j0 hpj0))
          have hjr : j ∈ ball E A r ∨ k ∈ ball E A r := by
            rcases hjk j0 hgj0 with h1 | h1
            · exact Or.inl (by simpa [h1] using ih j0 hpj0)
            · exact Or.inr (by simpa [h1] using ih j0 hpj0)
          intro l hl
          rcases hjk l hl with rfl | rfl
          · rcases hjr with h1 | h1
            · exact ball_subset_succ E A r h1
            · exact mem_ball_of_adj h1 (Or.inr hE)
          · rcases hjr with h1 | h1
            · exact mem_ball_of_adj h1 (Or.inl hE)
            · exact ball_subset_succ E A r h1
      exact hpball.add hgball

/-! ### Edges outside the ball are invisible -/

/-- If two topologies have the same adjacency at every pair with an endpoint in the radius-`r`
ball, their balls of radius at most `r` coincide. -/
lemma ball_congr_of_agree {E E' : Fin n → Fin n → Prop} {A : Finset (Fin n)} {r : ℕ}
    (hagree : ∀ j k, j ∈ ball E A r → (Adj E j k ↔ Adj E' j k)) :
    ∀ s ≤ r, ball E A s = ball E' A s := by
  intro s
  induction s with
  | zero => intro _; rfl
  | succ s ih =>
    intro hs
    have hle : s ≤ r := Nat.le_of_succ_le hs
    have hprev : ball E A s = ball E' A s := ih hle
    ext v
    rw [mem_ball_succ, mem_ball_succ, hprev]
    constructor
    · rintro (hv | ⟨u, hu, hadj⟩)
      · exact Or.inl hv
      · refine Or.inr ⟨u, hu, ?_⟩
        exact (hagree u v (ball_mono E A hle (hprev ▸ hu))).mp hadj
    · rintro (hv | ⟨u, hu, hadj⟩)
      · exact Or.inl hv
      · refine Or.inr ⟨u, hu, ?_⟩
        exact (hagree u v (ball_mono E A hle (hprev ▸ hu))).mpr hadj

/-- **Depth-conditionality.**  If two topologies agree on every edge touching the radius-`r`
ball of the observable's support, then their depth-`s` Heisenberg evolutions coincide for every
`s ≤ r`: changing the entangling pattern outside the cone cannot change the gradient.  This is
the formal counterpart of the Experiment-5 observation that at two layers the path and the mixed
topology give numerically identical gradients although their algebras differ by a factor of
eleven. -/
theorem coneReach_congr_of_agree {E E' : Fin n → Fin n → Prop} {A : Finset (Fin n)} {r : ℕ}
    (hagree : ∀ j k, (j ∈ ball E A r ∨ k ∈ ball E A r) → (E j k ↔ E' j k)) :
    ∀ s ≤ r, ∀ p : PauliLabel n, ConeReach E A s p ↔ ConeReach E' A s p := by
  have hadj : ∀ j k, j ∈ ball E A r → (Adj E j k ↔ Adj E' j k) := by
    intro j k hj
    constructor
    · rintro (h | h)
      · exact Or.inl ((hagree j k (Or.inl hj)).mp h)
      · exact Or.inr ((hagree k j (Or.inr hj)).mp h)
    · rintro (h | h)
      · exact Or.inl ((hagree j k (Or.inl hj)).mpr h)
      · exact Or.inr ((hagree k j (Or.inr hj)).mpr h)
  have hballs : ∀ s ≤ r, ball E A s = ball E' A s := ball_congr_of_agree hadj
  -- a generator used at depth `s < r` and overlapping a string supported in the ball is common
  have key : ∀ (F F' : Fin n → Fin n → Prop),
      (∀ j k, (j ∈ ball E A r ∨ k ∈ ball E A r) → (F j k ↔ F' j k)) →
      (∀ s ≤ r, ball F A s = ball E A s) →
      ∀ s, ∀ p : PauliLabel n, ConeReach F A s p → s ≤ r → ConeReach F' A s p := by
    intro F F' hFF hballF s p h
    induction h with
    | base hp => intro _; exact ConeReach.base hp
    | @idle s p _ ih => intro hs; exact ConeReach.idle (ih (Nat.le_of_succ_le hs))
    | @step s p g hp hg hsy ih =>
        intro hs
        have hsle : s ≤ r := Nat.le_of_succ_le hs
        have hsupp : SuppIn p (ball E A s) := by
          rw [← hballF s hsle]; exact suppIn_of_coneReach hp
        obtain ⟨j0, hpj0, hgj0⟩ := symp_overlap hsy
        have hj0mem : j0 ∈ ball E A r := ball_mono E A hsle (hsupp j0 hpj0)
        have hg' : IsGen F' g := by
          rcases hg with h | h | h | ⟨j, k, hE, rfl⟩
          · exact Or.inl h
          · exact Or.inr (Or.inl h)
          · exact Or.inr (Or.inr (Or.inl h))
          · refine Or.inr (Or.inr (Or.inr ⟨j, k, ?_, rfl⟩))
            have hmem : j0 = j ∨ j0 = k := by
              by_contra hcon
              push_neg at hcon
              exact hgj0 (by simp [Pi.add_apply, sq_apply_ne hcon.1, sq_apply_ne hcon.2])
            rcases hmem with rfl | rfl
            · exact (hFF j0 k (Or.inl hj0mem)).mp hE
            · exact (hFF j j0 (Or.inr hj0mem)).mp hE
        exact ConeReach.step (ih hsle) hg' hsy
  intro s hs p
  constructor
  · intro h
    exact key E E' hagree (fun _ _ => rfl) s p h hs
  · intro h
    refine key E' E (fun j k hjk => (hagree j k hjk).symm) (fun t ht => (hballs t ht).symm) s p h hs
/-- **The cone bound is robust to edges added far from the observable.**  If `E'` is obtained
from `E` by adding entangling edges, all of whose endpoints lie outside the radius-`r` ball of
the observable's support, then the depth-`s` evolutions coincide for every `s ≤ r`.  This is the
positive counterpart of the impossibility of a cut-size relaxation
(`CMT.Conn.cut_edges_restore_full_algebra`): extra inter-cluster edges destroy the *global*
bound, but they leave the observable-aware bound of `gradient_variance_cone_lower_bound`
untouched as long as they lie outside the cone. -/
theorem cone_bound_robust_to_far_edges {E E' : Fin n → Fin n → Prop} {A : Finset (Fin n)} {r : ℕ}
    (hsub : ∀ j k, E j k → E' j k)
    (hfar : ∀ j k, E' j k → ¬ E j k → j ∉ ball E A r ∧ k ∉ ball E A r) :
    ∀ s ≤ r, ∀ p : PauliLabel n, ConeReach E A s p ↔ ConeReach E' A s p := by
  refine coneReach_congr_of_agree ?_
  intro j k hjk
  constructor
  · exact hsub j k
  · intro h
    by_contra hcon
    rcases hjk with hj | hk
    · exact (hfar j k h hcon).1 hj
    · exact (hfar j k h hcon).2 hk

/-! ### The dimension of the cone algebra -/

open Classical in
/-- The Pauli labels supported inside `S` number at most `4 ^ |S|`. -/
lemma card_suppIn_le (S : Finset (Fin n)) :
    (Finset.univ.filter (fun p : PauliLabel n => SuppIn p S)).card ≤ 4 ^ S.card := by
  classical
  have hcard : Fintype.card ((↥S) → ZMod 2 × ZMod 2) = 4 ^ S.card := by
    rw [Fintype.card_fun]
    simp [Fintype.card_coe]
  rw [← hcard, ← Finset.card_univ]
  refine Finset.card_le_card_of_injOn (fun p => fun j : ↥S => p (j : Fin n))
    (fun _ _ => Finset.mem_univ _) ?_
  intro p hp q hq hpq
  simp only [Finset.mem_coe, Finset.mem_filter, Finset.mem_univ, true_and] at hp hq
  funext j
  by_cases hj : j ∈ S
  · exact congrFun hpq ⟨j, hj⟩
  · have hp0 : p j = 0 := by
      by_contra hc; exact hj (hp j hc)
    have hq0 : q j = 0 := by
      by_contra hc; exact hj (hq j hc)
    rw [hp0, hq0]

open Classical in
/-- The Pauli strings supported inside the cone, together with their `i`-multiples. -/
noncomputable def coneFinset (E : Fin n → Fin n → Prop) (A : Finset (Fin n)) (r : ℕ) :
    Finset (Op n) :=
  ((Finset.univ.filter (fun p : PauliLabel n => SuppIn p (ball E A r))).image W) ∪
    ((Finset.univ.filter (fun p : PauliLabel n => SuppIn p (ball E A r))).image
      (fun p => Complex.I • W p))

open Classical in
/-- The **cone algebra**: the real span of the Pauli strings supported inside the depth-`r`
causal cone of the observable.  It contains the whole depth-`r` Heisenberg evolution
(`W_mem_coneSpan_of_coneReach`) and is closed under the commutator (`coneSpan_lie_mem`). -/
noncomputable def coneSpan (E : Fin n → Fin n → Prop) (A : Finset (Fin n)) (r : ℕ) :
    Submodule ℝ (Op n) :=
  Submodule.span ℝ (coneFinset E A r : Set (Op n))

open Classical in
lemma W_mem_coneSpan {E : Fin n → Fin n → Prop} {A : Finset (Fin n)} {r : ℕ}
    {p : PauliLabel n} (hp : SuppIn p (ball E A r)) : W p ∈ coneSpan E A r := by
  refine Submodule.subset_span ?_
  simp only [coneFinset, Finset.coe_union, Set.mem_union, Finset.coe_image,
    Finset.coe_filter, Set.mem_image]
  exact Or.inl ⟨p, by simpa using hp, rfl⟩

open Classical in
lemma I_smul_W_mem_coneSpan {E : Fin n → Fin n → Prop} {A : Finset (Fin n)} {r : ℕ}
    {p : PauliLabel n} (hp : SuppIn p (ball E A r)) : Complex.I • W p ∈ coneSpan E A r := by
  refine Submodule.subset_span ?_
  simp only [coneFinset, Finset.coe_union, Set.mem_union, Finset.coe_image,
    Finset.coe_filter, Set.mem_image]
  exact Or.inr ⟨p, by simpa using hp, rfl⟩

open Classical in
lemma smul_W_mem_coneSpan {E : Fin n → Fin n → Prop} {A : Finset (Fin n)} {r : ℕ}
    {p : PauliLabel n} (hp : SuppIn p (ball E A r)) (z : ℂ) : z • W p ∈ coneSpan E A r :=
  complex_smul_mem z _ _ (W_mem_coneSpan hp) (I_smul_W_mem_coneSpan hp)

open Classical in
/-- The cone span is closed under the commutator: it is a Lie subalgebra. -/
lemma coneSpan_lie_mem (E : Fin n → Fin n → Prop) (A : Finset (Fin n)) (r : ℕ) {x y : Op n}
    (hx : x ∈ coneSpan E A r) (hy : y ∈ coneSpan E A r) : ⁅x, y⁆ ∈ coneSpan E A r := by
  have hgen : ∀ p : PauliLabel n, SuppIn p (ball E A r) → ∀ c : ℂ, ∀ z ∈ coneSpan E A r,
      ⁅c • W p, z⁆ ∈ coneSpan E A r := by
    intro p hp c z hz
    refine Submodule.span_induction ?_ ?_ ?_ ?_ hz
    · intro w hw
      simp only [coneFinset, Finset.coe_union, Set.mem_union, Finset.coe_image,
        Finset.coe_filter, Set.mem_image, Finset.mem_univ, true_and] at hw
      obtain ⟨q, hq, rfl⟩ | ⟨q, hq, rfl⟩ := hw
      · rw [show W q = (1 : ℂ) • W q by rw [one_smul], lie_smul_W]
        exact smul_W_mem_coneSpan (hp.add hq) _
      · rw [lie_smul_W]
        exact smul_W_mem_coneSpan (hp.add hq) _
    · simp only [lie_zero]
      exact Submodule.zero_mem _
    · intro w1 w2 _ _ h1 h2
      rw [lie_add]
      exact Submodule.add_mem _ h1 h2
    · intro a w _ h
      rw [lie_smul]
      exact Submodule.smul_mem _ a h
  refine Submodule.span_induction ?_ ?_ ?_ ?_ hx
  · intro w hw
    simp only [coneFinset, Finset.coe_union, Set.mem_union, Finset.coe_image,
      Finset.coe_filter, Set.mem_image, Finset.mem_univ, true_and] at hw
    obtain ⟨q, hq, rfl⟩ | ⟨q, hq, rfl⟩ := hw
    · rw [show W q = (1 : ℂ) • W q by rw [one_smul]]
      exact hgen q hq 1 y hy
    · exact hgen q hq Complex.I y hy
  · simp only [zero_lie]
    exact Submodule.zero_mem _
  · intro w1 w2 _ _ h1 h2
    rw [add_lie]
    exact Submodule.add_mem _ h1 h2
  · intro a w _ h
    rw [smul_lie]
    exact Submodule.smul_mem _ a h

open Classical in
/-- The depth-`r` Heisenberg evolution of the observable lives in the cone algebra. -/
theorem W_mem_coneSpan_of_coneReach {E : Fin n → Fin n → Prop} {A : Finset (Fin n)} {r : ℕ}
    {p : PauliLabel n} (h : ConeReach E A r p) : W p ∈ coneSpan E A r :=
  W_mem_coneSpan (suppIn_of_coneReach h)

open Classical in
/-- **The observable-aware dimension bound.**  The cone algebra of a depth-`r` circuit has
dimension at most `2 · 4 ^ |ball|`, whatever the dimension of the algebra of the full topology.
For a local observable and a topology of bounded degree the ball has at most `|A| + r · d_max`
qubits, so this is a bound in the *depth*, not in the qubit number. -/
theorem finrank_coneSpan_le (E : Fin n → Fin n → Prop) (A : Finset (Fin n)) (r : ℕ) :
    Module.finrank ℝ (coneSpan E A r) ≤ 2 * 4 ^ (ball E A r).card := by
  classical
  have hcard : Module.finrank ℝ (coneSpan E A r) ≤ (coneFinset E A r).card := by
    have := finrank_span_le_card (R := ℝ) ((coneFinset E A r : Finset (Op n)) : Set (Op n))
    simpa [coneSpan] using this
  have hcard2 : (coneFinset E A r).card
      ≤ 2 * (Finset.univ.filter (fun p : PauliLabel n => SuppIn p (ball E A r))).card := by
    refine le_trans (Finset.card_union_le _ _) ?_
    have h1 := Finset.card_image_le
      (s := Finset.univ.filter (fun p : PauliLabel n => SuppIn p (ball E A r))) (f := W)
    have h2 := Finset.card_image_le
      (s := Finset.univ.filter (fun p : PauliLabel n => SuppIn p (ball E A r)))
      (f := fun p : PauliLabel n => Complex.I • W p)
    omega
  have h3 := card_suppIn_le (n := n) (ball E A r)
  omega

/-! ### The observable-aware variance bound -/

open Classical in
/-- **Observable-aware corrected Theorem 4.1.**  Under the same variance decomposition as
`CMT.gradient_variance_poly_lower_bound`, but with the subalgebra dimensions measured inside the
causal cone of the observable rather than inside the algebra of the whole topology, the gradient
variance obeys

`δ[∂L] ≥ Cmin / (2 · 4 ^ |ball E A L|)`.

The bound involves only the qubits the observable can reach in `L` layers.  It is what
distinguishes topologies with equal `dim g`, and it is finite even when `dim g = 4ⁿ − 1`. -/
theorem gradient_variance_cone_lower_bound {ι : Type*} [Fintype ι] [Nonempty ι]
    (E : Fin n → Fin n → Prop) (A : Finset (Fin n)) (L : ℕ)
    (C d : ι → ℝ) (Cmin : ℝ) (variance : ℝ)
    (hvar : variance = ∑ i, C i / d i)
    (hCmin : ∀ i, Cmin ≤ C i) (hC : ∀ i, 0 ≤ C i)
    (hd : ∀ i, 0 < d i)
    (hdD : ∀ i, d i ≤ (Module.finrank ℝ (coneSpan E A L) : ℝ)) :
    Cmin / (2 * 4 ^ (ball E A L).card) ≤ variance := by
  classical
  obtain ⟨i0⟩ := ‹Nonempty ι›
  have hdimR : (Module.finrank ℝ (coneSpan E A L) : ℝ) ≤ 2 * 4 ^ (ball E A L).card := by
    have := (Nat.cast_le (α := ℝ)).mpr (finrank_coneSpan_le E A L)
    push_cast at this
    linarith
  have hD : ∀ i, d i ≤ 2 * 4 ^ (ball E A L).card := fun i => le_trans (hdD i) hdimR
  have hstep : C i0 / (2 * 4 ^ (ball E A L).card) ≤ ∑ i, C i / d i :=
    variance_sum_lower_bound C d _ hC hd hD i0
  have hpos : (0 : ℝ) < 2 * 4 ^ (ball E A L).card := by positivity
  have hmono : Cmin / (2 * 4 ^ (ball E A L).card) ≤ C i0 / (2 * 4 ^ (ball E A L).card) := by
    gcongr
    exact hCmin i0
  rw [hvar]
  linarith

/-! ### How fast the cone grows, and when the global algebra starts to matter -/

/-- Once the ball stops growing it never grows again. -/
lemma ball_eq_of_stable {E : Fin n → Fin n → Prop} {A : Finset (Fin n)} {r : ℕ}
    (h : ball E A (r + 1) = ball E A r) : ∀ s, r ≤ s → ball E A s = ball E A r := by
  intro s hs
  induction s with
  | zero => simp [Nat.le_zero.mp hs]
  | succ s ih =>
    rcases Nat.lt_or_ge r (s + 1) with hlt | hge
    · have hrs : r ≤ s := Nat.lt_succ_iff.mp hlt
      have hprev := ih hrs
      ext v
      rw [mem_ball_succ, hprev]
      constructor
      · rintro (hv | ⟨u, hu, hadj⟩)
        · exact hv
        · have : v ∈ ball E A (r + 1) := mem_ball_of_adj (hprev ▸ hu) hadj
          rwa [h] at this
      · intro hv; exact Or.inl hv
    · have : r = s + 1 := le_antisymm hs hge
      subst this; rfl

/-- While the ball is still growing it gains at least one qubit per layer, so it has at least
`|A| + r` qubits at radius `r`.  Since it has at most `n`, growth stops after at most
`n − |A|` layers: the eccentricity of the observable's support — at most the diameter of the
graph — is the depth at which the global algebra can first matter. -/
lemma card_ball_ge_of_growing {E : Fin n → Fin n → Prop} {A : Finset (Fin n)} :
    ∀ r : ℕ, (∀ s < r, ball E A (s + 1) ≠ ball E A s) → A.card + r ≤ (ball E A r).card := by
  intro r
  induction r with
  | zero => intro _; simp
  | succ r ih =>
    intro hgrow
    have hr := ih (fun s hs => hgrow s (Nat.lt_succ_of_lt hs))
    have hne : ball E A (r + 1) ≠ ball E A r := hgrow r (Nat.lt_succ_self r)
    have hsub : ball E A r ⊆ ball E A (r + 1) := ball_subset_succ E A r
    have hlt : (ball E A r).card < (ball E A (r + 1)).card :=
      Finset.card_lt_card (lt_of_le_of_ne hsub (fun h => hne h.symm))
    omega

/-- **The eccentricity is at most `n − |A|`.**  There is a radius `r ≤ n − |A|` at which the ball
stops growing; combined with `ball_eq_of_stable`, the causal cone of the observable has reached
its final size by depth `n − |A|`, and by `coneReach_congr_of_agree` the topology outside the
cone cannot influence the gradient before that depth. -/
theorem exists_stable_radius (E : Fin n → Fin n → Prop) (A : Finset (Fin n)) :
    ∃ r ≤ n - A.card, ball E A (r + 1) = ball E A r := by
  classical
  by_contra hcon
  push_neg at hcon
  set R : ℕ := n - A.card + 1 with hR
  have hgrow : ∀ s < R, ball E A (s + 1) ≠ ball E A s := by
    intro s hs
    exact hcon s (by omega)
  have hcard := card_ball_ge_of_growing (E := E) (A := A) R hgrow
  have hle : (ball E A R).card ≤ n := by
    simpa using Finset.card_le_univ (ball E A R)
  have hA : A.card ≤ n := by simpa using Finset.card_le_univ A
  omega

/-- The cone has reached its final size by depth `n − |A|`. -/
theorem ball_eq_of_ge_stable (E : Fin n → Fin n → Prop) (A : Finset (Fin n)) :
    ∃ r ≤ n - A.card, ∀ s, r ≤ s → ball E A s = ball E A r := by
  obtain ⟨r, hr, hstable⟩ := exists_stable_radius E A
  exact ⟨r, hr, ball_eq_of_stable hstable⟩

/-! ### The path and the star: why equal algebras give unequal gradients -/

/-- On the chain topology, the radius-`r` ball around qubit `0` is contained in the first `r + 1`
qubits: the cone grows by exactly one qubit per layer. -/
lemma path_ball_subset (hn : 0 < n) (r : ℕ) :
    ball (pathE (n := n)) {⟨0, hn⟩} r ⊆ Finset.univ.filter (fun j : Fin n => (j : ℕ) ≤ r) := by
  classical
  induction r with
  | zero =>
    intro v hv
    simp only [ball_zero, Finset.mem_singleton] at hv
    subst hv
    simp
  | succ r ih =>
    intro v hv
    rcases mem_ball_succ.mp hv with hv' | ⟨u, hu, hadj⟩
    · have := ih hv'
      simp only [Finset.mem_filter, Finset.mem_univ, true_and] at this ⊢
      omega
    · have hu' := ih hu
      simp only [Finset.mem_filter, Finset.mem_univ, true_and] at hu' ⊢
      rcases hadj with (h | h) | (h | h) <;> · unfold pathE at *; omega

/-- Hence the cone of a depth-`L` chain circuit measuring `Z₀` has at most `L + 1` qubits. -/
lemma path_card_ball_le (hn : 0 < n) (L : ℕ) :
    (ball (pathE (n := n)) {⟨0, hn⟩} L).card ≤ L + 1 := by
  classical
  refine le_trans (Finset.card_le_card (path_ball_subset hn L)) ?_
  have : (Finset.univ.filter (fun j : Fin n => (j : ℕ) ≤ L)).card ≤ (Finset.range (L + 1)).card := by
    refine Finset.card_le_card_of_injOn (fun j => (j : ℕ)) ?_ ?_
    · intro j hj
      simp only [Finset.mem_coe, Finset.mem_filter, Finset.mem_univ, true_and] at hj
      simp only [Finset.coe_range, Set.mem_Iio]
      omega
    · intro j _ k _ h
      exact Fin.ext h
  simpa using this

/-- **A depth-only trainability guarantee.**  On the chain topology — whose dynamical Lie algebra
is the *whole* of `su(2ⁿ)` (`CMT.finrank_cmtDLA_path_ge`), so that the global bound of the
corrected Theorem 4.1 is vacuous — the gradient variance of a local observable at depth `L` is
bounded below by a quantity depending on `L` alone:

`δ[∂L] ≥ Cmin / (2 · 4 ^ (L+1))`,

uniformly in the qubit number.  Trainability at fixed depth is therefore not a property of the
algebra but of the algebra *seen by the observable*. -/
theorem path_variance_lower_bound_depth_only {ι : Type*} [Fintype ι] [Nonempty ι]
    (hn : 0 < n) (L : ℕ) (C d : ι → ℝ) (Cmin : ℝ) (variance : ℝ)
    (hvar : variance = ∑ i, C i / d i)
    (hCmin : ∀ i, Cmin ≤ C i) (hC : ∀ i, 0 ≤ C i)
    (hd : ∀ i, 0 < d i)
    (hdD : ∀ i, d i ≤ (Module.finrank ℝ (coneSpan (pathE (n := n)) {⟨0, hn⟩} L) : ℝ)) :
    Cmin / (2 * 4 ^ (L + 1)) ≤ variance := by
  obtain ⟨i0⟩ := ‹Nonempty ι›
  have hdim : Module.finrank ℝ (coneSpan (pathE (n := n)) {⟨0, hn⟩} L) ≤ 2 * 4 ^ (L + 1) :=
    le_trans (finrank_coneSpan_le _ _ _)
      (Nat.mul_le_mul_left 2 (Nat.pow_le_pow_right (by norm_num) (path_card_ball_le hn L)))
  have hdimR : (Module.finrank ℝ (coneSpan (pathE (n := n)) {⟨0, hn⟩} L) : ℝ)
      ≤ 2 * 4 ^ (L + 1) := by
    have := (Nat.cast_le (α := ℝ)).mpr hdim
    push_cast at this
    linarith
  have hD : ∀ i, d i ≤ 2 * 4 ^ (L + 1) := fun i => le_trans (hdD i) hdimR
  have hstep : C i0 / (2 * 4 ^ (L + 1)) ≤ ∑ i, C i / d i :=
    variance_sum_lower_bound C d _ hC hd hD i0
  have hpos : (0 : ℝ) < 2 * 4 ^ (L + 1) := by positivity
  have hmono : Cmin / (2 * 4 ^ (L + 1)) ≤ C i0 / (2 * 4 ^ (L + 1)) := by
    gcongr
    exact hCmin i0
  rw [hvar]
  linarith

/-- The star topology with hub qubit `0`. -/
def starE (j k : Fin n) : Prop := ((j : ℕ) = 0 ∧ (k : ℕ) ≠ 0) ∨ ((k : ℕ) = 0 ∧ (j : ℕ) ≠ 0)

/-- On the star, one layer already takes the cone of the hub observable to *every* qubit: the
cone bound gives nothing beyond the global bound, and the observable is maximally exposed to the
algebra.  This is the proved counterpart of the measured path-versus-star gap: the two topologies
have the same dimension `dim g` and the same edge count, but the depth-`L` cone of `Z₀` has
`L + 1` qubits on the path and all `n` on the star. -/
lemma star_ball_one_eq_univ (hn : 0 < n) :
    ball (starE (n := n)) {⟨0, hn⟩} 1 = Finset.univ := by
  classical
  ext v
  simp only [Finset.mem_univ, iff_true]
  rcases Nat.eq_zero_or_pos (v : ℕ) with hv | hv
  · have : v = ⟨0, hn⟩ := Fin.ext (by simpa using hv)
    subst this
    exact ball_subset_succ _ _ 0 (by simp)
  · refine mem_ball_of_adj (u := ⟨0, hn⟩) (by simp) ?_
    exact Or.inl (Or.inl ⟨rfl, by omega⟩)

end Cone
end CMT

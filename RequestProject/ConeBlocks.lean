import RequestProject.Cone
import RequestProject.BlockCount

/-!
# The observable-aware *and* cluster-aware bound

`CMT.Cone.finrank_coneSpan_le` bounds the algebra seen by an observable at depth `L` by
`2 · 4 ^ |ball|`, and `CMT.finrank_cmtDLA_le_sum_blocks` bounds the algebra of the whole
topology by `2 · Σ_clusters 4 ^ |cluster|`.  Neither implies the other: the first knows about
the observable but forgets that the ball may itself fall apart into clusters, the second knows
about the clusters but is stated for the whole qubit register.

This file proves the common refinement.  If every entangling edge stays inside a cluster of the
partition `B`, and the observable is supported inside one cluster, then the algebra that acts on
the observable in `L` layers has dimension at most

`2 · Σ_c 4 ^ |ball ∩ cluster c|`,

i.e. the clusters are counted *only inside the causal cone*.  This is exactly the quantity the
experiments use as their predictor (`pennylane_cmt/cone.py`, `cone_dla_dimension`), so the
theory and the measured predictor are now the same object.  Both earlier bounds are corollaries:
dropping the clusters gives `2 · 4 ^ |ball|`, and taking `L` past the graph diameter gives the
global cluster bound.
-/

open scoped BigOperators

namespace CMT
namespace Cone

variable {n : ℕ}

/-! ### The refined predicate and its algebra -/

/-- A Pauli label that is both confined to the depth-`r` causal cone of `A` and supported inside
a single cluster of `B`. -/
def ConeBlock (E : Fin n → Fin n → Prop) (A : Finset (Fin n)) (r : ℕ) {β : Type*}
    (B : Fin n → β) (p : PauliLabel n) : Prop :=
  SuppIn p (ball E A r) ∧ BlockSupported B p

lemma ConeBlock.add {E : Fin n → Fin n → Prop} {A : Finset (Fin n)} {r : ℕ} {β : Type*}
    {B : Fin n → β} {p q : PauliLabel n}
    (hp : ConeBlock E A r B p) (hq : ConeBlock E A r B q) (hs : symp p q = 1) :
    ConeBlock E A r B (p + q) :=
  ⟨hp.1.add hq.1, hp.2.add hq.2 hs⟩

open Classical in
/-- The Pauli strings that are both cone-confined and cluster-supported, with their `i`-multiples. -/
noncomputable def coneBlockFinset (E : Fin n → Fin n → Prop) (A : Finset (Fin n)) (r : ℕ)
    {β : Type*} (B : Fin n → β) : Finset (Op n) :=
  ((Finset.univ.filter (ConeBlock E A r B)).image W) ∪
    ((Finset.univ.filter (ConeBlock E A r B)).image (fun p => Complex.I • W p))

open Classical in
/-- The **cone-cluster algebra**: the real span of the strings that are confined to the causal
cone *and* supported inside one cluster. -/
noncomputable def coneBlockSpan (E : Fin n → Fin n → Prop) (A : Finset (Fin n)) (r : ℕ)
    {β : Type*} (B : Fin n → β) : Submodule ℝ (Op n) :=
  Submodule.span ℝ (coneBlockFinset E A r B : Set (Op n))

open Classical in
lemma W_mem_coneBlockSpan {E : Fin n → Fin n → Prop} {A : Finset (Fin n)} {r : ℕ} {β : Type*}
    {B : Fin n → β} {p : PauliLabel n} (hp : ConeBlock E A r B p) :
    W p ∈ coneBlockSpan E A r B := by
  refine Submodule.subset_span ?_
  simp only [coneBlockFinset, Finset.coe_union, Set.mem_union, Finset.coe_image,
    Finset.coe_filter, Set.mem_image]
  exact Or.inl ⟨p, by simpa using hp, rfl⟩

open Classical in
lemma I_smul_W_mem_coneBlockSpan {E : Fin n → Fin n → Prop} {A : Finset (Fin n)} {r : ℕ}
    {β : Type*} {B : Fin n → β} {p : PauliLabel n} (hp : ConeBlock E A r B p) :
    Complex.I • W p ∈ coneBlockSpan E A r B := by
  refine Submodule.subset_span ?_
  simp only [coneBlockFinset, Finset.coe_union, Set.mem_union, Finset.coe_image,
    Finset.coe_filter, Set.mem_image]
  exact Or.inr ⟨p, by simpa using hp, rfl⟩

open Classical in
lemma smul_W_mem_coneBlockSpan {E : Fin n → Fin n → Prop} {A : Finset (Fin n)} {r : ℕ}
    {β : Type*} {B : Fin n → β} {p : PauliLabel n} (hp : ConeBlock E A r B p) (z : ℂ) :
    z • W p ∈ coneBlockSpan E A r B :=
  complex_smul_mem z _ _ (W_mem_coneBlockSpan hp) (I_smul_W_mem_coneBlockSpan hp)

open Classical in
/-- The cone-cluster span is closed under the commutator: it is a Lie subalgebra. -/
lemma coneBlockSpan_lie_mem (E : Fin n → Fin n → Prop) (A : Finset (Fin n)) (r : ℕ) {β : Type*}
    (B : Fin n → β) {x y : Op n}
    (hx : x ∈ coneBlockSpan E A r B) (hy : y ∈ coneBlockSpan E A r B) :
    ⁅x, y⁆ ∈ coneBlockSpan E A r B := by
  have hgen : ∀ p : PauliLabel n, ConeBlock E A r B p → ∀ c : ℂ, ∀ z ∈ coneBlockSpan E A r B,
      ⁅c • W p, z⁆ ∈ coneBlockSpan E A r B := by
    intro p hp c z hz
    refine Submodule.span_induction ?_ ?_ ?_ ?_ hz
    · intro w hw
      simp only [coneBlockFinset, Finset.coe_union, Set.mem_union, Finset.coe_image,
        Finset.coe_filter, Set.mem_image, Finset.mem_univ, true_and] at hw
      obtain ⟨q, hq, rfl⟩ | ⟨q, hq, rfl⟩ := hw
      · by_cases hs : symp p q = 1
        · rw [show W q = (1 : ℂ) • W q by rw [one_smul], lie_smul_W]
          exact smul_W_mem_coneBlockSpan (hp.add hq hs) _
        · have hs0 : symp p q = 0 := by
            by_contra hc
            exact hs (zmod_two_ne_zero hc)
          rw [show W q = (1 : ℂ) • W q by rw [one_smul], lie_smul_W_of_symp_zero c 1 hs0]
          exact Submodule.zero_mem _
      · by_cases hs : symp p q = 1
        · rw [lie_smul_W]
          exact smul_W_mem_coneBlockSpan (hp.add hq hs) _
        · have hs0 : symp p q = 0 := by
            by_contra hc
            exact hs (zmod_two_ne_zero hc)
          rw [lie_smul_W_of_symp_zero c Complex.I hs0]
          exact Submodule.zero_mem _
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
    simp only [coneBlockFinset, Finset.coe_union, Set.mem_union, Finset.coe_image,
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

/-! ### The evolved observable stays in the cone-cluster algebra -/

/-- Every generator of a cluster-respecting topology is supported inside one cluster. -/
lemma blockSupported_of_isGen {β : Type*} {B : Fin n → β} {E : Fin n → Fin n → Prop}
    (hE : ∀ j k, E j k → B j = B k) {g : PauliLabel n} (hg : IsGen E g) :
    BlockSupported B g := by
  rcases isGen_supp hg with ⟨j, hj⟩ | ⟨j, k, hjk, h⟩
  · exact ⟨B j, fun l hl => by rw [hj l hl]⟩
  · refine ⟨B j, fun l hl => ?_⟩
    rcases h l hl with rfl | rfl
    · rfl
    · exact (hE j l hjk).symm

/-- **The refined confinement statement.**  If the topology respects the clusters and the
observable is supported inside a single cluster, then the whole depth-`r` Heisenberg evolution
stays inside the causal cone *and* inside that cluster. -/
theorem coneBlock_of_coneReach {β : Type*} {B : Fin n → β} {E : Fin n → Fin n → Prop}
    {A : Finset (Fin n)} {r : ℕ} {p : PauliLabel n}
    (hE : ∀ j k, E j k → B j = B k)
    (hA : ∀ q : PauliLabel n, SuppIn q A → BlockSupported B q)
    (h : ConeReach E A r p) : ConeBlock E A r B p := by
  induction h with
  | @base r q hq => exact ⟨hq.mono (subset_ball E A r), hA q hq⟩
  | @idle r q _ ih => exact ⟨ih.1.mono (ball_subset_succ E A r), ih.2⟩
  | @step r q g _ hg hs ih =>
    exact ⟨(suppIn_of_coneReach (ConeReach.step ‹_› hg hs)),
      ih.2.add (blockSupported_of_isGen hE hg) hs⟩

open Classical in
theorem W_mem_coneBlockSpan_of_coneReach {β : Type*} {B : Fin n → β} {E : Fin n → Fin n → Prop}
    {A : Finset (Fin n)} {r : ℕ} {p : PauliLabel n}
    (hE : ∀ j k, E j k → B j = B k)
    (hA : ∀ q : PauliLabel n, SuppIn q A → BlockSupported B q)
    (h : ConeReach E A r p) : W p ∈ coneBlockSpan E A r B :=
  W_mem_coneBlockSpan (coneBlock_of_coneReach hE hA h)

/-! ### Counting the cone-cluster labels -/

open Classical in
/-- A label supported in `S` and inside the cluster `c` is supported in `S ∩ cluster c`. -/
lemma card_coneBlock_le_sum (S : Finset (Fin n)) (B : Fin n → ℕ) (hn : 0 < n) :
    (Finset.univ.filter (fun p : PauliLabel n => SuppIn p S ∧ BlockSupported B p)).card
      ≤ ∑ c ∈ Finset.univ.image B, 4 ^ (S.filter (fun j => B j = c)).card := by
  classical
  have hsub : (Finset.univ.filter (fun p : PauliLabel n => SuppIn p S ∧ BlockSupported B p)) ⊆
      (Finset.univ.image B).biUnion
        (fun c => Finset.univ.filter
          (fun p : PauliLabel n => SuppIn p (S.filter (fun j => B j = c)))) := by
    intro p hp
    simp only [Finset.mem_filter, Finset.mem_univ, true_and] at hp
    obtain ⟨hS, c, hc⟩ := hp
    by_cases hz : p = 0
    · refine Finset.mem_biUnion.mpr
        ⟨B ⟨0, hn⟩, Finset.mem_image.mpr ⟨⟨0, hn⟩, Finset.mem_univ _, rfl⟩, ?_⟩
      simp only [Finset.mem_filter, Finset.mem_univ, true_and]
      intro j hj
      exact absurd (by rw [hz]; rfl) hj
    · obtain ⟨j0, hj0⟩ : ∃ j, p j ≠ 0 := by
        by_contra hcon
        push_neg at hcon
        exact hz (funext hcon)
      refine Finset.mem_biUnion.mpr ⟨B j0, Finset.mem_image.mpr ⟨j0, Finset.mem_univ _, rfl⟩, ?_⟩
      simp only [Finset.mem_filter, Finset.mem_univ, true_and]
      intro j hj
      exact Finset.mem_filter.mpr ⟨hS j hj, by rw [hc j hj, ← hc j0 hj0]⟩
  refine le_trans (Finset.card_le_card hsub) ?_
  refine le_trans Finset.card_biUnion_le ?_
  exact Finset.sum_le_sum fun c _ => card_suppIn_le _

open Classical in
/-- **The observable-aware, cluster-aware dimension bound.**  With `B` a partition respected by
the topology, the algebra acting on the observable in `r` layers has dimension at most
`2 · Σ_c 4 ^ |ball ∩ cluster c|`: the cluster sum of the *cone*, not of the register. -/
theorem finrank_coneBlockSpan_le (E : Fin n → Fin n → Prop) (A : Finset (Fin n)) (r : ℕ)
    (B : Fin n → ℕ) (hn : 0 < n) :
    Module.finrank ℝ (coneBlockSpan E A r B)
      ≤ 2 * ∑ c ∈ Finset.univ.image B,
          4 ^ ((ball E A r).filter (fun j => B j = c)).card := by
  classical
  have hcard : Module.finrank ℝ (coneBlockSpan E A r B) ≤ (coneBlockFinset E A r B).card := by
    have := finrank_span_le_card (R := ℝ) ((coneBlockFinset E A r B : Finset (Op n)) : Set (Op n))
    simpa [coneBlockSpan] using this
  have hcard2 : (coneBlockFinset E A r B).card
      ≤ 2 * (Finset.univ.filter (ConeBlock E A r B)).card := by
    refine le_trans (Finset.card_union_le _ _) ?_
    have h1 := Finset.card_image_le
      (s := Finset.univ.filter (ConeBlock E A r B)) (f := W)
    have h2 := Finset.card_image_le
      (s := Finset.univ.filter (ConeBlock E A r B))
      (f := fun p : PauliLabel n => Complex.I • W p)
    omega
  have h3 : (Finset.univ.filter (ConeBlock E A r B)).card
      ≤ ∑ c ∈ Finset.univ.image B, 4 ^ ((ball E A r).filter (fun j => B j = c)).card := by
    refine le_trans (Finset.card_le_card ?_) (card_coneBlock_le_sum (ball E A r) B hn)
    intro p hp
    simp only [Finset.mem_filter, Finset.mem_univ, true_and] at hp ⊢
    exact hp
  omega

/-! ### The variance bound it gives -/

open Classical in
/-- **Observable-aware, cluster-aware variance bound.**  Under the Lie-algebraic variance
decomposition, with the subalgebra dimensions measured inside the cone-cluster algebra,

`δ[∂L] ≥ Cmin / (2 · Σ_c 4 ^ |ball ∩ cluster c|)`.

This is the design rule the experiments actually confirm: it separates topologies with equal
global `dim g` (the ball differs), and it separates observables on the same topology (the ball
is taken around the observable's support). -/
theorem gradient_variance_coneBlock_lower_bound {ι : Type*} [Fintype ι] [Nonempty ι]
    (E : Fin n → Fin n → Prop) (A : Finset (Fin n)) (L : ℕ) (B : Fin n → ℕ) (hn : 0 < n)
    (C d : ι → ℝ) (Cmin : ℝ) (variance : ℝ)
    (hvar : variance = ∑ i, C i / d i)
    (hCmin : ∀ i, Cmin ≤ C i) (hC : ∀ i, 0 ≤ C i)
    (hd : ∀ i, 0 < d i)
    (hdD : ∀ i, d i ≤ (Module.finrank ℝ (coneBlockSpan E A L B) : ℝ)) :
    Cmin / (2 * ∑ c ∈ Finset.univ.image B,
        4 ^ ((ball E A L).filter (fun j => B j = c)).card) ≤ variance := by
  classical
  set D : ℕ := 2 * ∑ c ∈ Finset.univ.image B,
      4 ^ ((ball E A L).filter (fun j => B j = c)).card with hD
  obtain ⟨i0⟩ := ‹Nonempty ι›
  have hDpos : 0 < D := by
    have : (0 : ℕ) < 4 ^ ((ball E A L).filter (fun j => B j = B ⟨0, hn⟩)).card :=
      Nat.pow_pos (by norm_num)
    have hmem : B ⟨0, hn⟩ ∈ Finset.univ.image B :=
      Finset.mem_image.mpr ⟨⟨0, hn⟩, Finset.mem_univ _, rfl⟩
    have hsum : 0 < ∑ c ∈ Finset.univ.image B,
        4 ^ ((ball E A L).filter (fun j => B j = c)).card :=
      Finset.sum_pos' (fun _ _ => Nat.zero_le _) ⟨_, hmem, this⟩
    omega
  have hdimR : (Module.finrank ℝ (coneBlockSpan E A L B) : ℝ) ≤ (D : ℝ) :=
    (Nat.cast_le (α := ℝ)).mpr (finrank_coneBlockSpan_le E A L B hn)
  have hDR : ∀ i, d i ≤ (D : ℝ) := fun i => le_trans (hdD i) hdimR
  have hstep : C i0 / (D : ℝ) ≤ ∑ i, C i / d i :=
    variance_sum_lower_bound C d _ hC hd hDR i0
  have hpos : (0 : ℝ) < (D : ℝ) := by exact_mod_cast hDpos
  have hmono : Cmin / (D : ℝ) ≤ C i0 / (D : ℝ) := by
    gcongr
    exact hCmin i0
  have hcastD : (D : ℝ) = 2 * ∑ c ∈ Finset.univ.image B,
      (4 : ℝ) ^ ((ball E A L).filter (fun j => B j = c)).card := by
    rw [hD]; push_cast; ring
  rw [hvar, ← hcastD]
  linarith

end Cone
end CMT

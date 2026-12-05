import RequestProject.Cone

/-!
# Connectivity without renumbering, and what it costs to relax the cluster constraint

`CMT.finrank_cmtDLA_ge_of_backwardConnected` proves that a topology has the full algebra
`su(2ⁿ)` provided every qubit `m > 0` is joined to a qubit of smaller index.  That is
connectivity *up to a renumbering of the qubits*, and the manuscript has to appeal to the
(obvious, but unproved) invariance of the algebra under renumbering to apply it to an arbitrary
connected graph.  This file removes the gap: the reachability argument of `Reach.lean` is redone
over an arbitrary vertex set that is built up by attaching one qubit at a time, and connectivity
in the ordinary sense — every pair of qubits joined by a path — is shown to produce such a
build-up.  The conclusion `4ⁿ − 1 ≤ dim g` then holds for every connected topology, with no
hypothesis on the numbering (`CMT.Conn.finrank_cmtDLA_ge_of_connected`).

The same set-level statement answers a design question the cluster criterion raises.  Since the
cluster bound `dim g ≤ 2·K·4^b` forbids *any* edge between clusters, one would like to relax it
to a budget of a few inter-cluster edges (a cut-size or treewidth budget) and pay only a
degraded bound.  `CMT.Conn.finrank_cmtDLA_ge_of_chainBuilt` shows that this is not possible at
the level of the algebra: every connected set of `s` qubits already contributes the full
`4^s − 1`, so a single cut edge joining two clusters of size `b` raises the exponent from `b`
to `2b`, and `K − 1` cut edges joining `K` clusters restore the full `4ⁿ − 1`
(`CMT.Conn.cut_edges_restore_full_algebra`).  What *does* survive a relaxed cut budget is the
observable-aware bound of `RequestProject/Cone.lean`: cut edges outside the causal cone of the
observable change neither the evolution nor the bound
(`CMT.Cone.cone_bound_robust_to_far_edges`).
-/

open scoped BigOperators
open Matrix

namespace CMT
namespace Conn

open Cone (SuppIn Adj)

variable {n : ℕ}

/-! ### Vertex sets built by attaching one qubit at a time -/

/-- `S` can be built from a single qubit by repeatedly attaching a new qubit along an active
edge.  Equivalently, `S` is connected in the topology `E`. -/
inductive ChainBuilt (E : Fin n → Fin n → Prop) : Finset (Fin n) → Prop
  | singleton (v : Fin n) : ChainBuilt E {v}
  | attach {S : Finset (Fin n)} {g w : Fin n} : ChainBuilt E S → g ∈ S → w ∉ S →
      Adj E g w → ChainBuilt E (insert w S)

lemma ChainBuilt.nonempty {E : Fin n → Fin n → Prop} {S : Finset (Fin n)} (h : ChainBuilt E S) :
    S.Nonempty := by
  induction h with
  | singleton v => exact ⟨v, Finset.mem_singleton_self v⟩
  | attach _ _ _ _ ih => exact ⟨_, Finset.mem_insert_self _ _⟩

/-! ### The core extension step, over an arbitrary vertex set -/

/-- The set analogue of `CMT.core_extend`: if every nonzero label supported on `S` is reachable,
`g ∈ S` carries an `X` component of a label `u` supported on `S`, and `g` is joined to a new
qubit `w ∉ S`, then `u` can be extended by an arbitrary nonzero single-qubit Pauli on `w`. -/
lemma core_extend_set {E : Fin n → Fin n → Prop} {S : Finset (Fin n)} {g w : Fin n}
    (IH : ∀ p : PauliLabel n, p ≠ 0 → SuppIn p S → Reach E p)
    (hg : g ∈ S) (hw : w ∉ S) (hEg : Adj E g w)
    (u : PauliLabel n) (hu : SuppIn u S)
    (hug : (u g).1 = 1) {s t : ZMod 2} (hst : ¬ (s = 0 ∧ t = 0)) :
    Reach E (u + sq w s t) := by
  have hgw : g ≠ w := fun h => hw (h ▸ hg)
  have huw : u w = 0 := by
    by_contra hc
    exact hw (hu w hc)
  -- Step 1: `u + Z_g` is reachable.
  have hu' : Reach E (u + sq g 0 1) := by
    refine IH _ ?_ ?_
    · intro hz
      have h1 := congrArg (fun r : PauliLabel n => (r g).1) hz
      simp only [Pi.add_apply, Prod.fst_add, sq_fst_same, Pi.zero_apply, Prod.fst_zero] at h1
      rw [hug] at h1
      exact absurd h1 (by decide +kernel)
    · intro j hj
      by_cases hjg : j = g
      · exact hjg ▸ hg
      · refine hu j ?_
        intro h0
        exact hj (by simp [Pi.add_apply, h0, sq_apply_ne hjg])
  -- Step 2: bracket with the edge generator `Z_g Z_w`.
  have hT : Reach E (sq g 0 1 + sq w 0 1) := by
    rcases hEg with h | h
    · exact Reach.gen (Or.inr (Or.inr (Or.inr ⟨g, w, h, rfl⟩)))
    · have := Reach.gen (E := E) (Or.inr (Or.inr (Or.inr ⟨w, g, h, rfl⟩)))
      rwa [add_comm] at this
  have hsymp1 : symp (u + sq g 0 1) (sq g 0 1 + sq w 0 1) = 1 := by
    rw [symp_add_right, symp_sq_right, symp_sq_right]
    simp only [Pi.add_apply, Prod.fst_add, Prod.snd_add, huw, sq_fst_same, sq_snd_same,
      sq_fst_ne (Ne.symm hgw), sq_snd_ne (Ne.symm hgw), Prod.fst_zero, Prod.snd_zero]
    rw [hug]
    ring
  have hv : Reach E (u + sq w 0 1) := by
    have := Reach.step hu' hT hsymp1
    have heq : u + sq g 0 1 + (sq g 0 1 + sq w 0 1) = u + sq w 0 1 := by
      calc u + sq g 0 1 + (sq g 0 1 + sq w 0 1)
          = u + (sq g (0 : ZMod 2) 1 + sq g 0 1) + sq w 0 1 := by abel
        _ = u + sq w 0 1 := by rw [sq_self_add, add_zero]
    rwa [heq] at this
  -- Step 3: rotate the new qubit's Pauli into place.
  by_cases hs : s = 0
  · have ht : t = 1 := zmod_two_ne_zero (fun hc => hst ⟨hs, hc⟩)
    subst hs; subst ht
    exact hv
  · have hs1 : s = 1 := zmod_two_ne_zero hs
    have hc : Reach E (sq w s (t + 1)) := by
      refine Reach.single _ _ ?_
      rintro ⟨h1, -⟩
      exact hs h1
    have hsymp2 : symp (u + sq w 0 1) (sq w s (t + 1)) = 1 := by
      rw [symp_add_left, symp_sq_right, symp_sq_left]
      simp only [huw, sq_fst_same, sq_snd_same, Prod.fst_zero, Prod.snd_zero]
      rw [hs1]
      ring
    have := Reach.step hv hc hsymp2
    have heq : u + sq w 0 1 + sq w s (t + 1) = u + sq w s t := by
      rw [add_assoc, sq_add]
      congr 2
      · ring
      · have : (1 : ZMod 2) + (t + 1) = t := by
          generalize t = x; revert x; decide +kernel
        exact this
    rwa [heq] at this

/-! ### Every nonzero Pauli string supported on a connected set is reachable -/

/-- **Universality on a connected set.**  If `S` is connected in the topology `E`, every nonzero
Pauli string supported on `S` is a Lie-algebra element of the ansatz. -/
theorem reach_of_chainBuilt {E : Fin n → Fin n → Prop} {S : Finset (Fin n)}
    (h : ChainBuilt E S) : ∀ p : PauliLabel n, p ≠ 0 → SuppIn p S → Reach E p := by
  induction h with
  | singleton v =>
      intro p hp hsupp
      have hpv : p = sq v (p v).1 (p v).2 := by
        funext j
        by_cases hj : j = v
        · subst hj; simp
        · have : p j = 0 := by
            by_contra hc
            exact hj (Finset.mem_singleton.mp (hsupp j hc))
          rw [this, sq_apply_ne hj]
      have hne : ¬ ((p v).1 = 0 ∧ (p v).2 = 0) := by
        rintro ⟨h1, h2⟩
        refine hp ?_
        rw [hpv, h1, h2, sq_zero]
      rw [hpv]
      exact Reach.single _ _ hne
  | @attach S g w hS hg hw hEg IH =>
      intro p hp hsupp
      set s := (p w).1 with hs
      set t := (p w).2 with ht
      set u : PauliLabel n := fun j => if j = w then 0 else p j with hu
      have hpu : p = u + sq w s t := by
        funext j
        by_cases hj : j = w
        · subst hj; simp [hu, hs, ht]
        · simp [hu, hj, sq_apply_ne hj]
      have hsu : SuppIn u S := by
        intro j hj
        by_cases hjw : j = w
        · exact absurd (by simp [hu, hjw] : u j = 0) hj
        · have hjp : p j ≠ 0 := by
            simpa [hu, hjw] using hj
          have := hsupp j hjp
          rcases Finset.mem_insert.mp this with h | h
          · exact absurd h hjw
          · exact h
      have huw : u w = 0 := by simp [hu]
      by_cases hst : s = 0 ∧ t = 0
      · -- nothing happens on the new qubit
        have hpeq : p = u := by rw [hpu, hst.1, hst.2, sq_zero, add_zero]
        exact IH p (hpeq ▸ hp) (hpeq ▸ hsu)
      by_cases hu0 : u = 0
      · rw [hpu, hu0, zero_add]
        exact Reach.single _ _ hst
      have hcore : ∀ v : PauliLabel n, SuppIn v S → (v g).1 = 1 →
          ∀ s' t' : ZMod 2, ¬ (s' = 0 ∧ t' = 0) → Reach E (v + sq w s' t') := by
        intro v hv hvg s' t' hst'
        exact core_extend_set IH hg hw hEg v hv hvg hst'
      rw [hpu]
      by_cases hug : (u g).1 = 1
      · exact hcore u hsu hug s t hst
      · have hug0 : (u g).1 = 0 := by
          by_contra hc
          exact hug (zmod_two_ne_zero hc)
        have hXg : SuppIn (sq g 1 0) S := by
          intro j hj
          by_cases hjg : j = g
          · exact hjg ▸ hg
          · exact absurd (sq_apply_ne hjg 1 0) hj
        have hsuX : SuppIn (u + sq g 1 0) S := hsu.add hXg
        have hXpart : ((u + sq g 1 0) g).1 = 1 := by
          simp only [Pi.add_apply, Prod.fst_add, sq_apply_same, hug0]
          ring
        have hwg : w ≠ g := fun h => hw (h ▸ hg)
        by_cases huz : (u g).2 = 1
        · have h1 : Reach E ((u + sq g 1 0) + sq w s t) := hcore _ hsuX hXpart s t hst
          have h2 : Reach E (sq g 1 0) := Reach.single _ _ (by simp)
          have hsy : symp ((u + sq g 1 0) + sq w s t) (sq g 1 0) = 1 := by
            rw [symp_add_left, symp_add_left, symp_sq_right, symp_sq_right,
              symp_sq_sq_of_ne hwg]
            simp only [sq_fst_same, sq_snd_same, huz, hug0]
            ring
          have := Reach.step h1 h2 hsy
          have heq : u + sq g 1 0 + sq w s t + sq g 1 0 = u + sq w s t := by
            calc u + sq g 1 0 + sq w s t + sq g 1 0
                = u + sq w s t + (sq g (1 : ZMod 2) 0 + sq g 1 0) := by abel
              _ = u + sq w s t := by rw [sq_self_add, add_zero]
          rwa [heq] at this
        · have huz0 : (u g).2 = 0 := by
            by_contra hc
            exact huz (zmod_two_ne_zero hc)
          obtain ⟨s1, t1, s2, t2, hsum1, hsum2, hsy12, hne1, hne2⟩ :
              ∃ s1 t1 s2 t2 : ZMod 2, s1 + s2 = s ∧ t1 + t2 = t ∧
                s1 * t2 + s2 * t1 = 1 ∧ ¬ (s1 = 0 ∧ t1 = 0) ∧ ¬ (s2 = 0 ∧ t2 = 0) := by
            have hs2 := zmod_two_ne_zero (t := s)
            have ht2 := zmod_two_ne_zero (t := t)
            by_cases h1 : s = 0
            · have h2 : t = 1 := ht2 (fun hc => hst ⟨h1, hc⟩)
              exact ⟨1, 0, 1, 1, by rw [h1]; decide +kernel, by rw [h2]; decide +kernel,
                by decide +kernel, by simp, by simp⟩
            · have h1' : s = 1 := hs2 h1
              by_cases h2 : t = 0
              · exact ⟨0, 1, 1, 1, by rw [h1']; decide +kernel, by rw [h2]; decide +kernel,
                  by decide +kernel, by simp, by simp⟩
              · have h2' : t = 1 := ht2 h2
                exact ⟨1, 0, 0, 1, by rw [h1']; decide +kernel, by rw [h2']; decide +kernel,
                  by decide +kernel, by simp, by simp⟩
          have hq1 : Reach E ((u + sq g 1 0) + sq w s1 t1) := hcore _ hsuX hXpart s1 t1 hne1
          have hq2 : Reach E (sq g 1 0 + sq w s2 t2) := hcore _ hXg (by simp) s2 t2 hne2
          have hsy : symp ((u + sq g 1 0) + sq w s1 t1) (sq g 1 0 + sq w s2 t2) = 1 := by
            simp only [symp_add_right, symp_sq_right,
              Pi.add_apply, Prod.fst_add, Prod.snd_add, huw, sq_fst_same, sq_snd_same,
              sq_fst_ne hwg, sq_snd_ne hwg, sq_fst_ne (Ne.symm hwg), sq_snd_ne (Ne.symm hwg),
              hug0, huz0, Prod.fst_zero, Prod.snd_zero]
            rw [← hsy12]
            ring
          have := Reach.step hq1 hq2 hsy
          have heq : (u + sq g 1 0) + sq w s1 t1 + (sq g 1 0 + sq w s2 t2) = u + sq w s t := by
            have hrw : (u + sq g 1 0) + sq w s1 t1 + (sq g 1 0 + sq w s2 t2)
                = u + (sq g (1 : ZMod 2) 0 + sq g 1 0) + (sq w s1 t1 + sq w s2 t2) := by abel
            rw [hrw, sq_self_add, sq_add, hsum1, hsum2, add_zero]
          rwa [heq] at this

/-! ### Counting the strings supported on a set -/

open Classical in
/-- There are exactly `4 ^ |S|` Pauli labels supported inside `S`. -/
lemma card_suppIn (S : Finset (Fin n)) :
    Fintype.card {p : PauliLabel n // SuppIn p S} = 4 ^ S.card := by
  classical
  have e : {p : PauliLabel n // SuppIn p S} ≃ ((↥S) → ZMod 2 × ZMod 2) :=
    { toFun := fun p => fun j => p.1 (j : Fin n)
      invFun := fun f => ⟨fun j => if h : j ∈ S then f ⟨j, h⟩ else 0, by
        intro j hj
        by_contra hjS
        exact hj (by simp [hjS])⟩
      left_inv := by
        intro p
        ext j
        · by_cases hj : j ∈ S
          · simp [hj]
          · have : p.1 j = 0 := by
              by_contra hc
              exact hj (p.2 j hc)
            simp [hj, this]
        · by_cases hj : j ∈ S
          · simp [hj]
          · have : p.1 j = 0 := by
              by_contra hc
              exact hj (p.2 j hc)
            simp [hj, this]
      right_inv := by
        intro f
        funext j
        simp }
  rw [Fintype.card_congr e, Fintype.card_fun]
  simp [Fintype.card_coe]

open Classical in
/-- Hence exactly `4 ^ |S| − 1` nonzero ones. -/
lemma card_suppIn_ne_zero (S : Finset (Fin n)) :
    Fintype.card {p : PauliLabel n // SuppIn p S ∧ p ≠ 0} = 4 ^ S.card - 1 := by
  classical
  have h0 : SuppIn (0 : PauliLabel n) S := fun j hj => absurd rfl hj
  have e : {p : PauliLabel n // SuppIn p S ∧ p ≠ 0}
      ≃ {q : {p : PauliLabel n // SuppIn p S} // q ≠ ⟨0, h0⟩} :=
    { toFun := fun p => ⟨⟨p.1, p.2.1⟩, by
        intro h
        exact p.2.2 (congrArg Subtype.val h)⟩
      invFun := fun q => ⟨q.1.1, q.1.2, by
        intro h
        exact q.2 (Subtype.ext h)⟩
      left_inv := fun _ => rfl
      right_inv := fun _ => rfl }
  rw [Fintype.card_congr e]
  simp only [ne_eq]
  rw [Fintype.card_subtype_compl]
  simp [card_suppIn S]

/-! ### The dimension lower bound for a connected set of qubits -/

open Classical in
/-- **Every connected set of qubits contributes its full algebra.**  If `S` is connected in the
topology `E`, then `dim_ℝ g ≥ 4^{|S|} − 1`.  With `S` the whole qubit set this is the
unconditional connectivity theorem; with `S` a union of clusters joined by cut edges it is the
price of relaxing the cluster constraint. -/
theorem finrank_cmtDLA_ge_of_chainBuilt {E : Fin n → Fin n → Prop} {S : Finset (Fin n)}
    (h : ChainBuilt E S) : 4 ^ S.card - 1 ≤ Module.finrank ℝ (cmtDLA E) := by
  classical
  choose z hz hmem using fun p : {p : PauliLabel n // SuppIn p S ∧ p ≠ 0} =>
    InDLA_of_reach (reach_of_chainBuilt h p.1 p.2.2 p.2.1)
  set Z : PauliLabel n → ℂ := fun p => if hp : SuppIn p S ∧ p ≠ 0 then z ⟨p, hp⟩ else 1 with hZ
  have hZne : ∀ p, Z p ≠ 0 := by
    intro p
    by_cases h' : SuppIn p S ∧ p ≠ 0
    · simpa [hZ, h'] using hz ⟨p, h'⟩
    · simp [hZ, h']
  have hindep : LinearIndependent ℝ (fun p : PauliLabel n => Z p • W p) :=
    linearIndependent_W Z hZne
  have hsub : LinearIndependent ℝ
      (fun p : {p : PauliLabel n // SuppIn p S ∧ p ≠ 0} => Z p.1 • W p.1) :=
    hindep.comp _ Subtype.val_injective
  set v : {p : PauliLabel n // SuppIn p S ∧ p ≠ 0} → (cmtDLA E) := fun p =>
    ⟨Z p.1 • W p.1, by
      have hZp : Z p.1 = z p := by simp [hZ, p.2]
      rw [hZp]
      exact hmem p⟩ with hv
  have hvindep : LinearIndependent ℝ v :=
    LinearIndependent.of_comp ((cmtDLA E).toSubmodule.subtype) hsub
  have := hvindep.fintype_card_le_finrank
  rwa [card_suppIn_ne_zero] at this

/-! ### Connectivity in the ordinary sense

`ChainBuilt` is an *inductive* description of a vertex set: it is built from one qubit by
attaching qubits one at a time along active edges.  Connectivity is a *path* description.  The
two agree, and this equivalence is what lets the dimension bound
`finrank_cmtDLA_ge_of_chainBuilt` be quoted for an arbitrary connected set of qubits.  Both
directions are proved here — `chainBuilt_of_connectedOn` and `connectedOn_of_chainBuilt` — and
the whole-register case (`chainBuilt_univ_of_connected`) is then a specialization rather than a
separate argument. -/

/-- The topology is connected: every two qubits are joined by a path of active edges. -/
def Connected (E : Fin n → Fin n → Prop) : Prop :=
  ∀ j k : Fin n, Relation.ReflTransGen (Adj E) j k

/-- Adjacency *internal to* `S`: an active edge both of whose endpoints lie in `S`. -/
def AdjOn (E : Fin n → Fin n → Prop) (S : Finset (Fin n)) (u v : Fin n) : Prop :=
  u ∈ S ∧ v ∈ S ∧ Adj E u v

lemma adjOn_symmetric {E : Fin n → Fin n → Prop} {S : Finset (Fin n)} :
    Symmetric (AdjOn E S) := by
  rintro u v ⟨hu, hv, huv⟩
  exact ⟨hv, hu, huv.symm⟩

/-- `S` is connected *in the induced subgraph*: any two of its qubits are joined by a path of
active edges that never leaves `S`. -/
def ConnectedOn (E : Fin n → Fin n → Prop) (S : Finset (Fin n)) : Prop :=
  ∀ u ∈ S, ∀ v ∈ S, Relation.ReflTransGen (AdjOn E S) u v

/-- A path inside `S` that starts in `T` and ends outside `T` must cross the boundary of `T`:
somewhere along it there is an active edge from a qubit of `T` to a qubit of `S \ T`.  This is
the "last vertex of the path still inside `T`" step. -/
lemma exists_crossing_edge_on {E : Fin n → Fin n → Prop} {S T : Finset (Fin n)} {u v : Fin n}
    (hu : u ∈ T) (hv : v ∉ T) (h : Relation.ReflTransGen (AdjOn E S) u v) :
    ∃ a ∈ T, ∃ b, b ∉ T ∧ b ∈ S ∧ Adj E a b := by
  induction h with
  | refl => exact absurd hu hv
  | @tail c d _ hcd ih =>
      by_cases hc : c ∈ T
      · exact ⟨c, hc, d, hv, hcd.2.1, hcd.2.2⟩
      · exact ih hc

/-- **Connected implies chain-built.**  A nonempty set of qubits that is connected in the induced
subgraph can be built up one qubit at a time along active edges.  Growing a chain-built subset
`T ⊆ S`: take a qubit of `T` and a qubit of `S` outside `T`, join them by a path inside `S`, and
attach the first qubit at which that path leaves `T`. -/
theorem chainBuilt_of_connectedOn {E : Fin n → Fin n → Prop} {S : Finset (Fin n)}
    (hne : S.Nonempty) (hconn : ConnectedOn E S) : ChainBuilt E S := by
  classical
  obtain ⟨v0, hv0⟩ := hne
  have key : ∀ m : ℕ, ∀ T : Finset (Fin n), T ⊆ S → ChainBuilt E T → S.card - T.card ≤ m →
      ChainBuilt E S := by
    intro m
    induction m with
    | zero =>
        intro T hTS hT hcard
        have hTeq : T = S := Finset.eq_of_subset_of_card_le hTS (by
          have := Finset.card_le_card hTS
          omega)
        exact hTeq ▸ hT
    | succ m ih =>
        intro T hTS hT hcard
        by_cases hTeq : T = S
        · exact hTeq ▸ hT
        · obtain ⟨u, huT⟩ := hT.nonempty
          obtain ⟨v, hvS, hvT⟩ : ∃ v ∈ S, v ∉ T := by
            by_contra hcon
            push_neg at hcon
            exact hTeq (Finset.Subset.antisymm hTS hcon)
          obtain ⟨a, haT, b, hbT, hbS, hab⟩ :=
            exists_crossing_edge_on huT hvT (hconn u (hTS huT) v hvS)
          refine ih (insert b T) (Finset.insert_subset hbS hTS)
            (ChainBuilt.attach hT haT hbT hab) ?_
          have hcardT : (insert b T).card = T.card + 1 := Finset.card_insert_of_notMem hbT
          have hlt : T.card < S.card := Finset.card_lt_card (lt_of_le_of_ne hTS hTeq)
          omega
  exact key S.card {v0} (by simpa using hv0) (ChainBuilt.singleton v0) (by omega)

/-- **Chain-built implies connected.**  The converse of `chainBuilt_of_connectedOn`: attaching a
qubit along an active edge keeps the set connected in its induced subgraph. -/
theorem connectedOn_of_chainBuilt {E : Fin n → Fin n → Prop} {S : Finset (Fin n)}
    (h : ChainBuilt E S) : ConnectedOn E S := by
  induction h with
  | singleton v =>
      intro u hu w hw
      rw [Finset.mem_singleton] at hu hw
      subst hu; subst hw
      exact Relation.ReflTransGen.refl
  | @attach S g w _ hg _ hgw ih =>
      have hmono : ∀ x y, Relation.ReflTransGen (AdjOn E S) x y →
          Relation.ReflTransGen (AdjOn E (insert w S)) x y := by
        intro x y hxy
        refine Relation.ReflTransGen.mono ?_ hxy
        rintro a b ⟨ha, hb, hab⟩
        exact ⟨Finset.mem_insert_of_mem ha, Finset.mem_insert_of_mem hb, hab⟩
      have hg' : g ∈ insert w S := Finset.mem_insert_of_mem hg
      have hw' : w ∈ insert w S := Finset.mem_insert_self _ _
      have hto : ∀ x ∈ insert w S, Relation.ReflTransGen (AdjOn E (insert w S)) x g := by
        intro x hx
        rcases Finset.mem_insert.mp hx with rfl | hxS
        · exact Relation.ReflTransGen.single ⟨hw', hg', hgw.symm⟩
        · exact hmono _ _ (ih x hxS g hg)
      intro u hu v hv
      exact (hto u hu).trans ((Relation.ReflTransGen.symmetric adjOn_symmetric) (hto v hv))

/-- **Chain-built = nonempty and connected.**  The description accompanying `ChainBuilt` is a
theorem, not a convention. -/
theorem chainBuilt_iff_connectedOn {E : Fin n → Fin n → Prop} {S : Finset (Fin n)} :
    ChainBuilt E S ↔ S.Nonempty ∧ ConnectedOn E S :=
  ⟨fun h => ⟨h.nonempty, connectedOn_of_chainBuilt h⟩,
    fun h => chainBuilt_of_connectedOn h.1 h.2⟩

/-- **Every connected set of qubits contributes its full algebra**, stated for connectivity in
the ordinary (path) sense rather than for the inductive build-up. -/
theorem finrank_cmtDLA_ge_of_connectedOn {E : Fin n → Fin n → Prop} {S : Finset (Fin n)}
    (hne : S.Nonempty) (hconn : ConnectedOn E S) :
    4 ^ S.card - 1 ≤ Module.finrank ℝ (cmtDLA E) :=
  finrank_cmtDLA_ge_of_chainBuilt (chainBuilt_of_connectedOn hne hconn)

/-- A connected topology is connected on the whole register. -/
lemma connectedOn_univ_of_connected {E : Fin n → Fin n → Prop} (hconn : Connected E) :
    ConnectedOn E (Finset.univ : Finset (Fin n)) := by
  intro u _ v _
  refine Relation.ReflTransGen.mono ?_ (hconn u v)
  intro a b hab
  exact ⟨Finset.mem_univ a, Finset.mem_univ b, hab⟩

/-- A connected topology builds up the whole qubit register one qubit at a time: no renumbering
is needed.  This is `chainBuilt_of_connectedOn` for `S = [n]`. -/
theorem chainBuilt_univ_of_connected {E : Fin n → Fin n → Prop} (hn : 0 < n)
    (hconn : Connected E) : ChainBuilt E (Finset.univ : Finset (Fin n)) :=
  chainBuilt_of_connectedOn ⟨⟨0, hn⟩, Finset.mem_univ _⟩ (connectedOn_univ_of_connected hconn)

/-- **The connectivity theorem, unconditional.**  Any connected topology — with no assumption on
the numbering of the qubits, on the degree, or on the number of edges — has the full dynamical
Lie algebra `su(2ⁿ)`.  This is `CMT.finrank_cmtDLA_ge_of_backwardConnected` with the renumbering
hypothesis discharged. -/
theorem finrank_cmtDLA_ge_of_connected {E : Fin n → Fin n → Prop} (hn : 0 < n)
    (hconn : Connected E) : 4 ^ n - 1 ≤ Module.finrank ℝ (cmtDLA E) := by
  have h := finrank_cmtDLA_ge_of_chainBuilt (chainBuilt_univ_of_connected hn hconn)
  simpa using h

/-! ### The cost of relaxing the cluster constraint -/

/-- The cluster topology of `CMT.clusterE` with one *bridge* edge added at each cluster
boundary: the natural way to relax the hard cluster constraint to a cut-size budget of `K − 1`
inter-cluster edges. -/
def clusterBridgeE (b : ℕ) (j k : Fin n) : Prop :=
  clusterE b j k ∨ ((k : ℕ) = (j : ℕ) + 1 ∧ (k : ℕ) % b = 0)
    ∨ ((j : ℕ) = (k : ℕ) + 1 ∧ (j : ℕ) % b = 0)

lemma div_sub_one_eq {b m : ℕ} (hb : 0 < b) (hm : 0 < m) (hmod : m % b ≠ 0) :
    (m - 1) / b = m / b := by
  have hdm := Nat.div_add_mod m b
  have hlt := Nat.mod_lt m hb
  have hrw : m - 1 = (m % b - 1) + b * (m / b) := by omega
  rw [hrw, Nat.add_mul_div_left _ _ hb, Nat.div_eq_of_lt (by omega)]
  omega

/-- Each cluster is joined to the next, so the relaxed topology is connected. -/
lemma clusterBridge_backwardConnected (b : ℕ) (hb : 0 < b) :
    BackwardConnected (clusterBridgeE (n := n) b) := by
  intro m hm hm1
  refine ⟨⟨m - 1, by omega⟩, by simp; omega, ?_⟩
  by_cases hmod : m % b = 0
  · exact Or.inr (Or.inl ⟨by simp; omega, by simpa using hmod⟩)
  · refine Or.inl ⟨?_, ?_⟩
    · simpa using div_sub_one_eq hb hm1 hmod
    · intro hcon
      have : m - 1 = m := congrArg Fin.val hcon
      omega

/-- **A cut budget does not buy a degraded bound.**  Adding one inter-cluster edge at each
cluster boundary — a cut of `K − 1` edges, the smallest relaxation of the cluster constraint that
lets information cross clusters at all — makes the topology connected, and the dynamical Lie
algebra jumps straight back to the full `4ⁿ − 1`.  There is no intermediate regime at the level
of the algebra: the exponent in the cluster bound is the size of the connected *component*, not
the size of the clusters one intended.  (What survives a relaxed cut budget is the
observable-aware bound: cut edges outside the causal cone of the observable change neither the
evolution nor the bound, `CMT.Cone.cone_bound_robust_to_far_edges`.) -/
theorem cut_edges_restore_full_algebra (b : ℕ) (hb : 0 < b) :
    4 ^ n - 1 ≤ Module.finrank ℝ (cmtDLA (clusterBridgeE (n := n) b)) :=
  finrank_cmtDLA_ge_of_backwardConnected _ (clusterBridge_backwardConnected b hb)

end Conn
end CMT

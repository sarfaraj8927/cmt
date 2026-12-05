import RequestProject.ClusterCone

/-!
# What the global dynamical Lie algebra cannot say

This file isolates, as a small number of self-contained statements, the *precise* sense in which
the certificate developed in this project is not supplied by the global-DLA variance theory.

The distinction matters because the Lie-algebraic variance results already in the literature are
**not** observable-blind: they express the variance in terms of the dimension of the global
dynamical Lie algebra *together with* projections and purities of the input state and of the
measured observable.  So the honest gap is not "the observable is missing".  It is that those
results are stated for the algebra of the *whole* circuit, and therefore

* they take the same value on two topologies that generate the same global algebra, and
* they carry no dependence on the *finite depth* at which the circuit is run.

The two theorems below make exactly those two deficiencies formal, in the same setting as the rest
of the development.

* `CMT.Novelty.global_dla_does_not_determine_finite_depth_cone` — the chain and the star on `n`
  qubits *both* generate the full `su(2ⁿ)` (dimension at least `4ⁿ - 1`), yet the depth-`L` causal
  cone of the readout qubit has at most `L + 1` qubits on the chain and all `n` qubits on the star.
  Any quantity computed from the global algebra alone assigns the two topologies the same value; the
  cone certificate separates them.
* `CMT.Novelty.cone_certificate_is_observable_specific` — on one *fixed* topology (the star) and at
  one *fixed* depth (one layer), the cone certificate depends on which qubit is measured: the hub
  readout sees every qubit, a leaf readout sees two, so the leaf bound `2·4²` holds uniformly in
  `n`.

Together with `CMT.Cone.path_variance_lower_bound_depth_only` (a variance lower bound depending on
the depth alone, on a topology whose global algebra is everything) and
`CMT.Cone.gradient_variance_cone_lower_bound` (the cone bound itself), these are the statements the
novelty claim should be built on: *a finite-depth, graph-local, observable-specific certificate*,
rather than any claim that observables are absent from the existing Lie-algebraic theory.
-/

namespace CMT
namespace Novelty

open Cone

variable {n : ℕ}

/-! ### The star topology also has the full algebra -/

/-- Every qubit of the star is joined to the hub, which has the smallest index, so the star is
backward connected. -/
lemma star_backwardConnected : BackwardConnected (starE (n := n)) := by
  intro m hm hm0
  refine ⟨⟨0, by omega⟩, by simpa using hm0, ?_⟩
  exact Or.inl ⟨rfl, by simp; omega⟩

/-- The star topology generates the whole of `su(2ⁿ)`, exactly as the chain does. -/
theorem finrank_cmtDLA_star_ge (n : ℕ) :
    4 ^ n - 1 ≤ Module.finrank ℝ (cmtDLA (starE (n := n))) :=
  finrank_cmtDLA_ge_of_backwardConnected _ star_backwardConnected

/-! ### The star cone saturates after one layer -/

/-- On the star, the cone of the hub observable is the whole register at every depth `L ≥ 1`. -/
lemma star_ball_eq_univ (hn : 0 < n) {L : ℕ} (hL : 1 ≤ L) :
    ball (starE (n := n)) {⟨0, hn⟩} L = Finset.univ := by
  refine Finset.eq_univ_of_forall (fun v => ?_)
  have h1 : ball (starE (n := n)) {⟨0, hn⟩} 1 ⊆ ball (starE (n := n)) {⟨0, hn⟩} L :=
    ball_mono _ _ hL
  exact h1 (by rw [star_ball_one_eq_univ hn]; exact Finset.mem_univ v)

/-! ### The separation -/

/-- **The global algebra does not determine the finite-depth cone certificate.**

For `L + 1 < n` and any depth `L ≥ 1`, the chain and the star on `n` qubits both have dynamical Lie
algebra of dimension at least `4ⁿ - 1` — they are indistinguishable to any criterion computed from
the global algebra — while the depth-`L` causal cone of the readout qubit `0` has at most `L + 1`
qubits on the chain and all `n` qubits on the star.  Consequently the cone bound on the algebra the
observable can actually see, `2·4^{L+1}`, is available on the chain and unavailable on the star.

This is the exact content of the project's novelty claim relative to the Lie-algebraic variance
literature: not that the observable is absent from that literature (it is not), but that a bound
stated for the algebra of the whole circuit cannot distinguish these two topologies, and cannot
depend on the depth at which the circuit is run. -/
theorem global_dla_does_not_determine_finite_depth_cone (hn : 0 < n) (L : ℕ) (hL : 1 ≤ L)
    (hLn : L + 1 < n) :
    (4 ^ n - 1 ≤ Module.finrank ℝ (cmtDLA (pathE (n := n)))
      ∧ 4 ^ n - 1 ≤ Module.finrank ℝ (cmtDLA (starE (n := n))))
    ∧ (ball (pathE (n := n)) {⟨0, hn⟩} L).card ≤ L + 1
    ∧ (ball (starE (n := n)) {⟨0, hn⟩} L).card = n
    ∧ (ball (pathE (n := n)) {⟨0, hn⟩} L).card
        < (ball (starE (n := n)) {⟨0, hn⟩} L).card
    ∧ Module.finrank ℝ (coneSpan (pathE (n := n)) {⟨0, hn⟩} L) ≤ 2 * 4 ^ (L + 1) := by
  have hpath : (ball (pathE (n := n)) {⟨0, hn⟩} L).card ≤ L + 1 := path_card_ball_le hn L
  have hstar : (ball (starE (n := n)) {⟨0, hn⟩} L).card = n := by
    rw [star_ball_eq_univ hn hL]
    simp
  refine ⟨⟨finrank_cmtDLA_path_ge n, finrank_cmtDLA_star_ge n⟩, hpath, hstar, by omega, ?_⟩
  exact le_trans (finrank_coneSpan_le _ _ _)
    (Nat.mul_le_mul_left 2 (Nat.pow_le_pow_right (by norm_num) hpath))

/-! ### Observable specificity at fixed topology and fixed depth -/

/-- A leaf of the star is adjacent only to the hub, so one layer takes its cone to two qubits. -/
lemma star_leaf_ball_one_subset (hn : 0 < n) {v : Fin n} (hv : (v : ℕ) ≠ 0) :
    ball (starE (n := n)) {v} 1 ⊆ {v, ⟨0, hn⟩} := by
  intro u hu
  rcases mem_ball_succ.mp hu with hu' | ⟨w, hw, hadj⟩
  · simp only [ball_zero, Finset.mem_singleton] at hu'
    simp [hu']
  · simp only [ball_zero, Finset.mem_singleton] at hw
    subst hw
    have hu0 : (u : ℕ) = 0 := by
      rcases hadj with (h | h) | (h | h)
      · exact absurd h.1 hv
      · exact h.1
      · exact h.1
      · exact absurd h.1 hv
    have : u = ⟨0, hn⟩ := Fin.ext (by simpa using hu0)
    simp [this]

/-- **The cone certificate is observable-specific at fixed topology and fixed depth.**

On the star topology, at one layer, the cone of the hub readout is the whole register of `n` qubits,
while the cone of any leaf readout has at most two qubits and therefore carries the bound `2·4²`
on the algebra it can see — a bound uniform in `n`.  The topology, the depth, the gate count and the
global algebra are identical in the two cases; only the measured observable differs. -/
theorem cone_certificate_is_observable_specific (hn : 0 < n) {v : Fin n} (hv : (v : ℕ) ≠ 0) :
    (ball (starE (n := n)) {⟨0, hn⟩} 1).card = n
    ∧ (ball (starE (n := n)) {v} 1).card ≤ 2
    ∧ Module.finrank ℝ (coneSpan (starE (n := n)) {v} 1) ≤ 2 * 4 ^ 2 := by
  have hhub : (ball (starE (n := n)) {⟨0, hn⟩} 1).card = n := by
    rw [star_ball_one_eq_univ hn]; simp
  have hleaf : (ball (starE (n := n)) {v} 1).card ≤ 2 :=
    le_trans (Finset.card_le_card (star_leaf_ball_one_subset hn hv))
      (le_trans (Finset.card_insert_le _ _) (by simp))
  refine ⟨hhub, hleaf, ?_⟩
  exact le_trans (finrank_coneSpan_le _ _ _)
    (Nat.mul_le_mul_left 2 (Nat.pow_le_pow_right (by norm_num) hleaf))

end Novelty
end CMT

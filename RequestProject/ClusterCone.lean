import RequestProject.Connectivity

/-!
# Clustered topologies: a trainability guarantee uniform in the qubit number *and* the depth

`RequestProject/Corrected.lean` bounds the algebra of a cluster-respecting topology by
`2·K·4^b`, which is linear in the qubit number; `RequestProject/Cone.lean` bounds the algebra the
observable can see at depth `L` by `2·4^{|B_L(A)|}`, which is a bound in the depth.  For a
topology whose entangling edges never leave a cluster the two combine into something stronger than
either: the causal cone of an observable supported inside one cluster can never leave that
cluster, at any depth.

* `CMT.Cone.ball_subset_cluster` — the ball never leaves the cluster of the observable;
* `CMT.Cone.card_ball_le_of_cluster` — hence it has at most `b` qubits, for every radius;
* `CMT.Cone.gradient_variance_cluster_uniform` — hence `δ[∂L] ≥ Cmin / (2·4^b)` *uniformly in the
  qubit number and in the depth*.

That is the strongest form of the guarantee the cluster criterion buys, and it is exactly the
regime the learning experiment operates in: a cluster budget of `b = 2` gives a bound of
`Cmin/32` whatever `n` and `L` are.  The price is the one already recorded: by
`CMT.Conn.cut_edges_restore_full_algebra` a single bridge per cluster boundary destroys the global
bound, and once the bridges are inside the cone (`CMT.Cone.cone_bound_robust_to_far_edges` fails
for them) the cone bound degrades too.
-/

open scoped BigOperators

namespace CMT
namespace Cone

variable {n : ℕ}

/-- **The causal cone of a cluster-local observable stays inside its cluster.**  If every
entangling edge joins qubits of the same cluster and the observable is supported inside the
cluster labelled `c`, then no qubit outside that cluster is ever reached, at any depth. -/
theorem ball_subset_cluster {β : Type*} {B : Fin n → β} {E : Fin n → Fin n → Prop}
    {A : Finset (Fin n)} {c : β} (hE : ∀ j k, E j k → B j = B k)
    (hA : ∀ j ∈ A, B j = c) :
    ∀ r : ℕ, ∀ j ∈ ball E A r, B j = c := by
  intro r
  induction r with
  | zero => simpa using hA
  | succ r ih =>
    intro v hv
    rcases mem_ball_succ.mp hv with hv | ⟨u, hu, hadj⟩
    · exact ih v hv
    · have hBu : B u = c := ih u hu
      rcases hadj with h | h
      · rw [← hE u v h]; exact hBu
      · rw [hE v u h]; exact hBu

open Classical in
/-- **The cone of a cluster-local observable has at most `b` qubits, at every depth.** -/
theorem card_ball_le_of_cluster {β : Type*} [DecidableEq β] {B : Fin n → β}
    {E : Fin n → Fin n → Prop} {A : Finset (Fin n)} {c : β} {b : ℕ}
    (hE : ∀ j k, E j k → B j = B k) (hA : ∀ j ∈ A, B j = c)
    (hb : (Finset.univ.filter (fun j => B j = c)).card ≤ b) (r : ℕ) :
    (ball E A r).card ≤ b := by
  classical
  refine le_trans (Finset.card_le_card ?_) hb
  intro j hj
  simp only [Finset.mem_filter, Finset.mem_univ, true_and]
  exact ball_subset_cluster hE hA r j hj

open Classical in
/-- **A trainability guarantee uniform in `n` and in `L`.**  For a topology whose entangling edges
stay inside clusters of at most `b` qubits and an observable supported inside one cluster, the
gradient variance obeys `δ[∂L] ≥ Cmin / (2·4^b)` — with no dependence on the qubit number and none
on the circuit depth.  Contrast `CMT.Cone.path_variance_lower_bound_depth_only`, where the bound is
independent of `n` but decays with the depth, and `CMT.gradient_variance_poly_lower_bound`, where
it is independent of the depth but decays with `n`. -/
theorem gradient_variance_cluster_uniform {ι : Type*} [Fintype ι] [Nonempty ι]
    {β : Type*} [DecidableEq β] {B : Fin n → β} (E : Fin n → Fin n → Prop)
    (A : Finset (Fin n)) (L : ℕ) {c : β} {b : ℕ}
    (hE : ∀ j k, E j k → B j = B k) (hA : ∀ j ∈ A, B j = c)
    (hb : (Finset.univ.filter (fun j => B j = c)).card ≤ b)
    (C d : ι → ℝ) (Cmin : ℝ) (variance : ℝ)
    (hvar : variance = ∑ i, C i / d i)
    (hCmin : ∀ i, Cmin ≤ C i) (hC : ∀ i, 0 ≤ C i) (hCmin0 : 0 ≤ Cmin)
    (hd : ∀ i, 0 < d i)
    (hdD : ∀ i, d i ≤ (Module.finrank ℝ (coneSpan E A L) : ℝ)) :
    Cmin / (2 * 4 ^ b) ≤ variance := by
  classical
  have hcone := gradient_variance_cone_lower_bound E A L C d Cmin variance hvar hCmin hC hd hdD
  have hcard : (ball E A L).card ≤ b := card_ball_le_of_cluster hE hA hb L
  have hpow : (4 : ℝ) ^ (ball E A L).card ≤ 4 ^ b := by
    exact pow_le_pow_right₀ (by norm_num) hcard
  have hposb : (0 : ℝ) < 2 * 4 ^ (ball E A L).card := by positivity
  have hmono : Cmin / (2 * 4 ^ b) ≤ Cmin / (2 * 4 ^ (ball E A L).card) := by
    apply div_le_div_of_nonneg_left hCmin0 hposb
    linarith
  linarith

/-- **A shot count independent of the qubit number and of the depth.**  Composing the uniform
cluster bound with the corrected shot-count corollary: resolving a gradient of size at least
`Cmin / (2·4^b)` at half its size and confidence `1 − delta` costs at most
`8·(2·4^b/Cmin)²·log(2/delta)` shots, a constant. -/
theorem shots_const_of_cluster_cone (Cmin g delta : ℝ) (b : ℕ) (hCmin : 0 < Cmin)
    (hg : Cmin / (2 * 4 ^ b) ≤ g) (hlog : 0 ≤ Real.log (2 / delta)) :
    2 * 1 / (g / 2) ^ 2 * Real.log (2 / delta)
      ≤ 8 * (2 * 4 ^ b / Cmin) ^ 2 * Real.log (2 / delta) := by
  have hA : (0 : ℝ) < 2 * 4 ^ b / Cmin := by positivity
  refine shots_le_of_variance_lower_bound _ g delta hA ?_ hlog
  refine le_trans (le_of_eq ?_) hg
  rw [one_div_div]

/-! ### The contrast: on a connected topology the cone swallows the register -/

/-- Every qubit joined to the observable's support by a path of active edges enters the cone at
some depth. -/
lemma exists_mem_ball_of_reflTransGen {E : Fin n → Fin n → Prop} {A : Finset (Fin n)}
    {u v : Fin n} (hu : u ∈ A) (h : Relation.ReflTransGen (Adj E) u v) :
    ∃ r, v ∈ ball E A r := by
  induction h with
  | refl => exact ⟨0, by simpa using hu⟩
  | @tail c d _ hcd ih =>
      obtain ⟨r, hr⟩ := ih
      exact ⟨r + 1, mem_ball_succ.mpr (Or.inr ⟨c, hr, hcd⟩)⟩

/-- **On a connected topology no cluster guarantee survives.**  If the topology is connected and
the observable's support is nonempty, then by depth `n − |A|` the causal cone is the whole
register, so the cone bound degenerates to `2·4ⁿ` — the same as the global bound.  Together with
`CMT.Conn.cut_edges_restore_full_algebra` this is the exact price of bridging clusters: the global
bound goes first, and the observable-aware bound follows as soon as the bridges enter the cone. -/
theorem ball_eq_univ_of_connected {E : Fin n → Fin n → Prop} (hconn : Conn.Connected E)
    {A : Finset (Fin n)} {u : Fin n} (hu : u ∈ A) :
    ∃ r ≤ n - A.card, ball E A r = Finset.univ := by
  classical
  obtain ⟨r, hrle, hstable⟩ := ball_eq_of_ge_stable E A
  refine ⟨r, hrle, Finset.eq_univ_of_forall ?_⟩
  intro v
  obtain ⟨s, hs⟩ := exists_mem_ball_of_reflTransGen hu (hconn u v)
  have hmem : v ∈ ball E A (max r s) := ball_mono E A (le_max_right r s) hs
  rwa [hstable (max r s) (le_max_left r s)] at hmem

/-- The same statement in the form used for the bound: at that depth the cone has all `n` qubits.
-/
theorem card_ball_eq_of_connected {E : Fin n → Fin n → Prop} (hconn : Conn.Connected E)
    {A : Finset (Fin n)} {u : Fin n} (hu : u ∈ A) :
    ∃ r ≤ n - A.card, (ball E A r).card = n := by
  obtain ⟨r, hrle, hball⟩ := ball_eq_univ_of_connected hconn hu
  exact ⟨r, hrle, by rw [hball]; simp⟩

end Cone
end CMT

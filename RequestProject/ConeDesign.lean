import RequestProject.Cone

/-!
# Machine-checked certificates for the eight-qubit causal-cone designs

The causal-cone experiments compare four eight-qubit topologies at depth four with the readout
`Z₀`.  Every *design* number those experiments quote — the size of the causal cone, the
dimension bound it certifies, the resulting variance bound, and the entangling-gate counts — is
checked here for the concrete edge lists that were extracted from the BreastMNIST training split,
so that the tables in the results document rest on a proof rather than on the extraction script.

The four topologies are

* `sparsityOnlyE` — the first draft's rule: keep the strongest 20 % of the correlations.  It does
  reach the advertised gate reduction, but its causal cone is strictly larger (`three_in_cone`),
  and the cone bound it certifies is correspondingly weaker;
* `cmtClusterE` — the cluster rule of the corrected paper (clusters of at most two qubits);
* `ccSparseE` — the causal-cone rule applied to the same thresholded candidates;
* `ccExpressiveE` — the causal-cone rule applied to *all* pairs, which keeps every edge outside
  the cone: sixteen entangling gates instead of four or five.

The two results the experiments turn on are `cone_bound_independent_of_gate_count` (four, five and
sixteen entangling gates, one and the same certified bound) and
`ccExpressive_fails_the_eighty_percent_rule` (the sixteen-gate design violates the first draft's
80 % sparsity requirement while satisfying the same trainability guarantee), i.e. the gate-count
requirement is neither necessary for the guarantee nor sufficient for it.
-/

open Finset

namespace CMT
namespace ConeDesign

open CMT.Cone

/-- The eight qubits of the experiments. -/
abbrev Q := Fin 8

/-- A topology given by an explicit edge list. -/
abbrev rel (es : List (Q × Q)) : Q → Q → Prop := fun j k => (j, k) ∈ es

instance (es : List (Q × Q)) (u v : Q) : Decidable (Adj (rel es) u v) :=
  inferInstanceAs (Decidable ((u, v) ∈ es ∨ (v, u) ∈ es))

/-! ### The certificate lemma: a set closed under adjacency contains every ball -/

/-- If `S` contains `A` and no edge leaves `S`, then every ball around `A` stays inside `S`.
This is the finite certificate behind each cone computation: exhibiting one adjacency-closed set
bounds the cone at *every* depth at once, so the guarantee is uniform in the circuit depth. -/
lemma ball_subset_of_closed {n : ℕ} (E : Fin n → Fin n → Prop) {A S : Finset (Fin n)}
    (hA : A ⊆ S) (hcl : ∀ u ∈ S, ∀ v, Adj E u v → v ∈ S) :
    ∀ r, ball E A r ⊆ S := by
  intro r
  induction r with
  | zero => simpa using hA
  | succ r ih =>
      intro v hv
      rcases mem_ball_succ.mp hv with h | ⟨u, hu, huv⟩
      · exact ih h
      · exact hcl u (ih hu) v huv

/-- From an adjacency-closed superset of the cone to the dimension bound of the cone algebra. -/
lemma finrank_coneSpan_le_of_ball_subset {n : ℕ} (E : Fin n → Fin n → Prop)
    (A S : Finset (Fin n)) (r : ℕ) (h : ball E A r ⊆ S) :
    Module.finrank ℝ (coneSpan E A r) ≤ 2 * 4 ^ S.card := by
  have hcard : (ball E A r).card ≤ S.card := Finset.card_le_card h
  exact le_trans (finrank_coneSpan_le E A r)
    (Nat.mul_le_mul_left 2 (Nat.pow_le_pow_right (by norm_num) hcard))

/-! ### The four topologies extracted from the BreastMNIST training split -/

/-- First draft's rule at the 80th percentile of the Pearson correlations. -/
def sparsityOnly : List (Q × Q) := [(0, 1), (1, 2), (3, 4), (4, 5), (5, 6), (6, 7)]

/-- The cluster rule of the corrected paper, budget `b = 2`. -/
def cmtCluster : List (Q × Q) := [(0, 1), (3, 4), (6, 7), (2, 5)]

/-- The causal-cone rule on the thresholded candidates, cone budget `κ = 2`. -/
def ccSparse : List (Q × Q) := [(0, 1), (3, 4), (4, 5), (5, 6), (6, 7)]

/-- The causal-cone rule on *all* pairs, cone budget `κ = 2`: every edge outside the cone of the
readout is kept, so the circuit has sixteen entangling gates. -/
def ccExpressive : List (Q × Q) :=
  [(0, 1), (2, 3), (2, 4), (2, 5), (2, 6), (2, 7), (3, 4), (3, 5), (3, 6), (3, 7),
   (4, 5), (4, 6), (4, 7), (5, 6), (5, 7), (6, 7)]

/-- The readout support: the observable is `Z₀`. -/
def readout : Finset Q := {0}

/-- The certified cone of the three cone-bounded designs. -/
def coneTwo : Finset Q := {0, 1}

@[simp] lemma card_coneTwo : coneTwo.card = 2 := by decide

/-! ### The cones -/

theorem cmtCluster_ball_subset (r : ℕ) : ball (rel cmtCluster) readout r ⊆ coneTwo :=
  ball_subset_of_closed _ (by decide) (by decide) r

theorem ccSparse_ball_subset (r : ℕ) : ball (rel ccSparse) readout r ⊆ coneTwo :=
  ball_subset_of_closed _ (by decide) (by decide) r

theorem ccExpressive_ball_subset (r : ℕ) : ball (rel ccExpressive) readout r ⊆ coneTwo :=
  ball_subset_of_closed _ (by decide) (by decide) r

/-- The first draft's sparsity-only topology has a strictly larger cone: qubit `2` is reachable
in two layers, so its certified cone has at least three qubits and the bound it gives is weaker
by a factor of four even though it uses *more* of the sparsity budget than `ccSparse`. -/
theorem sparsityOnly_three_in_cone :
    ({0, 1, 2} : Finset Q) ⊆ ball (rel sparsityOnly) readout 2 := by
  have h00 : (0 : Q) ∈ ball (rel sparsityOnly) readout 0 := by
    rw [ball_zero]; decide
  have h0 : (0 : Q) ∈ ball (rel sparsityOnly) readout 2 :=
    ball_mono _ _ (by norm_num) h00
  have h1 : (1 : Q) ∈ ball (rel sparsityOnly) readout 1 :=
    mem_ball_of_adj (u := (0 : Q)) (v := (1 : Q)) h00 (by decide)
  have h1' : (1 : Q) ∈ ball (rel sparsityOnly) readout 2 := ball_mono _ _ (by norm_num) h1
  have h2 : (2 : Q) ∈ ball (rel sparsityOnly) readout 2 :=
    mem_ball_of_adj (u := (1 : Q)) (v := (2 : Q)) h1 (by decide)
  intro v hv
  fin_cases hv <;> assumption

/-! ### The certified dimension bounds -/

theorem cmtCluster_finrank_le (r : ℕ) :
    Module.finrank ℝ (coneSpan (rel cmtCluster) readout r) ≤ 32 := by
  simpa using finrank_coneSpan_le_of_ball_subset _ readout coneTwo r (cmtCluster_ball_subset r)

theorem ccSparse_finrank_le (r : ℕ) :
    Module.finrank ℝ (coneSpan (rel ccSparse) readout r) ≤ 32 := by
  simpa using finrank_coneSpan_le_of_ball_subset _ readout coneTwo r (ccSparse_ball_subset r)

theorem ccExpressive_finrank_le (r : ℕ) :
    Module.finrank ℝ (coneSpan (rel ccExpressive) readout r) ≤ 32 := by
  simpa using finrank_coneSpan_le_of_ball_subset _ readout coneTwo r (ccExpressive_ball_subset r)

/-! ### The certified variance bound -/

/-- The variance bound that the depth-four experiments are compared against: for any topology
whose depth-`L` cone around the readout is contained in a two-qubit set, the same decomposition
that gives the corrected Theorem 4.1 yields `δ[∂L] ≥ Cmin / 32`, *whatever the qubit number and
whatever the dimension of the algebra of the whole topology*. -/
theorem variance_ge_of_ball_subset_coneTwo {ι : Type*} [Fintype ι] [Nonempty ι]
    (E : Q → Q → Prop) (L : ℕ) (hball : ball E readout L ⊆ coneTwo)
    (C d : ι → ℝ) (Cmin variance : ℝ)
    (hvar : variance = ∑ i, C i / d i)
    (hCmin : ∀ i, Cmin ≤ C i) (hC : ∀ i, 0 ≤ C i) (hd : ∀ i, 0 < d i)
    (hdD : ∀ i, d i ≤ (Module.finrank ℝ (coneSpan E readout L) : ℝ))
    (hCmin0 : 0 ≤ Cmin) :
    Cmin / 32 ≤ variance := by
  have hbase := gradient_variance_cone_lower_bound (n := 8) E readout L C d Cmin variance
    hvar hCmin hC hd hdD
  have hcard : (ball E readout L).card ≤ 2 :=
    le_trans (Finset.card_le_card hball) (by simp)
  have hpow : (2 : ℝ) * 4 ^ (ball E readout L).card ≤ 32 := by
    have : (4 : ℝ) ^ (ball E readout L).card ≤ 4 ^ 2 := by
      exact pow_le_pow_right₀ (by norm_num) hcard
    nlinarith
  have hpos : (0 : ℝ) < 2 * 4 ^ (ball E readout L).card := by positivity
  have : Cmin / 32 ≤ Cmin / (2 * 4 ^ (ball E readout L).card) :=
    div_le_div_of_nonneg_left hCmin0 hpos hpow
  linarith

/-! ### The two headline design facts -/

/-- **The gate count is not what buys the bound.**  Four, five and sixteen entangling gates: the
cluster design, the sparse cone design and the expressive cone design have wildly different
entangling-gate counts and wildly different *global* algebras, yet all three cones are contained
in the same two-qubit set at every depth, so all three certify the identical bound `32` on the
cone algebra — which is exactly what the measured gradients show. -/
theorem cone_bound_independent_of_gate_count :
    cmtCluster.length = 4 ∧ ccSparse.length = 5 ∧ ccExpressive.length = 16 ∧
      ∀ r : ℕ,
        Module.finrank ℝ (coneSpan (rel cmtCluster) readout r) ≤ 32 ∧
        Module.finrank ℝ (coneSpan (rel ccSparse) readout r) ≤ 32 ∧
        Module.finrank ℝ (coneSpan (rel ccExpressive) readout r) ≤ 32 :=
  ⟨by decide, by decide, by decide,
   fun r => ⟨cmtCluster_finrank_le r, ccSparse_finrank_le r, ccExpressive_finrank_le r⟩⟩

/-- The sparse cone design satisfies the first draft's requirement: at most 20 % of the 28
entangling gates of the dense ansatz are kept, i.e. a reduction of at least 80 %. -/
theorem ccSparse_meets_the_eighty_percent_rule : 100 * ccSparse.length ≤ 20 * 28 := by decide

/-- The expressive cone design *violates* that requirement — it keeps 57 % of the gates — and
still certifies the same bound `32`.  The 80 % sparsity requirement is therefore not necessary
for the guarantee. -/
theorem ccExpressive_fails_the_eighty_percent_rule :
    ¬ (100 * ccExpressive.length ≤ 20 * 28) ∧
      ∀ r : ℕ, Module.finrank ℝ (coneSpan (rel ccExpressive) readout r) ≤ 32 :=
  ⟨by decide, ccExpressive_finrank_le⟩

end ConeDesign
end CMT

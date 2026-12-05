import RequestProject.BlockCount

/-!
# A topology extractor that provably satisfies the corrected Lemma 4.1

The pipeline in the notebooks builds the entangling graph by thresholding a matrix:

```python
tau   = np.percentile(offdiag, 80)
edges = [(j, k) for j < k if C[j, k] >= tau]
```

Thresholding alone carries **no guarantee whatsoever** on the size of the connected components
of the resulting graph, and the corrected Lemma 4.1
(`CMT.finrank_cmtDLA_le_of_block_size`) needs exactly such a guarantee: it is bounded *cluster
size*, not sparsity and not bounded degree, that bounds the Dynamical Lie Algebra.  Indeed
`CMT.Impl.finrank_cmtDLA_cooc_ge` shows that for the matrix the notebooks actually compute the
thresholded graph is connected, so the bound is unavailable.

This file supplies the missing piece: a *capacity-constrained* greedy extractor.  Edges are
processed in order (in practice, by decreasing weight); an edge is kept when its two endpoints
already lie in the same cluster, or when merging their clusters keeps the cluster size within
the budget `b`; otherwise it is dropped.

* `CMT.Cluster.cluster` — the extractor (a fold over the candidate edge list maintaining a
  cluster label per qubit);
* `CMT.Cluster.cluster_sizeLe` — **every cluster it produces has at most `b` qubits**;
* `CMT.Cluster.accepted` — the topology it outputs;
* `CMT.Cluster.finrank_cmtDLA_accepted_le` — hence
  `dim_ℝ g_CMT ≤ 2·(n+1)·4^b`, and with `K` the number of clusters
  (`finrank_cmtDLA_accepted_le_count`) `dim_ℝ g_CMT ≤ 2·K·4^b`;
* `CMT.Cluster.gradient_variance_lower_bound_accepted` — plugged into the corrected
  Theorem 4.1, the extracted topology comes with the explicit variance bound
  `δ[∂L] ≥ Cmin / (2·(n+1)·4^b)`;
* `CMT.Cluster.accepted_of_step`, `CMT.Cluster.step_accepts` — the extractor is not vacuous:
  every candidate edge whose merge fits in the budget at the time it is processed *is* in the
  output graph.

`verification/corrected_pipeline.py` is the Python implementation of the same algorithm.
-/

open scoped BigOperators

namespace CMT.Cluster

variable {n : ℕ}

/-- The cluster with label `c` under the labelling `f`. -/
def classOf (f : Fin n → Fin n) (c : Fin n) : Finset (Fin n) :=
  Finset.univ.filter (fun x => f x = c)

/-- Merge the cluster of `y` into the cluster of `x`. -/
def merge (f : Fin n → Fin n) (x y : Fin n) : Fin n → Fin n :=
  fun z => if f z = f y then f x else f z

/-- One step of the extractor: keep the edge `e` if its endpoints are already in one cluster,
or if merging the two clusters keeps the size within the budget `b`; otherwise leave the
labelling unchanged (the edge is dropped). -/
def step (b : ℕ) (f : Fin n → Fin n) (e : Fin n × Fin n) : Fin n → Fin n :=
  if f e.1 = f e.2 then f
  else if (classOf f (f e.1)).card + (classOf f (f e.2)).card ≤ b then merge f e.1 e.2 else f

/-- The extractor: start with every qubit in its own cluster and fold over the candidate edges
(in practice sorted by decreasing correlation). -/
def cluster (b : ℕ) (edges : List (Fin n × Fin n)) : Fin n → Fin n :=
  edges.foldl (step b) id

/-- Every cluster of `f` has at most `b` qubits. -/
def SizeLe (b : ℕ) (f : Fin n → Fin n) : Prop := ∀ c, (classOf f c).card ≤ b

/-- `g` is coarser than `f`: qubits in a common cluster of `f` stay in a common cluster. -/
def Coarsens (f g : Fin n → Fin n) : Prop := ∀ x y, f x = f y → g x = g y

/-! ### The capacity invariant -/

lemma sizeLe_id {b : ℕ} (hb : 0 < b) : SizeLe b (id : Fin n → Fin n) := by
  intro c
  have : classOf (id : Fin n → Fin n) c = {c} := by
    ext x
    simp [classOf]
  rw [this]
  simpa using hb

lemma step_sizeLe {b : ℕ} {f : Fin n → Fin n} (hf : SizeLe b f) (e : Fin n × Fin n) :
    SizeLe b (step b f e) := by
  unfold step
  split_ifs with h1 h2
  · exact hf
  · -- the merging branch
    intro c
    by_cases hc : c = f e.1
    · subst hc
      have hsub : classOf (merge f e.1 e.2) (f e.1)
          ⊆ classOf f (f e.1) ∪ classOf f (f e.2) := by
        intro x hx
        simp only [classOf, Finset.mem_filter, Finset.mem_univ, true_and, merge] at hx ⊢
        simp only [Finset.mem_union, Finset.mem_filter, Finset.mem_univ, true_and]
        by_cases hxe : f x = f e.2
        · exact Or.inr hxe
        · simp only [hxe, if_false] at hx
          exact Or.inl hx
      exact le_trans (Finset.card_le_card hsub) (le_trans (Finset.card_union_le _ _) h2)
    · have hsub : classOf (merge f e.1 e.2) c ⊆ classOf f c := by
        intro x hx
        simp only [classOf, Finset.mem_filter, Finset.mem_univ, true_and, merge] at hx ⊢
        by_cases hxe : f x = f e.2
        · simp only [hxe, if_true] at hx
          exact absurd hx.symm hc
        · simpa [hxe] using hx
      exact le_trans (Finset.card_le_card hsub) (hf c)
  · exact hf

lemma foldl_sizeLe {b : ℕ} : ∀ (l : List (Fin n × Fin n)) {f : Fin n → Fin n},
    SizeLe b f → SizeLe b (l.foldl (step b) f)
  | [], _, hf => hf
  | e :: l, _f, hf => foldl_sizeLe l (step_sizeLe hf e)

/-- **The extracted topology has clusters of at most `b` qubits.**  This is the guarantee that
plain thresholding does not provide, and that the corrected Lemma 4.1 requires. -/
theorem cluster_sizeLe {b : ℕ} (hb : 0 < b) (edges : List (Fin n × Fin n)) :
    SizeLe b (cluster b edges) :=
  foldl_sizeLe edges (sizeLe_id hb)

/-! ### Monotonicity: accepted edges stay accepted -/

lemma coarsens_refl (f : Fin n → Fin n) : Coarsens f f := fun _ _ h => h

lemma coarsens_trans {f g h : Fin n → Fin n} (h1 : Coarsens f g) (h2 : Coarsens g h) :
    Coarsens f h := fun x y hxy => h2 x y (h1 x y hxy)

lemma step_coarsens {b : ℕ} (f : Fin n → Fin n) (e : Fin n × Fin n) :
    Coarsens f (step b f e) := by
  intro x y hxy
  unfold step
  split_ifs with h1 h2
  · exact hxy
  · simp only [merge, hxy]
  · exact hxy

lemma foldl_coarsens {b : ℕ} : ∀ (l : List (Fin n × Fin n)) (f : Fin n → Fin n),
    Coarsens f (l.foldl (step b) f)
  | [], f => coarsens_refl f
  | e :: l, f =>
      coarsens_trans (step_coarsens (b := b) f e) (foldl_coarsens l (step b f e))

/-! ### The extracted topology -/

/-- The topology output by the extractor: those candidate edges whose endpoints ended up in a
common cluster. -/
def accepted (b : ℕ) (edges : List (Fin n × Fin n)) (j k : Fin n) : Prop :=
  ((j, k) ∈ edges ∨ (k, j) ∈ edges) ∧ cluster b edges j = cluster b edges k

lemma accepted_block (b : ℕ) (edges : List (Fin n × Fin n)) :
    ∀ j k, accepted b edges j k → ((cluster b edges j : ℕ)) = ((cluster b edges k : ℕ)) :=
  fun _ _ h => congrArg (fun z : Fin n => (z : ℕ)) h.2

lemma card_block_le {b : ℕ} {f : Fin n → Fin n} (hf : SizeLe b f) (c : ℕ) :
    (Finset.univ.filter (fun j : Fin n => ((f j : ℕ)) = c)).card ≤ b := by
  by_cases hc : c < n
  · have : (Finset.univ.filter (fun j : Fin n => ((f j : ℕ)) = c)) = classOf f ⟨c, hc⟩ := by
      ext j
      simp only [classOf, Finset.mem_filter, Finset.mem_univ, true_and, Fin.ext_iff]
    rw [this]
    exact hf _
  · have : (Finset.univ.filter (fun j : Fin n => ((f j : ℕ)) = c)) = ∅ := by
      refine Finset.filter_false_of_mem ?_
      intro j _
      have := (f j).isLt
      omega
    simp [this]

/-- **The extracted topology satisfies the corrected Lemma 4.1.**  Whatever candidate edge list
it is given, the capacity-constrained extractor returns a topology whose Dynamical Lie Algebra
has dimension at most `2·(n+1)·4^b`, i.e. *linear in the number of qubits* for a constant
cluster budget `b`. -/
theorem finrank_cmtDLA_accepted_le (b : ℕ) (hb : 0 < b) (edges : List (Fin n × Fin n)) :
    Module.finrank ℝ (cmtDLA (accepted b edges)) ≤ 2 * ((n + 1) * 4 ^ b) :=
  finrank_cmtDLA_le_of_block_size _ (fun j => ((cluster b edges j : ℕ))) b
    (accepted_block b edges) (fun c => card_block_le (cluster_sizeLe hb edges) c)

/-- The same bound in terms of the number `K` of clusters actually produced — the quantity the
corrected pipeline should report. -/
theorem finrank_cmtDLA_accepted_le_count (b : ℕ) (hb : 0 < b) (edges : List (Fin n × Fin n))
    (K : ℕ) (hK : (Finset.univ.image (fun j => ((cluster b edges j : ℕ)))).card ≤ K)
    (hn : 0 < n) :
    Module.finrank ℝ (cmtDLA (accepted b edges)) ≤ 2 * (K * 4 ^ b) :=
  finrank_cmtDLA_le_of_block_count _ (fun j => ((cluster b edges j : ℕ))) K b
    (accepted_block b edges) hK (fun c => card_block_le (cluster_sizeLe hb edges) c) hn

/-- **Corrected Theorem 4.1 for the extracted topology.**  Under the Eq. (25) decomposition with
nonnegative projections bounded below by `Cmin`, the topology produced by the capacity-
constrained extractor has gradient variance at least `Cmin / (2·(n+1)·4^b)`: an explicit
inverse-linear-in-`n` lower bound, obtained from the data-derived graph itself. -/
theorem gradient_variance_lower_bound_accepted {ι : Type*} [Fintype ι] [Nonempty ι]
    (b : ℕ) (hb : 0 < b) (edges : List (Fin n × Fin n))
    (C d : ι → ℝ) (Cmin : ℝ) (variance : ℝ)
    (hvar : variance = ∑ i, C i / d i)
    (hCmin : ∀ i, Cmin ≤ C i) (hC : ∀ i, 0 ≤ C i)
    (hd : ∀ i, 0 < d i)
    (hdD : ∀ i, d i ≤ (Module.finrank ℝ (cmtDLA (accepted b edges)) : ℝ)) :
    Cmin / (2 * ((n : ℝ) + 1) * 4 ^ b) ≤ variance :=
  gradient_variance_poly_lower_bound _ (fun j => ((cluster b edges j : ℕ))) b
    (accepted_block b edges) (fun c => card_block_le (cluster_sizeLe hb edges) c)
    C d Cmin variance hvar hCmin hC hd hdD

/-! ### The extractor is not vacuous -/

/-- A step keeps the edge exactly when the endpoints are already in one cluster or the merge
fits in the budget. -/
lemma step_accepts {b : ℕ} (f : Fin n → Fin n) (e : Fin n × Fin n)
    (h : f e.1 = f e.2 ∨ (classOf f (f e.1)).card + (classOf f (f e.2)).card ≤ b) :
    step b f e e.1 = step b f e e.2 := by
  unfold step
  split_ifs with h1 h2
  · exact h1
  · simp only [merge]
    simp [h1]
  · rcases h with h | h
    · exact h
    · exact absurd h h2

/-- **Non-vacuity.**  Every candidate edge that fits in the budget when it is processed appears
in the output topology: the extractor drops an edge only when keeping it would create a cluster
larger than `b`. -/
theorem accepted_of_step {b : ℕ} (l₁ l₂ : List (Fin n × Fin n)) (e : Fin n × Fin n)
    (h : step b (l₁.foldl (step b) id) e e.1 = step b (l₁.foldl (step b) id) e e.2) :
    accepted b (l₁ ++ e :: l₂) e.1 e.2 := by
  refine ⟨Or.inl (by simp), ?_⟩
  have hfold : cluster b (l₁ ++ e :: l₂)
      = l₂.foldl (step b) (step b (l₁.foldl (step b) id) e) := by
    rw [cluster, List.foldl_append, List.foldl_cons]
  rw [hfold]
  exact foldl_coarsens l₂ _ e.1 e.2 h

/-- A concrete run: with a budget of two qubits per cluster and the candidate list
`(0,1), (2,3), (0,2)`, the extractor keeps the first two edges and drops the third, which would
have merged the two clusters into one of four qubits. -/
theorem accepted_example :
    accepted 2 [((0 : Fin 4), (1 : Fin 4)), (2, 3), (0, 2)] 0 1 ∧
      accepted 2 [((0 : Fin 4), (1 : Fin 4)), (2, 3), (0, 2)] 2 3 ∧
      ¬ accepted 2 [((0 : Fin 4), (1 : Fin 4)), (2, 3), (0, 2)] 0 2 := by
  refine ⟨⟨by decide, by decide⟩, ⟨by decide, by decide⟩, ?_⟩
  rintro ⟨-, h⟩
  exact absurd h (by decide)

end CMT.Cluster

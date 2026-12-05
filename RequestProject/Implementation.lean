import RequestProject.DLA
import RequestProject.Corrected

/-!
# Audit of the accompanying implementation

The notebooks shipped with the manuscript (`cmt-barren.ipynb`,
`asymptotic-variance-8-qubits.ipynb`, `critical-noise-threshold-8-qubits.ipynb`) do **not**
build the entangling topology from the data in the gradient-variance experiments.  They build
it with

```python
hea_edges = [(i, j) for i in range(n) for j in range(i + 1, n)]
cmt_edges = hea_edges[:max(1, int(len(hea_edges) * 0.20))]      # "80% sparsity"
```

i.e. the "CMT-QNN" topology is the *lexicographic prefix* of the complete-graph edge list.
This file models exactly that construction (`heaEdges`, `cmtEdges`) and records what it means
for the theory of `RequestProject/Corrected.lean`:

* `CMT.Impl.cmt_eq_hea_two` — at `n = 2` the two lists coincide: the "sparse" and the "dense"
  circuit are literally the same circuit, so the improvement reported for `n = 2` measures only
  the Monte-Carlo error of the variance estimator;
* `CMT.Impl.cmtEdges_eight` — at `n = 8` the topology is the five-edge star
  `0-1, 0-2, 0-3, 0-4, 0-5`, and qubits `6, 7` carry no entangling gate at all;
* `CMT.Impl.star_mem_cmtEdges` — from `n = 10` on, the prefix already contains the whole star
  centred at qubit `0`, so the graph is connected;
* `CMT.Impl.finrank_cmtDLA_impl_ge` — consequently, for every `n ≥ 10` the implemented
  "80% sparse" ansatz has Dynamical Lie Algebra dimension at least `4 ^ n - 1`, exactly the
  value of the dense HEA: the implemented sparsification removes no DLA dimension whatsoever;
* `CMT.Impl.impl_block_size_ge` — and no cluster decomposition of the implemented topology has
  blocks smaller than `n`, so the corrected Lemma 4.1
  (`CMT.finrank_cmtDLA_le_of_block_size`) gives it no nontrivial bound.
-/

namespace CMT.Impl

open scoped BigOperators

/-- The dense HEA edge list of the notebooks:
`[(i, j) for i in range(n) for j in range(i + 1, n)]`. -/
def heaEdges (n : ℕ) : List (ℕ × ℕ) :=
  (List.range n).flatMap (fun i => ((List.range n).drop (i + 1)).map (fun j => (i, j)))

/-- The "CMT-QNN" edge list of the notebooks:
`hea_edges[:max(1, int(len(hea_edges) * 0.20))]`.  (For every `n`, the Python expression
`int(len(hea_edges) * 0.20)` evaluates to `len(hea_edges) / 5` in natural-number division.) -/
def cmtEdges (n : ℕ) : List (ℕ × ℕ) :=
  (heaEdges n).take (max 1 ((heaEdges n).length / 5))

/-! ### The concrete topologies that were simulated -/

/-- At `n = 2` the "80% sparse" edge list is the complete edge list: the CMT-QNN and the HEA
runs of the `n = 2` benchmark execute the *same* circuit. -/
theorem cmt_eq_hea_two : cmtEdges 2 = heaEdges 2 := rfl

/-- The `n = 4` benchmark uses a single entangling gate. -/
theorem cmtEdges_four : cmtEdges 4 = [(0, 1)] := rfl

/-- The `n = 6` benchmark uses a three-edge star centred at qubit `0`. -/
theorem cmtEdges_six : cmtEdges 6 = [(0, 1), (0, 2), (0, 3)] := rfl

/-- The `n = 8` benchmarks use a five-edge star centred at qubit `0`, as printed by the
notebook (`Total HEA Edges: 28 | CMT Edges: 5`). -/
theorem cmtEdges_eight : cmtEdges 8 = [(0, 1), (0, 2), (0, 3), (0, 4), (0, 5)] := rfl

/-- Edge counts at `n = 8`, matching the notebook output. -/
theorem card_edges_eight : (heaEdges 8).length = 28 ∧ (cmtEdges 8).length = 5 :=
  ⟨rfl, rfl⟩

/-- In the `8`-qubit runs, qubits `6` and `7` are touched by no entangling gate: two of the
eight qubits are left completely unentangled. -/
theorem qubits_six_seven_isolated :
    ∀ e ∈ cmtEdges 8, e.1 ≠ 6 ∧ e.2 ≠ 6 ∧ e.1 ≠ 7 ∧ e.2 ≠ 7 := by decide

/-! ### The implemented topology for large `n` -/

lemma heaEdges_length (n : ℕ) : (heaEdges n).length = n * (n - 1) / 2 := by
  rw [heaEdges, List.length_flatMap]
  simp only [List.length_map, List.length_drop, List.length_range]
  rw [show ((List.range n).map (fun i => n - (i + 1))).sum
      = ∑ i ∈ Finset.range n, (n - (i + 1)) from rfl]
  have h1 : ∑ i ∈ Finset.range n, (n - (i + 1)) = ∑ i ∈ Finset.range n, (n - 1 - i) :=
    Finset.sum_congr rfl fun i _ => by omega
  have h2 : ∑ i ∈ Finset.range n, (n - 1 - i) = ∑ i ∈ Finset.range n, i :=
    Finset.sum_range_reflect (fun i => i) n
  have h3 := Finset.sum_range_id_mul_two n
  omega

lemma heaEdges_eq_star_append (n : ℕ) (hn : 0 < n) :
    ∃ rest, heaEdges n = ((List.range n).drop 1).map (fun j => ((0 : ℕ), j)) ++ rest := by
  obtain ⟨m, rfl⟩ : ∃ m, n = m + 1 := ⟨n - 1, by omega⟩
  refine ⟨(((List.range m).map Nat.succ).flatMap
      (fun i => ((List.range (m + 1)).drop (i + 1)).map (fun j => (i, j)))), ?_⟩
  rw [heaEdges, List.range_succ_eq_map]
  simp [List.flatMap_cons]

/-- From `n = 10` on, the prefix kept by the notebooks is long enough to contain the whole star
centred at qubit `0`. -/
theorem star_mem_cmtEdges {n : ℕ} (hn : 10 ≤ n) {j : ℕ} (hj0 : 0 < j) (hjn : j < n) :
    ((0 : ℕ), j) ∈ cmtEdges n := by
  obtain ⟨rest, hsplit⟩ := heaEdges_eq_star_append n (by omega)
  have hlen : (((List.range n).drop 1).map (fun j => ((0 : ℕ), j))).length = n - 1 := by simp
  have hmem : ((0 : ℕ), j) ∈ ((List.range n).drop 1).map (fun j => ((0 : ℕ), j)) := by
    simp only [List.mem_map]
    exact ⟨j, by simp [List.range_eq_range']; omega, rfl⟩
  have key : ∀ K, n - 1 ≤ K → ((0 : ℕ), j) ∈ (heaEdges n).take K := by
    intro K hK
    rw [hsplit, List.take_append, List.take_of_length_le (le_trans (le_of_eq hlen) hK)]
    exact List.mem_append_left _ hmem
  -- the number of edges kept is at least `n - 1`
  have hkeep : n - 1 ≤ max 1 ((heaEdges n).length / 5) := by
    rw [heaEdges_length]
    have hdiv : n * (n - 1) / 2 / 5 = n * (n - 1) / 10 := Nat.div_div_eq_div_mul _ _ _
    rw [hdiv]
    have h2 : n - 1 ≤ n * (n - 1) / 10 := by
      rw [Nat.le_div_iff_mul_le (by norm_num)]
      nlinarith [Nat.sub_le n 1]
    omega
  exact key _ hkeep

/-- The implemented topology, as a relation on qubits (a `CZ` gate is symmetric in its two
wires). -/
def implE (n : ℕ) (j k : Fin n) : Prop :=
  ((j : ℕ), (k : ℕ)) ∈ cmtEdges n ∨ ((k : ℕ), (j : ℕ)) ∈ cmtEdges n

/-- For `n ≥ 10` the implemented topology is connected: every qubit is joined to qubit `0`. -/
theorem implE_backwardConnected {n : ℕ} (hn : 10 ≤ n) : BackwardConnected (implE n) := by
  intro m hm hm1
  refine ⟨⟨0, by omega⟩, by simpa using hm1, Or.inl ?_⟩
  simpa using star_mem_cmtEdges hn hm1 hm

/-- **The implemented sparsification removes no DLA dimension.**  For every `n ≥ 10` the
topology actually used by the notebooks (`hea_edges[:20%]`) has Dynamical Lie Algebra of
dimension at least `4 ^ n - 1` — the same lower bound as the dense hardware-efficient ansatz
(`CMT.finrank_cmtDLA_complete_ge`).  The mechanism claimed in the manuscript, a polynomially
bounded DLA, is therefore not realised by the implementation. -/
theorem finrank_cmtDLA_impl_ge {n : ℕ} (hn : 10 ≤ n) :
    4 ^ n - 1 ≤ Module.finrank ℝ (cmtDLA (implE n)) :=
  finrank_cmtDLA_ge_of_backwardConnected _ (implE_backwardConnected hn)

/-- **The corrected Lemma 4.1 does not apply to the implemented topology either.**  For
`n ≥ 10`, any partition of the qubits whose blocks contain all the active edges has a block
with all `n` qubits, so the cluster bound `CMT.finrank_cmtDLA_le_of_block_size` can only be
invoked with `b ≥ n`, where it is vacuous. -/
theorem impl_block_size_ge {n : ℕ} (hn : 10 ≤ n) (B : Fin n → ℕ) (b : ℕ)
    (hE : ∀ j k, implE n j k → B j = B k)
    (hB : ∀ c : ℕ, (Finset.univ.filter (fun j => B j = c)).card ≤ b) : n ≤ b := by
  classical
  set z : Fin n := ⟨0, by omega⟩ with hz
  have hall : ∀ j : Fin n, B j = B z := by
    intro j
    rcases Nat.eq_zero_or_pos (j : ℕ) with h | h
    · have : j = z := Fin.ext (by simp [hz, h])
      rw [this]
    · exact (hE z j (Or.inl (by simpa [hz] using star_mem_cmtEdges hn h j.isLt))).symm
  have hfilter : (Finset.univ.filter (fun j : Fin n => B j = B z)) = Finset.univ := by
    apply Finset.filter_true_of_mem
    intro j _
    exact hall j
  have := hB (B z)
  rw [hfilter] at this
  simpa using this

/-! ### Arithmetic of the archived experimental outputs

The following are simple checks on the numbers actually printed by the notebooks stored with
the manuscript; they are recorded here so that the report's claims about them are machine
checked. -/

/-- `critical-noise-threshold-8-qubits.ipynb` prints, at `p = 0.10`, the variances
`HEA: 0.00052278` and `CMT: 0.00094937`.  Their ratio is below `2`, not the "over 35 times
greater" of the abstract and of Section 5.3. -/
theorem archived_ratio_p010_lt_two :
    (0.00094937 : ℝ) / 0.00052278 < 2 := by
  norm_num

/-- Two archived runs of the *same* 8-qubit configuration (`p = 0.05`, 50 parameter samples)
give sparse-to-dense variance ratios `0.00589195 / 0.00259263 > 2.2` and
`0.00398173 / 0.00368402 < 1.1`: the run-to-run spread of the estimator is larger than the
effect being reported. -/
theorem archived_ratio_runs_inconsistent :
    (2.2 : ℝ) < 0.00589195 / 0.00259263 ∧ (0.00398173 : ℝ) / 0.00368402 < 1.1 := by
  constructor <;> norm_num

/-- The "4.6× faster convergence" of Table 3 is the quotient of the two loss *reductions*
(`21.4% / 4.6%`), not a ratio of epochs. -/
theorem table3_speedup_is_ratio_of_reductions :
    |(21.4 : ℝ) / 4.6 - 4.65| < 0.01 := by
  rw [abs_lt]
  constructor <;> norm_num

end CMT.Impl

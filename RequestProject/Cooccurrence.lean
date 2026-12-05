import RequestProject.DLA

/-!
# The co-occurrence matrix as it is actually computed

`extract_topology` in the notebooks computes, from features `X` that have *already* been
normalised to `[0,1]` (pixel values divided by `255`),

```python
X_norm = 1 / (1 + np.exp(-X))          # sigmoid of data already in [0,1]
C = np.dot(X_norm.T, X_norm) / M       # uncentred second moment
edges = [(j,k) : C[j,k] >= tau]        # tau = 80th percentile
```

Two consequences are recorded here.

* `CMT.Impl.cooc_sub_rankOne_abs_le` — because the logistic map squeezes `[0,1]` into
  `[1/2, 3/4]`, the matrix `C` differs from the rank-one matrix `m_j · m_k` of the feature
  means by at most `1/32` in every entry.  `C` is therefore a measure of joint *brightness*,
  not of correlation: centring (as in a covariance or Pearson matrix) is exactly the step that
  is missing.
* `CMT.Impl.finrank_cmtDLA_cooc_ge` — for a rank-one-plus-`ε` matrix the thresholded graph is
  a *star*: if no feature is isolated, then at the slightly lower threshold `τ - 2ε` every
  feature is joined to the brightest one, the topology is connected, and the Dynamical Lie
  Algebra is again the whole of `su(2ⁿ)`.  So the data-derived topology bounds the DLA only if
  the threshold is raised far enough to break the graph into small components — which is the
  hypothesis of the corrected Lemma 4.1 (`CMT.finrank_cmtDLA_le_of_block_size`).
-/

namespace CMT.Impl

open scoped BigOperators

/-! ### The logistic map squeezes `[0,1]` into `[1/2, 3/4]` -/

/-- The logistic function used by `extract_topology`. -/
noncomputable def sigmoid (x : ℝ) : ℝ := 1 / (1 + Real.exp (-x))

lemma sigmoid_ge_half {x : ℝ} (hx : 0 ≤ x) : 1 / 2 ≤ sigmoid x := by
  have h1 : Real.exp (-x) ≤ 1 := Real.exp_le_one_iff.mpr (by linarith)
  have h2 : (0 : ℝ) < 1 + Real.exp (-x) := by positivity
  have := one_div_le_one_div_of_le h2 (by linarith : 1 + Real.exp (-x) ≤ 2)
  simpa [sigmoid] using this

lemma sigmoid_le_three_quarters {x : ℝ} (hx : x ≤ 1) : sigmoid x ≤ 3 / 4 := by
  have h3 : (1 : ℝ) / 3 < Real.exp (-1) := by
    have he : Real.exp (-1) = 1 / Real.exp 1 := by rw [Real.exp_neg]; simp [one_div]
    rw [he, lt_div_iff₀ (Real.exp_pos 1)]
    nlinarith [Real.exp_one_lt_d9]
  have hmono : Real.exp (-1) ≤ Real.exp (-x) := Real.exp_le_exp.mpr (by linarith)
  have h4 : (4 : ℝ) / 3 ≤ 1 + Real.exp (-x) := by linarith
  have := one_div_le_one_div_of_le (by norm_num : (0 : ℝ) < 4 / 3) h4
  simpa [sigmoid] using this.trans (by norm_num)

/-! ### The co-occurrence matrix is rank one up to `1/32` -/

variable {M n : ℕ}

/-- The empirical mean of a sample. -/
noncomputable def mean (f : Fin M → ℝ) : ℝ := (∑ i, f i) / M

/-- The co-occurrence matrix `C_jk = (1/M) ∑_i s_ij s_ik` computed by `extract_topology`. -/
noncomputable def cooc (s : Fin M → Fin n → ℝ) (j k : Fin n) : ℝ :=
  (∑ i, s i j * s i k) / M

/-- The algebraic identity behind the bound: `M·∑ xy - (∑x)(∑y)` is half a double sum of
products of increments. -/
lemma sum_mul_sub_mul_sum (x y : Fin M → ℝ) :
    ∑ i, ∑ i', (x i - x i') * (y i - y i')
      = 2 * ((M : ℝ) * (∑ i, x i * y i) - (∑ i, x i) * (∑ i, y i)) := by
  have expand : ∀ i, ∑ i', (x i - x i') * (y i - y i')
      = (M : ℝ) * (x i * y i) - x i * (∑ i', y i') - (∑ i', x i') * y i
        + ∑ i', x i' * y i' := by
    intro i
    rw [Finset.sum_congr rfl (fun i' _ => by ring :
      ∀ i' ∈ Finset.univ, (x i - x i') * (y i - y i')
        = x i * y i - x i * y i' - x i' * y i + x i' * y i')]
    rw [Finset.sum_add_distrib, Finset.sum_sub_distrib, Finset.sum_sub_distrib,
      ← Finset.mul_sum, ← Finset.sum_mul]
    simp only [Finset.sum_const, Finset.card_univ, Fintype.card_fin, nsmul_eq_mul,
      ← Finset.mul_sum]
    ring
  rw [Finset.sum_congr rfl (fun i _ => expand i)]
  rw [Finset.sum_add_distrib, Finset.sum_sub_distrib, Finset.sum_sub_distrib,
    ← Finset.mul_sum, ← Finset.sum_mul, ← Finset.mul_sum]
  simp only [Finset.sum_const, Finset.card_univ, Fintype.card_fin, nsmul_eq_mul,
    Finset.mul_sum]
  ring

/-- **The implemented co-occurrence matrix is rank one up to `1/32`.**  If every preprocessed
feature value lies in `[1/2, 3/4]` — which is what the notebook's `sigmoid` of data already
normalised to `[0,1]` guarantees — then `C_jk` differs from the product of the feature means by
at most `1/32`.  The spread of `C` is therefore driven by the mean brightness of the two
features, not by their correlation. -/
theorem cooc_sub_rankOne_abs_le (s : Fin M → Fin n → ℝ) (hM : 0 < M)
    (hs : ∀ i j, 1 / 2 ≤ s i j ∧ s i j ≤ 3 / 4) (j k : Fin n) :
    |cooc s j k - mean (fun i => s i j) * mean (fun i => s i k)| ≤ 1 / 32 := by
  have hMR : (0 : ℝ) < (M : ℝ) := by exact_mod_cast hM
  set x : Fin M → ℝ := fun i => s i j with hx
  set y : Fin M → ℝ := fun i => s i k with hy
  have hbound : |∑ i, ∑ i', (x i - x i') * (y i - y i')| ≤ (M : ℝ) ^ 2 * (1 / 16) := by
    have hterm : ∀ i ∈ Finset.univ, |∑ i', (x i - x i') * (y i - y i')|
        ≤ (M : ℝ) * (1 / 16) := by
      intro i _
      refine le_trans (Finset.abs_sum_le_sum_abs _ _) ?_
      have : ∀ i' ∈ Finset.univ, |(x i - x i') * (y i - y i')| ≤ (1 : ℝ) / 16 := by
        intro i' _
        rw [abs_mul]
        have h1 : |x i - x i'| ≤ 1 / 4 := by
          rw [abs_le]
          constructor <;> [linarith [(hs i j).1, (hs i' j).2]; linarith [(hs i j).2, (hs i' j).1]]
        have h2 : |y i - y i'| ≤ 1 / 4 := by
          rw [abs_le]
          constructor <;> [linarith [(hs i k).1, (hs i' k).2]; linarith [(hs i k).2, (hs i' k).1]]
        have := mul_le_mul h1 h2 (abs_nonneg _) (by norm_num)
        linarith
      refine le_trans (Finset.sum_le_sum this) ?_
      simp [Finset.sum_const, Finset.card_univ]
    refine le_trans (Finset.abs_sum_le_sum_abs _ _) ?_
    refine le_trans (Finset.sum_le_sum hterm) ?_
    simp [Finset.sum_const, Finset.card_univ]
    ring_nf
    nlinarith [hMR]
  rw [sum_mul_sub_mul_sum] at hbound
  have hkey : |(M : ℝ) * (∑ i, x i * y i) - (∑ i, x i) * (∑ i, y i)|
      ≤ (M : ℝ) ^ 2 * (1 / 32) := by
    rw [abs_mul] at hbound
    simp only [abs_two] at hbound
    linarith
  have hrw : cooc s j k - mean (fun i => s i j) * mean (fun i => s i k)
      = ((M : ℝ) * (∑ i, x i * y i) - (∑ i, x i) * (∑ i, y i)) / (M : ℝ) ^ 2 := by
    rw [cooc, mean, mean]
    field_simp [hx, hy]
    ring
  rw [hrw, abs_div, abs_of_nonneg (by positivity : (0 : ℝ) ≤ (M : ℝ) ^ 2)]
  rw [div_le_iff₀ (by positivity)]
  linarith

/-- The same bound for the pipeline exactly as implemented: raw features already normalised to
`[0,1]`, then passed through `sigmoid`, then multiplied together without centring. -/
theorem cooc_sigmoid_sub_rankOne_abs_le (X : Fin M → Fin n → ℝ) (hM : 0 < M)
    (hX : ∀ i j, 0 ≤ X i j ∧ X i j ≤ 1) (j k : Fin n) :
    |cooc (fun i j => sigmoid (X i j)) j k
        - mean (fun i => sigmoid (X i j)) * mean (fun i => sigmoid (X i k))| ≤ 1 / 32 :=
  cooc_sub_rankOne_abs_le _ hM
    (fun i j => ⟨sigmoid_ge_half (hX i j).1, sigmoid_le_three_quarters (hX i j).2⟩) j k

/-! ### A thresholded rank-one matrix gives a star, hence the full algebra -/

/-- The topology obtained by thresholding a matrix `C` at level `tau`, as in
`edges = [(j,k) : C[j,k] >= tau]`. -/
def coocE (C : Fin n → Fin n → ℝ) (tau : ℝ) (j k : Fin n) : Prop := j ≠ k ∧ tau ≤ C j k

/-- **Every active edge forces an edge to the brightest feature.**  If `C` is within `eps` of
the rank-one matrix `m_j·m_k` and feature `h` has the largest mean, then any pair that survives
the threshold `tau` makes both of its endpoints neighbours of `h` at the threshold
`tau - 2·eps`. -/
theorem hub_edge_of_edge (m : Fin n → ℝ) (hm : ∀ j, 0 ≤ m j) (C : Fin n → Fin n → ℝ)
    (eps tau : ℝ) (hC : ∀ j k, |C j k - m j * m k| ≤ eps)
    (h : Fin n) (hmax : ∀ j, m j ≤ m h) {j k : Fin n} (hjk : coocE C tau j k) :
    tau - 2 * eps ≤ C h j := by
  have h1 : tau ≤ C j k := hjk.2
  have h2 : |C j k - m j * m k| ≤ eps := hC j k
  have h3 : m j * m k ≥ tau - eps := by
    rw [abs_le] at h2
    linarith [h2.2]
  have h4 : m j * m k ≤ m h * m j := by
    rw [mul_comm (m h) (m j)]
    exact mul_le_mul_of_nonneg_left (hmax k) (hm j)
  have h5 : |C h j - m h * m j| ≤ eps := hC h j
  rw [abs_le] at h5
  linarith [h5.1]

/-- **The data-derived topology is connected unless features drop out.**  Suppose the
co-occurrence matrix is within `eps` of the rank-one matrix of feature means, the brightest
feature is qubit `0`, and every other feature carries at least one active edge at threshold
`tau`.  Then at the threshold `tau - 2·eps` the topology is a connected star, so its Dynamical
Lie Algebra is the whole of `su(2ⁿ)` and no polynomial bound of the kind claimed in Lemma 4.1
holds. -/
theorem finrank_cmtDLA_cooc_ge {n : ℕ} (hn : 0 < n) (m : Fin n → ℝ) (hm : ∀ j, 0 ≤ m j)
    (C : Fin n → Fin n → ℝ) (eps tau : ℝ) (hC : ∀ j k, |C j k - m j * m k| ≤ eps)
    (hmax : ∀ j, m j ≤ m ⟨0, hn⟩)
    (hactive : ∀ j : Fin n, (j : ℕ) ≠ 0 → ∃ k, coocE C tau j k) :
    4 ^ n - 1 ≤ Module.finrank ℝ (cmtDLA (coocE C (tau - 2 * eps))) := by
  refine finrank_cmtDLA_ge_of_backwardConnected _ ?_
  intro p hp hp0
  refine ⟨⟨0, hn⟩, by simpa using hp0, ?_, ?_⟩
  · intro hcon
    have : (0 : ℕ) = p := congrArg Fin.val hcon
    omega
  · obtain ⟨k, hk⟩ := hactive ⟨p, hp⟩ (by simp; omega)
    exact hub_edge_of_edge m hm C eps tau hC ⟨0, hn⟩ hmax hk

end CMT.Impl

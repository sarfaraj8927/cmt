import RequestProject.Cooccurrence
import RequestProject.BlockCount

/-!
# Correlation done correctly: centring, invariance, and a worked example

`RequestProject/Cooccurrence.lean` shows that the matrix computed by `extract_topology`,

```python
X_norm = 1 / (1 + np.exp(-X))     # sigmoid of data already in [0,1]
C      = X_norm.T @ X_norm / M    # uncentred second moment
```

is within `1/32` of the rank-one matrix of feature means, so that thresholding it ranks pairs by
joint *brightness*.  This file supplies the corrected statistic and its properties.

* `CMT.Corr.cov_eq_cooc_sub_mean_mul` — centring removes *exactly* the rank-one term that
  `CMT.Impl.cooc_sigmoid_sub_rankOne_abs_le` bounds: `cov = C − m mᵀ`.  This identifies the one
  line that has to change in the pipeline.
* `CMT.Corr.cooc_ranking_differs_from_cov` — the change is not cosmetic: on explicit data the
  uncentred matrix ranks a pair of *constant* (perfectly uninformative) features above a pair of
  perfectly correlated ones, which the covariance ranks the other way round.
* `CMT.Corr.cov_affine`, `CMT.Corr.threshold_scale_invariant` — the covariance transforms
  covariantly under a per-feature affine renormalisation, so the extracted edge set does not
  depend on the (arbitrary) scaling of the pixel values; the sigmoid squashing of the notebooks
  has no such property.
* `CMT.Corr.finrank_cmtDLA_blockData_le` — a full worked example: for data with two independent
  feature pairs, the thresholded *covariance* graph splits into two clusters of two qubits and
  the corrected Lemma 4.1 gives `dim_ℝ g_CMT ≤ 64`, versus `≥ 255` for the dense ansatz.
-/

open scoped BigOperators

namespace CMT.Corr

open CMT.Impl (mean cooc)

variable {M n : ℕ}

/-- The empirical covariance matrix of the features — the statistic that `extract_topology`
should be computing. -/
noncomputable def cov (s : Fin M → Fin n → ℝ) (j k : Fin n) : ℝ :=
  (∑ i, (s i j - mean (fun i => s i j)) * (s i k - mean (fun i => s i k))) / M

/-- The centred/uncentred second-moment identity for one pair of features. -/
lemma sum_centered_eq (hM : 0 < M) (x y : Fin M → ℝ) :
    ∑ i, (x i - (∑ i, x i) / M) * (y i - (∑ i, y i) / M)
      = (∑ i, x i * y i) - (∑ i, x i) * (∑ i, y i) / M := by
  have hM' : (M : ℝ) ≠ 0 := Nat.cast_ne_zero.mpr hM.ne'
  have h : ∀ i ∈ Finset.univ, (x i - (∑ i, x i) / M) * (y i - (∑ i, y i) / M)
      = x i * y i - ((∑ i, y i) / M) * x i - ((∑ i, x i) / M) * y i
        + ((∑ i, x i) / M) * ((∑ i, y i) / M) := fun i _ => by ring
  rw [Finset.sum_congr rfl h, Finset.sum_add_distrib, Finset.sum_sub_distrib,
    Finset.sum_sub_distrib, ← Finset.mul_sum, ← Finset.mul_sum]
  simp only [Finset.sum_const, Finset.card_univ, Fintype.card_fin, nsmul_eq_mul]
  field_simp
  ring

/-- **Centring removes exactly the rank-one brightness term.**  The covariance is the
uncentred second moment computed by the notebooks minus the product of the feature means, i.e.
minus the rank-one matrix that `CMT.Impl.cooc_sigmoid_sub_rankOne_abs_le` shows the notebooks'
matrix is equal to up to `1/32`. -/
theorem cov_eq_cooc_sub_mean_mul (hM : 0 < M) (s : Fin M → Fin n → ℝ) (j k : Fin n) :
    cov s j k = cooc s j k - mean (fun i => s i j) * mean (fun i => s i k) := by
  have hM' : (M : ℝ) ≠ 0 := Nat.cast_ne_zero.mpr hM.ne'
  simp only [cov, cooc, mean]
  rw [sum_centered_eq hM]
  field_simp

/-! ### The uncentred matrix ranks pairs differently -/

/-- Two samples of four features: features `0, 1` are constant (and therefore carry no
information), features `2, 3` are perfectly correlated with each other. -/
noncomputable def sRank : Fin 2 → Fin 4 → ℝ :=
  fun i j => if (j : ℕ) < 2 then 1 else (if (i : ℕ) = 0 then 0 else 1)

/-- **The uncentred second moment is not a correlation.**  On the data `sRank` it ranks the pair
of constant features `(0,1)` *above* the pair of perfectly correlated features `(2,3)`, while
the covariance ranks them the other way round — the constant pair having, correctly, zero
covariance.  Thresholding the uncentred matrix therefore selects the uninformative pair and
discards the informative one. -/
theorem cooc_ranking_differs_from_cov :
    cov sRank 2 3 > cov sRank 0 1 ∧ cooc sRank 2 3 < cooc sRank 0 1 ∧ cov sRank 0 1 = 0 := by
  refine ⟨?_, ?_, ?_⟩ <;> simp only [cov, cooc, mean, sRank, Fin.sum_univ_two] <;> norm_num

/-! ### Invariance of the corrected statistic -/

/-- The covariance transforms covariantly under a per-feature affine renormalisation
`x ↦ a·x + t j` of the data. -/
theorem cov_affine (s : Fin M → Fin n → ℝ) (a : ℝ) (t : Fin n → ℝ) (j k : Fin n) :
    cov (fun i j => a * s i j + t j) j k = a ^ 2 * cov s j k := by
  by_cases hM : M = 0
  · subst hM; simp [cov]
  have hM' : (M : ℝ) ≠ 0 := Nat.cast_ne_zero.mpr hM
  have hmean : ∀ j : Fin n, mean (fun i => a * s i j + t j) = a * mean (fun i => s i j) + t j := by
    intro j
    simp only [mean, Finset.sum_add_distrib, ← Finset.mul_sum, Finset.sum_const,
      Finset.card_univ, Fintype.card_fin, nsmul_eq_mul]
    field_simp
  simp only [cov, hmean]
  rw [Finset.sum_congr rfl (fun i _ => by ring :
    ∀ i ∈ Finset.univ,
      (a * s i j + t j - (a * mean (fun i => s i j) + t j)) *
        (a * s i k + t k - (a * mean (fun i => s i k) + t k))
        = a ^ 2 * ((s i j - mean (fun i => s i j)) * (s i k - mean (fun i => s i k)))),
    ← Finset.mul_sum, mul_div_assoc]

/-- Consequently the edge set extracted by thresholding the covariance is invariant under a
rescaling of the data: rescaling by `a > 0` merely rescales the threshold by `a²`.  (The
sigmoid squashing used in the notebooks has no such invariance.) -/
theorem threshold_scale_invariant (s : Fin M → Fin n → ℝ) (a : ℝ) (ha : 0 < a)
    (t : Fin n → ℝ) (tau : ℝ) (j k : Fin n) :
    (a ^ 2 * tau ≤ cov (fun i j => a * s i j + t j) j k) ↔ (tau ≤ cov s j k) := by
  rw [cov_affine]
  have ha2 : (0 : ℝ) < a ^ 2 := by positivity
  constructor
  · intro h; nlinarith
  · intro h; nlinarith

/-! ### A worked example: block-structured data give a clustered topology -/

/-- Four samples of four features.  Features `0, 1` are copies of one another, features `2, 3`
are copies of another, and the two groups are uncorrelated. -/
noncomputable def sBlock : Fin 4 → Fin 4 → ℝ :=
  fun i j =>
    if (j : ℕ) < 2 then (if (i : ℕ) % 2 = 0 then 1 else 0) else (if (i : ℕ) < 2 then 1 else 0)

/-- The topology extracted from `sBlock` by thresholding the covariance at `τ = 1/10`. -/
def blockE (j k : Fin 4) : Prop := j ≠ k ∧ (1 : ℝ) / 10 ≤ cov sBlock j k

/-- The covariance matrix of `sBlock`: `1/4` inside each of the two feature pairs, `0` across
them. -/
lemma cov_sBlock (j k : Fin 4) :
    cov sBlock j k = if (j : ℕ) / 2 = (k : ℕ) / 2 then 1 / 4 else 0 := by
  fin_cases j <;> fin_cases k <;>
    simp only [cov, mean, sBlock, Fin.sum_univ_four] <;> norm_num

lemma blockE_iff (j k : Fin 4) : blockE j k → ((j : ℕ) / 2 = (k : ℕ) / 2) := by
  intro h
  obtain ⟨-, hcov⟩ := h
  by_contra hne
  rw [cov_sBlock, if_neg hne] at hcov
  norm_num at hcov

/-- **The corrected pipeline, end to end.**  For data whose features split into two independent
pairs, the thresholded *covariance* graph consists of two clusters of two qubits, and the
corrected Lemma 4.1 bounds the Dynamical Lie Algebra of the resulting ansatz by `64` — against
`4^4 - 1 = 255` for a topology containing a chain.  This is what the notebooks' Experiment 1
would have to report (the clusters, and their sizes) for Theorem 4.1 to be applicable. -/
theorem finrank_cmtDLA_blockData_le :
    Module.finrank ℝ (cmtDLA blockE) ≤ 64 ∧ 4 ^ 4 - 1 ≤ Module.finrank ℝ (cmtDLA (pathE (n := 4))) := by
  refine ⟨?_, finrank_cmtDLA_path_ge 4⟩
  have hK : (Finset.univ.image (fun j : Fin 4 => (j : ℕ) / 2)).card ≤ 2 := by decide
  have := finrank_cmtDLA_le_of_block_count blockE (fun j : Fin 4 => (j : ℕ) / 2) 2 2
    blockE_iff hK (CMT.card_cluster_le 2 (by norm_num)) (by norm_num)
  simpa using this

/-- The extracted topology is the expected one and is not empty: the two within-pair edges are
present and the cross-pair edge is not. -/
theorem blockE_edges : blockE 0 1 ∧ blockE 2 3 ∧ ¬ blockE 0 2 := by
  refine ⟨⟨by decide, ?_⟩, ⟨by decide, ?_⟩, ?_⟩
  · rw [cov_sBlock]; norm_num
  · rw [cov_sBlock]; norm_num
  · rintro ⟨-, h⟩
    rw [cov_sBlock] at h
    norm_num at h

end CMT.Corr

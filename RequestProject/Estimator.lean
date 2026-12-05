import Mathlib

/-!
# The variance estimator used in the experiments

Each variance reported in the notebooks is `np.var(grads)` over `15`–`50` random parameter
draws of a **single** gradient component, with no error bar.  Two properties of that estimator
are relevant to the claims made from it, and both are proved here.

* `CMT.Estimator.naiveVar_eq_sampleVar` — `np.var` uses `ddof = 0`; it is biased low by the
  factor `(N-1)/N` (6.7 % at `N = 15`).  The bias cancels in a ratio of two estimates taken at
  the same `N`, so it does not affect the reported *ratios*, but it does affect the absolute
  variances tabulated in Table 2.
* `CMT.Estimator.sampleVar_unbiased` — the `ddof = 1` estimator is unbiased for i.i.d. samples;
  this is the estimator that should be reported.
* `CMT.Estimator.mean_concentration` — Chebyshev's inequality for the sample mean of the
  per-parameter gradient variances: averaging over `N` independent draws (for instance over the
  `P` parameters of the circuit, as the corrected protocol does) gives the explicit confidence
  statement `P(|X̄ - m| ≥ t) ≤ v / (N t²)`;
* `CMT.Estimator.samples_for_confidence` — the resulting sample size: `N ≥ v / (δ t²)` draws
  suffice for a two-sided error `t` at confidence `1 - δ`.  For the accuracy needed to separate
  the reported ratios from `1`, this is far above the `15`–`50` draws used.
-/

open scoped BigOperators
open MeasureTheory ProbabilityTheory

namespace CMT.Estimator

variable {N : ℕ}

/-- The unbiased (`ddof = 1`) sample variance of a finite sample. -/
noncomputable def sampleVar (x : Fin N → ℝ) : ℝ :=
  (∑ i, (x i - (∑ j, x j) / N) ^ 2) / ((N : ℝ) - 1)

/-- The `ddof = 0` sample variance — what `np.var` computes, and what the notebooks report. -/
noncomputable def naiveVar (x : Fin N → ℝ) : ℝ :=
  (∑ i, (x i - (∑ j, x j) / N) ^ 2) / (N : ℝ)

/-- `np.var` is the unbiased estimator scaled by `(N-1)/N`: it is biased low, by `6.7 %` at
`N = 15` and `2 %` at `N = 50`. -/
theorem naiveVar_eq_sampleVar (hN : 1 < N) (x : Fin N → ℝ) :
    naiveVar x = (((N : ℝ) - 1) / N) * sampleVar x := by
  have hNne : (N : ℝ) ≠ 0 := Nat.cast_ne_zero.mpr (by omega)
  have hN1 : (N : ℝ) - 1 ≠ 0 := by
    have : (1 : ℝ) < N := by exact_mod_cast hN
    linarith
  simp only [naiveVar, sampleVar]
  field_simp
  exact Finset.sum_congr rfl fun i _ => by ring

/-- **The `ddof = 1` estimator is unbiased.**  For i.i.d. square-integrable samples the
expectation of the sample variance is the variance. -/
theorem sampleVar_unbiased {Ω : Type*} [MeasurableSpace Ω] {μ : Measure Ω}
    [IsProbabilityMeasure μ] (hN : 1 < N) (X : Fin N → Ω → ℝ)
    (hL2 : ∀ i, MemLp (X i) 2 μ)
    (hindep : Pairwise fun i j => IndepFun (X i) (X j) μ)
    (m v : ℝ) (hmean : ∀ i, ∫ ω, X i ω ∂μ = m) (hvar : ∀ i, variance (X i) μ = v) :
    ∫ ω, sampleVar (fun i => X i ω) ∂μ = v := by
  have hNne : (N : ℝ) ≠ 0 := Nat.cast_ne_zero.mpr (by omega)
  have hN1 : (N : ℝ) - 1 ≠ 0 := by
    have : (1 : ℝ) < N := by exact_mod_cast hN
    linarith
  set Xbar : Ω → ℝ := fun ω => (∑ i, X i ω) / N with hXbardef
  have hint : ∀ i, Integrable (X i) μ := fun i => (hL2 i).integrable (by norm_num)
  have hintsq : ∀ i, Integrable (fun ω => (X i ω) ^ 2) μ := fun i => (hL2 i).integrable_sq
  have hbarL2 : MemLp Xbar 2 μ := by
    have h1 : MemLp (fun ω => ∑ i, X i ω) 2 μ := by
      have h := memLp_finset_sum' (μ := μ) (p := 2) Finset.univ (fun i _ => hL2 i)
      rwa [show (∑ i : Fin N, X i) = (fun ω => ∑ i, X i ω) by funext ω; simp] at h
    have := h1.const_mul (1 / (N : ℝ))
    simpa [hXbardef, div_eq_inv_mul, one_div] using this
  have hbarsq : Integrable (fun ω => (Xbar ω) ^ 2) μ := hbarL2.integrable_sq
  have hbarmean : ∫ ω, Xbar ω ∂μ = m := by
    simp only [hXbardef]
    rw [integral_div, integral_finset_sum _ (fun i _ => hint i)]
    simp [hmean]
    field_simp
  have hbarvar : variance Xbar μ = v / N := by
    have hsumvar : variance (fun ω => ∑ i, X i ω) μ = N * v := by
      have h := IndepFun.variance_sum (μ := μ) (X := X) (s := Finset.univ)
        (fun i _ => hL2 i) (fun i _ j _ hij => hindep hij)
      rw [show (fun ω => ∑ i, X i ω) = (∑ i : Fin N, X i) by funext ω; simp]
      rw [h]
      simp [hvar]
    have hrw : Xbar = (fun ω => (1 / (N : ℝ)) * (∑ i, X i ω)) := by
      funext ω; simp [hXbardef]; ring
    rw [hrw, variance_const_mul, hsumvar]
    field_simp
  have hsecond : ∀ i, ∫ ω, (X i ω) ^ 2 ∂μ = v + m ^ 2 := by
    intro i
    have h := variance_eq_sub (hL2 i)
    rw [hvar i] at h
    have h2 : μ[X i ^ 2] = ∫ ω, (X i ω) ^ 2 ∂μ := by simp [Pi.pow_apply]
    rw [h2, hmean i] at h
    linarith
  have hbarsecond : ∫ ω, (Xbar ω) ^ 2 ∂μ = v / N + m ^ 2 := by
    have h := variance_eq_sub hbarL2
    rw [hbarvar] at h
    have h2 : μ[Xbar ^ 2] = ∫ ω, (Xbar ω) ^ 2 ∂μ := by simp [Pi.pow_apply]
    rw [h2, hbarmean] at h
    linarith
  have hptv : ∀ ω, sampleVar (fun i => X i ω)
      = ((∑ i, (X i ω) ^ 2) - N * (Xbar ω) ^ 2) / ((N : ℝ) - 1) := by
    intro ω
    have hsum : ∑ i, X i ω = N * Xbar ω := by
      simp only [hXbardef]; field_simp
    have hexp : ∀ i ∈ Finset.univ, (X i ω - Xbar ω) ^ 2
        = (X i ω) ^ 2 - 2 * Xbar ω * X i ω + (Xbar ω) ^ 2 := fun i _ => by ring
    have hpoint : ∑ i, (X i ω - Xbar ω) ^ 2 = (∑ i, (X i ω) ^ 2) - N * (Xbar ω) ^ 2 := by
      rw [Finset.sum_congr rfl hexp, Finset.sum_add_distrib, Finset.sum_sub_distrib,
        ← Finset.mul_sum, hsum]
      simp [Finset.sum_const, Finset.card_univ]
      ring
    simp only [sampleVar]
    have hshift : ∀ i, X i ω - (∑ j, X j ω) / N = X i ω - Xbar ω := fun i => by simp [hXbardef]
    simp only [hshift]
    rw [hpoint]
  have hI : ∫ ω, sampleVar (fun i => X i ω) ∂μ
      = ∫ ω, ((∑ i, (X i ω) ^ 2) - N * (Xbar ω) ^ 2) / ((N : ℝ) - 1) ∂μ :=
    integral_congr_ae (Filter.Eventually.of_forall hptv)
  rw [hI, integral_div, integral_sub (integrable_finset_sum _ (fun i _ => hintsq i))
    (hbarsq.const_mul _), integral_finset_sum _ (fun i _ => hintsq i), integral_const_mul,
    hbarsecond]
  simp only [hsecond, Finset.sum_const, Finset.card_univ, Fintype.card_fin, nsmul_eq_mul]
  field_simp
  ring

/-- **Chebyshev bound for the reported estimate.**  For i.i.d. samples with mean `m` and
variance `v`, the sample mean deviates from `m` by `t` or more with probability at most
`v / (N t²)`.  Applied to the per-parameter gradient variances, this is the error bar that the
experiments should carry. -/
theorem mean_concentration {Ω : Type*} [MeasurableSpace Ω] {μ : Measure Ω}
    [IsProbabilityMeasure μ] (hN : 0 < N) (X : Fin N → Ω → ℝ)
    (hL2 : ∀ i, MemLp (X i) 2 μ)
    (hindep : Pairwise fun i j => IndepFun (X i) (X j) μ)
    (m v : ℝ) (hmean : ∀ i, ∫ ω, X i ω ∂μ = m) (hvar : ∀ i, variance (X i) μ = v)
    (t : ℝ) (ht : 0 < t) :
    (μ {ω | t ≤ |(∑ i, X i ω) / N - m|}).toReal ≤ v / (N * t ^ 2) := by
  have hNne : (N : ℝ) ≠ 0 := Nat.cast_ne_zero.mpr (by omega)
  set Xbar : Ω → ℝ := fun ω => (∑ i, X i ω) / N with hXbardef
  have hint : ∀ i, Integrable (X i) μ := fun i => (hL2 i).integrable (by norm_num)
  have hbarL2 : MemLp Xbar 2 μ := by
    have h1 : MemLp (fun ω => ∑ i, X i ω) 2 μ := by
      have h := memLp_finset_sum' (μ := μ) (p := 2) Finset.univ (fun i _ => hL2 i)
      rwa [show (∑ i : Fin N, X i) = (fun ω => ∑ i, X i ω) by funext ω; simp] at h
    have := h1.const_mul (1 / (N : ℝ))
    simpa [hXbardef, div_eq_inv_mul, one_div] using this
  have hbarmean : ∫ ω, Xbar ω ∂μ = m := by
    simp only [hXbardef]
    rw [integral_div, integral_finset_sum _ (fun i _ => hint i)]
    simp [hmean]
    field_simp
  have hbarvar : variance Xbar μ = v / N := by
    have hsumvar : variance (fun ω => ∑ i, X i ω) μ = N * v := by
      have h := IndepFun.variance_sum (μ := μ) (X := X) (s := Finset.univ)
        (fun i _ => hL2 i) (fun i _ j _ hij => hindep hij)
      rw [show (fun ω => ∑ i, X i ω) = (∑ i : Fin N, X i) by funext ω; simp]
      rw [h]
      simp [hvar]
    have hrw : Xbar = (fun ω => (1 / (N : ℝ)) * (∑ i, X i ω)) := by
      funext ω; simp [hXbardef]; ring
    rw [hrw, variance_const_mul, hsumvar]
    field_simp
  have hcheb := meas_ge_le_variance_div_sq (μ := μ) hbarL2 ht
  rw [hbarmean, hbarvar] at hcheb
  have hv0 : 0 ≤ v := by
    have := variance_nonneg (X ⟨0, hN⟩) μ
    rwa [hvar ⟨0, hN⟩] at this
  have hle : (μ {ω | t ≤ |Xbar ω - m|}).toReal ≤ v / N / t ^ 2 :=
    ENNReal.toReal_le_of_le_ofReal (by positivity) hcheb
  calc (μ {ω | t ≤ |(∑ i, X i ω) / N - m|}).toReal = (μ {ω | t ≤ |Xbar ω - m|}).toReal := by
        simp [hXbardef]
    _ ≤ v / N / t ^ 2 := hle
    _ = v / (N * t ^ 2) := by field_simp

/-- The sample size implied by the previous bound: to be within `t` of the true value with
probability at least `1 - δ`, `N ≥ v / (δ t²)` independent draws are needed. -/
theorem samples_for_confidence (v t delta : ℝ) (hv : 0 ≤ v) (ht : 0 < t) (hdelta : 0 < delta)
    (hN : v / (delta * t ^ 2) ≤ (N : ℝ)) :
    v / ((N : ℝ) * t ^ 2) ≤ delta := by
  rcases eq_or_lt_of_le (Nat.cast_nonneg N : (0 : ℝ) ≤ N) with h | h
  · have hv0 : v ≤ 0 := by
      have hle : v / (delta * t ^ 2) ≤ 0 := by rw [← h] at hN; exact hN
      by_contra hc
      push_neg at hc
      have : 0 < v / (delta * t ^ 2) := by positivity
      linarith
    have hz : v = 0 := le_antisymm hv0 hv
    simp [hz, ← h, hdelta.le]
  · rw [div_le_iff₀ (by positivity)]
    rw [div_le_iff₀ (by positivity)] at hN
    nlinarith

end CMT.Estimator

import Mathlib

/-!
# Analysis of the variance-sum step and of the shot-complexity corollary

Two elementary but load-bearing steps of the manuscript are examined here.

## The variance-sum step (proof of Theorem 4.1)

From `δ[∂L] = ∑_j C_j / dim(g_j)` and `dim(g_j) ≤ dim(g)` the manuscript concludes
`δ[∂L] ≥ C_min / dim(g)`.  This is correct **provided every** `C_j` is nonnegative
(`variance_sum_lower_bound`), and it is false in general otherwise
(`variance_sum_needs_nonneg`).  Nonnegativity of the projections `C_j` is not established in the
manuscript, and `C_min > 0` is asserted rather than proved.

## The shot-complexity corollary (Corollary 4.1)

The corollary combines the sampling inequality `N_s ≥ 2σ²/ε² · log(2/δ)` with the *lower* bound
`σ² ≥ Ω(1/poly(n))` to obtain an *upper* bound `N_s ∈ O(poly(n)/ε² · log(1/δ))`.  The sampling
inequality is monotone increasing in `σ²` (`shots_bound_monotone_in_variance`), so a lower bound
on the variance can only increase the required number of shots; the intended statement is the
one recorded in `shots_poly_of_gradient_lower_bound`, where the polynomial factor comes from
having to resolve a gradient of size `1/poly(n)`, i.e. from taking `ε ∼ 1/poly(n)`.
-/

open scoped BigOperators

namespace CMT

/-- The variance-sum step of Theorem 4.1, with the missing hypothesis made explicit: if all the
projections `C i` are nonnegative and every `d i` is positive and at most `D`, then the sum is
at least `C j / D` for any single index `j`. -/
theorem variance_sum_lower_bound {ι : Type*} [Fintype ι] (C d : ι → ℝ) (D : ℝ)
    (hC : ∀ i, 0 ≤ C i) (hd : ∀ i, 0 < d i) (hdD : ∀ i, d i ≤ D) (j : ι) :
    C j / D ≤ ∑ i, C i / d i := by
  have hD : 0 < D := lt_of_lt_of_le (hd j) (hdD j)
  have hterm : C j / D ≤ C j / d j := by
    apply div_le_div_of_nonneg_left (hC j) (hd j) (hdD j)
  refine le_trans hterm ?_
  refine Finset.single_le_sum (f := fun i => C i / d i) ?_ (Finset.mem_univ j)
  intro i _
  exact div_nonneg (hC i) (le_of_lt (hd i))

/-- Without nonnegativity of the projections the step fails: here `d = (1, 2)`, all `d i ≤ D = 2`,
`C = (-4, 1)`, and `∑ C i / d i = -7/2` is strictly smaller than `min_i C i / D = -2`. -/
theorem variance_sum_needs_nonneg :
    ∃ (C d : Fin 2 → ℝ) (D : ℝ), (0 < D) ∧ (∀ i, 0 < d i) ∧ (∀ i, d i ≤ D) ∧
      (∑ i, C i / d i) < (min (C 0) (C 1)) / D := by
  refine ⟨![-4, 1], ![1, 2], 2, by norm_num, ?_, ?_, ?_⟩
  · intro i; fin_cases i <;> norm_num
  · intro i; fin_cases i <;> norm_num
  · rw [Fin.sum_univ_two]
    norm_num

/-- The sampling inequality `N ≥ 2σ²/ε² · log(2/δ)` is monotone increasing in the variance `σ²`:
replacing `σ²` by a lower bound `b` keeps a valid **lower** bound on the number of shots.  Hence
a lower bound on the gradient variance does not by itself produce an upper bound on the shot
count, contrary to the derivation of Corollary 4.1. -/
theorem shots_bound_monotone_in_variance (eps delta b s2 N : ℝ) (heps : 0 < eps)
    (hlog : 0 ≤ Real.log (2 / delta)) (hb : b ≤ s2)
    (h : 2 * s2 / eps ^ 2 * Real.log (2 / delta) ≤ N) :
    2 * b / eps ^ 2 * Real.log (2 / delta) ≤ N := by
  refine le_trans ?_ h
  have hcoef : 2 * b / eps ^ 2 ≤ 2 * s2 / eps ^ 2 := by
    apply div_le_div_of_nonneg_right ?_ (by positivity)
    linarith
  exact mul_le_mul_of_nonneg_right hcoef hlog

/-- The corrected form of Corollary 4.1.  For an estimator of a bounded observable (variance at
most `1`), resolving a gradient of magnitude `g ≥ 1/(c·n^k)` at relative precision `ε = g/2`
costs `2·1/ε²·log(2/δ)` shots, which is polynomial in `n`. -/
theorem shots_poly_of_gradient_lower_bound (c : ℝ) (k n : ℕ) (g delta : ℝ)
    (hc : 0 < c) (hn : 0 < (n : ℝ)) (hg : 1 / (c * (n : ℝ) ^ k) ≤ g)
    (hlog : 0 ≤ Real.log (2 / delta)) :
    2 * 1 / (g / 2) ^ 2 * Real.log (2 / delta)
      ≤ 8 * c ^ 2 * (n : ℝ) ^ (2 * k) * Real.log (2 / delta) := by
  have hden : 0 < c * (n : ℝ) ^ k := by positivity
  have hg0 : 0 < g := lt_of_lt_of_le (by positivity) hg
  have hinv : 1 / g ≤ c * (n : ℝ) ^ k := by
    rw [div_le_iff₀ hg0]
    rw [div_le_iff₀ hden] at hg
    linarith
  have hsq : 1 / g ^ 2 ≤ (c * (n : ℝ) ^ k) ^ 2 := by
    have h0 : 0 ≤ 1 / g := by positivity
    calc 1 / g ^ 2 = (1 / g) ^ 2 := by rw [div_pow, one_pow]
      _ ≤ (c * (n : ℝ) ^ k) ^ 2 := by
          exact pow_le_pow_left₀ h0 hinv 2
  have hcoef : 2 * 1 / (g / 2) ^ 2 ≤ 8 * c ^ 2 * (n : ℝ) ^ (2 * k) := by
    have hexp : (c * (n : ℝ) ^ k) ^ 2 = c ^ 2 * (n : ℝ) ^ (2 * k) := by
      rw [mul_pow, ← pow_mul]
      ring_nf
    have : 2 * 1 / (g / 2) ^ 2 = 8 * (1 / g ^ 2) := by
      field_simp
      ring
    rw [this]
    rw [hexp] at hsq
    linarith
  exact mul_le_mul_of_nonneg_right hcoef hlog

end CMT

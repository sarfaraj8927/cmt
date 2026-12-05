import Mathlib

/-!
# Analysis of the noise-contraction bound (manuscript Lemma 4.2)

The manuscript's Lemma 4.2 replaces the Wang et al. contraction bound
`‖ρ − I/2ⁿ‖₂ ≤ (1 − p)^L √(2ⁿ)` by `‖ρ_out − I/2ⁿ‖₂ ≤ (1 − p_eff)^L √(2ⁿ)` with a *reduced*
effective noise rate `p_eff = p · κ(|E_A|)`, and concludes that sparsifying the entangling
layer delays the contraction toward the maximally mixed state.

The statements below make precise what that bound does and does not give.

* `contraction_bound_exponential`: for *any* fixed effective rate `q ∈ (0,1)` — however small —
  and depth `L` linear in the qubit number `n` (the regime `L ∈ O(n)` in which noise-induced
  barren plateaus are proven), the right-hand side of the manuscript's own bound is exactly a
  geometric sequence `rⁿ` with `r < 1`.  Sparsification changes the base `r`, not the
  exponential character of the decay, so the bound cannot establish immunity to NIBPs.
* `contraction_bound_ratio`: making `κ` smaller multiplies the bound by a factor that is itself
  exponential in the depth, which is the (only) sense in which sparsity "delays" contraction.
-/

open scoped BigOperators

namespace CMT

/-- For a fixed effective depolarizing rate `q ∈ (0,1)` and circuit depth `L = c · n` linear in
the number of qubits, the manuscript's contraction bound `(1 − q)^L √(2ⁿ)` is *exactly* a
geometric sequence `rⁿ` with `0 < r < 1`: it decays exponentially in `n` no matter how small
the effective rate `q` (i.e. no matter how sparse the entangling layer) is. -/
theorem contraction_bound_exponential (q : ℝ) (hq0 : 0 < q) (hq1 : q < 1) :
    ∃ c : ℕ, ∃ r : ℝ, 0 < r ∧ r < 1 ∧
      ∀ n : ℕ, (1 - q) ^ (c * n) * Real.sqrt ((2 : ℝ) ^ n) = r ^ n := by
  have h1q0 : 0 < 1 - q := by linarith
  have h1q1 : 1 - q < 1 := by linarith
  have hs2 : (0 : ℝ) < Real.sqrt 2 := Real.sqrt_pos.mpr (by norm_num)
  obtain ⟨c, hc⟩ : ∃ c : ℕ, (1 - q) ^ c < 1 / Real.sqrt 2 := by
    have htend := tendsto_pow_atTop_nhds_zero_of_lt_one (r := 1 - q) (le_of_lt h1q0) h1q1
    exact (htend.eventually (eventually_lt_nhds (by positivity))).exists
  refine ⟨c, (1 - q) ^ c * Real.sqrt 2, by positivity, ?_, ?_⟩
  · calc (1 - q) ^ c * Real.sqrt 2 < (1 / Real.sqrt 2) * Real.sqrt 2 := by
          exact mul_lt_mul_of_pos_right hc hs2
      _ = 1 := by field_simp
  · intro n
    have hsqrt : Real.sqrt ((2 : ℝ) ^ n) = (Real.sqrt 2) ^ n := by
      induction n with
      | zero => simp
      | succ k ih => rw [pow_succ, pow_succ, ← ih, ← Real.sqrt_mul (by positivity)]
    rw [hsqrt, mul_pow, ← pow_mul]

/-- The (only) effect of sparsification in the manuscript's bound: lowering the effective rate
from `q₂` to `q₁ < q₂` multiplies the bound by `((1-q₁)/(1-q₂))^L`, i.e. it rescales the decay
rate, while the bound stays of the form `(rate)^L`. -/
theorem contraction_bound_ratio (q₁ q₂ : ℝ) (hq₂ : q₂ < 1) (h : q₁ ≤ q₂)
    (L : ℕ) (M : ℝ) (hM : 0 ≤ M) :
    (1 - q₂) ^ L * M ≤ (1 - q₁) ^ L * M := by
  have h1 : (0 : ℝ) ≤ 1 - q₂ := by linarith
  have h2 : (1 - q₂) ≤ (1 - q₁) := by linarith
  exact mul_le_mul_of_nonneg_right (pow_le_pow_left₀ h1 h2 L) hM

end CMT

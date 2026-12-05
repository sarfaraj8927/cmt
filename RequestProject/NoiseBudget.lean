import RequestProject.Corrected

/-!
# Matching the noise budget of the two ansätze

In the notebooks the depolarizing channel is attached **per gate**:

```python
for (i, j) in edges:
    qml.CZ(wires=[i, j])
    qml.DepolarizingChannel(p, wires=i)
    qml.DepolarizingChannel(p, wires=j)
for q in range(n):
    qml.RX(...); qml.RY(...); qml.RZ(...)
    qml.DepolarizingChannel(p, wires=q)
```

so a layer of a topology with `|E|` edges carries `2|E| + n` channels
(`CMT.NoiseBudget.channels`).  At `n = 8` that is `64` channels for the dense ansatz against
`18` for the sparse one.  The two circuits are therefore *not* compared at equal noise: the
dense one is deliberately given 3.5× more decoherence per layer.

This file records the arithmetic of that confound and the fix.

* `CMT.NoiseBudget.channels_eight` — the channel counts of the `n = 8` runs (`64` vs `18`), and
  `channels_qubit_zero_eight` the counts on the measured qubit (`8` vs `6`);
* `CMT.NoiseBudget.survival_factor_split` — the survival factor of the *denser* circuit is that
  of the sparser one times `(1-p)^{2(|E₂|-|E₁|)L}`, a function of the edge *counts* only: at
  unmatched budget the experiment cannot distinguish the entangling structure from the gate
  count;
* `CMT.NoiseBudget.padded_channels_eq` — the fix: padding the sparse circuit with
  `2(|E₂| − |E₁|)` idle-qubit channels per layer equalises the budgets exactly, so that any
  residual difference is attributable to the topology;
* `CMT.NoiseBudget.impl_eight_ratio_unbounded` — the effect the unmatched experiment does
  measure, stated correctly: the ratio of the two contraction bounds exceeds any target factor
  at sufficiently large depth (the corrected Lemma 4.2, instantiated at the implemented counts).
-/

open scoped BigOperators

namespace CMT.NoiseBudget

/-- The number of depolarizing channels applied per layer by the notebooks' ansatz on `n`
qubits with `E` entangling edges: two per `CZ` plus one per qubit for the rotation block. -/
def channels (n E : ℕ) : ℕ := 2 * E + n

/-- The number of channels acting on the measured qubit `0` per layer: one per incident `CZ`
plus one for its rotation block. -/
def channelsQubitZero (deg : ℕ) : ℕ := deg + 1

/-- The per-layer noise budgets of the two `n = 8` circuits of
`asymptotic-variance-8-qubits.ipynb`: `64` channels for the dense ansatz (`28` edges) against
`18` for the simulated sparse one (`5` edges). -/
theorem channels_eight : channels 8 28 = 64 ∧ channels 8 5 = 18 := ⟨rfl, rfl⟩

/-- On the measured qubit itself the counts are `8` (degree `7`) against `6` (degree `5`). -/
theorem channels_qubit_zero_eight :
    channelsQubitZero 7 = 8 ∧ channelsQubitZero 5 = 6 := ⟨rfl, rfl⟩

/-- The per-layer budget depends on the topology only through its number of edges: two
topologies with the same edge count receive exactly the same noise, whatever their structure.
This is what makes an *edge-count-matched* comparison the meaningful one. -/
theorem channels_eq_of_card_eq (n E₁ E₂ : ℕ) (h : E₁ = E₂) : channels n E₁ = channels n E₂ := by
  rw [h]

/-- **The confound, quantified.**  The survival factor of a depth-`L` circuit with `E₂ ≥ E₁`
edges is the survival factor of the sparser circuit multiplied by `(1-p)^{2(E₂-E₁)L}` — a
quantity depending on the edge counts alone.  Any variance gap observed between two circuits
run at unmatched budget is therefore explained by the gate count, with no information about the
entangling structure. -/
theorem survival_factor_split (p : ℝ) (n E₁ E₂ L : ℕ) (h : E₁ ≤ E₂) :
    (1 - p) ^ (L * channels n E₂)
      = (1 - p) ^ (L * channels n E₁) * (1 - p) ^ (2 * (E₂ - E₁) * L) := by
  obtain ⟨d, rfl⟩ : ∃ d, E₂ = E₁ + d := ⟨E₂ - E₁, by omega⟩
  rw [← pow_add]
  congr 1
  simp only [channels, Nat.add_sub_cancel_left]
  ring

/-- **The fix.**  Padding the sparse circuit with `2·(E₂ - E₁)` extra single-qubit channels per
layer (e.g. depolarizing channels on idle qubits) makes the two noise budgets identical, so the
comparison isolates the topology. -/
theorem padded_channels_eq (n E₁ E₂ : ℕ) (h : E₁ ≤ E₂) :
    channels n E₁ + 2 * (E₂ - E₁) = channels n E₂ := by
  simp only [channels]
  omega

/-- **What the unmatched `n = 8` experiment does measure** (the corrected Lemma 4.2 at the
implemented counts).  With `64` channels per layer against `18`, the ratio of the two
contraction bounds exceeds any prescribed factor `M` once the depth is large enough.  This is a
gate-count statement: it holds for *any* pair of topologies with `28` and `5` edges. -/
theorem impl_eight_ratio_unbounded (p : ℝ) (hp0 : 0 < p) (hp1 : p < 1) (M : ℝ) :
    ∃ L₀ : ℕ, ∀ L : ℕ, L₀ ≤ L →
      M * (1 - p) ^ (L * channels 8 28) ≤ (1 - p) ^ (L * channels 8 5) := by
  have h1p0 : (0 : ℝ) < 1 - p := by linarith
  have h1p1 : (1 : ℝ) - p < 1 := by linarith
  set q₁ : ℝ := 1 - (1 - p) ^ 18 with hq₁
  set q₂ : ℝ := 1 - (1 - p) ^ 64 with hq₂
  have hlt : (1 - p) ^ 64 < (1 - p) ^ 18 :=
    pow_lt_pow_right_of_lt_one₀ h1p0 h1p1 (by norm_num)
  have h12 : q₁ < q₂ := by simp only [hq₁, hq₂]; linarith
  have hq2lt : q₂ < 1 := by
    simp only [hq₂]
    have : (0 : ℝ) < (1 - p) ^ 64 := by positivity
    linarith
  obtain ⟨L₀, hL₀⟩ := CMT.contraction_ratio_unbounded q₁ q₂ h12 hq2lt M
  refine ⟨L₀, fun L hL => ?_⟩
  have h := hL₀ L hL
  have e1 : (1 - q₁) = (1 - p) ^ 18 := by simp [hq₁]
  have e2 : (1 - q₂) = (1 - p) ^ 64 := by simp [hq₂]
  rw [e1, e2, ← pow_mul, ← pow_mul] at h
  have hc1 : L * channels 8 28 = 64 * L := by simp [channels]; ring
  have hc2 : L * channels 8 5 = 18 * L := by simp [channels]; ring
  rw [hc1, hc2]
  exact h

end CMT.NoiseBudget

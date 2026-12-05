# Presentation outline — CMT-QNN with the causal-cone design rule

A slide-by-slide skeleton for the talk.  Every number below is copied from
`RESULTS_CAUSAL_CONE.md`, which is generated from the raw JSON in `results/cone/`;
the section reference after each figure/table says where to find the full version.
Nothing here is new: this file only selects and orders the material.

Configuration used throughout, identical to the submitted abstract:
**8 qubits, 4 layers, BreastMNIST (and PneumoniaMNIST), readout `Z_0`, depolarizing
noise up to p = 0.10, exact (backprop) gradients on PennyLane's density-matrix
simulator.**

---

## Slide 1 — The claim of the abstract, and what changed

The abstract designs the circuit **globally**: keep the strongest correlations,
demand an 80 % cut in entangling gates, and appeal to the dynamical Lie algebra of
the whole topology.

The corrected method designs it **locally**: at depth `L` the Heisenberg evolution
of `Z_0` moves by at most one edge per layer, so only the depth-`L` ball around the
readout — its **causal cone** — can affect the gradient.  The design rule is
*bound the cone*, not *count the gates*.

> One line for the slide: the gate count was a proxy; the cone is the mechanism.

## Slide 2 — The design rule in one picture

Cone-constrained extraction (`pennylane_cmt/conedesign.py`): from the data
correlation matrix, admit an edge only if it keeps the depth-`L` cone of the
readout inside `k` qubits; among the admissible edges take the strongest.

| design rule | edges (of 28) | gate reduction | cone of `Z_0` at depth 4 | cone algebra dim | certified bound |
|---|---|---|---|---|---|
| HEA (dense) | 28 | 0.0 % | all 8 qubits | 65,535 | 131,072 |
| sparsity-only (80th pct) | 6 | 78.6 % | {0,1,2} | 63 | 128 |
| CMT b=2 (cluster rule) | 4 | 85.7 % | {0,1} | 15 | 32 |
| **CC-sparse (cone rule, k=2)** | **5** | **82.1 %** | **{0,1}** | **15** | **32** |
| **CC-expressive (cone rule, k=2)** | **16** | **42.9 %** | **{0,1}** | **15** | **32** |

(§2 of the results document; PneumoniaMNIST table is there too.)

## Slide 3 — Claim 1: the 80 % gate reduction

**Reproduced** — the cone-designed sparse topology keeps 5 of 28 gates, an
**82.1 %** reduction — but the talk should say immediately that this is *not* what
buys the guarantee: see Slide 6.

## Slide 4 — Claim 2: gradient variance at p = 0.10

150 paired parameter draws, variance over all 96 parameters, 95 % bootstrap CIs.
Three protocols, because the answer depends on how the two circuits are given noise:

| protocol | ratio to HEA at p = 0.10 | 95 % CI |
|---|---|---|
| the abstract's own (same per-gate noise on both circuits) | **49,164×** | 36,644 – 71,009 |
| equal *total* number of depolarizing channels | **6.09×** | — |
| equal noise on the qubits the gradient can see (cone-matched) | **6.09×** | — |
| no noise at all (pure ansatz effect) | **12.6×** | 11.5 – 13.7 |

The abstract's 35× is **reproduced and exceeded** under its own protocol.  Say the
6.1× number on the same slide: it is the honest, strictest control, and it is the
number a referee will ask for.

Figures: `results/cone/figs/c2_variance_vs_noise_unmatched.png`,
`…_matched.png`, `…_conematched.png` (§3).

## Slide 5 — Claim 3: the locality prediction, which only the cone method makes

* Gradient of **every** parameter outside the depth-4 cone: **zero to machine
  precision** (max 3.4e-16), under 10 % noise as well.
* Ordering the family by **cone** dimension against the measured variance is
  concordant on **11/11** comparable pairs; by **global** algebra dimension only
  **9/14**.

Figures: `c3_off_cone_zero.png`, `c3_cone_vs_global.png` (§4).

## Slide 6 — The correction: sparsity is not the mechanism

4-, 5- and 16-gate designs with the **same cone** have **identical** gradient
statistics to every printed digit, at every noise level, under both the unmatched
and the cone-matched protocol.

A 16-gate design **fails** the 80 % rule and still carries the same certificate.
So the 80 % requirement is *sufficient in the examples but not necessary*, and the
gate count is not the explanatory variable.

Compare the p = 0.10 rows of §3.1 and §3.3.  Figure: `c2_gate_count_vs_cone.png`.

## Slide 7 — Claim 4: convergence — restated honestly

The "4.6× faster convergence" cannot be reproduced as a ratio, and the reason is
instructive:

* With a trained linear head **and a bias**, at p = 0.10 every topology looks the
  same (loss reduction 16–18 %, test accuracy 0.731 = the majority-class rate).
  Almost all of the reduction is the head fitting the class prior (§5.2).
* Remove the bias, so only the circuit can lower the loss (§5.4, p = 0.10):

| topology | loss reduction in 40 epochs | epochs to 90 % of initial loss |
|---|---|---|
| HEA (dense) | **−1.1 %** (does not train) | never |
| sparsity-only | 5.5 % | 7.3 |
| CMT b=2 (cluster) | **10.7 %** | 4.7 |
| CC-sparse (cone, k=2) | 3.2 % | 3.3 |
| CC-expressive (cone, k=2) | 6.1 % | 2.0 |

**The right statement is not "4.6× faster" but "the dense ansatz never gets there".**
A speed-up ratio is undefined when the baseline never reaches the level.

Noiseless, with the head, the picture is a mild advantage: BreastMNIST test accuracy
0.765 (HEA) vs 0.771–0.780 (cone designs), majority class 0.731; PneumoniaMNIST
0.821 vs 0.810–0.838, majority class 0.625 (§5.1, §5.3).

Figure: `c4_training_p0.1_z0_nobias_breastmnist.png`.

## Slide 8 — Does it scale?

* Combinatorially (§6): the certified cone algebra stays at dimension 15 up to
  n = 32 while the dense algebra is `4^n − 1`.
* Measured (§6b, noiseless, L = 4): variance ratio against the dense ansatz grows
  **2.0× (n = 4) → 12.0× (n = 8) → 86.6× (n = 14)**.

Figures: `c5_cone_scaling.png`, `c6_variance_scaling.png`.

## Slide 9 — What is proved, not just measured

Machine-checked in `RequestProject/` (Lean 4 + Mathlib, no assumptions added):

* the depth-`L` Heisenberg evolution of the readout stays inside the depth-`L` ball;
* edges outside the ball cannot change it;
* the cone algebra has dimension at most `2·4^{|ball|}`, hence the variance bound
  `Var ≥ C_min / 32` for the eight-qubit designs
  (`CMT.ConeDesign.variance_ge_of_ball_subset_coneTwo`);
* the certified bound is the same (32) for the 4-, 5- and 16-gate designs
  (`cone_bound_independent_of_gate_count`), and the 16-gate design attains it while
  failing the 80 % rule (`ccExpressive_fails_the_eighty_percent_rule`).

## Slide 10 — Limitations (put them on a slide; they will be asked)

* The variance bound is a **lower** bound and is **not tight**: the measured variance
  does not fall like `1/dim`, because at these depths the circuits are far from a
  2-design on the cone algebra — the hypothesis of the variance theorem.  What the
  data support is the *ordering* by cone dimension, not the exponent.
* The advantage is **specific to a local readout**.  With an all-qubit observable at
  depth 4 the cone is the whole register and the rule gives nothing.
* The 49,164× figure is protocol-dependent; the defensible headline number is the
  cone-matched **6.1×** at p = 0.10, with 12.6× noiseless.
* Noisy training used a Pauli-trajectory unravelling of the depolarizing channel,
  validated against the density-matrix simulator (max deviation 0.0227 vs a
  Monte-Carlo standard error of 0.0183 — within 3σ).

## Slide 11 — Take-away

1. **82.1 %** fewer entangling gates, and a certified cone algebra of dimension
   ≤ 32 against `4^8 − 1 = 65,535`.
2. **49,164×** the dense gradient variance at p = 0.10 under the abstract's protocol;
   **6.1×** under the strictest control; **12.6×** noiseless.
3. **4, 5 and 16** gates give identical gradient statistics at equal cone: the cone,
   not sparsity, is the mechanism.
4. Off-cone gradients are **exactly zero** — a prediction the global rule does not make.
5. The advantage **grows with the register**: 2.0× at n = 4 to 86.6× at n = 14.

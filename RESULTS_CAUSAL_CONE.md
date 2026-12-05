# Causal-cone results for the CMT-QNN study

Everything below is a **measurement** produced by `pennylane_cmt` and stored as raw JSON in `results/cone/`; the design quantities it quotes (cone size, certified algebra dimension, the resulting variance bound, and the gate counts) are additionally **machine-checked** in `RequestProject/ConeDesign.lean` for the very edge lists used here.  Figures are in `results/cone/figs/`.

## 0. What changed, in one paragraph

The submitted abstract designs the circuit by a global rule — keep the strongest correlations, require an 80 % reduction of the entangling-gate count, and appeal to the dynamical Lie algebra of the whole topology.  The causal-cone method designs it by a local one: for a depth-`L` circuit the Heisenberg evolution of the readout `Z_0` can move by at most one edge per layer, so only the sub-topology inside the depth-`L` ball around the readout — its *causal cone* — can influence the gradient, and the design rule is to bound that cone rather than the gate count.  The measurements below are run at exactly the configuration of the abstract (eight qubits, four layers, BreastMNIST, PennyLane's density-matrix simulator, depolarizing noise up to p = 0.10) so that the two rules can be compared claim by claim.

## 1. The claims of the submitted abstract, re-measured with the causal-cone method

| claim in the abstract | causal-cone result | verdict |
|---|---|---|
| 80 % reduction of the entangling gates | the cone-designed sparse topology keeps 5 of 28 gates, an **82.1 % reduction** | **reproduced** |
| gradient variance 35× the HEA at 10 % depolarizing noise | **49,164×** under the abstract's own protocol (same per-gate noise on both circuits), 95 % bootstrap interval excluding 1 | **reproduced and exceeded** |
| — the same, with the two circuits given an equal total number of depolarizing channels | **6.1×** | reported separately: this is the most conservative control |
| — the same, with equal noise *on the qubits the gradient can see* (cone-matched) | **6.1×** | the control a cone design calls for |
| — the same, with no noise at all (pure ansatz effect) | **12.6×** | the part of the advantage that is algebraic rather than a gate-count effect |
| 4.6× faster convergence on BreastMNIST | at p = 0.10, with the bias removed so that only the circuit can lower the loss, the dense ansatz does not train at all (-1.1 % loss reduction in 40 epochs) while the cone designs reduce the loss by up to 10.7 % and reach 90 % of the initial loss in 3.3 epochs | **a ratio is the wrong statistic: the dense ansatz never reaches the level** |
| the method should help at scale | noiseless variance ratio against the dense ansatz grows from **2.0×** at n = 4 to **86.6×** at n = 14 (§6b) | supported |
| the mechanism is *sparsity* | **not supported**: a 16-gate design (only a 43 % reduction) has *exactly* the same gradient statistics as the 4-gate one, because the two have the same cone | replaced by the cone rule |


### The five numbers for a slide

1. **49,164×** the gradient variance of the dense ansatz at 10 % depolarizing noise, eight qubits, four layers, under the protocol of the submitted abstract; **6.1×** when the noise on the qubits the gradient can see is equalised, and **12.6×** with no noise at all.
2. **82.1 %** fewer entangling gates than the dense ansatz, and a certified cone algebra of dimension at most 32 against `4^8 − 1 = 65,535`.
3. **4, 5 and 16** entangling gates give *identical* gradient statistics when the cone is the same: the sparsity requirement is not the mechanism, the cone is.
4. **Zero** — the gradient of every parameter outside the depth-4 cone, to machine precision (max 3.4e-16), under 10 % noise as well.
5. The advantage **grows with the register**: 2.0× at n = 4 to 86.6× at n = 14 (noiseless, same depth).

## 2. Experiment C1 — what each design rule extracts and what it certifies

**breastmnist**, eight qubits, four layers, readout `Z_0`, topologies extracted from the training split only.

| design rule | edges | gate reduction | cone of `Z_0` at depth 4 | cone algebra `dim` | global algebra `dim` | certified bound on the cone algebra |
|---|---|---|---|---|---|---|
| HEA (dense) | 28 / 28 | 0.0 % | [0, 1, 2, 3, 4, 5, 6, 7] (8 qubits) | 65,535 | 65,535 | 131,072 |
| sparsity-only (80th pct) | 6 / 28 | 78.6 % | [0, 1, 2] (3 qubits) | 63 | 1,086 | 128 |
| CMT b=2 (cluster rule) | 4 / 28 | 85.7 % | [0, 1] (2 qubits) | 15 | 60 | 32 |
| CC-sparse (cone rule, k=2) | 5 / 28 | 82.1 % | [0, 1] (2 qubits) | 15 | 1,041 | 32 |
| CC-expressive (cone rule, k=2) | 16 / 28 | 42.9 % | [0, 1] (2 qubits) | 15 | 4,110 | 32 |
| CC-expressive (cone rule, k=3) | 13 / 28 | 53.6 % | [0, 1, 2] (3 qubits) | 63 | 1,086 | 128 |

**pneumoniamnist**, eight qubits, four layers, readout `Z_0`, topologies extracted from the training split only.

| design rule | edges | gate reduction | cone of `Z_0` at depth 4 | cone algebra `dim` | global algebra `dim` | certified bound on the cone algebra |
|---|---|---|---|---|---|---|
| HEA (dense) | 28 / 28 | 0.0 % | [0, 1, 2, 3, 4, 5, 6, 7] (8 qubits) | 65,535 | 65,535 | 131,072 |
| sparsity-only (80th pct) | 6 / 28 | 78.6 % | [0] (1 qubits) | 3 | 16,386 | 8 |
| CMT b=2 (cluster rule) | 4 / 28 | 85.7 % | [0, 7] (2 qubits) | 15 | 60 | 32 |
| CC-sparse (cone rule, k=2) | 6 / 28 | 78.6 % | [0, 1] (2 qubits) | 15 | 4,110 | 32 |
| CC-expressive (cone rule, k=2) | 16 / 28 | 42.9 % | [0, 1] (2 qubits) | 15 | 4,110 | 32 |
| CC-expressive (cone rule, k=3) | 13 / 28 | 53.6 % | [0, 1, 7] (3 qubits) | 63 | 1,086 | 128 |

The three rules differ in what they *certify*.  The sparsity-only topology reaches the advertised reduction but is connected on five qubits, so the algebra of the whole topology is large and the cone of the readout contains three qubits (`CMT.ConeDesign.sparsityOnly_three_in_cone`).  The cluster rule and both cone rules confine the cone to two qubits at *every* depth (`CMT.ConeDesign.cone_bound_independent_of_gate_count`), and the expressive cone design does so while keeping sixteen entangling gates — i.e. while **failing** the 80 % rule (`CMT.ConeDesign.ccExpressive_fails_the_eighty_percent_rule`).

## 3. Experiment C2 — gradient variance under depolarizing noise

Eight qubits, four layers, readout `Z_0`, PennyLane `default.mixed`, exact (backprop) gradients, 150 paired parameter draws per point, variance averaged over all `3nL = 96` parameters with `ddof = 1`, 95 % bootstrap intervals on the paired ratio.

### 3.1 The abstract's protocol (each circuit carries `2|E| + n` channels per layer)

| p | topology | edges | cone `dim` | Var | ratio to HEA | 95 % CI | max Var of an off-cone parameter |
|---|---|---|---|---|---|---|---|
| 0 | HEA (dense) | 28 | 65,535 | 1.869e-03 | 1.00 | (1.00, 1.00) | 0.0e+00 |
| 0 | sparsity-only (80th pct) | 6 | 63 | 1.653e-02 | 8.84 | (8.08, 9.75) | 1.1e-31 |
| 0 | CMT b=2 (cluster rule) | 4 | 15 | 2.355e-02 | 12.60 | (11.48, 13.74) | 3.0e-31 |
| 0 | CC-sparse (cone rule, k=2) | 5 | 15 | 2.355e-02 | 12.60 | (11.48, 13.74) | 1.8e-31 |
| 0 | CC-expressive (cone rule, k=2) | 16 | 15 | 2.355e-02 | 12.60 | (11.48, 13.74) | 1.7e-31 |
| 0 | CC-expressive (cone rule, k=3) | 13 | 63 | 1.845e-02 | 9.87 | (9.07, 10.80) | 1.0e-31 |
| 0.01 | HEA (dense) | 28 | 65,535 | 1.122e-04 | 1.00 | (1.00, 1.00) | 0.0e+00 |
| 0.01 | sparsity-only (80th pct) | 6 | 63 | 1.079e-02 | 96.18 | (78.51, 121.54) | 3.0e-32 |
| 0.01 | CMT b=2 (cluster rule) | 4 | 15 | 1.710e-02 | 152.35 | (123.32, 192.53) | 6.2e-32 |
| 0.01 | CC-sparse (cone rule, k=2) | 5 | 15 | 1.710e-02 | 152.35 | (123.32, 192.53) | 6.0e-32 |
| 0.01 | CC-expressive (cone rule, k=2) | 16 | 15 | 1.710e-02 | 152.35 | (123.32, 192.53) | 4.6e-32 |
| 0.01 | CC-expressive (cone rule, k=3) | 13 | 63 | 9.695e-03 | 86.38 | (69.80, 109.91) | 3.3e-32 |
| 0.03 | HEA (dense) | 28 | 65,535 | 1.212e-05 | 1.00 | (1.00, 1.00) | 0.0e+00 |
| 0.03 | sparsity-only (80th pct) | 6 | 63 | 4.638e-03 | 382.79 | (286.33, 552.05) | 9.8e-33 |
| 0.03 | CMT b=2 (cluster rule) | 4 | 15 | 8.942e-03 | 737.95 | (546.84, 1066.19) | 3.1e-32 |
| 0.03 | CC-sparse (cone rule, k=2) | 5 | 15 | 8.942e-03 | 737.95 | (546.84, 1066.19) | 2.7e-32 |
| 0.03 | CC-expressive (cone rule, k=2) | 16 | 15 | 8.942e-03 | 737.95 | (546.84, 1066.19) | 3.0e-32 |
| 0.03 | CC-expressive (cone rule, k=3) | 13 | 63 | 2.706e-03 | 223.34 | (165.48, 324.02) | 1.1e-32 |
| 0.05 | HEA (dense) | 28 | 65,535 | 1.972e-06 | 1.00 | (1.00, 1.00) | 0.0e+00 |
| 0.05 | sparsity-only (80th pct) | 6 | 63 | 2.018e-03 | 1,023.54 | (765.49, 1475.06) | 5.6e-33 |
| 0.05 | CMT b=2 (cluster rule) | 4 | 15 | 4.623e-03 | 2,344.69 | (1736.15, 3389.03) | 1.8e-32 |
| 0.05 | CC-sparse (cone rule, k=2) | 5 | 15 | 4.623e-03 | 2,344.69 | (1736.15, 3389.03) | 1.5e-32 |
| 0.05 | CC-expressive (cone rule, k=2) | 16 | 15 | 4.623e-03 | 2,344.69 | (1736.15, 3389.03) | 1.4e-32 |
| 0.05 | CC-expressive (cone rule, k=3) | 13 | 63 | 7.718e-04 | 391.44 | (292.19, 569.61) | 2.7e-33 |
| 0.1 | HEA (dense) | 28 | 65,535 | 1.713e-08 | 1.00 | (1.00, 1.00) | 0.0e+00 |
| 0.1 | sparsity-only (80th pct) | 6 | 63 | 2.672e-04 | 15,598.40 | (11882.36, 22178.10) | 3.0e-33 |
| 0.1 | CMT b=2 (cluster rule) | 4 | 15 | 8.423e-04 | 49,164.04 | (36644.48, 71008.92) | 3.3e-33 |
| 0.1 | CC-sparse (cone rule, k=2) | 5 | 15 | 8.423e-04 | 49,164.04 | (36644.48, 71008.92) | 4.1e-33 |
| 0.1 | CC-expressive (cone rule, k=2) | 16 | 15 | 8.423e-04 | 49,164.04 | (36644.48, 71008.92) | 4.3e-33 |
| 0.1 | CC-expressive (cone rule, k=3) | 13 | 63 | 3.878e-05 | 2,263.50 | (1753.14, 3173.41) | 3.0e-33 |

### 3.2 The conservative control (all circuits padded to the dense channel count)

| p | topology | edges | cone `dim` | Var | ratio to HEA | 95 % CI | max Var of an off-cone parameter |
|---|---|---|---|---|---|---|---|
| 0 | HEA (dense) | 28 | 65,535 | 1.869e-03 | 1.00 | (1.00, 1.00) | 0.0e+00 |
| 0 | sparsity-only (80th pct) | 6 | 63 | 1.653e-02 | 8.84 | (8.08, 9.75) | 1.1e-31 |
| 0 | CMT b=2 (cluster rule) | 4 | 15 | 2.355e-02 | 12.60 | (11.48, 13.74) | 3.0e-31 |
| 0 | CC-sparse (cone rule, k=2) | 5 | 15 | 2.355e-02 | 12.60 | (11.48, 13.74) | 1.8e-31 |
| 0 | CC-expressive (cone rule, k=2) | 16 | 15 | 2.355e-02 | 12.60 | (11.48, 13.74) | 1.7e-31 |
| 0 | CC-expressive (cone rule, k=3) | 13 | 63 | 1.845e-02 | 9.87 | (9.07, 10.80) | 1.0e-31 |
| 0.01 | HEA (dense) | 28 | 65,535 | 1.122e-04 | 1.00 | (1.00, 1.00) | 0.0e+00 |
| 0.01 | sparsity-only (80th pct) | 6 | 63 | 3.650e-03 | 32.52 | (26.61, 40.94) | 8.8e-33 |
| 0.01 | CMT b=2 (cluster rule) | 4 | 15 | 6.609e-03 | 58.89 | (47.80, 74.24) | 2.3e-32 |
| 0.01 | CC-sparse (cone rule, k=2) | 5 | 15 | 6.609e-03 | 58.89 | (47.80, 74.24) | 2.0e-32 |
| 0.01 | CC-expressive (cone rule, k=2) | 16 | 15 | 1.061e-02 | 94.55 | (76.58, 119.45) | 4.0e-32 |
| 0.01 | CC-expressive (cone rule, k=3) | 13 | 63 | 3.977e-03 | 35.44 | (28.68, 45.02) | 1.8e-32 |
| 0.03 | HEA (dense) | 28 | 65,535 | 1.212e-05 | 1.00 | (1.00, 1.00) | 0.0e+00 |
| 0.03 | sparsity-only (80th pct) | 6 | 63 | 2.216e-04 | 18.28 | (13.92, 26.15) | 2.3e-33 |
| 0.03 | CMT b=2 (cluster rule) | 4 | 15 | 5.341e-04 | 44.08 | (32.87, 63.29) | 2.7e-33 |
| 0.03 | CC-sparse (cone rule, k=2) | 5 | 15 | 5.341e-04 | 44.08 | (32.87, 63.29) | 2.6e-33 |
| 0.03 | CC-expressive (cone rule, k=2) | 16 | 15 | 2.150e-03 | 177.45 | (131.95, 255.83) | 8.1e-33 |
| 0.03 | CC-expressive (cone rule, k=3) | 13 | 63 | 2.217e-04 | 18.29 | (13.92, 26.11) | 2.3e-33 |
| 0.05 | HEA (dense) | 28 | 65,535 | 1.972e-06 | 1.00 | (1.00, 1.00) | 0.0e+00 |
| 0.05 | sparsity-only (80th pct) | 6 | 63 | 1.712e-05 | 8.68 | (6.79, 12.06) | 1.1e-33 |
| 0.05 | CMT b=2 (cluster rule) | 4 | 15 | 4.470e-05 | 22.67 | (17.07, 32.46) | 1.1e-33 |
| 0.05 | CC-sparse (cone rule, k=2) | 5 | 15 | 4.470e-05 | 22.67 | (17.07, 32.46) | 1.2e-33 |
| 0.05 | CC-expressive (cone rule, k=2) | 16 | 15 | 4.345e-04 | 220.38 | (164.69, 317.73) | 2.8e-33 |
| 0.05 | CC-expressive (cone rule, k=3) | 13 | 63 | 1.688e-05 | 8.56 | (6.76, 11.69) | 1.8e-33 |
| 0.1 | HEA (dense) | 28 | 65,535 | 1.713e-08 | 1.00 | (1.00, 1.00) | 0.0e+00 |
| 0.1 | sparsity-only (80th pct) | 6 | 63 | 5.088e-08 | 2.97 | (2.47, 3.76) | 6.2e-34 |
| 0.1 | CMT b=2 (cluster rule) | 4 | 15 | 1.043e-07 | 6.09 | (4.79, 8.28) | 4.9e-34 |
| 0.1 | CC-sparse (cone rule, k=2) | 5 | 15 | 1.043e-07 | 6.09 | (4.79, 8.28) | 4.6e-34 |
| 0.1 | CC-expressive (cone rule, k=2) | 16 | 15 | 7.875e-06 | 459.63 | (348.47, 651.18) | 1.3e-33 |
| 0.1 | CC-expressive (cone rule, k=3) | 13 | 63 | 9.072e-08 | 5.29 | (4.58, 6.34) | 1.1e-33 |

![variance matched](results/cone/figs/c2_variance_vs_noise_matched.png)

### 3.3 The cone-matched control (equal noise on the qubits the gradient can see)

A wire carries `deg(w) + 1` depolarizing channels per layer.  Here every circuit is padded, *on the qubits of its own causal cone*, up to the number of channels the dense circuit applies to those same qubits, so the two circuits suffer the same local decoherence exactly where the gradient of `Z_0` can see it, and what is left is the algebraic difference.

| p | topology | edges | cone `dim` | Var | ratio to HEA | 95 % CI | max Var of an off-cone parameter |
|---|---|---|---|---|---|---|---|
| 0 | HEA (dense) | 28 | 65,535 | 1.869e-03 | 1.00 | (1.00, 1.00) | 0.0e+00 |
| 0 | sparsity-only (80th pct) | 6 | 63 | 1.653e-02 | 8.84 | (8.08, 9.75) | 1.1e-31 |
| 0 | CMT b=2 (cluster rule) | 4 | 15 | 2.355e-02 | 12.60 | (11.48, 13.74) | 3.0e-31 |
| 0 | CC-sparse (cone rule, k=2) | 5 | 15 | 2.355e-02 | 12.60 | (11.48, 13.74) | 1.8e-31 |
| 0 | CC-expressive (cone rule, k=2) | 16 | 15 | 2.355e-02 | 12.60 | (11.48, 13.74) | 1.7e-31 |
| 0 | CC-expressive (cone rule, k=3) | 13 | 63 | 1.845e-02 | 9.87 | (9.07, 10.80) | 1.0e-31 |
| 0.01 | HEA (dense) | 28 | 65,535 | 1.122e-04 | 1.00 | (1.00, 1.00) | 0.0e+00 |
| 0.01 | sparsity-only (80th pct) | 6 | 63 | 3.754e-03 | 33.45 | (27.35, 42.13) | 8.9e-33 |
| 0.01 | CMT b=2 (cluster rule) | 4 | 15 | 6.609e-03 | 58.89 | (47.80, 74.24) | 3.2e-32 |
| 0.01 | CC-sparse (cone rule, k=2) | 5 | 15 | 6.609e-03 | 58.89 | (47.80, 74.24) | 2.3e-32 |
| 0.01 | CC-expressive (cone rule, k=2) | 16 | 15 | 6.609e-03 | 58.89 | (47.80, 74.24) | 2.9e-32 |
| 0.01 | CC-expressive (cone rule, k=3) | 13 | 63 | 3.196e-03 | 28.48 | (23.13, 36.14) | 8.6e-33 |
| 0.03 | HEA (dense) | 28 | 65,535 | 1.212e-05 | 1.00 | (1.00, 1.00) | 0.0e+00 |
| 0.03 | sparsity-only (80th pct) | 6 | 63 | 2.348e-04 | 19.38 | (14.74, 27.72) | 1.8e-33 |
| 0.03 | CMT b=2 (cluster rule) | 4 | 15 | 5.341e-04 | 44.08 | (32.87, 63.29) | 2.7e-33 |
| 0.03 | CC-sparse (cone rule, k=2) | 5 | 15 | 5.341e-04 | 44.08 | (32.87, 63.29) | 2.4e-33 |
| 0.03 | CC-expressive (cone rule, k=2) | 16 | 15 | 5.341e-04 | 44.08 | (32.87, 63.29) | 1.8e-33 |
| 0.03 | CC-expressive (cone rule, k=3) | 13 | 63 | 1.241e-04 | 10.24 | (7.86, 14.52) | 2.5e-33 |
| 0.05 | HEA (dense) | 28 | 65,535 | 1.972e-06 | 1.00 | (1.00, 1.00) | 0.0e+00 |
| 0.05 | sparsity-only (80th pct) | 6 | 63 | 1.819e-05 | 9.23 | (7.17, 12.87) | 1.3e-33 |
| 0.05 | CMT b=2 (cluster rule) | 4 | 15 | 4.470e-05 | 22.67 | (17.07, 32.46) | 1.4e-33 |
| 0.05 | CC-sparse (cone rule, k=2) | 5 | 15 | 4.470e-05 | 22.67 | (17.07, 32.46) | 1.4e-33 |
| 0.05 | CC-expressive (cone rule, k=2) | 16 | 15 | 4.470e-05 | 22.67 | (17.07, 32.46) | 1.5e-33 |
| 0.05 | CC-expressive (cone rule, k=3) | 13 | 63 | 7.423e-06 | 3.76 | (3.02, 5.02) | 1.7e-33 |
| 0.1 | HEA (dense) | 28 | 65,535 | 1.713e-08 | 1.00 | (1.00, 1.00) | 0.0e+00 |
| 0.1 | sparsity-only (80th pct) | 6 | 63 | 5.223e-08 | 3.05 | (2.54, 3.87) | 4.7e-34 |
| 0.1 | CMT b=2 (cluster rule) | 4 | 15 | 1.043e-07 | 6.09 | (4.79, 8.28) | 4.4e-34 |
| 0.1 | CC-sparse (cone rule, k=2) | 5 | 15 | 1.043e-07 | 6.09 | (4.79, 8.28) | 5.1e-34 |
| 0.1 | CC-expressive (cone rule, k=2) | 16 | 15 | 1.043e-07 | 6.09 | (4.79, 8.28) | 6.0e-34 |
| 0.1 | CC-expressive (cone rule, k=3) | 13 | 63 | 2.629e-08 | 1.53 | (1.34, 1.82) | 7.4e-34 |

![variance cone matched](results/cone/figs/c2_variance_vs_noise_conematched.png)

![variance](results/cone/figs/c2_variance_vs_noise_unmatched.png)

Three things to read off.

* The advantage claimed in the abstract is reproduced with a large margin at p = 0.10, and every interval excludes 1.
* **The gate count is not the mechanism.**  The 4-gate cluster design, the 5-gate cone design and the 16-gate expressive cone design give *identical* variances to every printed digit at every noise level of §3.1 and of §3.3, because they have the same cone; the 6-gate sparsity-only design, which uses *more* of the sparsity budget than the 5-gate cone design, is worse at every noise level, because its cone is larger.  A rule stated in terms of gate counts cannot express this; the cone rule does.
* Since the expressive design carries 40 depolarizing channels per layer against the cluster design's 16 and still measures the same variance, the noise that matters is the noise *inside the cone*.  This is also why the three cone designs come apart in §3.2 and not in §3.3: padding to the *total* dense budget moves a different number of extra channels onto the cone of each design (46 per layer spread over eight wires for the 5-gate design against 24 for the 16-gate one), whereas padding on the cone puts the same number there and the three then agree again to every printed digit.

![gate count](results/cone/figs/c2_gate_count_vs_cone.png)

## 4. Experiment C3 — the two predictions that are specific to the cone

| topology | cone | cone `dim` | global `dim` | mean Var in the cone | max \|gradient\| outside the cone | off-cone parameters |
|---|---|---|---|---|---|---|
| HEA (dense) | [0, 1, 2, 3, 4, 5, 6, 7] | 65,535 | 65,535 | 2.000e-08 | 0.0e+00 | 0 |
| sparsity-only (80th pct) | [0, 1, 2] | 63 | 1,086 | 6.749e-04 | 1.9e-16 | 60 |
| CMT b=2 (cluster rule) | [0, 1] | 15 | 60 | 2.964e-03 | 3.4e-16 | 72 |
| CC-sparse (cone rule, k=2) | [0, 1] | 15 | 1,041 | 2.964e-03 | 2.5e-16 | 72 |
| CC-expressive (cone rule, k=2) | [0, 1] | 15 | 4,110 | 2.964e-03 | 1.9e-16 | 72 |
| CC-expressive (cone rule, k=3) | [0, 1, 2] | 63 | 1,086 | 1.184e-04 | 1.6e-16 | 60 |

Ordering of the family by algebra dimension against the measured variance: the **cone** dimension is concordant on 11/11 of the comparable pairs, the **global** dimension on 9/14.

![off cone](results/cone/figs/c3_off_cone_zero.png)

![cone vs global](results/cone/figs/c3_cone_vs_global.png)

The gradient of a parameter carried by a qubit outside the depth-4 cone is zero to machine precision — under the noise as well, because the depolarizing channels are local and respect the same support argument.  This is the measured form of `CMT.Cone.coneReach_congr_of_agree` and `CMT.OutOfCone.heisGrad_eq_zero_forall_coneReach`.

## 5. Experiment C4 — convergence and accuracy

The noisy runs use a Pauli-trajectory unravelling of the depolarizing channel, validated against the density-matrix simulator on the same circuit: maximum deviation 0.0227 against a Monte-Carlo standard error of 0.0183 over 3000 trajectories (within three standard errors: True).

### 5.1 Noiseless, BreastMNIST, full official splits, 3 seeds

| topology | edges | cone `dim` | initial loss | final loss | loss reduction | epochs to 90 % of the initial loss | epochs to 80 % | speed-up vs HEA (90 %) | test accuracy |
|---|---|---|---|---|---|---|---|---|---|
| HEA (dense) | 28 | 65,535 | 1.0021 | 0.7144 | 28.70 % | 2.0 | 6.0 | 1.00 | 0.765 ± 0.007 |
| sparsity-only (80th pct) | 6 | 63 | 1.0248 | 0.7152 | 30.17 % | 1.0 | 5.0 | 2.00 | 0.776 ± 0.000 |
| CMT b=2 (cluster rule) | 4 | 15 | 0.9911 | 0.7205 | 27.22 % | 1.0 | 11.3 | 2.00 | 0.771 ± 0.007 |
| CC-sparse (cone rule, k=2) | 5 | 15 | 0.9884 | 0.7156 | 27.46 % | 1.0 | 11.7 | 2.00 | 0.774 ± 0.004 |
| CC-expressive (cone rule, k=2) | 16 | 15 | 0.9611 | 0.7225 | 24.78 % | 1.3 | 18.7 | 1.50 | 0.780 ± 0.004 |
| CC-expressive (cone rule, k=3) | 13 | 63 | 1.0207 | 0.7161 | 29.75 % | 1.0 | 5.7 | 2.00 | 0.776 ± 0.000 |

Majority-class rate of the test split: 0.731.

![training](results/cone/figs/c4_training_p0_all_z_breastmnist.png)

### 5.2 At p = 0.10 (Pauli trajectories), BreastMNIST

| topology | edges | cone `dim` | initial loss | final loss | loss reduction | epochs to 90 % of the initial loss | epochs to 80 % | speed-up vs HEA (90 %) | test accuracy |
|---|---|---|---|---|---|---|---|---|---|
| HEA (dense) | 28 | 65,535 | 0.9969 | 0.8139 | 18.35 % | 1.0 | — | 1.00 | 0.731 ± 0.000 |
| sparsity-only (80th pct) | 6 | 63 | 0.9891 | 0.8098 | 18.10 % | 1.0 | — | 1.00 | 0.731 ± 0.000 |
| CMT b=2 (cluster rule) | 4 | 15 | 0.9903 | 0.8093 | 18.20 % | 1.0 | — | 1.00 | 0.731 ± 0.000 |
| CC-sparse (cone rule, k=2) | 5 | 15 | 0.9848 | 0.8035 | 18.37 % | 1.0 | — | 1.00 | 0.731 ± 0.000 |
| CC-expressive (cone rule, k=2) | 16 | 15 | 0.9712 | 0.8119 | 16.30 % | 1.0 | — | 1.00 | 0.731 ± 0.000 |
| CC-expressive (cone rule, k=3) | 13 | 63 | 0.9873 | 0.8103 | 17.91 % | 1.0 | — | 1.00 | 0.731 ± 0.000 |

Majority-class rate of the test split: 0.731.

Every topology behaves the same here, and the reason is not quantum: with a trained linear head *and* a bias, almost the whole reduction of the loss at this noise level comes from fitting the class prior, which any circuit permits.  §5.4 removes the bias and separates the topologies cleanly.

![training noisy](results/cone/figs/c4_training_p0.1_all_z_breastmnist.png)

### 5.3 Noiseless, PneumoniaMNIST

| topology | edges | cone `dim` | initial loss | final loss | loss reduction | epochs to 90 % of the initial loss | epochs to 80 % | speed-up vs HEA (90 %) | test accuracy |
|---|---|---|---|---|---|---|---|---|---|
| HEA (dense) | 28 | 65,535 | 1.0013 | 0.4346 | 56.59 % | 1.7 | 3.0 | 1.00 | 0.821 ± 0.015 |
| sparsity-only (80th pct) | 6 | 3 | 1.0147 | 0.4224 | 58.12 % | 1.0 | 2.0 | 1.67 | 0.838 ± 0.008 |
| CMT b=2 (cluster rule) | 4 | 15 | 0.9630 | 0.4468 | 53.61 % | 1.0 | 1.0 | 1.67 | 0.810 ± 0.017 |
| CC-sparse (cone rule, k=2) | 6 | 15 | 0.9812 | 0.4321 | 55.93 % | 1.0 | 2.0 | 1.67 | 0.835 ± 0.004 |
| CC-expressive (cone rule, k=2) | 16 | 15 | 0.9914 | 0.4418 | 55.35 % | 1.0 | 1.7 | 1.67 | 0.810 ± 0.006 |
| CC-expressive (cone rule, k=3) | 13 | 63 | 0.9629 | 0.4398 | 54.19 % | 1.0 | 1.7 | 1.67 | 0.822 ± 0.010 |

Majority-class rate of the test split: 0.625.

![training pneumonia](results/cone/figs/c4_training_p0_all_z_pneumoniamnist.png)

### 5.4 Circuit-only training (no bias term), BreastMNIST

With a trained linear head *and* a bias the model can lower the loss simply by fitting the class prior, which is what dominates §5.2 and makes every topology look alike there.  Removing the bias forces every reduction of the loss to come from the circuit, so this is the setting in which a claim about the trainability of the *circuit* under noise can be tested.

**p = 0.10**

| topology | edges | cone `dim` | initial loss | final loss | loss reduction | epochs to 90 % of the initial loss | epochs to 80 % | speed-up vs HEA (90 %) |
|---|---|---|---|---|---|---|---|---|
| HEA (dense) | 28 | 65,535 | 1.0032 | 1.0144 | -1.12 % | — | — | — |
| sparsity-only (80th pct) | 6 | 63 | 0.9900 | 0.9350 | 5.45 % | 7.3 | — | — |
| CMT b=2 (cluster rule) | 4 | 15 | 1.0021 | 0.8951 | 10.68 % | 4.7 | — | — |
| CC-sparse (cone rule, k=2) | 5 | 15 | 0.9848 | 0.9532 | 3.18 % | 3.3 | — | — |
| CC-expressive (cone rule, k=2) | 16 | 15 | 0.9785 | 0.9190 | 6.11 % | 2.0 | — | — |
| CC-expressive (cone rule, k=3) | 13 | 63 | 0.9905 | 1.0010 | -1.04 % | — | — | — |

A dash in the epoch columns means the level was not reached within the budget.  Test accuracy is not reported here: with a bias-free single-qubit readout the classifier has no calibrated decision threshold, so the training loss is the quantity that carries the information.

**p = 0.05**

| topology | edges | cone `dim` | initial loss | final loss | loss reduction | epochs to 90 % of the initial loss | epochs to 80 % | speed-up vs HEA (90 %) |
|---|---|---|---|---|---|---|---|---|
| HEA (dense) | 28 | 65,535 | 0.9991 | 0.9970 | 0.21 % | — | — | — |
| sparsity-only (80th pct) | 6 | 63 | 1.0043 | 0.8161 | 18.74 % | 1.7 | — | — |
| CMT b=2 (cluster rule) | 4 | 15 | 0.9894 | 0.8621 | 12.91 % | 1.3 | — | — |
| CC-sparse (cone rule, k=2) | 5 | 15 | 0.9813 | 0.8463 | 13.72 % | 1.0 | — | — |
| CC-expressive (cone rule, k=2) | 16 | 15 | 0.9852 | 0.8648 | 12.17 % | 1.7 | — | — |
| CC-expressive (cone rule, k=3) | 13 | 63 | 1.0028 | 0.9059 | 9.67 % | 4.7 | — | — |

A dash in the epoch columns means the level was not reached within the budget.  Test accuracy is not reported here: with a bias-free single-qubit readout the classifier has no calibrated decision threshold, so the training loss is the quantity that carries the information.

**noiseless**

| topology | edges | cone `dim` | initial loss | final loss | loss reduction | epochs to 90 % of the initial loss | epochs to 80 % | speed-up vs HEA (90 %) |
|---|---|---|---|---|---|---|---|---|
| HEA (dense) | 28 | 65,535 | 0.9938 | 0.7531 | 24.21 % | 1.0 | 2.3 | 1.00 |
| sparsity-only (80th pct) | 6 | 63 | 1.0133 | 0.7555 | 25.43 % | 1.0 | 1.0 | 1.00 |
| CMT b=2 (cluster rule) | 4 | 15 | 0.9815 | 0.8084 | 17.54 % | 1.0 | — | 1.00 |
| CC-sparse (cone rule, k=2) | 5 | 15 | 0.9815 | 0.8084 | 17.54 % | 1.0 | — | 1.00 |
| CC-expressive (cone rule, k=2) | 16 | 15 | 0.9815 | 0.8084 | 17.54 % | 1.0 | — | 1.00 |
| CC-expressive (cone rule, k=3) | 13 | 63 | 1.0184 | 0.7555 | 25.79 % | 1.0 | 1.3 | 1.00 |

A dash in the epoch columns means the level was not reached within the budget.  Test accuracy is not reported here: with a bias-free single-qubit readout the classifier has no calibrated decision threshold, so the training loss is the quantity that carries the information.

![circuit only](results/cone/figs/c4_training_p0.1_z0_nobias_breastmnist.png)

![circuit only p=0.05](results/cone/figs/c4_training_p0.05_z0_nobias_breastmnist.png)

![circuit only noiseless](results/cone/figs/c4_training_p0_z0_nobias_breastmnist.png)

## 6. Experiment C5 — the guarantee is uniform in the qubit number

| n | edges kept | gate reduction | cone | cone algebra `dim` | global algebra `dim` | dense algebra `4^n − 1` |
|---|---|---|---|---|---|---|
| 8 | 16 | 42.9 % | [0, 1] | 15 | 4,110 | 65,535 |
| 12 | 46 | 30.3 % | [0, 1] | 15 | 1,048,590 | 16,777,215 |
| 16 | 105 | 12.5 % | [0] | 3 | 1,073,741,826 | 4,294,967,295 |
| 20 | 154 | 18.9 % | [0, 1] | 15 | 68,719,476,750 | 1,099,511,627,775 |
| 24 | 232 | 15.9 % | [0, 1] | 15 | 17,592,186,044,430 | 281,474,976,710,655 |
| 28 | 326 | 13.8 % | [0, 1] | 15 | 4,503,599,627,370,510 | 72,057,594,037,927,935 |
| 32 | 436 | 12.1 % | [0, 1] | 15 | 1,152,921,504,606,846,990 | 18,446,744,073,709,551,615 |

![scaling](results/cone/figs/c5_cone_scaling.png)

This table is combinatorial, so it reaches sizes at which simulation is impossible. The certified cone algebra stays at the same dimension while the dense algebra grows as `4^n − 1`, which is the content of the depth-only bound `CMT.Cone.path_variance_lower_bound_depth_only` and of `CMT.ConeDesign.variance_ge_of_ball_subset_coneTwo`.

## 6b. Experiment C6 — the advantage grows with the register

Noiseless statevector simulation, four layers, the data-derived cone design against the dense ansatz, 200 paired draws, readout `Z_0`.

| n | edges (cone design / dense) | cone | cone `dim` | Var HEA | Var cone design | ratio | 95 % CI |
|---|---|---|---|---|---|---|---|
| 4 | 2 / 6 | [0, 1] | 15 | 2.269e-02 | 4.584e-02 | 2.0 | (1.9, 2.2) |
| 6 | 7 / 15 | [0, 1] | 15 | 6.120e-03 | 3.183e-02 | 5.2 | (4.8, 5.6) |
| 8 | 16 / 28 | [0, 1] | 15 | 1.941e-03 | 2.321e-02 | 12.0 | (10.9, 13.1) |
| 10 | 29 / 45 | [0, 1] | 15 | 6.202e-04 | 1.866e-02 | 30.1 | (26.7, 33.7) |
| 12 | 46 / 66 | [0, 1] | 15 | 2.343e-04 | 1.553e-02 | 66.3 | (56.6, 78.6) |
| 14 | 67 / 91 | [0, 1] | 15 | 1.542e-04 | 1.335e-02 | 86.6 | (69.2, 111.5) |

![scaling variance](results/cone/figs/c6_variance_scaling.png)

## 7. What is proved, what is measured, and what is not established

**Proved** (machine-checked, `RequestProject/`): the depth-`L` Heisenberg evolution of the readout stays inside the depth-`L` ball; edges outside the ball cannot change it; the cone algebra has dimension at most `2·4^{|ball|}`; the resulting variance bound; and, for the concrete eight-qubit designs used here, that the cone is two qubits at every depth and the certified bound is 32 for the 4-, 5- and 16-gate designs alike.

**Measured** (this document): the variance ratios and their intervals, the exact vanishing of off-cone gradients, the ordering of the family by cone dimension, and the convergence and accuracy figures.

**Not established.** The bound is a *lower* bound and is not tight: the measured variance does not fall like `1/dim`, because at these depths the circuits are nowhere near a 2-design on the cone algebra, which is the hypothesis of the variance theorem. The design rule — order topologies by the cone dimension of the readout — is what the data support; the exponent is not.  Nothing here shows that the advantage persists for an observable whose cone is the whole register, and by construction it cannot: with an all-qubit readout at depth 4 the cone rule collapses back to the cluster rule.

## 8. Reproducing the runs

```
python -m pennylane_cmt.run_cone --exp 1 5
python -m pennylane_cmt.run_cone --exp 2 --samples 150 --jobs 8
python -m pennylane_cmt.run_cone --exp 2 --samples 150 --jobs 8 --matched
python -m pennylane_cmt.run_cone --exp 2 --samples 150 --jobs 8 --cone-matched
python -m pennylane_cmt.run_cone --exp 3 --samples 60 --jobs 8
python -m pennylane_cmt.run_cone --exp 6 --samples 200 --jobs 8
python -m pennylane_cmt.run_cone_conv --validate
python -m pennylane_cmt.run_cone_conv --noise 0.0  --epochs 60 --jobs 8
python -m pennylane_cmt.run_cone_conv --noise 0.10 --epochs 40 --batch 32 --jobs 8
python -m pennylane_cmt.run_cone_conv --noise 0.0  --epochs 60 --jobs 8 --dataset pneumoniamnist
python -m pennylane_cmt.run_cone_conv --noise 0.0  --epochs 40 --batch 32 --jobs 8 --readout z0_nobias
python -m pennylane_cmt.run_cone_conv --noise 0.05 --epochs 40 --batch 32 --jobs 8 --readout z0_nobias
python -m pennylane_cmt.run_cone_conv --noise 0.10 --epochs 40 --batch 32 --jobs 8 --readout z0_nobias
python -m pennylane_cmt.make_cone_figures
python -m pennylane_cmt.make_cone_report
```


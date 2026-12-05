# Reference run of the corrected pipeline

Produced by `pennylane_cmt` (see `pennylane_cmt/README.md`).  Raw JSON in `results/`, console log in
`results/reference_run.log`.  Everything below is a *measurement*, not a proved statement; the
proved statements are in `RequestProject/*.lean` and are referenced where relevant.

**Setup.** PennyLane 0.45.1, `default.mixed`, exact gradients (`diff_method="backprop"`; the
self-test checks these agree with `parameter-shift` to 1e-7 on this circuit), BreastMNIST
(546 training images, official splits), 2 layers, depolarizing probability p = 0.05 unless stated.
Topologies extracted from the **training split only**, with the centred Pearson correlation, the
80th percentile threshold and cluster budget b = 2.

Reproduce with

```
python -m pennylane_cmt.run_all --exp 1 --topology-qubits 16
python -m pennylane_cmt.run_all --exp 2 --qubits 4 6 --samples 500 --unmatched-noise
python -m pennylane_cmt.run_all --exp 2 --qubits 8 --samples 200 --unmatched-noise --outdir results/n8
python -m pennylane_cmt.run_all --exp 3 --qubits 6 --samples 300
python -m pennylane_cmt.run_all --exp 4 --qubits 4 --epochs 30 --seeds 5
```

## Experiment 1 — topology (replaces Table 1), n = 16

Pearson threshold τ = 0.5744 (the manuscript's τ = 0.3580 is a threshold on the *uncentred*
sigmoid co-occurrence matrix, a different statistic).

| extractor | edges / 120 | sparsity | clusters (sizes) | proved DLA bound `2·K·4^b` | dense DLA `4ⁿ−1` |
|---|---|---|---|---|---|
| capacity-constrained Pearson (b = 2) | 8 | 93.3 % | 8 clusters of 2 | **256** | 4 294 967 295 |
| percentile-thresholded Pearson | 24 | 80.0 % | 1 cluster of 16 | 8 589 934 592 (vacuous) | 4 294 967 295 |
| percentile-thresholded co-occurrence (notebooks) | 24 | 80.0 % | 8 + eight singletons | 1 179 648 | 4 294 967 295 |

The extracted pairs are `(1,2) (14,15) (9,10) (5,6) (12,13) (0,3) (4,8) (7,11)`: seven of the
eight join pixels that are adjacent in the 4×4 grid (horizontally or vertically), which is the
kind of structure the correlation of an image is expected to have.

This is the point of the correction: **80 % sparsity by itself proves nothing about the algebra.**
The thresholded graph is connected, and a connected topology has the full `4ⁿ−1`
(`CMT.finrank_cmtDLA_ge_of_backwardConnected`), so its bound is vacuous; the capacity-constrained
graph provably has `dim ≤ 256`, a reduction of seven orders of magnitude
(`CMT.finrank_cmtDLA_le_of_block_count`).  At n ≤ 8 the exact Lie closure is also computed:
51 for the capacity-constrained topology at n = 8 against 65 535 for the dense one.

## Experiment 2 — gradient variance (replaces the NIBP benchmarks)

Paired draws, variance averaged over all `3nL` parameters, `ddof = 1`, bootstrap 95 % interval.
"Matched" means the two circuits receive the same number of depolarizing channels per layer.

| n | topology (clusters) | DLA bound | budget | draws | Var dense | Var CMT | ratio (95 % CI) |
|---|---|---|---|---|---|---|---|
| 4 | 2+2 | 64 (dense 255) | matched | 500 | 2.91e-3 | 8.18e-3 | **2.82** (2.66, 2.98) |
| 4 | 2+2 | 64 | unmatched | 500 | 2.91e-3 | 1.70e-2 | 5.87 (5.52, 6.22) |
| 6 | 2+2+2 | 96 (dense 4 095) | matched | 500 | 7.45e-4 | 2.79e-3 | **3.74** (3.50, 4.02) |
| 6 | 2+2+2 | 96 | unmatched | 500 | 7.45e-4 | 1.19e-2 | 15.90 (14.74, 17.17) |
| 8 | 2+2+2+1+1 | 160 (dense 65 535) | matched | 200 | 3.06e-4 | 7.19e-4 | **2.35** (2.13, 2.62) |
| 8 | 2+2+2+1+1 | 160 | unmatched | 200 | 3.06e-4 | 8.62e-3 | 28.17 (25.05, 32.07) |

Three things to take from this.

* The advantage is real and statistically resolved in both settings — every interval excludes 1 —
  but the two settings measure different mechanisms and differ by an order of magnitude at n = 8
  (2.35× against 28.17×).  The unmatched number is mostly the gate-count effect of the corrected
  Lemma 4.2; the matched number is what the algebraic Theorem 4.1 is about.  A paper should report
  which one it means.
* The matched ratio does **not** grow with n over 4 → 6 → 8 in this range, so these three points do
  not establish an asymptotic separation.
* The single-component statistic of the notebooks (`grad[0,0,0]`) differs materially from the
  parameter-averaged one — 1.64× against 2.35× at n = 8, matched — which is one reason the archived
  runs are unstable.

## Experiment 3 — noise sweep, n = 6, topology `(0,1) (2,3) (4,5)`, matched budget, 300 draws

| p | Var dense | Var CMT | ratio (95 % CI) |
|---|---|---|---|
| 0.00 | 5.57e-3 | 2.59e-2 | 4.65 (4.27, 5.07) |
| 0.01 | 3.46e-3 | 1.55e-2 | 4.48 (4.11, 4.95) |
| 0.03 | 1.58e-3 | 6.79e-3 | 4.31 (3.97, 4.69) |
| 0.05 | 6.79e-4 | 2.59e-3 | 3.82 (3.49, 4.17) |
| 0.07 | 3.60e-4 | 1.12e-3 | 3.11 (2.87, 3.38) |
| 0.10 | 1.20e-4 | 3.07e-4 | 2.56 (2.40, 2.76) |

With the noise budget matched, the ratio is **monotonically decreasing** in p and is largest at
p = 0: under this protocol the advantage is an ansatz (Lie-algebra) effect that noise erodes, not a
noise-induced effect that grows with p.  There is no critical threshold in this range.  The
archived sweep, which is non-monotone and has no error bars, cannot distinguish these.

## Experiment 4 — training, n = 4, 2 layers, p = 0.05, Adam η = 0.05, 30 epochs, 5 seeds

Official splits (60/60/60 images), topology from the training split only, identical optimizer,
budget and initialisation for both methods, matched noise budget.

| method | edges | final **test** loss (mean ± std) | test accuracy | epochs to loss ≤ 0.5 |
|---|---|---|---|---|
| CMT-QNN | 2 | 0.8942 ± 0.0048 | 0.667 ± 0.000 | never |
| HEA | 6 | 0.9004 ± 0.0086 | 0.667 ± 0.000 | never |

Both accuracies equal the majority-class rate of the test split, and the loss difference is within
about one standard deviation.  **Under a controlled protocol this configuration does not support a
convergence or accuracy claim for either ansatz**; it neither confirms nor refutes one at larger
sizes.  The reported "4.6× faster convergence" of the manuscript is the quotient of two percentage
loss reductions from different starting losses
(`CMT.Impl.table3_speedup_is_ratio_of_reductions`), which is not a convergence-speed statistic.

## What can honestly be claimed from this run

1. A capacity-constrained, data-derived topology on BreastMNIST gives a **provable** Lie-algebra
   reduction (`dim ≤ 256` at n = 16 against `4¹⁶−1`); percentile thresholding does not.
2. With matched noise budgets, the sparse ansatz has a gradient variance 2.3–3.7× larger than the
   dense one at n = 4, 6, 8, with intervals excluding 1; no growth with n is visible in that range.
3. Without matched budgets the observed factor is 5.9–28.2× and is dominated by the difference in
   gate count.
4. The advantage decreases with the noise level, so it should not be presented as noise-induced.
5. The 4-qubit training comparison is inconclusive under a controlled protocol.

## Experiment 5 — iso-resource test of the algebraic mechanism (new)

Experiments 2–4 compare a sparse topology against the dense one, so cluster structure and gate
count change together; matching the noise budget removes only part of that confound.  Experiment 5
compares topologies with the **same** qubit number, edge count, depth, parameter count and
depolarizing-channel count (`2|E| + n`, `CMT.NoiseBudget.channels_eq_of_card_eq`), so that the
*only* difference is the cluster structure — hence the exact dynamical Lie algebra dimension.
Fully paired draws, variance over all `3nL` parameters, `ddof = 1`, bootstrap 95 % intervals.
Raw JSON: `results/exp5_isoresource_n6_L2.json`, `..._n6_L4.json`, `..._n8_L2.json`.

| setting | topology | clusters | exact `dim g` | Var | ratio to path (95 % CI) |
|---|---|---|---|---|---|
| n=6, \|E\|=3, L=2, 400 draws | matching (0,1)(2,3)(4,5) | 2+2+2 | 45 | 1.22e-2 | **1.395** (1.372, 1.421) |
| | mixed (0,1)(1,2)(3,4) | 3+2+1 | 81 | 8.76e-3 | 1.000 (1.000, 1.000) |
| | path (0,1)(1,2)(2,3) | 4+1+1 | 261 | 8.76e-3 | 1 (reference) |
| | star (0,1)(0,2)(0,3) | 4+1+1 | 261 | 2.07e-3 | 0.237 (0.223, 0.249) |
| n=6, \|E\|=3, L=4, 300 draws | matching | 2+2+2 | 45 | 5.98e-3 | **3.108** (2.922, 3.306) |
| | mixed | 3+2+1 | 81 | 2.64e-3 | 1.371 (1.317, 1.429) |
| | path | 4+1+1 | 261 | 1.93e-3 | 1 (reference) |
| | star | 4+1+1 | 261 | 3.45e-4 | 0.179 (0.167, 0.192) |
| n=8, \|E\|=4, L=2, 150 draws | matching (0,1)(2,3)(4,5)(6,7) | 2+2+2+2 | 60 | 8.79e-3 | **1.393** (1.355, 1.434) |
| | mixed (0,1)(1,2)(3,4)(5,6) | 3+2+2+1 | 96 | 6.31e-3 | 1.000 (1.000, 1.000) |
| | path (0,1)(1,2)(2,3)(3,4) | 5+1+1+1 | 1032 | 6.31e-3 | 1 (reference) |
| | star (0,1)(0,2)(0,3)(0,4) | 5+1+1+1 | 1032 | 8.66e-4 | 0.137 (0.123, 0.152) |

* In every block the smallest algebra (the perfect matching) has the largest variance, with the
  interval excluding 1.  At n = 6, L = 4 the log–log slope of variance against `dim g` is −1.11,
  close to the `1/dim g` scaling of the corrected Theorem 4.1; at L = 2 the slopes are −0.60
  (n = 6) and −0.45 (n = 8).
* **The dimension is not sufficient.**  Path and star have the *same* `dim g` and the same
  resources, yet differ by 4.2× (n = 6, L = 2), 5.6× (n = 6, L = 4) and 7.3× (n = 8, L = 2): the
  projections in the Lie-algebraic formula depend on the observable, and `Z_0` is the hub of the
  star and an end of the path.
* **Locality can hide the algebra.**  At L = 2, path and mixed give numerically identical
  gradients although their algebras differ by a factor 3 (n = 6) and 11 (n = 8): the edges in
  which they differ are outside the causal cone of `Z_0` at that depth.  A DLA-based design
  argument is therefore depth-conditional.

Reproduce with

```
python -m pennylane_cmt.run_all --exp 5 --qubits 6 --layers 2 --samples 400
python -m pennylane_cmt.run_all --exp 5 --qubits 6 --layers 4 --samples 300
python -m pennylane_cmt.run_all --exp 5 --qubits 8 --layers 2 --samples 150
```

## Experiment 6 — scaling to n = 14, and which predictor is right (new)

Experiment 5 is a single design point, and it left two questions open: does the iso-resource
separation *grow*, and what should replace `dim g` as the predictor?  Experiment 6 answers both.
Five topologies at every configuration (`matching`, `mixed`, `path`, `star`, `far_path`) with
identical qubit number, edge count, depth and parameter count; `n in {4,6,8,10,12,14}`,
`L in {2,4,6}`, observables `Z_0` and `Z_{n-1}`, `|E| in {n/2, n-1}` — 72 configurations, 200
paired draws each, all `3nL` per-parameter variances with `ddof = 1`.  Noiseless statevector with
reverse-mode differentiation (this is what makes n = 14 affordable), plus 12 density-matrix runs
under two noise models.  Raw JSON: `results/exp6/` (84 files); summary
`results/exp6_summary.json`.

Both predictors are computed exactly as `Σ_c (4^{|c|} − 1)` over connected components — of the
whole graph (`global`), and of the sub-topology induced on the depth-`L` ball around the
observable (`cone`, the quantity bounded by `CMT.Cone.finrank_coneBlockSpan_le`).

| finding | number |
|---|---|
| pairs ordered correctly by the **cone** dimension | **316/316 = 100 %** (110 ties, 89 of them real ties in the data) |
| pairs ordered correctly by the **global** dimension | 123/222 = 55.4 % (204 ties, mostly spurious) |
| within-configuration slope of `log Var` on `log dim` | cone **−0.194** (R² = 0.69), global −0.096 (R² = 0.13) |
| per-parameter slope against its own cone (9033 parameters) | −0.187 |
| largest gradient variance of a parameter **outside** the cone | **3.2e-29** (machine zero) |
| matching/star ratio, `Z_0`, L = 4, n = 4…14 | 1.34, 2.13, 3.14, 5.93, 9.20, **17.31** (×1.66 per two qubits) |
| same at L = 6 / L = 2 | ×1.64 / ×1.27 per two qubits |
| matching/star ratio, `Z_{n-1}`, L = 4 | 0.89, 0.90, 0.91, 0.89, 0.95, 0.90 (×1.01 — flat) |
| cone predictor under depolarizing and amplitude damping (12 runs, p = 0.02/0.05) | 100 % concordant and monotone in all 12; global 0.714 |

Three of the 72 configurations, sorted by cone dimension:

| n, L, \|E\| | observable | topology | `dim g` | `dim cone` | Var |
|---|---|---|---|---|---|
| 8, 4, 4 | `Z_0` | far_path | 1032 | 3 | 2.66e-2 |
| | | matching | 60 | 15 | 2.21e-2 |
| | | mixed | 96 | 63 | 1.60e-2 |
| | | path | 1032 | 1023 | 1.07e-2 |
| | | star | 1032 | 1023 | 7.05e-3 |
| 14, 4, 7 | `Z_0` | far_path | 65553 | 3 | 1.54e-2 |
| | | matching | 105 | 15 | 1.28e-2 |
| | | mixed | 141 | 63 | 9.08e-3 |
| | | path | 65553 | 1023 | 6.00e-3 |
| | | star | 65553 | 65535 | 7.40e-4 |
| 14, 4, 7 | `Z_{n-1}` | path | 65553 | 3 | 1.42e-2 |
| | | star | 65553 | 3 | 1.42e-2 |
| | | matching | 105 | 15 | 1.28e-2 |
| | | far_path | 65553 | 1023 | 5.96e-3 |

* The cone dimension is monotone against the measured variance in every configuration; the global
  dimension is constant across rows whose variances differ by up to 21×.
* Moving the observable from `Z_0` to `Z_{n-1}` reverses the ordering of the topologies, exactly
  as the cone bound requires and the global bound cannot express.
* **Honest caveat.** The *ordering* is perfect but the *rate* is not `1/dim`: the slope is −0.19,
  not −1.  At these depths the circuits are nowhere near a 2-design on the cone algebra, so the
  hypothesis of the variance theorems does not hold; the theorems remain valid as lower bounds but
  are far from tight, and we claim the design rule, not the exponent.

Reproduce with

```
python -m pennylane_cmt.run_scaling --out results/exp6 --samples 200
python -m pennylane_cmt.analyze_scaling
```

## Experiment 7 — a setting that learns, and the price of the guarantee (new)

Experiment 4 was at the majority rate for both ansätze — but so is logistic regression on the same
four mean-pooled features, so that null result is a property of the encoding, not of the method.
Experiment 7 uses eight qubits, four layers, the *full* official splits, a trained linear head over
all `<Z_j>`, Adam for 150 epochs with early stopping on the validation split, three seeds, and
statevector simulation with parameter broadcasting over the batch.  The same sweep measures the
expressivity cost of the cluster constraint: the family runs from `b = 1` (no entangling gates)
through the data-derived capacitated topologies at `b = 2, 4`, each also with one bridge edge per
cluster boundary (the cut relaxation of `CMT.Conn.cut_edges_restore_full_algebra`), to the complete
graph.  Raw JSON: `results/exp7/`; summary `results/exp7_summary.json`.

**BreastMNIST** (546/78/156, majority 0.731, logistic regression on the same 8 features 0.737):

| topology | \|E\| | clusters | `dim g` | `dim cone` | Var | test acc. (3 seeds) |
|---|---|---|---|---|---|---|
| `b=1` (product) | 0 | 1×8 | 24 | 3 | 2.73e-2 | 0.774 ± 0.010 |
| `b=2` (data-derived) | 4 | 2+2+2+2 | 60 | 15 | 2.25e-2 | 0.767 ± 0.010 |
| `b=4` (data-derived) | 7 | 3+3+2 | 141 | 63 | 1.76e-2 | 0.774 ± 0.004 |
| `b=2` + bridges | 7 | 8 | 65535 | 65535 | 4.34e-3 | 0.774 ± 0.010 |
| `b=4` + bridges | 9 | 8 | 65535 | 65535 | 3.11e-3 | **0.778 ± 0.004** |
| dense (HEA) | 28 | 8 | 65535 | 65535 | 1.92e-3 | 0.761 ± 0.007 |

**PneumoniaMNIST** (1500/600/600 subsample, majority 0.627, logistic regression 0.645):

| topology | \|E\| | clusters | `dim g` | `dim cone` | Var | test acc. (3 seeds) |
|---|---|---|---|---|---|---|
| `b=1` (product) | 0 | 1×8 | 24 | 3 | 2.73e-2 | 0.833 ± 0.004 |
| `b=2` (data-derived) | 4 | 2+2+2+2 | 60 | 15 | 2.32e-2 | 0.861 ± 0.005 |
| `b=4` (data-derived) | 12 | 4+4 | 510 | 255 | 1.17e-2 | **0.862 ± 0.008** |
| `b=2` + bridges | 7 | 8 | 65535 | 65535 | 4.16e-3 | 0.861 ± 0.003 |
| `b=4` + bridges | 13 | 8 | 65535 | 65535 | 2.16e-3 | 0.858 ± 0.003 |
| dense (HEA) | 28 | 8 | 65535 | 65535 | 1.92e-3 | 0.861 ± 0.011 |

* **It learns.**  Every configuration on both datasets beats the majority rate and the logistic
  baseline; on PneumoniaMNIST the margin over logistic regression on the *same* features is 19–22
  points.  The Experiment-4 null result was an artefact of the four-feature encoding.
* **Entanglement earns its place, and a small cluster budget is enough.**  On PneumoniaMNIST the
  product ansatz (`b = 1`) reaches 0.833 while every entangled topology reaches 0.858–0.862: the
  entangling layer is worth ~2.8 points, and `b = 2` — clusters of two qubits, a proved
  `dim g ≤ 2·4·4² = 128` and a measured 60 — already captures all of it, with a gradient variance
  5.6× that of the dense ansatz.
* **Trainability is monotone in the cone dimension** (Spearman −1.00 on both datasets) and spans a
  factor of 14 across the family, while accuracy spans 1.7 points (BreastMNIST) and 2.8 points
  (PneumoniaMNIST).  On these tasks the expressivity cost of the cluster constraint is therefore
  not measurable beyond the product/entangled gap; that is a statement about these tasks, not a
  claim that expressivity is free.
* **The cut relaxation is not a free lunch.**  Adding `K − 1` bridge edges destroys the global
  bound completely (`dim g` jumps from 60 to `4⁸ − 1`, which is
  `CMT.Conn.cut_edges_restore_full_algebra`), costs a factor of 5 in gradient variance relative to
  the strictly clustered topology, and buys no accuracy.  The clustered budget is the better knob;
  the cut relaxation is only worth it when the bridges can be kept outside the causal cone of the
  measured observable (`CMT.Cone.cone_bound_robust_to_far_edges`).

Reproduce with

```
python -m pennylane_cmt.run_learning --out results/exp7 --qubits 8 --layers 4 \
       --epochs 150 --jobs 6
python -m pennylane_cmt.run_learning --out results/exp7 --qubits 8 --layers 4 \
       --epochs 150 --jobs 6 --dataset pneumoniamnist --n-train 1500 --n-eval 600
python -m pennylane_cmt.analyze_learning
```

## The revised manuscript

`manuscript/cmt-qnn-revised.tex` (and its compiled PDF) is the paper rewritten around the proved
statements and the seven experiments above; `manuscript/README.md` explains how it maps onto the
Lean development and the JSON results.

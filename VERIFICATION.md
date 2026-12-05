# Verification of the implementation and the experiments

This report audits the code and the numerical results shipped with the manuscript

* `cmt-barren.ipynb` (and its duplicate `cmt-barren (1).ipynb`) — Experiments 1–3 plus a loss
  landscape and two statistical sweeps,
* `asymptotic-variance-8-qubits.ipynb` — the 8-qubit variance benchmark,
* `critical-noise-threshold-8-qubits.ipynb` — the 8-qubit noise sweep,
* `sota-1-1.ipynb` — the SOTA comparison against BEINIT,
* `sota-2.ipynb` — the layerwise-progressive-learning baseline,

against (i) what the manuscript says was done, (ii) the corrected theory of `REPORT.md` §8 /
`RequestProject/Corrected.lean`, and (iii) internal consistency of the numbers.

Everything marked **[Lean]** is a machine-checked theorem in this project (no `sorry`, standard
axioms only); everything else is a code reading or an arithmetic check on the numbers stored in
the notebooks, and is marked as such.  The code-level and arithmetic checks can be reproduced
with `python3 verification/check_experiments.py` (no quantum simulation, no dependencies).

---

## 0. Summary

| # | Finding | Severity |
| --- | --- | --- |
| 1 | The gradient-variance experiments do **not** use a data-derived topology at all: the "CMT-QNN" edge set is the first 20 % of the lexicographic complete-graph edge list. | critical |
| 2 | At `n = 2` the "sparse" and the "dense" circuits are literally identical, yet an improvement of `1.6×` is reported for `n = 2`. | critical |
| 3 | The topology actually simulated is a star centred at qubit 0. From `n = 10` on it is connected, so its DLA is the full `4ⁿ − 1` — the implementation realises none of the claimed algebraic mechanism. | critical |
| 4 | Noise is attached per gate, so the dense ansatz receives ~3.5× more depolarizing channels per layer than the sparse one at `n = 8`. The comparison measures gate count, not topology. | major |
| 5 | Variances are estimated from 15–50 samples of a **single** gradient component, with no error bars. Two archived runs of the identical 8-qubit configuration give ratios `2.27×` and `1.08×`. | major |
| 6 | The "up to 35×" claim of the abstract is not supported by any archived output; the archived `p = 0.10` run gives `1.8×`. | major |
| 7 | Table 3 describes `n = 16`, Adam with `η = 0.05`; the code that produced it uses `n = 4` and plain SGD with `η = 0.15`. The archived losses do not match the table. | major |
| 8 | On the archived numbers the BEINIT baseline reaches a *lower* final loss than CMT-QNN, and the layerwise baseline (`sota-2`) reaches the lowest loss of all runs. | major |
| 9 | The "co-occurrence" matrix is an uncentred second moment of sigmoid-squashed data; it is within `1/32` of a rank-one brightness matrix, so thresholding it yields a star, not a correlation structure. | major |
| 10 | Things that are implemented correctly: the ansatz structure, the density-matrix/parameter-shift methodology, the Experiment-1 numbers of Table 1, the layerwise freezing in `sota-2`. | — |

---

## 1. Experiment 1 — topology extraction (`cmt-barren.ipynb`, cell 1)

**Implementation.** BreastMNIST is downsampled `28×28 → 4×4` with `block_reduce(7,7,mean)`,
normalised by `255`, and the "co-occurrence" matrix is
`C = (1/M) Σ_i σ(x_i) σ(x_i)ᵀ` with `σ` the logistic function; the threshold is the 80th
percentile of the off-diagonal entries.

**Matches the paper.** The archived output reproduces Table 1 exactly: `τ = 0.3580`,
`24` active edges out of `120`, sparsity `80.00 %`. Arithmetic checked: `C(16,2) = 120`,
`24/120 = 20 %`. ✔

**Problem 9 — this is not a correlation.** Two issues compound:

1. the data are already in `[0,1]`, so the extra `sigmoid` compresses every feature into
   `[1/2, σ(1)] ⊂ [1/2, 3/4]`;
2. the second moment is **uncentred** — no feature mean is subtracted, unlike a covariance or a
   Pearson correlation.

**[Lean]** `CMT.Impl.cooc_sigmoid_sub_rankOne_abs_le`: with the preprocessing exactly as coded,
every entry of `C` is within `1/32` of `m_j · m_k`, the product of the two feature means. Since
the entries themselves lie in `[1/4, 0.54]`, the *ranking* that the percentile threshold acts on
is dominated by the rank-one brightness term. The graph the pipeline produces is therefore
essentially "link the two brightest pixels", not "link the two most correlated pixels".

**Consequence for the theory.** **[Lean]** `CMT.Impl.finrank_cmtDLA_cooc_ge`: for a matrix that
is rank-one up to `ε`, if no feature is isolated at threshold `τ` then, at threshold `τ − 2ε`,
every feature is linked to the brightest one. The topology is a connected star and its DLA is
the whole of `su(2ⁿ)`. So the extracted 16-qubit graph bounds the DLA **only if** the reported
adjacency matrix actually falls apart into small connected components. The notebook never
reports the components; this is the single most important number missing from Section 5.2 (see
the corrected Lemma 4.1, `CMT.finrank_cmtDLA_le_of_block_size`, which needs bounded *cluster*
size).

*Recommended fix.* Centre the matrix (use `np.cov` or Pearson correlation) if "correlation
mapped" is meant literally; and print `scipy.sparse.csgraph.connected_components` of the
thresholded adjacency matrix, together with the size of the largest component.

---

## 2. Experiment 2 — gradient-variance scaling

Code: `cmt-barren.ipynb` cell 2 (Table 2, `n ∈ {2,4,6}`), `asymptotic-variance-8-qubits.ipynb`
(`n = 8`), `critical-noise-threshold-8-qubits.ipynb` (noise sweep at `n = 8`).

### 2.1 Problem 1 — the topology is not data-derived

All three notebooks build the "CMT-QNN" topology as

```python
hea_edges = [(i, j) for i in range(n) for j in range(i + 1, n)]
cmt_edges = hea_edges[:max(1, int(len(hea_edges) * 0.20))]
```

i.e. the lexicographic prefix of the complete edge list. No image, no co-occurrence matrix and
no threshold enters. Whatever these runs measure, it is not the effect of a correlation-mapped
topology; the headline experiment of the paper does not test the paper's proposal.

### 2.2 Problem 2 — at `n = 2` the two models are the same circuit

**[Lean]** `CMT.Impl.cmt_eq_hea_two`: `cmtEdges 2 = heaEdges 2`. For `n = 2` the prefix rule
keeps `max(1, int(1 · 0.2)) = 1` edge out of one. The `1.6×` improvement in the first row of
Table 2 is therefore an estimate of the Monte-Carlo error of the variance estimator, nothing
else. (The archived run of the same cell gives `0.076098` vs `0.075204`, i.e. `0.99×`, for the
identical circuit — a useful calibration of how noisy these estimates are.)

### 2.3 Problem 3 — the simulated topology is a star, and for `n ≥ 10` a connected one

**[Lean]** `CMT.Impl.cmtEdges_four`, `cmtEdges_six`, `cmtEdges_eight`: the simulated topologies
are `{(0,1)}` at `n = 4`, `{(0,1),(0,2),(0,3)}` at `n = 6`, and
`{(0,1),…,(0,5)}` at `n = 8` — matching the printed `CMT Edges: 5`. **[Lean]**
`CMT.Impl.qubits_six_seven_isolated`: at `n = 8` qubits 6 and 7 carry no entangling gate at all,
so two of the eight qubits are inert.

The hub component grows with `n`, and **[Lean]** `CMT.Impl.star_mem_cmtEdges` shows that from
`n = 10` on the prefix already contains the complete star at qubit 0. Hence:

* **[Lean]** `CMT.Impl.finrank_cmtDLA_impl_ge`: for every `n ≥ 10` the implemented ansatz has
  `dim g ≥ 4ⁿ − 1` — the *same* bound as the dense HEA (`CMT.finrank_cmtDLA_complete_ge`). The
  sparsification removes no DLA dimension whatsoever.
* **[Lean]** `CMT.Impl.impl_block_size_ge`: no cluster decomposition of that topology has blocks
  smaller than `n`, so the corrected Lemma 4.1 gives it no nontrivial bound either.

(The general fact behind this, proved here for the first time in the project, is **[Lean]**
`CMT.finrank_cmtDLA_ge_of_backwardConnected`: *any* connected topology gives the full
`su(2ⁿ)`, independently of degree or edge count. The earlier `REPORT.md` proved this only for
the chain.)

For the sizes actually simulated (`n ≤ 8`) the topology *is* clustered, with one cluster of
`2, 4, 6` qubits and the rest isolated — but the cluster size grows linearly with `n`, so the
corrected bound `2(n+1)4^b` is exponential in `n` for this family. In short: no run in the
paper exhibits a topology with the bounded-cluster property that a polynomial DLA bound
requires.

### 2.4 Problem 4 — the noise budget is not matched

The ansatz applies `DepolarizingChannel(p)` on both wires of *every* `CZ`, plus one channel per
qubit per rotation block. At `n = 8` that is

* HEA: `2·28 + 8 = 64` channels per layer,
* "CMT": `2·5 + 8 = 18` channels per layer;

and on the *measured* qubit 0 specifically, `8` vs `6` channels per layer. The dense circuit is
therefore subjected to roughly 3.5× more decoherence per layer by construction. A larger
gradient variance in the sparse circuit follows from the gate count alone; the experiment does
not isolate any property of the entangling *structure*. (A rough estimate based only on the
depolarizing factors acting on qubit 0 already predicts a ratio of the same order as the
observed one; this estimate is heuristic and is *not* part of the machine-checked results.)

This is not a bug in itself — it is exactly the mechanism of Lemma 4.2 (`p_eff = p·κ(|E_A|)`),
and the corrected version of that lemma (`CMT.contraction_depth_gain`,
`CMT.contraction_ratio_unbounded`) is what these runs support. It *is* a problem for the
narrative, because the paper attributes the observation to the DLA/2-design mechanism of
Theorem 4.1, which the runs do not probe. If the intent is to test the algebraic mechanism, the
two ansätze must be compared at equal noise budget (same number of channels per qubit per
layer, e.g. by inserting the noise per layer rather than per gate, or by padding the sparse
circuit with identity-gate noise).

### 2.5 Problem 5 — the estimator is far too noisy for the effect claimed

Each reported variance is the sample variance of **one** gradient component
(`grad[0,0,0]`, i.e. the `RX` angle of qubit 0 in layer 0) over 15–50 random parameter draws,
with no error bars. The relative standard error of a variance estimate from `N` samples is
about `√(2/(N−1))` — 38 % at `N = 15`, 20 % at `N = 50` — so the standard error on a *ratio* is
roughly 30 % at `N = 50`. Ratios below ≈ 1.7 are not distinguishable from 1.

The archived outputs confirm this directly. Two runs of the *identical* 8-qubit,
`p = 0.05`, 50-sample configuration give

| run | HEA | CMT | ratio |
| --- | --- | --- | --- |
| `asymptotic-variance-8-qubits.ipynb` | 0.00259263 | 0.00589195 | 2.27× |
| `critical-noise-threshold-8-qubits.ipynb` (`p=0.05` row) | 0.00368402 | 0.00398173 | 1.08× |

**[Lean]** `CMT.Impl.archived_ratio_runs_inconsistent` records this arithmetic. The run-to-run
spread is as large as the effect. The same sweep is also non-monotone in `p` for the sparse
model (`0.00398` at `p = 0.05` versus `0.00426` at `p = 0.07`), which cannot happen for the true
expectation and again indicates estimator noise.

Cell 5 of `cmt-barren.ipynb` does implement the right design (10 seeds, mean ± std, CSV export,
error bars) — but it carries no stored output and none of its numbers appear in the paper.

*Recommended fix.* Average over all parameters (or at least over one parameter per layer),
use ≥ 500 samples, report mean ± std over seeds, and give a confidence interval for every
reported ratio.

### 2.6 Problem 6 — the "35×" claim, and Table 2

The abstract, Section 5.3 and the conclusion state "up to 35 times greater" gradient variance at
`p = 0.10`. The only archived `p = 0.10` measurement is `HEA 0.00052278` vs `CMT 0.00094937`,
i.e. `1.82×`; **[Lean]** `CMT.Impl.archived_ratio_p010_lt_two`. No stored output anywhere in the
five notebooks produces a ratio above `4.6×`.

Table 2 itself is not reproduced by the archived run of the cell that generates it (no seed is
set):

| n | Table 2 (HEA / CMT / ratio) | archived output (HEA / CMT / ratio) |
| --- | --- | --- |
| 2 | 0.046997 / 0.077315 / 1.6× | 0.076098 / 0.075204 / 0.99× |
| 4 | 0.005053 / 0.041110 / 8.1× | 0.013657 / 0.061795 / 4.52× |
| 6 | 0.003522 / 0.009711 / 2.7× | 0.001533 / 0.005121 / 3.34× |

The reported ratio `0.009711/0.003522 = 2.757` is correctly rounded to `2.7×`, and
`0.041110/0.005053 = 8.13` to `8.1×`; the arithmetic inside the table is fine, the
reproducibility is not.

Finally, three (or four) qubit counts cannot separate polynomial from exponential decay, and
both curves fall by an order of magnitude between `n = 2` and `n = 8`. The claim of a "shift
from exponential to polynomial scaling" is not testable with this data.

---

## 3. Experiment 3 — training convergence (Table 3)

Code: `cmt-barren.ipynb` cell 3 and `sota-1-1.ipynb`.

**Problem 7 — the setup does not match the description.** Section 5.1 says `n = 16` and
Table 3 says "JAX Optax (Adam, η = 0.05)". The code trains **4 qubits** (images downsampled to
`2×2` "for simulation speed"), with `qml.GradientDescentOptimizer(0.15)` / `optax.sgd(0.15)`.
Adam with `η = 0.05` appears only in `sota-2.ipynb`, which trains the *dense* HEA. The
"Entangling CZ Edges 6 vs 2" row of Table 3 is the `n = 4` count printed by `sota-1-1`
(`HEA Edges: 6 | CMT-QNN Edges: 2`), confirming the register size.

**The archived losses do not match Table 3.**

| run | initial | final | reduction |
| --- | --- | --- | --- |
| Table 3, HEA | 0.9113 | 0.8695 | 4.6 % |
| Table 3, CMT | 0.9482 | 0.7454 | 21.4 % |
| `cmt-barren` cell 3, HEA | 0.9752 | 0.9172 | 5.9 % |
| `cmt-barren` cell 3, CMT | 0.9749 | 0.8182 | 16.1 % |
| `sota-1-1`, HEA (uniform init) | 0.9618 | 0.9254 | 3.8 % |
| `sota-1-1`, BEINIT (beta init) | 0.9104 | 0.8908 | 2.2 % |
| `sota-1-1`, CMT (uniform init) | 1.1636 | 0.9087 | 21.9 % |
| `sota-2`, layerwise dense HEA | ≈0.724 | 0.7184 | — |

**Problem 8 — the comparison does not support the conclusion.**

* In `sota-1-1`, CMT-QNN starts from a *worse* loss (1.1636 vs 0.9618) because the same
  parameter vector is fed to a different circuit. A larger percentage reduction from a worse
  start is the expected artefact; what matters is the final loss, and there CMT (0.9087) is
  **worse than BEINIT** (0.8908).
* "Convergence Speedup 4.6× Faster" is the quotient of the two percentage reductions
  (`21.4/4.6 = 4.65`), not a ratio of epochs or of time to a target loss; **[Lean]**
  `CMT.Impl.table3_speedup_is_ratio_of_reductions`. Calling it an "optimization acceleration"
  in the abstract is not warranted.
* The layerwise baseline in `sota-2` is trained with a different optimizer (Adam 0.05), a
  different number of epochs (80 vs 20) and a different sample count (20 vs 15), so it is not
  comparable — but on the raw numbers it attains the *lowest* loss of all runs (0.7184). The
  claim of outperforming layerwise progressive learning is not supported by the archived
  outputs.
* Every training run uses the first 10–20 training images, no test split, no repetition over
  seeds, and reports only the training MSE. No statement about accuracy or generalization can
  be made from it.

*Recommended fix.* One controlled protocol for all four methods: same data (with a held-out
test set), same optimizer and learning rate, same number of epochs, same initialization scheme
where the method does not prescribe one, ≥ 5 seeds, and report mean ± std of the *final* loss
and of test accuracy.

---

## 4. Other code-level observations

* `cmt-barren.ipynb` cell 5 (`extract_adaptive_topology`) resizes each image to shape `(1, n)`,
  i.e. a single row of `n` strip-averages, and not to the `4×4` grid of Section 5.1. The
  feature set differs from the one described in the paper. (No number from this cell is used in
  the paper.)
* Cell 2 and the two 8-qubit notebooks set no random seed: the reported numbers cannot be
  reproduced exactly. Cell 5 does seed, and it re-seeds identically for HEA and CMT, which
  correctly pairs the two estimates — the right pattern, applied in the one cell whose output is
  not reported.
* `cmt-barren.ipynb` and `cmt-barren (1).ipynb` are byte-identical duplicates.
* `sota-1-1.ipynb` uses `1 if label == 1 else -1` on a length-1 NumPy array (deprecated
  truth-value conversion); the other notebooks correctly use `label[0]`.
* The loss landscape plot (cell 4) perturbs the trained parameters along two random directions;
  this visualises a 2-D slice and cannot show absence of barren plateaus (a plateau is a
  statement about gradient magnitudes across the whole parameter space, at scale `n`).
* `sota-2.ipynb` writes to `/kaggle/working/...`, so it will fail outside Kaggle; the other
  notebooks handle the data root portably.

**Implemented correctly** (checked by reading, no issues found):

* the ansatz matches Eqs. (11)–(13): `RY` encoding, a `CZ` on every active edge per layer, then
  `RX,RY,RZ` per qubit;
* `default.mixed` with `diff_method="parameter-shift"` is a legitimate way to obtain noisy
  gradients, and `qml.DepolarizingChannel` is the channel of Section 4.4;
* the layerwise freezing in `sota-2` (`theta*mask + stop_gradient(theta*(1-mask))`) is a correct
  implementation of layerwise progressive learning;
* the JAX/Optax training loops, the `vmap` batching and the 64-bit precision setting are sound;
* Experiment 1 reproduces Table 1 exactly.

---

## 5. Verdict against the corrected theory

| Corrected statement (`REPORT.md` §8) | Does the implementation exercise it? |
| --- | --- |
| Corrected Lemma 4.1 — bounded *cluster* size gives `dim g ≤ 2(n+1)4^b` | **No.** The simulated topologies have a single cluster whose size grows linearly with `n`, and for `n ≥ 10` the graph is connected with `dim g ≥ 4ⁿ − 1` **[Lean]**. The data-derived graph is a brightness-threshold star and is connected unless features are isolated **[Lean]**. |
| Corrected Theorem 4.1 — `δ[∂L] ≥ C_min/(2(n+1)4^b)` | **No.** Its hypothesis (bounded cluster size) is not met by any simulated topology, and `C_min` is never estimated. |
| Corrected Corollary 4.1 — `N_s ≤ 8A²log(2/δ)` | Not tested; no shot-count experiment is performed (all simulations are exact expectation values, `shots=None`). |
| Corrected Lemma 4.2 — a constant-factor depth/variance gain from fewer entangling gates | **Yes.** This is what the variance experiments actually measure, and the measured ratios (1.1×–4.5×) are consistent with it. The gain is a constant factor at fixed `n`, not immunity, and not a change of scaling. |

**Bottom line.** The implementation is a correct simulation of *some* ansatz pair, but it is not
an implementation of the CMT-QNN protocol described in the paper (the topology is not
data-derived in the variance experiments), and the quantity it measures — the effect of using
fewer noisy two-qubit gates — is the constant-factor mechanism of the corrected Lemma 4.2, not
the algebraic mechanism of Theorem 4.1. Together with the estimator noise, the unmatched noise
budget and the mismatches between the tables and the archived outputs, none of the four
headline numerical claims (polynomial-vs-exponential scaling, 35× variance, 4.6× convergence
speed-up, beating BEINIT and layerwise learning) is currently supported by the data in these
notebooks.

## 6. Minimal set of changes that would make the experiments support the corrected claims

1. Build the entangling graph from the data in *every* experiment, and report its connected
   components; if the largest component has `b` qubits, the corrected Lemma 4.1 gives the
   explicit bound `2(n+1)4^b`, which is the quantity to plot against the measured variance.
2. If a poly-DLA claim is wanted, threshold until the graph splits into `O(1)`-size clusters,
   and state the accuracy cost of losing inter-cluster correlations.
3. Match the noise budget between the two ansätze, or report both matched and unmatched
   versions, so that the topology effect and the gate-count effect are separated.
4. Average the variance over parameters and seeds, with ≥ 500 samples and confidence intervals;
   extend to as many qubit counts as feasible and fit both `a·2^{-bn}` and `a·n^{-b}` before
   claiming a scaling change.
5. Re-run the convergence and SOTA comparisons under one controlled protocol with a held-out
   test set, and compare final losses rather than percentage reductions.
6. Correct Section 5.1/Table 3 to state the sizes and optimizers actually used (`n = 4`, SGD
   `η = 0.15`), or re-run at the stated setting.

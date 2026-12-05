# `pennylane_cmt` — the corrected experiments, in PennyLane

This package is the Python/PennyLane counterpart of the corrected theory that is machine-checked
in `RequestProject/*.lean`. It replaces the notebook cells one for one, keeps everything that was
already implemented correctly (the ansatz structure, `default.mixed`, parameter-shift), and
repairs the five things that made the shipped experiments unable to support the manuscript's
claims.

```
pip install pennylane medmnist scikit-image numpy
python -m pennylane_cmt.self_test          # checks that need no simulation and no data
python -m pennylane_cmt.run_all --quick    # end-to-end smoke run (minutes)
python -m pennylane_cmt.run_all --exp 2 --qubits 4 6 8 --samples 500
```

Every run writes a JSON file with the full protocol and the raw numbers into `--outdir`
(default `results/`). Reference outputs produced with this code are in `results/`, and
`RESULTS.md` summarises them.

## What was wrong, and what each module does about it

| # | Defect in the notebooks | Corrected here | Proved statement |
|---|---|---|---|
| 1 | The "co-occurrence matrix" `sigmoid(X).T @ sigmoid(X) / M` is an *uncentred* second moment of data that already lie in [0,1]; it is within 1/32 of the rank-one brightness matrix, so it essentially ranks pixel pairs by brightness. | `topology.pearson_matrix` — centred Pearson correlation; the notebook statistic is kept as `cooccurrence_matrix_notebook` for side-by-side comparison. | `CMT.Corr.cov_eq_cooc_sub_mean_mul`, `CMT.Corr.cooc_ranking_differs_from_cov`, `CMT.Corr.threshold_scale_invariant`, `CMT.Impl.cooc_sigmoid_sub_rankOne_abs_le` |
| 2 | Percentile thresholding gives no bound on cluster size, and the thresholded graph is typically connected — in which case the dynamical Lie algebra is the full `4ⁿ−1`, exactly as for the dense ansatz, so *no* algebra dimension is removed. The variance experiments do not even use the data: they use `hea_edges[:20%]`, a star at qubit 0 that is connected from n = 10 on. | `topology.capacitated_topology` — edges by decreasing correlation, kept only while the merged cluster stays within a budget `b`; `dla.lie_closure_dimension` computes the *exact* DLA dimension so the reduction can be reported rather than assumed. | `CMT.Cluster.cluster_sizeLe`, `CMT.Cluster.accepted_of_step`, `CMT.finrank_cmtDLA_le_of_block_count`, `CMT.finrank_cmtDLA_ge_of_backwardConnected`, `CMT.Impl.cmtEdges_eight`, `CMT.Impl.finrank_cmtDLA_impl_ge` |
| 3 | Unmatched noise budget: a layer costs `2|E| + n` depolarizing channels, i.e. 64 for the dense circuit against 18 for the sparse one at n = 8. The measured gap is then a gate-count effect, not an algebraic one. | `ansatz.matched_noise_plan` + `make_qnode(pad_channels=…)` equalise the per-layer channel count; `run_all --unmatched-noise` also reproduces the notebook comparison, so the two effects are reported separately. | `CMT.NoiseBudget.channels_eight`, `CMT.NoiseBudget.padded_channels_eq`, `CMT.NoiseBudget.survival_factor_split` |
| 4 | The estimator: `np.var` (`ddof=0`, biased low by `(N−1)/N`) of **one** gradient component, 15–50 unpaired draws, no error bars. Two archived runs of the identical 8-qubit configuration give 2.27× and 1.08×. | `stats` — `ddof=1`, variance averaged over all `3nL` parameters, the same parameter draws fed to both circuits, and a paired bootstrap 95 % interval for the ratio; `samples_for_confidence` gives the draw count the target effect needs (≈500 for 20 % at 95 %). | `CMT.Estimator.sampleVar_unbiased`, `CMT.Estimator.naiveVar_eq_sampleVar`, `CMT.Estimator.mean_concentration`, `CMT.Estimator.samples_for_confidence`, `CMT.Impl.archived_ratio_runs_inconsistent` |
| 5 | The convergence comparison: 10–20 training images, no test split, topology fitted on the evaluation data, one seed, optimizer and size different from the ones stated in the manuscript, and a "speed-up" that is the quotient of two percentage loss reductions from different starting losses. | `experiments.experiment_training` — the three official MedMNIST splits, topology from the training split only, one optimizer / step size / epoch budget / initialisation for every method, ≥ 5 seeds with the same initial parameters per seed, and final **test** loss and accuracy (mean ± std) plus epochs-to-target. | `CMT.Impl.table3_speedup_is_ratio_of_reductions` |

## Notebook cell → replacement

| Notebook | Cell | Use instead |
|---|---|---|
| `cmt-barren.ipynb` | 1 (Table 1, topology) | `experiments.experiment_topology` |
| `cmt-barren.ipynb` | 2 (NIBP benchmark) | `experiments.experiment_gradient_variance` |
| `asymptotic-variance-8-qubits.ipynb` | all | `experiments.experiment_gradient_variance(8, …)` |
| `critical-noise-threshold-8-qubits.ipynb` | all | `experiments.experiment_noise_sweep` |
| `cmt-barren.ipynb` 3–4, `sota-1-1`, `sota-2` (Table 3) | training | `experiments.experiment_training` |

## API summary

```python
from pennylane_cmt import (
    pearson_matrix, capacitated_topology, describe_topology,   # topology
    dla_report, lie_closure_dimension,                         # exact DLA check
    make_qnode, matched_noise_plan,                            # circuits
    sample_variance, paired_variance_ratio_bootstrap,          # statistics
    experiment_topology, experiment_gradient_variance,
    experiment_noise_sweep, experiment_training,               # experiments
)
```

* `make_qnode(n, edges, n_layers, noise, pad_channels, observable, diff_method)` builds the
  ansatz of Eqs. (11)–(13) on `default.mixed`. `diff_method="backprop"` is exact and much faster
  on a simulator; `"parameter-shift"` is the hardware rule the notebooks use. The self-test checks
  that they agree to 1e-7 on this circuit, so the faster one is the default for large sweeps.
* `dla_report(n, edges)` returns the exact DLA dimension (Pauli-string Lie closure), the value
  `Σ_clusters (4^{|cluster|} − 1)` predicted by the cluster decomposition, and the proved bound
  `2·K·4^b`. This is the number that decides whether a topology is a genuine sparsification;
  the exact computation is skipped above ~2·10⁴ dimensions and only the bound is reported.

## Beyond the corrections: the observable-aware modules

The corrections above make the original claims measurable.  Three further modules test the theory
of `RequestProject/Cone.lean` and `RequestProject/ConeBlocks.lean`, which says that what governs a
gradient is not the algebra of the whole topology but the algebra inside the causal cone of the
observable.

| module | what it does | proved statement |
|---|---|---|
| `cone.py` | `ball`, `components_in`, `global_dla_dimension`, `cone_dla_dimension`, `eccentricity`, `cone_report` — the exact `Σ_c (4^{|c|} − 1)` over the components of the whole graph and of the depth-`L` ball around the observable | `CMT.Cone.ball`, `CMT.Cone.finrank_coneSpan_le`, `CMT.Cone.finrank_coneBlockSpan_le` |
| `scaling.py`, `run_scaling.py`, `analyze_scaling.py` | Experiment 6: iso-resource families (`matching`, `mixed`, `path`, `star`, `far_path`) at equal `n`, `\|E\|`, depth and parameter count, swept over `n ≤ 14`, `L ≤ 6`, two observables and two edge counts, with per-parameter variances; concordance of the two predictors, within-configuration log–log slopes, the out-of-cone zero check, and the growth of the iso-resource ratio.  `noise_ordering_check` repeats it under depolarizing and amplitude-damping noise | `CMT.Cone.gradient_variance_cone_lower_bound`, `CMT.Cone.coneReach_congr_of_agree`, `CMT.Cone.star_ball_one_eq_univ` |
| `learning.py`, `run_learning.py`, `analyze_learning.py` | Experiment 7: a batched statevector classifier with a trained linear head over all `<Z_j>` (so that something actually learns), on either binary MedMNIST task, and the capacity sweep `b = 1, 2, 4, dense` with and without cluster-boundary bridges — trainability against task performance | `CMT.finrank_cmtDLA_le_of_block_count`, `CMT.Conn.cut_edges_restore_full_algebra`, `CMT.Cone.cone_bound_robust_to_far_edges` |

```
python -m pennylane_cmt.run_scaling  --out results/exp6 --samples 200
python -m pennylane_cmt.analyze_scaling
python -m pennylane_cmt.run_learning --out results/exp7 --qubits 8 --layers 4 \
       --epochs 150 --jobs 6
python -m pennylane_cmt.run_learning --out results/exp7 --qubits 8 --layers 4 \
       --epochs 150 --jobs 6 --dataset pneumoniamnist --n-train 1500 --n-eval 600
python -m pennylane_cmt.analyze_learning
```

Two further reporting rules follow:

6. Report the cone dimension of the observable you actually measure, not only `dim g`.  Over 72
   iso-resource configurations the cone dimension orders the measured variances correctly in
   316/316 comparisons and `dim g` in 55.4 %.
7. Report the depth together with the topology.  Below the eccentricity of the observable's
   support, changing the topology outside its light cone provably cannot change the gradient, and
   measured out-of-cone parameter variances are machine zero.

## Reporting rules that follow from the corrections

1. A variance ratio is a claim only if its bootstrap interval excludes 1. Report the interval.
2. A Lemma-4.1 (algebraic) claim is a claim only if the cluster sizes of the *actual* topology are
   reported, and the DLA bound `2·K·4^b` is below `4ⁿ−1`. Otherwise what is measured is the
   gate-count effect of the corrected Lemma 4.2 — a legitimate but different claim.
3. State whether the noise budget was matched. Both settings are supported and they answer
   different questions.
4. Report the final test loss, not a percentage reduction, and not the ratio of two of them.
5. At n = 2 with one edge the two circuits are literally identical; any ratio other than 1 there is
   estimator noise (`CMT.Impl.cmt_eq_hea_two`; the self-test asserts the corrected code gives
   exactly 1.000).

## The causal-cone suite (`conedesign`, `coneexp`, `coneconv`)

The modules above design the circuit by a global rule (sparsity, or cluster size).  The
causal-cone suite designs it by the local one: bound the depth-`L` causal cone of the observable
that is actually measured, and leave everything outside that cone free.

| module | contents |
|---|---|
| `conedesign.py` | the cone-constrained extractor: add data-derived edges by decreasing correlation, keep an edge when the depth-`L` ball of the readout stays within budget |
| `coneexp.py` | experiments C1 (design table), C2 (gradient variance across the noise sweep, in three noise protocols), C3 (off-cone gradients and the ordering by cone dimension), C5 (design quantities up to 32 qubits), C6 (variance ratio against the qubit number) |
| `coneconv.py` | experiment C4: training and convergence, including a validated Pauli-trajectory unravelling of the depolarizing channel that makes noisy training at eight qubits affordable |
| `run_cone.py`, `run_cone_conv.py` | command-line runners; raw JSON goes to `results/cone/` |
| `make_cone_figures.py`, `make_cone_report.py` | figures and `RESULTS_CAUSAL_CONE.md`, both generated from the raw JSON |

The design quantities these experiments quote are machine-checked for the concrete extracted edge
lists in `RequestProject/ConeDesign.lean`.  Run everything with the commands listed at the end of
`RESULTS_CAUSAL_CONE.md`.

Two further reporting rules follow from the cone suite:

8. Match the noise budget *on the cone*, not only in total: a design whose cone is small carries
   less noise where the gradient can see it, and padding the total channel count moves extra
   channels onto the cone qubits, which is what then dominates the comparison.
9. A gate-count claim is not a trainability claim.  Four, five and sixteen entangling gates with
   the same cone give the same gradient statistics to every printed digit.

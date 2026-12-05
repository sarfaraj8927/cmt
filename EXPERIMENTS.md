# Running the CMT-QNN experiments: NVIDIA CUDA and IQM hardware

This document is the operating manual for `cmt_exp/`, the runnable experiment suite that sits
beside the manuscript and the machine-checked development. Everything here executes; nothing is
pseudocode. The same topologies, the same ansatz and the same estimators are used on both stacks,
so a GPU sweep and a hardware session produce directly comparable numbers.

| stack | package | devices | entry point |
|---|---|---|---|
| NVIDIA CUDA | `cmt_exp.cuda` | `lightning.gpu` (cuQuantum / cuStateVec), `lightning.kokkos`, Torch-CUDA `default.mixed`, CPU fallback | `python -m cmt_exp.cuda.run_all` |
| IQM hardware | `cmt_exp.iqm` | IQM Resonance or on-premises Cocos, IQM fake backends, Qiskit Aer | `python -m cmt_exp.iqm.run_all` |
| shared | `cmt_exp.common` | — | `python -m cmt_exp.common.designs` |

---

## 0. Install and check

```bash
# GPU stack
pip install -r cmt_exp/requirements-cuda.txt
pip install "pennylane-lightning[gpu]"          # cuStateVec; CUDA 12, compute capability >= 7.0
pip install torch --index-url https://download.pytorch.org/whl/cu124   # GPU density matrices

# hardware stack
pip install -r cmt_exp/requirements-iqm.txt     # iqm-client[qiskit], qiskit, qiskit-aer

python -m cmt_exp.cuda.backends                 # what this machine can do
python -m cmt_exp.selftest                      # ~2 minutes, no hardware, no account
```

`selftest` checks the design set, the variance estimators against synthetic data with a known
answer, the adjoint/parameter-shift agreement, the off-cone zeros, the fake-backend embedding, and
the counts-to-expectation pipeline. A missing optional dependency is reported as *skip*, never as
a pass.

Note on the IQM client: install `iqm-client[qiskit]`, **not** the old standalone `qiskit-iqm`
package, which refuses to import against IQM Resonance and server software 4.0 or newer.

No GPU and no IQM account are needed to run everything: the CUDA suite falls back to
`lightning.qubit` and records that it did, and the hardware suite runs against `fake:apollo`,
which is IQM's own noisy simulator of the 20-qubit Apollo chip with its real coupling map.

---

## 1. The topologies, built once

```bash
python -m cmt_exp.common.designs --n 8 --layers 4          # results/designs/design_n8_L4.json
```

```
family            |E|  cone  dim g_cone         dim g         bound
cone_sparse         3     2          15            87            32
cone_expressive    16     2          15          4110            32
chain               7     5        1023         65535          2048
star                7     8       65535         65535        131072
ring                8     8       65535         65535        131072
pairs               4     2          15            60            32
dense              28     8       65535         65535        131072
```

Two of these rows are the whole point.

* `cone_sparse` and `cone_expressive` have the **same cone** (2 qubits, algebra 15, bound 32) and
  wildly different gate counts (3 against 16 edges). If the cone is what matters, their gradient
  statistics must agree; if gate count is what matters, they must not.
* `chain` and `star` have the **same global algebra** — both generate the full `4^n - 1` — and
  maximally different depth-`L` cones (`L+1` against `n`). Any quantity computed from the global
  dynamical Lie algebra takes the same value on both, so a measured difference between them cannot
  be a global-algebra effect. This is the experimental counterpart of
  `CMT.Novelty.global_dla_does_not_determine_finite_depth_cone`.

The data-derived families come from the Pearson correlation of the downsampled MedMNIST pixels
(BreastMNIST by default); when `medmnist` is not installed, a deterministic synthetic set with the
same block structure is used and every results file records which one it was.

---

## 2. NVIDIA CUDA stack

```bash
./scripts/run_cuda.sh                      # everything, publication sizes
QUICK=1 ./scripts/run_cuda.sh              # smoke run
REQUIRE_GPU=1 ./scripts/run_cuda.sh        # fail rather than fall back to the CPU
sbatch scripts/slurm_cuda.sbatch           # one GPU, 12 h
docker build -f scripts/Dockerfile.cuda -t cmt-cuda .
```

### Simulation modes

| mode | device | memory | gradients | used for |
|---|---|---|---|---|
| statevector | `lightning.gpu` (cuStateVec) | `16 * 2^n` B | adjoint, O(1) states for all parameters | off-cone zeros, scaling, noiseless training |
| density | `default.mixed`, Torch CUDA tensors | `16 * 4^n` B (1 GiB at n=13) | backpropagation | exact noise sweeps up to ~13 qubits |
| trajectory | statevector device + Pauli unravelling | `16 * 2^n` B per trajectory | adjoint per trajectory | noisy runs beyond 13 qubits |

The trajectory mode replaces each `DepolarizingChannel(p)` by an error inserted at random —
identity with probability `1-p`, one of `X, Y, Z` with probability `p/3` each — which reproduces
the channel exactly in expectation. The insertion does not depend on the parameters, so the mean
of the trajectory gradients is an unbiased estimate of the gradient of the noisy expectation value.
`cmt_exp.cuda.validate` checks this against the density matrix on the same circuits before any
experiment is allowed to use it.

### Experiments

| id | module | what it measures | typical cost |
|---|---|---|---|
| G5 | `cmt_exp.cuda.validate` | adjoint vs parameter shift; trajectory vs density matrix; GPU vs CPU; `p=0` consistency | seconds |
| G0 | `cmt_exp.cuda.bench` | seconds per gradient per device and per width; the GPU/CPU crossover | minutes |
| G1 | `cmt_exp.cuda.exp_offcone` | largest off-cone gradient, in all three modes | minutes |
| G2 | `cmt_exp.cuda.exp_variance` | gradient variance vs noise under three noise-budget protocols, with paired bootstrap ratios | tens of minutes |
| G3 | `cmt_exp.cuda.exp_scaling` | variance against `n`, with a geometric fit | hours at `n = 20` |
| G4 | `cmt_exp.cuda.exp_training` | end-to-end classification under an identical budget per topology | tens of minutes |

Each is also a standalone CLI: `python -m cmt_exp.cuda.exp_variance --help`.

### The two controls that make G2 meaningful

A sparse circuit carries fewer noise channels than a dense one, and fewer channels alone raise the
gradient variance. Reporting the ratio without correcting for that measures gate count, not
algebra. G2 therefore runs three protocols:

* `unmatched` — every topology with its own `L(2|E| + n)` channels (what the original notebooks
  measured; reported for comparability only);
* `matched` — sparse circuits padded with idle channels to the dense channel count
  (`CMT.NoiseBudget.padded_channels_eq`);
* `cone_matched` — the padding placed on the readout's own cone, so decoherence is equalised
  exactly where the gradient can see it. This is the conservative protocol.

All topologies see the same parameter draws, so the ratios are paired and the bootstrap interval
accounts for the correlation.

### Sample output (CPU fallback, 8 qubits, 4 layers, exact density matrix)

```
[p0.05/cone_matched]           25 parameter draws, exact density matrix
  family              |E|  cone          Var    ratio vs dense
  cone_sparse           3     2   2.5490e-04   1.81e+04 [1.30e+04, 2.76e+04]
  cone_expressive      16     2   2.5490e-04   1.81e+04 [1.30e+04, 2.76e+04]
  chain                 7     5   4.3215e-05   3.06e+03 [2.04e+03, 4.80e+03]
  star                  7     8   4.3917e-10     0.0311 [0.0248, 0.0359]
  dense                28     8   1.4105e-08                  -
```

`cone_sparse` and `cone_expressive` agree to every printed digit despite a five-fold difference in
entangling gates, and `chain` and `star`, which share a global algebra, differ by five orders of
magnitude. The scaling run separates the families in `n`:

```
family              fit base b     R^2   Var(n)
cone_sparse             1.0118   0.135   6:8.95e-02 8:1.09e-01 10:9.63e-02 12:1.01e-01
chain                   0.9909   0.154   6:1.87e-02 8:1.78e-02 10:1.96e-02 12:1.71e-02
dense                   0.5210   0.995   6:6.45e-03 8:1.73e-03 10:3.85e-04 12:1.38e-04
```

i.e. the dense circuit halves its gradient variance per added qubit while the cone-constrained
design does not decay. These particular numbers are from the CPU fallback at small widths and with
the synthetic dataset; the point of the GPU is to push the same sweep to `n = 20` and beyond, where
the fit is worth quoting.

---

## 3. IQM hardware stack

```bash
# offline rehearsal — identical code path, no account, no queue
python -m cmt_exp.iqm.run_all --backend fake:apollo --quick

# cost the session before submitting anything
python -m cmt_exp.iqm.run_all --backend iqm:garnet --dry-run

# the real run
export IQM_TOKEN=<IQM Resonance API token>
python -m cmt_exp.iqm.run_all --backend iqm:garnet --shots 8192
```

Backend strings: `fake:adonis|apollo|deneb|aphrodite`, `aer[:gpu]`, `iqm:<device>`. For an
on-premises Cocos server set `IQM_SERVER_URL` and `IQM_TOKENS_FILE` (or pass `--url`, `--token`).

### The part that is easy to get wrong

A causal-cone claim is a claim about the entangling gates that are *actually executed*. If the
transpiler cannot realise a designed edge on the chip it inserts SWAPs, each of which is a pair of
entangling gates on edges the design never asked for; the readout's cone in the executed circuit is
then larger — often the whole chip — and the certificate computed from the design does not apply to
the circuit that ran. The suite defends against this twice:

1. **Design on the chip.** `cmt_exp.iqm.design` picks `n` connected physical qubits (readout on the
   best-readout qubit, preferring a path so the chain baseline is realisable) and applies the
   cone-constrained greedy rule to the pairs the coupling map actually has. Every topology it
   returns is a subgraph of the device graph.
2. **Check the compiled circuit, not the intended one.** `cmt_exp.iqm.embedding.cone_check` reads
   the two-qubit gates back out of the transpiled circuit, recomputes the cone in *that* graph, and
   records `cone_preserved`, the SWAP count and any edge compilation added. Every hardware results
   file carries it, and a run where it is false does not claim the certificate.

### Experiments

| id | module | what it measures |
|---|---|---|
| H0 | `cmt_exp.iqm.exp_device` | coupling map, calibration, layout, compiled depth and gate counts, executed cone, measured readout errors |
| H1 | `cmt_exp.iqm.exp_offcone` | parameter-shift gradients of on-cone and off-cone parameters, against their shot-noise error bars |
| H2 | `cmt_exp.iqm.exp_variance` | gradient variance across parameter draws per topology, shot floor subtracted, paired bootstrap ratio |
| H4 | `cmt_exp.iqm.exp_crosscheck` | device against the exact simulator: RMS deviation, correlation, fitted contraction `lambda` and effective `p` |
| H3 | `cmt_exp.iqm.exp_training` | SPSA training of the cone-constrained classifier on the device |

### Measurement practice

* Gradients by the parameter-shift rule, two circuits per parameter — exact for these generators,
  no finite differences and no simulator in the loop.
* **One compilation, many bindings.** The angles are a `ParameterVector`, so every circuit in a
  sweep is the same compiled gate sequence on the same physical qubits with different numbers bound
  in. Comparisons between draws and between topologies are not confounded by the transpiler making
  different choices.
* **Readout mitigation.** `|0...0>` and `|1...1>` calibration circuits give `P(1|0)` and `P(0|1)`
  per qubit; the tensored confusion matrix is inverted and the error bar inflated by
  `1 / prod (1 - e01 - e10)`. The factorisation assumption is recorded in the results file.
* **Measurement twirling** (on by default in H1): each circuit is also submitted with an `X` before
  the measurement and the bit flipped back in post-processing, which symmetrises the readout error
  and removes the bias a `P(1|0) != P(0|1)` device puts on a small `<Z>`.
* **The shot floor is subtracted** from every variance. A parameter-shift gradient from `N` shots
  has variance `((1-<Z>_+^2) + (1-<Z>_-^2))/(4N)`, known exactly from the measured values, and the
  raw variance across draws contains it. Not subtracting it flatters whichever circuit is flatter —
  precisely the effect under test.
* **Budget.** Every run reports circuits and shots submitted; `--dry-run` builds, compiles and
  counts everything without submitting, so a session can be costed in advance.

### Sample output (offline, `fake:apollo`, 5 qubits, 2 layers)

```
layout (logical -> physical): [9, 4, 1, 0, 3]  readout physical 9  path=True
family            |E|  cone     bound  depth   cz     r  cone kept
cone_sparse         3     2        32     16    6    55       True
device_all          5     4       512     19   10    55       True
chain               4     3       128     18    8    55       True
pairs               2     2        32     14    4    55       True
readout P(1|0) = [0.0432], P(0|1) = [0.0474], contrast = 0.9094

H1  (8192 shots, mitigated and twirled)
    family        cone  max|g| off  max z off  mean|g| on  mean z on  verdict
    cone_sparse      2      0.0187       2.21      0.2169      29.61  consistent with zero
    chain            3      0.0216       2.59      0.0836      10.99  consistent with zero
    pairs            2      0.0124       1.57      0.0612       7.85  consistent with zero

H2  (24 draws, 4096 shots, shot floor subtracted)
    family        |E|  cone         Var   shot floor   ratio vs device_all
    cone_sparse     3     2  1.1382e-01     1.30e-04   1.61 [1.11, 2.38]
    device_all      5     4  7.0797e-02     1.36e-04   -
    chain           4     3  1.1012e-01     1.31e-04   1.56 [1.08, 2.30]
    pairs           2     2  1.1400e-01     1.30e-04   1.61 [1.11, 2.39]
    cone predicts the ordering: 5/5 pairs

H4  family         RMS dev    corr   lambda    p_eff    resid
    cone_sparse     0.0561   0.999    0.880   0.0058   0.0198
    device_all      0.0562   0.998    0.856   0.0052   0.0212
```

Read: the off-cone gradients sit within 2 sigma of zero while the on-cone gradients are resolved at
9-15 sigma with the same budget; the variance ordering follows the cone; and the device tracks the
predicted landscape with correlation 0.998 at 88 % amplitude, which is the effective noise level to
quote when a simulated sweep is placed beside the measurement. These are fake-backend numbers, i.e.
a rehearsal; the same commands against `--backend iqm:<device>` produce the measured ones.

### Shot budget, roughly

| experiment | circuits | at 4096 shots |
|---|---|---|
| H0 device + calibration | 2 | 8 k shots |
| H1 off-cone, 3 draws x (4 on + 6 off) parameters, twirled | ~240 | ~1.0 M shots |
| H2 variance, 24 draws x 2 parameters x 3 topologies | ~290 | ~1.2 M shots |
| H4 cross-check, 16 draws x 2 topologies | 32 | 0.13 M shots |
| H3 training, 20 SPSA iterations, batch 8 | ~340 | ~1.4 M shots |

Scale the draws, not the shots, to sharpen a variance; scale the shots, not the draws, to sharpen
the off-cone test.

---

## 4. A complete run, committed

`results/REPORT_RUNS.md` is the Markdown report of one complete execution of both suites, produced
by `python -m cmt_exp.report` from the JSON files in `results/cuda/` and `results/iqm/` that are
committed beside it. That run used the CPU fallback and the `fake:apollo` backend — the report says
so in its own header — so it is a rehearsal and a reference for the file formats, not a GPU
measurement and not a chip measurement. Re-running the two commands on a CUDA node and against
`iqm:<device>` overwrites the same files with the real ones.

## 5. What the results files contain

Every JSON written by either stack carries an `_environment` block: UTC timestamp, host, platform,
Python and library versions, the exact command line, the git commit and whether the tree was dirty,
`nvidia-smi` output and Torch's view of CUDA. Hardware files additionally carry the backend name,
the calibration-derived error figures, the layout, the compiled gate counts, the executed
interaction graph, the cone check, the readout calibration and the job identifiers.

```
results/
  designs/design_n8_L4.json          the shared topologies
  cuda/g0_bench.json  g1_offcone.json  g2_variance.json  g3_scaling.json
       g4_training.json  g5_validation.json  run_summary.json
  iqm/ h0_device.json  h1_offcone.json  h2_variance.json  h3_training.json
       h4_crosscheck.json  design_<backend>_n<N>.json  run_summary.json
```

---

## 6. What each experiment can and cannot establish

| statement | tested by | status |
|---|---|---|
| Off-cone parameters have exactly zero gradient | G1 (exact) | proved formally; G1 confirms at 1e-16 |
| ... and still do under noise | G1 density and trajectory modes | proved for off-cone channels; measured here |
| ... and on hardware, within shot noise | H1 | measured; a null result at finite precision, reported with its error bar |
| Cone size, not gate count, tracks the variance | G2 (`cone_sparse` vs `cone_expressive`) | measured |
| The global algebra does not determine the variance | G2, H2 (`chain` vs `star`, same `dim g`) | proved that the global algebra cannot separate them; the gap is measured |
| The variance does not decay in `n` at fixed cone | G3 | measured over the widths run; a fit over a handful of widths is not an asymptotic proof |
| The certified circuit still trains | G4, H3 | measured under identical budgets |
| Simulation and device agree up to a contraction | H4 | measured |

The suite is built so that a negative result is visible rather than absorbed: the off-cone test
reports the largest deviation rather than an average, the variance comparisons subtract their own
noise floor, the ordering checks count ties separately, and a run whose compiled circuit lost the
cone says so in the results file and in the console.

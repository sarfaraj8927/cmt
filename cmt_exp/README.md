# `cmt_exp` — runnable experiments on the NVIDIA CUDA stack and on IQM hardware

Full operating manual: [`../EXPERIMENTS.md`](../EXPERIMENTS.md).
Guided walkthrough: [`../notebooks/cmt_cuda_iqm_experiments.ipynb`](../notebooks/cmt_cuda_iqm_experiments.ipynb).

```bash
pip install -r cmt_exp/requirements-cuda.txt      # GPU stack
pip install -r cmt_exp/requirements-iqm.txt       # hardware stack
python -m cmt_exp.selftest                        # ~2 minutes, no GPU and no account needed

python -m cmt_exp.common.designs --n 8 --layers 4 # the topologies both stacks run
python -m cmt_exp.cuda.run_all --quick            # GPU suite  -> results/cuda/
python -m cmt_exp.iqm.run_all --backend fake:apollo --quick   # hardware suite -> results/iqm/
python -m cmt_exp.report                          # one Markdown report from both
```

## Layout

```
cmt_exp/
  common/designs.py     the topology families; the design set both stacks read
  common/statistics.py  variance estimators with the shot/trajectory noise floor subtracted
  common/io.py          provenance-stamped result files

  cuda/backends.py      lightning.gpu (cuStateVec) / lightning.kokkos / Torch-CUDA default.mixed
  cuda/circuits.py      the ansatz as statevector, density-matrix and Pauli-trajectory QNodes
  cuda/gradients.py     gradient sampling and the variance estimators
  cuda/validate.py      G5  adjoint vs parameter shift, trajectory vs density matrix, GPU vs CPU
  cuda/bench.py         G0  seconds per gradient, per device and per width
  cuda/exp_offcone.py   G1  off-cone gradients are exactly zero
  cuda/exp_variance.py  G2  variance vs noise under three noise-budget protocols
  cuda/exp_scaling.py   G3  variance against the number of qubits
  cuda/exp_training.py  G4  end-to-end training under an identical budget
  cuda/run_all.py       the whole suite

  iqm/backend.py        IQM Resonance / Cocos, IQM fake backends, Aer; calibration read-out
  iqm/design.py         design the topology inside the coupling map
  iqm/embedding.py      subgraph placement, and the cone recomputed from the compiled circuit
  iqm/circuits.py       parametric Qiskit ansatz, compiled once and bound many times
  iqm/estimators.py     counts to expectation values, error bars, readout mitigation, twirling
  iqm/session.py        one place where a hardware run is set up
  iqm/exp_device.py     H0  device, layout, compiled circuits, readout calibration
  iqm/exp_offcone.py    H1  off-cone gradients against their shot-noise error bars
  iqm/exp_variance.py   H2  measured gradient variance, shot floor subtracted
  iqm/exp_training.py   H3  SPSA training on the device
  iqm/exp_crosscheck.py H4  device against the exact simulator
  iqm/run_all.py        the whole suite, with --dry-run costing

  report.py             both sets of JSON -> one Markdown report
  selftest.py           smoke test of everything above
```

Each module is also a CLI: `python -m cmt_exp.cuda.exp_variance --help`.

## Relation to the rest of the project

The circuit, the topology extractor and the estimators are the ones in `pennylane_cmt/`, which
this package imports rather than re-implements; what is added here is the GPU execution paths, the
hardware execution path, the device-native design rule, the compiled-circuit cone check, and the
subtraction of the sampling noise floor from every reported variance.

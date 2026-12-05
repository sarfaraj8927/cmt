"""CMT-QNN experiments on the NVIDIA CUDA stack.

Modules
-------
``backends``   device discovery and selection (``lightning.gpu`` / cuQuantum, ``lightning.kokkos``,
               Torch-CUDA ``default.mixed``), with an explicit CPU fallback;
``circuits``   the CMT ansatz as statevector, density-matrix and Pauli-trajectory QNodes;
``gradients``  gradient sampling and the variance estimators built on it;
``exp_offcone``, ``exp_variance``, ``exp_scaling``, ``exp_training``, ``bench``  the experiments;
``run_all``    runs all of them and writes ``results/cuda/``.

Every module is a CLI: ``python -m cmt_exp.cuda.exp_variance --help``.
"""

__all__ = [
    "backends",
    "bench",
    "circuits",
    "exp_offcone",
    "exp_scaling",
    "exp_training",
    "exp_variance",
    "gradients",
    "run_all",
]

"""Runnable experiment suites for the CMT-QNN causal-cone results.

Two execution stacks are provided, over the *same* topologies, the same ansatz and the same
estimators, so that the simulated and the measured numbers are directly comparable:

``cmt_exp.cuda``
    NVIDIA CUDA stack: PennyLane ``lightning.gpu`` (cuQuantum / cuStateVec), ``lightning.kokkos``,
    and GPU-backed ``default.mixed`` density-matrix simulation through the Torch interface, with
    a CPU fallback so every script also runs without a GPU.

``cmt_exp.iqm``
    Real IQM hardware through ``iqm-client[qiskit]`` (IQM Resonance or an on-premises Cocos
    server), with the IQM fake backends and Qiskit Aer as offline stand-ins that exercise exactly
    the same code path.

``cmt_exp.common``
    The topology designs, the provenance-stamped result writer and the estimators that both
    stacks share.

Entry points::

    python -m cmt_exp.common.designs --n 8 --layers 4          # build/inspect the topologies
    python -m cmt_exp.cuda.run_all --quick                     # whole GPU suite
    python -m cmt_exp.iqm.run_all --backend fake:adonis --quick # whole hardware suite, offline
    python -m cmt_exp.selftest                                 # dependency-light smoke test

See ``EXPERIMENTS.md`` in the project root for installation, shot budgets and the mapping from
each experiment to the statement it tests.
"""

__all__ = ["common", "cuda", "iqm"]

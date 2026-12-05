"""CMT-QNN experiments on IQM quantum computers.

Modules
-------
``backend``     resolve a backend string to an IQM device, an IQM fake backend or Aer;
``embedding``   place the designed topology on the chip so that compilation adds no SWAPs, and
                check the causal cone in the *compiled* circuit rather than the intended one;
``circuits``    the CMT ansatz as a parametric Qiskit circuit, and its parameter-shift circuits;
``estimators``  expectation values, shot-noise error bars and tensored readout-error mitigation;
``exp_device``, ``exp_offcone``, ``exp_variance``, ``exp_training``  the experiments;
``run_all``     runs all of them and writes ``results/iqm/``.

Every experiment runs unchanged against ``--backend fake:adonis`` (no credentials, no queue), so
the code path used on hardware can be rehearsed and cost-estimated offline.  Add ``--dry-run`` to
print the shot budget and the compiled circuits without submitting anything.
"""

__all__ = [
    "backend",
    "circuits",
    "embedding",
    "estimators",
    "exp_device",
    "exp_offcone",
    "exp_training",
    "exp_variance",
    "run_all",
]

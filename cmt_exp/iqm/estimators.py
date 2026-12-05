"""Submitting circuits and turning counts into expectation values with honest error bars.

What this module is careful about:

* **Error bars.**  Every expectation value comes back with the multinomial standard error
  ``sqrt((1 - <Z>^2)/N)``.  A gradient measured on hardware without an error bar cannot be
  compared with zero, and "the off-cone gradient is zero" is exactly a comparison with zero.
* **Readout error.**  Measured qubits are calibrated with a ``|0...0>`` and a ``|1...1>`` circuit,
  and the measured distribution is corrected by inverting the tensored confusion matrix.  The
  factorisation assumption is recorded in the results; the correction inflates the error bar by
  ``1 / prod_i (1 - e01_i - e10_i)``, which is propagated.
* **Readout asymmetry.**  With ``twirl=True`` each circuit is submitted twice, once with an ``X``
  inserted before the measurement on each measured qubit and the corresponding bit flipped back in
  post-processing.  The average has a symmetric readout error, which removes the bias that a
  ``P(1|0) != P(0|1)`` device puts on ``<Z>``.  It costs a second circuit, so it is off by default
  and on for the off-cone test, where the quantity of interest is a small number.
* **Cost.**  The runner counts circuits and shots and can be asked for the budget without
  submitting anything (``dry_run=True``), which is how a hardware session should be planned.
"""

from __future__ import annotations

import math
from dataclasses import dataclass, field
from typing import Any, Dict, Iterable, List, Optional, Sequence, Tuple

import numpy as np
from qiskit import ClassicalRegister, QuantumCircuit, transpile

from .backend import BackendHandle

__all__ = ["Estimate", "ReadoutCalibration", "Runner", "counts_to_probs", "expval_from_probs"]


# ----------------------------------------------------------------------------------------------
# Counts -> expectation values
# ----------------------------------------------------------------------------------------------

def counts_to_probs(counts: Dict[str, int], n_bits: int) -> np.ndarray:
    """Distribution over the ``2^n_bits`` outcomes, indexed by the integer the bitstring encodes.

    Qiskit writes clbit 0 as the rightmost character, so ``int(key, 2)`` is the right index.
    """
    probs = np.zeros(2 ** n_bits, dtype=float)
    total = 0
    for key, count in counts.items():
        clean = key.replace(" ", "")
        probs[int(clean, 2)] += count
        total += count
    if total == 0:
        raise ValueError("empty counts")
    return probs / total


def expval_from_probs(probs: np.ndarray, positions: Sequence[int]) -> float:
    """``<prod_{i in positions} Z_i>`` from the outcome distribution over the measured clbits."""
    idx = np.arange(probs.size)
    parity = np.zeros(probs.size, dtype=int)
    for pos in positions:
        parity ^= (idx >> int(pos)) & 1
    return float(np.sum(np.where(parity == 0, probs, -probs)))


@dataclass
class Estimate:
    """One measured expectation value."""

    value: float
    stderr: float
    shots: int
    raw_value: Optional[float] = None
    mitigated: bool = False
    twirled: bool = False

    def to_dict(self) -> Dict[str, Any]:
        return {
            "value": self.value,
            "stderr": self.stderr,
            "shots": self.shots,
            "raw_value": self.raw_value,
            "mitigated": self.mitigated,
            "twirled": self.twirled,
        }


# ----------------------------------------------------------------------------------------------
# Readout calibration
# ----------------------------------------------------------------------------------------------

@dataclass
class ReadoutCalibration:
    """Per-qubit readout errors and the tensored inverse built from them."""

    qubits: List[int]
    e01: List[float]        # P(read 1 | prepared 0)
    e10: List[float]        # P(read 0 | prepared 1)
    shots: int

    @property
    def contrast(self) -> float:
        out = 1.0
        for a, b in zip(self.e01, self.e10):
            out *= max(1.0 - a - b, 1e-6)
        return out

    @property
    def usable(self) -> bool:
        """A calibration with no contrast cannot be inverted; the run then goes unmitigated."""
        return all(1.0 - a - b > 0.05 for a, b in zip(self.e01, self.e10))

    def inverse(self) -> np.ndarray:
        mat = np.array([[1.0]])
        for a, b in zip(self.e01, self.e10):
            single = np.array([[1.0 - a, b], [a, 1.0 - b]])
            if abs(np.linalg.det(single)) < 1e-6:
                single = np.eye(2)
            mat = np.kron(np.linalg.inv(single), mat)
        return mat

    def correct(self, probs: np.ndarray) -> np.ndarray:
        if not self.usable:
            return probs
        corrected = self.inverse() @ probs
        corrected = np.clip(corrected, 0.0, None)
        total = corrected.sum()
        return corrected / total if total > 0 else probs

    def to_dict(self) -> Dict[str, Any]:
        return {
            "qubits": list(self.qubits),
            "p1_given_0": list(self.e01),
            "p0_given_1": list(self.e10),
            "shots_per_calibration_circuit": self.shots,
            "contrast": self.contrast,
            "usable": self.usable,
            "assumption": "readout errors factorise over qubits",
        }


# ----------------------------------------------------------------------------------------------
# Runner
# ----------------------------------------------------------------------------------------------

@dataclass
class Runner:
    """Submits circuits, tracks the budget, and returns expectation values."""

    handle: BackendHandle
    shots: int = 4096
    max_batch: int = 100
    mitigate: bool = False
    twirl: bool = False
    dry_run: bool = False
    calibration: Optional[ReadoutCalibration] = None
    submitted_circuits: int = 0
    submitted_shots: int = 0
    jobs: List[str] = field(default_factory=list)

    # -- low level ------------------------------------------------------------------------
    def run(self, circuits: Sequence[QuantumCircuit], shots: Optional[int] = None
            ) -> List[Dict[str, int]]:
        """Execute circuits in batches, returning one counts dictionary per circuit."""
        shots = int(shots or self.shots)
        out: List[Dict[str, int]] = []
        batch = self.max_batch or len(circuits)
        for start in range(0, len(circuits), batch):
            chunk = list(circuits[start:start + batch])
            self.submitted_circuits += len(chunk)
            self.submitted_shots += len(chunk) * shots
            if self.dry_run:
                out.extend({"0": shots} for _ in chunk)
                continue
            job = self.handle.backend.run(chunk, shots=shots)
            job_id = getattr(job, "job_id", None)
            self.jobs.append(str(job_id() if callable(job_id) else job_id))
            result = job.result()
            counts = result.get_counts()
            if isinstance(counts, dict):
                counts = [counts]
            out.extend(counts)
        return out

    # -- calibration ----------------------------------------------------------------------
    def calibrate_readout(self, physical_qubits: Sequence[int], shots: Optional[int] = None
                          ) -> ReadoutCalibration:
        from .circuits import readout_calibration_circuits

        shots = int(shots or self.shots)
        if self.dry_run:
            # nothing is submitted, so there is nothing to calibrate against: assume ideal
            # readout, which keeps the budget accounting honest and the mitigation a no-op
            k = len(physical_qubits)
            self.calibration = ReadoutCalibration(
                [int(q) for q in physical_qubits], [0.0] * k, [0.0] * k, shots)
            return self.calibration
        circuits = readout_calibration_circuits(self.handle, physical_qubits)
        counts = self.run(circuits, shots=shots)
        k = len(physical_qubits)
        p0 = counts_to_probs(counts[0], k)
        p1 = counts_to_probs(counts[1], k)
        idx = np.arange(2 ** k)
        e01, e10 = [], []
        for i in range(k):
            bit = (idx >> i) & 1
            e01.append(float(np.sum(p0[bit == 1])))   # prepared 0, read 1
            e10.append(float(np.sum(p1[bit == 0])))   # prepared 1, read 0
        self.calibration = ReadoutCalibration(list(int(q) for q in physical_qubits),
                                              e01, e10, shots)
        return self.calibration

    # -- expectation values ---------------------------------------------------------------
    def expvals(
        self,
        circuits: Sequence[QuantumCircuit],
        *,
        n_measured: int,
        positions: Sequence[int] = (0,),
        measured_physical: Optional[Sequence[int]] = None,
        shots: Optional[int] = None,
    ) -> List[Estimate]:
        """Expectation value of ``prod_{i in positions} Z`` for each circuit."""
        shots = int(shots or self.shots)
        if self.twirl:
            if measured_physical is None:
                raise ValueError("twirling needs the physical qubits that are measured")
            variants = [self._twirled(c, measured_physical) for c in circuits]
            counts_a = self.run(list(circuits), shots=shots // 2)
            counts_b = self.run(variants, shots=shots // 2)
            estimates = []
            for ca, cb in zip(counts_a, counts_b):
                pa = counts_to_probs(ca, n_measured)
                pb = self._flip(counts_to_probs(cb, n_measured), n_measured)
                probs = 0.5 * (pa + pb)
                estimates.append(self._finish(probs, positions, shots, twirled=True))
            return estimates

        counts = self.run(list(circuits), shots=shots)
        return [self._finish(counts_to_probs(c, n_measured), positions, shots) for c in counts]

    def _finish(self, probs: np.ndarray, positions: Sequence[int], shots: int,
                twirled: bool = False) -> Estimate:
        raw = expval_from_probs(probs, positions)
        value, inflate = raw, 1.0
        if self.mitigate and self.calibration is not None and self.calibration.usable:
            value = expval_from_probs(self.calibration.correct(probs), positions)
            inflate = 1.0 / max(self.calibration.contrast, 1e-6)
        stderr = math.sqrt(max(0.0, 1.0 - raw ** 2) / shots) * inflate
        return Estimate(value=value, stderr=stderr, shots=shots, raw_value=raw,
                        mitigated=bool(self.mitigate and self.calibration is not None
                                       and self.calibration.usable),
                        twirled=twirled)

    # -- twirling -------------------------------------------------------------------------
    def _twirled(self, circuit: QuantumCircuit, measured_physical: Sequence[int]
                 ) -> QuantumCircuit:
        """Same circuit with an ``X`` before every measurement; bits are flipped back later."""
        stripped = circuit.remove_final_measurements(inplace=False)
        qc = QuantumCircuit(stripped.num_qubits, name="twirl")
        qc.compose(stripped, inplace=True)
        for q in measured_physical:
            qc.x(int(q))
        creg = ClassicalRegister(len(measured_physical), "c")
        qc.add_register(creg)
        qc.barrier()
        for i, q in enumerate(measured_physical):
            qc.measure(int(q), creg[i])
        return transpile(qc, backend=self.handle.backend, optimization_level=1,
                         initial_layout=list(range(self.handle.n_qubits)))

    @staticmethod
    def _flip(probs: np.ndarray, n_bits: int) -> np.ndarray:
        """Undo the classical effect of the twirl: every measured bit is inverted."""
        mask = 2 ** n_bits - 1
        out = np.zeros_like(probs)
        for i, p in enumerate(probs):
            out[i ^ mask] = p
        return out

    # -- budget ---------------------------------------------------------------------------
    def budget(self) -> Dict[str, Any]:
        return {
            "circuits_submitted": self.submitted_circuits,
            "shots_submitted": self.submitted_shots,
            "shots_per_circuit": self.shots,
            "max_batch": self.max_batch,
            "backend": self.handle.name,
            "dry_run": self.dry_run,
            "jobs": list(self.jobs),
            "readout_calibration": self.calibration.to_dict() if self.calibration else None,
        }


def parameter_shift_gradient(plus: Estimate, minus: Estimate) -> Dict[str, float]:
    """Gradient and its shot-noise error bar from the two shifted expectation values."""
    value = 0.5 * (plus.value - minus.value)
    stderr = 0.5 * math.sqrt(plus.stderr ** 2 + minus.stderr ** 2)
    return {
        "gradient": value,
        "stderr": stderr,
        "z_score": value / stderr if stderr > 0 else float("inf"),
        "plus": plus.value,
        "minus": minus.value,
        "shots": plus.shots + minus.shots,
    }

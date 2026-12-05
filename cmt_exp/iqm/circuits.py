"""The CMT ansatz as a parametric Qiskit circuit, compiled once for the device.

The circuit is the one the rest of the project simulates: ``RY`` angle encoding, then ``n_layers``
repetitions of ``CZ`` on every edge of the topology followed by ``RX, RY, RZ`` on every qubit.  No
noise is inserted — on hardware the noise is the hardware.

Two implementation choices matter for the cost and for the validity of the run.

* **Compile once, bind many.**  The rotation angles are a ``ParameterVector``, so the circuit is
  transpiled a single time and each of the thousands of parameter settings is obtained by binding
  values into the *already compiled* circuit.  Every shot in a sweep therefore executes the same
  gate sequence, on the same physical qubits, in the same order: the comparison between parameter
  draws, and between topologies, is not confounded by the transpiler making different choices.
* **Fixed layout, no routing.**  The layout comes from the subgraph embedding, and the compiled
  circuit is checked for SWAPs and for added edges before anything is submitted.

The parameter-shift rule is exact for these generators: every parameter enters as
``exp(-i theta P / 2)`` with ``P`` a Pauli, so

    d<O>/d theta = [ <O>(theta + pi/2) - <O>(theta - pi/2) ] / 2 ,

which is what the gradient experiments submit.  Two circuits per parameter, no finite differences,
no simulator in the loop.
"""

from __future__ import annotations

import math
from dataclasses import dataclass, field
from typing import Any, Dict, List, Optional, Sequence, Tuple

import numpy as np
from qiskit import ClassicalRegister, QuantumCircuit, transpile
from qiskit.circuit import ParameterVector

from .backend import BackendHandle
from .embedding import cone_check, find_embedding

__all__ = [
    "CompiledAnsatz",
    "build_ansatz",
    "compile_ansatz",
    "bind",
    "shifted",
    "readout_calibration_circuits",
    "n_parameters",
    "parameter_wire",
]

Edge = Tuple[int, int]


def n_parameters(n_qubits: int, n_layers: int) -> int:
    return 3 * n_qubits * n_layers


def parameter_index(layer: int, qubit: int, axis: int, n_qubits: int) -> int:
    return 3 * (layer * n_qubits + qubit) + axis


def parameter_wire(index: int, n_qubits: int) -> int:
    """Logical qubit the ``index``-th parameter acts on (same flattening as the simulators)."""
    return (index // 3) % n_qubits


def build_ansatz(
    n_qubits: int,
    edges: Sequence[Edge],
    n_layers: int,
    x: Optional[Sequence[float]] = None,
    measured: Sequence[int] = (0,),
    name: str = "cmt",
) -> Tuple[QuantumCircuit, ParameterVector, Optional[ParameterVector]]:
    """Logical parametric circuit on ``n_qubits`` wires, measuring ``measured`` into clbits.

    ``x`` fixes the encoding angles at compile time.  Passing ``None`` leaves them as a second
    ``ParameterVector``, which is what the training run needs: one compiled circuit serves every
    image in the batch, so the whole epoch executes the same gate sequence on the same qubits.
    """
    theta = ParameterVector("th", n_parameters(n_qubits, n_layers))
    inputs = ParameterVector("x", n_qubits) if x is None else None
    qc = QuantumCircuit(n_qubits, name=name)
    for q in range(n_qubits):
        qc.ry(inputs[q] if inputs is not None else float(x[q]), q)
    for layer in range(n_layers):
        for (a, b) in edges:
            qc.cz(int(a), int(b))
        for q in range(n_qubits):
            qc.rx(theta[parameter_index(layer, q, 0, n_qubits)], q)
            qc.ry(theta[parameter_index(layer, q, 1, n_qubits)], q)
            qc.rz(theta[parameter_index(layer, q, 2, n_qubits)], q)
    creg = ClassicalRegister(len(measured), "c")
    qc.add_register(creg)
    qc.barrier()
    for i, q in enumerate(measured):
        qc.measure(int(q), creg[i])
    return qc, theta, inputs


@dataclass
class CompiledAnsatz:
    """A device-ready parametric circuit plus everything needed to interpret its counts."""

    circuit: QuantumCircuit
    parameters: ParameterVector
    input_parameters: Optional[ParameterVector]
    n_logical: int
    n_layers: int
    edges: List[Edge]
    layout: List[int]
    measured_logical: List[int]
    measured_physical: List[int]
    cone: Dict[str, Any]
    depth: int
    metadata: Dict[str, Any] = field(default_factory=dict)

    @property
    def n_parameters(self) -> int:
        return len(self.parameters)

    def summary(self) -> Dict[str, Any]:
        ops = {k: int(v) for k, v in self.circuit.count_ops().items()}
        return {
            "n_logical": self.n_logical,
            "n_layers": self.n_layers,
            "edges": [list(e) for e in self.edges],
            "layout": list(self.layout),
            "measured_logical": list(self.measured_logical),
            "measured_physical": list(self.measured_physical),
            "compiled_depth": self.circuit.depth(),
            "compiled_ops": ops,
            "n_parameters": self.n_parameters,
            "cone": self.cone,
            **self.metadata,
        }


def compile_ansatz(
    handle: BackendHandle,
    n_qubits: int,
    edges: Sequence[Edge],
    n_layers: int,
    x: Optional[Sequence[float]] = None,
    *,
    measured: Sequence[int] = (0,),
    depth: Optional[int] = None,
    layout: Optional[Sequence[int]] = None,
    optimization_level: int = 1,
    cz_error: Optional[Dict[Edge, float]] = None,
    readout_error: Optional[Dict[int, float]] = None,
    allow_routing: bool = False,
    seed_transpiler: int = 0,
) -> CompiledAnsatz:
    """Embed, transpile once, and verify the executed cone.

    Raises when the topology does not embed and ``allow_routing`` is false: silently letting the
    transpiler route would produce a circuit whose cone is not the designed one.
    """
    edges = [tuple(int(a) for a in e) for e in edges]
    depth = n_layers if depth is None else depth

    if layout is None:
        layout = find_embedding(
            n_qubits, edges, handle.coupling, handle.n_qubits,
            readout=measured, cz_error=cz_error, readout_error=readout_error,
        )
    if layout is None:
        if not allow_routing:
            raise RuntimeError(
                f"the topology {edges} does not embed in the coupling map of {handle.name} "
                f"({handle.n_qubits} qubits); routing would change the executed interaction graph "
                f"and with it the causal cone.  Re-run with allow_routing=True only if you intend "
                f"to re-derive the cone from the compiled circuit."
            )
        layout = list(range(n_qubits))

    qc, params, inputs = build_ansatz(n_qubits, edges, n_layers, x, measured)
    compiled = transpile(
        qc,
        backend=handle.backend,
        initial_layout=list(layout),
        optimization_level=optimization_level,
        seed_transpiler=seed_transpiler,
    )
    measured_physical = [int(layout[int(q)]) for q in measured]
    intended = len(_logical_ball(n_qubits, edges, measured, depth))
    info = cone_check(
        compiled,
        physical_readout=measured_physical,
        depth=depth,
        intended_cone_size=intended,
        layout=list(layout),
        logical_edges=edges,
    )
    return CompiledAnsatz(
        circuit=compiled,
        parameters=params,
        input_parameters=inputs,
        n_logical=n_qubits,
        n_layers=n_layers,
        edges=list(edges),
        layout=[int(q) for q in layout],
        measured_logical=[int(q) for q in measured],
        measured_physical=measured_physical,
        cone=info,
        depth=depth,
        metadata={"backend": handle.name, "optimization_level": optimization_level},
    )


def _logical_ball(n_qubits: int, edges: Sequence[Edge], support: Sequence[int], radius: int):
    from .embedding import ball

    return ball(edges, support, radius)


def bind(compiled: CompiledAnsatz, theta: Sequence[float],
         x: Optional[Sequence[float]] = None) -> QuantumCircuit:
    """Bind the rotation angles — and, when the circuit was compiled for it, the input angles."""
    values = np.asarray(theta, dtype=float).reshape(-1)
    if values.size != compiled.n_parameters:
        raise ValueError(f"expected {compiled.n_parameters} parameters, got {values.size}")
    assignment = {p: float(v) for p, v in zip(compiled.parameters, values)}
    if compiled.input_parameters is not None:
        if x is None:
            raise ValueError("this circuit has free input parameters; pass x")
        xv = np.asarray(x, dtype=float).reshape(-1)
        if xv.size != len(compiled.input_parameters):
            raise ValueError(f"expected {len(compiled.input_parameters)} inputs, got {xv.size}")
        assignment.update({p: float(v) for p, v in zip(compiled.input_parameters, xv)})
    elif x is not None:
        raise ValueError("this circuit was compiled with fixed encoding angles")
    return compiled.circuit.assign_parameters(assignment)


def shifted(theta: Sequence[float], index: int, shift: float = math.pi / 2
            ) -> Tuple[np.ndarray, np.ndarray]:
    """The two parameter vectors of the parameter-shift rule for parameter ``index``."""
    base = np.asarray(theta, dtype=float).reshape(-1).copy()
    plus, minus = base.copy(), base.copy()
    plus[index] += shift
    minus[index] -= shift
    return plus, minus


def readout_calibration_circuits(
    handle: BackendHandle, physical_qubits: Sequence[int], optimization_level: int = 1
) -> List[QuantumCircuit]:
    """Two circuits preparing ``|0...0>`` and ``|1...1>`` on the measured qubits.

    They give the per-qubit readout error rates ``P(1|0)`` and ``P(0|1)`` under the assumption
    that readout errors factorise over qubits, which is the assumption the tensored mitigation in
    :mod:`cmt_exp.iqm.estimators` inverts.  The assumption is not free, and the run records it.
    """
    circuits: List[QuantumCircuit] = []
    width = max(int(q) for q in physical_qubits) + 1
    for state in (0, 1):
        qc = QuantumCircuit(handle.n_qubits, len(physical_qubits), name=f"cal{state}")
        if state:
            for q in physical_qubits:
                qc.x(int(q))
        qc.barrier()
        for i, q in enumerate(physical_qubits):
            qc.measure(int(q), i)
        circuits.append(transpile(qc, backend=handle.backend,
                                  optimization_level=optimization_level,
                                  initial_layout=list(range(handle.n_qubits))))
    del width
    return circuits

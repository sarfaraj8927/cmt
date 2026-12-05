"""The CMT ansatz as GPU-ready QNodes, in the three simulation modes.

The circuit is exactly the one the rest of the project measures and the formal development is
about, so that the GPU numbers can be compared with the CPU numbers and with hardware:

* angle encoding ``RY(x_q)`` on every qubit;
* ``n_layers`` repetitions of: ``CZ`` on every edge of the topology, then ``RX, RY, RZ`` with
  independent parameters on every qubit;
* depolarising noise of strength ``p`` after each ``CZ`` end and after each rotation block, i.e.
  ``L * (2|E| + n)`` channels — the accounting of ``pennylane_cmt.ansatz``;
* optional padding channels, so two topologies with different edge counts can be run under the
  *same* noise budget, either globally or restricted to the causal cone.  Without that control a
  measured variance gap between a sparse and a dense circuit is a gate-count effect and says
  nothing about the algebra.

Three modes:

``statevector``  noiseless, adjoint gradients on ``lightning.gpu``;
``density``      exact channels on ``default.mixed``, backpropagation through the density matrix,
                 optionally with Torch CUDA tensors;
``trajectory``   the depolarising channel unravelled into Pauli errors on a statevector device:
                 with probability ``1 - p`` nothing, otherwise one of ``X, Y, Z`` uniformly.  The
                 realisation is passed in as data, not as a parameter, so the gradient of one
                 trajectory is the trajectory of the gradient and the average over realisations is
                 an unbiased estimate of the gradient of the noisy expectation value.
"""

from __future__ import annotations

from typing import Any, Callable, Dict, List, Optional, Sequence, Tuple

import numpy as np
import pennylane as qml

from .backends import Backend

__all__ = [
    "noise_sites",
    "sample_errors",
    "observable",
    "make_node",
    "make_params",
    "encode_input",
    "param_shape",
    "parameter_wire",
]

Edge = Tuple[int, int]


# ----------------------------------------------------------------------------------------------
# Structure
# ----------------------------------------------------------------------------------------------

def param_shape(n_qubits: int, n_layers: int) -> Tuple[int, int, int]:
    return (n_layers, n_qubits, 3)


def parameter_wire(index: int, n_qubits: int) -> int:
    """Wire acted on by the ``index``-th parameter of the flattened ``(L, n, 3)`` array."""
    return (index // 3) % n_qubits


def noise_sites(n_qubits: int, edges: Sequence[Edge], n_layers: int, pad_channels: int = 0) -> int:
    """``L * (2|E| + n + pad)``: the number of depolarising channels in the circuit."""
    return n_layers * (2 * len(edges) + n_qubits + pad_channels)


def sample_errors(rng: np.random.Generator, n_sites: int, p: float) -> np.ndarray:
    """One Pauli-error realisation: ``0`` identity, ``1, 2, 3`` for ``X, Y, Z``."""
    if not 0.0 <= p <= 1.0:
        raise ValueError("p must lie in [0, 1]")
    u = rng.random(n_sites)
    which = rng.integers(1, 4, size=n_sites)
    return np.where(u < p, which, 0).astype(np.int64)


def observable(name: str, n_qubits: int):
    """The measured observable.  ``z0`` is the readout of the paper; ``zlast``/``z0z1`` are used
    to check that the cone certificate is observable-specific, and ``all_z`` feeds the classifier
    head in the training experiment."""
    if name == "z0":
        return qml.PauliZ(0)
    if name == "zlast":
        return qml.PauliZ(n_qubits - 1)
    if name == "z0z1":
        return qml.PauliZ(0) @ qml.PauliZ(1)
    if name == "zsum":
        return qml.sum(*[qml.PauliZ(q) for q in range(n_qubits)])
    raise ValueError(f"unknown observable {name!r}")


def observable_support(name: str, n_qubits: int) -> List[int]:
    return {
        "z0": [0],
        "zlast": [n_qubits - 1],
        "z0z1": [0, 1],
        "zsum": list(range(n_qubits)),
        "all_z": list(range(n_qubits)),
    }[name]


# ----------------------------------------------------------------------------------------------
# Circuit body
# ----------------------------------------------------------------------------------------------

def _apply_pauli(code: int, wire: int) -> None:
    if code == 1:
        qml.PauliX(wires=wire)
    elif code == 2:
        qml.PauliY(wires=wire)
    elif code == 3:
        qml.PauliZ(wires=wire)


def _body(
    theta,
    x,
    n_qubits: int,
    edges: Sequence[Edge],
    n_layers: int,
    *,
    noise: float = 0.0,
    errs=None,
    pad_channels: int = 0,
    pad_wires: Sequence[int] = (),
) -> None:
    for q in range(n_qubits):
        qml.RY(x[..., q], wires=q)
    pad_targets = list(pad_wires) if len(pad_wires) else list(range(n_qubits))
    k = 0
    for layer in range(n_layers):
        for (j, l) in edges:
            qml.CZ(wires=[j, l])
            if errs is not None:
                _apply_pauli(int(errs[k]), j); k += 1
                _apply_pauli(int(errs[k]), l); k += 1
            elif noise > 0:
                qml.DepolarizingChannel(noise, wires=j)
                qml.DepolarizingChannel(noise, wires=l)
        for q in range(n_qubits):
            qml.RX(theta[layer, q, 0], wires=q)
            qml.RY(theta[layer, q, 1], wires=q)
            qml.RZ(theta[layer, q, 2], wires=q)
            if errs is not None:
                _apply_pauli(int(errs[k]), q); k += 1
            elif noise > 0:
                qml.DepolarizingChannel(noise, wires=q)
        for i in range(pad_channels):
            w = pad_targets[i % len(pad_targets)]
            if errs is not None:
                _apply_pauli(int(errs[k]), w); k += 1
            elif noise > 0:
                qml.DepolarizingChannel(noise, wires=w)


# ----------------------------------------------------------------------------------------------
# Nodes
# ----------------------------------------------------------------------------------------------

def make_node(
    backend: Backend,
    n_qubits: int,
    edges: Sequence[Edge],
    n_layers: int,
    *,
    obs: str = "z0",
    noise: float = 0.0,
    pad_channels: int = 0,
    pad_wires: Sequence[int] = (),
    shots: Optional[int] = None,
    diff_method: Optional[str] = None,
) -> Callable:
    """Build the QNode for ``backend.mode``.

    ``statevector``   ``node(theta, x)``            (``noise`` must be 0)
    ``density``       ``node(theta, x)``            (channels of strength ``noise``)
    ``trajectory``    ``node(theta, x, errs)``      (``errs`` from :func:`sample_errors`)
    """
    mode = backend.mode
    dev = backend.device(n_qubits, shots=shots)
    dm = diff_method or backend.diff_method
    if shots is not None and dm == "adjoint":
        dm = "parameter-shift"
    interface = backend.interface

    if mode == "density":
        ob = observable(obs, n_qubits) if obs != "all_z" else None

        @qml.qnode(dev, diff_method=dm, interface=interface)
        def density_node(theta, x):
            _body(theta, x, n_qubits, edges, n_layers, noise=noise,
                  pad_channels=pad_channels, pad_wires=pad_wires)
            if ob is None:
                return [qml.expval(qml.PauliZ(q)) for q in range(n_qubits)]
            return qml.expval(ob)

        return density_node

    if mode == "statevector":
        if noise:
            raise ValueError("statevector mode is noiseless; use mode 'density' or 'trajectory'")
        ob = observable(obs, n_qubits) if obs != "all_z" else None

        @qml.qnode(dev, diff_method=dm, interface=interface)
        def sv_node(theta, x):
            _body(theta, x, n_qubits, edges, n_layers)
            if ob is None:
                return [qml.expval(qml.PauliZ(q)) for q in range(n_qubits)]
            return qml.expval(ob)

        return sv_node

    if mode == "trajectory":
        ob = observable(obs, n_qubits) if obs != "all_z" else None

        @qml.qnode(dev, diff_method=dm, interface=interface)
        def traj_node(theta, x, errs):
            _body(theta, x, n_qubits, edges, n_layers, errs=errs,
                  pad_channels=pad_channels, pad_wires=pad_wires)
            if ob is None:
                return [qml.expval(qml.PauliZ(q)) for q in range(n_qubits)]
            return qml.expval(ob)

        return traj_node

    raise ValueError(f"unknown mode {mode!r}")


# ----------------------------------------------------------------------------------------------
# Parameters and inputs, in the interface the backend wants
# ----------------------------------------------------------------------------------------------

def make_params(backend: Backend, n_qubits: int, n_layers: int, rng: np.random.Generator,
                requires_grad: bool = True):
    """Uniform parameter draw on ``[0, 2 pi)``, as an array of the backend's interface."""
    raw = rng.uniform(0.0, 2.0 * np.pi, size=param_shape(n_qubits, n_layers))
    return to_interface(backend, raw, requires_grad=requires_grad)


def encode_input(backend: Backend, x: np.ndarray):
    """Input features as a non-trainable array of the backend's interface."""
    return to_interface(backend, np.asarray(x, dtype=float), requires_grad=False)


def to_interface(backend: Backend, array: np.ndarray, requires_grad: bool = False):
    if backend.interface == "torch":
        import torch

        t = torch.tensor(np.asarray(array, dtype=float), dtype=torch.float64,
                         device=backend.torch_device or "cpu")
        if requires_grad:
            t.requires_grad_(True)
        return t
    from pennylane import numpy as pnp

    return pnp.array(np.asarray(array, dtype=float), requires_grad=requires_grad)


def to_numpy(value: Any) -> np.ndarray:
    """Interface-agnostic conversion back to NumPy (handles Torch CUDA tensors)."""
    if hasattr(value, "detach"):
        return value.detach().cpu().numpy()
    return np.asarray(value, dtype=float)


def circuit_summary(n_qubits: int, edges: Sequence[Edge], n_layers: int, obs: str,
                    noise: float, pad_channels: int) -> Dict[str, Any]:
    return {
        "n_qubits": n_qubits,
        "n_layers": n_layers,
        "n_edges": len(edges),
        "edges": [list(e) for e in edges],
        "observable": obs,
        "observable_support": observable_support(obs, n_qubits),
        "noise": noise,
        "pad_channels_per_layer": pad_channels,
        "n_parameters": int(np.prod(param_shape(n_qubits, n_layers))),
        "entangling_gates": n_layers * len(edges),
        "depolarising_sites": noise_sites(n_qubits, edges, n_layers, pad_channels),
    }

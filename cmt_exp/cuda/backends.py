"""Device discovery and selection for the CUDA stack.

Three simulation modes are used by the experiments, and they have different hardware paths:

``statevector``
    pure-state simulation of the ansatz.  Preference order
    ``lightning.gpu`` (PennyLane-Lightning-GPU, which calls NVIDIA cuStateVec from cuQuantum)
    -> ``lightning.kokkos`` (Kokkos with the CUDA backend)
    -> ``lightning.qubit`` (CPU, AVX)
    -> ``default.qubit``.
    Gradients use the adjoint method on the Lightning devices, which is the reason these
    experiments fit on a GPU at all: it costs O(1) statevectors regardless of the number of
    parameters, against 2P circuit evaluations for the parameter-shift rule.

``density``
    exact simulation of the depolarising channel.  PennyLane's ``default.mixed`` is the only
    density-matrix device in the stack; it is put on the GPU by running it through the Torch
    interface with CUDA tensors, so the 4^n-sized matrix and its backpropagation live in device
    memory.  Memory is the binding constraint: a complex128 density matrix costs 16 * 4^n bytes,
    i.e. 1 GiB at n = 13 and 16 GiB at n = 15, before autodiff intermediates.

``trajectory``
    Pauli-error unravelling of the depolarising channel on a *statevector* device: the noisy
    expectation value is recovered as an average over error realisations, each of which is a pure
    state, so the cost is 16 * 2^n bytes per trajectory and n = 24-30 is reachable on one card.
    This is the only mode in which the noisy experiments scale past ~13 qubits.

Nothing here requires a GPU: every function degrades to the best available CPU device and says so
in its report.  Pass ``--require-gpu`` to any experiment to turn a missing GPU into an error
instead, which is what a cluster job should do.
"""

from __future__ import annotations

import time
from dataclasses import dataclass, field
from typing import Any, Dict, List, Optional, Sequence

__all__ = [
    "Backend",
    "STATEVECTOR_PREFERENCE",
    "DENSITY_PREFERENCE",
    "available_devices",
    "cuda_report",
    "resolve_backend",
]

STATEVECTOR_PREFERENCE = ("lightning.gpu", "lightning.kokkos", "lightning.qubit", "default.qubit")
DENSITY_PREFERENCE = ("default.mixed",)

_GPU_DEVICES = {"lightning.gpu", "lightning.kokkos"}


@dataclass
class Backend:
    """A resolved simulation backend: which PennyLane device, which interface, on what hardware."""

    name: str
    mode: str                      # "statevector" | "density" | "trajectory"
    interface: str                 # "autograd" | "torch"
    diff_method: str               # "adjoint" | "backprop" | "parameter-shift"
    gpu: bool
    torch_device: Optional[str] = None
    notes: List[str] = field(default_factory=list)

    def device(self, wires: int, shots: Optional[int] = None):
        import pennylane as qml

        kwargs: Dict[str, Any] = {"wires": wires}
        if shots is not None:
            kwargs["shots"] = shots
        return qml.device(self.name, **kwargs)

    def to_dict(self) -> Dict[str, Any]:
        return {
            "device": self.name,
            "mode": self.mode,
            "interface": self.interface,
            "diff_method": self.diff_method,
            "gpu": self.gpu,
            "torch_device": self.torch_device,
            "notes": list(self.notes),
        }

    def __str__(self) -> str:  # pragma: no cover - cosmetic
        where = self.torch_device or ("GPU" if self.gpu else "CPU")
        return f"{self.name} [{self.mode}, {self.interface}, {self.diff_method}, {where}]"


def _probe(name: str, wires: int = 2) -> Dict[str, Any]:
    """Try to instantiate a device and run one circuit on it."""
    info: Dict[str, Any] = {"name": name, "available": False, "error": None, "seconds": None}
    try:
        import pennylane as qml
        from pennylane import numpy as pnp

        start = time.perf_counter()
        dev = qml.device(name, wires=wires)

        @qml.qnode(dev)
        def probe(x):
            qml.RY(x, wires=0)
            qml.CZ(wires=[0, 1])
            return qml.expval(qml.PauliZ(0))

        probe(pnp.array(0.3, requires_grad=False))
        info["available"] = True
        info["seconds"] = time.perf_counter() - start
    except Exception as exc:  # pragma: no cover - the point of the probe
        info["error"] = f"{type(exc).__name__}: {exc}"
    return info


def available_devices(candidates: Sequence[str] = STATEVECTOR_PREFERENCE + DENSITY_PREFERENCE
                      ) -> List[Dict[str, Any]]:
    """Probe each candidate device once and report which ones actually work here."""
    return [_probe(name) for name in candidates]


def torch_cuda() -> Dict[str, Any]:
    out: Dict[str, Any] = {"torch": False, "cuda": False, "devices": []}
    try:
        import torch
    except Exception:
        return out
    out["torch"] = True
    out["version"] = torch.__version__
    if torch.cuda.is_available():
        out["cuda"] = True
        out["cuda_version"] = torch.version.cuda
        out["devices"] = [torch.cuda.get_device_name(i) for i in range(torch.cuda.device_count())]
    return out


def cuda_report() -> Dict[str, Any]:
    """Full picture of the CUDA stack on this machine, for the results files and for triage."""
    from cmt_exp.common.io import environment_report

    env = environment_report()
    report = {
        "nvidia_smi": env.get("cuda"),
        "torch": torch_cuda(),
        "pennylane_devices": available_devices(),
        "versions": env.get("versions"),
    }
    report["gpu_usable"] = bool(
        report["torch"].get("cuda")
        or any(d["available"] and d["name"] in _GPU_DEVICES for d in report["pennylane_devices"])
    )
    return report


def resolve_backend(
    mode: str = "statevector",
    *,
    prefer: Optional[str] = None,
    require_gpu: bool = False,
    interface: Optional[str] = None,
    diff_method: Optional[str] = None,
) -> Backend:
    """Pick the fastest working backend for ``mode``.

    ``prefer`` pins a device name (``lightning.gpu``, ``default.mixed``, ...) and then a failure
    is an error rather than a silent downgrade; ``require_gpu`` makes any CPU fallback an error.
    """
    if mode in ("statevector", "trajectory"):
        order = (prefer,) if prefer else STATEVECTOR_PREFERENCE
        notes: List[str] = []
        for name in order:
            probe = _probe(name)
            if not probe["available"]:
                notes.append(f"{name}: {probe['error']}")
                continue
            gpu = name in _GPU_DEVICES
            if require_gpu and not gpu:
                notes.append(f"{name}: available but not a GPU device")
                continue
            dm = diff_method or ("adjoint" if name.startswith("lightning") else "backprop")
            return Backend(
                name=name,
                mode=mode,
                interface=interface or "autograd",
                diff_method=dm,
                gpu=gpu,
                notes=notes,
            )
        raise RuntimeError(
            "no usable statevector device"
            + (" with a GPU" if require_gpu else "")
            + "; tried:\n  " + "\n  ".join(notes)
        )

    if mode == "density":
        name = prefer or "default.mixed"
        probe = _probe(name)
        if not probe["available"]:
            raise RuntimeError(f"{name} unavailable: {probe['error']}")
        tc = torch_cuda()
        if tc.get("cuda"):
            return Backend(
                name=name,
                mode=mode,
                interface=interface or "torch",
                diff_method=diff_method or "backprop",
                gpu=True,
                torch_device="cuda",
                notes=[f"density matrix and its backpropagation on {tc['devices'][0]}"],
            )
        if require_gpu:
            raise RuntimeError(
                "density-matrix mode needs Torch with CUDA (pip install torch --index-url "
                "https://download.pytorch.org/whl/cu124); Torch reports: " + repr(tc)
            )
        return Backend(
            name=name,
            mode=mode,
            interface=interface or "autograd",
            diff_method=diff_method or "backprop",
            gpu=False,
            notes=["CPU density matrix: no CUDA-enabled Torch found"],
        )

    raise ValueError("mode must be 'statevector', 'density' or 'trajectory'")


def main(argv: Optional[Sequence[str]] = None) -> int:  # pragma: no cover - reporting only
    import argparse
    import json

    ap = argparse.ArgumentParser(description="Report the CUDA/PennyLane stack on this machine.")
    ap.add_argument("--json", action="store_true", help="machine-readable output")
    args = ap.parse_args(argv)

    rep = cuda_report()
    if args.json:
        print(json.dumps(rep, indent=2))
        return 0
    print("GPU usable:", rep["gpu_usable"])
    print("nvidia-smi:", rep["nvidia_smi"])
    print("torch:", rep["torch"])
    for dev in rep["pennylane_devices"]:
        status = "ok " if dev["available"] else "no "
        detail = f"{dev['seconds']:.3f}s" if dev["available"] else dev["error"]
        print(f"  {status} {dev['name']:<20} {detail}")
    for mode in ("statevector", "density"):
        try:
            print(f"resolved {mode}: {resolve_backend(mode)}")
        except Exception as exc:
            print(f"resolved {mode}: unavailable ({exc})")
    return 0


if __name__ == "__main__":  # pragma: no cover
    raise SystemExit(main())

"""Getting hold of a backend: real IQM hardware, an IQM fake backend, or Aer.

Backend strings
---------------
``fake:adonis`` / ``fake:apollo`` / ``fake:deneb`` / ``fake:aphrodite``
    IQM's own noisy simulators of the Adonis (5 qubits), Apollo (20), Deneb (star, 6) and
    Aphrodite chips.  They carry a calibration-derived error profile (T1, T2, gate and readout
    errors) and the real coupling map, so they exercise the whole pipeline — layout, native-gate
    compilation, shot statistics, readout error — without a queue or an account.
``aer`` / ``aer:gpu``
    Qiskit Aer, noiseless by default, as the shot-noise-only reference; ``aer:gpu`` puts the
    simulation on CUDA (needs ``qiskit-aer-gpu``).
``iqm:<name>``
    a real device through IQM Resonance or an on-premises Cocos server, e.g. ``iqm:garnet``.
    Authentication is by token: set ``IQM_TOKEN`` (Resonance API token) or ``IQM_TOKENS_FILE``.
    The server URL is taken from ``--url`` if given, else from ``IQM_SERVER_URL``, else the
    Resonance default ``https://cocos.resonance.meetiqm.com/<name>``.

Nothing in the experiment code branches on which of these it got, apart from recording it: the
same circuits, the same shot accounting, the same estimators.  That is deliberate — the fake
backend run is the rehearsal for the hardware run, and a discrepancy between them is a result
about the device, not about the code.
"""

from __future__ import annotations

import os
from dataclasses import dataclass, field
from typing import Any, Dict, List, Optional, Sequence, Tuple

__all__ = ["BackendHandle", "describe_backend", "error_maps", "resolve_backend"]

FAKE_BACKENDS = {
    "adonis": "IQMFakeAdonis",
    "apollo": "IQMFakeApollo",
    "deneb": "IQMFakeDeneb",
    "aphrodite": "IQMFakeAphrodite",
}

RESONANCE_DEFAULT = "https://cocos.resonance.meetiqm.com"

Edge = Tuple[int, int]


@dataclass
class BackendHandle:
    """A backend plus the facts the experiments need about it."""

    spec: str
    backend: Any
    kind: str                      # "hardware" | "fake" | "simulator"
    name: str
    n_qubits: int
    coupling: List[Tuple[int, int]]
    max_shots: Optional[int] = None
    max_circuits: Optional[int] = None
    metadata: Dict[str, Any] = field(default_factory=dict)

    @property
    def is_hardware(self) -> bool:
        return self.kind == "hardware"

    def to_dict(self) -> Dict[str, Any]:
        return {
            "spec": self.spec,
            "kind": self.kind,
            "name": self.name,
            "n_qubits": self.n_qubits,
            "coupling": [list(e) for e in self.coupling],
            "max_shots": self.max_shots,
            "max_circuits": self.max_circuits,
            "metadata": self.metadata,
        }


def _undirected(coupling) -> List[Tuple[int, int]]:
    edges = set()
    for pair in coupling:
        a, b = int(pair[0]), int(pair[1])
        edges.add((min(a, b), max(a, b)))
    return sorted(edges)


def resolve_backend(spec: str = "fake:adonis", *, url: Optional[str] = None,
                    token: Optional[str] = None, shots_limit: Optional[int] = None
                    ) -> BackendHandle:
    """Turn a backend string into a :class:`BackendHandle`."""
    spec = spec.strip()

    if spec.startswith("fake:"):
        key = spec.split(":", 1)[1].lower()
        if key not in FAKE_BACKENDS:
            raise ValueError(f"unknown fake backend {key!r}; known: {sorted(FAKE_BACKENDS)}")
        import iqm.qiskit_iqm as qiqm

        backend = getattr(qiqm, FAKE_BACKENDS[key])()
        profile = getattr(backend, "error_profile", None)
        return BackendHandle(
            spec=spec,
            backend=backend,
            kind="fake",
            name=getattr(backend, "name", key),
            n_qubits=backend.num_qubits,
            coupling=_undirected(backend.coupling_map),
            max_shots=shots_limit,
            max_circuits=getattr(backend, "max_circuits", None),
            metadata={"error_profile": _profile_to_dict(profile)},
        )

    if spec.startswith("aer"):
        from qiskit_aer import AerSimulator

        options: Dict[str, Any] = {}
        if spec.endswith(":gpu"):
            options["device"] = "GPU"
        backend = AerSimulator(**options)
        n = 32
        return BackendHandle(
            spec=spec,
            backend=backend,
            kind="simulator",
            name=backend.name,
            n_qubits=n,
            coupling=[(i, j) for i in range(n) for j in range(i + 1, n)],
            max_shots=shots_limit,
            max_circuits=getattr(backend, "max_circuits", None),
            metadata={"note": "noiseless unless a noise model is attached", **options},
        )

    if spec.startswith("iqm:"):
        name = spec.split(":", 1)[1]
        from iqm.qiskit_iqm import IQMProvider

        server = url or os.environ.get("IQM_SERVER_URL") or f"{RESONANCE_DEFAULT}/{name}"
        tok = token or os.environ.get("IQM_TOKEN")
        if not tok and not os.environ.get("IQM_TOKENS_FILE"):
            raise RuntimeError(
                "no IQM credentials: set IQM_TOKEN (Resonance API token) or IQM_TOKENS_FILE, "
                "or pass --token"
            )
        kwargs: Dict[str, Any] = {}
        if tok:
            kwargs["token"] = tok
        provider = IQMProvider(server, **kwargs)
        backend = provider.get_backend()
        return BackendHandle(
            spec=spec,
            backend=backend,
            kind="hardware",
            name=getattr(backend, "name", name),
            n_qubits=backend.num_qubits,
            coupling=_undirected(backend.coupling_map),
            max_shots=shots_limit or getattr(backend, "max_shots", None),
            max_circuits=getattr(backend, "max_circuits", None),
            metadata={"server": server, "architecture": _architecture(backend)},
        )

    raise ValueError(
        f"unknown backend spec {spec!r}; use fake:<chip>, aer[:gpu] or iqm:<device>"
    )


def _profile_to_dict(profile) -> Optional[Dict[str, Any]]:
    if profile is None:
        return None
    out: Dict[str, Any] = {}
    for attr in ("t1s", "t2s", "single_qubit_gate_depolarizing_error_parameters",
                 "two_qubit_gate_depolarizing_error_parameters", "single_qubit_gate_durations",
                 "two_qubit_gate_durations", "readout_errors", "name"):
        value = getattr(profile, attr, None)
        if value is None:
            continue
        out[attr] = _stringify_keys(value)
    return out


def _stringify_keys(value):
    if isinstance(value, dict):
        return {str(k): _stringify_keys(v) for k, v in value.items()}
    if isinstance(value, (list, tuple)):
        return [_stringify_keys(v) for v in value]
    return value


def _architecture(backend) -> Optional[Dict[str, Any]]:
    arch = getattr(backend, "architecture", None)
    if arch is None:
        return None
    try:
        return {
            "name": getattr(arch, "name", None),
            "qubits": list(getattr(arch, "qubits", []) or []),
            "operations": sorted(getattr(arch, "operations", {}) or {}),
        }
    except Exception:  # pragma: no cover - server-dependent shape
        return {"repr": repr(arch)[:2000]}


def error_maps(handle: BackendHandle) -> Tuple[Dict[Edge, float], Dict[int, float]]:
    """Per-pair CZ error and per-qubit readout error, indexed by physical qubit number.

    Read from the calibration-derived error profile of a fake backend, or from the Qiskit target
    of a real one.  Both are best effort: when the device does not expose a figure the entry is
    simply absent and the embedding search falls back to the first valid placement.
    """
    backend = handle.backend
    cz: Dict[Edge, float] = {}
    ro: Dict[int, float] = {}

    profile = getattr(backend, "error_profile", None)
    to_index = getattr(backend, "qubit_name_to_index", None)
    if profile is not None and callable(to_index):
        two = getattr(profile, "two_qubit_gate_depolarizing_error_parameters", {}) or {}
        for pair, value in (two.get("cz", {}) or {}).items():
            try:
                a, b = (int(to_index(name)) for name in pair)
            except Exception:
                continue
            cz[(min(a, b), max(a, b))] = float(value)
        for name, errs in (getattr(profile, "readout_errors", {}) or {}).items():
            try:
                idx = int(to_index(name))
            except Exception:
                continue
            values = [float(v) for v in errs.values()] if isinstance(errs, dict) else [float(errs)]
            ro[idx] = sum(values) / len(values)

    target = getattr(backend, "target", None)
    if target is not None:
        try:
            for qargs, prop in (target.get("cz", {}) or {}).items():
                if prop is None or getattr(prop, "error", None) is None:
                    continue
                a, b = (int(q) for q in qargs)
                cz.setdefault((min(a, b), max(a, b)), float(prop.error))
            for qargs, prop in (target.get("measure", {}) or {}).items():
                if prop is None or getattr(prop, "error", None) is None:
                    continue
                ro.setdefault(int(qargs[0]), float(prop.error))
        except Exception:  # pragma: no cover - backend-dependent
            pass
    return cz, ro


def describe_backend(handle: BackendHandle) -> Dict[str, Any]:
    """Coupling map, native gates, and per-qubit/per-pair error figures where available."""
    backend = handle.backend
    info: Dict[str, Any] = handle.to_dict()
    info["operations"] = sorted(getattr(backend, "operation_names", []) or [])
    target = getattr(backend, "target", None)
    if target is not None:
        try:
            info["num_qubits_target"] = target.num_qubits
            gate_errors: Dict[str, Any] = {}
            for gate in info["operations"]:
                props = target.get(gate, None)
                if not props:
                    continue
                entries = {}
                for qargs, prop in props.items():
                    if prop is None or getattr(prop, "error", None) is None:
                        continue
                    entries[str(tuple(int(q) for q in qargs))] = {
                        "error": float(prop.error),
                        "duration": float(prop.duration) if prop.duration is not None else None,
                    }
                if entries:
                    gate_errors[gate] = entries
            if gate_errors:
                info["gate_errors"] = gate_errors
        except Exception:  # pragma: no cover - backend-dependent
            pass
    return info


def main(argv: Optional[Sequence[str]] = None) -> int:  # pragma: no cover - reporting only
    import argparse
    import json

    ap = argparse.ArgumentParser(description="Describe an IQM backend.")
    ap.add_argument("--backend", default="fake:adonis")
    ap.add_argument("--url", default=None)
    ap.add_argument("--token", default=None)
    args = ap.parse_args(argv)

    handle = resolve_backend(args.backend, url=args.url, token=args.token)
    print(json.dumps(describe_backend(handle), indent=2)[:8000])
    return 0


if __name__ == "__main__":  # pragma: no cover
    raise SystemExit(main())

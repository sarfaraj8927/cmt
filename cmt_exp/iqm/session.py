"""One place where a hardware run is set up, so every experiment sets it up the same way.

Opening a session does the following, in this order:

1. resolve the backend (real IQM device, IQM fake backend, or Aer);
2. build — or load — a *device-native* design set: topologies that are subgraphs of the coupling
   map, with the readout placed on the best-readout qubit (:mod:`cmt_exp.iqm.design`);
3. compile each topology once, at the fixed layout, and verify against the compiled circuit that
   no SWAP was inserted and that the executed causal cone is the designed one;
4. calibrate the readout of the measured qubits.

The session then hands the experiments a compiled parametric circuit per family and a shared
:class:`~cmt_exp.iqm.estimators.Runner` that tracks the shot budget across all of them, so the
cost of a whole session is one number in the results file.
"""

from __future__ import annotations

import json
import os
from dataclasses import dataclass, field
from typing import Any, Dict, List, Optional, Sequence

import numpy as np

from .backend import BackendHandle, describe_backend, error_maps, resolve_backend
from .circuits import CompiledAnsatz, compile_ansatz
from .design import device_design_set
from .estimators import Runner

__all__ = ["Session", "open_session"]


@dataclass
class Session:
    handle: BackendHandle
    design_set: Dict[str, Any]
    compiled: Dict[str, CompiledAnsatz]
    runner: Runner
    encoding: np.ndarray
    parametric_inputs: bool = False
    failures: Dict[str, str] = field(default_factory=dict)

    @property
    def n_qubits(self) -> int:
        return int(self.design_set["n_qubits"])

    @property
    def n_layers(self) -> int:
        return int(self.design_set["n_layers"])

    @property
    def cone_depth(self) -> int:
        return int(self.design_set["cone_depth"])

    def header(self) -> Dict[str, Any]:
        """The provenance block every hardware results file carries."""
        return {
            "backend": describe_backend(self.handle),
            "design_set": {k: v for k, v in self.design_set.items() if k != "designs"},
            "designs": {k: {kk: v[kk] for kk in
                            ("n_edges", "edges", "cone", "cone_size", "cone_dla_dimension",
                             "global_dla_dimension", "proved_cone_bound")}
                        for k, v in self.design_set["designs"].items()},
            "compiled": {k: c.summary() for k, c in self.compiled.items()},
            "compilation_failures": self.failures,
            "encoding_angles": None if self.parametric_inputs else self.encoding.tolist(),
            "parametric_inputs": self.parametric_inputs,
            "cone_preserved": {k: bool(c.cone["cone_preserved"]) for k, c in self.compiled.items()},
        }

    def cone_parameters(self, family: str) -> List[int]:
        """Indices of the parameters whose generator acts inside the readout's cone."""
        from .circuits import parameter_wire

        cone = set(self.design_set["designs"][family]["cone"])
        n = self.n_qubits
        return [i for i in range(self.compiled[family].n_parameters)
                if parameter_wire(i, n) in cone]

    def off_cone_parameters(self, family: str) -> List[int]:
        from .circuits import parameter_wire

        cone = set(self.design_set["designs"][family]["cone"])
        n = self.n_qubits
        return [i for i in range(self.compiled[family].n_parameters)
                if parameter_wire(i, n) not in cone]


def open_session(
    backend_spec: str = "fake:apollo",
    *,
    n: int = 5,
    n_layers: int = 2,
    families: Sequence[str] = ("cone_sparse", "device_all", "chain", "pairs"),
    cone_budget: int = 2,
    cone_depth: Optional[int] = None,
    readout_physical: Optional[int] = None,
    dataset: str = "breastmnist",
    design_path: Optional[str] = None,
    shots: int = 4096,
    max_batch: int = 100,
    mitigate: bool = True,
    twirl: bool = False,
    dry_run: bool = False,
    calibrate: bool = True,
    url: Optional[str] = None,
    token: Optional[str] = None,
    seed: int = 0,
    allow_routing: bool = False,
    parametric_inputs: bool = False,
) -> Session:
    handle = resolve_backend(backend_spec, url=url, token=token)

    if design_path and os.path.exists(design_path):
        with open(design_path, encoding="utf-8") as fh:
            design_set = json.load(fh)
        if not design_set.get("device_native"):
            raise ValueError(
                f"{design_path} is not a device-native design set; build one with "
                f"python -m cmt_exp.iqm.design --backend {backend_spec}"
            )
    else:
        design_set = device_design_set(
            handle, n=n, n_layers=n_layers, cone_depth=cone_depth, cone_budget=cone_budget,
            readout_physical=readout_physical, dataset=dataset, families=tuple(families),
            seed=seed,
        )
        if design_path:
            os.makedirs(os.path.dirname(os.path.abspath(design_path)), exist_ok=True)
            with open(design_path, "w", encoding="utf-8") as fh:
                json.dump(design_set, fh, indent=2)

    n = int(design_set["n_qubits"])
    n_layers = int(design_set["n_layers"])
    layout = [int(q) for q in design_set["layout"]]
    readout = tuple(int(r) for r in design_set["readout"])
    cz_error, readout_error = error_maps(handle)
    encoding = np.random.default_rng(seed).uniform(0.0, np.pi, size=n)

    compiled: Dict[str, CompiledAnsatz] = {}
    failures: Dict[str, str] = {}
    for fam, rec in design_set["designs"].items():
        edges = [tuple(int(v) for v in e) for e in rec["edges"]]
        try:
            compiled[fam] = compile_ansatz(
                handle, n, edges, n_layers, None if parametric_inputs else encoding,
                measured=readout,
                depth=int(design_set["cone_depth"]), layout=layout,
                cz_error=cz_error, readout_error=readout_error, allow_routing=allow_routing,
            )
        except Exception as exc:  # pragma: no cover - device dependent
            failures[fam] = f"{type(exc).__name__}: {exc}"

    for fam, c in compiled.items():
        if not c.cone["cone_preserved"]:
            print(f"[session] WARNING: compilation changed the interaction graph for {fam}: "
                  f"cone {c.cone['cone_size']} vs intended {c.cone['intended_cone_size']}, "
                  f"{c.cone['swap_count']} swaps; the certificate is not claimed for this run")

    runner = Runner(handle, shots=shots, max_batch=max_batch, mitigate=mitigate,
                    twirl=twirl, dry_run=dry_run)
    if calibrate and compiled:
        first = next(iter(compiled.values()))
        runner.calibrate_readout(first.measured_physical)

    return Session(handle=handle, design_set=design_set, compiled=compiled, runner=runner,
                   encoding=encoding, parametric_inputs=parametric_inputs, failures=failures)

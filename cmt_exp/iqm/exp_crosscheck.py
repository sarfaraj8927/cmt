"""IQM experiment H4: tying the hardware runs to the simulations.

The CUDA suite predicts expectation values exactly; the device returns them with noise and shot
error.  This run measures how far apart the two are on the very circuits used in the other
experiments, which is what lets a simulated sweep be quoted alongside a hardware result.

For a set of random parameter draws it collects the measured ``<Z_readout>`` and the exact
noiseless value from the statevector simulator, and reports:

* the root-mean-square deviation and the Pearson correlation between the two;
* the best-fit global contraction ``lambda`` in ``<Z>_device = lambda * <Z>_exact``, obtained by
  least squares through the origin.  Depolarising noise acts on the readout exactly like this, so
  ``lambda`` is the natural single-number summary of how much signal the device retains;
* the per-channel depolarising strength that would produce that contraction on this circuit,
  ``p_eff = 1 - lambda^(1/S)`` with ``S = L(2|E| + n)`` the channel count of the simulator's noise
  model.  It is a fitted effective figure, not a device parameter, and is labelled as such — but
  it is the number that makes a simulated noise sweep comparable with the chip.

A ``lambda`` well below one with a correlation near one is the expected picture: the device tracks
the predicted shape of the landscape but with reduced amplitude, which is exactly the regime in
which the cone argument is interesting, because it says where that amplitude can still be found.
"""

from __future__ import annotations

import argparse
from typing import Any, Dict, List, Optional, Sequence

import numpy as np

from cmt_exp.common.io import write_result
from .circuits import bind
from .session import open_session

__all__ = ["run_crosscheck", "main"]


def _exact_values(n: int, edges: Sequence, n_layers: int, x: np.ndarray,
                  thetas: Sequence[np.ndarray], readout: int) -> List[float]:
    """Noiseless ``<Z_readout>`` from the statevector simulator, same circuit convention."""
    import pennylane as qml
    from pennylane import numpy as pnp

    dev = qml.device("default.qubit", wires=n)

    @qml.qnode(dev)
    def circuit(theta):
        for q in range(n):
            qml.RY(x[q], wires=q)
        for layer in range(n_layers):
            for (a, b) in edges:
                qml.CZ(wires=[int(a), int(b)])
            for q in range(n):
                qml.RX(theta[3 * (layer * n + q) + 0], wires=q)
                qml.RY(theta[3 * (layer * n + q) + 1], wires=q)
                qml.RZ(theta[3 * (layer * n + q) + 2], wires=q)
        return qml.expval(qml.PauliZ(readout))

    return [float(circuit(pnp.array(t, requires_grad=False))) for t in thetas]


def run_crosscheck(
    backend_spec: str = "fake:apollo",
    *,
    families: Sequence[str] = ("cone_sparse", "device_all"),
    draws: int = 16,
    shots: int = 4096,
    seed: int = 0,
    **session_kwargs,
) -> Dict[str, Any]:
    session = open_session(backend_spec, families=tuple(families), shots=shots, seed=seed,
                           **session_kwargs)
    rng = np.random.default_rng(seed + 23)
    n = session.n_qubits
    n_layers = session.n_layers
    readout_logical = int(session.design_set["readout"][0])
    results: Dict[str, Any] = {}

    for family in families:
        if family not in session.compiled:
            continue
        compiled = session.compiled[family]
        thetas = [rng.uniform(0.0, 2 * np.pi, size=compiled.n_parameters) for _ in range(draws)]
        circuits = [bind(compiled, t) for t in thetas]
        estimates = session.runner.expvals(
            circuits,
            n_measured=len(compiled.measured_physical),
            positions=tuple(range(len(compiled.measured_physical))),
            measured_physical=compiled.measured_physical,
        )
        measured = np.array([e.value for e in estimates])
        errors = np.array([e.stderr for e in estimates])
        exact = np.array(_exact_values(n, compiled.edges, n_layers, session.encoding,
                                       thetas, readout_logical))

        denom = float(np.sum(exact ** 2))
        lam = float(np.sum(measured * exact) / denom) if denom > 0 else float("nan")
        sites = n_layers * (2 * len(compiled.edges) + n)
        p_eff = float(1.0 - lam ** (1.0 / sites)) if 0 < lam <= 1 else None
        residual = measured - lam * exact
        corr = float(np.corrcoef(measured, exact)[0, 1]) if draws > 1 else float("nan")

        results[family] = {
            "n_draws": draws,
            "measured": measured.tolist(),
            "measured_stderr": errors.tolist(),
            "exact_noiseless": exact.tolist(),
            "rms_deviation": float(np.sqrt(np.mean((measured - exact) ** 2))),
            "correlation": corr,
            "contraction_lambda": lam,
            "residual_rms_after_contraction": float(np.sqrt(np.mean(residual ** 2))),
            "mean_shot_stderr": float(np.mean(errors)),
            "depolarising_sites": sites,
            "effective_depolarising_p": p_eff,
            "note": "p_eff is a fitted effective figure for comparison with the simulated noise "
                    "sweep, not a calibrated device parameter",
        }

    return {
        "experiment": "iqm/H4-simulation-vs-hardware",
        "claim": "the device reproduces the predicted landscape up to a global contraction; the "
                 "fitted contraction gives the effective noise level for the simulated sweeps",
        **session.header(),
        "draws": draws,
        "shots_per_circuit": shots,
        "seed": seed,
        "results": results,
        "budget": session.runner.budget(),
    }


def main(argv: Optional[Sequence[str]] = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--backend", default="fake:apollo")
    ap.add_argument("--url", default=None)
    ap.add_argument("--token", default=None)
    ap.add_argument("--n", type=int, default=5)
    ap.add_argument("--layers", type=int, default=2)
    ap.add_argument("--families", nargs="+", default=["cone_sparse", "device_all"])
    ap.add_argument("--cone-budget", type=int, default=2)
    ap.add_argument("--readout-physical", type=int, default=None)
    ap.add_argument("--design", default=None)
    ap.add_argument("--draws", type=int, default=16)
    ap.add_argument("--shots", type=int, default=4096)
    ap.add_argument("--max-batch", type=int, default=100)
    ap.add_argument("--no-mitigation", action="store_true")
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--seed", type=int, default=0)
    ap.add_argument("--out", default="results/iqm/h4_crosscheck.json")
    args = ap.parse_args(argv)

    payload = run_crosscheck(
        args.backend,
        families=args.families,
        draws=args.draws,
        shots=args.shots,
        seed=args.seed,
        n=args.n,
        n_layers=args.layers,
        cone_budget=args.cone_budget,
        readout_physical=args.readout_physical,
        design_path=args.design,
        max_batch=args.max_batch,
        mitigate=not args.no_mitigation,
        dry_run=args.dry_run,
        url=args.url,
        token=args.token,
    )
    write_result(args.out, payload)
    print(f"\n{'family':<16}{'RMS dev':>10}{'corr':>8}{'lambda':>9}{'p_eff':>9}{'resid':>9}")
    for fam, entry in payload["results"].items():
        p_eff = "n/a" if entry["effective_depolarising_p"] is None \
            else f"{entry['effective_depolarising_p']:.4f}"
        print(f"{fam:<16}{entry['rms_deviation']:>10.4f}{entry['correlation']:>8.3f}"
              f"{entry['contraction_lambda']:>9.3f}{p_eff:>9}"
              f"{entry['residual_rms_after_contraction']:>9.4f}")
    b = payload["budget"]
    print(f"budget: {b['circuits_submitted']} circuits, {b['shots_submitted']} shots")
    return 0


if __name__ == "__main__":  # pragma: no cover
    raise SystemExit(main())

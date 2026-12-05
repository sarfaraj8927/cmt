"""IQM experiment H3: training the cone-constrained classifier on the device.

Gradient descent by the parameter-shift rule costs two circuits per parameter per step, which on a
queued device is the wrong way to spend a budget.  This run uses SPSA instead: one random
perturbation direction per iteration, two batch evaluations, so the cost per step is ``2 * B``
circuits regardless of how many parameters there are.  The gain constants follow the standard
Spall schedule, ``a_k = a/(k + 1 + A)^alpha`` and ``c_k = c/(k + 1)^gamma``, and both the schedule
and the seed are recorded so a run can be repeated.

The model is the same as in simulation: ``<Z_readout>`` of the encoded image, rescaled by a
classical gain and bias that are fitted on the measured expectation values at every evaluation, so
no quantum resources are spent learning two classical numbers.  The loss is the logistic loss on
``+-1`` labels.

The circuit is compiled once with the *image angles left as parameters*, so every image in the
batch and every SPSA evaluation executes the identical gate sequence on the identical physical
qubits: what changes between circuits is only the numbers bound into the pulses.

Because a hardware training run is expensive, the defaults here are deliberately small, the shot
budget is reported before submission with ``--dry-run``, and the same script run against
``--backend fake:apollo`` gives a faithful cost estimate and a rehearsal of the schedule.
"""

from __future__ import annotations

import argparse
import math
from typing import Any, Dict, List, Optional, Sequence, Tuple

import numpy as np

from cmt_exp.common.io import write_result
from .circuits import bind
from .session import open_session

__all__ = ["run_training", "main"]


def _dataset(n: int, dataset: str, limit: int, seed: int) -> Dict[str, Any]:
    from pennylane_cmt.data import load_splits

    splits = load_splits(n, limits=(limit, limit, limit), dataset=dataset, allow_fallback=True)
    out: Dict[str, Any] = {"source": splits.get("source", "unknown")}
    for split in ("train", "test"):
        X, y = splits[split]
        out[split] = (np.asarray(X, dtype=float) * np.pi, np.asarray(y, dtype=float))
    return out


def _fit_head(z: np.ndarray, y: np.ndarray) -> Tuple[float, float]:
    """Least-squares gain and bias mapping measured ``<Z>`` onto the labels."""
    A = np.vstack([z, np.ones_like(z)]).T
    coeffs, *_ = np.linalg.lstsq(A, y, rcond=None)
    return float(coeffs[0]), float(coeffs[1])


def _logistic(logits: np.ndarray, y: np.ndarray) -> float:
    return float(np.mean(np.logaddexp(0.0, -y * logits)))


def _batch_expectations(session, family: str, theta: np.ndarray, X: np.ndarray) -> np.ndarray:
    compiled = session.compiled[family]
    circuits = [bind(compiled, theta, x) for x in X]
    estimates = session.runner.expvals(
        circuits,
        n_measured=len(compiled.measured_physical),
        positions=tuple(range(len(compiled.measured_physical))),
        measured_physical=compiled.measured_physical,
    )
    return np.array([e.value for e in estimates])


def _loss(session, family: str, theta: np.ndarray, X: np.ndarray, y: np.ndarray
          ) -> Tuple[float, float, float, np.ndarray]:
    z = _batch_expectations(session, family, theta, X)
    gain, bias = _fit_head(z, y)
    logits = gain * z + bias
    return _logistic(logits, y), gain, bias, z


def run_training(
    backend_spec: str = "fake:apollo",
    *,
    families: Sequence[str] = ("cone_sparse",),
    dataset: str = "breastmnist",
    data_limit: int = 40,
    batch_size: int = 8,
    iterations: int = 20,
    shots: int = 2048,
    a: float = 0.3,
    c: float = 0.2,
    alpha: float = 0.602,
    gamma: float = 0.101,
    seed: int = 0,
    **session_kwargs,
) -> Dict[str, Any]:
    session = open_session(backend_spec, families=tuple(families), shots=shots, seed=seed,
                           parametric_inputs=True, **session_kwargs)
    n = session.n_qubits
    data = _dataset(n, dataset, data_limit, seed)
    Xtr, ytr = data["train"]
    Xte, yte = data["test"]
    rng = np.random.default_rng(seed + 3)
    A_stab = max(1.0, iterations / 10.0)

    runs: Dict[str, Any] = {}
    for family in families:
        if family not in session.compiled:
            continue
        compiled = session.compiled[family]
        theta = rng.uniform(0.0, 2 * np.pi, size=compiled.n_parameters)
        history: List[Dict[str, float]] = []

        for k in range(iterations):
            ak = a / (k + 1 + A_stab) ** alpha
            ck = c / (k + 1) ** gamma
            idx = rng.choice(len(Xtr), size=min(batch_size, len(Xtr)), replace=False)
            Xb, yb = Xtr[idx], ytr[idx]
            delta = rng.choice([-1.0, 1.0], size=theta.size)

            loss_plus, *_ = _loss(session, family, theta + ck * delta, Xb, yb)
            loss_minus, *_ = _loss(session, family, theta - ck * delta, Xb, yb)
            ghat = (loss_plus - loss_minus) / (2.0 * ck) * delta
            theta = theta - ak * ghat

            history.append({
                "iteration": k + 1,
                "a_k": ak,
                "c_k": ck,
                "loss_plus": loss_plus,
                "loss_minus": loss_minus,
                "batch_loss": 0.5 * (loss_plus + loss_minus),
                "gradient_norm": float(np.linalg.norm(ghat)),
            })
            print(f"      [{family}] iter {k + 1:>3}  batch loss "
                  f"{history[-1]['batch_loss']:.4f}")

        train_loss, gain, bias, z_tr = _loss(session, family, theta, Xtr, ytr)
        z_te = _batch_expectations(session, family, theta, Xte)
        logits_te = gain * z_te + bias
        runs[family] = {
            "cone_size": session.design_set["designs"][family]["cone_size"],
            "n_edges": session.design_set["designs"][family]["n_edges"],
            "cone_preserved_in_compiled_circuit": bool(compiled.cone["cone_preserved"]),
            "history": history,
            "final_theta": theta.tolist(),
            "head": {"gain": gain, "bias": bias},
            "train_loss": train_loss,
            "train_accuracy": float(np.mean(np.sign(gain * z_tr + bias) == np.sign(ytr))),
            "test_loss": _logistic(logits_te, yte),
            "test_accuracy": float(np.mean(np.sign(logits_te) == np.sign(yte))),
            "initial_batch_loss": history[0]["batch_loss"] if history else None,
            "final_batch_loss": history[-1]["batch_loss"] if history else None,
        }

    return {
        "experiment": "iqm/H3-training",
        "claim": "the cone-constrained circuit trains on the device under an SPSA schedule with a "
                 "stated shot budget",
        **session.header(),
        "optimiser": {"method": "SPSA", "a": a, "c": c, "alpha": alpha, "gamma": gamma,
                      "stability_constant": A_stab, "iterations": iterations,
                      "batch_size": batch_size},
        "dataset": dataset,
        "data_source": data["source"],
        "n_train": int(len(Xtr)),
        "n_test": int(len(Xte)),
        "shots_per_circuit": shots,
        "seed": seed,
        "runs": runs,
        "budget": session.runner.budget(),
    }


def main(argv: Optional[Sequence[str]] = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--backend", default="fake:apollo")
    ap.add_argument("--url", default=None)
    ap.add_argument("--token", default=None)
    ap.add_argument("--n", type=int, default=5)
    ap.add_argument("--layers", type=int, default=2)
    ap.add_argument("--families", nargs="+", default=["cone_sparse"])
    ap.add_argument("--cone-budget", type=int, default=2)
    ap.add_argument("--readout-physical", type=int, default=None)
    ap.add_argument("--design", default=None)
    ap.add_argument("--dataset", default="breastmnist", choices=["breastmnist", "pneumoniamnist"])
    ap.add_argument("--data-limit", type=int, default=40)
    ap.add_argument("--batch", type=int, default=8)
    ap.add_argument("--iterations", type=int, default=20)
    ap.add_argument("--shots", type=int, default=2048)
    ap.add_argument("--max-batch", type=int, default=100)
    ap.add_argument("--no-mitigation", action="store_true")
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--seed", type=int, default=0)
    ap.add_argument("--out", default="results/iqm/h3_training.json")
    args = ap.parse_args(argv)

    payload = run_training(
        args.backend,
        families=args.families,
        dataset=args.dataset,
        data_limit=args.data_limit,
        batch_size=args.batch,
        iterations=args.iterations,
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
    print(f"\n{'family':<16}{'loss 1st':>10}{'loss last':>11}{'train acc':>11}{'test acc':>10}")
    for fam, run in payload["runs"].items():
        print(f"{fam:<16}{run['initial_batch_loss']:>10.4f}{run['final_batch_loss']:>11.4f}"
              f"{run['train_accuracy']:>11.3f}{run['test_accuracy']:>10.3f}")
    b = payload["budget"]
    print(f"budget: {b['circuits_submitted']} circuits, {b['shots_submitted']} shots")
    return 0


if __name__ == "__main__":  # pragma: no cover
    raise SystemExit(main())

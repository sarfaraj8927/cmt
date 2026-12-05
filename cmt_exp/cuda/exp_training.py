"""CUDA experiment G4: does the cone-constrained design still train?

A trainability certificate is worth nothing if the certified circuit cannot fit the data, so this
run trains the classifier end to end — quantum layer plus a linear head over the ``n`` readouts —
on MedMNIST features (BreastMNIST or PneumoniaMNIST, downsampled to one feature per qubit; the
deterministic synthetic set is used when MedMNIST is unavailable), under identical budgets for
every topology: same initialisation, same optimiser, same epochs, same batches, same data.

Two points of care that the comparison stands or falls on:

* **Identical budgets.**  The topologies differ in entangling-gate count, so a training comparison
  that also differs in epochs, learning rate or head capacity measures something else.  Everything
  except the edge list is held fixed here, and the parameter count is identical by construction
  (``3nL`` rotation angles regardless of the topology).
* **What "converges faster" means.**  The statistic reported is *epochs to reach a target training
  loss*, not the ratio of percentage loss reductions that the original draft's "4.6x" is
  (``CMT.Impl.table3_speedup_is_ratio_of_reductions``).  Both are written to the results file, kept
  apart, because they are different quantities and only the first supports a convergence claim.

Noise is applied through the trajectory unravelling, so a noisy training run costs one statevector
per trajectory rather than a density matrix, and the whole batch is evaluated in one broadcast
call — which is where the GPU earns its place.
"""

from __future__ import annotations

import argparse
import time
from typing import Any, Dict, List, Optional, Sequence, Tuple

import numpy as np
import pennylane as qml
from pennylane import numpy as pnp

from cmt_exp.common.designs import ensure_design_set
from cmt_exp.common.io import write_result
from .backends import resolve_backend
from .circuits import make_node, noise_sites, param_shape, sample_errors

__all__ = ["run_training", "main"]


def _dataset(n: int, dataset: str, limit: Optional[int], seed: int) -> Dict[str, Any]:
    from pennylane_cmt.data import load_splits

    splits = load_splits(n, limits=(limit, limit, limit), dataset=dataset, allow_fallback=True)
    out = {"source": splits.get("source", "unknown")}
    for split in ("train", "val", "test"):
        X, y = splits[split]
        out[split] = (np.asarray(X, dtype=float) * np.pi, np.asarray(y, dtype=float))
    return out


def _logistic_loss(logits, y):
    return pnp.mean(pnp.logaddexp(0.0, -y * logits))


def _forward(node, theta, head_w, head_b, X, errs=None):
    outs = node(theta, X) if errs is None else node(theta, X, errs)
    z = pnp.stack(outs) if isinstance(outs, (list, tuple)) else outs
    return pnp.tensordot(head_w, z, axes=[[0], [0]]) + head_b


def train_one(
    backend,
    n: int,
    edges: Sequence[Tuple[int, int]],
    n_layers: int,
    data: Dict[str, Any],
    *,
    epochs: int,
    batch_size: int,
    lr: float,
    noise: float,
    trajectories: int,
    seed: int,
    target_loss: float,
) -> Dict[str, Any]:
    rng = np.random.default_rng(seed)
    theta = pnp.array(rng.uniform(0, 2 * np.pi, size=param_shape(n, n_layers)), requires_grad=True)
    head_w = pnp.array(rng.normal(scale=0.1, size=n), requires_grad=True)
    head_b = pnp.array(0.0, requires_grad=True)

    node = make_node(backend, n, edges, n_layers, obs="all_z")
    n_sites = noise_sites(n, edges, n_layers)
    opt = qml.AdamOptimizer(stepsize=lr)

    Xtr, ytr = data["train"]
    history: List[Dict[str, float]] = []
    epochs_to_target: Optional[int] = None
    start = time.perf_counter()

    for epoch in range(epochs):
        order = rng.permutation(len(Xtr))
        for i in range(0, len(order), batch_size):
            idx = order[i:i + batch_size]
            Xb = pnp.array(Xtr[idx], requires_grad=False)
            yb = pnp.array(ytr[idx], requires_grad=False)
            if noise > 0:
                errs = pnp.array(sample_errors(rng, n_sites, noise), requires_grad=False)

                def cost(t, w, b):
                    return _logistic_loss(_forward(node, t, w, b, Xb, errs), yb)
            else:
                def cost(t, w, b):
                    return _logistic_loss(_forward(node, t, w, b, Xb), yb)

            theta, head_w, head_b = opt.step(cost, theta, head_w, head_b)

        metrics = _evaluate(node, theta, head_w, head_b, data, noise, trajectories, n_sites, rng)
        metrics["epoch"] = epoch + 1
        history.append(metrics)
        if epochs_to_target is None and metrics["train_loss"] <= target_loss:
            epochs_to_target = epoch + 1
        print(f"      epoch {epoch + 1:>3}  loss {metrics['train_loss']:.4f}  "
              f"train acc {metrics['train_accuracy']:.3f}  test acc {metrics['test_accuracy']:.3f}")

    first, last = history[0]["train_loss"], history[-1]["train_loss"]
    return {
        "n_edges": len(edges),
        "history": history,
        "epochs_to_target_loss": epochs_to_target,
        "target_loss": target_loss,
        "final": history[-1],
        "loss_reduction_percent": 100.0 * (first - last) / first if first else None,
        "seconds": time.perf_counter() - start,
    }


def _evaluate(node, theta, head_w, head_b, data, noise, trajectories, n_sites, rng) -> Dict[str, float]:
    out: Dict[str, float] = {}
    for split in ("train", "test"):
        X, y = data[split]
        Xp = pnp.array(X, requires_grad=False)
        if noise > 0:
            acc = None
            for _ in range(trajectories):
                errs = pnp.array(sample_errors(rng, n_sites, noise), requires_grad=False)
                logits = _forward(node, theta, head_w, head_b, Xp, errs)
                acc = logits if acc is None else acc + logits
            logits = acc / trajectories
        else:
            logits = _forward(node, theta, head_w, head_b, Xp)
        logits_np = np.asarray(logits, dtype=float)
        out[f"{split}_loss"] = float(np.mean(np.logaddexp(0.0, -y * logits_np)))
        out[f"{split}_accuracy"] = float(np.mean(np.sign(logits_np) == np.sign(y)))
    return out


def run_training(
    design_path: Optional[str] = None,
    *,
    n: int = 8,
    n_layers: int = 4,
    readout: Sequence[int] = (0,),
    families: Sequence[str] = ("cone_sparse", "chain", "dense"),
    dataset: str = "breastmnist",
    data_limit: Optional[int] = 400,
    epochs: int = 10,
    batch_size: int = 32,
    lr: float = 0.05,
    noise: float = 0.0,
    trajectories: int = 4,
    seed: int = 0,
    target_loss: float = 0.5,
    require_gpu: bool = False,
    prefer_device: Optional[str] = None,
) -> Dict[str, Any]:
    design_set, design_file = ensure_design_set(design_path, n=n, n_layers=n_layers,
                                                readout=tuple(readout), dataset=dataset)
    n = design_set["n_qubits"]
    n_layers = design_set["n_layers"]
    backend = resolve_backend("statevector" if noise == 0 else "trajectory",
                              prefer=prefer_device, require_gpu=require_gpu)
    print(f"[training] {backend}")
    data = _dataset(n, dataset, data_limit, seed)
    print(f"[training] data source: {data['source']}, "
          f"{len(data['train'][0])} train / {len(data['test'][0])} test")

    runs: Dict[str, Any] = {}
    for fam in families:
        if fam not in design_set["designs"]:
            continue
        rec = design_set["designs"][fam]
        edges = [tuple(e) for e in rec["edges"]]
        print(f"    [{fam}] |E| = {len(edges)}, cone = {rec['cone_size']}")
        runs[fam] = train_one(
            backend, n, edges, n_layers, data,
            epochs=epochs, batch_size=batch_size, lr=lr, noise=noise,
            trajectories=trajectories, seed=seed, target_loss=target_loss,
        )
        runs[fam].update({
            "cone_size": rec["cone_size"],
            "cone_dla_dimension": rec["cone_dla_dimension"],
            "global_dla_dimension": rec["global_dla_dimension"],
        })

    ratios = {}
    for fam, run in runs.items():
        for other, run2 in runs.items():
            if fam >= other:
                continue
            a, b = run["loss_reduction_percent"], run2["loss_reduction_percent"]
            ratios[f"{fam}/{other}"] = {
                "ratio_of_loss_reductions": (a / b) if (a and b) else None,
                "epochs_to_target": [run["epochs_to_target_loss"], run2["epochs_to_target_loss"]],
                "note": "the first quantity is the statistic the original '4.6x' figure is; the "
                        "second is the one a convergence claim needs",
            }

    return {
        "experiment": "cuda/G4-training",
        "claim": "the cone-constrained design trains to comparable accuracy under an identical "
                 "budget",
        "design_file": design_file,
        "backend": backend.to_dict(),
        "dataset": dataset,
        "data_source": data["source"],
        "n_qubits": n,
        "n_layers": n_layers,
        "epochs": epochs,
        "batch_size": batch_size,
        "learning_rate": lr,
        "noise": noise,
        "trajectories": trajectories if noise else None,
        "seed": seed,
        "runs": runs,
        "comparisons": ratios,
    }


def main(argv: Optional[Sequence[str]] = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--design", default=None)
    ap.add_argument("--n", type=int, default=8)
    ap.add_argument("--layers", type=int, default=4)
    ap.add_argument("--readout", type=int, nargs="+", default=[0])
    ap.add_argument("--families", nargs="+", default=["cone_sparse", "chain", "dense"])
    ap.add_argument("--dataset", default="breastmnist", choices=["breastmnist", "pneumoniamnist"])
    ap.add_argument("--data-limit", type=int, default=400)
    ap.add_argument("--epochs", type=int, default=10)
    ap.add_argument("--batch", type=int, default=32)
    ap.add_argument("--lr", type=float, default=0.05)
    ap.add_argument("--noise", type=float, default=0.0)
    ap.add_argument("--trajectories", type=int, default=4)
    ap.add_argument("--seed", type=int, default=0)
    ap.add_argument("--target-loss", type=float, default=0.5)
    ap.add_argument("--require-gpu", action="store_true")
    ap.add_argument("--device", default=None)
    ap.add_argument("--out", default="results/cuda/g4_training.json")
    args = ap.parse_args(argv)

    payload = run_training(
        args.design,
        n=args.n,
        n_layers=args.layers,
        readout=tuple(args.readout),
        families=args.families,
        dataset=args.dataset,
        data_limit=args.data_limit,
        epochs=args.epochs,
        batch_size=args.batch,
        lr=args.lr,
        noise=args.noise,
        trajectories=args.trajectories,
        seed=args.seed,
        target_loss=args.target_loss,
        require_gpu=args.require_gpu,
        prefer_device=args.device,
    )
    write_result(args.out, payload)
    print(f"\n{'family':<18}{'final loss':>12}{'train acc':>11}{'test acc':>10}{'epochs->target':>16}")
    for fam, run in payload["runs"].items():
        f = run["final"]
        ett = run["epochs_to_target_loss"]
        print(f"{fam:<18}{f['train_loss']:>12.4f}{f['train_accuracy']:>11.3f}"
              f"{f['test_accuracy']:>10.3f}{str(ett):>16}")
    return 0


if __name__ == "__main__":  # pragma: no cover
    raise SystemExit(main())

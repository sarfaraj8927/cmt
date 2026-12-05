"""The topologies both stacks run, built once and shared.

Everything downstream — the CUDA sweeps and the IQM hardware runs — reads its circuits from a
*design set* produced here, so the simulated and the measured numbers refer to the same graphs by
construction rather than by coincidence.

The families are chosen so that the design set contains, for every ``n``:

``cone_sparse``
    the data-derived cone-constrained topology: candidate edges are the strongly correlated pixel
    pairs, taken in decreasing order of correlation, and an edge is accepted only while the
    depth-``L`` causal cone of the readout stays within budget
    (:func:`pennylane_cmt.conedesign.cone_constrained_topology`).
``cone_expressive``
    the same rule applied to *all* pairs: every edge outside the cone is kept, so this design has
    many more entangling gates than ``cone_sparse`` while having an identical cone.  It is the
    control for "the effect is just gate count".
``chain`` and ``star``
    connected topologies with the *same* global dynamical Lie algebra (both generate the full
    ``4^n - 1``), whose depth-``L`` readout cones differ maximally: ``L + 1`` qubits on the chain
    against all ``n`` on the star.  Any quantity computed from the global algebra takes the same
    value on the two, so a measured difference between them cannot be a global-algebra effect.
    This is the experimental counterpart of the formal statement
    ``CMT.Novelty.global_dla_does_not_determine_finite_depth_cone``.
``ring``, ``pairs``, ``dense``
    the usual baselines: hardware-efficient ring, a disjoint perfect matching (cone bounded and
    algebra genuinely small), and the all-to-all circuit.

Each record carries the cone, the cone algebra dimension, the global algebra dimension, the
entangling-gate count and the proved bound ``2 * 4^{|cone|}``, so a results file is readable
without recomputing anything.
"""

from __future__ import annotations

import argparse
import json
import os
from typing import Dict, List, Optional, Sequence, Tuple

import numpy as np

from pennylane_cmt.cone import ball, cone_dla_dimension, eccentricity, global_dla_dimension
from pennylane_cmt.conedesign import cone_constrained_topology, cone_design_report
from pennylane_cmt.topology import capacitated_topology, complete_edges, pearson_matrix

__all__ = [
    "DESIGN_FAMILIES",
    "build_design_set",
    "data_derived_weights",
    "default_design_path",
    "design_record",
    "edges_of",
    "ensure_design_set",
    "family_edges",
    "load_design_set",
    "save_design_set",
]

Edge = Tuple[int, int]

DESIGN_FAMILIES = (
    "cone_sparse",
    "cone_expressive",
    "chain",
    "star",
    "ring",
    "pairs",
    "dense",
)


# ----------------------------------------------------------------------------------------------
# Fixed families
# ----------------------------------------------------------------------------------------------

def _chain(n: int) -> List[Edge]:
    return [(i, i + 1) for i in range(n - 1)]


def _ring(n: int) -> List[Edge]:
    return _chain(n) + ([(0, n - 1)] if n > 2 else [])


def _star(n: int, hub: int = 0) -> List[Edge]:
    return [(min(hub, j), max(hub, j)) for j in range(n) if j != hub]


def _pairs(n: int) -> List[Edge]:
    return [(2 * i, 2 * i + 1) for i in range(n // 2)]


def family_edges(
    name: str,
    n: int,
    *,
    weights: Optional[np.ndarray] = None,
    depth: int = 4,
    readout: Sequence[int] = (0,),
    cone_budget: int = 2,
    percentile: float = 80.0,
) -> List[Edge]:
    """Edge list of one family.  The two data-derived families need ``weights``."""
    if name == "chain":
        return _chain(n)
    if name == "ring":
        return _ring(n)
    if name == "star":
        return _star(n)
    if name == "pairs":
        return _pairs(n)
    if name == "dense":
        return complete_edges(n)
    if name in ("cone_sparse", "cone_expressive"):
        if weights is None:
            raise ValueError(f"family {name!r} is data-derived and needs a weight matrix")
        edges, _ = cone_constrained_topology(
            weights,
            depth=depth,
            readout=readout,
            cone_budget=cone_budget,
            percentile=percentile if name == "cone_sparse" else None,
        )
        return edges
    if name == "capacitated":
        edges, _ = capacitated_topology(weights, budget=cone_budget)  # type: ignore[arg-type]
        return edges
    raise ValueError(f"unknown family {name!r}; known: {DESIGN_FAMILIES}")


# ----------------------------------------------------------------------------------------------
# Data
# ----------------------------------------------------------------------------------------------

def data_derived_weights(
    n: int,
    dataset: str = "breastmnist",
    limit: Optional[int] = None,
    seed: int = 0,
) -> Tuple[np.ndarray, str]:
    """Pearson correlation matrix of the ``n`` downsampled pixels of the training split.

    Falls back to the deterministic synthetic dataset when MedMNIST is not installed or cannot be
    downloaded, so the pipeline runs unattended on a cluster node with no network.  Which one was
    used is returned and recorded in the design set.
    """
    from pennylane_cmt.data import load_splits, synthetic_splits

    try:
        splits = load_splits(n, limits=(limit, limit, limit), dataset=dataset, allow_fallback=True)
    except Exception:  # pragma: no cover - only if the loader itself breaks
        splits = synthetic_splits(n, seed=seed)
    X = np.asarray(splits["train"][0], dtype=float)
    return pearson_matrix(X), str(splits.get("source", "unknown"))


# ----------------------------------------------------------------------------------------------
# Records
# ----------------------------------------------------------------------------------------------

def design_record(
    name: str,
    n: int,
    edges: Sequence[Edge],
    readout: Sequence[int],
    depth: int,
    n_layers: int,
) -> Dict:
    """Design quantities plus the circuit-level counts the runners need."""
    rec = cone_design_report(n, edges, readout, depth, name=name)
    cone = sorted(ball(n, edges, readout, depth))
    rec.update(
        {
            "n_layers": n_layers,
            "cone_depth": depth,
            "eccentricity": eccentricity(n, edges, readout),
            "cone_dla_dimension": cone_dla_dimension(n, edges, readout, depth),
            "global_dla_dimension": global_dla_dimension(n, edges),
            "entangling_gates_total": n_layers * len(edges),
            "single_qubit_gates_total": n_layers * 3 * n + n,
            "off_cone_qubits": [q for q in range(n) if q not in cone],
            # a depolarising channel per entangling gate end and per rotation block
            "depolarising_sites": n_layers * (2 * len(edges) + n),
        }
    )
    return rec


def build_design_set(
    n: int = 8,
    n_layers: int = 4,
    readout: Sequence[int] = (0,),
    cone_depth: Optional[int] = None,
    cone_budget: int = 2,
    dataset: str = "breastmnist",
    percentile: float = 80.0,
    families: Sequence[str] = DESIGN_FAMILIES,
    data_limit: Optional[int] = None,
    seed: int = 0,
) -> Dict:
    """Build every requested family on ``n`` qubits and return one JSON-ready dictionary."""
    depth = n_layers if cone_depth is None else cone_depth
    needs_data = any(f in ("cone_sparse", "cone_expressive", "capacitated") for f in families)
    weights, source = (None, "none")
    if needs_data:
        weights, source = data_derived_weights(n, dataset=dataset, limit=data_limit, seed=seed)

    designs: Dict[str, Dict] = {}
    for fam in families:
        edges = family_edges(
            fam,
            n,
            weights=weights,
            depth=depth,
            readout=readout,
            cone_budget=cone_budget,
            percentile=percentile,
        )
        designs[fam] = design_record(fam, n, edges, readout, depth, n_layers)

    out = {
        "kind": "cmt-design-set",
        "n_qubits": n,
        "n_layers": n_layers,
        "cone_depth": depth,
        "cone_budget": cone_budget,
        "readout": list(readout),
        "dataset": dataset,
        "data_source": source,
        "percentile": percentile,
        "seed": seed,
        "designs": designs,
    }
    if weights is not None:
        out["weights_summary"] = {
            "max_offdiagonal": float(np.max(np.abs(weights - np.eye(n)))),
            "mean_abs_offdiagonal": float(
                np.mean(np.abs(weights[np.triu_indices(n, k=1)]))
            ),
        }
    # the comparison the design set exists for
    if "chain" in designs and "star" in designs:
        out["same_global_algebra_pair"] = {
            "topologies": ["chain", "star"],
            "global_dla_dimension_equal": designs["chain"]["global_dla_dimension"]
            == designs["star"]["global_dla_dimension"],
            "global_dla_dimension": designs["chain"]["global_dla_dimension"],
            "cone_sizes": [designs["chain"]["cone_size"], designs["star"]["cone_size"]],
            "note": "equal global algebra, different depth-L cone: any measured difference is "
                    "not a global-algebra effect",
        }
    return out


def save_design_set(design_set: Dict, path: str) -> str:
    os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
    with open(path, "w", encoding="utf-8") as handle:
        json.dump(design_set, handle, indent=2)
        handle.write("\n")
    return path


def load_design_set(path: str) -> Dict:
    with open(path, encoding="utf-8") as handle:
        data = json.load(handle)
    if data.get("kind") != "cmt-design-set":
        raise ValueError(f"{path} is not a design set")
    for rec in data["designs"].values():
        rec["edges"] = [tuple(e) for e in rec["edges"]]
    return data


def edges_of(design_set: Dict, name: str) -> List[Edge]:
    return [tuple(e) for e in design_set["designs"][name]["edges"]]


def default_design_path(n: int, n_layers: int) -> str:
    return f"results/designs/design_n{n}_L{n_layers}.json"


def ensure_design_set(
    path: Optional[str] = None,
    *,
    n: int = 8,
    n_layers: int = 4,
    readout: Sequence[int] = (0,),
    cone_budget: int = 2,
    dataset: str = "breastmnist",
    families: Sequence[str] = DESIGN_FAMILIES,
    rebuild: bool = False,
    **kwargs,
) -> Tuple[Dict, str]:
    """Load the design set at ``path``, building it first if it is missing or ``rebuild``.

    Every experiment calls this, so a run never invents its own topologies: the graphs come from
    a file that can be inspected, copied to the cluster and shipped with the results.
    """
    target = path or default_design_path(n, n_layers)
    if rebuild or not os.path.exists(target):
        ds = build_design_set(
            n=n,
            n_layers=n_layers,
            readout=readout,
            cone_budget=cone_budget,
            dataset=dataset,
            families=families,
            **kwargs,
        )
        save_design_set(ds, target)
        for rec in ds["designs"].values():
            rec["edges"] = [tuple(e) for e in rec["edges"]]
        return ds, target
    return load_design_set(target), target


# ----------------------------------------------------------------------------------------------
# CLI
# ----------------------------------------------------------------------------------------------

def main(argv: Optional[Sequence[str]] = None) -> int:
    ap = argparse.ArgumentParser(description="Build the shared CMT topology design set.")
    ap.add_argument("--n", type=int, default=8, help="number of qubits")
    ap.add_argument("--layers", type=int, default=4)
    ap.add_argument("--readout", type=int, nargs="+", default=[0])
    ap.add_argument("--cone-depth", type=int, default=None, help="defaults to --layers")
    ap.add_argument("--cone-budget", type=int, default=2)
    ap.add_argument("--dataset", default="breastmnist", choices=["breastmnist", "pneumoniamnist"])
    ap.add_argument("--percentile", type=float, default=80.0)
    ap.add_argument("--data-limit", type=int, default=None)
    ap.add_argument("--families", nargs="+", default=list(DESIGN_FAMILIES))
    ap.add_argument("--out", default=None, help="default: results/designs/design_n<N>_L<L>.json")
    args = ap.parse_args(argv)

    ds = build_design_set(
        n=args.n,
        n_layers=args.layers,
        readout=tuple(args.readout),
        cone_depth=args.cone_depth,
        cone_budget=args.cone_budget,
        dataset=args.dataset,
        percentile=args.percentile,
        families=args.families,
        data_limit=args.data_limit,
    )
    out = args.out or f"results/designs/design_n{args.n}_L{args.layers}.json"
    save_design_set(ds, out)
    print(f"[design] data source: {ds['data_source']}")
    header = f"{'family':<16}{'|E|':>5}{'cone':>6}{'dim g_cone':>12}{'dim g':>14}{'bound':>14}"
    print(header)
    print("-" * len(header))
    for name, rec in ds["designs"].items():
        print(
            f"{name:<16}{rec['n_edges']:>5}{rec['cone_size']:>6}"
            f"{rec['cone_dla_dimension']:>12}{rec['global_dla_dimension']:>14}"
            f"{rec['proved_cone_bound']:>14}"
        )
    print(f"[design] written to {out}")
    return 0


if __name__ == "__main__":  # pragma: no cover
    raise SystemExit(main())

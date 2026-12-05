"""Designing the topology *on the chip*, not on paper.

The simulator experiments may use any graph on ``n`` qubits.  Hardware may not: an edge that the
coupling map does not have costs a pair of SWAPs to realise, and those SWAPs are entangling gates
on edges the design never asked for, which enlarges the readout's causal cone and voids the
certificate for the circuit that actually runs.

So for hardware the design rule is applied inside the device graph.  The procedure is:

1. choose ``n`` physical qubits forming a connected induced subgraph, starting from the qubit with
   the best readout fidelity and preferring a *path* when one exists, so that the chain baseline is
   also realisable;
2. identify logical qubit ``i`` with the ``i``-th chosen physical qubit, the readout first;
3. take the candidate edge set to be exactly the pairs whose physical images are coupled;
4. run the cone-constrained greedy rule over those candidates in decreasing order of data
   correlation: accept an edge only while the depth-``L`` cone of the readout stays within budget.

The result is a topology that is simultaneously data-derived, cone-certified, and native to the
chip — which is the only combination for which the measured numbers can be compared with the
proved bound.  The baselines are built in the same graph: ``device_all`` is every available edge
among the chosen qubits (the densest hardware-native circuit), ``chain`` the path, ``pairs`` a
disjoint matching, ``star`` the hub design when the readout has enough neighbours.
"""

from __future__ import annotations

import argparse
from typing import Any, Dict, List, Optional, Sequence, Set, Tuple

import numpy as np

from cmt_exp.common.designs import data_derived_weights, design_record
from cmt_exp.common.io import write_result
from .backend import BackendHandle, error_maps, resolve_backend
from .embedding import adjacency, ball

__all__ = ["choose_qubits", "device_design_set", "main"]

Edge = Tuple[int, int]


def _longest_path_from(start: int, adj: Dict[int, Set[int]], limit: int) -> List[int]:
    """Depth-first search for a simple path of ``limit`` vertices starting at ``start``."""
    best: List[int] = [start]

    def dfs(path: List[int], used: Set[int]) -> bool:
        nonlocal best
        if len(path) > len(best):
            best = list(path)
        if len(path) == limit:
            return True
        for nxt in sorted(adj.get(path[-1], set())):
            if nxt in used:
                continue
            path.append(nxt)
            used.add(nxt)
            if dfs(path, used):
                return True
            path.pop()
            used.discard(nxt)
        return False

    dfs([start], {start})
    return best


def choose_qubits(
    handle: BackendHandle,
    n: int,
    *,
    readout_physical: Optional[int] = None,
    prefer_path: bool = True,
) -> Tuple[List[int], bool]:
    """``n`` connected physical qubits, readout first.  Returns ``(layout, is_path)``."""
    if n > handle.n_qubits:
        raise ValueError(f"{handle.name} has {handle.n_qubits} qubits, need {n}")
    adj = adjacency(handle.coupling)
    _, readout_error = error_maps(handle)
    if readout_physical is None:
        candidates = sorted(range(handle.n_qubits),
                            key=lambda q: (readout_error.get(q, 0.0), -len(adj.get(q, set())), q))
        readout_physical = candidates[0]

    if prefer_path:
        path = _longest_path_from(readout_physical, adj, n)
        if len(path) == n:
            return path, True

    chosen = [readout_physical]
    frontier = sorted(adj.get(readout_physical, set()))
    while len(chosen) < n and frontier:
        nxt = frontier.pop(0)
        if nxt in chosen:
            continue
        chosen.append(nxt)
        for neighbour in sorted(adj.get(nxt, set())):
            if neighbour not in chosen and neighbour not in frontier:
                frontier.append(neighbour)
    if len(chosen) < n:
        raise RuntimeError(
            f"no connected set of {n} qubits containing physical qubit {readout_physical} on "
            f"{handle.name}"
        )
    return chosen, False


def _allowed_edges(layout: Sequence[int], coupling: Sequence[Edge]) -> List[Edge]:
    phys_to_log = {int(p): i for i, p in enumerate(layout)}
    out: Set[Edge] = set()
    for a, b in coupling:
        if int(a) in phys_to_log and int(b) in phys_to_log:
            i, j = phys_to_log[int(a)], phys_to_log[int(b)]
            out.add((min(i, j), max(i, j)))
    return sorted(out)


def _cone_constrained(
    n: int,
    allowed: Sequence[Edge],
    weights: Optional[np.ndarray],
    readout: Sequence[int],
    depth: int,
    budget: int,
) -> List[Edge]:
    ro = set(int(r) for r in readout)

    def weight(e: Edge) -> float:
        return float(abs(weights[e[0], e[1]])) if weights is not None else 0.0

    candidates = sorted(allowed, key=lambda e: (0 if (e[0] in ro or e[1] in ro) else 1,
                                                -weight(e), e))
    edges: List[Edge] = []
    for e in candidates:
        if len(ball(edges + [e], readout, depth)) <= budget:
            edges.append(e)
    return sorted(edges)


def _matching(allowed: Sequence[Edge]) -> List[Edge]:
    used: Set[int] = set()
    out: List[Edge] = []
    for a, b in allowed:
        if a in used or b in used:
            continue
        out.append((a, b))
        used.update((a, b))
    return out


def device_design_set(
    handle: BackendHandle,
    *,
    n: int = 5,
    n_layers: int = 2,
    cone_depth: Optional[int] = None,
    cone_budget: int = 2,
    readout_physical: Optional[int] = None,
    dataset: str = "breastmnist",
    families: Sequence[str] = ("cone_sparse", "device_all", "chain", "pairs"),
    data_limit: Optional[int] = None,
    seed: int = 0,
) -> Dict[str, Any]:
    """A design set whose every topology is a subgraph of the device coupling map."""
    depth = n_layers if cone_depth is None else cone_depth
    layout, is_path = choose_qubits(handle, n, readout_physical=readout_physical)
    allowed = _allowed_edges(layout, handle.coupling)
    readout = (0,)
    weights, source = data_derived_weights(n, dataset=dataset, limit=data_limit, seed=seed)

    built: Dict[str, List[Edge]] = {}
    for fam in families:
        if fam in ("cone_sparse", "cone_expressive"):
            built[fam] = _cone_constrained(n, allowed, weights, readout, depth, cone_budget)
        elif fam == "device_all":
            built[fam] = list(allowed)
        elif fam == "chain":
            chain = [(i, i + 1) for i in range(n - 1)]
            built[fam] = chain if all(e in allowed for e in chain) else []
        elif fam == "pairs":
            built[fam] = _matching(allowed)
        elif fam == "star":
            star = [(0, j) for j in range(1, n)]
            built[fam] = [e for e in star if e in allowed]
        else:
            raise ValueError(f"family {fam!r} is not available as a device-native design")

    designs = {
        fam: design_record(fam, n, edges, readout, depth, n_layers)
        for fam, edges in built.items() if edges
    }
    skipped = [fam for fam, edges in built.items() if not edges]

    return {
        "kind": "cmt-design-set",
        "device_native": True,
        "backend": handle.name,
        "backend_spec": handle.spec,
        "layout": [int(q) for q in layout],
        "layout_is_path": is_path,
        "allowed_logical_edges": [list(e) for e in allowed],
        "n_qubits": n,
        "n_layers": n_layers,
        "cone_depth": depth,
        "cone_budget": cone_budget,
        "readout": list(readout),
        "readout_physical": int(layout[0]),
        "dataset": dataset,
        "data_source": source,
        "seed": seed,
        "designs": designs,
        "families_not_realisable": skipped,
    }


def main(argv: Optional[Sequence[str]] = None) -> int:
    ap = argparse.ArgumentParser(description="Build a device-native CMT design set.")
    ap.add_argument("--backend", default="fake:apollo")
    ap.add_argument("--url", default=None)
    ap.add_argument("--token", default=None)
    ap.add_argument("--n", type=int, default=5)
    ap.add_argument("--layers", type=int, default=2)
    ap.add_argument("--cone-depth", type=int, default=None)
    ap.add_argument("--cone-budget", type=int, default=2)
    ap.add_argument("--readout-physical", type=int, default=None)
    ap.add_argument("--dataset", default="breastmnist")
    ap.add_argument("--families", nargs="+",
                    default=["cone_sparse", "device_all", "chain", "pairs"])
    ap.add_argument("--out", default=None)
    args = ap.parse_args(argv)

    handle = resolve_backend(args.backend, url=args.url, token=args.token)
    ds = device_design_set(
        handle, n=args.n, n_layers=args.layers, cone_depth=args.cone_depth,
        cone_budget=args.cone_budget, readout_physical=args.readout_physical,
        dataset=args.dataset, families=args.families,
    )
    out = args.out or f"results/iqm/design_{handle.name}_n{args.n}_L{args.layers}.json"
    write_result(out, ds)
    print(f"layout (logical -> physical): {ds['layout']}  path={ds['layout_is_path']}")
    print(f"readout physical qubit: {ds['readout_physical']}")
    print(f"{'family':<16}{'|E|':>5}{'cone':>6}{'dim g_cone':>12}{'dim g':>12}{'bound':>12}")
    for fam, rec in ds["designs"].items():
        print(f"{fam:<16}{rec['n_edges']:>5}{rec['cone_size']:>6}{rec['cone_dla_dimension']:>12}"
              f"{rec['global_dla_dimension']:>12}{rec['proved_cone_bound']:>12}")
    if ds["families_not_realisable"]:
        print("not realisable on this chip:", ds["families_not_realisable"])
    return 0


if __name__ == "__main__":  # pragma: no cover
    raise SystemExit(main())

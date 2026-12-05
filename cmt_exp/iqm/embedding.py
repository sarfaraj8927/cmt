"""Placing the designed topology on the chip, and checking the cone survives compilation.

This is the step at which a causal-cone claim is most easily lost, and the loss is silent.

The certificate is a statement about the graph of entangling gates that are *actually executed*.
A transpiler that cannot realise a logical edge on the device inserts SWAPs, and a SWAP is a pair
of entangling gates on new edges: the executed graph is then not the designed graph, the readout's
cone in it is larger — often the whole chip — and the bound computed from the design no longer
applies to the circuit that ran.  A run that reports the designed cone after routing has inserted
SWAPs is reporting a number about a circuit it did not execute.

Two defences, both enforced here.

1. :func:`find_embedding` searches for an injective map from logical qubits to physical qubits
   that sends *every* logical edge to a physical edge.  When one exists the transpiler has nothing
   to route and the executed graph is the designed graph.  The search is a backtracking subgraph
   embedding, ordered by connectivity, with an optional fidelity score from the backend
   calibration so that among valid placements the one with the best CZ and readout errors is
   chosen — and in particular the cone is placed on the good qubits.
2. :func:`compiled_interaction_graph` reads the two-qubit gates back out of the *compiled*
   circuit and :func:`cone_check` recomputes the cone in that graph.  Every experiment calls it
   and records both the intended and the executed cone; when they differ the run is marked
   ``cone_preserved: false`` and the certificate is not claimed.
"""

from __future__ import annotations

from typing import Any, Dict, Iterable, List, Optional, Sequence, Set, Tuple

__all__ = [
    "adjacency",
    "ball",
    "compiled_interaction_graph",
    "cone_check",
    "find_embedding",
    "embedding_score",
]

Edge = Tuple[int, int]


def adjacency(edges: Iterable[Edge]) -> Dict[int, Set[int]]:
    adj: Dict[int, Set[int]] = {}
    for a, b in edges:
        adj.setdefault(int(a), set()).add(int(b))
        adj.setdefault(int(b), set()).add(int(a))
    return adj


def ball(edges: Iterable[Edge], support: Iterable[int], radius: int) -> Set[int]:
    """Qubits within graph distance ``radius`` of ``support``."""
    adj = adjacency(edges)
    cur = set(int(s) for s in support)
    for _ in range(radius):
        nxt = set(cur)
        for q in cur:
            nxt |= adj.get(q, set())
        if nxt == cur:
            break
        cur = nxt
    return cur


# ----------------------------------------------------------------------------------------------
# Subgraph embedding
# ----------------------------------------------------------------------------------------------

def _order_logical(n_logical: int, edges: Sequence[Edge], readout: Sequence[int]) -> List[int]:
    """Visit the readout first, then qubits adjacent to what is already placed (most constrained
    first).  Placing the readout and its neighbourhood early is what keeps the cone on the good
    part of the chip."""
    adj = adjacency(edges)
    order: List[int] = [int(r) for r in readout if int(r) < n_logical]
    placed = set(order)
    while len(order) < n_logical:
        candidates = [q for q in range(n_logical) if q not in placed]
        candidates.sort(key=lambda q: (-len(adj.get(q, set()) & placed), -len(adj.get(q, set())), q))
        order.append(candidates[0])
        placed.add(candidates[0])
    return order


def embedding_score(mapping: Dict[int, int], logical_edges: Sequence[Edge],
                    cz_error: Optional[Dict[Edge, float]] = None,
                    readout_error: Optional[Dict[int, float]] = None,
                    readout: Sequence[int] = (0,)) -> float:
    """Lower is better: summed CZ error on the used edges plus the readout error, weighted."""
    score = 0.0
    if cz_error:
        for a, b in logical_edges:
            pa, pb = mapping[int(a)], mapping[int(b)]
            key = (min(pa, pb), max(pa, pb))
            score += cz_error.get(key, 0.0)
    if readout_error:
        for r in readout:
            score += 2.0 * readout_error.get(mapping[int(r)], 0.0)
    return score


def find_embedding(
    n_logical: int,
    logical_edges: Sequence[Edge],
    device_edges: Sequence[Edge],
    n_device: int,
    *,
    readout: Sequence[int] = (0,),
    cz_error: Optional[Dict[Edge, float]] = None,
    readout_error: Optional[Dict[int, float]] = None,
    max_solutions: int = 200,
) -> Optional[List[int]]:
    """An injective map ``logical -> physical`` sending every logical edge to a device edge.

    Returns the mapping as a list (``layout[i]`` is the physical qubit hosting logical ``i``), or
    ``None`` when the topology does not embed — in which case the caller must either redesign, use
    a larger chip, or accept routing and re-derive the cone from the compiled circuit.
    """
    if n_logical > n_device:
        return None
    ladj = adjacency(logical_edges)
    dadj = adjacency(device_edges)
    order = _order_logical(n_logical, logical_edges, readout)
    ldeg = {q: len(ladj.get(q, set())) for q in range(n_logical)}

    solutions: List[List[int]] = []

    def backtrack(pos: int, mapping: Dict[int, int], used: Set[int]) -> None:
        if len(solutions) >= max_solutions:
            return
        if pos == len(order):
            solutions.append([mapping[i] for i in range(n_logical)])
            return
        q = order[pos]
        placed_neighbours = [p for p in ladj.get(q, set()) if p in mapping]
        if placed_neighbours:
            candidates = set.intersection(
                *[dadj.get(mapping[p], set()) for p in placed_neighbours]
            )
        else:
            candidates = set(range(n_device))
        for phys in sorted(candidates):
            if phys in used or len(dadj.get(phys, set())) < ldeg[q]:
                continue
            mapping[q] = phys
            used.add(phys)
            backtrack(pos + 1, mapping, used)
            used.discard(phys)
            del mapping[q]

    backtrack(0, {}, set())
    if not solutions:
        return None
    if cz_error or readout_error:
        solutions.sort(key=lambda sol: embedding_score(
            {i: sol[i] for i in range(n_logical)}, logical_edges, cz_error, readout_error, readout))
    return solutions[0]


# ----------------------------------------------------------------------------------------------
# Reading the executed graph back out
# ----------------------------------------------------------------------------------------------

def compiled_interaction_graph(circuit) -> List[Edge]:
    """Undirected graph of the two-qubit gates in a compiled Qiskit circuit.

    Includes SWAPs and anything else acting on two qubits, which is the point: these are the edges
    along which information can actually travel, whatever the transpiler's reason for adding them.
    """
    edges: Set[Edge] = set()
    for instruction in circuit.data:
        qubits = instruction.qubits
        if len(qubits) != 2:
            continue
        if instruction.operation.name in ("barrier",):
            continue
        a = circuit.find_bit(qubits[0]).index
        b = circuit.find_bit(qubits[1]).index
        edges.add((min(a, b), max(a, b)))
    return sorted(edges)


def cone_check(
    compiled_circuit,
    *,
    physical_readout: Sequence[int],
    depth: int,
    intended_cone_size: Optional[int] = None,
    layout: Optional[Sequence[int]] = None,
    logical_edges: Optional[Sequence[Edge]] = None,
) -> Dict[str, Any]:
    """Recompute the readout's causal cone in the circuit that will actually be executed."""
    executed = compiled_interaction_graph(compiled_circuit)
    cone = sorted(ball(executed, physical_readout, depth))
    mapped_edges = None
    extra: List[Edge] = []
    if layout is not None and logical_edges is not None:
        mapped_edges = sorted({(min(layout[a], layout[b]), max(layout[a], layout[b]))
                               for a, b in logical_edges})
        extra = sorted(set(executed) - set(mapped_edges))
    info: Dict[str, Any] = {
        "executed_edges": [list(e) for e in executed],
        "n_executed_edges": len(executed),
        "designed_edges_mapped": [list(e) for e in mapped_edges] if mapped_edges else None,
        "edges_added_by_compilation": [list(e) for e in extra],
        "physical_readout": list(physical_readout),
        "depth": depth,
        "cone_physical": cone,
        "cone_size": len(cone),
        "intended_cone_size": intended_cone_size,
        "swap_count": sum(1 for inst in compiled_circuit.data
                          if inst.operation.name == "swap"),
        "proved_cone_bound_executed": 2 * 4 ** len(cone),
    }
    info["cone_preserved"] = bool(
        not extra and (intended_cone_size is None or len(cone) == intended_cone_size)
    )
    return info

"""Dependency-free checks of the cone theorems proved in ``RequestProject/*.lean``.

Run with::

    python verification/check_cone_theory.py

Nothing here needs numpy, PennyLane, a dataset or network access: the statements checked are
combinatorial properties of the topology graph, which is all the corresponding Lean theorems talk
about.  The checks are:

* ``CMT.Cone.ball_subset_cluster`` / ``CMT.Cone.card_ball_le_of_cluster`` -- for a topology whose
  edges stay inside clusters of at most ``b`` qubits and an observable inside one cluster, the
  causal cone never leaves that cluster, at any depth;
* ``CMT.Cone.gradient_variance_cluster_uniform`` -- hence the proved bound ``2 * 4 ** b`` on the
  cone algebra is independent of the qubit number and of the depth;
* ``CMT.Cone.ball_eq_univ_of_connected`` -- on a connected topology (a strictly clustered one plus
  one bridge per cluster boundary, say) the cone is the whole register by depth ``n - |A|``, so
  that guarantee is lost;
* ``CMT.Cone.coneReach_congr_of_agree`` -- two topologies agreeing on the edges touching the ball
  give the same ball, hence the same cone bound, at every depth up to that radius.
"""

from __future__ import annotations

from typing import Iterable, List, Sequence, Set, Tuple

Edge = Tuple[int, int]


def ball(n: int, edges: Sequence[Edge], support: Iterable[int], radius: int) -> Set[int]:
    """Qubits at graph distance at most ``radius`` from ``support``."""
    adj = {q: set() for q in range(n)}
    for j, k in edges:
        adj[j].add(k)
        adj[k].add(j)
    cur = set(support)
    for _ in range(radius):
        nxt = set(cur)
        for q in cur:
            nxt |= adj[q]
        if nxt == cur:
            break
        cur = nxt
    return cur


def clustered_edges(n: int, b: int) -> List[Edge]:
    """Path inside each consecutive block of ``b`` qubits, no edge between blocks."""
    return [(j, j + 1) for j in range(n - 1) if (j + 1) % b != 0]


def bridge_edges(n: int, b: int) -> List[Edge]:
    """One bridge per cluster boundary: the cut relaxation of the cluster budget."""
    return [(j, j + 1) for j in range(n - 1) if (j + 1) % b == 0]


def check_cluster_confinement() -> None:
    for b in (2, 3, 4):
        for n in (4, 6, 8, 12, 16):
            if n % b:
                continue
            edges = clustered_edges(n, b)
            for start in range(n):
                cluster = set(range(b * (start // b), b * (start // b) + b))
                for depth in range(0, 2 * n + 3):
                    reached = ball(n, edges, [start], depth)
                    assert reached <= cluster, (n, b, start, depth, reached)
                    assert len(reached) <= b
    print("ok  cluster confinement: the cone never leaves the cluster, at any depth")


def check_uniform_bound() -> None:
    """The proved bound ``2 * 4 ** |ball|`` is constant in ``n`` and in the depth."""
    b = 2
    bounds = set()
    for n in (4, 8, 12, 16, 20):
        edges = clustered_edges(n, b)
        for depth in (1, 2, 4, 8, 16):
            bounds.add(2 * 4 ** len(ball(n, edges, [0], depth)))
    assert bounds == {2 * 4 ** b}, bounds
    print(f"ok  uniform bound: 2*4^b = {2 * 4 ** b} for every n and every depth tested")


def check_connected_degeneration() -> None:
    """Adding one bridge per boundary makes the cone the whole register by depth n - 1."""
    b = 2
    for n in (4, 6, 8, 12):
        edges = clustered_edges(n, b) + bridge_edges(n, b)
        reached = ball(n, edges, [0], n - 1)
        assert reached == set(range(n)), (n, reached)
        assert 2 * 4 ** len(reached) == 2 * 4 ** n
    print("ok  bridged topology: the cone is the whole register by depth n - 1")


def check_far_edges_invisible() -> None:
    """Edges added away from the ball change neither the ball nor the bound."""
    n, b = 12, 3
    edges = clustered_edges(n, b)
    far = edges + [(9, 11), (10, 6)]
    for depth in range(0, 3):
        assert ball(n, edges, [0], depth) == ball(n, far, [0], depth)
    print("ok  far edges invisible: identical cones below the radius they touch")


def main() -> None:
    check_cluster_confinement()
    check_uniform_bound()
    check_connected_degeneration()
    check_far_edges_invisible()
    print("all cone-theory checks passed")


if __name__ == "__main__":
    main()

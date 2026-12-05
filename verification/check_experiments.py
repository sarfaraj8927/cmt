"""Reproduces the code-level and arithmetic checks reported in ../VERIFICATION.md.

Run with:   python3 verification/check_experiments.py

This script only re-derives facts about the notebooks' *code* and about the numbers that are
stored in their outputs; it does not re-run any quantum simulation.  The corresponding
mathematical statements are proved in Lean in RequestProject/Implementation.lean and
RequestProject/Cooccurrence.lean.
"""

import json
import os

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)


def hea_edges(n):
    return [(i, j) for i in range(n) for j in range(i + 1, n)]


def cmt_edges(n):
    """The topology built by the notebooks: the first 20% of the lexicographic edge list."""
    e = hea_edges(n)
    return e[: max(1, int(len(e) * 0.20))]


def largest_component(n, edges):
    parent = list(range(n))

    def find(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a

    for a, b in edges:
        ra, rb = find(a), find(b)
        if ra != rb:
            parent[ra] = rb
    sizes = {}
    for v in range(n):
        r = find(v)
        sizes[r] = sizes.get(r, 0) + 1
    return max(sizes.values(), default=0)


print("=== 1. The topology used in the gradient-variance experiments ===")
for n in [2, 4, 6, 8, 10, 16]:
    e = cmt_edges(n)
    touched = sorted({v for pair in e for v in pair})
    print(
        f"n={n:2d}: HEA edges {len(hea_edges(n)):3d}, CMT edges {len(e):3d}, "
        f"identical={e == hea_edges(n)}, qubits touched {len(touched):2d}/{n}, "
        f"largest component {largest_component(n, e)}"
    )
print("  -> at n=2 the two circuits coincide; from n=10 the graph is connected.")

print()
print("=== 2. Depolarizing channels per layer (noise budget) ===")
for n in [4, 6, 8]:
    h, c = hea_edges(n), cmt_edges(n)
    deg0_h = sum(1 for a, b in h if 0 in (a, b))
    deg0_c = sum(1 for a, b in c if 0 in (a, b))
    print(
        f"n={n}: HEA {2*len(h)+n:3d} channels/layer (qubit 0: {deg0_h+1}), "
        f"CMT {2*len(c)+n:3d} channels/layer (qubit 0: {deg0_c+1})"
    )
print("  -> the dense ansatz is subjected to more noise by construction.")

print()
print("=== 3. Ratios in the archived notebook outputs ===")
archived = [
    ("cmt-barren cell 2, n=2 (identical circuits)", 0.076098, 0.075204),
    ("cmt-barren cell 2, n=4", 0.013657, 0.061795),
    ("cmt-barren cell 2, n=6", 0.001533, 0.005121),
    ("asymptotic-variance-8-qubits, p=0.05", 0.00259263, 0.00589195),
    ("critical-noise-threshold, p=0.01", 0.01909073, 0.03511517),
    ("critical-noise-threshold, p=0.03", 0.00450882, 0.01066125),
    ("critical-noise-threshold, p=0.05", 0.00368402, 0.00398173),
    ("critical-noise-threshold, p=0.07", 0.00124975, 0.00425629),
    ("critical-noise-threshold, p=0.10", 0.00052278, 0.00094937),
]
for name, hea, cmt in archived:
    print(f"{name:45s} HEA {hea:.8f}  CMT {cmt:.8f}  ratio {cmt/hea:5.2f}x")
print("  -> largest archived ratio 4.52x; the two p=0.05, 8-qubit runs give 2.27x and 1.08x.")

print()
print("=== 4. Table 2 of the manuscript versus the archived run ===")
table2 = [(2, 0.046997, 0.077315), (4, 0.005053, 0.041110), (6, 0.003522, 0.009711)]
run = [(2, 0.076098, 0.075204), (4, 0.013657, 0.061795), (6, 0.001533, 0.005121)]
for (n, h1, c1), (_, h2, c2) in zip(table2, run):
    print(
        f"n={n}: table {h1:.6f}/{c1:.6f} = {c1/h1:4.2f}x   "
        f"archived {h2:.6f}/{c2:.6f} = {c2/h2:4.2f}x"
    )

print()
print("=== 5. Training runs stored in the notebooks ===")
runs = [
    ("Table 3, HEA", 0.9113, 0.8695),
    ("Table 3, CMT", 0.9482, 0.7454),
    ("cmt-barren cell 3, HEA", 0.9752, 0.9172),
    ("cmt-barren cell 3, CMT", 0.9749, 0.8182),
    ("sota-1-1, HEA (uniform init)", 0.9618, 0.9254),
    ("sota-1-1, BEINIT (beta init)", 0.9104, 0.8908),
    ("sota-1-1, CMT (uniform init)", 1.1636, 0.9087),
    ("sota-2, layerwise dense HEA", 0.7239, 0.7184),
]
for name, first, last in runs:
    print(f"{name:32s} {first:.4f} -> {last:.4f}   reduction {100*(first-last)/first:5.1f}%")
print("  -> lowest final loss: sota-2 layerwise HEA (0.7184); among sota-1-1: BEINIT (0.8908).")
print(f"  -> Table 3's '4.6x faster' = 21.4/4.6 = {21.4/4.6:.2f}, a ratio of loss reductions.")

print()
print("=== 6. Duplicate notebooks ===")
a = os.path.join(ROOT, "cmt-barren.ipynb")
b = os.path.join(ROOT, "cmt-barren (1).ipynb")
if os.path.exists(a) and os.path.exists(b):
    same = open(a, "rb").read() == open(b, "rb").read()
    print(f"cmt-barren.ipynb and 'cmt-barren (1).ipynb' identical: {same}")

print()
print("=== 7. Optimizers and sizes named in the notebook sources ===")
for fn in ["cmt-barren.ipynb", "sota-1-1.ipynb", "sota-2.ipynb"]:
    path = os.path.join(ROOT, fn)
    if not os.path.exists(path):
        continue
    src = "\n".join("".join(c["source"]) for c in json.load(open(path))["cells"])
    hits = [
        kw
        for kw in [
            "GradientDescentOptimizer",
            "optax.sgd",
            "optax.adam",
            "n_qubits, n_layers, noise_prob = 4",
            "n_qubits = 4",
            "n_qubits = 6",
            "n_qubits = 8",
            "block_size=(14, 14)",
            "block_size=(7, 7)",
        ]
        if kw in src
    ]
    print(f"{fn:22s}: {', '.join(hits)}")

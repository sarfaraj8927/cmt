# Self-contained certificate-first method (branch: `self-contained-certificate-first` / `self-contained-certificate-method`)

This branch presents the **corrected, self-contained research technique** described below, without centering the narrative on earlier incorrect claims.

## Core research question

How can we design the entangling topology of a shallow, data-informed variational quantum neural network so that, for a **chosen local readout** and **circuit depth**, gradients remain meaningfully trainable under realistic noise, while the design is **provably compatible** with a transparent structural certificate and is **validated** by controlled experiments?

## Method (summary)

- **Observable- and depth-aware model:** layer ansatz on a graph \(G\), loss from a specified observable \(O\); define the depth-\(L\) **causal cone** of \(\operatorname{supp}(O)\). Parameters outside the cone contribute **exactly zero** gradient in the idealized Heisenberg/cone model used here.
- **Certificates (enforced by construction):**
  - **Cluster/block certificate:** if every entangling edge lies inside clusters of size \(\le b\), then \(\dim g \le 2\sum_c 4^{|c|}\le 2K\cdot 4^b\) (sharp in the all-covering case).
  - **Cone certificate:** support confined to the depth-\(L\) ball; bounds in terms of algebra (or cone∩cluster algebra) inside that ball; favorable regimes when the cone stays inside a small cluster region.
- **Data-driven construction:** centred Pearson correlations from training data; greedy edge addition only while cluster budgets (and/or cone budgets, in cone-designed variants) are satisfied; emit a **certificate record** with the graph.
- **Controlled evaluation:** proper splits/seeds/paired draws and uncertainty; **match noise budgets** when comparing topologies by \(|E|\); separate on/off-cone parameters; report variance proxies, scaling, and task metrics with honest limits.

## What is in this repository (relevant artifacts)

- Formal theory (Lean 4 + Mathlib): `RequestProject/`, `Main.lean`, `lakefile.toml`, `lean-toolchain`.
- Experiments: `pennylane_cmt/`, `cmt_exp/`, notebooks, `results/`, `verification/`.
- Manuscripts/slides/docs: `manuscript/`, `presentation/`, plus top-level `README.md`, `NARRATIVE.md`, `RESULTS*.md`, `EXPERIMENTS.md`, `PRESENTING_HONESTLY.md`, etc.

This branch contains the **same full working tree** as `main` at the time of branching, organized around the self-contained technique above. See the files listed in the top-level `README.md` for entry points.

# The manuscripts

`cmt-qnn-full.tex` / `cmt-qnn-full.pdf` is the **complete research manuscript**, and is the version
to read and to submit.  It is a single self-contained document in three parts.  Part I states the
question and carries the whole chronological literature review (1972--2026) inside the manuscript
itself, ending with the four gaps, the way each element of the method is forced by one of them, the
positioning table against the nearest prior work and the chronological index of every work cited.
Part II is the mathematical development: the Weyl/symplectic setting with the four algebraic facts
everything rests on, the connectivity theorems (sparsity and bounded degree bound nothing), the
bounded-cluster criterion with its dimension counts, the capacity-constrained extractor, the
conditional variance and shot-complexity bounds, the causal-cone refinement together with its
Heisenberg correspondence, and the noise statements with the gate-count confound quantified.  Every
theorem, proposition, lemma and corollary is stated and proved in ordinary mathematical prose;
nothing is deferred to a companion note.  Part III gives the measurement protocol with the
estimator facts proved, the seven experiments with all tables and figures, an explicit statement of
what is established and what is not, the reproducibility record and the conclusion.  Build with
`tectonic manuscript/cmt-qnn-full.tex` from inside `manuscript/`.

The files below are the earlier, separate artefacts out of which that manuscript was assembled.
They are retained as a record and are superseded by `cmt-qnn-full.tex`.

`cmt-qnn.tex` is the earlier **paper**: it presents the work as a single body of research, from the
question (which structural property of the entangling topology controls trainability?) through the
cluster criterion, the extractor, the causal-cone theory, the noise statements and the seven
experiments.  It refers to no unpublished document of our own: where the paper argues against a
structural proxy (sparsity, bounded degree, gate count, a global-algebra bound that is neither
finite-depth nor readout-specific, noise
resilience from sparsity), it argues against the proxy as it appears in the published literature,
with the citation given ("Which structural proxies are available", the noise section, and the
conclusion).  This is the version to read and to submit.

The paper now also carries the 2025 and 2026 literature, at the points of the argument where it
bears: the consolidation of the dynamical Lie algebra and the standing simulability objection in
§1.1; the current edge-budget design proposals in §1.2 and at the head of §3; the reports that the
global algebra is an incomplete descriptor in §1.2 and at the head of §7; the causal cone as a
2025--2026 design heuristic in §7; noise-induced plateaus beyond unital noise in §8; and the
simulability question, stated as open, in §4, §11 and the conclusion.  No theorem, table entry or
experimental conclusion depends on any of them.  `CITATION_PLACEMENT.md` §5 is the record.

`cmt-qnn-proofs.tex` / `cmt-qnn-proofs.pdf` / `cmt-qnn-proofs.txt` is the **proofs companion**: a
self-contained note that writes out, in ordinary mathematical prose, a complete proof of every
theorem of the paper --- the connectivity induction with its invariant stated, the cluster and
cone-cluster dimension counts, the extractor's loop invariant, the conditional variance and shot
bounds with their hypotheses made visible, the exact off-cone vanishing, and the noise statements
--- preceded by the four Pauli-algebra facts everything rests on.  Each result is printed in the
exact form in which it is machine-checked, next to its label key in `cmt-qnn.tex` and the name of
the Lean declaration; the three places where the written and the formal statement need a comment
(the phase convention, what the combinatorial cone models, and the 2-design hypothesis) are
flagged in remarks.  The `.txt` file is the same document in plain text.  Build with `tectonic
manuscript/cmt-qnn-proofs.tex`.

`cmt-qnn-revised.tex` / `cmt-qnn-revised.pdf` is an **internal working document, not part of the
paper**: it restates the same results in the form of a point-by-point revision of an earlier
internal draft.  Because that draft is not published research, nothing in the paper depends on it
and it should not be circulated or cited; the file is retained only as a record of how the
statements reached their present form.

`literature-review.tex` / `literature-review.pdf` is a **chronological literature review** written
as a companion to the paper: how the design vocabulary for variational circuits was built up
between 1972 and 2026, what each stage of the barren-plateau literature removed from it, the four
gaps that history left open, how those gaps become the paper's research questions, and how each
element of the method (combinatorial criterion, capacity-constrained extractor, causal-cone
refinement, iso-resource protocol, machine-checked proofs) is forced by one of them.  It closes
with a positioning table against the nearest prior work and a chronological index of every work
cited.  It contains no results of its own.

It now includes a section on the 2025 landscape (consolidation of the dynamical Lie algebra as the
descriptor of record, the hardening of the simulability objection, and noise-induced plateaus
beyond unital noise) and one on the 2026 landscape (the expressivity--trainability paradox, the
global algebra as an incomplete descriptor, and causal cones and data-driven structure as design
heuristics), with the corresponding rows added to the positioning table and the chronological
index.  The bibliographic details of the 2025 and 2026 entries have not been checked against the
primary records; the review carries a *Note on bibliographic verification* listing exactly which
entries to confirm before submission.

`CITATION_PLACEMENT.md` records, for each recently added reference, exactly where in `cmt-qnn.tex`
it is cited, why it belongs there, and what the citing sentence says --- together with the
bibliographic details that should be confirmed before submission.  The 2025/2026 entries and the
simulability paper are covered by its §5; their bibliographic details have not been checked
against the primary records and must be verified before submission.

The paper and the revision-style document are backed the same way: nothing is asserted without
one of the two backings below, and each
kind is marked:

* a theorem, proposition or lemma carries a *Machine-checked:* line with the name of the Lean
  declaration that proves it (index in Appendix A of the paper);
* a number in a table carries the JSON file it was read from.

## Building

```
tectonic manuscript/cmt-qnn-full.tex             # the complete manuscript (submit this)
tectonic manuscript/cmt-qnn.tex                  # earlier paper
tectonic manuscript/cmt-qnn-revised.tex          # internal working document
tectonic manuscript/literature-review.tex        # the chronological literature review
```

The figures are not committed as hand-made images; regenerate them from the results with

```
python -m pennylane_cmt.make_figures --results results --outdir manuscript/figs
```

## Topic → evidence map

| topic | proved in | measured in |
|---|---|---|
| sparsity and degree do not bound the algebra | `Reach.lean`, `DLA.lean`, `Connectivity.lean` | — |
| chain-built = nonempty and internally connected | `Connectivity.lean` (`Conn.chainBuilt_iff_connectedOn`) | — |
| combinatorial cone vs. Heisenberg-evolved observable | `Heisenberg.lean` (`Heis.circuitConj_mem_coneSpan`) | — |
| why a locality-based counting argument cannot bound it (Moore bound, counting step) | `DegreeDiameter.lean` | — |
| cluster criterion | `Corrected.lean`, `BlockCount.lean`, `Blocks.lean` | `results/exp1_topology_n*.json` |
| extractor and correlation statistic | `Clustering.lean`, `Correlation.lean`, `Cooccurrence.lean` | `results/exp1_topology_n16.json` |
| variance and shot bounds | `Corrected.lean`, `Sampling.lean` | `results/exp2_*.json` |
| causal-cone theory (observable and depth) | `Cone.lean`, `ConeBlocks.lean`, `Connectivity.lean`, `OutOfCone.lean`, `ClusterCone.lean`, `Heisenberg.lean` | `results/exp6/`, `results/exp6_summary.json` |
| noise | `Noise.lean`, `Corrected.lean`, `NoiseBudget.lean` | `results/exp3_noise_sweep.json` |
| measurement protocol | `Estimator.lean`, `Implementation.lean` | all of `results/` |
| iso-resource experiment | `NoiseBudget.lean` (`channels_eq_of_card_eq`) | `results/exp5_isoresource_*.json` |
| scaling of the cone predictor, off-cone parameters | `Cone.lean`, `OutOfCone.lean` | `results/exp6/`, `results/exp6_summary.json` |
| learning and the price of the cluster budget | `BlockCount.lean`, `Connectivity.lean` (`Conn.cut_edges_restore_full_algebra`) | `results/exp7/`, `results/exp7_summary.json` |

## Follow-up manuscript (extension into the noisy / partially-protected regime)

`cmt-qnn-ft.tex` / `cmt-qnn-ft.pdf` --- *Spacetime Locality of Gradients under Protection:
Off-Cone Noise Insensitivity and the Feedforward Cone*.  An extension of the causal-cone results
of the main paper.  Part I lifts the cone theorem from generators to arbitrary channels (off-cone
noise leaves loss and all gradients exactly unchanged, and can be deleted from anywhere in the
circuit), and turns it into a non-uniform protection budget.  Part II shows the unitary cone bound
fails under mid-circuit measurement with classical feedforward, by explicit counterexample, and
replaces it with a cone taken in the interaction graph augmented by classical fan-out edges.
Part III frames the remaining questions.  Machine-checked in
`RequestProject/Channels.lean`, `RequestProject/Adaptive.lean` and
`RequestProject/ProtectionBudget.lean`; the step plan and status are in `cmt-qnn-ft-PLAN.md`.
Build with `tectonic manuscript/cmt-qnn-ft.tex`.

# Response to the citation-forensics review

This note records, point by point, what was changed in response to the citation review of the
literature review and the slides, and what was added on the formal side to support the corrected
novelty claim.

Files touched:

* `manuscript/literature-review.tex` (+ recompiled `literature-review.pdf`)
* `manuscript/cmt-qnn-full.tex` (+ recompiled `cmt-qnn-full.pdf`)
* `presentation/cmt-qnn-slides.tex` (+ recompiled `cmt-qnn-slides.pdf`)
* `RequestProject/Novelty.lean` (new, machine-checked, no `sorry`)

Older drafts (`cmt-qnn.tex`, `cmt-qnn-revised.tex`, `cmt-qnn-proofs.tex`) are superseded by
`cmt-qnn-full.tex` and were left untouched, so that the record of what the earlier versions said is
preserved.

---

## The headline correction: Gap 3

**Old wording.** "The observable is missing from the structural bounds" / "the global DLA is
observable-blind" / "any graph-level criterion inherits that blindness".

**Why it is too strong.** The 2024 Lie-algebraic variance theory is observable-dependent. Ragone et
al.'s decomposition of the loss variance contains projections and purities of both the input state
and the observable; Fontana et al. give, for Lie-algebra-supported ansätze, an exact
gradient-variance expression of the shape
`GradVar = ‖H‖²‖O‖²‖ρ_g‖² / d_g²`, generalized across simple components, with the observable
entering through its projection into the relevant components.

**New wording.** Gap 3 is now stated as *no finite-depth, graph-local, observable-specific
certificate*: the existing results are stated for the algebra of the **whole circuit**, so (i) they
take the same value on two topologies generating the same algebra, and (ii) they carry no dependence
on the finite depth at which the circuit is run. The review now says explicitly that these theories
are **not** observable-blind, and that no such claim is made.

**Formal backing added.** `RequestProject/Novelty.lean`:

* `CMT.Novelty.global_dla_does_not_determine_finite_depth_cone` — for `1 ≤ L` and `L + 1 < n`, the
  chain and the star on `n` qubits both satisfy `4^n - 1 ≤ dim g`, while the depth-`L` causal cone of
  the readout qubit has at most `L + 1` qubits on the chain and all `n` on the star; hence the cone
  bound `dim c ≤ 2·4^(L+1)` holds on the chain and not on the star. No quantity computed from the
  global algebra separates the two.
* `CMT.Novelty.cone_certificate_is_observable_specific` — on the star, at one layer, the hub readout
  has a cone of `n` qubits while any leaf readout has a cone of at most `2`, giving `dim c ≤ 2·4²`
  uniformly in `n`. Same topology, same depth, same gate count, same global algebra; only the
  observable differs.
* Supporting: `CMT.Novelty.finrank_cmtDLA_star_ge` (the star also generates the full `su(2ⁿ)`).

Both are proved from the existing development, build cleanly, and use only the standard axioms
(`propext`, `Classical.choice`, `Quot.sound`). The same two statements are now also in the
manuscript as Corollaries `cor:globalinsufficient` and `cor:obsspecific` in the cone section.

---

## Point-by-point

| # | Referee point | Verdict accepted | Change made |
|---|---|---|---|
| 1 | McClean et al. 2018 — barren plateaus | correct, but do not imply every expressive circuit satisfies the theorem | Hypotheses now quoted with the result: a specified random-circuit ensemble, with the 2-design behaviour of the blocks on one side of the differentiated gate driving the plateau; "expressive in a loose sense does not invoke the theorem" added. |
| 2 | Cerezo et al. 2021 — cost dependence | strongly supported | Retained essentially as written. |
| 3 | Uvarov & Biamonte 2021 — causal cone is prior work | review understated prior work, therefore overstated novelty | New paragraph "The causal cone becomes a defined object (2021)": their Definition 4 defines the causal cone of a Pauli string; their bound `Σ_i c_i² 3^{-|Ĉ(h_i,U)|}` carries the cone size in the exponent; the review now states in italics that the cone, and bounding a variance by its size, are prior work. Timeline entry, positioning table and slides updated to match. |
| 4 | Larocca et al. 2022 — DLA | core claim supported; the "TFIM vs equally local full su(2ⁿ)" wording needs a direct citation | Attribution split three ways: the general point (controllability, not locality, fixes the algebra) to Larocca et al. 2022; the polynomial/exponential split for 2-local spin families on a line to the later classification literature (Wierichs, Aguilar-Janita, Larocca, Cerezo, arXiv:2309.05690, added to both bibliographies); the extreme graph-level form (every connected topology gives the full `su(2ⁿ)`) is proved here rather than quoted. |
| 5 | Ragone et al. 2024 | the observable *is* in the variance expression | New paragraph making this explicit in both the review and the manuscript. |
| 6 | Fontana et al. 2024 | contradicts the strong form of Gap 3 | Eq. (17)-shape formula and Theorem 2.9 generalization quoted; the "inherits that blindness" sentence deleted and replaced by the finite-depth / graph-local / observable-specific formulation. |
| 7 | Pesah et al. 2021 — QCNN | correct, but "first architecture" is a priority claim | Reworded to "an early architecture carrying a rigorous polynomial gradient-scaling guarantee", with a parenthetical saying why "first" is avoided. Timeline and slides updated. |
| 8 | Wang et al. 2021 — noise | main conclusion correct; avoid "every ansatz and every initialization" | Reworded to: under a specified model of local Pauli noise, at depth growing linearly in `n`, for a generic ansatz encompassing QAOA and UCC. Applied in the literature review, in the manuscript's literature section and in its noise section, and in the slides. |
| 9 | Sim et al. 2019 — expressibility | strongly supported | Unchanged. |
| 10 | QIDA — data-derived topology | good positioning | Unchanged; the new novelty section states explicitly that data-derived topology is prior work. |

---

## The novelty statement now used

A new section, *Novelty, stated defensibly* (`sec:novelty` in the literature review), lists the three
claims that must **not** be made (cones are new; the Lie-algebraic theory ignores observables; nobody
derived topology from data — all three false), and states the claim that is made:

> classical data → capacity-constrained topology → graph certificate → finite-depth cone →
> observable-aware variance bound,

with every arrow a proved implication, plus the iso-resource protocol and the machine-checked proofs.

## The slogan

Replaced everywhere:

* old: "the algebra generated inside the causal cone of the measured observable — not the gate count,
  not the degree, not the global dynamical Lie algebra";
* new: "for the finite-depth, local-readout setting studied here, the structural quantity that
  controls the gradient variance is the algebra accessible inside the readout's causal cone, rather
  than gate count, degree, or the global dynamical Lie algebra alone."

The qualification is load-bearing and is now tied to a proved statement: on the star, a global (hub)
readout has a cone equal to the whole register after one layer, so the rule gives nothing beyond the
global bound there (`CMT.Novelty.cone_certificate_is_observable_specific`).

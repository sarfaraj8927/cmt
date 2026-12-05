# Citation placement map

Which new reference goes where in `manuscript/cmt-qnn.tex` (the self-contained manuscript), why it
belongs there, and exactly what the surrounding sentence has to say. Section and theorem numbers
are those of the current build of `manuscript/cmt-qnn.pdf`.

All placements listed under "Status: inserted" are already in the `.tex` file; the manuscript
rebuilds with no undefined references and no overfull boxes.

---

## 1. Mandal, Daughtry & Mucciolo (2026) — `\cite{mandal2026separation}`

> S. Mandal, M. Daughtry, and E. R. Mucciolo, "Separation of Statistical Complexity and
> Trainability in Variational Quantum Circuits," arXiv:2606.18580 (2026), University of Central
> Florida.

**Scope of the cited work, as it bears on ours.** Its main question is a different one: whether
random-matrix-like diagnostics of *statistical complexity* imply untrainability. Its Appendix B
carries the part that overlaps with us, and carries it informally, as a short interpretive aside
supporting the main argument:

* at fixed circuit depth, the gradient of a local parameter receives contributions only from
  Hamiltonian terms inside that parameter's causal light cone;
* the Lie-algebra directions the circuit can actually reach at that depth grow linearly with the
  system size, not exponentially.

Those two statements are, respectively, our Theorem 7.2 (causal-cone confinement) together with
its sharp form Theorem 7.11 (off-cone gradients are exactly zero), and our Theorem 7.3 (the
observable-aware cone dimension bound) together with Corollary 7.5 (the depth-only chain
guarantee, uniform in the qubit number). The overlap is genuine and independent, so it must be
acknowledged; the difference is in status and in scope, and the manuscript says so explicitly.

### 1a. §7 (`sec:cone`), immediately after Theorem 7.3 — primary placement

**Status: inserted** (paragraph beginning "The physical content of Theorems 7.2 and 7.3 has an
independent, informal precedent…", between Theorem 7.3 and Theorem 7.4).

It states the overlap in their terms, maps each of their two observations onto the corresponding
numbered theorem here, and then states four differences, in this order:

1. **Role.** For them it is a two-page interpretive aside in service of a different question (why
   random-matrix-like complexity diagnostics need not imply barren plateaus); here it is the
   paper's central object.
2. **Status.** Theirs is stated informally, with no proof; ours is proved and machine-checked
   (every cone theorem carries its Lean declaration names).
3. **Refinement.** The cone–cluster bound (Theorem 7.7), in which clusters are counted *inside*
   the cone and which is the quantity our experiments use as a predictor, has no counterpart in
   their treatment.
4. **Evidence.** We validate the cone predictor across 72 iso-resource configurations
   (§10.6/Experiment 6), where it orders the measured gradient variances perfectly while the
   global dimension is at chance, rather than asserting the mechanism qualitatively.

*Do not* place it at Theorem 7.7 or later: the overlap is with 7.2/7.3/7.11 only, and putting it
at 7.7 would blur the one point on which we are strictly ahead.

### 1b. §1.2 (`sec:proxies`), in the observable-dependence discussion — context placement

**Status: inserted** (one sentence appended to the paragraph that ends "§7 is where it enters").

Purpose: so that §7 does not read as though the light-cone idea arrived with no 2026 context. The
sentence names the authors, says what they observe and in service of what question, and says in
the same breath that §7 makes the mechanism this paper's central object, proves it, refines it and
measures it. It is deliberately one sentence — the full comparison lives in §7.

### 1c. References list

**Status: inserted** as entry **[11]**, immediately after the Fontana/Ragone Nature Communications
2024 pair ([9], [10]) that it also leans on, and before Larocca et al. This is both the numerically
and the thematically right slot: the shared ancestry is the Lie-algebraic barren-plateau theory.

**Note on [9].** The pre-existing entry [9] carried Fontana's author list with Ragone's title and
article number. The two Nature Communications 2024 papers are now separated:

* **[9]** E. Fontana et al., "Characterizing barren plateaus in quantum ansätze with the adjoint
  representation," *Nat. Commun.* **15**, 7171 (2024);
* **[10]** M. Ragone et al., "A Lie algebraic theory of barren plateaus for deep parameterized
  quantum circuits," *Nat. Commun.* **15**, 7172 (2024).

Both are now cited together at the two places in §1 where the Lie-algebraic variance theory is
invoked. Later entries shift by three positions; nothing else in the text refers to references by
number.

### Where *not* to cite it

* Not in the abstract: the abstract states our own results and their scope.
* Not in §8 (noise). Their argument is depth/light-cone-based and says nothing about the
  noise-induced plateau, which is a statement about the channel.
* Not in §11 ("what is established, and what is not"). Their aside is not evidence for or against
  any of our claims; it is a concurrent, informal statement of one mechanism.

---

## 2. QIDA (2023) — `\cite{qida2023}`

> "Quantum information driven ansatz (QIDA)," arXiv:2309.15287 (2023): entangling structure for
> molecular ansätze built directly from mutual-information matrices.

**Scope, as it bears on ours.** QIDA is the cleanest existing precedent for the "data picks the
topology" half of our setup: a pairwise information statistic of the problem is computed first and
the entangling gates are then placed where that statistic is large. Our extractor differs in the
statistic (centred correlation of classical features rather than mutual information of an
approximate molecular wavefunction) and, decisively, in that it is *capacity-constrained*, so that
the cluster criterion of §4 holds for the produced graph by construction. But the mapping idea
itself is not new with us and should not read as though it were. One clause, twice, is the right
weight.

### 2a. §1.2 (`sec:proxies`), end of the subsection

**Status: inserted** (short paragraph: deriving the entangling layout from a pairwise statistic of
the data is not new — QIDA already builds molecular entangling structure from mutual-information
matrices — and what is at issue here is not the mapping but what it can be made to certify).

### 2b. Opening of the extraction section (`sec:extractor`, §5 in the current numbering — the
"data picks the topology" section the request refers to as §4)

**Status: inserted** as a two-sentence lead-in before §5.1, acknowledging QIDA as established
practice and framing the section's actual contribution as the choice of statistic plus the
capacity constraint.

### 2c. References list

**Status: inserted** as entry **[12]**, immediately after Mandal et al.

### Where *not* to cite it

* Not in §4 (`sec:cluster`, the cluster criterion). That section is about what bounds the algebra,
  not about where the edges come from.
* Not in the contributions list: the contribution claimed there is the capacity constraint and the
  centred statistic, and QIDA bears on neither.

---

## 3. Summary table

| Reference | Placement | Form | Status |
|---|---|---|---|
| Mandal, Daughtry & Mucciolo 2026 [11] | §7, after Theorem 7.3 | Full paragraph: overlap with Thms 7.2/7.3/7.11, then four stated differences (role, proof status, Thm 7.7 refinement, 72-configuration validation) | inserted |
| Mandal, Daughtry & Mucciolo 2026 [11] | §1.2, observable-dependence paragraph | One sentence | inserted |
| Mandal, Daughtry & Mucciolo 2026 [11] | References, after the 2024 Nature Comms pair | `\bibitem{mandal2026separation}` | inserted |
| QIDA 2023 [12] | §1.2, end of subsection | One short paragraph / clause | inserted |
| QIDA 2023 [12] | §5 (extraction), opening | Two-sentence lead-in | inserted |
| QIDA 2023 [12] | References, after [11] | `\bibitem{qida2023}` | inserted |
| Fontana 2024 [9] / Ragone 2024 [10] | References; cited together in §1.1 and §1.2 | Split into two correct entries | inserted |

---

## 4. Bibliographic details to confirm before submission

These entries were typeset from the details supplied with the request and from the arXiv
identifiers; the project has no way to check them against the arXiv record, so verify before
submission:

* **arXiv:2606.18580** — author list, exact title capitalization, and whether a journal version
  exists by the time of submission. The section number of the light-cone material (given here as
  Appendix B) should also be re-checked against the current version, since appendix numbering
  changes between arXiv versions; the §7 paragraph names it explicitly.
* **arXiv:2309.15287** — the author list is given as D. Materia, L. Ratini and L. Guidoni and the
  title in the shortened form "Quantum information driven ansatz (QIDA)"; confirm both, and
  replace the arXiv entry with the journal reference if one has appeared.
* **[9]/[10]** — the two Nature Communications 2024 article numbers (7171 for Fontana et al., 7172
  for Ragone et al.) are given from the manuscript's own prior entry and should be checked once.

A separate, self-contained chronological literature review of the whole field as it bears on this
work — including these references in their historical place — is in
`manuscript/literature-review.tex` / `.pdf`.

---

## 5. The 2025 and 2026 entries: now in the paper as well as in the review

These fifteen references (the simulability paper of 2023--2024 and the fourteen 2025/2026 works)
first entered the project through `literature-review.tex`, where they appear in historical order.
They are now also cited in the paper, `cmt-qnn.tex`, each at the one place in the argument where it
bears on a claim we make. The table below is the authoritative record of those placements.

| Key | Place in `cmt-qnn.tex` | What the citing sentence claims |
|---|---|---|
| `dealcantara2025`, `dlagen2025` | §1.1 Context, after the Lie-algebraic variance sentence | The DLA has been consolidated as the descriptor of record and extended from optimization to generalization; this is why the algebra is the natural design target |
| `cerezo2024rethink` | §1.1 Context (new paragraph); §4 (`\paragraph{The simulability objection.}`); §11 *Not established*; §12 Conclusion | Every polynomial algebra bound must answer the simulability objection; we do not settle it, and say so in all four places |
| `paradox2026`, `tradeoff2026` | §1.1 Context; §4 simulability paragraph; §12 Conclusion | The tension is now discussed as an expressivity--trainability paradox; our results separate two algebras of the same circuit rather than trading one quantity off against another |
| `sparselong2026`, `taskaligned2026`, `pdecone2026` | §1.2 (`sec:proxies`), first paragraph; §3 (`sec:whyfails`) lead-in | Structural defences against plateaus are still proposed in the edge-budget vocabulary; §3 is the negative result about that class |
| `jordanlie2026`, `shallowqaoa2026`, `observableset2026` | §1.2 observable-dependence paragraph; §7 (`sec:cone`) opening | The global DLA is reported incomplete from several directions; §7 supplies the mechanism (depth-conditionality, exact off-cone vanishing), proved |
| `zhang2025datadriven`, `qmcnet2026` | §1.2, the QIDA paragraph | Data-driven / data-aware ansatz design is an active line; the mapping is not our contribution, the capacity constraint is |
| `wang2025hybrid`, `tradeoff2026`, `pdecone2026` | §7, paragraph after the Mandal comparison | The cone appears in 2025--2026 as a design intuition; what §7 adds is the cone as a combinatorial object with a proved bound and a falsifiable prediction |
| `singkanipa2025` | §8 (`sec:noise`), opening paragraph | Noise-induced plateaus extended beyond unital noise, so the no-immunity result is not an artefact of the unital model; also why amplitude damping is one of the two noise models measured |

### What the paper does *not* do with them

None of these references is cited in support of a technical statement of the manuscript. No
theorem, no number in a table and no experimental conclusion depends on any of them: each is cited
only for what its title and abstract assert about the state of the field, or as the prior work
against which one of our own statements should be read. In particular:

* none appears in the abstract, which states our own results and their scope;
* none appears in the *Established (proved)* or *Established (measured)* paragraphs of §11;
* the simulability question is stated as open in all four places where `cerezo2024rethink` is
  cited, and the manuscript claims only the structural separation it actually proves --- that on
  one and the same chain topology the global algebra is the full su(2^n) while the cone algebra is
  bounded in the depth alone (Theorem 3.1 with Corollary 7.5).

### Bibliographic details to confirm

Unchanged from the review, and now applying to the paper's bibliography too. The details of the
fourteen 2025/2026 entries --- author lists, exact titles (four are recorded truncated, as
supplied), arXiv identifiers, venues, volume and page numbers --- were supplied with the request
and could not be checked against the arXiv or journal record from this project. The same holds for
the arXiv identifier of `cerezo2024rethink`. Each must be verified, and the one-line
characterizations re-read against the actual abstracts, before submission. The literature review
carries the same warning in its *Note on bibliographic verification*.

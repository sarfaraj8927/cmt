# Summary of changes for run 153c6da7-b24c-4614-99c8-8d0f6c610814
Presenting CMT-QNN as experimental research, with the cone-constrained topology as your proposed method, is a sound framing, and it suits what you have. The claims become hypotheses tested by controlled simulations, and the Lean proofs become supporting analysis rather than the core of the paper. The full answer is in the new file `GAINS_AS_EXPERIMENTAL_RESEARCH.md`. Every number in it is copied from the existing results (`RESULTS_CAUSAL_CONE.md`, `results/cone/`); I ran no new experiments. I rebuilt the whole Lean project for this answer: it builds with no `sorry` and adds no axioms.

**The proposed method.** Use the centred Pearson correlation between features. Take candidate edges from strongest to weakest correlation, and admit one only if the readout's depth-L causal cone (the qubits that can affect the readout within L layers) stays within `k` qubits.

**What supports the method.** The defaults are 8 qubits, 4 layers, readout Z₀, BreastMNIST, 150 paired draws and 95% bootstrap intervals.
- **Gradient variance (main result):** 6.1× the dense ansatz at 10% noise with matched noise on the readout's cone (CI 4.8–8.3), and 12.6× with no noise. The 49,164× figure appears only under the abstract's unmatched noise protocol, so always quote it with that label.
- **Scaling:** the noiseless advantage grows from 2.0× at 4 qubits to 86.6× at 14 qubits.
- **Off-cone gradients:** parameters outside the cone have zero gradient to machine precision (≤3.4e-16), with or without noise.
- **Ranking designs:** cone size ranks the designs correctly on 11/11 comparable pairs; whole-circuit algebra size does so on only 9/14.
- **Mechanism (ablation):** designs with 4, 5 and 16 gates but the same cone give identical gradient statistics. The cone is what matters, not sparsity.
- **Training under noise:** at 10% noise, with no bias term, the dense ansatz does not train (−1.1%), while the cone designs reduce the loss by 3.2–10.7%.
- **Gate count:** the proposed design removes 82.1% of entangling gates, and its cone algebra is certified to have dimension ≤ 32 against 65,535.

**What must also be reported:**
- Without noise, the dense ansatz trains more in circuit-only training (24.2% vs 17.5%).
- With a bias term at 10% noise, every design ends at the majority-class accuracy (0.731).
- Noiseless accuracy gains are small.
- The k = 3 variant fails at 10% noise.
- The original "35×" and "4.6× faster convergence" are not reproduced.
- The theoretical bound is not tight.
- The method only helps with a local readout.

**Not yet done, and likely to be asked by reviewers:**
- A random graph with the same cone as a control. Without it, the experiments cannot yet show that using the data correlations adds anything beyond the cone constraint itself.
- Comparison against published barren-plateau mitigation methods.
- At least 5 seeds with significance tests.
- A sensitivity study over `k` and `L`.
- Noisy runs beyond 8 qubits.
- Shot noise and real hardware. The committed GPU/IQM run used a CPU and an emulated IQM device, so it is a rehearsal only.

The file also gives a contribution list and a draft abstract written for the experimental framing.

# Summary of changes for run b7a403c3-66a1-468e-8b4d-61370de564cb
I added a complete, runnable experiment suite in `cmt_exp/`, covering both stacks you asked for — NVIDIA CUDA and real IQM hardware — over the same topologies, the same ansatz and the same estimators, so simulated and measured numbers are directly comparable. The full operating manual is `EXPERIMENTS.md`; a guided walkthrough is `notebooks/cmt_cuda_iqm_experiments.ipynb`; the package map is `cmt_exp/README.md`.

**Shared layer (`cmt_exp/common/`).** One design set both stacks read, so no run invents its own graphs: the data-derived cone-constrained design and its expressive twin (same cone, 5× the gates), chain and star (same global Lie algebra, maximally different cones), ring, matching and dense. Result files are stamped with commit, library versions, host and GPU. Variance estimators subtract the sampling noise floor (law-of-total-variance for trajectories, the exact `(1−⟨Z⟩²)/N` term for shots) instead of assuming it negligible.

**CUDA stack (`cmt_exp/cuda/`).** Device resolution across `lightning.gpu` (cuQuantum/cuStateVec), `lightning.kokkos`, Torch-CUDA `default.mixed` and a CPU fallback, with `--require-gpu` to make a fallback an error. Three simulation modes — statevector with adjoint gradients, exact density matrix, and Pauli-trajectory unravelling for noisy runs beyond ~13 qubits. Experiments: G5 validation (adjoint vs parameter shift, trajectory vs density matrix, GPU vs CPU), G0 gradient-timing benchmark, G1 off-cone zeros, G2 variance vs noise under three noise-budget protocols (unmatched / globally matched / cone-matched) with paired bootstrap ratios, G3 scaling in qubit number with a geometric fit, G4 training under identical budgets, plus `run_all`.

**IQM stack (`cmt_exp/iqm/`).** Backends via `iqm-client[qiskit]`: `iqm:<device>` for Resonance or an on-premises server (token from `IQM_TOKEN`/`IQM_TOKENS_FILE`), IQM's fake backends and Aer for offline rehearsal on the identical code path. The topology is designed *inside* the coupling map, compiled once as a parametric circuit at a fixed layout, and the causal cone is recomputed from the compiled circuit — a run where routing changed the executed interaction graph is flagged and does not claim the certificate. Gradients by parameter shift, tensored readout-error mitigation from `|0…0⟩`/`|1…1⟩` calibration, optional measurement twirling, batched submission, and full circuit/shot accounting with `--dry-run` costing. Experiments: H0 device/layout/calibration report, H1 off-cone gradients against their shot-noise error bars, H2 measured gradient variance with the shot floor subtracted, H4 device-versus-exact-simulator cross-check (correlation, fitted contraction and effective noise level), H3 SPSA training on the device, plus `run_all`.

**Ready to run.** `pip install -r cmt_exp/requirements-cuda.txt` and `-iqm.txt`; `python -m cmt_exp.selftest` (9 checks, all passing here); `scripts/run_cuda.sh`, `scripts/run_iqm.sh`, `scripts/slurm_cuda.sbatch`, `scripts/Dockerfile.cuda`. `python -m cmt_exp.report` turns both result sets into one Markdown report.

**A complete execution is committed** in `results/cuda/`, `results/iqm/` and `results/REPORT_RUNS.md`. Because this machine has no GPU and no IQM account, that run used the CPU fallback and the `fake:apollo` backend; the report says so in its own header, so treat it as a rehearsal and a reference for the file formats, not as a GPU or chip measurement — the same commands with `lightning.gpu` and `--backend iqm:<device>` overwrite those files with the real ones. In that run: off-cone gradients came out at 3e-16 in simulation and consistent with zero at ≤2.6σ on the emulated device while on-cone gradients were resolved at 8–30σ; the cone-matched variance ordering matched the cone prediction on every comparable pair; the two designs with equal cones but 3 versus 16 edges agreed to every printed digit; and the dense circuit's variance halved per added qubit (fit base 0.52, R²=0.995) while the cone-constrained design did not decay. No Lean sources were touched, so there are no new build results to report.

# Summary of changes for run c429daac-fe44-478f-a027-9018b0bc5b00
I produced a PowerPoint deck that meets the CMT limit of at most 8 technical slides.

**New file: `presentation/cmt-qnn-slides-8.pptx`** (16:9, native editable PowerPoint text/tables/shapes — not images, so you can edit it directly). It contains 10 slides: the title slide, **exactly 8 technical slides** (each footer is labelled "Technical slide k of 8"), and a references slide; title and references carry no technical content, so the technical count is 8. A rendering, `presentation/cmt-qnn-slides-8.pdf`, is included so you can check the layout without opening PowerPoint.

The 27-slide Beamer talk was compressed into the same narrative, keeping every number and every named machine-checked theorem:
1. The problem (barren plateaus as a property of the entangling topology) and the design question;
2. Literature 1972–2026 and the four gaps;
3. The original CMT hypothesis and what formal verification established — sparsity/bounded degree certify nothing;
4. What does certify: the bounded-cluster bound, its dichotomy, and the causal cone (with the schematic);
5. Proposed method: the cone-constrained extractor, the pipeline and the experimental protocol;
6. Results 1: the five-design family table and gradient variance under the three noise protocols (49,164× / 6.09× / 12.6×), with two figures;
7. Results 2: off-cone zeros, cone vs global ordering (11/11 and 316/316), sparsity as proxy, scaling to n = 14, convergence restated, with three figures;
8. Proved / measured / not established, contributions, limitations, and the one-line take-away.

Every figure is the existing one from `results/cone/figs/`, and the wording keeps the honest framing of the long deck (protocol-dependence of 35×, the 4.6× ratio that does not survive, the not-established items).

The deck is generated by `presentation/make_cmt_pptx.py` (requires `python-pptx`), so the file and its source stay in step — edit the script and re-run to regenerate. `presentation/README.md` now documents both decks, the slide budget, and how to rebuild and export to PDF. All slides were rendered and checked for overflow or overlap. No Lean sources were touched, so there are no new build results to report.

# Summary of changes for run d2ccd004-06f6-4c34-8e6b-c87497b2b844
I created a standalone archive containing every Python and Jupyter notebook file in the project.

- New file: `cmt-code.zip` (~582 KB), committed at the project root.
- Contents: 38 files — the top-level notebooks (`asymptotic-variance-8-qubits.ipynb`, `cmt-barren.ipynb`, `cmt-barren (1).ipynb`, `corrected-cmt-experiments.ipynb`, `critical-noise-threshold-8-qubits.ipynb`, `new-cmt.ipynb`, `sota-1-1.ipynb`, `sota-2.ipynb`), the 27 modules of the `pennylane_cmt/` package, and the 3 scripts in `verification/`.
- The archive preserves the original directory structure under a top-level `cmt-code/` folder, so unzipping gives `cmt-code/pennylane_cmt/...`, `cmt-code/verification/...`, and the notebooks alongside them.
- The zip was verified to be readable with no corrupt entries. Build artifacts and dependency sources were excluded.

The original files remain in place unchanged; no Lean sources or proofs were modified in this step, so there are no new build results to report.

# Summary of changes for run a368fa9c-dea1-4020-bca1-647bbfef6902
I revised the slide deck (`presentation/cmt-qnn-slides.tex`, recompiled to `presentation/cmt-qnn-slides.pdf`, 27 slides) as requested.

**1. Title page (slide 1).** The author line now reads *Sarfaraj Khan, Jasmine Sultana, Soamdeep Singha*, with the affiliation beneath it: *Department of Computer Science, Vidyasagar University, Medinipur, West Bengal 721102*. The short form "Khan, Sultana & Singha (Vidyasagar University)" appears in the running footline, and the PDF metadata carries the three author names.

**2. British English, journal register.** Added `\usepackage[british]{babel}` (which also gives the British date format) and changed the remaining American spellings in the body text — "depolarizing" → "depolarising" in all six places (slide text, architecture diagram, figure captions, limitations). Existing British forms already in the deck (centred, parameterised, optimiser, equalise, labelled, unravelling) were left as they were. Published paper titles in the reference list were left exactly as published, as is standard practice.

**3. Blunt or dismissive wording replaced with neutral, respectful phrasing**, without changing any claim:
- "Degree is useless" → "Degree is uninformative"; "Any connected topology is useless" → "Connectivity alone is uninformative".
- "Step 2 is false, and it takes 3 and 4 down with it" → "Step 2 does not hold, and steps 3 and 4 do not follow"; "What formal checking did to it" → "What formal verification established".
- "Uncovered result 1/2" → "Finding 1/2"; "cheap structure" → "inexpensive structural measures"; "the design knobs people actually turn" → "the design parameters most commonly adjusted".
- "Claims are made under unmatched budgets" → "Comparisons under unmatched budgets"; "Heuristic rules … are cheap to state and easy to believe" → "… are easy to state and widely adopted, yet they carry no guarantee".
- "Why it is the saviour" → "Why it is the right quantity"; "honest about hypotheses" → "with the hypotheses stated explicitly"; "the honest number, and the one a referee will ask for" → "the conservative figure, and the one we recommend for reporting".
- "provably ranks pairs wrongly" → "provably ranks pairs differently from the covariance"; "a 16-gate design fails the 80 % rule" → "does not satisfy the 80 % rule"; "a cut budget buys nothing back" → "does not restore the bound"; "no topology buys immunity" → "confers immunity"; "the original argument's broken link" → "the gap in the original chain of reasoning"; "Limitations (stated before you are asked)" → "Limitations"; "not observable-blind" → "not observable-agnostic"; "not a leap" → "modest rather than substantial".

**4. Final slide.** Slide 27 now contains only "Thank you"; the previous closing text, invitation for questions and summary paragraph were removed.

While checking the rebuild I also fixed two pre-existing layout overflows so that no content is cut off: the "Finding 2" slide and the "Contributions" slide are now set slightly smaller and fit within the frame, and one long theorem name is allowed to wrap. The deck compiles cleanly with `tectonic -X compile presentation/cmt-qnn-slides.tex`; `presentation/README.md` was updated to record the new author line, the British English convention and the thank-you closing slide. No mathematical content, numbers, theorem names or references were altered, and the previously verified Lean development is untouched.

# Summary of changes for run d166f673-0ede-4c17-aebf-638635f425d9
I acted on the citation review: I tightened the wording it flagged and, where the corrected novelty claim needed backing, proved it in Lean rather than just asserting it.

**New machine-checked results** (`RequestProject/Novelty.lean`, builds with no `sorry`, standard axioms only):

- `CMT.Novelty.global_dla_does_not_determine_finite_depth_cone` — for `1 ≤ L` and `L+1 < n`, the chain and the star on `n` qubits *both* have DLA dimension ≥ `4ⁿ − 1`, so no quantity computed from the global algebra separates them, while the depth-`L` causal cone of the readout has ≤ `L+1` qubits on the chain and all `n` on the star; hence the cone bound `2·4^(L+1)` is available on one and not the other.
- `CMT.Novelty.cone_certificate_is_observable_specific` — on one fixed topology at one fixed depth (star, one layer), the certificate depends on which qubit is measured: hub readout sees all `n` qubits, a leaf readout sees at most 2, giving `2·4²` uniformly in `n`. This also formalises the scope caveat: for a global-style readout the cone rule gives nothing beyond the global bound.
- `CMT.Novelty.finrank_cmtDLA_star_ge` — the star also generates the full `su(2ⁿ)`, so the path/star comparison used in the experiments really is a same-global-algebra comparison.

The same two statements are now theorems in the manuscript (`manuscript/cmt-qnn-full.tex`), as corollaries in the cone section with proofs from the existing results.

**Wording corrections applied** (literature review, full manuscript, slides — all recompiled):

- **Gap 3 rewritten.** It is no longer "the global DLA is observable-blind". Both documents now state explicitly that Ragone's decomposition carries projections/purities of the state and observable and that Fontana's exact gradient-variance expression contains the observable, and the gap is restated as: no *finite-depth, graph-local, observable-specific* certificate — a bound stated for the whole circuit's algebra takes the same value on two topologies with the same algebra and carries no depth.
- **Uvarov–Biamonte credited properly.** A new paragraph records that their Definition 4 defines the causal cone of a Pauli string and that their variance bound `Σ cᵢ² 3^{−|Ĉ(hᵢ,U)|}` carries the cone size in the exponent; the text now says in italics that the cone, and bounding variance by its size, are prior work. Timeline, positioning tables and slides updated to match.
- **McClean:** hypotheses (specified random-circuit ensemble, 2-design behaviour of the blocks) now quoted with the result; "expressive in a loose sense does not invoke the theorem" added.
- **Larocca / TFIM:** attribution split — the general point (controllability, not locality, fixes the algebra) to Larocca et al. 2022; the polynomial/exponential split for 2-local spin families on a line to the later classification work (added to both bibliographies); the extreme graph-level form proved here rather than quoted.
- **Pesah:** "first architecture with a proved favourable gradient scaling" → "an early architecture carrying a rigorous polynomial gradient-scaling guarantee", with a note on why "first" is avoided.
- **Wang:** "every ansatz and every initialization" → the stated local-Pauli-noise model, at depth linear in `n`, for the generic ansatz class covering QAOA and UCC. Applied in the literature, noise and conclusion sections.
- **Slogan rescoped** everywhere to: "for the finite-depth, local-readout setting studied here, the structural quantity that controls the gradient variance is the algebra accessible inside the readout's causal cone, rather than gate count, degree, or the global DLA alone."
- **New section "Novelty, stated defensibly"** in the literature review: the three claims that must not be made (cones are new; the Lie-algebraic theory ignores observables; nobody derived topology from data — all false), followed by the claim that is made, the data → capacity-constrained topology → graph certificate → finite-depth cone → observable-aware bound chain with every arrow a proved implication, plus the iso-resource protocol.

`manuscript/REFEREE_RESPONSE.md` records the point-by-point mapping from each review item to the change made. Earlier drafts (`cmt-qnn.tex`, `cmt-qnn-revised.tex`, `cmt-qnn-proofs.tex`) were left untouched so the earlier record is preserved; the corrections are in `cmt-qnn-full.tex`, `literature-review.tex` and the slides. The whole Lean development builds cleanly and contains no `sorry` and no added axioms.

# Summary of changes for run 1800ec1f-8160-4e9a-8a73-bdd07e175dac
I framed the follow-up manuscript you asked for and proved its two core questions in full.

**What was produced**

1. `manuscript/cmt-qnn-ft.tex` (and the compiled `cmt-qnn-ft.pdf`) — *Spacetime Locality of Gradients under Protection: Off-Cone Noise Insensitivity and the Feedforward Cone*, an extension of the CMT paper. It is organised as: Part I (question 1), Part II (question 2), Part III (questions 3–6 as an explicitly labelled programme, plus the simulability-window conjecture and a limitations section), and a table mapping every theorem to the formal declaration that proves it. The framing you asked for is stated up front: the target regime is *partial* protection / early fault tolerance, not the asymptotic fault-tolerant regime.
2. `manuscript/cmt-qnn-ft-PLAN.md` — the step-by-step plan, the status of each step, what is deliberately not claimed, and a ranked list of next steps.
3. Three new formal files, all building cleanly with no `sorry` and no non-standard axioms: `RequestProject/Channels.lean`, `RequestProject/Adaptive.lean`, `RequestProject/ProtectionBudget.lean`.

**Question 1 — which errors can be ignored (proved)**
- An arbitrary trace-preserving channel whose Kraus operators act only on qubits outside the region leaves every observable supported inside it *exactly* unchanged — no weakness, unitality or Pauli-structure assumption — hence leaves the loss and every gradient exactly unchanged, and the same holds for arbitrarily long such noise processes.
- Stronger, practically relevant form: off-cone instructions can be deleted from *anywhere* in the circuit, interleaved with in-cone gates; the noisy device and the device with off-cone noise switched off have literally the same loss and the same gradients.
- Protection budget: in a topology of maximum degree d, at most |A|(d+1)^L qubits lie in the depth-L cone, so a fraction at least 1 − |A|(d+1)^L/n of the device can be left completely unprotected without changing training at all. This is the non-uniform allocation rule (full distance inside the cone, none outside).

**Question 2 — does the bound survive syndrome extraction (settled both ways)**
- *Negative half:* the unitary cone bound fails, and not by a constant. There is an explicit two-qubit adaptive circuit with **no** entangling edges (so the cone of the readout is the readout qubit alone at every depth) in which one round of measure-and-feedforward maps the readout Z₀ to Z₀Z₁, and a parameter whose generator lies outside the cone has nonzero gradient in an explicit positive-semidefinite, unit-trace state. A companion statement records that the Heisenberg image leaves the cone algebra.
- *Positive half:* the right replacement is a cone in the **augmented** interaction graph, which adds a classical edge from each measured qubit to each target of a correction it controls. With that single change everything goes through: one local layer moves the observable by at most one augmented edge, depth-L confinement holds, and parameters outside the depth-L feedforward cone again have exactly zero gradient — for circuits containing unitary gates, mid-circuit measurements, classically conditioned corrections and noise alike. A depth-free "region" form is also proved, for use when the scheduling is unknown.

The limitations are stated in the paper rather than glossed: the off-cone hypothesis is exact support (realistic crosstalk needs a perturbative version, which is not proved), the layer theorems assume disjoint instructions within a layer, encoded circuits are not in the model, and the previous paper's negative result on noise-induced plateaus at linear depth is untouched. No new numerics are claimed; the earlier measurements are cited only as prior work.

All work is committed and pushed.

# Summary of changes for run 7749856a-dc6d-4ac8-b96c-72718fe29d3d
I have created the Beamer deck for your talk, in `presentation/`:

- `presentation/cmt-qnn-slides.tex` — the LaTeX source
- `presentation/cmt-qnn-slides.pdf` — the compiled 27-slide deck (16:9, Madrid theme)
- `presentation/README.md` — slide map, where each number comes from, and the build command

**Structure, in the order you asked for**

1. **Title** (with the configuration line: 8 qubits, 4 layers, BreastMNIST/PneumoniaMNIST, readout Z₀, depolarizing noise to p = 0.10) and **outline**.
2. **Introduction to the problem** — variational circuits, barren plateaus, why the plateau is a property of the entangling topology and must be designed away.
3. **Motivation** — NISQ/medical-imaging setting, why a certificate rather than a heuristic, and the four questions the project is organised around.
4. **Literature review** — a table of the main line: Lieb–Robinson (1972); VQE/QAOA/hardware-efficient ansätze/NISQ (2014–2018); McClean et al. barren plateaus (2018); cost-function dependence (Cerezo et al., Uvarov–Biamonte, 2021); noise-induced plateaus (Wang et al.; Singkanipa–Lidar); QCNNs (Pesah et al.); the dynamical-Lie-algebra line (Larocca, Ragone, Fontana); the simulability objection; data-driven/searched ansätze (QIDA, QAS); and the 2025–2026 reports that the global algebra is incomplete. Followed by a slide stating the four gaps.
5. **Proposed method — the whole arc, not just the cone.** Where we started (the CMT hypothesis and its four-step chain); what formal checking uncovered — a degree-2 path already generates 𝔰𝔲(2ⁿ), every connected topology does, and a cut budget buys nothing back, so sparsity/degree certify nothing; the bounded-cluster criterion that does certify, with its sharpness, dichotomy and price; why the global algebra is still observable-blind (path and star share dim 𝔤 yet differ 4.2–7.3× in measured variance, and moving the readout reverses the ranking); then the causal cone as the quantity that works — confinement, the cone bound, the cone∩cluster refinement, exact off-cone zeros, uniformity in n and L, and the Heisenberg correspondence — followed by the cone-constrained extractor algorithm.
6. **System architecture** — a TikZ diagram of the three stages: design (data → centred correlation → cone-constrained extractor → topology), measurement (ansatz → noise → simulator → gradients → variance/bootstrap/training), and certification (formal development → cone → certificate → predicted vs. measured ordering → report), showing that the same topology feeds both the simulator and the certificate.
7. **Results and analysis, with the graphs** — the design table (82.1 % gate reduction, cone dim 15, certified bound 32); gradient variance under all three noise protocols (49,164× / 6.09× / 12.6×) with the three variance-vs-noise figures; the off-cone-zero and cone-vs-global-predictor figures (≤ 3.4e-16; 11/11 vs 9/14, and 316/316 vs 55.4 % in the wide sweep); the gate-count-vs-cone figure showing 4-, 5- and 16-gate designs with identical statistics; convergence restated honestly with the no-bias training table and figure; and the two scaling figures. Then a proved / measured / not-established table and a limitations slide.
8. **Contributions** (six items) and a take-away slide.
9. **References** — 41 entries in journal style, numbered, carried over from the manuscript's bibliography.
10. **Thank you** page.

Every figure is included from `results/cone/figs/`, so regenerating the figures updates the deck. Every quoted number is taken from the existing results documents, and every statement marked "proved" names the corresponding machine-checked theorem. The document compiles with no errors and no overfull vertical boxes; I inspected the rendered pages to check that nothing is clipped.

One thing for you to edit: the author line currently reads "CMT–QNN research group" — replace it with your name, affiliation and venue in the `\author{...}` line.

I did not modify the earlier artefacts or the formal development, and `ARISTOTLE_SUMMARY.md` was read but not edited. All work is committed.

# Summary of changes for run b35f9e1e-fcbe-4ece-b712-6f36ca6638f8
I read the submitted abstract, the machine-checked theory in `RequestProject/`, and all the measurement documents, and wrote a new guide, **`PRESENTING_HONESTLY.md`**, that answers your question: how to present the whole research so that nothing you say on stage is stronger than what the evidence supports.

What it contains:

1. **Sentence-by-sentence audit of the submitted abstract** — for each claim: does it stand, is it protocol-dependent, or is it not supported, and the exact replacement wording. The three that need care are (a) "80 % gate reduction constrains the Dynamical Lie Algebra" — proved false in Lean (any connected topology, even a degree-2 path, generates `su(2ⁿ)`); (b) the "35×" variance figure — the re-run gives 49,164× under the abstract's own noise protocol, 6.1× under the strictest control, 12.6× noiseless; (c) "4.6× faster convergence" — not reproducible as a ratio, because at 10 % noise with circuit-only training the dense ansatz does not train at all (−1.1 % loss in 40 epochs) while the cone designs do.
2. **A framing that is honest and still strong** — present the abstract's gate-count rule as the proxy you started from and the causal cone as the mechanism formal verification forced you to find, with a dedicated "what changed since the abstract" slide placed *before* any headline number.
3. **A 12-slide script** with what to say out loud on each slide and the honesty constraint attached to each, including the limitations slide.
4. **Rules for quoting numbers** — every ratio carries its protocol, every accuracy carries the majority-class rate (0.731 BreastMNIST, 0.625 PneumoniaMNIST), proved vs. measured visually distinguished, plus a "do not say / say instead" table (the words *immunity* and *proves faster convergence* are struck).
5. **A 14-question Q&A bank** with prepared answers for the questions a judge will actually ask (which ratio is real, is the method dead if sparsity isn't the mechanism, is the bound tight, does it scale, hardware, what exactly is machine-checked).
6. **An evidence ledger** separating proved / measured / not established, with the Lean theorem name or results section behind each row.
7. **A verbatim "addendum to the submitted abstract"** paragraph to read if judges compare the talk with what you submitted, and a defensible rewritten abstract for the paper or poster.
8. **A pre-talk checklist.**

Every number in the guide is traced to `RESULTS_CAUSAL_CONE.md` / `results/cone/`, and every "proved" statement names an existing theorem. I re-verified the Lean development: it builds successfully and contains no `sorry`. `README.md` now points to the guide, the slide outline and the causal-cone results. No claims or files were altered; the work is committed.

# Summary of changes for run 71f7d482-5d7c-44a1-b08f-8511066394a0
The causal-cone version of the study is complete: every headline claim of your submitted abstract has been re-measured with the causal-cone method at exactly the configuration you used before (8 qubits, 4 layers, BreastMNIST and PneumoniaMNIST, readout Z₀, depolarizing noise up to p = 0.10).

**Deliverables**

- `RESULTS_CAUSAL_CONE.md` — the full results document (tables + figures), generated end-to-end from the raw data, with a claim-by-claim comparison table at the top.
- `PRESENTATION_CAUSAL_CONE.md` — a slide-by-slide outline for the talk (11 slides, including a limitations slide), quoting only numbers that appear in the results document.
- `results/cone/*.json` — all raw measurements; `results/cone/figs/*.png` — all figures, every one of which is now referenced from the report.
- `pennylane_cmt/` — the runnable code: `conedesign.py` (cone-constrained topology extractor), `coneexp.py` (design table, variance sweeps, locality check, scaling), `coneconv.py` (validated Pauli-trajectory training under noise), `run_cone.py`, `run_cone_conv.py`, `make_cone_figures.py`, `make_cone_report.py`. §8 of the report lists the exact commands that reproduce every file.
- `RequestProject/ConeDesign.lean` — machine-checked certificates for the concrete eight-qubit designs; the whole Lean project builds with no `sorry` and no extra assumptions.

**What the causal-cone method gives you**

- 80 % gate-reduction claim: **reproduced** — the cone-designed sparse topology keeps 5 of 28 gates (82.1 %).
- Gradient variance at p = 0.10 vs the dense ansatz: **49,164×** (95 % bootstrap CI 36,644–71,009) under your abstract's own noise protocol, so the 35× is reproduced and exceeded; **6.09×** under the two stricter controls (equal total channels, and equal noise on the qubits the gradient can see); **12.6×** with no noise at all. All three are in the report so a referee's question is already answered.
- A prediction unique to the cone method: gradients of all parameters outside the depth-4 cone are zero to machine precision (≤ 3.4e-16), noise included; ordering the design family by cone dimension matches the measured variance on 11/11 comparable pairs, versus 9/14 for the global-algebra ordering.
- Correction to the mechanism: 4-, 5- and 16-gate designs with the *same* cone give identical gradient statistics to every printed digit, and a 16-gate design that **fails** the 80 % rule carries the same certificate. Sparsity is a proxy; the cone is the mechanism. This is also proved in Lean.
- Convergence: the 4.6× ratio does not survive. With a trained head *and* bias at p = 0.10 every topology looks alike because the bias fits the class prior. With the bias removed, so only the circuit can lower the loss, the dense ansatz does not train at all (−1.1 % in 40 epochs) while the cone designs reduce the loss by up to 10.7 % and reach 90 % of the initial loss in 2–4.7 epochs. The report states this as "the dense ansatz never reaches the level" rather than as a ratio.
- Scaling: certified cone algebra stays at dimension 15 up to n = 32 while the dense algebra is 4ⁿ−1; the measured noiseless variance ratio grows 2.0× (n = 4) → 12.0× (n = 8) → 86.6× (n = 14).

The report's §7 states plainly what is proved, what is only measured, and what is not established (the bound is a lower bound and is not tight; the advantage is specific to a local readout; the 49,164× figure is protocol-dependent) — worth keeping on a slide, since these are the questions the audience will ask.

# Summary of changes for run b2c8a2cf-6d19-4724-acd2-82f60ce177dc
The full research manuscript has been written and is now available as `manuscript/cmt-qnn-full.tex`, with the compiled `manuscript/cmt-qnn-full.pdf` (56 pages) committed alongside it. It is a single self-contained document; no companion note is required to read it.

**Structure**

- **Part I — Question, literature and setting.** Abstract and introduction, followed by the complete literature review carried *inside* the manuscript rather than as a separate companion: the prehistory of locality bounds and the variational principle (1972–2014), the fixing of the design vocabulary by hardware (2017–2018), barren plateaus, quantum machine learning on classical data, the taxonomy of plateaus and the first observable-dependent results (2020–2021), the Lie-algebraic synthesis (2022–2024), structure from data and structure by search, the 2025 consolidation together with the simulability objection, and the 2026 context. It closes with the four gaps stated precisely, the way each element of the method is forced by one of them, a positioning table against the nearest prior work, a chronological index of every work cited, and a summary.
- **Part II — The mathematical development.** The Weyl/symplectic setting with the four algebraic facts everything rests upon; the connectivity theorems (sparsity and bounded degree certify nothing, every connected topology generates the full algebra, a cut budget buys back no bound) and why a locality-based counting argument cannot be repaired; the bounded-cluster criterion with its dimension counts, sharpness and price; the capacity-constrained extractor with the centred-versus-uncentred statistic analysed; the conditional variance and shot-complexity bounds with their hypotheses made visible; the observable-aware causal-cone refinement including the cone–cluster common refinement, the depth-only chain guarantee, the guarantee uniform in both qubit number and depth, exact vanishing of off-cone gradients, and the correspondence between the combinatorial cone and the Heisenberg evolution of an actual layered circuit; and the noise section with the impossibility of immunity, the depth gain, the unbounded bound ratio and the gate-count confound quantified.
- **Part III — Protocol, experiments and delimitation.** The measurement protocol with the estimator facts proved, Experiments 1–7 with all tables and the six figures, an explicit section separating what is established by proof, what by measurement and what is not established (the $1/\dim$ rate is reported as a negative result), the reproducibility record, the conclusion and a note on bibliographic verification.

**Proofs.** All 48 theorems, propositions, lemmas and corollaries are stated and proved in ordinary mathematical prose in the body of the text; nothing is deferred or asserted without proof. A check confirms 48 statements against 48 proofs.

**Constraints observed.** The manuscript is written throughout in passive voice with Indian/British spelling conventions, and makes no reference to any proof-assistant code, tooling or verification apparatus — the earlier `\lean{...}` tags, the associated appendix and index, and the corresponding bibliography entries were all removed, and the "formal verification as methodological input" material was replaced by a plain statement of method. A search over the source confirms no such references remain. Nothing was deleted from the earlier artefacts (`cmt-qnn.tex`, `cmt-qnn-proofs.tex`, `cmt-qnn-revised.tex`, `literature-review.tex`); they are retained and are now described in `manuscript/README.md` as superseded by the full manuscript. `ARISTOTLE_SUMMARY.md` was read but not edited.

**Verification performed.** The document builds without error; all 46 citation keys resolve against exactly 46 bibliography entries with none unused and none missing; no undefined cross-references remain (no "??" appears in the output); all six figure files resolve. Only cosmetic under/overfull-box warnings remain. All work has been committed.

# Summary of changes for run c8a18dfb-a4b1-41c6-935b-ffb3a5f0eb5a
Both gaps you flagged are now closed with formal, machine-checked proofs, and both manuscripts have been updated to match.

**Gap 1 — "connected ⟹ chain-built" is now a proved lemma, not an assertion.**
In `RequestProject/Connectivity.lean` I added the ordinary notion of connectivity *internal to a set*: `Conn.AdjOn` (adjacency restricted to S), `Conn.ConnectedOn` (reflexive–transitive closure of `AdjOn` links any two points of S), together with `adjOn_symmetric` and `exists_crossing_edge_on` — the "last vertex on the path still inside the grown set, then one more step" argument, stated once for an arbitrary internally connected S rather than only for S = [n]. From it:
- `Conn.chainBuilt_of_connectedOn` : S nonempty and internally connected ⟹ S is chain-built (the previously unproved direction);
- `Conn.connectedOn_of_chainBuilt` : the converse;
- `Conn.chainBuilt_iff_connectedOn` : the biconditional that Definition 2.1 had only described;
- `Conn.finrank_cmtDLA_ge_of_connectedOn` : the full-algebra bound stated directly for connected sets;
- `chainBuilt_univ_of_connected` (used by the old Theorem 2.5) is now a one-line specialization of the general lemma, so the argument is written once and cited twice, exactly as you asked.

**Gap 2 — the ConeReach ↔ actual circuit evolution translation is now derived, not cited.**
New file `RequestProject/Heisenberg.lean` (namespace `CMT.Heis`) builds the Heisenberg picture from the gate exponentials themselves:
- `exp_smul_W_mem_pair` : the closed form `exp(c·W q) = a·1 + b·W q`, proved from `W q · W q = ±1` and the exponential series (partial sums lie in a finite-dimensional, hence closed, subspace) — this is the analytic step the usual nested-commutator expansion rests on;
- `Gate`, `Gate.U`, `Gate.Uinv`, `Gate.conj`, `layerConj`, `circuitConj` : the actual unitaries `exp(c·W g)` and the Heisenberg move `O ↦ U⁻¹ O U`, iterated over layers;
- `gate_conj_mem_coneReachSpan` : conjugating by one physical gate takes labels in `ConeReach(E,A,r)` into `ConeReach(E,A,r+1)` — the exact label-level correspondence;
- `layerConj_mem_weylSpan`, `circuitConj_mem_weylSpan`, and the main theorem `circuitConj_mem_coneSpan` : the depth-L Heisenberg-evolved observable of an observable supported on A lies in the cone algebra whose dimension the observable-aware bound controls;
- `depth_one_edge_gate_mem_coneSpan` : a non-vacuity witness.

Hypotheses are stated honestly: each gate is a generator of the ansatz, and gates within one layer act on disjoint qubits (what simultaneity means). Gates outside the cone are *not* assumed absent — they are proved to act trivially. The ConeReach bookkeeping charges one bracket per layer, so the label-level statement is exact for one-gate-per-layer circuits while the support statement covers full layers; this scope is recorded in a remark rather than glossed.

**Documents.** In `manuscript/cmt-qnn-proofs.tex` (and the plain-text companion `cmt-qnn-proofs.txt`): the unproved assertion is removed from Definition 2.1, a new definition of internal connectivity and a new lemma with a both-direction proof are inserted, Theorem 2.4 now cites the lemma, Theorem 2.5's proof specializes it instead of re-deriving it, Remark 6.2 is rewritten to point forward, and a new subsection "From the combinatorial cone to the circuit" contains the exponential closed form, the one-gate step, the layer step, the circuit theorem and a scope remark. In `manuscript/cmt-qnn.tex` the component theorem statement is updated and a new "Heisenberg correspondence" theorem with explanatory paragraph and appendix index rows is added. Both PDFs rebuild with no undefined references and no overfull boxes beyond the pre-existing ones; `manuscript/README.md`'s topic→evidence map now lists the two new results.

Verification: full `lake build` succeeds (8048 jobs), no `sorry` or `admit` anywhere in `RequestProject/`, and the new theorems depend only on the standard axioms `propext`, `Classical.choice`, `Quot.sound`. All changes are committed and pushed.

# Summary of changes for run c1b26435-e13e-4159-88f5-2751062e271c
I finished and verified the standalone proofs companion you asked for. It exists in three formats under `manuscript/`:

- `manuscript/cmt-qnn-proofs.tex` — LaTeX source (~1300 lines)
- `manuscript/cmt-qnn-proofs.pdf` — compiled PDF (~18 pages), rebuilt from the final source
- `manuscript/cmt-qnn-proofs.txt` — plain-text edition with the same statements and proofs, independently numbered

`manuscript/README.md` points at the companion and gives the build command. The main manuscript, the summary file, and the formal development were left untouched.

**What the note contains.** Complete human-readable proofs, in ordinary mathematical prose, of every theorem in the paper:

1. *Setup*: Weyl operators and symplectic labels, the product law, the commutator dichotomy, trace orthogonality and linear independence, the dynamical Lie algebra, and the passage from reachable labels to a dimension lower bound.
2. *Connectivity*: the core-extension lemma isolating the two commutator moves, then the full induction with its invariant stated explicitly and all four cases (including both subcases of the hard case) written out; from it the component, connected-graph and chain theorems, the no-polynomial-bound corollary, the cut-budget theorem, and the proposition on why a locality-counting argument cannot be repaired.
3. *Cluster criterion*: the block span is a Lie subalgebra containing the generators, the label count, the cluster bound and its cluster-counting refinement, the dichotomy, and the price of no entangling gates.
4. *Extractor*: the four statistic propositions (centring, ranking, scale invariance, the 1/32 sigmoid bound and the star/hub argument), the capacity loop invariant, non-vacuity of acceptance, and the worked example.
5. *Trainability*: the nonnegativity lemma with its counterexample, the conditional variance bound, and the shot bound.
6. *Causal cone*: confinement, the cone dimension bound, the cone variance bound, the depth-only chain corollary, the star, the cone-cluster bound, the uniform corollary, ball growth, depth-conditionality, and the exact off-cone vanishing.
7. *Noise*: the three contraction statements and the gate-count budget proposition.
8. A closing section on the correspondence with the formal development.

**Faithfulness to the formal statements.** Each result is printed in the exact form in which it is machine-checked, carries its manuscript label key, and names the Lean declarations underneath — reframed as corroboration of the written proof rather than a substitute for it. All 117 cited Lean declaration names were checked to exist in the project's Lean sources, and all 33 manuscript label keys were checked to exist in `manuscript/cmt-qnn.tex`. Where the written argument needs a hypothesis, it is carried explicitly rather than smoothed over: the `n ≥ 1` hypotheses of the cluster and cone-cluster bounds, the `C_min > 0` needed for the constant shot count, the conditional nature of the variance and shot bounds, and a remark stating plainly the tension between the assumed decomposition (a 2-design on the restricted group) and the mechanism the paper proposes, together with the paper's own report that the assumption does not hold at the measured depths. A further remark records that the cone object proved about is the combinatorial shadow of Heisenberg evolution, and states what has to be added to read it physically.

**Corrections made in this pass.** I found and fixed a phase error in the reachability lemma: with the convention used in the note, `W` of the label `(1,1)` equals `X Z = -iY`, so the correct scalar for that generator is `-1`, not `+1`; the accompanying sentence identifying `Y` with a multiple of `W` was corrected in the same direction. I also weakened an overstated equality for the chain's algebra dimension to the inequality that is actually established, and made the positivity hypothesis explicit in the constant-shot-count corollary. Both the LaTeX and plain-text editions carry the corrections.

The PDF was recompiled after the final edits with no undefined or duplicate references (only line-breaking warnings). All work is committed and pushed.

# Summary of changes for run 77794ceb-8abc-402b-aa9e-9116d4a6e1e7
I revised the paper `manuscript/cmt-qnn.tex` so that the recent works — previously present only in the companion literature review — are now cited inside the paper, each at the exact place in the argument where it bears on a claim we make. Fifteen references were added (the simulability paper and the fourteen 2025/2026 works); the Lean development was not touched, and no theorem, table entry or experimental conclusion depends on any of the new citations.

**Where each went**

- **§1.1 (Context)** — after the Lie-algebraic variance sentence: the dynamical Lie algebra has since been consolidated as the descriptor of record and extended from optimization to generalization. A new paragraph then records the standing simulability objection and the fact that the tension is now discussed as an expressivity–trainability paradox, with a forward pointer to §4 and §7.
- **§1.2 (Which structural proxies are available)** — three insertions: current edge-budget design proposals (sparse long-range layouts, task/symmetry-aligned structure, cone-mimicking ansätze) as the class §3 speaks against; the reports that the global algebra is an incomplete descriptor, alongside the existing concurrent-work sentence; and the continuing data-driven / data-aware ansatz line, in the QIDA paragraph.
- **§3 (Sparsity and degree do not bound the algebra)** — a lead-in sentence naming the edge-budget proposals the three theorems refute as certificates.
- **§4 (Cluster criterion)** — a new paragraph, *The simulability objection*: the objection is stated, explicitly not claimed to be settled, and answered structurally — it targets the global algebra, whereas on one and the same chain topology the global algebra is the full su(2ⁿ) (Thm 3.1) while the cone algebra is bounded in the depth alone (Cor. 7.5); and the dichotomy of Thm 4.3 means there is no compromise available in the global variable.
- **§7 (Cone-aware refinement)** — the independent reports of global-algebra incompleteness in the opening, and a new paragraph after the concurrent-work comparison acknowledging that the causal cone already circulates as a design intuition, with what this section adds stated precisely (the cone as a combinatorial object with a proved bound, a cluster refinement, and a falsifiable prediction).
- **§8 (Noise)** — noise-induced plateaus carried beyond unital noise, closing the reading under which a topology might have escaped via the noise model; also flagged as one reason amplitude damping is among the two noise models measured.
- **§11 (What is established, and what is not)** and **§12 (Conclusion)** — the simulability question recorded as open in the *Not established* list, and the conclusion noting that where the literature trades expressivity against trainability along one axis, the results here separate them into two algebras of the same circuit.
- **References** — fifteen new `\bibitem` entries: the simulability paper after the 2024 Lie-algebraic pair, and the fourteen 2025/2026 entries as a block after the existing recent-work entries.

**Verification.** The paper rebuilds cleanly: no undefined or multiply-defined references, no overfull boxes, and only the three pre-existing underfull warnings in the experiment tables. Every new key is cited at least once. The refreshed `manuscript/cmt-qnn.pdf` is in place.

**Bookkeeping.** `manuscript/CITATION_PLACEMENT.md` §5 was rewritten to be the authoritative record: a per-reference table of where in the paper each is cited and what the citing sentence claims, an explicit list of what the paper does *not* do with them (not in the abstract, not in the *Established* paragraphs, simulability stated open everywhere it appears), and the standing bibliographic caveat. `manuscript/README.md` was updated to match.

**One caveat carried forward.** The bibliographic details of the fourteen 2025/2026 entries — author lists, exact titles (four are recorded truncated, as supplied), arXiv identifiers and venues — and the arXiv identifier of the simulability paper could not be checked against the primary records from this project. They must be verified, and the one-line characterizations re-read against the actual abstracts, before submission; this is recorded in both the citation map and the review's own note.


# Summary of changes for run 83be3e7e-6e8f-41ca-b5a1-5f778ee25a8f
Yes — the material fits, and I have revised the literature review (`manuscript/literature-review.tex`, rebuilt to `.pdf`) to incorporate it. The Lean development and the paper `manuscript/cmt-qnn.tex` were not touched.

**What was added**

1. **New section, "The 2025 landscape: consolidation and the simulability dilemma"**, placed chronologically after the structure-from-data section. Four paragraphs: the dynamical Lie algebra becoming the standard descriptor for generalization as well as trainability (de Alcântara; the DLA generalization-bound work), both still global and so leaving Gaps 1 and 3 open; the simulability objection hardening into the first question any polynomial-algebra guarantee must answer, and why a cone bound is a different object from a global bound; Singkanipa & Lidar on noise-induced plateaus beyond unital noise, as the prior work against which the paper's negative noise result should be read; and causal cones / data-driven ansätze appearing in 2025 as qualitative heuristics. It closes by noting that all four gaps were still open, with Gap 1 acquiring the extra requirement that the criterion must not collapse the global algebra.

2. **New subsection, "The 2026 landscape: the expressivity–trainability paradox and observable-awareness"**, inside the existing 2026 section (whose concurrent-work discussion is now its own subsection). Three paragraphs covering the named paradox and the 1D-tradeoff work; the strand arguing the global DLA is an incomplete descriptor (Jordan–Lie structure, shallow QAOA, observable-set studies) as Gap 3 felt from several directions; and the sparsity / task-symmetry / cone-analogy / data-aware-design strand, against which the paper's connectivity and bridge-edge results are the negative answer.

3. **Cross-references** from Gap 1 (the simulability requirement), Gap 3 (the 2026 reports of global-algebra insufficiency) and Gap 4 (non-unital noise), plus a closing paragraph in the Summary and an updated abstract date range.

4. **Three new rows in the positioning table** — a trainability bound that does not collapse the global algebra; the cone as a formal rather than heuristic object; sparsity versus cluster decomposition — and **fourteen new rows in the chronological index**, with fourteen new bibliography entries.

**Where I departed from the suggested text.** I kept the review's measured register rather than the promotional phrasing ("urgently necessary", "definitive solution"), and I did not assert that the manuscript settles the simulability question: what is stated is the proved fact that on the same topology the cone algebra is polynomial in the depth alone while the global algebra is the full su(2ⁿ), with the general question left explicitly open. Each new work is characterized only by what its title and the supplied summary assert; no number, theorem or experimental claim of the review depends on any of them.

**Honesty caveat, recorded in the document.** The bibliographic details of the fourteen new 2025/2026 entries — author lists, exact titles (four are recorded truncated, as supplied), arXiv identifiers, venues and page numbers — could not be checked against the primary records from this project. The review therefore carries a "Note on bibliographic verification" listing exactly which entries to confirm before submission, a pointer to it in the reading conventions, and a matching section in `manuscript/CITATION_PLACEMENT.md` recording every placement and what each citing sentence claims. `manuscript/README.md` was updated accordingly.

The review compiles with no undefined references, no overfull boxes and no errors. All work is committed and pushed.

# Summary of changes for run 86565f55-94e8-4618-9c94-a7ca810f1f74
I did the citation work and wrote the literature review, both as separate, self-contained pieces. I worked only from the current paper (`manuscript/cmt-qnn.tex`); no old or internal-communication draft was used as a source.

**1. Citation placement map — `manuscript/CITATION_PLACEMENT.md` (new)**

For each new reference it records the scope of the cited work as it bears on ours, the exact place it goes, why it goes there, what the citing sentence must say, and where it should *not* be cited. It ends with a short list of bibliographic details to confirm before submission (the two arXiv records, and the two Nature Communications 2024 article numbers), since those could not be checked against the arXiv listings from here.

**2. The citations themselves, inserted in `manuscript/cmt-qnn.tex`**

- *Mandal, Daughtry & Mucciolo (2026), arXiv:2606.18580* — main placement in §7, immediately after Theorem 7.3: a paragraph that maps their Appendix-B observations onto Theorems 7.2 and 7.11 (light-cone confinement / zero off-cone gradient) and Theorem 7.3 with Corollary 7.5 (cone dimension, depth-only bound), then states four differences explicitly — role (their two-page interpretive aside on why random-matrix-like complexity diagnostics need not imply barren plateaus vs. our central object), status (informal vs. proved and machine-checked), the cone–cluster refinement of Theorem 7.7 that they do not have, and validation across the 72 iso-resource configurations rather than qualitative assertion. Plus one sentence in §1.2 alongside the existing observable-dependence discussion, so §7 has 2026 context.
- *QIDA, arXiv:2309.15287* — one short acknowledgement in §1.2 and a two-sentence lead-in at the head of the extraction section, in both cases saying that building entangling structure from a pairwise information statistic is not new and that our contribution starts at the capacity constraint that makes it certify something.
- *References* — both added immediately after the Lie-algebraic pair, as [11] and [12]. While doing so I noticed that the existing entry [9] carried Fontana's authors with Ragone's title and article number; the two 2024 Nature Communications papers are now separate entries [9] and [10] and are cited together where the Lie-algebraic variance theory is invoked. This is flagged in the placement map.

The paper rebuilds with no undefined references and no overfull boxes; `manuscript/cmt-qnn.pdf` is regenerated.

**3. Literature review — `manuscript/literature-review.tex` / `.pdf` (new, ~17 pages)**

A companion document written from the beginning and strictly in chronological order: locality bounds and the variational template (1972–2014); hardware-efficient design fixing the vocabulary of gate count, degree and depth (2017–18); barren plateaus refuting that vocabulary (2018); encodings, gradients and structural scores (2018–19); the plateau taxonomy — cost-function dependence, entanglement-induced, noise-induced — plus the hardness results and the first certified architecture (2020–21); the Lie-algebraic synthesis and the simulability counterpoint (2022–24); structure from data and from search, including QIDA (2019–23); the 2026 concurrent work; and formal verification as a methodological input. It then states the four gaps this history leaves open (no graph-level criterion for the algebra; diagnostics rather than certificates; observable-blind bounds; confounded comparisons and unsupported noise claims), turns each into one of the research questions, and audits how each element of the method is forced by a specific gap. It closes with a positioning table against the nearest prior work and a chronological index of all 36 works cited. It contains no results of its own — the numbers it quotes are those already reported in the paper.

`manuscript/README.md` now describes both new files and how to build the review. All work is committed and pushed. The Lean development was not touched by this task.


# Summary of changes for run 1146b593-2670-4b0b-b31b-b9ce083a15e9
I formalized the one piece of new mathematical content that the revised narrative introduced, so that it too carries a machine-checked proof rather than being asserted in prose.

**What was formalized** (`RequestProject/DegreeDiameter.lean`, new file, builds with `lake build`, no `sorry`, standard axioms only: `propext`, `Classical.choice`, `Quot.sound`)

The paper's discussion of the locality-based counting argument — bound the algebra by the Pauli strings supported on subsets of at most `diam(G)+1` qubits, and call the sum polynomial for bounded degree — is now a proposition with three proved parts:

1. `CMT.Cone.countingBound_le_poly`: with the radius `m` held fixed the counting step really is polynomial in the qubit number, `∑_{k ≤ m} C(n,k)·3^k ≤ (m+1)(3n)^m` for `n ≥ 1`. This is the half of the argument that is correct.
2. `CMT.Cone.countingBound_full`: at the radius the argument itself dictates for a chain, `m = diam+1 = n`, the same sum is exactly `4^n` — so the counting step returns an exponential bound and contradicts nothing, consistently with the chain generating all of `su(2ⁿ)`.
3. A Moore-type bound and its consequence: `CMT.Cone.card_ball_le_of_maxDegLe` (`|B_r(A)| ≤ |A|(d+1)^r` when every qubit has degree at most `d`), `CMT.Cone.card_le_of_maxDegLe_of_ball_eq_univ` (`n ≤ |A|(d+1)^r` when the ball is the whole register), and `CMT.Cone.not_ball_eq_univ_of_maxDegLe` (for `n > (d+1)^r` no bounded-degree topology has a qubit reaching all the others within `r` steps). Bounded degree and bounded diameter are therefore never available together as `n` grows.
4. The chain as the extreme case: `CMT.Cone.pathE_maxDegLe` (degree at most two), `CMT.Cone.path_ball_ne_univ` and `CMT.Cone.path_eccentricity_ge` (eccentricity `n − 1`).

The bound in (3) is stated for the same ball that defines the causal cone, so it also bounds the size of a cone in a bounded-degree topology.

**Elsewhere**

- In `manuscript/cmt-qnn.tex` the corresponding remark is now Proposition 3.5, stated in three explicit parts and carrying the *Machine-checked* line with the eight declaration names; a row for it was added to the appendix index of formal statements, and the "what is established (proved)" list now includes it. The paper rebuilds with no undefined references and no overfull boxes (`manuscript/cmt-qnn.pdf` regenerated).
- `RequestProject/Main.lean` imports the new file and its index section describes the new results; `manuscript/README.md` gains the corresponding row in the topic→evidence map.
- The whole development rebuilds cleanly (8047 jobs) and a search for `sorry` across `RequestProject/*.lean` returns nothing.

All work is committed and pushed.


# Summary of changes for run 1be8baff-3cd6-4de4-bdb1-facc024136ea
I wrote a self-contained manuscript of the research and added it to the project.

**New paper:** `manuscript/cmt-qnn.tex` (compiled to `manuscript/cmt-qnn.pdf`, builds with `tectonic manuscript/cmt-qnn.tex`). It presents the work as a single, complete body of research, with no reference to any earlier document: no "revision", no "retraction", no comparison table of old versus new claims. The narrative is set from the question itself — *which structural property of a variational circuit's entangling topology controls trainability, and what does enforcing it cost?* — and the results, including the negative ones, appear as findings in their own right rather than as corrections.

Structure of the manuscript:
1. Introduction: the question, and the three candidate answers (sparsity/degree, the global Lie algebra, the algebra inside the causal cone).
2. Setting: ansatz, cost, noise model, dynamical Lie algebra.
3. Sparsity and degree bound nothing: the degree-2 chain and every connected topology generate the full su(2^n); no polynomial bound; why the natural counting heuristic fails.
4. The criterion that works: bounded cluster size, `dim ≤ 2Σ4^{|c|} ≤ 2K4^b`, its sharpness/dichotomy, the price of the constraint, and the proof that a cut budget of bridge edges restores the full algebra.
5. Extraction from data: why the centred correlation is the right statistic (and why an uncentred sigmoid co-occurrence matrix thresholds to a connected star), plus the capacity-constrained extractor that guarantees the cluster bound by construction.
6. Trainability: explicit variance bound and shot count, with the hypotheses stated.
7. Causal-cone theory: cone confinement, the observable-aware dimension and variance bounds, the cone–cluster refinement, the depth-only chain guarantee, the guarantee uniform in both qubit number and depth, depth-conditionality, and the exact vanishing of off-cone gradients.
8. Noise: no immunity at linear depth, the quantified depth gain, the unbounded bound ratio, and the gate-count confound.
9. Measurement protocol with its proved statistical properties.
10. Experiments 1–7, "what is established and what is not", reproducibility, conclusion, and an appendix indexing every theorem to its formal counterpart.

Every theorem in the paper carries the name of the machine-checked declaration that proves it; I verified that all 92 declaration names cited in the text resolve to declarations in the formal development, that the development builds cleanly (8046 jobs) with no `sorry`, and that the LaTeX compiles with no undefined references and no overfull boxes. Every table cites the results file its numbers come from.

I also updated `README.md` and `manuscript/README.md` so the self-contained paper is the primary entry point; the previous revision-style write-up of the same results is kept alongside it for reference, and `ARISTOTLE_SUMMARY.md` was left untouched. All work is committed and pushed.

# Summary of changes for run d6be9fbc-50cc-4a6e-99dd-63248c6d8491
I answered the question you asked — *what problem are we solving, and what do the empirical results say about it* — in a new file, `NARRATIVE.md`, linked from `README.md`. It is prose only: no theorem or number in it is new, every theorem cited is one already proved without `sorry` in `RequestProject/*.lean`, and every number is one already recorded in `RESULTS.md` with raw JSON in `results/`. I re-verified before writing it that the Lean development builds cleanly (8046 jobs, no `sorry`) and that all ~30 declaration names cited in the file resolve to real declarations.

**The short answer (the full version is §4 of `NARRATIVE.md`):**

*The problem.* Which structural property of a variational circuit's entangling topology (i) provably lower-bounds the gradient variance, (ii) can be guaranteed by a data-driven extractor by construction, and (iii) actually predicts measured gradients — and what does enforcing it cost? The draft's answer, sparsity/bounded degree, is false and is proved false: a degree-2 chain already generates all of su(2ⁿ) (`CMT.finrank_cmtDLA_path_ge`), and *any* connected topology does (`CMT.Conn.finrank_cmtDLA_ge_of_connected`), so "80 % sparse" certifies nothing.

*What the results point to.* The controlling quantity is the algebra generated **inside the causal cone of the measured observable**, not the degree and not the global DLA dimension.
- It is what the proofs can bound — and uniformly in both n and L when the observable sits inside a cluster (`CMT.Cone.gradient_variance_cluster_uniform`, constant shot count).
- It is what a capacity-constrained extractor can guarantee by construction (`dim g ≤ 256` at n = 16 by theorem; percentile thresholding gives a connected graph and a vacuous bound).
- It is what the measurements select: the cone dimension orders 316/316 configurations correctly, the global dimension 55.4 %; moving the observable from Z₀ to Z_{n−1} reverses the ranking of topologies, which the global quantity cannot express; off-cone parameters measure 3.2e-29 variance, matching the theorem that they are exactly zero.
- It is what makes the advantage grow: ×1.66 per two qubits up to 17× at n = 14 in the iso-resource comparison with a favourably placed observable — and flat when it is not.
- The price was small on the tasks tested (b = 2 already captures the whole product-to-entangled accuracy gain, at 5.6× the dense gradient variance), and it is paid discretely: one bridge per cluster boundary restores the full 4ⁿ − 1.

*Corrections the results force on the original story.* The advantage is **eroded** by noise, not induced by it (ratio falls monotonically 4.65 → 2.56 as p goes 0 → 0.10), so noise-induced-barren-plateau immunity should not be claimed; the matched-budget factor against the dense ansatz is 2.3–3.7× and flat in n, so the large factors (up to 28×) are gate-count effects; and the ordering predicted by the theory holds perfectly while the *rate* does not (slope −0.19, not −1), so the variance theorems are valid but loose at these depths. §5 lists what is therefore **not** established.

The upshot: the contribution these results support is an observable-aware topology design rule with a machine-checked certificate, not an immunity claim. Everything is committed and pushed; no existing files were altered except the `README.md` index line, and `ARISTOTLE_SUMMARY.md` was left untouched.

# Summary of changes for run 1ad1688b-8ffb-4a69-bcaa-68cef8439d35
I picked the work up where it stood and closed two gaps that the paper previously reported only as measurements, plus a documentation fix. Everything builds with no `sorry` and uses only the standard axioms (`propext`, `Classical.choice`, `Quot.sound`).

**New proofs — `RequestProject/OutOfCone.lean`: out-of-cone parameters have *exactly* zero gradient.**
The experiments record a gradient variance of machine zero for every parameter whose generator lies outside the causal cone of the measured observable; that is now a theorem rather than an observation. Pauli strings acting on disjoint qubit sets commute (`CMT.Cone.W_mul_comm_of_disjoint`), so a generator supported off the depth-L cone brackets to zero against the *whole* cone algebra (`CMT.Cone.lie_smul_W_coneSpan_eq_zero`) and hence against every depth-L Heisenberg evolution of the observable. Consequently its Heisenberg gradient `tr(ρ·i[G,O])` vanishes in every state and at every parameter value (`CMT.Cone.heisGrad_eq_zero_of_suppOff`, `heisGrad_eq_zero_of_coneReach`), and its sample variance over any number of draws is exactly 0 (`CMT.Cone.sampleVar_heisGrad_eq_zero`). The statement is not vacuous: a generator whose commutator with the evolved observable is nonzero must anticommute with it, hence touch the cone (`CMT.Cone.lie_W_ne_zero_of_symp_one`).

**New proofs — `RequestProject/ClusterCone.lean`: a trainability guarantee uniform in the qubit number *and* the depth.**
If every entangling edge stays inside a cluster and the observable is supported inside one cluster, the causal cone never leaves that cluster, at any depth (`CMT.Cone.ball_subset_cluster`, `card_ball_le_of_cluster`); hence the gradient-variance bound `δ ≥ Cmin/(2·4^b)` holds with no dependence on `n` and none on `L` (`CMT.Cone.gradient_variance_cluster_uniform`), and the implied shot count `8·(2·4^b/Cmin)²·log(2/δ)` is a constant (`CMT.Cone.shots_const_of_cluster_cone`). This is stronger than either ingredient on its own: the earlier chain bound is independent of `n` but decays with depth, the earlier cluster bound is independent of depth but decays with `n`. The contrast is proved too: on a connected topology the cone is the whole register by depth `n − |A|` (`CMT.Cone.ball_eq_univ_of_connected`, `card_ball_eq_of_connected`), so bridging clusters costs the global bound first and the observable-aware bound as soon as the bridges enter the cone.

**Everything else brought into line.** The revised paper now carries Theorem "Off-cone parameters have exactly zero gradient" and Corollary "A guarantee uniform in n and L", each with its Lean declarations, with the appendix index and the "what is established" section updated; `manuscript/cmt-qnn-revised.pdf` was recompiled (and the PDFs are now tracked in git rather than ignored). `REPORT.md`, `README.md`, `manuscript/README.md` and the Lean index in `RequestProject/Main.lean` were extended. Two stale references to Lean declarations that do not exist were found in the pipeline documentation (`pennylane_cmt/cone.py`, `scaling.py`) and corrected; I checked that every Lean name cited anywhere in the paper, reports and code now resolves to a real declaration. Finally, `verification/check_cone_theory.py` is a new dependency-free script that checks the combinatorial content of the cone theorems (cluster confinement at every depth, the bound constant in `n` and `L`, degeneration on a bridged topology, invisibility of far edges); it runs here and all its checks pass.

The full Lean development (`lake build`, 8046 jobs) compiles cleanly and contains no `sorry`. All work is committed and pushed.

# Summary of changes for run 0b0a68bc-f189-4bf4-b4e4-1210e77d8008
I reframed the paper around what is actually proved and actually measured, and delivered it as a complete, compiled manuscript, plus one new PennyLane experiment that the previous rounds were missing.

**The manuscript — `manuscript/cmt-qnn-revised.tex` and `manuscript/cmt-qnn-revised.pdf` (18 pages, builds with `tectonic`)**

Title: *Correlation-Mapped Topologies for Quantum Neural Networks: Cluster Constraints, Machine-Checked Guarantees, and a Controlled Empirical Study.* Every theorem carries the name of the Lean declaration that proves it, and every table carries the JSON file it was read from, so nothing in the paper is asserted without one of those two backings. Structure: setting and DLA definitions → why the bounded-degree criterion fails → the cluster criterion that replaces it → the extractor and the correlation statistic → variance and shot-complexity consequences → noise → measurement protocol → five experiments → an explicit "what is established / what is not" section → reproducibility → an appendix indexing all formal statements. Short proof sketches accompany the main theorems, and three figures are regenerated from the results by `pennylane_cmt/make_figures.py`.

The four unsupported claims of the earlier draft are retracted in a table at the front, each with its replacement: bounded degree ⇒ polynomial DLA (refuted by the degree-2 chain) is replaced by `dim g ≤ 2·K·4^b` for topologies cut into clusters of size ≤ b; "80 % sparsity" is replaced by reporting cluster sizes and the exact Lie closure; "immunity" to noise-induced barren plateaus is replaced by a constant-factor depth gain and an unboundedly growing bound ratio; "up to 35×" and "4.6× faster convergence" are replaced by the matched-budget ratios with confidence intervals and by final test losses over five seeds.

**New experiment (Experiment 5, `pennylane_cmt/isoresource.py`, results in `results/exp5_isoresource_*.json`, tabulated in `RESULTS.md`)**

All earlier comparisons change the cluster structure and the gate count together. Experiment 5 compares topologies with the same qubit number, edge count, depth, parameter count and depolarizing-channel count, so only the dynamical Lie algebra differs. At n = 6/L = 4 the variance falls with the exact DLA dimension with a log-log slope of −1.11 (the 1/dim g scaling the corrected theorem predicts) — the first measurement here that supports the algebraic mechanism with resources held fixed. Two caveats come out of the same data and are reported: topologies with *equal* dimension (path vs. star) differ by 4.2–7.3×, so dimension alone does not fix the variance; and at L = 2 path and mixed give numerically identical gradients despite algebras differing by a factor 3–11, because the differing edges lie outside the causal cone of the observable, so DLA-based design arguments are depth-conditional.

**Everything else re-verified in this session:** the Lean development builds with no `sorry` (`lake build`, 8041 jobs), the pipeline self-test passes all checks, and the reference experiments reproduce exactly. The generated notebook `corrected-cmt-experiments.ipynb` now inlines Experiment 5, `REPORT.md` and `RESULTS.md` were extended, `manuscript/README.md` maps each section to its Lean files and results files, and the top-level `README.md` is now a project map. All work is committed and pushed; the compiled PDF and figures are committed too.


# Summary of changes for run 9cde9d9d-6c12-4a4e-95ec-9d07001af6a7
I turned the corrected theory into a working **PennyLane implementation** of the experiments, replacing the notebook cells one for one. New material:

**`pennylane_cmt/` — the corrected pipeline (runnable, tested)**
- `topology.py` — centred Pearson correlation instead of the uncentred sigmoid co-occurrence matrix, and a capacity-constrained topology extractor (edges by decreasing correlation, kept only while the merged cluster stays within a budget `b`) that carries the proved cluster-size bound.
- `dla.py` — exact dynamical Lie algebra dimension of any extracted topology, via Pauli-string Lie closure. This is the number that decides whether a sparsification removes anything; it was never computed before.
- `ansatz.py` — the same circuit as the notebooks (RY encoding, CZ on active edges, RX/RY/RZ layers, `default.mixed`), plus the padding that gives both ansätze the **same per-layer depolarizing budget** (64 vs 18 channels at n = 8 otherwise). Backprop and parameter-shift gradients are checked to agree.
- `stats.py` — `ddof = 1`, variance averaged over all `3nL` parameters, paired draws, bootstrap 95 % interval for the ratio, and the sample size a target effect needs (~500, not 15–50).
- `data.py` — the three official MedMNIST splits, topology fitted on the training split only, with an offline synthetic fallback.
- `experiments.py` — the four experiments under the corrected protocol; `run_all.py` is a CLI writing JSON; `self_test.py` reproduces the proved statements numerically (all pass).
- `corrected-cmt-experiments.ipynb` — a self-contained notebook with the same code inlined, generated by `pennylane_cmt/make_notebook.py`; all its cells were executed successfully.

**Reference run on BreastMNIST (`RESULTS.md`, raw JSON and log in `results/`)**
- Experiment 1 (n = 16): the capacity-constrained topology gives 8 edges, eight clusters of 2, provable `dim ≤ 256` against `4¹⁶−1`; the percentile-thresholded graph is connected, so its bound is vacuous — 80 % sparsity alone proves nothing about the algebra.
- Experiment 2: with matched noise budgets the variance ratios are 2.82 (n = 4), 3.74 (n = 6), 2.35 (n = 8), all with intervals excluding 1; **without** matching they are 5.87 / 15.90 / 28.17, so the notebook comparison is dominated by gate count, not by the algebraic mechanism. No growth with n is visible in that range.
- Experiment 3 (n = 6, matched): the ratio decreases monotonically from 4.65 at p = 0 to 2.56 at p = 0.10 — the advantage is eroded by noise, not induced by it; no critical threshold appears.
- Experiment 4 (n = 4, five seeds, shared splits, one optimizer): test losses 0.894 ± 0.005 (CMT-QNN) vs 0.900 ± 0.009 (HEA), both at the majority-class accuracy — inconclusive under a controlled protocol.

`pennylane_cmt/README.md` maps every correction to the statement in `RequestProject/*.lean` that requires it and lists which notebook cell each function replaces; `REPORT.md` §9.1 indexes the package. The Lean development is unchanged and still builds with no `sorry`. All work is committed and pushed.

To run: `pip install pennylane medmnist scikit-image`, then `python -m pennylane_cmt.self_test` and `python -m pennylane_cmt.run_all --quick`.

# Summary of changes for run e2c1e28e-09a4-499a-91fa-fc4a97a027e0
## Verdict: the simulation code is correct; four of its scientific components are not, and those are now implemented correctly

I went through the shipped implementation component by component and classified each one as (A) mathematically sound but different from the manuscript — in which case I wrote down and proved the statement the code *does* support, so the manuscript can be aligned to it — or (B) not rigorous — in which case I implemented the correct version. The verdict is in the new `IMPLEMENTATION_REVIEW.md`; the new proofs are in `RequestProject/BlockCount.lean`, `Clustering.lean`, `Correlation.lean`, `NoiseBudget.lean`, `Estimator.lean`; the runnable corrected pipeline is `verification/corrected_pipeline.py`. The whole project builds with no `sorry` and uses only the standard axioms.

**A — sound, align the manuscript to the code**

1. *The simulated topology.* The "80 % sparse" edge list is a star at qubit 0, not data-derived — but it is a legitimate sparse ansatz, and at the sizes that were run it does reduce the dynamical Lie algebra. To say so I had to sharpen the cluster bound, because the previous `2·(n+1)·4^b` is numerically vacuous at n = 8. The new bound counts clusters: `dim ≤ 2·Σ_clusters 4^{|cluster|}` and `dim ≤ 2·K·4^b`. It gives `≤ 64` at n = 4, `≤ 1024` at n = 6, `≤ 16384` at n = 8, against `≥ 255 / 4095 / 65535` for the dense ansatz — a factor of at least three at n = 8 — while from n = 10 on the same construction gives no reduction at all.
2. *The unmatched noise budget.* A layer costs `2|E| + n` channels: 64 versus 18 at n = 8. I proved that the gap between the two contraction bounds is a function of the edge counts alone, and that the ratio grows past any factor with depth. That is exactly the corrected Lemma 4.2, and it is what the experiments measure — a gate-count effect, not an algebraic one.

**B — not rigorous, corrected here**

3. *The co-occurrence matrix is not a correlation.* Centring removes exactly the rank-one brightness term (proved as an identity), and the difference is not cosmetic: on explicit data the uncentred statistic ranks a pair of constant, uninformative pixels above a perfectly correlated pair, and the covariance ranks them the other way round. The centred statistic is also invariant under affine renormalisation of the pixel values, which the sigmoid squashing is not.
4. *Thresholding gives no cluster-size guarantee*, and the corrected Lemma 4.1 needs one. I implemented a capacity-constrained extractor (edges by decreasing correlation, kept only if the merged cluster stays within a budget b) and proved: every cluster has at most b qubits; hence `dim ≤ 2·(n+1)·4^b`, linear in n; hence the explicit variance bound `δ[∂L] ≥ C_min/(2·(n+1)·4^b)`; and no edge is dropped unless keeping it would exceed the budget. A worked end-to-end example (data with two independent feature pairs) yields two clusters of two qubits and `dim ≤ 64` against `≥ 255`; the Python self-test reproduces it numerically.
5. *The variance estimator.* I proved that `np.var` (ddof = 0) is the unbiased estimator times (N−1)/N, that the ddof = 1 estimator is unbiased for i.i.d. samples, and a Chebyshev error bar with the implied sample size — about 500 draws to resolve a 20 % effect at 95 % confidence, against the 15–50 used. The Python file implements the corrected protocol: ddof = 1, averaging over all parameters, paired seeds, bootstrap interval for the ratio.
6. *The convergence comparison* is a design problem rather than a mathematical one, so the repair is a written protocol (shared train/test split, one optimizer and epoch budget, ≥ 5 seeds, final test loss instead of percentage reductions) recorded in the Python file.

`IMPLEMENTATION_REVIEW.md` closes with the concrete list of edits to make in the manuscript so that it matches what the code does and what is now proved; `REPORT.md` §9 indexes the new results, and the Lean index in `RequestProject/Main.lean` was updated. All work is committed and pushed.

# Summary of changes for run fc55e963-dc23-4778-b19f-ac33607680d0
I audited the code and numerical results shipped with the manuscript against the corrected theory and against the paper's own text, and turned the key findings into machine-checked Lean theorems. The full audit is in the new `VERIFICATION.md`; the new proofs are in `RequestProject/Implementation.lean` and `RequestProject/Cooccurrence.lean`; the whole project builds with no `sorry` and only the standard axioms.

**Answer: the implementation is a correct simulation of *an* ansatz pair, but it is not an implementation of the protocol the paper describes, and the experiments do not support the headline claims.** The main findings:

1. **The topology is not data-derived in the variance experiments.** All gradient-variance runs (`cmt-barren` cell 2, `asymptotic-variance-8-qubits`, `critical-noise-threshold-8-qubits`) build the "CMT-QNN" edge set as `hea_edges[:20%]` — the lexicographic prefix of the complete edge list. No image, co-occurrence matrix or threshold enters.
2. **At n = 2 the two circuits are literally identical** (`CMT.Impl.cmt_eq_hea_two`), yet a 1.6× improvement is tabulated for n = 2; the archived run of that very cell gives 0.99× for the same circuit.
3. **The simulated topology is a star at qubit 0** — 1 edge at n = 4, 3 at n = 6, 5 at n = 8 with qubits 6,7 completely unentangled (`CMT.Impl.cmtEdges_eight`, `qubits_six_seven_isolated`) — and from n = 10 on it is connected, so its Lie algebra is the full 4ⁿ − 1, the same as the dense ansatz (`CMT.Impl.finrank_cmtDLA_impl_ge`), and no cluster decomposition has blocks smaller than n (`CMT.Impl.impl_block_size_ge`). The implemented sparsification removes no algebra dimension. I also strengthened the underlying theory: *any* connected topology gives the full algebra (`CMT.finrank_cmtDLA_ge_of_backwardConnected`), not just the chain.
4. **The co-occurrence matrix is not a correlation.** Because the data are already in [0,1] and are then passed through a sigmoid without centring, every entry is within 1/32 of the rank-one "brightness" matrix (`CMT.Impl.cooc_sigmoid_sub_rankOne_abs_le`); thresholding such a matrix yields a connected star unless features drop out (`CMT.Impl.finrank_cmtDLA_cooc_ge`). So the 16-qubit data-derived graph also fails the corrected cluster hypothesis unless its connected components are shown to be small — a number the notebooks never report.
5. **The noise budget is not matched:** at n = 8 the dense circuit gets 64 depolarizing channels per layer versus 18. The measured effect is the gate-count mechanism (the corrected Lemma 4.2), not the algebraic mechanism of Theorem 4.1.
6. **The estimator is too noisy for the claimed effects:** variances come from 15–50 samples of a single gradient component with no error bars; two archived runs of the identical 8-qubit p = 0.05 configuration give 2.27× and 1.08× (`CMT.Impl.archived_ratio_runs_inconsistent`), and the noise sweep is non-monotone in p.
7. **Numbers versus text:** the "up to 35×" claim is contradicted by the only archived p = 0.10 run (1.82×, `CMT.Impl.archived_ratio_p010_lt_two`); Table 2 is not reproduced by the archived run of the cell that produces it; Table 3 describes n = 16 with Adam η = 0.05 while the code trains 4 qubits with plain SGD η = 0.15; on the archived losses the BEINIT baseline ends *lower* than CMT-QNN and the layerwise baseline ends lowest of all; the "4.6× faster convergence" is the quotient of two percentage loss reductions.
8. **What is implemented correctly:** the ansatz structure (RY encoding, CZ on active edges, RX/RY/RZ layers), the `default.mixed` + parameter-shift methodology, the layerwise freezing in `sota-2`, the JAX/Optax loops, and Experiment 1, which reproduces Table 1 exactly (τ = 0.3580, 24/120 edges, 80 % sparsity).

`VERIFICATION.md` closes with the minimal set of changes that would make the experiments support the corrected claims (use the data-derived graph everywhere and report its connected components; match noise budgets; average over parameters and seeds with confidence intervals; one controlled training protocol with a held-out test set; correct the stated sizes and optimizers). `verification/check_experiments.py` reproduces the code-level and arithmetic checks without re-running any simulation. `REPORT.md` and the Lean index were updated to point at the new material; `ARISTOTLE_SUMMARY.md` was left untouched. All work is committed and pushed.

# Summary of changes for run 1b7768bc-bdd5-4a43-a2ee-295fd8ba2b22
I restored the earlier Lean formalization of your manuscript's Section 4 into the project (`RequestProject/Weyl.lean`, `Reach.lean`, `DLA.lean`, `Blocks.lean`, `Noise.lean`, `Sampling.lean`, `Main.lean`, `REPORT.md`) and then did what you asked for in this round: wrote down and fully proved corrected, provable versions of the theory. Everything builds with no `sorry` and uses only the standard axioms.

New file: `RequestProject/Corrected.lean`. New prose section: `REPORT.md` §8 ("How the research *can* be proved"), written as statements you can drop into the paper.

**Corrected Lemma 4.1 — the hypothesis to use is bounded cluster size, not bounded degree.**
- `CMT.finrank_cmtDLA_le_of_block_size`: if every active edge stays inside a cluster of at most `b` qubits, then `dim_ℝ g_CMT ≤ 2·(n+1)·4^b` — *linear* in `n` for constant `b`, and with an explicit constant (stronger than the claimed `O(n^{d_max})`).
- `CMT.finrank_cmtDLA_cluster_le`: the same for the concrete cluster topology `CMT.clusterE b`.
- Sharpness: `CMT.finrank_cmtDLA_cluster_self_ge` (one cluster holding all qubits already gives `4ⁿ − 1`) and `CMT.dla_cluster_dichotomy` (clustered ⇒ linear; containing a chain, however sparse ⇒ full `4ⁿ − 1`). This is why the degree criterion cannot be repaired: the counterexample `CMT.finrank_cmtDLA_path_ge` (degree‑2 chain, exponential DLA) stands.

**Corrected Theorem 4.1.** `CMT.gradient_variance_poly_lower_bound`: taking the Eq. (25) decomposition `δ[∂L] = ∑_j C_j/dim(g_j)` as a hypothesis, with the projections nonnegative and at least `Cmin` (the assumption the manuscript uses implicitly, and which is necessary), the cluster bound yields the explicit `δ[∂L] ≥ Cmin/(2·(n+1)·4^b)`.

**Corrected Corollary 4.1.** `CMT.shots_le_of_variance_lower_bound` (resolving a gradient `g ≥ 1/A` at `ε = g/2` costs at most `8·A²·log(2/δ)` shots) and `CMT.shots_poly_of_block_topology`, giving `N_s ≤ 8·(2·(n+1)·4^b/Cmin)²·log(2/δ)`, i.e. quadratic in `n` — the derivation run in the correct direction.

**Corrected Lemma 4.2 — a quantified sparsity advantage.** Immunity is not available (the bound stays exponential in `n` at linear depth, `CMT.contraction_bound_exponential`), but two positive statements are proved: `CMT.contraction_depth_gain` — a lower effective rate multiplies the depth at which a given contraction level is reached by `log(1−q₂)/log(1−q₁) > 1`; and `CMT.contraction_ratio_unbounded` — the ratio of the sparse to the dense bound exceeds any target factor at sufficiently large depth, which is the shape of the advantage your experiments report.

§8.5 of `REPORT.md` gives a suggested restatement of the paper's contribution that is fully covered by these theorems, together with the price it carries (inter-cluster correlations are not representable by a clustered circuit). All work is committed and pushed.
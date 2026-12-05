# How to present the whole research after the abstract that was submitted

**Purpose.** You have already submitted the abstract *"Mitigating Noise-Induced Barren Plateaus in
Quantum Neural Networks via Correlation-Mapped Topology"*.  Since then the theory has been
machine-checked and the experiments have been re-run under controls.  Some of the abstract's
sentences survived, one was replaced, one number cannot be defended in the form it was written,
and the mechanism turned out to be a different one.  This file tells you how to give the talk so
that **nothing you say is stronger than what you can show**, while still presenting the work as
the substantial result it is.

Nothing here is a new scientific claim.  Every number quoted below is copied from
`RESULTS_CAUSAL_CONE.md` (raw JSON in `results/cone/`) or `RESULTS.md` (raw JSON in `results/`),
every "proved" statement is a `sorry`-free Lean 4 theorem in `RequestProject/`, and the audit of
the original notebooks is `VERIFICATION.md`.

Companion files:

* `PRESENTATION_CAUSAL_CONE.md` — the 11-slide content outline (what goes on each slide).
* **this file** — how to *frame* it against the submitted abstract, what to say out loud, what
  not to say, and what to answer when asked.

---

## 1. The one-sentence answer

> Present the abstract's rule as the **proxy you started from**, and the causal cone as the
> **mechanism you found**; put one "what changed since the abstract" slide early, keep it factual
> and unapologetic, and attach a protocol label to every ratio you quote.

Judges do not punish a corrected claim that is corrected *by the authors, in the open, with
stronger evidence*.  They punish a claim whose support disappears under one question.  The whole
of this guide is that one idea applied line by line.

---

## 2. What survived, what changed: the abstract, sentence by sentence

| # | What the abstract says | Status now | What you may say on stage |
|---|---|---|---|
| A1 | NIBPs limit trainability of VQAs/QNNs in the NISQ era | **stands** — this is the published background | Say it as written. |
| A2 | HEA + initialisation tricks do not fix NIBPs because dense entanglement builds 2-designs | **stands** as motivation | Say it as written; cite the literature, not our own draft. |
| A3 | We propose CMT-QNN: a co-occurrence matrix of classical feature correlations maps a sparse entangling structure onto the circuit | **stands, with one fix** — the matrix must be the *centred* Pearson correlation; the uncentred sigmoid co-occurrence used in the first code is within `1/32` of a rank-one brightness matrix (`CMT.Impl.cooc_sigmoid_sub_rankOne_abs_le`), so thresholding it links the brightest pixels, not the most correlated ones | "The extractor is a data-derived correlation graph; we use the centred Pearson correlation — the uncentred version we first coded is dominated by a brightness term, which we found and fixed." |
| A4 | "Constraining the number of entangling gates with an 80 % reduction requirement intrinsically constrains the Dynamical Lie Algebra" | **false as stated** — a path graph has degree 2, is as sparse as a connected graph can be, and already generates the whole of `su(2ⁿ)` (`CMT.finrank_cmtDLA_path_ge`, `CMT.Conn.finrank_cmtDLA_ge_of_connected`); *any* connected topology does | **Do not say it.** Say instead: "Gate count alone certifies nothing — we proved that. What certifies is a bound on the readout's causal cone (or, in the depth-free version, on cluster size)." |
| A5 | 80 % gate reduction | **reproduced as a fact about the design** — the cone-designed sparse topology keeps 5 of 28 gates, **82.1 %** | Say it — and immediately say it is *not* the reason the gradients survive (see slide 6). |
| A6 | "gradient variance 35× larger than the baseline HEA at 10 % noise" | **protocol-dependent, and the original 35× was never supported by the archived runs** (the archived `p = 0.10` run gives 1.8×; `VERIFICATION.md` §0, findings 5–6). The re-run under the abstract's own noise protocol gives **49,164×** (95 % CI 36,644–71,009); under the strictest controls **6.09×**; noiseless **12.6×** (CI 11.5–13.7) | Quote **all three**, always with the protocol attached. Never quote 49,164× alone. |
| A7 | "4.6× faster optimization convergence on BreastMNIST" | **not reproducible as a ratio.** With a bias in the head every topology looks alike at p = 0.10 (16–18 % loss reduction, accuracy 0.731 = the majority class). Circuit-only (no bias) at p = 0.10: the dense ansatz **does not train** (−1.1 % in 40 epochs) while cone designs reduce the loss by up to 10.7 % | "A speed-up ratio is the wrong statistic, because the dense baseline never reaches the level. The honest statement is: under 10 % noise the dense ansatz does not train and the cone designs do." |
| A8 | "topological sparsity functions as a physical barrier against exponential gradient degradation" | **the mechanism is misattributed** — 4-, 5- and 16-gate designs with the *same cone* have identical gradient statistics to every printed digit, and a 16-gate design that **fails** the 80 % rule carries the same certificate (`CMT.ConeDesign.cone_bound_independent_of_gate_count`, `ccExpressive_fails_the_eighty_percent_rule`) | "Sparsity is a *symptom*. The barrier is the causal cone of the readout. This is the main scientific correction of the work, and it is the part we can prove." |
| A9 | "paves the way for scalable robust QML" | **partially supported** — noiseless variance ratio grows 2.0× (n = 4) → 12.0× (n = 8) → 86.6× (n = 14); the certified cone algebra stays at dimension 15 up to n = 32 | Say it with those numbers attached, and with the readout caveat (§6, limitation L2). |

**The two words to strike from the whole talk: "immunity" and "proves".**  You have a *lower bound*
under stated hypotheses, and an ordering that the data support — not immunity, and not a proof of
the empirical claims.

---

## 3. The framing that is both honest and strong

Do **not** frame the talk as "our abstract was wrong".  Do **not** frame it as if the abstract were
already right.  Frame it as a *refinement that was forced by formal verification*:

> "We submitted an abstract in which the design rule was: cut 80 % of the entangling gates.  We
> then machine-checked the argument in Lean, and the first link broke — sparsity does not bound
> the algebra; a path graph already generates everything.  Chasing that failure gave us the
> mechanism we should have had: the **causal cone of the readout**.  The cone rule keeps every
> good empirical consequence the abstract advertised, explains the ones that were coincidences,
> and — unlike the gate-count rule — it is a theorem."

That is a *better* talk than the one the abstract promised, and it is a story judges reward:
a claim, a self-audit, a mechanism, machine-checked certificates, controlled re-measurement.

**Where to put it.** Slide 2, right after the motivation, and in one sentence in the opening.
Never later than the results.  A correction that appears *after* the headline number reads like a
concession extracted under questioning; the same correction *before* the number reads like rigour.

---

## 4. Slide-by-slide script

Use `PRESENTATION_CAUSAL_CONE.md` for the content of each slide.  What follows is what you *say*,
and the honesty constraint on each slide.  (Times assume a 12-minute talk; scale proportionally.)

**S1 — Title + the problem (1 min).**
Say: NIBPs; gradients vanish exponentially under decoherence; HEA makes it worse.
Constraint: attribute this to the literature, not to us.

**S2 — "What changed since the abstract" (1 min). Put this slide in.**
Say the three lines:
1. The abstract's rule was *80 % fewer entangling gates*.
2. Formal verification showed gate count and degree certify nothing: any connected topology has
   the full `4ⁿ − 1`-dimensional algebra.
3. The corrected rule is *bound the depth-`L` causal cone of the readout* — and it is proved.
Constraint: state it flatly, one slide, no apology, then move on. Do not re-open it later.

**S3 — The design rule in one picture (1.5 min).**
The cone of `Z₀` at depth 4; edges admitted only if the cone stays inside `k` qubits; among the
admissible edges take the strongest correlation.  Table: 28 → 5 edges, cone {0,1}, cone algebra
dim 15, certified bound 32 against 65,535.
Constraint: say "certified bound", not "the algebra is 32".

**S4 — Claim 1: the gate reduction (0.5 min).**
82.1 % (5 of 28).  Immediately: "and this is *not* what buys the guarantee — slide 6."

**S5 — Claim 2: gradient variance at p = 0.10 (2 min). The most dangerous slide.**
Show the three protocols on one slide:

| protocol | ratio at p = 0.10 |
|---|---|
| abstract's own protocol (same per-gate noise on both circuits) | **49,164×** (CI 36,644–71,009) |
| equal *total* depolarizing channels | **6.09×** |
| equal noise on the qubits the gradient can see (cone-matched) | **6.09×** |
| no noise at all (pure ansatz effect) | **12.6×** (CI 11.5–13.7) |

Say: "Under the protocol our abstract used, the ratio is five orders of magnitude — but most of
that is simply that a sparse circuit receives fewer noise channels.  The number I would defend is
**6.1× under the strictest control**, and **12.6× with no noise at all**, which is the part that
is a property of the ansatz rather than of the noise budget."
Constraint: never show 49,164× without the 6.09× on the same slide.  150 paired draws, all 96
parameters, bootstrap CIs — say it once, it buys you credibility for the rest.

**S6 — Claim 3: the prediction only the cone rule makes (1.5 min).**
Off-cone gradients are zero to machine precision (max 3.4e-16), noise included.  Ordering the
design family by cone dimension is concordant with the measured variance on **11/11** comparable
pairs; ordering by global algebra dimension, **9/14**.
Say: "This is a falsifiable prediction that the gate-count rule does not make, and it held."

**S7 — The correction: sparsity is not the mechanism (1.5 min).**
4, 5 and 16 gates with the same cone → identical gradient statistics to every printed digit at
every noise level.  A 16-gate design fails the 80 % rule and carries the same certificate.
Say: "So the 80 % requirement was sufficient in our examples and is not necessary — the gate count
is not the explanatory variable."
Constraint: this is the slide that makes the talk honest.  Do not cut it for time.

**S8 — Claim 4: convergence, restated (1.5 min).**
With a bias in the head, at p = 0.10 every topology reduces the loss 16–18 % and reaches accuracy
0.731 — which is exactly the majority-class rate; almost all of that is the head fitting the class
prior.  Remove the bias, so only the circuit can lower the loss: HEA −1.1 % (does not train),
cluster rule 10.7 %, expressive cone 6.1 %, sparsity-only 5.5 %, CC-sparse 3.2 %.
Say: "We could not reproduce a 4.6× ratio, and the reason is instructive: a ratio is undefined
when the baseline never reaches the level.  What we can show is that at 10 % noise the dense
ansatz does not train at all and the cone designs do."
Constraint: always print the majority-class rate next to any accuracy number (0.731 BreastMNIST,
0.625 PneumoniaMNIST).  An accuracy of 0.731 on BreastMNIST is *not* a result.

**S9 — Scaling (1 min).**
Combinatorial: certified cone algebra stays at dimension 15 up to n = 32 while the dense algebra
is `4ⁿ − 1`.  Measured (noiseless, L = 4): 2.0× (n = 4) → 12.0× (n = 8) → 86.6× (n = 14).
Constraint: say "noiseless, four layers, local readout".

**S10 — What is proved, not just measured (1 min).**
Lean 4 + Mathlib, no added assumptions, whole project builds with no `sorry`:
depth-`L` Heisenberg evolution stays in the depth-`L` ball; off-ball edges cannot change it;
cone algebra dimension `≤ 2·4^{|ball|}`; hence `Var ≥ C_min/32` for these eight-qubit designs
(`CMT.ConeDesign.variance_ge_of_ball_subset_coneTwo`); same bound for the 4-, 5- and 16-gate
designs (`cone_bound_independent_of_gate_count`); the 16-gate design fails the 80 % rule
(`ccExpressive_fails_the_eighty_percent_rule`).
Say: "These are not claims in a paper; they are checked by a proof assistant, and so is the
statement that our original gate-count rule does not imply what we said it implied."

**S11 — Limitations (1 min). Put this slide in; it will save you in Q&A.**
* The variance bound is a **lower** bound and is **not tight**: the measured variance does not
  fall like `1/dim`, because at these depths the circuits are far from a 2-design on the cone
  algebra — which is the hypothesis of the variance theorem.  The data support the **ordering** by
  cone dimension, not the exponent.
* The advantage is **specific to a local readout**.  With an all-qubit observable at depth 4 the
  cone is the whole register and the rule gives nothing.
* The headline ratio is protocol-dependent: defensible number **6.1×** at p = 0.10 cone-matched,
  **12.6×** noiseless.
* Simulation only: PennyLane density-matrix simulator, exact gradients, no shot noise, no hardware
  run.  Noisy training used a Pauli-trajectory unravelling validated against the density-matrix
  simulator (max deviation 0.0227 vs a Monte-Carlo standard error of 0.0183 — within 3σ).
* Two datasets, 8 qubits, 4 layers, 4×4 downsampled images.

**S12 — Take-away (0.5 min).**
1. Gate count was a proxy; the **causal cone** is the mechanism, and it is proved.
2. 82.1 % fewer entangling gates, certified cone algebra ≤ 32 against 65,535.
3. 6.1× the dense gradient variance under the strictest control at p = 0.10; 12.6× noiseless;
   49,164× under the abstract's own protocol.
4. Off-cone gradients exactly zero — a prediction the global rule does not make.
5. The advantage grows with the register: 2.0× at n = 4 → 86.6× at n = 14.

---

## 5. Rules for quoting numbers (the part that keeps you safe)

1. **Every ratio carries its protocol.**  Write it *in the cell*, not in the caption:
   "49,164× *(per-gate noise, as in the abstract)*", "6.09× *(cone-matched)*", "12.6× *(noiseless)*".
2. **Every accuracy carries the majority-class rate.**  0.765 vs 0.780 with majority 0.731 is a
   mild effect and you must present it as one.
3. **Every variance carries `n`, `L`, the readout, the number of draws and the CI.**
   8 qubits, 4 layers, `Z₀`, 150 paired draws, all 96 parameters, 95 % bootstrap.
4. **Never quote a number from the original notebooks.**  They are superseded: the audit
   (`VERIFICATION.md`) found that the "CMT" topology there was the lexicographic prefix of the
   complete edge list — a star, not a data-derived graph — that at n = 2 the two circuits were
   literally identical, and that variances came from a single gradient component with 15–50
   samples and no error bars.  Everything you show must come from `results/cone/`.
5. **Say "certified bound" for the Lean numbers and "measured" for the simulation numbers.**
   Colour-code them on the slides if you can: one colour for proved, one for measured.
6. **Do not say "immunity", "eliminates barren plateaus", "polynomial DLA from sparsity", or
   "proves faster convergence".**

### Safe / unsafe wording

| Do not say | Say instead |
|---|---|
| "80 % sparsity constrains the Lie algebra" | "a bounded causal cone constrains the algebra the gradient can see; sparsity by itself does not" |
| "35× (or 49,164×) larger gradient variance" | "49,164× under our abstract's noise protocol, 6.1× under the strictest control, 12.6× noiseless" |
| "4.6× faster convergence" | "at 10 % noise the dense ansatz does not train at all; the cone designs do" |
| "immune to noise-induced barren plateaus" | "the gradient variance is bounded below by a quantity that does not shrink with the register, for a local readout at fixed depth" |
| "our theory proves the speed-up" | "the theory gives a lower bound on the variance; the training behaviour is measured, not proved" |
| "we achieve 78 % accuracy" | "0.780 against a majority-class rate of 0.731" |

---

## 6. Question bank

**Q1. "Your abstract says 35×; your slide says 49,164× and 6.1×. Which is it?"**
"Three different protocols, and I will give you all three.  Under the protocol the abstract used —
the same per-gate noise on both circuits — the re-run gives 49,164×.  Most of that is a noise-budget
effect: the sparse circuit simply receives fewer channels.  Equalise the channels, or equalise the
noise on the qubits the gradient can see, and it is 6.1×.  With no noise at all it is 12.6×, and
that is the purely algebraic part.  The number I defend is 6.1×.  The 35× in the abstract came from
an earlier pipeline that we have since audited and replaced."

**Q2. "So the abstract's number was wrong?"**
"The abstract's number was measured with code that, as we found in our own audit, did not build the
topology from the data — it took the first 20 % of the edge list, which is a star.  We re-ran
everything with the data-derived topology, 150 paired draws, all parameters and bootstrap intervals.
The re-run is what is on the slide."

**Q3. "If sparsity isn't the mechanism, is the whole method dead?"**
"The opposite: the method got a mechanism.  The extractor still produces a sparse data-derived
graph — it must, to keep the cone small — but the rule that certifies trainability is the cone
bound, and I can now show you a 16-gate design that violates the 80 % rule and gets the same
certificate, and three designs with 4, 5 and 16 gates whose gradient statistics are identical
because their cones are identical."

**Q4. "Isn't a small causal cone just a small circuit? You've thrown away expressivity."**
"That is the real cost, and it is why we report the expressive variant: 16 gates, same cone,
same certificate.  Inside the cone you can be as expressive as you like; what is constrained is how
far the readout can see in `L` layers.  And yes — with a global observable the cone is the whole
register and the rule gives nothing.  That is on our limitations slide."

**Q5. "Your bound is a lower bound. Is it tight?"**
"No, and we say so.  The measured variance does not fall like `1/dim`, because at these depths the
circuits are nowhere near a 2-design on the cone algebra, which the variance theorem assumes.
What the data support is the *ordering* by cone dimension — 11/11 concordant pairs — not the
exponent."

**Q6. "Accuracy 0.731 is the majority class. Did you learn anything?"**
"At 10 % noise with a biased head, no — and that is exactly why we removed the bias and reported
the circuit-only experiment, where the dense ansatz fails to train and the cone designs reduce the
loss.  Noiseless, the accuracies are 0.765 for the dense ansatz and 0.771–0.780 for the cone
designs against a 0.731 majority rate, and 0.821 vs 0.810–0.838 on PneumoniaMNIST against 0.625.
The claim of this work is about *trainability*, not about beating a classical baseline on
BreastMNIST."

**Q7. "Eight qubits, 4×4 images. Why should this scale?"**
"Two answers.  Combinatorially, the certified cone algebra stays at dimension 15 up to n = 32 while
the dense algebra is `4ⁿ − 1`; that part is a theorem and needs no simulation.  Empirically, the
noiseless variance ratio grows 2.0× at n = 4 to 86.6× at n = 14.  We have not run noisy simulations
beyond 8 qubits, and we do not claim them."

**Q8. "Have you run on hardware?"**
"No.  Everything is simulation: PennyLane's density-matrix simulator with exact gradients, and for
noisy training a Pauli-trajectory unravelling that we validated against the density-matrix
simulator to within three Monte-Carlo standard errors.  There is no shot noise and no device error
model beyond depolarizing.  Hardware is the obvious next step."

**Q9. "What exactly is machine-checked?"**
"The structural chain: the depth-`L` Heisenberg evolution of the readout stays inside the depth-`L`
ball; edges outside that ball cannot change it; the cone algebra has dimension at most
`2·4^{|ball|}`; hence the variance lower bound; and, for the exact eight-qubit edge lists we
simulate, that the cone is two qubits at every depth with certified bound 32.  Also checked: the
*negative* results — that a degree-2 path already generates `su(2ⁿ)`, so our original sparsity
argument does not go through.  Lean 4 with Mathlib, no `sorry`, no extra axioms."

**Q10. "Does the cone argument depend on the noise model?"**
"The cone statement is a statement about the Heisenberg evolution and the circuit topology, so it
holds channel by channel for local noise; the variance bound is stated under the decomposition and
the `C_min` positivity assumption, which we made explicit because the earlier draft used it
implicitly.  The measurements are for depolarizing noise up to p = 0.10."

**Q11. "Isn't this just light-cone / lattice-locality folklore?"**
"The causal-cone bound itself is the standard locality argument, yes.  What is new here is using it
as a *data-driven design rule* — admit a correlation edge only if the readout's cone stays inside
`k` qubits — and showing that the cone, not the gate count, is what predicts measured gradient
variance under noise, with the certificates checked mechanically for the concrete circuits."

**Q12. "Why did you present a rule you now say is wrong?"**
"Because we checked it afterwards and it did not survive.  We would rather show you the corrected
version with the proof than defend the version that reads better."

**Q13. "What is the single most important number?"**
"Zero: the gradient of every parameter outside the depth-4 cone, to machine precision, under 10 %
noise.  That is the prediction that separates our rule from the gate-count rule."

**Q14. "Can I reproduce this?"**
"Yes — §8 of `RESULTS_CAUSAL_CONE.md` lists the exact commands; the raw JSON of every number is in
`results/cone/` and the Lean development builds from scratch."

---

## 7. The evidence ledger (put a version of this on the poster)

| statement | status | source |
|---|---|---|
| Depth-`L` cone confines the readout's Heisenberg evolution | **proved** | `RequestProject/Cone.lean`, `ConeDesign.lean` |
| Cone algebra dim ≤ 32 for the 8-qubit designs used; ≥ `C_min/32` variance bound | **proved** | `CMT.ConeDesign.variance_ge_of_ball_subset_coneTwo` |
| Same certificate for 4-, 5- and 16-gate designs; 16-gate one fails the 80 % rule | **proved** | `cone_bound_independent_of_gate_count`, `ccExpressive_fails_the_eighty_percent_rule` |
| Sparsity/degree does **not** bound the algebra (path generates `su(2ⁿ)`) | **proved** | `CMT.finrank_cmtDLA_path_ge`, `CMT.Conn.finrank_cmtDLA_ge_of_connected` |
| 82.1 % gate reduction of the extracted design | measured (design table) | `RESULTS_CAUSAL_CONE.md` §2 |
| 49,164× / 6.09× / 12.6× variance ratios at p = 0.10 | measured, 150 paired draws, bootstrap CIs | §3.1–3.3 |
| Off-cone gradients ≤ 3.4e-16 | measured | §4 |
| Dense ansatz does not train at p = 0.10 without a bias; cone designs do | measured, 3 seeds | §5.4 |
| Variance ratio 2.0× → 86.6× for n = 4 → 14, noiseless | measured | §6b |
| Tightness of the bound / the exponent | **not established** | §7 |
| Advantage for a global (all-qubit) observable | **not established, and expected to fail** | §7 |
| Hardware behaviour, shot noise, other noise models | **not tested** | — |

---

## 8. If the judges compare the talk with the submitted abstract

Have this paragraph ready — on a backup slide, and on the handout.  Read it verbatim if asked.

> **Addendum to the submitted abstract.**  After submission we machine-checked the argument of the
> abstract in Lean 4.  Two corrections follow.  (i) The 80 % entangling-gate reduction does not by
> itself constrain the dynamical Lie algebra: any connected topology, including a degree-2 path,
> generates `su(2ⁿ)`.  The correct hypothesis is a bound on the depth-`L` causal cone of the
> readout, which our extractor now enforces by construction, and which we prove implies the
> variance bound.  (ii) The empirical numbers have been re-measured with data-derived topologies,
> 150 paired parameter draws, all parameters and bootstrap intervals.  At 10 % depolarizing noise
> the gradient-variance ratio against the dense ansatz is 49,164× under the abstract's own noise
> protocol, 6.1× when the noise seen by the gradient is equalised, and 12.6× with no noise; the
> "4.6× faster convergence" is withdrawn as a ratio and replaced by the finding that at 10 % noise
> the dense ansatz does not train at all while the cone designs do.  The 80 % figure itself is
> reproduced (82.1 %), but it is a consequence of the design rule and not its mechanism.

### A defensible rewrite of the abstract, for the paper/poster version

> Trainability of variational quantum algorithms in the NISQ era is limited by noise-induced
> barren plateaus.  We ask which structural property of an entangling topology certifies that
> gradients survive, and show — with machine-checked proofs in Lean 4 — that the usual proxies do
> not: any connected topology, however sparse, generates the full `su(2ⁿ)`.  We propose instead a
> data-driven design rule that bounds the depth-`L` causal cone of the readout: an edge of the
> feature-correlation graph is admitted only if the cone stays inside `k` qubits.  For eight
> qubits and four layers the rule yields a topology with 82.1 % fewer entangling gates whose cone
> algebra is certified to have dimension at most 32 against `4⁸ − 1`, and it makes a prediction
> the gate-count rule does not: gradients of all parameters outside the cone vanish identically,
> which we confirm to machine precision under 10 % depolarizing noise.  Measured against the dense
> hardware-efficient ansatz at 10 % noise, the gradient variance is larger by 6.1× when the noise
> seen by the gradient is equalised and by 12.6× with no noise, and the advantage grows with the
> register (2.0× at n = 4 to 86.6× at n = 14, noiseless).  Under 10 % noise and circuit-only
> training the dense ansatz does not reduce the loss at all while the cone-designed circuits do.
> Designs with 4, 5 and 16 entangling gates and the same cone have identical gradient statistics,
> so the operative quantity is the cone, not the sparsity.

---

## 9. Pre-talk checklist

- [ ] Slide 2 is the "what changed since the abstract" slide, and it is *before* any headline number.
- [ ] No ratio appears anywhere without its protocol in the same cell or line.
- [ ] No accuracy appears without the majority-class rate next to it.
- [ ] The words "immunity", "immune", "eliminates barren plateaus" appear nowhere.
- [ ] Proved statements and measured statements are visually distinguished, and every proved one
      names its Lean theorem.
- [ ] Slide 7 (sparsity is not the mechanism) and slide 11 (limitations) are still in the deck
      after you cut for time.
- [ ] Backup slides ready: the three-protocol variance table in full, the circuit-only training
      curves, the design table for both datasets, the addendum paragraph of §8, the audit summary
      of `VERIFICATION.md`.
- [ ] Handout / QR to the repository: `RESULTS_CAUSAL_CONE.md`, `results/cone/`, `RequestProject/`.
- [ ] Every number on every slide traced back to a file — do this once, out loud, the night before.

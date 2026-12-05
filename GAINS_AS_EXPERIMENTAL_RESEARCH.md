# What we have gained if the work is presented as experimental research with a proposed method

This file answers one question: *if CMT-QNN is presented as an **experimental** study, with the
cone-constrained, data-derived topology as the **proposed method**, what do we actually have so
far?* Nothing here is a new measurement. Every number is copied from `RESULTS_CAUSAL_CONE.md`
(raw JSON in `results/cone/`). Every "proved" item is a Lean 4 theorem in `RequestProject/`. The
whole Lean project was rebuilt for this answer: it builds with no `sorry` and adds no axioms.

---

## 1. Short answer

Presenting the work as experimental research is a sound framing, and it suits the material we have.
In an experimental paper the claims are **hypotheses tested by controlled measurements**. They do
not have to be theorems. Our proofs then become *supporting analysis* that explains why the
method should work and which control the experiments need. They no longer carry the paper.

On that footing, the work so far contains:

1. **A clearly specified proposed method.** It is a data-driven rule for choosing the
   entangling topology of a QNN, with a stated design parameter `k`.
2. **Four experimental findings with confidence intervals that clearly support the method:**
   larger gradient variance under noise, exact zero gradients off the cone, cone size predicting
   the ranking of designs, and an advantage that grows with qubit number.
3. **One training finding that supports the method in the setting it targets.** Under 10 % noise
   the dense baseline does not train and the proposed designs do.
4. **An ablation that identifies the mechanism.** The causal cone is what matters, not the gate
   count.
5. **Results that are neutral or negative.** These have to be reported and must not be hidden
   (§4).
6. **Machine-checked theory as a supporting extra.** Few experimental QML papers have this.
7. **A reproducible code base and an experiment suite ready for GPU and IQM hardware.** The suite
   has so far only been rehearsed on CPU and on an emulated IQM device.

What we do **not** have yet is the breadth reviewers expect from a full experimental study (§5).

---

## 2. The proposed method, stated as you would in the paper

> **Cone-constrained correlation-mapped topology (CC-CMT).** Given training images encoded on
> `n` qubits, a circuit depth `L` and a local readout (here `Z₀`), compute the **centred** Pearson
> correlation between features. Visit candidate entangling edges in order of decreasing
> correlation. Admit an edge only if, after adding it, the depth-`L` causal cone of the readout
> still has at most `k` qubits. The resulting graph defines where the CZ gates go in each layer of
> the ansatz (RY encoding, CZ on admitted edges, RX/RY/RZ trainable rotations).

The design parameter is `k`, the cone budget. The baselines are:

* the dense hardware-efficient ansatz (HEA, all 28 edges at n = 8);
* the *sparsity-only* rule from the original abstract (keep the top 20 % of correlations);
* the cluster rule (`b = 2`).

There is also an "expressive" variant: the same cone budget with more gates (16 edges). It serves
as the ablation for gate count.

---

## 3. What has been gained: findings that support the method

Setting unless stated otherwise:

* 8 qubits, 4 layers, readout `Z₀`, BreastMNIST;
* PennyLane density-matrix simulator with exact gradients and depolarizing noise;
* 150 paired parameter draws, variance averaged over all 96 parameters;
* 95 % bootstrap intervals.

### G1 — Larger gradient variance under noise (main result)

Ratio of the proposed design's (CC-sparse, k = 2) gradient variance to the dense HEA's, at p = 0.10:

| noise-budget protocol | ratio | 95 % CI |
|---|---|---|
| same per-gate noise (the abstract's protocol; the sparse circuit gets fewer noise channels) | 49,164× | 36,644 – 71,009 |
| equal noise on the qubits the gradient can see (**cone-matched; the defensible control**) | **6.09×** | 4.79 – 8.28 |
| equal total number of noise channels | 6.09× | 4.79 – 8.28 |
| no noise (pure ansatz effect) | **12.6×** | 11.5 – 13.7 |

All intervals exclude 1, at every noise level tested (p = 0, 0.01, 0.03, 0.05, 0.10). **The number
to put in the paper's abstract is 6.1× (cone-matched) together with 12.6× (noiseless).**

### G2 — The advantage grows with the register

Noiseless, L = 4, 200 paired draws. The variance ratio of the proposed design over the HEA:

| n | 4 | 6 | 8 | 10 | 12 | 14 |
|---|---|---|---|---|---|---|
| ratio | 2.0× | 5.2× | 12.0× | 30.1× | 66.3× | 86.6× |

Lower ends of the 95 % CIs: 1.9, 4.8, 10.9, 26.7, 56.6, 69.2. The HEA variance falls steadily with
n, while the proposed design's variance stays of the same order (4.6e-2 → 1.3e-2).

### G3 — A prediction specific to the method holds exactly

Every parameter outside the readout's depth-4 causal cone has zero gradient to machine precision
(max 3.4e-16), with and without noise. This is a falsifiable prediction that a gate-count rule
does not make, and it held.

### G4 — Cone size predicts the ranking of designs; global algebra size does not

Ranking the six designs by **cone** algebra dimension agrees with the measured variance on **11/11**
comparable pairs. Ranking by **global** algebra dimension agrees on only 9/14.

### G5 — Ablation: the mechanism is the cone, not sparsity

The 4-gate, 5-gate and 16-gate designs share the same two-qubit cone. They give **identical**
variance to every printed digit at every noise level (no-noise and cone-matched protocols). The
16-gate design breaks the abstract's 80 % rule (only 42.9 % reduction) and still matches. The
6-gate sparsity-only design, whose cone is larger (3 qubits), is worse at every noise level. This
is the experiment that justifies proposing a *cone* rule rather than a *sparsity* rule.

### G6 — Trainability under noise (circuit-only training, no bias term)

Loss reduction over 40 epochs at p = 0.10:

| design | loss reduction |
|---|---|
| dense HEA | −1.1 % (**does not train**) |
| cluster rule (b = 2) | 10.7 % |
| CC-expressive (k = 2) | 6.1 % |
| sparsity-only | 5.5 % |
| CC-sparse (k = 2) | 3.2 % |

At p = 0.05 the HEA reaches 0.2 % against 12–14 % for the k = 2 designs.

### G7 — Design-level facts

* The proposed design keeps 5 of 28 gates, an 82.1 % reduction, so the abstract's 80 % figure is
  met.
* Its cone algebra is certified to have dimension at most 32, against `4⁸ − 1 = 65,535` for the
  dense ansatz.
* At larger sizes (n = 12 … 32, combinatorial count, no simulation) the cone algebra dimension
  stays at 15 while the dense algebra grows as `4ⁿ − 1`.

---

## 4. Findings that are neutral or negative (report them; they protect the paper)

| # | finding | what it means for the claim |
|---|---|---|
| N1 | **Without noise, the HEA trains *more* in circuit-only training** (24.2 % loss reduction vs 17.5 % for the k = 2 designs) | The method trades expressivity for trainability under noise. Present it as a noise-regime method, not as universally better. |
| N2 | **With a bias term at p = 0.10 every design behaves the same** (16–18 % loss reduction, accuracy 0.731 = majority class) | No accuracy advantage under noise has been shown. |
| N3 | **Noiseless accuracy differences are small** (BreastMNIST 0.765 HEA vs 0.771–0.780, majority 0.731; PneumoniaMNIST 0.821 vs 0.810–0.838, majority 0.625) | Do not claim better classification. The claim is about *trainability*. |
| N4 | **The k = 3 expressive design does not train at p = 0.10** (−1.0 %) and its cone-matched ratio is only 1.5× | The cone budget `k` matters, so the paper needs a sensitivity analysis over `k`. |
| N5 | The original "35×" and "4.6× faster convergence" are **not reproduced** | Withdraw both. Use G1 and G6 instead. |
| N6 | The theoretical variance bound is a **lower bound that is not tight** | Claim the *ordering* (G4), not the `1/dim` scaling. |
| N7 | With a global (all-qubit) readout the cone is the whole register | The method is specific to local readouts. |

---

## 5. What is still missing for a complete experimental paper

These are gaps a reviewer of an experimental paper is likely to raise. None of them has been run.

1. **A control for the data-driven part.** No experiment yet compares the data-derived graph with
   a *random* graph that has the same cone. Until that is done we cannot claim that the
   correlation data adds anything beyond the cone constraint; G5 suggests the cone dominates.
2. **Comparison with published barren-plateau mitigation methods**, run under the same budgets:
   local cost functions, layer-wise training, identity/BEINIT-style initialisation.
3. **More seeds for training.** The training results use 3 seeds. Use at least 5, report test
   loss with intervals, and apply a significance test.
4. **A sensitivity study over `k` and `L`** (motivated by N4).
5. **Noisy simulations beyond 8 qubits.** G2 is noiseless.
6. **Realistic noise.** So far: depolarizing noise only, no shot noise, no hardware. The
   `cmt_exp/` suite (CUDA and IQM) is ready, but the committed run in `results/REPORT_RUNS.md` used
   the CPU and an emulated IQM device (`fake:apollo`). It is a rehearsal, not a hardware result.
7. **More datasets and larger inputs.** So far: two MedMNIST datasets downsampled to 4×4.

---

## 6. Contribution list in experimental-paper form

1. **Proposed method:** a data-derived entangling topology whose edges are admitted under a bound
   on the readout's causal cone.
2. **Controlled evaluation protocol.** Three noise-budget protocols (unmatched, globally matched,
   cone-matched), paired draws, all-parameter variance, bootstrap intervals, and circuit-only
   training that separates circuit trainability from fitting the class prior.
3. **Empirical result:** 6.1× (cone-matched, p = 0.10) and 12.6× (noiseless) larger gradient
   variance than the dense HEA at 8 qubits. The noiseless advantage grows to 86.6× at 14 qubits.
4. **Mechanism identified by ablation:** designs with equal cones give identical gradient
   statistics regardless of gate count. Cone size ranks designs correctly (11/11), and global
   algebra size does not (9/14).
5. **Trainability under noise:** at p = 0.10 the dense ansatz does not train, while
   cone-constrained designs reduce the loss by up to 10.7 %.
6. **Supporting formal analysis:** machine-checked proofs that sparsity alone certifies nothing,
   and that the causal cone gives a variance lower bound and exact off-cone zero gradients.
7. **Open, reproducible artifacts:** raw JSON, figures, exact commands, plus a GPU/IQM experiment
   suite.

### Suggested one-paragraph abstract in this framing

> We propose a data-driven method for choosing the entangling topology of quantum neural networks
> that limits the causal cone of the readout rather than the number of entangling gates. In
> controlled simulations at eight qubits and four layers under depolarizing noise, the proposed
> topology yields 6.1× (95 % CI 4.8–8.3) larger gradient variance than a dense hardware-efficient
> ansatz at 10 % noise when the noise acting on the readout's cone is matched, and 12.6× without
> noise. The noiseless advantage grows from 2.0× at four qubits to 86.6× at fourteen. Gradients of
> parameters outside the cone vanish to machine precision, and designs with 4, 5 or 16 entangling
> gates but the same cone have identical gradient statistics, which identifies the cone, not
> sparsity, as the operative quantity. Under 10 % noise the dense ansatz fails to train, while the
> proposed designs reduce the loss. Without noise the dense ansatz remains more expressive, and no
> accuracy advantage is observed. Machine-checked proofs show why the cone, rather than gate count,
> controls the gradient.

---

## 7. Where each item lives

| item | file |
|---|---|
| all measured numbers | `RESULTS_CAUSAL_CONE.md`, `results/cone/*.json`, figures in `results/cone/figs/` |
| what may and may not be said, Q&A | `PRESENTING_HONESTLY.md` |
| audit of the original notebooks | `VERIFICATION.md` |
| formal proofs (index) | `RequestProject/Main.lean`, `REPORT.md` |
| GPU / IQM suite (ready to run; rehearsal only so far) | `cmt_exp/`, `EXPERIMENTS.md`, `results/REPORT_RUNS.md` |

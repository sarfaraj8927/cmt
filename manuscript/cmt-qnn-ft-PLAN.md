# Follow-up manuscript: plan, status, and what to do next

This note records the step plan for the follow-up paper
`manuscript/cmt-qnn-ft.tex` ("Spacetime Locality of Gradients under Protection"), an extension of
the CMT-QNN paper into the noisy / partially-protected regime, and the exact status of each step.

The paper answers questions **(1)** and **(2)** of the research-question list (off-cone noise
insensitivity, and survival of the cone bound under syndrome extraction), and frames **(3)–(6)**
as a programme.

---

## Step 0 — Scope decision (done)

Two questions are answered with proofs, four are framed. The reason for this split is that (1)
and (2) are provable in the vocabulary that already exists in this project (Weyl/symplectic Pauli
algebra, balls in the interaction graph, Heisenberg-picture gradients), whereas (3), (4) and (5)
each need one external ingredient (a threshold theorem, an encoding map, a mitigation cost model)
that would have to be built first. Those are stated as programme items in Part III of the paper,
with the missing ingredient named in each case.

## Step 1 — Channel vocabulary (done)

`RequestProject/Channels.lean`

- `pauliAlg S` / `pauliAlgOff S`: the local Pauli algebra of a qubit set and its off-support
  companion. Closure under products (`pauliAlg_mul_mem`) and adjoints
  (`conjTranspose_mem_pauliAlg`), monotonicity, and the commutation lemma
  `commute_of_mem_off_mem_in`, which is the mechanism behind everything in Part I.
- `krausAdj` / `IsTP`: channels in Kraus form and their Heisenberg action.

## Step 2 — Question (1): exact off-cone noise insensitivity (done)

`RequestProject/Channels.lean`, `RequestProject/ProtectionBudget.lean`

- `krausAdj_eq_self_of_off` — an arbitrary trace-preserving channel supported off `S` is the
  identity on `pauliAlg S`. No weakness, unitality or Pauli-structure assumption.
- `trace_krausAdj_eq_of_off`, `heisGrad_krausAdj_eq_of_off` — loss and every gradient exactly
  unchanged.
- `runAdjOff_eq_self` — the same for an arbitrarily long sequence of off-cone channels.
- `cone_noise_irrelevant` — specialised to the depth-`L` causal cone of the readout.
- `runInstrs_filter_eq` — the stronger, practically relevant version: off-cone instructions can be
  deleted from *anywhere* in the circuit, interleaved with the in-cone gates.
- `nonuniform_protection`, `card_protected_le`, `card_unprotected_ge`,
  `unprotected_fraction_ge` — the budget: at most `|A|(d+1)^L` qubits need protection in a
  degree-`d` topology, so a fraction `1 - |A|(d+1)^L / n` of the device is provably irrelevant to
  training.

## Step 3 — Question (2), negative half: the naive bound fails (done)

`RequestProject/Adaptive.lean`

- `ffKraus`, `ffKraus_isTP` — the measure-and-feedforward instruction ("measure `Z` on qubit `m`;
  if the outcome is `-1`, apply the Pauli correction `c`") and its trace preservation.
- `krausAdj_ffKraus` — feedforward maps a readout that anticommutes with the correction to that
  readout times `Z` on the *measured* qubit, which need not be adjacent to it at any depth.
- `exists_state_heisGrad_ne_zero` — a genuine density matrix (positive semidefinite, unit trace)
  witnessing a nonzero gradient whenever the generator anticommutes with the evolved readout.
- `adaptive_cone_bound_fails`, `adaptive_image_not_in_cone` — the two-qubit counterexample with no
  entangling edges at all.

## Step 4 — Question (2), positive half: the feedforward cone (done)

`RequestProject/Adaptive.lean`

- `Instr`, `runInstrs` — circuits as lists of instructions (unitary gates, measurements,
  feedforward corrections, noise), each with a declared support.
- `runInstrs_mem_pauliAlg`, `heisGrad_eq_zero_of_off_region` — the depth-free region form of the
  design rule.
- `augAdj`, `ffCone`, `IsLayer` — the augmented interaction graph (physical edges plus a classical
  edge from each measured qubit to each correction target) and the notion of a local layer.
- `layerAdj_mem_ball_succ` — one layer moves the observable by at most one augmented edge.
- `runLayers_mem_pauliAlg` — depth-`L` confinement in the augmented graph.
- `heisGrad_eq_zero_of_off_ffCone` — the corrected design rule: exactly zero gradient outside the
  depth-`L` feedforward cone, for adaptive circuits.

## Step 5 — Manuscript (done)

`manuscript/cmt-qnn-ft.tex` (build: `tectonic manuscript/cmt-qnn-ft.tex`; PDF committed as
`manuscript/cmt-qnn-ft.pdf`). Structure:

- Part I: the algebra, off-cone channel invariance, deletion, the protection budget, the design
  rule for allocating code distance by cone membership.
- Part II: the obstruction, the counterexample, the feedforward cone, layer confinement, the
  corrected design rule, and an explicit statement of what is good and bad news in it.
- Part III: the four remaining questions as programme items, the simulability window as a
  conjecture, and a limitations section.
- A table mapping every theorem to the Lean declaration that proves it.

Every theorem in Parts I and II carries its Lean name; every claim that is *not* proved is marked
as a conjecture or a programme item.

---

## What is deliberately not claimed

- No new numerics. The paper quotes the previous study's measurements only as prior work.
- No perturbative version of the off-cone theorem: the hypothesis is exact support outside the
  cone, and realistic crosstalk with small matrix elements everywhere is not covered. This is
  stated in the limitations section.
- Nothing about encoded circuits: the model is bare qubits throughout.
- The previous paper's negative result (no immunity to noise-induced plateaus at linear depth) is
  untouched.

## Suggested next steps, in order of expected return

1. **Cone-preserving encodings** (programme item 2 in the paper). The most formalisable: define
   the encoded local algebra as the image of `pauliAlg` under an encoding map, define the logical
   cone in terms of it, and characterise which gate sets keep the classical fan-out relation `F`
   inside a code block. Transversal gates are the plausible positive case.
2. **A quantitative fan-out budget.** `layerAdj_mem_ball_succ` charges one augmented edge per
   layer. Counting how many augmented edges one round of syndrome extraction adds, for a specific
   code, converts the qualitative Part II result into the trade-off of programme item 1.
3. **A perturbative off-cone theorem.** Replace "supported off the cone" by "Kraus operators with
   small in-cone weight" and bound the change in the gradient by that weight; this is what a
   hardware reader will want.
4. **Cone-violation protocol.** Cheap to run, and Part II adds the wrinkle that on a device with
   mid-circuit measurement the test must be run against the feedforward cone, not the physical
   one.

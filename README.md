This project was edited by [Aristotle](https://aristotle.harmonic.fun).

To cite Aristotle:
- Tag @Aristotle-Harmonic on GitHub PRs/issues
- Add as co-author to commits:
```
Co-authored-by: Aristotle (Harmonic) <aristotle-harmonic@harmonic.fun>
```

# CMT-QNN: manuscript, machine-checked theory, and experiments

| what | where |
|---|---|
| **How to present the work honestly against the submitted abstract** (framing, slide script, wording rules, Q&A bank, addendum text) | `PRESENTING_HONESTLY.md` |
| Slide-by-slide content outline for the talk | `PRESENTATION_CAUSAL_CONE.md` |
| Causal-cone results (tables, figures, claim-by-claim comparison with the abstract) | `RESULTS_CAUSAL_CONE.md`, raw data in `results/cone/` |
| **Problem → method → evidence narrative** (what the results say about the question) | `NARRATIVE.md` |
| **The paper** (LaTeX + PDF) | `manuscript/cmt-qnn.tex`, `manuscript/cmt-qnn.pdf`, guide in `manuscript/README.md` |
| Internal working document: the same results written as a revision of an earlier draft — not part of the paper, not for circulation | `manuscript/cmt-qnn-revised.tex`, `manuscript/cmt-qnn-revised.pdf` |
| Formal development (Lean 4 + Mathlib, no `sorry`) | `RequestProject/*.lean`, index in `RequestProject/Main.lean` |
| Experiment pipeline (PennyLane) | `pennylane_cmt/`, notebook `corrected-cmt-experiments.ipynb` |
| **Runnable experiments on the NVIDIA CUDA stack and on real IQM hardware** (install, commands, shot budgets, what each run can establish) | `EXPERIMENTS.md`, code in `cmt_exp/`, walkthrough `notebooks/cmt_cuda_iqm_experiments.ipynb` |
| Numbers behind every table | `results/*.json`, summary in `RESULTS.md` |
| Reports on the original draft | `REPORT.md` (theory), `VERIFICATION.md` (code and numbers), `IMPLEMENTATION_REVIEW.md` (component verdicts) |
| Original manuscript and notebooks | `CMT.pdf`, `*.ipynb` |

Quick start:

```
lake build                                   # the Lean development
python verification/check_cone_theory.py     # cone theorems, checked combinatorially (no deps)
pip install pennylane medmnist scikit-image matplotlib
python -m pennylane_cmt.self_test            # proved statements, checked numerically
python -m pennylane_cmt.run_all --quick      # end-to-end smoke run
tectonic manuscript/cmt-qnn.tex              # rebuild the paper

pip install -r cmt_exp/requirements-cuda.txt # GPU stack (cuQuantum / lightning.gpu)
pip install -r cmt_exp/requirements-iqm.txt  # IQM hardware stack (iqm-client[qiskit])
python -m cmt_exp.selftest                   # both stacks, no GPU or account needed
python -m cmt_exp.cuda.run_all --quick       # GPU suite       -> results/cuda/
python -m cmt_exp.iqm.run_all --backend fake:apollo --quick   # hardware suite -> results/iqm/
python -m cmt_exp.report                     # one report from both
```

This project was edited by [Aristotle](https://aristotle.harmonic.fun).

To cite Aristotle:
- Tag @Aristotle-Harmonic on GitHub PRs/issues
- Add as co-author to commits:
```
Co-authored-by: Aristotle (Harmonic) <aristotle-harmonic@harmonic.fun>
```

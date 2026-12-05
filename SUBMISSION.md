# Submission record — PRX Quantum

Branch: `prx-iqm-submission` (created from `self-contained-certificate-method`).
Phase 1 (clean, self-contained paper scaffold) is complete on this branch.

## Target and central claim

**Target:** PRX Quantum.  **Format stage:** `article` class draft; conversion to REVTeX/PRX style
is a later copy-editing step (no TeX engine is installed in this environment, so the draft has not
been compiled; braces, citations, figure paths and all Lean declaration names were checked
programmatically).

**Claim, stated precisely:** For a layered ansatz with local depolarising noise and a local
observable supported on $A$ at depth $L$, the algebra that can affect the observable is confined
to the depth-$L$ ball $\mathcal{B}_L(A)$ of the entangling graph.  This gives a certified
dimension $\le 2\cdot4^{|\mathcal{B}_L(A)|}$, and, under the explicit variance decomposition
$\delta[\partial L]=\sum_i C_i/d_i$ with $C_i\ge C_{\min}\ge0$ and
$d_i\le\dim\mathfrak{a}$, a lower bound
$\delta[\partial L]\ge C_{\min}/(2\sum_c 4^{|\mathcal{B}_L(A)\cap B^{-1}(c)|})$ when a cluster
partition $B$ is present.  Parameters whose generators lie outside the ball have zero gradient in
the stated model.  A capacity-constrained centred-correlation extractor enforces the cluster
hypothesis by construction.  No immunity to noise-induced plateaus is claimed.

## Manuscript

- `manuscript/prx-cmt-certificate.tex` — the single paper.  It contains no narrative about an
  earlier claim, no competing drafts, and no internal-report material.  Earlier manuscript files
  remain in the repository as a record but are not part of this submission.
- Appendix A maps 25 statements to Lean declarations.  All 58 declaration names referenced in the
  paper were checked against `RequestProject/*.lean`; toolchain pinned at Lean v4.28.0 / Mathlib
  v4.28.0 in `lean-toolchain` and `lakefile.toml`.
- Bibliography uses 12 primary references (McClean 2018; Cerezo 2021 cost-dependent; Uvarov &
  Biamonte 2021; Wang 2021; Holmes 2022; Larocca 2022; Ragone 2024; Fontana 2024; Materia
  2023/QIDA; Yang 2023/MedMNIST; Schuld 2019; Cerezo 2021 VQA; Kandala 2017).  Unverified
  2025/2026 bibliography entries from `cmt-qnn-full.tex` were deliberately excluded.

## Figures and their sources

| slot | file in paper | raw source |
|---|---|---|
| cone-matched variance vs noise | `c2_variance_vs_noise_conematched.png` | `results/cone/`, experiment C2 |
| off-cone gradients | `c3_off_cone_zero.png` | `results/cone/`, experiment C3 |
| cone vs global predictor | `c3_cone_vs_global.png` | `results/cone/`, experiment C3 |
| scaling (optional insertion) | `c6_variance_scaling.png` | `results/cone/`, experiment C6 |
| device H1/H2/H4 | **pending Phase 2** | `results/iqm_real/` (not yet created) |

## Numbers quoted in the paper and their sources

- 12.60× (11.48–13.74) at $p=0$, 6.09× (4.79–8.28) at $p=0.10$, cone-matched;
  49,164× (36,644–71,009) unmatched at $p=0.10$; 4/5/16-gate designs identical —
  `results/cone/`, experiment C2.
- max off-cone gradient $3.4\times10^{-16}$ — `results/cone/`, experiment C3.
- cone 11/11 vs global 9/14 concordance — `results/cone/`, experiment C3.
- 316/316 vs 123/222 (55.4%), slopes $-0.194$ and $-0.096$, 72 configurations to $n=14$ —
  `results/exp6/`, `results/exp6_summary.json`.
- iso-resource ratio 3.108 (2.922–3.306) at $n=6,L=4$; path/star 5.6× at equal global algebra —
  `results/exp5_isoresource_*.json`.
- cone dimension 15 from $n=8$ to $32$; noiseless ratio 2.0× at $n=4$ to 86.6× at $n=14$ —
  `results/cone/`, experiments C5/C6.
- learning: $b=2$ vs complete graph on PneumoniaMNIST, 0.835 vs 0.821 test accuracy;
  bias-free circuit-only at $p=0.10$: dense $-1.12\%$, cluster design $+10.68\%$ —
  `results/exp7/`, `results/exp7_summary.json`.

## Pending phases

**Phase 2 — IQM device confirmation (centerpiece).**
1. `python -m cmt_exp.iqm.run_all --backend iqm:<device> --dry-run` (cost circuits/shots first).
2. Real run: H1 off-cone gradients, H2 variance with shot floor subtracted, optional H4
   device-vs-simulator.  Require `cone_preserved=True` in every result file; exclude runs where
   routing changed the compiled interaction graph.
3. Write to a fresh `results/iqm_real/`; do not overwrite the `fake:apollo` rehearsal in
   `results/iqm/`.
4. Populate Section 7 tables and figures of `prx-cmt-certificate.tex`.

**Phase 3 — supporting numerics.** Random graph with matched cone; one published
plateau-mitigation baseline; sensitivity over k, L, p; consolidate JSON provenance.

**Phase 4 — submission package.** REVTeX/PRX conversion, compiled PDF, reproducibility checklist,
cover letter; submit to PRX Quantum.

## Reproduction commands already documented

`lake build`; `python -m pennylane_cmt.self_test`; `python -m pennylane_cmt.run_cone --exp 2
--samples 150 --cone-matched`; `python -m pennylane_cmt.run_cone --exp 6 --samples 200`;
`python -m pennylane_cmt.make_cone_figures`.

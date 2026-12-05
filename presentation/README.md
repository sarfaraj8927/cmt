# Presentation

Two decks are kept here.

## 1. The 8-slide CMT submission deck (PowerPoint)

`cmt-qnn-slides-8.pptx` — the deck that satisfies the submission rule
*"total number of technical slides must not exceed 8, format .PPT/.PPTX"*.

* 10 slides in the file: **slide 1 title**, **slides 2–9 the eight technical
  slides** (each footer reads *Technical slide k of 8*), **slide 10 references**.
  Title and references are not technical content, so the technical count is
  exactly 8.
* 16:9, native editable PowerPoint shapes, tables and text (no slide images),
  so the text can be edited directly in PowerPoint / Keynote / LibreOffice.
* `cmt-qnn-slides-8.pdf` is a rendering of the same file, for checking the
  layout without opening PowerPoint.

| Slide | Content |
|---|---|
| 1 (title) | Title, authors, affiliation, experimental setting |
| Tech 1 | The problem: barren plateaus, why they are a property of the topology, the design question |
| Tech 2 | Literature (1972–2026) and the four gaps |
| Tech 3 | The original CMT hypothesis and what formal verification established (sparsity/degree certify nothing) |
| Tech 4 | What does certify: the bounded-cluster bound, then the causal cone |
| Tech 5 | Proposed method: cone-constrained topology extraction, pipeline, protocol |
| Tech 6 | Results 1: the design family, gradient variance under three noise protocols |
| Tech 7 | Results 2: off-cone zeros, cone vs global ordering, sparsity as proxy, scaling, convergence |
| Tech 8 | Proved / measured / not established, contributions, limitations, take-away |
| 10 (refs) | References |

### Rebuilding it

```
pip install python-pptx
python3 presentation/make_cmt_pptx.py
```

`make_cmt_pptx.py` is the single source for the deck: edit the text there and
re-run, so the file and its source never drift apart. Figures are read from
`results/cone/figs/`, so re-running `pennylane_cmt/make_cone_figures.py`
updates the deck as well. To export a PDF:

```
soffice --headless --convert-to pdf --outdir presentation presentation/cmt-qnn-slides-8.pptx
```

## 2. The full talk (Beamer)

`cmt-qnn-slides.tex` / `cmt-qnn-slides.pdf` — a 27-slide Beamer deck (16:9) for
a full-length talk; the 8-slide deck above is the compressed version of the same
narrative.

| Slides | Section |
|---|---|
| 1–2 | Title (authors and affiliation), outline |
| 3–4 | Introduction to the problem, motivation |
| 5–6 | Literature review (main line, then the gaps) |
| 7–11 | Proposed method: where we started (CMT hypothesis), what formal checking uncovered (connectivity theorems, cluster criterion, the finite-depth/readout-specific certificate the global algebra cannot give), the causal cone, the cone-constrained extractor |
| 12 | System architecture |
| 13–19 | Results and analysis: design table, gradient variance under three noise protocols, the off-cone-zero prediction, sparsity vs. cone, convergence restated, scaling |
| 20–21 | What is proved / measured / not established, and limitations |
| 22–23 | Contributions, take-away |
| 24–26 | References (journal style) |
| 27 | Thank you (closing slide, no further text) |

Build:

```
tectonic -X compile presentation/cmt-qnn-slides.tex
```

or, with a normal TeX installation, run `pdflatex` twice from inside `presentation/`
(the `\graphicspath` in the preamble covers both cases).

## Sources of the content (both decks)

* Numbers: `RESULTS_CAUSAL_CONE.md` (raw data in `results/cone/*.json`) and `RESULTS.md`
  (raw data in `results/*.json`).
* Figures: `results/cone/figs/*.png`.
* Statements marked *proved* name the corresponding machine-checked theorem in
  `RequestProject/*.lean`.
* Bibliography entries are the ones used in `manuscript/cmt-qnn-full.tex`.

## Conventions

* British English spelling, journal register.
* Authors and affiliation:
  Sarfaraj Khan, Jasmine Sultana, Soamdeep Singha — Department of Computer Science,
  Vidyasagar University, Medinipur, West Bengal 721102.

## Before presenting

Add the venue to the title slide (`\date{...}` in the Beamer preamble, or the
title-slide text block in `make_cmt_pptx.py`) if the talk is given at a named event.

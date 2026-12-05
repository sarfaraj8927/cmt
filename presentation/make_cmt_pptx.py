#!/usr/bin/env python3
"""
Build the 8-technical-slide PowerPoint deck for the CMT / causal-cone study.

Output: presentation/cmt-qnn-slides-8.pptx  (16:9)

Slide budget (CMT submission rule: at most 8 technical slides):

    slide  1 : title           (not technical)
    slides 2-9 : technical slides 1-8
    slide 10 : references      (not technical)

Every number on these slides is taken from RESULTS_CAUSAL_CONE.md
(raw data results/cone/*.json) or RESULTS.md (results/*.json); every
statement marked "proved" names a machine-checked theorem in
RequestProject/*.lean.  Figures come from results/cone/figs/.

Run:  python3 presentation/make_cmt_pptx.py
"""

from pathlib import Path

from pptx import Presentation
from pptx.dml.color import RGBColor
from pptx.enum.shapes import MSO_SHAPE
from pptx.enum.text import MSO_ANCHOR, PP_ALIGN
from pptx.util import Emu, Inches, Pt

ROOT = Path(__file__).resolve().parent.parent
FIGS = ROOT / "results" / "cone" / "figs"
OUT = ROOT / "presentation" / "cmt-qnn-slides-8.pptx"

# ------------------------------------------------------------------ palette
NAVY = RGBColor(0x1F, 0x38, 0x64)
BLUE = RGBColor(0x2E, 0x59, 0x84)
LIGHT = RGBColor(0xE8, 0xEE, 0xF7)
GREY = RGBColor(0x59, 0x59, 0x59)
DARK = RGBColor(0x20, 0x20, 0x20)
GREEN = RGBColor(0x1E, 0x6B, 0x33)
RED = RGBColor(0xA3, 0x22, 0x22)
AMBER = RGBColor(0x8A, 0x5A, 0x00)
WHITE = RGBColor(0xFF, 0xFF, 0xFF)
BOXFILL = RGBColor(0xF2, 0xF5, 0xFA)

SW, SH = 13.333, 7.5
HEAD_H = 0.92
BODY_TOP = 1.06
FOOT_TOP = 6.98

FOOT = "Khan, Sultana & Singha \u2014 Vidyasagar University"

prs = Presentation()
prs.slide_width = Inches(SW)
prs.slide_height = Inches(SH)
BLANK = prs.slide_layouts[6]

_tech = 0


# ------------------------------------------------------------------ helpers
def textbox(slide, x, y, w, h, *, anchor=MSO_ANCHOR.TOP):
    box = slide.shapes.add_textbox(Inches(x), Inches(y), Inches(w), Inches(h))
    tf = box.text_frame
    tf.word_wrap = True
    tf.vertical_anchor = anchor
    tf.margin_left = tf.margin_right = Emu(0)
    tf.margin_top = tf.margin_bottom = Emu(0)
    return tf


def para(tf, text, *, size=13, bold=False, colour=DARK, first=False,
         space_before=4, space_after=0, align=PP_ALIGN.LEFT, bullet=None,
         indent=0.0, italic=False):
    p = tf.paragraphs[0] if first else tf.add_paragraph()
    p.alignment = align
    p.space_before = Pt(0 if first else space_before)
    p.space_after = Pt(space_after)
    if indent:
        p.left_indent = Inches(indent)
    body = text if bullet is None else f"{bullet}  {text}"
    run = p.add_run()
    run.text = body
    run.font.size = Pt(size)
    run.font.bold = bold
    run.font.italic = italic
    run.font.color.rgb = colour
    run.font.name = "Calibri"
    return p


def rich(tf, chunks, *, size=13, first=False, space_before=4, space_after=0,
         align=PP_ALIGN.LEFT, bullet=None):
    """chunks: list of (text, bold, colour) or (text, bold) tuples."""
    p = tf.paragraphs[0] if first else tf.add_paragraph()
    p.alignment = align
    p.space_before = Pt(0 if first else space_before)
    p.space_after = Pt(space_after)
    items = list(chunks)
    if bullet is not None:
        items = [(f"{bullet}  ", False, DARK)] + [
            (c + (DARK,))[:3] for c in items
        ]
    else:
        items = [(c + (DARK,))[:3] for c in items]
    for text, bold, colour in items:
        run = p.add_run()
        run.text = text
        run.font.size = Pt(size)
        run.font.bold = bold
        run.font.color.rgb = colour
        run.font.name = "Calibri"
    return p


def panel(slide, x, y, w, h, *, fill=BOXFILL, line=BLUE, width=1.0):
    shp = slide.shapes.add_shape(MSO_SHAPE.ROUNDED_RECTANGLE,
                                 Inches(x), Inches(y), Inches(w), Inches(h))
    shp.adjustments[0] = 0.04
    shp.fill.solid()
    shp.fill.fore_color.rgb = fill
    shp.line.color.rgb = line
    shp.line.width = Pt(width)
    shp.shadow.inherit = False
    shp.text_frame.text = ""
    return shp


def panel_text(slide, x, y, w, h, heading, *, fill=BOXFILL, line=BLUE,
               head_colour=NAVY, pad=0.16):
    panel(slide, x, y, w, h, fill=fill, line=line)
    tf = textbox(slide, x + pad, y + pad * 0.7, w - 2 * pad, h - 1.2 * pad)
    if heading:
        para(tf, heading, size=13.5, bold=True, colour=head_colour, first=True)
        return tf, False
    return tf, True


def slide_frame(title, subtitle=None, *, technical=True):
    global _tech
    slide = prs.slides.add_slide(BLANK)
    bar = slide.shapes.add_shape(MSO_SHAPE.RECTANGLE, 0, 0,
                                 prs.slide_width, Inches(HEAD_H))
    bar.fill.solid()
    bar.fill.fore_color.rgb = NAVY
    bar.line.fill.background()
    bar.shadow.inherit = False
    tf = bar.text_frame
    tf.word_wrap = True
    tf.margin_left = Inches(0.45)
    tf.margin_top = Inches(0.06)
    tf.vertical_anchor = MSO_ANCHOR.MIDDLE
    para(tf, title, size=24 if len(title) <= 58 else 20.5, bold=True,
         colour=WHITE, first=True)
    if subtitle:
        para(tf, subtitle, size=12.5, colour=RGBColor(0xC7, 0xD4, 0xEA),
             space_before=1)
    if technical:
        _tech += 1
        label = f"Technical slide {_tech} of 8"
    else:
        label = ""
    ftf = textbox(slide, 0.45, FOOT_TOP + 0.16, SW - 0.9, 0.3)
    rich(ftf, [(FOOT, False, RGBColor(0x77, 0x77, 0x77))], size=9.5, first=True)
    if label:
        p = ftf.paragraphs[0]
        r = p.add_run()
        r.text = "     |     " + label
        r.font.size = Pt(9.5)
        r.font.color.rgb = RGBColor(0x77, 0x77, 0x77)
        r.font.name = "Calibri"
    return slide


def table(slide, x, y, w, rows, *, col_w, size=10.5, head_size=10.5,
          row_h=0.28, head_fill=NAVY, bold_rows=()):
    nrows, ncols = len(rows), len(rows[0])
    shape = slide.shapes.add_table(nrows, ncols, Inches(x), Inches(y),
                                   Inches(w), Inches(row_h * nrows))
    tbl = shape.table
    tbl.first_row = True
    tbl.horz_banding = True
    for j, cw in enumerate(col_w):
        tbl.columns[j].width = Inches(cw)
    for i, row in enumerate(rows):
        tbl.rows[i].height = Inches(row_h)
        for j, cell in enumerate(row):
            c = tbl.cell(i, j)
            c.text = ""
            c.margin_left = Inches(0.06)
            c.margin_right = Inches(0.06)
            c.margin_top = Inches(0.02)
            c.margin_bottom = Inches(0.02)
            c.vertical_anchor = MSO_ANCHOR.MIDDLE
            p = c.text_frame.paragraphs[0]
            p.alignment = PP_ALIGN.LEFT if j == 0 else PP_ALIGN.CENTER
            r = p.add_run()
            r.text = str(cell)
            r.font.size = Pt(head_size if i == 0 else size)
            r.font.name = "Calibri"
            r.font.bold = (i == 0) or (i in bold_rows)
            r.font.color.rgb = WHITE if i == 0 else DARK
            c.fill.solid()
            if i == 0:
                c.fill.fore_color.rgb = head_fill
            else:
                c.fill.fore_color.rgb = LIGHT if i % 2 == 0 else WHITE
    return tbl


def picture(slide, name, x, y, w=None, h=None, caption=None, cap_w=None):
    path = FIGS / name
    kw = {}
    if w is not None:
        kw["width"] = Inches(w)
    if h is not None:
        kw["height"] = Inches(h)
    pic = slide.shapes.add_picture(str(path), Inches(x), Inches(y), **kw)
    if caption:
        tf = textbox(slide, x, y + pic.height / 914400 + 0.04,
                     cap_w or (pic.width / 914400), 0.3)
        para(tf, caption, size=9, colour=RGBColor(0x66, 0x66, 0x66),
             first=True, align=PP_ALIGN.CENTER, italic=True)
    return pic


def lean(tf, names, *, size=9.5):
    para(tf, names, size=size, colour=RGBColor(0x44, 0x55, 0x77),
         italic=True, space_before=3)


BUL = "\u2022"
ARROW = "\u2192"


# ================================================================== slide 1
def title_slide():
    slide = prs.slides.add_slide(BLANK)
    band = slide.shapes.add_shape(MSO_SHAPE.RECTANGLE, 0, 0,
                                  prs.slide_width, Inches(3.55))
    band.fill.solid()
    band.fill.fore_color.rgb = NAVY
    band.line.fill.background()
    band.shadow.inherit = False
    band.text_frame.text = ""

    tf = textbox(slide, 0.9, 0.95, SW - 1.8, 2.2)
    para(tf, "Correlation-Mapped Topologies for Quantum Neural Networks",
         size=36, bold=True, colour=WHITE, first=True)
    para(tf, "From a sparsity heuristic to a certified causal-cone design rule",
         size=19, colour=RGBColor(0xBF, 0xD0, 0xE8), space_before=10)

    tf = textbox(slide, 0.9, 3.95, SW - 1.8, 1.6)
    para(tf, "Sarfaraj Khan   \u00b7   Jasmine Sultana   \u00b7   Soamdeep Singha",
         size=19, bold=True, colour=NAVY, first=True)
    para(tf, "Department of Computer Science, Vidyasagar University, "
             "Medinipur, West Bengal 721102", size=14, colour=DARK,
         space_before=6)

    tf, _ = panel_text(slide, 0.9, 5.35, SW - 1.8, 1.25, "")
    para(tf, "8 qubits, 4 layers, BreastMNIST / PneumoniaMNIST, readout Z\u2080, "
             "depolarising noise up to p = 0.10.", size=13, first=True)
    para(tf, "Theory machine-checked in Lean 4 + Mathlib; experiments "
             "reproducible from the released code and JSON results.", size=13)

    tf = textbox(slide, 0.9, FOOT_TOP + 0.12, SW - 1.8, 0.3)
    para(tf, "8 technical slides follow (title and references excluded).",
         size=10, colour=RGBColor(0x77, 0x77, 0x77), first=True)


# =========================================================== technical 1/8
def slide_problem():
    s = slide_frame("The problem: variational circuits stop training",
                    "Barren plateaus are a property of the ansatz \u2014 that is, "
                    "of the entangling topology \u2014 not of the optimiser")

    tf, _ = panel_text(s, 0.45, BODY_TOP + 0.05, 7.4, 2.35,
                       "Setting and failure mode")
    para(tf, "A QNN is a parameterised circuit U(\u03b8) whose loss is an "
             "expectation value   \u2112(\u03b8) = Tr[ O \u00b7 U(\u03b8) \u03c1 "
             "U(\u03b8)\u2020 ],   with O the readout observable.", size=13)
    rich(tf, [("Barren plateau: ", True), ("for expressive ans\u00e4tze the "
              "gradient concentrates exponentially in the qubit number, "
              "Var[\u2202\u2096\u2112] \u2208 O(2\u207b\u207f), so the shot "
              "count needed to see a descent direction grows exponentially.",
              False)], size=13, bullet=BUL)
    rich(tf, [("Noise makes it worse: ", True), ("depolarising noise contracts "
              "the gradient by a further factor exponential in the circuit "
              "depth (noise-induced plateaus).", False)], size=13, bullet=BUL)

    tf, _ = panel_text(s, 0.45, BODY_TOP + 2.55, 7.4, 1.6,
                       "Why it matters now")
    para(tf, "NISQ devices give shallow circuits, restricted connectivity and "
             "real noise; medical imaging with small labelled datasets "
             "(MedMNIST: BreastMNIST, PneumoniaMNIST) is a natural NISQ-scale "
             "target. Every shot is hardware time: an untrainable ansatz is "
             "not a slow method, it is not a usable method.", size=13)

    tf, _ = panel_text(s, 8.05, BODY_TOP + 0.05, 4.85, 2.35,
                       "The design question", fill=RGBColor(0xFD, 0xF1, 0xE7),
                       line=RGBColor(0xC0, 0x7A, 0x30), head_colour=AMBER)
    para(tf, "Which structural property of the entangling graph can be",
         size=12.5)
    para(tf, "(i)  proved to imply a gradient-variance lower bound,", size=12.5,
         indent=0.12)
    para(tf, "(ii) guaranteed by construction by a data-driven extractor, and",
         size=12.5, indent=0.12)
    para(tf, "(iii) shown to predict measured variance?", size=12.5, indent=0.12)

    tf, _ = panel_text(s, 8.05, BODY_TOP + 2.55, 4.85, 1.6,
                       "Answer of this work",
                       fill=RGBColor(0xEC, 0xF6, 0xEC),
                       line=GREEN, head_colour=GREEN)
    para(tf, "For the finite-depth, local-readout setting studied here: the "
             "algebra accessible inside the causal cone of the measured "
             "observable \u2014 not gate count, degree, or the global dynamical "
             "Lie algebra alone.", size=13)

    tf, _ = panel_text(s, 0.45, BODY_TOP + 4.35, 12.45, 0.75, "",
                       fill=LIGHT, line=BLUE)
    rich(tf, [("Heuristic rules (\u201cbe sparse\u201d, \u201cuse few "
               "entangling gates\u201d) are easy to state and widely adopted, "
               "yet they carry no guarantee. ", False),
              ("We wanted a certificate, and we checked it by machine.", True)],
         size=13, first=True)


# =========================================================== technical 2/8
def slide_related():
    s = slide_frame("Literature and the gaps we set out to close")

    rows = [
        ["Period", "Line of work", "What it contributes here"],
        ["1972", "Lieb\u2013Robinson", "Finite group velocity: information "
         "spreads inside a light cone \u2014 the ancestor of our design rule."],
        ["2014\u201318", "VQE, QAOA, hardware-efficient ans\u00e4tze, NISQ",
         "The design vocabulary: rotation layers plus a fixed entangling "
         "graph."],
        ["2018", "McClean et al.", "Barren plateaus: gradients vanish "
         "exponentially for 2-design ans\u00e4tze."],
        ["2021", "Cerezo et al.; Uvarov\u2013Biamonte", "Plateaus are "
         "cost-function dependent; the causal cone of a Pauli string is "
         "defined and the variance bounded by its size \u2014 prior work."],
        ["2021", "Wang et al.; Singkanipa\u2013Lidar", "Noise-induced plateaus "
         "at linear depth: no topology confers immunity."],
        ["2022\u201324", "Larocca; Ragone; Fontana et al.", "The dynamical Lie "
         "algebra (DLA) as descriptor of record: Var ~ 1/dim g, with state and "
         "observable projections."],
        ["2023\u201326", "QIDA, QAS; recent DLA critiques", "Structure from "
         "data and by search; independent reports that the global DLA is an "
         "incomplete descriptor."],
    ]
    table(s, 0.45, BODY_TOP + 0.05, 12.45, rows,
          col_w=[1.05, 3.3, 8.1], size=10.5, head_size=11, row_h=0.3)

    tf, _ = panel_text(s, 0.45, BODY_TOP + 2.72, 12.45, 2.25,
                       "Four gaps", fill=BOXFILL, line=BLUE)
    rich(tf, [("No certificate from inexpensive structural measures. ", True),
              ("Sparsity, gate count and bounded degree are the parameters "
               "most commonly adjusted, yet no theorem connects them to a "
               "variance bound.", False)], size=12, bullet="1.")
    rich(tf, [("No finite-depth, graph-local, observable-specific certificate. ",
               True),
              ("dim g is one number per topology, carries no depth, and takes "
               "the same value on a path and on a star \u2014 whose measured "
               "variances differ.", False)], size=12, bullet="2.")
    rich(tf, [("Data-driven ans\u00e4tze carry no guarantee. ", True),
              ("Correlation- or mutual-information-derived topologies are "
               "plausible, but nothing bounds their algebra.", False)],
         size=12, bullet="3.")
    rich(tf, [("Comparisons under unmatched budgets. ", True),
              ("Sparse-vs-dense comparisons that do not equalise gate count, "
               "noise channels and parameters measure gate count.",
               False)], size=12, bullet="4.")

    tf, _ = panel_text(s, 0.45, BODY_TOP + 5.0, 12.45, 0.72, "",
                       fill=RGBColor(0xFD, 0xF1, 0xE7),
                       line=RGBColor(0xC0, 0x7A, 0x30))
    rich(tf, [("Our position: ", True, AMBER),
              ("retain the data-driven extraction idea, set aside the sparsity "
               "certificate, and replace it with a bound in the causal cone of "
               "the readout \u2014 proved, extractor-enforceable, and tested "
               "under matched budgets.", False, DARK)], size=13, first=True)


# =========================================================== technical 3/8
def slide_negative():
    s = slide_frame("Starting hypothesis, and what formal verification "
                    "established",
                    "All statements on this slide are machine-checked in "
                    "Lean 4 + Mathlib, with no added assumptions")

    tf, _ = panel_text(s, 0.45, BODY_TOP + 0.05, 6.1, 2.5,
                       "The original CMT chain of reasoning")
    para(tf, "Extract an entangling graph from the data correlation matrix and "
             "threshold at the 80th percentile \u21d2 80 % fewer entangling "
             "gates, bounded degree.", size=12.5, bullet="1.")
    para(tf, "Bounded degree \u21d2 the dynamical Lie algebra is polynomial "
             "in n.", size=12.5, bullet="2.")
    para(tf, "Small algebra \u21d2 gradient variance polynomially bounded "
             "below.", size=12.5, bullet="3.")
    para(tf, "\u21d2 immunity to noise-induced barren plateaus; 35\u00d7 "
             "variance, 4.6\u00d7 faster convergence.", size=12.5, bullet="4.")

    tf, _ = panel_text(s, 6.8, BODY_TOP + 0.05, 6.1, 2.5,
                       "What verification established",
                       fill=RGBColor(0xFC, 0xEC, 0xEC), line=RED,
                       head_colour=RED)
    rich(tf, [("Step 2 does not hold, and steps 3 and 4 do not follow.", True)],
         size=13)
    para(tf, "A path \u2014 degree 2, the sparsest connected graph there is "
             "\u2014 already generates the whole of su(2\u207f):   "
             "dim g \u2265 4\u207f \u2212 1.", size=12.5)
    para(tf, "q\u2080 \u2014 q\u2081 \u2014 q\u2082 \u2014 q\u2083 \u2014 "
             "q\u2084 \u2014 q\u2085          dim g \u2265 4\u207f \u2212 1",
         size=13, bold=True, colour=NAVY, align=PP_ALIGN.CENTER)
    lean(tf, "CMT.pathE_degree_le_two \u00b7 CMT.finrank_cmtDLA_path_ge \u00b7 "
             "CMT.dim_not_polynomially_bounded")

    tf, _ = panel_text(s, 0.45, BODY_TOP + 2.7, 12.45, 2.25,
                       "Finding 1 \u2014 inexpensive structural measures "
                       "certify nothing")
    rich(tf, [("Degree is uninformative. ", True),
              ("A degree-2 path generates su(2\u207f).   "
               "[CMT.finrank_cmtDLA_path_ge]", False)], size=12.5, bullet=BUL)
    rich(tf, [("Connectivity alone is uninformative. ", True),
              ("Every connected entangling graph generates the full algebra; "
               "connectivity is exactly the condition the induction needs.   "
               "[CMT.Conn.finrank_cmtDLA_ge_of_connected, "
               "CMT.Conn.chainBuilt_iff_connectedOn]", False)],
         size=12.5, bullet=BUL)
    rich(tf, [("A cut budget does not restore the bound. ", True),
              ("One bridge per cluster boundary restores the full "
               "4\u207f \u2212 1.   [CMT.Conn.cut_edges_restore_full_algebra]",
               False)], size=12.5, bullet=BUL)
    rich(tf, [("The extracted graph itself. ", True),
              ("The percentile-thresholded co-occurrence graph is connected, "
               "so its certificate is without content.   "
               "[CMT.Impl.finrank_cmtDLA_cooc_ge]", False)],
         size=12.5, bullet=BUL)

    tf, _ = panel_text(s, 0.45, BODY_TOP + 5.1, 12.45, 0.72, "",
                       fill=RGBColor(0xFC, 0xEC, 0xEC), line=RED)
    rich(tf, [("Consequence: ", True, RED),
              ("\u201c80 % sparsity\u201d and \u201cbounded degree\u201d cannot "
               "certify trainability, for any threshold. A locality-counting "
               "argument cannot be repaired \u2014 the quantity has to change.",
               False, DARK)], size=13, first=True)


# =========================================================== technical 4/8
def cone_diagram(slide, x, y, w, h):
    """Small schematic: qubit line, depth axis, shaded causal cone."""
    tri = slide.shapes.add_shape(MSO_SHAPE.ISOSCELES_TRIANGLE,
                                 Inches(x + 0.35), Inches(y + 0.15),
                                 Inches(w - 0.7), Inches(h - 0.75))
    tri.rotation = 180
    tri.fill.solid()
    tri.fill.fore_color.rgb = RGBColor(0xD8, 0xEF, 0xD8)
    tri.line.color.rgb = GREEN
    tri.line.width = Pt(1.0)
    tri.shadow.inherit = False
    tri.text_frame.text = ""

    tf = textbox(slide, x + 0.5, y + 0.35, w - 1.0, 0.5)
    para(tf, "causal cone of the readout", size=11, bold=True, colour=GREEN,
         first=True, align=PP_ALIGN.CENTER)

    n = 7
    ybase = y + h - 0.55
    span = w - 1.3
    for i in range(n):
        cx = x + 0.65 + span * i / (n - 1)
        dot = slide.shapes.add_shape(MSO_SHAPE.OVAL, Inches(cx - 0.075),
                                     Inches(ybase), Inches(0.15), Inches(0.15))
        dot.fill.solid()
        dot.fill.fore_color.rgb = RED if i == 3 else RGBColor(0xC5, 0xD6, 0xEE)
        dot.line.color.rgb = NAVY
        dot.line.width = Pt(0.75)
        dot.shadow.inherit = False
        dot.text_frame.text = ""
    tf = textbox(slide, x + 0.2, ybase + 0.18, w - 0.4, 0.3)
    para(tf, "gates outside the cone have exactly zero gradient   "
             "\u00b7   readout Z\u2080 in red", size=10,
         colour=RGBColor(0x66, 0x66, 0x66), first=True, align=PP_ALIGN.CENTER)


def slide_theory():
    s = slide_frame("What does certify: bounded clusters, then the causal cone",
                    "The central theory contribution \u2014 an "
                    "observable-aware, finite-depth, graph-local certificate")

    tf, _ = panel_text(s, 0.45, BODY_TOP + 0.05, 6.2, 2.15,
                       "Bounded-cluster criterion")
    para(tf, "If every entangling edge lies inside a cluster of at most b "
             "qubits and there are K clusters, then", size=12.5)
    para(tf, "dim g \u2264 2 \u03a3\u1d9c 4^|c| \u2264 2K\u00b74\u1d47 "
             "     \u21d2     Var[\u2202\u2112] \u2265 "
             "C\u2098\u1d62\u2099 / (2(n+1)4\u1d47)",
         size=13.5, bold=True, colour=NAVY, align=PP_ALIGN.CENTER)
    rich(tf, [("Sharp: ", True), ("one cluster holding all qubits gives back "
              "4\u207f \u2212 1; the non-negativity of the projections is "
              "necessary, not technical.", False)], size=12)
    lean(tf, "CMT.finrank_cmtDLA_le_sum_blocks \u00b7 "
             "CMT.gradient_variance_poly_lower_bound \u00b7 "
             "CMT.dla_cluster_dichotomy")

    tf, _ = panel_text(s, 0.45, BODY_TOP + 2.3, 6.2, 1.7,
                       "\u2026but the global algebra cannot separate designs",
                       fill=RGBColor(0xFC, 0xEC, 0xEC), line=RED,
                       head_colour=RED)
    para(tf, "Path and star have identical dim g yet measured variances "
             "differing by 4.2\u20137.3\u00d7. Proved: both give "
             "dim g \u2265 4\u207f \u2212 1, while the depth-L cone of "
             "Z\u2080 has \u2264 L+1 qubits on the path and all n on the star. "
             "Moving the readout to Z\u2099\u208b\u2081 reverses the ranking "
             "\u2014 one number per topology cannot express that.", size=12)
    lean(tf, "CMT.Novelty.global_dla_does_not_determine_finite_depth_cone")

    tf, _ = panel_text(s, 6.7, BODY_TOP + 0.05, 6.2, 3.95,
                       "The causal cone \u2014 the quantity that works",
                       fill=RGBColor(0xEC, 0xF6, 0xEC), line=GREEN,
                       head_colour=GREEN)
    para(tf, "In the Heisenberg picture the readout evolves, O \u21a6 "
             "U\u2020 O U, and one layer moves its support by at most one "
             "edge. After L layers O lives inside the depth-L ball "
             "B_L(A) around its support A \u2014 its causal cone.",
         size=12.5)
    rich(tf, [("Cone bound:  Var[\u2202\u2112] \u2265 C\u2098\u1d62\u2099 / "
               "(2\u00b74^|B_L(A)|);  cone \u2229 cluster refinement:  "
               "\u2265 C\u2098\u1d62\u2099 / (2 \u03a3\u1d9c 4^|B_L(A) \u2229 "
               "c|).", True)], size=12.5, bullet=BUL)
    rich(tf, [("Exact zeros: ", True), ("a parameter outside the cone has "
              "gradient identically 0 \u2014 a falsifiable prediction the "
              "global rule does not make.", False)], size=12.5, bullet=BUL)
    rich(tf, [("Uniform in n and L ", True), ("when the readout sits inside "
              "one cluster; and the combinatorial cone really is the "
              "circuit's Heisenberg evolution.", False)], size=12.5, bullet=BUL)
    lean(tf, "CMT.Cone.suppIn_of_coneReach \u00b7 "
             "CMT.Cone.gradient_variance_cone_lower_bound \u00b7 "
             "CMT.Cone.gradient_variance_coneBlock_lower_bound \u00b7 "
             "CMT.Cone.heisGrad_eq_zero_of_coneReach \u00b7 "
             "CMT.Cone.gradient_variance_cluster_uniform \u00b7 "
             "CMT.Heis.circuitConj_mem_coneSpan")

    tf, _ = panel_text(s, 0.45, BODY_TOP + 4.15, 6.2, 1.7,
                       "Why the cone is the right quantity")
    rich(tf, [("Observable-aware ", True), ("\u2014 the global DLA is not; "
              "bounded by depth alone, hence independent of n.",
              False)], size=12, bullet=BUL)
    rich(tf, [("Read off the entangling graph ", True), ("\u2014 enforceable "
              "at design time, before any circuit is run.", False)],
         size=12, bullet=BUL)
    rich(tf, [("Falsifiable ", True), ("in a way no gate-counting rule is: "
              "off-cone gradients must vanish exactly.", False)],
         size=12, bullet=BUL)

    panel(s, 6.7, BODY_TOP + 4.15, 6.2, 1.7, fill=WHITE, line=BLUE)
    cone_diagram(s, 7.4, BODY_TOP + 4.18, 4.8, 1.64)


# =========================================================== technical 5/8
def slide_method():
    s = slide_frame("Proposed method: cone-constrained topology extraction",
                    "The certificate is produced by construction, together "
                    "with the topology")

    # pipeline
    stages = ["Image data\n(MedMNIST)", "Centred Pearson\ncorrelation",
              "Cone-constrained\nedge admission", "Capacity merge\n(cluster "
              "\u2264 b)", "Topology +\ncertificate", "QNN: L = 4,\nreadout "
              "Z\u2080, noise p"]
    x0, y0, bw, bh, gap = 0.45, BODY_TOP + 0.1, 1.87, 0.95, 0.22
    for i, label in enumerate(stages):
        x = x0 + i * (bw + gap)
        box = s.shapes.add_shape(MSO_SHAPE.ROUNDED_RECTANGLE, Inches(x),
                                 Inches(y0), Inches(bw), Inches(bh))
        box.adjustments[0] = 0.12
        box.fill.solid()
        box.fill.fore_color.rgb = LIGHT if i % 2 == 0 else BOXFILL
        box.line.color.rgb = BLUE
        box.shadow.inherit = False
        tf = box.text_frame
        tf.word_wrap = True
        tf.vertical_anchor = MSO_ANCHOR.MIDDLE
        for k, line in enumerate(label.split("\n")):
            para(tf, line, size=11.5, bold=True, colour=NAVY, first=(k == 0),
                 align=PP_ALIGN.CENTER, space_before=0)
        if i < len(stages) - 1:
            atf = textbox(s, x + bw, y0 + bh / 2 - 0.16, gap, 0.3)
            para(atf, ARROW, size=14, bold=True, colour=BLUE, first=True,
                 align=PP_ALIGN.CENTER)

    tf, _ = panel_text(s, 0.45, BODY_TOP + 1.25, 7.6, 3.9,
                       "Algorithm  (pennylane_cmt/conedesign.py)")
    rich(tf, [("Statistic. ", True),
              ("Compute the centred Pearson correlation of the pixel features "
               "\u2014 not the uncentred sigmoid co-occurrence, which provably "
               "ranks pairs differently from the covariance; centring removes "
               "exactly the rank-one brightness term.", False)],
         size=12.5, bullet="1.")
    lean(tf, "CMT.Corr.cooc_ranking_differs_from_cov \u00b7 "
             "CMT.Corr.cov_eq_cooc_sub_mean_mul")
    rich(tf, [("Cone-constrained admission. ", True),
              ("Sweep candidate edges by decreasing correlation; admit an edge "
               "only if the depth-L cone of the readout stays within k "
               "qubits.", False)], size=12.5, bullet="2.")
    rich(tf, [("Capacity merge (optional, global bound). ", True),
              ("Keep an edge only while the merged cluster stays within budget "
               "b; then every cluster has \u2264 b qubits by construction and "
               "the global bound applies to the graph the algorithm outputs.",
               False)], size=12.5, bullet="3.")
    lean(tf, "CMT.Cluster.cluster_sizeLe \u00b7 "
             "CMT.Cluster.finrank_cmtDLA_accepted_le")
    rich(tf, [("Certificate. ", True),
              ("Emit |B_L(A)| and the bound 2\u00b74^|B_L(A)| with the "
               "topology. For the eight-qubit designs this is "
               "machine-checked.", False)], size=12.5, bullet="4.")
    lean(tf, "CMT.ConeDesign.variance_ge_of_ball_subset_coneTwo")

    tf, _ = panel_text(s, 8.3, BODY_TOP + 1.25, 4.6, 1.75,
                       "Experimental protocol",
                       fill=LIGHT, line=BLUE)
    para(tf, "8 qubits, L = 4, 96 parameters, readout Z\u2080; depolarising "
             "noise p \u2264 0.10; 150 paired parameter draws with 95 % "
             "bootstrap intervals; three noise-matching protocols (per-gate, "
             "equal total channels, cone-matched); training with and without "
             "a bias head.", size=12)

    tf, _ = panel_text(s, 8.3, BODY_TOP + 3.15, 4.6, 2.0,
                       "The shift in the design rule",
                       fill=RGBColor(0xFD, 0xF1, 0xE7),
                       line=RGBColor(0xC0, 0x7A, 0x30), head_colour=AMBER)
    rich(tf, [("Bound the cone, do not count the gates.", True)], size=13.5)
    para(tf, "The gate count was the proxy we started from; the cone is the "
             "mechanism the proofs forced us to find. The extractor therefore "
             "optimises the cone directly and reports the bound it achieves, "
             "rather than reporting a sparsity percentage.", size=12)


# =========================================================== technical 6/8
def slide_results1():
    s = slide_frame("Results 1 \u2014 design family, and variance under noise",
                    "8 qubits, L = 4, readout Z\u2080; 150 paired draws, "
                    "variance over all 96 parameters")

    rows = [
        ["design rule", "edges (of 28)", "gate reduction", "cone of Z\u2080",
         "cone alg. dim", "certified bound"],
        ["HEA (dense)", "28", "0.0 %", "all 8 qubits", "65,535", "131,072"],
        ["sparsity-only (80th pct)", "6", "78.6 %", "{0,1,2}", "63", "128"],
        ["CMT b = 2 (cluster rule)", "4", "85.7 %", "{0,1}", "15", "32"],
        ["CC-sparse (cone, k = 2)", "5", "82.1 %", "{0,1}", "15", "32"],
        ["CC-expressive (cone, k = 2)", "16", "42.9 %", "{0,1}", "15", "32"],
    ]
    table(s, 0.45, BODY_TOP + 0.05, 7.6, rows,
          col_w=[2.15, 1.05, 1.15, 1.15, 1.05, 1.05], size=10.5, row_h=0.3,
          bold_rows=(4, 5))

    tf = textbox(s, 0.45, BODY_TOP + 2.15, 7.6, 1.0)
    rich(tf, [("The abstract's 80 % gate reduction is reproduced: ", True),
              ("the cone-designed sparse topology keeps 5 of 28 gates, an "
               "82.1 % reduction.", False)], size=12.5, first=True, bullet=BUL)
    rich(tf, [("5 gates and 16 gates carry the same certificate ", True),
              ("(last two rows): the gate count is not the explanatory "
               "variable.", False)], size=12.5, bullet=BUL)

    rows = [
        ["noise-matching protocol", "variance ratio vs dense", "95 % CI"],
        ["per-gate noise (the abstract's own)", "49,164\u00d7",
         "36,644\u201371,009"],
        ["equal total number of channels", "6.09\u00d7", "\u2014"],
        ["cone-matched noise", "6.09\u00d7", "\u2014"],
        ["no noise (pure ansatz effect)", "12.6\u00d7", "11.5\u201313.7"],
    ]
    table(s, 0.45, BODY_TOP + 3.3, 7.6, rows, col_w=[3.5, 2.3, 1.8],
          size=11, row_h=0.32)

    tf, _ = panel_text(s, 0.45, BODY_TOP + 5.0, 7.6, 0.85, "",
                       fill=RGBColor(0xEC, 0xF6, 0xEC), line=GREEN)
    rich(tf, [("The 35\u00d7 claim is reproduced and exceeded under its own "
               "protocol. ", True, GREEN),
              ("The defensible headline is the strictest control: 6.1\u00d7 at "
               "p = 0.10, and 12.6\u00d7 noiseless. A ratio of this kind is "
               "protocol-dependent and must be reported with its protocol.",
               False, DARK)], size=12.5, first=True)

    picture(s, "c2_variance_vs_noise_unmatched.png", 8.3, BODY_TOP + 0.05,
            w=4.6, caption="Variance vs depolarising strength, per-gate "
                           "protocol.")
    picture(s, "c2_variance_vs_noise_conematched.png", 8.3, BODY_TOP + 3.0,
            w=4.6, caption="Cone-matched protocol: equal noise on the qubits "
                           "the gradient can see.")


# =========================================================== technical 7/8
def slide_results2():
    s = slide_frame("Results 2 \u2014 the cone is the mechanism, and it scales",
                    "The predictions that separate the cone rule from every "
                    "gate-counting rule")

    picture(s, "c3_off_cone_zero.png", 0.45, BODY_TOP - 0.05, w=4.0,
            caption="Gradient magnitude: on-cone vs off-cone parameters.")
    picture(s, "c3_cone_vs_global.png", 4.65, BODY_TOP - 0.05, w=4.0,
            caption="Predicted ordering (cone vs global algebra) against "
                    "measured variance.")
    picture(s, "c6_variance_scaling.png", 8.85, BODY_TOP - 0.05, w=4.05,
            caption="Variance ratio against the dense ansatz as n grows "
                    "(noiseless, L = 4).")

    tf, _ = panel_text(s, 0.45, BODY_TOP + 2.4, 6.15, 3.45,
                       "Predictions confirmed")
    rich(tf, [("Off-cone gradients are exactly zero. ", True),
              ("Every parameter outside the depth-4 cone has gradient zero to "
               "machine precision (\u2264 3.4\u00d710\u207b\u00b9\u2076), with "
               "10 % noise as well; largest off-cone variance in the n \u2264 "
               "14 sweep was 3.2\u00d710\u207b\u00b2\u2079.", False)],
         size=12.5, bullet=BUL)
    rich(tf, [("Ordering by cone dimension matches the measured variance ",
               True),
              ("on 11/11 comparable pairs (316/316 in the 72-configuration "
               "sweep); ordering by global algebra dimension only 9/14 "
               "(55.4 % in the sweep).", False)], size=12.5, bullet=BUL)
    rich(tf, [("Sparsity is a proxy, the cone is the mechanism. ", True),
              ("4-, 5- and 16-gate designs with the same cone give identical "
               "gradient statistics to every printed digit, at every noise "
               "level, under both protocols \u2014 and the 16-gate design "
               "fails the 80 % rule while carrying the same certificate.",
               False)], size=12, bullet=BUL)
    lean(tf, "CMT.ConeDesign.cone_bound_independent_of_gate_count")

    tf, _ = panel_text(s, 6.8, BODY_TOP + 2.5, 6.1, 1.4,
                       "Scaling", fill=LIGHT, line=BLUE)
    rich(tf, [("Combinatorially: ", True), ("the certified cone algebra stays "
              "at dimension 15 up to n = 32, while the dense algebra is "
              "4\u207f \u2212 1.   ", False),
              ("Measured: ", True), ("variance ratio against the dense ansatz "
              "2.0\u00d7 (n = 4) \u2192 12.0\u00d7 (n = 8) \u2192 86.6\u00d7 "
              "(n = 14).", False)], size=12.5)

    tf, _ = panel_text(s, 6.8, BODY_TOP + 4.1, 6.1, 1.7,
                       "Convergence, restated under strict controls",
                       fill=RGBColor(0xFC, 0xEC, 0xEC), line=RED,
                       head_colour=RED)
    para(tf, "With a bias head at p = 0.10 every topology looks alike (the "
             "bias fits the class prior). Without it, over 40 epochs: dense "
             "HEA \u22121.1 % loss reduction (does not train, never reaches "
             "90 %); cluster rule 10.7 %; cone designs reach the level in "
             "2.0\u20133.3 epochs. The 4.6\u00d7 speed-up ratio does not "
             "survive \u2014 a ratio is undefined when the baseline never "
             "reaches the level.", size=12)


# =========================================================== technical 8/8
def slide_status():
    s = slide_frame("What is proved, what is measured, what is not",
                    "Every claim stated against the evidence that supports it "
                    "\u2014 and the take-away")

    rows = [
        ["Statement", "Status", "Evidence"],
        ["Sparsity / bounded degree certify nothing; any connected topology "
         "generates su(2\u207f)", "proved",
         "CMT.Conn.finrank_cmtDLA_ge_of_connected"],
        ["Depth-L Heisenberg evolution stays inside the depth-L ball",
         "proved",
         "CMT.Cone.suppIn_of_coneReach, Heis.circuitConj_mem_coneSpan"],
        ["Cone algebra dim \u2264 2\u00b74^|B_L(A)|, hence Var \u2265 "
         "C\u2098\u1d62\u2099/32 here; off-cone gradients vanish; "
         "certificate independent of gate count", "proved",
         "CMT.ConeDesign.variance_ge_of_ball_subset_coneTwo, "
         "Cone.heisGrad_eq_zero_of_coneReach"],
        ["No ansatz is immune to noise; sparsity buys a depth gain only",
         "proved",
         "CMT.contraction_bound_exponential, contraction_depth_gain"],
        ["6.09\u00d7 variance at p = 0.10 (strict controls), 12.6\u00d7 "
         "noiseless, 49,164\u00d7 per-gate", "measured",
         "results/cone/*.json, \u00a73"],
        ["Cone ordering concordant 11/11 (316/316 in the wide sweep); "
         "advantage grows 2.0 \u2192 86.6\u00d7", "measured",
         "\u00a74, \u00a76"],
        ["The 1/dim rate (measured slope \u22120.19, not \u22121); advantage "
         "for a global observable; the 4.6\u00d7 convergence ratio; classical "
         "simulability", "not established",
         "bound is loose; cone is then the whole register; baseline never "
         "reaches the level; open question"],
    ]
    tbl = table(s, 0.45, BODY_TOP + 0.05, 12.45, rows,
                col_w=[5.6, 1.55, 5.3], size=10, head_size=10.5, row_h=0.3)
    status_colour = {"proved": GREEN, "measured": BLUE,
                     "not established": RED}
    for i in range(1, len(rows)):
        run = tbl.cell(i, 1).text_frame.paragraphs[0].runs[0]
        run.font.bold = True
        run.font.color.rgb = status_colour[rows[i][1]]

    tf, _ = panel_text(s, 0.45, BODY_TOP + 2.8, 6.15, 3.05, "Contributions")
    para(tf, "A negative result that redirects the most commonly used design "
             "parameter: sparsity, degree and gate-count budgets provably "
             "certify nothing.", size=11, bullet="1.")
    para(tf, "A certifying bounded-cluster criterion, with its sharpness, its "
             "dichotomy and the variance / shot-count corollaries.",
         size=11, bullet="2.")
    para(tf, "The observable-aware causal-cone refinement \u2014 the central "
             "contribution. The cone is prior work (Uvarov\u2013Biamonte "
             "2021); new here is a cone bound read off the entangling graph "
             "at finite depth, enforceable at design time and proved separate "
             "from the global algebra.", size=11, bullet="3.")
    para(tf, "A data-driven extractor that satisfies the hypothesis by "
             "construction, emitting a non-vacuous certificate.",
         size=11, bullet="4.")
    para(tf, "A controlled protocol, a re-measurement of every headline "
             "claim, and a machine-checked theory.", size=11, bullet="5.")

    tf, _ = panel_text(s, 6.8, BODY_TOP + 2.85, 6.1, 2.05,
                       "Limitations", fill=RGBColor(0xFC, 0xEC, 0xEC),
                       line=RED, head_colour=RED)
    para(tf, "The variance bound is a lower bound and is not tight: the data "
             "support the ordering by cone dimension, not the exponent. The "
             "advantage is specific to a local readout. Noisy training used a "
             "Pauli-trajectory unravelling validated against the "
             "density-matrix simulator (max deviation 0.0227 against a "
             "Monte-Carlo standard error of 0.0183). Accuracies must be read "
             "against the majority-class rate (0.731 / 0.625) and the gains "
             "are modest. Two datasets, up to n = 14 simulated qubits, no "
             "hardware run.", size=11)

    tf, _ = panel_text(s, 6.8, BODY_TOP + 5.0, 6.1, 0.8, "",
                       fill=RGBColor(0xEC, 0xF6, 0xEC), line=GREEN)
    rich(tf, [("Take-away: ", True, GREEN),
              ("design the entangling structure so that the algebra generated "
               "inside the readout's causal cone stays small \u2014 the gate "
               "count was only ever a proxy for that.", False, DARK)],
         size=12.5, first=True)


# ================================================================ references
def slide_references():
    s = slide_frame("References", technical=False)
    refs_left = [
        "E. H. Lieb and D. W. Robinson, \u201cThe finite group velocity of "
        "quantum spin systems,\u201d Commun. Math. Phys., 28(3):251\u2013257, "
        "1972.",
        "A. Peruzzo et al., \u201cA variational eigenvalue solver on a "
        "photonic quantum processor,\u201d Nat. Commun., 5:4213, 2014.",
        "E. Farhi, J. Goldstone and S. Gutmann, \u201cA quantum approximate "
        "optimization algorithm,\u201d arXiv:1411.4028, 2014.",
        "A. Kandala et al., \u201cHardware-efficient variational quantum "
        "eigensolver for small molecules and quantum magnets,\u201d Nature, "
        "549:242\u2013246, 2017.",
        "J. Preskill, \u201cQuantum computing in the NISQ era and beyond,\u201d "
        "Quantum, 2:79, 2018.",
        "J. R. McClean et al., \u201cBarren plateaus in quantum neural network "
        "training landscapes,\u201d Nat. Commun., 9:4812, 2018.",
        "M. Cerezo et al., \u201cCost function dependent barren plateaus in "
        "shallow parametrized quantum circuits,\u201d Nat. Commun., 12:1791, "
        "2021.",
    ]
    refs_right = [
        "A. V. Uvarov and J. D. Biamonte, \u201cOn barren plateaus and "
        "cost function locality in variational quantum algorithms,\u201d "
        "J. Phys. A, 54:245301, 2021.",
        "S. Wang et al., \u201cNoise-induced barren plateaus in variational "
        "quantum algorithms,\u201d Nat. Commun., 12:6961, 2021.",
        "A. Pesah et al., \u201cAbsence of barren plateaus in quantum "
        "convolutional neural networks,\u201d Phys. Rev. X, 11:041011, 2021.",
        "M. Larocca et al., \u201cDiagnosing barren plateaus with tools from "
        "quantum optimal control,\u201d Quantum, 6:824, 2022.",
        "M. Ragone et al., \u201cA Lie algebraic theory of barren plateaus for "
        "deep parameterized quantum circuits,\u201d Nat. Commun., 15:7172, "
        "2024.",
        "E. Fontana et al., \u201cCharacterizing barren plateaus in quantum "
        "ansatze with the adjoint representation,\u201d Nat. Commun., 15:7171, "
        "2024.",
        "M. Cerezo et al., \u201cDoes provable absence of barren plateaus imply "
        "classical simulability?\u201d arXiv:2312.09121, 2023.",
    ]
    tf = textbox(s, 0.45, BODY_TOP + 0.1, 6.1, 5.6)
    for i, r in enumerate(refs_left):
        para(tf, r, size=11.5, first=(i == 0), space_before=7)
    tf = textbox(s, 6.8, BODY_TOP + 0.1, 6.1, 5.6)
    for i, r in enumerate(refs_right):
        para(tf, r, size=11.5, first=(i == 0), space_before=7)

    tf = textbox(s, 0.45, FOOT_TOP - 0.35, 12.45, 0.35)
    para(tf, "Code, machine-checked proofs and raw results are released with "
             "the paper; every figure here is regenerated from "
             "results/cone/*.json.", size=10.5, italic=True,
         colour=RGBColor(0x66, 0x66, 0x66), first=True)


def main():
    title_slide()
    slide_problem()
    slide_related()
    slide_negative()
    slide_theory()
    slide_method()
    slide_results1()
    slide_results2()
    slide_status()
    slide_references()

    core = prs.core_properties
    core.title = "Correlation-Mapped Topologies for Quantum Neural Networks"
    core.author = "Sarfaraj Khan; Jasmine Sultana; Soamdeep Singha"
    core.subject = ("Certified causal-cone design rule for trainable "
                    "quantum neural networks")

    prs.save(str(OUT))
    print(f"wrote {OUT}  ({len(prs.slides.__iter__.__self__._sldIdLst)} slides,"
          f" {_tech} technical)")


if __name__ == "__main__":
    main()

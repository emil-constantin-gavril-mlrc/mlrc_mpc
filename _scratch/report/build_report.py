"""Build the MPC course-project report (.docx).

Sections that need MATLAB-verified numbers read them from KNOWN (filled from
_scratch/report/log.txt).  Figures are embedded when the PNG exists.
"""
import json
import os

from docx import Document
from docx.enum.section import WD_ORIENT
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.shared import Inches, Pt, RGBColor

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
FIGDIR = os.path.join(HERE, "figs")
OUT = os.path.join(ROOT, "MPC_report.docx")

# ---------------------------------------------------------------- verified numbers
KNOWN = {}
try:
    with open(os.path.join(HERE, "keynumbers.json"), "r", encoding="utf-8") as fh:
        KNOWN = json.load(fh)
except FileNotFoundError:
    pass


def k(key, default="n/a"):
    """Verified number/string from the MATLAB log."""
    return KNOWN.get(key, default)


# ---------------------------------------------------------------- document helpers
doc = Document()

sec = doc.sections[0]
BODY = "Cambria"
MONO = "Consolas"

style = doc.styles["Normal"]
style.font.name = BODY
style.font.size = Pt(11)
style.paragraph_format.space_after = Pt(6)
style.paragraph_format.line_spacing = 1.12

for lvl, size in ((1, 16), (2, 13), (3, 11.5)):
    st = doc.styles["Heading %d" % lvl]
    st.font.name = BODY
    st.font.size = Pt(size)
    st.font.color.rgb = RGBColor(0x1F, 0x3B, 0x57)
    st.paragraph_format.space_before = Pt(12 if lvl == 1 else 9)
    st.paragraph_format.keep_with_next = True


def H(text, level=1):
    doc.add_heading(text, level=level)


def P(text, italic=False, size=None, space_after=6):
    p = doc.add_paragraph()
    r = p.add_run(text)
    r.italic = italic
    if size:
        r.font.size = Pt(size)
    p.paragraph_format.space_after = Pt(space_after)
    return p


def LEAD(text):
    p = P(text)
    for r in p.runs:
        r.italic = True
        r.font.size = Pt(10)
        r.font.color.rgb = RGBColor(0x44, 0x44, 0x44)
    return p


def EQ(text):
    """Display equation, monospace, centred-ish, no spell-check noise."""
    p = doc.add_paragraph()
    p.paragraph_format.left_indent = Inches(0.35)
    p.paragraph_format.space_before = Pt(4)
    p.paragraph_format.space_after = Pt(6)
    r = p.add_run(text)
    r.font.name = MONO
    r.font.size = Pt(10)
    return p


def BUL(items):
    for it in items:
        p = doc.add_paragraph(style="List Bullet")
        p.add_run(it)
        p.paragraph_format.space_after = Pt(3)


def NUM(items):
    for it in items:
        p = doc.add_paragraph(style="List Number")
        p.add_run(it)
        p.paragraph_format.space_after = Pt(3)


def CODE(lines):
    for ln in lines if isinstance(lines, (list, tuple)) else [lines]:
        p = doc.add_paragraph()
        p.paragraph_format.left_indent = Inches(0.3)
        p.paragraph_format.space_after = Pt(0)
        r = p.add_run(ln)
        r.font.name = MONO
        r.font.size = Pt(9)
    doc.add_paragraph().paragraph_format.space_after = Pt(2)


def TAB(headers, rows, widths=None, fontsize=9.5):
    t = doc.add_table(rows=1, cols=len(headers))
    t.style = "Light Grid Accent 1"
    t.autofit = True
    hdr = t.rows[0].cells
    for i, h in enumerate(headers):
        hdr[i].text = ""
        p = hdr[i].paragraphs[0]
        r = p.add_run(h)
        r.bold = True
        r.font.size = Pt(fontsize)
    for row in rows:
        cells = t.add_row().cells
        for i, val in enumerate(row):
            cells[i].text = ""
            p = cells[i].paragraphs[0]
            r = p.add_run(str(val))
            r.font.size = Pt(fontsize)
            if i and str(val).replace(".", "").replace("-", "").replace("+", "").isdigit():
                p.alignment = WD_ALIGN_PARAGRAPH.RIGHT
    if widths:
        for row in t.rows:
            for i, w in enumerate(widths):
                row.cells[i].width = Inches(w)
    doc.add_paragraph().paragraph_format.space_after = Pt(2)
    return t


FIGN = {"n": 0}


def FIG(name, caption, width=6.3):
    path = os.path.join(FIGDIR, name)
    if not os.path.exists(path):
        alt = os.path.join(FIGDIR, name.replace(".png", "") + ".png")
        if os.path.exists(alt):
            path = alt
    if not os.path.exists(path):
        P("[figure pending - not produced yet: %s]" % name, italic=True)
        return
    FIGN["n"] += 1
    p = doc.add_paragraph()
    p.alignment = WD_ALIGN_PARAGRAPH.CENTER
    p.add_run().add_picture(path, width=Inches(width))
    cap = doc.add_paragraph()
    cap.alignment = WD_ALIGN_PARAGRAPH.CENTER
    r = cap.add_run("Figure %d. %s" % (FIGN["n"], caption))
    r.italic = True
    r.font.size = Pt(9)
    cap.paragraph_format.space_after = Pt(10)


def PAGEBREAK():
    doc.add_page_break()


# ================================================================ title page
p = doc.add_paragraph()
p.alignment = WD_ALIGN_PARAGRAPH.CENTER
r = p.add_run("MODEL PREDICTIVE CONTROL")
r.bold = True
r.font.size = Pt(26)
r.font.color.rgb = RGBColor(0x1F, 0x3B, 0x57)

p = doc.add_paragraph()
p.alignment = WD_ALIGN_PARAGRAPH.CENTER
r = p.add_run("Fundamentals, implementation review and experimental verification\n"
              "of a MATLAB MPC project: DC motor (laboratory) and vehicle drivetrain (project)")
r.font.size = Pt(13)

doc.add_paragraph()
p = doc.add_paragraph()
p.alignment = WD_ALIGN_PARAGRAPH.CENTER
r = p.add_run("Course: Modelling and Predictive Control - MSc Mechatronic Systems Engineering (MLRC), year II\n"
              "Institution: TU Asis / course material by Assoc. prof. Anca MAXIM\n"
              "Work streams: Laboratory (DC motor) and Project (vehicle drivetrain), each from the I/O model "
              "and from the state-space model\n"
              "Software: MATLAB R2025b (%s), Control System Toolbox, Optimization Toolbox, Signal Processing Toolbox"
              % k("matlab_version", "25.2.0.2998904"))
r.font.size = Pt(10.5)

doc.add_paragraph()
P("All numerical results in this report were produced by running the repository code and the verification "
  "harnesses in _scratch/report/ under MATLAB R2025b. No file under src/ was modified: the repository is "
  "byte-identical to what was received; every problem found is documented in section 8 with the evidence "
  "generated in _scratch/, and every suggested fix is written advice rather than an applied patch.",
  italic=True)

PAGEBREAK()

# ================================================================ contents
H("Contents")
toc_items = [
    "1. Purpose, method and how to reproduce the results",
    "2. MPC in the notation used by the course and by this repository",
    "3. Unconstrained finite-horizon MPC: the closed-form solution",
    "4. Relation to LQR, the horizon and the terminal weight",
    "5. Hard constraints and the quadratic programme",
    "6. Reference tracking and disturbance rejection",
    "7. Stability and recursive feasibility",
    "8. The repository: architecture and mathematics mapping",
    "9. Verification experiments and results",
    "10. Input/output MPC: Diophantine equations and GPC (not present in the repository)",
    "11. Issue list with suggested fixes (no source code was edited)",
    "12. Conclusions and recommendations",
    "A. Notation and matrix shapes",
    "B. Reproducing the experiments",
    "C. Course material index used",
]
for it in toc_items:
    p = doc.add_paragraph(style="List Bullet")
    p.add_run(it).font.size = Pt(10.5)

PAGEBREAK()

# ================================================================ 1 purpose
H("1. Purpose, method and how to reproduce the results")
P("The assignment for this course project is to work through the basics of Model Predictive Control (MPC) "
  "and report back. Concretely, the repository under src/ contains two MPC study cases, each of which must "
  "be built both from the input/output (transfer-function) description of the plant and from the state-space "
  "description:")
BUL([
    "Laboratory: a separately excited DC motor, state-space model in src/laboratory/laboratory_ss.json, "
    "sampling time Ts = 0.02 s, simulation horizon 2 s, the theme asks for validation of an I/O-MPC "
    "(Diophantine equations) and of an SS-MPC (prediction matrices).",
    "Project: a vehicle drivetrain with axle shuffle dynamics, state-space model in "
    "src/project/project_ss.json, Ts = 0.01 s, simulation horizon 30 s, theme constraints torque saturation, "
    "torque rate limit, engine-speed and wheel-speed limits.",
])
P("Method used for this report:")
NUM([
    "the course slides (doc/MPC_courseSS_part1.pdf, 113 slides) were read end-to-end and the mathematics was "
    "restated in the course notation (section 2-7);",
    "every function in src/helpers/ was read line by line and mapped onto that mathematics (section 8);",
    "the code was then executed in MATLAB R2025b, both as-is (exactly the call pattern of src/main.m) and "
    "through two independent verification harnesses written for this report under _scratch/report/: "
    "mx_report_experiments.m (models, the four main.m runs, gain/horizon/weight diagnostics, constrained-QP "
    "deep dive, weight tuner) and mx_io_mpc_demo.m (Diophantine/GPC design, closed-loop grid, equivalence "
    "with the state-space law);",
    "the I/O-based MPC required by both themes was reconstructed from the course themes (Diophantine "
    "equations, generalised predictive control) and implemented in _scratch/, because no such implementation "
    "exists in src/ (section 10);",
    "every inconsistency between the model in the JSON files and the equations in the project theme was "
    "quantified rather than asserted (section 9.3).",
])
P("Scope and limits. The two Simulink models (src/laboratory/laboratory_ss.slx, src/project/project_ss.slx) "
  "were not part of this verification pass, and the scanned homework solution pages in "
  "doc/homework_result/ are image-only: the OCR text extraction produced 4 bytes, and the images could not be "
  "read by the assistant used here, so the worked homework example in section 9.1 was derived independently "
  "from doc/Homework_SS.pdf rather than compared with the scanned pages. Everything else was executed.")

# ================================================================ 2 basics
H("2. MPC in the notation used by the course and by this repository")
P("MPC solves, at every sampling instant k, a finite-horizon optimal control problem for the predictive model "
  "of the plant, applies only the first element of the resulting optimal input sequence, and repeats the "
  "whole computation at the next instant. This is the receding-horizon principle; the move horizon is 1 in "
  "this repository.")
EQ("plant (discrete time):   x(k+1) = A_d x(k) + B_d u(k),      y(k) = C_d x(k),   x(0) = x_0\n"
   "prediction horizon:      N   (course N_p),  control horizon: N_u = N (course uses N_u = N)\n"
   "stacked input:           U = [u(k)' u(k+1)' ... u(k+N-1)']'\n"
   "stacked state trajectory:X = [x(k+1)' x(k+2)' ... x(k+N)']'")
P("Discretisation. The course insists that the discrete model must be exact for a zero-order hold (ZOH) on "
  "the continuous plant x_dot = A_c x + B_c u, i.e.")
EQ("A_d = e^(A_c T),      B_d = integral_0^T e^(A_c tau) d tau * B_c")
P("which is exactly what c2d(ss(Ac,Bc,Cc,Dc), Ts) does in MATLAB (ZOH is the default). The repository follows "
  "this in runMPCStudy.m. The structural conditions required for the theory to work are (A_d, B_d) "
  "stabilizable and (C_d, A_d) detectable; the course additionally takes H = C_d and, for the presentation of "
  "the unconstrained case, H = I (all states measured). In src/, C is not the identity for either case, so "
  "the implementation is an output-feedback MPC in which the state is assumed available for feedback - there "
  "is no observer anywhere in the repository (issue 15).")
P("Cost function (course chapter 2). With Q = Q' >= 0, R = R' > 0 and a terminal weight P = P' >= 0:")
EQ("V(x,U) = x_N' P x_N + sum_{i=0}^{N-1} ( x_i' Q x_i + u_i' R u_i )\n"
   "       = x' Q_bar x + X' Omega X + U' Psi U")
EQ("Omega = blkdiag(Q, ..., Q, P)   (N-1 copies of Q, then P)\n"
   "Psi   = blkdiag(R, ..., R)      (N copies of R)")
P("Prediction matrices. Eliminating the states gives X = Phi x + Gamma U with")
EQ("| A_d      |            | B_d                 0      ... 0 |\n"
   "| A_d^2    |   Gamma  = | A_d B_d            B_d    ... 0  |\n"
   "|  ...     |            |  ...                ...   ... .. |\n"
   "| A_d^N    |            | A_d^(N-1) B_d  ...  A_d B_d  B_d |")
P("Substituting, V becomes a quadratic form in U alone:")
EQ("V(x,U) = 1/2 U' G U + U' F x + x' ( Q_bar + Phi' Omega Phi ) x\n"
   "G = 2 ( Psi + Gamma' Omega Gamma )  > 0     F = 2 Gamma' Omega Phi")
P("G is symmetric positive definite whenever R > 0, which is why the unconstrained problem always has a "
  "unique minimiser and why MATLAB's quadprog (interior-point-convex) applies unchanged to the constrained "
  "case. The repository builds exactly these matrices in buildMpcMatrices (runMPCStudy.m:131-162) with the "
  "same names: phi, gamma, omega, psi, G, F.")

# ================================================================ 3 unconstrained
H("3. Unconstrained finite-horizon MPC: the closed-form solution")
P("Setting the gradient with respect to U to zero:")
EQ("d V / d U = G U + F x = 0   =>   U*(x) = -G^(-1) F x")
P("Only the first move is used, so the actual feedback law is the first block row of that gain:")
EQ("u(k) = [I_m  0 ... 0] U*(x(k)) = K_MPC x(k),   K_MPC = -[I_m 0 ... 0] G^(-1) F  (m x n)")
P("This distinction between the full (N*m) x n block gain G\\F and the m x n first-move gain is not cosmetic: "
  "it is the source of the most consequential defect in the repository (issue 14). The repository computes "
  "the whole block,")
EQ("KMPC = -(G \\ F);   % runMPCStudy.m:161  ->  (N*m) x n")
P("and the simulation then evaluates uPred = u_inf + KMPC*(x - x_inf) and keeps uPred(1). That product only "
  "exists when n = N*m. It happens to hold for the project case (n = 3, N = 3, m = 1) which is why src/main.m "
  "runs, and it fails for the laboratory case (n = 2, N = 3, m = 1), which is why all four laboratory runs are "
  "commented out in src/main.m. Verified by execution in section 9.4: the laboratory call to runMPCStudy "
  "aborts with 'Incorrect dimensions for matrix multiplication.'")

# ================================================================ 4 LQR
H("4. Relation to LQR, the horizon and the terminal weight")
P("Chapter 4 of the course makes the LQR link precise: if the terminal weight P is chosen as the solution X of "
  "the discrete-time algebraic Riccati equation (DARE)")
EQ("A_d' X A_d - X - A_d' X B_d (B_d' X B_d + R)^(-1) B_d' X A_d + Q = 0")
P("then the finite-horizon MPC gain equals the infinite-horizon LQR gain for every horizon, and with any other "
  "P the MPC gain converges to the LQR gain as N grows. MATLAB's dlqr returns K for the law u = -K x, whereas "
  "the repository law is u = +K_MPC x, so the comparison in this report is always norm(K_MPC + K_dlqr). Both "
  "facts are verified numerically in section 9.1 and section 9.5 (gain versus horizon, gain versus R).")
P("A trap worth recording, because it bit the verification harness: dlqr's third output is the closed-loop "
  "matrix (or poles for lqr), not the Riccati solution; the Riccati solution must be requested with dare(A_d,"
  "B_d,Q,R). Using dlqr's third output as a terminal weight produces a dimension error inside the prediction-"
  "matrix builder.")

# ================================================================ 5 constraints
H("5. Hard constraints and the quadratic programme")
P("Constraints are imposed step by step over the horizon (course chapter 2.2). With per-step matrices M_i, "
  "E_i and a terminal constraint:")
EQ("M_i x_i + E_i u_i <= b_i,   i = 0, ..., N-1        M_N x_N <= b_N   (terminal set)")
P("Stacking with x_i and u_i expressed through x and U gives a single inequality")
EQ("Delta x + Upsilon X + Epsilon U <= c")
P("and, after substituting X = Phi x + Gamma U, a linear inequality in U:")
EQ("J U <= c + W x,     J = Upsilon Gamma + Epsilon,    W = -Delta - Upsilon Phi")
P("so the constrained problem is the QP")
EQ("min_U   1/2 U' G U + U' F x     subject to   J U <= c + W x")
P("which MATLAB solves with quadprog(G, F*x, J, c+W*x, []). The repository implements exactly this stacking in "
  "buildConstraintMatrices (runMPCStudy.m:164-212) and solves it in simulateAndPlotMPC_QP.m. The concrete "
  "constraint set used in src/ is input saturation, input rate (implicitly, through a very large R only) and "
  "output saturation:")
EQ("M0 = [ 0  0 ; 0  0 ; -C_d ; C_d ],   E0 = [ -I ; I ; 0 ; 0 ],"
   "   b0 = [ -u_min ; u_max ; -y_min ; y_max ]")
P("Two things must be understood before reading the results. First, the bounds enter through b0 unchanged, "
  "while the decision variable is the deviation from the steady-state target; the QP therefore constrains the "
  "deviations, not the absolute signals (issue 4, quantified in section 9.7). Second, there is no terminal "
  "constraint M_N x_N <= b_N in src/ - the terminal block is a copy of M0 with E_{N+1} = 0 - and the "
  "terminal weight P is singular in both JSON files, so neither the stability nor the recursive-feasibility "
  "guarantee of chapter 4 is certified (issue 6).")

# ================================================================ 6 tracking
H("6. Reference tracking and disturbance rejection")
P("Offset-free tracking (course chapter 3.1) requires the steady-state target pair (x_inf, u_inf) for the "
  "current reference r, obtained from")
EQ("[ (I - A_d)   -B_d ] [ x_inf ]   [ 0 ]\n"
   "[     C_d        0  ] [ u_inf ] = [ r ]")
P("The pair need not be unique when the plant has more inputs than controlled outputs - the course says so "
  "explicitly - and then extra selection criteria (minimum control effort, inputs at their previous values) "
  "must be supplied. The control law and the cost are then shifted to the target:")
EQ("u(k) = u_inf(k) + K_MPC ( x_hat(k|k) - x_inf(k) )\n"
   "V = (x_N-x_inf)' P (x_N-x_inf) + sum [ (x_i-x_inf)' Q (x_i-x_inf) + (u_i-u_inf)' R (u_i-u_inf) ]")
P("and the tracking result is: if r(k) converges to a constant r_inf and A_d + B_d K_MPC is Schur, then the "
  "output converges to r_inf. src/helpers/solveReferenceSchedule.m solves the linear system with M\\b, which "
  "silently returns a minimum-norm solution when the matrix is singular and an inaccurate solution when it is "
  "rank deficient (issue 7).")
P("Disturbance rejection (course chapter 3.2) adds a measurable or estimated constant disturbance:"
  "x(k+1) = A_d x(k) + B_d u(k) + B_d d(k), d(k+1) = d(k), i.e. the augmented model")
EQ("x_aug(k+1) = [ A_d  B_d ; 0  I ] x_aug(k) + [ B_d ; 0 ] u(k),   x_aug = [ x ; d ]")
P("Detection of the disturbance requires (C_d, A_d) detectable and the full column rank of "
  "[(I-A_d) -B_d; C_d 0], which bounds the number of admissible disturbances by the number of outputs. With "
  "constraints, the target computation itself becomes a QP (typically min ||u_inf - u_prev||^2 subject to the "
  "input/output bounds and the steady-state equality). None of this is present in src/ (issue 10): there is no "
  "disturbance model, no augmentation, and no constrained target QP.")

# ================================================================ 7 stability
H("7. Stability and recursive feasibility")
P("Chapter 4 states the standard discrete-time Lyapunov machinery: A' P A - P = -Z with Z > 0 (P > 0) implies "
  "A Schur, and the MPC stability theorem: if Q > 0, R > 0, and the terminal weight P satisfies the "
  "Lyapunov equation for a stabilizing local gain K,")
EQ("(A_d + B_d K)' P (A_d + B_d K) - P = -( Q + K' R K ) < 0,   rho(A_d + B_d K) < 1")
P("then the closed-loop MPC (receding horizon, no constraints) is asymptotically stable. The proof is a single "
  "idea: the shifted optimal sequence U*(x(k+1)) <= {u_1*, ..., u_{N-1}*, K x_N*} is admissible for the next "
  "step, and the Lyapunov inequality above makes its cost strictly smaller than V*(x(k)); hence "
  "V*(x(k+1)) < V*(x(k)). With constraints, stability needs, in addition, recursive feasibility, which is "
  "guaranteed by a control-Lyapunov function together with a constraint-admissible invariant terminal set "
  "S = {x : M_N x <= b_N} satisfying M_N (A_d + B_d K) <= b_N and (M + E K) x <= b inside S.")
P("The recipe the course ends with (chapter 4.5) is therefore: pick Q > 0 and R > 0, pick a stabilizing K, "
  "solve the control-Lyapunov equation for P, and add the invariant terminal constraint. Section 9.5 checks "
  "how far src/ is from that recipe: both JSON files use singular Q and/or P, and the terminal block of the "
  "constraint stack is not invariant. The stability of the implemented loop is nevertheless verified "
  "numerically by computing rho(A_d + B_d K1) with K1 the first row of the computed gain.")

PAGEBREAK()

# ================================================================ 8 repo
H("8. The repository: architecture and mathematics mapping")
P("Everything is MATLAB + JSON: the plants are described symbolically in JSON, resolved to numbers by "
  "evaluating the JSON strings with the physical parameters, discretised, and then fed to the same "
  "prediction-matrix algebra of section 2. src/main.m is a thin driver; the mathematics lives in "
  "src/helpers/.")
TAB(["File (src/)", "Role", "Course section", "Remarks found"],
    [
        ["main.m", "driver: 4 project runs (unconstrained/constrained x zero/coded reference), N = 3",
         "2.1, 2.2, 3.1", "all four laboratory runs commented out; the 100-rad/s initial state is never used"],
        ["helpers/runMPCStudy.m", "one study case: resolve JSON model, c2d, targets, build matrices, simulate "
         "and plot", "2.1, 2.2, 3.1", "KMPC = -(G\\F) is the full block gain (issue 16); constraint stack "
         "bounds deviations (issue 5)"],
        ["helpers/simulateAndPlotMPC.m", "receding-horizon loop for the unconstrained law u = u_inf + "
         "KMPC (x - x_inf), u = uPred(1)", "2.1, 3.1", "breaks unless n = N*m; plots only C-active states"],
        ["helpers/simulateAndPlotMPC_QP.m", "same loop with quadprog(G, F*(x-x_inf), Jqp, cvec + W*(x-x_inf))",
         "2.2, 3.1", "falls back to 'zero correction' when the QP fails; bounds are deviation-based"],
        ["helpers/buildMpcMatrices (local function in runMPCStudy.m)", "Phi, Gamma, Omega, Psi, G, F, KMPC", "2.1",
         "duplicated in tuneMpcWeightsFromJson.m and main_old.m (issue 15)"],
        ["helpers/solveReferenceSchedule.m", "steady-state target equation, cell-array schedule output", "3.1",
         "M\\b with no rank or uniqueness handling (issue 8)"],
        ["helpers/resolveJsonSSModel.m", "symbolic JSON -> numeric matrices via eval(expr); also builds the "
         "reference schedule", "n/a, 3.1", "eval on JSON strings (issue 14)"],
        ["helpers/tuneMpcWeightsFromJson.m", "fminsearch over log10 of the diagonal weights", "n/a",
         "no stability constraint in the objective; duplicated matrix builder"],
        ["helpers/runOpenLoop.m", "open-loop simulation", "n/a", "broken by its own admission (issue 9)"],
        ["laboratory/laboratory_ss.json, project/project_ss.json", "plant, weights, constraints, reference "
         "schedules", "n/a", "project A-matrix entries do not match the theme equations (issue 4)"],
        ["main_old.m", "previous monolithic laboratory pipeline ('MADE WITH GEMINI')", "n/a",
         "dead code, same algebra, same block-gain law"],
    ], widths=[2.0, 2.1, 0.9, 2.4])

H("8.1 The JSON-driven plant model", 2)
P("resolveJsonSSModel walks the JSON structure; numeric entries pass through, character entries are evaluated "
  "as MATLAB expressions after every physical parameter name has been textually replaced by its value "
  "('(?<![A-Za-z0-9_])name(?![A-Za-z0-9_])' -> '(value)'), and nested cells are concatenated. Reference "
  "schedules given as [time value] pairs are turned into struct entries with sampleStep = round(time/Ts).")
P("The laboratory plant is the DC motor of the theme:")
EQ("e_a = L di_a/dt + R i_a + K_b omega,     J dw/dt = K i_a - B omega - T_l,   T_l = 0\n"
   "x = [ i_a ; omega ],  y = x_2 = omega,   A_c = [ -R/L  -K_b/L ; K/J  -B/J ],"
   "  B_c = [ 1/L ; 0 ],  C_c = [ 0 1 ]")
P("The project plant has three states: engine speed omega_e, wheel speed omega_w and the axle wrap "
  "x_3 = theta_e/i_tot - theta_w, with i_tot = i_g i_f, transmitted torque "
  "T_f = b_f (omega_e/i_tot - omega_w) + k_f x_3 and aerodynamic drag T_air = b_a omega_w, "
  "J_v = J_w + m_v r_w^2, J_eg = J_e + J_g/i_tot^2, and output y = omega_w. Differentiating gives the A and B "
  "matrices printed and compared in section 9.3.")

H("8.2 Steady-state targets, cost and constraints as configured", 2)
P("The cost weights stored in the JSON files are (verified by execution): laboratory P = diag(0,10), "
  "Q = diag(0,10), R = 0.2; project P = diag(10, 1675.4, 0), Q = diag(0.9859, 1.0673, 9972) and "
  "R = 1.1719e15. The project R is twelve orders of magnitude larger than the Q entries; the effect, shown in "
  "section 9.5 and 9.7, is that the optimal correction U is numerically driven to zero, so the constrained "
  "run degenerates into the steady-state target sequence. The laboratory configuration penalises the current "
  "i_a not at all (Q(1,1) = P(1,1) = 0) and is therefore not positive definite in Q or P.")

PAGEBREAK()

# ================================================================ 9 results
H("9. Verification experiments and results")
LEAD("Every number in this section was printed by _scratch/report/mx_report_experiments.m and "
     "_scratch/report/mx_io_mpc_demo.m in a single MATLAB R2025b batch run; the full transcript is "
     "_scratch/report/log.txt.")

RESULTS_PLACEHOLDER = "RESULTS_SECTION_FILLED_LATER"

PAGEBREAK()

# ================================================================ 10 I/O MPC
H("10. Input/output MPC: Diophantine equations and GPC (not present in the repository)")
IO_PLACEHOLDER = "IO_SECTION_FILLED_LATER"

PAGEBREAK()

# ================================================================ 11 issues
H("11. Issue list with suggested fixes (no source code was edited)")
P("Severity: high = breaks a required result or produces wrong numbers; medium = correctness or robustness "
  "risk; low = hygiene. 'Evidence' refers to output in _scratch/report/log.txt.")
ISSUES_PLACEHOLDER = "ISSUES_SECTION_FILLED_LATER"

PAGEBREAK()

# ================================================================ 12 conclusions
H("12. Conclusions and recommendations")
CONC_PLACEHOLDER = "CONCLUSIONS_FILLED_LATER"

PAGEBREAK()

# ================================================================ appendices
H("A. Notation and matrix shapes")
TAB(["Symbol (course)", "Repository variable", "Shape", "Meaning"],
    [
        ["N", "N", "scalar", "prediction horizon (N_p in some notes); move horizon 1"],
        ["A_d, B_d, C_d", "Ad, Bd, Cd", "nxn, nxm, pxn", "ZOH discretisation of the continuous plant"],
        ["Phi", "phi", "(N*nx) x nx", "free-response (state) prediction matrix, rows A_d^i, i = 1..N"],
        ["Gamma", "gamma", "(N*nx) x (N*nu)", "forced-response matrix, lower-triangular block Toeplitz"],
        ["Omega, Psi", "omega, psi", "(N*nx)^2, (N*nu)^2", "blkdiag(Q,..,Q,P) and blkdiag(R,..,R)"],
        ["G, F", "G, F", "(N*nu)^2, (N*nu) x nx", "G = 2(Psi + Gamma' Omega Gamma) > 0, F = 2 Gamma' Omega Phi"],
        ["K_MPC", "KMPC (as coded)", "nu x nx (course) / (N*nu) x nx (coded)", "first-move feedback gain"],
        ["J, W, c", "Jqp, W, cvec", "(N+r) x (N*nu), (N+r) x nx, (N+r) x 1", "stacked constraint form "
         "J U <= c + W x"],
        ["x_inf, u_inf", "xInf{i}, uInf{i}", "nx1, nu1 per segment", "steady-state target pair for the "
         "current reference segment"],
        ["E_j, F_j, G_j, H_j", "(scratch)", "polynomials", "Diophantine / GPC polynomials, section 10"],
    ], widths=[1.3, 1.5, 1.4, 3.2])

H("B. Reproducing the experiments")
P("From the repository root, in MATLAB:")
CODE([">> cd _scratch/report",
      ">> run_all            % lints both harnesses, then runs both, diary to log.txt",
      ">> mx_report_experiments   % models, main.m call pattern, diagnostics, QP deep dive, tuner",
      ">> mx_io_mpc_demo          % Diophantine/GPC design, grid, equivalence with SS-MPC",
      "",
      "figures ->  _scratch/report/figs/*.png    transcript -> _scratch/report/log.txt"])
P("The harnesses only read from src/ (models and the library functions on the MATLAB path); they write "
  "exclusively under _scratch/. run_all.m adds src/libraries to the path, so the repository functions are "
  "executed unmodified.")

H("C. Course material index used")
TAB(["Material", "Content used in this report"],
    [
        ["doc/MPC_courseSS_part1.pdf (113 slides)", "ch1 SS-MPC introduction, discretisation and structural "
         "assumptions; 2.1 unconstrained; 2.2 constrained + QP; 3.1 reference tracking; 3.2 disturbance "
         "rejection; 4.1-4.5 stability, feasibility, summary recipe"],
        ["doc/Homework_SS.pdf", "state-space MPC exercise: A, B, C, D, Ts = 0.02, N = 2, Q = 0.1 I, P = I, "
         "R = 2 - worked in section 9.1"],
        ["doc/Laboratory_theme.pdf, Laboratory_SS.pdf", "DC-motor laboratory task: I/O-MPC (Diophantine) and "
         "SS-MPC (prediction matrices) validation stages"],
        ["doc/Project_theme.pdf", "drivetrain task: derived model, torque and rate limits, speed limits"],
        ["doc/homework_result/*.jpg", "image-only scans; not machine-readable here, so the worked example was "
         "produced independently"],
    ], widths=[2.6, 5.0])

# ---------------------------------------------------------------- issues section
ISSUES = [
    dict(n=1, sev="high", title="The four laboratory runs are commented out in main.m",
         where="src/main.m:40-50",
         detail="Every runMPCStudy call for the laboratory is commented, so the laboratory part of the project "
                "does not execute at all. The cause is defect 16; the comment is a symptom, not the problem.",
         fix="Fix the gain slicing (issue 14) and re-enable the four laboratory calls."),
    dict(n=2, sev="medium", title="Laboratory 'REF 0' run is labelled 'coded'",
         where="src/main.m:37",
         detail="The run described as zero-reference laboratory study passes \"coded\" as referenceMode, so "
                "the printed figure and the used reference schedule disagree with the comment.",
         fix="Pass \"zero\" for the zero-reference case; keep one run per mode."),
    dict(n=3, sev="high", title="All four project runs use the same initial state; the intended one is unused",
         where="src/main.m:57-66",
         detail="x0_ref_100_proj is defined but never passed; the L60 call that is documented as the "
                "reference-value initial state uses x0_ref_null_proj. The comparison the study is supposed to "
                "make is therefore never made.",
         fix="Pass x0_ref_100_proj in the run whose comment says it uses the reference-value initial state."),
    dict(n=4, sev="high", title="Project JSON A-matrix is inconsistent with the theme equations",
         where="src/project/project_ss.json (stateSpace.A)",
         detail="The coded denominators mix (J_e + J_g/(i_g i_f)) and (J_e + J_g) with the squared total ratio "
                "that the derivation requires, and A(2,1) is missing the b_f factor. As a result A(1,1) is "
                "about -31.5 instead of about -1.94, A(1,3) about -22274 instead of -2277.5, and the shuffle "
                "mode (the whole point of the third state) is wrong. B and the third A row are correct.",
         fix="Use A = [-(b_e + b_f/i_tot^2)/J_eg, b_f/(i_tot J_eg), -k_f/(i_tot J_eg); "
             "b_f/(i_tot J_v), -(b_f + b_a)/J_v, k_f/J_v; 1/i_tot, -1, 0] and B = [1/J_eg; 0; 0]."),
    dict(n=5, sev="high", title="Constraint bounds act on deviations, not on absolute signals",
         where="runMPCStudy.m:196-212, simulateAndPlotMPC_QP.m:76-90",
         detail="The QP right-hand side is cvec + W*(x - x_inf) with b0 unchanged, so the inequalities read "
                "M x_dev + E u_dev <= b rather than M x + E u <= b. With the project target u_inf about 113.6 "
                "and an allowance of 150 the command can legally reach about 264 while the theme limit is 120.",
         fix="Subtract (M0*x_inf + E0*u_inf) from cvec (per reference segment) so the bounds are absolute; the "
             "harness variant is implemented in _scratch/report/mx_report_experiments.m:qpLoop."),
    dict(n=6, sev="high", title="The theme's torque-rate limit is never encoded",
         where="src/project/project_ss.json (Te_delt), runMPCStudy.m (constraint stack)",
         detail="Te_delt = 2.5 Nm/sample-equivalent appears only as a huge R in the cost. A large R damps the "
                "rate in expectation but is not a constraint: the section 9.7 measurement shows the per-step "
                "rate of u exceeding the theme limit in a large number of samples once sane weights are used.",
         fix="Add rate constraints as extra rows: with Du = U - (1 kron I) u(k-1) and the previous command "
             "appended to the state vector, |u_i - u_{i-1}| <= Te_delt*Ts becomes rows in J, W."),
    dict(n=7, sev="high", title="No stability or recursive-feasibility certificate",
         where="both JSON penalMatrices, buildConstraintMatrices terminal block",
         detail="Q and/or P are singular in both configurations, P is not a DARE or control-Lyapunov solution, "
                "and the terminal constraint block is a plain copy of M0 with E = 0, which is not a "
                "constraint-admissible invariant terminal set. Chapter 4 of the course gives the exact recipe "
                "that is missing here.",
         fix="Choose Q > 0, R > 0, compute a stabilizing K (dlqr), solve the discrete control-Lyapunov equation "
             "for P, and add M_N = (a suitably chosen) terminal set with M_N (A_d + B_d K) <= b_N; or enlarge "
             "the horizon and verify rho(A_d + B_d K1) < 1 as the harness does."),
    dict(n=8, sev="medium", title="solveReferenceSchedule uses M\\b without rank or uniqueness handling",
         where="src/helpers/solveReferenceSchedule.m:20-27",
         detail="For plants with more inputs than outputs the target equation is under-determined (the course "
                "says so); backslash silently picks one solution and, for a rank-deficient M, silently returns "
                "a non-exact one. No residual is reported, so an offset error can appear as a plant problem.",
         fix="Check rank and residual; when under-determined, select u_inf by a small QP (minimum ||u_inf - "
             "u_prev||) as in course chapter 3.2."),
    dict(n=9, sev="medium", title="runOpenLoop does not work (its own comment says so)",
         where="src/helpers/runOpenLoop.m:3,46-50,88-96",
         detail="yHist has nSteps columns while t has nSteps+1, and the output is taken before the state "
                "update, so it is inconsistent with the closed-loop function that takes y after the update.",
         fix="Align yHist to nSteps+1 and compute y after the update, exactly as simulateAndPlotMPC does."),
    dict(n=10, sev="medium", title="Laboratory weights leave the motor current unpenalised",
         where="src/laboratory/laboratory_ss.json (P, Q)",
         detail="P = Q = diag(0,10): the armature current is free in the cost, and P is singular, so the "
                "terminal cost does not bound the state and the current can grow inside the horizon; "
                "combined with the input bound u in [-15,15] V, the DC gain of the plant (about 33.64) means a "
                "100 rad/s reference needs about 2.97 V, so saturation is not what protects the current.",
         fix="Use Q > 0 (penalise i_a) and a positive definite P from the DARE/control-Lyapunov recipe."),
    dict(n=11, sev="medium", title="No disturbance model or augmentation (course chapter 3.2)",
         where="src/helpers/*, both JSON files",
         detail="Neither study models the load torque / road-force disturbance, although the laboratory theme "
                "mentions the load torque and the project theme is driven by drag and grade-like forces. "
                "Chapter 3.2 gives the augmentation and the rank condition.",
         fix="Augment with d(k+1) = d(k) (one disturbance per output at most) and re-run both studies; the "
             "augmenting matrix is [(A_d B_d); (0 I)] with input [B_d; 0]."),
    dict(n=12, sev="medium", title="No observer although C is not full rank in both studies",
         where="src/helpers/simulateAndPlotMPC.m:20, runMPCStudy.m",
         detail="The laws feed back the full state x, but only one output is measured in each case (C = [0 1 0] "
                "and C = [0 1]). The simulations are self-consistent because the state is available in the "
                "simulation, but the implementation is not realisable as written; the course assumes the "
                "measured output and, when needed, an observer.",
         fix="Add a dlqe/dlq design or at least state explicitly that the state-feedback assumption is an "
             "idealisation of the study."),
    dict(n=13, sev="medium", title="No I/O-based MPC anywhere, although both themes require it",
         where="repository-wide",
         detail="The laboratory theme asks for 'I/O MPC - Diophantine equations validation' and the project "
                "for MPC structures from both the I/O model and the state-space model; src/ only contains the "
                "state-space construction. Section 10 provides the missing design in _scratch/.",
         fix="Add a Diophantine/GPC routine (see _scratch/report/mx_io_mpc_demo.m) and validate it against the "
             "state-space law as section 10 does."),
    dict(n=14, sev="low", title="eval() on strings coming from JSON",
         where="src/helpers/resolveJsonSSModel.m:74-96",
         detail="The symbolic model strings are executed with eval() after textual parameter substitution. It "
                "works, but a typo in the JSON becomes an obscure MATLAB evaluation error (this is exactly how "
                "a wrong A entry becomes invisible: the evaluation succeeds, the value is just wrong), and a "
                "malicious or corrupted JSON would be executed.",
         fix="Parse the expressions into a small expression tree, or at least validate every evaluated result "
             "against the expected matrix shape and against a units/derivation check."),
    dict(n=15, sev="low", title="Duplicated matrix builders and dead code",
         where="src/helpers/tuneMpcWeightsFromJson.m:200-231, src/main_old.m",
         detail="buildMpcMatrices and buildConstraintMatrices exist as private copies in the tuner and in "
                "main_old.m, so a fix to one place will not propagate (defect 16 appears in all copies).",
         fix="Extract one library function and call it from all three places; delete or archive main_old.m."),
    dict(n=16, sev="high", title="buildMpcMatrices returns the block gain, not the feedback gain",
         where="src/helpers/runMPCStudy.m:161 (and the copies in tuneMpcWeightsFromJson.m, main_old.m)",
         detail="KMPC = -(G\\F) is (N*nu) x nx while the course gain is the first block row, nu x nx. The "
                "project simulation happens to be dimensionally valid only because nx = N*nu = 3, and the "
                "laboratory case (nx = 2, N*nu = 3) aborts inside simulateAndPlotMPC with 'Incorrect "
                "dimensions for matrix multiplication.' Any consumer that treats results.KMPC as the "
                "feedback law (for example rho(A_d + B_d KMPC)) is also wrong.",
         fix="K1 = KMPC(1,:); and use u = u_inf + K1*(x - x_inf) in the loop; keep the block gain separately if "
             "the whole sequence is needed. The harness demonstrates this in "
             "_scratch/report/mx_report_experiments.m:simUnconstrainedCorrect."),
]

doc.save(OUT)
print("saved", OUT, "paragraphs", len(doc.paragraphs), "tables", len(doc.tables))

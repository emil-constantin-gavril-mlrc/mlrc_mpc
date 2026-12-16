"""Add two 'shipped source architecture' slides to the short deck and apply
the approved wording fixes.  Saves to a NEW file (argv[2]); verify, then copy.
"""
import copy
import sys

from pptx import Presentation
from pptx.dml.color import RGBColor
from pptx.enum.dml import MSO_THEME_COLOR
from pptx.enum.shapes import MSO_SHAPE
from pptx.enum.text import MSO_ANCHOR, PP_ALIGN
from pptx.util import Inches, Pt

SRC = r'C:\Users\emilg\OneDrive\Pictures\ONEDRIVE_BACKUP\MLRC\MCP\mlrc_mpc\MPC_SS_vs_IO_presentation.pptx'
DST = sys.argv[1] if len(sys.argv) > 1 else r'C:\Users\emilg\OneDrive\Pictures\ONEDRIVE_BACKUP\MLRC\MCP\mlrc_mpc\_scratch\deckcheck\deck_v3.pptx'

SS = RGBColor(0x2A, 0x9D, 0x8F)
GPC = RGBColor(0xE7, 0x6F, 0x51)
QP = RGBColor(0x26, 0x46, 0x53)
SAT = RGBColor(0xE9, 0xA2, 0x3B)
TXT = RGBColor(0x15, 0x23, 0x2D)
MUT = RGBColor(0x8D, 0x99, 0xAE)
WHITE = RGBColor(0xFF, 0xFF, 0xFF)

prs = Presentation(SRC)
content_layout = None
for lay in prs.slide_masters[0].slide_layouts:
    if lay.name == 'CONTENT':
        content_layout = lay
assert content_layout is not None


def set_para(par, runs, size, bold=False, color=None, font='Calibri', space_after=4, line=1.15):
    """runs = list of (text, color, bold, fontname)."""
    for i, (txt, col, b, fn) in enumerate(runs):
        r = par.add_run()
        r.text = txt
        r.font.size = Pt(size)
        r.font.bold = b
        r.font.name = fn
        if col is not None:
            r.font.color.rgb = col
    par.space_after = Pt(space_after)
    par.line_spacing = line


def card(slide, x, y, w, h, theme_bg2=True, flat=None):
    shp = slide.shapes.add_shape(MSO_SHAPE.ROUNDED_RECTANGLE, Inches(x), Inches(y), Inches(w), Inches(h))
    shp.adjustments[0] = 0.055
    if theme_bg2:
        shp.fill.solid()
        shp.fill.fore_color.theme_color = MSO_THEME_COLOR.BACKGROUND_2
    else:
        shp.fill.solid()
        shp.fill.fore_color.rgb = flat
    shp.line.fill.background()
    try:
        shp.shadow.inherit = False
    except Exception:
        pass
    return shp


def chip(slide, x, y, w, label, color):
    shp = slide.shapes.add_shape(MSO_SHAPE.ROUNDED_RECTANGLE, Inches(x), Inches(y), Inches(w), Inches(0.36))
    shp.adjustments[0] = 0.35
    shp.fill.solid()
    shp.fill.fore_color.rgb = color
    shp.line.fill.background()
    try:
        shp.shadow.inherit = False
    except Exception:
        pass
    tf = shp.text_frame
    tf.word_wrap = False
    tf.margin_left = Inches(0.08)
    tf.margin_right = Inches(0.08)
    tf.margin_top = Inches(0.02)
    tf.margin_bottom = Inches(0.02)
    tf.vertical_anchor = MSO_ANCHOR.MIDDLE
    p = tf.paragraphs[0]
    p.alignment = PP_ALIGN.CENTER
    set_para(p, [(label, WHITE, True, 'Calibri')], 12, space_after=0, line=1.0)
    return shp


def head(slide, x, y, w, text, size=18, color=TXT):
    tb = slide.shapes.add_textbox(Inches(x), Inches(y), Inches(w), Inches(0.45))
    tf = tb.text_frame
    tf.word_wrap = True
    tf.margin_left = 0
    tf.margin_right = 0
    set_para(tf.paragraphs[0], [(text, color, True, 'Cambria')], size, space_after=0, line=1.05)
    return tb


def body(slide, x, y, w, h, items, size=14, mono=False):
    """items = list of (text, color, bold) or list of lists of runs."""
    tb = slide.shapes.add_textbox(Inches(x), Inches(y), Inches(w), Inches(h))
    tf = tb.text_frame
    tf.word_wrap = True
    tf.margin_left = 0
    tf.margin_right = 0
    first = True
    fn = 'Consolas' if mono else 'Calibri'
    for it in items:
        par = tf.paragraphs[0] if first else tf.add_paragraph()
        first = False
        if isinstance(it, str):
            runs = [(it, TXT, False, fn)]
        else:
            runs = [(t, c, b, fn) for (t, c, b) in it]
        set_para(par, runs, size, space_after=4 if not mono else 2, line=1.12 if not mono else 1.05)
    return tb


def title_of(slide, text):
    from pptx.enum.text import PP_PLACEHOLDER
    ph = None
    for s in slide.shapes.placeholders:
        if s.placeholder_format.type in (PP_PLACEHOLDER.TITLE, PP_PLACEHOLDER.CENTER_TITLE):
            ph = s
            break
    if ph is None:
        tb = slide.shapes.add_textbox(Inches(0.60), Inches(0.30), Inches(12.10), Inches(0.85))
        tf = tb.text_frame
        tf.word_wrap = True
        set_para(tf.paragraphs[0], [(text, None, True, 'Cambria')], 30, space_after=0)
        return tb
    ph.left, ph.top, ph.width, ph.height = Inches(0.60), Inches(0.30), Inches(12.10), Inches(0.85)
    tf = ph.text_frame
    tf.word_wrap = True
    tf.text = text
    tf.paragraphs[0].runs[0].font.size = Pt(30)
    tf.paragraphs[0].runs[0].font.bold = True
    return ph


# ---------------------------------------------------------------- wording fixes
def norm(t):
    return t.replace('\u2013', '-').replace('\u2014', '-').replace('\u2192', '->')


def replace_in_runs(obj, old, new):
    """Replace a substring inside the runs of a text frame / shape / notes slide."""
    tf = getattr(obj, 'text_frame', None)
    if tf is None:
        tf = obj.notes_slide.notes_text_frame
    for par in tf.paragraphs:
        for r in par.runs:
            if old in r.text:
                r.text = r.text.replace(old, new)
                print('notes fixed: %r' % old[:32])
                return True
    print('run NOT FOUND: %r' % old[:48])
    return False


def find_shape(slide, needle):
    n = norm(needle)
    for sh in slide.shapes:
        if sh.has_text_frame and n in norm(sh.text_frame.text):
            return sh
    return None


def replace_text(slide, needle, new):
    sh = find_shape(slide, needle)
    if sh is None:
        print('NOT FOUND: %r' % needle)
        return None
    paras = sh.text_frame.paragraphs
    par = paras[0]
    if par.runs:
        par.runs[0].text = new
        for r in par.runs[1:]:
            r.text = ''
    for p2 in paras[1:]:
        for r in p2.runs:
            r.text = ''
    return sh


slides = list(prs.slides)
s3, s5, s6, s12 = slides[2], slides[4], slides[5], slides[11]

replace_text(s3, 'Built-in integrator',
             'Built-in integrator (D polynomial) \u2192 integral action inside the law')
replace_text(s5, 'IO - 0 steady state error', 'IO - the smoothest commands')
replace_text(s5, 'GPC shrugs off disturbances', 'It penalises changes, not values')
replace_text(s5, 'Integrator allows for efficient',
             'Biggest one-step torque jump on the drivetrain: 6.8 N\u00b7m with GPC, against 653 N\u00b7m for unconstrained state-space MPC.')
replace_in_runs(s5, 'Two: GPC shrugs off disturbances \u2013 it always returns exactly to the target.',
                'Two: GPC gives the smoothest commands \u2013 it penalises changes of the command, not the command itself.')
replace_in_runs(s3, 'It has built-in integral action, so it never keeps a lasting error, and it produces smooth commands.',
                'It has built-in integral action, and it produces smooth commands because it penalises changes of the command.')

for sh in s6.shapes:
    if sh.has_text_frame:
        t = norm(sh.text_frame.text.strip())
        if t.startswith('GPC - FALSE'):
            replace_text(s6, 'GPC - FALSE', 'GPC')
        elif t.startswith('GPC + clipping - FALSE'):
            replace_text(s6, 'GPC + clipping - FALSE', 'GPC + clipping')

# ------------------------------------------------------------- new slide A (5)
sA = prs.slides.add_slide(content_layout)
title_of(sA, 'Inside the submitted code')

card(sA, 0.60, 1.45, 4.55, 4.25)
chip(sA, 0.85, 1.62, 3.30, 'src/ - one entry point', QP)
tree = [
    [('main.m', TXT, True), ('        the menu: study, then dataset', MUT, False)],
    [('laboratory/', TXT, False), ('   DC motor, Ts = 0.02 s', MUT, False)],
    [('   laboratory_ss.json', TXT, False), ('   state-space study', MUT, False)],
    [('   laboratory_io.json', TXT, False), ('   input-output study', MUT, False)],
    [('project/', TXT, False), ('          drivetrain, Ts = 0.01 s', MUT, False)],
    [('   project_ss.json', TXT, False), ('      state-space study', MUT, False)],
    [('   project_io.json', TXT, False), ('      input-output study', MUT, False)],
    [('', TXT, False)],
    [('helpers/', TXT, False), ('         the maths, per sample', MUT, False)],
    [('   runMPCStudy.m', TXT, False), ('       state-space, 4 variants', MUT, False)],
    [('   runMPCStudyIO.m', TXT, False), ('      GPC law, 1 variant', MUT, False)],
    [('   simulateAndPlotMPC.m', TXT, False)],
    [('   simulateAndPlotMPC_QP.m', TXT, False)],
    [('   simulateAndPlotMPC_IO.m', TXT, False)],
    [('   computeRST_IO.m   solveDiophantineIO.m', TXT, False)],
    [('   resolveJsonSSModel.m   solveReferenceSchedule.m', TXT, False)],
    [('   tunePQRWeightsFromJson.m   runOpenLoop.m', TXT, False)],
]
body(sA, 0.85, 2.10, 4.05, 3.45, tree, size=11, mono=True)

card(sA, 5.40, 1.45, 3.60, 4.25)
chip(sA, 5.65, 1.62, 2.60, 'How one run is built', SS)
head(sA, 5.65, 2.10, 3.10, 'menu, matrices, solve, plot', 17)
body(sA, 5.65, 2.62, 3.10, 3.00, [
    'Pick the study first: Laboratory or Project.',
    'Then one dataset = exactly one curve of this deck.',
    'The run reads the JSON, builds the model, solves at every sample, then plots.',
    'The result struct keeps u, y, w, t - and the QP matrices for the constrained case.',
], size=14)

card(sA, 9.25, 1.45, 3.45, 4.25)
chip(sA, 9.50, 1.62, 2.60, 'Five implementations', QP)
head(sA, 9.50, 2.10, 2.95, 'state-space: 4 runs', 16, SS)
body(sA, 9.50, 2.58, 2.95, 1.30, [
    [('unconstrained - ref 0', TXT, False)],
    [('unconstrained - ref set', TXT, False)],
    [('+ QP constraints - ref 0', TXT, False)],
    [('+ QP constraints - ref set', TXT, False)],
], size=13, mono=True)
head(sA, 9.50, 3.62, 2.95, 'input-output: 1 law', 16, GPC)
body(sA, 9.50, 4.10, 2.95, 1.05, [
    [('GPC / RST, hp and lambda from JSON', TXT, False)],
    [('GPC + clipping = same law, limits', TXT, False)],
    [('applied inside the recursion', TXT, False)],
], size=13, mono=True)
body(sA, 9.50, 5.10, 2.95, 0.50, [
    [('Same model, bounds and references for all five.', MUT, False)],
], size=12)

card(sA, 0.60, 5.85, 12.10, 0.90, theme_bg2=False, flat=RGBColor(0xF3, 0xF7, 0xF8))
tb = sA.shapes.add_textbox(Inches(0.85), Inches(5.93), Inches(11.60), Inches(0.76))
tf = tb.text_frame
tf.word_wrap = True
set_para(tf.paragraphs[0], [
    ('No numbers in the code. ', TXT, True, 'Calibri'),
    ('Physical data, weights, horizons, bounds and references live in the JSON files - that is why both studies share one menu.', TXT, False, 'Calibri'),
], 14, space_after=0, line=1.15)

sA.notes_slide.notes_text_frame.text = (
    'Everything you have seen comes from this folder. main.m is the only entry point: you pick the study, then the dataset, '
    'and each menu item is one curve of the deck. The JSON files carry all numbers - plant data, weights, horizons, bounds, '
    'references - so switching from the DC motor to the drivetrain is a configuration change, not a code change. '
    'The helpers hold the maths: runMPCStudy.m for the state-space model, four combinations of unconstrained or constrained '
    'and reference zero or reference set; runMPCStudyIO.m for the input-output law, GPC, run with and without the limits applied '
    'inside the loop. Nothing is tuned by hand in the plots.')

# ------------------------------------------------------------- new slide B (6)
sB = prs.slides.add_slide(content_layout)
title_of(sB, 'From the model to the command, in code')

card(sB, 0.60, 1.45, 5.95, 4.30)
chip(sB, 0.85, 1.62, 3.40, 'state-space MPC - needs x', SS)
head(sB, 0.85, 2.10, 5.45, 'One gain, or one QP, at every sample', 18)
body(sB, 0.90, 2.62, 5.35, 1.95, [
    [('Ad, Bd, C          <- from JSON, Ts = 0.02 / 0.01 s', TXT, False)],
    [('KMPC = -(G \\ F)    <- unconstrained version', TXT, False)],
    [('u = u_inf + [KMPC*(x - x_inf)](1)', TXT, False)],
    [('Uopt = quadprog(G, F*x - F*x_inf - G*U_inf,', TXT, False)],
    [('               Jqp, cvec + W*x, ...)   <- QP', TXT, False)],
    [('bounds:  Jqp*U <= cvec + W*x', TXT, False)],
], size=12, mono=True)
body(sB, 0.90, 4.65, 5.35, 1.00, [
    [('Unconstrained: bounds never enter the maths, so the DC motor asks for 200 V.', TXT, False)],
    [('Constrained: N \u00d7 nu variables, re-solved every sample (20 ms / 10 ms).', TXT, False)],
], size=13)

card(sB, 6.75, 1.45, 5.95, 4.30)
chip(sB, 7.00, 1.62, 3.70, 'input-output MPC - needs only y', GPC)
head(sB, 7.00, 2.10, 5.45, 'Diophantine equation, one linear solve', 18)
body(sB, 7.05, 2.62, 5.35, 1.95, [
    [('A, B, C, D, delay d   <- from JSON', TXT, False)],
    [('R D u = T w - S y     <- RST form', TXT, False)],
    [("u~ = (G'*G + lambda*I)^-1 G' (w - y0)", TXT, False)],
    [('only the first row of the plan is applied', TXT, False)],
    [('u = min(max(u, u_min), u_max)', TXT, False)],
    [('   <- this line is the "GPC + clipping" run', TXT, False)],
], size=12, mono=True)
body(sB, 7.05, 4.65, 5.35, 1.00, [
    [('No states and no observer: past commands and measured y replace x.', TXT, False)],
    [('lambda penalises changes of the command - that is the smoothness.', TXT, False)],
], size=13)

card(sB, 0.60, 5.85, 12.10, 0.90, theme_bg2=False, flat=RGBColor(0xF3, 0xF7, 0xF8))
tb = sB.shapes.add_textbox(Inches(0.85), Inches(5.93), Inches(11.60), Inches(0.76))
tf = tb.text_frame
tf.word_wrap = True
set_para(tf.paragraphs[0], [
    ('Cost per sample: one closed-form solve versus a QP with N \u00d7 nu variables. ', TXT, True, 'Calibri'),
    ('The look-ahead also differs: hp = 3 on the DC motor, hp = 100 on the drivetrain - same law, longer horizon.', TXT, False, 'Calibri'),
], 14, space_after=0, line=1.15)

sB.notes_slide.notes_text_frame.text = (
    'These are the four lines that actually produce the plots. On the left, the state-space path: the model comes from the JSON, '
    'the unconstrained law is a single matrix gain - minus G backslash F - and we apply only the first row of it, because of the '
    'receding horizon. The constrained path uses the same model, but the bounds on the command and on the output arrive as linear '
    'inequalities, so quadprog is called at every sample. On the right, the input-output path: the Diophantine equation gives the '
    'R, S and T polynomials, the plan is one linear solve, again only its first row reaches the plant, and the clipping line is '
    'what turns GPC into GPC plus clipping. The cost difference - a closed form versus a quadratic program - is where the computing '
    'time in the deck comes from.')

# ----------------------------------------------------------------- reorder 5, 6
sldIdLst = prs.slides._sldIdLst
ids = list(sldIdLst)
a, b = ids[-2], ids[-1]
sldIdLst.remove(a)
sldIdLst.remove(b)
sldIdLst.insert(4, a)
sldIdLst.insert(5, b)

prs.save(DST)
print('saved', DST, 'slides =', len(prs.slides._sldIdLst))

"""Short deck v3: two 'shipped source architecture' slides + approved wording fixes.

Reads the hand-edited live deck, writes a new file.  Usage:
    python add_arch_v2.py [out.pptx]
"""
import sys

from pptx import Presentation
from pptx.dml.color import RGBColor
from pptx.enum.dml import MSO_THEME_COLOR
from pptx.enum.shapes import MSO_SHAPE
from pptx.enum.text import MSO_ANCHOR, PP_ALIGN
try:
    from pptx.enum.shapes import PP_PLACEHOLDER
    TITLE_TYPES = (PP_PLACEHOLDER.TITLE, PP_PLACEHOLDER.CENTER_TITLE)
except ImportError:                                     # pragma: no cover
    TITLE_TYPES = (13, 0)
from pptx.util import Inches, Pt

BASE = r'C:\Users\emilg\OneDrive\Pictures\ONEDRIVE_BACKUP\MLRC\MCP\mlrc_mpc'
# Input is the untouched hand-edited backup, so re-running never compounds edits.
SRC = BASE + r'\_scratch\deckcheck\deck_edited_manual.pptx'
DST = sys.argv[1] if len(sys.argv) > 1 else BASE + r'\_scratch\deckcheck\deck_v3.pptx'

SS = RGBColor(0x2A, 0x9D, 0x8F)
GPC = RGBColor(0xE7, 0x6F, 0x51)
QP = RGBColor(0x26, 0x46, 0x53)
TXT = RGBColor(0x15, 0x23, 0x2D)
MUT = RGBColor(0x8D, 0x99, 0xAE)
WHITE = RGBColor(0xFF, 0xFF, 0xFF)
SOFT = RGBColor(0xF3, 0xF7, 0xF8)

prs = Presentation(SRC)
layout = None
for lay in prs.slide_masters[0].slide_layouts:
    if lay.name == 'CONTENT':
        layout = lay
assert layout is not None, 'CONTENT layout missing'


def norm(t):
    return t.replace('\u2013', '-').replace('\u2014', '-').replace('\u2192', '->')


def set_para(par, runs, size, space_after=4, line=1.15):
    for txt, col, bold, fname in runs:
        r = par.add_run()
        r.text = txt
        r.font.size = Pt(size)
        r.font.bold = bold
        r.font.name = fname
        if col is not None:
            r.font.color.rgb = col
    par.space_after = Pt(space_after)
    par.line_spacing = line


def card(slide, x, y, w, h, flat=None):
    shp = slide.shapes.add_shape(MSO_SHAPE.ROUNDED_RECTANGLE, Inches(x), Inches(y), Inches(w), Inches(h))
    shp.adjustments[0] = 0.055
    shp.fill.solid()
    if flat is None:
        shp.fill.fore_color.theme_color = MSO_THEME_COLOR.BACKGROUND_2
    else:
        shp.fill.fore_color.rgb = flat
    shp.line.fill.background()
    shp.shadow.inherit = False
    return shp


def chip(slide, x, y, w, label, color):
    shp = slide.shapes.add_shape(MSO_SHAPE.ROUNDED_RECTANGLE, Inches(x), Inches(y), Inches(w), Inches(0.36))
    shp.adjustments[0] = 0.35
    shp.fill.solid()
    shp.fill.fore_color.rgb = color
    shp.line.fill.background()
    shp.shadow.inherit = False
    tf = shp.text_frame
    tf.word_wrap = False
    tf.margin_left = Inches(0.08)
    tf.margin_right = Inches(0.08)
    tf.margin_top = Inches(0.02)
    tf.margin_bottom = Inches(0.02)
    tf.vertical_anchor = MSO_ANCHOR.MIDDLE
    par = tf.paragraphs[0]
    par.alignment = PP_ALIGN.CENTER
    set_para(par, [(label, WHITE, True, 'Calibri')], 12, space_after=0, line=1.0)
    return shp


def head(slide, x, y, w, text, size=18, color=TXT):
    tb = slide.shapes.add_textbox(Inches(x), Inches(y), Inches(w), Inches(0.40))
    tf = tb.text_frame
    tf.word_wrap = True
    tf.margin_left = 0
    tf.margin_right = 0
    set_para(tf.paragraphs[0], [(text, color, True, 'Cambria')], size, space_after=0, line=1.05)
    return tb


def text(slide, x, y, w, h, items, size=14, mono=False, line=1.12, gap=4):
    """items: str, or list of (text, color, bold) runs."""
    tb = slide.shapes.add_textbox(Inches(x), Inches(y), Inches(w), Inches(h))
    tf = tb.text_frame
    tf.word_wrap = True
    tf.margin_left = 0
    tf.margin_right = 0
    fn = 'Consolas' if mono else 'Calibri'
    first = True
    for it in items:
        par = tf.paragraphs[0] if first else tf.add_paragraph()
        first = False
        if isinstance(it, str):
            runs = [(it, TXT, False, fn)]
        else:
            runs = [(t, c, b, fn) for (t, c, b) in it]
        set_para(par, runs, size, space_after=gap, line=line)
    return tb


def title_of(slide, text_):
    ph = None
    for s in slide.shapes.placeholders:
        if s.placeholder_format.type in TITLE_TYPES or s.placeholder_format.idx == 0:
            ph = s
            break
    if ph is None:
        tb = slide.shapes.add_textbox(Inches(0.60), Inches(0.30), Inches(12.10), Inches(0.85))
        tf = tb.text_frame
        tf.word_wrap = True
        set_para(tf.paragraphs[0], [(text_, None, True, 'Cambria')], 30, space_after=0)
        print('  note: title placeholder not found, used a text box')
        return tb
    ph.left, ph.top, ph.width, ph.height = Inches(0.60), Inches(0.30), Inches(12.10), Inches(0.85)
    tf = ph.text_frame
    tf.word_wrap = True
    tf.text = text_
    tf.paragraphs[0].runs[0].font.size = Pt(30)
    tf.paragraphs[0].runs[0].font.bold = True
    return ph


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


def replace_in_notes(slide, old, new):
    tf = slide.notes_slide.notes_text_frame
    for par in tf.paragraphs:
        for r in par.runs:
            if norm(old) in norm(r.text):
                r.text = r.text.replace(old, new)
                print('notes fixed: %r' % old[:34])
                return True
    print('note run NOT FOUND: %r' % old[:44])
    return False


# --------------------------------------------------------------------------
# wording fixes on the existing slides
# --------------------------------------------------------------------------
slides = list(prs.slides)
s3, s5, s6 = slides[2], slides[4], slides[5]

replace_text(s3, 'Built-in integrator',
             'Built-in integrator (D polynomial) \u2192 integral action inside the law')
replace_in_notes(s3, 'It has built-in integral action, so it never keeps a lasting error, and it produces smooth commands.',
                 'It has built-in integral action, and it produces smooth commands because it penalises changes of the command.')

replace_text(s5, 'IO - 0 steady state error', 'IO - the smoothest commands')
replace_text(s5, 'GPC shrugs off disturbances', 'It penalises changes, not values')
replace_text(s5, 'Integrator allows for efficient',
             'Biggest one-step torque jump on the drivetrain: 6.8 N\u00b7m with GPC, against 653 N\u00b7m for unconstrained state-space MPC.')
replace_in_notes(s5, 'Two: GPC shrugs off disturbances \u2013 it always returns exactly to the target.',
                 'Two: GPC gives the smoothest commands \u2013 it penalises changes of the command, not the command itself.')

for sh in s6.shapes:
    if sh.has_text_frame:
        t = norm(sh.text_frame.text.strip())
        if t.startswith('GPC - FALSE'):
            replace_text(s6, 'GPC - FALSE', 'GPC')
        elif t.startswith('GPC + clipping - FALSE'):
            replace_text(s6, 'GPC + clipping - FALSE', 'GPC + clipping')

# --------------------------------------------------------------------------
# new slide 5 : inside the submitted code
# --------------------------------------------------------------------------
sA = prs.slides.add_slide(layout)
title_of(sA, 'Inside the submitted code')

card(sA, 0.60, 1.45, 4.55, 4.25)
chip(sA, 0.85, 1.62, 3.30, 'src/ - one entry point', QP)


def tree_line(name, comment):
    field = ('   ' + name) if name and not name.endswith('/') else name
    if len(field) < 26:
        field += ' ' * (26 - len(field))
    runs = [(field, TXT, bool(name and not name.endswith('/')))]
    if comment:
        runs.append((comment, MUT, False))
    return runs


tree = [
    tree_line('main.m', 'the menu'),
    tree_line('laboratory/', 'DC motor'),
    tree_line('laboratory_ss.json', 'SS study'),
    tree_line('laboratory_io.json', 'IO study'),
    tree_line('project/', 'drivetrain'),
    tree_line('project_ss.json', 'SS study'),
    tree_line('project_io.json', 'IO study'),
    tree_line('', ''),
    tree_line('helpers/', 'the maths'),
    tree_line('runMPCStudy.m', 'SS, 4 runs'),
    tree_line('runMPCStudyIO.m', 'GPC, 1 law'),
    tree_line('simulateAndPlotMPC*.m', 'the three sims'),
    tree_line('resolveJsonSSModel.m', ''),
    tree_line('solveReferenceSchedule.m', ''),
    tree_line('computeRST_IO.m', ''),
    tree_line('solveDiophantineIO.m', ''),
    tree_line('tunePQRWeightsFromJson.m', ''),
]
text(sA, 0.85, 2.05, 4.05, 3.55, tree, size=11, mono=True, line=1.0, gap=1)

card(sA, 5.40, 1.45, 3.60, 4.25)
chip(sA, 5.65, 1.62, 2.60, 'How one run is built', SS)
head(sA, 5.65, 2.10, 3.10, 'menu, solve, plot', 17)
text(sA, 5.65, 2.52, 3.10, 3.15, [
    'Pick the study first: Laboratory or Project.',
    'One menu entry = one curve of this deck.',
    'The run reads the JSON, builds the model, solves at every sample, then plots.',
    'The result keeps u, y, w, t - and the QP matrices.',
], size=14)

card(sA, 9.25, 1.45, 3.45, 4.25)
chip(sA, 9.50, 1.62, 2.60, 'Five implementations', QP)
head(sA, 9.50, 2.10, 2.95, 'state-space: 4 runs', 16, SS)
text(sA, 9.50, 2.55, 2.95, 1.10, [
    'unconstrained - ref 0',
    'unconstrained - ref set',
    '+ QP - ref 0',
    '+ QP - ref set',
], size=11, mono=True, line=1.05, gap=2)
head(sA, 9.50, 3.60, 2.95, 'input-output: 1 law', 16, GPC)
text(sA, 9.50, 4.05, 2.95, 1.25, [
    'GPC / RST - hp, lambda',
    'read from the JSON file',
    'GPC + clipping: the same',
    'law, limits inside the loop',
], size=11, mono=True, line=1.05, gap=2)
text(sA, 9.50, 5.18, 2.95, 0.45, [
    [('Same bounds, same references.', MUT, False)],
], size=12, gap=0)

card(sA, 0.60, 5.85, 12.10, 0.90, flat=SOFT)
tb = sA.shapes.add_textbox(Inches(0.85), Inches(5.93), Inches(11.60), Inches(0.76))
tf = tb.text_frame
tf.word_wrap = True
set_para(tf.paragraphs[0], [
    ('No numbers in the code: ', TXT, True, 'Calibri'),
    ('plant data, weights, horizons, bounds and references all live in the JSON files, so both studies run from the same menu.', TXT, False, 'Calibri'),
], 14, space_after=0, line=1.15)

sA.notes_slide.notes_text_frame.text = (
    'Everything in the deck comes from this folder. main.m is the only entry point: you choose the study, then the dataset, '
    'and each menu entry is one curve that you have seen. The JSON files carry every number - plant data, weights, horizons, '
    'bounds, references - so moving from the DC motor to the drivetrain is a configuration change, not a code change. '
    'The helpers hold the maths: runMPCStudy for the state-space model, four combinations of unconstrained or constrained and '
    'reference zero or reference set; runMPCStudyIO for the input-output law, with and without the limits applied inside the loop. '
    'No plot is adjusted by hand.')

# --------------------------------------------------------------------------
# new slide 6 : from the model to the command, in code
# --------------------------------------------------------------------------
sB = prs.slides.add_slide(layout)
title_of(sB, 'From the model to the command, in code')

card(sB, 0.60, 1.45, 5.95, 4.30)
chip(sB, 0.85, 1.62, 3.40, 'state-space MPC - needs x', SS)
head(sB, 0.85, 2.10, 5.45, 'One gain, or one QP, at every sample', 18)
text(sB, 0.90, 2.60, 5.35, 1.95, [
    'Ad, Bd, C        <- JSON, Ts = 0.02 / 0.01 s',
    'KMPC = -(G \\ F)   <- unconstrained gain',
    'u = u_inf + [KMPC*(x - x_inf)](1)',
    'Uopt = quadprog(G, F*x - F*x_inf - G*U_inf,',
    '              Jqp, cvec + W*x, ...)   <- QP',
    'bounds: Jqp*U <= cvec + W*x',
], size=12, mono=True, line=1.05, gap=2)
text(sB, 0.90, 4.58, 5.35, 1.10, [
    'Unconstrained: the bounds never enter the maths - that is why the DC motor asks for 200 V.',
    'Constrained: N \u00d7 nu variables, re-solved at every sample.',
], size=12)

card(sB, 6.75, 1.45, 5.95, 4.30)
chip(sB, 7.00, 1.62, 3.70, 'input-output MPC - needs only y', GPC)
head(sB, 7.00, 2.10, 5.45, 'Diophantine equation, one linear solve', 18)
text(sB, 7.05, 2.60, 5.35, 1.95, [
    'A, B, C, D, delay d    <- from the JSON',
    'R D u = T w - S y      <- RST form',
    "u~ = (G'*G + lambda*I)^-1 G' (w - y0)",
    'only the first row reaches the plant',
    'u = min(max(u, u_min), u_max)',
    '    <- the "GPC + clipping" run',
], size=12, mono=True, line=1.05, gap=2)
text(sB, 7.05, 4.58, 5.35, 1.10, [
    'No states, no observer: past commands + measured y replace x.',
    'lambda penalises changes of the command - that is the smoothness we saw.',
], size=12)

card(sB, 0.60, 5.85, 12.10, 0.90, flat=SOFT)
tb = sB.shapes.add_textbox(Inches(0.85), Inches(5.93), Inches(11.60), Inches(0.76))
tf = tb.text_frame
tf.word_wrap = True
set_para(tf.paragraphs[0], [
    ('Cost per sample: one closed-form solve versus a QP with N \u00d7 nu variables. ', TXT, True, 'Calibri'),
    ('A few microseconds for the closed-form laws, about 2 ms for the QP - well inside the 10 ms / 20 ms step.', TXT, False, 'Calibri'),
], 14, space_after=0, line=1.15)

sB.notes_slide.notes_text_frame.text = (
    'These are the lines that actually produce the plots. On the left, the state-space path: the model comes from the JSON, '
    'the unconstrained law is one matrix gain - minus G backslash F - and only its first row is applied, because of the '
    'receding horizon. The constrained path uses the same model, but the limits on the command and on the output arrive as '
    'linear inequalities, so quadprog is called at every sample. On the right, the input-output path: the Diophantine equation '
    'gives R, S and T, the plan is one linear solve, again only its first row reaches the plant, and the clipping line is what '
    'turns GPC into GPC plus clipping. A closed form versus a quadratic program - that is where the computing time in the deck comes from.')

# --------------------------------------------------------------------------
# move the two new slides to positions 5 and 6
# --------------------------------------------------------------------------
sldIdLst = prs.slides._sldIdLst
ids = list(sldIdLst)
a, b = ids[-2], ids[-1]
sldIdLst.remove(a)
sldIdLst.remove(b)
sldIdLst.insert(4, a)
sldIdLst.insert(5, b)

prs.save(DST)
print('saved %s  slides = %d' % (DST, len(prs.slides._sldIdLst)))

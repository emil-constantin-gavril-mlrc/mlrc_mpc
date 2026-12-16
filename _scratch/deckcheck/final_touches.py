"""Final touches on the short deck (live file), written to a new file.

  1. title slide      -> repository URL
  2. slide 6          -> the two equation blocks become real code panels
  3. LLM slide        -> refactoring + PPT generation + the LLM-only _scratch/ paths
  4. new UML slide    -> class diagram of the whole project, inserted at position 7

Usage: python final_touches.py <in.pptx> <out.pptx>
"""
import copy
import re
import sys
import zipfile

from pptx import Presentation
from pptx.dml.color import RGBColor
from pptx.enum.dml import MSO_THEME_COLOR
from pptx.enum.shapes import MSO_CONNECTOR, MSO_SHAPE
from pptx.enum.text import MSO_ANCHOR, PP_ALIGN
try:
    from pptx.enum.shapes import PP_PLACEHOLDER
    TITLE_TYPES = (PP_PLACEHOLDER.TITLE, PP_PLACEHOLDER.CENTER_TITLE)
except ImportError:                                     # pragma: no cover
    TITLE_TYPES = (13, 0)
from pptx.oxml.ns import qn
from pptx.util import Inches, Pt

SRC, DST = sys.argv[1], sys.argv[2]

EMU_IN = 914400.0
SS = RGBColor(0x2A, 0x9D, 0x8F)
GPC = RGBColor(0xE7, 0x6F, 0x51)
SATA = RGBColor(0xE9, 0xA2, 0x3B)
QP = RGBColor(0x26, 0x46, 0x53)
TXT = RGBColor(0x15, 0x23, 0x2D)
MUT = RGBColor(0x8D, 0x99, 0xAE)
WHITE = RGBColor(0xFF, 0xFF, 0xFF)
SOFT = RGBColor(0xF3, 0xF7, 0xF8)
PANEL = RGBColor(0x1B, 0x2C, 0x37)
CODE = RGBColor(0xE9, 0xF2, 0xF4)
CMT = RGBColor(0x7F, 0xC6, 0xB8)
A_LINK = RGBColor(0x1F, 0x6F, 0x8B)

prs = Presentation(SRC)
LAYOUTS = {l.name: l for l in prs.slide_masters[0].slide_layouts}


def norm(t):
    return (t.replace('\u2013', '-').replace('\u2014', '-').replace('\u2192', '->')
             .replace('\u2019', "'").replace('\u00b7', '·'))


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


def card(slide, x, y, w, h, flat=None, adj=0.055):
    shp = slide.shapes.add_shape(MSO_SHAPE.ROUNDED_RECTANGLE, Inches(x), Inches(y), Inches(w), Inches(h))
    shp.adjustments[0] = adj
    shp.fill.solid()
    if flat is None:
        shp.fill.fore_color.theme_color = MSO_THEME_COLOR.BACKGROUND_2
    else:
        shp.fill.fore_color.rgb = flat
    shp.line.fill.background()
    shp.shadow.inherit = False
    return shp


def chip(slide, x, y, w, label, color, fs=12):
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
    set_para(par, [(label, WHITE, True, 'Calibri')], fs, space_after=0, line=1.0)
    return shp


def text(slide, x, y, w, h, items, size=14, mono=False, line=1.12, gap=4):
    tb = slide.shapes.add_textbox(Inches(x), Inches(y), Inches(w), Inches(h))
    tf = tb.text_frame
    tf.word_wrap = True
    tf.margin_left = 0
    tf.margin_right = 0
    tf.margin_top = 0
    tf.margin_bottom = 0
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
    assert ph is not None, 'no title placeholder'
    ph.left, ph.top, ph.width, ph.height = Inches(0.60), Inches(0.30), Inches(12.10), Inches(0.85)
    tf = ph.text_frame
    tf.word_wrap = True
    tf.text = text_
    tf.paragraphs[0].runs[0].font.size = Pt(30)
    tf.paragraphs[0].runs[0].font.bold = True
    return ph


def head(slide, x, y, w, txt_, size=18, color=TXT):
    tb = slide.shapes.add_textbox(Inches(x), Inches(y), Inches(w), Inches(0.40))
    tf = tb.text_frame
    tf.word_wrap = True
    tf.margin_left = 0
    tf.margin_right = 0
    set_para(tf.paragraphs[0], [(txt_, color, True, 'Cambria')], size, space_after=0, line=1.05)
    return tb


def kill(sh):
    sh._element.getparent().remove(sh._element)


def find_box(slide, x, y, h):
    for sh in slide.shapes:
        if abs(sh.left / EMU_IN - x) < 0.03 and abs(sh.top / EMU_IN - y) < 0.03 \
                and abs(sh.height / EMU_IN - h) < 0.06:
            return sh
    return None


def slide_by_title(needle):
    for i, sl in enumerate(prs.slides):
        label = ' '.join(norm(s.text_frame.text) for s in sl.shapes if s.has_text_frame)
        if norm(needle) in norm(label):
            return i, sl
    raise AssertionError('slide not found: %s' % needle)


def arrow(slide, x1, y1, x2, y2, color, dash=False, wpt=1.25):
    cn = slide.shapes.add_connector(MSO_CONNECTOR.STRAIGHT, Inches(x1), Inches(y1), Inches(x2), Inches(y2))
    cn.line.color.rgb = color
    cn.line.width = Pt(wpt)
    cn.shadow.inherit = False
    ln = cn.line._get_or_add_ln()
    end = ln.makeelement(qn('a:tailEnd'), {'type': 'triangle', 'w': 'med', 'len': 'med'})
    ln.append(end)
    if dash:
        d = ln.makeelement(qn('a:prstDash'), {'val': 'dash'})
        ln.insert(0, d)
    return cn


# ==========================================================================
# 1. title slide: the repository
# ==========================================================================
i0, s1 = slide_by_title('Predictive Control of a DC Motor and a Vehicle Drivetrain')
tb = s1.shapes.add_textbox(Inches(0.80), Inches(6.42), Inches(9.60), Inches(0.42))
tf = tb.text_frame
tf.word_wrap = False
tf.margin_left = 0
tf.margin_right = 0
tf.margin_top = 0
par = tf.paragraphs[0]
r = par.add_run()
r.text = 'Repository   '
r.font.size = Pt(13)
r.font.bold = True
r.font.name = 'Calibri'
r.font.color.rgb = MUT
r2 = par.add_run()
r2.text = 'github.com/emil-constantin-gavril-mlrc/mlrc_mpc'
r2.font.size = Pt(13)
r2.font.name = 'Consolas'
r2.font.color.rgb = A_LINK
r2.hyperlink.address = 'https://github.com/emil-constantin-gavril-mlrc/mlrc_mpc'
par.space_after = Pt(0)
print('title slide: repository line added')

# ==========================================================================
# 2. slide 6: equations -> code panels
# ==========================================================================
i6, s6 = slide_by_title('From the model to the command, in code')
removed = 0
for y, h in ((2.60, 1.95), (4.58, 1.10)):
    for x in (0.90, 7.05):
        sh = find_box(s6, x, y, h)
        if sh is not None:
            kill(sh)
            removed += 1
print('slide 6: removed %d old text boxes' % removed)

SS_CODE = [
    ('% model: state-space matrices from the JSON', 'c'),
    ('M = resolveJsonSSModel(raw, params, Ts)', 'k'),
    ('', 'k'),
    ('% unconstrained: one gain for the horizon', 'c'),
    ('[phi, gamma, G, F, KMPC] = ...', 'k'),
    ('    buildMpcMatrices(Ad, Bd, N, P, Q, R)', 'k'),
    ('u = u_inf + KMPC * (x - x_inf)', 'k'),
    ('', 'k'),
    ('% constrained: the bounds are IN the maths', 'c'),
    ('[Jqp, cvec, W] = buildConstraintMatrices( ...', 'k'),
    ('    Ad, Bd, Cd, N, phi, gamma, u_min, u_max, y_min, y_max)', 'k'),
    ('U = quadprog(G, F*x - F*x_inf - G*U_inf, ...', 'k'),
    ('    Jqp, cvec + W*x, [], [], [], [], [], options)', 'k'),
    ('u = U(1)', 'k'),
]
IO_CODE = [
    ('% model: polynomials A, B, C, D and the delay d', 'c'),
    ('dio = solveDiophantineIO(A, B, C, D, d, hi, hp, hc)', 'k'),
    ('', 'k'),
    ('% RST from the Diophantine identity', 'c'),
    ('[R, S, T, gam] = computeRST_IO(dio, C, d, ...', 'k'),
    ('                     hi, hp, hc, lambda)', 'k'),
    ('', 'k'),
    ('% R*D*u = T*w - S*y, run as a recursion', 'c'),
    ('u = u - RD(i+1) * past(uHist, k-i)   % past u', 'k'),
    ('u = u - S(i+1)  * past(yHist, k-i)   % past y', 'k'),
    ('u = u + T(i+1)  * past(wHist, k-i)   % reference', 'k'),
    ('u = u / RD(1)', 'k'),
    ('', 'k'),
    ('% the limit sits inside the loop -> "GPC + clipping"', 'c'),
    ('uHist(k) = min(max(u, uMin), uMax)', 'k'),
]
for x0, code in ((0.85, SS_CODE), (7.00, IO_CODE)):
    card(s6, x0, 2.05, 5.45, 3.30, flat=PANEL, adj=0.045)
    tb = s6.shapes.add_textbox(Inches(x0 + 0.14), Inches(2.14), Inches(5.17), Inches(3.12))
    tf = tb.text_frame
    tf.word_wrap = False
    tf.margin_left = 0
    tf.margin_right = 0
    tf.margin_top = 0
    tf.margin_bottom = 0
    first = True
    for line_txt, kind in code:
        par = tf.paragraphs[0] if first else tf.add_paragraph()
        first = False
        if kind == 'c':
            runs = [(line_txt, CMT, False, 'Consolas')]
        else:
            head_, _, tail = line_txt.partition('   % ')
            if tail:
                runs = [(head_, CODE, False, 'Consolas'), ('   %% %s' % tail, CMT, False, 'Consolas')]
            else:
                runs = [(line_txt, CODE, False, 'Consolas')]
        set_para(par, runs, 10, space_after=0, line=1.22)

text(s6, 0.90, 5.42, 5.35, 0.32, [
    [('Bounds never enter the maths - hence the 200 V.', TXT, False)],
], size=10.5, line=1.05, gap=0)
text(s6, 7.05, 5.42, 5.35, 0.32, [
    [('No states: past u and y replace x, limit applied in the loop.', TXT, False)],
], size=10.5, line=1.05, gap=0)
print('slide 6: code panels added')

# ==========================================================================
# 3. LLM slide: refactoring, PPT generation, the _scratch/ paths
# ==========================================================================
iL, sL = slide_by_title('What an LLM was used for')
for sh in sL.shapes:
    if not sh.has_text_frame:
        continue
    for par in sh.text_frame.paragraphs:
        for r in par.runs:
            if 'Debugging: reading MATLAB errors' in r.text:
                r.text = 'Refactoring: the study split into small helpers, clearer names.'
                print('LLM slide: debugging -> refactoring')
            elif 'This deck: wording, layout' in r.text:
                r.text = 'PPT generation: slide layout, chart styling, the .pptx itself.'
                print('LLM slide: deck bullet -> PPT generation')
target = None
for sh in sL.shapes:
    if not sh.has_text_frame:
        continue
    for par in sh.text_frame.paragraphs:
        for r in par.runs:
            if 'Code from the assistant was tested' in r.text:
                target = (sh, par, r)
if target is None:
    raise AssertionError('bottom card body not found on the LLM slide')
sh, par, r = target
size = r.font.size or Pt(12)
fname = r.font.name or 'Calibri'
try:
    col = r.font.color.rgb
except Exception:
    col = TXT
p2 = sh.text_frame.add_paragraph()
set_para(p2, [('Where it happened:  _scratch/deck/,  _scratch/deckcheck/,  _scratch/pdftxt/  -  '
               'none of it is in src/.', col, False, fname)], 12, space_after=0, line=1.1)
sh.top = Inches(5.90)
sh.height = Inches(0.82)
print('LLM slide: scratch paths added to the bottom card')

# ==========================================================================
# 4. UML slide for the whole project
# ==========================================================================
sU = prs.slides.add_slide(LAYOUTS['CONTENT'])
title_of(sU, 'The whole project, as a UML diagram')
text(sU, 0.60, 1.16, 8.20, 0.30, [
    [('four layers: one entry point, four drivers, the maths in helpers, three simulators, four JSON studies', MUT, False)],
], size=11, line=1.05, gap=0)
text(sU, 9.00, 1.16, 3.70, 0.30, [
    [('arrow = hands its result to the layer below', MUT, False)],
], size=10.5, line=1.05, gap=0)

BANDS = [
    # x, y, w, h, tag label, tag y, colour
    (0.60, 1.46, 12.14, 1.02, '\u00abentry\u00bb', 1.82, QP),
    (0.60, 2.66, 12.14, 1.32, '\u00abdrivers\u00bb', 3.17, SS),
    (0.60, 4.18, 12.14, 1.24, '\u00abmaths helpers\u00bb', 4.65, SATA),
    (0.60, 5.62, 12.14, 1.14, '\u00absimulators\u00bb', 6.04, GPC),
]
for bx, by, bw, bh, label, ty, acc in BANDS:
    card(sU, bx, by, bw, bh, flat=SOFT, adj=0.03)
    chip(sU, 0.72, ty, 1.55, label, acc, fs=10)
text(sU, 7.20, 1.56, 5.30, 0.62, [
    [('main.m is the only file you run: it picks the machine,', MUT, False)],
    [('the study and the mode - nothing else is a program.', MUT, False)],
], size=10.5, line=1.1, gap=2)

BOXES = [
    # x, y, w, h, stereotype, name, members, accent
    (2.40, 1.54, 4.60, 0.88, '\u00abmenu\u00bb', 'main.m',
     ['+ main()   \u00b7   picks the study, the machine, the mode',
      '- Ts, sim_T, horizonSS, cfgSS, cfgIO paths'], QP),
    (2.40, 2.80, 3.70, 1.06, '\u00abstate-space study\u00bb', 'runMPCStudy.m',
     ['+ runMPCStudy(Ts, sim_T, x0, jsonFile,', '     runMode, referenceMode, N)',
      '- buildMpcMatrices / buildConstraintMatrices'], SS),
    (6.22, 2.80, 3.30, 1.06, '\u00abinput-output study\u00bb', 'runMPCStudyIO.m',
     ['+ runMPCStudyIO(Ts, sim_T, jsonFile,', '     referenceMode, hp, lambda, saturate)'], GPC),
    (9.64, 2.80, 2.90, 1.06, '\u00abbaseline\u00bb', 'runOpenLoop.m',
     ['+ runOpenLoop(Ts, sim_T, x0,', '     jsonFile, referenceMode)'], MUT),
    (2.40, 4.30, 2.72, 0.98, '\u00abmodel from JSON\u00bb', 'resolveJsonSSModel.m',
     ['+ resolveJsonSSModel(raw, params, Ts)', '- buildReferenceSchedule(raw, Ts)'], SATA),
    (5.24, 4.30, 2.28, 0.98, '\u00absteady state\u00bb', 'solveReferenceSchedule.m',
     ['+ solveReferenceSchedule(...)', '- solveSteadyStateTarget(...)'], SATA),
    (7.64, 4.30, 2.30, 0.98, '\u00abDiophantine solve\u00bb', 'solveDiophantineIO.m',
     ['+ solveDiophantineIO(A, B, C, D,', '     d, hi, hp, hc) -> dio'], SATA),
    (10.06, 4.30, 2.48, 0.98, '\u00abRST \u00b7 weight tuner\u00bb', 'computeRST_IO.m',
     ['+ computeRST_IO(dio, C, d, ...)', '+ tunePQRWeightsFromJson(...)'], SATA),
    (2.40, 5.74, 3.10, 0.88, '\u00abbeyond the limit\u00bb', 'simulateAndPlotMPC.m',
     ['+ simulateAndPlotMPC(...) -> x, u, y, t', '- uPred = u_inf + KMPC*(x - x_inf)'], SS),
    (5.64, 5.74, 3.10, 0.88, '\u00ablimits in the maths\u00bb', 'simulateAndPlotMPC_QP.m',
     ['+ simulateAndPlotMPC_QP(...) -> x, u, y, t', '- Uopt = quadprog(G, F*x, Jqp, cvec, ...)'], SS),
    (8.88, 5.74, 3.66, 0.88, '\u00abRST recursion\u00bb', 'simulateAndPlotMPC_IO.m',
     ['+ simulateAndPlotMPC_IO(...) -> u, y, w, t', '- u = u / RD(1), then min(max(u, uMin), uMax)'], GPC),
]
anchors = {}
for bx, by, bw, bh, stere, name, members, acc in BOXES:
    card(sU, bx, by, bw, bh, flat=WHITE, adj=0.04)
    bar = sU.shapes.add_shape(MSO_SHAPE.ROUNDED_RECTANGLE, Inches(bx), Inches(by), Inches(bw), Inches(0.30))
    bar.adjustments[0] = 0.30
    bar.fill.solid()
    bar.fill.fore_color.rgb = acc
    bar.line.fill.background()
    bar.shadow.inherit = False
    tf = bar.text_frame
    tf.margin_left = Inches(0.06)
    tf.margin_right = Inches(0.06)
    tf.margin_top = Inches(0.01)
    tf.margin_bottom = Inches(0.01)
    tf.vertical_anchor = MSO_ANCHOR.MIDDLE
    set_para(tf.paragraphs[0], [(stere, WHITE, True, 'Calibri')], 9, space_after=0, line=1.0)
    tb = sU.shapes.add_textbox(Inches(bx + 0.08), Inches(by + 0.32), Inches(bw - 0.16), Inches(bh - 0.36))
    tf = tb.text_frame
    tf.word_wrap = True
    tf.margin_left = 0
    tf.margin_right = 0
    tf.margin_top = 0
    par = tf.paragraphs[0]
    set_para(par, [(name, TXT, True, 'Cambria')], 10, space_after=1, line=1.05)
    for m in members:
        par = tf.add_paragraph()
        set_para(par, [(m, TXT, False, 'Consolas')], 8, space_after=1, line=1.05)
    anchors[name] = (bx, by, bw, bh)


def drop(x, y1, y2, color, dash=False):
    arrow(sU, x, y1, x, y2, color, dash=dash)


def slant(x1, y1, x2, y2, color, dash=False):
    arrow(sU, x1, y1, x2, y2, color, dash=dash)


# main.m hands the run to each driver
drop(3.10, 2.42, 2.80, QP)
slant(7.00, 2.12, 7.60, 2.80, QP, dash=True)
slant(7.00, 2.28, 10.90, 2.80, MUT, dash=True)
# drivers call the maths helpers
drop(2.70, 3.86, 4.30, SS)
drop(5.60, 3.86, 4.30, SS)
slant(7.90, 3.86, 8.10, 4.30, GPC)
slant(9.30, 3.86, 10.30, 4.30, GPC)
# the model and the polynomials feed the simulators
drop(3.10, 5.28, 5.74, SS)
drop(6.10, 5.28, 5.74, SS)
slant(10.40, 5.28, 9.80, 5.74, GPC)

chip(sU, 0.72, 6.86, 2.30, '\u00abconfig\u00bb laboratory_ss.json', SS, fs=10)
chip(sU, 3.14, 6.86, 2.05, '\u00abconfig\u00bb project_ss.json', SS, fs=10)
chip(sU, 5.31, 6.86, 2.35, '\u00abconfig\u00bb laboratory_io.json', GPC, fs=10)
chip(sU, 7.78, 6.86, 2.15, '\u00abconfig\u00bb project_io.json', GPC, fs=10)
text(sU, 10.05, 6.90, 2.20, 0.30, [
    [('they carry every number', MUT, False)],
], size=10.5, line=1.0, gap=0)
sU.notes_slide.notes_text_frame.text = (
    'SPEAKER: Minea Eduard-Constantin   \u00b7   ~40 s\n\n'
    'This is the shape of the whole submission, in four layers. main.m is the only entry point: it picks the study and '
    'the machine. Below it, one driver per formulation - runMPCStudy for state-space, runMPCStudyIO for input-output, '
    'plus the open-loop baseline for comparison. The third layer is where the maths lives: reading the model out of the '
    'JSON, the steady-state target, the Diophantine solve, the RST polynomials, the weight tuner. The fourth layer is the '
    'closed loop itself: the plain gain, the QP version, the RST recursion. The four JSON files at the bottom carry every '
    'number you saw: weights, limits, references, horizons. So a new experiment is a new JSON file, not a new program.')

# place it right after slide 6
sldIdLst = prs.slides._sldIdLst
new_id = list(sldIdLst)[-1]
sldIdLst.remove(new_id)
sldIdLst.insert(6, new_id)
print('UML slide inserted at position 7')

donor = None
for sl in prs.slides:
    for sh in sl.shapes:
        if sh.is_placeholder and sh.placeholder_format.type == 13:
            donor = sh
            break
    if donor is not None:
        break
if donor is not None:
    sU.shapes._spTree.append(copy.deepcopy(donor._element))
    print('slide-number placeholder copied onto the UML slide')

prs.save(DST)
print('saved %s  slides = %d' % (DST, len(prs.slides._sldIdLst)))

z = zipfile.ZipFile(DST)
names = z.namelist()
dups = sorted({x for x in set(names) if names.count(x) > 1})
parts = sorted({x for x in names if re.fullmatch(r'ppt/slides/slide\d+\.xml', x)})
print('package check: entries=%d duplicates=%s slide parts=%d' % (len(names), dups or 'none', len(parts)))
assert not dups, 'duplicate part names'
assert len(parts) == len(prs.slides._sldIdLst), 'slide part count mismatch'

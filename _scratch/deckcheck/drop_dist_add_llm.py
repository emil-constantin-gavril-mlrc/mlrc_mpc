"""Short deck v4: drop the disturbance slide, add the LLM-usage slide at the end.

Reads the live 16-slide deck, writes a new file.  Usage:
    python drop_dist_add_llm.py <in.pptx> <out.pptx>
"""
import copy
import re
import sys
import zipfile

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
from pptx.oxml.ns import qn
from pptx.util import Inches, Pt

SRC = sys.argv[1]
DST = sys.argv[2]

EMU_IN = 914400.0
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
    return t.replace('\u2013', '-').replace('\u2014', '-').replace('\u2192', '->') \
            .replace('\u2019', "'")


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


def head(slide, x, y, w, txt_, size=18, color=TXT):
    tb = slide.shapes.add_textbox(Inches(x), Inches(y), Inches(w), Inches(0.40))
    tf = tb.text_frame
    tf.word_wrap = True
    tf.margin_left = 0
    tf.margin_right = 0
    set_para(tf.paragraphs[0], [(txt_, color, True, 'Cambria')], size, space_after=0, line=1.05)
    return tb


def text(slide, x, y, w, h, items, size=14, mono=False, line=1.12, gap=4):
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
    assert ph is not None, 'no title placeholder'
    ph.left, ph.top, ph.width, ph.height = Inches(0.60), Inches(0.30), Inches(12.10), Inches(0.85)
    tf = ph.text_frame
    tf.word_wrap = True
    tf.text = text_
    tf.paragraphs[0].runs[0].font.size = Pt(30)
    tf.paragraphs[0].runs[0].font.bold = True
    return ph


def notes_of(slide, txt_):
    slide.notes_slide.notes_text_frame.text = txt_


def find_shape(slide, needle):
    n = norm(needle)
    for sh in slide.shapes:
        if sh.has_text_frame and n in norm(sh.text_frame.text):
            return sh
    return None


def replace_in_notes(slide, old, new):
    tf = slide.notes_slide.notes_text_frame
    for par in tf.paragraphs:
        for r in par.runs:
            if norm(old) in norm(r.text):
                r.text = r.text.replace(old, new)
                print('notes fixed: %r' % old[:40])
                return True
    print('note run NOT FOUND: %r' % old[:44])
    return False


# --------------------------------------------------------------------------
# 1. the LLM slide  (built first: it then gets a free part name, slide17.xml,
#    instead of reusing the number of the slide we are about to drop)
# --------------------------------------------------------------------------
sN = prs.slides.add_slide(layout)
title_of(sN, 'What an LLM was used for, and what stayed ours')

cardL = card(sN, 0.60, 1.45, 5.95, 4.30)
chip(sN, 0.85, 1.62, 2.95, 'where the assistant helped', QP)
head(sN, 0.90, 2.10, 5.35, 'Drafting, debugging, packaging', size=18)
text(sN, 0.90, 2.62, 5.35, 2.90, [
    'Scaffolding: JSON configuration, plotting helpers, the menu.',
    'Debugging: reading MATLAB errors and proposing what to try next.',
    'This deck: wording, layout, chart styling, slide timing.',
    'The README and the issue log, from notes we wrote first.',
], size=13, gap=7)
text(sN, 0.90, 5.05, 5.35, 0.55, [
    [('Every draft was run in MATLAB before it was trusted.', MUT, False)],
], size=12, gap=0)

cardR = card(sN, 6.75, 1.45, 5.95, 4.30)
chip(sN, 7.00, 1.62, 3.35, 'what stayed ours', SS)
head(sN, 7.05, 2.10, 5.35, 'Model, tuning, results, judgement', size=18)
text(sN, 7.05, 2.62, 5.35, 2.90, [
    'The two models, the four JSON studies and all the tuning.',
    'Every figure in this deck comes from our own MATLAB runs.',
    'The maths checked by hand: G \\ F, RST, the Diophantine solve.',
    'What to keep, what to reject, and what to test next.',
], size=13, gap=7)
text(sN, 7.05, 5.05, 5.35, 0.55, [
    [('No LLM touched the plant, the data or the conclusions.', MUT, False)],
], size=12, gap=0)

cardB = card(sN, 0.60, 5.85, 12.10, 0.90, flat=SOFT)
tb = sN.shapes.add_textbox(Inches(0.85), Inches(5.93), Inches(11.60), Inches(0.76))
tf = tb.text_frame
tf.word_wrap = True
tf.margin_left = 0
tf.margin_right = 0
set_para(tf.paragraphs[0], [
    ('Nothing went in unchecked. ', TXT, True, 'Calibri'),
    ('Code from the assistant was tested against the shipped runs; the numbers on these slides are ours, and we stand by them.', TXT, False, 'Calibri'),
], 14, space_after=0, line=1.15)

notes_of(sN, 'SPEAKER: Gavril Emil-Constantin   \u00b7   ~40 s\n\n'
             'We want to be transparent about the method. A large language model was used as a coding and writing assistant: '
             'it helped us scaffold the configuration files and the plotting helpers, it read MATLAB error messages with us and '
             'proposed fixes, and it helped shape this presentation and the report files. What it did not do is choose the models, '
             'the tuning, or the results. Every curve on these slides came out of our own MATLAB runs, and the maths was checked by '
             'hand. Anything the assistant wrote was tested before it was kept.')

# --------------------------------------------------------------------------
# 2. delete the disturbance-rejection slide (its part is then unreachable and
#    is not written into the package)
# --------------------------------------------------------------------------
sldIdLst = prs.slides._sldIdLst
target = None
for i, sldId in enumerate(list(sldIdLst)):
    sl = prs.slides[i]
    label = ' '.join(norm(s.text_frame.text) for s in sl.shapes if s.has_text_frame)
    if 'Disturbances: only GPC' in norm(label):
        target = (i, sldId)
        break
assert target is not None, 'disturbance slide not found'
idx, sldId = target
rId = sldId.get(qn('r:id'))
prs.part.drop_rel(rId)
sldIdLst.remove(sldId)
print('deleted slide %d, rId=%s, part deleted from the order' % (idx + 1, rId))

# --------------------------------------------------------------------------
# 3. scorecard: drop the row that only that slide supported, and its notes
# --------------------------------------------------------------------------
for sl in prs.slides:
    for sh in sl.shapes:
        if not sh.has_table:
            continue
        tbl = sh.table
        for row in list(tbl.rows):
            if norm(row.cells[0].text).startswith('Zero lasting error'):
                row._tr.getparent().remove(row._tr)
                print('dropped scorecard row: %r' % row.cells[0].text)

fixed = False
for sl in prs.slides:
    if replace_in_notes(
            sl,
            'All three are fast. Only the QP version guarantees the actuator limit. Only GPC has zero lasting error, gives the smoothest commands and needs only the measured output.',
            'All three are fast. Only the QP version guarantees the actuator limit. Only GPC gives the smoothest commands and needs only the measured output.'):
        fixed = True
assert fixed, 'scorecard notes not matched'

# move it in front of the thank-you slide, after the conclusions
ids = list(sldIdLst)
new_id = ids[-1]
sldIdLst.remove(new_id)
ids = list(sldIdLst)
pos = None
for i, sldId in enumerate(ids):
    sl = prs.slides[i]
    label = ' '.join(norm(s.text_frame.text) for s in sl.shapes if s.has_text_frame)
    if 'Thank you' in norm(label):
        pos = i
        break
assert pos is not None, 'thank-you slide not found'
sldIdLst.insert(pos, new_id)
print('moved the LLM slide to position %d' % (pos + 1))

# copy the slide-number placeholder onto the new slide
donor = None
for sl in prs.slides:
    for sh in sl.shapes:
        if sh.is_placeholder and sh.placeholder_format.type == 13:
            donor = sh
            break
    if donor is not None:
        break
if donor is not None:
    sN.shapes._spTree.append(copy.deepcopy(donor._element))
    print('slide-number placeholder copied')

prs.save(DST)
print('saved %s  slides = %d' % (DST, len(prs.slides._sldIdLst)))

# --- package self-check --------------------------------------------------
z = zipfile.ZipFile(DST)
names = z.namelist()
dups = sorted({x for x in set(names) if names.count(x) > 1})
parts = sorted({x for x in names if re.fullmatch(r'ppt/slides/slide\d+\.xml', x)})
print('package check: entries=%d duplicates=%s slide parts=%d' % (
    len(names), dups or 'none', len(parts)))
assert not dups, 'duplicate part names in the saved package'
assert len(parts) == len(prs.slides._sldIdLst), 'slide part count mismatch'

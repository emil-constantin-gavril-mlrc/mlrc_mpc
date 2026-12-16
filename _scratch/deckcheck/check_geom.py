"""Estimate whether the text boxes on the two new slides fit their shapes.

Pure arithmetic on glyph widths (Consolas 0.60 em, Calibri ~0.50 em, Cambria
~0.55 em average advance).  A screening check for overflow, not a rendering.
"""
import sys

from pptx import Presentation
from pptx.util import Emu

PPTX = sys.argv[1]
SLIDES = [int(a) for a in sys.argv[2:]] or [5, 6]
EMU_IN = 914400.0
W = {
    'Consolas': 0.60,
    'Calibri': 0.50,
    'Cambria': 0.55,
}

prs = Presentation(PPTX)
sw = prs.slide_width / EMU_IN
sh_h = prs.slide_height / EMU_IN
print('slide %.3f x %.3f in' % (sw, sh_h))

for idx in SLIDES:
    slide = list(prs.slides)[idx - 1]
    print('=== SLIDE %d ===' % idx)
    worst = 0.0
    for sh in slide.shapes:
        l = sh.left / EMU_IN
        t = sh.top / EMU_IN
        w = sh.width / EMU_IN
        h = sh.height / EMU_IN
        ph = ''
        if sh.is_placeholder:
            ph = ' ph=%s' % sh.placeholder_format.type
        flag = ''
        if l < -0.01 or t < -0.01 or l + w > sw + 0.01 or t + h > sh_h + 0.01:
            flag = '  <<OFF-SLIDE>>'
        print('  %-26s %-14s x%.2f y%.2f w%.2f h%.2f%s%s' % (
            sh.shape_type, sh.name[:22], l, t, w, h, ph, flag))
        if not sh.has_text_frame:
            continue
        ml = (sh.text_frame.margin_left or 0) / EMU_IN
        mr = (sh.text_frame.margin_right or 0) / EMU_IN
        mt = (sh.text_frame.margin_top or 0) / EMU_IN
        mb = (sh.text_frame.margin_bottom or 0) / EMU_IN
        avail_w = max(0.1, w - ml - mr)
        used = mt + mb
        for p in sh.text_frame.paragraphs:
            txt = ''.join(r.text for r in p.runs)
            if not txt:
                continue
            sizes = [r.font.size.pt for r in p.runs if r.font.size]
            fs = max(sizes) if sizes else 18.0
            fname = None
            for r in p.runs:
                if r.font.name:
                    fname = r.font.name
                    break
            adv = W.get(fname, 0.50) * fs / 72.0
            per_line = max(1, int(avail_w / adv))
            lines = 0
            for chunk in txt.split('\n'):
                lines += max(1, -(-len(chunk) // per_line))
            ls = p.line_spacing or 1.0
            used += lines * fs * 1.2 * ls / 72.0
            used += (p.space_after.pt / 72.0) if p.space_after else 0.0
        ratio = used / max(0.01, h)
        worst = max(worst, ratio)
        mark = 'OVERFLOW' if used > h + 0.02 else ''
        print('      text est %.2f in vs box %.2f in  (%d%%) %s' % (
            used, h, int(ratio * 100), mark))
    print('  worst fill ratio: %d%%' % int(worst * 100))

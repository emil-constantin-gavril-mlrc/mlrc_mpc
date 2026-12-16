"""Replace the now-unsupported 'robustness' wording (its slide was removed)
with 'smoothness', which the smoothness slide does show.  Run-level swap, so
lengths stay the same.  Usage: python swap_robust.py <in.pptx> <out.pptx>
"""
import sys
import zipfile

from pptx import Presentation

SRC, DST = sys.argv[1], sys.argv[2]
PAIRS = [
    ('robustness and simplicity matter most', 'smoothness and simplicity matter most'),
    ('built-in robustness (GPC)', 'built-in smoothness (GPC)'),
]

prs = Presentation(SRC)
hits = 0
for i, sl in enumerate(prs.slides, 1):
    for sh in sl.shapes:
        if not sh.has_text_frame:
            continue
        for par in sh.text_frame.paragraphs:
            for r in par.runs:
                for old, new in PAIRS:
                    if old in r.text:
                        r.text = r.text.replace(old, new)
                        hits += 1
                        print('slide %d text: %r' % (i, old))
    if sl.has_notes_slide:
        for par in sl.notes_slide.notes_text_frame.paragraphs:
            for r in par.runs:
                for old, new in PAIRS:
                    if old in r.text:
                        r.text = r.text.replace(old, new)
                        hits += 1
                        print('slide %d notes: %r' % (i, old))
print('replacements = %d' % hits)
prs.save(DST)

z = zipfile.ZipFile(DST)
left = [n for n in z.namelist() if n.endswith('.xml') and 'robustness' in z.read(n).decode('utf-8', 'ignore')]
print('parts still containing "robustness": %s' % (left or 'none'))
print('saved %s' % DST)

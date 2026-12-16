"""Print slide titles, and dump the scorecard table row by row."""
import sys

from pptx import Presentation

PPTX = sys.argv[1]
prs = Presentation(PPTX)
EMU = 914400.0

for i, sl in enumerate(prs.slides):
    title = ''
    for sh in sl.shapes:
        if sh.is_placeholder and sh.placeholder_format.type in (1, 0):
            title = sh.text_frame.text.replace('\n', ' ')
            break
    if not title:
        for sh in sl.shapes:
            if sh.has_text_frame and sh.text_frame.text.strip():
                title = sh.text_frame.text.split('\n')[0]
                break
    print('%2d  %-60s shapes=%d charts=%d tables=%d' % (
        i + 1, title[:60], len(sl.shapes),
        sum(1 for s in sl.shapes if s.has_chart),
        sum(1 for s in sl.shapes if s.has_table)))

print()
for i, sl in enumerate(prs.slides):
    for sh in sl.shapes:
        if sh.has_table:
            tbl = sh.table
            print('slide %d table %r rows=%d cols=%d  x%.2f y%.2f w%.2f h%.2f' % (
                i + 1, sh.name, len(tbl.rows), len(tbl.columns),
                sh.left / EMU, sh.top / EMU, sh.width / EMU, sh.height / EMU))
            for r, row in enumerate(tbl.rows):
                print('   row %d h=%.2f :: %s' % (
                    r, row.height / EMU,
                    ' | '.join(c.text for c in row.cells)))

"""Print full current text of selected slides (argv: slide numbers) with shape names/positions."""
import sys
from pptx import Presentation
from pptx.util import Emu

P = r"C:\Users\emilg\OneDrive\Pictures\ONEDRIVE_BACKUP\MLRC\MCP\mlrc_mpc\MPC_SS_vs_IO_presentation.pptx"
want = {int(x) for x in sys.argv[1:]} or {6}
prs = Presentation(P)
for i, s in enumerate(prs.slides, 1):
    if i not in want:
        continue
    print("=== SLIDE %02d ===" % i)
    for sh in s.shapes:
        pos = "x=%.2fin y=%.2fin w=%.2fin h=%.2fin" % (Emu(sh.left).inches, Emu(sh.top).inches, Emu(sh.width).inches, Emu(sh.height).inches)
        kind = "TEXT" if sh.has_text_frame else ("TABLE" if sh.has_table else ("CHART" if sh.has_chart else str(sh.shape_type)))
        print("  [%s name=%r %s]" % (kind, sh.name, pos))
        if sh.has_text_frame:
            for p in sh.text_frame.paragraphs:
                if "".join(r.text for r in p.runs).strip():
                    print("      lvl%d %r" % (p.level, "".join(r.text for r in p.runs)))
        elif sh.has_table:
            for r in sh.table.rows:
                print("      TBL " + " | ".join(c.text.replace("\n", " ") for c in r.cells))
        elif sh.has_chart:
            ch = sh.chart
            print("      CHART title=%r type=%s" % ((ch.chart_title.text_frame.text if ch.has_title else ""), ch.chart_type))
            for sr in ch.series:
                v = [None if x is None else round(float(x), 4) for x in sr.values]
                print("        SER name=%r n=%d max=%s first3=%s last3=%s" % (sr.name, len(v), max([x for x in v if x is not None] or [0]), v[:3], v[-3:]))

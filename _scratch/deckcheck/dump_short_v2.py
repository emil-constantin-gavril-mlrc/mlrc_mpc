"""Dump the current SHORT deck (text, tables, notes, chart series) and diff vs v1 dump."""
import json, sys, io
from pptx import Presentation
from pptx.util import Emu

P = r"C:\Users\emilg\OneDrive\Pictures\ONEDRIVE_BACKUP\MLRC\MCP\mlrc_mpc\MPC_SS_vs_IO_presentation.pptx"
OUT = r"C:\Users\emilg\OneDrive\Pictures\ONEDRIVE_BACKUP\MLRC\MCP\mlrc_mpc\_scratch\deckcheck"

prs = Presentation(P)
lines = []
charts = {}
for i, s in enumerate(prs.slides, 1):
    lines.append("=== SLIDE %02d ===" % i)
    for sh in s.shapes:
        t = sh.shape_type
        if sh.has_text_frame:
            for p in sh.text_frame.paragraphs:
                txt = "".join(r.text for r in p.runs)
                if txt.strip():
                    lines.append("  [lvl%d] %s" % (p.level, txt))
        elif sh.has_table:
            lines.append("  [TABLE %dx%d]" % (len(sh.table.rows), len(sh.table.columns)))
            for r in sh.table.rows:
                lines.append("    | " + " | ".join(c.text.replace("\n", " ") for c in r.cells))
        elif sh.has_chart:
            ch = sh.chart
            try:
                title = ch.chart_title.text_frame.text if ch.has_title else ""
            except Exception:
                title = "?"
            cid = "S%02d_chart%d" % (i, id(sh) % 10000)
            ser = []
            try:
                cats = [str(c) for c in ch.plots[0].categories]
            except Exception:
                cats = []
            for s2 in ch.series:
                ser.append({"name": s2.name, "values": [None if v is None else round(float(v), 6) for v in s2.values]})
            charts[cid] = {"slide": i, "title": title, "cats": cats, "series": ser}
            lines.append("  [CHART title=%r cats=%d series=%d]" % (title, len(cats), len(ser)))
            for s2 in ch.series:
                vals = [None if v is None else round(float(v), 6) for v in s2.values]
                lines.append("    SER %r : %s" % (s2.name, vals if len(vals) <= 40 else vals[:12] + ["...(%d)" % len(vals)] + vals[-6:]))
        elif t == 13:
            lines.append("  [PICTURE %s]" % (sh.image.filename if getattr(sh.image, 'filename', None) else "embedded"))
        else:
            lines.append("  [SHAPE type=%s name=%s]" % (t, sh.name))
    if s.has_notes_slide and s.notes_slide.notes_text_frame.text.strip():
        lines.append("  [NOTES] " + s.notes_slide.notes_text_frame.text.replace("\n", " | "))

io.open(OUT + r"\text_SHORT_v2.txt", "w", encoding="utf-8").write("\n".join(lines))
json.dump(charts, io.open(OUT + r"\charts_SHORT_v2.json", "w", encoding="utf-8"), indent=1)
notes = []
for i, s in enumerate(prs.slides, 1):
    notes.append("=== SLIDE %02d ===\n%s" % (i, s.notes_slide.notes_text_frame.text if s.has_notes_slide else ""))
io.open(OUT + r"\notes_SHORT_v2.txt", "w", encoding="utf-8").write("\n".join(notes))
print("slides=%d charts=%d lines=%d" % (len(prs.slides), len(charts), len(lines)))

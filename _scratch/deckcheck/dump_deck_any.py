"""Dump any deck path (argv[1]) with an output prefix (argv[2]) in the v2 format."""
import json, sys, io
from pptx import Presentation

P, OUTP = sys.argv[1], sys.argv[2]
prs = Presentation(P)
lines, charts = [], {}
for i, s in enumerate(prs.slides, 1):
    lines.append("=== SLIDE %02d ===" % i)
    for sh in s.shapes:
        if sh.has_text_frame:
            for p in sh.text_frame.paragraphs:
                txt = "".join(r.text for r in p.runs)
                if txt.strip():
                    lines.append("  [lvl%d] %s" % (p.level, txt))
        elif sh.has_table:
            for r in sh.table.rows:
                lines.append("  [TBL] " + " | ".join(c.text.replace("\n", " ") for c in r.cells))
        elif sh.has_chart:
            ch = sh.chart
            try:
                title = ch.chart_title.text_frame.text if ch.has_title else ""
            except Exception:
                title = "?"
            ser = []
            for s2 in ch.series:
                vals = [None if v is None else round(float(v), 6) for v in s2.values]
                ser.append((s2.name, vals))
            lines.append("  [CHART title=%r]" % (title,))
            for nm, vals in ser:
                lines.append("    SER %r : %s" % (nm, vals if len(vals) <= 40 else vals[:12] + ["...(%d)" % len(vals)] + vals[-6:]))
                charts.setdefault("S%02d" % i, []).append({"title": title, "name": nm, "n": len(vals),
                                                           "min": None if not vals or all(v is None for v in vals) else min(v for v in vals if v is not None),
                                                           "max": None if not vals or all(v is None for v in vals) else max(v for v in vals if v is not None),
                                                           "first3": vals[:3], "last3": vals[-3:]})
        elif sh.shape_type == 13:
            lines.append("  [PICTURE]")
        else:
            lines.append("  [SHAPE type=%s name=%s]" % (sh.shape_type, sh.name))
    if s.has_notes_slide and s.notes_slide.notes_text_frame.text.strip():
        lines.append("  [NOTES] " + s.notes_slide.notes_text_frame.text.replace("\n", " | "))
io.open(OUTP + ".txt", "w", encoding="utf-8").write("\n".join(lines))
json.dump(charts, io.open(OUTP + ".json", "w", encoding="utf-8"), indent=1)
print("slides=%d lines=%d chartslides=%d" % (len(prs.slides), len(lines), len(charts)))

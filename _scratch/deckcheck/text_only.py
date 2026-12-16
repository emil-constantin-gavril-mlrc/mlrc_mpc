"""Slide TEXT/TABLE dump (no raw chart series) + chart summary; charts saved separately."""
import json, re, sys
from pptx import Presentation
BASE = r"C:\Users\emilg\OneDrive\Pictures\ONEDRIVE_BACKUP\MLRC\MCP\mlrc_mpc"
D = BASE + "\\_scratch\\deckcheck"
FILES = {"SHORT": "MPC_SS_vs_IO_presentation.pptx", "LONG": "MPC_SS_vs_IO_presentation_detailed.pptx"}


def walk(shapes):
    out = []
    for sh in shapes:
        if getattr(sh, "shapes", None) and sh.shape_type == 6:
            out.extend(walk(sh.shapes))
            continue
        out.append(sh)
    return out


charts_all = {}
for key, f in FILES.items():
    p = Presentation(BASE + "\\" + f)
    lines = []
    for i, s in enumerate(p.slides, 1):
        lines.append(f"\n=== {key} S{i:02d} ===")
        for sh in walk(s.shapes):
            if getattr(sh, "has_table", False):
                t = sh.table
                lines.append("TABLE:")
                for r in t.rows:
                    lines.append("  | " + " | ".join(c.text.replace("\n", " / ") for c in r.cells))
                continue
            if getattr(sh, "has_chart", False):
                ch = sh.chart
                try:
                    cats = list(ch.plots[0].categories)
                except Exception:
                    cats = []
                ser = []
                for se in ch.series:
                    vals = [v for v in se.values]
                    ser.append((se.name, vals))
                cid = f"{key}_S{i:02d}_{sh.shape_id}"
                charts_all[cid] = {"deck": key, "slide": i, "type": str(ch.chart_type),
                                   "title": (ch.chart_title.text_frame.text if ch.has_title else ""),
                                   "cats": cats, "series": ser}
                ss = []
                for nm, vals in ser:
                    num = [v for v in vals if isinstance(v, (int, float))]
                    ss.append(f"{nm!r} n={len(vals)} min={min(num) if num else None} max={max(num) if num else None} first={vals[:2]} last={vals[-2:]}")
                lines.append(f"CHART title={ch.chart_title.text_frame.text if ch.has_title else ''!r} type={ch.chart_type} ncat={len(cats)} series={ss}")
                continue
            if getattr(sh, "has_text_frame", False) and sh.text_frame.text.strip():
                txt = re.sub(r"[ \t]+", " ", sh.text_frame.text).strip()
                lines.append("TEXT: " + txt.replace("\n", "\n      "))
            elif sh.shape_type == 13:
                lines.append(f"PICTURE: {sh.name}")
    open(f"{D}\\text_{key}.txt", "w", encoding="utf-8").write("\n".join(lines))
    print(key, "text_chars", sum(len(l) for l in lines))

with open(f"{D}\\charts.json", "w", encoding="utf-8") as fh:
    json.dump(charts_all, fh)
print("charts:", len(charts_all))


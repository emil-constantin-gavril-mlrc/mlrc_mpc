"""Per-slide size/structure index for both decks."""
import re, sys
from pptx import Presentation
BASE = r"C:\Users\emilg\OneDrive\Pictures\ONEDRIVE_BACKUP\MLRC\MCP\mlrc_mpc"
FILES = {"SHORT": "MPC_SS_vs_IO_presentation.pptx", "LONG": "MPC_SS_vs_IO_presentation_detailed.pptx"}


def walk(shapes):
    out = []
    for sh in shapes:
        if getattr(sh, "shapes", None) and sh.shape_type == 6:
            out.extend(walk(sh.shapes))
            continue
        if getattr(sh, "has_table", False):
            t = sh.table
            txt = " ;; ".join(" | ".join(c.text.replace("\n", " / ") for c in r.cells) for r in t.rows)
            out.append(("TABLE", f"{len(t.rows)}x{len(t.columns)}", txt))
            continue
        if getattr(sh, "has_chart", False):
            out.append(("CHART", "", sh.name))
            continue
        if getattr(sh, "has_text_frame", False) and sh.text_frame.text.strip():
            out.append(("TEXT", f"{sh.width and sh.height or 0}", sh.text_frame.text))
        elif sh.shape_type == 13:
            out.append(("PICTURE", "", sh.name))
    return out


for key, f in FILES.items():
    p = Presentation(BASE + "\\" + f)
    print("=" * 100)
    print(key, f, len(p.slides), "slides")
    for i, s in enumerate(p.slides, 1):
        bs = walk(s.shapes)
        tot = sum(len(b[2]) for b in bs)
        first = ""
        for k, _, t in bs:
            if k == "TEXT":
                first = re.sub(r"\s+", " ", t).strip()[:90]
                break
        parts = ", ".join(f"{k}{('['+m+']') if k=='TABLE' else ''}:{len(t)}" for k, m, t in bs)
        print(f"  S{i:02d} tot={tot:6d} blocks={len(bs):2d} :: {first}")
        print(f"        {parts}")

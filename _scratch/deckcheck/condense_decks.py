"""Condensed deck dump: one slide per block, compact text, density stats."""
import io, re, sys
from pptx import Presentation
from pptx.util import Emu

BASE = r"C:\Users\emilg\OneDrive\Pictures\ONEDRIVE_BACKUP\MLRC\MCP\mlrc_mpc"
FILES = ["MPC_SS_vs_IO_presentation.pptx", "MPC_SS_vs_IO_presentation_detailed.pptx"]
OUT = r"C:\Users\emilg\OneDrive\Pictures\ONEDRIVE_BACKUP\MLRC\MCP\mlrc_mpc\_scratch\deckcheck\decks_condensed.txt"


def blocks(shapes, depth=0):
    out = []
    for sh in shapes:
        if getattr(sh, "shapes", None) and sh.shape_type == 6:
            out.extend(blocks(sh.shapes, depth + 1))
            continue
        if getattr(sh, "has_table", False):
            t = sh.table
            rows = []
            for r in t.rows:
                rows.append(" | ".join(c.text.replace("\n", " / ") for c in r.cells))
            out.append(("TABLE", " ;; ".join(rows)))
            continue
        if getattr(sh, "has_chart", False):
            ch = sh.chart
            try:
                cats = list(ch.plots[0].categories)
                ser = [(s.name, [round(v, 6) if isinstance(v, (int, float)) else v for v in s.values]) for s in ch.series]
            except Exception as e:
                cats, ser = [], [f"read-fail {e}"]
            out.append(("CHART", f"cats={cats} series={ser}"))
            continue
        if getattr(sh, "has_text_frame", False) and sh.text_frame.text.strip():
            out.append(("TEXT", sh.text_frame.text))
        elif sh.shape_type == 13:
            out.append(("PICTURE", sh.name))
    return out


buf = io.StringIO()
for f in FILES:
    p = Presentation(BASE + "\\" + f)
    buf.write("=" * 90 + f"\nDECK {f}: {len(p.slides)} slides, {Emu(p.slide_width).inches:.2f}x{Emu(p.slide_height).inches:.2f} in\n" + "=" * 90 + "\n")
    for i, s in enumerate(p.slides, 1):
        bs = blocks(s.shapes)
        chars = sum(len(b[1]) for b in bs)
        npic = sum(1 for b in bs if b[0] == "PICTURE")
        notes = ""
        if s.has_notes_slide:
            notes = s.notes_slide.notes_text_frame.text
        buf.write(f"\n### SLIDE {i} [{chars} chars text, {len(bs)} blocks, {npic} pics, {len(notes)} chars notes] layout={s.slide_layout.name}\n")
        for kind, txt in bs:
            txt = re.sub(r"[ \t]+", " ", txt).strip()
            buf.write(f"  <{kind}> {txt}\n")
        if notes.strip():
            buf.write(f"  <NOTES> {re.sub(r'[ \t]+',' ',notes).strip()}\n")
data = buf.getvalue()
with open(OUT, "w", encoding="utf-8") as fh:
    fh.write(data)
sys.stdout.buffer.write(f"written {len(data)} chars -> {OUT}\n".encode())
for f in FILES:
    p = Presentation(BASE + "\\" + f)
    sys.stdout.buffer.write(f"{f}: {len(p.slides)} slides, notes total {sum(len(s.notes_slide.notes_text_frame.text) for s in p.slides if s.has_notes_slide)} chars\n".encode())

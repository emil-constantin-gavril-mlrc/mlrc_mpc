"""Dump full text content (shapes, tables, charts, notes) of both presentation decks."""
import sys
from pptx import Presentation
from pptx.util import Emu

BASE = r"C:\Users\emilg\OneDrive\Pictures\ONEDRIVE_BACKUP\MLRC\MCP\mlrc_mpc"
FILES = ["MPC_SS_vs_IO_presentation.pptx", "MPC_SS_vs_IO_presentation_detailed.pptx"]
OUT = r"C:\Users\emilg\OneDrive\Pictures\ONEDRIVE_BACKUP\MLRC\MCP\mlrc_mpc\_scratch\deckcheck\decks_dump.txt"


def walk(shapes, depth=0):
    lines = []
    for sh in shapes:
        ind = "  " * depth
        try:
            st = sh.shape_type
        except Exception:
            st = "?"
        name = sh.name
        if sh.shape_type == 6 or getattr(sh, "shapes", None):  # group
            lines.append(f"{ind}[GROUP {name}]")
            lines.extend(walk(sh.shapes, depth + 1))
            continue
        if getattr(sh, "has_table", False):
            tbl = sh.table
            lines.append(f"{ind}[TABLE {name} rows={len(tbl.rows)} cols={len(tbl.columns)}]")
            for r in tbl.rows:
                cells = [c.text.replace("\n", " / ") for c in r.cells]
                lines.append(ind + "  | " + " | ".join(cells))
            continue
        if getattr(sh, "has_chart", False):
            ch = sh.chart
            lines.append(f"{ind}[CHART {name} type={ch.chart_type}]")
            try:
                lines.append(ind + "  cats=" + repr(list(ch.plots[0].categories)))
                for s in ch.series:
                    lines.append(ind + f"  series {s.name!r} = " + repr(list(s.values)))
            except Exception as e:
                lines.append(ind + f"  (chart read failed: {e})")
            continue
        if getattr(sh, "has_text_frame", False):
            txt = sh.text_frame.text
            if txt.strip():
                pos = ""
                try:
                    pos = f" @({Emu(sh.left).inches:.2f},{Emu(sh.top).inches:.2f}) {Emu(sh.width).inches:.2f}x{Emu(sh.height).inches:.2f}in"
                except Exception:
                    pass
                lines.append(f"{ind}[TEXT {name}{pos}]")
                for ln in txt.split("\n"):
                    lines.append(ind + "  " + ln)
            continue
        lines.append(f"{ind}[{st} {name}]")
    return lines


def main():
    out = []
    for f in FILES:
        p = Presentation(BASE + "\\" + f)
        out.append("=" * 100)
        out.append(f"DECK: {f}   slides={len(p.slides)}   size={Emu(p.slide_width).inches:.2f}x{Emu(p.slide_height).inches:.2f}in")
        out.append("=" * 100)
        for i, s in enumerate(p.slides, 1):
            out.append(f"\n----- SLIDE {i} (layout={s.slide_layout.name}) -----")
            out.extend(walk(s.shapes))
            if s.has_notes_slide:
                nt = s.notes_slide.notes_text_frame.text
                if nt.strip():
                    out.append("  [NOTES]")
                    for ln in nt.split("\n"):
                        out.append("    " + ln)
    txt = "\n".join(out)
    with open(OUT, "w", encoding="utf-8") as fh:
        fh.write(txt)
    print(txt[:6000])
    print(f"\n... total {len(txt)} chars, {txt.count(chr(10))} lines -> {OUT}")


main()

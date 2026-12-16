"""Slide-text-only dumps + notes-vs-speech-md diff."""
import difflib, io, re, sys
from pptx import Presentation

BASE = r"C:\Users\emilg\OneDrive\Pictures\ONEDRIVE_BACKUP\MLRC\MCP\mlrc_mpc"
D = BASE + "\\_scratch\\deckcheck"
FILES = {"SHORT": "MPC_SS_vs_IO_presentation.pptx", "LONG": "MPC_SS_vs_IO_presentation_detailed.pptx"}
MD = {"SHORT": "MPC_presentation_speech.md", "LONG": "MPC_presentation_speech_detailed.md"}


def blocks(shapes):
    out = []
    for sh in shapes:
        if getattr(sh, "shapes", None) and sh.shape_type == 6:
            out.extend(blocks(sh.shapes))
            continue
        if getattr(sh, "has_table", False):
            t = sh.table
            rows = [" | ".join(c.text.replace("\n", " / ") for c in r.cells) for r in t.rows]
            out.append(("TABLE", " ;; ".join(rows)))
            continue
        if getattr(sh, "has_chart", False):
            ch = sh.chart
            try:
                cats = list(ch.plots[0].categories)
                ser = [(s.name, [round(v, 6) for v in s.values]) for s in ch.series]
            except Exception as e:
                cats, ser = [], [f"fail {e}"]
            out.append(("CHART", f"cats={cats} series={ser}"))
            continue
        if getattr(sh, "has_text_frame", False) and sh.text_frame.text.strip():
            out.append(("TEXT", sh.text_frame.text))
        elif sh.shape_type == 13:
            out.append(("PICTURE", sh.name))
    return out


for key, f in FILES.items():
    p = Presentation(BASE + "\\" + f)
    buf = io.StringIO()
    allnotes = []
    for i, s in enumerate(p.slides, 1):
        buf.write(f"\n=== {key} SLIDE {i} ===\n")
        for kind, txt in blocks(s.shapes):
            txt = re.sub(r"[ \t]+", " ", txt).strip()
            if kind == "TABLE" and len(txt) > 900:
                txt = txt[:900] + " …[truncated]"
            buf.write(f"{kind}: {txt}\n")
        if s.has_notes_slide:
            n = s.notes_slide.notes_text_frame.text.strip()
            if n:
                allnotes.append(f"--- slide {i} ---\n" + n)
    with open(f"{D}\\slides_{key}.txt", "w", encoding="utf-8") as fh:
        fh.write(buf.getvalue())
    notes = "\n\n".join(allnotes)
    with open(f"{D}\\notes_{key}.txt", "w", encoding="utf-8") as fh:
        fh.write(notes)
    md = open(BASE + "\\" + MD[key], encoding="utf-8").read()
    # rough similarity between notes and the speech md
    a = re.sub(r"\s+", " ", notes).lower()
    b = re.sub(r"\s+", " ", md).lower()
    sm = difflib.SequenceMatcher(None, a, b)
    print(f"{key}: slides={len(p.slides)} slidefile_chars={len(buf.getvalue())} notes_chars={len(notes)} md_chars={len(md)} notes_vs_md_ratio={sm.ratio():.3f}")
    # numeric tokens on slides vs in md
    sl = open(f"{D}\\slides_{key}.txt", encoding="utf-8").read()
    nums_sl = re.findall(r"-?\d[\d,]*\.?\d*", sl)
    nums_md = re.findall(r"-?\d[\d,]*\.?\d*", md)
    print(f"  slide numeric tokens={len(nums_sl)} md numeric tokens={len(nums_md)}")

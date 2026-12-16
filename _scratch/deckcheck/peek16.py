from pptx import Presentation
from pptx.util import Emu
prs = Presentation(r"C:\Users\emilg\OneDrive\Pictures\ONEDRIVE_BACKUP\MLRC\MCP\mlrc_mpc\_scratch\deckcheck\deck_v5.pptx")
s = prs.slides[15]
for sh in s.shapes:
    if not sh.has_text_frame: continue
    t = sh.text_frame.text.replace("\n"," | ")
    if "unchecked" in t or "assistant" in t or "scratch" in t or "Every draft" in t:
        print(round(sh.left/914400,2), round(sh.top/914400,2), round(sh.width/914400,2), round(sh.height/914400,2))
        for i,p in enumerate(sh.text_frame.paragraphs):
            sizes = [(r.font.size.pt if r.font.size else None, len(r.text)) for r in p.runs]
            print("  p%d %s %s" % (i, sizes, p.text[:95]))

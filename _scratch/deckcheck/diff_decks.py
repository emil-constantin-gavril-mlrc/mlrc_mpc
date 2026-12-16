"""Semantic diff: committed deck vs edited deck. Prints only genuine content changes."""
import re, sys
from pptx import Presentation

HEAD = r"C:\Users\emilg\OneDrive\Pictures\ONEDRIVE_BACKUP\MLRC\MCP\mlrc_mpc\_scratch\deckcheck\deck_head.pptx"
CUR  = r"C:\Users\emilg\OneDrive\Pictures\ONEDRIVE_BACKUP\MLRC\MCP\mlrc_mpc\MPC_SS_vs_IO_presentation.pptx"
WS = re.compile(r"\s+")

def norm(s):
    return WS.sub(" ", s or "").strip()

def content(prs):
    out = []
    for i, s in enumerate(prs.slides, 1):
        items = {}
        texts, tables, charts, notes, other = [], [], [], [], []
        for sh in s.shapes:
            if sh.has_text_frame and sh.text_frame.text.strip():
                texts.append(norm(sh.text_frame.text))
            elif sh.has_table:
                tables.append(tuple(tuple(norm(c.text) for c in r.cells) for r in sh.table.rows))
            elif sh.has_chart:
                ch = sh.chart
                ttl = norm(ch.chart_title.text_frame.text) if ch.has_title else ""
                ser = tuple((norm(x.name), tuple(round(float(v), 4) if v is not None else None for v in x.values)) for x in ch.series)
                charts.append((ttl, ser))
            elif sh.shape_type == 13:
                other.append("picture")
            else:
                other.append("shape:" + norm(sh.name))
        notes = norm(s.notes_slide.notes_text_frame.text) if s.has_notes_slide else ""
        out.append((i, texts, tables, charts, notes, other))
    return out

a = content(Presentation(HEAD))
b = content(Presentation(CUR))

def dwords(x, y):
    """word-level diff summary: what words appear only in one side"""
    wx, wy = set(WS.split(x)), set(WS.split(y))
    return sorted(wy - wx), sorted(wx - wy)

for (ia, ta, tba, cha, na, oa), (ib, tb, tbb, chb, nb, ob) in zip(a, b):
    changed = []
    sa, sb = set(ta), set(tb)
    for t in sorted(sa - sb):
        # find best match in b to show the replacement
        cands = [u for u in tb if len(set(WS.split(t)) & set(WS.split(u))) > 0 and u not in sa]
        best = max(cands, key=lambda u: len(set(WS.split(t)) & set(WS.split(u)))) if cands else ""
        changed.append("TEXT -  %s\n       +  %s" % (t[:300], best[:300]))
    for t in sorted(sb - sa):
        if not any(t in x for x in sa):
            changed.append("TEXT NEW  %s" % t[:300])
    if tba != tbb:
        for ra, rb in zip(tba, tbb):
            if ra != rb:
                changed.append("TABLE - %s\n        + %s" % (ra, rb))
        if len(tba) != len(tbb):
            changed.append("TABLE row count %d -> %d" % (len(tba), len(tbb)))
    if cha != chb:
        for ca, cb in zip(cha, chb):
            if ca[0] != cb[0]:
                changed.append("CHART TITLE - %r\n              + %r" % (ca[0], cb[0]))
            if ca[1] != cb[1]:
                for (na_, va), (nb_, vb) in zip(ca[1], cb[1]):
                    if va != vb or na_ != nb_:
                        changed.append("CHART %r series %r -> %r  vals_equal=%s (n=%s/%s, max %s/%s)" %
                                       (ca[0], na_, nb_, va == vb, len(va), len(vb),
                                        max([v for v in va if v is not None] or [0]), max([v for v in vb if v is not None] or [0])))
    if oa != ob:
        changed.append("SHAPES %s -> %s" % (oa, ob))
    if na != nb:
        onlynew, onlyold = dwords(na, nb)
        if onlynew or onlyold:
            changed.append("NOTES words + %s / - %s" % (onlynew, onlyold))
        else:
            changed.append("NOTES: same words, whitespace/XML changed (len %d -> %d)" % (len(na), len(nb)))
    print("### SLIDE %02d : %s" % (ia, "NO CONTENT CHANGE" if not changed else "%d CHANGE(S)" % len(changed)))
    for c in changed:
        print("   " + c.replace("\n", "\n   "))

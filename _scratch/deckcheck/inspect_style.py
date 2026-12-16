import sys
from pptx import Presentation
from pptx.util import Emu

p = sys.argv[1]
prs = Presentation(p)
print('slide size', prs.slide_width, prs.slide_height, prs.slide_width/914400, prs.slide_height/914400)
print('layouts:', [(i, L.name) for i, L in enumerate(prs.slide_masters[0].slide_layouts)])


def fill_of(sh):
    try:
        f = sh.fill
        if f.type is None:
            return 'none'
        if str(f.type) == 'MSO_FILL.SOLID (1)' or getattr(f.type, 'name', '') == 'SOLID':
            c = f.fore_color
            try:
                return 'solid %s' % str(c.rgb)
            except Exception:
                return 'solid theme:%s' % c.theme_color
        return str(f.type)
    except Exception as e:
        return 'err:%s' % e


def runfmt(p2):
    out = []
    for r in p2.runs[:2]:
        f = r.font
        col = None
        try:
            col = str(f.color.rgb)
        except Exception:
            col = 'inherit'
        out.append('fs=%s b=%s i=%s font=%s color=%s' % (f.size.pt if f.size else None, f.bold, f.italic, f.name, col))
    return ' | '.join(out)


want = [int(x) for x in sys.argv[2:]]
for n, sl in enumerate(prs.slides, 1):
    if n not in want:
        continue
    print('\n===== SLIDE %d  layout=%s =====' % (n, sl.slide_layout.name))
    for sh in sl.shapes:
        pos = 'x=%.2f y=%.2f w=%.2f h=%.2f' % (sh.left/914400, sh.top/914400, sh.width/914400, sh.height/914400)
        print(' [%s] name=%r %s fill=%s' % (sh.shape_type, sh.name, pos, fill_of(sh)))
        if sh.has_text_frame:
            for pp in sh.text_frame.paragraphs[:3]:
                t = ''.join(r.text for r in pp.runs)
                if t.strip():
                    print('     lvl%d %r  {%s}' % (pp.level, t[:70], runfmt(pp)))
        if sh.has_table:
            tbl = sh.table
            print('     table %dx%d colw=%s rowh=%s' % (len(tbl.rows), len(tbl.columns),
                  [round(c.width/914400, 2) for c in tbl.columns], [round(r.height/914400, 2) for r in tbl.rows]))
            for ri, row in enumerate(tbl.rows):
                cells = []
                for ci, cell in enumerate(row.cells):
                    txt = cell.text[:18]
                    fmt = ''
                    if cell.text_frame.paragraphs:
                        fmt = runfmt(cell.text_frame.paragraphs[0])
                    try:
                        cf = 'solid %s' % str(cell.fill.fore_color.rgb) if str(cell.fill.type).startswith('MSO_FILL.SOLID') else str(cell.fill.type)
                    except Exception:
                        cf = '?'
                    cells.append('%r{%s|%s}' % (txt, cf, fmt))
                print('     row%d %s' % (ri, ' ; '.join(cells)))

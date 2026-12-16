import sys, json
from pptx import Presentation

NS = {'c': 'http://schemas.openxmlformats.org/drawingml/2006/chart'}

def pts(el):
    if el is None:
        return None
    out = []
    for p in el.findall('.//c:pt', NS):
        v = p.find('c:v', NS)
        if v is None or v.text is None:
            out.append(None)
        else:
            try:
                out.append(float(v.text))
            except ValueError:
                out.append(v.text)
    return out

def strs(el):
    if el is None:
        return None
    return [(p.find('c:v', NS).text if p.find('c:v', NS) is not None else None)
            for p in el.findall('.//c:pt', NS)]

def num_cache_pt_count(el):
    if el is None:
        return None
    ptc = el.find('.//c:ptCount', NS)
    return int(ptc.get('val')) if ptc is not None else None

deckfiles = {
    'SHORT': r'C:\Users\emilg\OneDrive\Pictures\ONEDRIVE_BACKUP\MLRC\MCP\mlrc_mpc\MPC_SS_vs_IO_presentation.pptx',
    'LONG':  r'C:\Users\emilg\OneDrive\Pictures\ONEDRIVE_BACKUP\MLRC\MCP\mlrc_mpc\MPC_SS_vs_IO_presentation_detailed.pptx',
}

for tag, path in deckfiles.items():
    prs = Presentation(path)
    for i, slide in enumerate(prs.slides, 1):
        for sh in slide.shapes:
            if not getattr(sh, 'has_chart', False):
                continue
            ch = sh.chart
            try:
                title = ch.chart_title.text_frame.text
            except Exception:
                title = None
            print('=' * 78)
            print(f'{tag} S{i:02d} id={sh.shape_id} type={ch.chart_type} title={title!r}')
            for plot in ch.plots:
                print(f'  plot {plot.__class__.__name__}')
                for ser in plot.series:
                    e = ser._element
                    xv = pts(e.find('c:xVal', NS))
                    yv = pts(e.find('c:val', NS))
                    catv = strs(e.find('c:cat', NS))
                    nY = num_cache_pt_count(e.find('c:val', NS))
                    nX = num_cache_pt_count(e.find('c:xVal', NS)) or num_cache_pt_count(e.find('c:cat', NS))
                    try:
                        nm = ser.name
                    except Exception:
                        nm = '?'
                    if xv is not None and all(isinstance(v, float) for v in xv):
                        xf = [v for v in xv if v is not None]
                        print(f'   series {nm!r}: nY={nY} nX={nX} x[0]={xf[0]} x[-1]={xf[-1]} '
                              f'step={(xf[1]-xf[0]) if len(xf) > 1 else None} xmin={min(xf)} xmax={max(xf)}')
                    else:
                        cvals = catv if catv is not None else xv
                        head = cvals[:6] if cvals else None
                        tail = cvals[-4:] if cvals else None
                        print(f'   series {nm!r}: nY={nY} nX={nX} cats_head={head} cats_tail={tail}')
                    if yv is not None and xv is not None and all(isinstance(v, float) for v in xv + yv):
                        good = [(a, b) for a, b in zip(xv, yv) if a is not None and b is not None]
                        if good:
                            mx = max(good, key=lambda t: t[1]); mn = min(good, key=lambda t: t[1])
                            print(f'      ymin={mn[1]:.6g}@x={mn[0]}  ymax={mx[1]:.6g}@x={mx[0]}  '
                                  f'yfirst={good[0][1]:.6g}@x={good[0][0]}  ylast={good[-1][1]:.6g}@x={good[-1][0]}')
print('=' * 78)
print('done')

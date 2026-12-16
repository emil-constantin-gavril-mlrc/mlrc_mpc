"""Copy the slide-number placeholder from an existing slide onto the two new ones."""
import copy
import sys

from pptx import Presentation
from pptx.util import Emu

PPTX = sys.argv[1]
EMU_IN = 914400.0
prs = Presentation(PPTX)
slides = list(prs.slides)

donor = None
for idx, sl in enumerate(slides):
    for sh in sl.shapes:
        if sh.is_placeholder and sh.placeholder_format.type == 13:
            donor = sh
            print('donor: slide %d shape %r' % (idx + 1, sh.name))
            break
    if donor is not None:
        break

if donor is None:
    print('no slide-number placeholder found anywhere; nothing to do')
    sys.exit(0)

for idx in (4, 5):
    sl = slides[idx]
    have = [s for s in sl.shapes if s.is_placeholder and s.placeholder_format.type == 13]
    if have:
        print('slide %d already has one' % (idx + 1))
        continue
    el = copy.deepcopy(donor._element)
    sl.shapes._spTree.append(el)
    # python-pptx re-reads the shape tree lazily; verify position
    for s in sl.shapes:
        if s.is_placeholder and s.placeholder_format.type == 13:
            print('slide %d: number placeholder at x%.2f y%.2f' % (
                idx + 1, s.left / EMU_IN, s.top / EMU_IN))

prs.save(PPTX)
print('saved %s' % PPTX)

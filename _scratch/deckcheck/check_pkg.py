"""Package-level integrity check on a pptx: duplicate parts, dangling parts, slide order."""
import re
import sys
import zipfile

PPTX = sys.argv[1]
z = zipfile.ZipFile(PPTX)
names = z.namelist()
dups = sorted({n for n in names if names.count(n) > 1})
print('entries=%d  duplicates=%s' % (len(names), dups or 'none'))

slides = sorted((n for n in names if re.fullmatch(r'ppt/slides/slide\d+\.xml', n)),
                key=lambda n: int(re.search(r'(\d+)\.xml', n).group(1)))
print('slide parts (%d): %s' % (len(slides), [s.split('/')[-1] for s in slides]))

pres = z.read('ppt/_rels/presentation.xml.rels').decode('utf-8')
rels = dict(re.findall(r'Id="(rId\d+)"[^>]*Target="([^"]+)"', pres))
order = re.findall(r'<p:sldId[^>]*r:id="(rId\d+)"', z.read('ppt/presentation.xml').decode('utf-8'))
print('presentation sldId count = %d' % len(order))
referenced = set()
for i, rid in enumerate(order):
    tgt = rels.get(rid, '?')
    referenced.add('ppt/' + tgt.lstrip('/').replace('../', ''))
    print('  pos %2d  %-6s -> %s' % (i + 1, rid, tgt))

orphan = [s for s in slides if s not in referenced]
print('orphan slide parts: %s' % (orphan or 'none'))

hits = []
for n in names:
    if n.endswith('.xml'):
        b = z.read(n).decode('utf-8', 'ignore')
        if 'Disturbances' in b:
            hits.append(n)
print('parts containing "Disturbances": %s' % (hits or 'none'))
llm = [n for n in names if n.endswith('.xml') and 'What an LLM was used for' in z.read(n).decode('utf-8', 'ignore')]
print('parts containing the LLM title: %s' % (llm or 'none'))
notes = sorted((n for n in names if re.fullmatch(r'ppt/notesSlides/notesSlide\d+\.xml', n)))
print('notes parts: %d' % len(notes))

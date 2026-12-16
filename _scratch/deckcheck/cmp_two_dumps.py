import difflib, sys, zipfile, hashlib
a, b = sys.argv[1], sys.argv[2]   # dump .txt files (same format)
za, zb = sys.argv[3], sys.argv[4]  # pptx files for part-level compare

def norm(path):
    out = []
    for ln in open(path, encoding='utf-8').read().splitlines():
        s = ln.strip()
        if s:
            out.append(s)
    return out

la, lb = norm(a), norm(b)
d = list(difflib.unified_diff(la, lb, fromfile='hand_edited', tofile='rebuild', lineterm='', n=1))
print('=== TEXT DIFF (hand-edited vs rebuild), normalized whitespace: %d diff lines ===' % len(d))
for x in d:
    print(x)

def parts(p):
    z = zipfile.ZipFile(p)
    return {i.filename: hashlib.md5(z.read(i.filename)).hexdigest() for i in z.infolist()}
pa, pb = parts(za), parts(zb)
onlya = sorted(set(pa) - set(pb)); onlyb = sorted(set(pb) - set(pa))
print('\n=== PACKAGE PARTS ===')
print('only in hand-edited:', onlya)
print('only in rebuild   :', onlyb)
same = [k for k in set(pa) & set(pb) if pa[k] == pb[k]]
print('identical parts: %d ; differing parts: %d' % (len(same), len(set(pa) & set(pb)) - len(same)))
for k in sorted(set(pa) & set(pb) - set(same)):
    print('  differs:', k)
for probe in ('ppt/theme/theme1.xml', 'ppt/slideMasters/slideMaster1.xml', 'ppt/presentation.xml'):
    if probe in pa and probe in pb:
        print(probe, 'identical' if pa[probe] == pb[probe] else 'DIFFERENT')

# shadepack.py IN.json OUT.gz: the recorded shaders (check/rec_shaders.py) in a small file: every line of text is kept once
import sys, json, gzip
R = json.load(open(sys.argv[1])); L = {}; S = {}; T = []; P = []
def sid(t):
    if t not in S: S[t] = len(T); T.append([L.setdefault(x, len(L)) for x in t.split('\n')])
    return S[t]
for v, f, tf in R: P.append([sid(v), sid(f)] + ([tf] if tf else []))
open(sys.argv[2], 'wb').write(gzip.compress(json.dumps({'first': int(sys.argv[3]), 'lines': list(L), 'texts': T, 'progs': P}, separators=(',', ':')).encode(), 9, mtime=0)); print(len(P), 'programs', len(T), 'texts', len(L), 'lines')

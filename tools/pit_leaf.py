# The cockpit's door, taken out of its wall (cutLeaf in cockpit.js), and the plan of the cockpit's floor (deckOf in crew.js).
# Reads fg/pits/<id>.json/.bin, writes fg/pits_cut/<id>.* and game/data/deck-<id>.bin
import json, numpy as np, os, sys
SRC = '/home/claude/fg/pits/'; OUT = '/home/claude/fg/pits_cut/'; G = '/home/claude/fg/game/'; os.makedirs(OUT, exist_ok=True)
LEAF = {'b789': [-0.256, 0.392, -1.18, 0.475, 0.845, 0.88], 'b77w': [-0.36, 0.165, -1.20, 0.63, 1.33, 1.60], 'a388': [-0.325, 0.237, -1.225, 0.505, 1.44, 1.62]}
T = [('f4', 3), ('f4', 3), ('f4', 2), ('u1', 4), ('f4', 1), ('u4', 1)]
def read(m, B): return [np.frombuffer(B, t, count=q[1] // np.dtype(t).itemsize, offset=q[0]).reshape(-1, n) if n > 1 else np.frombuffer(B, t, count=q[1] // np.dtype(t).itemsize, offset=q[0]) for (t, n), q in zip(T, m['at'])]
def clip(Q, V, lim, sg):
    out = []
    for i, a in enumerate(Q):
        b = Q[(i + 1) % len(Q)]; da = (a @ V - lim) * sg; db = (b @ V - lim) * sg
        if da >= 0: out.append(a)
        if da * db < 0: out.append(a + (b - a) * (da / (da - db)))
    return out
def cut_leaf(m, D, L):
    P, N, U, C, S, I = D; T3 = I.reshape(-1, 3); inn = ((P > [L[0], L[2], L[4]]) & (P < [L[1], L[3], L[5]])).all(1); all3 = inn[T3].all(1); X, Y, Z = P[T3, 0], P[T3, 1], P[T3, 2]
    c = np.cross(P[T3[:, 1]] - P[T3[:, 0]], P[T3[:, 2]] - P[T3[:, 0]]); big = np.linalg.norm(c, axis=1)
    plate = ~all3 & (Z.min(1) > L[4] - 0.03) & (abs(c[:, 2]) > big * 0.6) & (X.min(1) < L[1] - 0.03) & (X.max(1) > L[0] + 0.03) & (Y.min(1) < L[3] - 0.03) & (Y.max(1) > L[2] + 0.03)
    new = []
    for t in np.nonzero(plate)[0]:
        W = [np.array(w, float) for w in ((1, 0, 0), (0, 1, 0), (0, 0, 1))]
        for V, lim, sg in ((X[t], L[0] + 0.01, -1), (X[t], L[1] - 0.01, 1), (Y[t], L[2], -1), (Y[t], L[3] - 0.01, 1)):
            q = clip(W, V, lim, sg)
            for i in range(2, len(q)): new.append((t, q[0], q[i - 1], q[i]))
            W = clip(W, V, lim, -sg)
            if len(W) < 3: break
    keep = T3[~all3 & ~plate].ravel(); leaf = T3[all3].ravel(); add = [[], [], [], [], []]
    for t, *w in new:
        for u in w:
            for k, A in enumerate((P, N, U, C, S)): v = sum(u[j] * A[T3[t, j]].astype(float) for j in range(3)); add[k].append(np.round(v) if A.dtype == np.uint8 else v)
    if new:
        n0 = len(P); D2 = [np.concatenate([A, np.array(add[k], A.dtype).reshape((-1,) + A.shape[1:])]) for k, A in enumerate((P, N, U, C, S))]; keep = np.concatenate([keep, np.arange(n0, n0 + len(new) * 3, dtype=np.uint32)])
    else: D2 = [P, N, U, C, S]
    out = [D2 + [keep.astype('u4')], None]
    if len(leaf): u, inv = np.unique(leaf, return_inverse=True); out[1] = [A[u] for A in (P, N, U, C, S)] + [inv.astype('u4')]
    return out, len(new)
def deck(id, L):
    c, x0, z0, nx, nz, fl = 0.05, -1.5, -1.7, 84, 96, -1.18; hit = np.zeros((nz, nx), bool); flo = np.zeros((nz, nx), bool); top = np.full((nz, nx), 9.0)
    for P, I in L:
        T3 = P[I.reshape(-1, 3)].astype(float); hi = T3[:, :, 1].max(1) - fl; lo = T3[:, :, 1].min(1) - fl; e = np.stack([np.linalg.norm(T3[:, a] - T3[:, b], axis=1) for a, b in ((0, 1), (1, 2), (2, 0))], 1).max(1); ok = (hi >= -0.08) & (lo <= 2.1) & (e < 12); T3 = T3[ok]; q = np.clip(np.ceil(e[ok] / 0.045), 1, 90).astype(int)
        for k in np.unique(q):
            t = T3[q == k]; a, b = np.meshgrid(np.arange(k + 1), np.arange(k + 1), indexing='ij'); s = a + b <= k; a = a[s] / k; b = b[s] / k; w = np.stack([1 - a - b, a, b], 1); p = np.einsum('sk,tkc->tsc', w, t).reshape(-1, 3); X = np.floor((p[:, 0] - x0) / c).astype(int); Z = np.floor((p[:, 2] - z0) / c).astype(int); h = p[:, 1] - fl; g = (X >= 0) & (Z >= 0) & (X < nx) & (Z < nz); X, Z, h = X[g], Z[g], h[g]
            f = (h > -0.08) & (h < 0.08); flo[Z[f], X[f]] = True; f = (h > 0.28) & (h < 1.30); hit[Z[f], X[f]] = True; f = h >= 1.30; np.minimum.at(top, (Z[f], X[f]), h[f])
    out = np.zeros((nz, nx, 2), 'u1'); out[..., 0] = flo + hit * 2; out[..., 1] = np.clip(np.round(top / 0.02), 0, 255); open(G + f'data/deck-{id}.bin', 'wb').write(out.tobytes())
    for r in range(0, nz, 3): print(''.join('#' if hit[r, i] else '.' if flo[r, i] else ' ' for i in range(0, nx, 1)))
for id in sys.argv[1:]:
    H = json.load(open(SRC + id + '.json')); B = open(SRC + id + '.bin', 'rb').read(); M = []; blob = bytearray(); walk = []; lv = 0; at = {p['name']: np.array(p.get('p', [0, 0, 0]), float) for p in H['parts']}
    for m in H['meshes']:
        D = read(m, B)
        if id in LEAF:
            (a, b), n = cut_leaf(m, D, LEAF[id]); M.append((dict(m), a))
            if b: M.append((dict(m, part='leaf', sw=False, n=len(b[0]), i=len(b[5])), b)); lv += len(b[5]) // 3; print(id, m['part'], m['mat'], 'leaf', len(b[5]) // 3, 'cut plates', n)
        else: M.append((dict(m), D))
    M.sort(key=lambda q: q[0]['part'] == 'leaf')      # the door last, so the others keep their numbers
    for m, D in M:
        m['at'] = []; m['n'] = len(D[0]); m['i'] = len(D[5])
        for A in D: b = np.ascontiguousarray(A).tobytes(); m['at'].append([len(blob), len(b)]); blob += b
        if m['part'] != 'leaf': walk.append((D[0] + (at.get(m['part'], 0) if m['part'] != 'sw' else 0), D[5]))
    H['meshes'] = [m for m, _ in M]; json.dump(H, open(OUT + id + '.json', 'w')); open(OUT + id + '.bin', 'wb').write(blob); deck(id, walk)
    if id in LEAF:
        J = json.load(open(G + f'pits/{id}.json')); J['meshes'] = [q for q in J['meshes'] if q['part'] != 'leaf']; assert len(J['meshes']) == len([m for m in H['meshes'] if m['part'] != 'leaf']); n0 = len(J['meshes']); J['meshes'] += [{'part': 'leaf', 'mat': m['mat'], 'sw': False, 'node': f'p{n0 + k}'} for k, m in enumerate([m for m in H['meshes'] if m['part'] == 'leaf'])]; J['leaf'] = [LEAF[id][0] + 0.017, 0, LEAF[id][4] + 0.02]; json.dump(J, open(G + f'pits/{id}.json', 'w'), separators=(',', ':'))

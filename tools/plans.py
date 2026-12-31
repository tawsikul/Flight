#!/usr/bin/env python3
# What stands in a walker's way, worked out once from the real shapes (plan() in the browser game's crew.js does this while you play):
# every 12, 22 or 25 cm square where something is between knee and head height. One file per plane (measured on the plane, standing
# on its wheels) and one for the buildings of the island (measured on the ground).
import json, struct, sys, os, numpy as np
G = '/home/claude/fg/game/'
def glb(path):
    f = open(path, 'rb'); f.read(12); n, _ = struct.unpack('<II', f.read(8)); J = json.loads(f.read(n)); m, _ = struct.unpack('<II', f.read(8)); B = f.read(m)
    def acc(i):
        a = J['accessors'][i]; v = J['bufferViews'][a['bufferView']]; ty = {5126: np.float32, 5125: np.uint32, 5123: np.uint16, 5121: np.uint8}[a['componentType']]; c = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}[a['type']]
        return np.frombuffer(B, ty, a['count'] * c, v.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, c)
    at = [None] * len(J['nodes'])
    def walk(i, o):
        nd = J['nodes'][i]; p = o + np.array(nd.get('translation', [0, 0, 0]), float); at[i] = p
        for c in nd.get('children', []): walk(c, p)
    for r in J['scenes'][0]['nodes']: walk(r, np.zeros(3))
    out = []
    for i, nd in enumerate(J['nodes']):
        if 'mesh' not in nd: continue
        pr = J['meshes'][nd['mesh']]['primitives'][0]; out.append((nd['name'], acc(pr['attributes']['POSITION']).astype(np.float64) + at[i], acc(pr['indices'])[:, 0].astype(np.int64).reshape(-1, 3)))
    return out
def points(P, T, cell):
    """sample every triangle so no square it covers is missed: [x, y, z] points"""
    A = P[T[:, 0]]; B = P[T[:, 1]]; C = P[T[:, 2]]; size = np.maximum(np.ptp(np.stack([A, B, C]), axis=0).max(1), 1e-9); q = np.clip(np.ceil(size / (cell * 0.9)), 1, 90).astype(int); out = []
    for k in np.unique(q):
        m = q == k; a = A[m]; b = B[m]; c = C[m]; I, Jx = np.meshgrid(np.arange(k + 1), np.arange(k + 1), indexing='ij'); ok = I + Jx <= k; u = (I[ok] / k)[None, :, None]; v = (Jx[ok] / k)[None, :, None]
        out.append((a[:, None, :] * (1 - u - v) + b[:, None, :] * u + c[:, None, :] * v).reshape(-1, 3))
    return np.concatenate(out) if out else np.zeros((0, 3))
def save(path, x0, z0, nx, nz, cell, hit):
    import zlib; b = struct.pack("<ffIIf", x0, z0, nx, nz, cell) + np.packbits(hit.reshape(-1), bitorder="little").tobytes(); open(path, "wb").write(struct.pack("<I", len(b)) + zlib.compress(b, 9))
def plane(id, P):
    R = max(P['span'], P['length']) / 2 + 3; cell = 0.22 if R > 20 else 0.12; n = int(np.ceil(2 * R / cell)); hit = np.zeros((n, n), bool); W = P['wheels']
    w = np.array([[q['r'][0], q['r'][1] + q.get('rest', 0.0), q['r'][2]] for q in W[:3]])
    nrm = np.cross(w[1] - w[0], w[2] - w[0]); nrm = nrm / np.linalg.norm(nrm); nrm = -nrm if nrm[1] < 0 else nrm      # the ground under the standing plane, through its three wheels
    for name, V, T in glb(G + 'planes/' + id + '.glb'):
        if name.startswith('whl'): continue
        S = points(V, T, cell); h = (S - w[0]) @ nrm; S = S[(h > 0.32) & (h < 1.64)]; i = np.floor((S[:, 0] + R) / cell).astype(int); k = np.floor((S[:, 2] + R) / cell).astype(int); ok = (i >= 0) & (k >= 0) & (i < n) & (k < n); hit[k[ok], i[ok]] = True
    save(G + 'data/plan-' + id + '.bin', -R, -R, n, n, cell, hit); return n, int(hit.sum())
def town():
    side = {p['node']: p for p in json.load(open(G + 'models/port.json'))['pieces']}; cell = 0.25; ports = [(0.0, 0.0, 14.0), (9500.0, -9500.0, 320.0)]; cells = {}
    for name, V, T in glb(G + 'models/port.glb'):
        s = side[name]
        if s.get('tr') and s.get('op', 1) < 0.99: continue      # glass you see through does not stop you (the browser game skips it too)
        S = points(V, T, cell); d0 = np.hypot(S[:, 0] - ports[0][0], S[:, 2] - ports[0][1]); d1 = np.hypot(S[:, 0] - ports[1][0], S[:, 2] - ports[1][1]); which = (d1 < d0).astype(int)
        for a in (0, 1):
            Q = S[which == a]; h = Q[:, 1] - ports[a][2]; Q = Q[(h > 0.32) & (h < 1.64)]
            if len(Q): cells.setdefault(a, []).append(np.unique(np.floor(Q[:, [0, 2]] / cell).astype(np.int64), axis=0))
    out = []
    for a, L in cells.items():
        C = np.unique(np.concatenate(L), axis=0); i0, k0 = C.min(0); i1, k1 = C.max(0); nx = int(i1 - i0 + 1); nz = int(k1 - k0 + 1); hit = np.zeros((nz, nx), bool); hit[C[:, 1] - k0, C[:, 0] - i0] = True
        save(G + 'data/town-%d.bin' % a, i0 * cell, k0 * cell, nx, nz, cell, hit); out.append((a, nx, nz, int(hit.sum()), os.path.getsize(G + 'data/town-%d.bin' % a)))
    return out
if __name__ == '__main__':
    PL = json.load(open(G + 'data/planes.json'))
    for id in (sys.argv[1:] or [k for k in PL if os.path.exists(G + 'planes/' + k + '.glb')]):
        if id == 'town': print('town', town()); continue
        print(id, plane(id, PL[id]))

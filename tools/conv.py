#!/usr/bin/env python3
# Turns the browser game's plane files (m/<id>.json: numbers squeezed and stored as steps) into ordinary .glb files for Godot,
# with every moving part as its own node, plus a small sheet (<id>.json) that says how the parts move.
import json, base64, gzip, struct, sys, os, numpy as np
SRC = '/home/claude/flightsim/m/'; OUT = os.environ.get('OUT', '/home/claude/fg/game/planes/')
POLISH = {'a388','a359','b77w','c172','f16','f22','f35','sr71','conc','mig29','su35','a225','b789'}

def unpack(j):
    z = np.frombuffer(gzip.decompress(base64.b64decode(j['gz'])), np.uint8); H = j['head']; out = {}; r = 0
    def back(T, n, c):
        nonlocal r
        B = np.dtype(T).itemsize; a = np.zeros((n, c), T)
        for k in range(c):
            v = z[r:r + n].astype(np.int64)
            if B > 1: v |= z[r + n:r + 2 * n].astype(np.int64) << 8
            if B > 2: v |= (z[r + 2 * n:r + 3 * n].astype(np.int64) << 16) | (z[r + 3 * n:r + 4 * n].astype(np.int64) << 24)
            v = v.astype(np.int32)                                    # the game adds them up as 32-bit whole numbers
            a[:, k] = np.cumsum(v.astype(np.int64)).astype(np.int32).astype(T)
            r += n * B
        return a
    for i, m in enumerate(H['meshes']):
        n = m['n']; out[i] = dict(p=back(np.uint16, n, 4), nn=back(np.int8, n, 4), uv=back(np.uint16, n, 2), c=back(np.uint8, n, 4), ix=back(np.uint16 if n < 65536 else np.uint32, m['i'], 1)[:, 0].astype(np.uint32))
    assert r == len(z), (r, len(z))
    return out

def wind(p, o, ix):      # corners going round the wrong way: turn them to match the stored directions
    t = ix.reshape(-1, 3).copy(); P = p[:, :3].astype(np.float64); O = o[:, :3].astype(np.float64)
    f = np.cross(P[t[:, 1]] - P[t[:, 0]], P[t[:, 2]] - P[t[:, 0]]); s = O[t[:, 0]] + O[t[:, 1]] + O[t[:, 2]]
    bad = (f * s).sum(1) < 0; t[bad, 1], t[bad, 2] = t[bad, 2].copy(), t[bad, 1].copy(); return t.reshape(-1)

def polish(p, o, ix):    # smooth directions worked out again from the shape; real edges stay sharp
    n = len(p); P = p[:, :3].astype(np.float64); key = p[:, 0].astype(np.int64) * 4294967296 + p[:, 1].astype(np.int64) * 65536 + p[:, 2].astype(np.int64)
    _, at = np.unique(key, return_inverse=True); c = at.max() + 1; t = ix.reshape(-1, 3)
    F = np.cross(P[t[:, 1]] - P[t[:, 0]], P[t[:, 2]] - P[t[:, 0]]); Fl = np.linalg.norm(F, axis=1); Fl[Fl == 0] = 1
    cg = at[ix]; cf = np.repeat(np.arange(len(t)), 3); order = np.argsort(cg, kind='stable'); cf = cf[order]; first = np.zeros(c + 1, np.int64); np.add.at(first, cg + 1, 1); first = np.cumsum(first)
    cnt = first[at + 1] - first[at]; vi = np.repeat(np.arange(n), cnt); off = np.arange(cnt.sum()) - np.repeat(np.cumsum(cnt) - cnt, cnt); fa = cf[np.repeat(first[at], cnt) + off]
    S = np.maximum(o[:, :3].astype(np.float64) / 127, -1); d = (F[fa] * S[vi]).sum(1) / Fl[fa]; w = np.where(d > 0.86, 1.0, np.where(d < -0.86, -1.0, 0.0))
    A = np.zeros((n, 3)); np.add.at(A, vi, F[fa] * w[:, None]); l = np.linalg.norm(A, axis=1); ok = l > 0; An = np.where(ok[:, None], A / np.where(l == 0, 1, l)[:, None], S); ok &= (An * S).sum(1) > 0.985
    N = np.where(ok[:, None], An, S); ln = np.linalg.norm(N, axis=1); ln[ln == 0] = 1; return (N / ln[:, None]).astype(np.float32)

def glb(path, nodes, meshes, mats):
    bin_ = bytearray(); views = []; acc = []
    def add(a, target=None, minmax=False):
        nonlocal bin_
        while len(bin_) % 4: bin_ += b'\0'
        b = a.tobytes(); v = dict(buffer=0, byteOffset=len(bin_), byteLength=len(b));
        if target: v['target'] = target
        views.append(v); bin_ += b
        ct = {np.dtype(np.float32): 5126, np.dtype(np.uint32): 5125, np.dtype(np.uint16): 5123, np.dtype(np.uint8): 5121}[a.dtype]
        ty = 'SCALAR' if a.ndim == 1 else {2: 'VEC2', 3: 'VEC3', 4: 'VEC4'}[a.shape[1]]
        e = dict(bufferView=len(views) - 1, componentType=ct, count=len(a), type=ty)
        if ct == 5121 and ty == 'VEC4': e['normalized'] = True
        if minmax: e['min'] = a.min(0).tolist(); e['max'] = a.max(0).tolist()
        acc.append(e); return len(acc) - 1
    gm = []
    for m in meshes:
        at = dict(POSITION=add(m['pos'], 34962, True), NORMAL=add(m['nrm'], 34962), TEXCOORD_0=add(m['uv'], 34962), COLOR_0=add(m['col'], 34962))
        gm.append(dict(name=m['name'], primitives=[dict(attributes=at, indices=add(m['ix'], 34963), material=m['mat'])]))
    J = dict(asset=dict(version='2.0', generator='flight conv'), scene=0, scenes=[dict(nodes=[i for i, n in enumerate(nodes) if n.get('root')])], nodes=[{k: v for k, v in n.items() if k != 'root'} for n in nodes], meshes=gm, materials=[dict(name=k, doubleSided=True, pbrMetallicRoughness=dict(baseColorFactor=[1, 1, 1, 1], metallicFactor=0, roughnessFactor=0.6)) for k in mats], accessors=acc, bufferViews=views, buffers=[dict(byteLength=len(bin_))])
    js = json.dumps(J, separators=(',', ':')).encode();
    while len(js) % 4: js += b' '
    while len(bin_) % 4: bin_ += b'\0'
    open(path, 'wb').write(struct.pack('<III', 0x46546C67, 2, 28 + len(js) + len(bin_)) + struct.pack('<II', len(js), 0x4E4F534A) + js + struct.pack('<II', len(bin_), 0x004E4942) + bytes(bin_))

# Fighters whose main legs come as one piece with their wheel doors: the doors hinge on the body, so they must not ride up and down
# with the wheel. The leg is cut loose as its own part (lowL, lowR); the doors (told by their paint) stay on gearL, gearR.
DOORS = {'f22': ('gearpaint', 't_bottom', 't_bays'), 'f16': ('skin',)}
def pieces(P, T):
    """which connected piece every triangle belongs to (corners closer than 2 mm are one corner)"""
    _, inv = np.unique(np.round(P / 0.002).astype(np.int64), axis=0, return_inverse=True); inv = inv.reshape(-1); par = np.arange(inv.max() + 1)
    def find(a):
        while par[a] != a: par[a] = par[par[a]]; a = par[a]
        return a
    for t in inv[T]:
        a, b, c = find(t[0]), find(t[1]), find(t[2]); par[b] = a; par[c] = a
    return np.array([find(v) for v in inv[T[:, 0]]])
def loose_legs(id, H, D):
    """gives {mesh number: which triangles belong to the leg} and adds the new parts"""
    if id not in DOORS or any(p['name'] == 'lowL' for p in H['parts']): return {}
    out = {}
    for side in 'LR':
        g = next(p for p in H['parts'] if p['name'] == 'gear' + side); H['parts'].insert(H['parts'].index(g) + 1, dict(name='low' + side, p=list(g['p']), parent='gear' + side, a=g.get('a', [1, 0, 0])))
        for p in H['parts']:
            if p['name'] == 'wheel' + side: p['parent'] = 'low' + side
        ms = [i for i, m in enumerate(H['meshes']) if m['part'] == 'gear' + side]; P = []; T = []; own = []; off = 0
        for i in ms:
            m = H['meshes'][i]; d = D[i]; pos = d['p'][:, :3].astype(np.float64) / 65535 * m['s'] + np.array(m['mn']); n = len(d['ix']) // 3; P.append(pos); T.append(d['ix'].reshape(-1, 3).astype(np.int64) + off); own += [i] * n; off += len(pos)
        P = np.concatenate(P); T = np.concatenate(T); own = np.array(own); comp = pieces(P, T); door = np.zeros(len(T), bool)
        for c in np.unique(comp):
            k = comp == c; mats = {H['meshes'][i]['mat'] for i in np.unique(own[k])}; cx = abs(P[np.unique(T[k])][:, 0].mean())
            if mats & set(DOORS[id]) or (id == 'f22' and cx > 2.05 and 'rubber' not in mats): door[k] = True      # painted like the skin, or the hinges out at the door
        for i in ms: out[i] = ~door[own == i]
    return out

def convert(id):
    j = json.load(open(SRC + id + '.json')); H = j['head']; D = unpack(j); at = {'body': [0, 0, 0]}; parts = H['parts']; legs = loose_legs(id, H, D)
    for p in parts: at[p['name']] = p['p']
    nodes = []; idx = {}
    for p in parts:
        q = at[p['parent']] if p.get('parent') else [0, 0, 0]; idx[p['name']] = len(nodes); nodes.append(dict(name=p['name'], translation=[p['p'][k] - q[k] for k in range(3)], children=[]))
    for p in parts:
        if p.get('parent'): nodes[idx[p['parent']]]['children'].append(idx[p['name']])
        else: nodes[idx[p['name']]]['root'] = True
    matn = list(H['mats'].keys()); meshes = []; sheet = []; tris = 0; todo = []
    for i, m in enumerate(H['meshes']):
        if i in legs:
            leg = legs[i]; full = D[i]['ix'].reshape(-1, 3)
            for part, keep in ((m['part'], ~leg), ('low' + m['part'][-1], leg)):
                if keep.any(): todo.append((i, dict(m, part=part), full[keep].reshape(-1)))
        else: todo.append((i, m, D[i]['ix']))
    for n_, (i, m, ix0) in enumerate(todo):
        d = dict(D[i]); d['ix'] = ix0; ix = d['ix']
        if id.split('-')[0] in POLISH: ix = wind(d['p'], d['nn'], ix)
        nrm = polish(d['p'], d['nn'], ix) if id in POLISH else np.maximum(d['nn'][:, :3].astype(np.float32) / 127, -1)
        ln = np.linalg.norm(nrm, axis=1); ln[ln == 0] = 1; nrm = (nrm / ln[:, None]).astype(np.float32)
        a = at.get(m['part'], [0, 0, 0]) if not m['part'].startswith('whl') else [0, 0, 0]
        wheel = m['part'].startswith('whl')
        pos = d['p'][:, :3].astype(np.float64) / 65535 * m['s'] + (np.array(m['mn']) - np.array(a) if not wheel else 0)      # wheels stay in their own small box: they are drawn once per place
        uv = np.stack([m['u'][0] + d['uv'][:, 0] / 65535 * m['u'][1], 1 - (m['u'][2] + d['uv'][:, 1] / 65535 * m['u'][3])], 1).astype(np.float32)
        name = f"{m['part']}__{m['mat']}__{n_}"; meshes.append(dict(name=name, pos=pos.astype(np.float32), nrm=nrm, uv=uv, col=d['c'].copy(), ix=ix.astype(np.uint32), mat=matn.index(m['mat'])))
        node = dict(name=name, mesh=len(meshes) - 1); nodes.append(node)
        if m['part'] in idx and not wheel: nodes[idx[m['part']]]['children'].append(len(nodes) - 1)
        else: node['root'] = True
        sheet.append(dict(node=name, part=m['part'], mat=m['mat'], glass=H['mats'][m['mat']].get('glass', 0), mn=m['mn'], s=m['s'], w=d['p'][:, 3].max() > 0)); tris += len(ix) // 3
    for n in nodes:
        if 'children' in n and not n['children']: del n['children']
    glb(OUT + id + '.glb', nodes, meshes, matn)
    json.dump(dict(parts=parts, rigs=H.get('rigs', []), wheels=H.get('wheels', []), mats=H['mats'], meshes=[{k: (bool(v) if k == 'w' else v) for k, v in s.items()} for s in sheet]), open(OUT + id + '.json', 'w'), separators=(',', ':'))
    return tris, len(meshes), sorted({v[k] for v in H['mats'].values() for k in ('map', 'nrm', 'orm') if k in v})

if __name__ == '__main__':
    tex = set()
    for id in sys.argv[1:]:
        t, n, x = convert(id); tex |= set(x); print(id, t, 'triangles', n, 'pieces', os.path.getsize(OUT + id + '.glb') >> 10, 'kB')
    json.dump(sorted(tex), open('/home/claude/fg/tools/tex.json', 'w'))

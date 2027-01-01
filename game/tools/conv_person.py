#!/usr/bin/env python3
# Turns the browser game's people (m/man-<outfit>.json: a body with a skeleton) into .glb files with bones for Godot,
# plus a small sheet (<id>.json) with what the walking code needs: where every joint sits, the palms and the finger ends.
import json, base64, gzip, struct, sys, os, numpy as np
SRC = os.environ.get('SRC', '/home/claude/flightsim/m/'); OUT = os.environ.get('OUT', '/home/claude/fg/game/people/')
def convert(id):
    j = json.load(open(SRC + id + '.json')); H = j['head']; b = gzip.decompress(base64.b64decode(j['gz'])); bones = H['bones']; idx = {q['name']: i for i, q in enumerate(bones)}
    nodes = []
    for q in bones:
        p = bones[idx[q['parent']]]['p'] if q.get('parent') else [0, 0, 0]; nodes.append(dict(name=q['name'], translation=[q['p'][k] - p[k] for k in range(3)]))
    for i, q in enumerate(bones):
        if q.get('parent'): nodes[idx[q['parent']]].setdefault('children', []).append(i)
    roots = [i for i, q in enumerate(bones) if not q.get('parent')]
    bin_ = bytearray(); views = []; acc = []
    def add(a, target=None, minmax=False, norm=False):
        nonlocal bin_
        while len(bin_) % 4: bin_ += b'\0'
        d = a.tobytes(); v = dict(buffer=0, byteOffset=len(bin_), byteLength=len(d))
        if target: v['target'] = target
        views.append(v); bin_ += d
        ct = {np.dtype(np.float32): 5126, np.dtype(np.uint32): 5125, np.dtype(np.uint16): 5123, np.dtype(np.uint8): 5121}[a.dtype]; ty = 'SCALAR' if a.ndim == 1 else {2: 'VEC2', 3: 'VEC3', 4: 'VEC4', 16: 'MAT4'}[a.shape[1]]
        e = dict(bufferView=len(views) - 1, componentType=ct, count=len(a), type=ty)
        if norm: e['normalized'] = True
        if minmax: e['min'] = a.min(0).tolist(); e['max'] = a.max(0).tolist()
        acc.append(e); return len(acc) - 1
    inv = np.zeros((len(bones), 16), np.float32)
    for i, q in enumerate(bones): m = np.eye(4, dtype=np.float32); m[3, :3] = [-q['p'][0], -q['p'][1], -q['p'][2]]; inv[i] = m.reshape(-1)      # column-major: the move sits in the last column
    matn = list(H['mats'].keys()); gm = []; tris = 0
    for m in H['meshes']:
        n = m['n']; p = np.frombuffer(b, np.uint16, n * 4, m['p']).reshape(-1, 4); pos = (p[:, :3].astype(np.float64) / 65535 * m['s'] + np.array(m['mn'])).astype(np.float32)
        nn = np.frombuffer(b, np.int8, n * 4, m['nn']).reshape(-1, 4)[:, :3].astype(np.float32) / 127; ln = np.linalg.norm(nn, axis=1); ln[ln == 0] = 1; nn = (nn / ln[:, None]).astype(np.float32)
        uv = np.frombuffer(b, np.uint16, n * 2, m['uv']).reshape(-1, 2).astype(np.float64) / 65535; uv = np.stack([m['u'][0] + uv[:, 0] * m['u'][1], 1 - (m['u'][2] + uv[:, 1] * m['u'][3])], 1).astype(np.float32)
        jt = np.frombuffer(b, np.uint8, n * 4, m['j']).reshape(-1, 4).copy(); w = np.frombuffer(b, np.uint8, n * 4, m['w']).reshape(-1, 4).astype(np.float32); sw = w.sum(1); sw[sw == 0] = 1; w = (w / sw[:, None]).astype(np.float32); jt[w == 0] = 0
        ix = np.frombuffer(b, np.uint16, m['i'], m['ix']).astype(np.uint32)
        at = dict(POSITION=add(pos, 34962, True), NORMAL=add(nn, 34962), TEXCOORD_0=add(uv, 34962), JOINTS_0=add(jt, 34962), WEIGHTS_0=add(w, 34962))
        gm.append(dict(name=m['tag'] + '__' + m['mat'], primitives=[dict(attributes=at, indices=add(ix, 34963), material=matn.index(m['mat']))])); tris += len(ix) // 3
    for i, g in enumerate(gm): nodes.append(dict(name=g['name'], mesh=i, skin=0))
    J = dict(asset=dict(version='2.0', generator='flight conv'), scene=0, scenes=[dict(nodes=roots + list(range(len(bones), len(nodes))))], nodes=nodes, meshes=gm, skins=[dict(joints=list(range(len(bones))), inverseBindMatrices=add(inv), skeleton=roots[0])],
             materials=[dict(name=k, doubleSided=True, pbrMetallicRoughness=dict(baseColorFactor=[1, 1, 1, 1], metallicFactor=0, roughnessFactor=H['mats'][k].get('rough', 0.7))) for k in matn], buffers=[dict(byteLength=0)], bufferViews=views, accessors=acc)
    while len(bin_) % 4: bin_ += b'\0'
    J['buffers'][0]['byteLength'] = len(bin_); js = json.dumps(J, separators=(',', ':')).encode()
    while len(js) % 4: js += b' '
    os.makedirs(OUT, exist_ok=True); open(OUT + id + '.glb', 'wb').write(struct.pack('<III', 0x46546C67, 2, 28 + len(js) + len(bin_)) + struct.pack('<II', len(js), 0x4E4F534A) + js + struct.pack('<II', len(bin_), 0x004E4942) + bytes(bin_))
    json.dump(dict(bones=bones, palm=H['palm'], ends=H['ends'], mats=H['mats'], size=H.get('size'), meshes=[dict(tag=m['tag'], mat=m['mat']) for m in H['meshes']]), open(OUT + id + '.json', 'w'), separators=(',', ':'))
    return tris, sorted({v[k] for v in H['mats'].values() for k in ('map', 'nrm') if k in v})
if __name__ == '__main__':
    tex = set()
    for id in sys.argv[1:]:
        t, x = convert(id); tex |= set(x); print(id, t, 'triangles', os.path.getsize(OUT + id + '.glb') >> 10, 'kB')
    print(sorted(tex))

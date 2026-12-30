#!/usr/bin/env python3
# The buildings taken out of the browser game (check/bake.py) -> one GLB for Godot, a list of what each piece is made of, and its pictures.
# A big building comes as several pieces: by place, and small parts apart so they can be left out from far away (as the browser game does).
import json, struct, sys, os
import numpy as np
from PIL import Image
SRC, OUT = sys.argv[1], sys.argv[2]
L = json.load(open(SRC + '/port.json')); B = open(SRC + '/port.bin', 'rb').read()
def get(e, k, t=np.float32, w=1):
    o, n = e[k]; a = np.frombuffer(B, dtype=t, count=n // np.dtype(t).itemsize, offset=o)
    return a.reshape(-1, w) if w > 1 else a
buf = bytearray(); views = []; accs = []; meshes = []; nodes = []; side = []
def add(a, kind, comp, target, minmax=False):
    while len(buf) % 4: buf.append(0)
    raw = np.ascontiguousarray(a).tobytes(); views.append({'buffer': 0, 'byteOffset': len(buf), 'byteLength': len(raw), 'target': target}); buf.extend(raw)
    acc = {'bufferView': len(views) - 1, 'componentType': comp, 'count': len(a), 'type': kind}
    if minmax: acc['min'] = [float(x) for x in a.min(axis=0)]; acc['max'] = [float(x) for x in a.max(axis=0)]
    accs.append(acc); return len(accs) - 1
pics = {}; skipped = 0
for old in os.listdir(OUT + '/tex'):
    if old.startswith('port-'): os.remove(OUT + '/tex/' + old)
for i, e in enumerate(L):
    m = e['mat']
    if e['tag'] == 'lamp' and m['basic']: skipped += 1; continue      # the glow of the lamps after dark: needs the night first
    P = get(e, 'P', w=3); N = get(e, 'N', w=3); C = get(e, 'C', w=4); I = get(e, 'I', np.uint32); U = get(e, 'U', w=2).copy() if e['U'][1] else None; R = get(e, 'R', w=2) if e['R'][1] else None
    if U is not None and m['flipY']: U[:, 1] = 1.0 - U[:, 1]
    pic = ''
    if m['map'] >= 0:
        if m['map'] not in pics:
            im = Image.open(f"{SRC}/pic{m['map']}.png"); name = 'port-%d.webp' % m['map']; im.save(OUT + '/tex/' + name, lossless=im.width * im.height < 70000, quality=90); pics[m['map']] = name
        pic = pics[m['map']]
    for k, (start, count, far) in enumerate(e['ranges']):
        idx = I[start:start + count]
        if len(idx) < 3: continue
        used, inv = np.unique(idx, return_inverse=True); at = {'POSITION': add(P[used], 'VEC3', 5126, 34962, True), 'NORMAL': add(N[used], 'VEC3', 5126, 34962), 'COLOR_0': add(C[used], 'VEC4', 5126, 34962)}
        if U is not None: at['TEXCOORD_0'] = add(U[used], 'VEC2', 5126, 34962)
        if R is not None:
            if U is None: at['TEXCOORD_0'] = add(np.zeros((len(used), 2), np.float32), 'VEC2', 5126, 34962)
            at['TEXCOORD_1'] = add(R[used], 'VEC2', 5126, 34962)
        name = 'p%d_%d' % (i, k); meshes.append({'primitives': [{'attributes': at, 'indices': add(inv.astype(np.uint32), 'SCALAR', 5125, 34963)}]}); nodes.append({'name': name, 'mesh': len(meshes) - 1})
        side.append({'node': name, 'tag': e['tag'], 'solid': R is not None, 'basic': m['basic'], 'kd': m['kd'], 'far': far, 'map': pic, 'color': [round(x, 4) for x in m['color']], 'rough': m['rough'], 'metal': m['metal'], 'tr': m['tr'], 'op': m['op'], 'cut': m['cut'], 'vc': m['vc'], 'two': m['side'] == 2, 'cast': m['cast']})
g = {'asset': {'version': '2.0'}, 'scene': 0, 'scenes': [{'nodes': list(range(len(nodes)))}], 'nodes': nodes, 'meshes': meshes, 'accessors': accs, 'bufferViews': views, 'buffers': [{'byteLength': len(buf)}]}
js = json.dumps(g, separators=(',', ':')).encode(); js += b' ' * (-len(js) % 4); buf += b'\0' * (-len(buf) % 4)
with open(OUT + '/port.glb', 'wb') as f:
    f.write(struct.pack('<III', 0x46546C67, 2, 28 + len(js) + len(buf))); f.write(struct.pack('<II', len(js), 0x4E4F534A)); f.write(js); f.write(struct.pack('<II', len(buf), 0x004E4942)); f.write(buf)
json.dump({'pieces': side}, open(OUT + '/port.json', 'w')); print(len(side), 'pieces', len(pics), 'pictures', os.path.getsize(OUT + '/port.glb') // 1024, 'kB; left out:', skipped)

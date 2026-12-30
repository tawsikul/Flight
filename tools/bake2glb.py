#!/usr/bin/env python3
# The buildings taken out of the browser game (check/bake.py) -> one GLB for Godot, a list of what each piece is made of, and its pictures.
import json, struct, sys, os
from PIL import Image
SRC, OUT = sys.argv[1], sys.argv[2]
L = json.load(open(SRC + '/port.json')); B = open(SRC + '/port.bin', 'rb').read()
import array
def get(e, k, t='f'):
    o, n = e[k]; a = array.array(t); a.frombytes(B[o:o + n]); return a
buf = bytearray(); views = []; accs = []; meshes = []; nodes = []; side = []
def add(a, kind, comp, target=None, minmax=False):
    while len(buf) % 4: buf.append(0)
    raw = a.tobytes(); v = {'buffer': 0, 'byteOffset': len(buf), 'byteLength': len(raw)}
    if target: v['target'] = target
    views.append(v); buf.extend(raw); n = {'VEC3': 3, 'VEC2': 2, 'VEC4': 4, 'SCALAR': 1}[kind]
    acc = {'bufferView': len(views) - 1, 'componentType': comp, 'count': len(a) // n, 'type': kind}
    if minmax: acc['min'] = [min(a[i::3]) for i in range(3)]; acc['max'] = [max(a[i::3]) for i in range(3)]
    accs.append(acc); return len(accs) - 1
pics = {}
for i, e in enumerate(L):
    m = e['mat']; P = get(e, 'P'); N = get(e, 'N'); C = get(e, 'C'); I = get(e, 'I', 'I'); at = {'POSITION': add(P, 'VEC3', 5126, 34962, True), 'NORMAL': add(N, 'VEC3', 5126, 34962), 'COLOR_0': add(C, 'VEC4', 5126, 34962)}
    if e['U'][1]:
        U = get(e, 'U')
        if m['flipY']:
            for k in range(1, len(U), 2): U[k] = 1.0 - U[k]
        at['TEXCOORD_0'] = add(U, 'VEC2', 5126, 34962)
    if e['R'][1]:
        if 'TEXCOORD_0' not in at: at['TEXCOORD_0'] = add(array.array('f', [0.0] * (e['n'] * 2)), 'VEC2', 5126, 34962)
        at['TEXCOORD_1'] = add(get(e, 'R'), 'VEC2', 5126, 34962)
    meshes.append({'primitives': [{'attributes': at, 'indices': add(I, 'SCALAR', 5125, 34963)}]}); nodes.append({'name': 'p%d' % i, 'mesh': i})
    pic = ''
    if m['map'] >= 0:
        if m['map'] not in pics:
            im = Image.open(f"{SRC}/pic{m['map']}.png"); name = 'port-%d.webp' % m['map']; os.makedirs(OUT + '/tex', exist_ok=True); im.save(OUT + '/tex/' + name, lossless=im.width * im.height < 70000, quality=90); pics[m['map']] = name
        pic = pics[m['map']]
    side.append({'node': 'p%d' % i, 'tag': e['tag'], 'solid': bool(e['R'][1]), 'map': pic, 'color': [round(x, 4) for x in m['color']], 'rough': m['rough'], 'metal': m['metal'], 'tr': m['tr'], 'op': m['op'], 'cut': m['cut'], 'vc': m['vc'], 'two': m['side'] == 2, 'emit': [round(x, 3) for x in m['emit']], 'cast': m['cast']})
g = {'asset': {'version': '2.0'}, 'scene': 0, 'scenes': [{'nodes': list(range(len(nodes)))}], 'nodes': nodes, 'meshes': meshes, 'accessors': accs, 'bufferViews': views, 'buffers': [{'byteLength': len(buf)}]}
js = json.dumps(g, separators=(',', ':')).encode(); js += b' ' * (-len(js) % 4); buf += b'\0' * (-len(buf) % 4)
with open(OUT + '/port.glb', 'wb') as f:
    f.write(struct.pack('<III', 0x46546C67, 2, 28 + len(js) + len(buf))); f.write(struct.pack('<II', len(js), 0x4E4F534A)); f.write(js); f.write(struct.pack('<II', len(buf), 0x004E4942)); f.write(buf)
json.dump({'pieces': side}, open(OUT + '/port.json', 'w')); print(len(L), 'pieces', len(pics), 'pictures', os.path.getsize(OUT + '/port.glb') // 1024, 'kB', 'solid:', sum(1 for s in side if s['solid']), 'two-sided:', sum(1 for s in side if s['two']))

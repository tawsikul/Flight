# Takes the B-2 out of the running browser game (it is built by code there, not stored) and writes planes/b2.glb + b2.json for Godot.
import subprocess, time, sys, json, base64, numpy as np
sys.path.insert(0, '/home/claude/fg/tools'); import conv
from playwright.sync_api import sync_playwright
web = subprocess.Popen(['python3', '-m', 'http.server', '8896'], cwd='/home/claude/flightsim', stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL); time.sleep(1)
JS = r"""async () => {
  const M = await (await import('./models.js')).loadModel('b2'); const b64 = a => { const u = new Uint8Array(a.buffer, a.byteOffset, a.byteLength); let s = ''; for (let i = 0; i < u.length; i += 32768) s += String.fromCharCode.apply(null, u.subarray(i, i + 32768)); return btoa(s); };
  const meshes = M.meshes.map(m => { const g = m.g, A = g.attributes, f = (a, n) => a ? { n: a.itemSize, d: b64(new Float32Array(a.array)) } : null; if (!A.normal) g.computeVertexNormals();
    return { part: m.part, mat: m.mat, mn: m.mn, s: m.s, glass: m.glass, extra: Object.keys(m).filter(k => !['g', 'part', 'mat', 'mn', 's', 'glass'].includes(k)).map(k => [k, typeof m[k] === 'object' ? JSON.stringify(m[k]).slice(0, 200) : m[k]]), count: A.position.count, pos: f(A.position), nrm: f(g.attributes.normal), col: f(A.color), uv: f(A.uv), ix: g.index ? b64(new Uint32Array(g.index.array)) : null, attrs: Object.keys(A) }; });
  const mats = {}; for (const k in M.mats) { const q = M.mats[k]; mats[k] = { rough: q.roughness, metal: q.metalness, color: q.color.getHex(), transparent: q.transparent, opacity: q.opacity, map: !!q.map, env: q.envMapIntensity }; }
  return { meshes, mats, parts: M.parts, rigs: M.rigs, wheels: M.wheels };
}"""
try:
    with sync_playwright() as p:
        b = p.chromium.launch(args=['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'])
        c = b.new_context(viewport=dict(width=900, height=600)); c.route('**/three.module.min.js', lambda r: r.fulfill(path='/home/claude/flightsim/three.js', content_type='text/javascript', headers={'access-control-allow-origin': '*'}))
        g = c.new_page(); g.goto('http://localhost:8896/?now'); g.wait_for_function('window.__sim', timeout=180000); D = g.evaluate(JS); b.close()
finally: web.terminate()
json.dump(D, open('/home/claude/fg/bake_b2/raw.json', 'w'))
F = lambda q: np.frombuffer(base64.b64decode(q['d']), np.float32).reshape(-1, q['n'])
at = {'body': [0, 0, 0]}; parts = D['parts']
for p in parts: at[p['name']] = p['p']
nodes = []; idx = {}
for p in parts:
    q = at[p['parent']] if p.get('parent') else [0, 0, 0]; idx[p['name']] = len(nodes); nodes.append(dict(name=p['name'], translation=[p['p'][k] - q[k] for k in range(3)], children=[]))
for p in parts:
    if p.get('parent'): nodes[idx[p['parent']]]['children'].append(idx[p['name']])
    else: nodes[idx[p['name']]]['root'] = True
matn = list(D['mats'].keys()); meshes = []; sheet = []; tris = 0
for i, m in enumerate(D['meshes']):
    pos = F(m['pos'])[:, :3].astype(np.float64); nrm = F(m['nrm'])[:, :3].copy(); col = F(m['col']) if m['col'] else np.ones((len(pos), 4), np.float32)
    if col.shape[1] == 3: col = np.concatenate([col, np.ones((len(col), 1), np.float32)], 1)
    uv = F(m['uv'])[:, :2].copy() if m['uv'] else np.zeros((len(pos), 2), np.float32)
    ix = np.frombuffer(base64.b64decode(m['ix']), np.uint32).copy() if m['ix'] else np.arange(len(pos), dtype=np.uint32)
    wheel = m['part'].startswith('whl'); a = at.get(m['part'], [0, 0, 0]) if not wheel else [0, 0, 0]
    pos = pos * m['s'] + (np.array(m['mn']) - np.array(a) if not wheel else 0); ln = np.linalg.norm(nrm, axis=1); ln[ln == 0] = 1; nrm = (nrm / ln[:, None]).astype(np.float32)
    name = f"{m['part']}__{m['mat']}__{i}"; meshes.append(dict(name=name, pos=pos.astype(np.float32), nrm=nrm, uv=uv.astype(np.float32), col=np.clip(col * 255 + 0.5, 0, 255).astype(np.uint8), ix=ix, mat=matn.index(m['mat'])))
    node = dict(name=name, mesh=len(meshes) - 1); nodes.append(node)
    if m['part'] in idx and not wheel: nodes[idx[m['part']]]['children'].append(len(nodes) - 1)
    else: node['root'] = True
    sheet.append(dict(node=name, part=m['part'], mat=m['mat'], glass=0, mn=m['mn'], s=m['s'], w=False)); tris += len(ix) // 3
for n in nodes:
    if 'children' in n and not n['children']: del n['children']
OUT = '/home/claude/fg/game/planes/'; conv.glb(OUT + 'b2.glb', nodes, meshes, matn)
json.dump(dict(parts=parts, rigs=D['rigs'], wheels=D['wheels'], mats={k: dict(rough=v['rough'], metal=v['metal']) for k, v in D['mats'].items()}, meshes=sheet), open(OUT + 'b2.json', 'w'), separators=(',', ':'))
print(tris, 'triangles', len(meshes), 'pieces'); print('mats', D['mats']); print('parts', [(p['name'], p.get('parent')) for p in parts]); print('wheels', json.dumps(D['wheels'])[:400]); print('mesh parts', sorted({(m['part'], m['mat'], tuple(m['attrs'])) for m in D['meshes']})[:60]); print('extras', {tuple(map(str, e)) for m in D['meshes'] for e in m['extra']})

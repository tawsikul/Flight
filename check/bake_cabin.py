# Takes the cabin of every airliner out of the browser game (cabin.js): shapes, seats, things that open, floors -> /home/claude/fg/cabins/<id>.json/.bin/.png
import subprocess, time, sys, json, base64
from playwright.sync_api import sync_playwright
OUT = '/home/claude/fg/cabins/'
web = subprocess.Popen(['python3', '-m', 'http.server', '8896'], cwd='/home/claude/flightsim', stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL); time.sleep(1)
JS = r"""async id => {
  const C = (await import('./cabin.js')).makeCabin(id), { TYPES } = await import('./seatkit.js'); window.__B = []; const out = { id, meshes: [], insts: [] }, R = v => Math.round(v * 1e5) / 1e5;
  const b64 = a => { const u = new Uint8Array(a.buffer, a.byteOffset, a.byteLength); let s = ''; for (let i = 0; i < u.length; i += 32768) s += String.fromCharCode.apply(null, u.subarray(i, i + 32768)); return btoa(s); };
  const geo = (g, o) => { const a = g.attributes, n = a.position.count, col = new Uint8Array(n * 4).fill(255), kd = new Uint8Array(n), uv = new Float32Array(n * 2), P = new Float32Array(a.position.array), N = new Float32Array(a.normal ? a.normal.array : n * 3), I = new Uint32Array(g.index ? g.index.array : Array.from({ length: n }, (_, i) => i));
    if (a.color) for (let i = 0; i < n; i++) { const c = [a.color.getX(i), a.color.getY(i), a.color.getZ(i)]; for (let k = 0; k < 3; k++) col[i * 4 + k] = Math.round(255 * Math.min(1, c[k] <= 0.0031308 ? c[k] * 12.92 : 1.055 * c[k] ** (1 / 2.4) - 0.055)); }
    if (a.kd) for (let i = 0; i < n; i++) kd[i] = Math.round(a.kd.getX(i)); if (a.uv) for (let i = 0; i < n; i++) { uv[i * 2] = a.uv.getX(i); uv[i * 2 + 1] = a.uv.getY(i); } out.meshes.push({ ...o, n, tris: I.length / 3 }); __B.push([P, N, col, kd, uv, I].map(b64)); return out.meshes.length - 1; };
  const kids = C.group.children; let pic = null; for (const m of kids) if (m.userData.still) geo(m.geometry, { what: 'still', d: m.userData.d }); else if (m.material && m.material.map && !m.isInstancedMesh) { pic = m.material.map.image; geo(m.geometry, { what: 'prints' }); }
  out.things = C.things.map(o => { let mesh = null, amount = 0, at = null; if (o.leaf) { o.how(1); amount = o.leaf.rotation.y; o.how(0); at = o.leaf.position.toArray(); mesh = geo(o.leaf.children[0].geometry, { what: 'leaf' }); } else { const was = kids.map(k => k.scale.x); o.how(1); const i = kids.findIndex((k, j) => Math.abs(k.scale.x - was[j]) > 0.01); o.how(0); const i0 = i < 0 ? kids.findIndex((k, j) => Math.abs(k.scale.x - was[j]) > 0.01) : i, k = kids[i0]; at = k.position.toArray(); mesh = geo(k.geometry, { what: 'leaf', both: 1 }); o.how(o.e); }
    const b = o.block; let at2 = null; C.decks.forEach((d, i) => { const j = d.solids.indexOf(b); if (j >= 0) at2 = [i, j]; }); return { kind: o.kind, d: o.d, x: R(o.x), y: R(o.y), z: R(o.z), name: o.name, open: !!o.open, time: o.time, sound: o.sound, cockpit: !!o.cockpit, mesh, at, amount, block: o.block0, solid: at2 }; });
  for (const k of C.inst) { const t = k.L[0].t; out.insts.push({ t, r: k.r, hi: geo(k.hi.geometry, { what: 'hi' }), lo: geo(k.lo.geometry, { what: 'lo' }), at: k.L.map(s => [R(s.x), R(s.y), R(s.z), s.d]) }); }
  out.tray = geo(C.tray.geometry, { what: 'tray' }); const dm = C.door.children.find(m => m.geometry.attributes.kd); out.doorIn = geo(dm.geometry, { what: 'doorIn' });
  const scr = kids.find(m => m.isInstancedMesh && m.geometry.attributes.pg), pg = scr.geometry.attributes.pg; out.screens = []; for (let i = 0; i < scr.count; i++) out.screens.push([...Array.from(scr.instanceMatrix.array.slice(i * 16, i * 16 + 16)).map(R), pg.getX(i), pg.getY(i)]); out.screenD = C.seats.filter(s => TYPES[s.t]).map(s => s.d);
  out.seats = C.seats.map(s => ({ t: s.t, x: R(s.x), y: R(s.y), z: R(s.z), s: s.s, d: s.d, row: s.row, let: s.let, pit: s.pit || 0, face: s.face || 0, eye: s.eye || TYPES[s.t].eye })); out.blinds = C.blinds.map(b => [b.d, b.s, R(b.x), R(b.y), R(b.z), b.shut, R(b.tilt)]);
  out.floors = C.floors.map(f => ({ plates: f.plates, solids: f.solids.map(q => q.map(v => (v > 1e5 ? 9999 : R(v)))), sy: f.sy || 0 })); for (const o of C.things) if (o.block) { const e = out.things[C.things.indexOf(o)]; if (e.solid) out.floors[C.decks.length - 1 - 0 - e.solid[0]] && (e.floor = C.floors.findIndex(f => f.solids === C.decks[e.solid[0]].solids)); }
  const near = d => d.sec.reduce((b, q) => { const e = Math.max(q.z0, -q.z1, 0); return !b || e < b[0] ? [e, q] : b; }, null)[1];
  out.decks = C.decks.map(d => ({ F: d.F, ceil: d.ceil, win: d.win, pitch: d.pitch, w0: d.w0, w1: d.w1, z0: d.z0, z1: d.z1, half: R(d.half(0, d.win)), zones: d.zones, A: near(d).A || 1.3, sec: d.sec.map(q => ({ t: q.t, z0: q.z0, z1: q.z1, A: q.A })) })); out.D = C.D; out.F = C.F; out.pit = C.pit; out.pitY = C.pitY; out.spot = C.spot; out.stairs = C.stairsAt;
  if (pic) { const c = document.createElement('canvas'); c.width = pic.width; c.height = pic.height; c.getContext('2d').drawImage(pic, 0, 0); window.__K = c.toDataURL('image/png').split(',')[1]; } return JSON.stringify(out); }"""
try:
    with sync_playwright() as p:
        b = p.chromium.launch(args=['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'])
        c = b.new_context(viewport=dict(width=700, height=500))
        c.route('**/three.module.min.js', lambda r: r.fulfill(path='/home/claude/flightsim/three.js', content_type='text/javascript', headers={'access-control-allow-origin': '*'})); c.add_init_script("try{localStorage.setItem('fs-gfx','low')}catch(e){}")
        g = c.new_page(); g.goto('http://localhost:8896/?now'); g.wait_for_function('window.__sim', timeout=180000); g.wait_for_timeout(2000); g.evaluate("__sim.manual = true")
        for id in sys.argv[1:]:
            H = json.loads(g.evaluate(JS, id)); blob = bytearray()
            for i, m in enumerate(H['meshes']):
                m['at'] = []
                for s in g.evaluate(f'__B[{i}]'): d = base64.b64decode(s); m['at'].append([len(blob), len(d)]); blob += d
            open(f'{OUT}{id}.png', 'wb').write(base64.b64decode(g.evaluate('__K'))); open(f'{OUT}{id}.bin', 'wb').write(blob); json.dump(H, open(f'{OUT}{id}.json', 'w')); T = {}
            for m in H['meshes']: T[m['what']] = T.get(m['what'], 0) + m['tris']
            print(id, len(H['meshes']), 'pieces', sum(m['n'] for m in H['meshes']), 'corners', T, len(H['seats']), 'seats', len(H['things']), 'things', len(H['blinds']), 'blinds', [t.get('floor') for t in H['things']][:6], [ (i['t'], len(i['at'])) for i in H['insts']], round(len(blob) / 1e6, 1), 'MB', flush=True)
        b.close()
finally: web.terminate()

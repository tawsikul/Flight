// Things on wheels at the airport that you, or a friend, can drive: the push-back tug, the passenger stairs and the jet bridge.
import * as THREE from 'https://cdnjs.cloudflare.com/ajax/libs/three.js/0.160.0/three.module.min.js';
import { makeSolid, makeFloor, sign, joined } from './solids.js';
const clamp = (x, a, b) => (x < a ? a : x > b ? b : x), wrap = a => Math.atan2(Math.sin(a), Math.cos(a)), DEG = Math.PI / 180, WHITE = 0xe6e8ea, GREY = 0x8e959b, DARK = 0x2a2f34, YEL = 0xd9a010, ORA = 0xc8601a;
// where the front left door is, seen from the plane's middle: [side, height of the sill, along (minus = ahead)], and how wide and tall it is
export const DOORS = { b77w: { x: -2.84, y: -0.2, z: -27.7, w: 1.2, h: 2.0 }, a388: { x: -2.96, y: -1.04, z: -25.25, w: 1.2, h: 2.05 }, a359: { x: -2.6, y: 0.4, z: -24.43, w: 1.24, h: 2.1 }, b789: { x: -2.68, y: 0.43, z: -22.78, w: 1.24, h: 2.0 }, conc: { x: -1.30, y: 0.593, z: -21.2, w: 0.72, h: 1.66 } };

// ---------- how they are built ----------
function tugShape() {
  const S = makeSolid(); S.box('body', WHITE, 2.7, 0.62, 5.6, 0, 0.78, 0).box('body', YEL, 2.72, 0.14, 5.62, 0, 0.55, 0).box('matt', DARK, 2.5, 0.3, 5.3, 0, 0.4, 0).box('body', WHITE, 2.7, 0.42, 1.7, 0, 1.25, 1.95).box('matt', DARK, 2.3, 0.04, 1.4, 0, 1.47, 1.95);
  for (let i = 0; i < 5; i++) S.box('matt', 0x3a4046, 2.1, 0.03, 0.1, 0, 1.5, 1.45 + i * 0.25); for (const [x, z] of [[-1.15, -1.7], [1.15, -1.7], [-1.15, 1.7], [1.15, 1.7]]) S.wheel(0.52, 0.46, x, z);
  // the driver sits low in the front left corner, behind a small windscreen
  S.box('matt', 0x1d2125, 0.62, 0.12, 0.6, -0.72, 1.14, -0.35).box('matt', 0x1d2125, 0.62, 0.62, 0.12, -0.72, 1.46, -0.02, [-0.14, 0, 0]).box('matt', DARK, 2.3, 0.34, 0.3, 0, 1.2, -1.35).tube('black', 0x111315, 0.19, 0.19, 0.03, -0.72, 1.42, -0.95, [1.05, 0, 0], 20).tube('steel', GREY, 0.02, 0.02, 0.34, -0.72, 1.3, -1.08, [1.05, 0, 0], 8);
  for (const x of [-1.25, 1.25]) S.box('steel', 0x30363b, 0.07, 1.0, 0.07, x, 1.9, -1.55, [-0.22, 0, 0]).box('steel', 0x30363b, 0.07, 1.0, 0.07, x, 1.9, 0.65); S.box('body', WHITE, 2.7, 0.08, 2.5, 0, 2.42, -0.45).box('pane', 0xffffff, 2.4, 0.86, 0.02, 0, 1.9, -1.6, [-0.22, 0, 0]);
  for (const x of [-1.05, 1.05]) S.box('lamp', 0xfff2d0, 0.3, 0.14, 0.03, x, 0.86, -2.81).box('lamp', 0xff2010, 0.24, 0.1, 0.03, x, 0.9, 2.81); for (let i = 0; i < 6; i++) S.box('body', i % 2 ? 0x16181a : YEL, 0.45, 0.16, 0.03, -1.12 + i * 0.45, 0.62, -2.81);
  S.tube('lamp', 0xff8a10, 0.09, 0.11, 0.16, 0.8, 2.54, 0.4, null, 12).box('steel', GREY, 0.5, 0.16, 0.5, 0, 0.45, -2.95); return S.done();
}
const barShape = () => makeSolid().box('steel', YEL, 0.13, 0.13, 3.1, 0, 0, 0).box('steel', DARK, 0.6, 0.1, 0.16, 0, 0, -1.5).tube('rubber', 0x17181a, 0.16, 0.16, 0.1, 0.18, -0.12, 0.1, [0, 0, Math.PI / 2]).tube('rubber', 0x17181a, 0.16, 0.16, 0.1, -0.18, -0.12, 0.1, [0, 0, Math.PI / 2]).done();
const RUN = 7.4, STEPS = 24;
function stairShape() {
  const S = makeSolid(); S.box('matt', DARK, 2.0, 0.28, 8.2, 0, 0.62, 0.2).box('body', WHITE, 2.2, 0.62, 1.5, 0, 0.95, -3.4).box('body', WHITE, 1.0, 0.9, 1.4, -0.62, 1.7, -3.35).box('black', 0x1a262c, 0.9, 0.55, 0.03, -0.62, 1.82, -4.06).box('body', ORA, 2.22, 0.12, 8.22, 0, 0.8, 0.2);
  for (const [x, z] of [[-0.95, -3.1], [0.95, -3.1], [-0.95, 2.6], [0.95, 2.6]]) S.wheel(0.42, 0.28, x, z); for (const x of [-0.8, 0.8]) S.box('lamp', 0xfff2d0, 0.26, 0.14, 0.03, x, 0.95, -4.17).box('lamp', 0xff2010, 0.2, 0.1, 0.03, x, 0.75, 4.32); for (const [x, z] of [[-1.25, -2.2], [1.25, -2.2], [-1.25, 3.6], [1.25, 3.6]]) S.box('steel', GREY, 0.1, 0.6, 0.1, x, 0.32, z).box('steel', GREY, 0.3, 0.04, 0.3, x, 0.04, z);
  const g = S.done(), top = makeSolid().box('matt', 0x596066, 1.9, 0.08, 1.7, 0, -0.04, 0).box('rubber', 0x17181a, 2.0, 0.22, 0.14, 0, -0.1, -0.9); for (const x of [-0.95, 0.95]) for (const [y, h] of [[1.05, 0.05], [0.55, 0.04]]) top.box('steel', 0xc9ced2, 0.05, h, 1.7, x, y, 0); for (const x of [-0.95, 0.95]) for (const z of [-0.82, 0.82]) top.box('steel', 0xc9ced2, 0.05, 1.08, 0.05, x, 0.53, z); top.box('body', ORA, 1.9, 0.3, 0.03, 0, -0.24, 0.84);
  const legs = makeSolid().box('steel', GREY, 0.12, 1, 0.12, -0.8, 0.5, 0).box('steel', GREY, 0.12, 1, 0.12, 0.8, 0.5, 0).done(), side = makeSolid(); for (const x of [-0.78, 0.78]) side.box('body', WHITE, 0.07, 0.34, 1, x, -0.05, 0).box('steel', 0xc9ced2, 0.05, 0.05, 1, x, 0.98, 0).box('steel', 0xc9ced2, 0.035, 0.035, 1, x, 0.52, 0);
  const tread = makeSolid().box('matt', 0x596066, 1.5, 0.05, 0.32, 0, 0, 0).box('body', YEL, 1.5, 0.052, 0.035, 0, 0.002, 0.15).done(), G = new THREE.Group(), T = tread.children.map(m => { const o = new THREE.InstancedMesh(m.geometry, m.material, STEPS); o.name = 'solid'; o.castShadow = o.receiveShadow = true; o.frustumCulled = false; G.add(o); return o; }), parts = { top: top.done(), legs, side: side.done() }; G.add(g, parts.top, parts.legs, parts.side); G.userData = { ...parts, T }; return G;
}
// one tunnel piece from z = 0 to z = -len, floor at 0, open at both ends
function tunnel(w, h, len, num) {
  const S = makeSolid(), t = 0.06, x = w / 2, low = 0.95, up = 1.95, N = Math.max(2, Math.round(len / 2.6)), z = -len / 2;
  S.box('body', WHITE, w + 0.16, 0.16, len, 0, -0.12, z).box('carpet', 0x39454f, w - 0.02, 0.02, len, 0, 0.0, z).box('body', WHITE, w + 0.16, 0.08, len, 0, h + 0.1, z).box('wall', 0xd9dcdc, w, 0.03, len, 0, h, z);
  for (const s of [-1, 1]) { for (const [a, b] of [[-0.04, low], [up, h + 0.06]]) S.box('body', WHITE, t, b - a, len, s * (x + 0.05), (a + b) / 2, z).box('wall', 0xc9ced0, t, b - a, len, s * x, (a + b) / 2, z); S.box('pane', 0xffffff, 0.02, up - low, len, s * (x + 0.03), (low + up) / 2, z).box('gloss', 0x9aa3a8, 0.05, 0.05, len, s * (x - 0.08), low - 0.02, z); for (let i = 0; i <= N; i++) S.box('body', GREY, 0.16, h + 0.2, 0.12, s * (x + 0.06), h / 2, -i * len / N).box('wall', 0xb4babd, 0.04, up - low, 0.12, s * (x - 0.02), (low + up) / 2, -i * len / N); }
  for (let i = 0; i < N; i++) S.box('lamp', 0xfff6e6, 0.16, 0.02, len / N * 0.6, 0, h - 0.03, -(i + 0.5) * len / N); const g = S.done(); if (num) for (const s of [-1, 1]) { const q = sign(num, 1.5, 0.75, '#0f4c81'); q.position.set(s * (x + 0.1), 0.45, z); q.rotation.y = s * Math.PI / 2; q.name = 'sign'; g.add(q); } return g;
}
// the fixed part between the building and the bridge, on its own columns
function pierShape(len) { const G = new THREE.Group(), t = tunnel(2.5, 2.43, len - 1.9), S = makeSolid(); t.position.z = -1.9; for (let z = 6; z < len - 3; z += 9) S.tube('body', GREY, 0.26, 0.3, 4.3, 0, -2.3, -z, null, 14).box('body', GREY, 2.6, 0.3, 0.5, 0, -0.32, -z).box('matt', 0xb0a99e, 1.1, 0.3, 1.1, 0, -4.35, -z); G.add(t, S.done()); return G; }
const LA = 14, LB = 14, BMIN = 16.4, BMAX = 28, HB = 2.35;
function bridgeShape(num) {
  const G = new THREE.Group(), R = makeSolid(); R.tube('body', WHITE, 2.1, 2.1, 0.2, 0, -0.14, 0, null, 24).tube('body', WHITE, 2.15, 2.15, 0.2, 0, HB + 0.16, 0, null, 24).tube('body', GREY, 0.55, 0.7, 4.2, 0, -2.3, 0, null, 18); for (let i = 0; i < 24; i++) { const a = i / 24 * Math.PI * 2; if (Math.cos(a) > -0.86 && Math.cos(a) < 0.7) R.box('body', i % 2 ? WHITE : 0xd5d9dc, 0.52, HB + 0.1, 0.06, Math.sin(a) * 2.05, HB / 2, -Math.cos(a) * 2.05, [0, -a, 0]); } R.tube('carpet', 0x39454f, 1.95, 1.95, 0.02, 0, 0, 0, null, 24).tube('wall', 0xd9dcdc, 1.95, 1.95, 0.02, 0, HB, 0, null, 24).box('lamp', 0xfff6e6, 0.7, 0.03, 0.7, 0, HB - 0.03, 0);
  const rot = R.done(), a = new THREE.Group(), ta = tunnel(2.5, HB + 0.08, LA, num), tb = tunnel(2.2, HB - 0.06, LB); a.add(ta, tb);
  // the wheels under it and the pillars that lift it
  const W = makeSolid(); W.box('body', YEL, 3.0, 0.4, 0.9, 0, 0.75, 0); for (const x of [-1.3, 1.3]) W.wheel(0.55, 0.4, x - 0.3, 0).wheel(0.55, 0.4, x + 0.3, 0); W.tube('lamp', 0xff8a10, 0.09, 0.11, 0.16, 1.4, 1.05, 0, null, 12); const base = W.done(), P = makeSolid().box('steel', GREY, 0.3, 1, 0.3, -1.38, 0.5, 0).box('steel', GREY, 0.3, 1, 0.3, 1.38, 0.5, 0).done(), beam = makeSolid().box('steel', GREY, 3.2, 0.35, 0.4, 0, -0.4, 0).done();
  // the cabin at its end. The mouth looks along -z
  const C = makeSolid(); C.box('body', WHITE, 3.4, 0.18, 3.4, 0, -0.13, 0.1).box('carpet', 0x39454f, 3.2, 0.02, 3.4, 0, 0, 0.1).box('body', WHITE, 3.4, 0.14, 3.4, 0, HB + 0.14, 0.1).box('wall', 0xd9dcdc, 3.2, 0.03, 3.3, 0, HB + 0.04, 0.1).box('rubber', 0x17181a, 3.4, 0.26, 0.24, 0, -0.12, -1.66).box('lamp', 0xfff6e6, 1.2, 0.03, 0.3, 0, HB, 0);
  for (const s of [-1, 1]) { C.box('body', WHITE, 0.1, 1.0, 1.5, s * 1.65, 0.5, -0.85).box('wall', 0xc9ced0, 0.1, 1.0, 1.5, s * 1.58, 0.5, -0.85).box('pane', 0xffffff, 0.02, 1.1, 1.5, s * 1.62, 1.5, -0.85).box('body', WHITE, 0.1, 0.35, 1.5, s * 1.65, HB, -0.85); for (let i = 0; i < 6; i++) C.box('rubber', i % 2 ? 0x24282c : 0x34393e, 0.24, HB + 0.3 - i * 0.03, 0.16, s * (1.62 - i * 0.015), HB / 2, -1.68 - i * 0.13); } for (let i = 0; i < 6; i++) C.box('rubber', i % 2 ? 0x24282c : 0x34393e, 3.4, 0.24, 0.16, 0, HB + 0.18 - i * 0.02, -1.68 - i * 0.13);
  // the driver's desk on the left, with its stick and lamps
  C.box('matt', 0x2a3036, 0.75, 0.95, 0.35, -1.15, 0.48, -1.25).box('black', 0x0b1014, 0.62, 0.02, 0.26, -1.15, 0.97, -1.25, [0.25, 0, 0]).tube('steel', GREY, 0.012, 0.012, 0.14, -1.15, 1.04, -1.2, [0.2, 0, 0], 8).ball('gloss', 0xc02418, 0.03, -1.15, 1.12, -1.185); for (let i = 0; i < 4; i++) C.tube('lamp', [0x39ff6a, 0xffc830, 0xff3020, 0x58b8ff][i], 0.018, 0.018, 0.02, -1.38 + i * 0.09, 0.99, -1.34, [0.25, 0, 0], 10);
  const cab = C.done(); G.add(rot, a, base, P, beam, cab); G.userData = { a, ta, tb, base, P, beam, cab }; return G;
}

// ---------- how they move ----------
// x: { scene, env, s, inp, plane(), model(), tell, shot, stick(): {x,y}, planes(): others near [{ id, r, P, g }] }
export function makeVehicles(x) {
  const { scene, env } = x, root = new THREE.Group(); root.name = 'vehicles'; scene.add(root); const v3 = new THREE.Vector3(), v4 = new THREE.Vector3(), q4 = new THREE.Quaternion(), m4 = new THREE.Matrix4(), list = [], others = new Map(); let drive = null, hid = false;
  const base = (k, name, g, o) => { const v = { k, name, g, x: 0, y: 0, z: 0, h: 0, v: 0, st: 0, on: false, up: 0, floors: [], ...o }; g.visible = false; root.add(g); list.push(v); return v; };
  const bar = barShape(); bar.visible = false; root.add(bar);
  const mk = { tug: () => base('tug', 'tug', tugShape(), { r: 3.1, wb: 3.4, max: 8, eye: [-0.72, 1.98, -0.32], hook: null, path: null }), stairs: () => { const v = base('stairs', 'stairs', stairShape(), { r: 4.6, wb: 5.7, max: 7, up: 2.6, eye: null }); v.floors = [makeFloor({ v, plates: [[0, 0, 0, 0, 0, 0]] })]; return v; }, bridge: num => { const v = base('bridge', 'jet bridge', bridgeShape(num), { r: 2.4, ext: BMIN + 1, a: 0, y0: 4.4, yc: 4.4, cy: 0, rest: null, docked: false }); v.floors = [makeFloor({ v, plates: [[-1.7, 1.7, -2.2, 1.7, 0, 0]] }), makeFloor({ v, plates: [[-0.98, 0.98, 0, 1, 0, 0]] }), makeFloor({ v, plates: [[-1.4, 1.4, -1.7, 2.15, 0, 0]], solids: [[-1.6, -0.75, 1.02, 1.45]] })]; return v; } };
  const tug = mk.tug(), stairs = mk.stairs(); let bridges = [];
  const place = (v, X, Z, h) => { v.x = X; v.z = Z; v.h = h; v.v = v.st = 0; v.y = env.height(X, Z); v.on = true; v.home = [X, Z, h]; if (v === tug) { v.hook = v.path = null; } };
  // put them round a stand: the tug ahead of the nose, the stairs off to the left
  function atStand(S, P, gates) {
    drive = null; const f = [S.dx, S.dz], r = [-S.dz, S.dx], n = P.length * 0.5, h = Math.atan2(S.dx, -S.dz), big = P.kind === 'airliner' && !P.mil, put = (v, a, b, t) => { const X = S.x + f[0] * a + r[0] * b, Z = S.z + f[1] * a + r[1] * b; place(v, X, Z, h + t); };
    put(tug, n + (S.in ? 1 : 6), big ? 13 : 7, S.in ? Math.PI * 0.62 : Math.PI); put(stairs, big ? n - 18 : -2, big ? -P.span / 2 - 7 : -P.span / 2 - 9, S.in ? 0.9 : 1.2); stairs.up = big ? 3.4 : 2.0;
    loose(); sig = -1; for (const b of bridges) { signs.delete(b); root.remove(b.g); list.splice(list.indexOf(b), 1); } bridges = []; for (const q of gates) { const b = mk.bridge(q.name); b.x = q.x; b.z = q.z; b.y = env.height(q.x, q.z); b.a = q.a; b.ext = q.ext; b.a0 = q.a; b.out = q.out; b.cy = q.a; b.on = true; b.gate = q; if (q.pier) { const g = pierShape(q.pier); g.rotation.y = -(q.out + Math.PI); b.g.add(g); b.floors.push(makeFloor({ v: b, x: q.x, y: b.y + b.y0, z: q.z, h: q.out + Math.PI, plates: [[-1.12, 1.12, 0, q.pier, 0, 0]] })); } bridges.push(b); pose(b); } pose(tug); pose(stairs);
  }
  // ---- the plane's front left door, in the world: where the sill is and which way is out ----
  const doorOf = (P, g) => { const D = DOORS[P.id]; if (!D) return null; v3.set(D.x, D.y, D.z).applyQuaternion(g.quaternion).add(g.position); v4.set(-1, 0, 0).applyQuaternion(g.quaternion); return { x: v3.x, y: v3.y, z: v3.z, nx: v4.x, nz: v4.z }; };
  const doorNear = (X, Z, R) => { let b = null, bd = R; for (const o of [{ P: x.plane(), g: x.model().group }, ...x.planes()]) { const d = doorOf(o.P, o.g); if (!d) continue; const l = Math.hypot(d.x - X, d.z - Z); if (l < bd) { bd = l; b = d; } } return b; };
  const mouthOf = b => { const X = b.x + Math.sin(b.a) * b.ext, Z = b.z - Math.cos(b.a) * b.ext; return { X, Z, mx: X + Math.sin(b.cy) * 2.35, mz: Z - Math.cos(b.cy) * 2.35 }; };
  // ---- drawing ----
  function pose(v) {
    const g = v.g; if (held.has(v)) return; g.visible = v.on; if (!v.on) return; g.position.set(v.x, v.y, v.z); g.rotation.y = -v.h;
    if (v.k === 'stairs') { const u = g.userData, H = v.up, z1 = -4.3 + 1.7, back = z1 + RUN; for (const o of u.T) { for (let i = 0; i < STEPS; i++) { const k = (i + 0.5) / STEPS; o.setMatrixAt(i, m4.makeTranslation(0, 0.35 + (H - 0.35) * (1 - k) + (H - 0.35) / STEPS * 0.5 - 0.03, z1 + RUN * k)); } o.instanceMatrix.needsUpdate = true; } u.top.position.set(0, H, -4.3 + 0.85); u.legs.position.set(0, 0.7, -4.3 + 0.9); u.legs.scale.y = H - 0.75; const a = Math.atan2(H - 0.35, RUN), l = Math.hypot(H - 0.35, RUN); u.side.position.set(0, (H + 0.35) / 2, z1 + RUN / 2); u.side.rotation.x = a; u.side.scale.z = l; const f = v.floors[0]; f.x = v.x; f.z = v.z; f.y = v.y; f.h = v.h; f.plates = [[-0.7, 0.7, -back - 0.35, -z1, 0.2, H], [-0.85, 0.85, -z1, 4.42, H, H]]; f.on = Math.abs(v.v) < 0.3; }
    if (v.k === 'bridge') { const u = g.userData, dy = v.yc - v.y0, p = Math.atan2(dy, v.ext); g.rotation.y = 0; g.position.y = v.y + v.y0; u.a.rotation.set(0, 0, 0); u.a.rotation.order = 'YXZ'; u.a.rotation.y = -v.a; u.a.rotation.x = p; u.ta.position.z = -1.2; u.tb.position.z = -(v.ext - 1.3 - LB); u.cab.position.set(Math.sin(v.a) * v.ext, dy, -Math.cos(v.a) * v.ext); u.cab.rotation.y = -v.cy; const d = v.ext * 0.78, X = Math.sin(v.a) * d, Z = -Math.cos(v.a) * d, gy = env.height(v.x + X, v.z + Z) - v.y - v.y0, fy = dy * 0.78; u.base.position.set(X, gy, Z); u.base.rotation.y = -v.a + (v.turn || 0); u.P.position.set(X, gy + 0.9, Z); u.P.rotation.y = -v.a; u.P.scale.y = Math.max(0.2, fy - gy - 1.2); u.beam.position.set(X, fy, Z); u.beam.rotation.y = -v.a; u.rotX = 0;
      const [r, t, c] = v.floors, Y = v.y + v.y0; r.x = t.x = v.x; r.z = t.z = v.z; r.y = t.y = Y; r.h = v.out; t.h = v.a; t.plates[0] = [-0.98, 0.98, 0, v.ext, 0, dy]; c.x = v.x + u.cab.position.x; c.z = v.z + u.cab.position.z; c.y = Y + dy; c.h = v.cy; }
  }
  // ---- things that stand still are drawn as one ----
  // Seven jet bridges are hundreds of pieces. As long as nobody moves one, all of them are three meshes together; the moving one is drawn by itself
  let still = null, sig = -1, calm = 0; const held = new Set(), signs = new Map();
  const quiet = v => v.on && v !== drive && !v.by && !(v === tug && (v.hook || v.path)) && !v.live;
  function settle(cam, dt) {
    const L = list.filter(quiet); let k = L.length; for (const v of L) for (const q of [list.indexOf(v), v.x, v.y, v.z, v.h, v.a, v.ext, v.cy, v.yc, v.up]) k = (k * 31.7 + (q || 0) * 1.37 + 0.11) % 1e9; k = Math.round(k * 10); if (k !== sig) { sig = k; calm = 0; const was = [...held]; loose(); was.forEach(pose); } else if (!still && L.length && (calm += dt || 0.02) > 0.4) { still = joined(L.map(v => v.g)); scene.add(still); for (const v of L) { held.add(v); v.g.traverse(o => { if (o.name === 'solid') o.visible = false; }); } }
    { let d = others.size ? 0 : 1e9; for (const v of list) if (v.on) d = Math.min(d, Math.hypot(v.x - cam.x, v.y - cam.y, v.z - cam.z)); root.visible = !hid && d < 5000; }      // from kilometres away they are smaller than a dot
    if (still) still.visible = root.visible; for (const v of list) { let S = signs.get(v); if (!S) { S = []; v.g.traverse(o => { if (o.name === 'sign') S.push(o); }); signs.set(v, S); } const near = Math.hypot(v.x - cam.x, v.y - cam.y, v.z - cam.z) < 420; if (held.has(v)) v.g.visible = near && S.length > 0; for (const q of S) q.visible = near; }
  }
  function loose() { if (!still) return; still.removeFromParent(); still.traverse(o => { if (o.isMesh) o.geometry.dispose(); }); still = null; for (const v of held) { v.g.visible = v.on; v.g.traverse(o => { if (o.name === 'solid') o.visible = true; }); } held.clear(); }
  // ---- driving ----
  const step1 = (v, dt, sy, sx) => { const want = sy * (sy < 0 ? v.max * 0.45 : v.max), a = Math.abs(sy) < 0.05 ? 3.2 : Math.sign(want) !== Math.sign(v.v) && Math.abs(v.v) > 0.2 ? 4 : 1.7; v.v += clamp(want - v.v, -a * dt, a * dt); v.st += clamp(sx * 0.62 / (1 + Math.abs(v.v) * 0.14) - v.st, -1.4 * dt, 1.4 * dt); const h = v.h + v.v / v.wb * Math.tan(v.st) * dt, X = v.x + Math.sin(h) * v.v * dt, Z = v.z - Math.cos(h) * v.v * dt; if (x.free(v, X, Z)) { v.h = h; v.x = X; v.z = Z; } else v.v *= -0.15; v.y = env.height(v.x, v.z); };
  function swing(b, dt, sy, sx) {
    const m0 = mouthOf(b), D = doorNear(m0.X, m0.Z, 16), was = [b.a, b.ext, b.cy]; b.ext = clamp(b.ext + sy * 1.1 * dt, BMIN, BMAX); b.a = clamp(wrap(b.a + sx * 1.1 / b.ext * dt - b.out) , -1.45, 1.45) + b.out; b.turn = Math.abs(sx) > 0.1 ? Math.PI / 2 : 0;
    // the cabin turns itself square to the door and the pillars find its height
    const wantC = D ? Math.atan2(-D.nx, D.nz) : b.a, wantY = D ? clamp(D.y - b.y, 1.9, 6) : 4.4; b.cy += clamp(wrap(wantC - b.cy), -0.5 * dt, 0.5 * dt); if (Math.abs(wrap(b.cy - b.a)) > 1.75) b.cy = b.a + 1.75 * Math.sign(wrap(b.cy - b.a)); b.yc += clamp(wantY - b.yc, -0.22 * dt, 0.22 * dt);
    if (D) { const m = mouthOf(b), gap = (m.mx - D.x) * D.nx + (m.mz - D.z) * D.nz, off = Math.abs(-(m.mx - D.x) * D.nz + (m.mz - D.z) * D.nx); if (gap < 0.05 && off < 9) { [b.a, b.ext, b.cy] = was; } const ok = gap < 0.55 && off < 0.75 && Math.abs(wantY - b.yc) < 0.08; if (ok && !b.docked) { b.docked = true; x.shot('lock', 0.7, 0.7); x.tell('Docked. You can walk across'); } else if (!ok) b.docked = false; b.gap = [gap, off]; } else b.docked = false;
  }
  // where the nose wheel of a plane is, and where a tug stands when it is hooked on
  const noseOf = (P, g) => { const n = P.wheels.find(w => w.steer) || P.wheels[0]; v3.set(n.r[0], 0, n.r[2]).applyQuaternion(g.quaternion).add(g.position); v4.set(0, 0, -1).applyQuaternion(g.quaternion); return { x: v3.x, z: v3.z, h: Math.atan2(v4.x, -v4.z), l: P.kind === 'airliner' ? 6.3 : P.kind === 'fighter' ? 5.6 : 5.0 }; };
  function hooked(v, P, g, steer, dt) { const n = noseOf(P, g), a = n.h + steer; v.h = wrap(a + Math.PI); v.x = n.x + Math.sin(a) * n.l; v.z = n.z - Math.cos(a) * n.l; v.y = env.height(v.x, v.z); bar.visible = true; const m = 1.7; bar.position.set(n.x + Math.sin(a) * m, v.y + 0.42, n.z - Math.cos(a) * m); bar.rotation.y = -a; }
  // away by itself, back to where it stood
  function goHome(v, dt) { const [X, Z, h] = v.home, dx = X - v.x, dz = Z - v.z, d = Math.hypot(dx, dz); if (v.back > 0) { v.back -= dt; step1(v, dt, -0.5, 0.35); return; } if (d < 1.2 || (v.lost = (v.lost || 0) + dt) > 45) { if (d > 6) { [v.x, v.z, v.h] = v.home; v.y = env.height(X, Z); v.st = 0; } v.path = null; v.v = 0; v.lost = 0; return; } const a = wrap(Math.atan2(dx, -dz) - v.h); step1(v, dt, d < 8 ? 0.22 : Math.abs(a) > 0.9 ? 0.4 : 0.9, clamp(a * 1.6, -1, 1)); void h; }
  const api = {
    settle, list, tug, stairs, root, atStand, doorOf, noseOf, get drive() { return drive; }, get bridges() { return bridges; },
    floors() { const L = []; for (const v of list) if (v.on) for (const f of v.floors) if (f.plates.length) L.push(f); return L; },
    // what stands within reach of someone on foot
    near(X, Z, Y) { let b = null, bd = 1e9; for (const v of list) { if (!v.on || v.by || (v === tug && (v.path || (v.hook && v.hook.auto)))) continue; let d; if (v.k === 'bridge') { const m = mouthOf(v), dy = Math.abs(Y - (v.y + v.yc)); d = Math.hypot(m.X - X, m.Z - Z) + (dy > 1.2 ? 99 : 0) - 1.4; const q = v.g.userData.base.position; d = Math.min(d, Math.hypot(v.x + q.x - X, v.z + q.z - Z) - 1.6); } else d = Math.hypot(v.x - X, v.z - Z) - v.r + (Math.abs(Y - v.y) > 1.2 ? 99 : 0); if (d < 1.5 && d < bd) { bd = d; b = v; } } return b; },
    enter(v) { drive = v; v.path = null; x.shot('click', 0.5, 0.8); if (v === tug && !v.hook) x.tell('Left stick drives. Come nose to nose with a plane to hook on'); if (v === stairs) x.tell('Left stick drives. The top finds the door by itself'); if (v.k === 'bridge') x.tell('Left stick: up is out, left and right swing. It lines up with the door by itself'); },
    // gives where you stand when you step off
    leave() { const v = drive; drive = null; if (!v) return null; v.v = 0; if (v.hook && v.hook.me) api.unhook(); if (v.k === 'bridge') { const m = mouthOf(v), c = Math.cos(v.cy), n = Math.sin(v.cy); return { x: m.X - c * 0.35, z: m.Z - n * 0.35, y: v.y + v.yc }; } for (const s of [-1, 1]) { const w = v === tug ? 2.1 : 1.9, X = v.x + Math.cos(v.h) * w * s, Z = v.z + Math.sin(v.h) * w * s; if (x.free(null, X, Z) || s > 0) return { x: X, z: Z, y: env.height(X, Z) }; } return null; },
    // a plane whose nose the tug is close to and facing
    hookable() { if (drive !== tug || tug.hook) return null; const L = [{ me: true, P: x.plane(), g: x.model().group, ok: x.still() }, ...x.planes().map(o => ({ ...o, ok: true }))]; for (const o of L) { if (!o.ok) continue; const n = noseOf(o.P, o.g), d = Math.hypot(n.x - tug.x, n.z - tug.z), a = Math.abs(wrap(Math.atan2(n.x - tug.x, -(n.z - tug.z)) - tug.h)); if (d < n.l + 2.5 && d > 2 && a < 1.0) return o; } return null; },
    hook(o) { tug.hook = o; tug.v = 0; tug.sv = 0; tug.s1 = 0; x.shot('lock', 0.7, 0.8); x.tell(o.me ? 'Hooked on to your plane' : 'Hooked on. Push gently'); }, unhook(auto) { bar.visible = false; const h = tug.hook; tug.hook = null; if (h) { x.shot('lock', 0.6, 0.6); if (auto) { tug.path = true; tug.back = 2.2; tug.lost = 0; } } },
    // the plan or the green line: the tug works by itself
    auto(on) { if (on) { tug.on = true; tug.path = null; if (drive === tug) drive = null; tug.hook = { me: true, auto: true, P: x.plane(), g: x.model().group }; } else if (tug.hook) api.unhook(true); },
    // what the tug driver asks of the plane it is hooked to: [speed of the plane, steering]
    get pull() { return tug.hook && !tug.hook.auto ? [-(tug.sv || 0), tug.s1 || 0] : null; },
    update(dt, steer) {
      const k = drive && dt > 0 ? x.stick() : null; if (tug.hook) { const o = tug.hook; if (k && drive === tug) { tug.sv += clamp(k.y * (k.y < 0 ? 2.2 : 2.8) - tug.sv, -1.1 * dt, 1.1 * dt); tug.s1 += clamp(k.x * (tug.sv < -0.1 ? -1 : 1) - tug.s1, -0.9 * dt, 0.9 * dt); } else if (!o.auto && dt > 0) tug.sv *= Math.exp(-dt * 2); const P = o.me ? x.plane() : o.P, g = o.me ? x.model().group : o.g; hooked(tug, P, g, clamp((o.me ? steer : tug.s1) * P.steer * DEG, -0.9, 0.9), dt); }
      else if (tug.path && dt > 0) goHome(tug, dt);
      if (k && drive.k === 'bridge') swing(drive, dt, k.y, k.x); else if (k && !drive.hook) { step1(drive, dt, k.y, k.x); if (drive === stairs) { const X = stairs.x + Math.sin(stairs.h) * 4.4, Z = stairs.z - Math.cos(stairs.h) * 4.4, D = doorNear(X, Z, 9), w = D ? clamp(D.y - stairs.y, 1.6, 6) : stairs.up; stairs.up += clamp(w - stairs.up, -0.5 * dt, 0.5 * dt); } }
      for (const v of list) if (v.on && (v === drive || v === tug || v.k === 'bridge' && v.live || dt === 0 || v.first !== 1)) { v.first = 1; pose(v); }
      for (const o of others.values()) for (const v of [o]) pose(v);
    },
    // the eyes of whoever drives: [x, y, z, heading, how far behind (0 = in the seat)]
    eye() { const v = drive; if (!v) return null; if (v.k === 'bridge') { const m = mouthOf(v), c = Math.cos(v.cy), n = Math.sin(v.cy), u = -1.0, f = 0.55; return [m.X + c * u + n * f, v.y + v.yc + 1.64, m.Z + n * u - c * f, v.cy, 0]; } if (v === tug) { const [a, b, z] = v.eye, c = Math.cos(v.h), n = Math.sin(v.h); return [v.x + c * a - n * z, v.y + b, v.z + n * a + c * z, v.h, 0]; } return [v.x, v.y + 3.4, v.z, v.h, 11]; },
    // ---- friends ----
    report() { const v = drive; if (!v) return null; const r = q => Math.round(q * 100) / 100, k = ['tug', 'stairs', 'bridge'].indexOf(v.k); return k === 2 ? [2, r(v.x), r(v.z), r(v.a), r(v.ext), r(v.cy), r(v.yc), bridges.indexOf(v), r(v.out)] : [k, r(v.x), r(v.z), r(v.h), r(v.hook ? v.sv || 0 : v.v), r(v.st), r(v.up), v.hook && !v.hook.me ? v.hook.r : 0, tug.hook && !tug.hook.me ? r(tug.s1 || 0) : 0]; },
    friend(id, w, dt) {
      let v = others.get(id); if (!w) { if (v) { if (v.k === 'bridge' && v.own) { v.own.by = 0; } else root.remove(v.g); others.delete(id); } return null; } const k = ['tug', 'stairs', 'bridge'][w[0]]; if (!k) return null;
      if (v && v.k !== k) { root.remove(v.g); others.delete(id); v = null; } if (!v) { v = mk[k]('+'); list.splice(list.indexOf(v), 1); v.on = true; [v.x, v.z] = [w[1], w[2]]; v.fresh = true; others.set(id, v); if (k === 'bridge') { v.own = bridges.find(b => Math.hypot(b.x - w[1], b.z - w[2]) < 2) || null; if (v.own) { v.own.by = id; root.remove(v.g); } } }
      const e = v.fresh ? 1 : 1 - Math.exp(-dt * 9); v.fresh = false; if (k === 'bridge') { const b = v.own || v; b.x = w[1]; b.z = w[2]; b.y = env.height(b.x, b.z); b.out = w[8]; b.a += wrap(w[3] - b.a) * e; b.ext += (clamp(w[4], BMIN, BMAX) - b.ext) * e; b.cy += wrap(w[5] - b.cy) * e; b.yc += (clamp(w[6], 1.5, 7) - b.yc) * e; pose(b); return v; }
      v.x += (w[1] - v.x) * e; v.z += (w[2] - v.z) * e; if (Math.hypot(w[1] - v.x, w[2] - v.z) > 20) { v.x = w[1]; v.z = w[2]; } v.h += wrap(w[3] - v.h) * e; v.y = env.height(v.x, v.z); v.v = w[4]; v.st = w[5]; v.up += (clamp(w[6], 0.8, 7) - v.up) * e; v.with = w[7]; v.s1 = w[8]; pose(v); return v;
    },
    clear() { for (const id of [...others.keys()]) api.friend(id, null, 0); }, hideAll(v) { hid = v; root.visible = !v; if (still) still.visible = !v; }, pose, mouthOf, bar,
  };
  return api;
}

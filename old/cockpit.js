// The cockpit: the real inside of each aircraft, drawn on top of the world as its own small scene
// with the pilot's eye at 0,0,0 looking along -Z. The stick, levers, needles and screens follow the
// flight, and the levers can be dragged: they read and write the same settings as the buttons.
import * as THREE from 'https://cdnjs.cloudflare.com/ajax/libs/three.js/0.160.0/three.module.min.js';
import { loadModel, dropModel } from './models.js';
import { PAGES } from './screens.js';
import { mod } from './gfx.js';
import { role } from './systems.js';
import { SEATS } from './seats.js';
import { makePane } from './pane.js';
import { cduKey } from './cdu.js';
import { cutUp } from './cells.js';

const DEG = Math.PI / 180, clamp = (x, a, b) => (x < a ? a : x > b ? b : x);
export const INSIDE = { c172: 'c172', f16: 'f16', f22: 'f22', f35: 'f35', a388: 'a388', a359: 'a388', b77w: 'b77w', b2: 'b2', sr71: 'sr71', conc: 'conc', mig29: 'mig29', su35: 'su35', a225: 'a225', b789: 'b789' };      // the A350 borrows the A380's flight deck
const LOOK = {   // where the instrument and lever cameras point: right, up (radians), zoom
  c172: { instr: [0.1, -0.42, 1.5], levers: [0.42, -0.72, 1.7] }, f16: { instr: [0, -0.62, 1.45], levers: [-0.92, -0.86, 1.25] }, f22: { instr: [0, -0.55, 1.35], levers: [-0.8, -0.95, 1.4] }, f35: { instr: [0, -0.5, 1.35], levers: [-0.85, -0.85, 1.4] },
  a388: { instr: [0.06, -0.6, 1.5], levers: [0.95, -0.95, 1.4] }, a359: { instr: [0.06, -0.6, 1.5], levers: [0.95, -0.95, 1.4] }, b77w: { instr: [0.1, -0.44, 1.5], levers: [0.85, -0.72, 1.4] }, b2: { instr: [0, -0.58, 1.35], levers: [-0.72, -0.98, 1.4] }, sr71: { instr: [0, -0.56, 1.35], levers: [-0.72, -0.98, 1.4] }, mig29: { instr: [0, -0.56, 1.35], levers: [-0.72, -0.98, 1.4] }, su35: { instr: [0, -0.56, 1.35], levers: [-0.72, -0.98, 1.4] }, b789: { instr: [0.1, -0.42, 1.5], levers: [0.80, -0.80, 1.4] }, a225: { instr: [0.1, -0.50, 1.4], levers: [0.86, -0.80, 1.4] }, conc: { instr: [0.1, -0.50, 1.4], levers: [0.86, -0.80, 1.4] },
};
// where the lamps are, and the colour of the lit lettering
const NIGHT = {
  c172: { dome: [0.2, 0.42, 0.35], flood: [[0.05, -0.08, -0.42], [0.42, -0.08, -0.42]], warm: 0xff7a50, ink: [1, 0.62, 0.42] }, f16: { dome: [0, 0.2, 0.55], soft: 0.4, flood: [[-0.22, -0.18, -0.45], [0.22, -0.18, -0.45]], warm: 0xc8ffc8, ink: [0.55, 1, 0.6] }, f22: { dome: [0, 0.2, 0.6], soft: 0.4, flood: [[-0.25, -0.18, -0.45], [0.25, -0.18, -0.45]], warm: 0xa8ffb0, ink: [0.55, 1, 0.62] }, f35: { dome: [0, 0.2, 0.6], soft: 0.4, flood: [[-0.25, -0.2, -0.45], [0.25, -0.2, -0.45]], warm: 0xb8ffc0, ink: [0.6, 1, 0.66] },
  b789: { dome: [0.57, 0.62, 0.55], flood: [[0.10, -0.26, -0.42], [1.04, -0.26, -0.42]], warm: 0xffd2a0, ink: [1, 0.94, 0.82] },
  a225: { dome: [0.52, 0.30, 0.6], flood: [[0.05, -0.32, -0.55], [0.99, -0.32, -0.55]], warm: 0xff8f68, ink: [1, 0.66, 0.46] },
  conc: { dome: [0.52, 0.30, 0.6], flood: [[0.05, -0.32, -0.55], [0.99, -0.32, -0.55]], warm: 0xffb080, ink: [1, 0.86, 0.66] },
  sr71: { dome: [0, 0.16, 0.25], soft: 0.5, flood: [[-0.22, -0.26, -0.50], [0.22, -0.26, -0.50]], warm: 0xff8a60, ink: [1, 0.55, 0.36] },
  su35: { dome: [0, 0.2, 0.45], soft: 0.5, flood: [[-0.22, -0.26, -0.50], [0.22, -0.26, -0.50]], warm: 0xff7a5a, ink: [1, 0.50, 0.34] },
  mig29: { dome: [0, 0.2, 0.45], soft: 0.5, flood: [[-0.22, -0.26, -0.50], [0.22, -0.26, -0.50]], warm: 0xff7a5a, ink: [1, 0.50, 0.34] },
  b2: { dome: [0.66, 0.38, 0.1], flood: [[0, -0.30, -0.62], [1.32, -0.30, -0.62]], warm: 0xbfe8c8, ink: [0.72, 1, 0.80] },
  a388: { dome: [0.56, 0.62, 0.55], flood: [[0.10, -0.32, -0.40], [1.02, -0.32, -0.40]], warm: 0xffdcb0, ink: [1, 0.93, 0.80] }, b77w: { dome: [0.57, 0.62, 0.55], flood: [[0.10, -0.26, -0.42], [1.04, -0.26, -0.42]], warm: 0xffd2a0, ink: [1, 0.94, 0.82] },
};
// big things you can tap: the side windows
// the door behind the pilots is part of one big shape: these boxes say which piece of it is the door [left, right, bottom, top, front, back], measured from the captain's eyes
const LEAF = { b789: [-0.256, 0.392, -1.18, 0.475, 0.845, 0.88], b77w: [-0.36, 0.165, -1.20, 0.63, 1.33, 1.60], a388: [-0.325, 0.237, -1.225, 0.505, 1.44, 1.62] };
const PANES = { c172: [['Open/Close Left Window', [-0.31, -0.13, 0.06], 0.2], ['Open/Close Right Window', [0.73, -0.13, 0.06], 0.2]] };
export const seatView = (id, part) => (LOOK[id] || LOOK.c172)[part];
const interp = (t, x) => { if (x <= t[0][0]) return t[0][1]; for (let i = 1; i < t.length; i++) if (x <= t[i][0]) { const [a, u] = t[i - 1], [b, v] = t[i]; return u + (v - u) * (x - a) / (b - a || 1); } return t[t.length - 1][1]; };
const amount = (r, x) => { let y = r.tab ? interp(r.tab, x) : r.o + r.f * x; if (r.mn !== undefined) y = Math.max(y, r.mn); if (r.mx !== undefined) y = Math.min(y, r.mx); return y; };

// controls: [{ id, get() -> 0..1, set(v), toggle }] for power, speed brake, flaps, brakes, trim and gear
// All small switches are one drawing. Each corner knows which switch it belongs to, and a small table says where that switch is now.
function swMaterial(base, table, s, mn) {
  const m = base.clone(); m.onBeforeCompile = null; const old = base.onBeforeCompile;
  return mod(m, base.customProgramCacheKey() + 'sw', sh => { if (old) old(sh); sh.uniforms.tSw = { value: table }; sh.uniforms.uS = { value: s }; sh.uniforms.uO = { value: new THREE.Vector3(...mn) };
    sh.vertexShader = sh.vertexShader.replace('#include <common>', '#include <common>\nattribute float sw;uniform highp sampler2D tSw;uniform float uS;uniform vec3 uO;mat4 swM(){int r=int(sw+.5);return mat4(texelFetch(tSw,ivec2(0,r),0),texelFetch(tSw,ivec2(1,r),0),texelFetch(tSw,ivec2(2,r),0),texelFetch(tSw,ivec2(3,r),0));}')
      .replace('#include <beginnormal_vertex>', '#include <beginnormal_vertex>\nmat4 swm=swM();objectNormal=mat3(swm)*objectNormal;').replace('#include <begin_vertex>', '#include <begin_vertex>\ntransformed=((swm*vec4(position*uS+uO,1.)).xyz-uO)/uS;'); });
}
const TOUCH = typeof matchMedia !== 'undefined' && matchMedia('(pointer:coarse)').matches;      // tablets are quicker with screens drawn in ordinary memory
export function buildCockpit(id, controls, sys) {
  let cover = null; const FACES = [[1, 0, 0], [-1, 0, 0], [0, 1, 0], [0, -1, 0], [0, 0, 1], [0, 0, -1]];
  const file = INSIDE[id] + '-in', scene = new THREE.Scene(), camera = new THREE.PerspectiveCamera(68, 1, 0.05, 30); camera.rotation.order = 'YXZ'; let base = 68, ready = false, gone = false;
  const sun = new THREE.DirectionalLight(0xffffff, 1); sun.castShadow = true; sun.shadow.mapSize.set(1024, 1024); Object.assign(sun.shadow.camera, { left: -1.9, right: 1.9, top: 1.9, bottom: -1.9, near: 0.5, far: 9 }); sun.shadow.bias = -0.0022; sun.shadow.normalBias = 0.014; sun.shadow.autoUpdate = false; const fill = new THREE.HemisphereLight(0xcfdcf0, 0x8d8a84, 0); scene.add(sun, sun.target, fill);
  // night light: a dome lamp in the ceiling and a soft flood under the glareshield. The lettering has its own lamps behind it
  const GL = NIGHT[INSIDE[id]] || NIGHT.b77w, dome = new THREE.PointLight(0xffe9cc, 0, 6, 2), flood = GL.flood.map(q => { const l = new THREE.PointLight(GL.warm, 0, 2.6, 2); l.position.set(...q); return l; }); dome.position.set(...GL.dome); scene.add(dome, ...flood); const pane = makePane(INSIDE[id]); scene.add(pane.mesh);
  const val = { ias: 0, mach: 0, alt: 0, vs: 0, vsf: 0, roll: 0, pitch: 0, hdg: 0, turn: 0, slip: 0, elev: 0, ail: 0, rud: 0, thr: 0, flaps: 0, gear: 1, spoil: 0, trim: 0, brake: 0, winL: 0, winR: 0, doorL: 0, doorR: 0, rpm: 0, n1: 20, n2: 60, 0: 0 };
  let airWas = NaN, SW = [], movers = [], tab = null, table = null, press = []; const glow = [];
  const parts = [], screens = [], levers = {}, m = new THREE.Matrix4(), t1 = new THREE.Matrix4(), ax = new THREE.Vector3(), pt = new THREE.Vector3(), lastSun = new THREE.Vector3(), ax4 = new THREE.Quaternion(), root = new THREE.Group(); scene.add(root); let turn = 0, age = 0, lit = 1;
  // where a part sits for given figures: every rule in turn, the first one outermost
  const place = (an, v, out) => { out.identity(); for (const r of an) { const y = amount(r, v[r.ch] || 0); if (r.k === 'r') { t1.makeTranslation(r.c[0], r.c[1], r.c[2]); out.multiply(t1); t1.makeRotationAxis(ax.set(...r.a), y * DEG); out.multiply(t1); t1.makeTranslation(-r.c[0], -r.c[1], -r.c[2]); } else t1.makeTranslation(r.a[0] * y, r.a[1] * y, r.a[2] * y); out.multiply(t1); } return out; };
  // take the door out of the wall, so that it can swing
  const leaf = new THREE.Group(); leaf.name = 'leaf'; { const L = LEAF[INSIDE[id]]; if (L) { leaf.position.set(L[0] + 0.017, 0, L[4] + 0.02); root.add(leaf); }
    if (id === 'conc' || id === 'a225') { const a = new THREE.MeshStandardMaterial({ color: 0x9aa09a, roughness: 0.7 }), b = new THREE.MeshStandardMaterial({ color: 0x8a9092, roughness: 0.35, metalness: 0.9 }), m = (g, c, x, y, z) => { const o = new THREE.Mesh(g, c); o.position.set(x, y, z); o.receiveShadow = true; o.layers.enable(1); leaf.add(o); }; leaf.position.set(0.177, 0, 3.30); root.add(leaf); m(new THREE.BoxGeometry(0.626, 1.52, 0.035), a, 0.313, -0.42, 0); m(new THREE.BoxGeometry(0.40, 0.50, 0.006), b, 0.313, -0.88, -0.019); m(new THREE.CylinderGeometry(0.009, 0.009, 0.12, 12).rotateZ(Math.PI / 2), b, 0.53, -0.42, -0.045); m(new THREE.CylinderGeometry(0.009, 0.009, 0.12, 12).rotateZ(Math.PI / 2), b, 0.53, -0.42, 0.045); } }
  function cutLeaf(o, q) {
    const L = LEAF[INSIDE[id]], g = o.geometry, p = g.attributes.position, I = g.index; if (!I) return; const inn = new Uint8Array(p.count); for (let i = 0; i < p.count; i++) { const a = p.getX(i) * q.s + q.mn[0], b = p.getY(i) * q.s + q.mn[1], c = p.getZ(i) * q.s + q.mn[2]; inn[i] = a > L[0] && a < L[1] && b > L[2] && b < L[3] && c > L[4] && c < L[5] ? 1 : 0; } const A = [], B = [], cut = [];
    // a plate that also closes the doorway behind the door: only what lies round the opening stays. Every corner is a mix of the old three
    const hole = (T, X, Y) => { let P = [[1, 0, 0], [0, 1, 0], [0, 0, 1]]; const at = (w, V) => w[0] * V[0] + w[1] * V[1] + w[2] * V[2], clip = (Q, V, lim, sg) => { const out = []; Q.forEach((a, i) => { const b = Q[(i + 1) % Q.length], da = (at(a, V) - lim) * sg, db = (at(b, V) - lim) * sg; if (da >= 0) out.push(a); if (da * db < 0) { const t = da / (da - db); out.push(a.map((x, k) => x + (b[k] - x) * t)); } }); return out; }; for (const [V, lim, sg] of [[X, L[0] + 0.01, -1], [X, L[1] - 0.01, 1], [Y, L[2], -1], [Y, L[3] - 0.01, 1]]) { const part = clip(P, V, lim, sg); if (part.length > 2) for (let i = 2; i < part.length; i++) cut.push([T, part[0], part[i - 1], part[i]]); P = clip(P, V, lim, -sg); if (P.length < 3) return; } };
    for (let i = 0; i < I.count; i += 3) { const a = I.getX(i), b = I.getX(i + 1), c = I.getX(i + 2); if (inn[a] && inn[b] && inn[c]) { B.push(a, b, c); continue; } const T = [a, b, c], X = T.map(t => p.getX(t) * q.s + q.mn[0]), Y = T.map(t => p.getY(t) * q.s + q.mn[1]), Z = T.map(t => p.getZ(t) * q.s + q.mn[2]), nz = (X[1] - X[0]) * (Y[2] - Y[0]) - (X[2] - X[0]) * (Y[1] - Y[0]), big = Math.hypot(nz, (Y[1] - Y[0]) * (Z[2] - Z[0]) - (Y[2] - Y[0]) * (Z[1] - Z[0]), (Z[1] - Z[0]) * (X[2] - X[0]) - (Z[2] - Z[0]) * (X[1] - X[0]));
      if (Math.min(...Z) > L[4] - 0.03 && Math.abs(nz) > big * 0.6 && Math.min(...X) < L[1] - 0.03 && Math.max(...X) > L[0] + 0.03 && Math.min(...Y) < L[3] - 0.03 && Math.max(...Y) > L[2] + 0.03) hole(T, X, Y); else A.push(a, b, c); } if (!B.length && !cut.length) return;
    const part = J => { const n = new THREE.BufferGeometry(); for (const k in g.attributes) n.setAttribute(k, g.attributes[k]); n.setIndex(new THREE.BufferAttribute(p.count > 65535 ? new Uint32Array(J) : new Uint16Array(J), 1)); n.boundingSphere = g.boundingSphere; n.boundingBox = g.boundingBox; return n; }; o.geometry = part(A);
    if (cut.length) { const n = new THREE.BufferGeometry(); for (const k in g.attributes) { const s0 = g.attributes[k], S = s0.itemSize, arr = new (s0.array || s0.data.array).constructor(cut.length * 3 * S), get = (i, c) => (s0.isInterleavedBufferAttribute ? s0.data.array[i * s0.data.stride + s0.offset + c] : s0.array[i * S + c]); cut.forEach(([T, ...w], j) => w.forEach((m, u) => { for (let c = 0; c < S; c++) { const x = m[0] * get(T[0], c) + m[1] * get(T[1], c) + m[2] * get(T[2], c); arr[(j * 3 + u) * S + c] = arr instanceof Float32Array ? x : Math.round(x); } })); n.setAttribute(k, new THREE.BufferAttribute(arr, S, s0.normalized)); } const m2 = new THREE.Mesh(n, o.material); m2.position.copy(o.position); m2.scale.copy(o.scale); m2.receiveShadow = true; m2.castShadow = o.castShadow; m2.frustumCulled = false; m2.renderOrder = o.renderOrder; if (q.mat !== 'decal') m2.layers.enable(1); o.parent.add(m2); } if (!B.length) return; const m = new THREE.Mesh(part(B), o.material); m.position.copy(o.position).sub(leaf.position); m.scale.copy(o.scale); m.castShadow = o.castShadow; m.receiveShadow = true; m.frustumCulled = false; m.renderOrder = o.renderOrder; m.userData.leaf = true; if (q.mat !== 'decal' && q.part !== 'sw') m.layers.enable(1); leaf.add(m);
  }
  const loaded = loadModel(file).then(M => {
    if (gone) return; const node = { body: root };
    const near = { b77w: 0.10, a388: 0.17 }[INSIDE[id]] || 0; for (const p of M.parts) { for (const r of p.an || []) if (near && r.ch === 'rud' && r.k === 't' && !r.set) { r.o += near * Math.sign(r.a[2]); r.set = 1; } const g = node[p.name] = new THREE.Group(); g.matrixAutoUpdate = false; root.add(g); parts.push({ g, an: p.an, key: '', name: p.name }); }
    SW = (M.switches || []).map(w => ({ ...w, v: w.i || (Array.isArray(w.v) ? w.v[0] : 0), now: w.i || 0, role: role(w, INSIDE[id] === 'a388'), c3: new THREE.Vector3(...w.c), mv: [], list: Array.isArray(w.v) ? w.v : null })); movers = (M.movers || []).map((q, i) => ({ an: q.an, s: q.s, row: i + 1 })); movers.forEach(q => { q.on = q.an.some(r => /^(win|door)/.test(r.ch)); SW[q.s].mv.push(q); }); for (const [label, c, r] of PANES[id] || []) { const w = { label, c, r, k: 'm', prop: '', v: 0, now: 0, mv: [], c3: new THREE.Vector3(...c), pane: 1 }; w.role = role(w); SW.push(w); }
    tab = new Float32Array((movers.length + 1) * 16); for (let r = 0; r <= movers.length; r++) for (let d = 0; d < 4; d++) tab[r * 16 + d * 5] = 1; table = new THREE.DataTexture(tab, 4, movers.length + 1, THREE.RGBAFormat, THREE.FloatType); table.needsUpdate = true;
    for (const w of SW) { const v = w.role && sys ? sys.read(w.role) : null; if (v !== null && v !== undefined) w.v = w.k === 'a' && (w.role === 'dome' || w.role === 'panel') ? w.lo + v * (w.hi - w.lo) : v; w.now = NaN; }
    if (M.mats.glow && !M.mats.glow.map) { M.mats.glow.emissive.setScalar(0); glow.push(M.mats.glow); }
    for (const k of ['sheet', 'decal']) if (M.mats[k] && M.mats[k].map) { M.mats[k].emissiveMap = M.mats[k].map; M.mats[k].emissive.setScalar(0); glow.push(M.mats[k]); }
    for (const q of M.meshes) { const o = new THREE.Mesh(q.g, q.part === 'sw' ? swMaterial(M.mats[q.mat], table, q.s, q.mn) : M.mats[q.mat]); if (q.part === 'sw') glow.push(o.material); o.position.set(...q.mn); o.scale.setScalar(q.s); o.castShadow = q.part === 'body'; o.receiveShadow = true; o.frustumCulled = false; if (q.mat === 'decal') { o.renderOrder = 2; o.material.polygonOffset = true; o.material.polygonOffsetFactor = -2; o.material.polygonOffsetUnits = -10; } (node[q.part] || root).add(o); if (LEAF[INSIDE[id]] && (q.part === 'body' || !node[q.part])) cutLeaf(o, q); if (q.mat !== 'decal' && q.part !== 'sw') o.layers.enable(1); if (q.part === 'body' || !node[q.part]) cutUp(o); }
    for (const s of M.screens || []) {
      const W = s.page.startsWith('wide') ? 1024 : s.page === 'hud' ? 640 : 512, c = document.createElement('canvas'); c.width = W; c.height = Math.max(64, Math.round(W * s.h / s.w)); const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = 8; t.generateMipmaps = s.page !== 'hud'; if (s.page === 'hud') t.minFilter = THREE.LinearFilter;
      const same = screens.find(x => x.page === s.page && s.page !== 'hud'), tex = same ? same.t : t, mat = new THREE.MeshBasicMaterial({ map: tex, transparent: s.page === 'hud', depthWrite: s.page !== 'hud', blending: s.page === 'hud' ? THREE.AdditiveBlending : THREE.NormalBlending, fog: false, side: THREE.DoubleSide });
      const o = new THREE.Mesh(new THREE.PlaneGeometry(s.w, s.h), mat), r = new THREE.Vector3(...s.r), u = new THREE.Vector3(...s.u); o.matrixAutoUpdate = false; o.matrix.makeBasis(r, u, new THREE.Vector3().crossVectors(r, u)).setPosition(...s.c); if (s.page === 'hud') o.renderOrder = 9; root.add(o);
      screens.push({ page: s.page, last: -1e9, every: { hud: 32, pfd: 55, ded: 200, nd: 190, eng: 240, map: 400, wideL: 90, wideR: 160, tdi: 110, teb: 500, num0: 300, num1: 300, num2: 300, num3: 300, num4: 300, com1: 2000, com2: 2000 }[s.page] || 450, g: c.getContext('2d', TOUCH ? { willReadFrequently: true } : undefined), c, t: tex, mat, own: !same, vw: W, vh: c.height, k: 1, ask: 1, askN: 0, c3: new THREE.Vector3(...s.c), q: { w: s.w, h: s.h, dist: Math.abs(s.c[2]), x: s.c[0], y: s.c[1] } });
    }
    // the flight computer: two small screens between the seats in the 777, the two lower ones in the Airbus
    if (sys && sys.cdu) {
      const CD = { b77w: [[0.386, -0.6165, -0.7795], [0.7555, -0.6165, -0.7795]] }[INSIDE[id]];
      if (CD) { const W = 512, w = 0.110, h = 0.0795, c = document.createElement('canvas'); c.width = W; c.height = Math.round(W * h / w); const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = 8; const u = new THREE.Vector3(0, 0.543, -0.8397), r = new THREE.Vector3(1, 0, 0), n = new THREE.Vector3().crossVectors(r, u); CD.forEach((q, i) => { const mat = new THREE.MeshBasicMaterial({ map: t, fog: false }), o = new THREE.Mesh(new THREE.PlaneGeometry(w, h), mat); o.matrixAutoUpdate = false; o.matrix.makeBasis(r, u, n).setPosition(q[0] + n.x * 0.0016, q[1] + n.y * 0.0016, q[2] + n.z * 0.0016); root.add(o); screens.push({ page: 'cdu', last: -1e9, every: 260, g: i ? screens[screens.length - 1].g : c.getContext('2d', TOUCH ? { willReadFrequently: true } : undefined), c, t, mat, own: !i, vw: W, vh: c.height, k: 1, ask: 1, askN: 0, c3: new THREE.Vector3(...q), q: { w, h, dist: Math.abs(q[2]), x: q[0], y: q[1] } }); }); }
      for (const S of M.screens || []) if (S.page === 'fms') { const r = new THREE.Vector3(...S.r), u = new THREE.Vector3(...S.u); for (const sd of [-1, 1]) for (let i = 0; i < 6; i++) { const y = 0.5 - (3 + i * 2) * (1 / 14.4), c = new THREE.Vector3(...S.c).addScaledVector(r, sd * S.w * 0.36).addScaledVector(u, y * S.h); SW.push({ prop: '', label: 'Btn side ' + (sd < 0 ? 'l' : 'r') + ' ' + (i + 1), k: 'm', c: c.toArray(), r: 0.012, v: 0, now: 0, mv: [], c3: c, role: null }); } }
      for (const s of screens) if (s.page === 'fms') { s.page = 'cdu'; s.every = 260; } for (const w of SW) w.cdu = cduKey(w.label);
    }
    // find each lever's grip: the point that travels furthest from its hinge
    for (const c of controls) {
      let best = null; for (const p of parts) { const i = p.an.findIndex(r => r.ch === c.id); if (i < 0) continue; const r = p.an[i], v = new THREE.Vector3(), far = new THREE.Vector3(); let fd = -1, n = 0; const mid = new THREE.Vector3();
        p.g.children.forEach(o => { const a = o.geometry.attributes.position; for (let j = 0; j < a.count; j += 3) { v.fromBufferAttribute(a, j).multiplyScalar(o.scale.x).add(o.position); mid.add(v); n++; pt.copy(v).sub(ax.set(...r.c)); ax.set(...r.a); const d = r.k === 'r' ? pt.cross(ax).length() : 0; if (d > fd) { fd = d; far.copy(v); } } });
        if (!n) continue; const grip = r.k === 'r' ? far : mid.divideScalar(n), A = new THREE.Vector3(), B = new THREE.Vector3(); c.lo ??= 0; A.copy(grip).applyMatrix4(place(p.an, { ...val, [c.id]: c.lo }, m)); B.copy(grip).applyMatrix4(place(p.an, { ...val, [c.id]: 1 }, m)); const L = A.distanceTo(B); if (L > 0.004 && (!best || L > best.L)) best = { c, p, grip, L }; }
      if (best) levers[c.id] = best;
    }
    ready = true; for (const p of parts) p.key = '';
  }).catch(e => console.warn('cockpit', e));

  const chv = (c, t) => (c.id === 'trim' ? t * 2 - 1 : t);
  const px = (L, t) => { pt.copy(L.grip).applyMatrix4(place(L.p.an, { ...val, [L.c.id]: chv(L.c, t) }, m)); pt.project(camera); return [(pt.x + 1) / 2 * innerWidth, (1 - pt.y) / 2 * innerHeight, pt.z]; };
  const nearest = (L, x, y) => { let b = 1e9, bt = 0; for (let i = 0; i <= 24; i++) { const [a, c, z] = px(L, i / 24); if (z > 1) continue; const d = Math.hypot(a - x, c - y); if (d < b) { b = d; bt = i / 24; } } return [b, bt]; };
  // A screen is drawn with as many dots as it covers on your glass: far away few, close up or zoomed in many, so the figures stay sharp
  const dpr = Math.min(typeof devicePixelRatio === 'number' ? devicePixelRatio : 1, 2);
  function fit(s) {
    let best = 0; for (const q of screens) if (q.t === s.t) { pt.copy(q.c3).sub(camera.position); const far = Math.max(0.12, pt.length()), front = pt.applyQuaternion(ax4.copy(camera.quaternion).invert()).z < -0.5 * far; best = Math.max(best, (front ? 1 : 0.35) * q.q.w / far * innerHeight * dpr / (2 * Math.tan(camera.fov * DEG / 2))); }
    const top = s.page === 'hud' ? 2 : TOUCH ? 2.5 : 3, want = Math.min(top, best / s.vw * 1.1), k = [0.75, 1, 1.5, 2, 2.5, 3].find(v => v >= want) || top; if (k === s.k) { s.askN = 0; return; } if (s.ask !== k) { s.ask = k; s.askN = 0; return; } if (++s.askN < 2) return;
    s.k = k; s.askN = 0; s.c.width = Math.round(s.vw * k); s.c.height = Math.round(s.vh * k); s.t.dispose();
  }
  const paint = (s, d, now) => { s.last = now; fit(s); s.g.setTransform(s.k, 0, 0, s.k, 0, 0); if (s.page === 'cdu') { if (sys && sys.cdu) { s.ver = sys.cdu.version; sys.cdu.draw(s.g, s.vw, s.vh); } } else PAGES[s.page](s.g, s.vw, s.vh, d, s.q); s.t.needsUpdate = true; };
  const pt2 = new THREE.Vector3(), api = {
    scene, root, leaf, camera, mask: true, levers, loaded, id, val, fill: { f16: 2.4, a388: 4.2, a359: 4.2, c172: 1.8, b77w: 1.6, b789: 2.6 }[id] || 1.1, get ready() { return ready; }, seats: SEATS[id] || SEATS.c172,
    // Is the cockpit in the way when you look there? d: a direction in the plane's axes. The answer comes from a small picture all round the
    // eyes (six sides of 40 by 40), drawn once for every seat, so asking costs next to nothing
    hides(d, r) {
      const at = camera.position, far = cover ? cover.at.distanceTo(at) : 9; if (far > (cover && performance.now() - cover.t < 1500 ? 0.6 : 0.16)) {
        const n = 40, rt = new THREE.WebGLRenderTarget(n, n), cam = new THREE.PerspectiveCamera(90, 1, 0.04, 30), sc = new THREE.Scene(), was = r.getRenderTarget(), auto = r.autoClear, col = r.getClearColor(new THREE.Color()), al = r.getClearAlpha(), side = []; sc.overrideMaterial = new THREE.MeshBasicMaterial({ side: THREE.DoubleSide }); sc.children.push(root); cam.position.copy(at); r.autoClear = false;
        for (const f of FACES) { cam.up.set(0, f[1] ? 0 : 1, f[1] ? 1 : 0); cam.lookAt(pt.set(...f).add(at)); cam.updateMatrixWorld(); const b = new Uint8Array(n * n * 4); r.setRenderTarget(rt); r.setClearColor(0, 0); r.clear(); r.render(sc, cam); r.readRenderTargetPixels(rt, 0, 0, n, n, b); side.push([b, cam.matrixWorldInverse.clone()]); }
        r.setRenderTarget(was); r.autoClear = auto; r.setClearColor(col, al); rt.dispose(); sc.overrideMaterial.dispose(); sc.children.length = 0; cover = { at: at.clone(), t: performance.now(), side, n };
      }
      const a = [Math.abs(d.x), Math.abs(d.y), Math.abs(d.z)], k = a[0] > a[1] && a[0] > a[2] ? (d.x > 0 ? 0 : 1) : a[1] > a[2] ? (d.y > 0 ? 2 : 3) : d.z > 0 ? 4 : 5, [b, m] = cover.side[k]; pt.copy(d).transformDirection(m); const n = cover.n, x = Math.min(n - 1, Math.floor((pt.x / -pt.z + 1) / 2 * n)), y = Math.min(n - 1, Math.floor((pt.y / -pt.z + 1) / 2 * n)); return b[(Math.max(0, y) * n + Math.max(0, x)) * 4 + 3] > 127;
    },
    // where a spot on a moving part is now
    at(name, p) { const g = root.getObjectByName ? parts.find(q => q.name === name) : null; return g ? p.applyMatrix4(g.g.matrix) : p; },
    turn(name, v) { const g = parts.find(q => q.name === name); return g ? v.transformDirection(g.g.matrix) : v; },
    // where a finger goes for a switch, or for the lever that belongs to a control
    poke(w, out) { if (w.c3) return out.copy(w.c3); const L = levers[w]; return L ? out.copy(L.grip).applyMatrix4(L.p.g.matrix) : null; },
    // the same sun and sky as outside. q: which way the plane points
    light(exposure, sunDir, sunLight, env, q) {
      scene.environment = env; sun.color.copy(sunLight.color); sun.intensity = sunLight.intensity; fill.intensity = 0.9 * api.fill / exposure * Math.min(1, 1.6 / exposure + 0.04); pt.copy(sunDir).applyQuaternion(q.clone().invert()); if (pt.angleTo(lastSun) > 0.004 || ++age > 20) { lastSun.copy(pt); age = 0; sun.position.copy(pt).multiplyScalar(4.5); sun.updateMatrixWorld(); sun.shadow.needsUpdate = true; }
      const k = 1 / exposure, up = sys ? (sys.power() ? 1 : 0) : 1; lit += (up - lit) * 0.12; for (const s of screens) s.mat.color.setScalar((s.page === 'hud' ? 2.2 : 0.62) * k * lit);
      const day = Math.min(1, 1.2 / exposure), P1 = sys ? sys.panel : 0.6, e = lit * (0.05 * day + (0.12 + 1.15 * P1) * (1 - day)) * k; for (const m of glow) m.emissive.setRGB(e * GL.ink[0], e * GL.ink[1], e * GL.ink[2]);
      const D1 = sys ? sys.dome * lit : 0, F1 = sys ? (sys.flood ?? 0.35) * lit : 0; dome.intensity = D1 * 4.6 * k; fill.intensity += D1 * 0.30 * k + (1 - day) * 0.004 * k; for (const l of flood) l.intensity = (GL.soft || 1) * (F1 * 0.62 * (1 - day * 0.92) + D1 * 0.1) * k; api.glow = (F1 * 0.25 + D1) * k * 0.6 + 0.35 * day;
    },
    glass(q, sunDir, sunLight, sky, rain, blow, dt) { pane.update(camera, q, sunDir, sunLight.color, sunLight.intensity, sky, api.glow || 0, rain, blow, dt); }, glow: 0,
    look(head, zoom = 1) { camera.position.set(...head.at); camera.quaternion.copy(head.q); const f = 2 * Math.atan(Math.tan(base * DEG / 2) / zoom) / DEG; if (Math.abs(f - camera.fov) > 0.01) { camera.fov = f; camera.updateProjectionMatrix(); } },
    resize(aspect) { camera.aspect = aspect; camera.fov = base = 62; camera.updateProjectionMatrix(); },
    // the switch under the finger
    find(x, y) {
      if (!SW.length) return null; camera.updateMatrixWorld(); const d = new THREE.Vector3(x / innerWidth * 2 - 1, 1 - y / innerHeight * 2, 0.5).unproject(camera).sub(camera.position).normalize(); let best = null, bs = 1.35;
      for (const w of SW) { pt.copy(w.c3).sub(camera.position); const t = pt.dot(d); if (t < 0.08) continue; if (w.pane && t < 0) continue; const off = Math.sqrt(Math.max(0, pt.lengthSq() - t * t)), sc = off / (w.r + t * 0.013) + t * 0.12 + (w.pane ? 0.3 : 0); if (sc < bs) { bs = sc; best = w; } } return best;
    },
    // move it: a tap flips, steps or presses; dragging turns a knob. gives back what to say
    flip(w, drag) {
      if (w.cdu && sys && sys.cdu) { press.push({ w, t: 0.18 }); w.v = 1; sys.cdu.key(w.cdu); return ''; }
      let v = w.v, dir = 1; if (w.k === 't') v = w.v > 0.5 ? 0 : 1; else if (w.k === 'c') { const i = w.v0i = ((w.v0i ?? Math.max(0, w.v.indexOf ? 0 : w.vals ? w.vals.indexOf(w.v) : 0)) + 1); const V = w.list || [0, 1]; v = V[i % V.length]; }
      else if (w.k === 'a') { dir = drag || 1; const step = drag !== undefined ? Math.max(w.step, (w.hi - w.lo) / 60) * drag : w.hi - w.lo <= 6 && w.step >= 0.5 ? w.step : (w.hi - w.lo) / 5; v = w.v + step; if (v > w.hi + 1e-6) v = drag !== undefined && !w.wrap ? w.hi : w.lo; if (v < w.lo - 1e-6) v = w.wrap ? w.hi : w.lo; }
      else { press.push({ w, t: 0.22 }); w.v = 1; }
      if (w.k !== 'm') w.v = v; const say = w.role && sys ? sys.write(w.role, w.k === 'm' ? 1 : v, w, dir) : null; for (const q of SW) if (q !== w && q.role && q.role === w.role && q.k === w.k && q.k !== 'm') q.v = w.v;
      return say || w.label + (w.k === 't' ? (w.v > 0.5 ? ': on' : ': off') : w.k === 'a' ? ': ' + (w.hi - w.lo > 6 ? Math.round(w.v) : Math.round((w.v - w.lo) / (w.hi - w.lo) * 100) + '%') : w.k === 'c' ? ': position ' + ((w.v0i % (w.list || [0, 1]).length) + 1) : '');
    },
    // after a restart or a button outside: put the switches where the systems are
    agree() { if (!sys) return; for (const w of SW) { if (!w.role || w.k === 'm') continue; const v = sys.read(w.role); if (v === null || v === undefined) continue; if (w.k === 't') w.v = v > 0.5 ? 1 : 0; else if (w.role === 'mags' || w.role === 'mixture' || w.role === 'cutL' || w.role === 'cutR') w.v = v; } },
    // which way to look from a seat to see something
    toward(w, seat = 0) { const p = api.poke(w, new THREE.Vector3()); if (!p) return null; const a = (api.seats[seat] || api.seats[0]).at; p.x -= a[0]; p.y -= a[1]; p.z -= a[2]; return [Math.atan2(p.x, -p.z), Math.atan2(p.y, Math.hypot(p.x, p.z)), p.length()]; },
    // where it is on the screen now
    seen(w) { const p = api.poke(w, pt2); if (!p) return null; camera.updateMatrixWorld(); p.project(camera); return [(p.x + 1) / 2 * innerWidth, (1 - p.y) / 2 * innerHeight, p.z]; },
    get switches() { return SW; }, spot(w) { camera.updateMatrixWorld(); pt.copy(w.c3).project(camera); return [(pt.x + 1) / 2 * innerWidth, (1 - pt.y) / 2 * innerHeight, pt.z]; },
    work(dt) {
      for (const p of press) { p.t -= dt; if (p.t <= 0) p.w.v = 0; } press = press.filter(p => p.t > 0); let ch = false; const e = 1 - Math.exp(-dt * 22);
      const air = val.winL + val.winR * 3 + val.doorL * 7 + val.doorR * 11, moved = air !== airWas; airWas = air;
      for (const w of SW) { const to = +w.v || 0; if (w.now === to && !(moved && w.mv.some(q => q.on))) continue; w.now = Number.isFinite(w.now) && Math.abs(to - w.now) > 1e-3 * ((w.hi - w.lo) || 1) ? w.now + (to - w.now) * e : to; for (const q of w.mv) { place(q.an, { ...val, v: w.now, 0: 0 }, m); m.toArray(tab, q.row * 16); } ch = true; } if (ch) table.needsUpdate = true;
    },
    // the lever closest to the finger, if it is close enough
    pick(x, y) { camera.updateMatrixWorld(); let best = null, bd = Math.max(40, innerHeight * 0.055); for (const L of Object.values(levers)) { const [d] = nearest(L, x, y); if (d < bd) { bd = d; best = L; } } return best; },
    along(L, x, y) { camera.updateMatrixWorld(); return nearest(L, x, y)[1]; },
    where(i, t) { camera.updateMatrixWorld(); return levers[i] ? px(levers[i], t) : null; },
    handleAt(i) { return controls.find(c => c.id === i).get(); },
    // move the stick, levers and needles. v: live figures. An Airbus goes into reverse by pulling the thrust levers back past idle
    sync(v) { Object.assign(val, v); for (const c of controls) val[c.id] = chv(c, c.get()); if (v.rev > 0 && INSIDE[id] === 'a388') val.thr = -0.24 * v.rev; if (!ready) return; for (const p of parts) { let k = ''; for (const r of p.an) k += Math.round((val[r.ch] || 0) * (r.ch === 'hdg' || r.ch === 'roll' || r.ch === 'pitch' ? 20 : 400)) + ','; if (k !== p.key) { p.key = k; place(p.an, val, p.g.matrix); p.g.matrixWorldNeedsUpdate = true; } } },
    // redraw one screen at a time, so no frame has to draw them all
    // the attitude picture often, the others only as often as they change. Sending a screen to the graphics chip is slow on a tablet
    // the screens take turns, one in every picture. When you come in from outside they are all old or still black: then every one is drawn at once
    page(d) { if (!ready) return; const now = performance.now(); let s = null, b = 1; const old = screens.filter(q => q.own && now - q.last > Math.max(2500, q.every * 2)); if (old.length > 1) { for (const q of old) paint(q, d, now); return; } for (const q of screens) { if (!q.own) continue; const late = q.page === 'cdu' && sys.cdu.version !== q.ver ? 99 : (now - q.last) / q.every; if (late >= b) { b = late; s = q; } } if (s) paint(s, d, now); },
    dispose() { gone = true; pane.dispose(); for (const s of screens) { s.t.dispose(); s.mat.dispose(); } if (sun.shadow.map) sun.shadow.map.dispose(); if (table) table.dispose(); dropModel(file); },
  };
  return api;
}

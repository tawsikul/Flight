// Thrust reversers of the airliners. The back half of the engine cover slides back, and in the gap stand the cascades: rows of small
// curved blades that turn the cold air from the fan round, up, down and forwards. The hot middle of the engine keeps blowing back.
import * as THREE from 'https://cdnjs.cloudflare.com/ajax/libs/three.js/0.160.0/three.module.min.js';
import { makeSolid } from './solids.js';

// eng: which engines have one (the outer two of the A380 have none). z: where the cover parts, counted back from the fan. far: how far it slides.
// lo, hi: between these two lines, [height at z, slope], lies the piece that slides. r: where the cascades stand. cut: the skin has to be cut there
const SPEC = {
  b77w: { eng: ['fanL', 'fanR'], z: 2.47, end: 5.05, far: 0.74, lo: [1.62, -0.092], hi: [1.92, -0.10], r: [1.675, 1.775], out: 1.815, inn: 1.665, cut: true },
  a359: { eng: ['fanL', 'fanR'], z: 1.62, end: 4.8, far: 0.72, lo: [1.40, 0], hi: [2.06, 0], r: [1.56, 1.76], out: 1.955, inn: 1.47, cut: true },
  b789: { eng: ['fanL', 'fanR'], z: 1.62, end: 4.6, far: 0.70, lo: [1.34, 0], hi: [2.02, 0], r: [1.56, 1.74], out: 1.84, inn: 1.50, cut: true },
  a225: { eng: ['fanL0', 'fanL1', 'fanL2', 'fanR0', 'fanR1', 'fanR2'], z: 2.62, end: 4.6, far: 0.66, lo: [1.10, 0], hi: [1.58, 0], r: [1.24, 1.40], out: 1.455, inn: 1.18, cut: true },
  a388: { eng: ['fanL0', 'fanR0'], z: 1.89, end: 4.35, far: 0.70, lo: [1.25, 0], hi: [2.05, 0], r: [1.60, 1.76], out: 1.83, inn: 1.50, cut: true, drop: [1.60, 3.30, 1.50, 1.97], band: 1.795 },
};
export const hasRev = id => !!SPEC[id];
// takes the sliding covers out of the skin and makes parts of them, once for every kind of plane
export function cutRev(M, id) {
  const S = SPEC[id]; if (!S || M.rev) return; M.rev = []; const E = S.eng.map(n => { const p = M.parts.find(q => q.name === n); return p && { n: 'rev' + n.slice(3), p: p.p }; }).filter(Boolean), add = [];
  for (const m of M.meshes) {
    if (m.part !== 'body' || m.glass || /fan|gearpaint|pane/.test(m.mat) || (id !== 'a359' && m.mat !== (id === 'a225' ? 'wing' : id === 'b789' ? 'eng' : 'hull') && !S.drop)) continue; const skin = id === 'a359' || m.mat === (id === 'a225' ? 'wing' : id === 'b789' ? 'eng' : 'hull'); const g = m.g, P = g.attributes.position, I = g.index.array, keep = [], sets = E.map(() => []), front = [];
    const X = i => m.mn[0] + P.getX(i) * m.s, Y = i => m.mn[1] + P.getY(i) * m.s, Z = i => m.mn[2] + P.getZ(i) * m.s;
    for (let t = 0; t < I.length; t += 3) {
      let e = -1, over = false; const x0 = X(I[t]); for (let k = 0; k < E.length; k++) if (Math.abs(x0 - E[k].p[0]) < 2.3) e = k; if (e >= 0 && !skin) { const c = E[e].p, [a, b, r0, r1] = S.drop; let q = true; for (let k = 0; k < 3; k++) { const i = I[t + k], z = Z(i) - c[2], x = X(i) - c[0], y = Y(i) - c[1], r = Math.hypot(x, y); if (z < a || z > b || r < r0 || r > r1 || (y > 0 && Math.abs(x) < 0.5)) q = false; } if (q) continue; e = -1; }      // an old lining, just where the cascades go
      if (e >= 0) { const c = E[e].p; let ok = true, back = false, zs = []; for (let k = 0; k < 3; k++) { const i = I[t + k], z = Z(i) - c[2], r = Math.hypot(X(i) - c[0], Y(i) - c[1]), d = Math.max(0, z - S.z); zs.push(z); if (z > S.end || (!S.cut && z < S.z - 0.08) || z < -0.9 || r < S.lo[0] + S.lo[1] * d || r > S.hi[0] + S.hi[1] * d) ok = false; if (z > S.z + 0.01) back = true; } if (!ok || !back) e = -1; else if (S.cut && Math.min(...zs) < S.z - 0.01) over = true; }
      const T = [I[t], I[t + 1], I[t + 2]]; if (e < 0) { keep.push(...T); continue; } const w = T.map((_, k) => [0, 1, 2].map(q => (q === k ? 1 : 0))); if (!over) { sets[e].push([T, w]); continue; }
      // a triangle that lies across the joint is cut in two there
      const zc = E[e].p[2] + S.z, side = sg => { const out = []; for (let k = 0; k < 3; k++) { const a = w[k], b = w[(k + 1) % 3], da = (Z(T[k]) - zc) * sg, db = (Z(T[(k + 1) % 3]) - zc) * sg; if (da >= 0) out.push(a); if (da * db < 0) { const f = da / (da - db); out.push(a.map((v, q) => v + (b[q] - v) * f)); } } return out; };
      for (const [sg, L] of [[1, sets[e]], [-1, front]]) { const q = side(sg); for (let k = 2; k < q.length; k++) L.push([T, [q[0], q[k - 1], q[k]]]); }
    }
    if (!sets.some(L => L.length) && keep.length === I.length) continue;
    const make = L => { const n = new THREE.BufferGeometry(); for (const k in g.attributes) { const a = g.attributes[k], N = a.itemSize, o = new Float32Array(L.length * 3 * N); L.forEach(([T, w], j) => w.forEach((v, c) => { for (let q = 0; q < N; q++) o[(j * 3 + c) * N + q] = v[0] * a.getComponent(T[0], q) + v[1] * a.getComponent(T[1], q) + v[2] * a.getComponent(T[2], q); })); n.setAttribute(k, new THREE.BufferAttribute(o, N)); } n.setIndex([...Array(L.length * 3).keys()]); n.computeBoundingSphere(); return n; };
    const n = new THREE.BufferGeometry(); for (const k in g.attributes) n.setAttribute(k, g.attributes[k]); n.setIndex(keep); n.boundingSphere = g.boundingSphere; n.boundingBox = g.boundingBox; m.g = n;
    sets.forEach((L, k) => { if (L.length) add.push({ ...m, part: E[k].n, g: make(L) }); }); if (front.length) add.push({ ...m, g: make(front) });
  }
  M.meshes.push(...add); for (const e of E) { M.parts.push({ name: e.n, p: e.p }); M.rev.push(e.n); }
}
// the cascades, and dark walls so you do not look through the engine. Everything counted from the middle of the fan
let made = {}; export function cascade(id) {
  if (!made[id]) made[id] = shape(id); const c = made[id]; return { still: c.still.clone(), moves: c.moves.clone(), always: c.always && c.always.clone(), far: c.far };
}
function shape(id) {
  const S = SPEC[id], K = makeSolid(), G = new THREE.Group(), H = makeSolid(), [r0, r1] = S.r, L = S.far - 0.04, gap = 0.30, arcs = [[Math.PI / 2 + gap, Math.PI * 1.5 - 0.05], [Math.PI * 1.5 + 0.05, Math.PI * 2.5 - gap]];
  const at = (a, r, z) => [Math.cos(a) * r, Math.sin(a) * r, z];
  for (const [a, b] of arcs) {
    const A = u => a + (b - a) * u, n = 34, rows = 9;
    for (let i = 0; i < rows; i++) { const z = S.z + 0.05 + i * (L - 0.06) / rows; K.sheet('steel', 0xa9aeb2, n, 3, (u, v) => at(A(u), r0 + (r1 - r0) * v, z + 0.024 - 0.05 * v * v), true); }      // every blade bends forward on its way out
    for (let i = 0; i <= 13; i++) { const q = A(i / 13), c = Math.cos(q), s = Math.sin(q); K.box('steel', 0x8c9296, 0.022, r1 - r0 + 0.02, L, c * (r0 + r1) / 2, s * (r0 + r1) / 2, S.z + L / 2, [0, 0, q - Math.PI / 2]); }
    H.sheet('black', 0x0c0e10, n, 1, (u, v) => at(A(u), r0 - 0.012, S.z - 0.02 + (L + 0.06) * v), true);
    H.sheet('black', 0x15181a, n, 1, (u, v) => at(A(u), S.inn + (S.out - S.inn) * v, S.z), true);
  }
  let always = null; if (S.band) { const B = makeSolid(); for (const [a, b] of arcs) B.sheet('body', 0xf4f5f6, 34, 1, (u, v) => at(a - 0.06 + (b - a + 0.12) * u, S.band, S.z + 0.02 - 0.42 * v), true); always = B.done(false); }      // closes a gap in the old model's skin at the joint
  G.add(...K.done(false).children, ...H.done(false).children); const lid = makeSolid(); for (const [a, b] of arcs) lid.sheet('black', 0x15181a, 34, 1, (u, v) => at(a + (b - a) * u, S.inn + (S.out - S.inn) * v, S.z + 0.012), true);
  return { still: G, moves: lid.done(false), always, far: S.far };
}

// The pilot. You can sit in any seat, climb out, walk or run about, and climb back in. Other players see your pilot, and you see theirs.
import * as THREE from 'https://cdnjs.cloudflare.com/ajax/libs/three.js/0.160.0/three.module.min.js';
import { makePerson } from './person.js';
import { floorAt, floorBlocks } from './solids.js';
import { SEATS, HOLDS, REST, DOOR, BOTH, PULL } from './seats.js';
const UP = new THREE.Vector3(0, 1, 0), V = (x = 0, y = 0, z = 0) => new THREE.Vector3(x, y, z), clamp = (x, a, b) => (x < a ? a : x > b ? b : x), smooth = (a, b, x) => { const t = clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); }, TUCK = 0.2, wrap = a => Math.atan2(Math.sin(a), Math.cos(a)), DRESS = { prop: 'ga', fighter: 'jet', airliner: 'cap' };
export { SEATS };

// A plan of what stands in the way, drawn from the real shapes: every spot where something is between knee and head height.
function plan(meshes, cx, cz, R, cell, env) {
  const n = Math.ceil(2 * R / cell), hit = new Uint8Array(n * n), low = new Float32Array(n * n).fill(NaN), m = new THREE.Matrix4(), im = new THREE.Matrix4(), ball = new THREE.Vector3(); let P = new Float32Array(3e4), done = null, near = false;
  const mark = (x, y, z) => { const i = Math.floor((x - cx + R) / cell), k = Math.floor((z - cz + R) / cell); if (i < 0 || k < 0 || i >= n || k >= n) return; const c = k * n + i; if (hit[c]) return; if (low[c] !== low[c]) low[c] = env.height(x, z); const h = y - low[c]; if (h > 0.32 && h < 1.64) hit[c] = 1; };
  const one = (g, mat) => {
    const a = g.attributes.position, ix = g.index && g.index.array, e = mat.elements, cell1 = g.userData.cell ? g.drawRange : null;
    // a building cut into pieces: only the pieces that reach this spot, and the corners they share are worked out once
    if (cell1 && Math.max(Math.abs(ball.copy(g.boundingSphere.center).applyMatrix4(mat).x - cx), Math.abs(ball.z - cz)) > R + g.boundingSphere.radius) return;
    if (P.length < a.count * 3) { P = new Float32Array(a.count * 3); done = null; } const known = cell1 && done === a; if (!known) near = false; done = cell1 ? a : null;
    if (!known) for (let i = 0; i < a.count; i++) { const x = a.getX(i), y = a.getY(i), z = a.getZ(i), X = P[i * 3] = e[0] * x + e[4] * y + e[8] * z + e[12]; P[i * 3 + 1] = e[1] * x + e[5] * y + e[9] * z + e[13]; const Z = P[i * 3 + 2] = e[2] * x + e[6] * y + e[10] * z + e[14]; if (Math.abs(X - cx) < R && Math.abs(Z - cz) < R) near = true; }
    if (!near && a.count > 200) return; const T0 = cell1 ? cell1.start : 0, T = cell1 ? T0 + cell1.count : ix ? ix.length : a.count, g0 = env.height(cx, cz), top = g0 + 4 + R * 0.05, bot = g0 - 3 - R * 0.05;
    for (let t = T0; t < T; t += 3) {
      const A = (ix ? ix[t] : t) * 3, B = (ix ? ix[t + 1] : t + 1) * 3, C = (ix ? ix[t + 2] : t + 2) * 3, y0 = Math.min(P[A + 1], P[B + 1], P[C + 1]), y1 = Math.max(P[A + 1], P[B + 1], P[C + 1]); if (y0 > top || y1 < bot) continue;
      const x0 = Math.min(P[A], P[B], P[C]), x1 = Math.max(P[A], P[B], P[C]), z0 = Math.min(P[A + 2], P[B + 2], P[C + 2]), z1 = Math.max(P[A + 2], P[B + 2], P[C + 2]); if (x1 < cx - R || x0 > cx + R || z1 < cz - R || z0 > cz + R || (y1 - y0 < 0.01 && x1 - x0 > 6 && y1 < g0 + 0.5)) continue;
      const q = clamp(Math.ceil(Math.max(x1 - x0, z1 - z0, y1 - y0) / (cell * 0.9)), 1, 90); for (let i = 0; i <= q; i++) for (let j = 0; j <= q - i; j++) { const u = i / q, v = j / q, w = 1 - u - v; mark(P[A] * w + P[B] * u + P[C] * v, P[A + 1] * w + P[B + 1] * u + P[C + 1] * v, P[A + 2] * w + P[B + 2] * u + P[C + 2] * v); }
    }
  };
  for (const o of meshes) { if (o.isInstancedMesh) { const c = Math.min(o.count, 400); for (let i = 0; i < c; i++) { o.getMatrixAt(i, im); one(o.geometry, m.multiplyMatrices(o.matrixWorld, im)); } } else one(o.geometry, o.matrixWorld); }
  const at = (x, z) => { const i = Math.floor((x - cx + R) / cell), k = Math.floor((z - cz + R) / cell); return i < 0 || k < 0 || i >= n || k >= n ? 0 : hit[k * n + i]; };
  return { cx, cz, R, at, hits: () => hit.reduce((a, b) => a + b, 0) };
}

export function makeCrew({ scene, env, s, inp, set, sys, look, camera, plane, model, cockpit, cams, audio, tell, fade, crowd = () => false, how = () => 'fly', feel = null, yard = null }) {
  let mine = null, dress = '', seenKind = ''; const W = { on: false, x: 0, y: 0, z: 0, yaw: 0, cam: 0, speed: 0, vx: 0, vz: 0, step: 0 }, eye = V(), bob = V(), v = V(), v2 = V(), q = new THREE.Quaternion(), e = new THREE.Euler(0, 0, 0, 'YXZ');
  let hull = null, town = null, door = 0, body = true, back = 'captain';
  // ---- up and about in the cockpit ----
  // Airliners have a real floor behind the seats: you get up and walk. In small planes and fighters you stay seated and lean.
  const FLOOR = { b77w: -1.18, a388: -1.18, a359: -1.18, conc: -1.18, a225: -1.18, b789: -1.18 }, LEAN = { airliner: { fwd: 0.85, back: 0.14, side: 0.78 }, prop: { fwd: 0.62, back: 0.12, side: 0.56 }, fighter: { fwd: 0.22, back: 0.06, side: 0.22 } }, STAND = { fwd: 1.15, back: 0.12, side: 0.6, low: 0.48 };
  const I = { on: false, stand: false, x: 0, z: 0, yaw: 0, vx: 0, vz: 0, speed: 0, low: 0, step: 0, face: null, bob: null, lx: 0, ly: 0 }, bend = [0, 0, 0], sway = cams.sway, decks = new Map(); let mover = 0;
  // the floor, what stands on it, and how low the ceiling is, all from the real shapes of the cockpit. Squares of 5 cm
  function deckOf(pit) {
    if (decks.has(pit)) return decks.get(pit); decks.clear(); const fl = FLOOR[pit.id], c = 0.05, x0 = -1.5, z0 = -1.7, nx = 84, nz = 96, hit = new Uint8Array(nx * nz), flo = new Uint8Array(nx * nz), top = new Float32Array(nx * nz).fill(9), T = [V(), V(), V()]; pit.root.updateMatrixWorld(true);
    pit.root.traverse(o => { if (!o.isMesh || !o.geometry.attributes.position || o.userData.leaf || o.userData.piece) return; const p = o.geometry.attributes.position, ix = o.geometry.index ? o.geometry.index.array : null, n = ix ? ix.length : p.count; for (let t = 0; t < n; t += 3) { for (let k = 0; k < 3; k++) T[k].fromBufferAttribute(p, ix ? ix[t + k] : t + k).applyMatrix4(o.matrixWorld); const hi = Math.max(T[0].y, T[1].y, T[2].y) - fl, lo = Math.min(T[0].y, T[1].y, T[2].y) - fl; if (hi < -0.08 || lo > 2.1) continue; const L = Math.max(T[0].distanceTo(T[1]), T[1].distanceTo(T[2]), T[2].distanceTo(T[0])); if (!(L < 12)) continue; const q = clamp(Math.ceil(L / 0.045), 1, 90);
      for (let i = 0; i <= q; i++) for (let j = 0; j <= q - i; j++) { const a = i / q, b = j / q, d = 1 - a - b, X = Math.floor((T[0].x * d + T[1].x * a + T[2].x * b - x0) / c), Z = Math.floor((T[0].z * d + T[1].z * a + T[2].z * b - z0) / c); if (X < 0 || Z < 0 || X >= nx || Z >= nz) continue; const h = T[0].y * d + T[1].y * a + T[2].y * b - fl, k = Z * nx + X; if (h > -0.08 && h < 0.08) flo[k] = 1; else if (h > 0.28 && h < 1.30) hit[k] = 1; else if (h >= 1.30) top[k] = Math.min(top[k], h); } } });
    const at = (m, x, z, no) => { const X = Math.floor((x - x0) / c), Z = Math.floor((z - z0) / c); return X < 0 || Z < 0 || X >= nx || Z >= nz ? no : m[Z * nx + X]; }, near = (x, z) => { for (let a = -2; a <= 2; a++) for (let b = -2; b <= 2; b++) if (at(flo, x + a * c, z + b * c, 0)) return true; return false; };
    const D = { y: fl, blocked(x, z) { if (!near(x, z) || at(hit, x, z, 1)) return true; for (let i = 0; i < 10; i++) if (at(hit, x + Math.cos(i * 0.628) * 0.15, z + Math.sin(i * 0.628) * 0.15, 1)) return true; return false; }, room(x, z) { let m = 9; for (let a = -3; a <= 3; a++) for (let b = -4; b <= 2; b++) m = Math.min(m, at(top, x + a * c, z + b * c, 9)); return m; },
      // the free spot closest to somewhere
      spot(x, z) { let b = null, bd = 1e9; for (let i = 0; i < nx; i++) for (let k = 0; k < nz; k++) { const X = x0 + (i + 0.5) * c, Z = z0 + (k + 0.5) * c, d = Math.hypot(X - x, Z - z); if (d < bd && X > -0.95 && X < 2.1 && !D.blocked(X, Z)) { bd = d; b = [X, Z]; } } return b; } };
    decks.set(pit, D); return D;
  }
  const hasDeck = () => plane().kind === 'airliner' && !plane().mil;
  function rise() {
    const pit = cockpit(); if (I.on || !cams.panel || !pit || !pit.ready || !mine || !mine.ok) return false; const S = seats()[mySeat], y = look.yaw; I.stand = hasDeck(); I.face = null; I.vx = I.vz = I.speed = I.low = I.lx = I.ly = 0; I.bob = null;
    if (I.stand) { const D = deckOf(pit), q = D.spot(S.at[0] + (S.at[0] < 0.5 ? 0.42 : S.at[0] > 0.6 ? -0.42 : 0), S.at[2] + 0.5); if (!q) return false; I.x = q[0]; I.z = q[1]; I.yaw = -y; } I.on = true; cams.leanSeat = I.stand ? 0 : mySeat; cams.set('roam'); look.yaw = I.stand ? clamp(wrap(y), -1.2, 1.2) : y; I.yaw = -look.yaw; return true;
  }
  // the seat you could sit down in from here. taken(i): somebody sits there
  function seatNear(taken = () => false) { if (!I.on) return -1; if (!I.stand) return mySeat; let b = -1, bd = 1.05; seats().forEach((q, i) => { const d = Math.hypot(q.at[0] - I.x, q.at[2] + 0.25 - I.z); if (d < bd && !taken(i)) { bd = d; b = i; } }); return b; }
  function down(i) { if (!I.on) return; I.on = false; mySeat = i; cams.set(['captain', 'first', 'third', 'fourth'][i]); }
  // ---- keeping your feet while the plane moves ----
  // A turn or a brake pushes you: you tip, take a step to catch yourself, and if it is strong a hand goes to the nearest seat until it is over.
  const GR = { on: false, f: 'L', k: 0, rest: 0, at: V(), from: { w: [0, 0, 0], f: [0, 0, -1], n: [0, -1, 0] }, o: { w: [0, 0, 0], f: [0, 0, -1], n: [0, -1, 0], g: new Array(20).fill(0), most: 1.2 } }, HOLD = [30, 4, 18, 22, 28, 40, 26, 30, 42, 28, 30, 42, 28, 32, 40, 26, 4, 1, -2, -6], tip2 = [0, 0, 0], g1 = V();
  function balance(dt) {
    const p = feel ? feel.push : NONE, m = Math.hypot(p[0], p[1]), over = clamp((m - 0.9) / Math.max(m, 0.01), 0, 1), c = Math.cos(I.yaw), n = Math.sin(I.yaw), hold = GR.on ? 0.15 : 1;
    I.vx += clamp(p[0], -6, 6) * over * 3.6 * hold * dt; I.vz += clamp(p[1], -6, 6) * over * 3.6 * hold * dt;
    // tipping, seen from the body: right and forward
    const r = p[0] * c - p[1] * n, f = -(p[0] * n + p[1] * c), e2 = 1 - Math.exp(-dt * 7), q = GR.on ? 0.045 : 0.075; tip2[0] += (clamp(f * q, -0.22, 0.34) - tip2[0]) * e2; tip2[1] += (clamp(r * q, -0.3, 0.3) - tip2[1]) * e2;
    if (!GR.on && !act && m > 1.5 && mine && mine.ok) { let b = null, bd = 0.98; for (const S of seats()) for (const sd of [-0.12, 0.12]) { const x = S.at[0] + sd, z = S.at[2] + 0.2, d = Math.hypot(x - I.x, z - I.z); if (d < bd && d > 0.16) { bd = d; b = [x, S.at[1] - 0.05, z]; } } if (b) { GR.on = true; GR.rest = 0; GR.at.set(...b); const lx = (b[0] - I.x) * c - (b[2] - I.z) * n; GR.f = lx < 0 ? 'L' : 'R'; mine.handNow(GR.f, GR.from); audio.shot('step0', 0.25, 0.7); } }
    if (GR.on) { GR.rest = m < 0.75 ? GR.rest + dt : 0; if (GR.rest > 0.9 || act || Math.hypot(GR.at.x - I.x, GR.at.z - I.z) > 1.05) GR.on = false; } GR.k = clamp(GR.k + (GR.on ? dt * 4.2 : -dt * 2.6), 0, 1); if (GR.k > 0) grip();
  }
  function grip() {
    const D = deckOf(cockpit()), k = GR.k * GR.k * (3 - 2 * GR.k), o = GR.o, a = GR.from; g1.copy(GR.at).sub(v.set(I.x, D.y, I.z)).applyAxisAngle(UP, -I.yaw); const l = Math.hypot(g1.x, g1.z) || 1, fx = g1.x / l, fz = g1.z / l;
    const F = [fx, -0.25, fz], N = [0, -1, 0]; for (let i = 0; i < 3; i++) { const w1 = g1.getComponent(i) - F[i] * 0.075 - N[i] * 0.03; o.w[i] = a.w[i] + (w1 - a.w[i]) * k; o.f[i] = a.f[i] + (F[i] - a.f[i]) * k; o.n[i] = a.n[i] + (N[i] - a.n[i]) * k; } o.w[1] += Math.sin(Math.PI * k) * 0.06; for (let j = 0; j < 20; j++) o.g[j] = LAP[j] + (HOLD[j] - LAP[j]) * k;
  }
  // one step of walking or leaning. Same feel as outside, only slower
  function roam(dt, p) {
    const P = cams.pad; look.yaw += P.rx * dt * 2.4; look.pitch = clamp(look.pitch - P.ry * dt * 1.7, -1.35, 1.3); const cy = -look.yaw;
    if (!I.stand) { const e2 = 1 - Math.exp(-dt * 5), M = LEAN[plane().mil ? 'fighter' : plane().kind]; I.lx += (P.lx - I.lx) * e2; I.ly += (P.ly - I.ly) * e2; return [I.ly < 0 ? -I.ly * M.fwd : -I.ly * M.back, I.lx * M.side, 0]; }
    const D0 = deckOf(cockpit()), D = { blocked: (X, Z) => D0.blocked(X, Z) && !(yard && yard.gate && yard.gate(X, Z)), room: (X, Z) => (yard && yard.gate && yard.gate(X, Z) ? 1.84 : D0.room(X, Z)) }, m = Math.min(1, Math.hypot(P.lx, P.ly)), go = act ? 0 : m < 0.12 ? 0 : 0.35 + 0.95 * (m - 0.12) / 0.88, a = Math.atan2(-P.lx, -P.ly), rear = Math.abs(a) > 1.95, k = 1 - Math.exp(-dt * (go ? 7 : 10)); I.vx += (-Math.sin(cy + a) * go - I.vx) * k; I.vz += (-Math.cos(cy + a) * go - I.vz) * k; balance(dt);
    if (dt > 0) { const n = Math.max(1, Math.ceil(Math.hypot(I.vx, I.vz) * dt / 0.03)), h = dt / n; for (let i = 0; i < n; i++) { const X = I.x + I.vx * h, Z = I.z + I.vz * h; if (!D.blocked(X, Z)) { I.x = X; I.z = Z; } else if (!D.blocked(X, I.z)) { I.x = X; I.vz *= 0.3; } else if (!D.blocked(I.x, Z)) { I.z = Z; I.vx *= 0.3; } else I.vx = I.vz = 0; } if (yard && yard.through) { yard.through(); if (!I.on) return tip2; } }
    const real = Math.hypot(I.vx, I.vz); I.speed = rear ? -real : real; const want = clamp(1.84 - D.room(I.x, I.z), 0, 0.5); I.low += (want - I.low) * (1 - Math.exp(-dt * 6));
    const aim = I.face !== null ? I.face : go ? cy + clamp(rear ? wrap(a - Math.PI) : a, -1.1, 1.1) : cy, d = wrap(aim - I.yaw); if (go || I.face !== null) I.yaw += d * (1 - Math.exp(-dt * 8)); else if (Math.abs(d) > 0.7) I.yaw += (d - Math.sign(d) * 0.7) * (1 - Math.exp(-dt * 9)); return tip2;
  }

  let mySeat = 0; const seats = () => (SEATS[plane().id] || SEATS.c172).filter(q => !q.tight || crowd()), moving = () => Math.hypot(s.v[0], s.v[1], s.v[2]);
  // ---- sitting ----
  const pool = { lean: 0, feet: { L: [0, 0, 0, 0], R: [0, 0, 0, 0] }, hands: null }, hand = { L: { p: [0, 0, 0], c: 1 }, R: { p: [0, 0, 0], c: 1 } }; for (const f of ['L', 'R']) Object.assign(hand[f], { f: [0, 0, -1], n: [0, -1, 0], g: new Array(20).fill(0), W: [0, 0, 0], G: [] });
  // how: 'fly' holds the controls, 'up' has the power hand off the levers, 'rest' has both hands on the legs. mem: whose hands these are, so they move there and do not jump
  const LAP = [10, -6, 8, 10, 14, 20, 10, 17, 24, 12, 20, 28, 14, 23, 32, 16, 0, 0, 0, 0], qw = V();
  function seated(id, i, pit, how = 'rest', mem = null, dt = 0) {
    const S = (SEATS[id] || SEATS.c172)[i] || SEATS.c172[0], H = (HOLDS[id] || HOLDS.c172)[i], at = S.at, live = (on, p) => { v.set(p[0], p[1], p[2]); if (pit && on) pit.at(on, v); return v; }; pool.lean = (H || REST).lean; pool.short = H ? H.short || 0 : 0; pool.elbow = H ? H.elbow : undefined;
    for (const f of ['L', 'R']) { const t = (H || REST).feet[f], o = pool.feet[f]; if (H) { live(t[4], t).toArray(o); o[0] -= at[0]; o[1] -= at[1]; o[2] -= at[2]; } else { o[0] = t[0]; o[1] = t[1]; o[2] = t[2]; } o[3] = t[3]; if (H && how !== 'rest' && pit && inp.pedal > 0.01) { o[3] -= 0.30 * inp.pedal; o[1] += 0.022 * inp.pedal; o[2] -= 0.012 * inp.pedal; } }
    pool.hands = hand; for (const f of ['L', 'R']) { const o = hand[f], power = f === (i % 2 || id[0] === 'f' || id === 'mig29' || id === 'su35' ? 'L' : 'R'), off = !H || how === 'rest' || (how === 'up' && power), rv = H && power && how === 'pull' && PULL[id] ? PULL[id][i] : null, two = rv || (off && H && how === 'up' && BOTH[id] ? BOTH[id][i] : null), h = two || (off ? REST : H).hands[f], key = rv ? 'pull' : two ? 'both' : off ? 'lap' : 'hold'; if (!off || two) { live(h.on, h.w).toArray(o.W); o.W[0] -= at[0]; o.W[1] -= at[1]; o.W[2] -= at[2]; o.w = o.W; for (const k of ['f', 'n']) { v.set(...h[k]); if (pit && h.on && !h.flat) pit.turn(h.on, v); v.toArray(o[k]); } for (let j = 0; j < 20; j++) o.G[j] = h.g[j]; o.g = o.G; } else { v.set(...h.f).normalize().toArray(o.f); qw.set(...h.n).normalize().toArray(o.n); for (let j = 0; j < 3; j++) o.W[j] = h.p[j] - o.f[j] * 0.092 - o.n[j] * 0.022; for (let j = 0; j < 20; j++) o.G[j] = LAP[j]; o.w = o.W; o.g = o.G; } o.c = h.c;
      if (!mem) continue; const m = mem[f] || (mem[f] = { key, t: 9, from: null, last: null }); if (m.key !== key) { m.key = key; m.t = 0; m.from = m.last; } m.t += dt; if (m.from && m.t < 0.7) { const x = m.t / 0.7, k = x * x * (3 - 2 * x), F = m.from; for (let j = 0; j < 3; j++) { o.W[j] = F.w[j] + (o.W[j] - F.w[j]) * k; o.f[j] = F.f[j] + (o.f[j] - F.f[j]) * k; o.n[j] = F.n[j] + (o.n[j] - F.n[j]) * k; } o.W[1] += Math.sin(Math.PI * k) * 0.05; const h2 = Math.min(1, k * 1.4); for (let j = 0; j < 20; j++) o.G[j] = F.g[j] + (o.G[j] - F.g[j]) * h2; }
      m.last = { w: [...o.W], f: [...o.f], n: [...o.n], g: [...o.G] }; }
    return S;
  }
  // ---- pressing things: the nearer hand lets go, puts its first finger on the spot, presses, and goes back ----
  const POINT = [34, 6, 26, 30, 3, 7, 4, 60, 84, 44, 66, 88, 46, 68, 88, 46, 0, 0, 0, 0], w0 = V(), w1 = V(), fd = V(), pn = V(), tip = V(), ease = x => { x = clamp(x, 0, 1); return x * x * (3 - 2 * x); }; let act = null; const wh = { L: { w: [0, 0, 0], f: [0, 0, -1], n: [0, -1, 0], c: 1 }, R: { w: [0, 0, 0], f: [0, 0, -1], n: [0, -1, 0], c: 1 } }, hold0 = { L: { w: [0, 0, 0], f: [0, 0, -1], n: [0, -1, 0] }, R: { w: [0, 0, 0], f: [0, 0, -1], n: [0, -1, 0] } }, only = {};
  // where a spot in the cockpit is, measured from the seat's eye point, or from your feet when you are up
  const mineOf = (t, S, yaw = I.yaw) => (I.on && I.stand ? t.sub(v.set(I.x, deckOf(cockpit()).y, I.z)).applyAxisAngle(UP, -yaw) : t.sub(v.set(...S.at)));
  function press(get, done, hold) {
    if (act && act.done) { act.done(); act.done = null; } const S = seats()[mySeat], pit = cockpit(); if (!cams.panel || !body || !mine || !mine.ok || !pit || !pit.ready || !S || !get(tip)) { if (done) done(); return false; }
    const up = I.on && I.stand, x = tip.x - S.at[0], right = mySeat % 2 === 1, yaw = up ? Math.atan2(-(tip.x - I.x), -(tip.z - I.z)) : 0, M = up ? STAND : LEAN[plane().mil ? 'fighter' : plane().kind], lean = up ? 0 : (HOLDS[plane().id] || HOLDS.c172)[mySeat]?.lean ?? REST.lean; mineOf(tip, S, yaw); const far = up ? 0.7 : tip.length(); let f = up ? (tip.x < -0.02 ? 'L' : 'R') : right ? (x > 0.16 ? 'R' : 'L') : x < -0.16 ? 'L' : 'R';
    // the smallest lean that gets there; if this hand cannot, maybe the other one can
    let r = mine.stretch(f, tip, !up, lean, M, up ? I.low : 0); if (r.miss > 0.02) { const g = f === 'L' ? 'R' : 'L', q2 = mine.stretch(g, tip, !up, lean, M, up ? I.low : 0); if (q2.miss < r.miss - 0.02) { f = g; r = q2; } } const effort = Math.abs(r.b[0]) + Math.abs(r.b[1]) + (r.low - (up ? I.low : 0)), short = r.miss > 0.075 && !cams.part; if (short && !done) return false;      // a button beside the picture works all the same
    if (up) { I.face = yaw; mine.handNow(f, hold0[f]); } act = { f, get, done, hold, up, b: r.b, low: r.low, short, t: act && act.f === f && act.k > 0.3 ? act.go * act.k * 0.6 : 0, go: 0.20 + Math.min(far, 1) * 0.14 + effort * 0.42 + (up ? 0.12 : 0), stay: short ? 0.55 : 0.20, back: 0.34 + effort * 0.25, k: 0 }; return !short;
  }
  // could this pilot touch that spot from here?
  function reaches(get) { const S = seats()[mySeat], pit = cockpit(); if (!cams.panel || cams.part || !body && !I.on || !mine || !mine.ok || !pit || !pit.ready || !S || !get(tip)) return true; const up = I.on && I.stand, yaw = up ? Math.atan2(-(tip.x - I.x), -(tip.z - I.z)) : 0, M = up ? STAND : LEAN[plane().mil ? 'fighter' : plane().kind]; mineOf(tip, S, yaw); return ['L', 'R'].some(f => mine.stretch(f, tip, !up, up ? 0 : REST.lean, M, up ? I.low : 0).miss < 0.09); }
  function pressing(p, S, dt) {
    const a = act, o = a.up ? wh[a.f] : hand[a.f], sd = a.f === 'L' ? -1 : 1; if (a.up) { o.W = o.W || [0, 0, 0]; o.G = o.G || new Array(20); o.w = o.W; o.g = o.G; const h0 = hold0[a.f]; for (let j = 0; j < 3; j++) { o.W[j] = h0.w[j]; o.f[j] = h0.f[j]; o.n[j] = h0.n[j]; } for (let j = 0; j < 20; j++) o.G[j] = LAP[j]; } o.most = a.short ? 1.08 : 1.24; a.t += dt; if (a.hold && a.t > a.go + 0.1) { if (a.hold()) a.t = a.go + 0.1; else a.hold = null; } if (!o.w || a.t > a.go + a.stay + a.back) { if (a.done && !a.short) a.done(); act = null; I.face = null; return; }
    const k = a.k = a.t < a.go ? ease(a.t / a.go) : a.t < a.go + a.stay ? 1 : 1 - ease((a.t - a.go - a.stay) / a.back); if (a.t >= a.go && a.done) { if (a.short) tell(I.on && I.stand ? 'Just out of reach. Go a little closer' : hasDeck() ? 'Too far from this seat. Tap Get up and go closer' : 'Too far from this seat'); else a.done(); a.done = null; }
    if (!a.get(tip)) return; mineOf(tip, S); { const g = 0.52, q0 = a.b[0] * k, q1 = a.b[1] * k; v.set(sd * 0.17 + Math.sin(q1) * g, (a.up ? 1.47 - (a.low * k + I.low * (1 - k)) : -0.22) - g * (2 - Math.cos(q0) - Math.cos(q1)), -0.02 - Math.sin(q0) * g); } fd.copy(tip).sub(v).normalize(); const poke = a.t < a.go ? 0.012 * (1 - k) + 0.004 : -0.002; tip.addScaledVector(fd, -poke); pn.set(-sd * 0.45, -1, 0.1); if (fd.y > 0.45) pn.set(-sd * 0.5, -0.2, -1); pn.addScaledVector(fd, -pn.dot(fd)).normalize();
    p.wristFor(a.f, tip, fd, pn, POINT, w1); w0.set(...o.w); const lift2 = Math.sin(Math.PI * k) * 0.035; w0.lerp(w1, k); w0.y += lift2; w0.z += lift2 * 0.8; w0.toArray(o.W); v.set(...o.f).lerp(fd, k).normalize().toArray(o.f); v.set(...o.n).lerp(pn, k).normalize().toArray(o.n); const h = ease(k * 1.5); for (let j = 0; j < 20; j++) o.G[j] += (POINT[j] - o.G[j]) * h;
  }
  // the head goes to the seat's eye point; whoever squeezes in sits turned sideways
  const sit = (g, head, S, from) => { const t = S.turn || 0; g.rotation.set(0, t, 0); g.position.set(...(S.body || S.at)).sub(v.copy(head).applyAxisAngle(UP, t)); if (from) g.position.add(v.set(...from)); };
  const put = (p, parent) => { if (p.group.parent !== parent) { if (parent) parent.add(p.group); else p.group.removeFromParent(); } };

  // ---- walking ----
  const solid = root => { const L = []; root.updateMatrixWorld(true); (function go(o) { if (!o.visible || o.isSkinnedMesh || (mine && o === mine.group)) return; if (o.isMesh && !o.userData.piece && o.geometry.attributes.position && !(o.material.transparent && o.material.depthWrite === false) && !o.isPoints) L.push(o); for (const c of o.children) go(c); })(root); return L; };
  function survey() {
    const P = plane(), R = Math.max(P.span, P.length) / 2 + 3; hull = plan(solid(model().group), s.p[0], s.p[2], R, R > 20 ? 0.22 : 0.12, env); hull.prop = P.kind === 'prop' ? 1 : 0;
  }
  function around() { if (town && Math.hypot(W.x - town.cx, W.z - town.cz) < town.R - 22) return; const L = []; scene.traverse(o => { if (o.isMesh && o.name === 'port') L.push(o); }); town = plan(L, W.x, W.z, 62, 0.25, env); }
  const blocked = (x, z) => {
    if (env.isWater(x, z)) return true; const r = 0.27; if (hull) { for (let i = 0; i < 8; i++) if (hull.at(x + Math.cos(i * 0.785) * r, z + Math.sin(i * 0.785) * r)) return true; if (hull.at(x, z)) return true; }
    if (town) for (let i = 0; i < 6; i++) if (town.at(x + Math.cos(i * 1.047) * r, z + Math.sin(i * 1.047) * r)) return true;
    if (hull && hull.prop && sys.run > 0.05) { v2.set(x - s.p[0], 0, z - s.p[2]); q.set(s.q[0], s.q[1], s.q[2], s.q[3]).invert(); v2.applyQuaternion(q); if (Math.abs(v2.x) < 1.25 && v2.z < -1.7 && v2.z > -2.7) return true; }      // the propeller is turning: keep out of it
    return false;
  };
  const gnd = (x, z) => (W.cab ? -1e6 : env.height(x, z));
  // floors that are not the ground: steps, a jet bridge, a cabin, a hall. up: you stand on one, so only floors count and edges hold you
  const plats = () => (yard ? yard.floors() : []), upOn = () => !!W.fl && W.y - gnd(W.x, W.z) > 0.55;
  function shut(x, z, L) {
    const f = floorAt(L, x, z, W.y, 0.48), r = W.cab ? 0.12 : 0.2; let g = gnd(x, z); for (const q of L) if (q.solids.length && q.on && Math.abs((q.sy || 0) + q.y - W.y) < 1.6 && floorBlocks(q, x, z, r)) return true;
    if (f && f.y > W.y - 0.62 && (f.y > g - 0.02 || W.fl)) { if (f.f.room || upOn() || f.y > g + 0.3) return false; } if (upOn() || (W.fl && W.fl.room)) return !(W.y - g < 0.55 && !W.cab && !blocked(x, z)); return W.cab ? true : blocked(x, z);
  }
  const world = (x, z) => { q.set(s.q[0], s.q[1], s.q[2], s.q[3]); return v.set(x, 0, z).applyQuaternion(q).add(v2.set(...s.p)); };
  const why = () => (s.crashed ? 'The plane is wrecked' : !s.wheelsDown ? 'You can only get out on the ground' : moving() > 1 ? 'Stop the plane first' : '');
  function out() {
    const no = why(); if (no) { tell(no); return false; } if (W.on) return true;
    const P = plane(), D = DOOR[P.id] || DOOR.c172; back = cams.id; set.brake(1); set.throttle(0); if (P.kind === 'prop') { sys.doorL = 1; door = 1.5; }
    survey(); W.on = true; let ok = false; for (let k = 0; k < 40 && !ok; k++) { world(D[0] - k * 0.25, D[1]); W.x = v.x; W.z = v.z; if (k === 0) { town = null; around(); } ok = !blocked(W.x, W.z); }
    W.y = env.height(W.x, W.z); world(0, D[1] * 0.35); W.cam = W.yaw = Math.atan2(-(v.x - W.x), -(v.z - W.z)); W.cab = false; W.fl = null; W.speed = W.vx = W.vz = 0; look.yaw = 0; look.pitch = 0.02; look.zoom = 1; cams.set('walk'); tell('Left stick: walk. Push it all the way to run'); return true;
  }
  // up from the seat and through the door behind it, into the cabin
  function aft(at, yaw = Math.PI) { W.seat = null; if (I.on) I.on = false; act = null; if (!W.on) back = cams.id; W.on = true; W.cab = true; W.fl = null; town = hull = null; [W.x, W.y, W.z] = at; W.cam = W.yaw = yaw; W.speed = W.vx = W.vz = 0; look.yaw = 0; look.pitch = 0; look.zoom = 1; cams.set('walk'); }
  // through the cockpit's door on foot, without a blink: at: x, y, z on the plane
  function toCabin(at, yaw, pitch) { const b = I.bob && I.bob.y, sp = [I.vx, I.vz]; back = ['captain', 'first', 'third', 'fourth'][mySeat] || 'captain'; aft(at, yaw); look.pitch = pitch; [W.vx, W.vz] = sp; void b; }
  function toPit(x, z, yaw, pitch) { const sp = [W.vx, W.vz]; W.on = W.cab = false; W.fl = null; town = hull = null; I.on = true; I.stand = true; I.x = x; I.z = z; I.face = null; [I.vx, I.vz] = sp; I.speed = I.low = 0; I.bob = null; cams.leanSeat = 0; cams.set('roam'); look.yaw = -wrap(yaw); look.pitch = pitch; look.zoom = 1; I.yaw = wrap(yaw); }
  // in a seat of the cabin: only the eyes move
  const cm = {}; function seatedThere(dt) {
    const S = W.seat, p = cams.pad; look.yaw = clamp(look.yaw + p.rx * dt * 2.2, -2.6, 2.6); look.pitch = clamp(look.pitch - p.ry * dt * 1.6, -1.35, 1.2); W.cam = W.yaw = S.yaw; W.speed = W.vx = W.vz = 0; const cy = S.yaw - look.yaw; seated('', 9, null, 'rest', cm, dt);
    if (mine && mine.ok) { const g = mine.group; g.visible = true; mine.pose({ mode: 'sit', speed: 0, seat: pool, bend: [0, 0, 0], look: [clamp(look.yaw * -0.3, -0.25, 0.25), 0] }, dt); g.rotation.set(0, S.yaw, 0); g.position.set(...S.at).sub(v.copy(mine.sitEye).applyAxisAngle(UP, S.yaw)); }
    // looking to the side turns the head on its neck, so you come a little closer to the window
    const n = Math.sin(clamp(-look.yaw, -1.5, 1.5)) * 0.10; camera.position.set(S.at[0] + Math.cos(S.yaw) * n, S.at[1] + (feel ? feel.x[1] * 0.4 : 0), S.at[2] - Math.sin(S.yaw) * n); camera.quaternion.setFromEuler(e.set(look.pitch, cy, 0)); const G = model().group; camera.position.applyQuaternion(G.quaternion).add(G.position); camera.quaternion.premultiply(G.quaternion); if (mine) { mine.group.position.applyQuaternion(G.quaternion).add(G.position); mine.group.quaternion.premultiply(G.quaternion); } return 0.04;
  }
  const reach = () => { if (!W.on || W.cab) return false; const P = plane(); if (Math.hypot(W.x - s.p[0], W.z - s.p[2]) > Math.max(P.span, P.length) / 2 + 4) return false; if (P.kind !== 'airliner') { const D = DOOR[P.id]; world(D[0], D[1]); return Math.hypot(W.x - v.x, W.z - v.z) < 4.5 || Math.hypot(W.x - s.p[0], W.z - s.p[2]) < 4.5; } return true; };
  function inn(seat = 0) { if (!W.on) return; const wasIn = W.cab; W.seat = null; W.on = W.cab = false; town = hull = null; if (plane().kind === 'prop' && !wasIn) { sys.doorL = 1; door = 1.2; } cams.set(['captain', 'first', 'third', 'fourth'][seat]); }
  // in the seat of something on wheels. The body stays out of the picture
  let wc = 0; function behindWheel(dt) {
    const p = cams.pad, E1 = yard.driving(); look.yaw += p.rx * dt * 2.2; look.pitch = clamp(look.pitch - p.ry * dt * 1.6, -1.2, 1.2); wc = cams.fresh ? E1[3] : wc + wrap(E1[3] - wc) * (1 - Math.exp(-dt * (E1[4] ? 4 : 20))); if (Math.abs(p.rx) < 0.05 && Math.hypot(p.lx, p.ly) > 0.4 && E1[4]) look.yaw *= Math.exp(-dt * 0.7);
    if (mine && mine.group.parent) mine.group.visible = false; W.speed = 0; const a = wc + look.yaw, b = E1[4]; W.yaw = -E1[3]; [W.x, , W.z] = E1; W.fl = null; camera.position.set(E1[0] - Math.sin(a) * b, E1[1] + (b ? 1.2 - look.pitch * b * 0.8 : 0), E1[2] + Math.cos(a) * b); if (b) camera.position.y = Math.max(camera.position.y, env.height(camera.position.x, camera.position.z) + 0.6); camera.quaternion.setFromEuler(e.set(b ? look.pitch - 0.12 : look.pitch, -a, 0)); return b ? 0.3 : 0.05;
  }
  // the camera is your own eyes. gives how close things may be drawn
  function foot(dt) {
    if (yard && yard.driving()) return behindWheel(dt); if (W.cab && W.seat) return seatedThere(dt);
    const p = cams.pad; look.yaw += p.rx * dt * 2.4; look.pitch = clamp(look.pitch - p.ry * dt * 1.7, -1.35, 1.3); const cy = W.cam - look.yaw;
    const GB = yard && yard.grab ? yard.grab(W, dt) : null; if (GB) { W.x = GB.x; W.z = GB.z; W.y = GB.y; W.yaw = W.cam = GB.yaw; W.vx = W.vz = 0; W.speed = GB.speed; W.fl = null; } const m = GB ? 0 : Math.min(1, Math.hypot(p.lx, p.ly)), go = m < 0.12 ? 0 : m < 0.86 ? 0.5 + 1.15 * (m - 0.12) / 0.74 : 1.65 + 2.75 * (m - 0.86) / 0.14, a = Math.atan2(-p.lx, -p.ly), rear = Math.abs(a) > 1.95, sp = go * (rear ? 0.6 : 1), k = 1 - Math.exp(-dt * (go ? 6 : 9));
    const dx = -Math.sin(cy + a) * (go ? sp : 0), dz = -Math.cos(cy + a) * (go ? sp : 0); W.vx += (dx - W.vx) * k; W.vz += (dz - W.vz) * k;
    if (dt > 0 && !GB) {
      const Pl = plats(); if (!W.fl && !W.cab) around(); const n = Math.max(1, Math.ceil(Math.hypot(W.vx, W.vz) * dt / 0.1)), h = dt / n, stuck = shut(W.x, W.z, Pl);
      for (let i = 0; i < n; i++) { const nx = W.x + W.vx * h, nz = W.z + W.vz * h, steep = (x, z) => !W.fl && gnd(x, z) - W.y > 0.45 + Math.hypot(x - W.x, z - W.z) * 1.4, no = (x, z) => !stuck && (shut(x, z, Pl) || steep(x, z)); const L0 = floorAt(Pl, W.x, W.z, W.y, 0.48); if (L0) W.y = Math.max(W.y, L0.y - 0.3); if (!no(nx, nz)) { W.x = nx; W.z = nz; } else if (!no(nx, W.z)) { W.x = nx; W.vz *= 0.2; } else if (!no(W.x, nz)) { W.z = nz; W.vx *= 0.2; } else { W.vx = W.vz = 0; } }
    }
    const e0 = gnd(W.x, W.z), F0 = floorAt(plats(), W.x, W.z, W.y, 0.6), g = F0 && F0.y > e0 - 0.02 ? F0.y : e0; W.fl = F0 && F0.y > e0 - 0.02 ? F0.f : null; W.y += (g - W.y) * (1 - Math.exp(-dt * 16)); if (Math.abs(g - W.y) > 1.5) W.y = g; const real = GB ? Math.abs(GB.speed) : Math.hypot(W.vx, W.vz); if (!GB) W.speed = rear ? -real : real;
    // the body turns to where it walks; standing still it follows your eyes only when you look far round
    const aim = go ? cy + clamp(rear ? wrap(a - Math.PI) : a, -1.1, 1.1) : cy, off = wrap(aim - W.yaw), d = GB ? 0 : wrap(cy - W.yaw); if (go) W.yaw += off * (1 - Math.exp(-dt * 8)); else if (Math.abs(d) > 0.85) W.yaw += (d - Math.sign(d) * 0.85) * (1 - Math.exp(-dt * 10));
    let ex = 0; eye.set(0, 1.66, -0.12); if (mine && mine.ok) { mine.group.visible = true; mine.group.position.set(W.x, W.y, W.z); mine.group.rotation.set(0, W.yaw, 0); { const H = GB || (yard && yard.carry ? yard.carry(mine, dt) : null); mine.pose({ mode: 'walk', speed: W.speed, look: [wrap(cy - W.yaw), look.pitch], bend: H ? H.bend : undefined, seat: H && H.hands ? H : undefined }, dt); } mine.eye(eye); ex = eye.x; if (mine.steps !== W.step) { if (W.step && real > 0.4) audio.shot((W.fl || (W.cab || env.paved(W.x, W.z)) || (town && gnd(W.x, W.z) > 0 && W.hard) ? 'step' : 'step-grass') + Math.floor(Math.random() * (W.fl || (W.cab || env.paved(W.x, W.z)) ? 4 : 2)), clamp(0.22 + real * 0.11, 0, 0.6), 0.92 + Math.random() * 0.16); W.step = mine.steps; } }
    // a head keeps itself steadier than the body under it
    if (cams.fresh) bob.copy(eye); else { bob.x += (eye.x * 0.6 - bob.x) * (1 - Math.exp(-dt * 18)); bob.y += (eye.y - bob.y) * (1 - Math.exp(-dt * 16)); bob.z += (eye.z - bob.z) * (1 - Math.exp(-dt * 18)); } void ex;
    camera.position.copy(bob).applyAxisAngle(v2.set(0, 1, 0), W.yaw); camera.position.x += W.x; camera.position.y += W.y; camera.position.z += W.z; camera.quaternion.setFromEuler(e.set(look.pitch, cy, 0));
    // in the cabin everything is measured on the plane, so it banks and climbs with you in it
    if (W.cab) { const G = model().group; camera.position.applyQuaternion(G.quaternion).add(G.position); camera.quaternion.premultiply(G.quaternion); if (mine) { mine.group.position.applyQuaternion(G.quaternion).add(G.position); mine.group.quaternion.premultiply(G.quaternion); } }
    if (yard && yard.step) yard.step(W, dt); return W.cab || (yard && yard.close && yard.close()) ? 0.05 : 0.09;
  }

  // ---- every frame ----
  function update(dt, pilotShown) {
    const P = plane(), want = DRESS[P.mil ? 'fighter' : P.kind] || 'ga', pit = cockpit(); if (door > 0 && (door -= dt) <= 0) sys.doorL = 0;
    if (want !== dress) { dress = want; if (mine) mine.free(); mine = null; const me = makePerson({ outfit: want }); me.ready.then(() => { if (dress === want) mine = me; }); }
    // seen from close by outside, a fighter shows its real cockpit under the glass
    if (pit && pit.ready) { const g = model().group, near = !cams.panel && noseFar(g, P) < (P.kind === 'airliner' ? 26 : P.id === 'f16' || P.id === 'f22' || P.id === 'mig29' || P.id === 'su35' ? 45 : 0), home = near ? g : pit.scene; if (pit.root.parent !== home) { home.add(pit.root); pit.root.traverse(o => { if (!o.isMesh || o.renderOrder === 2 || !o.material.isMeshStandardMaterial) return; const m = o.material; m.polygonOffset = near; m.polygonOffsetFactor = near ? 2 : 0; m.polygonOffsetUnits = near ? 1400 : 0; }); pit.root.position.set(near ? P.eye[0] : 0, near ? P.eye[1] : 0, near ? P.eye[2] : 0); } pit.root.scale.setScalar(near && P.pitK || 1); for (const o of model().tub || []) o.visible = !near; }
    if (cams.panel && !cams.part && !cams.roam) mySeat = cams.seat; if (!cams.panel) sway[0] = sway[1] = sway[2] = 0; if (!mine || !mine.ok) return; const p = mine;
    if (W.on) { put(p, scene); p.first(true); p.group.visible = true; if (p.mask) p.mask(false); return; }
    const inside = cams.panel, i = Math.min(mySeat, seats().length - 1); if (p.mask) p.mask(true);
    if (inside && !body && !I.on) sway[0] = sway[1] = sway[2] = 0; const parent = inside ? ((body || I.on) && pit && pit.ready ? pit.scene : null) : P.kind !== 'airliner' || noseFar(model().group, P) < 160 ? model().group : null; put(p, parent); if (!parent) return; p.first(inside); p.group.visible = true;
    if (I.on && !cams.roam) I.on = false; const want2 = I.on && inside ? roam(dt, p) : NONE, kb = 1 - Math.exp(-dt * (act ? 22 : 11)), up = I.on && I.stand && inside, S = seated(P.id, i, pit, I.on ? 'rest' : how(), p.mem || (p.mem = {}), dt);
    if (act && inside) { if (act.up !== up) { if (act.done && !act.short) act.done(); act = null; I.face = null; } else pressing(p, S, dt); } else if (act) { if (act.done && !act.short) act.done(); act = null; }
    for (let j = 0; j < 3; j++) bend[j] += ((inside ? want2[j] + (act ? act.b[j] * act.k : 0) : 0) - bend[j]) * (dt > 0 ? kb : 0);
    if (up) {
      // on your feet between the seats
      const D = deckOf(pit), low = I.low + (act ? (act.low - I.low) * act.k : 0); for (const k in only) delete only[k]; if (GR.k > 0 && !act) only[GR.f] = GR.o; if (act) only[act.f] = wh[act.f]; p.group.rotation.set(0, I.yaw, 0); p.group.position.set(I.x, D.y, I.z); p.pose({ mode: 'walk', speed: I.speed, look: [wrap(-look.yaw - I.yaw), look.pitch], bend, low, seat: act || GR.k > 0 ? { hands: only } : null }, dt); p.eye(eye);
      if (p.steps !== I.step) { if (I.step && Math.abs(I.speed) > 0.3) audio.shot('step' + Math.floor(Math.random() * 4), 0.2, 0.8 + Math.random() * 0.12); I.step = p.steps; }
      if (!I.bob) I.bob = eye.clone(); else { I.bob.x += (eye.x * 0.7 - I.bob.x) * (1 - Math.exp(-dt * 18)); I.bob.y += (eye.y - I.bob.y) * (1 - Math.exp(-dt * 14)); I.bob.z += (eye.z - I.bob.z) * (1 - Math.exp(-dt * 18)); } v.copy(I.bob).applyAxisAngle(UP, I.yaw); sway[0] = I.x + v.x; sway[1] = D.y + v.y; sway[2] = I.z + v.z; return;
    }
    p.pose({ mode: 'sit', speed: 0, seat: pool, bend, tuck: inside ? TUCK * smooth(0.25, 1.0, -look.pitch) : 0, up: act && inside ? -act.low * act.k : 0, look: inside ? [clamp(look.yaw * -0.3, -0.25, 0.25), 0] : [clamp(-inp.roll * 0.4 - inp.yaw * 0.3, -0.6, 0.6) + Math.sin(performance.now() * 0.0004) * 0.15, -0.05] }, dt);
    sit(p.group, p.sitEye, S, inside ? null : P.eye);
    // the head goes along when you lean, so what you see goes along too
    if (inside && Math.abs(bend[0]) + Math.abs(bend[1]) > 0.002) { p.eye(eye).sub(p.sitEye).applyAxisAngle(UP, S.turn || 0); const k = Math.min(1, (Math.abs(bend[0]) + Math.abs(bend[1])) * 12); sway[0] = eye.x * k; sway[1] = eye.y * k; sway[2] = eye.z * k; } else sway[0] = sway[1] = sway[2] = 0;
  }
  // another player's pilot. o: their plane, d: what they last said, g: where their plane is drawn
  // how far the camera is from the cockpit windows
  const nv = new THREE.Vector3(), noseFar = (g, P) => nv.set(...P.eye).applyQuaternion(g.quaternion).add(g.position).distanceTo(camera.position);
  const SK = ['a', 'b', 'c'], NONE = [0, 0, 0];
  function other(o, d, dt, hash) {
    const far = d.w ? Math.hypot(d.w[0] - camera.position.x, d.w[1] - camera.position.y, d.w[2] - camera.position.z) : camera.position.distanceTo(o.plane.group.position), show = far < 450 && !d.down && (d.w || o.P.kind !== 'airliner' || noseFar(o.plane.group, o.P) < 160);
    if (!show) { if (o.crew) o.crew.group.visible = false; return; } if (!o.crew) o.crew = makePerson({ outfit: DRESS[o.P.mil ? 'fighter' : o.P.kind] || 'ga', skin: SK[hash % 3] }); const c = o.crew; if (!c.ok) return; c.group.visible = true; if (c.mask) c.mask(!d.w);
    if (d.w) {
      const w = d.w, age = clamp((Date.now() - d.at) / 1000, 0, 0.6), x = w[0] - Math.sin(w[3]) * w[4] * age, z = w[2] - Math.cos(w[3]) * w[4] * age; put(c, scene); const g = c.group; if (!o.wk || Math.hypot(g.position.x - x, g.position.z - z) > 12) { g.position.set(x, w[1], z); g.rotation.set(0, w[3], 0); o.wk = true; }
      const k = 1 - Math.exp(-dt * 8), px = g.position.x, pz = g.position.z; g.position.x += (x - px) * k; g.position.z += (z - pz) * k; g.position.y = env.height(g.position.x, g.position.z); g.rotation.y += wrap(w[3] - g.rotation.y) * k; o.vs = (o.vs || 0) + (w[4] - (o.vs || 0)) * k; c.pose({ mode: 'walk', speed: Math.abs(o.vs) < 0.05 ? 0 : o.vs }, dt);
    } else { o.wk = false; put(c, o.plane.group); const S = seated(o.P.id, d.st || 0, null, d.gv ? 'rest' : 'fly', c.mem || (c.mem = {}), dt); c.pose({ mode: 'sit', speed: 0, seat: pool }, dt); sit(c.group, c.sitEye, S, o.P.eye); }
  }
  // a friend who sits in someone's plane. host: the plane they are in, or null for the plane I am in
  function aboard(o, i, host, dt, hash, flies, rm) {
    const P = host ? host.P : plane(), pit = cockpit(), inside = !host && cams.panel, parent = inside ? (pit && pit.ready ? pit.scene : null) : host ? host.plane.group : model().group, kind = DRESS[P.mil ? 'fighter' : P.kind] || 'ga';
    if (o.crew && o.dress && o.dress !== kind) { o.crew.free(); o.crew = null; } if (!o.crew) o.crew = makePerson({ outfit: kind, skin: SK[hash % 3] }); o.dress = kind; const c = o.crew; if (!c.ok) return; if (!parent) { c.group.visible = false; return; }
    if (rm && inside && FLOOR[P.id]) { c.group.visible = true; put(c, parent); const g = c.group, k = o.rm ? 1 - Math.exp(-dt * 8) : 1; o.rm = true; g.position.x += (rm[0] - g.position.x) * k; g.position.z += (rm[1] - g.position.z) * k; g.position.y = FLOOR[P.id]; g.rotation.set(0, g.rotation.y + wrap(rm[2] - g.rotation.y) * k, 0); c.pose({ mode: 'walk', speed: Math.abs(rm[3]) < 0.05 ? 0 : rm[3], low: rm[4] }, dt); return; } o.rm = false;
    c.group.visible = true; if (c.mask) c.mask(true); o.wk = false; put(c, parent); const S = seated(P.id, i, inside ? pit : null, flies ? 'fly' : 'rest', c.mem || (c.mem = {}), dt); c.pose({ mode: 'sit', speed: 0, seat: pool, look: [Math.sin(performance.now() * 0.0005 + hash) * 0.22, -0.05] }, dt); sit(c.group, c.sitEye, S, inside ? null : P.eye);
  }
  // am I standing beside this friend's plane?
  const beside = o => { if (!W.on || !o) return false; const g = o.plane.group.position, P = o.P, D = DOOR[P.id] || DOOR.c172, d = Math.hypot(W.x - g.x, W.z - g.z); if (P.kind === 'airliner') return d < Math.max(P.span, P.length) / 2 + 4; v.set(D[0], 0, D[1]).applyQuaternion(o.plane.group.quaternion).add(g); return Math.hypot(W.x - v.x, W.z - v.z) < 4.5 || d < 4.5; };
  return {
    I, GR, reaches, rise, down, seatNear, hasDeck, get roaming() { return I.on; }, sway, inside: () => (I.on && I.stand ? [I.x, I.z, I.yaw, I.speed, I.low].map(n => Math.round(n * 100) / 100) : null), press, get busy() { return act ? act.k : 0; }, aboard, beside, get seat() { return mySeat; }, set seat(i) { mySeat = i; }, update, other, foot, blocked: (x, z) => blocked(x, z), aft: (at, yaw) => (fade ? fade(() => aft(at, yaw)) : aft(at, yaw)), aftNow: aft, toCabin, toPit, shut: (x, z, y, L) => { const y0 = W.y, c0 = W.cab, f0 = W.fl; W.y = y; W.cab = true; W.fl = L[0]; const r = shut(x, z, L); W.y = y0; W.cab = c0; W.fl = f0; return r; }, resurvey() { if (!hull) survey(); }, setAt(x, y, z, yaw) { W.x = x; W.y = y; W.z = z; W.vx = W.vz = 0; if (yaw !== undefined) { W.cam = W.yaw = yaw; look.yaw = 0; } }, out: () => (fade ? fade(() => { if (!W.on) out(); }, why()) : out()), outNow: out, inNow: inn, in: seat => (fade ? fade(() => inn(seat), '') : inn(seat)), why, near: reach, seats, get on() { return W.on; }, get walker() { return W; }, get person() { return mine; }, get body() { return body; }, set body(b) { body = b; }, get plans() { return [hull, town]; }, survey,
    reset() { if (I.on) { I.on = false; cams.set('captain'); } act = null; W.seat = null; if (W.on) { W.on = W.cab = false; W.fl = null; hull = town = null; cams.set(back === 'walk' ? 'captain' : back); } door = 0; sys.doorL = 0; }, report: () => (W.on && !W.cab ? [W.x, W.y, W.z, W.yaw, W.speed].map((n, i) => Math.round(n * (i < 3 ? 100 : 1000)) / (i < 3 ? 100 : 1000)) : null),
  };
}

// The pilot. You can sit in any seat, climb out, walk or run about, and climb back in. Other players see your pilot, and you see theirs.
import * as THREE from 'https://cdnjs.cloudflare.com/ajax/libs/three.js/0.160.0/three.module.min.js';
import { makePerson } from './person.js';
import { SEATS, HOLDS, REST, DOOR, BOTH } from './seats.js';
const UP = new THREE.Vector3(0, 1, 0), V = (x = 0, y = 0, z = 0) => new THREE.Vector3(x, y, z), clamp = (x, a, b) => (x < a ? a : x > b ? b : x), wrap = a => Math.atan2(Math.sin(a), Math.cos(a)), DRESS = { prop: 'ga', fighter: 'jet', airliner: 'cap' };
export { SEATS };

// A plan of what stands in the way, drawn from the real shapes: every spot where something is between knee and head height.
function plan(meshes, cx, cz, R, cell, env) {
  const n = Math.ceil(2 * R / cell), hit = new Uint8Array(n * n), low = new Float32Array(n * n).fill(NaN), m = new THREE.Matrix4(), im = new THREE.Matrix4(); let P = new Float32Array(3e4);
  const mark = (x, y, z) => { const i = Math.floor((x - cx + R) / cell), k = Math.floor((z - cz + R) / cell); if (i < 0 || k < 0 || i >= n || k >= n) return; const c = k * n + i; if (hit[c]) return; if (low[c] !== low[c]) low[c] = env.height(x, z); const h = y - low[c]; if (h > 0.32 && h < 1.64) hit[c] = 1; };
  const one = (g, mat) => {
    const a = g.attributes.position, ix = g.index && g.index.array, e = mat.elements; if (P.length < a.count * 3) P = new Float32Array(a.count * 3); let near = false;
    for (let i = 0; i < a.count; i++) { const x = a.getX(i), y = a.getY(i), z = a.getZ(i), X = P[i * 3] = e[0] * x + e[4] * y + e[8] * z + e[12]; P[i * 3 + 1] = e[1] * x + e[5] * y + e[9] * z + e[13]; const Z = P[i * 3 + 2] = e[2] * x + e[6] * y + e[10] * z + e[14]; if (Math.abs(X - cx) < R && Math.abs(Z - cz) < R) near = true; }
    if (!near && a.count > 200) return; const T = ix ? ix.length : a.count, g0 = env.height(cx, cz), top = g0 + 4 + R * 0.05, bot = g0 - 3 - R * 0.05;
    for (let t = 0; t < T; t += 3) {
      const A = (ix ? ix[t] : t) * 3, B = (ix ? ix[t + 1] : t + 1) * 3, C = (ix ? ix[t + 2] : t + 2) * 3, y0 = Math.min(P[A + 1], P[B + 1], P[C + 1]), y1 = Math.max(P[A + 1], P[B + 1], P[C + 1]); if (y0 > top || y1 < bot) continue;
      const x0 = Math.min(P[A], P[B], P[C]), x1 = Math.max(P[A], P[B], P[C]), z0 = Math.min(P[A + 2], P[B + 2], P[C + 2]), z1 = Math.max(P[A + 2], P[B + 2], P[C + 2]); if (x1 < cx - R || x0 > cx + R || z1 < cz - R || z0 > cz + R || (y1 - y0 < 0.01 && x1 - x0 > 6 && y1 < g0 + 0.5)) continue;
      const q = clamp(Math.ceil(Math.max(x1 - x0, z1 - z0, y1 - y0) / (cell * 0.9)), 1, 90); for (let i = 0; i <= q; i++) for (let j = 0; j <= q - i; j++) { const u = i / q, v = j / q, w = 1 - u - v; mark(P[A] * w + P[B] * u + P[C] * v, P[A + 1] * w + P[B + 1] * u + P[C + 1] * v, P[A + 2] * w + P[B + 2] * u + P[C + 2] * v); }
    }
  };
  for (const o of meshes) { if (o.isInstancedMesh) { const c = Math.min(o.count, 400); for (let i = 0; i < c; i++) { o.getMatrixAt(i, im); one(o.geometry, m.multiplyMatrices(o.matrixWorld, im)); } } else one(o.geometry, o.matrixWorld); }
  const at = (x, z) => { const i = Math.floor((x - cx + R) / cell), k = Math.floor((z - cz + R) / cell); return i < 0 || k < 0 || i >= n || k >= n ? 0 : hit[k * n + i]; };
  return { cx, cz, R, at, hits: () => hit.reduce((a, b) => a + b, 0) };
}

export function makeCrew({ scene, env, s, inp, set, sys, look, camera, plane, model, cockpit, cams, audio, tell, fade, crowd = () => false, how = () => 'fly' }) {
  let mine = null, dress = '', seenKind = ''; const W = { on: false, x: 0, y: 0, z: 0, yaw: 0, cam: 0, speed: 0, vx: 0, vz: 0, step: 0 }, eye = V(), bob = V(), v = V(), v2 = V(), q = new THREE.Quaternion(), e = new THREE.Euler(0, 0, 0, 'YXZ');
  let hull = null, town = null, door = 0, body = true, back = 'captain';
  let mySeat = 0; const seats = () => (SEATS[plane().id] || SEATS.c172).filter(q => !q.tight || crowd()), moving = () => Math.hypot(s.v[0], s.v[1], s.v[2]);
  // ---- sitting ----
  const pool = { lean: 0, feet: { L: [0, 0, 0, 0], R: [0, 0, 0, 0] }, hands: null }, hand = { L: { p: [0, 0, 0], c: 1 }, R: { p: [0, 0, 0], c: 1 } }; for (const f of ['L', 'R']) Object.assign(hand[f], { f: [0, 0, -1], n: [0, -1, 0], g: new Array(20).fill(0), W: [0, 0, 0], G: [] });
  // how: 'fly' holds the controls, 'up' has the power hand off the levers, 'rest' has both hands on the legs. mem: whose hands these are, so they move there and do not jump
  const LAP = [10, -6, 8, 10, 14, 20, 10, 17, 24, 12, 20, 28, 14, 23, 32, 16, 0, 0, 0, 0], qw = V();
  function seated(id, i, pit, how = 'rest', mem = null, dt = 0) {
    const S = (SEATS[id] || SEATS.c172)[i] || SEATS.c172[0], H = (HOLDS[id] || HOLDS.c172)[i], at = S.at, live = (on, p) => { v.set(p[0], p[1], p[2]); if (pit && on) pit.at(on, v); return v; }; pool.lean = (H || REST).lean; pool.elbow = H ? H.elbow : undefined;
    for (const f of ['L', 'R']) { const t = (H || REST).feet[f], o = pool.feet[f]; if (H) { live(t[4], t).toArray(o); o[0] -= at[0]; o[1] -= at[1]; o[2] -= at[2]; } else { o[0] = t[0]; o[1] = t[1]; o[2] = t[2]; } o[3] = t[3]; }
    pool.hands = hand; for (const f of ['L', 'R']) { const o = hand[f], power = f === (i % 2 || id[0] === 'f' ? 'L' : 'R'), off = !H || how === 'rest' || (how === 'up' && power), two = off && H && how === 'up' && BOTH[id] ? BOTH[id][i] : null, h = two || (off ? REST : H).hands[f], key = two ? 'both' : off ? 'lap' : 'hold'; if (!off || two) { live(h.on, h.w).toArray(o.W); o.W[0] -= at[0]; o.W[1] -= at[1]; o.W[2] -= at[2]; o.w = o.W; for (const k of ['f', 'n']) { v.set(...h[k]); if (pit && h.on) pit.turn(h.on, v); v.toArray(o[k]); } for (let j = 0; j < 20; j++) o.G[j] = h.g[j]; o.g = o.G; } else { v.set(...h.f).normalize().toArray(o.f); qw.set(...h.n).normalize().toArray(o.n); for (let j = 0; j < 3; j++) o.W[j] = h.p[j] - o.f[j] * 0.092 - o.n[j] * 0.022; for (let j = 0; j < 20; j++) o.G[j] = LAP[j]; o.w = o.W; o.g = o.G; } o.c = h.c;
      if (!mem) continue; const m = mem[f] || (mem[f] = { key, t: 9, from: null, last: null }); if (m.key !== key) { m.key = key; m.t = 0; m.from = m.last; } m.t += dt; if (m.from && m.t < 0.7) { const x = m.t / 0.7, k = x * x * (3 - 2 * x), F = m.from; for (let j = 0; j < 3; j++) { o.W[j] = F.w[j] + (o.W[j] - F.w[j]) * k; o.f[j] = F.f[j] + (o.f[j] - F.f[j]) * k; o.n[j] = F.n[j] + (o.n[j] - F.n[j]) * k; } o.W[1] += Math.sin(Math.PI * k) * 0.05; const h2 = Math.min(1, k * 1.4); for (let j = 0; j < 20; j++) o.G[j] = F.g[j] + (o.G[j] - F.g[j]) * h2; }
      m.last = { w: [...o.W], f: [...o.f], n: [...o.n], g: [...o.G] }; }
    return S;
  }
  // ---- pressing things: the nearer hand lets go, puts its first finger on the spot, presses, and goes back ----
  const POINT = [34, 6, 26, 30, 3, 7, 4, 60, 84, 44, 66, 88, 46, 68, 88, 46, 0, 0, 0, 0], w0 = V(), w1 = V(), fd = V(), pn = V(), tip = V(), ease = x => { x = clamp(x, 0, 1); return x * x * (3 - 2 * x); }; let act = null;
  function press(get, done, hold) {
    if (act && act.done) { act.done(); act.done = null; } const S = seats()[mySeat], pit = cockpit(); if (!cams.panel || !body || !mine || !mine.ok || !pit || !pit.ready || !S || !get(tip)) { if (done) done(); return false; }
    const x = tip.x - S.at[0], right = mySeat % 2 === 1, f = right ? (x > 0.16 ? 'R' : 'L') : x < -0.16 ? 'L' : 'R', far = tip.sub(v.set(...S.at)).length(); act = { f, get, done, hold, t: act && act.f === f && act.k > 0.3 ? act.go * act.k * 0.6 : 0, go: 0.20 + far * 0.14, stay: 0.20, back: 0.34, k: 0 }; return true;
  }
  function pressing(p, S, dt) {
    const a = act, o = hand[a.f], sd = a.f === 'L' ? -1 : 1; a.t += dt; if (a.hold && a.t > a.go + 0.1) { if (a.hold()) a.t = a.go + 0.1; else a.hold = null; } if (!o.w || a.t > a.go + a.stay + a.back) { if (a.done) a.done(); act = null; return; }
    const k = a.k = a.t < a.go ? ease(a.t / a.go) : a.t < a.go + a.stay ? 1 : 1 - ease((a.t - a.go - a.stay) / a.back); if (a.t >= a.go && a.done) { a.done(); a.done = null; }
    if (!a.get(tip)) return; tip.sub(v.set(...S.at)); fd.copy(tip).sub(v.set(sd * 0.17, -0.22, -0.02)).normalize(); const poke = a.t < a.go ? 0.012 * (1 - k) + 0.004 : -0.002; tip.addScaledVector(fd, -poke); pn.set(-sd * 0.45, -1, 0.1); if (fd.y > 0.45) pn.set(-sd * 0.5, -0.2, -1); pn.addScaledVector(fd, -pn.dot(fd)).normalize();
    p.wristFor(a.f, tip, fd, pn, POINT, w1); w0.set(...o.w); const lift2 = Math.sin(Math.PI * k) * 0.035; w0.lerp(w1, k); w0.y += lift2; w0.z += lift2 * 0.8; w0.toArray(o.W); v.set(...o.f).lerp(fd, k).normalize().toArray(o.f); v.set(...o.n).lerp(pn, k).normalize().toArray(o.n); const h = ease(k * 1.5); for (let j = 0; j < 20; j++) o.G[j] += (POINT[j] - o.G[j]) * h;
  }
  // the head goes to the seat's eye point; whoever squeezes in sits turned sideways
  const sit = (g, head, S, from) => { const t = S.turn || 0; g.rotation.set(0, t, 0); g.position.set(...(S.body || S.at)).sub(v.copy(head).applyAxisAngle(UP, t)); if (from) g.position.add(v.set(...from)); };
  const put = (p, parent) => { if (p.group.parent !== parent) { if (parent) parent.add(p.group); else p.group.removeFromParent(); } };

  // ---- walking ----
  const solid = root => { const L = []; root.updateMatrixWorld(true); (function go(o) { if (!o.visible || o.isSkinnedMesh || (mine && o === mine.group)) return; if (o.isMesh && o.geometry.attributes.position && !(o.material.transparent && o.material.depthWrite === false) && !o.isPoints) L.push(o); for (const c of o.children) go(c); })(root); return L; };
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
  const world = (x, z) => { q.set(s.q[0], s.q[1], s.q[2], s.q[3]); return v.set(x, 0, z).applyQuaternion(q).add(v2.set(...s.p)); };
  const why = () => (s.crashed ? 'The plane is wrecked' : !s.wheelsDown ? 'You can only get out on the ground' : moving() > 1 ? 'Stop the plane first' : '');
  function out() {
    const no = why(); if (no) { tell(no); return false; } if (W.on) return true;
    const P = plane(), D = DOOR[P.id] || DOOR.c172; back = cams.id; set.brake(1); set.throttle(0); if (P.kind === 'prop') { sys.doorL = 1; door = 1.5; }
    survey(); W.on = true; let ok = false; for (let k = 0; k < 40 && !ok; k++) { world(D[0] - k * 0.25, D[1]); W.x = v.x; W.z = v.z; if (k === 0) { town = null; around(); } ok = !blocked(W.x, W.z); }
    W.y = env.height(W.x, W.z); world(0, D[1] * 0.35); W.cam = W.yaw = Math.atan2(-(v.x - W.x), -(v.z - W.z)); W.speed = W.vx = W.vz = 0; look.yaw = 0; look.pitch = 0.02; look.zoom = 1; cams.set('walk'); tell('Left stick: walk. Push it all the way to run'); return true;
  }
  const reach = () => { if (!W.on) return false; const P = plane(); if (Math.hypot(W.x - s.p[0], W.z - s.p[2]) > Math.max(P.span, P.length) / 2 + 4) return false; if (P.kind !== 'airliner') { const D = DOOR[P.id]; world(D[0], D[1]); return Math.hypot(W.x - v.x, W.z - v.z) < 4.5 || Math.hypot(W.x - s.p[0], W.z - s.p[2]) < 4.5; } return true; };
  function inn(seat = 0) { if (!W.on) return; W.on = false; town = hull = null; if (plane().kind === 'prop') { sys.doorL = 1; door = 1.2; } cams.set(['captain', 'first', 'third', 'fourth'][seat]); }
  // the camera is your own eyes. gives how close things may be drawn
  function foot(dt) {
    const p = cams.pad; look.yaw += p.rx * dt * 2.4; look.pitch = clamp(look.pitch - p.ry * dt * 1.7, -1.35, 1.3); const cy = W.cam - look.yaw;
    const m = Math.min(1, Math.hypot(p.lx, p.ly)), go = m < 0.12 ? 0 : m < 0.86 ? 0.5 + 1.15 * (m - 0.12) / 0.74 : 1.65 + 2.75 * (m - 0.86) / 0.14, a = Math.atan2(-p.lx, -p.ly), rear = Math.abs(a) > 1.95, sp = go * (rear ? 0.6 : 1), k = 1 - Math.exp(-dt * (go ? 6 : 9));
    const dx = -Math.sin(cy + a) * (go ? sp : 0), dz = -Math.cos(cy + a) * (go ? sp : 0); W.vx += (dx - W.vx) * k; W.vz += (dz - W.vz) * k;
    if (dt > 0) {
      around(); const n = Math.max(1, Math.ceil(Math.hypot(W.vx, W.vz) * dt / 0.1)), h = dt / n, stuck = blocked(W.x, W.z);
      for (let i = 0; i < n; i++) { const nx = W.x + W.vx * h, nz = W.z + W.vz * h, steep = (x, z) => env.height(x, z) - W.y > 0.45 + Math.hypot(x - W.x, z - W.z) * 1.4, no = (x, z) => !stuck && (blocked(x, z) || steep(x, z)); if (!no(nx, nz)) { W.x = nx; W.z = nz; } else if (!no(nx, W.z)) { W.x = nx; W.vz *= 0.2; } else if (!no(W.x, nz)) { W.z = nz; W.vx *= 0.2; } else { W.vx = W.vz = 0; } }
    }
    const g = env.height(W.x, W.z); W.y += (g - W.y) * (1 - Math.exp(-dt * 16)); if (Math.abs(g - W.y) > 1.5) W.y = g; const real = Math.hypot(W.vx, W.vz); W.speed = rear ? -real : real;
    // the body turns to where it walks; standing still it follows your eyes only when you look far round
    const aim = go ? cy + clamp(rear ? wrap(a - Math.PI) : a, -1.1, 1.1) : cy, off = wrap(aim - W.yaw), d = wrap(cy - W.yaw); if (go) W.yaw += off * (1 - Math.exp(-dt * 8)); else if (Math.abs(d) > 0.85) W.yaw += (d - Math.sign(d) * 0.85) * (1 - Math.exp(-dt * 10));
    let ex = 0; eye.set(0, 1.66, -0.12); if (mine && mine.ok) { mine.group.position.set(W.x, W.y, W.z); mine.group.rotation.set(0, W.yaw, 0); mine.pose({ mode: 'walk', speed: W.speed, look: [wrap(cy - W.yaw), look.pitch] }, dt); mine.eye(eye); ex = eye.x; if (mine.steps !== W.step) { if (W.step && real > 0.4) audio.shot((env.paved(W.x, W.z) || (town && env.height(W.x, W.z) > 0 && W.hard) ? 'step' : 'step-grass') + Math.floor(Math.random() * (env.paved(W.x, W.z) ? 4 : 2)), clamp(0.22 + real * 0.11, 0, 0.6), 0.92 + Math.random() * 0.16); W.step = mine.steps; } }
    // a head keeps itself steadier than the body under it
    if (cams.fresh) bob.copy(eye); else { bob.x += (eye.x * 0.6 - bob.x) * (1 - Math.exp(-dt * 18)); bob.y += (eye.y - bob.y) * (1 - Math.exp(-dt * 16)); bob.z += (eye.z - bob.z) * (1 - Math.exp(-dt * 18)); } void ex;
    camera.position.copy(bob).applyAxisAngle(v2.set(0, 1, 0), W.yaw); camera.position.x += W.x; camera.position.y += W.y; camera.position.z += W.z; camera.quaternion.setFromEuler(e.set(look.pitch, cy, 0)); return 0.09;
  }

  // ---- every frame ----
  function update(dt, pilotShown) {
    const P = plane(), want = DRESS[P.kind] || 'ga', pit = cockpit(); if (door > 0 && (door -= dt) <= 0) sys.doorL = 0;
    if (want !== dress) { dress = want; if (mine) mine.free(); mine = null; const me = makePerson({ outfit: want }); me.ready.then(() => { if (dress === want) mine = me; }); }
    // seen from close by outside, a fighter shows its real cockpit under the glass
    if (pit && pit.ready) { const g = model().group, near = (P.id === 'f16' || P.id === 'f22') && !cams.panel && camera.position.distanceTo(g.position) < 45, home = near ? g : pit.scene; if (pit.root.parent !== home) { home.add(pit.root); pit.root.traverse(o => { if (!o.isMesh || o.renderOrder === 2 || !o.material.isMeshStandardMaterial) return; const m = o.material; m.polygonOffset = near; m.polygonOffsetFactor = near ? 2 : 0; m.polygonOffsetUnits = near ? 1400 : 0; }); pit.root.position.set(near ? P.eye[0] : 0, near ? P.eye[1] : 0, near ? P.eye[2] : 0); } }
    if (cams.panel && !cams.part) mySeat = cams.seat; if (!mine || !mine.ok) return; const p = mine;
    if (W.on) { put(p, scene); p.first(true); p.group.visible = true; if (p.mask) p.mask(false); return; }
    const inside = cams.panel, i = Math.min(mySeat, seats().length - 1); if (p.mask) p.mask(true);
    const parent = inside ? (body && pit && pit.ready ? pit.scene : null) : P.kind !== 'airliner' ? model().group : null; put(p, parent); if (!parent) return; p.first(inside); p.group.visible = true;
    const S = seated(P.id, i, pit, how(), p.mem || (p.mem = {}), dt); if (act && inside) pressing(p, S, dt); else if (act) { if (act.done) act.done(); act = null; } p.pose({ mode: 'sit', speed: 0, seat: pool, look: inside ? [clamp(look.yaw * -0.3, -0.25, 0.25), 0] : [clamp(-inp.roll * 0.4 - inp.yaw * 0.3, -0.6, 0.6) + Math.sin(performance.now() * 0.0004) * 0.15, -0.05] }, dt);
    sit(p.group, p.sitEye, S, inside ? null : P.eye);
  }
  // another player's pilot. o: their plane, d: what they last said, g: where their plane is drawn
  const SK = ['a', 'b', 'c'];
  function other(o, d, dt, hash) {
    const far = d.w ? Math.hypot(d.w[0] - camera.position.x, d.w[1] - camera.position.y, d.w[2] - camera.position.z) : camera.position.distanceTo(o.plane.group.position), show = far < 450 && !d.down && (d.w || o.P.kind !== 'airliner');
    if (!show) { if (o.crew) o.crew.group.visible = false; return; } if (!o.crew) o.crew = makePerson({ outfit: DRESS[o.P.kind] || 'ga', skin: SK[hash % 3] }); const c = o.crew; if (!c.ok) return; c.group.visible = true; if (c.mask) c.mask(!d.w);
    if (d.w) {
      const w = d.w, age = clamp((Date.now() - d.at) / 1000, 0, 0.6), x = w[0] - Math.sin(w[3]) * w[4] * age, z = w[2] - Math.cos(w[3]) * w[4] * age; put(c, scene); const g = c.group; if (!o.wk || Math.hypot(g.position.x - x, g.position.z - z) > 12) { g.position.set(x, w[1], z); g.rotation.set(0, w[3], 0); o.wk = true; }
      const k = 1 - Math.exp(-dt * 8), px = g.position.x, pz = g.position.z; g.position.x += (x - px) * k; g.position.z += (z - pz) * k; g.position.y = env.height(g.position.x, g.position.z); g.rotation.y += wrap(w[3] - g.rotation.y) * k; o.vs = (o.vs || 0) + (w[4] - (o.vs || 0)) * k; c.pose({ mode: 'walk', speed: Math.abs(o.vs) < 0.05 ? 0 : o.vs }, dt);
    } else { o.wk = false; put(c, o.plane.group); const S = seated(o.P.id, d.st || 0, null, d.gv ? 'rest' : 'fly', c.mem || (c.mem = {}), dt); c.pose({ mode: 'sit', speed: 0, seat: pool }, dt); sit(c.group, c.sitEye, S, o.P.eye); }
  }
  // a friend who sits in someone's plane. host: the plane they are in, or null for the plane I am in
  function aboard(o, i, host, dt, hash, flies) {
    const P = host ? host.P : plane(), pit = cockpit(), inside = !host && cams.panel, parent = inside ? (pit && pit.ready ? pit.scene : null) : P.kind === 'airliner' ? null : host ? host.plane.group : model().group, kind = DRESS[P.kind] || 'ga';
    if (o.crew && o.dress && o.dress !== kind) { o.crew.free(); o.crew = null; } if (!o.crew) o.crew = makePerson({ outfit: kind, skin: SK[hash % 3] }); o.dress = kind; const c = o.crew; if (!c.ok) return; if (!parent) { c.group.visible = false; return; }
    c.group.visible = true; if (c.mask) c.mask(true); o.wk = false; put(c, parent); const S = seated(P.id, i, inside ? pit : null, flies ? 'fly' : 'rest', c.mem || (c.mem = {}), dt); c.pose({ mode: 'sit', speed: 0, seat: pool, look: [Math.sin(performance.now() * 0.0005 + hash) * 0.22, -0.05] }, dt); sit(c.group, c.sitEye, S, inside ? null : P.eye);
  }
  // am I standing beside this friend's plane?
  const beside = o => { if (!W.on || !o) return false; const g = o.plane.group.position, P = o.P, D = DOOR[P.id] || DOOR.c172, d = Math.hypot(W.x - g.x, W.z - g.z); if (P.kind === 'airliner') return d < Math.max(P.span, P.length) / 2 + 4; v.set(D[0], 0, D[1]).applyQuaternion(o.plane.group.quaternion).add(g); return Math.hypot(W.x - v.x, W.z - v.z) < 4.5 || d < 4.5; };
  return {
    press, get busy() { return act ? act.k : 0; }, aboard, beside, get seat() { return mySeat; }, set seat(i) { mySeat = i; }, update, other, foot, out: () => (fade ? fade(() => { if (!W.on) out(); }, why()) : out()), outNow: out, inNow: inn, in: seat => (fade ? fade(() => inn(seat), '') : inn(seat)), why, near: reach, seats, get on() { return W.on; }, get walker() { return W; }, get person() { return mine; }, get body() { return body; }, set body(b) { body = b; }, get plans() { return [hull, town]; }, survey,
    reset() { if (W.on) { W.on = false; hull = town = null; cams.set(back === 'walk' ? 'captain' : back); } door = 0; sys.doorL = 0; }, report: () => (W.on ? [W.x, W.y, W.z, W.yaw, W.speed].map((n, i) => Math.round(n * (i < 3 ? 100 : 1000)) / (i < 3 ? 100 : 1000)) : null),
  };
}

// Other players. Each player sends where their own plane is many times a second; everyone else draws it.
// Nothing here decides how a plane flies.
//
// Two ways to reach the others, same messages either way:
//   1. inside Claude: the page's "room" (the people who have it open right now);
//   2. on the open web: friends with the same code (see wire.js).
// With neither, the game simply runs solo.
import * as THREE from 'https://cdnjs.cloudflare.com/ajax/libs/three.js/0.160.0/three.module.min.js';

import { goodTx, goodTy } from './radio.js';
const PLANE_ID = /^[a-z0-9]{2,8}$/, num = (x, m = 1e6) => typeof x === 'number' && Number.isFinite(x) && Math.abs(x) <= m, nums = (a, n, m) => Array.isArray(a) && a.length === n && a.every(x => num(x, m)), clamp = (x, a, b) => (x < a ? a : x > b ? b : x);
export const cleanName = s => (typeof s === 'string' ? s.replace(/[^\p{L}\p{N} ._-]/gu, '').trim().slice(0, 14) : '');
const LUCK = Math.floor(Math.random() * 1e9);       // settles who moves when two planes start on the same spot
// What one player tells the others. Kept small: position, speed, attitude, controls, engine, wheels, type.
function pack(g, t, still) {
  const { s, plane, sky, walk, name, at, rd, st, gv, k, u, ask, dm, ht, mn, rm, vh, tx, ty, tw, sm, al, bd, bm, wg, mc, by, bb, rq, ra, mt, fl, nt, gd } = g, r = (x, k) => Math.round(x * k) / k, o = at || [0, 0], z = still ? 0 : 1;
  return { t: Math.round(t), r: LUCK, f: [r(s.p[0], 100), r(s.p[1], 100), r(s.p[2], 100), r(s.v[0] * z, 100), r(s.v[1] * z, 100), r(s.v[2] * z, 100), r(s.q[0], 1e5), r(s.q[1], 1e5), r(s.q[2], 1e5), r(s.q[3], 1e5)], c: [r(s.ail || 0, 50), r(s.el || 0, 50), r(s.rud || 0, 50), r(s.flap || 0, 50), r(s.spoil || 0, 50), r(s.burner || 0, 50)],
    thr: r(s.thr, 100), gear: r(s.gear, 50), down: s.crashed ? 1 : 0, plane, ...(o[0] || o[1] ? { o } : {}), ...(name ? { n: name } : {}), ...(rd ? { rd } : {}), ...(st ? { st } : {}), ...(gv ? { gv } : {}), ...(k ? { k: k.map(x => r(x, 100)) } : {}), ...(u ? { u: u.map(x => r(x, 200)) } : {}), ...(ask ? { ask: 1 } : {}), ...(dm ? { dm: dm.map(x => r(x, 100)) } : {}), ...(ht ? { ht } : {}), gd: typeof gd === 'number' ? r(gd, 100) : null, ...(mn ? { mn: 1 } : {}), ...(rm ? { rm } : {}), ...(vh ? { vh } : {}), ...(tx ? { tx } : {}), ...(ty ? { ty } : {}), ...(tw ? { tw: 1 } : {}), ...(mc ? { mc: 1 } : {}), ...(by ? { by: 1 } : {}), ...(s.rev > 0.02 ? { rv: 1 } : {}), ...(bb ? { bb } : {}), ...(rq ? { rq } : {}), ...(ra ? { ra } : {}), ...(mt ? { mt } : {}), ...(fl ? { fl } : {}), ...(nt ? { nt: 1 } : {}), ...(sm ? { sm } : {}), ...(bd ? { bd: 1 } : {}), ...(bm ? { bm } : {}), ...(wg ? { wg: 1 } : {}), ...(al ? { al: al.map((x, i) => r(x, i > 3 ? 2000 : i ? 100 : 1)) } : {}), ...(s.chute > 0.05 ? { pc: 1 } : {}), ...(walk ? { w: walk } : {}), ...(sky && sky.at ? { wx: sky.id, wt: sky.at } : {}) };
}
// Whatever arrives is checked before use: another player's page could send anything.
function read(d) {
  if (!d || !nums(d.f, 10)) return null; const w = nums(d.w, 5) ? [d.w[0], d.w[1], d.w[2], d.w[3], clamp(d.w[4], -6, 6)] : null;
  return { f: d.f, t: num(d.t, 1e13) ? d.t : null, r: num(d.r, 1e9) ? d.r : 0, at: Date.now(), w, gd: num(d.gd, 60) ? d.gd : d.gd === null ? null : undefined, o: nums(d.o, 2, 400) ? d.o : [0, 0], c: nums(d.c, 6, 2) ? d.c : [0, 0, 0, 0, 0, 0], n: cleanName(d.n), rd: num(d.rd, 1e9) ? d.rd : 0, st: Number.isInteger(d.st) ? clamp(d.st, 0, 3) : 0, gv: num(d.gv, 1e9) ? d.gv : 0, k: nums(d.k, 6, 9) ? d.k : null, u: nums(d.u, 9, 9) ? d.u : null, ask: d.ask === 1, mn: d.mn === 1, pc: d.pc === 1 ? 1 : 0, rm: nums(d.rm, 5, 60) ? d.rm : null, vh: nums(d.vh, 9, 1e9) ? d.vh : null, tx: goodTx(d.tx), ty: goodTy(d.ty), tw: d.tw === 1, mc: d.mc === 1, by: d.by === 1, rv: d.rv === 1, bb: nums(d.bb, 10, 1e6) || nums(d.bb, 20, 1e6) ? d.bb : null, rq: nums(d.rq, 3, 1e9) ? d.rq : null, ra: nums(d.ra, 3, 1e9) ? d.ra : null, mt: nums(d.mt, 4, 1e9) ? d.mt : null, fl: Number.isInteger(d.fl) ? clamp(d.fl, 0, 1e6) : 0, nt: d.nt === 1, sm: Number.isInteger(d.sm) ? clamp(d.sm, 0, 5) : 0, bd: d.bd === 1, bm: num(d.bm, 1e9) ? d.bm : 0, wg: d.wg === 1, al: nums(d.al, 7, 4000) && (d.al[0] === 1 || d.al[0] === 2) ? d.al : null, dm: nums(d.dm, 4, 1.01) ? d.dm.map(x => clamp(x, 0, 1)) : null, ht: nums(d.ht, 9, 1e9) ? d.ht : null, thr: num(d.thr) ? clamp(d.thr, 0, 1) : 0.5, gear: num(d.gear) ? clamp(d.gear, 0, 1) : 1, down: d.down === 1, plane: typeof d.plane === 'string' && PLANE_ID.test(d.plane) ? d.plane : 'c172', wx: typeof d.wx === 'string' && PLANE_ID.test(d.wx) ? d.wx : '', wt: num(d.wt, 1e13) && d.wt > 0 ? d.wt : 0 };
}

// Where a friend's plane is right now. Every friend has a small store of his own messages and a delay of his own, measured from how evenly his
// messages arrive: about a twentieth of a second on a good line, up to four tenths on a bad one. So a bad line only ever touches the plane it belongs to.
// Inside the store the way is drawn smoothly from message to message, never guessed. Then the plane is moved ahead by that delay along the way it
// flies, so that two who fly side by side really are side by side. On its wheels only the way along the ground is moved ahead: height, nose and
// wings are shown as they were, on the ground of this world. A plane that stands cannot hop or rear up, whatever the line does.
const V = () => new THREE.Vector3(), Q = () => new THREE.Quaternion();
// a number that glides to its new value
const glide = () => { let a = 0, b = 0, t0 = 0, tau = 1; return { at: t => b + (a - b) * Math.exp(-Math.max(0, t - t0) / tau), to(v, t, k) { a = this.at(t); b = v; t0 = t; tau = k; }, set(v) { a = b = v; } }; };
export function makeTrack(ground = null) {
  let B = [], d = null, came = [], eT = 0; const off = glide(), lag = glide(), eP = V(), eQ = Q(), ID = Q(), p0 = V(), q0 = Q(), p1 = V(), q1 = Q(), v = V(), va = V(), vb = V(), pa = V(), w = V(), ax = V(), dq = Q(), qa = Q(), qb = Q();
  // a message as numbers: when, place, speed, attitude, height over the ground it stands on, how much it flies (0 on the wheels .. 1)
  const note = n => ({ t: n.t, p: V().set(n.f[0], n.f[1], n.f[2]), v: V().set(n.f[3], n.f[4], n.f[5]), q: Q().set(n.f[6], n.f[7], n.f[8], n.f[9]).normalize(), low: n.gd !== null && n.gd !== undefined ? true : n.gd === undefined && Math.abs(n.f[4]) < 0.4 && Math.hypot(n.f[3], n.f[5]) < 25, h: typeof n.gd === 'number' ? n.gd : null, air: 1 });
  const fly = () => { for (let i = 1; i < B.length; i++) { const h = (B[i].t - B[i - 1].t) / 1000; B[i].air = clamp(B[i - 1].air + (B[i].low ? -h / 0.25 : h / 0.8), 0, 1); } };
  const spot = t => { let i = B.length - 2; while (i > 0 && B[i].t > t) i--; return Math.max(0, i); };
  // the way at a moment inside the store
  function speed(t, out) { if (B.length < 2) return out.copy(B[0].v); const i = spot(t), a = B[i], b = B[i + 1]; return out.copy(a.v).lerp(b.v, clamp((t - a.t) / (b.t - a.t), 0, 1)); }
  function turn(t, out) { if (B.length < 2) return out.copy(B[0].q); const i = spot(t), a = B[i], b = B[i + 1]; return out.copy(a.q).slerp(b.q, clamp((t - a.t) / (b.t - a.t), 0, 1)); }
  function guess(now, p, q) {
    const D = lag.at(now), T = now - off.at(now) - D, z = B[B.length - 1], t = clamp(T, B[0].t, z.t), dry = Math.max(0, T - z.t); let L = (D + dry) / 1000; if (L > 0.55) L = 0.55 + 0.45 * (1 - Math.exp(-(L - 0.55) / 0.45)); let air = z.air, h = z.h;
    if (B.length < 2) { p.copy(z.p); v.copy(z.v); q.copy(z.q); w.set(0, 0, 0); va.set(0, 0, 0); } else {
      const i = spot(t), a = B[i], b = B[i + 1], H = (b.t - a.t) / 1000, u = clamp((t - a.t) / (b.t - a.t), 0, 1), u2 = u * u, u3 = u2 * u; speed(t, v);
      p.copy(a.p).multiplyScalar(2 * u3 - 3 * u2 + 1).addScaledVector(b.p, 3 * u2 - 2 * u3); if (H < 1.2) p.addScaledVector(a.v, (u3 - 2 * u2 + u) * H).addScaledVector(b.v, (u3 - u2) * H); air = a.air + (b.air - a.air) * u; h = a.h !== null && b.h !== null ? a.h + (b.h - a.h) * u : u < 0.5 ? a.h : b.h;
      turn(t, q); const k = Math.min(140, t - B[0].t); w.set(0, 0, 0); va.set(0, 0, 0); if (k > 30) { speed(t - k, vb); va.copy(v).sub(vb).divideScalar(k / 1000).clampLength(0, 100); turn(t - k, qa); dq.copy(qa).invert().multiply(q); if (dq.w < 0) dq.set(-dq.x, -dq.y, -dq.z, -dq.w); const sn = Math.sqrt(Math.max(0, 1 - dq.w * dq.w)); if (sn > 1e-5) w.set(dq.x, dq.y, dq.z).multiplyScalar(2 * Math.acos(Math.min(1, dq.w)) / sn / (k / 1000)).clampLength(0, 9); }
    }
    const la = Math.min(L, 0.35); p.x += v.x * L + 0.5 * va.x * la * L; p.z += v.z * L + 0.5 * va.z * la * L; p.y += (v.y * L + 0.5 * va.y * la * L) * air; w.x *= air; w.z *= air; const g = w.length(); if (g > 1e-3) q.multiply(dq.setFromAxisAngle(ax.copy(w).divideScalar(g), g * Math.min(L, 0.42)));      // it goes on turning about its own axes: a roll stays a roll
    // on its wheels it stands on the ground of this world, as high as it stands at home
    if (air < 1 && h !== null && ground) { const y = ground(p.x, p.z) + h; if (Math.abs(y - p.y) < 6) p.y = y + (p.y - y) * air; }
  }
  function at(now, p, q) { if (!B.length) return p; guess(now, p, q); const k = Math.exp(-(now - eT) / 170); if (k > 0.004) { p.addScaledVector(eP, k); q.premultiply(dq.copy(ID).slerp(eQ, k)); } return p; }
  const reset = (n, now, o) => { d = n; B = [note(n)]; B[0].air = B[0].low ? 0 : 1; came = [[now, o]]; off.set(o); lag.set(90); eP.set(0, 0, 0); eQ.identity(); };
  return {
    at, get last() { return d; }, get delay() { return lag.at(performance.now()); },
    add(n, now) {
      if (n.t === null) n.t = now; const o = now - n.t, z = B[B.length - 1]; if (d && (n.o[0] !== d.o[0] || n.o[1] !== d.o[1])) d = null;
      if (!d || Math.abs(n.t - d.t) > 4000 || Math.abs(o - off.at(now)) > 3000 || (n.t > d.t && Math.hypot(n.f[0] - z.p.x, n.f[1] - z.p.y, n.f[2] - z.p.z) > 120 + Math.max(z.v.length(), Math.hypot(n.f[3], n.f[4], n.f[5])) * (n.t - z.t) / 1000 * 2)) { reset(n, now, o); return true; }
      // one that was overtaken on the way still helps to draw the way
      if (n.t <= d.t) { if (n.t > B[0].t && !B.some(b => b.t === n.t)) { B.push(note(n)); B.sort((a, b) => a.t - b.t); fly(); } return false; }
      at(now, p0, q0); came.push([now, o]); while (came.length > 3 && now - came[0][0] > 3500) came.shift(); let base = 1e12; for (const c of came) base = Math.min(base, c[1]); const late = came.map(c => c[1] - base).sort((a, b) => a - b), jit = late[Math.floor((late.length - 1) * 0.92)];
      B.push(note(n)); B[B.length - 1].air = B[B.length - 2].air; fly(); while (B.length > 3 && n.t - B[1].t > 1600) B.shift(); const gaps = []; for (let i = Math.max(1, B.length - 12); i < B.length; i++) gaps.push(B[i].t - B[i - 1].t); gaps.sort((a, b) => a - b); const want = clamp(gaps[gaps.length >> 1] * 1.1 + jit * 1.1 + 6, 45, 420), D = lag.at(now);
      if (Math.abs(base - off.at(now)) > 1) off.to(base, now, 900); if (Math.abs(want - D) > 2) lag.to(want, now, want > D ? 300 : 2600); d = n;
      // whatever still differs from what was on the screen a moment ago melts away
      guess(now, p1, q1); eP.copy(p0).sub(p1); if (eP.length() > 150) eP.set(0, 0, 0); eQ.copy(q1).invert().premultiply(q0); eT = now; return true;
    },
  };
}

export function startNet(getState, onChange, own = {}) {
  const net = { peers: new Map(), tracks: new Map(), online: false, via: null, code: '', sky: null, luck: LUCK, tick() {}, join() {}, leave() {} }, quiet = () => {}, now = () => performance.now(); let clock = 0;
  const put = (id, raw) => { const d = read(raw); if (!d) return; if (own.place) own.place(d); let T = net.tracks.get(id); if (!T) net.tracks.set(id, T = makeTrack(own.ground || null)); if (T.add(d, now())) net.peers.set(id, d); else if (net.peers.has(id)) net.peers.get(id).at = Date.now(); onChange(net); }, drop = id => { net.peers.delete(id); net.tracks.delete(id); onChange(net); };
  net.put = put; net.drop = drop;

  const c = window.claude;
  if (c && typeof c.use === 'function') {
    c.use('room').then(room => {
      if (!room) return; net.via = 'room'; let was = 0;
      net.tick = t => { clock = t; const n = now(); if (n - was > 108 && room.connected()) { was = n; room.presence(pack(getState(), t)).catch(quiet); } }; setInterval(() => { if (document.hidden && room.connected()) room.presence(pack(getState(), clock, true)).catch(quiet); }, 1000);
      room.onPeers(change => {
        const seen = new Set(); for (const p of change.peers) { if (p.sameTab || p.kind !== 'viewer') continue; seen.add(p.peer); put(p.peer, p.presence); }
        for (const id of [...net.peers.keys()]) if (!seen.has(id)) drop(id); onChange(net);
      }, quiet);
      room.onConnection(on => { net.online = on; onChange(net); }, quiet);
    }).catch(quiet);
    return net;
  }

  // the open web: a code brings friends together
  let sky = null, was = 0; net.via = 'web';
  net.join = async code => {
    net.leave(); if (!code) return; net.code = code; onChange(net); const { joinSky } = await import('./wire.js'); if (net.code !== code) return;
    sky = net.sky = await joinSky(code, { onState: put, onGone: drop, onChange: () => { net.online = !!sky && (sky.up || sky.direct > 0); onChange(net); }, ...own });
  };
  net.leave = () => { if (sky) sky.close(); sky = net.sky = null; net.code = ''; net.online = false; for (const id of [...net.peers.keys()]) drop(id); };
  // twenty times a second in flight, ten on a slow taxi, four when nothing moves at all
  let gap = 46; net.tick = t => { clock = t; const n = now(); if (sky && n - was > gap) { was = n; const g = getState(), sp = Math.hypot(...g.s.v); gap = g.walk || g.vh || g.tx || g.u || g.k || g.rd || g.s.crashed || sp > 14 || !g.s.wheelsDown ? 46 : sp > 0.05 || Math.hypot(...g.s.w) > 0.004 || Math.abs((g.s.thr || 0) - (net.thr || 0)) > 0.01 ? 92 : 240; net.thr = g.s.thr; sky.send(pack(g, t)); } };
  setInterval(() => { if (document.hidden && sky) sky.send(pack(getState(), clock, true)); for (const [k, d] of net.peers) if (Date.now() - d.at > 12000) drop(k); }, 1000);
  return net;
}

// Other players. Each player sends where their own plane is many times a second; everyone else draws it.
// Nothing here decides how a plane flies.
//
// Two ways to reach the others, same messages either way:
//   1. inside Claude: the page's "room" (the people who have it open right now);
//   2. on the open web: friends with the same code (see wire.js).
// With neither, the game simply runs solo.
import * as THREE from 'https://cdnjs.cloudflare.com/ajax/libs/three.js/0.160.0/three.module.min.js';

import { goodTx } from './radio.js';
const PLANE_ID = /^[a-z0-9]{2,8}$/, num = (x, m = 1e6) => typeof x === 'number' && Number.isFinite(x) && Math.abs(x) <= m, nums = (a, n, m) => Array.isArray(a) && a.length === n && a.every(x => num(x, m)), clamp = (x, a, b) => (x < a ? a : x > b ? b : x);
export const cleanName = s => (typeof s === 'string' ? s.replace(/[^\p{L}\p{N} ._-]/gu, '').trim().slice(0, 14) : '');
const LUCK = Math.floor(Math.random() * 1e9);       // settles who moves when two planes start on the same spot
// What one player tells the others. Kept small: position, speed, attitude, controls, engine, wheels, type.
function pack(g, t, still) {
  const { s, plane, sky, walk, name, at, rd, st, gv, k, u, ask, dm, ht, mn, rm, vh, tx, tw, sm, al, bd, bm, wg, mc, by, bb, rq, ra, mt, fl, nt } = g, r = (x, k) => Math.round(x * k) / k, o = at || [0, 0], z = still ? 0 : 1;
  return { t: Math.round(t), r: LUCK, f: [r(s.p[0], 100), r(s.p[1], 100), r(s.p[2], 100), r(s.v[0] * z, 100), r(s.v[1] * z, 100), r(s.v[2] * z, 100), r(s.q[0], 1e5), r(s.q[1], 1e5), r(s.q[2], 1e5), r(s.q[3], 1e5)], c: [r(s.ail || 0, 50), r(s.el || 0, 50), r(s.rud || 0, 50), r(s.flap || 0, 50), r(s.spoil || 0, 50), r(s.burner || 0, 50)],
    thr: r(s.thr, 100), gear: r(s.gear, 50), down: s.crashed ? 1 : 0, plane, ...(o[0] || o[1] ? { o } : {}), ...(name ? { n: name } : {}), ...(rd ? { rd } : {}), ...(st ? { st } : {}), ...(gv ? { gv } : {}), ...(k ? { k: k.map(x => r(x, 100)) } : {}), ...(u ? { u: u.map(x => r(x, 200)) } : {}), ...(ask ? { ask: 1 } : {}), ...(dm ? { dm: dm.map(x => r(x, 100)) } : {}), ...(ht ? { ht } : {}), ...(mn ? { mn: 1 } : {}), ...(rm ? { rm } : {}), ...(vh ? { vh } : {}), ...(tx ? { tx } : {}), ...(tw ? { tw: 1 } : {}), ...(mc ? { mc: 1 } : {}), ...(by ? { by: 1 } : {}), ...(bb ? { bb } : {}), ...(rq ? { rq } : {}), ...(ra ? { ra } : {}), ...(mt ? { mt } : {}), ...(fl ? { fl } : {}), ...(nt ? { nt: 1 } : {}), ...(sm ? { sm } : {}), ...(bd ? { bd: 1 } : {}), ...(bm ? { bm } : {}), ...(wg ? { wg: 1 } : {}), ...(al ? { al: al.map((x, i) => r(x, i > 3 ? 2000 : i ? 100 : 1)) } : {}), ...(s.chute > 0.05 ? { pc: 1 } : {}), ...(walk ? { w: walk } : {}), ...(sky && sky.at ? { wx: sky.id, wt: sky.at } : {}) };
}
// Whatever arrives is checked before use: another player's page could send anything.
function read(d) {
  if (!d || !nums(d.f, 10)) return null; const w = nums(d.w, 5) ? [d.w[0], d.w[1], d.w[2], d.w[3], clamp(d.w[4], -6, 6)] : null;
  return { f: d.f, t: num(d.t, 1e13) ? d.t : null, r: num(d.r, 1e9) ? d.r : 0, at: Date.now(), w, o: nums(d.o, 2, 400) ? d.o : [0, 0], c: nums(d.c, 6, 2) ? d.c : [0, 0, 0, 0, 0, 0], n: cleanName(d.n), rd: num(d.rd, 1e9) ? d.rd : 0, st: Number.isInteger(d.st) ? clamp(d.st, 0, 3) : 0, gv: num(d.gv, 1e9) ? d.gv : 0, k: nums(d.k, 6, 9) ? d.k : null, u: nums(d.u, 9, 9) ? d.u : null, ask: d.ask === 1, mn: d.mn === 1, pc: d.pc === 1 ? 1 : 0, rm: nums(d.rm, 5, 60) ? d.rm : null, vh: nums(d.vh, 9, 1e9) ? d.vh : null, tx: goodTx(d.tx), tw: d.tw === 1, mc: d.mc === 1, by: d.by === 1, bb: nums(d.bb, 10, 1e6) || nums(d.bb, 20, 1e6) ? d.bb : null, rq: nums(d.rq, 3, 1e9) ? d.rq : null, ra: nums(d.ra, 3, 1e9) ? d.ra : null, mt: nums(d.mt, 4, 1e9) ? d.mt : null, fl: Number.isInteger(d.fl) ? clamp(d.fl, 0, 1e6) : 0, nt: d.nt === 1, sm: Number.isInteger(d.sm) ? clamp(d.sm, 0, 5) : 0, bd: d.bd === 1, bm: num(d.bm, 1e9) ? d.bm : 0, wg: d.wg === 1, al: nums(d.al, 7, 4000) && (d.al[0] === 1 || d.al[0] === 2) ? d.al : null, dm: nums(d.dm, 4, 1.01) ? d.dm.map(x => clamp(x, 0, 1)) : null, ht: nums(d.ht, 9, 1e9) ? d.ht : null, thr: num(d.thr) ? clamp(d.thr, 0, 1) : 0.5, gear: num(d.gear) ? clamp(d.gear, 0, 1) : 1, down: d.down === 1, plane: typeof d.plane === 'string' && PLANE_ID.test(d.plane) ? d.plane : 'c172', wx: typeof d.wx === 'string' && PLANE_ID.test(d.wx) ? d.wx : '', wt: num(d.wt, 1e13) && d.wt > 0 ? d.wt : 0 };
}

// Where a friend's plane is right now, worked out from their last two messages: speed, how the speed is changing,
// and how fast they are turning. A flip shows as a flip. Small corrections are blended in, so nothing jumps.
const V = () => new THREE.Vector3(), Q = () => new THREE.Quaternion();
export function makeTrack() {
  let d = null, off = 0, eT = 0; const v = V(), a = V(), w = V(), q0 = Q(), q1 = Q(), dq = Q(), ax = V(), eP = V(), eQ = Q(), pp = V(), pq = Q(), sp = V(), sq = Q(), ID = Q();
  function guess(now, p, q) { const h = clamp((now - off - d.t) / 1000, 0, 0.9); p.set(d.f[0], d.f[1], d.f[2]).addScaledVector(v, h).addScaledVector(a, 0.5 * Math.min(h, 0.35) * h); const g = w.length(); q.set(d.f[6], d.f[7], d.f[8], d.f[9]).normalize(); if (g > 1e-3) q.premultiply(dq.setFromAxisAngle(ax.copy(w).divideScalar(g), g * Math.min(h, 0.5))); }
  function at(now, p, q) { guess(now, p, q); const k = Math.exp(-(now - eT) / 110); if (k > 0.004) { p.addScaledVector(eP, k); q.premultiply(dq.copy(ID).slerp(eQ, k)); } return p; }
  return {
    at, get last() { return d; },
    add(n, now) {
      if (n.t === null) n.t = now; const o = now - n.t; if (d && (n.o[0] !== d.o[0] || n.o[1] !== d.o[1])) d = null;
      if (!d || n.t < d.t - 4000 || n.t > d.t + 4000 || Math.abs(o - off) > 3000) { d = n; off = o; v.set(n.f[3], n.f[4], n.f[5]); a.set(0, 0, 0); w.set(0, 0, 0); eP.set(0, 0, 0); eQ.identity(); return true; }
      if (n.t <= d.t) return false; at(now, sp, sq); const h = (n.t - d.t) / 1000; off += (o - off) * (o < off ? 0.4 : 0.06);
      a.set(n.f[3], n.f[4], n.f[5]).sub(v).divideScalar(h).clampLength(0, 130); if (h > 0.7) a.set(0, 0, 0); v.set(n.f[3], n.f[4], n.f[5]); q0.set(d.f[6], d.f[7], d.f[8], d.f[9]).normalize(); q1.set(n.f[6], n.f[7], n.f[8], n.f[9]).normalize(); dq.copy(q0).invert().premultiply(q1); if (dq.w < 0) dq.set(-dq.x, -dq.y, -dq.z, -dq.w); const g = 2 * Math.acos(Math.min(1, dq.w)), sn = Math.sqrt(Math.max(0, 1 - dq.w * dq.w)); if (g > 1e-4 && sn > 1e-6 && h < 0.7) w.set(dq.x, dq.y, dq.z).multiplyScalar(g / sn / h).clampLength(0, 9); else w.set(0, 0, 0);
      d = n; guess(now, pp, pq); eP.copy(sp).sub(pp); if (eP.length() > 250) eP.set(0, 0, 0); eQ.copy(pq).invert().premultiply(sq); eT = now; return true;
    },
  };
}

export function startNet(getState, onChange, own = {}) {
  const net = { peers: new Map(), tracks: new Map(), online: false, via: null, code: '', sky: null, luck: LUCK, tick() {}, join() {}, leave() {} }, quiet = () => {}, now = () => performance.now(); let clock = 0;
  const put = (id, raw) => { const d = read(raw); if (!d) return; if (own.place) own.place(d); let T = net.tracks.get(id); if (!T) net.tracks.set(id, T = makeTrack()); if (T.add(d, now())) net.peers.set(id, d); else if (net.peers.has(id)) net.peers.get(id).at = Date.now(); onChange(net); }, drop = id => { net.peers.delete(id); net.tracks.delete(id); onChange(net); };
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
  net.tick = t => { clock = t; const n = now(); if (sky && n - was > 46) { was = n; sky.send(pack(getState(), t)); } };
  setInterval(() => { if (document.hidden && sky) sky.send(pack(getState(), clock, true)); for (const [k, d] of net.peers) if (Date.now() - d.at > 12000) drop(k); }, 1000);
  return net;
}

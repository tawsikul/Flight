// Asking a friend to fly in formation, and getting there fast. One asks, the other says yes, and then both planes turn towards each other
// by themselves. The leader turns on to a steady course just in time, the other one comes up from behind and slides on to the wing.
import { DEG } from './phys.js';
const KT = 1.94384, clamp = (x, a, b) => (x < a ? a : x > b ? b : x), wrap = a => Math.atan2(Math.sin(a), Math.cos(a));
// how fast they fly side by side, and how fast they may hurry to each other, in knots
const SIDE = { prop: 84, airliner: 238, fighter: 285 }, HURRY = { prop: 118, airliner: 325, fighter: 560 }, SLOW = { prop: 0.7, airliner: 0.8, fighter: 3.2 }, TURN = { prop: 7, airliner: 8.5, fighter: 21 };      // how hard they brake and turn, m/s2
const FAR = { prop: 1300, airliner: 3000, fighter: 14000 };      // further away than this (metres) the one who joins is brought up close at once

// x: s, inp, set, net, others, plane, planes, tell, env, flock(), arms(), store, called, luck, fade, place(where), box, chime, sys, busy(), cams, sticksFly
export function makeMeet(x) {
  const { s, inp, set, net, others, tell, env, box } = x, now = () => performance.now(); let out = null, ans = null, ask = null, M = null, pal = null, seq = Math.floor(Math.random() * 1e6); const heard = new Map();
  const peer = id => net.peers.get(id), byLuck = r => { for (const [id, d] of net.peers) if (d.r === r) return id; return null; }, up = d => d.f[1] - env.height(d.f[0], d.f[2]) > 60 && Math.hypot(d.f[3], d.f[5]) > 25, iFly = () => !s.wheelsDown && !s.crashed && s.p[1] - env.height(s.p[0], s.p[2]) > 60;

  // ---------- asking and answering ----------
  // role 1: you lead, I come to you. role 2: I lead, you come to me
  function request(id, role) { const d = peer(id); if (!d) return; out = { to: d.r, id, role, n: ++seq, t: now(), name: x.called(d) }; stop(true); tell((role === 1 ? 'Asked ' + out.name + ' to lead' : 'Offered to lead ' + out.name) + '. Waiting for the answer', 4); x.chime(0.6, 1.2); }
  function answer(yes) { if (!ask) return; const q = ask; ask = null; show(); ans = { to: q.r, n: q.n, yes: yes ? 1 : 0, t: now() }; x.chime(0.6, yes ? 1.6 : 0.8); if (yes) begin(q.id, q.role === 1 ? 'lead' : 'follow'); }
  const el = t => document.createElement(t), txt = el('div'), row = el('div'), yes = el('button'), no = el('button'); yes.textContent = 'Accept'; yes.className = 'yes'; no.textContent = 'No'; row.append(yes, no); box.append(txt, row); yes.onclick = () => answer(true); no.onclick = () => answer(false);
  function show() { box.classList.toggle('on', !!ask); if (ask) txt.textContent = ask.role === 1 ? ask.name + ' wants you to lead a formation' : ask.name + ' wants to lead you in formation'; }

  // ---------- flying to each other ----------
  function begin(id, role) { const d = peer(id); if (!d) return; M = { id, role, t: 0, st: 'go', name: x.called(d), near: 0, mine: 0, wait: false }; pal = null; x.arms().unlock(true); x.arms().take(); if (x.flock().job) x.flock().stop(true); tell(role === 'lead' ? 'You lead. Both planes fly to each other' : M.name + ' leads. Both planes fly to each other', 4); }
  function stop(quiet) { if (!M) return; M = null; if (P0().spoilers) set.spoilers(0); if (!quiet) tell('Meeting called off', 3); }
  const P0 = x.plane;
  function step(dt, left) {
    const t = now(); if (out && t - out.t > 45000) { tell(out.name + ' did not answer', 3); out = null; } if (ans && t - ans.t > 7000) ans = null; if (ask && (t - ask.t > 2500 || !peer(ask.id))) { ask = null; show(); }
    for (const [id, d] of net.peers) {
      if (d.rq && d.rq[0] === net.luck && !(ans && ans.n === d.rq[2]) && heard.get(id) !== d.rq[2]) { if (!ask) { ask = { id, r: d.r, role: d.rq[1], n: d.rq[2], t, name: x.called(d) }; show(); x.chime(0.9, 1.4); } else if (ask.id === id) ask.t = t; } if (d.rq && ans && ans.n === d.rq[2]) heard.set(id, d.rq[2]);
      if (out && d.ra && d.ra[0] === net.luck && d.ra[1] === out.n) { const o = out; out = null; if (d.ra[2] === 1) { x.chime(0.9, 1.6); begin(id, o.role === 1 ? 'follow' : 'lead'); } else tell(o.name + ' said no', 4); }
    }
    if (!M || dt <= 0) return; const d = peer(M.id), o = others.get(M.id); if (!d || d.rd || d.down || s.crashed) { stop(true); tell(M ? '' : 'The meeting is off', 3); return; } M.t += dt; if (M.t > 12 && !(d.mt && d.mt[0] === net.luck) && !(M.role === 'follow' && M.st === 'join')) { if ((M.gone = (M.gone || 0) + dt) > 4) { const n = M.name; stop(true); tell(n + ' called it off', 3); return; } } else M.gone = 0;
    // somebody still stands on the ground: wait for them. A follower on the ground, or far away, is brought up close at once
    const P = P0(), me = iFly(), he = up(d); if (!he || d.far && M.role === 'lead' || !me && M.role === 'lead') { if (!M.wait) { M.wait = true; tell(!me ? 'Take off. ' + M.name + ' joins you in the air' : 'Waiting for ' + M.name + (d.far ? '' : ' to take off'), 5); } return; } M.wait = false; if (d.far || !o) return;
    const V = [d.f[3], d.f[4], d.f[5]], g = o.plane.group.position, r = [g.x - s.p[0], g.y - s.p[1], g.z - s.p[2]], D = Math.hypot(r[0], r[2]), gap = (P.span + (x.planes[d.plane] || P).span) / 2, here = Math.atan2(s.v[0], -s.v[2]), kind = (x.planes[d.plane] || P).kind, side = Math.min(SIDE[P.kind], SIDE[kind]); M.D = Math.hypot(D, r[1]);
    if (M.role === 'follow' && (!me || D > FAR[P.kind])) { if (!M.jump && (!me || M.t > 1.5)) { M.jump = true; x.fade(() => { if (M && peer(M.id)) x.start('meet'); }); } return; }
    // your own stick wins
    const free = x.cams.moves && !x.sticksFly(); if (!x.auto() && !free && Math.hypot(inp.roll, inp.pitch) > 0.25) { M.mine += dt; if (M.mine > 0.5 && M.role === 'lead' && M.st !== 'mine') { M.st = 'mine'; tell('You fly. ' + M.name + ' still joins you', 4); } else if (M.mine > 0.5 && M.role === 'follow') { stop(); return; } } else M.mine = 0; if (x.sys.ap.on) x.sys.engage(false);
    const lag = dt + left, rho = Math.sqrt(Math.exp(-s.p[1] / 9300)), kias = v => v * KT * rho, tas = k => k / KT / rho;
    if (M.role === 'lead') {
      if (M.D < gap + 70) { if ((M.near += dt) > 4) { const n = M.name; M = null; tell(n + ' is on your wing. You have the controls', 5); x.chime(0.8, 1.8); set.throttle(s.thr); return; } } else M.near = 0; if (M.st === 'mine') return;
      // either towards him first and then round on to his course, or, if he is already close behind, straight on to his course at once
      const vl = Math.hypot(s.v[0], s.v[2]), hv = Math.hypot(V[0], V[2]), vf = Math.max(hv, tas(HURRY[kind]) * 0.92), w = TURN[P.kind] / Math.max(40, vl), away = Math.atan2(-r[0], r[2]), his = Math.atan2(V[0], -V[2]), to = Math.atan2(r[0], -r[2]), full = 3 + Math.PI / w;
      if (!M.sure) { M.sure = true; const near = D / Math.max(12, vf - tas(side)) + Math.abs(wrap(away - here)) / w * 0.5, meet = 3 + Math.abs(wrap(to - here)) / w + full + Math.max(0, D - full * vf) / (vf + vl); if (near < meet) { M.st = 'turn'; M.hdg = away; } }
      if (M.st === 'go') { const c = Math.abs(wrap(his - to)) > 2.2 ? his : away; if (D < (3 + Math.abs(wrap(c - here)) / w) * vf + 500) { M.st = 'turn'; M.hdg = c; } }
      if (M.st === 'turn' && Math.abs(wrap(M.hdg - here)) < 0.12) M.st = 'hold';
      M.alt = M.alt || Math.max(s.p[1], P.kind === 'prop' ? 700 : 1500); x.arms().steer(dt, lag, M.st === 'go' ? to : M.hdg, M.alt, M.st === 'go' ? Math.min(HURRY[P.kind], side * 1.25) : side); return;
    }
    // ---- the one who joins. The leader says which course he will fly, so I can already now fly to the place where he will be ----
    const vl = Math.max(20, Math.hypot(V[0], V[2])), was = Math.atan2(V[0], -V[2]), plan = d.mt && d.mt[0] === net.luck && d.mt[2] > 0 && d.mt[2] < 3 ? d.mt[3] / 1000 : null, psi = plan === null ? was : plan, a = wrap(psi - was), f = [Math.sin(psi), -Math.cos(psi)], rt = [Math.cos(psi), Math.sin(psi)]; let px = r[0], pz = r[2];
    if (M.was !== undefined && dt > 0) { const w1 = Math.abs(wrap(was - M.was)) / dt; M.w = (M.w || 0) + (w1 - (M.w || 0)) * Math.min(1, dt); } M.was = was;
    if (Math.abs(a) > 0.08) { const w = Math.max(M.w || 0, 0.7 * TURN[kind] / vl), R = vl / w, t1 = Math.abs(a) / w + (M.w > 0.03 ? 0 : 1.5), fw = R * Math.sin(Math.abs(a)), sd = Math.sign(a) * R * (1 - Math.cos(a)), f0 = [Math.sin(was), -Math.cos(was)], r0 = [Math.cos(was), Math.sin(was)]; px += f0[0] * fw + r0[0] * sd - f[0] * vl * t1; pz += f0[1] * fw + r0[1] * sd - f[1] * vl * t1; }
    const meeting = plan === null && d.mt && d.mt[2] === 0 && D > 2500, back = { prop: 90, airliner: 420, fighter: 200 }[P.kind], q = -(px * rt[0] + pz * rt[1]); if (!M.sd || Math.abs(q) > 900) M.sd = q >= 0 ? 1 : -1;
    const ex = px - f[0] * back + rt[0] * M.sd * (gap + 25), ez = pz - f[1] * back + rt[1] * M.sd * (gap + 25), e = Math.hypot(ex, ez) || 1, u = [ex / e, ez / e], ue = u[0] * f[0] + u[1] * f[1], ahead = ue < 0, most = tas(HURRY[P.kind]), least = tas(SIDE[P.kind]) * 0.78, vx = f[0] * vl, vz = f[1] * vl;
    // come closer only as fast as I can still stop: the last stretch slows down by itself
    let cl = Math.sqrt(2 * SLOW[P.kind] * 0.7 * e) * clamp(e / 60, 0.2, 1); { const b = vx * u[0] + vz * u[1], c = vl * vl - most * most; cl = Math.min(cl, -b + Math.sqrt(Math.max(0, b * b - c))); } let wx = vx + u[0] * cl, wz = vz + u[1] * cl, go = Math.atan2(wx, -wz), sp = Math.hypot(wx, wz);
    if (meeting) { go = Math.atan2(r[0], -r[2]); sp = most; } else if (e > 300 && (sp < least || Math.abs(wrap(go - psi)) > 1.5 && ahead && e < 5000)) {      // too far forward: swing from side to side until he has come past
      const side1 = ex * rt[0] + ez * rt[1]; if (!M.sw || side1 * M.sw < -500) M.sw = side1 >= 0 ? 1 : -1; go = psi + M.sw * Math.acos(clamp((wx * f[0] + wz * f[1]) / least, 0.15, 1)); sp = least; }
    const want = kias(sp), v3 = Math.hypot(...s.v); if (P.spoilers) { const br = kias(v3) > want + 18; if (br !== !!M.br) { M.br = br; set.spoilers(br ? 1 : 0); } }
    const rel = Math.hypot(s.v[0] - V[0], s.v[2] - V[2]); M.e = e; M.rel = rel; x.arms().steer(dt, lag, go, Math.max(g.y + V[1] * 3 - 4, 200), want, true);
    if (M.D < gap + { prop: 260, airliner: 900, fighter: 620 }[P.kind] && Math.abs(r[1]) < 220 && Math.abs(a) < 0.35 && Math.abs(wrap(was - here)) < 0.5 && rel < { prop: 14, airliner: 28, fighter: 30 }[P.kind]) { const id = pal = M.id, right = -r[0] * rt[0] - r[2] * rt[1]; M.st = 'join'; const name = M.name; if (P.spoilers) set.spoilers(0); M = { ...M, keep: 6 }; x.flock().join('form', id, right >= 0 ? 'right' : 'left', false, true); M = null; tell('Sliding on to ' + name + "'s wing", 4); }
  }
  // where to put my plane when it starts in the air behind the leader
  function where() { const d = peer(M.id), o = others.get(M.id), g = o ? o.plane.group.position : { x: d.f[0], y: d.f[1], z: d.f[2] }, psi = Math.atan2(d.f[3], -d.f[5]), P = P0(), k = P.kind === 'prop' ? 380 : P.kind === 'fighter' ? 1300 : 1200, X = g.x - Math.sin(psi) * k + Math.cos(psi) * 160, Z = g.z + Math.cos(psi) * k + Math.sin(psi) * 160, y = Math.max(g.y, env.height(X, Z) + 300); M.jump = true; return { x: X, y, z: Z, hdg: psi / DEG, V: Math.max(Math.hypot(d.f[3], d.f[5]) + 25, SIDE[P.kind] / KT * Math.sqrt(Math.exp(y / 9300)) * 0.9), thr: 0.45 }; }
  function menu(done) { const L = [], go = f => () => { done(); f(); }; for (const [id, d] of net.peers) { if (d.rd) continue; const n = x.called(d); L.push({ label: 'Ask ' + n + ' to lead', note: 'You both fly to each other, fast', pick: go(() => request(id, 1)) }, { label: 'Lead ' + n, note: 'He joins your wing', pick: go(() => request(id, 2)) }); } if (M) L.unshift({ label: 'Call off the meeting', note: 'With ' + M.name, pick: go(() => stop()) }); return L; }
  return { step, menu, request, answer, stop, where, get steering() { return !!M && !M.wait && M.st !== 'mine' && !(M.role === 'follow' && M.jump && !iFly()); }, get job() { return M; }, get asked() { return ask; }, get waiting() { return out; }, note: () => (M ? (M.wait ? 'Waiting for ' + M.name : M.D ? M.name + ': ' + (M.D / 1000).toFixed(1) + ' km' : '') : out ? 'Waiting for ' + out.name : ''),
    report() { const o = {}; if (out) o.rq = [out.to, out.role, out.n]; if (ans) o.ra = [ans.to, ans.n, ans.yes]; if (M) { const d = peer(M.id); if (d) o.mt = [d.r, M.role === 'lead' ? 1 : 2, M.role === 'lead' && !M.wait ? { go: 0, turn: 1, hold: 2, mine: 3 }[M.st] || 0 : 0, Math.round((M.hdg || 0) * 1000)]; } else if (pal) { const J = x.flock().job, d = peer(pal); if (J && J.id === pal && d) o.mt = [d.r, 2, 0, 0]; else pal = null; } return o; }, };
}

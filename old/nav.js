// Where you are going, and the part of the autopilot that takes you there: a route to the airport you chose (NAV), heights and speeds
// on the way (VNAV), the radio beam that lines you up with the runway (LOC) and the one that brings you down to it (APP).
import { AIRPORTS, DEG, env } from './world.js';
import { X_, Y_, metres } from './earth.js';
import { nameOf } from './globe.js';

const clamp = (x, a, b) => (x < a ? a : x > b ? b : x), turnTo = (a, b) => ((a - b + 540) % 360 + 360) % 360 - 180, SLOPE = 3 * DEG, GRAV = 9.81;
const idOf = (ids, e, hdg) => { const v = ids && ids[e]; return v && /^\d/.test(v) ? v.replace(/^(\d)(?!\d)/, '0$1') : String(Math.round(((hdg + e * 180) % 360) / 10) || 36).padStart(2, '0'); };

export function makeNav({ s, inp, sys, plane, globe, wind, tell, KT, FT }) {
  const ap = sys.ap; let dest = null, route = null, leg = null, stage = '', E = null, told = '';
  // ---------- runways ----------
  // both ends of a runway, each seen the way you land on it: x, z is where the runway begins
  function ends(ax, az, bx, bz, more) { const L = Math.hypot(bx - ax, bz - az) || 1, dx = (bx - ax) / L, dz = (bz - az) / L, h = (Math.atan2(dx, -dz) / DEG + 360) % 360; return [0, 1].map(e => { const k = e ? -1 : 1; return { ...more, e, name: idOf(more.ids, e, h), x: e ? bx : ax, z: e ? bz : az, dx: dx * k, dz: dz * k, hdg: (h + e * 180) % 360, len: L }; }); }
  // of an airport that is in the game world now
  function endsOf(a) {
    if (!a.real) return ends(a.x - a.dx * a.len / 2, a.z - a.dz * a.len / 2, a.x + a.dx * a.len / 2, a.z + a.dz * a.len / 2, { wid: a.wid, elev: [a.elev, a.elev], n: 0 });
    const q = a.real, X = x => q.ox + x * q.sc, Z = z => q.oz + z * q.sc; return q.rw.flatMap((r, n) => ends(X(r.a[0]), Z(r.a[1]), X(r.b[0]), Z(r.b[1]), { wid: r.wid, soft: r.soft, ids: r.ids, elev: [r.high(-r.len / 2 + 300), r.high(r.len / 2 - 300)], n }));
  }
  // of an airport that is only a line in the list yet
  const endsFar = p => { const e = globe.E, L = p.rw.flatMap((r, n) => ends(e.toX(X_(r[3])), e.toZ(Y_(r[2])), e.toX(X_(r[5])), e.toZ(Y_(r[4])), { wid: r[6] || 45, soft: r[7] === 2, ids: [r[0], r[1]], elev: [p.elev || 0, p.elev || 0], n })); return L; };
  // the best one: long, hard, into the wind and, when you arrive from far away, not behind your back
  function best(L, x, z, flying) { const [mean, , from] = wind(); let b = null, bs = -1e9; for (const q of L) { let v = Math.min(q.len, 3200) / 900 - (q.soft ? 4 : 0) - q.n * 0.05 - q.e * 0.02; if (mean > 1.6) v += mean * Math.cos((from - q.hdg) * DEG) * 0.55; if (flying) { const t = -((x - q.x) * q.dx + (z - q.z) * q.dz), D = Math.hypot(x - q.x, z - q.z); v += clamp(t / Math.max(D, 1), -1, 1) * 1.1; } if (v > bs) { bs = v; b = q; } } return b; }
  const built = d => (d.p ? (globe.built.get(d.p.i) || {}).entry : AIRPORTS[d.i]) || null;
  const list = d => { const a = built(d); return a ? endsOf(a) : d.p && globe.on ? endsFar(d.p) : []; };
  // the end you chose, or the best one. Asked for many times a second, so the answer is kept for a moment
  let seen = -1; function end() { if (!dest) return null; if (E && s.t - seen < 0.2 && s.t >= seen) return E; const L = list(dest); if (!L.length) return (E = null); if (!dest.rw || !L.some(q => q.name === dest.rw)) dest.rw = best(L, s.p[0], s.p[2], !s.wheelsDown).name; E = L.find(q => q.name === dest.rw); seen = s.t; return E; }
  // the names of the runways of any airport, near or far
  const names = d => (d.p ? d.p.rw.flatMap(r => { const h = (Math.atan2(X_(r[5]) - X_(r[3]), -(Y_(r[4]) - Y_(r[2]))) / DEG + 360) % 360; return [idOf([r[0], r[1]], 0, h), idOf([r[0], r[1]], 1, h)]; }) : ISLE[d.i] || []), ISLE = AIRPORTS.map(a => [idOf(null, 0, a.hdg), idOf(null, 1, a.hdg)]);
  const nameOfDest = d => (d.p ? d.p.iata || d.p.icao : AIRPORTS[d.i].name), longName = d => (d.p ? (d.p.city || '').replace(/\s*\(.*$/, '') || nameOf(d.p) : AIRPORTS[d.i].name);

  // ---------- the runway's own map: t = metres still to go before it, v = metres to the right of its line ----------
  const map = (q, x, z) => { const px = x - q.x, pz = z - q.z; return [-(px * q.dx + pz * q.dz), pz * q.dx - px * q.dz]; };
  // where you are against the two beams. loc: degrees right of the line, gs: degrees above the glide path, dist: metres to the runway
  function dev() { const q = end(); if (!q) return null; const [t, v] = map(q, s.p[0], s.p[2]), aim = Math.min(300, q.len * 0.14), far = Math.max(60, t + aim), h = s.p[1] - low() - q.elev[q.e]; return { t, v, h, dist: Math.hypot(Math.max(0, t), v), loc: Math.atan2(v, Math.max(200, t + q.len)) / DEG, gs: (Math.atan2(h, far) - SLOPE) / DEG, want: far * Math.tan(SLOPE), q, facing: turnTo(track(), q.hdg) }; }
  const low = () => { const w = plane().wheels[1]; return w ? -w.r[1] : 1; }, track = () => { const g = Math.hypot(s.v[0], s.v[2]); if (g < 15) { const f = heading(); return f; } return (Math.atan2(s.v[0], -s.v[2]) / DEG + 360) % 360; }, heading = () => { const [x, y, z, w] = s.q; return (Math.atan2(-2 * (x * z + w * y), 1 - 2 * (x * x + y * y)) / DEG + 360) % 360; };

  // ---------- speeds ----------
  const slowest = f => { const P = plane(); return Math.sqrt(2 * P.mass * GRAV / (1.225 * P.S * (P.CLmaxClean + f * (P.CLmaxLand - P.CLmaxClean)))); };
  const safe = () => { const P = plane(); return Math.max(P.vApp, 1.27 * slowest(s.flap)); }, KTS = v => v / KT;
  // how fast to go, by how far it still is
  function pace(left) { const P = plane(), k = P.kind, V = P.vApp; if (k === 'prop') return Math.max(left > 6000 ? KTS(105) : KTS(85), safe()); const lowDown = s.p[1] < 3048; const agl = s.p[1] - env.height(s.p[0], s.p[2]); if (k === 'airliner' && (hill.shut || (agl < 950 && left > 16000))) return Math.max(KTS(205), safe()); if (k === 'fighter') return Math.max(left > 40000 ? KTS(350) : left > 9000 ? KTS(250) : V * 1.2, safe()); return Math.max(!lowDown ? KTS(290) : left > 22000 ? KTS(250) : left > 7000 ? KTS(210) : V * 1.13, safe()); }

  // ---------- the route: straight there, or round by a base leg when you come from the wrong side ----------
  const size = () => { const k = plane().kind; return k === 'prop' ? { D: 4600, R: 800 } : k === 'fighter' ? { D: 13000, R: 2600 } : { D: 15000, R: 2500 }; };
  function plan() { const q = end(); if (!q) { route = null; return false; } const [t, v] = map(q, s.p[0], s.p[2]), { D, R } = size(), P = []; if (!(t > D + R * 0.6 && Math.abs(v) < (t - D) * 1.7)) { if (t > D * 0.6 && t < D * 1.4 && Math.abs(v) > R * 1.6) { /* already abeam: turn straight in */ } else { const w = Math.max(R * 2.6, Math.min(Math.abs(v), R * 4)), mine = [D + R * 0.4, (Math.sign(v) || 1) * w], other = [mine[0], -mine[1]]; P.push(Math.abs(v) < R * 4 && lower(t, v, mine, q) > lower(t, v, other, q) + 120 ? other : mine); } } P.push([D, 0], [0, 0]); route = P; leg = { from: [t, v], i: 0 }; return true; }
  // metres still to fly until final begins
  function toGo(t, v) { if (!route) return Math.max(0, t - size().D); let n = 0, a = [t, v]; for (let i = leg.i; i < route.length - 1; i++) { n += Math.hypot(route[i][0] - a[0], route[i][1] - a[1]); a = route[i]; } return n; }
  // the course that brings you back on a line, softly: far off, a steep cut; close by, almost along it
  const cut = (course, off, look, most) => course - clamp(Math.atan2(off, look) / DEG, -most, most);

  // ---------- hills in the way ----------
  // Fly the next minute and a half in thought, turning onto a course: does it stay clear of the ground? If not, take the nearest course that does.
  let hill = { at: -1, turn: 0, need: 0, shut: false };
  function clear(want, tr, V, lim) {
    if (s.t - hill.at < 0.35 && s.t >= hill.at) return want + hill.turn; const P = plane(), k = P.kind, air = k === 'prop' ? 130 : 220, up = ap.vnav ? (k === 'prop' ? 2.6 : k === 'fighter' ? 30 : 11) : Math.max(0, Math.min(s.v[1], 6)), rate = GRAV * Math.tan(lim * 0.85 * DEG) / V / DEG, STEP = 4, n = 24;
    // when does it hit something on this course? spin: keep turning that way instead
    const hit = (c, spin) => { let h = tr, x = s.p[0], z = s.p[2]; for (let i = 1; i <= n; i++) { h += spin ? spin * rate * STEP : clamp(turnTo(c, h), -rate * STEP, rate * STEP); x += Math.sin(h * DEG) * V * STEP; z -= Math.cos(h * DEG) * V * STEP; const top = env.height(x, z); if (!spin && c === want) hill.need = Math.max(hill.need, top); if (top + air * Math.min(1, 0.35 + i / 9) > s.p[1] + up * i * STEP) { if (!spin && c === want) { for (i++; i <= n; i++) { x += Math.sin(h * DEG) * V * STEP; z -= Math.cos(h * DEG) * V * STEP; hill.need = Math.max(hill.need, env.height(x, z)); } } return i; } } return 99; };
    hill.need = 0; let best = 0, bt = hit(want, 0), was = hill.turn; if (bt < 99) { const side = Math.sign(was) || 1; for (const o of [15, 30, 45, 65, 90, 120, 150, 180]) { for (const k of [side, -side]) { const t = hit(want + o * k, 0); if (t > bt + (Math.sign(best) === side && k !== side ? 2 : 0)) { bt = t; best = o * k; } } if (bt === 99) break; }
      // shut in on all sides: climb in a circle until there is a way out
      if (bt < 99) for (const k of [side, -side]) { const t = hit(0, k); if (t > bt) { bt = t; best = turnTo(tr + 100 * k, want); } } }
    hill.shut = bt < 99; hill.turn = best; hill.at = s.t; return want + best;
  }
  // which side to come round on: the one with lower hills
  function lower(t, v, B, q) { const at = (a, b) => env.height(q.x - q.dx * a - q.dz * b, q.z - q.dz * a + q.dx * b), leg = (a, b) => { let m = 0; for (let i = 0; i <= 24; i++) m = Math.max(m, at(a[0] + (b[0] - a[0]) * i / 24, a[1] + (b[1] - a[1]) * i / 24)); return m; }; return Math.max(leg([t, v], B), leg(B, [size().D, 0])); }

  // ---------- what the autopilot should do now ----------
  // gives { bank, vs, alt, v } for the hands of the autopilot (game.js), or { rollout } on the runway
  function steer(a) {
    const P = plane(), V = Math.max(30, Math.hypot(s.v[0], s.v[2])), lim = P.kind === 'fighter' ? 40 : 25, tr = track(), q = end(), out = { bank: 0, vs: null, alt: ap.alt ? ap.tAlt / FT : s.p[1], v: ap.spd ? ap.tSpd / KT : 0 }; if (!ap.alt && !ap.vs) out.vs = 0;
    if (ap.vs) { out.vs = ap.tVs / FT / 60; const gap = ap.tAlt / FT - s.p[1]; if (ap.alt && gap * out.vs > 0 && Math.abs(gap) < Math.abs(s.v[1]) * 7 + 8) { ap.vs = false; out.vs = null; tell('Levelling off at ' + ap.tAlt.toLocaleString('en') + ' ft'); } }
    let want = ap.hdg ? ap.tHdg + turnTo(tr, a.heading) : null; const d = q ? dev() : null;
    if (d) {
      // ---- side to side ----
      if (ap.nav) {
        if (!route && !plan()) { ap.nav = false; }
        else { const i = leg.i, to = route[i], fr = leg.from, ex = to[0] - fr[0], ev = to[1] - fr[1], L = Math.hypot(ex, ev) || 1, ut = ex / L, uv = ev / L, left = (to[0] - d.t) * ut + (to[1] - d.v) * uv, off = (d.v - fr[1]) * ut - (d.t - fr[0]) * uv;      // off: how far to the side of this leg
          // compass course of the leg: "t" runs against the runway heading, "v" to its right
          const course = q.hdg + Math.atan2(uv, -ut) / DEG; want = cut(course, -off, Math.max(400, V * 13), 55); if (i === route.length - 1) { if (ap.loc !== 'on' && d.t < 200) { ap.nav = false; ap.hdg = true; ap.tHdg = Math.round(a.heading) % 360; tell('Past the runway: autopilot holds the heading'); } }
          else { const nx = route[i + 1], n1 = Math.atan2(nx[1] - to[1], -(nx[0] - to[0])), n0 = Math.atan2(uv, -ut), bend = Math.abs(Math.atan2(Math.sin(n1 - n0), Math.cos(n1 - n0))), R = V * V / (GRAV * Math.tan(lim * 0.86 * DEG)); if (left < Math.min(R * Math.tan(Math.min(bend, 2.4) / 2) + V * 2.5, 9000)) { leg.i++; leg.from = [...to]; if (leg.i === route.length - 1) tell('Turning to runway ' + q.name); } } }
      }
      if (ap.nav && want !== null) want = clear(want, tr, V, lim);
      const near = d.t > -q.len && d.t < 42000;
      if (ap.loc === 'arm' && near && Math.abs(d.facing) < 100) { const lead = V * V / (GRAV * Math.tan(lim * 0.8 * DEG)) * (1 - Math.cos(Math.min(90, Math.abs(d.facing)) * DEG)) + V * 2.2; if (Math.abs(d.v) < Math.max(lead, 60) && Math.abs(d.v) < d.t * 0.35 + 400) { ap.loc = 'on'; ap.nav = false; tell('Lined up with runway ' + q.name); } }
      if (ap.loc === 'on') want = cut(q.hdg, d.v, Math.max(260, V * 11), 42);
      // ---- up and down ----
      const left = toGo(d.t, d.v), { D } = size();
      if (ap.vnav && (ap.nav || ap.loc === 'on') && ap.gs !== 'on') { const line = q.elev[q.e] + low() + D * Math.tan(SLOPE) * 0.9 + Math.max(0, left - V * 12) * Math.tan(2.9 * DEG); let goal = Math.min(ap.tAlt / FT, line); if (ap.nav && left > 2500) goal = Math.max(goal, hill.need + (P.kind === 'prop' ? 190 : 320)); if (ap.nav && P.kind !== 'prop' && goal - s.p[1] > 160 && s.p[1] - env.height(s.p[0], s.p[2]) < 1500) out.climb = true; out.alt = goal; out.vs = out.climb ? 17 : null; out.v = pace(left + (ap.loc === 'on' ? 0 : 1)); ap.going = Math.round(goal * FT / 100) * 100; }
      if (ap.app && ap.loc === 'on' && ap.gs !== 'on') { if (d.t > 0 && d.t < 42000 && d.gs > -0.12 && d.gs < 5) { ap.gs = 'on'; ap.vs = false; tell(d.gs > 0.5 ? 'Above the glide path: going down to it' : 'On the glide path'); } }
      if (ap.gs === 'on') { const gone = V * Math.tan(SLOPE), e = d.want - d.h; out.vs = clamp(-gone + clamp(e * 0.16, -gone * 0.8, gone * 1.1), -gone * 2, gone); out.v = Math.max(P.vApp * 1.025 + 1.5, safe()); if (d.t > 9000) out.v = Math.max(out.v, P.vApp * 1.12); land(out, d, a, P); }
    }
    if (want !== null) out.bank = clamp(turnTo(want, tr) * (ap.loc === 'on' ? 1.5 : 1.35), -lim, lim); if (ap.gs === 'on' && s.p[1] - low() - env.height(s.p[0], s.p[2]) < 60) out.bank = clamp(out.bank, -8, 8);
    return out;
  }
  // the last metres. Airliners land themselves; small planes and fighters give you the stick
  function land(out, d, a, P) {
    const h = s.p[1] - low() - env.height(s.p[0], s.p[2]); if (P.kind !== 'airliner') { if (h < 50) { sys.engage(false); tell('Autopilot off: land it yourself. ' + (P.kind === 'prop' ? 'Power to idle over the runway, then nose up gently' : 'Hold this nose angle to the ground')); } return; }
    const sink = 0.5 + h / 7, gone = Math.hypot(s.v[0], s.v[2]) * Math.tan(SLOPE); if (h < 45 && sink < gone) { out.vs = -sink; out.flare = true; if (h < 9) out.idle = true; }
  }
  // rolling out along the middle line
  function rollout(a) { const d = dev(); if (!d) return null; const V = Math.hypot(s.v[0], s.v[2]); return { yaw: clamp(turnTo(cut(d.q.hdg, d.v, Math.max(60, V * 4), 20), a.heading) * 0.09, -0.6, 0.6), brake: clamp(V * V / (2 * Math.max(60, d.q.len + d.t - 220)) / 3.4, 0.32, 1), done: V * KT < 38 }; }      // brake: as hard as the rest of the runway asks for

  // ---------- the buttons ----------
  function press(k) {
    const need = () => { if (end()) return ''; const i = AIRPORTS[0]; if (i) go(i.real ? { p: i.real.p } : { i: 0 }); return end() ? '' : 'Choose where to go first'; };
    if (k === 'ap') return sys.engage(!ap.on); if (!s.wheelsDown && !ap.on && (k === 'nav' || k === 'loc' || k === 'app' || k === 'vnav')) sys.engage(true);
    if (k === 'nav') { if (ap.nav) { ap.nav = false; ap.hdg = true; ap.tHdg = Math.round(heading()) % 360; return 'NAV off: holding the heading'; } const no = need(); if (no) return no; route = null; if (!plan()) return 'No route'; ap.nav = true; if (ap.loc === 'on') ap.loc = ap.app ? 'arm' : false; ap.gs = false; return 'NAV: flying to ' + longName(dest) + ', runway ' + end().name; }
    if (k === 'vnav') { if (ap.vnav) { ap.vnav = false; ap.tAlt = Math.max(500, Math.round(s.p[1] * FT / 100) * 100); ap.tSpd = Math.round(s.ias * KT / 5) * 5; return 'VNAV off'; } const no = need(); if (no) return no; ap.vnav = true; ap.alt = ap.spd = true; ap.vs = false; if (!ap.nav && ap.loc !== 'on') { route = null; if (plan()) ap.nav = true; }
      // too low for the trip? Pick a height that suits how far it is
      const km = near() / 1000, up = plane().kind === 'prop' ? (km < 25 ? 1500 : km < 90 ? 3500 : 6500) : km < 45 ? 3000 : km < 130 ? 10000 : km < 400 ? 20000 : 33000, q = end(), top = Math.round((up + q.elev[q.e] * FT) / 500) * 500; if (ap.tAlt < top && ap.loc !== 'on') { ap.tAlt = top; return 'VNAV: going to ' + top.toLocaleString('en') + ' ft, then down in time to land'; } return 'VNAV: it looks after height and speed'; }
    if (k === 'loc') { if (ap.loc) { ap.loc = ap.app = ap.gs = false; return 'LOC off'; } const no = need(); if (no) return no; ap.loc = 'arm'; return 'LOC: waiting for the beam of runway ' + end().name; }
    if (k === 'app') { if (ap.app) { ap.app = ap.gs = false; if (ap.loc === 'on') { ap.loc = false; } ap.hdg = true; ap.tHdg = Math.round(heading()) % 360; ap.tAlt = Math.max(500, Math.round(s.p[1] * FT / 100) * 100); return 'APP off'; } const no = need(); if (no) return no; ap.app = true; ap.gs = false; if (!ap.loc) ap.loc = 'arm'; const d = dev(); if (!ap.nav && ap.loc !== 'on' && (Math.abs(turnTo(bearing(d), track())) > 70 || d.t < 1500)) { route = null; if (plan()) ap.nav = true; } return 'APP: landing on runway ' + end().name + (plane().kind === 'airliner' ? '. The plane can land itself' : ''); }
    return null;
  }
  const bearing = d => { const { D } = size(); const t = Math.max(0, Math.min(D * 0.7, d.t - 1500)); return (d.q.hdg + Math.atan2(-d.v, d.t - t) / DEG + 360) % 360; };
  // go somewhere: { p } a real airport, { i } one on the island, null = nowhere
  function go(d, rw = '') { dest = d ? { ...d, rw } : null; E = null; route = null; seen = -1; if (ap.nav) { if (!dest || !plan()) ap.nav = false; } if (ap.loc === 'on') { ap.loc = ap.app ? 'arm' : false; ap.gs = false; } }
  function runway(name) { if (!dest) return; dest.rw = name; E = null; seen = -1; if (ap.nav) plan(); if (ap.loc === 'on') { ap.loc = ap.app ? 'arm' : false; ap.gs = false; } }
  const near = () => { const q = end(); if (!q) return null; if (dest.p && globe.on) { const at = globe.spot; const a = built(dest); if (!a) return metres(at[0], at[1], dest.p.lat, dest.p.lon); } return Math.hypot(s.p[0] - q.x, s.p[2] - q.z) / (globe.on && built(dest) ? 1 : 1); };
  // the route drawn on the map screens: points in the world
  function drawn() { const q = end(); if (!q) return null; const W = (t, v) => [q.x - q.dx * t - q.dz * v, q.z - q.dz * t + q.dx * v], { D } = size(); return { q, line: ap.nav && route ? [[s.p[0], s.p[2]], ...route.slice(leg.i).map(r => W(...r))] : [W(D, 0), W(0, 0)] }; }
  return { ends: endsOf, list, names, best, end, dev, steer, rollout, press, go, runway, safe, slowest, pace, plan, drawn, toGo: () => { const d = dev(); return d ? toGo(d.t, d.v) : 0; }, far: near, track, forget() { E = null; seen = -1; hill = { at: -1, turn: 0, need: 0, shut: false }; }, get dest() { return dest; }, get route() { return route; }, get name() { return dest ? longName(dest) : ''; }, get short() { return dest ? nameOfDest(dest) : ''; }, get leg() { return leg; } };
}

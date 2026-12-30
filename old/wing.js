// Flying together: the leader's flight, and the steady hands that hold a plane on a spot beside or behind it.
// Only sums in this file, no pictures, so it can be tested without a screen.
import { rot, rotInv, air, attitude, DEG } from './phys.js';
const G = 9.81, clamp = (x, a, b) => (x < a ? a : x > b ? b : x), dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2], cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]], len = a => Math.hypot(a[0], a[1], a[2]);
export const qmul = (a, b) => [a[3] * b[0] + a[0] * b[3] + a[1] * b[2] - a[2] * b[1], a[3] * b[1] - a[0] * b[2] + a[1] * b[3] + a[2] * b[0], a[3] * b[2] + a[0] * b[1] - a[1] * b[0] + a[2] * b[3], a[3] * b[3] - a[0] * b[0] - a[1] * b[1] - a[2] * b[2]];
// heading, pitch and bank in radians -> which way the plane is turned
export const turnOf = (psi, th, phi) => qmul(qmul([0, Math.sin(-psi / 2), 0, Math.cos(psi / 2)], [Math.sin(th / 2), 0, 0, Math.cos(th / 2)]), [0, 0, Math.sin(-phi / 2), Math.cos(phi / 2)]);
// the angle between the nose and the air that carries n times the weight at this speed
const alphaFor = (P, V, rho, n) => (n * P.mass * G / (0.5 * rho * V * V * P.S) - P.CL0) / P.CLa;

// ---------- the leader ----------
// Flies long ovals: straight, a gentle turn round, straight back. Keeps clear of hills.
export function makeLeader(P, { x, y, z, hdg, ias, bank = 20, leg = 80, side = 1 }) {
  const L = { P, p: [x, y, z], v: [0, 0, 0], q: [0, 0, 0, 1], psi: hdg * DEG, phi: 0, th: 0, dphi: 0, vy: 0, ias, y0: y, t: 0, left: leg, rem: 0, side, w: [0, 0, 0], said: null, need: y, hillT: 0, run: 0 };
  L.step = (dt, env) => {
    L.t += dt; const A = air(L.p[1]), V = L.ias * Math.sqrt(1.225 / A.rho) + L.run; let want = 0, rate = G * Math.tan(L.phi) / V;
    if (L.rem > 0) { L.rem -= Math.abs(rate) * dt; want = L.rem > Math.abs(rate) * (Math.abs(L.phi) / (3 * DEG) * 0.5 + 0.9) ? L.side * bank * DEG : 0; if (L.rem <= 0 || (!want && Math.abs(L.phi) < 0.6 * DEG)) { L.rem = 0; L.left = leg; } }
    else if ((L.left -= dt) <= 0) { L.rem = Math.PI; L.said = L.side > 0 ? 'right' : 'left'; }
    L.dphi += (clamp((want - L.phi) * 0.7, -3 * DEG, 3 * DEG) - L.dphi) * (1 - Math.exp(-dt / 0.7)); L.phi += L.dphi * dt; L.psi += rate * dt;
    if ((L.hillT -= dt) <= 0) { L.hillT = 1.5; let top = 0; for (const s of [0, 8, 18, 30, 45]) for (const a of [-0.35, 0, 0.35]) top = Math.max(top, env.height(L.p[0] + Math.sin(L.psi + a) * V * s, L.p[2] - Math.cos(L.psi + a) * V * s)); L.need = Math.max(L.y0, top + 450); }
    L.vy += (clamp((L.need - L.p[1]) * 0.05, -3, P.kind === 'prop' ? 3 : 9) - L.vy) * (1 - Math.exp(-dt / 3));
    const w = env.wind ? env.wind(L.p, L.t) : null; if (w) for (let i = 0; i < 3; i += 2) L.w[i] += (w[i] - L.w[i]) * (1 - Math.exp(-dt / 6));      // it drifts with the wind like everybody else
    const sway = 0.05 * Math.sin(L.t * 0.9) + 0.04 * Math.sin(L.t * 0.37 + 1); L.v = [Math.sin(L.psi) * V + L.w[0], L.vy + sway, -Math.cos(L.psi) * V + L.w[2]]; for (let i = 0; i < 3; i++) L.p[i] += L.v[i] * dt;
    L.th = clamp(alphaFor(P, V, A.rho, 1 / Math.max(0.4, Math.cos(L.phi))), -0.1, 0.25) + Math.asin(clamp(L.vy / V, -0.3, 0.3)); L.q = turnOf(L.psi, L.th, L.phi); L.frame = turnOf(L.psi, 0, P.kind === 'airliner' && !L.boom ? 0 : L.phi); return L;
  };
  return L;
}

// ---------- the places beside the leader ----------
// right, up and back from the leader's middle to mine, in metres
export function slotOf(name, L, P) { const w = (L.span + P.span) / 2, big = Math.max(L.span, P.span) > 40, gap = big ? 14 : L.kind === 'prop' ? 6 : 3; return { right: [w + gap, -0.6 - w * 0.03, L.length * 0.55 + (big ? 14 : 3)], left: [-(w + gap), -0.6 - w * 0.03, L.length * 0.55 + (big ? 14 : 3)], trail: [0, -Math.max(2.5, L.length * 0.22), (L.length + P.length) / 2 + (big ? 45 : L.kind === 'prop' ? 14 : 10)] }[name]; }

// where the spot is, how fast it moves and how it speeds up, from one moment to the next
export function makeSpot() {
  let p0 = null, f0 = null, v0 = null; const S = { p: [0, 0, 0], v: [0, 0, 0], a: [0, 0, 0] };
  S.reset = () => { p0 = f0 = v0 = null; S.a = [0, 0, 0]; };
  // told: the leader's speed when it is known (a friend sends it); otherwise it is worked out from how far the leader moved
  S.move = (p, frame, o, dt, soft = 0.12, told = null) => {
    const r = rot(frame, o); S.p = [p[0] + r[0], p[1] + r[1], p[2] + r[2]]; if (p0 && dt > 0) { const b = rot(f0, o), e = 1 - Math.exp(-dt / soft); let v = told ? [0, 1, 2].map(i => told[i] + (r[i] - b[i]) / dt) : [0, 1, 2].map(i => (S.p[i] - p0[i] - b[i]) / dt); if (told && v0) v = v.map((x, i) => v0[i] + (x - v0[i]) * e); if (v0) for (let i = 0; i < 3; i++) S.a[i] += (clamp((v[i] - v0[i]) / dt, -40, 40) - S.a[i]) * e; v0 = v; S.v = v; } else if (told) { S.v = [...told]; v0 = [...told]; } p0 = [...p]; f0 = [...frame]; return S;
  };
  return S;
}
// Friends' planes are known by the clock on the wall, mine moves by the time between pictures. This clock follows the wall softly, so neither shakes the other.
export function makeClock() { let t = null; return dt => { const now = performance.now(); if (t === null || Math.abs(now - t - dt * 1000) > 250) t = now; else { t += dt * 1000; t += (now - t) * Math.min(1, dt * 1.5); } return t; }; }

// ---------- steady hands ----------
// Moves the same stick, rudder and power lever that you move. Gives them back as { pitch, roll, yaw, thr }.
// k: how fast it closes a gap (per second), d: how firmly it matches speed. R: sideways, U: up and down, T: power
export const HANDS = { fighter: { kR: 0.3, dR: 1, kU: 0.3, dU: 1, kF: 0.25, T: [0.07, 0.022], bank: 65, n: 5, side: 13, kr: 3.5, lead: 0.9, ki: 0.05, close: 45, slow: 0.7 }, airliner: { kR: 0.12, dR: 0.4, kU: 0.15, dU: 0.45, kF: 0.12, T: [0.16, 0.012], bank: 36, n: 1.6, side: 5.5, kr: 1.4, lead: 0.9, ki: 0.01, close: 20, slow: 0.25 }, prop: { kR: 0.25, dR: 0.7, kU: 0.25, dU: 0.8, kF: 0.2, T: [0.12, 0.03], bank: 45, n: 2.2, side: 7, kr: 2, lead: 0, ki: 0.07, close: 12, slow: 0.5 } };
HANDS.bomber = { ...HANDS.airliner, bank: 47, n: 1.8, side: 10 };      // the B-2 on its way to a target turns harder than an airliner
HANDS.attack = { ...HANDS.fighter, bank: 72, side: 26 };
export function makeHands() {
  let ti = null, iR = 0, iU = 0; const out = { pitch: 0, roll: 0, yaw: 0, thr: 0, slow: false };
  return { reset(thr = null) { ti = thr; iR = iU = 0; }, fly(s, P, S, dt, env, trim = 0, ahead = dt, soft = 1) {      // ahead: how much later the spot is than the plane, in seconds
    const H = HANDS[P.hands || P.kind], w = env.wind ? env.wind(s.p, s.t) : [0, 0, 0], va = [s.v[0] - w[0], s.v[1] - w[1], s.v[2] - w[2]], V = Math.max(20, len(va)), f = va.map(x => x / V), rho = air(s.p[1]).rho, R0 = cross(f, [0, 1, 0]), rl = Math.max(0.2, len(R0)), R = R0.map(x => x / rl), U = cross(R, f), e = [0, 1, 2].map(i => S.p[i] - s.p[i] - s.v[i] * ahead), ve = [0, 1, 2].map(i => S.v[i] - s.v[i]), E = len(e), eF = dot(e, f), eR = dot(e, R), eU = dot(e, U);
    // close in on the spot: quicker from far away, never faster than it can slow down again
    const vmax = Math.min(H.close, Math.sqrt(2 * H.slow * soft * E) + 0.2), c = Math.min(1, vmax / Math.max(0.01, Math.hypot(eF * H.kF, eR * H.kR, eU * H.kU))); if (E < 9) { iR = clamp(iR + eR * H.ki * dt, -1.2, 1.2); iU = clamp(iU + eU * H.ki * dt, -1.2, 1.2); } else iR = iU = 0;
    const aR = clamp(dot(S.a, R) + H.dR * (eR * H.kR * c + iR + dot(ve, R)), -H.side, H.side), aU = clamp(dot(S.a, U) + H.dU * (eU * H.kU * c + iU + dot(ve, U)), -7, H.side) + G * U[1], at = attitude(s), bk = at.bank * DEG, bank = clamp(Math.atan2(aR, Math.max(0.2 * G, aU)) / DEG, -H.bank, H.bank), n = clamp((aU * Math.cos(bk) + aR * Math.sin(bk)) / G, 0, H.n);
    // roll
    const pr = -s.w[2], p = clamp((bank - at.bank) * DEG * H.kr, -1.2, 1.2) - (P.rollLag || 0) * H.kr * H.lead * pr; if (P.fbw) out.roll = clamp(p / P.pmax, -0.9, 0.9); else { const pAir = P.Cla / -P.Clp * 2 * V / P.span; out.roll = clamp(p / pAir + (p - pr) * 0.25, -0.8, 0.8); }
    // pitch: the angle that carries n times the weight
    const qS = 0.5 * rho * V * V * P.S, aF = x => (x * P.mass * G / qS - P.CL0) / P.CLa;
    if (P.fbw) { const cb = Math.cos(bk), path = Math.sqrt(Math.max(0, 1 - (s.v[1] / V) ** 2)), t0 = aF(path * (P.turnComp ? Math.min(1 / Math.max(cb, 0.3), 1.19) : 1)), want = aF(n), up = Math.min(aF(P.gmax), (P.protect * P.CLmaxClean - P.CL0) / P.CLa), dn = Math.max(aF(P.gmin), -(0.6 * P.CLmaxClean + P.CL0) / P.CLa); out.pitch = clamp(want >= t0 ? (want - t0) / Math.max(1e-3, up - t0) : -(t0 - want) / Math.max(1e-3, t0 - dn), -0.8, 0.8); }
    else { const want = clamp(aF(n), -0.12, 0.24); out.pitch = clamp(-(P.Cm0 + P.Cma * want) / P.Cme - trim * 0.35 + (want - s.alpha) * 1.2 - s.w[0] * 0.05, -0.8, 0.8); }
    out.yaw = P.fbw ? 0 : clamp(1.4 * s.beta, -0.35, 0.35);
    // power: what the speed along the nose needs
    const dv = dot(ve, f) + eF * H.kF * c, raw = (ti === null ? (ti = s.thr) : ti) + dv * H.T[0] + dot(S.a, f) * 0.05; if ((raw < 1 || dv < 0) && (raw > 0 || dv > 0)) ti = clamp(ti + clamp(dv, -4, 4) * H.T[1] * dt, 0, 1); out.thr = clamp(raw, 0, P.kind === 'fighter' && E < 400 ? 0.85 : 1); out.slow = dv < (out.slow ? -0.6 : -2.5) && raw < 0.05; return out;
  } };
}

// ---------- fuel ----------
// full: kilograms in its own tanks. dry and wet: kilograms an hour for each newton of push, without and with afterburner
export const FUEL = { c172: { full: 144 }, b77w: { full: 145500, dry: 0.033 }, a388: { full: 254000, dry: 0.034 }, a359: { full: 111000, dry: 0.029 }, f16: { full: 3200, dry: 0.075, wet: 0.21 }, f22: { full: 8200, dry: 0.072, wet: 0.2 }, f35: { full: 8390, dry: 0.082, wet: 0.21 }, mig29: { full: 3500, dry: 0.077, wet: 0.21 }, su35: { full: 9400, dry: 0.079, wet: 0.196 }, b2: { full: 75750, dry: 0.038 }, b789: { full: 101000, dry: 0.029 }, a225: { full: 300000, dry: 0.035 }, conc: { full: 95680, dry: 0.071, wet: 0.121 }, sr71: { full: 36700, dry: 0.082, wet: 0.194 } };
// kilograms a second right now
export function burn(P, s) {
  const F = FUEL[P.id], run = s.run ?? 1; if (run < 0.05) return 0; if (P.kind === 'prop') return (4 + 26 * s.thr) / 3600 * run;
  const sg = air(s.p[1]).sigma, t = s.thr, idle = P.idle || 0.06, at = P.reheat || 0.85, hot = P.kind === 'fighter' || P.reheat, d = hot ? Math.min(t / at, 1) : t, ab = hot ? clamp((t - at) / (1 - at), 0, 1) : 0; return ((idle + (1 - idle) * d) * P.thrust * F.dry * (1 + 0.5 * s.mach) + ab * ((P.thrustAB || 0) * (F.wet || 0) - P.thrust * F.dry)) * sg ** 0.75 / 3600 * run;
}

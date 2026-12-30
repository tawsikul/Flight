// Flight model. No drawing in this file, so the same code can later run on a
// game server to check players' positions.
//
// Axes of the plane ("body" axes): forward is -Z, up is +Y, right is +X.
// A state is plain numbers: position p, velocity v (world, metres and m/s),
// orientation q (quaternion x,y,z,w) and turn rates w (body axes, rad/s).

export const DEG = Math.PI / 180;
const RHO0 = 1.225, GRAV = 9.81;

// One light single-engine plane. Change numbers here to make other planes.
export const PLANE = {
  mass: 1000, S: 14, span: 9.5, chord: 1.5,   // kg, wing area m2, m, m
  Ix: 1800, Iy: 2800, Iz: 1200,               // resistance to pitch, yaw, roll
  power: 220e3, propEff: 0.8, staticThrust: 3600,
  // lift
  CL0: 0.25, CLa: 5.0, CLflap: 0.55, stallA: 14 * DEG, stallB: 22 * DEG,
  // drag
  CD0: 0.028, K: 0.055, CDflap: 0.045,
  // pitch: trim, stability, damping, elevator power, flap nose-down
  Cm0: 0.05, Cma: -0.9, Cmq: -12, Cme: 0.24, Cmflap: -0.03,
  // roll: aileron power, damping, dihedral
  Cla: 0.06, Clp: -0.45, Clb: -0.045,
  // yaw: weathervane, damping, rudder power, adverse yaw
  Cnb: 0.08, Cnr: -0.12, Cnd: 0.02, Cna: -0.008,
  CYb: -0.9,
  wheels: [
    { r: [0, -1.15, -1.9], steer: true, brake: false },
    { r: [-1.25, -1.15, 0.35], steer: false, brake: true },
    { r: [1.25, -1.15, 0.35], steer: false, brake: true },
  ],
  // points of the airframe that must never touch the ground
  hull: [[0, -0.15, -3.0], [4.75, 0.05, 0.25], [-4.75, 0.05, 0.25], [0, 1.75, 4.0], [0, 0.95, -0.3], [0, -0.6, 0.5]],
  tailSkid: [0, 0.2, 4.1],                    // may scrape the runway on a steep take-off without breaking
  springK: 45000, springC: 5000,
  restHeight: 1.07,                           // height of the centre above the ground when parked
};

// ---- small vector helpers ----
const clamp = (x, a, b) => (x < a ? a : x > b ? b : x);
const lerp = (a, b, t) => a + (b - a) * t;
const smooth = (a, b, x) => { const t = clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); };
const approach = (x, target, maxStep) => x + clamp(target - x, -maxStep, maxStep);
const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];

// rotate v from body axes to world axes
export function rot(q, v) {
  const [x, y, z, w] = q, [a, b, c] = v;
  const tx = 2 * (y * c - z * b), ty = 2 * (z * a - x * c), tz = 2 * (x * b - y * a);
  return [a + w * tx + y * tz - z * ty, b + w * ty + z * tx - x * tz, c + w * tz + x * ty - y * tx];
}
// rotate v from world axes to body axes
export function rotInv(q, v) { return rot([-q[0], -q[1], -q[2], q[3]], v); }

export function newState() {
  return { p: [0, 0, 0], v: [0, 0, 0], q: [0, 0, 0, 1], w: [0, 0, 0], thr: 0, flap: 0, el: 0, ail: 0, rud: 0,
    crashed: null, wheelsDown: 0, alpha: 0, beta: 0, ias: 0, stall: 0, g: 1, t: 0 };
}

// Put the plane at x,z facing a compass heading (0 = north = -Z, 90 = east = +X).
// agl > 0 starts it in the air at that height above the ground, flying at `speed`.
export function spawn(s, x, z, headingDeg, env, agl = 0, speed = 0, throttle = 0) {
  const th = -headingDeg * DEG / 2;
  Object.assign(s, newState());
  s.q = [0, Math.sin(th), 0, Math.cos(th)];
  s.p = [x, env.height(x, z) + (agl > 0 ? agl : PLANE.restHeight), z];
  s.v = rot(s.q, [0, 0, -speed]);
  s.thr = throttle;
  return s;
}

// Readouts for the instruments.
export function attitude(s) {
  const f = rot(s.q, [0, 0, -1]), r = rot(s.q, [1, 0, 0]), u = rot(s.q, [0, 1, 0]);
  let hdg = Math.atan2(f[0], -f[2]) / DEG; if (hdg < 0) hdg += 360;
  return { heading: hdg, pitch: Math.asin(clamp(f[1], -1, 1)) / DEG, bank: Math.atan2(-r[1], u[1]) / DEG };
}

// Advance the plane by dt seconds.
// inp: pitch (+1 = nose up), roll (+1 = right), yaw (+1 = nose right), all -1..1;
//      throttle 0..1, brake 0..1, flaps 0, 1 or 2.
// env: height(x,z) ground or water height, isWater(x,z), paved(x,z).
export function step(s, inp, dt, env) {
  if (s.crashed) return;
  const P = PLANE, q = s.q;
  s.t += dt;

  // engine and control surfaces take a moment to follow the pilot
  s.thr = approach(s.thr, clamp(inp.throttle, 0, 1), dt * 0.9);
  s.flap = approach(s.flap, clamp(inp.flaps, 0, 2) / 2, dt * 0.4);
  s.el = approach(s.el, clamp(inp.pitch, -1, 1), dt * 7);
  s.ail = approach(s.ail, clamp(inp.roll, -1, 1), dt * 7);
  s.rud = approach(s.rud, clamp(inp.yaw, -1, 1), dt * 7);

  // ---- air ----
  const vb = rotInv(q, s.v);
  const V = Math.hypot(vb[0], vb[1], vb[2]);
  const rho = RHO0 * Math.exp(-Math.max(0, s.p[1]) / 8500);
  const qd = 0.5 * rho * V * V;                       // pressure of the air stream
  let alpha = 0, beta = 0;
  if (V > 0.5) { alpha = Math.atan2(-vb[1], -vb[2]); beta = Math.asin(clamp(vb[0] / V, -1, 1)); }

  // lift rises with the wing's angle to the air, then breaks away: the stall
  const sig = smooth(P.stallA - s.flap * 2 * DEG, P.stallB - s.flap * 2 * DEG, Math.abs(alpha));
  const CLlin = P.CL0 + P.CLflap * s.flap + P.CLa * alpha;
  const CL = lerp(CLlin, Math.sin(2 * alpha), sig);
  const sa = Math.sin(alpha), sb = Math.sin(beta);
  const CD = lerp(P.CD0 + P.CDflap * s.flap + P.K * CLlin * CLlin, 0.03 + 1.9 * sa * sa, sig) + 0.6 * sb * sb;

  const Fb = [0, 0, 0];
  let lift = 0;
  if (V > 0.5) {
    const wx = vb[0] / V, wy = vb[1] / V, wz = vb[2] / V;
    const D = qd * P.S * CD;
    Fb[0] -= wx * D; Fb[1] -= wy * D; Fb[2] -= wz * D;
    const n = Math.hypot(wz, wy) || 1;
    lift = qd * P.S * CL;
    Fb[1] += (-wz / n) * lift; Fb[2] += (wy / n) * lift;
    Fb[0] += qd * P.S * P.CYb * beta;
  }
  // propeller: strong when slow, weaker as speed builds
  const Vf = Math.max(-vb[2], 0);
  Fb[2] -= s.thr * Math.min(P.staticThrust, P.power * P.propEff / Math.max(Vf, 1));

  // turning forces. The tail also feels the propeller's wind.
  const Vs = Math.max(V, 10);
  const qt = 0.5 * rho * (V * V + (s.thr * 14) ** 2);
  const pr = -s.w[2], qr = s.w[0], rr = -s.w[1];       // roll right, pitch up, yaw right
  const aC = clamp(alpha, -0.6, 0.6);
  const M = qd * P.S * P.chord * (P.Cm0 + P.Cma * aC + P.Cmflap * s.flap + P.Cmq * qr * P.chord / (2 * Vs)) + qt * P.S * P.chord * P.Cme * s.el;
  const L = qd * P.S * P.span * (P.Cla * s.ail * (1 - 0.6 * sig) + P.Clp * pr * P.span / (2 * Vs) + P.Clb * beta);
  const N = qd * P.S * P.span * (P.Cnb * beta + P.Cnr * rr * P.span / (2 * Vs) + P.Cna * s.ail) + qt * P.S * P.span * P.Cnd * s.rud;
  const tq = [M, -N, -L];

  const F = rot(q, Fb);
  F[1] -= P.mass * GRAV;

  // ---- ground ----
  const push = (rw, Fw) => {
    F[0] += Fw[0]; F[1] += Fw[1]; F[2] += Fw[2];
    const t = rotInv(q, cross(rw, Fw)); tq[0] += t[0]; tq[1] += t[1]; tq[2] += t[2];
  };
  let down = 0;
  const speed = Math.hypot(s.v[0], s.v[1], s.v[2]);
  for (const wh of P.wheels) {
    const rw = rot(q, wh.r), px = s.p[0] + rw[0], pz = s.p[2] + rw[2];
    const pen = env.height(px, pz) - (s.p[1] + rw[1]);
    if (pen <= 0) continue;
    if (env.isWater(px, pz)) { s.crashed = 'You went into the water'; return; }
    const vp = rot(q, cross(s.w, wh.r)); vp[0] += s.v[0]; vp[1] += s.v[1]; vp[2] += s.v[2];
    if (vp[1] < -5.5) { s.crashed = 'Landed too hard'; return; }
    if (pen > 0.6) { s.crashed = 'You hit the ground'; return; }
    const Fn = Math.max(0, P.springK * pen - P.springC * vp[1]);
    // which way this wheel rolls; the nose wheel steers with the rudder, less at speed
    const st = wh.steer ? s.rud * 30 * DEG / (1 + (speed / 14) ** 2) : 0;
    const fw = rot(q, [Math.sin(st), 0, -Math.cos(st)]); fw[1] = 0;
    const fl = Math.hypot(fw[0], fw[2]);
    const Fw = [0, Fn, 0];
    if (fl > 0.2) {
      fw[0] /= fl; fw[2] /= fl;
      const rt = [-fw[2], 0, fw[0]];
      const mu = (env.paved(px, pz) ? 0.02 : 0.07) + (wh.brake ? clamp(inp.brake, 0, 1) * 0.5 : 0);
      const Ff = -clamp(dot(vp, fw) * 3000, -mu * Fn, mu * Fn);
      const Fs = -clamp(dot(vp, rt) * 8000, -0.85 * Fn, 0.85 * Fn);
      Fw[0] += fw[0] * Ff + rt[0] * Fs; Fw[2] += fw[2] * Ff + rt[2] * Fs;
    }
    push(rw, Fw); down++;
  }
  for (const h of [...P.hull, P.tailSkid]) {
    const rw = rot(q, h), px = s.p[0] + rw[0], pz = s.p[2] + rw[2];
    const pen = env.height(px, pz) - (s.p[1] + rw[1]);
    if (pen <= 0) continue;
    if (env.isWater(px, pz)) { s.crashed = 'You went into the water'; return; }
    const vp = rot(q, cross(s.w, h)); vp[0] += s.v[0]; vp[1] += s.v[1]; vp[2] += s.v[2];
    if (h === P.tailSkid ? vp[1] < -4 : speed > 7) { s.crashed = 'You hit the ground'; return; }
    const Fn = Math.max(0, 60000 * Math.min(pen, 0.5) - 6000 * vp[1]);
    push(rw, [-clamp(vp[0] * 2000, -0.6 * Fn, 0.6 * Fn), Fn, -clamp(vp[2] * 2000, -0.6 * Fn, 0.6 * Fn)]);
  }

  // ---- move ----
  const m = P.mass;
  s.v[0] += F[0] / m * dt; s.v[1] += F[1] / m * dt; s.v[2] += F[2] / m * dt;
  s.p[0] += s.v[0] * dt; s.p[1] += s.v[1] * dt; s.p[2] += s.v[2] * dt;

  const w = s.w, Iw = [P.Ix * w[0], P.Iy * w[1], P.Iz * w[2]], gy = cross(w, Iw);
  w[0] += (tq[0] - gy[0] - 40 * w[0]) / P.Ix * dt;
  w[1] += (tq[1] - gy[1] - 40 * w[1]) / P.Iy * dt;
  w[2] += (tq[2] - gy[2] - 40 * w[2]) / P.Iz * dt;
  const [x, y, z, qw] = q, h = 0.5 * dt;
  q[0] = x + h * (qw * w[0] + y * w[2] - z * w[1]);
  q[1] = y + h * (qw * w[1] + z * w[0] - x * w[2]);
  q[2] = z + h * (qw * w[2] + x * w[1] - y * w[0]);
  q[3] = qw - h * (x * w[0] + y * w[1] + z * w[2]);
  const ql = Math.hypot(q[0], q[1], q[2], q[3]); q[0] /= ql; q[1] /= ql; q[2] /= ql; q[3] /= ql;

  s.alpha = alpha; s.beta = beta; s.ias = V * Math.sqrt(rho / RHO0); s.wheelsDown = down;
  s.stall = down === 0 && V > 5 ? sig : 0; s.g = lift / (m * GRAV);
}

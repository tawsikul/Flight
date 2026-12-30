// Flight model. One set of rules for every aircraft; what makes a Cessna feel
// different from an A380 is only the numbers in planes.js (weight, wing, engines, size).
// No drawing in this file, so the same code can later run on a game server.
//
// Axes of the plane ("body" axes): forward is -Z, up is +Y, right is +X.
// A state is plain numbers: position p, velocity v (world, metres and m/s),
// orientation q (quaternion x,y,z,w) and turn rates w (body axes, rad/s).

export const DEG = Math.PI / 180, REV_OFF = 14, REV_FULL = 31;      // metres a second along the runway: reverse thrust fades from 60 knots and is gone at 30
const RHO0 = 1.225, GRAV = 9.81;

const clamp = (x, a, b) => (x < a ? a : x > b ? b : x);
const lerp = (a, b, t) => a + (b - a) * t;
const smooth = (a, b, x) => { const t = clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); };
const approach = (x, target, maxStep) => x + clamp(target - x, -maxStep, maxStep);
const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];

// rotate v from body axes to world axes, and back
export function rot(q, v) {
  const [x, y, z, w] = q, [a, b, c] = v;
  const tx = 2 * (y * c - z * b), ty = 2 * (z * a - x * c), tz = 2 * (x * b - y * a);
  return [a + w * tx + y * tz - z * ty, b + w * ty + z * tx - x * tz, c + w * tz + x * ty - y * tx];
}
export function rotInv(q, v) { return rot([-q[0], -q[1], -q[2], q[3]], v); }

// air gets thinner and colder with height (standard atmosphere)
export function air(h) {
  h = clamp(h, 0, 25000);
  const T = Math.max(216.65, 288.15 - 0.0065 * h);
  const sigma = h < 11000 ? (1 - 2.2558e-5 * h) ** 4.2559 : 0.2971 * Math.exp(-(h - 11000) / 6341.6);
  return { rho: RHO0 * sigma, sigma, sound: Math.sqrt(401.87 * T) };
}

// Lift of the wing at an angle to the air: rises in a straight line, rounds off at the
// maximum, then falls away (the stall). Returns [lift coefficient, how stalled 0..1].
function liftSide(a, CL0, CLa, CLmax) {
  const aPk = (CLmax - CL0) / CLa + 2 * DEG, a1 = aPk - 5 * DEG;
  if (a <= a1) return [CL0 + CLa * a, 0];
  if (a <= aPk) {
    const t = (a - a1) / (aPk - a1), y0 = CL0 + CLa * a1, m0 = CLa * (aPk - a1), t2 = t * t, t3 = t2 * t;
    return [(2 * t3 - 3 * t2 + 1) * y0 + (t3 - 2 * t2 + t) * m0 + (-2 * t3 + 3 * t2) * CLmax, 0];
  }
  const sig = smooth(aPk, aPk + 12 * DEG, a);
  return [lerp(CLmax, 1.05 * Math.sin(2 * a), sig), sig];
}
function liftCurve(a, CL0, CLa, CLmax, CLmaxNeg) {
  if (CL0 + CLa * a >= 0) return liftSide(a, CL0, CLa, CLmax);
  const [c, s] = liftSide(-a, -CL0, CLa, CLmaxNeg); return [-c, s];
}

export function newState(P) {
  return { P, p: [0, 0, 0], v: [0, 0, 0], q: [0, 0, 0, 1], w: [0, 0, 0], thr: 0, flap: 0, gear: 1, spoil: 0, el: 0, ail: 0, rud: 0,
    crashed: null, comp: [0, 0, 0], sq: [0, 0, 0], on: [0, 0, 0], skid: [0, 0, 0], legs: P.wheels.map(() => ({ x: 0, v: 0, rim: 0 })), feel: [0, GRAV, 0], hard: 0, cushion: 0, chute: 0, chuteCut: 0, touch: 0, alphaK: 0, wheelsDown: 0, airT: 0, pc: 0, alpha: 0, beta: 0, ias: 0, mach: 0, stall: 0, g: 1, t: 0, burner: 0, rev: 0, scrape: 0, belly: false, felt: false, dmg: [0, 0, 0, 0], fall: false, again: false };      // dmg: left wing, right wing, tail, engine, from 0 (whole) to 1 (gone)
}

// Put the plane at x,z facing a compass heading (0 = north = -Z, 90 = east = +X).
// agl > 0 starts it in the air at that height above the ground, flying at `speed` m/s.
export function spawn(s, P, x, z, headingDeg, env, agl = 0, speed = 0, throttle = 0, flap = 0) {
  const th = -headingDeg * DEG / 2;
  Object.assign(s, newState(P));
  s.q = [0, Math.sin(th), 0, Math.cos(th)];
  s.p = [x, env.height(x, z) + (agl > 0 ? agl : P.gearH - P.sag), z];
  s.v = rot(s.q, [0, 0, -speed]);
  if (agl <= 0) s.legs.forEach((l, i) => { l.x = P.wheels[i].x0; });
  s.thr = throttle; s.flap = flap; s.airT = agl > 0 ? 1 : 0;
  if (agl > 0) {          // start already flying level: nose raised by the angle the wing needs at this speed
    const a = clamp((2 * P.mass * GRAV / (air(s.p[1]).rho * speed * speed * P.S) - P.CL0 - flap * P.dCL0) / P.CLa, -0.1, 0.3), c = Math.cos(a / 2), sn = Math.sin(a / 2), [x, y, z, w] = s.q;
    s.q = [w * sn + x * c, y * c + z * sn, z * c - y * sn, w * c - x * sn];
  }
  return s;
}

// Readouts for the instruments.
export function attitude(s) {
  const f = rot(s.q, [0, 0, -1]), r = rot(s.q, [1, 0, 0]), u = rot(s.q, [0, 1, 0]);
  let hdg = Math.atan2(f[0], -f[2]) / DEG; if (hdg < 0) hdg += 360;
  return { heading: hdg, pitch: Math.asin(clamp(f[1], -1, 1)) / DEG, bank: Math.atan2(-r[1], u[1]) / DEG };
}

// Total engine push in newtons.
export function push(...a) { return thrust(...a); }
function thrust(P, s, V, mach, sigma) {
  const up = s.push ?? s.run ?? 1; if (up < 1) { const f = thrust(P, { ...s, run: 1, push: 1 }, V, mach, sigma) * up; if (up < 0.9) s.burner = 0; return f; }      // an engine that is starting or stopping
  const t = s.thr; if (s.rev > 0) return lerp(thrust(P, { ...s, rev: 0 }, V, mach, sigma), -P.reverse * P.thrust * sigma, s.rev);
  if (P.kind === 'prop') return t * Math.min(P.staticThrust, P.power * P.propEff / Math.max(V, 1)) * sigma;
  if (P.reheat) {      // an airliner with burners: the last tenth of the lever lights them
    const ias = V * Math.sqrt(sigma), M = Math.min(mach, P.machMax + 0.1), over = 1 - 0.96 * Math.max(smooth(P.vmo * 0.97, P.vmo * 1.06, ias), smooth(P.machMax, P.machMax + 0.08, mach)), ab = clamp((t - P.reheat) / (1 - P.reheat), 0, 1); s.burner = ab; return ((P.idle + (1 - P.idle) * Math.min(t / P.reheat, 1)) * P.thrust + ab * (P.thrustAB - P.thrust)) * sigma ** 0.8 * (1 - 0.30 * Math.min(M, 1) + P.ram * Math.max(0, M - 0.9) ** 1.35) * over * (s.loss ?? 1);
  }
  if (P.kind === 'airliner' && !P.ram) return (P.idle + (1 - P.idle) * t) * P.thrust * sigma ** 0.7 * Math.max(0.4, 1 - 0.9 * mach + 0.4 * mach * mach);
  // fighter: full dry power at 85% of the lever, afterburner from there to 100%
  const dry = P.idle + (1 - P.idle) * Math.min(t / 0.85, 1), ab = s.noAB ? 0 : clamp((t - 0.85) / 0.15, 0, 1);
  s.burner = ab;
  // engines made for Mach 2 and 3: the faster they go, the more the intake squeezes the air, and the harder they push. Near the speed the
  // airframe is allowed in thick air (vmo, metres a second of indicated speed) the intakes spill air and the push fades
  if (P.ram) { const ias = V * Math.sqrt(sigma), M = Math.min(mach, P.machMax + 0.15), over = 1 - 0.96 * Math.max(smooth(P.vmo * 0.97, P.vmo * 1.06, ias), smooth(P.machMax, P.machMax + 0.12, mach)); return (dry * P.thrust + ab * (P.thrustAB - P.thrust)) * sigma ** 0.8 * (1 - 0.30 * Math.min(M, 1) + P.ram * Math.max(0, M - 0.9) ** 1.35) * over * (s.loss ?? 1); }
  return (dry * P.thrust + ab * (P.thrustAB - P.thrust)) * sigma ** 0.75 * (1 - 0.1 * Math.min(mach, 2.6) + 0.2 * Math.min(mach, 2.6) ** 2);
}

// Advance the plane by dt seconds.
// inp: pitch (+1 = nose up), roll (+1 = right), yaw (+1 = nose right), all -1..1;
//      throttle 0..1, brake 0..1, flaps (position number), gear (1 down, 0 up),
//      spoilers (0 off, 1 flight, 2 armed for landing), trim -1..1.
// env: height(x,z) ground or water height, isWater(x,z), paved(x,z).
// a wreck in the air falls, turning over, until it meets the ground
function tumble(s, dt, env) {
  const V = Math.hypot(s.v[0], s.v[1], s.v[2]), k = Math.max(0, 1 - V * 0.0016 * dt); s.v[1] -= GRAV * dt; for (let i = 0; i < 3; i++) { s.v[i] *= k; s.p[i] += s.v[i] * dt; } const [x, y, z, w] = s.q, [a, b, c] = s.w, h = 0.5 * dt;
  s.q = [x + h * (w * a + y * c - z * b), y + h * (w * b + z * a - x * c), z + h * (w * c + x * b - y * a), w - h * (x * a + y * b + z * c)]; const l = Math.hypot(...s.q); for (let i = 0; i < 4; i++) s.q[i] /= l;
  const g = env.height(s.p[0], s.p[2]) + s.P.gearH * 0.45; if (s.p[1] < g) { s.p[1] = g; s.again = s.v[1] < -8; s.v = [0, 0, 0]; s.w = [0, 0, 0]; s.fall = false; }
}
// how far the front wheel can turn at this speed, in degrees
export const noseAngle = (P, v) => (P.steer - (P.pedal || 0)) / (1 + (v / P.steerV) ** 2) + (P.pedal || 0) / (1 + (v / 40) ** 2);
export function step(s, inp, dt, env) {
  if (s.crashed) { if (s.fall) tumble(s, dt, env); return; }
  const P = s.P, q = s.q, m = P.mass, W = m * GRAV;
  s.t += dt;
  const onGround = s.wheelsDown > 0;
  s.airT = onGround ? Math.max(0, s.airT - dt * 2) : Math.min(1, s.airT + dt / 1.5);

  // ---- things that take time to move: engine, flaps, wheels, spoilers ----
  s.thr = approach(s.thr, clamp(inp.throttle, 0, 1) * (s.fire ?? 1), dt * P.spool);      // an engine that is not up yet does not listen to the lever
  const gearWant = P.fixedGear || onGround ? 1 : s.belly ? s.gear : inp.gear ? 1 : 0;
  // reverse thrust: doors behind the fan turn the air forwards. Only on the ground, with the levers at idle
  // and only while it rolls fast: at taxi speed the engines go back to idle and the doors close, so it can slow a plane down but never push it backwards
  const roll = -rotInv(q, s.v)[2]; s.rev = approach(s.rev || 0, P.reverse && onGround && s.thr < 0.12 ? clamp(inp.rev || 0, 0, 1) * smooth(REV_OFF, REV_FULL, roll) : 0, dt * (roll < REV_OFF ? 2.5 : 0.9));
  s.gear = approach(s.gear, gearWant, dt / (P.kind === 'airliner' ? 9 : 4));
  const flapWant = P.autoFlap ? (gearWant ? 1 : 0) : P.flaps[clamp(inp.flaps | 0, 0, P.flaps.length - 1)][1];
  s.flap = approach(s.flap, flapWant, dt * (P.kind === 'airliner' ? 0.07 : 0.2));
  const spWant = !P.spoilers ? 0 : inp.spoilers === 1 ? 0.5 : inp.spoilers === 2 && s.wheelsDown >= 2 && inp.throttle < 0.25 ? 1 : 0;
  s.spoil = approach(s.spoil, spWant, dt * 2);

  // ---- air ----
  const wd = env.wind ? env.wind(s.p, s.t) : null;        // the wind carries the air past the plane
  const vb = rotInv(q, wd ? [s.v[0] - wd[0], s.v[1] - wd[1], s.v[2] - wd[2]] : s.v);
  const V = Math.hypot(vb[0], vb[1], vb[2]);
  const A = air(s.p[1]), rho = A.rho, mach = V / A.sound;
  const qd = 0.5 * rho * V * V;                         // pressure of the air stream
  let alpha = 0, beta = 0;
  if (V > 0.5) { alpha = Math.atan2(-vb[1], -vb[2]); beta = Math.asin(clamp(vb[0] / V, -1, 1)); }

  const f = s.flap, CL0 = P.CL0 + f * P.dCL0, CLmax = P.CLmaxClean + f * (P.CLmaxLand - P.CLmaxClean);
  const spLift = 1 - 0.45 * s.spoil * (P.kind === 'airliner' ? 1 : 0.3);
  // Close to the ground the air under the wing cannot get out of the way: the swirl at the wing tips is squeezed, so making lift costs
  // less drag, and the wing lifts a little more. It fades out about one wingspan up. (McCormick's formula for the drag.)
  const up = Math.max(0.3, s.p[1] - env.height(s.p[0], s.p[2]) + P.wingY), gq = (16 * up / P.span) ** 2, free = gq / (1 + gq), near = 1 - free; s.cushion = near;
  const [CLc, sig] = liftCurve(alpha, CL0 * (1 + 0.11 * near), P.CLa * (1 + 0.11 * near), CLmax, 0.75 * P.CLmaxClean);
  const H = s.dmg, CL = CLc * spLift * (1 - 0.3 * (H[0] + H[1]));
  const sa = Math.sin(alpha), sb = Math.sin(beta);
  const wv = mach <= P.mcrit ? 0 : Math.min(1, ((mach - P.mcrit) / 0.1) ** 2) / (mach > 1.1 ? 1 + 0.6 * (mach - 1.1) : 1);
  const CDa = P.CD0 + P.CDgear * s.gear + P.CDflap * f + 0.06 * s.spoil + P.K * free * CLc * CLc + P.kwave * wv;
  const CD = lerp(CDa, P.CD0 + 1.9 * sa * sa, sig) + 0.6 * sb * sb + 0.035 * (H[0] + H[1] + H[2]);

  const Fb = [0, 0, 0];
  let lift = 0;
  if (V > 0.5) {
    const wx = vb[0] / V, wy = vb[1] / V, wz = vb[2] / V, D = qd * P.S * CD, n = Math.hypot(wz, wy) || 1;
    Fb[0] -= wx * D; Fb[1] -= wy * D; Fb[2] -= wz * D;
    lift = qd * P.S * CL;
    Fb[1] += (-wz / n) * lift; Fb[2] += (wy / n) * lift;
    Fb[0] += qd * P.S * P.CYb * beta;
  }
  // the brake parachute: opens in about a second and pulls straight back along the wind, from its box under the fin
  let chX = 0, chY = 0;
  if (P.chute) {
    const C = P.chute, want = inp.chute && !s.chuteCut; if (want && (V > C.vmax || s.airT > 0.5 && s.chute > 0.2) || s.chute > 0.5 && V < 3.5) s.chuteCut = 1;
    s.chute = want && !s.chuteCut ? approach(s.chute, 1, dt * 0.85) : 0;
    if (s.chute > 0 && V > 0.5) { const D = qd * C.CdA * smooth(0.35, 1, s.chute) / V, r = C.at, x = -vb[0] * D, y = -vb[1] * D, z = -vb[2] * D; Fb[0] += x; Fb[1] += y; Fb[2] += z; chX = r[1] * z - r[2] * y; chY = r[2] * x - r[0] * z; }
  }
  const pull = thrust(P, s, Math.max(-vb[2], 0), mach, A.sigma); Fb[2] -= pull * (1 - 0.85 * H[3]);

  // ---- what the controls ask for ----
  const pr = -s.w[2], qr = s.w[0], rr = -s.w[1];        // roll right, pitch up, yaw right
  let elCmd = inp.pitch + (P.fbw ? 0 : inp.trim * 0.35), ailCmd = inp.roll, rudCmd = inp.yaw;
  if (P.fbw) {
    // Fly-by-wire. The stick asks for g, not for a surface angle: hands off holds the
    // flight path, full back gives the plane's g limit or its highest safe angle,
    // whichever comes first. The computer works out the elevator for that.
    const qS = Math.max(qd, 0.5 * RHO0 * P.vmin * P.vmin) * P.S * spLift;
    const ry = 2 * (q[0] * q[1] + q[3] * q[2]), uy = 1 - 2 * (q[0] * q[0] + q[2] * q[2]);
    const cosBank = uy > 0 ? uy / Math.hypot(ry, uy) : 1, cosPath = V > 5 ? Math.sqrt(Math.max(0, 1 - (s.v[1] / V) ** 2)) : 1;
    const n0 = cosPath * (P.turnComp ? Math.min(1 / Math.max(cosBank, 0.3), 1.19) : 1);
    const aFor = n => (n * W / qS - CL0) / P.CLa;
    const aLim = (P.protect * CLmax - CL0) / P.CLa, aLow = -(0.6 * P.CLmaxClean + CL0) / P.CLa;
    const aTrim = clamp(aFor(n0), aLow, aLim);
    const aUp = clamp(aFor(P.gmax), aTrim, aLim), aDn = clamp(aFor(P.gmin), aLow, aTrim);
    const aCmd = inp.pitch >= 0 ? lerp(aTrim, aUp, inp.pitch) : lerp(aTrim, aDn, -inp.pitch);
    // on the runway the stick moves the elevator directly; with the nose wheel still in
    // the air: the computer stops the nose from dropping hard, keeps the rotation to a
    // few degrees a second and stops the tail from scraping
    let ease = 0;
    if (onGround) {
      const pitchNow = Math.asin(clamp(2 * (q[3] * q[0] - q[1] * q[2]), -1, 1));
      ease = (s.wheelsDown < 3 ? clamp(-qr * 5, 0, 0.7) : 0) + Math.min(0, (0.06 - qr) * 8) + Math.min(0, ((P.tailStrike - 2) * DEG - pitchNow) * 8);
    }
    elCmd = lerp(clamp(inp.pitch + ease, -1, 1), -(P.Cma * aCmd) / P.Cme, s.airT);
    // roll: the stick asks for a roll rate
    s.pc += (inp.roll * P.pmax - s.pc) * Math.min(1, dt / P.rollLag);
    const pCmd = s.pc, pAir = P.Cla / -P.Clp * 2 * Math.max(V, P.vmin) / P.span;
    const qRef = 0.5 * RHO0 * (1.25 * P.vsLand0) ** 2;
    ailCmd = clamp(pCmd / pAir + 1.5 * (pCmd - pr) / P.pmax * Math.min(1, qRef / Math.max(qd, 1)), -1, 1);
    rudCmd = clamp(inp.yaw + s.airT * clamp(2 * beta, -0.4, 0.4), -1, 1);   // keeps the turn tidy
  }
  s.el = approach(s.el, clamp(elCmd, -1, 1), dt * 7);
  s.ail = approach(s.ail, clamp(ailCmd, -1, 1), dt * 7);
  s.rud = approach(s.rud, clamp(rudCmd, -1, 1), dt * 7);

  // ---- turning forces ----
  const Vs = Math.max(V, P.vmin);
  const qt = P.kind === 'prop' ? 0.5 * rho * (V * V + (s.thr * 14) ** 2) : qd;   // the tail feels the propeller's wind
  const aC = clamp(alpha, -0.7, 0.7);
  const M = qd * P.S * P.chord * (P.Cm0 + P.Cma * aC + P.Cmq * qr * P.chord / (2 * Vs)) + qt * P.S * P.chord * P.Cme * s.el * (1 - 0.6 * H[2]);
  const Lr = qd * P.S * P.span * (P.Cla * s.ail * (1 - 0.6 * sig) + P.Clp * (pr - (wd && wd[3] || 0)) * P.span / (2 * Vs) + P.Clb * beta - 0.06 * CL * (H[0] - H[1]));
  const N = qd * P.S * P.span * (P.Cnb * beta + P.Cnr * rr * P.span / (2 * Vs) + P.Cna * s.ail) + qt * P.S * P.span * P.Cnd * s.rud * (1 - 0.7 * H[2]) - qd * P.S * P.span * 0.004 * (H[0] - H[1]);
  const tq = [M + chX, -N + chY, -Lr];

  // the cobra: the pilot switches the angle limit off and pulls. The nose goes far past straight up while the plane still flies forward, then the tail,
  // out of the shadow of the wing, pushes it down again. Everything else (the drag that eats the speed, the little hop) follows from the air itself
  if (P.cobra) {
    if (inp.cobra) { inp.cobra = 0; if (!s.cobra && !s.wheelsDown) { s.cobra = 1e-6; s.aWas = alpha; s.a0 = alpha; } }
    if (s.cobra > 0) {
      const top = P.cobra * DEG, end = 7 * DEG, UP = 1.35, HOLD = 0.35, BACK = 1.9, at = c => c < UP ? lerp(s.a0, top, smooth(0, UP, c)) : c < UP + HOLD ? top : lerp(top, end, smooth(UP + HOLD, UP + HOLD + BACK, c));
      const c = s.cobra += dt, want = at(c), rate = (at(c + 0.01) - at(c - 0.01)) / 0.02, a1 = (alpha - s.aWas) / dt; s.aWas = alpha;
      tq[0] = P.Ix * clamp(40 * (want - alpha) + 11 * (rate - a1), -9, 9); tq[1] = P.Iy * (-5 * s.w[1] - (alpha < 1 ? 3 * beta : 0)); tq[2] = P.Iz * (-5 * s.w[2]); s.pc = 0;
      if (c > UP + HOLD + BACK + 0.25 || s.wheelsDown || onGround) s.cobra = 0;
    }
  }

  const F = rot(q, Fb);
  F[1] -= W;

  // ---- ground ----
  const push = (rw, Fw) => {
    F[0] += Fw[0]; F[1] += Fw[1]; F[2] += Fw[2];
    const t = rotInv(q, cross(rw, Fw)); tq[0] += t[0]; tq[1] += t[1]; tq[2] += t[2];
  };
  let down = 0;
  // the front wheel: the hand wheel turns it all the way when you crawl, faster than that only the pedals are left, and they move it a few degrees
  const speed = Math.hypot(s.v[0], s.v[1], s.v[2]); { const to = s.on[0] ? inp.yaw * noseAngle(P, speed) : 0, was = s.nose || 0; s.nose = was + clamp(to - was, -48 * dt, 48 * dt); }
  const brake = clamp(Math.max(inp.brake || 0, inp.pedal || 0), 0, 1);
  if (s.gear > 0.95) for (let i = 0; i < P.wheels.length; i++) {
    const wh = P.wheels[i], leg = s.legs[i], rw = rot(q, wh.r), px = s.p[0] + rw[0], pz = s.p[2] + rw[2], gy0 = env.height(px, pz) + (env.rough ? env.rough(px, pz) : 0);      // no runway is perfectly smooth
    const pen = gy0 - (s.p[1] + rw[1]);                  // how far the fully stretched wheel would be below the ground
    const vp = rot(q, cross(s.w, wh.r)); vp[0] += s.v[0]; vp[1] += s.v[1]; vp[2] += s.v[2];
    if (pen > 0) {
      if (env.isWater(px, pz)) { s.crashed = 'You went into the water'; return; }
      // legs are built for about 3 m/s and hold well past that. Harder than HURT the leg and the wing roots suffer, harder than BREAK it is a crash
      const hit = -vp[1], hurt = P.crashVz * 1.25, brk = P.crashVz * (wh.steer ? 2.6 : 2.05);
      if (!s.on[i] && s.airT > 0.2) { if (hit > brk) { s.crashed = 'Landed too hard: ' + Math.round(hit * 197 / 10) * 10 + ' feet a minute'; return; } if (hit > hurt) { const k = 0.18 + 0.5 * (hit - hurt) / (brk - hurt); s.dmg[3] = Math.min(1, s.dmg[3] + k * 0.6); s.dmg[wh.r[0] < 0 ? 0 : 1] = Math.min(1, s.dmg[wh.r[0] < 0 ? 0 : 1] + k * 0.5); s.hard = hit; } }
      if (pen > wh.S + wh.t0 * 6 + 1.5) { s.crashed = 'You hit the ground'; return; }
    }
    // leg and tyre in four small steps: x = how far the leg is pressed in, d = how far the tyre is squashed
    let Fs = 0, N = 0, d = 0; const hs = dt / 4;
    for (let k = 0; k < 4; k++) {
      d = pen - vp[1] * hs * (k + 1) - leg.x; const n = d > 0 ? Math.max(0, wh.Kt * d - 0.10 * wh.Kt / 60 * (vp[1] + leg.v)) : 0;
      const gas = wh.steel ? wh.load * leg.x / wh.x0 : Math.min(wh.F0 * (wh.H / Math.max(wh.H - leg.x, wh.H * 0.05)) ** 1.25, 14 * wh.load);
      const f = Math.max(0, gas + wh.c1 * leg.v + (leg.v > 0 ? wh.c2 : -wh.c3) * leg.v * leg.v);      // oil resists more on the way out, so the plane does not bounce
      leg.v += (n - f) / wh.mu * hs; leg.x += leg.v * hs;
      if (leg.x < 0) { leg.x = 0; leg.v = Math.max(0, leg.v); } let F = f; if (leg.x > wh.S) { leg.x = wh.S; leg.v = Math.min(0, leg.v); F = Math.max(f, n); }
      if (leg.x <= 0 && n <= 0) F = 0; Fs += F / 4; N += n / 4;
    }
    s.comp[i] = leg.x + Math.max(0, Math.min(d, wh.t0 * 3)) - wh.rest; s.sq[i] = Math.max(0, Math.min(d, wh.t0 * 3));
    const was = s.on[i]; s.on[i] = N > 0 ? 1 : 0;
    if (N <= 0) { leg.rim *= 1 - 0.12 * dt; s.skid[i] = 0; if (Fs > 0 && leg.x > 0.001) push(rw, [0, 0, 0]); continue; }
    if (!was && s.airT > 0.25) s.touch = Math.max(s.touch, 0.3 - vp[1]);
    const Fn = Fs;
    // which way this wheel rolls; the nose wheel steers with the rudder, less at speed
    const st = wh.steer ? s.nose * DEG : 0;
    const fw = rot(q, [Math.sin(st), 0, -Math.cos(st)]); fw[1] = 0;
    const fl = Math.hypot(fw[0], fw[2]);
    const Fw = [0, Fn, 0]; s.skid[i] = 0;
    if (fl > 0.2) {
      fw[0] /= fl; fw[2] /= fl;
      const rt = [-fw[2], 0, fw[0]], hard = env.paved(px, pz), grip = hard ? env.grip || (env.wet ? 0.62 : 1) : 1, vf = dot(vp, fw), side = Math.abs(dot(vp, rt));
      const slip = vf - leg.rim;                         // a wheel that is not turning yet scrubs until it is up to speed
      if (Math.abs(slip) > 1.5) { const F = 0.7 * grip * N * Math.sign(slip); leg.rim += clamp(F / wh.meq * dt, -Math.abs(slip), Math.abs(slip)); Fw[0] -= fw[0] * F; Fw[2] -= fw[2] * F; s.skid[i] = Math.min(1, Math.abs(slip) / 45) * Math.min(1.4, N / wh.load); } else leg.rim = vf;
      s.skid[i] = Math.max(s.skid[i], smooth(3, 9, side) * 0.7);
      const mu = (hard ? 0.02 : 0.07) + (wh.brake ? brake * 0.5 * grip : 0);
      const Ff = -clamp(vf * (9 + (wh.brake ? 60 * brake : 0)) * wh.share * m, -mu * Fn, mu * Fn);
      const ms = Math.min(0.85 * grip, P.sideGrip), Fr = -clamp(dot(vp, rt) * 24 * wh.share * m, -ms * Fn, ms * Fn);      // sideways a tyre slides before it can tip the plane over
      Fw[0] += fw[0] * Ff + rt[0] * Fr; Fw[2] += fw[2] * Ff + rt[2] * Fr;
    }
    push(rw, Fw); down++;
  } else { s.on[0] = s.on[1] = s.on[2] = 0; s.skid[0] = s.skid[1] = s.skid[2] = 0; }
  // ---- the body itself touching the ground ----
  // A light touch scrapes, a hard knock breaks. What counts is how fast that spot moves into the ground, not how fast you fly along it.
  const all = P.hull.length; s.scrape = 0; s.belly = false;
  for (let i = 0; i <= all; i++) {
    const h = i < all ? P.hull[i] : P.tailSkid, rw = rot(q, h), px = s.p[0] + rw[0], pz = s.p[2] + rw[2], gy0 = env.height(px, pz), pen = gy0 - (s.p[1] + rw[1]);
    if (pen <= 0) continue;
    if (env.isWater(px, pz)) { s.crashed = 'You went into the water'; return; }
    const vp = rot(q, cross(s.w, h)); vp[0] += s.v[0]; vp[1] += s.v[1]; vp[2] += s.v[2];
    let nx = (env.height(px - 1.5, pz) - env.height(px + 1.5, pz)) / 3, nz = (env.height(px, pz - 1.5) - env.height(px, pz + 1.5)) / 3; const nl = Math.hypot(nx, 1, nz); nx /= nl; nz /= nl; const ny = 1 / nl;
    const into = -(vp[0] * nx + vp[1] * ny + vp[2] * nz), along = Math.sqrt(Math.max(0, dot(vp, vp) - into * into)), wing = i === 1 || i === 2, pod = i > 5 && i < all, tail = i === all || i === 3, most = wing ? 13 : pod ? 9 : tail ? 11 : i === 4 ? 8 : 9;
    if (into > most || pen > (wing ? 4 : 2.6) || (i === 4 && along > 12)) { s.crashed = i === 4 ? 'You turned over' : s.gear < 0.95 && into < 10 && env.paved(px, pz) && !wing ? 'You landed too hard with the wheels up' : 'You hit the ground'; return; }
    const part = wing ? (i === 1 ? 1 : 0) : tail ? 2 : 3, knock = clamp((into - most * 0.5) / most, 0, 1), rub = along > 4 ? dt * along * (wing ? 0.00025 : 0.0006) : 0;
    s.dmg[part] = Math.min(1, s.dmg[part] + (s.dmg[part] < 0.35 ? rub : 0) + (s.airT > 0 || !s.felt ? knock * 0.3 : 0)); s.felt = knock > 0;
    if (along > 2) { s.scrape = Math.max(s.scrape, along); s.at = [px, gy0, pz]; s.rub = part; } if (!wing && !tail) s.belly = s.belly || s.gear < 0.95;
    // it carries as much weight as it can at that distance from the middle
    const me = 1 / (1 / m + h[0] * h[0] / P.Iz + h[2] * h[2] / P.Ix), Fn = Math.max(0, me * (420 * Math.min(pen, 0.5) + 20 * into)), mu = wing ? 0.12 : env.paved(px, pz) ? 0.34 : 0.45;
    push(rw, [-clamp(vp[0] * 2 * me, -mu * Fn, mu * Fn), Fn, -clamp(vp[2] * 2 * me, -mu * Fn, mu * Fn)]);
  }

  // ---- move ----
  s.v[0] += F[0] / m * dt; s.v[1] += F[1] / m * dt; s.v[2] += F[2] / m * dt;
  if (brake > 0.9 && down > 1 && pull < 2.6 * m && Math.hypot(s.v[0], s.v[2]) < 0.05) { s.v[0] *= 0.1; s.v[2] *= 0.1; }      // locked wheels stick to the ground: with the brake on, an engine at idle does not move it a hair
  s.p[0] += s.v[0] * dt; s.p[1] += s.v[1] * dt; s.p[2] += s.v[2] * dt;

  const w = s.w, Iw = [P.Ix * w[0], P.Iy * w[1], P.Iz * w[2]], gy = cross(w, Iw);
  w[0] += (tq[0] - gy[0]) / P.Ix * dt - 0.04 * w[0] * dt;
  w[1] += (tq[1] - gy[1]) / P.Iy * dt - 0.04 * w[1] * dt;
  w[2] += (tq[2] - gy[2]) / P.Iz * dt - 0.04 * w[2] * dt;
  const [x, y, z, qw] = q, h = 0.5 * dt;
  q[0] = x + h * (qw * w[0] + y * w[2] - z * w[1]);
  q[1] = y + h * (qw * w[1] + z * w[0] - x * w[2]);
  q[2] = z + h * (qw * w[2] + x * w[1] - y * w[0]);
  q[3] = qw - h * (x * w[0] + y * w[1] + z * w[2]);
  const ql = Math.hypot(q[0], q[1], q[2], q[3]); q[0] /= ql; q[1] /= ql; q[2] /= ql; q[3] /= ql;

  // what a person inside feels: the push on the body, without gravity (body axes, m/s2)
  { const a = rotInv(q, [F[0] / m, F[1] / m + GRAV, F[2] / m]), k = Math.min(1, dt * 60); for (let i = 0; i < 3; i++) s.feel[i] += (a[i] - s.feel[i]) * k; }
  s.alpha = alpha; s.beta = beta; s.ias = V * Math.sqrt(rho / RHO0); s.mach = mach; s.wheelsDown = down;
  s.stall = down === 0 && V > 5 ? sig : 0; s.alphaK = CLc / CLmax; s.g = lift / W;
}

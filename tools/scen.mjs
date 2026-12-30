// the same flights in the browser game's own physics, written down number by number
import { PLANES } from '/home/claude/flightsim/planes.js';
import { newState, spawn, step, DEG } from '/home/claude/flightsim/phys.js';
import { env, AIRPORTS, startPoint } from '/home/claude/flightsim/world.js';
import fs from 'fs';
const out = {};
export function inputs(P, s, t, kind) {
  const inp = { pitch: 0, roll: 0, yaw: 0, throttle: 0, brake: 0, flaps: 0, gear: 1, spoilers: 0, trim: 0, rev: 0, chute: 0, pedal: 0, cobra: 0 };
  if (kind === 'takeoff') {
    inp.flaps = P.takeoffFlap || 0;
    if (t < 1) { inp.brake = 1; return inp; }
    inp.throttle = 1; if (s.ias > P.vRotate) inp.pitch = t < 40 ? 0.55 : 0.12;
    if (s.airT >= 1) { inp.gear = 0; inp.roll = 0.35 * Math.sin(t * 0.6); inp.yaw = 0.2 * Math.sin(t * 0.37); if (t > 55) { inp.throttle = 0.6; inp.pitch = -0.15; inp.spoilers = 1; } }
  } else if (kind === 'land') {
    inp.flaps = P.flaps.length - 1; inp.throttle = t < 20 ? 0.32 : 0.05; inp.pitch = t < 20 ? 0.05 : 0.22; inp.spoilers = 2; if (s.wheelsDown > 0) { inp.brake = 0.8; inp.rev = 1; inp.throttle = 0; inp.chute = 1; inp.pitch = 0; inp.yaw = 0.15 * Math.sin(t); }
  } else if (kind === 'taxi') {
    inp.throttle = t < 12 ? 0.45 : 0.1; inp.yaw = t > 6 ? Math.sin(t * 0.5) : 0; inp.brake = t > 25 ? 1 : 0;
  } else if (kind === 'wild') {
    inp.throttle = 1; inp.gear = 0; inp.pitch = Math.sin(t * 0.9); inp.roll = Math.cos(t * 0.53); inp.yaw = Math.sin(t * 0.31) * 0.5; if (t > 6 && t < 6.02) inp.cobra = 1;
  }
  return inp;
}
const dt = 1 / 120;
for (const id of Object.keys(PLANES)) for (const kind of ['takeoff', 'land', 'taxi', 'wild']) {
  const P = PLANES[id], a = AIRPORTS[0], s = newState(P); let st;
  if (kind === 'land') { st = startPoint(a, true); spawn(s, P, st.x, st.z, st.hdg, env, 140, P.vApp, 0.3, 1); }
  else if (kind === 'wild') { spawn(s, P, 3000, 4000, 77, env, 1500, P.vApp * 1.8, 1, 0); }
  else { st = startPoint(a, false); spawn(s, P, st.x, st.z, st.hdg, env); }
  const rows = []; const T = kind === 'takeoff' ? 80 : kind === 'land' ? 70 : kind === 'taxi' ? 32 : 30;
  for (let n = 0; n < T * 120; n++) {
    const t = n * dt; step(s, inputs(P, s, t, kind), dt, env);
    if (n % 60 === 59) rows.push([...s.p, ...s.v, ...s.q, ...s.w, s.thr, s.flap, s.gear, s.ias, s.alpha, s.burner, s.rev, s.wheelsDown, s.g, s.crashed ? 1 : 0]);
  }
  out[id + ' ' + kind] = { rows, end: s.crashed || '' };
}
fs.writeFileSync('/home/claude/fg/game/tools/phys_ref.json', JSON.stringify(out));
console.log(Object.keys(out).length, 'flights');
for (const k of Object.keys(out)) if (/b77w|c172|mig29/.test(k)) { const r = out[k].rows, e = r[r.length - 1]; console.log(k.padEnd(14), 'end', e.slice(0, 3).map(v => v.toFixed(1)).join(' '), 'ias', e[16].toFixed(1), out[k].end); }

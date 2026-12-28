import { step, spawn, newState, attitude, air, DEG } from './phys.js';
import { PLANES, PLANE_IDS } from './planes.js';
const flat = { height: () => 0, isWater: () => false, paved: () => true };
const DT = 1 / 120, KT = 1.94384;
let ok = 0, bad = 0;
const ck = (n, c, x) => { if (c) ok++; else { bad++; console.log('  FAIL', n, JSON.stringify(x)); } };
const cl = (x, a = -1, b = 1) => Math.max(a, Math.min(b, x));
const I = (o = {}) => ({ pitch: 0, roll: 0, yaw: 0, throttle: 0, brake: 0, flaps: 0, gear: 1, spoilers: 0, trim: 0, ...o });
const run = (s, secs, f) => { for (let i = 0; i < secs / DT; i++) { step(s, f(s, i * DT), DT, flat); if (s.crashed) break; } };
const dn = (s, d) => s.P.fbw ? (d > 0 ? cl(d / (s.P.gmax - 1)) : cl(d / (1 - s.P.gmin))) : cl(d * 1.2);   // ask for d extra g
const hold = (s, h) => dn(s, cl((h - s.p[1]) * 0.012 - s.v[1] * 0.07, -0.6, 0.6));
const only = process.argv[2];
const REAL = { c172: { vsC: 53, vsL: 48, top: 126 }, b77w: { vsL: 149 / 1.23, mach: 0.89 }, a388: { vsL: 138 / 1.23, mach: 0.89 }, a359: { vsL: 140 / 1.23, mach: 0.89 }, b2: { vsL: 142 / 1.23, mach: 0.86 }, f16: { mach: 2.0 }, f22: { mach: 2.25 }, f35: { mach: 1.6 } };

for (const id of PLANE_IDS) {
  if (only && only !== id) continue;
  const P = PLANES[id], R = REAL[id], nf = P.flaps.length - 1, fb = P.kind === 'fighter';
  console.log(`\n== ${P.name}  mass ${P.mass} kg  CLa ${P.CLa.toFixed(2)}  CLmax ${P.CLmaxClean.toFixed(2)}/${P.CLmaxLand.toFixed(2)}  CD0 ${P.CD0.toFixed(4)}  stall ${(P.vsClean0 * KT).toFixed(0)}/${(P.vsLand0 * KT).toFixed(0)} kt  T/W ${(((P.thrustAB || P.thrust || P.staticThrust)) / P.mass / 9.81).toFixed(2)}`);

  // parked
  { const s = spawn(newState(P), P, 0, 0, 0, flat); run(s, 12, () => I({ brake: 1 })); const a = attitude(s);
    ck('parked', !s.crashed && Math.hypot(...s.v) < 0.05 && Math.abs(a.pitch) < 2.5 && Math.abs(a.bank) < 0.5 && s.wheelsDown === 3, [s.crashed, s.v, a, s.wheelsDown]); }

  // slowest speed it can hold: pull fully back just above the stall and see how much lift there is
  for (const [nm, fl, gear] of [['clean', 0, 0], ['landing', nf, 1]]) {
    const v0 = (fl ? P.vsLand0 : P.vsClean0) * 1.25, s = spawn(newState(P), P, 0, 0, 0, flat, 1500, v0, 0.3, fl ? 1 : 0); s.gear = gear; let vs = 1e9;
    run(s, 6, s => { if (s.t > 0.5 && s.g > 0.5) vs = Math.min(vs, s.ias / Math.sqrt(s.g)); return I({ pitch: 1, throttle: 0.3, flaps: fl, gear }); });
    const real = fl ? R.vsL : R.vsC, want = real && real / Math.sqrt(P.protect || 1);
    console.log(`  slowest speed it can fly, ${nm}: ${(vs * KT).toFixed(0)} kt` + (real ? `  (real stall ${real.toFixed(0)} kt${P.protect < 1 ? ', computer keeps it ' + (want - real).toFixed(0) + ' kt above' : ''})` : ''));
    if (want) ck('stall speed ' + nm, Math.abs(vs * KT - want) < want * 0.05, vs * KT); }

  // take-off
  { const s = spawn(newState(P), P, 0, 0, 0, flat); let lift = null; const vr = P.vRotate;
    run(s, 90, (s, t) => { if (!lift && t > 1 && s.wheelsDown === 0) lift = [t, -s.p[2], s.ias * KT]; return I({ throttle: 1, flaps: P.takeoffFlap, pitch: s.ias > vr ? (s.wheelsDown ? 1 : dn(s, cl((8 - attitude(s).pitch) * 0.05, -0.3, 0.3))) : 0, gear: s.p[1] > P.gearH + 15 ? 0 : 1 }); });
    console.log(`  take-off: lifts off at ${lift && lift[2].toFixed(0)} kt after ${lift && lift[1].toFixed(0)} m, ${lift && lift[0].toFixed(0)} s; 90 s later: ${s.p[1].toFixed(0)} m, ${(s.ias * KT).toFixed(0)} kt ${s.crashed || ''}`);
    ck('take-off', lift && !s.crashed && s.p[1] > 100 && Math.abs(s.p[0]) < 30, [lift, s.crashed, s.p]); }

  // top speed
  { const h = P.kind === 'prop' ? 300 : 11000, v0 = P.kind === 'prop' ? 55 : P.kind === 'airliner' ? 240 : 420;
    const s = spawn(newState(P), P, 0, 0, 0, flat, h, v0, 1); s.gear = 0;
    run(s, fb ? 400 : 240, s => I({ throttle: 1, gear: 0, pitch: hold(s, h) }));
    console.log(`  top speed at ${h} m: ${(s.ias * KT).toFixed(0)} kt indicated, Mach ${s.mach.toFixed(2)}` + (R.mach ? `  (real Mach ${R.mach})` : R.top ? `  (real ${R.top} kt)` : ''));
    if (R.mach) ck('top mach', Math.abs(s.mach - R.mach) < 0.08 && Math.abs(s.p[1] - h) < 300, [s.mach, s.p[1]]);
    if (R.top) ck('top speed', Math.abs(s.ias * KT - R.top) < 10, s.ias * KT);
    if (fb) { const d = spawn(newState(P), P, 0, 0, 0, flat, h, 300, 0.85); d.gear = 0; run(d, 300, s => I({ throttle: 0.85, gear: 0, pitch: hold(s, h) })); console.log(`  without afterburner: Mach ${d.mach.toFixed(2)}`); } }

  // roll rate and g at a working speed
  { const v = P.kind === 'prop' ? 51 : P.kind === 'airliner' ? 128 : 230, s = spawn(newState(P), P, 0, 0, 0, flat, 2000, v, 0.7); s.gear = P.fixedGear ? 1 : 0;
    run(s, 2, () => I({ throttle: 0.7, gear: 0 })); const b0 = attitude(s).bank; let pmax = 0;
    run(s, 1.5, s => { pmax = Math.max(pmax, -s.w[2] / DEG); return I({ throttle: 0.7, gear: 0, roll: 1 }); });
    console.log(`  roll: ${pmax.toFixed(0)} deg/s at ${(v * KT).toFixed(0)} kt (target ${P.rollRate})`); ck('roll rate', Math.abs(pmax - P.rollRate) < P.rollRate * 0.25, pmax);
    const g = spawn(newState(P), P, 0, 0, 0, flat, 3000, v * 1.6, 1); g.gear = P.fixedGear ? 1 : 0; let gmax = 0, amax = 0;
    run(g, 4, s => { gmax = Math.max(gmax, s.g); amax = Math.max(amax, s.alpha / DEG); return I({ throttle: 1, gear: 0, pitch: 1 }); });
    console.log(`  full back stick at ${(v * 1.6 * KT).toFixed(0)} kt: ${gmax.toFixed(1)} g, wing angle ${amax.toFixed(0)} deg (limit ${P.gmax} g)`); ck('g', gmax > 1.5 && (!P.fbw || gmax < P.gmax * 1.12) && !g.crashed, gmax); }

  // hands off for two minutes
  { const v = P.vsClean0 * 1.6, s = spawn(newState(P), P, 0, 0, 0, flat, 1500, v, 0.5); s.gear = P.fixedGear ? 1 : 0;
    run(s, 6, s => I({ throttle: 0.5, gear: 0, roll: P.fbw ? cl((15 - attitude(s).bank) * DEG * 1.5 / P.pmax) : cl((15 - attitude(s).bank) * 0.05) })); run(s, 120, () => I({ throttle: 0.5, gear: 0 }));
    const a = attitude(s); console.log(`  hands off 2 min: ${s.p[1].toFixed(0)} m, ${(s.ias * KT).toFixed(0)} kt, bank ${a.bank.toFixed(0)}, pitch ${a.pitch.toFixed(0)}`); ck('hands off', !s.crashed && Math.abs(a.bank) < 50 && s.ias > P.vsClean0 * 0.9, [s.crashed, a]); }

  // 30 degree banked turn at approach speed: how wide
  { const v = P.vApp * 1.1, s = spawn(newState(P), P, 0, 0, 0, flat, 1500, v, 0.5); s.gear = P.fixedGear ? 1 : 0; let turned = 0, hp = 0, n = 0;
    run(s, 60, (s, t) => { const a = attitude(s); if (t > 15) { turned += ((a.heading - hp + 540) % 360) - 180; n++; } hp = a.heading;
      return I({ throttle: cl(0.5 + (v - s.ias) * 0.05, 0, 1), gear: 0, roll: P.fbw ? cl((30 - a.bank) * DEG * 1.5 / P.pmax) : cl((30 - a.bank) * 0.04), pitch: cl((1500 - s.p[1]) * 0.01 - s.v[1] * 0.05) }); });
    const rate = turned / (n * DT), rad = s.ias / (rate * DEG);
    console.log(`  30 deg bank turn at ${(s.ias * KT).toFixed(0)} kt: ${rate.toFixed(1)} deg/s, circle ${(rad * 2 / 1000).toFixed(1)} km wide`); ck('turn', !s.crashed && rate > 0.3 && Math.abs(s.p[1] - 1500) < 250, [rate, s.p[1], s.crashed]); }

  // landing: approach, flare, brakes
  { const v = P.vApp, s = spawn(newState(P), P, 0, 0, 0, flat, P.gearH + 25, v, 0.3, 1); s.v[1] = -3; let td = null;
    run(s, 120, (s, t) => { const agl = s.p[1] - P.gearH; if (!td && s.wheelsDown) td = [t, -s.p[2], s.ias * KT, s.v[1]];
      const want = agl > 8 ? -3 : -0.8; if (s.wheelsDown === 0) return I({ flaps: nf, spoilers: 2, throttle: cl(0.3 + (v - s.ias) * 0.04, 0, 1), pitch: dn(s, cl((want - s.v[1]) * 0.25, -0.4, 0.5)) }); return I({ flaps: nf, spoilers: 2, throttle: s.wheelsDown ? 0 : cl(0.3 + (v - s.ias) * 0.04, 0, 1), brake: s.wheelsDown >= 2 ? 1 : 0, pitch: s.wheelsDown ? -0.1 : cl((want - s.v[1]) * 0.25) }); });
    console.log(`  landing: touched down at ${td && td[2].toFixed(0)} kt, sinking ${td && (-td[3]).toFixed(1)} m/s; stopped ${td && (-s.p[2] - td[1]).toFixed(0)} m later ${s.crashed || ''}`);
    ck('landing', td && !s.crashed && Math.hypot(...s.v) < 0.5, [td, s.crashed, s.v]); }
}
console.log('\n' + ok, 'passed', bad, 'failed');

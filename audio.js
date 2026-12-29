// Real recordings (from the FlightGear aircraft), mixed live from what the plane is doing.
const clamp = (x, a, b) => (x < a ? a : x > b ? b : x), smooth = (a, b, x) => { const t = clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); };
const LOOPS = ['prop-idle', 'prop', 'horn', 'roll', 'wind', 'jet-idle', 'jet-roar', 'jet-deep', 'burner', 'in-jet', 'in-burner', 'in-whine', 'fan', 'fan-roar', 'gear', 'flaps', 'rumble', 'buffet', 'rain', 'rain-glass', 'grass', 'gyro', 'breath', 'outside', 'brake', 'vents', 'xwb', 'xwb-fan', 'b77-roar', 'b77-fan', 'b77-rev'], SHOTS = ['door-open', 'door-shut', 'win-open', 'win-shut', 'prop-start', 'prop-stop', 'touch-grass', 'lever', 'ap-off', 'uplock', 'detent', 'pullup', 'altitude', 'chime', 'bump', 'jet-start', 'jet-stop', 'step0', 'step1', 'step2', 'step3', 'step-grass0', 'step-grass1', 'thunder1', 'thunder2', 'thunder3', 'screech', 'touch', 'ignite', 'boom', 'crash', 'splash', 'lock', 'click'];
// what makes each engine sound like itself. roar, fan: how fast the recording runs. deep, air: how much of the low end and of the hiss. own: its own recording
// saw: the growl of a big fan whose tips run faster than sound, at high power only: [turns of the fan in a second, how loud]
const KIND = {
  b77w: { fan: 0.86, roar: 0.80, deep: 1.25, air: 1, saw: [40.5, 1], own: ['b77-fan', 'b77-roar'] }, a388: { fan: 1, roar: 1, deep: 1, air: 0.85, saw: [47, 0.30] }, a359: { fan: 1.04, roar: 0.96, deep: 0.9, air: 0.9, saw: [44.5, 0.45], own: ['xwb-fan', 'xwb'] },
  b2: { fan: 0.62, roar: 1.05, deep: 1.25, air: 0.8, saw: [38, 0.06] },
  f16: { jet: 1.10, deep: 0.80, roar: 1.05 }, f22: { jet: 0.93, deep: 1.25, roar: 1 }, f35: { jet: 0.82, deep: 1.45, roar: 0.95 }, c172: {},
};
export function makeAudio(loopLen) {
  let ctx = null, out = null, low = null, soft = null, on = true; const L = {}, S = {}; let VT = null, VB = null, vEnd = 0, inside_ = true;
  async function wake() {
    if (ctx) { if (ctx.state === 'suspended') ctx.resume(); return; }
    const AC = window.AudioContext || window.webkitAudioContext; if (!AC) return; ctx = new AC(); if (ctx.state === 'suspended') ctx.resume();
    out = ctx.createGain(); out.gain.value = on ? 0.8 : 0; const lim = ctx.createDynamicsCompressor(); lim.threshold.value = -12; lim.ratio.value = 6; low = ctx.createBiquadFilter(); low.type = 'lowpass'; low.frequency.value = 18000; low.connect(lim); soft = ctx.createGain(); lim.connect(soft); soft.connect(out); out.connect(ctx.destination);
    const get = async n => new Promise(async (ok, no) => { try { const b = await (await fetch('s/' + n + '.mp3')).arrayBuffer(); ctx.decodeAudioData(b, ok, no); } catch (e) { no(e); } });
    for (const n of LOOPS) get(n).then(b => { const s = ctx.createBufferSource(), g = ctx.createGain(); s.buffer = b; s.loop = true; s.loopStart = 0.15; s.loopEnd = 0.15 + loopLen[n]; g.gain.value = 0; s.connect(g); g.connect(low); s.start(0, 0.15); L[n] = { s, g }; }).catch(() => {});
    for (const n of SHOTS) get(n).then(b => { S[n] = b; }).catch(() => {});
    fetch('s/voice.json').then(r => r.json()).then(j => { VT = j; }).catch(() => {}); get('voice').then(b => { VB = b; }).catch(() => {});
  }
  for (const e of ['pointerdown', 'keydown', 'touchend']) addEventListener(e, wake, { passive: true });
  const loop = (n, vol, rate = 1) => { const l = L[n]; if (!l) return; const t = ctx.currentTime; l.g.gain.setTargetAtTime(vol, t, 0.08); l.s.playbackRate.setTargetAtTime(clamp(rate, 0.3, 3), t, 0.08); };
  function shot(n, vol = 1, rate = 1) { if (!ctx || !S[n]) return; const s = ctx.createBufferSource(), g = ctx.createGain(); s.buffer = S[n]; s.playbackRate.value = rate; g.gain.value = vol; s.connect(g); g.connect(low); s.start(); }
  const was = { down: 0, burn: 0, mach: 0, crash: null, gear: 1, flap: 0, t: 0 };
  // the growl: many overtones of the turning fan, no two equally loud, from two engines that never turn at quite the same speed
  let saw = null; function growl(f, vol, side) {
    if (!saw) { if (vol < 0.001) return; const re = new Float32Array(64), im = new Float32Array(64); for (let k = 2; k < 64; k++) { const h = Math.abs(Math.sin(k * 91.7 + 3.1) * 43758.5) % 1; im[k] = (0.25 + 0.75 * h * h) * Math.exp(-(((k - 17) / 17) ** 2)) ; } const w = ctx.createPeriodicWave(re, im), g = ctx.createGain(), b = ctx.createBiquadFilter(); b.type = 'lowpass'; b.frequency.value = 1700; g.gain.value = 0; saw = { g, o: [0, 1].map(() => { const o = ctx.createOscillator(); o.setPeriodicWave(w); o.connect(b); o.start(); return o; }), b }; b.connect(g); g.connect(low); }
    const t = ctx.currentTime; saw.g.gain.setTargetAtTime(vol, t, 0.15); if (vol > 0.0005) { saw.o[0].frequency.setTargetAtTime(f, t, 0.2); saw.o[1].frequency.setTargetAtTime(f * 1.0065, t, 0.2); saw.b.frequency.setTargetAtTime(side > 0 ? 900 : 1700, t, 0.2); }
  }
  // inside: sitting in the cockpit. side: -1 = camera ahead of the plane, 1 = behind it. dist = metres to the camera
  function update(s, P, inside, side, dist, dt, X) {
    if (!ctx || !low) return; const quiet = s.crashed ? 0 : 1, sp = s.ias, near = inside ? 1 : clamp(30 / Math.max(dist, 12), 0.15, 1.3) * (X.place === 3 ? 0.6 : 1), k = quiet * near, thr = Math.max(s.thr, (s.rev || 0) * 0.78); inside_ = inside; const K = KIND[P.id] || KIND.c172, cab = X.place === 2, room = X.place === 3; low.frequency.setTargetAtTime(cab ? 2700 : room ? 850 : inside ? 3800 : 17000, ctx.currentTime, 0.15); was.t += dt;
    const prop = P.kind === 'prop', air = P.kind === 'airliner', ft = P.kind === 'fighter', behind = 0.55 + 0.45 * (side * 0.5 + 0.5), ahead = 0.55 + 0.45 * (0.5 - side * 0.5);
    // the engine's own sound: gone when it is off, and it sinks away or winds up while it stops or starts
    const run = X.run ?? 1, E = run < 0.03 ? 0 : smooth(0.03, 0.75, run), W = 0.45 + 0.55 * run;
    loop('prop-idle', prop ? k * E * (1 - smooth(0.12, 0.45, thr)) * 0.46 : 0, (0.85 + thr * 0.7) * W); loop('prop', prop ? k * E * smooth(0.08, 0.4, thr) * (0.34 + 0.86 * thr) : 0, (0.62 + thr * 0.42 + sp * 0.0012) * W);
    const b = ft ? s.burner || 0 : 0;
    loop('jet-idle', ft && !inside ? k * E * 0.50 * ahead * (1 - 0.25 * thr) : 0, (0.92 + thr * 0.55) * W * K.jet || 1); loop('jet-roar', ft && !inside ? k * E * smooth(0.06, 0.9, thr) * behind * 0.95 * K.roar : 0, (0.75 + thr * 0.4) * W * K.jet || 1); loop('jet-deep', ft && !inside ? k * E * thr * thr * behind * 0.7 * K.deep : 0, (0.8 + thr * 0.35) * W * K.jet || 1); loop('burner', !inside ? k * E * smooth(0, 0.3, b) * behind * 1.15 : 0, (0.96 + 0.06 * b) * (K.jet ? 0.5 + K.jet * 0.5 : 1));
    loop('in-jet', ft && inside ? quiet * E * (0.26 + 0.52 * Math.pow(thr, 1.3)) : 0, (0.85 + thr * 0.35) * W * K.jet || 1); loop('in-whine', ft && inside ? quiet * E * 0.12 * (0.4 + thr) : 0, (0.7 + thr * 0.5) * W); loop('in-burner', inside ? quiet * E * smooth(0, 0.3, b) * 0.8 : 0);
    // airliners. In front of the engines you hear the fan, behind them the roar. In the cabin that depends on where you stand; up in the cockpit both are far away, and full power is still clearly heard
    { const fwd = cab ? X.fwd : inside ? 0.75 : -side, front = 0.5 + 0.5 * fwd, rear = 0.5 - 0.5 * fwd, fanV = air ? k * E * (cab ? 0.10 + 0.24 * front : inside ? 0.16 : 0.32 + 0.46 * front) * (0.42 + 0.58 * thr) : 0, roarV = air ? k * E * (cab ? 0.24 + 0.46 * rear : inside ? 0.40 : 0.50 + 0.55 * rear) * (0.12 + 0.88 * Math.pow(thr, 1.35)) : 0, own = K.own ? 1 : 0, is = n => (K.own && K.own.includes(n) ? 1 : 0), rv = air ? smooth(0.08, 0.7, s.rev || 0) : 0;
      loop('fan', fanV * (1 - own * 0.75), (0.55 + thr * 0.6) * W * (K.fan || 1)); loop('xwb-fan', fanV * is('xwb-fan') * 0.85, (0.62 + thr * 0.55) * W); loop('b77-fan', fanV * is('b77-fan') * 0.95, (0.58 + thr * 0.52) * W); loop('fan-roar', roarV * (1 - own * 0.7) * (0.7 + 0.3 * (K.deep || 1)), (0.7 + thr * 0.45) * W * (K.roar || 1)); loop('xwb', roarV * is('xwb') * 0.95, (0.72 + thr * 0.42) * W); loop('b77-roar', roarV * is('b77-roar') * 1.05, (0.70 + thr * 0.44) * W);
      // the doors in the engines open and throw the air forward: a harsh roar of its own
      loop('b77-rev', rv * k * E * (cab ? 0.42 : inside ? 0.30 : 0.75), (0.82 + 0.25 * thr) * (K.roar || 1) / (is('b77-roar') ? 0.8 : 1));
      const n1 = 0.22 + 0.80 * thr; growl(K.saw ? K.saw[0] * n1 : 40, air && K.saw ? k * E * K.saw[1] * smooth(0.66, 0.95, thr) * (cab ? 0.030 + 0.075 * front : inside ? 0.045 : 0.05 + 0.12 * front) : 0, -fwd); }
    loop('wind', quiet * (cab ? 0.42 : inside ? 0.55 : 0.28) * Math.pow(smooth(20, 250, sp), 1.25) * (1 + 0.5 * (s.spoil || 0) + (P.fixedGear ? 0 : 0.35 * s.gear)), 0.75 + sp / 420); const roll = Math.hypot(s.v[0], s.v[2]), dn = s.wheelsDown ? 1 : 0, nr = inside ? 1 : near; loop('grass', dn && !X.paved ? quiet * smooth(0.6, 22, roll) * 0.9 * nr : 0, 0.7 + roll / 60); loop('roll', s.wheelsDown && X.paved ? quiet * smooth(1, 55, Math.hypot(s.v[0], s.v[2])) * (0.42 + 0.3 * Math.min(1, X.deck ? X.deck.k : 1)) * (inside ? 1 : near) : 0, 0.6 + Math.hypot(s.v[0], s.v[2]) / 80);
    loop('horn', prop && s.stall !== undefined && !s.wheelsDown && s.alphaK > 0.86 ? quiet * 0.4 : 0); loop('buffet', !prop && s.stall > 0.1 && !s.wheelsDown ? quiet * 0.7 * smooth(0.1, 0.6, s.stall) : ft && s.g > 6.5 ? quiet * 0.35 * smooth(6.5, 9, s.g) : 0); loop('rumble', air && thr > 0.6 && run > 0.5 ? k * (inside ? 0.16 : 0.22) * smooth(0.6, 1, thr) * (K.deep || 1) : !s.wheelsDown && !prop ? quiet * 0.25 * (inside ? 1 : 0.4) * smooth(120, 330, sp) : 0, 0.9);
    const gm = !P.fixedGear && s.gear > 0.02 && s.gear < 0.98; loop('gear', gm ? quiet * (inside ? 0.7 : 0.4 * near) : 0); const fm = Math.abs(s.flap - was.flap) > 1e-5 && !P.autoFlap; was.flap = s.flap; loop('flaps', fm ? quiet * (inside ? 0.55 : 0.22 * near) : 0, prop ? 1 : 0.8);
    // small things: gyros and air vents, the pilot's own breath under g, brakes rubbing, birds and wind on a quiet field
    const live = X.run > 0.2 ? 1 : 0; loop('gyro', inside && X.power ? 0.10 : 0, prop ? 1 : 1.25); loop('vents', inside && !prop && X.power ? (cab ? 0.30 : 0.20) * (1 - 0.35 * thr) : 0, air ? 0.9 : 1.1); { const e = api.effort || 0; loop('breath', e > 0.08 ? 0.12 + 0.5 * e : inside && ft ? quiet * (0.10 + 0.45 * smooth(2, 7, s.g)) : 0, e > 0.08 ? 0.85 + 0.5 * e : 0.9 + 0.35 * smooth(2, 7, s.g)); } loop('brake', dn && X.brake ? quiet * nr * 0.55 * smooth(0.4, 5, roll) * (1 - smooth(30, 70, roll)) : 0, 0.75 + roll / 45);
    loop('outside', !inside && s.p[1] < 900 ? 0.5 * (1 - smooth(12, 60, sp)) * (1 - 0.75 * thr) * (1 - X.rain) : 0);
    for (const [k, o, c] of [['doorL', 'door-open', 'door-shut'], ['doorR', 'door-open', 'door-shut'], ['winL', 'win-open', 'win-shut'], ['winR', 'win-open', 'win-shut']]) { const v = X.sys[k] ? 1 : 0; if (was[k] !== undefined && was[k] !== v) shot(v ? o : c, 0.8 * nr); was[k] = v; }
    if (was.live !== undefined && was.live !== live) shot(prop ? (live ? 'prop-start' : 'prop-stop') : live ? 'jet-start' : 'jet-stop', 0.8 * nr); was.live = live;
    if (was.fl !== undefined && was.fl !== X.flaps) shot('lever', inside ? 0.6 : 0); was.fl = X.flaps; if (was.ap && !X.ap) shot('ap-off', inside ? 0.7 : 0.3); was.ap = X.ap; if (ft && inside && (was.want || 0) <= 0.86 && X.want > 0.86) shot('detent', 0.8); was.want = X.want;
    // the nose wheel coming down, and the joints in the runway under you
    if (s.on && s.on[0] && !was.nose && was.t > 1 && roll > 8) shot('bump', 0.5 * nr, air ? 0.8 : 1.1); was.nose = s.on ? s.on[0] : 0; was.go = (was.go || 0) + roll * dt; if (dn && X.paved && was.go > 23 + 9 * Math.sin(s.p[2])) { was.go = 0; const J = X.deck ? X.deck.joint : 1; if (roll > 6 && J > 0) shot('bump', 0.10 * J * nr * smooth(6, 40, roll), 1.3 + Math.random() * 0.3); }      // the joints between slabs of concrete; asphalt has none
    // voices: the airliners call their speeds, the fighters warn you about the ground
    if (inside && !s.crashed) { const agl = X.agl, vs = s.v[1]; if (ft && !dn && was.t > 2.6 && agl > 12 && vs < -25 && agl / -vs < 6) { was.t = 0.2; shot('pullup', 0.8); } else if (ft && !dn && was.t > 6 && agl < 120 && vs < -6 && s.gear < 0.1) { was.t = 1; shot('altitude', 0.7); } was.agl = agl; was.kt = X.kt; }
    // single sounds
    if (s.touch && s.touch > 0) { const h = clamp(s.touch / 2.5, 0.2, 1); shot('touch', h * (inside ? 1 : near), (air ? 0.7 : 1) * (inside ? 0.85 : 1));
      // The tyres chirp under the wings, and a closed cockpit keeps that out: there you feel and hear the thump. Two exceptions, both in the small
      // plane with its thin walls: a window or door is open, or the landing is really hard
      const open = prop && inside && X.sys && (X.sys.winL || X.sys.winR || X.sys.doorL || X.sys.doorR), hear = !inside ? near : open ? 0.7 : prop && s.touch > 2.4 ? 0.12 : 0;
      if (Math.hypot(s.v[0], s.v[2]) > 18) { if (!X.paved) shot('touch-grass', (0.25 + 0.5 * h) * (inside ? 0.6 : near), 0.9 + Math.random() * 0.25); else if (hear) shot('screech', (0.25 + 0.5 * h) * hear, 0.9 + Math.random() * 0.25); } s.touch = 0; }
    if (b > 0.05 && was.burn <= 0.05) shot('ignite', inside ? 0.5 : near); was.burn = b; if (s.mach > 1.0 && was.mach <= 1.0 && was.t > 5) { shot('boom', inside ? 0.35 : 0.8); was.t = 0; } was.mach = s.mach;
    if (s.crashed && !was.crash) shot(/water/.test(s.crashed) ? 'splash' : 'crash', 1); was.crash = s.crashed; const gs = s.gear > 0.98 ? 1 : s.gear < 0.02 ? 0 : 0.5; if (gs !== was.gear) { if (!P.fixedGear) shot(gs === 0.5 ? 'uplock' : 'lock', inside ? 0.8 : 0.4 * near); was.gear = gs; }
  }
  // one word of the cockpit voice; words wait for each other
  function voice(n) { if (!ctx || !VB || !VT || !VT[n]) return; const t0 = Math.max(ctx.currentTime, vEnd); if (t0 - ctx.currentTime > 1.6) return; const [a, d] = VT[n], s = ctx.createBufferSource(), g = ctx.createGain(); s.buffer = VB; g.gain.value = inside_ ? 1 : 0.55; s.connect(g); g.connect(out); s.start(t0, a, d); vEnd = t0 + d + 0.05; }
  const weather = (k, inside) => { if (!ctx || !low) return; const b = api.shower ? 0.8 : 0; loop('rain', Math.max(k, b) * (inside ? 0.35 : 0.8)); loop('rain-glass', inside ? Math.max(k, b) * 0.75 : 0); };
  const api = { effort: 0, shower: 0, shot, voice, weather, update, wake,
    // everything but the voices gets quieter while somebody talks
    duck(v) { if (soft) soft.gain.setTargetAtTime(v ? 0.42 : 1, ctx.currentTime, 0.12); }, set(v) { on = v; if (out) out.gain.setTargetAtTime(v ? 0.8 : 0, ctx.currentTime, 0.05); }, get on() { return on; }, get ready() { return Object.keys(L).length; }, get ctx() { return ctx; }, get bus() { return out; } }; return api;
}

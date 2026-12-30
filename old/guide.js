// Your co-pilot. It tells you what comes next, step by step, and it notices a wrong switch. It never stops you from doing anything:
// it says what will happen and lists the steps that put it right. Each step ticks itself off when it is done.
const clamp = (x, a, b) => (x < a ? a : x > b ? b : x);

// k: what the plane is doing right now (see look() in game.js). A step is [text, is it done?, what to press].
// What to press: b = the button beside the picture, r = the switch in the cockpit, c = the lever in the cockpit
const FLAP = { b: 'bFlap', c: 'flaps' }, GEAR = { b: 'bGear', c: 'gear' }, BRAKE = { b: 'bPark', c: 'brake' }, POWER = { b: 'stL', c: 'thr' }, STICK = { b: 'stR' }, ENG = { b: 'bEng', r: ['start', 'mags', 'cutL'] }, SPOIL = { b: 'bSpoil', c: 'spoil' }, AP = { b: 'bAP', r: ['ap'] }, REV = { b: 'bRev' }, PED = { b: 'bPed' }, PUSH = { b: 'bPush' }, TRIM = { b: 'bTrim', c: 'trim' };
const kt = v => Math.round(v / 5) * 5 + ' kt';

// ---------- mistakes ----------
// [name, when it counts as one, title, what happens because of it, the steps, how long it must last before it is worth saying]
export function mistakes(k) {
  const P = k.P, L = [], add = (id, on, title, why, steps, wait = 0) => L.push({ id, on, title, why, steps, wait }), air = !k.ground, jets = k.kind !== 'prop', two = P.engines > 1;
  const out = k.sys.wantRun() < 0.99, dead = k.run < 0.6 && out;
  // ---- engines ----
  if (jets) {
    const both = k.sys.cutL && (two ? k.sys.cutR : 1);
    add('fuel', out && (air || k.kt > 30), both ? (two ? 'You cut the fuel to the engines' : 'You cut the fuel to the engine') : 'You cut the fuel to the ' + (k.sys.cutL ? 'left' : 'right') + ' engine' + (P.engines > 2 ? 's' : ''),
      both ? 'With no engine the plane glides down. You have time: about ' + Math.max(1, Math.round(k.agl / 1800)) + ' min.' : 'The plane flies on, but it pulls to one side.',
      [[`Keep ${kt(k.vapp * 1.25)} or more: nose a little down`, k.kt > k.vapp * 1.12 || k.ground || k.run > 0.95, STICK], ...(k.was.cutL ? [[two ? 'Left fuel lever back to RUN' : 'Fuel lever back to RUN', !k.sys.cutL, { b: 'bEng', r: ['cutL'] }]] : []), ...(two && k.was.cutR ? [['Right fuel lever back to RUN', !k.sys.cutR, { b: 'bEng', r: ['cutR'] }]] : []), ['Wait until the engine is up to speed again', k.run > 0.95, null], ['Power up and climb back', k.run > 0.95 && k.thr > 0.4, POWER]]);
  } else add('spark', out && (air || k.kt > 25), k.sys.mags < 1 ? 'You turned the ignition off' : 'You cut the mixture', 'The engine stops without a spark or fuel. The plane glides well at 65 kt.',
    [['Keep 65 kt: nose a little down', k.kt > 58 || k.ground || k.run > 0.95, STICK], ...(k.was.mags ? [['Turn the key back to BOTH', k.sys.mags > 2, { b: 'bEng', r: ['mags', 'start'] }]] : []), ...(k.was.mix ? [['Push the red mixture knob all the way in', k.sys.mixture > 0.8, { b: 'bEng', r: ['mixture'] }]] : []), ['Wait until the engine runs again', k.run > 0.95, null]]);
  // ---- electricity ----
  const dark = !k.power; add('dark', dark || !k.sys.avionics, dark ? 'The electricity is off' : 'The avionics are off', dark ? 'Screens, radios and lights are dead. The plane still flies: use the horizon outside.' : 'The screens and radios are dark.',
    [...(k.was.bat ? [['Battery ON', !!k.sys.battery, { r: ['battery'] }]] : []), ...(k.was.gen ? [['Generator ON', !!k.sys.gen, { r: ['gen'] }]] : []), ...(k.was.avi ? [['Avionics ON', !!k.sys.avionics, { r: ['avionics'] }]] : [])]);
  // ---- the take-off run ----
  const rolling = k.ground && k.thr > 0.5 && k.runs;
  add('brake', rolling && k.brake && k.kt < 40, 'The parking brake is still on', 'The plane cannot roll freely, and the brakes get very hot.', [['Tap Park brake to let it go', !k.brake, BRAKE]], 0.8);
  add('noflaps', rolling && k.kind === 'airliner' && k.kt > 15 && k.kt < k.vr - 15 && (k.flaps < Math.min(2, P.takeoffFlap) || k.flaps > P.takeoffFlap + 2), k.flaps < 2 ? 'Flaps are not set for take-off' : 'Too much flap for take-off', k.flaps < 2 ? 'The wing makes too little lift. You would need far more runway.' : 'The flaps hold you back. You would lift off late and climb badly.', [['Power to idle', k.thr < 0.2 || k.flapsOkTo, POWER], [`Tap Flaps, then ${P.flaps[P.takeoffFlap][0]}`, k.flapsOkTo, FLAP], ['Roll back to the start if there is little runway left, then full power', k.flapsOkTo && k.thr > 0.5, POWER]]);
  add('spoilto', rolling && k.spoilers === 1, 'The speed brake is out', 'It spoils the lift just when you need it.', [['Tap Spoilers, then Off', k.spoilers !== 1, SPOIL]], 0.5);
  // ---- in the air ----
  const slow = !P.autoFlap && air && k.agl > 25 && k.kt < k.vmin * 1.08 && k.flaps < P.flaps.length - 1 && k.wasFlaps > k.flaps;
  add('flapsup', slow, 'The flaps came up too early', `At ${k.kt} kt this wing needs flaps. Without them the plane can stall.`, [[`Flaps back to ${P.flaps[Math.min(P.flaps.length - 1, Math.max(k.flaps + 1, k.wasFlaps))][0]}`, k.flaps >= Math.min(P.flaps.length - 1, k.wasFlaps) || k.kt > k.vclean, FLAP], ['Power up, nose level', k.thr > 0.7 || k.kt > k.vclean, POWER], [`Wait for ${kt(k.vclean)}, then bring them in one step at a time`, k.kt > k.vclean, null]]);
  add('flapsfast', air && !P.autoFlap && k.flaps > 0 && k.kt > k.vfe + 8, 'Too fast for the flaps', `Flaps ${P.flaps[k.flaps][0].toLowerCase()} is meant for less than ${kt(k.vfe)}. On a real plane they would bend.`, [[`Slow down below ${kt(k.vfe)}, or bring the flaps in a step`, k.kt < k.vfe + 3, k.climbing ? FLAP : POWER]], 1);
  add('gearfast', air && !P.fixedGear && k.gearDown && k.kt > k.vlo + 8, 'Too fast with the wheels down', `The wheel doors are made for less than ${kt(k.vlo)}.`, [[k.climbing ? 'Tap Gear to bring the wheels up' : `Slow down below ${kt(k.vlo)}`, k.kt < k.vlo + 3 || !k.gearDown, k.climbing ? GEAR : POWER]], 1.5);
  add('gearlow', air && !P.fixedGear && !k.gearDown && k.agl < 900 && k.vs < -250 && k.kt < k.vapp * 1.35 && !k.climbing, 'The wheels are still up', 'You are low and coming down, but the wheels are not out.', [['Tap Gear', k.gearDown, GEAR], ['Wait until it says down', k.gear > 0.95, GEAR], ['Not down below 200 ft? Full power and climb away', k.gear > 0.95 || k.vs > 200, POWER]], 1);
  add('brakeair', air && k.agl > 30 && k.brake, 'The parking brake is on', 'You would touch down with locked wheels and burst the tyres.', [['Tap Park brake to let it go', !k.brake, BRAKE]]);
  add('spoilpower', air && k.spoilers === 1 && k.thr > 0.62 && !k.ap.on, 'Speed brake out and power up', 'They fight each other. You burn fuel and climb badly.', [['Tap Spoilers, then Off', k.spoilers !== 1, SPOIL]], 2.5);
  add('door', !!(k.sys.doorL || k.sys.doorR) && (air || k.kt > 25), 'A door is open', 'It flaps in the wind and makes the plane fly crooked.', [...(k.was.dL ? [['Close the left door', !k.sys.doorL, { r: ['doorL'] }]] : []), ...(k.was.dR ? [['Close the right door', !k.sys.doorR, { r: ['doorR'] }]] : [])]);
  add('trim', air && !P.fbw && Math.abs(k.trim) > 0.62, 'The trim is far off centre', k.trim > 0 ? 'The nose wants to go up all the time.' : 'The nose wants to go down all the time.', [['Tap Trim, then Centre', Math.abs(k.trim) < 0.4, TRIM]], 1);
  add('mach', air && k.kind === 'airliner' && !P.machMax && k.mach > 0.9, 'Too fast for this plane', 'Above Mach 0.89 the air on the wing breaks away and the plane shakes.', [['Power back', k.thr < 0.4 || k.mach < 0.87, POWER], ['Nose level', k.vs > -1500 || k.mach < 0.87, STICK], ['Wait for less than Mach 0.87', k.mach < 0.87, null]], 1);
  add('stall', air && k.stall, 'The plane is stalling', 'The wing has lost its lift because the nose is too high for this speed.', [['Push the nose down', !k.stall, STICK], ['Full power', k.thr > 0.85 || k.kt > k.vmin * 1.15, POWER], ['Wings level, then climb gently', !k.stall && k.kt > k.vmin * 1.12 && Math.abs(k.bank) < 15, STICK]], 0.3);
  add('fastin', air && k.final && k.gearDown && k.agl < 700 && k.kt > k.vapp * 1.3 && !k.climbing, 'Too fast to land', `Aim for ${kt(k.vapp)}. At ${k.kt} kt you would float along the runway or bounce.`, [['Power to idle', k.thr < 0.12 || k.kt < k.vapp * 1.15, POWER], ...(P.autoFlap ? [] : [['Flaps full', k.flaps >= P.flaps.length - 1 || k.kt < k.vapp * 1.15, FLAP]]), [`Wait for ${kt(k.vapp * 1.08)}. Still fast below 300 ft? Full power and go round`, k.kt < k.vapp * 1.15, null]], 1.5);
  add('grass', k.ground && !k.paved && k.kt > 18 && k.kt < 200 && k.kind !== 'prop' && !k.wreck, 'You are on the grass', 'Heavy wheels sink in here and stones get into the engines.', [['Power to idle', k.thr < 0.15, POWER], ['Slow down', k.kt < 15 || k.paved, PED], ['Steer back to the hard surface', k.paved, POWER]], 0.7);
  return L;
}

// ---------- what comes next ----------
export function flow(k) {
  const P = k.P, S = [], jets = k.kind !== 'prop', many = P.engines > 1, fl = i => P.flaps[clamp(i, 0, P.flaps.length - 1)][0], to = k.dest, line = (t, ok, what) => S.push([t, ok, what]), last = P.flaps.length - 1; let name = '';
  if (k.wreck) return null;
  // the two that are made to be fast: how to get there
  const fast = () => {
    if (P.id === 'conc') { if (k.mach < 0.93) { line('Climb to 28,000 ft. Below Mach 0.95 the burners stay off', k.alt > 27000, STICK); line('Then full power: the reheat pushes you through Mach 1', false, POWER); } else if (k.mach < 1.68) { line('Full power, keep climbing gently', k.thr > 0.93, POWER); line('At Mach 1.7: power back to 88 percent, reheat off', false, POWER); } else { line('Reheat off: power 88 percent', k.thr < 0.9, POWER); line('Drift up to 55,000 ft. It holds Mach 2 by itself', k.alt > 50000, STICK); } }
    else if (P.id === 'sr71') { if (k.alt < 30000 && k.mach < 1.2) { line('Climb to 30,000 ft, power below the burners', k.alt > 29000, STICK); line('Then full power, nose down a little until Mach 1.2', false, POWER); } else if (k.mach < 2.9) { line('Full power. Climb so that the speed stays near 450 kt', k.thr > 0.9, POWER); line('Mach 3 comes above 70,000 ft', false, STICK); } else { line('Mach 3. Fly gently: rough flying can throw an engine out (unstart)', false, STICK); line('Turn round early: a turn takes 150 km', false, null); } }
  };
  if (k.phase === 'park') {
    name = 'Ready to go'; if (k.nosein) line('Push back: the tug moves you off the stand', k.pushed, PUSH); line(many ? 'Start the engines' : 'Start the engine', k.runs, ENG); if (!P.autoFlap && P.takeoffFlap) line(`Flaps ${fl(P.takeoffFlap)} for take-off`, k.flapsOkTo, FLAP); line('Park brake off', !k.brake && !k.tug, BRAKE); line(`A little power. Follow the green line to runway ${k.rw || ''}`, false, POWER);
  } else if (k.phase === 'taxi') {
    name = 'Taxi'; if (!k.runs) line(many ? 'Start the engines' : 'Start the engine', false, ENG); if (k.brake && !k.after) line('Park brake off', false, BRAKE); if (k.after) { if (!P.autoFlap) line('Flaps up', !k.flaps, FLAP); line(k.toStand ? 'Follow the green line to your stand. About 20 kt' : 'Leave the runway and park', false, POWER); } else { if (!P.autoFlap && P.takeoffFlap) line(`Flaps ${fl(P.takeoffFlap)} for take-off`, k.flapsOkTo, FLAP); line(k.gk > 32 ? 'Slower: 20 kt is enough here' : `Green line to runway ${k.rw || ''}. Steer with the left stick, about 20 kt`, false, POWER); }
  } else if (k.phase === 'stop') { name = 'Parked'; line('Park brake on', !!k.brake, BRAKE); line(many ? 'Engines off' : 'Engine off', !k.runs, ENG); }
  else if (k.phase === 'line') { name = `Runway ${k.rw || ''}`; if (!k.runs) line(many ? 'Start the engines' : 'Start the engine', false, ENG); if (!P.autoFlap && P.takeoffFlap) line(`Flaps ${fl(P.takeoffFlap)}`, k.flapsOkTo, FLAP); if (Math.abs(k.off) > 8) line('Line up with the white middle line', false, POWER); line('Park brake off', !k.brake, BRAKE); line('Full power', k.thr > 0.85, POWER); line(`At ${kt(k.vr)} pull the right stick down gently`, false, STICK); }
  else if (k.phase === 'roll') { name = 'Take-off'; line('Full power', k.thr > 0.85, POWER); line(k.kt < k.vr ? `Keep to the middle. Lift off at ${kt(k.vr)}` : 'Now pull the right stick down gently', false, STICK); }
  else if (k.phase === 'climb') { name = 'Climb'; if (!P.fixedGear) line('Tap Gear: wheels up', !k.gearDown, GEAR); if (!P.autoFlap && P.takeoffFlap) line(k.kt < k.vclean ? `Flaps up in steps, from ${kt(k.vclean * 0.88)}` : 'Flaps up', !k.flaps, FLAP); line('Autopilot on, if you like', k.ap.on, AP); if (P.machMax) fast(); if (k.ap.on || to) line(to ? `Tap NAV to fly to ${to}` : 'Choose where to go: tap To', k.ap.nav || k.ap.loc === 'on', AP); }
  else if (k.phase === 'cruise') { name = to ? 'On the way to ' + to : 'In the air'; if (P.machMax && !k.ap.on) { if (!P.fixedGear) line('Wheels up', !k.gearDown, GEAR); fast(); return { name: k.mach > 1 ? 'Supersonic' : name, S }; } if (!to) { return { name, S: [['Fly where you like. Tap Autopilot, then To, to choose an airport', false, AP]] }; } if (!P.fixedGear) line('Wheels up', !k.gearDown, GEAR); if (!P.autoFlap) line('Flaps up', !k.flaps, FLAP); line('NAV: the autopilot follows the route', k.ap.nav || k.ap.loc === 'on' || !k.ap.on, AP); line('VNAV: it also looks after height and speed', k.ap.vnav || !k.ap.on, AP); line(`${k.km} km to go`, false, null); }
  else if (k.phase === 'approach') {
    name = `Approach, runway ${k.land || ''}`; const mid = Math.max(1, Math.round(last * 0.35)), big = k.kind === 'airliner'; if (k.ap.on) line('APP: it catches the runway beams', !!k.ap.app, AP); line(`Slow down below ${kt(big ? 210 : k.vapp * 1.45)}`, k.kt < (big ? 218 : k.vapp * 1.55), POWER); if (!P.autoFlap && last > 1) line(`Flaps ${fl(mid)}`, k.flaps >= mid, FLAP); if (k.left > (big ? 16500 : k.kind === 'prop' ? 5200 : 14000)) { line(`${Math.round(k.left / 1000)} km to the runway`, false, null); return { name, S }; }
    if (!P.fixedGear) line('Tap Gear: wheels down', k.gearDown, GEAR); if (P.spoilers) line('Arm the spoilers', k.spoilers === 2, SPOIL); if (!P.autoFlap) line(`Flaps ${fl(last)}`.toLowerCase().replace('flaps', 'Flaps'), k.flaps >= last, FLAP); line(k.ap.gs === 'on' ? 'It follows the glide path down' : k.gs > 0.7 ? 'You are high: less power' : k.gs < -0.7 ? 'You are low: a little more power' : `Fly to the start of the runway at ${kt(k.vapp)}`, false, STICK);
  } else if (k.phase === 'flare') { name = 'Landing'; line(k.ap.gs === 'on' && k.kind === 'airliner' ? 'Hands off: the autopilot lands. Then brake' : 'Power to idle, then raise the nose a little and wait', false, STICK); }
  else if (k.phase === 'landed') { name = 'On the runway'; if (P.reverse) line('Reverse', k.rev > 0 || k.kt < 70, REV); if (P.chute) line('Chute, to stop short', k.chute > 0 || k.kt < 60, REV); line('Hold Brake until you are slow', k.kt < 35, PED); if (P.reverse) line('Reverse off below 60 kt', !k.rev && k.kt < 70, REV); line('Leave the runway at the next taxiway', false, POWER); }
  return { name, S };
}

// ---------- the card ----------
// point(what): show the pilot where a switch is
export function makeGuide({ box, point, on = true }) {
  const since = {}, shut = {}; let card = null, T = 0, open = false, key = '', done = 0; const el = (tag, text, cls) => { const e = document.createElement(tag); if (text) e.textContent = text; if (cls) e.className = cls; return e; };
  const api = { on, reset() { card = null; for (const o of [since, shut]) for (const k in o) delete o[k]; key = ''; }, get card() { return card && card.id; }, list: () => [...box.querySelectorAll('button.st')].map(b => [b.textContent, b.classList.contains('ok')]), update, toggle(v) { api.on = v; key = ''; if (!v) paint(null); } };
  function paint(v) {
    const now = v ? JSON.stringify(v) : ''; if (now === key) return; key = now; box.textContent = ''; box.className = v ? (v.bad ? 'on bad' : 'on' + (v.open ? ' open' : '')) : ''; if (!v) return;
    const head = el('div', '', 'hd'), h = el('b', v.title); head.append(h); if (v.count) head.append(el('span', v.count)); const x = el('button', v.bad ? 'Close' : v.open ? 'Less' : 'All steps', 'x'); x.onclick = () => { if (v.bad) { shut[v.id] = true; card = null; } else open = !open; key = ''; paint(null); }; if (v.bad || v.more) head.append(x); box.append(head); if (v.why) box.append(el('p', v.why));
    v.steps.forEach(([t, ok, what], i) => { const b = el('button', t, 'st' + (ok ? ' ok' : i === v.next ? ' now' : '')); b.disabled = !what || ok; b.onclick = () => point(what); box.append(b); });
  }
  // called ten times a second
  function update(k, dt) {
    T += dt; const M = mistakes(k); for (const m of M) { if (m.on) since[m.id] ??= T; else { delete since[m.id]; if (!card || card.id !== m.id) delete shut[m.id]; } }
    // the first mistake stays on the card until every step is ticked, even if the danger itself has passed
    // on the ground, what went wrong in the air no longer matters, and the other way round
    if (card && (/^(brake|noflaps|spoilto|grass)$/.test(card.id) ? !k.ground : /^(fuel|spark)$/.test(card.id) ? k.ground && k.kt < 10 : /^(flaps|gear|spoilpower|brakeair|trim|mach|stall|fastin)/.test(card.id) && k.ground)) { card = null; done = 0; }
    if (card) { const m = M.find(q => q.id === card.id); if (!m) card = null; else { const ok = m.steps.every(q => q[1]); if (ok) { done = done || T; if (T - done > 1.6) { card = null; done = 0; k.settled(m.id); } } else done = 0; if (card) { if (m.on) { card.title = m.title; card.why = m.why; } card.steps = m.steps; } } }
    if (!card || (card.id !== 'stall' && since.stall !== undefined && !shut.stall)) { const m = M.filter(q => q.on && !shut[q.id] && T - since[q.id] >= q.wait && q.steps.length)[0], st = M.find(q => q.id === 'stall' && q.on && !shut.stall); const n = st || m; if (n && (!card || card.id !== n.id)) { card = { id: n.id, title: n.title, why: n.why, steps: n.steps }; done = 0; k.noticed(n); } }
    if (card) { const n = card.steps.findIndex(q => !q[1]); paint({ bad: true, id: card.id, title: n < 0 ? 'Fixed' : card.title, why: n < 0 ? '' : card.why, steps: card.steps, next: n }); return; }
    if (!api.on) { paint(null); return; } const f = flow(k); if (!f || !f.S.length) { paint(null); return; }
    const n = f.S.findIndex(q => !q[1]), i = n < 0 ? f.S.length - 1 : n; paint({ title: f.name, count: f.S.length > 1 ? `${Math.min(i + 1, f.S.length)} of ${f.S.length}` : '', more: f.S.length > 1, open, steps: open ? f.S : [f.S[i]], next: open ? i : 0 });
  }
  return api;
}

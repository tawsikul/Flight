// What the switches do: power, lights, engines and the autopilot. The cockpit shows it, the plane obeys it.
const clamp = (x, a, b) => (x < a ? a : x > b ? b : x), smooth = (a, b, x) => { const t = clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); };
// first match wins: [what it is, what to look for in the switch's own name]
const WHAT = [
  ['breaker', /circuit-breakers|xfr|jettison|oxy|hydraul|bleed|contact\/engine|cdu\/display|_Cover|obogs/i],
  ['winL', /Open\/Close Left Window/i], ['winR', /Open\/Close Right Window/i], ['doorL', /(Open|Close|Open\/Close) Left Door/i], ['doorR', /(Open|Close|Open\/Close) Right Door/i],
  ['land', /landing-?light|lighting\/ldg/i], ['taxi', /taxi-?light|RwayLight|lighting\/taxi/i], ['strobe', /strobe/i], ['beacon', /beacon|anti-collision/i], ['logo', /logo/i], ['nav', /nav-lights|lighting\/nav$|wing-tail|extknob/i],
  ['dome', /dome-white-norm|dome-?intenc|flood-norm|flood-inst|console-flood|dome-white$/i], ['panel', /instruments-norm|instpnl|pri-inst-pnl|panel-flood|master-bright|console-primary|consoleknob|overhead-intenc|integ/i],
  ['avionics', /master-avionics|power-ufc|power-mmc/i], ['battery', /master-bat|battery-switch|battswitch|ess_bat|elec.*main-pwr/i], ['gen', /master-alt|gen-switch|\/gen1|\/gen2/i],
  ['cutL', /engine(\[0\])?\/cutoff|cutoff-release/i], ['cutR', /engine\[[123]\]\/cutoff/i], ['mixture', /engine\/mixture/i], ['mags', /magnetos/i], ['start', /ign-start|autostart|StartIgnition|jfs-start|apustart/i],
  ['apNav', /^LNAV Switch/i], ['apVnav', /^VNAV Switch/i], ['apLoc', /^(LOC Switch|Loc$)/i], ['apApp', /^APP Switch/i],
  ['ap', /ap[12]-master|\bAP btn|afds\/inputs\/AP$|Autopilot Arm|ap-engage|autopilot\/.*engage/i], ['apOff', /AP-disengage|trim-ap-disc/i],
  ['apHdg', /lat-ctrl|HDG (sel|Switch|Mode)|HDGHOLD|hdg-trk/i], ['apHdgOff', /HDGCANCLE/i], ['apAlt', /ALT (Switch|knob)|\|Alt sel|^Alt$|alt-sel-mode|ALTHOLD|ALT Mode/i], ['apAltOff', /ALTCANCLE/i], ['apSpd', /a-thrust|spd-ctrl|SPD Switch|A\/T|autothrottle/i], ['apVs', /ver-sub|VS Switch|Vs sel/i],
  ['tHdg', /heading-bug-deg/i], ['tAlt', /target-altitude|alt-knob/i], ['tSpd', /target-speed-kt/i], ['tVs', /vertical-speed-fpm|vertical-speed-select/i], ['range', /range-nm|efis.*range/i], ['park', /brake-parking|parking/i],
];
// how high each plane's autopilot may be sent, in feet: a little more than the plane ever flew
export const topOf = P => ({ sr71: 90000, conc: 60000, f22: 65000, mig29: 60000, su35: 60000, f16: 55000, b2: 50000, f35: 50000 }[P.id] || 45000);
// four: a plane with four engines, where the second lever belongs to the left wing
export const role = (w, four) => { const t = (w.prop || '') + '|' + w.label; if (four && /engine\[1\]\/cutoff/i.test(t)) return 'cutL'; for (const [k, r] of WHAT) if (r.test(w.label) && /^\^/.test(r.source) || r.test(t)) return k === 'breaker' ? null : k; return null; };

export function makeSystems({ s, inp, set, plane, att, KT, FT }) {
  const L = { nav: 1, beacon: 1, strobe: 1, land: 0, taxi: 0, logo: 1 }, sys = { L, battery: 1, gen: 1, avionics: 1, dome: 0, flood: 0.35, panel: 0.6, mixture: 1, mags: 3, cutL: 0, cutR: 0, winL: 0, winR: 0, doorL: 0, doorR: 0, range: 0, run: 1, ap: { on: false, hdg: true, alt: true, spd: true, vs: false, nav: false, vnav: false, loc: false, app: false, gs: false, tHdg: 0, tAlt: 3000, tSpd: 200, tVs: 0, mine: {} } };
  const ap = sys.ap, on = v => (v ? 'on' : 'off');
  const grab = () => { const a = att(), m = ap.mine; if (!m.tHdg) ap.tHdg = Math.round(a.heading) % 360; if (!m.tAlt) ap.tAlt = Math.max(500, Math.round(s.p[1] * FT / 100) * 100); if (!m.tSpd) ap.tSpd = Math.round(s.ias * KT / 5) * 5; ap.mine = {}; };
  const free = () => { ap.nav = false; if (ap.loc === 'on') ap.loc = ap.app = ap.gs = false; };      // you steer by heading again
  sys.engage = v => { if (v && s.wheelsDown) return 'Autopilot works once you are flying'; ap.on = !!v; if (v) { grab(); if (!ap.hdg && !ap.nav && !ap.loc) ap.hdg = true; if (!ap.vs) ap.alt = true; ap.spd = true; } else { ap.nav = ap.vnav = ap.loc = ap.app = ap.gs = false; ap.vs = false; } return 'Autopilot ' + on(v); };
  sys.press = null;      // NAV, VNAV, LOC and APP belong to nav.js
  // engines: they need fuel, and a spark or a start
  sys.dry = 0; sys.wantRun = () => { if (sys.dry) return 0; const prop = plane().kind === 'prop'; return prop ? (sys.mags > 0 && sys.mixture > 0.12 ? 1 : 0) : (sys.cutL ? 0 : 1) * (plane().engines > 1 ? 0.5 : 1) + (plane().engines > 1 ? (sys.cutR ? 0 : 0.5) : 0); };
  // value now -> the switch in the cockpit shows it
  sys.read = k => { if (k in L) return L[k]; if (k === 'park') return inp.brake; if (k === 'cutL' || k === 'cutR') return sys[k]; if (k === 'ap') return ap.on ? 1 : 0; if (k === 'apHdg') return ap.hdg ? 1 : 0; if (k === 'apNav') return ap.nav ? 1 : 0; if (k === 'apVnav') return ap.vnav ? 1 : 0; if (k === 'apLoc') return ap.loc && !ap.app ? 1 : 0; if (k === 'apApp') return ap.app ? 1 : 0; if (k === 'apAlt') return ap.alt ? 1 : 0; if (k === 'apSpd') return ap.spd ? 1 : 0; if (k === 'tHdg') return ap.tHdg; if (k === 'tAlt') return ap.tAlt; if (k === 'tSpd') return ap.tSpd; if (k === 'tVs') return ap.tVs; return typeof sys[k] === 'number' ? sys[k] : null; };
  // a switch was moved: v is its new value, dir which way a knob was turned. gives back what to tell the pilot
  // keep: hold the target that is set already, not what the plane is doing now
  sys.write = (k, v, w, dir, keep) => {
    const b = v > 0.5 ? 1 : 0, T4 = { apHdg: ['tHdg', 'Heading hold on'], apAlt: ['tAlt', 'Altitude hold on'], apSpd: ['tSpd', 'Speed hold on'], apVs: ['tVs', 'Climb rate hold on'] }[k];
    if (T4 && !ap.on) { if (keep) ap.mine[T4[0]] = true; else delete ap.mine[T4[0]]; const r = sys.engage(true); if (!ap.on) return r; if (k === 'apVs') { ap.vs = true; if (!keep) ap.tVs = Math.round(s.v[1] * FT * 60 / 100) * 100; } return T4[1]; }
    switch (k) {
      case 'nav': case 'beacon': case 'strobe': case 'land': case 'taxi': case 'logo': L[k] = b; return { nav: 'Navigation lights ', beacon: 'Beacon ', strobe: 'Strobe lights ', land: 'Landing lights ', taxi: 'Taxi lights ', logo: 'Tail lights ' }[k] + on(b);
      case 'dome': case 'panel': sys[k] = clamp((v - (w.lo || 0)) / ((w.hi || 1) - (w.lo || 0)), 0, 1); return (k === 'dome' ? 'Cabin light ' : 'Panel light ') + Math.round(sys[k] * 100) + '%';
      case 'battery': sys.battery = b; return 'Battery ' + on(b) + (b || sys.gen && sys.run > 0.5 ? '' : ': screens and lights go dark'); case 'gen': sys.gen = b; return 'Generator ' + on(b); case 'avionics': sys.avionics = b; return 'Avionics ' + on(b);
      case 'mixture': sys.mixture = v; return v < 0.12 ? 'Mixture cut: the engine stops' : 'Mixture ' + Math.round(v * 100) + '%';
      case 'mags': sys.mags = Math.round(v); return ['Ignition off: the engine stops', 'Ignition right', 'Ignition left', 'Ignition both'][sys.mags] || 'Ignition both';
      case 'cutL': case 'cutR': sys[k] = b; return (plane().engines > 1 ? (k === 'cutL' ? 'Left engine ' : 'Right engine ') : 'Engine ') + (b ? 'fuel cut' : 'fuel on');
      case 'start': sys.cutL = sys.cutR = 0; sys.mags = 3; sys.mixture = Math.max(sys.mixture, 0.9); return 'Engine start';
      case 'winL': case 'winR': case 'doorL': case 'doorR': sys[k] = sys[k] ? 0 : 1; return { winL: 'Left window ', winR: 'Right window ', doorL: 'Left door ', doorR: 'Right door ' }[k] + (sys[k] ? 'open' : 'closed');
      case 'park': set.brake(b); return 'Parking brake ' + on(b);
      case 'ap': return sys.engage(!ap.on); case 'apOff': return sys.engage(false);
      case 'apNav': case 'apVnav': case 'apLoc': case 'apApp': return sys.press ? sys.press({ apNav: 'nav', apVnav: 'vnav', apLoc: 'loc', apApp: 'app' }[k]) : null;
      case 'apHdg': ap.hdg = keep || !ap.hdg || !ap.on || ap.nav || ap.loc === 'on'; free(); if (!keep) ap.tHdg = Math.round(att().heading) % 360; if (!ap.on) sys.engage(true); return 'Heading hold ' + on(ap.hdg); case 'apHdgOff': ap.hdg = false; return 'Heading hold off';
      case 'apAlt': ap.alt = keep || !ap.alt || !ap.on || ap.vs || ap.vnav || !!ap.gs; ap.vs = ap.vnav = false; if (ap.gs) ap.app = ap.gs = false; if (!keep) ap.tAlt = Math.max(500, Math.round(s.p[1] * FT / 100) * 100); if (!ap.on) sys.engage(true); return 'Altitude hold ' + on(ap.alt); case 'apAltOff': ap.alt = false; return 'Altitude hold off';
      case 'apSpd': ap.spd = !ap.spd || keep; ap.vnav = false; if (!keep) ap.tSpd = Math.round(s.ias * KT / 5) * 5; return 'Speed hold ' + on(ap.spd); case 'apVs': ap.vs = !ap.vs || keep; ap.vnav = false; if (ap.gs) ap.app = ap.gs = false; if (!keep) ap.tVs = Math.round(s.v[1] * FT * 60 / 100) * 100; return 'Climb rate hold ' + on(ap.vs);
      case 'tHdg': ap.tHdg = (ap.tHdg + dir + 360) % 360; return 'Heading ' + String(Math.round(ap.tHdg)).padStart(3, '0') + '\u00b0'; case 'tAlt': ap.tAlt = clamp(ap.tAlt + dir * (ap.tAlt + dir > 40000 ? 500 : 100), 0, topOf(plane())); return 'Altitude ' + ap.tAlt.toLocaleString() + ' ft'; case 'tSpd': ap.tSpd = clamp(ap.tSpd + dir * 2, 60, 900); return 'Speed ' + ap.tSpd + ' kt'; case 'tVs': ap.tVs = clamp(ap.tVs + dir * 100, -6000, 6000); ap.vs = true; ap.vnav = false; return 'Climb rate ' + ap.tVs + ' ft/min';
      case 'range': sys.range = (sys.range + 1) % 4; return 'Map range ' + [8, 15, 30, 60][sys.range] + ' km';
    }
    return null;
  };
  sys.power = () => sys.battery || (sys.gen && sys.run > 0.4);
  sys.text = () => (ap.on ? ['AP', ap.loc === 'on' ? 'LOC' : ap.nav ? 'NAV' : ap.hdg ? 'HDG ' + String(Math.round(ap.tHdg)).padStart(3, '0') : 'ROLL', ap.gs === 'on' ? 'G/S' : ap.vnav ? 'VNAV' : ap.vs ? 'V/S ' + ap.tVs : ap.alt ? 'ALT ' + ap.tAlt : 'PITCH', ap.gs === 'on' || ap.vnav ? 'SPD' : ap.spd ? 'SPD ' + ap.tSpd : ''].join('  ') : '');
  // ---- starting ----
  // An engine is no light switch. The starter turns it until it breathes by itself (r = 0.2 of its idle speed), then the fuel is lit: a puff of
  // smoke, and it climbs to idle by its own strength. Big planes start one engine after the other. Until an engine is up it gives no push and
  // does not listen to the lever. In flight the wind turns it already, so that goes much faster.
  // r: speed, 1 = idle or more. lit: burning. cold: how cold it was at the light-up (smoke). up: gives push. cue: +1 at every start, for the sound
  const E = sys.eng = [0, 1].map(() => ({ r: 1, lit: 1, cold: 0, up: 1, on: 1, wait: 0 })), HOW = { airliner: [5.2, 9.5, 0.30], fighter: [3.6, 7.5, 0.34], prop: [1.5, 1.1, 1.3] }, LIT = 0.2; sys.cue = 0; sys.say = null; let told = ''; s.eng = E;
  const two = () => (plane().engines > 1 ? 2 : 1), wants = i => (sys.dry ? 0 : plane().kind === 'prop' ? (sys.mags > 0 && sys.mixture > 0.12 ? 1 : 0) : i ? (sys.cutR ? 0 : 1) : sys.cutL ? 0 : 1), one1 = i => (two() < 2 ? 'engine' : (i ? 'right ' : 'left ') + (plane().engines > 2 ? 'engines' : 'engine'));
  sys.tick = dt => {
    const P = plane(), n = two(), prop = P.kind === 'prop', [crank, climb, stop] = HOW[P.kind] || HOW.fighter, air = !s.wheelsDown && s.ias > 35, first = P.id === 'b77w' || P.kind === 'fighter' ? 1 : 0; let run = 0, push = 0, fire = 0;
    for (let i = 0; i < n; i++) {
      const e = E[i], o = E[1 - i], w = wants(i);
      if (w && !e.on) { e.wait = !air && n > 1 && i !== first && wants(1 - i) && (!E[first].on || E[first].r < 0.92) ? 1 : 0; if (!e.wait) { e.on = 1; e.cold = clamp(1.2 - e.r * 6, 0, 1); sys.cue++; if (!air && told !== 'go' + i) { sys.say = 'Starting the ' + one1(i); told = 'go' + i; } } }
      if (!w && e.on) { e.on = e.lit = 0; told = ''; }
      if (e.on && e.r < 1) {
        if (e.r < LIT) e.r += dt * LIT / (air ? 0.8 : crank) * (prop ? 0.55 + 0.9 * Math.abs(Math.sin(s.t * 13)) : 1.45 - 0.9 * e.r / LIT); else { e.lit = 1; const x = (e.r - LIT) / (1 - LIT); e.r += dt * (1 - LIT) / (air ? Math.min(climb, 4.2) : climb) * (0.42 + 1.25 * Math.sin(Math.PI * Math.min(0.94, x))); }
        if (e.r >= 1) { e.r = 1; if (!air && told) { const all = n < 2 || o.r >= 1 || !wants(1 - i); if (all) { sys.say = (n > 1 && o.r >= 1 ? 'All engines are' : 'The ' + one1(i) + (P.engines > 2 ? ' are' : ' is')) + ' running' + (inp.brake ? '. Let the parking brake go when you want to roll' : ''); told = ''; } } }
      } else if (!e.on) { e.r -= dt * (e.r * stop + 0.012); if (e.r < 0.004) e.r = 0; }
      e.up = smooth(0.72, 1, e.r); run += e.r / n; push += e.up / n; fire = Math.max(fire, e.up);
    }
    sys.run = run > 0.9995 ? 1 : run; s.run = sys.run; s.push = push > 0.9995 ? 1 : push; s.fire = fire > 0.9995 ? 1 : fire;
  };
  const still = v => { for (const e of E) Object.assign(e, { r: v, lit: v, on: v, up: v, cold: 0, wait: 0 }); sys.run = s.run = s.push = s.fire = v; sys.say = null; told = ''; };
  // cold: parked with the engines off
  sys.fresh = cold => { const c = cold ? 1 : 0; Object.assign(sys, { battery: 1, gen: 1, avionics: 1, mixture: 1, mags: c ? 0 : 3, cutL: c, cutR: c, run: 1 - c, winL: 0, winR: 0, doorL: 0, doorR: 0 }); Object.assign(L, { nav: 1, beacon: 1 - c, strobe: 1 - c, land: 0, taxi: 0, logo: 1 }); still(1 - c); ap.on = false; ap.nav = ap.vnav = ap.loc = ap.app = ap.gs = ap.vs = false; ap.hdg = ap.alt = ap.spd = true; };
  // all engines at once, for the button outside the cockpit
  // nobody starts an engine with the lever forward and the wheels free: standing still, the lever comes back and the parking brake goes on
  sys.engines = v => { if (v) { if (s.wheelsDown && Math.hypot(s.v[0], s.v[2]) < 2) { set.throttle(0); if (!inp.brake) set.brake(1); } sys.write('start', 1, {}); L.beacon = 1; return null; } if (plane().kind === 'prop') sys.mags = 0; else sys.cutL = sys.cutR = 1; return 'Engine' + (plane().engines > 1 ? 's' : '') + ' off'; };
  return sys;
}

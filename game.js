// The game: draws the world, reads the controls, runs the flight model,
// shows the instruments and the other players.
import { makeCdu } from './cdu.js';
import { makeFacts, BEST } from './facts.js';
import { makeCduBox } from './cdubox.js';
import { makeChute } from './chute.js';
import { makeGroundMap } from './groundmap.js';
import { makeVehicles } from './vehicles.js';
import { makeRadio, makeAtc } from './radio.js';
import { loadSurf } from './surf.js';
import { ROOM, floorAt, makeSolid, makeFloor } from './solids.js';
import { makeInside } from './inside.js';
import { makePort } from './port.js';
import * as THREE from 'https://cdnjs.cloudflare.com/ajax/libs/three.js/0.160.0/three.module.min.js';
import { step, spawn, newState, attitude, rot, rotInv, air, noseAngle, REV_OFF } from './phys.js';
import { PLANES, PLANE_IDS } from './planes.js';
import { AIRPORTS, land, env, onRunway as onRunwayAt } from './world.js';
import { makeTerrain, G } from './terrain.js';
import { CLEARED, makeAirports, makeTrees, stir } from './scenery.js';
import { makeShock } from './shock.js';
import { makeSystems } from './systems.js';
import { createView, LEVELS, TIMES, U } from './gfx.js';
import { SMALL } from './pics.js';
import { makeFlock } from './flock.js';
import { makeArms, LOAD } from './arms.js';
import { makeMusic } from './music.js';
import { makeLines } from './lines.js';
import { makeQuirks } from './quirks.js';
import { RELAY } from './wire.js';
import { makeMeet } from './meet.js';
import { burn } from './wing.js';
import { makePlane, setAniso, setSmall, loadModel, keepOnly } from './models.js';
import { makeCameras, GROUPS } from './cameras.js';
import { makeHud } from './hudview.js';
import { buildCockpit, seatView } from './cockpit.js';
import { startNet, cleanName } from './net.js';
import { makeFx } from './fx.js';
import { makeAudio } from './audio.js';
import { makeWeather, WEATHER } from './weather.js';
import { DIRT, HOLE } from './models.js';
import { DOORS } from './vehicles.js';
import { makeCrew, SEATS } from './crew.js';
import { makeGlobe, openBook, metres } from './globe.js';
import { makeAtlas } from './atlas.js';
import { liveWeather } from './livewx.js';
import { makeBump, PARTS } from './bump.js';
import { makeCalls } from './calls.js';
import { makeStands } from './stands.js';
import { makeNav } from './nav.js';
import { makeGuide } from './guide.js';
import { makePanel } from './panel.js';
import { makeHome } from './menu.js';
import { makeFeel } from './feel.js';

const $ = id => document.getElementById(id);
const clamp = (x, a, b) => (x < a ? a : x > b ? b : x);
const smooth = (a, b, x) => { const t = clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); };
const KT = 1.94384, FT = 3.28084, STEP = 1 / 120;

// ---------- picture ----------
const canvas = $('c');
const store = { get(k, d) { try { return localStorage.getItem('fs-' + k) || d; } catch (e) { return d; } }, set(k, v) { try { localStorage.setItem('fs-' + k, v); } catch (e) { /* private mode */ } } };
let gfx, engine = null, engineSaid = '';
// Two engines can draw the same picture: WebGL (the old one) and WebGPU (the new one). If the new one ever fails to come up, the game goes back to the old one by itself
{
  const back = why => { store.set('engine', ''); store.set('engine-try', ''); store.set('engine-why', why); engineSaid = why; };
  if (/[?&]gpu\b/.test(location.search) || store.get('engine', '') === 'gpu') {
    if (store.get('engine-try', '') === '1') back('it did not get past the start');
    else { store.set('engine-try', '1'); try { engine = await (await import('./gpu/start.js')).openEngine(canvas); engine.pics = await import('./gpu/prime.js'); } catch (e) { console.error('WebGPU: ' + (e.message || e)); back(String(e.message || e).slice(0, 160)); } }
    addEventListener('pagehide', () => { if (!engine || !engine.lost) store.set('engine-try', ''); });
  }
}
try { gfx = createView(canvas, engine || undefined); } catch (e) { if (engineSaid && !/[?&]gpu\b/.test(location.search)) location.reload(); else $('fail').style.display = 'flex'; throw e; }
const GIVEN = engine ? 'give4-' : 'give2-';
// The new engine needs its shaders built before the first picture that uses them. What the first scene needs is built while the rest loads, the rest at the menu, and nothing in the middle of a flight
const levBit = id => ({ high: 1, medium: 2, low: 4 }[id] || 1); let warmed = null, warmAt = [0, 1]; if (engine) warmed = engine.builder.need(engine.list(PLANES[store.get('plane', '')] ? store.get('plane', '') : 'c172', levBit(store.get('gfx', 'high')), [0, 1, 8]), (a, n) => { warmAt = [a, n]; });
loadSurf(gfx.level.q > 1 ? 512 : 256, Math.min(8, gfx.level.aniso || 4));
const { renderer, scene } = gfx;
const camera = new THREE.PerspectiveCamera(62, 1, 0.6, 250000);
let cockpit = null;
const slow = matchMedia('(pointer:coarse)').matches && Math.min(screen.width, screen.height) < 700;      // phones start on Medium, tablets and computers on High
let seenAt = 0; document.addEventListener('visibilitychange', () => { if (!document.hidden) seenAt = performance.now(); });
// if the graphics chip stops (a tablet that is out of memory does that), the page starts again and puts you back where you were. When it goes on happening: the old engine, or the lightest picture
let whereNow = () => null, gone1 = false; const BACK = 'fs-back';
addEventListener('pagehide', () => { gone1 = true; }); addEventListener('pageshow', () => { if (engine && engine.lost) location.reload(); else gone1 = false; });      // leaving the page is not a fault
// when Safari closes the whole page nobody is left to say why, so a small note is kept while the game runs and read at the next start. It never leaves this device
const note = () => { let w = ` after ${Math.round(performance.now() / 1000)} s, ${store.get('gfx', '') || 'high'}, pictures squeezed ${SMALL.did}${SMALL.bad ? ' (' + SMALL.bad.slice(0, 60) + ')' : ''}`; try { const m = gfx.renderer.info.memory; w += `, ${m.geometries} shapes, ${m.textures} pictures${engine ? ', ' + Math.round(engine.mem / 1048576) + ' MB' : ''}${globe.on ? ', real Earth' : ''}, ${P.id}, ${cams.id}`; } catch (x) { /* still starting */ } return w; };
{ const w = store.get('alive', ''); if (w) store.set(w[0] === 'n' ? 'engine-why' : 'gl-why', 'Safari closed the page' + w.slice(1)); store.set('alive', ''); setInterval(() => { if (!document.hidden && !gone1) store.set('alive', (engine ? 'n' : 'o') + note()); }, 4000); const calm = () => store.set('alive', ''); addEventListener('pagehide', calm); document.addEventListener('visibilitychange', () => { if (document.hidden) calm(); }); }
canvas.addEventListener('webglcontextlost', e => {
  e.preventDefault(); if (gone1) return; gone1 = true; const now = Date.now(), calm = document.hidden || (seenAt && performance.now() - seenAt < 6000) || !!(engine && /by hand/.test(engine.lostWhy)), L = store.get('engine-lost', '').split(',').filter(t => now - t < 9e5); if (!calm) L.push(now); store.set('engine-lost', L.join());
  try { const w = whereNow(); if (w) sessionStorage.setItem(BACK, JSON.stringify({ ...w, t: now })); } catch (x) { /* it starts at the menu then */ }
  let doing = ''; try { doing = (tug ? '. Tug' : '') + (globe.on ? '. Real Earth' : '') + '. ' + P.id + ', ' + cams.id; } catch (x) { /* still starting */ }
  if (engine) { store.set('engine-try', ''); store.set('engine-why', 'the graphics chip stopped: ' + (engine.lostWhy || '').slice(0, 420) + doing); if (L.length > 1) store.set(GIVEN + (store.get('gfx', '') || 'high'), '[0,1,3,4]'); if (L.length > 2) { store.set('engine', ''); store.set('engine-lost', ''); store.set('engine-tell', '1'); } }
  if (!engine) store.set('gl-why', 'the graphics chip stopped' + note());
  if (!engine && L.length > 1) { if (store.get('gfx', '') === 'low') { $('fail').style.display = 'flex'; return; } store.set('gfx', 'low'); store.set('engine-lost', ''); }
  location.reload();
});
const gave_ = id => { try { return JSON.parse(store.get(GIVEN + id, '') || (engine ? store.get('give2-' + id, '[]') : '[]')); } catch (e) { return []; } };      // the new engine starts from what the old one found out about this device, so the picture does not change step by step in front of you
 { const id = store.get('gfx', slow ? 'medium' : 'high'); gfx.setLevel(id, gave_(id)); } gfx.onTune = g => store.set(GIVEN + (Object.keys(LEVELS).find(k => LEVELS[k] === gfx.level) || 'high'), JSON.stringify(g)); setAniso(gfx.level.aniso); { const t = store.get('time', 'morning'); if (t === 'live') gfx.setSun(gfx.sunAt(Date.now(), 24.4, -new Date().getTimezoneOffset() / 4)); gfx.setTime(t); }
let resized = false;      // a new size empties the canvas, so the next frame has to be drawn
function resize() {
  gfx.size(); resized = true; camera.aspect = innerWidth / innerHeight; camera.updateProjectionMatrix();
  if (cockpit) cockpit.resize(innerWidth / innerHeight);
}
addEventListener('resize', resize); resize();

// ---------- the world ----------
const say = t => { const e = $('load'); if (e) e.textContent = t; };
say('Loading the island');
const terrain = await makeTerrain(gfx);
say('Building the airports');
const airports = await makeAirports(gfx);
say('Planting trees');
let trees = await makeTrees(gfx, terrain.cover);
const fx = await makeFx(gfx), audio = makeAudio(await fetch('s/loops.json').then(r => r.json()).catch(() => ({})));
const toldOnce = new Set(), quirks = makeQuirks({ scene, jets: fx.jets, tell: (t, l) => tell(t, l), once(k, t, l) { if (toldOnce.has(k)) return; toldOnce.add(k); tell(t, l); } });
if (store.get('sound', 'on') === 'off') audio.set(false);
// the weather is the same for everyone who is flying: whoever changed it last decides
const weather = makeWeather(gfx, terrain, env, audio); let sky = { id: 'fair', at: 0 };
const setWeather = (id, at = Date.now(), quick = false) => { sky = { id: WEATHER[id] ? id : 'fair', at }; weather.set(sky.id, quick); if (sky.id !== 'live') store.set('wx', sky.id); };
const setWet = v => { env.hose = !!v; G.uWet.value = v ? 0.6 : 0; env.wet = !!v; }; setWeather(store.get('wx', 'fair'), 0, true);

// ---------- my plane ----------
const $c = id => document.getElementById(id);
let P = PLANES[store.get('plane', 'c172')] || PLANES.c172;
const s = newState(P);
let me = makePlane(P), rig = fx.rig(me, P.id, P.span, P.length); scene.add(me.group);
// everything the pilot sets. The buttons, the keyboard and the cockpit levers all change these.
const inp = { pitch: 0, roll: 0, yaw: 0, throttle: 0, brake: 1, flaps: 0, gear: 1, spoilers: 0, trim: 0, rev: 0, chute: 0, pedal: 0 };
const look = { yaw: 0, pitch: 0, zoom: 1 };


const set = {
  gear(v) { if (P.fixedGear || (s.wheelsDown && !v)) return; inp.gear = v ? 1 : 0; },
  flaps(i) { if (!P.autoFlap) inp.flaps = clamp(Math.round(i), 0, P.flaps.length - 1); },
  spoilers(i) { if (P.spoilers) inp.spoilers = clamp(Math.round(i), 0, 2); },
  trim(v) { if (!P.fbw) inp.trim = clamp(Math.round(v * 20) / 20, -1, 1); },
  brake(v) { inp.brake = v ? 1 : 0; },
  throttle(v) { inp.throttle = clamp(v, 0, 1); if (inp.throttle > 0.02) inp.rev = 0; },
  // reverse thrust: only planes that have it, only on the ground. Gives back what to tell the pilot when it cannot
  rev(v) { if (!P.reverse) { inp.rev = 0; return 'This plane has no reverse thrust. Use the brakes'; } if (v > 0 && !s.wheelsDown) { inp.rev = 0; return 'Reverse thrust only works on the ground'; } if (v > 0 && rollSpeed() < REV_OFF + 2) { inp.rev = 0; return 'Reverse thrust only slows you down after landing. To go back, use Push back'; } inp.rev = clamp(v, 0, 1); if (inp.rev) inp.throttle = 0; return ''; },
};

const rollSpeed = () => -rotInv(s.q, s.v)[2];      // metres a second along the nose
let crowded = false;                  // is a friend in the same plane?
// Where a flight begins: 'stand' = parked, engines off; false = on the runway; true = short final; 'far' = further out, on the autopilot.
let began = false, home = 0, wantRw = '', stand = null; const port0 = () => AIRPORTS[globe.on ? 0 : Math.min(home, AIRPORTS.length - 1)];
const startEnd = a => { const L = nav.ends(a); return L.find(q => q.name === wantRw) || nav.best(L, 0, 0, false) || L[0]; };
let flock = null, arms = null, meet = null;      // formation and fuel in the air (flock.js), targets and bombs (arms.js)
function start(inAir, saved, onFoot) {
  starts++;
  s.bow = 0; bowUp = false;
  if (flock) flock.reset(inAir === 'join'); else if (inAir === 'join') inAir = false; if (arms) arms.reset(); if (meet && inAir !== 'meet') meet.stop(true);
  const a = port0(), E = startEnd(a); began = inAir; stand = null; if (inAir === 'stand') { stand = ways.pick(a, P, (x, z) => !taken(x, z, P.span / 2 + 35)); if (!stand) inAir = began = false; }
  SYS.fresh(!!stand); quirks.fresh(P); shock.clear(); calls.reset(); offPower = false; rolling = false; tug = null; bound = null; pushed = rolled = wentUp = after = flown0 = false; upT = flapT = still = 0; flapWas = 0; oops = {}; ways.hide(); if (guide) guide.reset(); if (crew && !onFoot) crew.reset(); if (yard) setYard(a); if (atc) atc.reset(); if (bump) bump.rest(); nav.go(trip2 && (inAir === 'stand' || !inAir) && !!trip2.p === globe.on ? trip2 : null);
  if (stand) {
    spawn(s, P, stand.x, stand.z, stand.hdg, env); s.run = 0; Object.assign(inp, { rev: 0, chute: 0, pedal: 0, throttle: 0, flaps: 0, gear: 1, spoilers: 0, brake: 1, trim: 0 }); taxiTo(E); inAir = false;
  } else if (inAir === 'range' || inAir === 'meet') {      // on the way to the practice range, or to a friend who waits up there
    const j = inAir === 'meet' ? meet.where() : arms.where(); spawn(s, P, j.x, j.z, j.hdg, env, j.y - env.height(j.x, j.z), j.V, j.thr, 0); Object.assign(inp, { rev: 0, chute: 0, pedal: 0, throttle: s.thr, flaps: 0, gear: 0, spoilers: 0, brake: 0, trim: 0 }); s.gear = 0; flock.hold();
  } else if (inAir === 'join') {      // already up there, beside a leader or behind a tanker
    const j = flock.where({ x: a.x, z: a.z, hdg: E.hdg }); spawn(s, P, j.x, j.z, j.hdg, env, j.y - env.height(j.x, j.z), j.V, j.thr, 0); Object.assign(inp, { rev: 0, chute: 0, pedal: 0, throttle: s.thr, flaps: 0, gear: P.fixedGear ? 1 : 0, spoilers: 0, brake: 0, trim: 0 }); if (!P.fixedGear) s.gear = 0; flock.placed();
  } else if (inAir === 'high') {      // at cruising height and speed, the autopilot flying: [metres, Mach]
    const [hi, M] = { sr71: [24000, 3.18], conc: [17000, 2.0], c172: [2400, 0.17], b2: [12000, 0.78], a225: [10000, 0.72] }[P.id] || (P.kind === 'airliner' ? [11300, 0.84] : [11000, 0.88]), A = air(hi), V = M * A.sound, hdg = E.hdg, x = E.x - E.dx * 6000, z = E.z - E.dz * 6000, hot = P.id === 'sr71' ? 0.97 : P.id === 'conc' ? 0.88 : 0.7;
    spawn(s, P, x, z, hdg, env, hi - env.height(x, z), V, hot, 0); Object.assign(inp, { rev: 0, chute: 0, pedal: 0, throttle: s.thr, flaps: 0, gear: P.fixedGear ? 1 : 0, spoilers: 0, brake: 0, trim: 0 }); if (!P.fixedGear) s.gear = 0;
    SYS.engage(true); SYS.ap.tHdg = Math.round(hdg) % 360; SYS.ap.tAlt = Math.round(hi * FT / 100) * 100; SYS.ap.tSpd = Math.round(V * Math.sqrt(A.sigma) * KT);
  } else if (inAir === 'far') {
    // off to one side of the line, level, wheels up, with the autopilot flying
    const [t, v, kt, i0] = { prop: [7200, 1500, 100, 0], airliner: [23000, 5200, 215, 2], fighter: [19000, 5000, 270, 0] }[P.kind], i = P.autoFlap ? 0 : i0, x = E.x - E.dx * t - E.dz * v, z = E.z - E.dz * t + E.dx * v, D = { prop: 4600, airliner: 15000, fighter: 13000 }[P.kind]; let top = 0; for (let k = 0; k <= 12; k++) top = Math.max(top, env.height(x + (E.x - x) * k / 14, z + (E.z - z) * k / 14)); const alt = Math.max(E.elev[E.e] + D * 0.0524 * 0.9, top + (P.kind === 'prop' ? 200 : 320)), hdg = (E.hdg - 32 + 360) % 360;
    spawn(s, P, x, z, hdg, env, alt - env.height(x, z), kt / KT, { prop: 0.5, airliner: 0.3, fighter: 0.12 }[P.kind], P.autoFlap ? 0 : P.flaps[i][1]); Object.assign(inp, { rev: 0, chute: 0, pedal: 0, throttle: s.thr, flaps: i, gear: P.fixedGear ? 1 : 0, spoilers: 0, brake: 0, trim: P.fbw ? 0 : -0.1 }); if (!P.fixedGear) s.gear = 0;
    nav.go(a.real ? { p: a.real.p } : { i: AIRPORTS.indexOf(a) }, E.name); SYS.engage(true); SYS.ap.tHdg = Math.round(hdg) % 360; SYS.ap.tAlt = Math.round(alt * FT / 100) * 100; SYS.ap.tSpd = Math.round(kt / 5) * 5;
  } else if (inAir) {
    const out = Math.max(2600, P.vApp * 70), p = { x: E.x - E.dx * out, z: E.z - E.dz * out, hdg: E.hdg };
    spawn(s, P, p.x, p.z, p.hdg, env, a.real ? Math.max(110, E.elev[E.e] + out * 0.0524 - env.height(p.x, p.z)) : Math.max(140, out * 0.0524), P.vApp * 1.03, { prop: 0.45, airliner: 0.27, fighter: 0.14 }[P.kind], 1); nav.go(a.real ? { p: a.real.p } : { i: AIRPORTS.indexOf(a) }, E.name);
    Object.assign(inp, { rev: 0, chute: 0, pedal: 0, throttle: s.thr, flaps: P.flaps.length - 1, gear: 1, spoilers: P.kind === 'airliner' ? 2 : 0, brake: 0, trim: P.fbw ? 0 : -0.25 });
  } else {
    const at = room => ({ x: E.x + E.dx * room, z: E.z + E.dz * room, hdg: E.hdg }), r0 = Math.max(115, P.length + 45); let p = at(r0); for (let k = 1; k < 6 && taken(p.x, p.z, P.length / 2 + 45); k++) p = at(r0 + k * (P.length + 55));
    spawn(s, P, p.x, p.z, p.hdg, env);
    Object.assign(inp, { rev: 0, chute: 0, pedal: 0, throttle: 0, flaps: P.takeoffFlap, gear: 1, spoilers: 0, brake: 1, trim: 0 }); s.flap = P.flaps[P.takeoffFlap][1];
  }
  const nums = (v, n) => Array.isArray(v) && v.length === n && v.every(Number.isFinite);
  if (saved && saved.plane === P.id && nums(saved.p, 3) && nums(saved.v, 3) && nums(saved.q, 4) && nums(saved.w, 3) && saved.inp) {
    s.p = saved.p; s.v = saved.v; s.q = saved.q; s.w = saved.w; s.airT = 1;
    for (const k of Object.keys(inp)) if (Number.isFinite(saved.inp[k])) inp[k] = saved.inp[k];
    s.thr = inp.throttle; s.gear = inp.gear; s.flap = P.autoFlap ? inp.gear : P.flaps[clamp(inp.flaps | 0, 0, P.flaps.length - 1)][1];
  }
  cams.reset(); feel.reset(); hold = null;
  $c('over').classList.remove('on'); flown = !!inAir; fx.clear(); if (cockpit) cockpit.agree();
}
const camDist = () => 0.75 * (P.span + P.length) + 2;
const feel = makeFeel(s), cams = makeCameras({ camera, look, s, env, plane: () => P, camDist, rot, crowd: () => crowded, feel }), hudView = makeHud($c('hudc'));

// swap the plane around me for another type
function fit(id) {
  P = PLANES[id] || PLANES.c172;
  scene.remove(me.group); rig.free(); me = makePlane(P); rig = fx.rig(me, P.id, P.span, P.length); scene.add(me.group); fx.clear(); DIRT.uDirt.value = 0;
  makeCockpit(); clearTimeout(tidyT); tidyT = setTimeout(tidy, 2500);
}
let tidyT = 0; const tidy = () => keepOnly(new Set([P.id, ...(ride ? [ride.own] : []), ...[...others.values()].map(o => o.P.id), ...(flock ? flock.kinds() : [])]));
function setPlane(id) { ride = null; fit(id); store.set('plane', P.id); start(began === 'stand' ? 'stand' : false); }

// ---------- cockpit levers (same settings as the buttons) ----------
// the switches and what hangs on them
const SYS = makeSystems({ s, inp, set, plane: () => P, att: () => attitude(s), KT, FT });
// the airliners' flight computer. nav, globe and the airport book come later in this file; they are looked up when a key is pressed
const cduPlace = d => (d ? (d.p ? d.p.icao : AIRPORTS[d.i].name.toUpperCase().slice(0, 4)) : ''), cduFind = async t => { const B = await openBook(); const p = B.code(t) || (t.length > 3 ? B.find(t, 1)[0] : null); return p ? { p } : null; };
const cdu = makeCdu({ s, sys: SYS, plane: () => P, KT, FT, tell: t => tell(t), get nav() { return nav; }, heading: () => attitude(s).heading, wind: () => { const w = WEATHER[weather.id].wind; return [w[0] * KT, w[2] ?? 0]; }, changed: () => { if (panel) panel.draw(); if (cockpit) cockpit.agree(); }, code: cduPlace, label: d => (d.p ? townOf(d.p) : AIRPORTS[d.i].name),
  here: () => { const p = globe.on && globe.spot; return p ? (p[0] < 0 ? 'S' : 'N') + Math.abs(p[0]).toFixed(2) + ' ' + (p[1] < 0 ? 'W' : 'E') + Math.abs(p[1]).toFixed(2) : 'ISLAND'; }, origin: () => (globe.on ? globe.here && globe.here.icao : port0().name.toUpperCase().slice(0, 4)), originRwy: () => { const e = s.wheelsDown && ground0(); return e || ''; },
  speeds: () => ({ vr: Math.round(P.vRotate * KT), vapp: Math.round(P.vApp * KT), clean: Math.round(Math.sqrt(2 * P.mass * 9.81 / (1.225 * P.S * P.CLmaxClean)) * KT * 1.25) }),
  lookup: t => { if (globe.on) return cduFind(t); const i = AIRPORTS.findIndex(a => a.name.toUpperCase().startsWith(t)); return i >= 0 ? { i } : null; },
  around: () => { if (!globe.on) return AIRPORTS.map((a, i) => ({ d: { i }, m: Math.hypot(a.x - s.p[0], a.z - s.p[2]) })).sort((a, b) => a.m - b.m); const L = []; openBook().then(B => { const e = globe.spot; for (const [m, q] of B.near(e[0], e[1], 420000).filter(q => q[1].size > 0).slice(0, 5)) L.push({ d: { p: q }, m }); cdu.say(''); }); return L; } });
const ground0 = () => { const L = nav.ends(port0()); const e = L.map(q => [Math.hypot(q.x - s.p[0], q.z - s.p[2]), q]).sort((a, b) => a[0] - b[0])[0]; return e && e[0] < 5000 ? e[1].name : ''; };
SYS.cdu = cdu;
let guide = null, trip2 = null, rolling = false, tug = null;      // trip2: where the main menu said to go
let sayT = 0; const tell = (t, long = 2.2) => { if (!t) return; const e = $('say'); e.textContent = t; e.classList.add('on'); sayT = long; };
function makeCockpit() {
  if (cockpit) cockpit.dispose();
  setSmall(gfx.level.q < 1); cockpit = buildCockpit(P.id, [
    { id: 'thr', get: () => inp.throttle, set: v => { powerHand((v - inp.throttle) * 3); set.throttle(v); } }, { id: 'spoil', get: () => inp.spoilers / 2, set: v => set.spoilers(v * 2) },
    { id: 'flaps', get: () => (P.autoFlap ? s.flap : inp.flaps / (P.flaps.length - 1)), set: v => set.flaps(v * (P.flaps.length - 1)) }, { id: 'brake', get: () => inp.brake, set: v => set.brake(v > 0.5), toggle: true },
    { id: 'trim', get: () => (inp.trim + 1) / 2, set: v => set.trim(v * 2 - 1), lo: -1 }, { id: 'gear', get: () => inp.gear, set: v => set.gear(v > 0.5), toggle: true },
  ], SYS);
  cockpit.resize(innerWidth / innerHeight);
}

// ---------- controls ----------
const touchy = matchMedia('(pointer:coarse)').matches || 'ontouchstart' in window;
document.body.classList.toggle('touchy', touchy);
const keys = new Set(), stickR = { x: 0, y: 0 }, hand = { x: 0, y: 0, r: 0 }, kb = { pitch: 0, roll: 0, yaw: 0 };
let rudTouch = 0; const share = (v, a, b) => { const n = Math.round(Math.abs(v) * 100); return n ? `${n}% ${v > 0 ? a : b}` : '0%'; };
let sticksFly = false;                // free and drone cameras: false = the sticks move the camera

// ---------- the pilot ----------
const veil = $c('veil'); let veilOn = false;
function fade(go, no) { if (no) { tell(no); return; } if (sim.manual) { go(); return; } if (veilOn) return; veilOn = true; veil.classList.add('on'); setTimeout(async () => { go(); await peek(); setTimeout(() => { veil.classList.remove('on'); veilOn = false; }, 90); }, 260); }
let inside = null, airUp = 0;      // life on board (inside.js), and how long this flight has been in the air
// the hold of the An-225: with the nose open you can walk up the ramp and in. Counted from the plane's middle: right, ahead, height
const holdF = makeFloor({ plates: [[-2.8, 2.8, -13, 28.85, -2.80, -2.80], [-2.55, 2.55, 28.8, 36.62, -2.80, -5.98]], solids: [[1.75, 3.4, -7.9, 4.0], [-3.4, -1.75, -7.9, 4.0], [-1.25, 1.25, -3.4, -0.2], [-1.25, 1.25, -7.2, -4.0], [-1.25, 1.25, -11, -7.8]], on: false });
function holdAt() { if (!P.cargo) return []; holdF.on = (s.bow || 0) > 0.97 && s.wheelsDown > 0; if (!holdF.on) return []; const g = me.group; holdF.x = g.position.x; holdF.y = g.position.y; holdF.z = g.position.z; holdF.sy = -2.8; va.set(0, 0, -1).applyQuaternion(g.quaternion); holdF.h = Math.atan2(va.x, -va.z); return [holdF]; }
const crew = makeCrew({ scene, env, s, inp, set, sys: SYS, look, camera, plane: () => P, model: () => me, cockpit: () => cockpit, cams, audio, tell: t => tell(t), fade, crowd: () => crowded, how: () => hands(), feel, yard: { floors: () => (crew.walker.cab ? inside.floors() : [...yard.floors(), ...port.floors(), ...holdAt()]), gate: (a, b) => inside.gate(a, b), through: () => inside.through(), grab: (W, dt) => shoving(W, dt), carry: (m, dt) => carrying(m, dt), close: () => !!item || !!shove, driving: () => yard.eye(), step: (W, dt) => inside.step(dt) } }); cams.walker(crew.foot); crew.body = store.get('body', 'on') !== 'off';
// the buttons that belong to the pilot: get out, get in, next seat
function feet() {
  const o = $c('bOut'), st = $c('bSeat'), can = !crew.why() && !(cams.moves && !cams.walk && !cams.roam), seats = crew.seats(); o.hidden = crew.on ? !crew.near() : !can; txt('bOut', crew.on ? 'Get in' : 'Get out'); st.hidden = crew.on ? !crew.near() || seats.length < 2 || !!ride : !(cams.panel && seats.length > 1); if (!st.hidden) txt('bSeat', crew.on ? 'Get in the ' + seats[1].name.toLowerCase() + ' seat' : 'Change seat');
  // up and about in the cockpit, or leaning over from the seat
  { const u = $c('bUp'), near = crew.roaming ? crew.seatNear(i => !!sitter(i)) : -1; u.hidden = crew.on || !cams.panel || !!cams.part || !!tug || (crew.roaming && near < 0); if (!u.hidden) txt('bUp', !crew.roaming ? (crew.hasDeck() ? 'Get up' : 'Lean') : crew.hasDeck() ? 'Sit down: ' + seats[near].name.toLowerCase() : 'Sit back'); if (crew.roaming) st.hidden = true; }
  { const l = $c('bLit'), m = $c('bCdu'); l.hidden = !cams.panel || crew.on; if (!l.hidden) txt('tLit', ['all on', 'panel', 'off'][litNow()]); m.hidden = !cams.panel || P.kind !== 'airliner' || P.mil || crew.on; m.classList.toggle('on', cduBox.on); if (cduBox.on && (P.kind !== 'airliner' || P.mil || home1.on)) cduBox.toggle(false); }
  yardButtons(); placeButtons(); { const b = (id, v, text) => { const e = $c(id); e.hidden = !v || home1.on || (crew.on && !/^b(Fill|Load)$/.test(id)); if (v && text && !e.querySelector('small')) txt(id, text); }; flock.buttons(b); arms.buttons(b); $c('bMusic').hidden = home1.on; $c('bMusic').classList.toggle('on', music.on); txt('tMusic', music.on ? (music.slowed ? 'on, slowed' : 'on') : music.has ? 'off' : 'pick a song'); }
  inside.buttons((id, v, text) => { const e = $c(id); e.hidden = !v || home1.on; if (v && text) txt(id, text); }); if (crew.on && crew.walker.cab) $c('bOut').hidden = $c('bSeat').hidden = true;
  // friends: get in beside them, hand the controls over
  const by = crew.on && !crew.near() ? beside() : null, ct = $c('bCtl'), pal = ride ? null : company()[0]; if (by) { o.hidden = false; txt('bOut', 'Get in with ' + called(by)); } if (ride) { o.hidden = false; txt('bOut', crew.why() ? 'Leave the plane' : 'Get out'); }
  ct.hidden = !(ride || pal) || crew.on; if (!ct.hidden) txt('bCtl', ride ? (ride.have ? 'Hand the controls back' : 'Ask for the controls') : gave ? 'Take the controls' : 'Give ' + called(pal) + ' the controls');
}
new ResizeObserver(() => document.documentElement.style.setProperty('--feet', $c('feet').offsetHeight + 'px')).observe($c('feet'));
const SEATCAM = ['captain', 'first', 'third', 'fourth'];
$c('bUp').onclick = () => { if (!crew.roaming) { if (crew.hasDeck() && !ride) inside.get(); if (crew.rise()) { sticksFly = false; tell(crew.hasDeck() ? 'Left stick walks, right stick looks' : 'Left stick leans, right stick looks'); } return; } const i = crew.seatNear(k => !!sitter(k)); if (i >= 0) { crew.down(i); sticksFly = false; tell(crew.seats()[i].name); } };
$c('bOut').onclick = () => { act.out(); }; $c('bSeat').onclick = () => { if (crew.on) crew.in(1); else { const n = crew.seats().length; let i = (cams.seat + 1) % n; for (let k = 0; k < n && sitter(i); k++) i = (i + 1) % n; if (sitter(i)) return; fade(() => { pickCam(SEATCAM[i]); tell(crew.seats()[i].name); }); } };
function pickCam(k) { const c0 = cams.CAMS[k], who = c0 && c0.seat !== undefined && !c0.view ? sitter(c0.seat) : null; if (who) { tell(called(who) + ' sits there'); return; } if (crew && crew.on && k !== 'walk') { crew.inNow(); tell('Back in the plane'); } cams.set(k); sticksFly = false; const v = cams.part && seatView(P.id, cams.part); if (v) { [look.yaw, look.pitch, look.zoom] = v; } hint2 = cams.moves && !cams.roam ? 6 : 0; }
let hint2 = 0;
// my own hands: on the controls only while I fly. On an airliner's take-off the power hand comes off at V1 and goes back once you climb
let offPower = false;
function hands() {
  if (inp.rev > 0.02) return 'pull';
  if (crew.roaming || (ride ? !ride.have : !!gave)) return 'rest'; const kt = s.ias * KT, vr = P.vRotate * KT, agl = (s.p[1] - env.height(s.p[0], s.p[2])) * FT;
  if (P.kind === 'airliner') { if (s.wheelsDown && inp.throttle > 0.5 && kt >= vr - 5) offPower = true; else if (offPower && (inp.throttle < 0.5 || kt < 60 || (!s.wheelsDown && agl > 400))) offPower = false; } else offPower = false;
  return SYS.ap.on ? 'rest' : offPower ? 'up' : 'fly';
}
// the pilot's hand goes to a switch or a lever. Seen from the seat, a switch moves when the finger gets there
const poke = (what, done, hold) => crew.press(out => cockpit && cockpit.poke(what, out), done, hold);
const act = {
  out() { const by = crew.on && !crew.near() ? beside() : null; if (ride) { if (crew.why()) leave(); else stepOut(); } else if (by) board(idOf(by)); else if (crew.on) { if (crew.near()) crew.in(0); else tell('Walk back to the plane first'); } else crew.out(); },
  controls() { if (ride) { if (ride.have) { ride.back = performance.now() + 1500; } else { ride.ask = performance.now() + 4000; tell('You asked for the controls'); } } else if (gave) takeBack(); else { const d = company()[0]; if (d) { gave = d.r; lastU = null; hp.fill(0); tell(called(d) + ' has the controls'); } } },
  cam(d = 1) { const a = cams.all(); pickCam(a[(a.indexOf(cams.id) + d + a.length) % a.length]); },
  run() { if (ride) leave(); else again(false); }, air() { if (ride) leave(); again(true); },
  gear() { poke('gear'); if (P.fixedGear) { tell('These wheels are fixed'); return; } if (s.wheelsDown && inp.gear) tell('On the ground a lock holds the gear lever'); set.gear(!inp.gear); }, brake() { poke('brake'); set.brake(!inp.brake); },
  flapMore() { poke('flaps'); set.flaps(inp.flaps + 1); }, flapLess() { poke('flaps'); set.flaps(inp.flaps - 1); },
  spoil() { poke('spoil'); set.spoilers((inp.spoilers + 1) % 3); },
};

// small pop-up lists beside the buttons
const menu = $c('menu');
function openMenu(anchor, items) {
  menu.textContent = '';
  for (const it of items) {
    const b = document.createElement('button'); b.textContent = it.label; if (it.cur) b.className = 'cur';
    if (it.note) { const n = document.createElement('small'); n.textContent = it.note; b.appendChild(n); }
    b.onclick = () => { it.pick(); if (!it.stay) closeMenu(); else openMenu(anchor, items.map(x => ({ ...x, cur: x.isCur ? x.isCur() : x.cur }))); };
    menu.appendChild(b);
  }
  menu.className = 'on'; placeMenu(anchor);
}
function placeMenu(anchor) {
  const r = anchor.getBoundingClientRect(), left = r.left < innerWidth / 2;
  menu.style.left = left ? r.right + 8 + 'px' : ''; menu.style.right = left ? '' : innerWidth - r.left + 8 + 'px';
  menu.style.bottom = Math.max(46, innerHeight - r.bottom) + 'px'; menu.style.top = '';
  if (menu.getBoundingClientRect().top < 6) { menu.style.bottom = ''; menu.style.top = '6px'; }
}
// the camera picker: kinds of camera on the left, the cameras of that kind on the right. It stays open so you can try them.
function openCams(anchor) {
  menu.textContent = ''; menu.className = 'on cams'; const mine = GROUPS.find(g => g[1].includes(cams.id)), L = document.createElement('div'), R = document.createElement('div');
  const btn = (text, on, go) => { const b = document.createElement('button'); b.textContent = text; if (on) b.className = 'cur'; b.onclick = go; return b; };
  for (const g of GROUPS) L.append(btn(g[0], g === mine, () => { pickCam(g[1][0]); openCams(anchor); }));
  for (const k of mine[1]) if (cams.all().includes(k)) R.append(btn(cams.nameOf(k), k === cams.id, () => { pickCam(k); openCams(anchor); }));
  if (mine && mine[0] === 'Cockpit') R.append(btn(crew.body ? 'Hide my body' : 'Show my body', false, () => { crew.body = !crew.body; store.set('body', crew.body ? 'on' : 'off'); openCams(anchor); }));
  menu.append(L, R); placeMenu(anchor);
}
const closeMenu = () => menu.classList.remove('on');
// the pause menu. Alone, the flight waits; with friends in the sky it goes on
const sheet = $c('sheet'); let paused = false; const showSheet = v => { closeMenu(); sheet.classList.toggle('on', v); document.body.classList.toggle('sheet', v); paused = v && !net.peers.size && !ride; txt('shT', paused ? 'Paused' : 'Menu'); if (!v) last = performance.now(); hudT = 0; };
sheet.addEventListener('click', e => { if (e.target === sheet) showSheet(false); });
addEventListener('pointerdown', e => { if (!menu.contains(e.target) && !e.target.closest('.col,#sheet button,#ap .m,#home .cor')) closeMenu(); }, true);

$c('bGear').onclick = act.gear; $c('bPark').onclick = act.brake; $c('bCam').onclick = e => (menu.classList.contains('cams') ? closeMenu() : openCams(e.currentTarget)); $c('bNext').onclick = () => { act.cam(1); if (menu.classList.contains('cams')) openCams($c('bCam')); }; $c('bStick').onclick = () => { sticksFly = !sticksFly; hint2 = 0; }; $c('bRun').onclick = () => { showSheet(false); act.run(); }; $c('overB').onclick = () => { if (ride) leave(); else again(began); }; $c('bCtl').onclick = act.controls; $c('bAir').onclick = () => { showSheet(false); act.air(); };
$c('bMenu').onclick = () => showSheet(true); $c('bGo').onclick = () => showSheet(false); $c('bStand').onclick = () => { showSheet(false); if (ride) leave(); again('stand'); }; $c('bFar').onclick = () => { showSheet(false); if (ride) leave(); again('far'); }; $c('bHome').onclick = $c('overH').onclick = () => { showSheet(false); goHome(); };
$c('bEng').onclick = () => { const run = SYS.wantRun() > 0.4, w = cockpit && cockpit.switches.find(q => ['start', 'mags', 'cutL'].includes(q.role)); poke(w || 'thr'); tell(SYS.engines(!run)); if (cockpit) cockpit.agree(); audio.shot('click', 0.5, 1); };
$c('bPush').onclick = () => (tug ? pushBack() : gmap.show('push')); $c('bGuide').onclick = () => { guide.toggle(!guide.on); store.set('steps', guide.on ? 'on' : 'off'); hudT = 0; };
$c('bAP').onclick = () => panel.toggle();
$c('bFlap').onclick = e => openMenu(e.currentTarget, P.flaps.map(([name], i) => ({ label: 'Flaps ' + name.toLowerCase(), cur: i === inp.flaps, pick: () => { poke('flaps'); set.flaps(i); } })));
$c('bSpoil').onclick = e => openMenu(e.currentTarget, [['Off', 'Tucked away'], ['Flight', 'Slows you down in the air'], ['Armed', 'Pop up by themselves on landing']].map(([label, note], i) => ({ label, note, cur: i === inp.spoilers, pick: () => { poke('spoil'); set.spoilers(i); } })));
$c('bTrim').onclick = e => openMenu(e.currentTarget, [['Nose up', 0.05], ['Centre', 0], ['Nose down', -0.05]].map(([label, d]) => ({ label, stay: true, pick: () => { poke('trim'); set.trim(d ? inp.trim + d : 0); } })));
$c('bGfx').onclick = e => openMenu(e.currentTarget, Object.keys(LEVELS).map(id => ({ label: LEVELS[id].name, note: gfx.level === LEVELS[id] ? `Now ${gfx.info.w} x ${gfx.info.h}, ${gfx.info.fps} frames a second${gfx.given.length ? ', tuned for this device' : ''}. Tap to tune again` : { high: 'Best picture, for iPad and PC', medium: 'Lighter, for phones', low: 'Lightest, for older phones' }[id], cur: gfx.level === LEVELS[id], pick: () => { store.set('gfx', id); store.set(GIVEN + id, '[]'); gfx.setLevel(id); trees.dispose(); makeTrees(gfx, terrain.cover).then(t => { trees = t; }); } })).concat([{ label: engine ? 'New engine (WebGPU) is on' : 'Try the new engine (WebGPU)', note: engine ? (store.get('engine-why', '') ? 'Last stop: ' + store.get('engine-why', '') + '. ' : '') + 'Tap to go back to the old one' : !navigator.gpu ? 'This browser does not have it yet' : (store.get('engine-why', '') ? 'Last time: ' + store.get('engine-why', '') : 'Same picture, drawn another way. The game reloads') + (store.get('gl-why', '') ? '. The old engine last time: ' + store.get('gl-why', '') : ''), cur: !!engine, pick: () => { if (!engine && !navigator.gpu) { tell('This browser has no WebGPU. Update the iPad, or open the game in Safari', 5); return; } store.set('engine', engine ? '' : 'gpu'); store.set('engine-try', ''); store.set('engine-why', ''); store.set('engine-lost', '0'); location.reload(); } }, ...(engine ? [{ label: 'Picture stuck? Start it again', note: 'You come back to the same spot, with the same plane', pick: () => { const E = engine.eye; engine.gone(`started again by hand. The eye: ${E.n} looks, last ${E.said || 'none'}, ${E.bad} bad, ${engine.sentN} pictures sent, ${engine.doneN} done, screen taken ${engine.held || 0} times`); } }] : []), { label: 'Compare the two engines', note: navigator.gpu ? 'Draws the same eleven views with both and shows them side by side. About three minutes' : 'Needs a browser with WebGPU', pick: () => { if (!navigator.gpu) return; store.set('check', '1'); store.set('check-was', store.get('engine', '')); store.set('engine', ''); store.set('engine-try', ''); location.reload(); } }, { label: 'Speed test', note: 'Finds what slows this device', pick: speedTest }, { label: 'Frame counter', note: FPS.on ? 'At the top of the screen. Tap to hide it' : 'Shows frames a second at the top of the screen', cur: FPS.on, pick: () => { FPS.on = !FPS.on; FPS.list.length = 0; store.set('fps', FPS.on ? 'on' : 'off'); $c('fps').hidden = !FPS.on; } }]));
// Speed test: the same view with one thing left out at a time, so it shows what this very device finds hard
let testing = false;
async function speedTest() {
  if (testing) return; testing = true; closeMenu(); const id = Object.keys(LEVELS).find(q => LEVELS[q] === gfx.level), had = [...gfx.given], out = [], next = () => new Promise(r => requestAnimationFrame(r)), every = gfx.every;
  gfx.setLevel(id, []); const k = gfx.scale, at = { ...gfx.info };      // the full picture, nothing given up, so two engines can be compared
  const drawn = async () => { const n = CPU.all; let t; do t = await next(); while (CPU.all === n); return t; };
  const time = async () => { for (let i = 0; i < 10; i++) await drawn(); const a = []; CPU.n = CPU.sum = 0; let t = await drawn(); for (let i = 0; i < 40; i++) { const n = await drawn(); a.push(n - t); t = n; if (i > 11 && a.reduce((x, y) => x + y, 0) > 3000) break; } a.sort((x, y) => x - y); return 1000 / (a.reduce((x, y) => x + y, 0) / a.length); };
  const flag = n => [() => { gfx.off[n] = true; }, () => { gfx.off[n] = false; }]; let own = 0, chip = null;
  for (const [label, on, un] of [['As it is now', () => { if (engine) engine.timing(true); }, () => { own = CPU.sum / Math.max(1, CPU.n); if (engine && engine.clock && engine.clock.frames) { const c = engine.clock; chip = { all: c.all / c.frames, L: Object.entries(c.sum).map(([n, v]) => [n, v / c.frames]).sort((x, y) => y[1] - x[1]) }; } if (engine) engine.timing(false); }], ['Half the dots', () => gfx.setScale(k * 0.71), () => gfx.setScale(k)], ['Without new shadows', ...flag('shadows')], ['Without beams and mist', ...flag('air')], ['Without trees and grass', ...flag('trees')], ['Without the water mirror', ...flag('mirror')], ['Without the land', () => { terrain.land.visible = false; }, () => { terrain.land.visible = true; }]]) { tell('Speed test: ' + label.toLowerCase()); on(); const f = await time(); un(); out.push({ label: label + ': ' + f.toFixed(0), pick() {}, f }); }
  gfx.setLevel(id, had); testing = false; gfx.fresh(); const mine = engine ? 'gpu' : 'gl', other = engine ? 'gl' : 'gpu'; store.set('speed-' + mine, `${out[0].f.toFixed(0)} at ${at.w} x ${at.h}`); const was = store.get('speed-' + other, '');
  const extra = [{ label: `The program itself: ${own.toFixed(1)} ms a picture`, note: 'Working out the flight and giving the orders', pick() {} }]; if (chip) extra.push({ label: `The graphics chip: ${chip.all.toFixed(1)} ms a picture`, note: chip.L.map(([n, v]) => n + ' ' + v.toFixed(1)).join(', '), pick() {} });
  openMenu($c('bGfx'), [{ label: `Frames a second at ${at.w} x ${at.h}`, note: (engine ? 'New engine (WebGPU). ' : 'Old engine (WebGL). ') + (was ? `The other one had ${was}` : 'A big jump shows what is slow here'), pick() {} }, ...out, ...extra]);
}
$c('bTime').onclick = e => openMenu(e.currentTarget, [{ label: 'Live', note: 'The real time here: ' + clockAt(), cur: gfx.time === 'live', pick: () => setTime('live') }, ...Object.keys(TIMES).map(id => ({ label: TIMES[id].name, cur: gfx.time === id, pick: () => setTime(id) }))]);
// live time: the sun stands where it really stands now, at the airport you are at. On the island it follows your own clock, as if it lay in Bangladesh
let sunT = 0; const placeNow = p => (p ? [p.lat, p.lon] : globe.on && globe.spot ? globe.spot : [24.4, -new Date().getTimezoneOffset() / 4]);
const clockAt = p => { const m = p || (globe.on && globe.spot) ? new Date(Date.now() + Math.round(placeNow(p)[1] / 15) * 36e5).toISOString().slice(11, 16) + ' sun time' : new Date().toTimeString().slice(0, 5); return m; };
function sunNow() { sunT = performance.now(); const [la, lo] = placeNow(); gfx.setSun(gfx.sunAt(Date.now(), la, lo)); }
function setTime(id) { store.set('time', id); if (id === 'live') sunNow(); gfx.setTime(id); }
setInterval(() => { if (gfx.time === 'live' && performance.now() - sunT > 2.4e5) sunNow(); }, 20000);
$c('bWx').onclick = e => openMenu(e.currentTarget, Object.keys(WEATHER).filter(id => id !== 'live' || globe.on).sort((a, b) => (b === 'live') - (a === 'live')).map(id => ({ label: WEATHER[id].name, note: WEATHER[id].note, cur: weather.id === id, pick: () => { setWeather(id); if (id === 'live') { store.set('wxe', 'live'); liveNow(true); } else if (globe.on) store.set('wxe', ''); tell(WEATHER[id].name + (WEATHER[id].wind[0] > 6 ? ': wind ' + Math.round(WEATHER[id].wind[0] * KT) + ' knots' : '')); } })));
$c('bSound').onclick = () => { audio.wake(); audio.set(!audio.on); store.set('sound', audio.on ? 'on' : 'off'); };
$c('bPlane').onclick = e => openMenu(e.currentTarget, PLANE_IDS.map(id => ({ label: PLANES[id].name, note: PLANES[id].note, cur: id === P.id, pick: () => { showSheet(false); setPlane(id); } })).concat(!ride && s.dmg.some(x => x > 0) && !s.crashed && s.wheelsDown && Math.hypot(...s.v) < 2 ? [{ label: 'Repair this plane', note: 'Make it whole again', pick: () => { s.dmg = [0, 0, 0, 0]; tell('Repaired'); } }] : []).concat([{ label: 'Wash this plane', note: 'Rinse off the dirt', pick: () => { washing = 3; fx.wash(); } }]));

addEventListener('keydown', e => {
  if (/INPUT|TEXTAREA/.test(e.target.tagName || '')) return;
  if (e.repeat || e.metaKey || e.ctrlKey || e.altKey) return;
  if (home1.on || atlas.open) return; keys.add(e.code);
  const k = { KeyC: () => act.cam(e.shiftKey ? -1 : 1), KeyR: act.run, KeyT: act.air, KeyG: act.gear, KeyB: act.brake, KeyF: act.flapMore, KeyV: act.flapLess, KeyK: act.spoil, KeyE: act.out,
    BracketLeft: () => set.trim(inp.trim - 0.05), BracketRight: () => set.trim(inp.trim + 0.05), KeyM: () => showSheet(!sheet.classList.contains('on')), KeyP: () => { tell(nav.press('ap')); panel.toggle(true); }, KeyJ: () => $c('bEng').click(), KeyX: () => $c('bRev').click() }[e.code];
  if (k) k();
  if (/^Digit[1-7]$/.test(e.code)) setPlane(PLANE_IDS[+e.code.slice(5) - 1]);
  if (e.code.startsWith('Arrow') || e.code === 'Space') e.preventDefault();
});
addEventListener('keyup', e => keys.delete(e.code));
addEventListener('blur', () => keys.clear());

// The thumb sticks. The dot goes with your thumb, far past the ring: the long way gives small, exact movements.
// Wherever you put the thumb down is the middle. Past the end, the middle comes along, so turning back works at once.
const REACH = 1.3;                  // how far full stick is, in widths of the ring
// The ring comes to where the thumb lands, but it never leaves its own corner (`room`: how many ring widths it may wander).
// box: each direction has its own full travel, so pushing the power up does not take rudder away
function thumb(el, dot, side, reach, begin, move, end, box) {
  let id = null, x0 = 0, y0 = 0; const R = () => Math.max(40, el.offsetWidth * reach()), room = () => (cams.panel ? 0.55 : 1.15);
  const corner = () => { const w = el.offsetWidth, x = el.offsetLeft + w / 2, y = el.offsetTop + w / 2, far = Math.max(0, Math.min(w * room(), Math.abs(innerWidth / 2 - x) - w * 0.75)); return { w, x, y, l: side < 0 ? x : x - far, r: side < 0 ? x + far : x, t: y - w * room() }; };
  const start = (e, on) => {
    if (id !== null) return false; id = e.pointerId; x0 = e.clientX; y0 = e.clientY; const c = corner(); el.style.transform = `translate(${clamp(x0, c.l, c.r) - c.x}px,${clamp(y0, c.t, c.y) - c.y}px)`;
    try { on.setPointerCapture(id); } catch (x) { /* older browsers */ } el.classList.add('held'); begin && begin(e); e.preventDefault(); return true;
  };
  el.addEventListener('pointerdown', e => start(e, el));
  addEventListener('pointermove', e => { if (e.pointerId !== id) return; const r = R(); let x = (e.clientX - x0) / r, y = (e.clientY - y0) / r; const l = Math.hypot(x, y); if (box) { const cx = clamp(x, -1, 1), cy = clamp(y, -1, 1); x0 += (x - cx) * r; y0 += (y - cy) * r; x = cx; y = cy; } else if (l > 1) { x0 += x * r * (1 - 1 / l); y0 += y * r * (1 - 1 / l); x /= l; y /= l; } dot.style.transform = `translate(${x * r}px,${y * r}px)`; move(x, y, e.clientY); });
  const up = e => { if (e.pointerId === id) { id = null; el.classList.remove('held'); el.style.transform = dot.style.transform = ''; end(); } }; addEventListener('pointerup', up); addEventListener('pointercancel', up);
  // does a finger at this spot call the stick?
  return { start, near: (x, y) => { const c = corner(), m = c.w * (cams.panel ? 0.55 : 0.8); return id === null && c.w > 0 && x > c.l - m && x < c.r + m && y > c.t - m && y < c.y + m; } };
}
// right thumb: roll and pitch. It springs back to the middle.
const thumbR = thumb($c('stR'), $c('knR'), 1, () => REACH, null, (x, y) => { stickR.x = x; stickR.y = y; }, () => { stickR.x = stickR.y = 0; });
// left thumb: up and down moves the power and it stays there; left and right is rudder and springs back
let camPush = 0, lastY = null; const slack = x => Math.sign(x) * Math.max(0, Math.abs(x) - 0.12) / 0.88;
const thumbL = thumb($c('stL'), $c('knL'), -1, () => (cams.moves && !sticksFly ? 0.55 : REACH), e => { lastY = e.clientY; atIdle = inp.throttle <= 0; if (!inp.rev) pull = 0; }, (x, y, py) => {
  if (cams.moves && !sticksFly) { rudTouch = x; camPush = y; return; } rudTouch = slack(x); if (lastY === null) { lastY = py; return; } const d = (lastY - py) / ($c('stL').offsetWidth * 1.35); lastY = py;
  // idle is a stop. Let go there and pull down once more, and the lever goes on into reverse
  if (d) powerHand(d); if (inp.rev > 0 || (atIdle && d < 0 && inp.throttle <= 0)) { pull = Math.max(0, pull - d); if (pull > 0.12 || inp.rev > 0) { const no = set.rev(clamp((pull - 0.12) / 0.6, 0, 1)); if (no) { if (P.reverse) tell(no); atIdle = false; } } if (inp.rev > 0 || pull > 0) return; } set.throttle(inp.throttle + d);
}, () => { rudTouch = camPush = 0; }, true);
let pull = 0, atIdle = false, moved2 = 0;
// your hand on the power beats the auto-throttle, as in a real plane
function powerHand(d) { if (!SYS.ap.on || !(SYS.ap.spd || SYS.ap.vnav) || rolling) { moved2 = 0; return; } moved2 += d; if (Math.abs(moved2) < 0.05) return; moved2 = 0; SYS.ap.spd = SYS.ap.vnav = false; tell('Auto-throttle off: the power is yours'); }
// under the power stick: reverse thrust, and the wheel brakes for as long as you hold them
const holdBtn = (id, down, up) => { const b = $c(id); let on = null; b.addEventListener('pointerdown', e => { on = e.pointerId; try { b.setPointerCapture(on); } catch (x) { /* older browsers */ } b.classList.add('on'); down(); e.preventDefault(); }); for (const t of ['pointerup', 'pointercancel', 'lostpointercapture']) b.addEventListener(t, e => { if (on !== e.pointerId) return; on = null; b.classList.remove('on'); up(); }); };
// the brake pad: a light touch brakes softly, slide up for more and down for less
let foot = 0; { const b = $c('bPed'); let id = null, y0 = 0, x0 = 0, f0 = 0; const put = v => { foot = v; b.style.setProperty('--b', Math.round(v * 100) + '%'); txt('tPed', v ? Math.round(v * 100) + '%' : 'slide up for more'); };
  b.addEventListener('pointerdown', e => { id = e.pointerId; y0 = e.clientY; x0 = e.clientX; f0 = 0.4; try { b.setPointerCapture(id); } catch (x) { /* older browsers */ } b.classList.add('on'); put(f0); e.preventDefault(); });
  b.addEventListener('pointermove', e => { if (e.pointerId === id) put(clamp(f0 + ((y0 - e.clientY) + (e.clientX - x0) * 0.5) / 90, 0.08, 1)); });
  for (const t of ['pointerup', 'pointercancel', 'lostpointercapture']) b.addEventListener(t, e => { if (e.pointerId !== id) return; id = null; b.classList.remove('on'); put(0); }); }
 $c('bRev').onclick = () => { if (P.chute) { popChute(); return; } const no = set.rev(inp.rev > 0 ? 0 : 1); pull = inp.rev ? 0.72 : 0; tell(no || (inp.rev ? 'Reverse thrust' : 'Reverse off')); };
// the F-16's brake parachute: pull it after touchdown, drop it at walking pace; the ground crew packs a new one once the plane stands still
let packT = 0;
function popChute() {
  if (P.cobra && !s.wheelsDown) {      // in the air the same button throws the nose up
    const kt = s.ias * KT; if (s.cobra > 0 || s.crashed) return; if (kt < 160) { tell('Too slow for a cobra: 160 to 300 knots'); return; } if (kt > 300) { tell('Too fast for a cobra: slow down below 300 knots'); return; } if ((s.p[1] - env.height(s.p[0], s.p[2])) * FT < 700) { tell('Too low for a cobra: climb above 700 feet'); return; }
    if (SYS.ap.on) SYS.engage(false); inp.gear = 0; inp.cobra = 1; tell('Cobra! Full power when the nose comes down'); return;
  }
  if (s.chute > 0) { s.chuteCut = 1; tell('Parachute dropped'); return; }
  if (s.chuteCut) { tell('The parachute is used up. Stand still and the crew packs a new one'); return; }
  if (!s.wheelsDown) { tell('Only after touchdown'); return; } if (s.ias > P.chute.vmax) { tell(`Too fast: below ${Math.floor(P.chute.vmax * KT / 5) * 5} knots`); return; } if (s.ias < 15) { tell('Too slow for the parachute'); return; }
  inp.chute = 1; tell('Parachute out');
}
const chHook = new THREE.Vector3(), chAir = new THREE.Vector3(), chutes = new Map();
function drawChutes(dt) {
  if (P.chute && s.chuteCut && s.chute === 0) { inp.chute = 0; packT = s.wheelsDown && Math.hypot(s.v[0], s.v[2]) < 0.5 ? packT + dt : 0; if (packT > 12) { packT = 0; s.chuteCut = 0; tell('New parachute packed'); } }
  const one = (key, Q, g, v, open) => { let c = chutes.get(key); if (!c) { if (!open) return; chutes.set(key, c = makeChute(scene)); } chHook.set(...Q.chute.at).applyQuaternion(g.quaternion).add(g.position); const w = env.wind ? env.wind([g.position.x, g.position.y, g.position.z], s.t) : [0, 0, 0]; chAir.set(w[0] - v[0], w[1] - v[1], w[2] - v[2]); c.draw(chHook, chAir, open, env, dt); };
  if (P.chute) one('me', P, me.group, s.v, s.chute); else if (chutes.has('me')) chutes.get('me').clear();
  for (const [id, o] of others) if (o.P.chute) { const d = net.peers.get(id); if (!d) continue; o.ch = d.pc ? Math.min(1, (o.ch || 0) + dt * 0.85) : 0; one(id, o.P, o.plane.group, d.f.slice(3, 6), o.ch); }
  for (const [id, c] of chutes) if (id !== 'me' && !others.has(id)) { c.free(); chutes.delete(id); }
}
addEventListener('contextmenu', e => e.preventDefault());

// on the picture: one finger grabs a cockpit lever or looks around, two fingers zoom, a double tap puts the view back
const fingers = new Map(); let glide = null, main = null, grab = null, moved = 0, tapT = 0, pinch = null, twist = null, knob = null, turned = 0; const tilt2 = () => { const [a, b] = [...fingers.values()]; return Math.atan2(b.y - a.y, b.x - a.x); };
const spread = () => { const [a, b] = [...fingers.values()]; return Math.max(20, Math.hypot(a.x - b.x, a.y - b.y)); };
const hold1 = (id, x, y) => { main = { id, x, y, yaw: look.yaw, pitch: look.pitch }; };
canvas.addEventListener('pointerdown', e => {
  if (touchy && e.pointerType !== 'mouse') for (const t of [thumbL, thumbR]) if (t.near(e.clientX, e.clientY) && !(cams.panel && (cockpit.pick(e.clientX, e.clientY) || cockpit.find(e.clientX, e.clientY))) && t.start(e, canvas)) return;
  try { canvas.setPointerCapture(e.pointerId); } catch (x) { /* older browsers */ } e.preventDefault(); glide = null; fingers.set(e.pointerId, { x: e.clientX, y: e.clientY });
  if (fingers.size === 2) { const [q1, q2] = [...fingers.values()], w = cams.panel && spread() < Math.max(230, innerHeight * 0.3) ? [knob, cockpit.find((q1.x + q2.x) / 2, (q1.y + q2.y) / 2)].find(k => k && k.k === 'a') : null; grab = null; moved = 99; if (w) { twist = { w, a: tilt2(), sum: 0, n: 0 }; knob = null; return; } pinch = { d: spread(), z: look.zoom }; return; } if (fingers.size > 2) return;
  moved = 0; hold1(e.pointerId, e.clientX, e.clientY); grab = cams.panel ? cockpit.pick(e.clientX, e.clientY) : null; if (grab && !crew.reaches(out => cockpit.poke(grab.c.id, out))) { poke(grab.c.id); grab = null; } knob = cams.panel ? cockpit.find(e.clientX, e.clientY) : null; if (knob && grab && !grab.near) knob = null; turned = 0;
  if (grab && !grab.c.toggle) { const v = cockpit.along(grab, e.clientX, e.clientY); if (v !== null) grab.c.set(v); } if (grab && grab.c.id !== 'thr') { const g0 = grab; poke(grab.c.id, null, () => grab === g0); }
});
canvas.addEventListener('pointermove', e => {
  const f = fingers.get(e.pointerId); if (!f) return; f.x = e.clientX; f.y = e.clientY;
  // two fingers on a knob: twist them like on the real thing. One click for every twelve degrees
  if (twist) { if (fingers.size < 2) return; const a = tilt2(); twist.sum += Math.atan2(Math.sin(a - twist.a), Math.cos(a - twist.a)); twist.a = a; const n = Math.trunc(twist.sum / 0.21); if (n !== twist.n) { const w = twist.w; if (!crew.busy) { const t0 = twist; poke(w, null, () => twist === t0); } tell(cockpit.flip(w, n - twist.n)); audio.shot('click', 0.35, 1.5); twist.n = n; } return; }
  if (pinch) { if (fingers.size >= 2) look.zoom = clamp(pinch.z * spread() / pinch.d, 0.4, 8); return; }
  if (!main || main.id !== e.pointerId) return; const dx = e.clientX - main.x, dy = e.clientY - main.y; moved = Math.max(moved, Math.hypot(dx, dy));
  if (grab) { const v = cockpit.along(grab, e.clientX, e.clientY); if (v !== null && (!grab.c.toggle || moved > 8)) grab.c.set(v); return; }
  if (knob && knob.k === 'a' && moved > 6) { const n = Math.trunc((dx - dy) / 9); if (n !== turned) { if (!crew.busy) { const k0 = knob; poke(knob, null, () => knob === k0); } tell(cockpit.flip(knob, n - turned)); audio.shot('click', 0.35, 1.5); turned = n; } return; }      // a knob turns with the finger
  const k = 0.006 / Math.max(1, cams.panel || cams.fov < 62 ? look.zoom : 1); look.yaw = main.yaw + dx * k; const own = cams.inside || cams.mounted || cams.walk; look.pitch = clamp(main.pitch + (own ? -dy : dy) * k, own ? -1.45 : -1.35, own ? 1.35 : 1.3);      // from a seat or a fixed camera you look where the finger goes, all the way round
});
const lift = e => {
  if (!fingers.delete(e.pointerId)) return;
  if (twist) { if (!fingers.size) twist = null; main = null; return; }
  if (pinch) { if (fingers.size < 2) { pinch = null; const [r] = fingers; if (r) hold1(r[0], r[1].x, r[1].y); else main = null; } return; }
  if (!main || main.id !== e.pointerId) return; main = null;
  if (grab) { if (grab.c.toggle && moved <= 8) grab.c.set(grab.c.get() > 0.5 ? 0 : 1); grab = null; return; }
  if (knob && moved < 10) { const w = knob, it = cockpit; poke(w, () => { if (it !== cockpit) return; tell(cockpit.flip(w)); audio.shot('click', 0.5, 1.1); }); knob = null; tapT = 0; return; } knob = null;
  const now = performance.now(); if (moved < 10 && now - tapT < 330 && !cams.walk) { const v = (cams.part && seatView(P.id, cams.part)) || [0, cams.panel ? -0.1 : 0, 1]; look.yaw = Math.atan2(Math.sin(look.yaw), Math.cos(look.yaw)); glide = v; tapT = 0; } else tapT = moved < 10 ? now : 0;
};
canvas.addEventListener('pointerup', lift); canvas.addEventListener('pointercancel', lift);
canvas.addEventListener('wheel', e => { e.preventDefault(); look.zoom = clamp(look.zoom * Math.exp(-e.deltaY * 0.0015), 0.4, 8); }, { passive: false });

// while the sticks move a camera, the plane keeps its height, speed and heading by itself
let hold = null;
let apH = null;
function holdLevel(dt, sel) {
  const a = attitude(s), begin = () => ({ alt: s.p[1], v: Math.max(s.ias, P.vApp * 1.12), tp: a.pitch, p: a.pitch, b: a.bank }); if (sel) apH = apH || begin(); else hold = hold || begin();
  inp.yaw = 0; const h = sel ? apH : hold, d = Math.max(dt, 1e-3), rb = (((a.bank - h.b + 540) % 360) - 180) / d, rp = (a.pitch - h.p) / d; h.b = a.bank; h.p = a.pitch;
  if (s.wheelsDown) { inp.pitch = inp.roll = 0; h.alt = s.p[1]; h.v = P.vApp * 1.15; return; }
  // look ahead for hills: climb over them, and turn towards the lower side if they are too high to clear
  let need = 0, side = 0; const sp = Math.max(30, Math.hypot(s.v[0], s.v[2])), hx = s.v[0] / sp, hz = s.v[2] / sp;
  if (sel) { h.alt = sel.alt; if (sel.v) h.v = sel.v; } else for (const T of [6, 14, 24, 36, 50]) { const L = sp * T, g = env.height(s.p[0] + hx * L, s.p[2] + hz * L) + 170; need = Math.max(need, g); if (g > s.p[1] + T * 6) side = 1; }
  if (side && !sel) { const probe = a2 => { const c = Math.cos(a2), n = Math.sin(a2); let m = 0; for (const T of [12, 25, 40]) m = Math.max(m, env.height(s.p[0] + (hx * c - hz * n) * sp * T, s.p[2] + (hz * c + hx * n) * sp * T)); return m; }; if (!h.turn) h.turn = probe(0.9) < probe(-0.9) ? 1 : -1; } else h.turn = 0;
  if (!sel) h.alt = Math.max(h.alt, need); const bank = sel ? sel.bank(a) : h.turn * 27;
  // steady hands: pitch and power each get a quick part (now) and a slow part (what it settles on)
  // a jet with a burner lights it when it cannot get to its speed without, and then climbs as steeply as the speed allows
  const fast = P.kind === 'fighter', lag = sel && sel.v ? sel.v - s.ias : 0; if (fast && sel && P.thrustAB) { h.lag = lag > 5 && inp.throttle > 0.83 ? (h.lag || 0) + d : lag < 1.5 ? 0 : h.lag || 0; h.hot = h.lag > 2.5 || (h.hot && inp.throttle > 0.86 && lag > -2); } const rise = fast ? (h.hot ? 70 : 40) : P.reheat && s.p[1] > 8000 ? 20 : 14, vs = sel && sel.vs !== null ? sel.vs : clamp((h.alt - s.p[1]) * 0.12, sel ? (P.kind === 'prop' ? -4 : -9) : -5, P.kind === 'prop' ? 4 : sel ? rise : 11), up1 = sel && h.v && vs > 1 && inp.throttle > 0.93 ? vs * clamp((s.ias - h.v + 13) / 11, h.hot ? -0.05 : 0.2, 1) : vs, ev = clamp(up1 - s.v[1], -8, 8), k = 60 / Math.max(40, s.ias), acc = (s.ias - (h.v0 ?? s.ias)) / d; h.v0 = s.ias; h.acc = (h.acc || 0) + (acc - (h.acc || 0)) * Math.min(1, dt * 2);
  const fl = sel && sel.flare; h.tp = clamp(h.tp + ev * dt * (fl ? 0.75 : 0.22) * k, -10, fast ? 17 : 13); if (h.th === undefined) h.th = Math.max(inp.throttle, fast ? 0.3 : 0.4);
  const want = clamp(h.tp + ev * (fl ? 1.9 : 0.9) * k, -12, fast ? 19 : 14), slow = h.v - s.ias, top = fast && !h.hot ? 0.85 : 1; h.th = clamp(h.th + slow * dt * 0.006, 0.02, top);
  inp.roll = clamp((bank - a.bank) * 0.022 - rb * 0.014, -0.7, 0.7); inp.pitch = clamp((want - a.pitch) * (fl ? 0.15 : 0.09) - rp * (fl ? 0.05 : 0.035), -0.6, 0.6);
  if (!sel || sel.v) set.throttle(inp.throttle + clamp(clamp(h.th + slow * 0.035 - h.acc * 0.12 + ev * 0.02, 0, top) - inp.throttle, -dt * 0.4, dt * 0.4));
}

const curve = x => Math.sign(x) * Math.abs(x) ** 1.35;   // small stick moves give fine control
function readControls(dt) {
  const k = (a, b) => (keys.has(a) ? 1 : 0) - (keys.has(b) ? 1 : 0), ease = (v, t) => v + clamp(t - v, -dt * 3.2, dt * 3.2);
  if (cams.moves && !sticksFly) {
    const p = cams.pad, kw = cams.walk && !keys.has('ShiftLeft') ? 0.85 : 1; p.lx = clamp(rudTouch + k('KeyD', 'KeyA') * kw, -1, 1); p.ly = clamp(camPush + k('KeyS', 'KeyW') * kw, -1, 1); p.rx = clamp(curve(stickR.x) + k('ArrowRight', 'ArrowLeft'), -1, 1); p.ry = clamp(curve(stickR.y) + k('ArrowDown', 'ArrowUp'), -1, 1);
    kb.pitch = kb.roll = kb.yaw = 0; if (SYS.ap.on) inp.pitch = inp.roll = inp.yaw = 0; else if (!flock.helps && !arms.steering && !meet.steering) holdLevel(dt); if (sim.auto) Object.assign(inp, sim.auto); return;
  }
  hold = null; Object.assign(cams.pad, { lx: 0, ly: 0, rx: 0, ry: 0 });
  kb.pitch = ease(kb.pitch, k('ArrowDown', 'ArrowUp')); kb.roll = ease(kb.roll, k('ArrowRight', 'ArrowLeft')); kb.yaw = ease(kb.yaw, k('KeyD', 'KeyA'));
  inp.pedal += (Math.max(foot, keys.has('Space') ? 1 : 0) - inp.pedal) * (1 - Math.exp(-dt * 9)); if (inp.pedal < 0.01) inp.pedal = 0; if (inp.rev && (!s.wheelsDown || rollSpeed() < REV_OFF + 1.5)) { inp.rev = 0; pull = 0; if (s.wheelsDown) tell('Slow enough: reverse is closed. Use the brakes'); }
  const th = k('KeyW', 'KeyS'); if (th) powerHand(th * dt * 0.6); if (th) set.throttle(inp.throttle + th * dt * 0.6);
  const e = 1 - Math.exp(-dt * 24); hand.y += (curve(stickR.y) - hand.y) * e; hand.x += (curve(stickR.x) - hand.x) * e; hand.r += (rudTouch - hand.r) * e;      // a hand, not a switch: letting go is quick but never a jerk
  inp.pitch = clamp(hand.y * (0.72 + 0.28 * Math.abs(hand.y)) + kb.pitch, -1, 1); inp.roll = clamp(hand.x + kb.roll, -1, 1); inp.yaw = clamp(hand.r + kb.yaw, -1, 1);
  if (sim.auto) Object.assign(inp, sim.auto);   // tests fly the plane through here
}

// ---------- other players ----------
const others = new Map();    // peer label -> { plane, tag, type }
const COLOURS = [0x2f7de1, 0x2faf5b, 0xd43f6a, 0x8a55d6, 0x18a8a8, 0xe0b400];
// the real Earth: flying there, and finding friends who are somewhere else on it
const globe = makeGlobe({ gfx, terrain, airports, trees: () => trees, camera, s, onPorts: () => { for (const t of portTags) t.remove(); portTags = AIRPORTS.map(() => tagFor('ap')); mark(); }, onMove(move) { for (const v of [s.p, pp]) { const [x, z] = move(v[0], v[2]); v[0] = x; v[2] = z; } cams.shift(move); nav.forget(); ways.move(move); if (flock) flock.move(move); if (arms) arms.move(move); if (stand) [stand.x, stand.z] = move(stand.x, stand.z); port.shift(move); yardFor = null; if (!s.wheelsDown) { port.place('moved', null, null, null); yard.list.forEach(v => { v.on = false; yard.pose(v); }); } fx.clear(); for (const d of net.peers.values()) settle(d); net.tracks.clear(); } });
// ---------- parking stands, taxiways, runways, and the way to somewhere else ----------
const ways = makeStands({ scene }), nav = makeNav({ s, inp, sys: SYS, plane: () => P, globe, wind: () => WEATHER[weather.id].wind, tell: t => tell(t), KT, FT }); SYS.press = nav.press;
// the green line from here to the start of a runway (E), or to a stand
let bound = null; function taxiTo(to) { bound = to; if (!to) { ways.hide(); return false; } const a = to.a || port0(), L = ways.way(a, s.p[0], s.p[2], to.dx !== undefined && to.len ? { x: to.x + to.dx * 60, z: to.z + to.dz * 60 } : to); if (!L) { ways.hide(); return false; } if (to.len) { const n = L.length - 1; L.push([to.x + to.dx * 130, to.z + to.dz * 130]); } ways.show([[s.p[0], s.p[2]], ...L]); return true; }
// the tug: pushes you back off a stand, along the green line, until you can roll forward
const atStand = () => stand && Math.hypot(s.p[0] - stand.x, s.p[2] - stand.z) < 25 ? stand : null;
// the line the tail follows by itself: back along the green line, then past the corner, so the nose points the way you will taxi
function pushLine() {
  const q = ways.path, h = attitude(s).heading * Math.PI / 180, f = [Math.sin(h), -Math.cos(h)]; let L = [[s.p[0], s.p[2]]]; const len = P.length;
  if (q && stand && stand.in && q.length > 2) { let i = 1, gone = 0; while (i < q.length - 1) { const a = q[i - 1], b = q[i], l = Math.hypot(b[0] - a[0], b[1] - a[1]) || 1; if (((b[0] - a[0]) * f[0] + (b[1] - a[1]) * f[1]) / l > -0.5 && gone > len * 0.4) break; gone += l; if (l > 0.5) L.push(b); i++; } const c = L[L.length - 1], n = ways.along(c[0], c[1], len * 0.9); if (n) { const g = [Math.sin(n.hdg * Math.PI / 180), -Math.cos(n.hdg * Math.PI / 180)], far = [c[0] - g[0] * len * 1.15, c[1] - g[1] * len * 1.15]; if (env.paved(c[0] - g[0] * len * 0.6, c[1] - g[1] * len * 0.6)) L.push(far); else L.push([c[0] - f[0] * len * 0.35, c[1] - f[1] * len * 0.35]); } } else L.push([s.p[0] - f[0] * len * 1.6, s.p[2] - f[1] * len * 1.6]);
  return L;
}
function untug(t, brake = 1) { const was = tug; tug = null; if (brake) inp.brake = 1; if (was && !was.by) yard.auto(false); if (t) tell(t); }
// L: the way for the tail. h: how the plane shall stand at the end (only known for a plan)
function pushBack(L = null) {
  if (tug) { untug('Tug away. Parking brake on'); return; } if (!s.wheelsDown || Math.hypot(...s.v) > 1.2) { tell('Stop first'); return; }
  tug = { L: Array.isArray(L) ? L : pushLine(), i: 1, v: 0 }; inp.brake = 0; set.throttle(0); audio.shot('lock', 0.6, 0.8); yard.auto(true); tell('Pushing back');
}
// how the plane is moved while a tug holds its nose wheel: by the plan, by me in the tug, or by a friend in the tug
function towing(dt) {
  const a = attitude(s).heading * Math.PI / 180, f = [Math.sin(a), -Math.cos(a)], V = s.v[0] * f[0] + s.v[2] * f[1]; let want = 0, steer = 0;
  if (inp.throttle > 0.12 || inp.brake) { const by = tug.by; if (by === 'me') yard.unhook(); untug(by && by !== 'me' ? 'You let go of the tug' : 'Tug away', 0); noTow = performance.now() + 6000; return; }
  if (tug.by) { const w = tug.by === 'me' ? yard.pull : tug.pull; if (!w) { untug('Unhooked. Parking brake on'); return; } [want, steer] = w; }
  else {
    // look a little ahead along the way back, and turn the nose wheel so that the tail goes there
    const L = tug.L; let bd = 1e9, bi = tug.i, bt = 0; for (let i = tug.i; i < Math.min(L.length, tug.i + 4); i++) { const p = L[i - 1], q = L[i], ex = q[0] - p[0], ez = q[1] - p[1], l2 = ex * ex + ez * ez || 1, t = clamp(((s.p[0] - p[0]) * ex + (s.p[2] - p[1]) * ez) / l2, 0, 1), d = Math.hypot(p[0] + ex * t - s.p[0], p[1] + ez * t - s.p[2]); if (d < bd - 1e-6) { bd = d; bi = i; bt = t; } } tug.i = bi;
    let left = -bt * Math.hypot(L[bi][0] - L[bi - 1][0], L[bi][1] - L[bi - 1][1]); for (let i = bi; i < L.length; i++) left += Math.hypot(L[i][0] - L[i - 1][0], L[i][1] - L[i - 1][1]);
    if (left < 0.5 || (left < 2.5 && Math.abs(V) < 0.15 && tug.v < -0.2 && (tug.lag = (tug.lag || 0) + dt) > 4)) { untug('Push back done. Parking brake is on'); if (bound) taxiTo(bound); return; }
    const wb = P.wheelbase || 6, look = Math.max(6, wb * 0.62); let go = look, i = bi, t = bt, gx, gz; for (;;) { const p = L[i - 1], q = L[i], l = Math.hypot(q[0] - p[0], q[1] - p[1]) || 1, r = l * (1 - t); if (go <= r || i === L.length - 1) { const k = t + go / l; gx = p[0] + (q[0] - p[0]) * k; gz = p[1] + (q[1] - p[1]) * k; break; } go -= r; i++; t = 0; }
    gx -= s.p[0]; gz -= s.p[2]; const d = Math.atan2(-f[0] * gz + f[1] * gx, -f[0] * gx - f[1] * gz); steer = clamp(-Math.atan(2 * wb * Math.sin(d) / Math.hypot(gx, gz)) / (noseAngle(P, Math.abs(V)) * Math.PI / 180), -1, 1); want = -Math.min(2.9, Math.sqrt(0.7 * Math.max(0, left - 0.4)) + 0.25);
  }
  const hand1 = tug.by === 'hand', most = hand1 ? 0.42 : 1.2; if (hand1) tug.v = want; else tug.v += clamp(want - tug.v, -0.55 * dt, 0.7 * dt); const push = clamp((tug.v - V) * 2.5, -most, most) * dt; s.v[0] += f[0] * push; s.v[2] += f[1] * push; if (!hand.r || tug.by) inp.yaw = steer; inp.pedal = 0;
}
let noTow = 0;
// is anybody else moving my plane? a friend in a tug, hooked on to my nose wheel
function towedBy() {
  if (ride) return; const d = [...net.peers.values()].find(q => q.vh && q.vh[0] === 0 && q.vh[7] === net.luck && !q.far); if (d && !tug && performance.now() > noTow && s.wheelsDown && Math.hypot(...s.v) < 1.5) { tug = { by: d.r, v: 0, pull: [0, 0] }; inp.brake = 0; set.throttle(0); audio.shot('lock', 0.6, 0.8); tell(called(d) + ' has hooked a tug on to your plane'); }
  if (tug && tug.by && tug.by !== 'me' && tug.by !== 'hand') tug.pull = d ? [-clamp(d.vh[4], -2.4, 3), clamp(d.vh[8], -1, 1)] : null; if (yard.pull && yard.tug.hook.me && !tug) { tug = { by: 'me', v: 0 }; inp.brake = 0; set.throttle(0); }
}
// ---- the yard: tug, stairs and jet bridges round the stand you start from ----
const others1 = () => [...net.peers.entries()].filter(([, d]) => !d.far && !d.rd && !d.down && Math.hypot(d.f[3], d.f[5]) < 3).map(([k, d]) => ({ id: k, r: d.r, P: PLANES[d.plane] || PLANES.c172, g: others.has(k) ? others.get(k).plane.group : null })).filter(o => o.g);
const yard = makeVehicles({ scene, env, plane: () => P, model: () => me, tell: t => tell(t), shot: (...a) => audio.shot(...a), stick: () => { const p = cams.pad, k = v => (Math.abs(v) < 0.1 ? 0 : v); return { x: k(p.lx), y: k(-p.ly) }; }, still: () => s.wheelsDown > 0 && Math.hypot(...s.v) < 1 && !s.crashed, planes: others1,
  free(v, x, z) { if (!crew.on) return true; if (!v) return !crew.blocked(x, z); const c = Math.cos(v.h), n = Math.sin(v.h), w = v.k === 'tug' ? 1.2 : 1, a = v.k === 'tug' ? 2.6 : 3.9; for (const [p, q] of [[-w, a], [w, a], [-w, 0], [w, 0], [-w, -a], [w, -a]]) if (crew.blocked(x + c * p + n * q, z + n * p - c * q)) return false; return true; } });
// the jet bridges: one at every gate of the island, and one at your own stand on a real airport
function gatesOf(a, S) {
  if (!a.real) { const L = ways.all(a).filter(q => q.kind === 'airliner'), h = Math.atan2(a.dz, a.dx); return L.map(q => { const [x, z] = q.at(q.al + 19, 394); return { x, z, out: h, a: h, ext: 16.6, name: q.name.replace('Gate ', ''), pier: Math.abs(q.al + 19 - 300) < 270 ? 46 : 0 }; }); }
  if (!S || !S.in || P.kind !== 'airliner' || P.mil) return []; const n = P.length * 0.47 + 9, h = Math.atan2(-S.dx, S.dz), x = S.x + S.dx * n + S.dz * 19, z = S.z + S.dz * n - S.dx * 19, B = termOf(a); let pier = 13;
  // the bridge leads into the terminal when the plane's nose points at it. Otherwise there are steps, and a ride to the entrance
  if (B) { const ix = Math.sin(B.h), iz = -Math.cos(B.h), k = S.dx * ix + S.dz * iz, t = ((B.x - x) * ix + (B.z - z) * iz) / Math.max(0.2, k), u = (x + S.dx * t - B.x) * Math.cos(B.h) + (z + S.dz * t - B.z) * Math.sin(B.h); if (k < 0.93 || t < 1.5 || t > 95 || Math.abs(u) > B.L / 2 - 5 || Math.abs(u - B.well.u) < 5) return []; pier = t - 1; }
  return [{ x, z, out: h, a: h, ext: 16.6, name: S.name.replace(/^(Stand|Gate) /, ''), pier }];
}
// the terminal of a real airport, in the world's numbers
function termOf(a) { const T = a.real && a.real.term; if (!T) return null; const q = a.real, x = q.ox + T.x * q.sc, z = q.oz + T.z * q.sc, c = Math.cos(T.h), n = Math.sin(T.h), u = T.well; return { key: a.code + '/' + a.name, x, z, y: T.y + 4.45, h: T.h, L: T.L, D: T.D, name: townOf(q.p), code: a.code, well: { u, w: 6.4, v0: 7.5, v1: 16.5 }, piers: T.piers, kind: T.dac ? 'dac' : '' }; }
function setYard(a) { const S = stand || ways.pick(a, P, () => true, 0.4); if (!S) { yard.list.forEach(v => { v.on = false; yard.pose(v); }); if (a.real) port.place(a.code + ' no stand', null, null, null, termOf(a)); return; } S.dx = Math.sin(S.hdg * Math.PI / 180); S.dz = -Math.cos(S.hdg * Math.PI / 180); yard.atStand(S, P, gatesOf(a, S)); setPort(a, S); yardFor = a.real ? [a.code, S.x, S.z] : null; }
// ---- the hall, the tower and the wash bay of this airport ----
const port = makePort({ scene, env }), isleTerm = () => { const a = AIRPORTS[0], x = a.x + a.dx * 300 - a.dz * 441, z = a.z + a.dz * 300 + a.dx * 441; return { key: 'isle', x, z, y: env.height(x, z) + 4.45, h: Math.atan2(-a.dz, -a.dx), L: 560, D: 40, name: a.name, code: '', well: { u: 7, w: 6.4, v0: 7.5, v1: 16.5 }, piers: [] }; };
function setPort(a, S) {
  if (!a.real) {
    const i = AIRPORTS.indexOf(a), at = (al, ac) => [a.x + a.dx * al - a.dz * ac, a.z + a.dz * al + a.dx * ac], h = Math.atan2(-a.dz, -a.dx); if (i) { port.place('none', null, null, null); return; }
    const [x, z] = at(300, 441), [tx, tz] = at(-190, 452), [wx, wz] = at(-620, 268), b = yard.bridges[0], B = isleTerm(); if (b) { b.y0 = B.y - b.y; yard.pose(b); } port.place('isle', { x, z, y: B.y, h, len: B.L, term: true, gates: ways.all(a).filter(q => q.kind === 'airliner' && Math.abs(q.al + 19 - 300) < 270).map(q => ({ x: 300 - (q.al + 19), name: q.name.replace('Gate ', '') })), way: { well: B.well, D: B.D, both: true } }, { x: tx, z: tz, h }, { x: wx, z: wz, h }, B); return;
  }
  // on a real airport: a small hall behind the bridge of your own stand, and a tower on a free spot not far away. Both are our own
  const b = yard.bridges[0], houses = (a.real.plan || {}).houses || [], sc = a.real.sc, X = v => a.real.ox + v * sc, Z = v => a.real.oz + v * sc; let H = null; const inside = (P2, x, z) => { let c = false; for (let i = 0, j = P2.length - 2; i < P2.length; j = i, i += 2) { const xi = X(P2[i]), zi = Z(P2[i + 1]), xj = X(P2[j]), zj = Z(P2[j + 1]); if ((zi > z) !== (zj > z) && x < (xj - xi) * (z - zi) / (zj - zi) + xi) c = !c; } return c; }, wallNear = (x, z, r) => houses.some(q => { for (let i = 0; i < q.length; i += 2) if (Math.hypot(X(q[i]) - x, Z(q[i + 1]) - z) < r) return true; return inside(q, x, z); });
  const B = termOf(a);
  if (B) { const g = []; if (b) { const L = b.gate.pier + 1, x = b.x + Math.sin(b.out + Math.PI) * L, z = b.z - Math.cos(b.out + Math.PI) * L; g.push({ x: (x - B.x) * Math.cos(B.h) + (z - B.z) * Math.sin(B.h), name: b.gate.name }); } H = { x: B.x, z: B.z, y: b ? b.y + b.y0 : B.y, h: B.h, len: B.L, gates: g, food: 0, kind: B.kind, term: true, way: { well: B.well, D: B.D, both: true } }; if (b) { b.y0 = B.y - b.y; yard.pose(b); } H.y = B.y; }
  else if (b) { const h = b.out + Math.PI, L = b.gate.pier + 1, x = b.x + Math.sin(h) * L, z = b.z - Math.cos(h) * L; H = { x, z, y: b.y + b.y0, h, len: 84, gates: [{ x: 0, name: b.gate.name }], outside: !wallNear(x + Math.sin(h) * 16, z - Math.cos(h) * 16, 26), food: 0 }; }
  let T = null; const g0 = env.height(S.x, S.z); for (let r = 95; r < 420 && !T; r += 45) for (let k = 0; k < 14 && !T; k++) { const q = k / 14 * Math.PI * 2 + r, x = S.x + Math.sin(q) * r, z = S.z - Math.cos(q) * r; if ([[0, 0], [9, 0], [-9, 0], [0, 9], [0, -9]].some(([u, w]) => env.paved(x + u, z + w)) || Math.abs(env.height(x, z) - g0) > 2.5 || env.isWater(x, z) || wallNear(x, z, 16) || (H && Math.hypot(x - H.x, z - H.z) < 75) || ways.all(a).some(q => Math.hypot(X(q.x) - x, Z(q.z) - z) < 60)) continue; T = { x, z, h: Math.atan2(x - S.x, -(z - S.z)) }; }
  port.place([a.code, S.name, H ? 1 : 0, Math.round(S.x), Math.round(S.z)].join(), H, T, null, B);
}
// what the screens in the tower show: a radar picture, the airport from above, and who is here
function towerScreen(i, g, w, h) {
  const all = [...net.peers.values()].filter(d => !d.far && !d.rd && !d.mn).map(d => ({ x: d.f[0], y: d.f[1], z: d.f[2], v: Math.hypot(d.f[3], d.f[5]), name: d.n || (PLANES[d.plane] || PLANES.c172).short, P: PLANES[d.plane] || PLANES.c172 })).concat([{ x: s.p[0], y: s.p[1], z: s.p[2], v: Math.hypot(s.v[0], s.v[2]), name: P.short, P }]), T = port.tower; if (!T) return; g.setTransform(1, 0, 0, 1, 0, 0); g.fillStyle = '#04130d'; g.fillRect(0, 0, w, h); g.textBaseline = 'middle';
  if (i === 0) { const c = [w / 2, h / 2], k = h / 2 / 15000; g.strokeStyle = 'rgba(60,220,130,.45)'; g.lineWidth = 1.5; for (const r of [5, 10, 15]) { g.beginPath(); g.arc(...c, r * 1000 * k, 0, 7); g.stroke(); } g.strokeStyle = '#8ef0b8'; g.lineWidth = 3; for (const a of AIRPORTS.slice(0, 3)) for (const q of nav.ends(a)) { const x = c[0] + (q.x - T.x) * k, z = c[1] + (q.z - T.z) * k; g.beginPath(); g.moveTo(x, z); g.lineTo(x + q.dx * q.len * k, z + q.dz * q.len * k); g.stroke(); } const t = performance.now() / 4000 % 1 * Math.PI * 2; g.strokeStyle = 'rgba(90,255,160,.7)'; g.lineWidth = 2; g.beginPath(); g.moveTo(...c); g.lineTo(c[0] + Math.sin(t) * h, c[1] - Math.cos(t) * h); g.stroke(); g.font = '600 17px system-ui'; for (const o of all) { const x = c[0] + (o.x - T.x) * k, z = c[1] + (o.z - T.z) * k; if (x < 4 || z < 4 || x > w - 4 || z > h - 4) continue; g.fillStyle = '#eaffef'; g.fillRect(x - 4, z - 4, 8, 8); g.textAlign = 'left'; g.fillText(o.name, x + 9, z - 8); g.fillText(Math.max(0, Math.round((o.y - T.y) * FT / 100)) + ' ' + Math.round(o.v * KT), x + 9, z + 10); } }
  else if (i === 1) gmap.paint(g, w, h, { x: T.x, z: T.z, k: 0.16, turn: 0 });
  else { g.fillStyle = '#0b1420'; g.fillRect(0, 0, w, h); g.fillStyle = '#ffc13d'; g.font = '700 26px system-ui'; g.textAlign = 'left'; g.fillText('In the sky', 18, 26); g.textAlign = 'right'; g.fillText(new Date().toTimeString().slice(0, 5), w - 18, 26); const W2 = WEATHER[weather.id].wind; g.font = '600 21px system-ui'; g.fillStyle = '#9fd0ff'; g.textAlign = 'left'; g.fillText(`Wind ${String(Math.round(W2[2] / 10) * 10 || 360).padStart(3, '0')}° ${Math.round(W2[0] * KT)} kt, ${WEATHER[weather.id].name.toLowerCase()}`, 18, 60); all.slice(0, 7).forEach((o, k) => { g.fillStyle = k % 2 ? '#101c2b' : '#0d1725'; g.fillRect(10, 80 + k * 33, w - 20, 31); g.fillStyle = '#eef4fa'; g.textAlign = 'left'; g.fillText(o.name, 18, 96 + k * 33); g.textAlign = 'right'; g.fillText(o.y - env.height(o.x, o.z) < 12 ? 'ground' : Math.round((o.y - T.y) * FT / 100) * 100 + ' ft', w - 18, 96 + k * 33); }); }
}
// ---- the lift, working in the tower, and the steps for it ----
const inTower = () => (crew.on && !crew.walker.cab ? port.inTower(crew.walker.x, crew.walker.y + 0.3, crew.walker.z) : 0);
$c('bLift').onclick = () => { const T = port.tower, up = inTower() !== 2; fade(() => { const [x, z] = port.back(T, up ? -1.0 : 0, up ? 2.6 : -1.9); crew.setAt(x, T.y + (up ? T.H : 0.18), z, up ? -T.h + Math.PI : -T.h); if (!up) setWork(false); hudT = 0; }); };
function setWork(v) { if (atWork === v) return; atWork = v; tell(v ? 'You are the tower now. Hold Talk and read the lines out loud' : 'You left the tower. It answers by itself again', 4); if (v) lines.on = true; hudT = 0; }
$c('bWork').onclick = e => { if (!atWork) { setWork(true); return; } openMenu(e.currentTarget, [{ label: lines.on ? 'Hide the lines' : 'Show the lines', note: 'What to say on the radio, friend by friend', pick: () => { lines.on = !lines.on; hudT = 0; } }, { label: 'Stop working here', note: 'The tower answers by itself again', pick: () => setWork(false) }]); };
// what a friend's plane is doing, seen from the tower: it decides which lines are offered
const upBefore = new Map(); function seenFrom(d) {
  const [x, y, z] = d.f, vx = d.f[3], vy = d.f[4], vz = d.f[5], v = Math.hypot(vx, vz), low = y - env.height(x, z) < 12, A = port0(), far = Math.hypot(x - A.x, z - A.z), out = (startEnd(A) || {}).name || '36', busy = onRw(d), I = { out, in: out, wind: WEATHER[weather.id].wind, hour: new Date().getHours(), busy, busy2: busy, landed: false, now: '' };
  let on = null, coming = null; for (const q of nav.ends(A)) { const dx = x - q.x, dz = z - q.z, al = dx * q.dx + dz * q.dz, off = Math.abs(dz * q.dx - dx * q.dz); if (al > -60 && al < q.len + 60 && off < q.wid / 2 + 6) on = q; if (al < 300 && off < 260 - al * 0.12 && v > 5 && (vx * q.dx + vz * q.dz) / v > 0.8) coming = q; } if (!low) upBefore.set(d.r, 1); else if (v < 1.5 && !on) upBefore.delete(d.r); I.landed = !!upBefore.get(d.r); if (coming) I.in = coming.name;
  if (low) {
    const at = ways.all(A).some(q => { let X, Z; if (q.at) [X, Z] = q.at(q.al, q.ac ?? q.nose - 32); else { X = A.real.ox + q.x * A.real.sc; Z = A.real.oz + q.z * A.real.sc; } return Math.hypot(X - x, Z - z) < 22; });
    if (on) { I.now = v > 25 ? 'rolling on the runway' : I.landed ? 'landed, on the runway' : 'on the runway'; return [v > 25 || I.landed ? 'roll' : 'runway', I]; } if (at && v < 1) { I.now = 'parked'; return ['stand', I]; } I.now = v < 1.5 ? 'waiting' : 'taxiing'; return [v < 1.5 ? 'wait' : 'taxi', I];
  }
  const km = far < 9500 ? (far / 1000).toFixed(1) : Math.round(far / 1000); if (vy > 2 && far < 15000 && !coming) { I.now = 'climbing out'; return ['climb', I]; } if (coming && far < 14000 && vy < 1.5) { I.now = 'on final, ' + km + ' km out' + (busy ? '. The runway is not free' : ''); return ['final', I]; } I.now = km + ' km away'; return [far < 26000 ? 'near' : 'away', I];
}
var lines = makeLines({ box: $c('twr'), x: { friends: () => [...net.peers.values()].filter(d => !d.far && !d.mn && !d.rd), state: seenFrom, called: d => called(d), clip: (d, k) => { audio.wake(); radio.load(); atc.give(d, k); } } });
// ---- something to drink or to eat, held in the hand ----
let item = null, sipT = 0, sold = 0; const HB = new THREE.Matrix4(), hx = new THREE.Vector3(), hy = new THREE.Vector3(), hz = new THREE.Vector3(); const mkItem = (kind, cold) => { const S = makeSolid(); if (kind === 'coffee') S.tube('gloss', cold ? 0xe0a030 : 0xf3efe6, 0.041, 0.030, 0.115, 0, 0, 0, null, 18).tube('gloss', cold ? 0xf4f6f6 : 0x3a2a20, 0.043, 0.043, 0.012, 0, 0.062, 0, null, 18).tube('cloth', cold ? 0xf4f6f6 : 0x8a6242, 0.0385, 0.0345, 0.045, 0, 0.002, 0, null, 18); else S.tube('cloth', 0xd9a860, 0.028, 0.030, 0.10, 0, 0.055, 0, null, 14).ball('cloth', 0x6f9a42, 0.022, 0.004, 0.107, 0, 0.5).ball('cloth', 0xb5522c, 0.016, -0.01, 0.108, 0.008, 0.5).tube('gloss', 0xf4f1ea, 0.033, 0.026, 0.10, 0, -0.015, 0, null, 14); return S.done(false); };
const REST2 = { w: [0.20, 1.23, -0.37], f: [-0.35, 0.12, -0.93], n: [-0.92, 0.05, 0.36] }, LIPS = { w: [0.115, 1.43, -0.315], f: [-0.93, 0.10, 0.18], n: [0.10, -0.50, 0.85] }, GRIP = [30, 8, 22, 26, 38, 46, 22, 42, 50, 24, 46, 54, 26, 50, 56, 28, 0, 0, 0, 0], hold2 = { hands: { R: { w: [0, 0, 0], f: [0, 0, 0], n: [0, 0, 0], g: GRIP } }, bend: undefined };
function carrying(m, dt) {
  if (!item) return null; if (sipT > 0) { sipT = Math.max(0, sipT - dt); if (sipT === 0) { item.left--; if (!item.left) { tell(item.kind === 'coffee' ? 'Finished. There are bins along the glass' : 'All gone. That was good'); if (item.kind !== 'coffee') { dropItem(); return null; } } } }
  const t = 1 - sipT / 2.4, k0 = sipT > 0 ? clamp(Math.min(t / 0.32, (1 - t) / 0.30), 0, 1) : 0, k = k0 * k0 * (3 - 2 * k0), R = hold2.hands.R; for (const q of ['w', 'f', 'n']) for (let i = 0; i < 3; i++) R[q][i] = REST2[q][i] + (LIPS[q][i] - REST2[q][i]) * k; R.w[1] += Math.sin(Math.PI * k) * 0.02;
  const h = m.hand('R'); if (h && item.mesh.parent !== h.bone) h.bone.add(item.mesh); if (h) { hz.copy(h.palm); hy.crossVectors(h.d, hz).normalize(); hx.crossVectors(hy, hz).normalize(); HB.makeBasis(hx, hy, hz); item.mesh.quaternion.setFromRotationMatrix(HB); item.mesh.position.copy(h.d).multiplyScalar(0.092).addScaledVector(h.palm, item.kind === 'coffee' ? 0.052 : 0.042).addScaledVector(hy, 0.008); } return hold2;
}
function dropItem() { if (item) { item.mesh.removeFromParent(); item = null; } sipT = 0; hudT = 0; }
$c('bTake').onclick = e => { const q = atSpot; if (!q) return; if (q.kind === 'bin') { if (item) { dropItem(); tell('Thrown away'); } return; } openMenu(e.currentTarget, q.list.map(n => ({ label: n, note: q.name, pick: () => { dropItem(); const kind = q.kind; item = { kind, name: n, left: kind === 'coffee' ? 5 : 4, mesh: mkItem(kind, q.cold) }; sold++; tell(n + '. Enjoy'); hudT = 0; } }))); };
$c('bEat').onclick = () => { if (item && sipT <= 0 && item.left > 0) sipT = 2.4; };
let atSpot = null;
// ---- pushing a light plane by hand: from behind a wing strut, or from the nose ----
const SHOVE = { c172: [{ at: [-1.72, 0.62], face: 0, hands: [[-0.16, 1.24, -0.52], [0.16, 1.30, -0.50]], name: 'Push the plane' }, { at: [1.72, 0.62], face: 0, hands: [[-0.16, 1.30, -0.50], [0.16, 1.24, -0.52]], name: 'Push the plane' }, { at: [0.30, -2.95], face: Math.PI, hands: [[-0.20, 1.20, -0.52], [0.20, 1.20, -0.52]], name: 'Push it back' }] };
let shove = null, shoveV = 0, puff = 0; const gb = { x: 0, y: 0, z: 0, yaw: 0, speed: 0, bend: [0, 0, 0], hands: { L: { w: [0, 0, 0], f: [0.1, 0.75, -0.65], n: [0, -0.25, -0.97], g: [20, 4, 8, 10, 8, 10, 6, 6, 8, 5, 8, 10, 6, 10, 12, 8, 0, 0, 0, 0] }, R: { w: [0, 0, 0], f: [-0.1, 0.75, -0.65], n: [0, -0.25, -0.97], g: [20, 4, 8, 10, 8, 10, 6, 6, 8, 5, 8, 10, 6, 10, 12, 8, 0, 0, 0, 0] } } };
const shoveSpot = q => { va.set(q.at[0], 0, q.at[1]).applyQuaternion(me.group.quaternion).add(me.group.position); return va; };
function shoveNear() { const L = SHOVE[P.id], W = crew.walker; if (!L || !crew.on || W.cab || W.fl || yard.drive || tug || ride || !s.wheelsDown || s.crashed || SYS.run > 0.05) return null; let b = null, bd = 1.5; for (const q of L) { const v = shoveSpot(q), d = Math.hypot(v.x - W.x, v.z - W.z); if (d < bd) { bd = d; b = q; } } return b; }
$c('bShove').onclick = () => { if (shove) { letGo(); return; } const q = shoveNear(); if (!q) return; shove = q; shoveV = 0; tug = { by: 'hand', v: 0, pull: [0, 0] }; inp.brake = 0; set.throttle(0); look.yaw = look.pitch = 0; tell('Left stick: push, pull and steer'); hudT = 0; };
function letGo() { shove = null; if (tug && tug.by === 'hand') untug('Parking brake on'); hudT = 0; }
function shoving(W, dt) {
  if (!shove) return null; if (!tug || tug.by !== 'hand' || !crew.on) { shove = null; return null; } const p = cams.pad, ly = Math.abs(p.ly) < 0.12 ? 0 : -p.ly, h = attitude(s).heading * Math.PI / 180, f = shove.face ? -1 : 1, V = s.v[0] * Math.sin(h) - s.v[2] * Math.cos(h), want = ly * f * (ly < 0 ? 0.7 : 1.05), e = clamp(Math.abs(want) * 0.35 + Math.abs(want - V) * 0.9, 0, 1); tug.pull = [want, clamp(p.lx * (shove.face ? -1 : 1) * (want < 0 ? -1 : 1), -1, 1) * 0.8]; shoveV += (e - shoveV) * (1 - Math.exp(-dt * 4)); const v = shoveSpot(shove); gb.x = v.x; gb.z = v.z; gb.y = env.height(v.x, v.z); gb.yaw = -(h + shove.face); gb.speed = V * f; puff += dt * (1.6 + shoveV * 3.2);
  // leaning into it, arms nearly straight, shaking a little when it will not move yet
  const lean = (ly < 0 ? -0.18 : 0.26 + 0.34 * shoveV), sh = shoveV * 0.006 * Math.sin(puff * 9.7); gb.bend[0] = lean + sh * 2; gb.bend[1] = sh; for (const [k, q] of [['L', shove.hands[0]], ['R', shove.hands[1]]]) { gb.hands[k].w[0] = q[0] + sh; gb.hands[k].w[1] = q[1] - Math.max(0, lean) * 0.12 + Math.sin(puff) * 0.004; gb.hands[k].w[2] = q[2]; } audio.effort = shoveV * (ly ? 1 : 0.3); return gb;
}
const settle = d => { const real = !!(d.o[0] || d.o[1]); d.w0 = d.w0 || [d.f[0], d.f[2], d.w ? d.w[0] : 0, d.w ? d.w[2] : 0]; d.far = real !== globe.on || d.mn; if (!real || d.far) return; const [x, z] = globe.toHere(d.o, d.w0[0], d.w0[1]); d.f[0] = x; d.f[2] = z; if (d.w) { const [u, v] = globe.toHere(d.o, d.w0[2], d.w0[3]); d.w[0] = u; d.w[2] = v; } };
const net = startNet(() => ({ s, gd: s.wheelsDown ? s.p[1] - env.height(s.p[0], s.p[2]) : null, plane: P.id, sky, at: globe.at.map(v => Math.round(v * 1e7) / 1e7), ...sharing(), mn: home1.on, vh: yard.report(), tx: atc ? atc.sent() : null, ty: typed ? typed.sent() : null, tw: atWork, mc: onAir, rm: crew ? crew.inside() : null, ...(flock ? flock.report(left) : {}), ...(arms ? arms.report() : {}), ...(meet ? meet.report() : {}), walk: crew ? crew.report() : null, name: store.get('name', '') }), () => { for (const d of net.peers.values()) if (d.wt > sky.at && d.wt < Date.now() + 6e4 && WEATHER[d.wx] && !d.far) { setWeather(d.wx, d.wt); if (d.wx === 'live') { if (globe.on) liveNow(true); else setWeather('fair', d.wt); } break; } }, { place: settle, ground: (x, z) => env.height(x, z), onVoice: (id, st) => radio.onVoice(id, st), onSound: (id, a) => radio.onSound(id, a), onMusic: (id, a, q, o) => music.onMusic(id, a, q, o) });
const shock = makeShock({ scene, camera, s, env, plane: () => P, net, others, fx, audio, cams, crew: () => crew, feel, canvas });
const tags = $c('tags'), tagFor = cls => { const t = document.createElement('div'); t.className = 'tag ' + cls; tags.appendChild(t); return t; };
let portTags = AIRPORTS.map(() => tagFor('ap'));
const va = new THREE.Vector3(), vLook = new THREE.Vector3(), qLook = new THREE.Quaternion(), met = new Set();
// two planes that start on the same spot: one of them moves to a free place further along
const taken = (x, z, room) => [...net.peers.values()].some(d => !d.far && !d.rd && Math.hypot(d.f[0] - x, d.f[2] - z) < room);
function apart(d) { if (home1.on || d.far || d.rd || ride || sim.manual || flown || !s.wheelsDown || Math.hypot(s.v[0], s.v[2]) > 3 || (crew && crew.on)) return; if (Math.hypot(d.f[0] - s.p[0], d.f[2] - s.p[2]) < P.length / 2 + 25 && net.luck > d.r) start(began); }
const LIT = { other: 1, power: () => 1, L: { nav: 1, beacon: 1, strobe: 1, land: 0, taxi: 0, logo: 1 } }, DARK = { ...LIT, power: () => 0 };
function drawOthers(dt) {
  const now = performance.now();
  for (const [id, d] of net.peers) {
    let o = others.get(id);
    if (o && o.type !== d.plane) { if (o.crew) o.crew.free(); scene.remove(o.plane.group); o.tag.remove(); others.delete(id); o = null; }
    if (!o) { let h = 0; for (const ch of id) h = (h * 31 + ch.charCodeAt(0)) >>> 0; const Q = PLANES[d.plane] || PLANES.c172; o = { hash: h, c: [...d.c], plane: makePlane(Q, COLOURS[h % COLOURS.length]), P: Q, tag: tagFor('pl'), fresh: true, type: d.plane, name: Q.name }; o.rig = fx.rig(o.plane, Q.id, Q.span, Q.length); scene.add(o.plane.group); others.set(id, o); if (!met.has(id)) { met.add(id); tell((d.n || 'A friend') + ' joined'); apart(d); } }
    // where they said they were, moved on by their speed for the time since
    const g = o.plane.group, T = net.tracks.get(id); if (!T || !T.last) continue; o.away = d.far; if (d.far) { g.visible = false; o.tag.style.display = 'none'; if (o.crew) o.crew.group.visible = false; continue; } if (aboardMe(o, d, dt)) continue; g.visible = true; T.at(now, g.position, g.quaternion); { const e = 1 - Math.exp(-dt * 12); for (let i = 0; i < 6; i++) o.c[i] += (d.c[i] - o.c[i]) * e; const two = [...net.peers.values()].filter(e => e.rd && e.rd === d.r && e.n).map(e => e.n); o.name = d.n ? [d.n, ...two].join(' and ') + ', ' + o.P.short : o.P.name; }
    const c = o.c, bn = o.P.kind === 'fighter' || o.P.reheat ? c[5] : 0; if (o.P.reheat) noseAt(o, Math.hypot(d.f[3], d.f[5]), d.gear, d.gd === null, dt); o.plane.pose({ nose: o.droop, visor: o.visor, rev: d.rv ? 1 : 0, thr: d.down ? 0 : d.thr, gear: d.gear, burner: bn, ail: c[0], el: c[1], rud: c[2], flap: c[3], spoil: c[4], bay: d.by, speed: Math.hypot(d.f[3], d.f[5]), steer: d.f[1] - env.height(d.f[0], d.f[2]) < o.P.gearH + 0.6 ? c[2] * noseAngle(o.P, Math.hypot(d.f[3], d.f[5])) : 0, down: d.f[1] - env.height(d.f[0], d.f[2]) < 7 }, dt); o.rig.lights(d.down ? DARK : LIT, U.uTime.value, camera, env, { p: [g.position.x, g.position.y, g.position.z], v: [d.f[3], 0, d.f[5]] }); { const V = Math.hypot(d.f[3], d.f[4], d.f[5]), ma = V / air(d.f[1]).sound, k = o.P.kind === 'fighter' ? smooth(0.945, 0.985, ma) * (1 - smooth(1.015, 1.07, ma)) * smooth(0.40, 0.75, Math.exp(-Math.max(0, d.f[1]) / 5200)) : 0; o.con = (o.con || 0) + (k * (0.75 + 0.25 * Math.sin(now * 0.0019)) - (o.con || 0)) * Math.min(1, dt * 9); o.rig.pose({ thr: d.thr, burner: bn, cone: o.con }, camera, dt); } crew.other(o, d, dt, o.hash);
  }
  for (const [id, d] of net.peers) yard.friend(id, d.far ? null : d.vh, dt); for (const [id, o] of others) if (!net.peers.has(id)) { met.delete(id); yard.friend(id, null, dt); if (o.crew) o.crew.free(); scene.remove(o.plane.group); o.tag.remove(); others.delete(id); }
}

// ---------- two in one plane ----------
// A friend can sit in my plane. Their game then follows mine: the same place, the same instruments, their own eyes.
// ride: I sit in a friend's plane. gave: I let a friend in my plane fly it.
let ride = null, gave = 0, lastU = null, askT = 0; const hp = [0, 0, 0], rp = new THREE.Vector3(), rq = new THREE.Quaternion();
const called = d => d.n || 'Your friend', byLuck = r => [...net.peers.values()].find(d => d.r === r) || null, idOf = d => { for (const [k, e] of net.peers) if (e === d) return k; return ''; };
const company = () => [...net.peers.values()].filter(d => !d.down || ride ? (ride ? d.r === ride.r || d.rd === ride.r : d.rd === net.luck) : false), sitter = i => company().find(d => d.st === i) || null;
const sharing = () => ({ rd: ride ? ride.r : 0, st: crew ? crew.seat : 0, gv: gave, k: crowded && !ride ? [inp.throttle, inp.flaps, inp.gear, inp.spoilers, inp.brake, inp.trim] : null, u: ride && ride.have && !(ride.back > performance.now()) ? [inp.pitch, inp.roll, inp.yaw, inp.throttle, inp.flaps, inp.gear, inp.spoilers, inp.brake, inp.trim] : null, ask: !!(ride && ride.ask > performance.now()), dm: !ride && s.dmg.some(x => x > 0) ? s.dmg : null, ht: bump.out });
const beside = () => { for (const [k, d] of net.peers) if (!d.rd && !d.down && !d.far && Math.hypot(d.f[3], d.f[5]) < 1.5 && crew.beside(others.get(k))) return d; return null; };
const takeBack = () => { gave = 0; lastU = null; tell('You have the controls'); };
// draw a friend who shares a plane, in their seat. Gives true when their own plane is not to be drawn
function aboardMe(o, d, dt) {
  const mate = ride ? d.r === ride.r || d.rd === ride.r : d.rd === net.luck; if (!mate && !d.rd) { o.in = false; return false; }
  const h = mate ? null : byLuck(d.rd), ho = h && others.get(idOf(h)); if (!mate && !ho) { o.in = false; return false; } if (!o.in) { o.in = true; o.rig.pose({ thr: 0, burner: 0 }, camera, dt); }
  o.plane.group.visible = false; o.tag.style.display = 'none'; o.plane.group.position.copy(mate ? me.group.position : ho.plane.group.position); crew.aboard(o, d.st || 0, ho, dt, o.hash, d.rd ? (ride && d.rd === ride.r ? (byLuck(ride.r) || {}).gv === d.r : ho ? h.gv === d.r : gave === d.r) : !d.gv, d.rm); return true;
}
function board(id) {
  const d = net.peers.get(id); if (!d || d.rd || d.down || d.far || !PLANES[d.plane]) return; const busy = new Set([d.st || 0, ...[...net.peers.values()].filter(e => e.rd && e.rd === d.r).map(e => e.st || 0)]), n = SEATS[d.plane].length; let seat = -1; for (let i = 1; i <= n && seat < 0; i++) if (!busy.has(i % n)) seat = i % n; if (seat < 0) { tell('No free seat in that plane'); return; }
  if (home1.on) home1.hide(); fade(() => { const own = ride ? ride.own : P.id; if (crew.on) crew.reset(); gave = 0; ride = { id, r: d.r, own, name: called(d), have: false, ask: 0, back: 0, down: false }; settleIn(d, seat); tell('You are in ' + ride.name + "'s plane: " + SEATS[P.id][seat].name.toLowerCase()); });
}
function settleIn(d, seat) { crowded = true; if (P.id !== d.plane) fit(d.plane); spawn(s, P, d.f[0], d.f[2], 0, env); s.p = [d.f[0], d.f[1], d.f[2]]; s.v = [d.f[3], d.f[4], d.f[5]]; s.q = d.f.slice(6, 10); SYS.fresh(); hold = apH = null; fx.clear(); $c('over').classList.remove('on'); flown = true; crew.seat = seat; pickCam(SEATCAM[seat]); }
// back to my own plane on the runway
function leave(why) { if (!ride) return; const own = ride.own; ride = null; crowded = false; if (P.id !== own) fit(own); crew.seat = 0; if (!crew.on) cams.set('captain'); start(false); if (why) tell(why); }
// out through the door, on foot beside my friend's plane; my own plane waits on the runway
function stepOut() { fade(() => { if (!ride || !crew.outNow()) return; const own = ride.own; ride = null; crowded = false; if (P.id !== own) fit(own); crew.seat = 0; start(false, null, true); tell('Your own plane is on the runway'); }); }
const vv = [0, 0, 0];
function rideStep(dt) {
  const d = net.peers.get(ride.id), T = net.tracks.get(ride.id); if (!d || d.rd) { leave(ride.name + ' is gone'); return; } if (d.far || Math.hypot(d.f[0], d.f[2]) > 200000) { follow(d); return; } if (!T || !T.last) return;
  if (d.plane !== P.id && PLANES[d.plane]) settleIn(d, SEATS[d.plane][crew.seat] && crew.seat !== d.st ? crew.seat : 1);
  if (d.down && !ride.down) tell(ride.name + ' crashed. Wait for the restart'); ride.down = d.down; if (crew.seat === d.st && cams.panel) { const i = SEATS[P.id].findIndex((q, j) => !sitter(j)); if (i >= 0) pickCam(SEATCAM[i]); }
  readControls(dt); const have = d.gv === net.luck; if (have !== ride.have) { ride.have = have; ride.ask = 0; tell(have ? 'You have the controls' : ride.name + ' has the controls'); }
  if (!have) { if (d.k) [inp.throttle, inp.flaps, inp.gear, inp.spoilers, inp.brake, inp.trim] = [d.k[0], clamp(Math.round(d.k[1]), 0, P.flaps.length - 1), d.k[2] > 0.5 ? 1 : 0, clamp(Math.round(d.k[3]), 0, 2), d.k[4] > 0.5 ? 1 : 0, d.k[5]]; inp.roll = d.c[0]; inp.pitch = d.c[1]; inp.yaw = d.c[2]; }
  SYS.tick(dt); T.at(performance.now(), rp, rq); s.p[0] = rp.x; s.p[1] = rp.y; s.p[2] = rp.z; s.q[0] = rq.x; s.q[1] = rq.y; s.q[2] = rq.z; s.q[3] = rq.w; const e = 1 - Math.exp(-dt * 9), up = rot(s.q, [0, 1, 0]); let g = up[1];
  for (let i = 0; i < 3; i++) { vv[i] = s.v[i]; s.v[i] += (d.f[3 + i] - s.v[i]) * e; if (dt > 0) g += (s.v[i] - vv[i]) / dt * up[i] / 9.81; } s.g += (clamp(g, -4, 10) - s.g) * Math.min(1, dt * 5); if (dt > 0) { const b = rotInv(s.q, [(s.v[0] - vv[0]) / dt, (s.v[1] - vv[1]) / dt + 9.81, (s.v[2] - vv[2]) / dt]), k = Math.min(1, dt * 14); for (let i = 0; i < 3; i++) s.feel[i] += (clamp(b[i], -40, 90) - s.feel[i]) * k; } s.thr += (d.thr - s.thr) * e; s.gear = d.gear;[s.ail, s.el, s.rud, s.flap, s.spoil, s.burner] = d.c;
  const V = Math.hypot(...s.v), A = air(s.p[1]), l = rotInv(s.q, s.v), low = s.p[1] - env.height(s.p[0], s.p[2]) < P.gearH + 0.3 && d.gear > 0.5; s.ias = V * Math.sqrt(A.rho / 1.225); s.mach = V / A.sound; s.alpha = V > 15 ? Math.atan2(-l[1], -l[2]) : 0; s.wheelsDown = low ? 3 : 0; s.on = low ? [1, 1, 1] : [0, 0, 0]; s.airT = low ? 0 : 1; s.stall = 0; s.crashed = null; s.dmg = d.dm || [0, 0, 0, 0]; s.t += dt; left = 0; for (let i = 0; i < 3; i++) pp[i] = s.p[i]; for (let i = 0; i < 4; i++) pq[i] = s.q[i];
}
// a friend in my plane is flying it: their stick moves mine. Moving my own stick firmly takes it back
function handOver(dt) {
  const d = byLuck(gave); if (!d || d.rd !== net.luck || Math.abs(stickR.x) > 0.45 || Math.abs(stickR.y) > 0.45 || ['ArrowUp', 'ArrowDown', 'ArrowLeft', 'ArrowRight'].some(k => keys.has(k))) { takeBack(); return; }
  const u = d.u; if (!u) { if (lastU) takeBack(); return; } for (let i = 0; i < 3; i++) hp[i] += (clamp(u[i], -1, 1) - hp[i]) * (1 - Math.exp(-dt * 16)); [inp.pitch, inp.roll, inp.yaw] = hp;
  if (lastU) { const ch = i => Math.abs(u[i] - lastU[i]) > 0.003; if (ch(3)) set.throttle(u[3]); if (ch(4)) set.flaps(u[4]); if (ch(5)) set.gear(u[5] > 0.5); if (ch(6)) set.spoilers(u[6]); if (ch(7)) set.brake(u[7] > 0.5); if (ch(8)) set.trim(u[8]); } lastU = u;
}

// ---------- planes that touch ----------
// a light touch hurts the part that was hit, a heavy one wrecks the plane
var bump = makeBump({ s, plane: () => P, planes: PLANES, felt(h) {
  const who = called(h.d), at = h.at, hard = Math.min(1, h.force), big = P.kind === 'airliner' ? 2.4 : 1; if (h.force > 0.02 && (h.hit || performance.now() - scrape > 350)) { scrape = performance.now(); audio.shot(h.gone ? 'boom' : hard > 0.25 ? 'crash' : 'bump', h.gone ? 1 : clamp(0.25 + hard, 0, 0.9), h.gone ? 1 : 1.25 - hard * 0.3); }
  for (let i = 0; i < 6 + hard * 30; i++) { const a = () => (Math.random() - 0.5) * 2; fx.puff({ x: at[0] + a() * 0.4 * big, y: at[1] + a() * 0.4 * big, z: at[2] + a() * 0.4 * big, vx: s.v[0] * 0.75 + a() * 7, vy: s.v[1] * 0.75 + a() * 6, vz: s.v[2] * 0.75 + a() * 7, s: (i % 3 ? 0.05 : 0.3) * big, gr: i % 3 ? 0.02 : 1.6 * big, life: i % 3 ? 0.5 : 1.1, c: i % 3 ? [9, 4.2, 1.2] : [0.3, 0.3, 0.3], a: i % 3 ? 0.95 : 0.4, drag: 0.5, up: -4 }); }
  if (h.gone && !s.crashed) { s.crashed = 'You hit ' + (h.d.n || 'the other plane'); tell(PARTS[h.part] + ' broken'); } else if (h.hit) tell('You touched ' + (h.d.n || 'the other plane') + ': ' + PARTS[h.part].toLowerCase() + ' damaged');
} }), scrape = 0;
// a wing, the tail or the belly rubbing along the runway: sparks, a scraping noise and a word about it
let rubT = 0, rubSay = 0;
function scraping() {
  if (!(s.scrape > 3) || s.crashed) return; const now = performance.now(), big = P.kind === 'airliner' ? 2.2 : 1, hard = env.paved(s.at[0], s.at[2]); if (now - rubT < 40) return; rubT = now; const a = () => (Math.random() - 0.5) * 2;
  for (let i = 0; i < 5; i++) fx.puff({ x: s.at[0] + a() * 0.3 * big, y: s.at[1] + 0.08, z: s.at[2] + a() * 0.3 * big, vx: s.v[0] * 0.55 + a() * 4, vy: 1 + Math.random() * 3.5, vz: s.v[2] * 0.55 + a() * 4, s: hard ? 0.05 * big : 0.35 * big, gr: hard ? 0.02 : 1.4 * big, life: hard ? 0.45 : 1.2, c: hard ? [9, 4.4, 1.4] : [0.32, 0.27, 0.2], a: hard ? 0.95 : 0.35, drag: 0.4, up: hard ? -7 : 0 });
  if (now - scrape > 260) { scrape = now; audio.shot('bump', clamp(0.25 + s.scrape * 0.006, 0, 0.8), 0.8 + Math.random() * 0.4); } if (now - rubSay > 5000) { rubSay = now; if (!s.belly) tell({ 0: 'Left wing touched the ground', 1: 'Right wing touched the ground', 2: 'The tail touched the ground', 3: 'An engine touched the ground' }[s.rub]); }
}
const bp = new THREE.Vector3(), bq = new THREE.Quaternion(); let smokeT = 0;
function touch(dt) {
  const now = performance.now(); s.luck = net.luck; for (const [k, d] of net.peers) { const T = net.tracks.get(k); if (d.rd || d.far || !T || !T.last || !PLANES[d.plane]) { bump.gone(k); continue; } T.at(now, bp, bq); bump.check(k, d, [bp.x, bp.y, bp.z], [bq.x, bq.y, bq.z, bq.w], now, dt); }
  const L = flock.solid(); for (const [k, Q, p, q, v, n] of L) bump.check(k, { plane: Q.id, f: [0, 0, 0, ...v, ...q], ht: null, r: -1, n, down: false }, p.map((x, i) => x - v[i] * left), q, now, dt); for (const k of bump.seen.keys()) if (/^ai-/.test(k) && !L.some(q => q[0] === k)) bump.gone(k);
}
// a hurt engine smokes and a torn wing leaks a thin white trail, on my plane and on my friends'
const leak = (g, Q, v, m) => { const go = (x, y, z, o) => { va.set(x, y, z).applyQuaternion(g.quaternion).add(g.position); fx.puff({ x: va.x, y: va.y, z: va.z, vx: v[0] * 0.25, vy: v[1] * 0.25 + 0.6, vz: v[2] * 0.25, drag: 0.8, up: 0.5, ...o }); }, big = Q.kind === 'airliner' ? 3 : 1; if (m[3] > 0.2) go((Math.random() - 0.5) * 0.4, 0.2, Q.kind === 'prop' ? -Q.length * 0.3 : Q.length * 0.35, { s: 0.4 * big, gr: 1.6 * big, life: 1.6 + m[3], c: [0.09, 0.085, 0.08], a: 0.25 + m[3] * 0.45 }); for (const i of [0, 1]) if (m[i] > 0.2) go((i ? 1 : -1) * Q.span * 0.33, 0.1, Q.length * 0.06, { s: 0.12 * big, gr: 0.8 * big, life: 0.9, c: [0.85, 0.87, 0.9], a: 0.12 + m[i] * 0.25 }); };
const oddL = [], oddE = { P: null, s, E: null, group: null, ground: false, thrRate: 0, bang(side) { audio.shot('crash', 0.55, 0.62); audio.shot('bump', 1, 0.8); shock.hit && shock.hit(0.8); } }; let thrWas = 0;
function oddities(dt) {
  oddL.length = 0; const slow = s.wheelsDown > 0 && Math.hypot(s.v[0], s.v[2]) < 45; if (!ride) { if (dt > 0) { oddE.P = P; oddE.E = SYS.eng; oddE.group = me.group; oddE.ground = s.wheelsDown > 0; oddE.thrRate = (s.thr - thrWas) / dt; thrWas = s.thr; quirks.mine(oddE, dt); } if (!s.crashed) oddL.push({ key: 'me', id: P.id, group: me.group, cold: s.p[1] - env.height(s.p[0], s.p[2]) < 60 ? (P.hot ? P.hot.open : 1) * (slow ? 1 : 0.6) : 0, burner: s.burner }); }
  for (const [k, d] of net.peers) { const o = others.get(k); if (o && !o.in && !o.away && !d.down) oddL.push({ key: k, id: o.P.id, group: o.plane.group, cold: d.f[1] - env.height(d.f[0], d.f[2]) < 60 && Math.hypot(d.f[3], d.f[5]) < 45 ? 1 : 0, burner: d.c[5] }); }
  quirks.draw(oddL, (x, z) => env.height(x, z), camera.position, dt, U.uSunDir.value.y);
}
function leaks(dt) { smokeT -= dt; if (smokeT > 0) return; smokeT = 0.045; if (s.dmg.some(x => x > 0.2) && !s.crashed) leak(me.group, P, s.v, s.dmg); for (const [k, d] of net.peers) { const o = others.get(k); if (d.dm && o && !o.in && !o.away && !d.down) leak(o.plane.group, o.P, [d.f[3], d.f[4], d.f[5]], d.dm); } }

// ---------- the friends panel ----------
const pals = (() => {
  const box = $c('pals'), web = net.via === 'web', ALPHA = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789', el = (tag, text, cls) => { const e = document.createElement(tag); if (text) e.textContent = text; if (cls) e.className = cls; return e; }, tidy = c => (c || '').toUpperCase().replace(/[^A-Z0-9]/g, '').slice(0, 12);
  const fresh = () => [...crypto.getRandomValues(new Uint8Array(6))].map(b => ALPHA[b % ALPHA.length]).join(''), link = () => location.origin + location.pathname + '#fly=' + net.code;
  const api = { open: false, draw, show() { api.open = true; build(); box.classList.add('on'); }, hide() { api.open = false; box.classList.remove('on'); } }; let status = null, who = null, whoKey = '';
  function go(code) { store.set('sky', code); if (code) net.join(code); else net.leave(); if (/^#fly=/.test(location.hash)) history.replaceState(null, '', location.pathname + location.search); if (api.open) build(); }
  function build() {
    box.textContent = ''; const head = el('div', '', 'row'); head.append(el('h3', 'Fly with friends')); const x = el('button', 'Close'); x.onclick = api.hide; head.append(x); box.append(head);
    if (!web) box.append(el('p', 'Everyone who has this page open is in the same sky. Share the page from the menu at the top.'));
    else if (!net.code) { box.append(el('p', 'Start a sky, then send your friend the link.')); const b = el('button', 'Start a sky', 'big'); b.onclick = () => go(fresh()); box.append(b); }
    else {
      box.append(el('p', 'Your code')); box.append(el('div', net.code, 'code')); const r = el('div', '', 'row'), sh = el('button', 'Send the link', 'big'), out = el('button', 'Fly alone');
      sh.onclick = async () => { const u = link(); try { if (navigator.share) { await navigator.share({ title: 'Fly with me', url: u }); return; } } catch (e) { if (e && e.name === 'AbortError') return; } try { await navigator.clipboard.writeText(u); sh.textContent = 'Link copied'; } catch (e) { sh.textContent = u; } }; out.onclick = () => go(''); r.append(sh, out); box.append(r); }
    if (web) { const f = el('form', '', 'row'), i = el('input'); i.placeholder = "Friend's code"; i.setAttribute('aria-label', "Friend's code"); i.autocapitalize = 'characters'; i.autocomplete = 'off'; i.maxLength = 12; const b = el('button', 'Join'); b.type = 'submit'; f.append(i, b); f.onsubmit = e => { e.preventDefault(); const c = tidy(i.value); if (c.length >= 4) go(c); else i.focus(); }; box.append(f); }
    const nm = el('input'); nm.placeholder = 'Your name'; nm.setAttribute('aria-label', 'Your name'); nm.maxLength = 14; nm.value = store.get('name', ''); nm.onchange = () => store.set('name', cleanName(nm.value)); box.append(nm); status = el('p', '', 'st'); box.append(status); who = el('div', '', 'who'); whoKey = ''; box.append(who); draw();
  }
  function draw() { if (!status) return; const w = [...net.peers.values()].map(d => d.n || (PLANES[d.plane] || PLANES.c172).short), k = net.sky, t = w.length ? 'With you: ' + w.join(', ') + (k ? (k.direct >= w.length ? '. Straight line, fastest' : '. Through a relay') : '') : net.online ? 'Connected. Waiting for a friend' : net.code ? 'Connecting' : ''; if (status.textContent !== t) status.textContent = t;
    // everyone in the sky, and what you can do with them
    const L = [...net.peers], key = JSON.stringify([ride && ride.r, gave, L.map(([k, d]) => [k, d.n, d.plane, d.rd, d.down, d.far, d.mn, !d.far && Math.hypot(d.f[0] - s.p[0], d.f[2] - s.p[2]) > 30000])]); if (!who || key === whoKey) return; whoKey = key; who.textContent = '';
    for (const [k, d] of L) { const r = el('div', '', 'row'), nm = el('span', called(d)), mine = ride && d.r === ride.r, h = d.mn ? 'in the main menu' : d.rd ? (d.rd === net.luck ? 'in your plane' : 'in ' + ((byLuck(d.rd) || {}).n || 'another') + "'s plane") : (PLANES[d.plane] || PLANES.c172).name; nm.append(el('small', h)); r.append(nm); const b = (t, fn) => { const x = el('button', t); x.onclick = () => { fn(); api.hide(); }; r.append(x); }; if (d.mn) { who.append(r); continue; } if (mine) b('Leave', () => leave()); else if (d.rd === net.luck) b(gave === d.r ? 'Take the controls' : 'Give the controls', act.controls); else if (!d.rd && d.w0 && (d.far || Math.hypot(d.f[0] - s.p[0], d.f[2] - s.p[2]) > 30000)) b('Go to them', () => { const e = net.peers.get(k); if (e) visitPal(e); }); else if (!d.rd && !d.down) b('Sit with them', () => board(k)); who.append(r); } }
  $c('bNet').onclick = () => (api.open ? api.hide() : api.show()); addEventListener('pointerdown', e => { if (api.open && !box.contains(e.target) && !e.target.closest('#bNet,#hNet')) api.hide(); }, true);
  if (web) { const h = () => { const m = /^#fly=([A-Za-z0-9]{4,12})$/.exec(location.hash); if (m) { go(tidy(m[1])); return true; } return false; }; addEventListener('hashchange', h); if (!h()) { const c = tidy(store.get('sky', '')); if (c.length >= 4) net.join(c); } }
  return api;
})();

// ---------- the map, and going to a real airport ----------
let going = false; const trip = $c('trip'), step1 = k => { $c('tripB').style.transform = `scaleX(${k})`; }, inClaude = !!window.claude;
// real weather: fetched when you arrive, and again every ten minutes or 60 km
let wxAt = null, wxT = 0, wxBusy = false;
async function liveNow(force) {
  const at = globe.spot; if (!at || sky.id !== 'live' || wxBusy) return; const n = performance.now(); if (!force && wxAt && n - wxT < 6e5 && metres(...at, ...wxAt) < 60000) return; wxBusy = true; wxT = n; wxAt = at;
  try { await liveWeather(...at); if (sky.id === 'live' && globe.on) weather.set('live', force === 2); } catch (e) { wxT = n - 5.4e5; } wxBusy = false;
}
setInterval(() => liveNow(), 15000);
// where on Earth a friend is
const placeOf = d => { const k = 40075016.7 * Math.cos(d.o[0] * Math.PI / 180), X = (d.o[1] + 180) / 360 + d.w0[0] / k, Y = (1 - Math.asinh(Math.tan(d.o[0] * Math.PI / 180)) / Math.PI) / 2 + d.w0[1] / k; return [Math.atan(Math.sinh(Math.PI * (1 - 2 * Y))) * 180 / Math.PI, X * 360 - 180]; };
const atlas = makeAtlas({ box: $c('atlas'), onEarth: () => globe.on, where: () => (globe.spot ? [...globe.spot, attitude(s).heading] : null), pals: () => [...net.peers.values()].filter(d => (d.o[0] || d.o[1]) && !d.rd).map(d => ({ name: d.n || (PLANES[d.plane] || PLANES.c172).short, at: placeOf(d) })), go: (p, air) => { wantRw = ''; trip2 = null; visit(p, air); }, fly: p => { nav.go({ p }); trip2 = { p }; tell('Next stop: ' + townOf(p) + '. Tap Autopilot, then NAV'); panel.toggle(true); } });
// the airport from above: small in the corner, large with the push-back plan
const airNow = () => { const a = attitude(s), agl = s.p[1] - env.height(s.p[0], s.p[2]); return { x: s.p[0], z: s.p[2], h: a.heading * Math.PI / 180, P, air: !s.wheelsDown, agl: Math.max(1, agl), v: Math.hypot(s.v[0], s.v[2]) }; };
const gmap = makeGroundMap({ mini: $c('mini'), box: $c('gmap'), ways, on: store.get('mini', 'on') === 'on', save: v => store.set('mini', v ? 'on' : 'off'), hide: () => home1.on || (crew.on && crew.walker.cab) || atlas.open || going || panel.on || (cams.panel && innerHeight < 520), me: airNow, foot: () => (crew.on && !crew.walker.cab ? [crew.walker.x, crew.walker.z] : null),
  pals: () => [...net.peers.values()].filter(d => !d.far && !d.rd).map(d => { const q = d.f; return { x: q[0], z: q[2], h: Math.atan2(-2 * (q[6] * q[8] + q[9] * q[7]), -(1 - 2 * (q[6] * q[6] + q[7] * q[7]))), P: PLANES[d.plane] || PLANES.c172, name: d.n }; }), route: () => (nav.dest && !s.wheelsDown ? (nav.drawn() || {}).line : null), world: () => !inClaude, onWorld: () => atlas.show(), tell: t => tell(t), ok: (x, z) => env.paved(x, z), push: L => { pushBack(L); }, quick: () => pushBack(), places: () => (crew.on && !yard.drive ? [['Terminal', () => { port.wake(); const h = port.hall; if (!h) return false; const g = h.spots.find(q => q.kind === 'coffee') || { x: 0 }, [x, z] = port.back(h, g.x, 19.8); return [x, h.y, z, -h.h]; }], ['Tower', () => { const T = port.tower; if (!T) return false; const [x, z] = port.back(T, 0, -7); return [x, env.height(x, z), z, -T.h]; }], ['My plane', () => { const D = [-(P.kind === 'airliner' ? 9 : 4), P.kind === 'airliner' ? -20 : 1]; va.set(D[0], 0, D[1]).applyQuaternion(me.group.quaternion).add(me.group.position); return [va.x, env.height(va.x, va.z), va.z, -attitude(s).heading * Math.PI / 180 - 1.2]; }]] : []), walkTo(f) { const q = f(); if (!q) { tell('There is none at this airport'); return; } fade(() => { crew.walker.cab = false; crew.walker.fl = null; crew.setAt(...q); hudT = 0; }); }, guess() {
    // on the taxi line behind the plane, nose the way the green line goes, a little past the corner so the tail can swing round
    const h = attitude(s).heading * Math.PI / 180, b = [-Math.sin(h), Math.cos(h)], q = ways.path, len = P.length, R = Math.max(12, (P.wheelbase || 6) * 1.6); if (q) for (const go of [len * 1.6, len * 2.2, len * 1.1]) { const n = ways.along(s.p[0] + b[0] * len, s.p[2] + b[1] * len, go); if (!n) continue; const t = n.hdg * Math.PI / 180, g = [Math.sin(t), -Math.cos(t)], c = b[0] * g[1] - b[1] * g[0]; if (Math.abs(c) < 0.6) continue; const k = ((n.x - s.p[0]) * g[1] - (n.z - s.p[2]) * g[0]) / c; if (k < len * 0.5 || k > len * 3.2) continue; for (const m of [1, 0.7, 1.4]) { const x = s.p[0] + b[0] * k - g[0] * R * m, z = s.p[2] + b[1] * k - g[1] * R * m; if (env.paved(x, z) && env.paved(x - g[0] * len * 0.3, z - g[1] * len * 0.3)) return [x, z, t]; } }
    const d = len * 1.5; return [s.p[0] + b[0] * d, s.p[2] + b[1] * d, h]; } });
$c('bMap').onclick = () => { closeMenu(); gmap.show(); };
async function visit(p, air = false, quiet = false) {
  if (going) return false; if (home1.on) home1.hide(); if (ride) leave(); going = true; atlas.hide(); closeMenu(); $c('tripT').textContent = p ? 'Flying to ' + (p.city || p.name) : 'Back to the island'; step1(0.03); trip.classList.add('on'); let ok = true;
  try { if (!p) { globe.home(); store.set('place', ''); if (sky.id === 'live') setWeather(store.get('wx', 'fair'), Date.now(), true); start(air); } else { const port = await globe.go(p, step1); if (!port) throw 0; store.set('place', p.icao); start(air); if (store.get('wxe', 'live') === 'live') { if (sky.id !== 'live') setWeather('live', Date.now(), true); wxAt = null; await Promise.race([liveNow(2), new Promise(r => setTimeout(r, 5000))]); } await peek(); await globe.settle(step1); } }
  catch (e) { ok = false; globe.home(); store.set('place', ''); start(false); if (!quiet) setTimeout(() => tell('Could not load the map. Check the internet'), 300); }
  going = false; trip.classList.remove('on'); last = performance.now(); mark(); if (gfx.time === 'live') sunNow(); return ok;
}

// ---------- the main menu ----------
const ISLES = AIRPORTS.map(a => a.name), QUICK = ['VGHS', 'VGRJ', 'VGCB', 'VNKT', 'OMDB', 'EGLL'], plan1 = { plane: P.id, from: { i: 0 }, to: null, start: 'stand', rw: '' }; let lately = []; const code1 = d => (d ? (d.p ? { c: d.p.icao } : { i: d.i }) : null);
const facts = makeFacts({ plane: () => P, spec: Q => { const n = v => (v >= 100 ? Math.round(v) : Math.round(v * 10) / 10), [a, b] = BEST[Q.id] || ['', '']; return [['Fastest', a], ['Highest', b], ['Wing span', n(Q.span) + ' m'], ['Length', n(Q.length) + ' m'], ['Weight here', Q.mass > 9999 ? n(Q.mass / 1000) + ' t' : Math.round(Q.mass) + ' kg'], ['Engines', String(Q.engines || 1)]].filter(q => q[1]); } });
$c('bAbout').onclick = () => facts.open();
const home1 = makeHome({ box: $c('home'), strip: $c('strip'), pick: $c('pick'), g: { fact: () => facts.one(P.id)[0], about: () => facts.open(),
  trip: plan1, map: !inClaude, planes: () => PLANE_IDS.map(id => ({ id, name: PLANES[id].name, short: PLANES[id].short, note: PLANES[id].note })), isle: i => ISLES[i], isles: () => ISLES, town: p => townOf(p), runways: d => nav.names(d), recent: () => lately,
  setPlane(id) { ride = null; fit(id); store.set('plane', id); start('stand'); paradeT = 0; }, choose: (label, done, earth) => atlas.ask(label, done, earth),
  pals: () => [...net.peers.values()].filter(d => !d.mn && !d.rd && !d.down).map(d => [called(d), () => visitPal(d)]), gap(a, b) { if (!a || !b) return ''; const m = a.p && b.p ? metres(a.p.lat, a.p.lon, b.p.lat, b.p.lon) : a.p || b.p ? 0 : [0, 13400][a.i === b.i ? 0 : 1]; return m < 900 ? 'Round and back' : Math.round(m / 1000).toLocaleString('en') + ' km'; },
  times: d => [['live', 'Live', 'The real time ' + (d && d.p ? 'there' : 'where you are') + ': ' + clockAt(d && d.p ? d.p : null)], ...Object.keys(TIMES).map(id => [id, TIMES[id].name])], time: () => gfx.time, setTime,
  skies: d => Object.keys(WEATHER).filter(id => id !== 'live' || d.p).sort((a, b) => (b === 'live') - (a === 'live')).map(id => [id, id === 'live' ? 'Real weather' : WEATHER[id].name, WEATHER[id].note]), sky: d => (d.p && store.get('wxe', 'live') === 'live' ? ['live', 'Real weather'] : [sky.id === 'live' ? 'fair' : sky.id, WEATHER[sky.id === 'live' ? 'fair' : sky.id].name]),
  setSky(id, d) { if (d.p) store.set('wxe', id === 'live' ? 'live' : ''); if (id !== 'live') setWeather(id); }, friends() { txt('hNetT', net.peers.size ? net.peers.size + (net.peers.size > 1 ? ' friends here' : ' friend here') : net.code ? 'waiting' : 'solo'); },
  save() { store.set('trip', JSON.stringify({ from: code1(plan1.from), to: code1(plan1.to), start: plan1.start, rw: plan1.rw })); }, fly } });
const remember = d => { if (d && d.p) { lately = [d.p, ...lately.filter(p => p !== d.p)].slice(0, 6); store.set('recent', lately.map(p => p.icao).join(' ')); } };
async function fly() {
  const t = plan1, where = { stand: 'stand', runway: false, far: 'far', high: 'high', final: true }[t.start]; remember(t.to); remember(t.from); trip2 = t.to; wantRw = t.rw; look.yaw = look.pitch = 0; look.zoom = 1; if (audio.wake) audio.wake();
  if (t.from.p) { if (globe.on && globe.here === t.from.p) await again(where); else await visit(t.from.p, where); } else { home = t.from.i; if (globe.on) await visit(null, where); else start(where); }
  ways.see(true); hudT = 0; const d = nav.dest; tell((stand ? stand.name + ', ' : '') + (AIRPORTS.length ? port0().name : '') + (d && trip2 ? ' to ' + nav.name : ''));
}
function goHome() { if (ride) leave(); panel.toggle(false); pals.hide(); if (crew.on) crew.reset(); pickCam('chase'); plan1.plane = P.id; plan1.from = globe.on && globe.here ? { p: globe.here } : { i: home }; if (plan1.to && !!plan1.to.p !== globe.on) plan1.to = null; plan1.rw = ''; remember(plan1.from); again('stand'); paradeT = 0; home1.show(); }
// what you chose last time
async function lastTrip() { let q = {}; try { q = JSON.parse(store.get('trip', '{}')); } catch (e) { /* start fresh */ } if (['stand', 'runway', 'far', 'high', 'final'].includes(q.start)) plan1.start = q.start; const old = store.get('place', ''), f = q.from || (old && { c: old }); if (f && (f.i === 0 || f.i === 1)) { plan1.from = { i: f.i }; if (q.to && (q.to.i === 0 || q.to.i === 1)) plan1.to = { i: q.to.i }; } if (typeof q.rw === 'string') plan1.rw = q.rw; home1.draw(); if (inClaude) return; const B = await openBook(); lately = [...new Set([...store.get('recent', '').split(' '), ...QUICK])].map(c => c && B.code(c)).filter(Boolean).slice(0, 6); if (f && f.c && B.code(f.c)) { plan1.from = { p: B.code(f.c) }; plan1.to = q.to && q.to.c && B.code(q.to.c) ? { p: B.code(q.to.c) } : null; } if (plan1.rw && !nav.names(plan1.from).includes(plan1.rw)) plan1.rw = ''; home1.draw(); }
$c('hNet').onclick = () => (pals.open ? pals.hide() : pals.show()); $c('hSet').onclick = e => { const at = e.currentTarget, next = fn => () => setTimeout(fn, 0); openMenu(at, [{ label: 'Graphics', note: gfx.level.name, pick: next(() => $c('bGfx').onclick({ currentTarget: at })) }, { label: 'Sound', note: audio.on ? 'On' : 'Off', pick: () => $c('bSound').onclick() }, { label: "Co-pilot's steps", note: guide.on ? 'On: it tells you what comes next' : 'Off: it only speaks up when something is wrong', pick: () => $c('bGuide').onclick() }]); };
// the camera walks slowly round the parked aircraft
let paradeT = 0; const still1 = matchMedia('(prefers-reduced-motion:reduce)').matches;
function parade(dt) {
  ways.see(false); if (!still1) paradeT += dt; const big = Math.max(P.span, P.length), F = 34, hv = Math.tan(F * Math.PI / 360), D = 0.66 * big / Math.max(0.12, Math.min(0.62, hv * camera.aspect)) + 3, h = attitude(s).heading, az = (h + (stand && stand.in ? 122 : 38) + Math.sin(paradeT / 17) * 20) * Math.PI / 180, x = s.p[0] + Math.sin(az) * D, z = s.p[2] - Math.cos(az) * D, y = Math.max(s.p[1] + D * 0.11, env.height(x, z) + 1.6);
  camera.position.set(x, y, z); camera.up.set(0, 1, 0); camera.lookAt(s.p[0], s.p[1] - D * hv * 0.24, s.p[2]); if (camera.fov !== F) { camera.fov = F; camera.updateProjectionMatrix(); }
}

// go to where a friend is: their airport, or the island. along: I sit in their plane, so stay in it
async function visitPal(d, along = false) {
  if (going) return; const real = d.o[0] || d.o[1]; if (!along) { if (!real) { wantRw = ''; trip2 = null; visit(null, 'stand'); return; } const at = placeOf(d), B = await openBook(), L = B.near(at[0], at[1], 400000).filter(e => e[1].len > 1200), p = (L.find(e => e[1].size > 0) || L[0] || B.near(at[0], at[1], 2e6)[0] || [])[1]; if (p) { wantRw = ''; trip2 = null; visit(p, 'stand'); } return; }
  going = true; $c('tripT').textContent = 'Flying with ' + called(d); step1(0.05); trip.classList.add('on');
  try { if (!real) globe.home(); else { const at = placeOf(d), B = await openBook(), p = (B.near(at[0], at[1], 400000)[0] || [])[1]; if (!p || !await globe.go(p, step1)) throw 0; } d = net.peers.get(ride.id); if (!d) throw 0; settle(d); net.tracks.clear(); s.p[0] = d.f[0]; s.p[1] = d.f[1]; s.p[2] = d.f[2]; if (real) await globe.settle(step1, 12000); } catch (e) { going = false; leave('Could not follow ' + called(d)); }
  going = false; trip.classList.remove('on'); last = performance.now(); mark();
}
const follow = d => { visitPal(d, true); };
// start over at the nearest airport. On the real Earth that may be far from here, so wait for its ground
async function again(air) { const a = port0(), far = globe.on && Math.hypot(a.x - s.p[0], a.z - s.p[2]) > (air ? 14000 : 6000); start(air); if (!far || going) return; going = true; $c('tripT').textContent = 'To ' + a.name; step1(0.4); trip.classList.add('on'); await peek(); await globe.settle(step1); going = false; trip.classList.remove('on'); last = performance.now(); }
const mark = () => { $c('src').textContent = globe.on ? 'Sentinel-2 cloudless by EOX, USGS, © OpenStreetMap contributors, VersaTiles, Mapterhorn' : ''; txt('tMap', globe.on && AIRPORTS[0].real ? AIRPORTS[0].code || 'the world' : 'the island'); };

// labels that float over airports and players
const km = d => (d < 950 ? Math.round(d / 10) * 10 + ' m' : (d / 1000).toFixed(1) + ' km');
function place(tag, x, y, z, text, minDist) {
  va.set(x, y, z); const d = va.distanceTo(camera.position); va.project(camera);
  if (va.z > 1 || d < minDist || Math.abs(va.x) > 1.05 || Math.abs(va.y) > 1.05) { tag.style.display = 'none'; return; }
  // not through the floor of your own cockpit
  if (cams.inside && cams.panel && cockpit.ready && cockpit.hides && cockpit.hides(vLook.set(x, y, z).sub(camera.position).normalize().applyQuaternion(qLook.copy(me.group.quaternion).invert()), gfx.renderer)) { tag.style.display = 'none'; return; }
  tag.style.display = ''; tag.textContent = text + ' ' + km(d);
  tag.style.transform = `translate(${(va.x + 1) / 2 * innerWidth}px,${(1 - va.y) / 2 * innerHeight}px) translate(-50%,-6px)`;
}

// ---- what the wheels roll on: how rough it is, and whether there are joints between slabs ----
const ISLE = [{ k: 0.2, joint: 0 }, { k: 1.05, joint: 0 }], SLABS = { k: 0.4, joint: 0.45 };
function deckNow(dt) {
  if (!s.wheelsDown && s.p[1] - env.height(s.p[0], s.p[2]) > 60) return; const x = s.p[0], z = s.p[2]; let d = SLABS;
  if (globe.on) d = globe.deck(x, z) || SLABS; else { const i = AIRPORTS.findIndex(a => { const r = onRunwayAt(a, x, z); return Math.abs(r.along) < a.len / 2 + 20 && Math.abs(r.across) < a.wid / 2 + 3; }); if (i >= 0 && ISLE[i]) d = ISLE[i]; }
  env.deck.k += (d.k - env.deck.k) * Math.min(1, dt * 3); env.deck.joint = d.joint;
}

// ---- where rain cannot fall: the cabin you walk in, the hall, the tower and the jet bridges ----
const ROOMS = Array.from({ length: 6 }, () => ({ m: new THREE.Matrix4(), b: new THREE.Vector3() })), rooms = [], HULLW = { b77w: 3.0, a388: 3.45, a359: 2.88, conc: 1.36, b789: 2.80 };
function shelter() {
  rooms.length = 0; if (!crew.on || yard.drive) return rooms; const W = crew.walker, c = camera.position;
  // f: a frame with x, y, z and a heading h, the same one floors use; mid: the middle in it; half: half its size
  const add = (f, mid, half) => { if (rooms.length > 5) return; const q = ROOMS[rooms.length], a = Math.cos(f.h), n = Math.sin(f.h); q.m.set(a, 0, n, -(f.x * a + f.z * n) - mid[0], 0, 1, 0, -f.y - mid[1], n, 0, -a, -(f.x * n - f.z * a) - mid[2], 0, 0, 0, 1); q.b.set(...half); rooms.push(q); };
  if (W.cab) { const q = ROOMS[0]; q.m.copy(me.group.matrixWorld).invert(); q.b.set(HULLW[P.id] || 1.2, 7, P.length); rooms.push(q); return rooms; }
  const L = port.boxes(c.x, c.y, c.z), on = W.fl && W.fl.v && W.fl.v.k === 'bridge'; if (!on && !port.inHall(c.x, c.y, c.z) && !port.inTower(c.x, c.y, c.z)) return rooms;
  for (const b of on ? [W.fl.v] : yard.bridges.filter(b => Math.hypot(b.x - c.x, b.z - c.z) < 26).slice(0, 1)) for (const f of b.floors) { const p = f.plates[0], lo = Math.min(p[4], p[5]), hi = Math.max(p[4], p[5]); add(f, [(p[0] + p[1]) / 2, (lo + hi) / 2 + 1.2, (p[2] + p[3]) / 2], [(p[1] - p[0]) / 2 + 0.15, (hi - lo) / 2 + 1.5, (p[3] - p[2]) / 2 + 0.2]); }
  for (const [f, mid, half] of L) add(f, mid, half); return rooms;
}

// ---------- the voices in the cockpit ----------
const calls = makeCalls({ audio, show: t => tell(t) });
// ---------- the radio ----------
var atWork = false; const radio = makeRadio({ audio, show: (t, long = 6) => tell(t, long) });
const onRw = but => [...net.peers.values()].some(d => { if (d === but || d.far || d.rd || d.f[1] - env.height(d.f[0], d.f[2]) > 12) return false; return AIRPORTS.slice(0, 3).some(a => nav.ends(a).some(q => { const x = d.f[0] - q.x, z = d.f[2] - q.z, al = x * q.dx + z * q.dz; return al > 0 && al < q.len && Math.abs(z * q.dx - x * q.dz) < q.wid / 2 + 3; })); });
const phaseNow = () => { const a = attitude(s), rw = s.wheelsDown ? onRunway(a.heading) : null; if (s.wheelsDown) return after ? 'landed' : rw && Math.abs(rw.off) < 40 ? 'line' : stand && !rolled && !pushed ? (stand.in ? 'gate' : 'stand') : 'taxi'; const d = nav.end() ? nav.dev() : null; return wentUp ? 'climb' : d && d.dist < 14000 && Math.abs(d.facing) < 60 ? 'final' : 'fly'; };
const atc = makeAtc({ radio, send: () => {}, x: { id: () => P.id, get luck() { return net.luck; }, phase: phaseNow, rwOut: () => { const r = s.wheelsDown ? onRunway(attitude(s).heading) : null; return (r && r.q.name) || (startEnd(port0()) || {}).name || '36'; }, rwIn: () => (nav.end() || startEnd(port0()) || {}).name || '36', wind: () => WEATHER[weather.id].wind, busyRunway: onRw, towerMan: () => [...net.peers.values()].find(d => d.tw && !d.far) || null, hasWash: () => !!port.wash, now: () => new Date(),
  did(k) { if (k === 'push' && atStand() && !tug && !crew.on) gmap.show('push'); if (k === 'taxi' && !after) taxiTo(startEnd(port0())); if (k === 'wash' && port.wash) taxiTo({ x: port.wash.x, z: port.wash.z, a: port0(), name: 'the wash bay' }); } } });
$c('bAtc').onclick = e => { audio.wake(); radio.load(); if (atWork) { const at = e.currentTarget, L = [...net.peers.values()].filter(d => !d.far && !d.mn && !d.rd); if (!L.length) { tell('Nobody is on the radio yet. Friends in your sky show up here'); return; } if (L.length === 1) openMenu(at, atc.desk(L[0])); else openMenu(at, L.map(d => ({ label: called(d), note: (PLANES[d.plane] || PLANES.c172).name, pick: () => setTimeout(() => openMenu(at, atc.desk(d)), 0) }))); return; } openMenu(e.currentTarget, [...atc.menu(), { label: 'Type a message', note: 'A voice reads it out on the radio', pick: () => typed.open() }]); };
// my own voice to my friends. Hold the button while you speak, or tap it to stay on the air until you tap again
var onAir = false; const speakers = new Map(); const talkKey = (() => {
  const b = $c('bTalk'); let t0 = 0, held = false, stay = 0; const off = () => { held = false; clearTimeout(stay); if (onAir) { onAir = false; radio.mine(false); } radio.talk(false); b.classList.remove('on'); hudT = 0; };
  const on = async () => { if (held) return; held = true; t0 = performance.now(); audio.wake(); radio.plug(); b.classList.add('on'); const r = await radio.talk(true, net.sky); if (r === 'on') { onAir = true; radio.mine(true); hudT = 0; } else { off(); if (r === 'ready') tell('The microphone is ready. Hold the button and speak', 4); } };
  const down = () => { if (onAir) { off(); return; } on(); }, up = () => { if (!held) return; if (performance.now() - t0 < 330) { stay = setTimeout(off, 90000); return; } off(); };
  b.addEventListener('pointerdown', e => { e.preventDefault(); try { b.setPointerCapture(e.pointerId); } catch (x) { /* older browsers */ } down(); }); for (const n of ['pointerup', 'pointercancel']) b.addEventListener(n, up); b.addEventListener('contextmenu', e => e.preventDefault());
  addEventListener('keydown', e => { if (e.code === 'KeyY' && !e.repeat && !/INPUT|TEXTAREA/.test(e.target.tagName) && net.peers.size) on(); }); addEventListener('keyup', e => { if (e.code === 'KeyY' && held) off(); }); addEventListener('blur', () => { if (held) off(); }); return { down, up, off };
})();
// a typed message: everybody on the radio hears it read out loud, each friend with a voice of their own
var typed = (() => {
  const box = $c('typ'), T = $c('typT'), V = $c('typV'), url = RELAY.replace(/^ws/, 'http'), seen = new Map(); let mine = null, v = +store.get('say-voice', '-1'); if (!(v >= 0 && v < 12)) { v = Math.floor(Math.random() * 7); store.set('say-voice', String(v)); }
  const name = () => { V.textContent = v < 7 ? 'Man ' + (v + 1) : 'Woman ' + (v - 6); V.setAttribute('aria-label', 'Voice: ' + V.textContent + '. Tap for the next one'); }, shut = () => { box.classList.remove('on'); T.blur(); hudT = 0; };
  const send = t => { t = String(t).replace(/[\u0000-\u001f\u007f]+/g, ' ').replace(/\s+/g, ' ').trim().slice(0, 140); if (!t) return false; audio.wake(); mine = { n: Date.now() % 1e9, t, at: Date.now() }; radio.speak(t, v, 'You', url); return true; };
  name(); V.onclick = () => { v = (v + 1) % 12; store.set('say-voice', String(v)); name(); audio.wake(); radio.speak('Radio check', v, V.textContent, url); }; box.onsubmit = e => { e.preventDefault(); if (send(T.value)) T.value = ''; shut(); }; T.onkeydown = e => { e.stopPropagation(); if (e.key === 'Escape') shut(); };
  const open = () => { audio.wake(); box.classList.add('on'); T.focus(); }; $c('bText').onclick = () => (box.classList.contains('on') ? shut() : open());
  return { open, shut, send, get voice() { return v; }, sent: () => (mine && Date.now() - mine.at < 6000 ? [mine.n, mine.t, v] : null), hear(d) { const t = d.ty; if (seen.get(d.r) === t[0]) return; seen.set(d.r, t[0]); radio.speak(t[1], t[2], (d.n || 'A friend') + (d.tw ? ', tower' : ''), url); } };
})();
addEventListener('keydown', e => { if (e.code === 'KeyN' && !e.repeat && !e.ctrlKey && !e.metaKey && !home1.on && !atlas.open && !/INPUT|TEXTAREA/.test(e.target.tagName)) { e.preventDefault(); typed.open(); } });
// who is on the air right now: the click, the hiss and the name on the screen
function airTime() {
  for (const [id, d] of net.peers) { const v = d.mc && !d.mn; if (v && !speakers.has(id)) { speakers.set(id, 1); radio.keyed(id, true); } else if (!v && speakers.has(id)) { speakers.delete(id); radio.keyed(id, false); } } for (const id of [...speakers.keys()]) if (!net.peers.has(id)) { speakers.delete(id); radio.keyed(id, false); } if (onAir && !net.peers.size) talkKey.off();
  const c = $c('onair'), n = [...speakers.keys()].map(id => called(net.peers.get(id))), t = onAir ? 'You are on the air' : n.length ? n.join(' and ') + (n.length > 1 ? ' are talking' : ' is talking') : ''; c.classList.toggle('on', !!t); if (t && c.textContent !== t) c.textContent = t; c.classList.toggle('me', onAir);
}
// ---------- flying together ----------
flock = makeFlock({ scene, fx, s, inp, set, env, camera, gfx, net, others, store, audio, radio, calls, cams, look, makePlane, tagFor, place, txt: (id, v) => txt(id, v), pickCam, planes: PLANES, sys: SYS, box: $c('wing'), tell: (t, long) => tell(t, long), plane: () => P, me: () => me, riding: () => !!ride, onFoot: () => crew.on, sticksFly: () => sticksFly, auto: () => !!sim.auto, meet: () => meet, time: () => U.uTime.value, start: how => { if (ride) leave(); fade(() => { start(how); if (cams.moves) pickCam('chase'); }); } });
$c('bForm').onclick = e => openMenu(e.currentTarget, flock.formMenu(() => { audio.wake(); radio.load(); showSheet(false); })); $c('bAirFuel').onclick = e => openMenu(e.currentTarget, flock.fuelMenu(() => { audio.wake(); radio.load(); showSheet(false); }, setPlane)); $c('bTank').onclick = e => openMenu(e.currentTarget, flock.tankMenu(() => { hudT = 0; }));
$c('bSmoke').onclick = e => { const at = e.currentTarget; flock.press.smoke(L => openMenu(at, L)); }; for (const [id, k] of [['bHelp', 'help'], ['bGoIn', 'goIn'], ['bLetGo', 'letGo'], ['bBoomV', 'view'], ['bBoom', 'boom'], ['bLeave', 'leave'], ['bFill', 'fill']]) $c(id).onclick = () => { flock.press[k](); hudT = 0; };
// ---------- music on the plane ----------
const ear = new THREE.Vector3(), music = makeMusic({ audio, store, net, plane: () => P.id, called: (id = P.id) => PLANES[id].short, tell: t => tell(t, 3), changed: () => { hudT = 0; }, quiet: () => radio.busy > 0 || onAir || speakers.size > 0, name: id => { const d = net.peers.get(id); return d ? called(d) : 'A friend'; },
  riding: () => !!ride, luck: () => net.luck, crafts: () => [...net.peers.values()].filter(d => !d.far && !d.rd && !(ride && d.r === ride.r)).map(d => [d.r, called(d) + "'s " + (PLANES[d.plane] || PLANES.c172).short]), near: () => { if (music.host) return true; for (const d of net.peers.values()) if (!d.far && (d.rd || (ride && d.r === ride.r) || Math.hypot(d.f[0] - s.p[0], d.f[1] - s.p[1], d.f[2] - s.p[2]) < 2600)) return true; return false; },
  where: (id, host = 0) => { if (host) { const h = host === net.luck ? 'me' : (idOf(byLuck(host) || {}) || null); if (!h) return null; id = h; } const d = id === 'me' ? null : net.peers.get(id); if (id !== 'me' && (!d || d.far)) return null; const shut = cams.inside || !!(crew.on && crew.walker.cab), mine = !d || (d.rd ? d.rd === net.luck || (ride && d.rd === ride.r) : ride && d.r === ride.r); let g, L; if (mine) { g = me.group; L = P.length; if (shut) return { d: 0, in: true, x: 0 }; } else { const k = d.rd ? idOf(byLuck(d.rd)) : id, o = others.get(k); if (!o) return null; g = o.plane.group; L = o.P.length; } ear.copy(g.position).sub(camera.position); const r = ear.length(); ear.applyQuaternion(rq.copy(camera.quaternion).invert()); return { d: Math.max(0, r - L * 0.5), in: false, shut, x: ear.x / Math.max(1, r) }; } });
const musicMenu = at => { const go = L => openMenu(at, L || music.menu(q => setTimeout(() => go(q), 0))); go(); }; $c('bSong').onclick = e => { const at = e.currentTarget; audio.wake(); music.ready.then(() => musicMenu(at)); }; $c('bMusic').onclick = () => (music.has ? music.flip() : music.choose()); setInterval(() => music.update(), 100);
addEventListener('keydown', e => { if (e.code === 'KeyU' && !e.repeat && !/INPUT|TEXTAREA/.test(e.target.tagName)) music.has ? music.flip() : music.choose(); });

// ---------- targets, bombs and missiles ----------
arms = makeArms({ store, called, alarm: $c('alarm'), scene, fx, s, inp, set, env, camera, gfx, net, others, audio, radio, cams, look, tagFor, place, chase: () => pickCam('chase'), dense: (a, b) => trees.dense(a, b), clear: (a, b, r) => { CLEARED.push({ x: a, z: b, r }); trees.replant([a - r, b - r, a + r, b + r]); }, sys: SYS, box: $c('arms'), frameBox: $c('lockon'), tell: (t, long) => tell(t, long), plane: () => P, me: () => me, flock: () => flock, riding: () => !!ride, onFoot: () => crew.on, sticksFly: () => sticksFly, auto: () => !!sim.auto, earth: () => globe.on, port: () => port0(), shootReady: v => $c('bShoot').classList.toggle('on', v) });
$c('bLock').onclick = e => { audio.wake(); radio.load(); openMenu(e.currentTarget, arms.menu()); }; $c('bShoot').onclick = () => { arms.press.shoot(); hudT = 0; }; $c('bArm').onclick = () => { arms.press.arm(); hudT = 0; }; $c('bSee').onclick = () => { arms.press.see(); hudT = 0; }; $c('bLoad').onclick = () => { arms.press.load(); hudT = 0; };
// ---- inside an airliner: the cockpit's door, the cabin, the stairs, the seats (inside.js) ----
inside = makeInside({ s, crew, cams, look, camera, sys: SYS, audio, tell: (t, l) => tell(t, l), U, gfx, env, port, yard: () => yard, ride: () => ride, plane: () => P, model: () => me, cockpit: () => cockpit, heading: () => attitude(s).heading, agl: () => s.p[1] - env.height(s.p[0], s.p[2]), map: (g, w, h, v) => gmap.paint(g, w, h, v), trip: () => { const q = nav.dest && nav.end(), d = q ? nav.far() : 0, v = Math.hypot(s.v[0], s.v[2]); return { to: q ? nav.short : '', km: d / 1000, min: v > 20 ? d / v / 60 : 999, up: airUp }; } });
$c('bDoor').onclick = () => { inside.act.thing(); hudT = 0; }; $c('bSitC').onclick = () => { inside.act.seat(); hudT = 0; }; for (const [id, k] of [['bBlind', 'blind'], ['bTable', 'table'], ['bLamp', 'lamp']]) $c(id).onclick = () => { inside.act[k](); hudT = 0; };
meet = makeMeet({ s, inp, set, net, others, env, planes: PLANES, plane: () => P, tell: (t, long) => { if (t) tell(t, long); }, called, flock: () => flock, arms: () => arms, box: $c('ask'), chime: (v, r) => { audio.wake(); audio.shot('chime', v, r); }, sys: SYS, cams, sticksFly: () => sticksFly, auto: () => !!sim.auto, fade, start: how => { if (ride) leave(); start(how); if (cams.moves || crew.on) pickCam('chase'); } });
$c('bFlare').onclick = () => arms.press.flare(); { const B = $c('bBomb'), off = () => arms.press.bomb(false); B.onpointerdown = e => { audio.wake(); try { B.setPointerCapture(e.pointerId); } catch (q) { /* a test without a finger */ } arms.press.bomb(true); }; B.onpointerup = B.onpointercancel = B.onlostpointercapture = off; addEventListener('keydown', e => { if (e.code === 'KeyO' && !e.repeat && !/INPUT|TEXTAREA/.test(e.target.tagName)) arms.press.bomb(true); }); addEventListener('keyup', e => { if (e.code === 'KeyO') off(); }); } $c('bRange').onclick = e => openMenu(e.currentTarget, globe.on ? [{ label: 'Only on the island', note: 'Choose the island on the main menu, then the range', pick() {} }] : Object.keys(LOAD).map(id => ({ label: PLANES[id].short, note: id === 'b2' ? '16 bombs, does it all by itself' : LOAD[id].m + ' missiles', cur: id === P.id, pick: () => { audio.wake(); radio.load(); showSheet(false); if (ride) leave(); fade(() => { if (P.id !== id) { fit(id); store.set('plane', id); } start('range'); if (cams.moves) pickCam('chase'); }); } })));
addEventListener('keydown', e => { if (e.repeat || /INPUT|TEXTAREA/.test(e.target.tagName)) return; if (e.code === 'KeyL') $c('bLock').click(); if (e.code === 'Enter' && arms.target) arms.press.shoot(); });
// ---- the terminals around you, and the steps, the bridge and the hall for where you parked ----
let termT = 0, yardFor = null; function portsTick() {
  if (going) return; if (!globe.on) { port.terminals([isleTerm()]); return; } const L = AIRPORTS.filter(a => a.real && a.real.term).map(a => [Math.hypot(a.x - s.p[0], a.z - s.p[2]), a]).filter(q => q[0] < 26000).sort((p, q) => p[0] - q[0]); port.terminals(L.map(q => termOf(q[1])));
  if (!s.wheelsDown || s.crashed || tug || ride || yard.drive || Math.hypot(...s.v) > 0.4 || !L.length) return; const a = L[0][1]; if (yardFor && yardFor[0] === a.code && Math.hypot(yardFor[1] - s.p[0], yardFor[2] - s.p[2]) < 14) return;
  // on a stand, or out of the plane anywhere on the field
  const h = attitude(s).heading, q = a.real, c = Math.cos(h * Math.PI / 180), n = Math.sin(h * Math.PI / 180); let on = null; for (const t of q.stands) { const x = q.ox + t.x * q.sc, z = q.oz + t.z * q.sc; if (Math.hypot(x - s.p[0], z - s.p[2]) < 34) on = t; } if (!on && !crew.on) return;
  yardFor = [a.code, s.p[0], s.p[2]]; const S = { x: s.p[0], z: s.p[2], hdg: h, dx: n, dz: -c, name: on ? on.name : 'the apron', in: !!(on && on.in && on.dx * n - on.dz * c > 0.9) }; yard.atStand(S, P, gatesOf(a, S)); setPort(a, S);
}
// a ride between the plane and the entrance, when they are far apart
function shuttle() { if (!crew.on || yard.drive || crew.walker.cab || shove) return null; const W = crew.walker, D = port.door(5); if (!D) return null; const T = port.term, B = T ? port.back(T, T.well.u, T.D + 5) : D, d = Math.min(Math.hypot(W.x - D[0], W.z - D[1]), Math.hypot(W.x - B[0], W.z - B[1])), e = Math.hypot(W.x - s.p[0], W.z - s.p[2]); return s.wheelsDown && d < 26 && e > 110 && W.y < D[3] ? 'plane' : !W.fl && d > 70 && d < 4000 ? 'door' : null; }
$c('bBus').onclick = () => { const to = shuttle(); if (!to) return; fade(() => { if (to === 'door') { const D = port.door(8); crew.setAt(D[0], env.height(D[0], D[1]), D[1], -D[2]); } else { const h = s.wheelsDown ? attitude(s).heading * Math.PI / 180 : 0, k = P.span / 2 + 6; crew.setAt(s.p[0] - Math.cos(h) * k, env.height(s.p[0], s.p[2]), s.p[2] - Math.sin(h) * k, -h - Math.PI / 2); } hudT = 0; }); };
function placeButtons() {
  { const k = shuttle(), e = $c('bBus'); e.hidden = !k; if (k) txt('bBus', k === 'door' ? 'Ride to the terminal' : 'Ride to my plane'); }
  const W = crew.walker, on = crew.on && !yard.drive, t = on ? inTower() : 0, b = (id, v, text) => { const e = $c(id); e.hidden = !v; if (v && text) txt(id, text); }; if (atWork && t !== 2 && !(yard.drive)) setWork(false); const base = on && t === 1 && port.tower && W.y < port.tower.y + 1; b('bLift', base || t === 2, t === 2 ? 'Lift down' : 'Take the lift up'); b('bWork', t === 2, atWork ? 'Tower menu' : 'Work as the tower');
  atSpot = on && !W.cab ? port.spot(W.x, W.y, W.z) : null; if (atSpot && atSpot.kind === 'bin' && !item) atSpot = null; b('bTake', !!atSpot, atSpot ? (atSpot.kind === 'bin' ? 'Throw it away' : atSpot.kind === 'coffee' ? 'Get a drink' : 'Get a snack') : ''); b('bEat', !!(item && item.left > 0 && on && !shove), item && item.kind === 'coffee' ? 'Drink' : 'Eat'); const sv = shove || shoveNear(); b('bShove', !!sv, shove ? 'Let go' : sv ? sv.name : ''); if (shove) $c('bOut').hidden = $c('bSeat').hidden = $c('bVeh').hidden = true;
  { const L = atWork && lines.draw(); $c('twr').classList.toggle('on', L); document.body.classList.toggle('lines', L); }
}
// buttons for things on wheels
let vehNow = null, hookNow = null, downNow = null, goUp = false; $c('bDown').onclick = () => { if (!downNow) return; const q = downNow, m = yard.mouthOf(q), c = Math.cos(q.cy), n = Math.sin(q.cy); const up = goUp; fade(() => { if (up) { crew.setAt(m.X - c * 0.3, q.y + q.yc, m.Z - n * 0.3); hudT = 0; return; } const X = m.X + c * 2.6, Z = m.Z + n * 2.6; crew.setAt(X, env.height(X, Z), Z); hudT = 0; }); }; $c('bVeh').onclick = () => { if (yard.drive) { const w = yard.leave(); if (w) crew.setAt(w.x, w.y, w.z); look.yaw = look.pitch = 0; hudT = 0; } else if (vehNow) { yard.enter(vehNow); look.yaw = look.pitch = 0; hudT = 0; } }; $c('bHook').onclick = () => { if (yard.drive === yard.tug && yard.tug.hook) { const mine1 = yard.tug.hook.me; yard.unhook(); if (mine1 && tug) untug('Unhooked. Parking brake on'); } else if (hookNow) yard.hook(hookNow); hudT = 0; };
function yardButtons() {
  const v = $c('bVeh'), h = $c('bHook'), d = yard.drive; vehNow = crew.on && !d ? yard.near(crew.walker.x, crew.walker.z, crew.walker.y) : null; hookNow = d ? yard.hookable() : null; v.hidden = !(d || vehNow); if (!v.hidden) txt('bVeh', d ? 'Step off' : 'Drive the ' + vehNow.name); h.hidden = !(hookNow || (d === yard.tug && d.hook)); if (!h.hidden) txt('bHook', hookNow ? 'Hook on' : 'Unhook'); if (d) { $c('bOut').hidden = true; $c('bSeat').hidden = true; } { const w = crew.walker, up = crew.on && !d && !w.cab && !w.fl ? yard.bridges.find(q => { const g = q.g.userData.base.position; return Math.hypot(q.x + g.x - w.x, q.z + g.z - w.z) < 3.4; }) : null, b = up || (crew.on && !d ? yard.bridges.find(q => { const m = yard.mouthOf(q); return Math.hypot(m.X - w.x, m.Z - w.z) < 2.6 && w.y - env.height(w.x, w.z) > 2; }) : null); downNow = b; goUp = !!up; $c('bDown').hidden = !b; if (b) txt('bDown', up ? 'Go up to the bridge' : 'Go down'); } document.body.classList.toggle('foot', crew.on); { const b = $c('bTalk'), v = net.peers.size > 0 && !home1.on; b.hidden = !v; if (v) txt('tTalk', onAir ? 'tap to stop' : 'hold or tap'); $c('bText').hidden = !v; const n1 = $c('bNose'); n1.hidden = !(P.reheat || (P.cargo && s.wheelsDown && Math.hypot(s.v[0], s.v[2]) < 0.5)) || home1.on || crew.on || !!ride; if (!n1.hidden) txt('tNose', P.cargo ? (bowUp ? 'close it' : 'open it') : noseMode ? NOSES[noseMode] : s.droop > 0.98 ? '12.5\u00b0 down' : s.droop > 0.02 ? Math.round(s.droop * 125) / 10 + '\u00b0 down' : s.visor > 0.5 ? 'up, visor down' : 'up'); }
}
function speakUp(agl, vs, kt, a) {
  if (going || ride) return; let closing = false; if (!s.wheelsDown && agl < 1500 && s.ias > 40) { const g0 = env.height(s.p[0], s.p[2]); for (const T of [4, 7, 10]) { const g = env.height(s.p[0] + s.v[0] * T, s.p[2] + s.v[2] * T); if (g > s.p[1] + s.v[1] * T - 20 && g > g0 + 70) closing = true; } }
  const nd = !s.wheelsDown && s.gear > 0.9 && agl < 320 && agl > 25 ? nav.dev() : null, low1 = !!nd && nd.dist < 9000 && nd.t > 600 && Math.abs(nd.loc) < 4 && Math.abs(nd.facing) < 40 && nd.gs < -0.9;      // on the way in to a runway, but under the glide path
  const low = P.wheels[1] ? P.wheels[1].r[1] : 0; calls.update({ kind: P.mil ? 'fighter' : P.kind, airbus: /^a3/.test(P.id), agl: Math.max(0, (agl + low) * FT), vs, kt, ground: s.wheelsDown > 0, thr: inp.throttle, gear: s.gear, bank: a.bank, stall: s.stall > 0.35, crashed: !!s.crashed, vr: P.vRotate * KT, v1: P.vRotate * KT - 5, vapp: P.vApp * KT, flapsOk: P.autoFlap || inp.flaps >= P.flaps.length - 2, min: 200, closing, low: low1, over: s.belly }, 0.1);
}

// ---------- wind: warnings that come from what the air really does right now ----------
let head0 = null, shearT = 0, crossT = 0, aheadT = 0, roughT = 0; const COUNTW = { head: 0 };
function windWatch(a, kt, agl) {
  shearT -= 0.1; crossT -= 0.1; aheadT -= 0.1; roughT -= 0.1; if (going || ride || s.crashed) { head0 = null; return; } const w = env.wind ? env.wind(s.p, s.t) : null; if (!w) return; const h = a.heading * Math.PI / 180, head = -(w[0] * Math.sin(h) - w[2] * Math.cos(h)) * KT, up = w[1] * KT;
  // the wind on the nose drops away, or the air sinks: the plane loses speed and height at once
  if (head0 === null) head0 = head; head0 += (head - head0) * 0.025; const loss = head0 - head; COUNTW.head = head; COUNTW.loss = loss;
  const low = agl < 1500, C = weather.cell; if (low && kt > 45 && !s.wheelsDown && (loss > 15 || (loss > 9 && up < -7)) && shearT <= 0) { shearT = 9; calls.log.push('shear'); calls.human('Wind shear! Wind shear! Wind shear!'); tell('Wind shear: full power, nose up 15°, leave the wheels and flaps alone'); }
  else if (C.on && kt > 45 && agl < 2300 && aheadT <= 0 && shearT <= 0) { const dx = C.x - s.p[0], dz = C.z - s.p[2], d = Math.hypot(dx, dz); if (d < 4600 && d > 900 && (dx * Math.sin(h) - dz * Math.cos(h)) / d > 0.9) { aheadT = 45; calls.log.push('ahead'); calls.human('Wind shear ahead'); tell('Wind shear ahead: go around, or be ready with full power'); } }
  // wind from the side: said once on the way in, and once before you take off
  const q = !s.wheelsDown && nav.end() ? nav.end() : s.wheelsDown && kt < 30 ? (onRunway(a.heading) || {}).q : null, d = q && !s.wheelsDown ? nav.dev() : null; if (crossT <= 0 && q && (s.wheelsDown ? inp.throttle > 0.3 : d && d.t > 1500 && d.dist < 11000 && Math.abs(d.loc) < 8 && agl < 3500)) {
    const [mean, gust, from] = WEATHER[weather.id].wind, v = (mean + gust * 0.6) * KT, x = v * Math.sin((from - q.hdg) * Math.PI / 180), n = Math.round(Math.abs(x)); crossT = 150; if (n >= 10) { const side = x > 0 ? 'right' : 'left', much = n > P.xwind; calls.log.push('cross'); calls.human(`Crosswind ${n} knots from the ${side}`); if (much) tell(`Crosswind ${n} kt from the ${side}: more than this plane is made for (${P.xwind} kt)`); else tell(`Crosswind ${n} kt from the ${side}: point the nose into it, straighten just before you touch`); } }
  if (!s.wheelsDown && weather.rough > 3.4 && agl > 300 && roughT <= 0) { roughT = 240; tell('Rough air: fly a little slower and let it bounce'); }
}

// ---------- the co-pilot ----------
let pushed = false, rolled = false, wentUp = false, after = false, upT = 0, flapWas = 0, flapT = 0, oops = {}, offLine = 0, still = 0;
// the runway under the wheels, seen the way the nose points
function onRunway(h) { let b = null, bd = 1e9; for (const a of AIRPORTS.slice(0, 3)) for (const q of nav.ends(a)) { const x = s.p[0] - q.x, z = s.p[2] - q.z, al = x * q.dx + z * q.dz, ac = Math.abs(z * q.dx - x * q.dz), off = Math.abs((h - q.hdg + 540) % 360 - 180); if (al > -40 && al < q.len + 40 && ac < q.wid / 2 + 4 && off < bd) { bd = off; b = q; } } return b && { q: b, off: ((h - b.hdg + 540) % 360) - 180, a: b.a }; }
// fast planes in thick air: the speed the skin can take is reached long before the Mach number they are famous for. Say it once in a while
let thickT = 0, thickAt = -1e9; const needsHeight = P => { for (let h = 0; h < 30000; h += 250) { const A = air(h); if (P.machMax * A.sound * Math.sqrt(A.sigma) < P.vmo * 0.985) return Math.round(h * FT / 1000) * 1000; } return 0; };
function thickAir() { if (!P.ram || s.wheelsDown || home1.on) return; thickT = s.ias > P.vmo * 0.94 && s.mach < P.machMax - 0.12 ? thickT + 0.1 : 0; if (thickT > 5 && performance.now() - thickAt > 120000) { thickAt = performance.now(); thickT = 0; tell(`${Math.round(P.vmo * KT / 10) * 10} knots is the limit in air this thick. Climb: Mach ${P.machMax.toFixed(1)} needs ${needsHeight(P).toLocaleString('en')} ft or more`, 7); } }
function look2(a, kt, vs, agl) {
  thickAir();
  if (!guide || home1.on || going || ride || flock.job || arms.target || meet.job) { if (guide && (ride || going || flock.job)) $c('guide').className = ''; return; } const dt = 0.1, low = P.wheels[1] ? P.wheels[1].r[1] : 0, ft = Math.max(0, (agl + low) * FT), ground = s.wheelsDown > 0, gk = Math.hypot(s.v[0], s.v[2]) * KT, i = inp.flaps | 0, V = f => nav.slowest(f) * KT;
  if (!ground) { upT += dt; if (!wentUp && upT > 0.3 && upT < 6 && ft < 400 && vs > 150) wentUp = true; if (ft > 2600 || (vs < -350 && ft > 500 && upT > 25)) wentUp = false; if (upT > 3) { after = true; if (bound) { bound = null; ways.hide(); } stand = ft > 200 ? null : stand; } flown0 = true; } else { if (upT > 3) wentUp = false; upT = 0; flown0 = false; }
  if (i < flapWas) { flapT = 14; oops.flaps = Math.max(oops.flaps || 0, flapWas); } else if (flapT > 0 && !guide.card) { flapT -= dt; if (flapT <= 0) oops.flaps = 0; } if (i >= (oops.flaps || 0) && !guide.card) oops.flaps = 0; flapWas = i;
  const bad = { cutL: SYS.cutL, cutR: SYS.cutR, mags: SYS.mags < 1, mix: SYS.mixture < 0.12, bat: !SYS.battery, gen: !SYS.gen, avi: !SYS.avionics, dL: SYS.doorL, dR: SYS.doorR }; for (const k in bad) oops[k] = guide.card ? oops[k] || bad[k] : bad[k];
  const rw = ground ? onRunway(a.heading) : null, d = nav.end() ? nav.dev() : null, run = SYS.wantRun() > 0.99 && SYS.run > 0.9, big = P.kind === 'airliner', near = { airliner: 32000, prop: 9500, fighter: 26000 }[P.kind], final = !!d && !ground && d.t > -d.q.len && d.dist < 13000 && Math.abs(d.facing) < 45 && Math.abs(d.loc) < 6 && !wentUp;
  if (ground && s.airT < 0.1 && after && rw && gk < 45 && !bound && !tug) { const at = rw.q.at || AIRPORTS.find(p => nav.ends(p).some(e => Math.hypot(e.x - rw.q.x, e.z - rw.q.z) < 2)), st = at && ways.pick(at, P, (x, z) => !taken(x, z, P.span / 2 + 35), 0); if (st) { st.a = at; taxiTo(st); stand = st; pushed = false; } }
  if (bound && ground && ways.path && !tug) { const w = ways.along(s.p[0], s.p[2]); offLine = w && w.d > 70 && gk > 3 ? offLine + dt : 0; if (offLine > 3) { offLine = 0; taxiTo(bound); } }
  still = ground && gk < 1 ? still + dt : 0; const parked = after && stand && Math.hypot(s.p[0] - stand.x, s.p[2] - stand.z) < 30;
  if (tug) pushed = true; else if (ground && gk > 6) rolled = true;
  // parked with the engines off for a while: ready for the next flight
  if (parked && gk < 1 && SYS.run < 0.05) { down1 += dt; if (down1 > 9) { const off = Math.abs((a.heading - stand.hdg + 540) % 360 - 180); stand = { ...stand, in: stand.in ? off < 90 : off > 90 }; after = pushed = rolled = false; down1 = 0; taxiTo(startEnd(port0())); } } else down1 = 0;
  const phase = ground ? after ? (gk > 35 ? 'landed' : (parked && gk < 6) || (still > 6 && !rw) ? 'stop' : 'taxi') : rw && Math.abs(rw.off) < 40 ? (gk > 30 ? 'roll' : 'line') : (stand && !rolled) || tug ? 'park' : 'taxi' : wentUp ? 'climb' : final && ft < 130 ? 'flare' : d && d.dist < near && (s.p[1] - d.q.elev[d.q.e]) < near * 0.075 + 250 && (SYS.ap.nav ? nav.toGo() < near * 0.38 : d.t > -300 && Math.abs(d.facing) < 100) ? 'approach' : 'cruise';
  if (phase === 'roll' && ways.path) ways.hide(); const f = P.autoFlap ? s.flap : P.flaps[i][1];
  guide.update({ P, kind: P.mil ? 'fighter' : P.kind, sys: SYS, ap: SYS.ap, was: oops, ground: ground || upT < 0.35, kt, vs, agl: ft, paved: env.paved(s.p[0], s.p[2]), wreck: !!s.crashed || s.belly, power: SYS.power(), run: SYS.run, runs: run, alt: s.p[1] * FT, thr: inp.throttle, rev: inp.rev, chute: s.chute, brake: inp.brake, flaps: i, wasFlaps: oops.flaps || 0, flapsOkTo: P.autoFlap || Math.abs(i - P.takeoffFlap) <= (P.takeoffFlap ? 1 : 0), spoilers: inp.spoilers, gearDown: !!inp.gear || !!P.fixedGear, gear: s.gear, trim: inp.trim, mach: s.mach, stall: s.stall > 0.35, bank: a.bank, gk,
    vr: P.vRotate * KT, vapp: P.vApp * KT, vmin: V(f), vclean: V(0) * (big ? 1.24 : 1.3), vfe: big ? 268 - 86 * f : P.kind === 'prop' ? (f < 0.5 ? 110 : 85) : 400, vlo: big ? 270 : 300, climbing: wentUp || (vs > 300 && inp.throttle > 0.6), final, phase, nosein: !!(stand && stand.in), pushed, tug: !!tug, rw: bound && bound.name && bound.len ? bound.name : rw ? rw.q.name : '', off: rw ? rw.off : 0, after, toStand: after && !!ways.path, dest: nav.name, land: d ? d.q.name : '', km: Math.round((nav.far() || 0) / 1000), left: d ? d.dist : 0, gs: d && d.t > 800 ? d.gs : 0,
    noticed(c) { audio.shot('chime', 0.7, 1); }, settled(id) { oops = {}; tell('Good. All sorted'); } }, dt);
}
let flown0 = false, down1 = 0;
// show where a switch is: a ring around it in the cockpit, a frame round the button beside the picture
let ringOn = null; const ring = $c('ring');
function point(w) {
  const b = w.b && $c(w.b), sw = cockpit && ((w.r && cockpit.switches.find(q => w.r.includes(q.role))) || (w.c && cockpit.levers[w.c] ? w.c : null)); if (w.b === 'bAP') panel.toggle(true); const e = b && b.getBoundingClientRect().width ? b : null;
  if (e) { e.classList.remove('here'); void e.offsetWidth; e.classList.add('here'); setTimeout(() => e.classList.remove('here'), 3200); }
  if (sw && (cams.panel || !e) && !crew.on) { const go = () => { if (!cockpit || !cockpit.ready) return; const v = cockpit.toward(sw, cams.seat); if (!v) return; look.yaw = Math.atan2(Math.sin(look.yaw), Math.cos(look.yaw)); glide = [v[0], clamp(v[1], -1.4, 1.3), clamp(v[2] * 1.5, 1, 2.4)]; ringOn = { sw, t: 5 }; }; if (!cams.panel || cams.part) { pickCam('captain'); setTimeout(go, 350); } else go(); } else if (!e) tell('Look for it in the cockpit');
}
function ringing(dt) { if (!ringOn) return; ringOn.t -= dt; const at = ringOn.t > 0 && cams.panel && cockpit ? cockpit.seen(ringOn.sw) : null; if (!at) { ringOn = null; ring.className = ''; return; } ring.className = at[2] < 1 ? 'on' : ''; ring.style.transform = `translate(${at[0]}px,${at[1]}px)`; }
guide = makeGuide({ box: $c('guide'), point, on: store.get('steps', 'off') === 'on' });
// ---------- where to fly to ----------
const townOf = p => (p.city || '').replace(/\s*\(.*$/, '') || p.name, panel = makePanel({ box: $c('ap'), sys: SYS, nav, tell: t => tell(t), click: () => audio.shot('click', 0.4, 1.2),
  places(at) {
    const L = []; if (globe.on) { const e = globe.spot; openBook().then(B => { const near = B.near(e[0], e[1], 420000).filter(q => q[1].size > 0 || q[0] < 40000).slice(0, 40).sort((a, b) => b[1].size - a[1].size || a[0] - b[0]).slice(0, 6); openMenu(at, [{ label: 'Choose on the map', note: 'Any airport in the world', pick: () => atlas.ask('Fly to here', p => { if (p) { nav.go({ p }); tell('Next stop: ' + townOf(p) + '. Tap NAV'); } }, true) }, ...near.map(([m, p]) => ({ label: townOf(p), note: [p.iata || p.icao, m < 1000 ? 'here' : Math.round(m / 1000) + ' km'].join(', '), cur: nav.dest && nav.dest.p === p, pick: () => { nav.go({ p }); tell('Next stop: ' + townOf(p) + '. Tap NAV'); } }))]); }); return; }
    AIRPORTS.forEach((a, i) => L.push({ label: a.name, note: Math.round(a.len).toLocaleString('en') + ' m of runway', cur: nav.dest && nav.dest.i === i, pick: () => { nav.go({ i }); tell('Next stop: ' + a.name + '. Tap NAV'); } })); openMenu(at, L);
  },
  runways(at) { openMenu(at, nav.list(nav.dest).map(q => ({ label: 'Runway ' + q.name, note: Math.round(q.len / 10) * 10 + ' m' + (q.soft ? ', grass' : ''), cur: nav.end().name === q.name, pick: () => { nav.runway(q.name); tell('Landing on runway ' + q.name); } }))); } });

const cduBox = makeCduBox({ box: $c('cdu'), cdu, click: () => audio.shot('click', 0.45, 1.25) }); $c('bCdu').onclick = () => { cduBox.toggle(); if (cduBox.on) panel.toggle(false); };
// cockpit lights: everything on, only the soft panel light, or all off so that just the lettering glows
const LIGHTS = [['All on', 'Ceiling lamp and panel light', 0.85, 0.7, 0.75], ['Panel light', 'Soft light on the instruments', 0, 0.4, 0.65], ['Lights off', 'Only the lettering and the screens glow', 0, 0, 0.5]], litNow = () => (SYS.dome > 0.15 ? 0 : SYS.flood > 0.05 ? 1 : 2);
const setLit = i => { [SYS.dome, SYS.flood, SYS.panel] = LIGHTS[i].slice(2); store.set('lit', i); if (cockpit) cockpit.agree(); }; { const i = +store.get('lit', '1'); setLit(LIGHTS[i] ? i : 1); }
$c('bLit').onclick = e => openMenu(e.currentTarget, LIGHTS.map(([label, note], i) => ({ label, note, cur: litNow() === i, pick: () => { setLit(i); audio.shot('click', 0.5, 0.9); } })));
// ---------- instruments ----------
let hudT = 0, flown = false;
const txt = (id, v) => { const e = $c(id); if (e.textContent !== v) e.textContent = v; };
function hud(dt) {
  hudT -= dt; if (hudT > 0) return; hudT = 0.1;
  const a = attitude(s), kt = Math.round(s.ias * KT), alt = Math.round(s.p[1] * FT / 10) * 10, vs = Math.round(s.v[1] * FT * 60 / 50) * 50, agl = s.p[1] - env.height(s.p[0], s.p[2]);
  const hd = String(Math.round(a.heading) % 360).padStart(3, '0'), pwr = Math.round(s.thr * 100) + '%' + (s.burner > 0.05 && (P.kind === 'fighter' || P.reheat) ? (P.reheat ? ' reheat' : ' AB') : ''), rv = s.rev > 0.02 ? 'REV ' + Math.round(s.rev * 100) + '%' : '';
  txt('vSpd', kt + ' kt' + (s.mach > 0.5 ? '  M' + s.mach.toFixed(2) : '')); txt('vAlt', alt.toLocaleString('en') + ' ft'); txt('vHdg', hd + '°'); txt('vVs', (vs > 0 ? '+' : '') + vs); txt('vPwr', rv || pwr); txt('vFuel', ride ? '' : flock.tank.real ? Math.ceil(flock.low() * 100) + '%' : 'free'); txt('tTank', flock.tank.real ? Math.ceil(flock.low() * 100) + '%, real' : 'never runs out'); txt('vG', (s.wheelsDown ? 1 : s.g).toFixed(1));
  { const q = nav.dest && nav.end(), D = q ? nav.far() : Math.hypot(s.p[0] - port0().x, s.p[2] - port0().z); txt('vRwy', km(D || 0)); txt('nRwy', q ? 'To ' + nav.short : 'To runway'); }
  speakUp(agl, vs, kt, a); windWatch(a, kt, agl * FT);
  // the buttons say what each thing is doing
  const gearTxt = P.fixedGear ? 'fixed' : s.gear > 0.95 ? 'down' : s.gear < 0.05 ? 'up' : 'moving', flapTxt = P.autoFlap ? 'auto' : P.flaps[inp.flaps][0].toLowerCase();
  const spTxt = !P.spoilers ? 'none' : ['off', 'flight', 'armed'][inp.spoilers], trimTxt = P.fbw ? 'auto' : (inp.trim > 0 ? '+' : '') + Math.round(inp.trim * 100) + '%';
  txt('tGear', gearTxt); txt('tFlap', flapTxt); txt('tSpoil', spTxt); txt('tTrim', trimTxt); txt('tPark', inp.brake ? 'on' : 'off'); txt('tPlane', P.short); document.body.classList.toggle('armed', !!LOAD[P.id]); txt('tWx', WEATHER[weather.id].name.replace('Thunderstorm', 'Storm')); txt('tCam', cams.name); txt('tNext', cams.peek(1)); const mv = cams.moves && !sticksFly; txt('capL', cams.walk ? (yard.drive ? 'Drive' : 'Walk / run') : cams.roam ? (crew.hasDeck() ? 'Walk' : 'Lean') : mv ? 'Move camera' : inp.rev > 0 ? `Reverse ${Math.round(inp.rev * 100)}%\u2002 Rudder ${share(inp.yaw, 'R', 'L')}` : `Power ${Math.round(inp.throttle * 100)}%\u2002 Rudder ${share(inp.yaw, 'R', 'L')}`); txt('capR', cams.walk || cams.roam ? 'Look' : mv ? 'Turn camera' : `Roll ${share(inp.roll, 'R', 'L')}\u2002 Pitch ${share(inp.pitch, 'up', 'down')}`); $c('bStick').hidden = !cams.moves || cams.walk || cams.roam; feet(); if (cams.moves) txt('bStick', mv ? 'Fly the plane' : 'Move the camera'); txt('tGfx', gfx.level.name.toLowerCase()); txt('tTime', gfx.time === 'live' ? 'live' : TIMES[gfx.time].name.toLowerCase()); txt('tSound', audio.on ? 'on' : 'off');
  $c('bGear').disabled = !!P.fixedGear; $c('bFlap').disabled = !!P.autoFlap; $c('bSpoil').disabled = !P.spoilers; $c('bTrim').disabled = !!P.fbw;
  $c('bPark').classList.toggle('on', !!inp.brake); $c('bSpoil').classList.toggle('on', inp.spoilers > 0);
  $c('pwFill').style.height = Math.max(inp.throttle, inp.rev) * 100 + '%'; $c('pwFill').className = inp.rev > 0 ? 'rev' : ''; $c('bRev').hidden = !P.reverse && !P.chute; txt('bRev', P.cobra && !s.wheelsDown ? 'Cobra' : P.chute ? s.chute > 0 ? 'Drop chute' : 'Chute' : 'Reverse'); $c('bRev').classList.toggle('on', inp.rev > 0 || s.chute > 0 || s.cobra > 0); $c('under').hidden = cams.moves && !sticksFly;
  // warnings and first-flight help
  const lowNoGear = !P.fixedGear && !inp.gear && agl < 250 && s.v[1] < -1 && !s.wheelsDown;
  txt('warn', s.stall > 0.35 && !(s.cobra > 0) ? 'Stall: push the nose down' : lowNoGear ? 'Wheels are up' : s.crashed ? '' : (i => (s.dmg[i] > 0.15 ? PARTS[i] + (s.dmg[i] > 0.6 ? ' badly damaged' : ' damaged') : s.belly && s.scrape > 1 ? 'Wheels are up: sliding on the belly' : s.belly ? 'Wheels-up landing. Tap Restart' : ''))(s.dmg.indexOf(Math.max(...s.dmg))));
  look2(a, kt, vs, agl); panel.draw(); if (SYS.say) { tell(SYS.say); SYS.say = null; } { const r = SYS.run, w = SYS.wantRun(); txt('tEng', w > 0.99 ? (r > 0.97 ? 'on' : 'starting ' + Math.round(r * 100) + '%') : w > 0.3 ? 'one off' : r > 0.05 ? 'stopping' : 'off'); $c('bEng').classList.toggle('on', w < 0.99); } txt('tAP', SYS.ap.on ? (SYS.ap.gs === 'on' ? 'landing' : SYS.ap.loc === 'on' ? 'LOC' : SYS.ap.nav ? 'NAV' : 'on') : 'off'); $c('bAP').classList.toggle('on', SYS.ap.on); txt('tGuide', guide.on ? 'on' : 'off'); { const q = atStand(), b = $c('bPush'); b.hidden = !(s.wheelsDown && !ride && !crew.on && !(cams.moves && !cams.walk) && (tug || (q && !pushed))); txt('bPush', tug ? 'Stop the tug' : 'Push back'); }
  crowded = !!ride || company().length > 0; if (gave && !crowded) takeBack(); { const a = ride ? null : company().find(d => d.ask); if (a && !gave && performance.now() - askT > 5000) { askT = performance.now(); tell(called(a) + ' asks for the controls'); } } if (!crowded && crew.seat && !crew.on && cams.panel && !crew.seats()[crew.seat]) pickCam('captain');
  const n = net.peers.size; txt('tNet', n ? n + (n > 1 ? ' friends' : ' friend') : net.online ? 'waiting' : net.code ? 'joining' : 'solo'); if (pals.open) pals.draw(); txt('nav', n ? `${n + 1} players in the sky` : '');
  if (!s.wheelsDown && agl > 30) flown = true;
  if (hint2 > 0) hint2 -= 0.1;
  txt('hint', hint2 > 0 ? (touchy ? 'Left stick moves the camera, right stick turns it. The plane flies level by itself.' : 'W A S D moves the camera, arrows turn it. The plane flies level by itself.') : '');
  if (s.crashed && !$c('over').classList.contains('on')) { txt('overT', s.crashed); $c('over').classList.add('on'); }
  insideT = [gearTxt, flapTxt, spTxt, trimTxt];
}

// ---------- the wash bay: roll in slowly and the water comes by itself ----------
let bathT = 0, bathOn = false; function washing2(dt) {
  if (!port.wash || dt <= 0) { bathOn = false; audio.shower = 0; return; } const inn = port.onWash(s.p[0], s.p[2]) && s.wheelsDown && Math.hypot(...s.v) < 3; if (inn && !bathOn && bathT <= 0) { bathOn = true; bathT = 14; tell('Washing. Stay where you are'); } if (!inn) { if (bathOn) bathOn = false; if (bathT > 0) bathT = 0; if (bathT < 0) bathT = Math.min(0, bathT + dt); } audio.shower = bathOn ? 1 : 0; if (!bathOn) return;
  bathT -= dt; DIRT.uDirt.value = Math.max(0, DIRT.uDirt.value - dt * 0.09); const w = port.wash, c = Math.cos(w.h), n = Math.sin(w.h), at = (a, b2) => [w.x + c * a - n * b2, w.z + n * a + c * b2]; for (let i = 0; i < 5; i++) { const sd = Math.random() < 0.5 ? -1 : 1, e = Math.random() < 0.5 ? -1 : 1, [x, z] = at(sd * 37.5, e * 25), tx = s.p[0] + (Math.random() - 0.5) * P.length * 0.6 - x, tz = s.p[2] + (Math.random() - 0.5) * P.length * 0.6 - z, l = Math.hypot(tx, tz) || 1, y = env.height(x, z) + 9; fx.puff({ x, y, z, vx: tx / l * 21, vy: 5 + Math.random() * 3, vz: tz / l * 21, s: 0.5, gr: 2.2, life: 1.7, c: [0.86, 0.9, 0.95], a: 0.34, drag: 0.25, up: -8 }); } for (let i = 0; i < 4; i++) { const [x, z] = at((Math.random() < 0.5 ? -1 : 1) * 30, (Math.random() - 0.5) * 60); fx.puff({ x, y: env.height(x, z) + 0.3, z, vx: (w.x - x) * 0.18, vy: 9 + Math.random() * 3, vz: (w.z - z) * 0.05, s: 0.3, gr: 1.4, life: 1.5, c: [0.86, 0.9, 0.95], a: 0.3, drag: 0.4, up: -7 }); }
  if (bathT <= 0) { bathOn = false; bathT = -8; DIRT.uDirt.value = 0; tell('Clean as new. Ready to roll'); }
}
// ---------- every frame ----------
const fwd = new THREE.Vector3();
let washing = 0;
// The flight runs in fixed steps of 1/120 s. Show the plane part-way between the last two steps, so it glides.
const pp = [0, 0, 0], pq = [0, 0, 0, 1], sp3 = [0, 0, 0], sq4 = [0, 0, 0, 1];
function draw(dt) {
  const p = s.p, q = s.q, k = clamp(left / STEP, 0, 1), gap = Math.hypot(p[0] - pp[0], p[1] - pp[1], p[2] - pp[2]);
  if (!sim.manual && gap < 12) {
    const sg = q[0] * pq[0] + q[1] * pq[1] + q[2] * pq[2] + q[3] * pq[3] < 0 ? -1 : 1; let l = 0;
    for (let i = 0; i < 3; i++) sp3[i] = pp[i] + (p[i] - pp[i]) * k; for (let i = 0; i < 4; i++) { sq4[i] = pq[i] * sg + (q[i] - pq[i] * sg) * k; l += sq4[i] * sq4[i]; } l = Math.sqrt(l); for (let i = 0; i < 4; i++) sq4[i] /= l;
    s.p = sp3; s.q = sq4;
  }
  try { drawNow(dt); } finally { s.p = p; s.q = q; }
}
// everything the cockpit needs to know, every frame
let insideT = ['', '', '', '']; const eng = { n1: 20, egt: 420 };
const swing = { winL: 0, winR: 0, doorL: 0, doorR: 0 }; let revNow = 0;
// what the round dials of the old planes show, beyond the usual: each engine by itself, the intakes, the heat
const dialOut = {}; // Concorde's nose. Bent down 12.5 degrees the pilots can see the runway over it, and 5 degrees is for take-off and taxiing. Fast, it is straight, with a
// second windscreen, the visor, pushed up in front of the real one. By itself it does what the crews did. m: 0 by itself, 1 up, 2 visor down, 3 five degrees, 4 all down
var bowUp = false; let noseMode = 0; const NOSES = ['by itself', 'up', 'visor down', '5\u00b0', '12.5\u00b0'];
function noseAt(o, V, gear, air, dt, m = 0) {
  if (o.droop === undefined) { o.droop = 0.4; o.visor = 1; } if (V > 60) o.fastOnce = o.fastOnce || air; if (!air && V < 5) o.fastOnce = false; const w = m ? [0, 0, 0, 0.4, 1][m] : !air ? (o.fastOnce && V > 20 ? 1 : 0.4) : gear && V < 135 && o.upT > 25 ? 1 : V < 128 || gear ? 0.4 : 0, v = m ? (m > 1 ? 1 : 0) : w > 0 || (air && V < 140) ? 1 : 0; o.upT = air ? (o.upT || 0) + dt : 0;
  if (v === 1 || o.droop < 0.01) o.visor += clamp(v - o.visor, -dt / 5, dt / 5); if (w === 0 || o.visor > 0.98) o.droop += clamp(w - o.droop, -dt / 9, dt / 9);
}
$c('bNose').onclick = e => P.cargo ? (bowUp = !bowUp, hudT = 0) : openMenu(e.currentTarget, NOSES.map((t, i) => ({ label: ['By itself', 'Nose up, visor up', 'Visor down', 'Nose 5\u00b0', 'Nose 12.5\u00b0'][i], note: ['It knows when', 'For flying fast', 'To see better', 'Taxi and take-off', 'Landing'][i], cur: noseMode === i, pick: () => { noseMode = i; hudT = 0; } })));
function dialsNow(a, run) {
  const o = dialOut, E = SYS.eng, M = s.mach, A = 15 - Math.min(s.p[1], 11000) * 0.0065, sp = clamp((M - 1.6) / 1.6, 0, 1) * 26, flow = burn(P, s) * 3600 * 2.2046 / 1000 / Math.max(1, P.engines); o.aoa = s.wheelsDown > 1 ? 0 : clamp(s.alpha * 57.3, -6, 24); o.brg = nav.dest ? (Math.atan2(((nav.end() || {}).x || 0) - s.p[0], s.p[2] - ((nav.end() || {}).z || 0)) * 57.3 - a.heading) : 0; o.cg = P.id === 'conc' ? 53 + 6 * clamp((M - 0.9) / 1.1, 0, 1) : 18 + 7 * clamp((M - 0.9) / 2, 0, 1); o.vis = s.visor || 0; o.nosel = s.droop > 0.02 ? 0.34 + 0.66 * s.droop : (s.visor || 0) * 0.33; o.cit = A + (A + 273) * 0.19 * M * M; o.skin = P.hot ? P.hot.t : o.cit; o.fuel = flock.tank.kg * 2.2046 / 1000;
  for (const [i, k] of [[0, 'L'], [1, 'R']]) { const e = E[i] || E[0] || { r: 1 }, w = e.r * (i ? 0.996 : 1); o['n1' + k] = eng.n1 * w; o['egt' + k] = eng.egt * (i ? 0.99 : 1) * (0.3 + 0.7 * w); o['noz' + k] = clamp(s.burner > 0.02 ? 45 + 50 * s.burner : 88 - 80 * s.thr, 4, 96) * (i ? 0.98 : 1); o['ff' + k] = flow * (i ? 0.985 : 1); o['fk' + k] = o['ff' + k] / 2.2046; } o.spike = sp; o.spike2 = sp * 0.985; o.byp = M > 1.4 ? clamp(60 - 42 * (M - 1.4), 4, 60) : 100; o.byp2 = o.byp * 0.97; return o;
}
function inCockpit(dt, g) {
  const a = attitude(s), e2 = 1 - Math.exp(-dt * 7), gz = s.wheelsDown ? 1 : s.g, gr = Math.hypot(s.v[0], s.v[2]), dq = nav.dest ? nav.end() : null, h0 = dq || port0(), dx = h0.x - s.p[0], dz = h0.z - s.p[2];
  
  const prop = P.kind === 'prop', run = SYS.run, n1 = prop ? 0 : (20 + 78 * Math.max(s.thr, s.rev * 0.72)) * run, k = 1 - Math.exp(-dt * 1.2); eng.n1 += ((prop ? (700 + 1950 * s.thr) / 27 * run : n1) - eng.n1) * k * (run < 1 ? 2 : 1); { const E = SYS.eng.slice(0, P.engines > 1 ? 2 : 1), hot = E.reduce((a, e) => a + (e.lit ? 1 + 0.55 * Math.sin(Math.PI * clamp((e.r - 0.2) / 0.8, 0, 1)) : 0), 0) / E.length; eng.egt += ((prop ? 560 + 180 * s.thr : 390 + 380 * s.thr + 120 * (s.burner || 0)) * hot + 25 * (1 - Math.min(1, hot)) - eng.egt) * k * 0.6; }      // the hottest moment is while it lights up
  qi[0] = -s.q[0]; qi[1] = -s.q[1]; qi[2] = -s.q[2]; qi[3] = s.q[3]; const v = rot(qi, s.v), go = gr > 12, vs = s.v[1] * FT * 60, turnRate = go ? 9.81 * Math.tan(clamp(a.bank, -75, 75) * Math.PI / 180) / Math.max(gr, 30) * 57.3 : 0;
  cockpit.light(gfx.exposure, U.uSunDir.value, gfx.suns[0], scene.environment, g.quaternion); cockpit.look(cams.head, cams.zoom); cockpit.glass(g.quaternion, U.uSunDir.value, gfx.suns[0], U.uAmbUp.value, gfx.wetFilm ? 0 : weather.fall || 0, gfx.blow.value, dt); cduBox.draw();
  cockpit.work(dt); for (const k in swing) swing[k] += (SYS[k] - swing[k]) * (1 - Math.exp(-dt * 4)); revNow += (inp.rev - revNow) * (1 - Math.exp(-dt * 7)); cockpit.sync({ ...swing, rev: revNow, ias: s.ias * KT, mach: s.mach, alt: s.p[1] * FT, vs, vsf: vs / 60, roll: a.bank, pitch: a.pitch, hdg: a.heading, turn: clamp(turnRate / 3, -2, 2), slip: go ? clamp(-v[0] / gr * 8, -1, 1) : 0, elev: -inp.pitch, ail: inp.roll, rud: inp.yaw, rpm: (700 + 1950 * s.thr) * run, n1: eng.n1, n2: 60 * run + 0.4 * eng.n1, ...(P.dials ? dialsNow(a, run) : null) });
  const [gearT, flapT, spT, trT] = insideT, D = Math.hypot(dx, dz);
  cockpit.page({ speed: s.ias * KT, mach: s.mach, alt: s.p[1] * FT, agl: (s.p[1] - env.height(s.p[0], s.p[2])) * FT, ground: s.wheelsDown, vs, heading: a.heading, pitch: a.pitch, bank: a.bank, g: gz, gs: gr * KT, stall: s.stall > 0.35, x: s.p[0], z: s.p[2], range: SYS.range ? [8, 15, 30, 60][SYS.range] : gr > 90 ? 15 : 8, ap: SYS.text(),
    ils: beamsNow(), route: dq ? (nav.drawn() || {}).line : null, to: dq ? nav.short : '', home: (D / 1000).toFixed(1) + ' km', homeHdg: Math.atan2(dx, -dz) * 57.3, vapp: Math.round(P.vApp * KT / 5) * 5, vr: Math.round(P.vRotate * KT / 5) * 5, slip: go ? Math.atan2(v[0], -v[2]) : 0, path: go ? Math.atan2(v[1], -v[2]) : 0, engines: P.engines || 1, prop, n1: eng.n1, rpm: eng.n1 * 27, egt: eng.egt, burner: P.kind === 'fighter' || P.reheat ? s.burner || 0 : 0, power: s.thr, gear: P.fixedGear ? 1 : s.gear,
    teb: P.teb, flow: burn(P, s) * 3600, fuel: ride ? undefined : flock.tank.kg, low: !ride && flock.low() < 0.2,
    lines: [['GEAR', gearT.toUpperCase(), gearT === 'moving'], ['FLAPS', flapT.toUpperCase()], ['SPEED BRAKE', spT.toUpperCase(), inp.spoilers === 1], ['BRAKES', inp.brake ? 'PARK' : inp.pedal > 0.1 ? 'ON' : 'OFF', !!inp.brake], ['TRIM', trT.toUpperCase()], ['G', gz.toFixed(1), Math.abs(gz) > 7]] });
}
// the beams, when you are near enough to a runway to pick them up
function beamsNow() { const d = nav.dest && !s.wheelsDown ? nav.dev() : null; return d && d.t > -d.q.len * 0.5 && d.t < 46000 && Math.abs(d.loc) < 32 && Math.abs(d.facing) < 100 ? { loc: d.loc, gs: d.gs, gsOn: d.t > 0, name: 'ILS ' + d.q.name + '  ' + (d.dist / 1000).toFixed(1) + ' km' } : null; }
const qi = [0, 0, 0, 1];
function headUp() {
  if (!cams.hud && !(P.id === 'f35' && cams.panel && !cams.part)) { hudView.draw(null); return; }      // the F-35 shows these figures inside the helmet
  const a = attitude(s); qi[0] = -s.q[0]; qi[1] = -s.q[1]; qi[2] = -s.q[2]; qi[3] = s.q[3]; const v = rot(qi, s.v), go = Math.hypot(...s.v) > 12;
  hudView.draw({ ils: beamsNow(), helmet: !cams.hud, speed: s.ias * KT, mach: s.mach, alt: s.p[1] * FT, vs: Math.round(s.v[1] * FT * 60 / 50) * 50, heading: a.heading, pitch: a.pitch, bank: a.bank, slip: go ? Math.atan2(v[0], -v[2]) : 0, path: go ? Math.atan2(v[1], -v[2]) : 0, yaw: look.yaw, look: look.pitch + (cams.hud ? 0 : feel.nod[0]), fov: cams.fov, g: s.wheelsDown ? 1 : s.g });
}
function drawNow(dt) {
  U.uTime.value += dt;
  const g = me.group; if (P.cargo && bowUp && !(s.wheelsDown && Math.hypot(s.v[0], s.v[2]) < 0.6)) bowUp = false; if (P.cargo) s.bow = clamp((s.bow || 0) + (bowUp && !s.crashed && s.wheelsDown && Math.hypot(s.v[0], s.v[2]) < 0.4 ? dt : -dt * 1.5) / 24, 0, 1); g.position.set(s.p[0], s.p[1], s.p[2]); g.quaternion.set(s.q[0], s.q[1], s.q[2], s.q[3]);
  if (P.reheat) { const q = s; noseAt(q, Math.hypot(s.v[0], s.v[2]), inp.gear, !s.wheelsDown, dt, noseMode); }
  me.pose({ bow: s.bow, nose: s.droop, visor: s.visor, rev: s.rev, thr: s.thr, gear: s.gear, burner: s.burner, ail: s.ail, el: s.el, rud: s.rud, flap: s.flap, spoil: s.spoil, bay: arms.open, lift: s.crashed ? 0 : s.g, heave: s.feel[1] / 9.81 - 1, alpha: s.wheelsDown ? 0 : s.alpha, steer: s.wheelsDown ? s.nose || 0 : 0, speed: Math.hypot(s.v[0], s.v[2]), touch: s.on, down: s.wheelsDown > 0, comp: s.comp, sq: s.sq, open: SYS, run: SYS.run, off: SYS.run < 0.05, air: s.wheelsDown ? 0 : 1 }, dt); g.visible = (!cams.inside || inside.shows || (cams.panel && P.kind !== 'airliner')) && !(s.crashed && /water/.test(s.crashed));
  me.uFlat.value = s.wheelsDown ? env.height(s.p[0], s.p[2]) + 0.0 : -1e5;
  rig.lights(SYS, U.uTime.value, camera, env, s); rig.pose({ noz: me.noz, thr: s.thr, burner: s.burner, vapour: rig.vap, cone: rig.con }, camera, dt);
  // A plane stays clean. Dust from dry earth or spray from a wet runway reaches the belly; the wind takes most of it off again in flight, rain the rest
  if (!s.crashed && dt > 0) { const D = DIRT.uDirt, gs = Math.hypot(s.v[0], s.v[2]), hard = env.paved(s.p[0], s.p[2]); if (s.wheelsDown && gs > 6) { const top = hard ? (env.wet ? 0.28 : 0) : 0.5, k = hard ? 0.004 : 0.009 * Math.min(1, gs / 25); if (D.value < top) D.value = Math.min(top, D.value + dt * k); } else if (!s.wheelsDown && s.ias > 35 && D.value > 0.1) D.value = Math.max(0.1, D.value - dt * 0.012); if (env.wet && !s.wheelsDown) D.value = Math.max(0, D.value - dt * 0.01); }
  if (washing > 0) { washing -= dt; DIRT.uDirt.value = Math.max(0, DIRT.uDirt.value - dt * 0.4); }

  if (glide) { const e = 1 - Math.exp(-dt * 11), L = ['yaw', 'pitch', 'zoom']; let far = 0; L.forEach((k, i) => { look[k] += (glide[i] - look[k]) * e; far = Math.max(far, Math.abs(glide[i] - look[k])); }); if (far < 0.002) { L.forEach((k, i) => { look[k] = glide[i]; }); glide = null; } }
  feel.update(dt); cams.update(dt); const tint = !cams.panel; if (g.userData.tint !== tint) { let n = 0; g.traverse(o => { if (o.userData.glass) { o.visible = tint; n++; } }); if (n) g.userData.tint = tint; }      // from the seat, the canopy glass is out of the way
  if (cams.panel) inCockpit(dt, g); if (sayT > 0 && (sayT -= dt) <= 0) $('say').classList.remove('on');
  if ((termT -= dt) < 0) { termT = 0.8; portsTick(); } ringing(dt); yard.update(dt, inp.yaw); ROOM.uEx.value = 1 / gfx.exposure; ROOM.uOut.value.copy(U.uAmbUp.value); inside.draw(dt); if (crew.on) port.wake(); port.update(dt, camera, towerScreen); { const q = camera.position; if (globe.on) globe.houses(port.big || !port.inHall(q.x, q.y, q.z)); } washing2(dt); if (home1.on) parade(dt); crew.update(dt); drawOthers(dt); flock.draw(dt); flock.eye(); flock.tags(); arms.draw(dt); arms.mark(); drawChutes(dt); if (dt > 0) { leaks(dt); scraping(); } oddities(dt); shock.step(dt); shock.eye(dt); gfx.gee.value.set(shock.body[0], shock.body[1], shock.body[2], 0); camera.updateMatrixWorld();
  if (dt > 0) { fx.update(dt, s, P, me, rig, camera, env, !cams.inside); } fx.draw(dt, camera);
  va.copy(camera.position).sub(g.position); const cd = va.length(); fwd.set(0, 0, 1).applyQuaternion(g.quaternion); if (!shove) audio.effort = 0; const W1 = crew.walker, plc = cams.inside ? 1 : crew.on && W1.cab ? 2 : crew.on && (port.inHall(W1.x, W1.y + 0.5, W1.z) || port.inTower(W1.x, W1.y + 0.3, W1.z)) ? 3 : 0; audio.update(s, P, cams.inside || plc === 2, cd > 0.1 ? va.dot(fwd) / cd : 0, cd, dt, { deck: env.deck, place: plc, fwd: plc === 2 ? clamp((-6 - W1.z) / 18, -1, 1) : 0, paved: env.paved(s.p[0], s.p[2]), brake: Math.max(inp.brake, inp.pedal), rev: s.rev, hush: shock.hush, pant: shock.strain, run: SYS.run, power: SYS.battery, sys: SYS, flaps: inp.flaps, ap: SYS.ap.on, want: inp.throttle, rain: G.uWet.value > 0.3 ? 0.7 : 0, agl: s.p[1] - env.height(s.p[0], s.p[2]) + (P.wheels[1] ? P.wheels[1].r[1] : 0), kt: s.ias * KT, vr: P.vRotate * KT * 0.96 });
  camera.updateMatrixWorld();
  { const no = crew.on && crew.walker.cab; AIRPORTS.forEach((a, i) => { if (!portTags[i]) return; if (no) portTags[i].style.display = 'none'; else place(portTags[i], a.x, a.elev + 30, a.z, a.name, 2500); }); }
  for (const o of others.values()) { if (o.away || o.in) continue; const w = o.wk && o.crew && o.crew.group.visible ? o.crew.group.position : null; if (w) place(o.tag, w.x, w.y + 2.1, w.z, 'Pilot', 6); else place(o.tag, o.plane.group.position.x, o.plane.group.position.y + 6, o.plane.group.position.z, o.name, 60); }
  if (dt > 0) blow(dt); gmap.small(dt); atc.update(dt); airTime(); for (const d of net.peers.values()) if (!d.far) { if (d.tx) atc.hear(d); if (d.ty) typed.hear(d); }
  hud(dt); globe.draw();
  yard.settle(camera.position, dt); terrain.update(camera, [terrain.clouds].concat(trees.grass || []), notWet()); airports.update(camera); trees.update(camera);
  weather.update(dt, camera, s.v, cams.inside && cams.panel, P.kind === 'prop' ? s.thr * 24 : 0, shelter()); headUp(); gfx.render(camera, cams.panel && cockpit.ready ? cockpit : null, g.position, Math.max(9, P.span * 0.75 + 4), g, lively());
}

// the air that planes push aside: under a low pass, and behind engines that work hard near the ground
function blow(dt) {
  const L = [], one = (Q, p, q, v, thr, burn, run) => { const h = p.y - env.height(p.x, p.z), V = Math.hypot(v[0], v[1], v[2]), heavy = Q.kind === 'airliner' ? 1.5 : Q.kind === 'fighter' ? 1.15 : 0.35; if (h > 160) return; const wide = Q.span * 0.55 + 7, k = heavy * Math.min(1, V / 75) * Math.exp(-((h / (wide * 1.8 + 18)) ** 2)); if (k > 0.03 && V > 15) L.push([p.x - v[0] * 0.12, p.z - v[2] * 0.12, wide * 1.35, Math.min(1.25, k), v[0] / V * 0.8, v[2] / V * 0.8]);
    const push = Q.kind === 'prop' ? 0.12 * thr : (thr ** 1.5 * 0.75 + (burn || 0) * 0.5) * heavy; if (h < 9 + Q.span * 0.12 && push * run > 0.06) { fwd.set(0, 0, 1).applyQuaternion(q); for (const d of [Q.length * 0.5 + 14, Q.length * 0.5 + 48]) L.push([p.x + fwd.x * d, p.z + fwd.z * d, 9 + d * 0.22, Math.min(1, push * run * (d > Q.length * 0.5 + 20 ? 0.6 : 1)), fwd.x, fwd.z]); } };
  one(P, me.group.position, me.group.quaternion, s.v, s.thr, s.burner, SYS.run); for (const [k, d] of net.peers) { const o = others.get(k); if (o && !o.in && !o.away && !d.down && d.f) one(o.P, o.plane.group.position, o.plane.group.quaternion, [d.f[3], d.f[4], d.f[5]], d.thr || 0, d.c ? d.c[5] : 0, 1); } if (shock.gusts.length) stir(0.17, shock.gusts.splice(0).slice(0, 4)); stir(dt, L);
}
// what is too small and too far from the shore to be seen in the water
const notWet = () => [yard.root, ...port.things()];
// is something else moving close by, so that its shadow has to be drawn more often?
const lively = () => { if (crew.on && !crew.walker.cab || yard.drive || tug) return true; const c = camera.position; for (const o of others.values()) if (o.plane.group.visible && c.distanceToSquared(o.plane.group.position) < 160000) return true; return false; };
const sim = { waiting: () => !!(holding || (engine && engine.chain)), test: v => { testing = v; }, build: (ids, step) => engine.builder.need(ids.flatMap(id => engine.list(id, levBit(levelNow()))), step), THREE, quirks, facts, shock, airTime, music, meet: () => meet, arms: () => arms, flock: () => flock, openMenu, setTime, SYS, calls, feel, blow, wind: COUNTW, hud: dt => { hudT = 0; hud(dt); }, nav, guide: () => guide, panel: () => panel, point, menu: home1, plan: plan1, fly, goHome, showSheet, going: () => going, ways, taxiTo, pushBack, yard, port, setPort, gatesOf, item: () => item, shove: () => shove, dirt: () => DIRT.uDirt.value, cabin: () => inside.get(), inside: () => inside, door: () => inside.outside(), gmap: () => gmap, radio, atc, work: v => { atWork = v; }, tug: () => tug, stand: () => stand, home: i => { home = i; }, end: n => { wantRw = n; }, land: () => rolling, frame: t => frame(t), fx, audio, rig: () => rig, DIRT, setWet, weather, setWeather, board, leave, ride: () => ride, gave: () => gave, globe, atlas: () => atlas, visit, env, gfx, terrain, G, airports, trees: () => trees, camera, me: () => me, s, inp, net, set, act, manual: false, auto: null, att: () => attitude(s), plane: () => P, setPlane, cockpit: () => cockpit, sys: SYS, cams, crew, others, view: v => pickCam(typeof v === 'string' ? v : ['chase', 'captain', 'levers'][v]), getView: () => cams.id, look, start, tick(n = 1, dt = 1 / 60) { for (let i = 0; i < n; i++) advance(dt); }, draw };
let left = 0, last = performance.now();
// the autopilot flies until you take the stick
function autopilot(dt) {
  const A = SYS.ap; if (!A.on) { apH = null; rolling = false; return; } if (Math.abs(inp.pitch) > 0.28 || Math.abs(inp.roll) > 0.28 || s.crashed) { SYS.engage(false); apH = null; tell('Autopilot off: you have control'); return; }
  const a = attitude(s); if (s.wheelsDown && A.gs === 'on') rolling = true;
  if (rolling) {      // it has landed: down the middle of the runway, braking
    const r = nav.rollout(a); if (!r || r.done || inp.throttle > 0.5 && s.wheelsDown > 1 && !apH) { SYS.engage(false); apH = null; tell(r && r.done ? 'Autopilot off. Leave the runway at the next taxiway' : 'Autopilot off: you have control'); return; }
    apH = null; if (!inp.rev) inp.throttle = Math.max(0, inp.throttle - dt * 0.6); inp.pitch = s.wheelsDown > 2 ? 0 : -0.06; inp.roll = clamp(-a.bank * 0.03, -0.3, 0.3); inp.yaw = r.yaw; if (s.wheelsDown > 1 && s.airT < 0.2) inp.pedal = Math.max(inp.pedal, r.brake); return;
  }
  if (s.wheelsDown) { SYS.engage(false); return; }
  const o = nav.steer(a); if (o.climb && s.ias < P.vApp * 1.3) o.vs = 9; if (!A.on) { apH = null; return; } holdLevel(dt, { alt: o.alt, v: o.v, vs: o.vs, flare: o.flare, bank: () => o.bank }); if (o.idle) set.throttle(inp.throttle - dt * 0.55 - Math.max(0, dt * 0.4));
}
function advance(dt) {
  deckNow(dt);
  if (ride) { rideStep(dt); arms.step(dt, 0); flock.step(dt, 0); meet.step(0, 0); return; } readControls(dt); towedBy(); if (tug) towing(dt); if (gave) handOver(dt); if (!sim.auto && (SYS.ap.on || !(cams.moves && !sticksFly))) autopilot(dt); arms.step(dt, left); meet.step(dt, left); flock.step(dt, left); SYS.tick(dt); left += dt; airUp = s.wheelsDown ? 0 : airUp + dt; let n = 0;
  while (left >= STEP && n++ < 20) { for (let i = 0; i < 3; i++) pp[i] = s.p[i]; for (let i = 0; i < 4; i++) pq[i] = s.q[i]; step(s, inp, STEP, env); left -= STEP; }
  if (n >= 20) left = 0; if (net.peers.size || flock.job || flock.wings) touch(dt);
}
// Screens show frames at an even beat, but the browser's clock wobbles. Even out the time between frames
// and pay back the difference a little at a time.
let beat = 1 / 60, owed = 0, simT = 0, odd = false;
// the frame counter at the top: pictures drawn in the last second, and the slowest single one of them
const FPS = { on: store.get('fps', 'on') === 'on', list: [], at: 0, big: document.createTextNode(''), low: document.createElement('i') }; $c('fps').append(FPS.big, ' ', FPS.low); $c('fps').hidden = !FPS.on;
function countFrame(now) {
  if (!FPS.on) return; const L = FPS.list; L.push(now); while (L.length > 3 && now - L[0] > 1000) L.shift(); if (now - FPS.at < 500 || L.length < 3) return; FPS.at = now; let worst = 0; for (let i = 1; i < L.length; i++) worst = Math.max(worst, L[i] - L[i - 1]); FPS.big.data = Math.round((L.length - 1) * 1000 / (now - L[0])) + ' FPS'; FPS.low.textContent = 'low ' + Math.round(1000 / Math.max(worst, 1));
}
const CPU = { n: 0, sum: 0, all: 0 }; let shown = 0;
// ---- the new engine: is everything built that this situation needs? If not, the picture waits a moment for it, instead of stumbling again and again afterwards
// On Safari a new scene is first drawn twice where nobody sees it, in thin slices: see slowly() in gpu.js
const practised = new Set(), OLDWAY = /[?&]practise\b/.test(location.search); let starts = 0; const practise = async k => { for (let i = 0; i < 2 && !engine.lost && (!k || sceneKey() === k); i++) await engine.rehearse(() => draw(0)); };
const sceneKey = () => [home1.on, crew && crew.on, P.id, sky.id, gfx.time, levelNow(), cams.id, globe.on, globe.on && globe.here ? globe.here.icao : '', starts].join();
let holding = 0, sceneWas = ''; const laterOn = () => { const b = P.id, l = levBit(levelNow()); engine.builder.later([...engine.list(b, l, [7, 4, 3, 5]), ...engine.list(b, l), ...engine.known.filter(q => q[2] & l).map(q => q[0])]); }, levelNow = () => Object.keys(LEVELS).find(k => LEVELS[k] === gfx.level) || 'high';
const lacking = () => { const dark = /night|evening|live/.test(gfx.time), wet = !/^(fair|clear)$/.test(sky.id); return engine.miss(P.id, levBit(levelNow()), [0, 1, 8, ...(home1.on ? [] : [2, 7]), ...(dark ? [3] : []), ...(wet ? [4] : []), ...(dark && wet ? [5] : []), ...(crew && crew.on ? [6] : []), ...(globe.on ? ['e'] : [])]); };
function sceneReady() {
  const k0 = sceneKey(); if (k0 === sceneWas) return; if (sceneWas.split(',')[2] !== P.id) practised.clear(); sceneWas = k0; if (!lacking().length && engine.pics.pending(renderer, scene).mb < 12 && !(OLDWAY && engine.apple && !practised.has(k0))) return;
  const box = $c('wait'), t = setTimeout(() => { box.textContent = 'Getting ready'; box.classList.add('on'); }, 350), end = () => { if (!holding) return; holding = 0; clearTimeout(t); box.classList.remove('on'); last = performance.now(); laterOn(); };
  holding = 1; const all = async () => {
    // the scene can change while all this goes on (a trip, another camera): then it starts again with the new one
    for (let i = 0; i < 8 && !engine.lost && holding; i++) {
      const k = sceneWas = sceneKey(), L = lacking(); if (L.length) await engine.builder.need(L, (a, n) => { box.textContent = `Getting ready, ${Math.round(a / n * 100)}%`; }); if (sceneKey() !== k) continue;
      await engine.pics.prime(renderer, engine, engine.pics.pending(renderer, scene).list); if (OLDWAY && engine.apple && !practised.has(k)) await practise(k); if (sceneKey() === k) { practised.add(k); return; }
    }
  }; all().then(end, end); setTimeout(end, 45000);
}
// the first picture of a new place, once everything for it is there
async function peek() { if (engine && !sim.manual) for (let i = 0; i < 900; i++) { if (!holding) sceneReady(); if (!holding) break; await new Promise(r => setTimeout(r, 50)); } draw(0.016); }
function frame(now) {
  requestAnimationFrame(frame); if (engine && !sim.manual) { if (!holding) sceneReady(); if (holding || engine.chain) { last = now; return; } }      /* while a picture with new things in it goes to the chip in slices, time stands still too */ if (gfx.every > 1 && (odd = !odd)) return; if (engine && !resized && engine.full()) return; resized = false; countFrame(now);
  const raw = Math.max(0, (now - last) / 1000), t0 = performance.now(); last = now;
  if (sim.manual || !raw) return;
  if (!testing && !paused) gfx.pace(engine && !engine.builder.steady(now) ? 1 : raw); let dt = Math.min(raw, 0.1);
  beat += (dt - beat) * 0.1; owed += dt - beat; const pay = clamp(owed * 0.08, -0.0015, 0.0015); owed -= pay; if (Math.abs(owed) > 0.08) { owed = 0; beat = dt; } dt = beat + pay;
  if (paused && net.peers.size) showSheet(true); if (!going && !paused) { advance(dt); globe.step(dt); } else hudT -= dt; simT += dt * 1000; net.tick(simT - left * 1000); draw(paused ? 0 : dt); CPU.sum += performance.now() - t0; CPU.n++; CPU.all++;
  if (engine && ++shown < 400) { if (engine.count > 12 && !engine.lost) { store.set('engine', ''); store.set('engine-try', ''); store.set('engine-why', engine.errs[0].slice(0, 300)); store.set('engine-tell', '1'); location.reload(); } else if (shown === 150) store.set('engine-try', ''); }
}

// keep the flight going if the page is updated while someone is flying
const hot = window.claude && window.claude.hot;
if (hot && hot.snapshot) hot.snapshot(() => (ride ? { plane: ride.own } : s.crashed ? { plane: P.id } : { plane: P.id, p: s.p, v: s.v, q: s.q, w: s.w, inp: { ...inp, pitch: 0, roll: 0, yaw: 0 } }));
say('Rolling out the plane'); await Promise.race([me.ready, new Promise(r => setTimeout(r, 15000))]);
try { say('Warming up'); await Promise.race([renderer.compileAsync(scene, camera), new Promise(r => setTimeout(r, 6000))]); } catch (e) { /* it compiles on first use instead */ }
if (engine) { const h = setInterval(() => say(`Building the graphics, ${Math.round(warmAt[0] / warmAt[1] * 100)}%. The first time takes the longest`), 200); await Promise.race([warmed, new Promise(r => setTimeout(r, 90000))]); clearInterval(h); }
if ('serviceWorker' in navigator && /(\.github\.io|^localhost)$/.test(location.hostname) && !/nosw/.test(location.search) && !window.claude) navigator.serviceWorker.register('sw.js').catch(() => {});      // keeps the game on the device
if (engine) { engine.onNote = m => { store.set('engine-why', m.slice(0, 300)); }; let had = 0; setInterval(() => { if (engine.late.length !== had && !engine.lost) { had = engine.late.length; engine.keep(); } }, 15000); }
// what is needed to come back to this very spot after the page had to start again
whereNow = () => {
  if (typeof sim === 'undefined' || sim.manual || s.crashed) return null; const o = { plane: ride ? ride.own : P.id, menu: home1.on, home, icao: globe.on && globe.here ? globe.here.icao : '', at: globe.on ? [...globe.at] : null, air: !s.wheelsDown && s.p[1] - env.height(s.p[0], s.p[2]) > (P.gearH || 3) + 6, run: SYS.run, ap: { on: SYS.ap.on, tHdg: SYS.ap.tHdg, tAlt: SYS.ap.tAlt, tSpd: SYS.ap.tSpd }, view: cams.id }; store.set('plane', o.plane); if (ride || home1.on) return o;
  return { ...o, p: [...s.p], v: [...s.v], q: [...s.q], w: [...s.w], inp: { ...inp, pitch: 0, roll: 0, yaw: 0 } };
};
async function comeBack(o) {
  if (o.menu && !o.icao) return; home1.hide(); home = o.home || 0; let k = o; const kind = o.air ? 'far' : 'stand';
  if (o.icao) { const p = (await openBook()).code(o.icao); if (!p || !(await visit(p, kind, true))) return; if (o.p && o.at) { const [la, lo] = globe.at, dx = (o.at[1] - lo) * Math.PI / 180 * 6378137 * Math.cos(la * Math.PI / 180), dz = (la - o.at[0]) * Math.PI / 180 * 6371000; k = { ...o, p: [o.p[0] + dx, o.p[1], o.p[2] + dz] }; } }
  if (o.menu) { home1.show(); return; } if (k.p) { start(kind, k); if (o.air) { SYS.engage(!!(o.ap && o.ap.on)); if (o.ap && o.ap.on) Object.assign(SYS.ap, o.ap); } if (o.run > 0.5) { SYS.engines(1); s.run = 1; } else if (!o.air) SYS.fresh(true); if (o.view && o.view !== 'chase') pickCam(o.view); } tell('The graphics stopped for a moment. You are back where you were', 5);
}
const boot = saved => { const go = /[?&]now\b/.test(location.search) || !!(saved && saved.p); if (saved && PLANES[saved.plane] && saved.plane !== P.id) { P = PLANES[saved.plane]; scene.remove(me.group); rig.free(); me = makePlane(P); rig = fx.rig(me, P.id, P.span, P.length); scene.add(me.group); } makeCockpit(); start(go ? false : 'stand', saved); if (!go) { home1.show(); lastTrip().catch(() => {}); } const first = () => { window.__sim = sim; draw(0.016); $('loading').remove(); last = performance.now(); requestAnimationFrame(frame); if (engine) { engine.builder.resting = () => home1.on || paused || document.hidden; setTimeout(laterOn, 1500); } if (store.get('check', '')) import('./gpu/check.js').then(m => m.check({ S: sim, store, say: t => tell(t, 6), engine, frames: () => CPU.all })).catch(e => { store.set('check', ''); tell('The check stopped: ' + (e.message || e), 6); }); let was = null; try { was = JSON.parse(sessionStorage.getItem(BACK) || 'null'); sessionStorage.removeItem(BACK); } catch (e) { /* none */ } if (was && Date.now() - was.t < 6e5 && was.plane === P.id && !go) comeBack(was).catch(() => {}); const back = go ? store.get('place', '') : ''; if (back && !inClaude) openBook().then(b => b.code(back)).then(p => p && visit(p, false, true), () => {}); }; if (engine) { say('Loading the pictures'); engine.pics.prime(renderer, engine, engine.pics.pending(renderer, scene).list, f => say(`Loading the pictures, ${Math.round(f * 100)}%`)).then(() => { if (engine.apple) { practised.add(sceneWas = sceneKey()); return practise(); } }).then(() => { engine.slow = false; first(); }, () => { engine.slow = false; first(); }); } else first(); };
if (engineSaid || store.get('engine-tell', '')) { store.set('engine-tell', ''); setTimeout(() => tell('The new engine had a problem, so the old one is back. The Graphics menu says why', 7), 2500); }
if (hot && hot.ready) hot.ready(d => boot(d || {})); else boot((hot && hot.data) || {});

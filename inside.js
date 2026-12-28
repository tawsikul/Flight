// Being inside an airliner: from your seat in the cockpit through its door into the cabin, along the aisles, up the stairs of the A380,
// and into any seat you like. Everything here is measured on the plane, so it goes on in the air as well.
import * as THREE from 'https://cdnjs.cloudflare.com/ajax/libs/three.js/0.160.0/three.module.min.js';
import { makeCabin } from './cabin.js';
import { CAB } from './cabmat.js';
import { TYPES } from './seatkit.js';
import { ROOM, floorAt } from './solids.js';
import { HOLE } from './models.js';
import { DOORS } from './vehicles.js';
const clamp = (x, a, b) => (x < a ? a : x > b ? b : x), mix = (a, b, t) => a + (b - a) * t, KT = 1.94384, FT = 3.28084;

// x: s, crew, cams, look, camera, sys, audio, tell, U, gfx, env, port, yard, ride(), plane(), model(), cockpit(), heading(), map(g, w, h, view), trip(), agl()
export function makeInside(x) {
  const { s, crew, cams, look, camera, sys, audio, tell, U, gfx, port, yard } = x, W = crew.walker, I = crew.I, v = new THREE.Vector3(), q1 = new THREE.Quaternion(), P = () => x.plane(), big = () => P().kind === 'airliner' && !P().mil;
  let C = null, of = '', noStep = 0, seat = null, lamp = false, table = false, near = null, spot = null, gazeT = 0, night = 0, belt = 0, bumpT = 0;
  const cur = () => (C && of === P().id ? C : null);
  function get() { const g = x.model().group; if (of !== P().id || (C && C.group.parent !== g)) { if (C) C.dispose(); C = makeCabin(P().id); of = P().id; seat = null; if (C) { g.add(C.group, C.door); C.group.traverse(o => { if (o.isMesh) o.renderOrder = o.material.transparent ? 3 : -4; }); } } return C; }
  const pitDoor = () => { const c = cur(); return c && c.things.find(o => o.cockpit); }, eye0 = () => P().eye;

  // ---------- the cockpit's door ----------
  // a spot in the cockpit (measured from the captain's eyes) that is in the open doorway
  const gate = (X, Z) => { const o = pitDoor(); if (!o || o.e < 0.8) return false; const p = C.pit, a = X + eye0()[0], z = Z + eye0()[2]; return a > p.x0 + 0.09 && a < p.x1 - 0.09 && z > p.wall - 0.55 && z < p.wall + 0.5; };
  // walking on through it, one way and the other. Nothing blinks: it is the same spot, only measured from somewhere else
  function through() { const o = pitDoor(); if (!o || o.e < 0.8 || x.ride()) return; const z = I.z + eye0()[2], a = I.x + eye0()[0]; if (z > C.pit.wall + 0.05) crew.toCabin([a, C.pitY, z], -look.yaw, look.pitch); }
  function toPit() { const c = cur(); if (!c || W.y > c.F + 2.4 || W.z > c.pit.wall - 0.03 || seat) return false; crew.toPit(W.x - eye0()[0], W.z - eye0()[2], W.cam - look.yaw, look.pitch); return true; }

  // ---------- every step on foot ----------
  // which way the stick asks you to walk
  const wish = () => { const p = cams.pad, m = Math.hypot(p.lx, p.ly); if (m < 0.15) return [0, 0]; const a = W.cam - look.yaw + Math.atan2(-p.lx, -p.ly); return [-Math.sin(a), -Math.cos(a)]; };
  // from the cabin out on to the steps or the bridge, and back in
  function step(dt) {
    if (!W.cab && W.fl) { const b = port.belt(W.x, W.y, W.z); if (b) { W.x += b[0] * dt; W.z += b[1] * dt; } }
    const c = cur(); noStep -= dt; if (!c || x.ride()) return; const D = c.D, G = x.model().group, h = x.heading() * Math.PI / 180;
    if (W.cab) {
      if (toPit()) return; if (c.open < 0.95 || W.y > c.F + 1 || Math.abs(W.z - D.z) > D.w / 2 || W.x > D.x + 0.36 || wish()[0] > -0.4) return; v.set(D.x - 0.5, D.y, W.z).applyQuaternion(G.quaternion).add(G.position); const f = floorAt([...yard().floors(), ...port.floors()], v.x, v.z, v.y + 0.2, 0.6);
      if (f && Math.abs(f.y - v.y) < 0.6) { W.cab = false; W.x = v.x; W.z = v.z; W.y = f.y; W.fl = f.f; W.cam -= h; W.yaw -= h; W.vx = W.vz = 0; crew.resurvey(); } else if (noStep < 0) { noStep = 6; tell('No steps at this door. Drive the stairs or the jet bridge here first'); }
    } else if (W.fl) {
      v.set(W.x, W.y, W.z).sub(G.position).applyQuaternion(q1.copy(G.quaternion).invert()); if (v.x < D.x - 0.62 || v.x > D.x + 0.5 || Math.abs(v.z - D.z) > D.w / 2 || Math.abs(v.y - D.y) > 0.65) return; const q = wish(); if (q[0] * Math.cos(h) + q[1] * Math.sin(h) < 0.4) return;
      if (c.open > 0.95) { W.cab = true; W.x = D.x + 0.42; W.y = D.y; W.z = D.z; W.fl = c.floor; W.cam += h; W.yaw += h; W.vx = W.vz = 0; } else if (noStep < 0) { noStep = 5; tell(c.want ? 'The door is still opening' : 'Open the door first'); }
    }
  }
  // near the front left door, from either side
  function atDoor() { const D = DOORS[P().id], G = x.model().group; if (!D || !crew.on || x.ride()) return false; if (W.cab) return !seat && Math.abs(W.y - D.y) < 0.6 && Math.hypot(W.x - D.x, W.z - D.z) < 1.5; if (!W.fl) return false; v.set(W.x, W.y, W.z).sub(G.position).applyQuaternion(q1.copy(G.quaternion).invert()); return Math.abs(v.y - D.y) < 0.9 && Math.hypot(v.x - D.x, v.z - D.z) < 2.6; }
  function outside() { const c = get(); if (!c) return; if (!c.want && (!s.wheelsDown || Math.hypot(...s.v) > 0.8)) { tell('The door stays shut while the plane moves'); return; } c.want = c.want ? 0 : 1; audio.shot(c.want ? 'door-open' : 'door-shut', 0.8, 0.7); }

  // ---------- what am I looking at? ----------
  function gaze() {
    const c = cur(); near = spot = null; if (!c || x.ride()) return; const e = c.eye, d = c.dir; if (I.on && I.stand) { const o = pitDoor(), p = c.pit, a = I.x + eye0()[0], z = I.z + eye0()[2]; if (o && Math.hypot(a - (p.x0 + p.x1) / 2, z - p.wall) < 1.25) near = o; return; }
    if (!W.cab || !crew.on || seat || !c.seen) return; let b = 1.0; for (const o of c.things) { if (Math.abs(o.y - 1.1 - W.y) > 1.0 && !(o.cockpit && Math.abs(o.y - e.y) < 1.8)) continue; const X = o.x - e.x, Z = o.z - e.z, l = Math.hypot(X, Z); if (l > 1.7) continue; const f = l < 0.45 ? 0.7 : (X * d.x + Z * d.z) / l / Math.max(0.3, Math.hypot(d.x, d.z)), k = (1 - f) * 0.9 + l * 0.28; if ((f > 0.35 || l < 0.6) && k < b) { b = k; near = o; } }
    b = 1.1; for (const o of c.seats) { if (Math.abs(o.y - W.y) > 0.5) continue; const X = o.x - e.x, Z = o.z + 0.05 - e.z, Y = o.y + 0.75 - e.y, l = Math.hypot(X, Z); if (l > 2.3 || Math.abs(Z) > 1.5) continue; const L = Math.hypot(X, Y, Z), f = (X * d.x + Y * d.y + Z * d.z) / L, k = (1 - f) * 1.8 + l * 0.16; if (f > 0.55 && k < b) { b = k; spot = o; } }
  }
  const nameOf = o => (o.row ? o.row + o.let : ''), CLASS = { eco: 'economy', prem: 'premium economy', biz: 'business class', first: 'first class', stool: 'at the bar', sofa: 'in the lounge', crew: "the crew's seat" };
  function use(o) { if (!o) return; if (o.cockpit && !o.want && !s.wheelsDown && !sys.ap.on && I.on) { tell('Switch the autopilot on first, then you can leave the cockpit'); return; } o.want = o.want ? 0 : 1; if (o.sound === 'cloth') audio.shot('step-grass' + (o.want ? 0 : 1), 0.35, 1.5); else audio.shot(o.want ? 'door-open' : 'door-shut', 0.45, o.cockpit ? 1.0 : 1.35); }

  // ---------- sitting ----------
  function sit(o) {
    if (!o) return; seat = o; lamp = table = false; const T = TYPES[o.t], e = o.eye || T.eye, f = o.face || 0, c = Math.cos(f), n = Math.sin(f), ex = e[0] * (o.s || 1); o.at = [o.x + ex * c + e[2] * n, o.y + e[1], o.z - ex * n + e[2] * c]; W.seat = { at: o.at, yaw: f }; W.vx = W.vz = 0; look.yaw = 0; look.pitch = -0.08; W.cam = W.yaw = f; audio.shot('step-grass1', 0.25, 0.8); tell(o.row ? 'Seat ' + nameOf(o) + ', ' + CLASS[o.t] : o.t === 'crew' ? "The crew's seat" : 'Seated ' + CLASS[o.t]);
  }
  function stand() {
    const c = cur(), o = seat; if (!o || !c) return; seat = null; lamp = table = false; W.seat = null; const d = c.decks[o.d], q = d.sec.find(k => o.z > k.z0 - 0.2 && o.z < k.z1 + 0.4), A = q ? q.A : 1.3, side = Math.abs(o.x) < 0.01 ? 1 : Math.sign(o.x), F = c.floors; let best = null, bd = 1e9; const f0 = o.face || 0, tx = o.t === 'eco' || o.t === 'prem' || o.t === 'biz' ? side * A : o.t === 'first' ? o.x + o.s * 0.30 : o.x - Math.sin(f0) * 0.55, tz = o.t === 'first' ? o.z - 0.10 : o.row ? o.z - 0.15 : o.z - Math.cos(f0) * 0.55;
    for (let r = 0; r < 14 && !best; r++) for (let i = 0; i < (r ? 16 : 1); i++) { const X = tx + Math.cos(i * 0.3927) * r * 0.09, Z = tz + Math.sin(i * 0.3927) * r * 0.09, l = Math.hypot(X - tx, Z - tz); if (l < bd && !crew.shut(X, Z, o.y, F)) { bd = l; best = [X, Z]; } } const [X, Z] = best || [side * A, o.z]; const g = floorAt(F, X, Z, o.y, 0.6); crew.setAt(X, g ? g.y : o.y, Z, W.cam - look.yaw); W.fl = g ? g.f : null; cams.again();
  }
  const blind = () => { const c = cur(); if (!c || !seat) return -1; let b = -1, bd = 0.62; c.blinds.forEach((q, i) => { if (q.d !== seat.d || Math.sign(q.s) !== Math.sign(seat.x) || Math.abs(q.x - seat.x) > 1.35) return; const l = Math.abs(q.z - (seat.z + (seat.t === 'first' ? 0.2 : -0.12))); if (l < bd) { bd = l; b = i; } }); return b; };
  const ahead = () => (seat && (seat.t === 'eco' || seat.t === 'prem') ? cur().seats.find(o => o.t === seat.t && o.d === seat.d && Math.abs(o.x - seat.x) < 0.2 && Math.abs(seat.z - o.z - seat.pit) < 0.1) : null);
  const act = {
    seat: () => { if (seat) stand(); else sit(spot); }, thing: () => { if (atDoor()) outside(); else use(near); },
    blind: () => { const i = blind(), c = cur(); if (i < 0) return; const b = c.blinds[i], n = b.want === null ? b.shut : b.want; b.want = n > 0.7 ? 0.04 : n > 0.3 ? 1 : 0.5; audio.shot('step-grass0', 0.2, 1.9); },
    lamp: () => { lamp = !lamp; audio.shot('click', 0.5, 1.2); }, table: () => { table = !table; audio.shot('click', 0.5, 0.8); },
  };
  // b(id, shown, words)
  function buttons(b) {
    if (!big() || x.ride()) { for (const i of ['bDoor', 'bSitC', 'bBlind', 'bTable', 'bLamp']) b(i, false); return; } gaze(); const c = cur(), d = atDoor(), i = seat ? blind() : -1, o = near;
    b('bDoor', d || !!o, d ? (c && c.want ? 'Close the door' : 'Open the door') : o ? (o.want ? 'Close the ' : 'Open the ') + (o.kind === 'curtain' ? 'curtain' : 'door') : ''); b('bSitC', !!seat || !!spot, seat ? 'Get up' : spot ? (spot.row ? 'Sit in ' + nameOf(spot) : spot.t === 'crew' ? "Sit in the crew's seat" : 'Sit down') : ''); b('bBlind', i >= 0, i >= 0 ? ((c.blinds[i].want === null ? c.blinds[i].shut : c.blinds[i].want) > 0.7 ? 'Blind up' : 'Blind down') : ''); b('bTable', !!ahead(), table ? 'Table up' : 'Table down'); b('bLamp', !!seat && !!seat.row, lamp ? 'Light off' : 'Reading light');
  }

  // ---------- the pages on the screens ----------
  const mapC = document.createElement('canvas'); mapC.width = 512; mapC.height = 320; let film = 0;
  function pages(g, w, h) {
    const T = x.trip(), at = (i, j) => { g.setTransform(1, 0, 0, 1, i * w, j * h); g.save(); g.beginPath(); g.rect(0, 0, w, h); g.clip(); }, end = () => g.restore(), t = (s1, X, Y, f, c = '#fff', a = 'left', b = 600) => { g.font = `${b} ${f}px "Barlow Semi Condensed",system-ui,sans-serif`; g.fillStyle = c; g.textAlign = a; g.textBaseline = 'middle'; g.fillText(s1, X, Y); };
    // where we are
    at(0, 0); { const m = mapC.getContext('2d'); x.map(m, w, h, { x: s.p[0], z: s.p[2], k: s.wheelsDown ? 0.10 : 0.014, turn: 0 }); g.drawImage(mapC, 0, 0); g.save(); g.translate(w / 2, h / 2); g.rotate(x.heading() * Math.PI / 180); g.fillStyle = '#ff9a32'; g.beginPath(); for (const [a, b] of [[0, -20], [3, -8], [20, 4], [20, 8], [3, 3], [2, 14], [8, 19], [8, 22], [0, 19], [-8, 22], [-8, 19], [-2, 14], [-3, 3], [-20, 8], [-20, 4], [-3, -8]]) g.lineTo(a, b); g.fill(); g.restore(); g.fillStyle = 'rgba(8,16,26,.82)'; g.fillRect(0, h - 58, w, 58); t(T.to ? 'To ' + T.to : 'Over the island', 16, h - 38, 24, '#ffc27a', 'left', 700); t(T.to ? T.km.toFixed(0) + ' km to go' : s.wheelsDown ? 'On the ground' : 'In the air', 16, h - 15, 19, '#cfd9e2'); t(Math.round(s.p[1] * FT / 10) * 10 + ' ft', w - 16, h - 38, 24, '#fff', 'right', 700); t(Math.round(Math.hypot(s.v[0], s.v[2]) * 3.6) + ' km/h', w - 16, h - 15, 19, '#cfd9e2', 'right'); } end();
    // the numbers
    at(1, 0); { g.fillStyle = '#0d1b2b'; g.fillRect(0, 0, w, h); g.fillStyle = '#15283d'; g.fillRect(0, 0, w, 54); t('Your flight', 20, 28, 27, '#ffc27a', 'left', 700); t(P().name, w - 20, 28, 20, '#cfd9e2', 'right'); const L = [['Height', Math.round(s.p[1]) + ' m'], ['Speed over ground', Math.round(Math.hypot(s.v[0], s.v[2]) * 3.6) + ' km/h'], ['Outside', Math.round(15 - s.p[1] * 0.0065) + ' °C'], ['Heading', String(Math.round(x.heading()) % 360).padStart(3, '0') + '°'], ['Time in the air', T.up > 0 ? Math.floor(T.up / 60) + ' min' : '-'], [T.to ? 'Arrival at ' + T.to : 'Destination', T.to && T.min < 900 ? 'in ' + Math.max(1, Math.round(T.min)) + ' min' : '-']]; L.forEach(([a, b], i) => { const Y = 82 + i * 41; t(a, 20, Y, 22, '#93a7ba'); t(b, w - 20, Y, 25, '#fff', 'right', 700); g.fillStyle = '#1d334a'; g.fillRect(20, Y + 20, w - 40, 1); }); } end();
    // a film of our own: hills and a slow sun
    at(0, 1); { film = (film + 1) % 5400; const k = film / 5400, G = g.createLinearGradient(0, 0, 0, h); G.addColorStop(0, '#2a3a6a'); G.addColorStop(0.55, '#e08a5a'); G.addColorStop(0.75, '#f6c37a'); G.addColorStop(1, '#40304a'); g.fillStyle = G; g.fillRect(0, 0, w, h); g.fillStyle = '#ffe9b8'; g.beginPath(); g.arc(w * (0.3 + k * 0.4), h * (0.36 + k * 0.3), 24, 0, 7); g.fill(); for (let j = 0; j < 4; j++) { g.fillStyle = ['#8a5a6a', '#5e4460', '#3c3150', '#1e1c34'][j]; g.beginPath(); g.moveTo(0, h); for (let X = 0; X <= w; X += 16) g.lineTo(X, h * (0.56 + j * 0.10) - Math.sin(X * 0.011 * (j + 1) + film * 0.01 * (j + 1) + j * 2) * (26 - j * 4) - Math.sin(X * 0.031 + j) * 8); g.lineTo(w, h); g.fill(); } g.fillStyle = 'rgba(255,255,255,.28)'; g.fillRect(20, h - 20, w - 40, 4); g.fillStyle = '#fff'; g.fillRect(20, h - 20, (w - 40) * k, 4); t('Hills at dusk', 20, h - 40, 20, '#fff', 'left', 600); } end();
    at(1, 1); { g.fillStyle = '#f2efe8'; g.fillRect(0, 0, w, h); g.fillStyle = '#c8a76a'; g.fillRect(0, h * 0.66, w, 4); t('Welcome on board', w / 2, h * 0.36, 46, '#22313f', 'center', 700); t(P().name, w / 2, h * 0.54, 25, '#5d6a75', 'center'); t(s.wheelsDown ? 'Please fasten your seat belt' : 'Films, music and the map: touch the screen', w / 2, h * 0.80, 21, '#5d6a75', 'center'); } end(); g.setTransform(1, 0, 0, 1, 0, 0);
  }

  // ---------- every picture ----------
  function draw(dt) {
    const c = cur(), inn = !!(W.cab && crew.on), pd = pitDoor(), pit = x.cockpit(), look2 = !!(c && cams.roam && I.stand && pd && pd.e > 0.01); if (C && !c) { C.dispose(); C = null; of = ''; seat = null; }
    if (c) {
      if (!inn && seat) { seat = null; W.seat = null; } if (c.want && !s.wheelsDown) c.want = 0; c.seen = inn || look2 || (c.open > 0.02 && camera.position.distanceTo(x.model().group.position) < 90); x.model().group.updateMatrixWorld(); HOLE.uPl.value.copy(x.model().group.matrixWorld).invert(); HOLE.uDoor.value.set(c.D.z, c.D.y, c.D.w / 2, c.D.h); if (c.seen) { camera.updateMatrixWorld(); light(dt, c); if (inn) c.pages(dt, pages); } c.update(dt, camera, !(inn || look2));
      if (pit && pit.leaf) pit.leaf.rotation.y = pd ? -1.75 * (e => e * e * (3 - 2 * e))(pd.e) : 0; const a = table ? ahead() : null; c.tray.visible = !!a; if (a) c.tray.position.set(seat.x, seat.y + (seat.t === 'prem' ? 0.735 : 0.705), a.z + (seat.t === 'prem' ? 0.565 : 0.515));
    } HOLE.uOpen.value = c && c.open > 0.02 ? 1 : 0; HOLE.uIn.value = inn || look2 ? 1 : 0; ROOM.uLit.value = inn || look2 ? (sys.power() ? 1 : 0.16) : 1; api.shows = look2; HOLE.uBack.value.set(c ? c.pit.wall : 0, c ? c.pit.y0 : 0, inn || look2 ? 1 : 0);
  }
  function light(dt, c) {
    q1.copy(x.model().group.quaternion).invert(); CAB.uSun.value.copy(U.uSunDir.value).applyQuaternion(q1); const l = gfx.suns[0], k = l.intensity > 0.001 ? l.intensity / Math.PI : 0; CAB.uSunC.value.set(l.color.r * k, l.color.g * k, l.color.b * k); CAB.uSky.value.copy(ROOM.uOut.value).multiplyScalar(0.55);
    // in the evening the lamps turn soft and warm, at night dim and blue
    const el = U.uSunDir.value.y * (l.intensity > 0.4 ? 1 : 0), n = Math.max(clamp((0.16 - el) / 0.2, 0, 1), U.uNight ? U.uNight.value : 0); night = dt > 0 ? night + (n - night) * (1 - Math.exp(-dt * 0.8)) : n; CAB.uMood.value.setRGB(mix(1, 0.62, night), mix(0.955, 0.66, night), mix(0.89, 0.95, night)); CAB.uWash.value.setRGB(mix(1, 1.15, night), mix(0.90, 0.62, night), mix(0.78, 0.42, night)); CAB.uDim.value = mix(1, 0.52, night);
    const g = Math.abs((s.wheelsDown ? 1 : s.g) - 1); if (g > 0.35) bumpT = 12; bumpT -= dt; const on = s.wheelsDown ? sys.run > 0.05 : x.agl() < 3000 || bumpT > 0; if (!!belt !== on) { belt = on ? 1 : 0; if (W.cab && crew.on && dt > 0) audio.shot('chime', 0.35, 1.0); } CAB.uBelt.value = belt;
    if (seat && lamp) { const e = seat.at; CAB.uRead.value.set(e[0], e[1] + 0.62, e[2] - 0.05, 1); CAB.uRdir.value.set(0, -1, -0.30).normalize(); } else CAB.uRead.value.w = 0;
  }
  // the first time you stand up in an airliner everything behind the door is built
  const api = { get, step, draw, buttons, act, atDoor, gate, through, sit, stand, outside, shows: false, get cabin() { return cur(); }, get seat() { return seat; }, get near() { return near; }, get spot() { return spot; }, use, pitDoor, floors: () => (cur() ? cur().floors : []), light };
  return api;
}

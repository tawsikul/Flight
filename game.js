// The game: draws the world, reads the controls, runs the flight model,
// shows the instruments and the other players.
import * as THREE from 'https://cdnjs.cloudflare.com/ajax/libs/three.js/0.160.0/three.module.min.js';
import { step, spawn, newState, attitude, rot } from './phys.js';
import { PLANES, PLANE_IDS } from './planes.js';
import { SIZE, N, CELL, AIRPORTS, heights, land, env, rng, fbm, onRunway, startPoint, DEG } from './world.js';
import { buildPlane } from './plane.js';
import { buildCockpit, drawScreens } from './cockpit.js';
import { startNet } from './net.js';

const $ = id => document.getElementById(id);
const clamp = (x, a, b) => (x < a ? a : x > b ? b : x);
const smooth = (a, b, x) => { const t = clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); };
const KT = 1.94384, FT = 3.28084, STEP = 1 / 120;

// ---------- picture ----------
const canvas = $('c');
let renderer;
try { renderer = new THREE.WebGLRenderer({ canvas, antialias: true, powerPreference: 'high-performance' }); } catch (e) { $('fail').style.display = 'flex'; throw e; }
const HORIZON = new THREE.Color(0xbcd6ea), ZENITH = new THREE.Color(0x3f7fc4);
const scene = new THREE.Scene();
scene.fog = new THREE.Fog(HORIZON, 2500, 19000);
const camera = new THREE.PerspectiveCamera(62, 1, 2, 60000);
scene.add(new THREE.HemisphereLight(0xdfeeff, 0x5a6a4a, 0.95));
const sun = new THREE.DirectionalLight(0xfff2dc, 1.25); sun.position.set(0.45, 0.8, 0.35); scene.add(sun);

function resize() {
  const w = innerWidth, h = innerHeight;
  // sharp, but never more pixels than a phone can push
  renderer.setPixelRatio(Math.min(devicePixelRatio || 1, 2, Math.sqrt(2.6e6 / (w * h))));
  renderer.setSize(w, h, false); camera.aspect = w / h; camera.updateProjectionMatrix();
  if (cockpit) cockpit.resize(w / h);
}
let cockpit = null;
addEventListener('resize', resize); resize();

// sky: a big ball around the camera, blue above, pale at the horizon
const sky = new THREE.Mesh(new THREE.SphereGeometry(50000, 24, 12), new THREE.ShaderMaterial({
  side: THREE.BackSide, depthWrite: false, fog: false, uniforms: { a: { value: HORIZON }, b: { value: ZENITH } },
  vertexShader: 'varying vec3 d;void main(){d=position;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
  fragmentShader: 'uniform vec3 a,b;varying vec3 d;void main(){float h=max(normalize(d).y,0.);gl_FragColor=vec4(mix(a,b,pow(h,.55)),1.);}',
}));
sky.renderOrder = -1; scene.add(sky);

// ground: the island from world.js, coloured by height and steepness
function makeTexture(size, draw) { const c = document.createElement('canvas'); c.width = c.height = size; draw(c.getContext('2d'), size); const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace; return t; }
{
  const V = N + 1, pos = new Float32Array(V * V * 3), col = new Float32Array(V * V * 3), uv = new Float32Array(V * V * 2), idx = new Uint16Array(N * N * 6);
  const H = (i, j) => heights[clamp(j, 0, N) * V + clamp(i, 0, N)];
  const c = new THREE.Color(), sand = new THREE.Color(0xd9cb9a), g1 = new THREE.Color(0x6f9a48), g2 = new THREE.Color(0x8fb257), wood = new THREE.Color(0x3f6b38), rock = new THREE.Color(0x8d857b), snow = new THREE.Color(0xf4f6f8), bed = new THREE.Color(0x6f7f6a);
  for (let j = 0; j < V; j++) for (let i = 0; i < V; i++) {
    const k = j * V + i, x = -SIZE / 2 + i * CELL, z = -SIZE / 2 + j * CELL, h = heights[k];
    pos[k * 3] = x; pos[k * 3 + 1] = h; pos[k * 3 + 2] = z; uv[k * 2] = x / 70; uv[k * 2 + 1] = z / 70;
    const slope = Math.hypot(H(i + 1, j) - H(i - 1, j), H(i, j + 1) - H(i, j - 1)) / (2 * CELL);
    const n = fbm(x / 1100 + 5, z / 1100 + 9, 3), n2 = fbm(x / 2300 + 40, z / 2300 + 2, 3);
    c.copy(g1).lerp(g2, n);
    c.lerp(wood, smooth(0.5, 0.62, n2) * (1 - smooth(450, 700, h)));
    c.lerp(rock, Math.max(smooth(480, 820, h), smooth(0.38, 0.6, slope)));
    c.lerp(snow, smooth(930, 1120, h) * (1 - smooth(0.6, 0.9, slope)));
    c.lerp(sand, 1 - smooth(2, 9, h));
    if (h < 0) c.lerp(bed, smooth(0, -30, h));
    col[k * 3] = c.r; col[k * 3 + 1] = c.g; col[k * 3 + 2] = c.b;
  }
  let q = 0;
  for (let j = 0; j < N; j++) for (let i = 0; i < N; i++) { const a = j * V + i, b = a + 1, d = a + V, e = d + 1; idx[q++] = a; idx[q++] = d; idx[q++] = b; idx[q++] = b; idx[q++] = d; idx[q++] = e; }
  const g = new THREE.BufferGeometry();
  g.setAttribute('position', new THREE.BufferAttribute(pos, 3)); g.setAttribute('color', new THREE.BufferAttribute(col, 3)); g.setAttribute('uv', new THREE.BufferAttribute(uv, 2));
  g.setIndex(new THREE.BufferAttribute(idx, 1)); g.computeVertexNormals();
  // a speckled texture, so the ground visibly rushes past when you fly low
  const speck = makeTexture(256, (x, s) => { x.fillStyle = '#e9e9e9'; x.fillRect(0, 0, s, s); const r = rng(7); for (let i = 0; i < 2600; i++) { const v = 200 + r() * 55 | 0; x.fillStyle = `rgba(${v},${v},${v},${0.25 + r() * 0.5})`; const w = 2 + r() * 9; x.fillRect(r() * s, r() * s, w, w * (0.5 + r())); } });
  speck.wrapS = speck.wrapT = THREE.RepeatWrapping; speck.anisotropy = 4;
  scene.add(new THREE.Mesh(g, new THREE.MeshLambertMaterial({ vertexColors: true, map: speck })));
  const sea = new THREE.Mesh(new THREE.PlaneGeometry(140000, 140000), new THREE.MeshPhongMaterial({ color: 0x2c6c9e, shininess: 90, specular: 0x8fb5cf }));
  sea.rotation.x = -Math.PI / 2; scene.add(sea);
}

// runways, with painted markings, and a few hangars
for (const a of AIRPORTS) {
  const num = h => String(Math.round(((h % 360) + 360) % 360 / 10) || 36).padStart(2, '0');
  const big = a.len > 2000, tw = big ? 512 : 256, th = big ? 8192 : 4096, c = document.createElement('canvas'); c.width = tw; c.height = th;
  const x = c.getContext('2d'), W = a.wid, L = a.len;
  x.scale(tw / W, th / L);             // from here on, draw in metres: 0,0 is the far left corner
  x.fillStyle = '#3b3e43'; x.fillRect(0, 0, W, L);
  const r = rng(3); for (let i = 0; i < 1400; i++) { x.fillStyle = `rgba(${r() < 0.5 ? '20,20,22' : '95,97,101'},${r() * 0.16})`; x.fillRect(r() * W, r() * L, 0.5 + r() * 3, 1 + r() * 14); }
  const lw = big ? 1.1 : 0.5;
  x.fillStyle = '#f2f2ee'; x.fillRect(0.9, 0, lw, L); x.fillRect(W - 0.9 - lw, 0, lw, L);
  for (let y = 150; y < L - 150; y += 60) x.fillRect(W / 2 - lw * 0.9, y, lw * 1.8, 30);
  const end = (flip, label) => {
    x.save(); if (flip) { x.translate(W, L); x.rotate(Math.PI); }
    const bw = (W - 6) / 9; for (let i = 0; i < 8; i++) x.fillRect(3 + i * bw + (i > 3 ? bw : 0), L - 40, bw * 0.6, 30);
    x.translate(W / 2, L - 52); x.scale(1, 1.9); x.font = `700 ${big ? 18 : 11}px sans-serif`; x.textAlign = 'center'; x.fillText(label, 0, 0); x.scale(1, 1 / 1.9); x.translate(-W / 2, -(L - 52));
    x.fillRect(W / 2 - 9, L - 345, 4.5, 45); x.fillRect(W / 2 + 4.5, L - 345, 4.5, 45);
    x.restore();
  };
  end(false, num(a.hdg)); end(true, num(a.hdg + 180));
  const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = renderer.capabilities.getMaxAnisotropy();
  const flat = (w, l, mat, along, across, lift) => {
    const g = new THREE.PlaneGeometry(w, l); g.rotateX(-Math.PI / 2);
    const mesh = new THREE.Mesh(g, mat); mesh.rotation.y = -a.hdg * DEG;
    mesh.position.set(a.x + a.dx * along - a.dz * across, a.elev + lift, a.z + a.dz * along + a.dx * across); scene.add(mesh); return mesh;
  };
  const off = (f, u) => ({ polygonOffset: true, polygonOffsetFactor: f, polygonOffsetUnits: u });
  flat(a.wid, a.len, new THREE.MeshLambertMaterial({ map: t, ...off(-2, -6) }), 0, 0, 0.06);
  flat(140, 260, new THREE.MeshLambertMaterial({ color: 0x55585d, ...off(-1, -3) }), -a.len / 2 + 260, a.wid / 2 + 110, 0.03);
  flat(24, 80, new THREE.MeshLambertMaterial({ color: 0x55585d, ...off(-1, -3) }), -a.len / 2 + 260, a.wid / 2 + 20, 0.03);
  const wall = new THREE.MeshLambertMaterial({ color: 0xc9cdd2 }), roof = new THREE.MeshLambertMaterial({ color: 0x8c3b2e });
  for (let i = 0; i < 3; i++) {
    const along = -a.len / 2 + 180 + i * 70, across = a.wid / 2 + 215, px = a.x + a.dx * along - a.dz * across, pz = a.z + a.dz * along + a.dx * across;
    const b = new THREE.Mesh(new THREE.BoxGeometry(34, 11, 40), wall); b.position.set(px, a.elev + 5.5, pz); b.rotation.y = -a.hdg * DEG; scene.add(b);
    const rg = new THREE.CylinderGeometry(17.5, 17.5, 40.5, 14, 1, false, 0, Math.PI); rg.rotateX(Math.PI / 2); rg.rotateZ(Math.PI / 2); rg.scale(1, 0.35, 1);
    const rf = new THREE.Mesh(rg, roof); rf.position.set(px, a.elev + 11, pz); rf.rotation.y = -a.hdg * DEG; scene.add(rf);
  }
}

// trees: many copies of one simple tree, thickest near the airports
{
  const COUNT = 5200, r = rng(11), geo = new THREE.ConeGeometry(3.6, 12, 6); geo.translate(0, 7.5, 0);
  const trees = new THREE.InstancedMesh(geo, new THREE.MeshLambertMaterial({ color: 0xffffff }), COUNT), m = new THREE.Matrix4(), c = new THREE.Color();
  let n = 0, tries = 0;
  while (n < COUNT && tries++ < COUNT * 30) {
    let x, z;
    if (r() < 0.7) { const a = AIRPORTS[r() * AIRPORTS.length | 0], ang = r() * 6.283, d = 150 + r() * r() * 6500; x = a.x + Math.cos(ang) * d; z = a.z + Math.sin(ang) * d; }
    else { x = (r() - 0.5) * SIZE * 0.9; z = (r() - 0.5) * SIZE * 0.9; }
    const h = land(x, z);
    if (h < 6 || h > 640 || Math.abs(land(x + 20, z) - h) > 8 || Math.abs(land(x, z + 20) - h) > 8) continue;
    if (AIRPORTS.some(a => { const p = onRunway(a, x, z); return (Math.abs(p.across) < 130 && Math.abs(p.along) < a.len / 2 + 900) || (p.across > 0 && p.across < 320 && Math.abs(p.along) < a.len / 2); })) continue;
    const s = 0.7 + r() * 0.9; m.makeScale(s, s * (0.8 + r() * 0.5), s); m.setPosition(x, h - 1, z); trees.setMatrixAt(n, m);
    trees.setColorAt(n, c.setHSL(0.29 + r() * 0.07, 0.42, 0.2 + r() * 0.12)); n++;
  }
  trees.count = n; scene.add(trees);
}

// clouds: soft flat puffs high up
{
  const puff = makeTexture(128, (x, s) => { const r = rng(5); for (let i = 0; i < 26; i++) { const px = s * (0.2 + r() * 0.6), py = s * (0.38 + r() * 0.24), rad = s * (0.1 + r() * 0.13), g = x.createRadialGradient(px, py, 0, px, py, rad); g.addColorStop(0, 'rgba(255,255,255,.55)'); g.addColorStop(1, 'rgba(255,255,255,0)'); x.fillStyle = g; x.fillRect(0, 0, s, s); } });
  const mat = new THREE.SpriteMaterial({ map: puff, transparent: true, depthWrite: false, opacity: 0.9 }), r = rng(21);
  for (let i = 0; i < 46; i++) { const s = new THREE.Sprite(mat), w = 1100 + r() * 1500; s.scale.set(w, w * 0.55, 1); s.position.set((r() - 0.5) * 34000, 1500 + r() * 900, (r() - 0.5) * 34000); scene.add(s); }
}

// ---------- my plane ----------
const $c = id => document.getElementById(id);
const store = { get(k, d) { try { return localStorage.getItem('fs-' + k) || d; } catch (e) { return d; } }, set(k, v) { try { localStorage.setItem('fs-' + k, v); } catch (e) { /* private mode */ } } };
let P = PLANES[store.get('plane', 'c172')] || PLANES.c172;
const s = newState(P);
let me = buildPlane(P); scene.add(me.group);
const shadow = new THREE.Mesh(new THREE.CircleGeometry(1, 20), new THREE.MeshBasicMaterial({ color: 0x000000, transparent: true, opacity: 0.35, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -3, polygonOffsetUnits: -8 }));
shadow.rotation.x = -Math.PI / 2; scene.add(shadow);

// everything the pilot sets. The buttons, the keyboard and the cockpit levers all change these.
const inp = { pitch: 0, roll: 0, yaw: 0, throttle: 0, brake: 1, flaps: 0, gear: 1, spoilers: 0, trim: 0 };
let view = 0;                         // 0 = outside, 1 = pilot's seat, 2 = pilot's seat looking at the levers
const look = { yaw: 0, pitch: 0 }, camDir = new THREE.Vector3(0, 0, -1);

const set = {
  gear(v) { if (P.fixedGear || (s.wheelsDown && !v)) return; inp.gear = v ? 1 : 0; },
  flaps(i) { if (!P.autoFlap) inp.flaps = clamp(Math.round(i), 0, P.flaps.length - 1); },
  spoilers(i) { if (P.spoilers) inp.spoilers = clamp(Math.round(i), 0, 2); },
  trim(v) { if (!P.fbw) inp.trim = clamp(Math.round(v * 20) / 20, -1, 1); },
  brake(v) { inp.brake = v ? 1 : 0; },
  throttle(v) { inp.throttle = clamp(v, 0, 1); },
};

function start(inAir, saved) {
  const a = AIRPORTS[0];
  if (inAir) {
    const out = Math.max(2600, P.vApp * 70), p = startPoint(a, true, 0, out);
    spawn(s, P, p.x, p.z, p.hdg, env, Math.max(140, out * 0.0524), P.vApp * 1.03, { prop: 0.45, airliner: 0.27, fighter: 0.14 }[P.kind], 1);
    Object.assign(inp, { throttle: s.thr, flaps: P.flaps.length - 1, gear: 1, spoilers: P.kind === 'airliner' ? 2 : 0, brake: 0, trim: P.fbw ? 0 : -0.25 });
  } else {
    const p = startPoint(a, false, Math.max(115, P.length + 45));
    spawn(s, P, p.x, p.z, p.hdg, env);
    Object.assign(inp, { throttle: 0, flaps: P.takeoffFlap, gear: 1, spoilers: 0, brake: 1, trim: 0 }); s.flap = P.flaps[P.takeoffFlap][1];
  }
  const nums = (v, n) => Array.isArray(v) && v.length === n && v.every(Number.isFinite);
  if (saved && saved.plane === P.id && nums(saved.p, 3) && nums(saved.v, 3) && nums(saved.q, 4) && nums(saved.w, 3) && saved.inp) {
    s.p = saved.p; s.v = saved.v; s.q = saved.q; s.w = saved.w; s.airT = 1;
    for (const k of Object.keys(inp)) if (Number.isFinite(saved.inp[k])) inp[k] = saved.inp[k];
    s.thr = inp.throttle; s.gear = inp.gear; s.flap = P.autoFlap ? inp.gear : P.flaps[clamp(inp.flaps | 0, 0, P.flaps.length - 1)][1];
  }
  const f = rot(s.q, [0, 0, -1]); camDir.set(f[0], 0, f[2]).normalize(); camera.position.set(s.p[0] - camDir.x * camDist(), s.p[1] + camDist() * 0.3, s.p[2] - camDir.z * camDist());
  $c('over').classList.remove('on'); flown = inAir;
}
const camDist = () => 0.75 * (P.span + P.length) + 2;

function setPlane(id) {
  P = PLANES[id] || PLANES.c172; store.set('plane', P.id);
  scene.remove(me.group); me = buildPlane(P); scene.add(me.group);
  makeCockpit(); start(false);
}

// ---------- cockpit levers (same settings as the buttons) ----------
function makeCockpit() {
  cockpit = buildCockpit([
    { id: 'thr', label: 'POWER', get: () => inp.throttle, set: v => set.throttle(v) },
    { id: 'spoil', label: 'SPEED BRAKE', get: () => inp.spoilers / 2, set: v => set.spoilers(v * 2) },
    { id: 'flaps', label: 'FLAPS', get: () => (P.autoFlap ? s.flap : inp.flaps / (P.flaps.length - 1)), set: v => set.flaps(v * (P.flaps.length - 1)) },
    { id: 'brake', label: 'BRAKES', get: () => inp.brake, set: v => set.brake(v > 0.5), toggle: true },
    { id: 'trim', label: 'TRIM', get: () => (inp.trim + 1) / 2, set: v => set.trim(v * 2 - 1) },
    { id: 'gear', label: 'GEAR', get: () => inp.gear, set: v => set.gear(v > 0.5), toggle: true },
  ], P.kind === 'fighter');
  cockpit.resize(innerWidth / innerHeight);
}

// ---------- controls ----------
const touchy = matchMedia('(pointer:coarse)').matches || 'ontouchstart' in window;
document.body.classList.toggle('touchy', touchy);
const keys = new Set(), stickR = { x: 0, y: 0 }, kb = { pitch: 0, roll: 0, yaw: 0 };
let rudTouch = 0;
const VIEWS = ['outside', 'cockpit', 'levers'];
const act = {
  cam() { view = (view + 1) % 3; look.yaw = view === 2 ? 0.7 : 0; look.pitch = view === 2 ? -0.95 : view ? -0.1 : 0; },
  run() { start(false); }, air() { start(true); },
  gear() { set.gear(!inp.gear); }, brake() { set.brake(!inp.brake); },
  flapMore() { set.flaps(inp.flaps + 1); }, flapLess() { set.flaps(inp.flaps - 1); },
  spoil() { set.spoilers((inp.spoilers + 1) % 3); },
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
  menu.classList.add('on');
  const r = anchor.getBoundingClientRect(), left = r.left < innerWidth / 2;
  menu.style.left = left ? r.right + 8 + 'px' : ''; menu.style.right = left ? '' : innerWidth - r.left + 8 + 'px';
  menu.style.bottom = Math.max(46, innerHeight - r.bottom) + 'px'; menu.style.top = '';
  if (menu.getBoundingClientRect().top < 6) { menu.style.bottom = ''; menu.style.top = '6px'; }
}
const closeMenu = () => menu.classList.remove('on');
addEventListener('pointerdown', e => { if (!menu.contains(e.target) && !e.target.closest('.col')) closeMenu(); }, true);

$c('bGear').onclick = act.gear; $c('bPark').onclick = act.brake; $c('bCam').onclick = act.cam; $c('bRun').onclick = $c('overB').onclick = act.run; $c('bAir').onclick = act.air;
$c('bFlap').onclick = e => openMenu(e.currentTarget, P.flaps.map(([name], i) => ({ label: 'Flaps ' + name.toLowerCase(), cur: i === inp.flaps, pick: () => set.flaps(i) })));
$c('bSpoil').onclick = e => openMenu(e.currentTarget, [['Off', 'Tucked away'], ['Flight', 'Slows you down in the air'], ['Armed', 'Pop up by themselves on landing']].map(([label, note], i) => ({ label, note, cur: i === inp.spoilers, pick: () => set.spoilers(i) })));
$c('bTrim').onclick = e => openMenu(e.currentTarget, [['Nose up', 0.05], ['Centre', 0], ['Nose down', -0.05]].map(([label, d]) => ({ label, stay: true, pick: () => set.trim(d ? inp.trim + d : 0) })));
$c('bPlane').onclick = e => openMenu(e.currentTarget, PLANE_IDS.map(id => ({ label: PLANES[id].name, note: PLANES[id].note, cur: id === P.id, pick: () => setPlane(id) })));

addEventListener('keydown', e => {
  if (e.repeat || e.metaKey || e.ctrlKey || e.altKey) return;
  keys.add(e.code);
  const k = { KeyC: act.cam, KeyR: act.run, KeyT: act.air, KeyG: act.gear, KeyB: act.brake, KeyF: act.flapMore, KeyV: act.flapLess, KeyK: act.spoil,
    BracketLeft: () => set.trim(inp.trim - 0.05), BracketRight: () => set.trim(inp.trim + 0.05) }[e.code];
  if (k) k();
  if (/^Digit[1-7]$/.test(e.code)) setPlane(PLANE_IDS[+e.code.slice(5) - 1]);
  if (e.code.startsWith('Arrow') || e.code === 'Space') e.preventDefault();
});
addEventListener('keyup', e => keys.delete(e.code));
addEventListener('blur', () => keys.clear());

// one finger per control; each control remembers which finger holds it and where it first touched
function drag(el, begin, move, end) {
  let id = null, x0 = 0, y0 = 0;
  el.addEventListener('pointerdown', e => { if (id !== null) return; id = e.pointerId; x0 = e.clientX; y0 = e.clientY; try { el.setPointerCapture(id); } catch (x) { /* older browsers */ } begin && begin(e); e.preventDefault(); });
  el.addEventListener('pointermove', e => { if (e.pointerId === id) move(e.clientX - x0, e.clientY - y0, e); });
  const up = e => { if (e.pointerId === id) { id = null; end && end(e); } };
  el.addEventListener('pointerup', up); el.addEventListener('pointercancel', up);
}
// right thumb: roll and pitch. It springs back to the middle.
drag($c('stR'), null, (dx, dy) => {
  const r = $c('stR').offsetWidth * 0.34; let x = dx / r, y = dy / r; const l = Math.hypot(x, y); if (l > 1) { x /= l; y /= l; }
  stickR.x = x; stickR.y = y; $c('knR').style.transform = `translate(${x * r}px,${y * r}px)`;
}, () => { stickR.x = stickR.y = 0; $c('knR').style.transform = ''; });
// left thumb: up and down moves the power and it stays there; left and right is rudder and springs back
let thr0 = 0;
drag($c('stL'), () => { thr0 = inp.throttle; }, (dx, dy) => {
  const r = $c('stL').offsetWidth * 0.34; set.throttle(thr0 - dy / (r * 2.4)); rudTouch = clamp(dx / r, -1, 1);
}, () => { rudTouch = 0; });
addEventListener('contextmenu', e => e.preventDefault());

// dragging on the picture: grab a cockpit lever, or look around
let grab = null, moved = 0;
drag(canvas, e => {
  moved = 0; grab = view ? cockpit.pick(e.clientX, e.clientY) : null;
  if (grab && !grab.c.toggle) { const v = cockpit.along(grab, e.clientX, e.clientY); if (v !== null) grab.c.set(v); }
  look.y0 = look.yaw; look.p0 = look.pitch;
}, (dx, dy, e) => {
  moved = Math.max(moved, Math.hypot(dx, dy));
  if (grab) { const v = cockpit.along(grab, e.clientX, e.clientY); if (v !== null && (!grab.c.toggle || moved > 8)) grab.c.set(v); return; }
  look.yaw = look.y0 + dx * 0.006; look.pitch = clamp(look.p0 + dy * 0.006, -1.35, view ? 0.7 : 1.2);
  if (view) look.yaw = clamp(look.yaw, -2.3, 2.3);
}, () => { if (grab && grab.c.toggle && moved <= 8) grab.c.set(grab.c.get() > 0.5 ? 0 : 1); grab = null; });

const curve = x => Math.sign(x) * Math.abs(x) ** 1.5;   // small stick moves give fine control
function readControls(dt) {
  const k = (a, b) => (keys.has(a) ? 1 : 0) - (keys.has(b) ? 1 : 0), ease = (v, t) => v + clamp(t - v, -dt * 3.2, dt * 3.2);
  kb.pitch = ease(kb.pitch, k('ArrowDown', 'ArrowUp')); kb.roll = ease(kb.roll, k('ArrowRight', 'ArrowLeft')); kb.yaw = ease(kb.yaw, k('KeyD', 'KeyA'));
  const th = k('KeyW', 'KeyS'); if (th) set.throttle(inp.throttle + th * dt * 0.6);
  inp.pitch = clamp(curve(stickR.y) + kb.pitch, -1, 1); inp.roll = clamp(curve(stickR.x) + kb.roll, -1, 1); inp.yaw = clamp(rudTouch + kb.yaw, -1, 1);
  if (sim.auto) Object.assign(inp, sim.auto);   // tests fly the plane through here
}

// ---------- other players ----------
const others = new Map();    // peer label -> { plane, tag, type }
const COLOURS = [0x2f7de1, 0x2faf5b, 0xd43f6a, 0x8a55d6, 0x18a8a8, 0xe0b400];
const net = startNet(() => ({ s, plane: P.id }), () => {});
const tags = $c('tags'), tagFor = cls => { const t = document.createElement('div'); t.className = 'tag ' + cls; tags.appendChild(t); return t; };
const qa = new THREE.Quaternion(), va = new THREE.Vector3();
function drawOthers(dt) {
  const now = Date.now();
  for (const [id, d] of net.peers) {
    let o = others.get(id);
    if (o && o.type !== d.plane) { scene.remove(o.plane.group); o.tag.remove(); others.delete(id); o = null; }
    if (!o) { let h = 0; for (const ch of id) h = (h * 31 + ch.charCodeAt(0)) >>> 0; const Q = PLANES[d.plane] || PLANES.c172; o = { plane: buildPlane(Q, COLOURS[h % COLOURS.length]), tag: tagFor('pl'), fresh: true, type: d.plane, name: Q.name }; scene.add(o.plane.group); others.set(id, o); }
    // where they said they were, moved on by their speed for the time since
    const age = clamp((now - d.at) / 1000, 0, 1.2), f = d.f;
    va.set(f[0] + f[3] * age, f[1] + f[4] * age, f[2] + f[5] * age); qa.set(f[6], f[7], f[8], f[9]).normalize();
    const g = o.plane.group;
    if (o.fresh || g.position.distanceTo(va) > 600) { g.position.copy(va); g.quaternion.copy(qa); o.fresh = false; }
    else { const k = 1 - Math.exp(-dt * 9); g.position.lerp(va, k); g.quaternion.slerp(qa, k); }
    o.plane.pose(d.down ? 0 : d.thr, d.gear, d.thr > 0.9 ? 1 : 0, dt);
  }
  for (const [id, o] of others) if (!net.peers.has(id)) { scene.remove(o.plane.group); o.tag.remove(); others.delete(id); }
}

// labels that float over airports and players
const portTags = AIRPORTS.map(() => tagFor('ap'));
const km = d => (d < 950 ? Math.round(d / 10) * 10 + ' m' : (d / 1000).toFixed(1) + ' km');
function place(tag, x, y, z, text, minDist) {
  va.set(x, y, z); const d = va.distanceTo(camera.position); va.project(camera);
  if (va.z > 1 || d < minDist || Math.abs(va.x) > 1.05 || Math.abs(va.y) > 1.05) { tag.style.display = 'none'; return; }
  tag.style.display = ''; tag.textContent = text + ' ' + km(d);
  tag.style.transform = `translate(${(va.x + 1) / 2 * innerWidth}px,${(1 - va.y) / 2 * innerHeight}px) translate(-50%,-6px)`;
}

// ---------- instruments ----------
let hudT = 0, flown = false;
const txt = (id, v) => { const e = $c(id); if (e.textContent !== v) e.textContent = v; };
function hud(dt) {
  hudT -= dt; if (hudT > 0) return; hudT = 0.1;
  const a = attitude(s), kt = Math.round(s.ias * KT), alt = Math.round(s.p[1] * FT / 10) * 10, vs = Math.round(s.v[1] * FT * 60 / 50) * 50, agl = s.p[1] - env.height(s.p[0], s.p[2]);
  const hd = String(Math.round(a.heading) % 360).padStart(3, '0'), pwr = Math.round(s.thr * 100) + '%' + (s.burner > 0.05 && P.kind === 'fighter' ? ' AB' : '');
  txt('vSpd', kt + ' kt' + (s.mach > 0.5 ? '  M' + s.mach.toFixed(2) : '')); txt('vAlt', alt.toLocaleString('en') + ' ft'); txt('vHdg', hd + '°'); txt('vVs', (vs > 0 ? '+' : '') + vs); txt('vPwr', pwr); txt('vG', (s.wheelsDown ? 1 : s.g).toFixed(1));
  txt('vRwy', km(Math.hypot(s.p[0] - AIRPORTS[0].x, s.p[2] - AIRPORTS[0].z)));
  // the buttons say what each thing is doing
  const gearTxt = P.fixedGear ? 'fixed' : s.gear > 0.95 ? 'down' : s.gear < 0.05 ? 'up' : 'moving', flapTxt = P.autoFlap ? 'auto' : P.flaps[inp.flaps][0].toLowerCase();
  const spTxt = !P.spoilers ? 'none' : ['off', 'flight', 'armed'][inp.spoilers], trimTxt = P.fbw ? 'auto' : (inp.trim > 0 ? '+' : '') + Math.round(inp.trim * 100) + '%';
  txt('tGear', gearTxt); txt('tFlap', flapTxt); txt('tSpoil', spTxt); txt('tTrim', trimTxt); txt('tPark', inp.brake ? 'on' : 'off'); txt('tPlane', P.short); txt('tCam', VIEWS[view]);
  $c('bGear').disabled = !!P.fixedGear; $c('bFlap').disabled = !!P.autoFlap; $c('bSpoil').disabled = !P.spoilers; $c('bTrim').disabled = !!P.fbw;
  $c('bPark').classList.toggle('on', !!inp.brake); $c('bSpoil').classList.toggle('on', inp.spoilers > 0);
  $c('pwFill').style.height = inp.throttle * 100 + '%';
  // warnings and first-flight help
  const lowNoGear = !P.fixedGear && !inp.gear && agl < 250 && s.v[1] < -1 && !s.wheelsDown;
  txt('warn', s.stall > 0.35 ? 'Stall: push the nose down' : lowNoGear ? 'Wheels are up' : '');
  const n = net.peers.size; txt('nav', net.online ? (n ? `${n + 1} players in the sky` : 'Online. No other players yet') : 'Flying solo');
  if (!s.wheelsDown && agl > 30) flown = true;
  const vr = Math.round(P.vRotate * KT / 5) * 5, power = touchy ? 'push the left stick up for power' : 'hold W for power';
  txt('hint', flown ? '' : inp.brake ? `Tap Brakes to let go, then ${power}.` : s.ias * KT < vr ? `Full power. Lift off at about ${vr} kt.` : touchy ? 'Now pull the right stick down gently.' : 'Now hold the down arrow gently.');
  if (s.crashed && !$c('over').classList.contains('on')) { txt('overT', s.crashed); $c('over').classList.add('on'); }
  // cockpit screens
  if (view) drawScreens(cockpit.screens, { speed: kt, alt, vs: (vs > 0 ? '+' : '') + vs, heading: hd, pitch: a.pitch, bank: a.bank,
    lines: [['POWER', pwr], ['FLAPS', flapTxt.toUpperCase()], ['GEAR', gearTxt.toUpperCase(), gearTxt !== 'down' && gearTxt !== 'fixed'], ['SPEED BRAKE', spTxt.toUpperCase(), inp.spoilers === 1], ['BRAKES', inp.brake ? 'ON' : 'OFF', !!inp.brake], ['TRIM', trimTxt.toUpperCase()]] });
}

// ---------- every frame ----------
const fwd = new THREE.Vector3(), want = new THREE.Vector3(), aim = new THREE.Vector3(), qv = new THREE.Quaternion(), ev = new THREE.Euler(0, 0, 0, 'YXZ');
function draw(dt) {
  const g = me.group; g.position.set(s.p[0], s.p[1], s.p[2]); g.quaternion.set(s.q[0], s.q[1], s.q[2], s.q[3]);
  me.pose(s.thr, s.gear, s.burner, dt); g.visible = view === 0;
  const gh = env.height(s.p[0], s.p[2]), agl = s.p[1] - gh, far = 160 + P.span * 4;
  shadow.position.set(s.p[0], gh + 0.08, s.p[2]); const sc = P.span * 0.32 + agl * 0.05; shadow.scale.set(sc, sc, 1); shadow.material.opacity = 0.36 * (1 - smooth(0, far, agl)); shadow.visible = agl < far && !env.isWater(s.p[0], s.p[2]);

  if (view) {
    const e = rot(s.q, P.eye); camera.position.set(s.p[0] + e[0], s.p[1] + e[1], s.p[2] + e[2]);
    ev.set(look.pitch, -look.yaw, 0); qv.setFromEuler(ev); camera.quaternion.set(s.q[0], s.q[1], s.q[2], s.q[3]).multiply(qv);
    cockpit.look(-look.yaw, look.pitch); cockpit.sync();
  } else {
    // follow where the plane is going; the horizon stays level so you can read the bank
    const sp = Math.hypot(s.v[0], s.v[1], s.v[2]), f = rot(s.q, [0, 0, -1]), D = camDist();
    if (sp > 18) fwd.set(s.v[0], s.v[1], s.v[2]).divideScalar(sp).lerp(va.set(f[0], f[1], f[2]), 0.35); else fwd.set(f[0], f[1], f[2]);
    fwd.y = clamp(fwd.y, -0.8, 0.8); fwd.normalize();
    camDir.lerp(fwd, 1 - Math.exp(-dt * 3.5)).normalize();
    // dragging swings the camera around the plane
    va.copy(camDir).applyAxisAngle(aim.set(0, 1, 0), -look.yaw); const up = clamp(0.32 + look.pitch * -0.9, -0.2, 1.4);
    want.set(s.p[0] - va.x * D, s.p[1] - va.y * D + D * up, s.p[2] - va.z * D);
    want.y = Math.max(want.y, env.height(want.x, want.z) + 1.5);
    camera.position.lerp(want, 1 - Math.exp(-dt * 12));
    aim.set(s.p[0] + va.x * D * 1.3, s.p[1] + va.y * D * 1.3 + D * 0.19, s.p[2] + va.z * D * 1.3);
    if (Math.abs(look.yaw) > 0.05 || Math.abs(look.pitch) > 0.05) aim.set(s.p[0], s.p[1], s.p[2]);
    camera.up.set(0, 1, 0); camera.lookAt(aim);
  }
  sky.position.copy(camera.position);
  drawOthers(dt);
  camera.updateMatrixWorld();
  AIRPORTS.forEach((a, i) => place(portTags[i], a.x, a.elev + 30, a.z, a.name, 2500));
  for (const o of others.values()) place(o.tag, o.plane.group.position.x, o.plane.group.position.y + 6, o.plane.group.position.z, o.name, 60);
  hud(dt);
  renderer.autoClear = false; renderer.clear(); renderer.render(scene, camera);
  if (view) { renderer.clearDepth(); renderer.render(cockpit.scene, cockpit.camera); }
}

const sim = { s, inp, net, set, act, manual: false, auto: null, att: () => attitude(s), plane: () => P, setPlane, cockpit: () => cockpit, view: v => { view = v; look.yaw = look.pitch = 0; }, getView: () => view, look, start, tick(n = 1, dt = 1 / 60) { for (let i = 0; i < n; i++) advance(dt); }, draw };
let left = 0, last = performance.now();
function advance(dt) {
  readControls(dt); left += dt; let n = 0;
  while (left >= STEP && n++ < 20) { step(s, inp, STEP, env); left -= STEP; }
  if (n >= 20) left = 0;
}
function frame(now) {
  requestAnimationFrame(frame);
  const dt = Math.min(0.1, (now - last) / 1000); last = now;
  if (sim.manual) return;
  advance(dt); draw(dt);
}

// keep the flight going if the page is updated while someone is flying
const hot = window.claude && window.claude.hot;
if (hot && hot.snapshot) hot.snapshot(() => (s.crashed ? { plane: P.id } : { plane: P.id, p: s.p, v: s.v, q: s.q, w: s.w, inp: { ...inp, pitch: 0, roll: 0, yaw: 0 } }));
const boot = saved => { if (saved && PLANES[saved.plane] && saved.plane !== P.id) { P = PLANES[saved.plane]; scene.remove(me.group); me = buildPlane(P); scene.add(me.group); } makeCockpit(); start(false, saved); window.__sim = sim; requestAnimationFrame(frame); };
if (hot && hot.ready) hot.ready(d => boot(d || {})); else boot((hot && hot.data) || {});

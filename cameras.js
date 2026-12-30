// Every camera in the game. The list follows a mobile flight sim (cockpit, chase, cameras fixed
// to the plane, tower and spotter, free and drone), plus a few of our own (fly-by, wheels, engine, movie).
import * as THREE from 'https://cdnjs.cloudflare.com/ajax/libs/three.js/0.160.0/three.module.min.js';
import { AIRPORTS } from './world.js';
import { SEATS } from './seats.js';
import { neck } from './feel.js';

const DEG = Math.PI / 180, clamp = (x, a, b) => (x < a ? a : x > b ? b : x);
export const GROUPS = [
  ['Cockpit', ['captain', 'first', 'third', 'fourth', 'instr', 'levers', 'hud']],
  ['Outside', ['chase', 'locked', 'side', 'scenic', 'scenictop', 'circle']],
  ['On the plane', ['tail', 'belly', 'lwing', 'rwing', 'tip', 'wheels', 'engine', 'front']],
  ['World', ['tower', 'spotter', 'flyby', 'topdown', 'overhead']],
  ['Free', ['free', 'drone']],
  ['Movie', ['movie']],
];
const CAMS = {
  // seat: which chair. zoom: starting zoom. yaw and pitch: where you look first
  captain: { name: 'Captain', seat: 0, pitch: -0.1 }, first: { name: 'First officer', seat: 1, pitch: -0.1 }, third: { name: 'Back seat', seat: 2, pitch: -0.1 }, fourth: { name: 'Back seat', seat: 3, pitch: -0.1 }, walk: { name: 'On foot', walk: 1 }, roam: { name: 'In the cockpit', seat: 0, roam: 1, pitch: -0.15 }, instr: { name: 'Instruments', seat: 0, view: 'instr' }, levers: { name: 'Levers', seat: 0, view: 'levers' }, hud: { name: 'HUD', inside: 1, hud: 1 },
  chase: { name: 'Chase', orbit: 1 },
  // az: degrees round from straight behind. el: height angle. d: distance. spin: degrees a second
  locked: { name: 'Locked', orbit: 1, rigid: 1, az: 0, el: 17, d: 1 }, side: { name: 'Side', orbit: 1, az: 90, el: 7, d: 0.95 }, scenic: { name: 'Scenic', orbit: 1, az: 138, el: 11, d: 0.9 },
  scenictop: { name: 'Scenic top', orbit: 1, az: 52, el: 44, d: 1 }, circle: { name: 'Circling', orbit: 1, az: 20, el: 14, d: 1.05, spin: 9 },
  tail: { name: 'Tail', mount: 1 }, belly: { name: 'Belly', mount: 1 }, lwing: { name: 'Left wing', mount: 1 }, rwing: { name: 'Right wing', mount: 1 }, tip: { name: 'Wing tip', mount: 1 }, wheels: { name: 'Wheels', mount: 1 }, engine: { name: 'Engine', mount: 1 }, front: { name: 'Front', mount: 1 },
  tower: { name: 'Tower', world: 1 }, spotter: { name: 'Spotter', world: 1 }, flyby: { name: 'Fly-by', world: 1 }, topdown: { name: 'Top down', down: 1.7, noseUp: 1 }, overhead: { name: 'Overhead', down: 9 },
  free: { name: 'Free', free: 1 }, drone: { name: 'Drone', free: 1 }, movie: { name: 'Movie' },
};
// Cameras bolted to each plane: right, up, back from its balance point in metres, then which way
// they point (degrees right of straight ahead, degrees up). Placed from the measured models.
const MOUNT = {
  c172: { tail: [0, 1.75, 4.2, 0, -9], belly: [0, -0.84, 3.7, 0, 3], lwing: [-0.95, 0.12, 2.3, -44, 9], rwing: [0.85, 0.75, -1.9, 132, 0], tip: [-5.7, 1.7, 1.7, 62, -14], wheels: [-2.7, -0.5, -2.3, 151, -7], engine: [1.9, 0.55, -3.9, -133, -11], front: [0.9, 0.95, -4.2, -166, -10] },
  su35: { tail: [0, 3.3, 7.2, 0, -12], belly: [0, -1.75, 7.6, 0, 0], lwing: [-1.3, 2.05, 2.8, -46, -17], rwing: [1.5, 2.2, -4.0, 130, -16], tip: [-7.6, 1.3, 4.6, 56, -9], wheels: [0, -1.75, -4.0, 180, 0], engine: [4.8, 1.8, 17.2, -25, -8], front: [1.7, 2.1, -13.6, -164, -8] },
  mig29: { tail: [0, 2.7, 4.2, 0, -12], belly: [0, -1.35, 5.4, 0, 0], lwing: [-1.2, 1.75, 2.6, -46, -17], rwing: [1.3, 1.9, -2.6, 130, -16], tip: [-6.0, 1.2, 3.4, 56, -9], wheels: [0, -1.25, -2.4, 180, 0], engine: [3.8, 1.5, 13.6, -25, -8], front: [1.5, 1.7, -10.9, -164, -8] },
  f16: { tail: [0, 3.2, 3.1, 0, -13], belly: [0, -1.2, 5.0, 0, 1], lwing: [-1.4, 1.7, 4.4, -38, -15], rwing: [1.05, 1.75, -3.0, 130, -16], tip: [-5.1, 1.1, 2.7, 56, -9], wheels: [0, -1.1, -2.7, 180, 0], engine: [3.2, 1.4, 12.5, -25, -9], front: [1.3, 1.5, -8.9, -164, -8] },
  f22: { tail: [0, 3.0, 4.6, 0, -12], belly: [0, -1.25, 6.6, 0, 0], lwing: [-1.3, 1.75, 1.9, -46, -17], rwing: [1.4, 1.9, -3.6, 128, -16], tip: [-7.1, 1.2, 4.2, 56, -9], wheels: [0, -1.4, -3.6, 180, 0], engine: [4.2, 1.6, 15.5, -24, -8], front: [1.4, 1.8, -11.4, -165, -8] },
  f35: { tail: [0, 2.35, 4.7, 0, -11], belly: [0, -1.45, 4.9, 0, 0], lwing: [-1.15, 1.75, 2.2, -44, -17], rwing: [1.25, 1.95, -4.0, 128, -16], tip: [-5.6, 1.3, 3.1, 56, -9], wheels: [0, -1.45, -3.8, 180, 0], engine: [3.6, 1.5, 13, -25, -9], front: [1.4, 1.6, -10.6, -164, -7] },
  b789: { tail: [0, 10.6, 25.6, 0, -12], belly: [0, -3.0, 17.5, 0, -2], lwing: [-3.4, 1.5, 11, -48, -7], rwing: [3.4, 1.6, -13, 136, -8], tip: [-28.6, 4.0, 13.4, 60, -7], wheels: [0, -3.8, -8.5, 180, -1], engine: [-4.4, 0.2, -18.5, -152, -8], front: [7, 3.2, -39, -154, -7] },
  a225: { tail: [0, 13.5, 36, 0, -10], belly: [0, -5.1, 19, 0, 2], lwing: [-4.2, 7.2, 13, -50, -10], rwing: [4.4, 7.4, -9, 128, -11], tip: [-42.6, 2.6, 17.2, 58, -4], wheels: [0, -4.6, -13, 180, 1], engine: [-6.2, 1.2, -19, -132, -6], front: [10, 4.6, -52, -154, -7] },
  conc: { tail: [0, 9.3, 21.0, 0, -11], belly: [0, -2.0, 13.5, 0, -1], lwing: [-2.0, 2.4, 9.5, -44, -9], rwing: [2.2, 2.7, -12.5, 142, -11], tip: [-14.2, 1.6, 14.4, 56, -7], wheels: [0, -2.6, -9.5, 180, 0], engine: [-9.6, 0.7, -5.5, -158, -7], front: [4.2, 2.6, -38.5, -160, -5] },
  sr71: { tail: [0, 4.6, 8.6, 0, -13], belly: [0, -1.75, 9.5, 0, 1], lwing: [-1.5, 2.1, 5.5, -40, -13], rwing: [2.2, 2.6, -6.5, 138, -14], tip: [-9.6, 1.3, 7.6, 58, -8], wheels: [0, -1.6, -6.2, 180, 0], engine: [-6.6, 1.0, -7.5, -160, -7], front: [2.6, 1.7, -23.5, -166, -5] },
  b2: { tail: [0, 4.6, 10.5, 0, -14], belly: [0, -2.6, 6.5, 0, -4], lwing: [-2.9, 2.5, 1.5, -58, -10], rwing: [3.2, 2.7, -3.5, 118, -12], tip: [-25.5, 1.6, 6.2, 66, -6], wheels: [0, -2.4, -4, 180, 0], engine: [-9.5, 2.4, -9, -140, -10], front: [5.5, 3.6, -17, -152, -10] },
  a359: { tail: [0, 10.4, 27.6, 0, -11], belly: [0, -3.2, 19.5, 0, -2], lwing: [-3.5, 1.4, 12, -48, -6], rwing: [3.5, 1.4, -14.5, 136, -7], tip: [-31.2, 4.7, 14.6, 60, -7], wheels: [0, -4.0, -9, 180, -2], engine: [-4.6, 0, -20, -152, -9], front: [7, 3.2, -42, -154, -7] },
  b77w: { tail: [0, 10.8, 31, 0, -11], belly: [0, -3.6, 22.5, 0, -3], lwing: [-3.6, 1.3, 13.5, -48, -6], rwing: [3.6, 1.3, -15.5, 136, -7], tip: [-30.4, 4.2, 15, 58, -7], wheels: [0, -4.3, -9.5, 180, -2], engine: [-4.4, 0, -21, -152, -9], front: [7, 3.2, -45, -154, -7] },
  a388: { tail: [0, 14.2, 30.2, 0, -13], belly: [0, -4.4, 21, 0, -3], lwing: [-4.2, 3.0, 16.5, -48, -9], rwing: [4.2, 3.0, -15, 134, -10], tip: [-38.6, 4.4, 21, 56, -7], wheels: [0, -5.4, -10, 180, -2], engine: [-7.5, 0.3, -21, -146, -8], front: [8, 4.6, -43, -154, -8] },
};
const TOWERS = [{ across: 452, along: -190, h: 58 }, { across: 104, along: -330, h: 16 }];      // beside the runway, metres

export function makeCameras({ camera, look, s, env, plane, camDist, rot, crowd = () => false, feel = null }) {
  const nk = [0, 0, 0];
  let id = 'chase', cur = 'chase', fresh = true, zoom = 1, t = 0;
  const camDir = new THREE.Vector3(0, 0, -1), off = new THREE.Vector3(), want = new THREE.Vector3(), aim = new THREE.Vector3(), dir = new THREE.Vector3(), flat = new THREE.Vector3(), up = new THREE.Vector3(), v = new THREE.Vector3(), Y = new THREE.Vector3(0, 1, 0), X = new THREE.Vector3(1, 0, 0);
  const qp = new THREE.Quaternion(), q2 = new THREE.Quaternion(), e = new THREE.Euler(0, 0, 0, 'YXZ'), P = plane;
  const spot = new THREE.Vector3(); let spotSet = false, fov = 62, spotT = 0;
  const fly = { p: new THREE.Vector3(), v: new THREE.Vector3(), yaw: 0, pitch: 0 }, pad = { lx: 0, ly: 0, rx: 0, ry: 0 };
  const seatsOf = () => SEATS[P().id] || SEATS.c172, has = k => { const c = CAMS[k]; if (!c || !c.seat) return true; const q = seatsOf()[c.seat]; return !!q && (!q.tight || crowd()); }, nameOf = k => (CAMS[k].seat !== undefined && !CAMS[k].view ? seatsOf()[CAMS[k].seat].name : CAMS[k].name); let onFoot = null;
  const all = () => GROUPS.flatMap(g => g[1]).filter(has);
  const C = () => CAMS[cur];
  function use(k) {               // switch the picture to camera k
    const c = CAMS[k]; if (c.free && !CAMS[cur].free) { fly.p.copy(camera.position); e.setFromQuaternion(camera.quaternion); fly.yaw = e.y; fly.pitch = e.x; fly.v.set(0, 0, 0); }
    cur = k; fresh = true; spotSet = false; t = 0; look.yaw = 0; look.pitch = c.pitch || 0; look.zoom = zoom = 1;
    if (k === 'drone') { const L = P().length, W = P().span; fly.p.set(-W * 0.55, L * 0.22 + 1, L * 0.55); fly.yaw = -0.62; fly.pitch = -0.2; }
  }
  function set(k) { if (!CAMS[k] || !has(k)) return; id = k; if (k === 'movie') { film.left = 0; film.seen = []; } else use(k); }
  const setFov = f => { fov = f; if (Math.abs(camera.fov - f) > 0.01) { camera.fov = f; camera.updateProjectionMatrix(); } };
  const zoomed = (f, z) => 2 * Math.atan(Math.tan(f * DEG / 2) / z) / DEG;
  const ground = (x, z) => Math.max(0, env.height(x, z));
  // how far the camera is from the skin of the plane: body, wing and tail as simple shapes
  const lc = new THREE.Vector3(), lq = new THREE.Quaternion(), box = (x, y, z) => Math.hypot(Math.max(x, 0), Math.max(y, 0), Math.max(z, 0));
  function gap(p) {
    lc.set(camera.position.x - s.p[0], camera.position.y - s.p[1], camera.position.z - s.p[2]).applyQuaternion(lq.set(s.q[0], s.q[1], s.q[2], s.q[3]).invert()); const L = p.length / 2, R = p.kind === 'airliner' ? 4 : p.kind === 'prop' ? 0.9 : 1.5, x = Math.abs(lc.x), z = lc.z;
    return Math.min(Math.hypot(Math.max(0, Math.hypot(lc.x, lc.y) - R), Math.max(0, Math.abs(z) - L)), box(x - p.span / 2, Math.abs(lc.y) - p.span * 0.05 - 0.4, Math.abs(z) - L * 0.5), box(x - p.span * 0.22, Math.abs(lc.y - L * 0.2) - L * 0.3, Math.abs(z - L * 0.8) - L * 0.32));
  }
  function nearest() { let b = 0, bd = 1e9; AIRPORTS.forEach((a, i) => { const d = Math.hypot(s.p[0] - a.x, s.p[2] - a.z); if (d < bd) { bd = d; b = i; } }); return [b, bd]; }
  const at = (a, across, along) => [a.x + a.dx * along - a.dz * across, a.z + a.dz * along + a.dx * across];       // runway-relative to map

  // ---- the movie camera: cuts between the best angles by itself ----
  const film = { left: 0, seen: [] };
  function cut() {
    const [, far] = nearest(), agl = s.p[1] - env.height(s.p[0], s.p[2]), sp = Math.hypot(...s.v), list = ['scenic', 'side', 'tail', 'lwing', 'rwing', 'tip', 'engine', 'scenictop', 'circle', 'front'];
    if (sp > 25) list.push('flyby', 'flyby', 'flyby'); if (s.gear > 0.9 && agl < 400) list.push('wheels', 'belly', 'wheels'); if (far < 5000) list.push('tower', 'spotter');
    const pool = list.filter(k => !film.seen.includes(k)), k = pool[Math.floor(Math.random() * pool.length)]; film.seen = [...film.seen, k].slice(-5); film.left = k === 'flyby' ? 9 : 6 + Math.random() * 3; use(k);
  }

  // ---- outside, following the plane ----
  function orbit(c, dt) {
    const p = P(), sp = Math.hypot(s.v[0], s.v[1], s.v[2]), f = rot(s.q, [0, 0, -1]), D = camDist() / zoom, near = 1 - Math.exp(-dt * 9);
    if (c.rigid) {
      const az = -(c.az * DEG + look.yaw), el = clamp(c.el * DEG - look.pitch * 0.9, -1.2, 1.45), E = D * c.d;
      want.set(Math.sin(az) * Math.cos(el), Math.sin(el), Math.cos(az) * Math.cos(el)).multiplyScalar(E); if (fresh) off.copy(want); else off.lerp(want, near);
      v.copy(off).applyQuaternion(qp); up.copy(Y).applyQuaternion(qp); const lift = ground(s.p[0] + v.x, s.p[2] + v.z) + 1.5 - s.p[1]; if (v.y < lift) v.y = lift;
      camera.position.set(s.p[0] + v.x, s.p[1] + v.y, s.p[2] + v.z); aim.set(0, p.length * 0.05, 0).applyQuaternion(qp); aim.x += s.p[0]; aim.y += s.p[1]; aim.z += s.p[2];
      camera.up.copy(up); camera.lookAt(aim); camera.up.copy(Y); return;
    }
    // follow where the plane is going; the horizon stays level so you can read the bank
    if (sp > 18) dir.set(s.v[0], s.v[1], s.v[2]).divideScalar(sp).lerp(v.set(f[0], f[1], f[2]), 0.35); else dir.set(f[0], f[1], f[2]);
    dir.y = clamp(dir.y, -0.8, 0.8); dir.normalize(); camDir.lerp(dir, 1 - Math.exp(-dt * 3.5)).normalize();
    const E = D * (1 + 0.16 * clamp((sp - 60) / 240, 0, 1));
    if (cur === 'chase') {
      dir.copy(camDir).applyAxisAngle(Y, -look.yaw); const h = clamp(0.32 + look.pitch * -0.9, -0.2, 1.4);      // dragging swings the camera around the plane
      want.set(-dir.x * E, -dir.y * E + E * h, -dir.z * E); aim.set(s.p[0] + dir.x * D * 1.3, s.p[1] + dir.y * D * 1.3 + D * 0.19, s.p[2] + dir.z * D * 1.3);
      // while you look around, the view settles on the plane itself: little by little, never in one jump
      { const m = clamp(Math.hypot(look.yaw, look.pitch) / 0.6, 0, 1), k = m * m * (3 - 2 * m); aim.lerp(v.set(s.p[0], s.p[1], s.p[2]), k); }
    } else {
      flat.set(camDir.x, 0, camDir.z).normalize().applyAxisAngle(Y, -(c.az * DEG + (c.spin || 0) * DEG * t + look.yaw)); const el = clamp(c.el * DEG - look.pitch * 0.9, -0.3, 1.5);
      want.set(-flat.x * Math.cos(el), Math.sin(el), -flat.z * Math.cos(el)).multiplyScalar(E * c.d); aim.set(s.p[0], s.p[1] + p.length * 0.03, s.p[2]);
    }
    // the camera hangs on the plane itself; only its angle and distance ease in, so speed cannot shake it
    want.y = Math.max(want.y, ground(s.p[0] + want.x, s.p[2] + want.z) + 1.5 - s.p[1]);
    if (fresh) off.copy(want); else off.lerp(want, near);
    camera.position.set(s.p[0] + off.x, s.p[1] + off.y, s.p[2] + off.z); camera.up.copy(Y); camera.lookAt(aim);
  }

  // ---- standing still in the world, turning and zooming to follow the plane ----
  function standing(dt) {
    const p = P(), sp = Math.hypot(...s.v), size = Math.max(p.span, p.length), [ai, far] = nearest(), a = AIRPORTS[ai]; spotT += dt;
    const ahead = (secs, side, h) => { const L = Math.max(40, sp * secs), hx = sp > 5 ? s.v[0] / sp : rot(s.q, [0, 0, -1])[0], hz = sp > 5 ? s.v[2] / sp : rot(s.q, [0, 0, -1])[2], hy = sp > 5 ? s.v[1] / sp : 0; spot.set(s.p[0] + hx * L - hz * side, 0, s.p[2] + hz * L + hx * side); const g = ground(spot.x, spot.z); spot.y = h === null ? g + 2 : Math.max(g + 3, s.p[1] + hy * L + h); spotSet = true; spotT = 0; };
    v.set(s.p[0], s.p[1], s.p[2]);
    if (cur === 'tower') { const T = a.real ? { across: Math.max(260, a.wid * 5), along: 0, h: 42 } : TOWERS[ai], [x, z] = at(a, T.across, T.along); spot.set(x, a.elev + T.h, z); }
    else if (cur === 'spotter' && far < 6500) { const along = (s.p[0] - a.x) * a.dx + (s.p[2] - a.z) * a.dz, end = Math.abs(along) < a.len * 0.12 && spotSet === ai + 1 ? null : Math.sign(along) || 1; if (end !== null || spotSet !== ai + 1) { const [x, z] = at(a, -(a.wid / 2 + 45), (end || 1) * (a.len / 2 - Math.min(450, a.len * 0.25))); spot.set(x, ground(x, z) + 2, z); } spotSet = ai + 1; }
    else if (cur === 'spotter') { const d = spot.distanceTo(v), past = (v.x - spot.x) * s.v[0] + (v.z - spot.z) * s.v[2] > 0; if (spotSet !== true || (past && d > Math.max(1200, sp * 9))) ahead(12, 260, null); }
    else { const d = spot.distanceTo(v), past = (v.x - spot.x) * s.v[0] + (v.y - spot.y) * s.v[1] + (v.z - spot.z) * s.v[2] > 0; if (!spotSet || (past && d > Math.max(size * 3, sp * 3.6)) || d > Math.max(400, sp * 9)) { const side = (Math.random() < 0.5 ? -1 : 1) * (size * 0.75 + 7 + Math.random() * size * 0.5); ahead(3.4, side, (Math.random() - 0.35) * size * 0.45); fresh = true; } }
    camera.position.copy(spot); camera.up.copy(Y); camera.lookAt(v); if (look.yaw || look.pitch) { camera.rotateOnWorldAxis(Y, -look.yaw); camera.rotateX(look.pitch); }
    const target = clamp(2 * Math.atan(size * (cur === 'flyby' ? 1.5 : 1.15) / spot.distanceTo(v)) / DEG, cur === 'flyby' ? 24 : 1.6, 62); auto = fresh ? target : auto + (target - auto) * (1 - Math.exp(-dt * 3)); setFov(zoomed(auto, zoom));
  }
  let auto = 62;

  // ---- free and drone: you move them ----
  function flying(dt) {
    const drone = cur === 'drone', k = 1 - Math.exp(-dt * 6); fly.yaw -= pad.rx * dt * 1.5 / Math.sqrt(zoom); fly.pitch = clamp(fly.pitch - pad.ry * dt * 1.2 / Math.sqrt(zoom), -1.54, 1.54);
    e.set(clamp(fly.pitch + look.pitch, -1.54, 1.54), fly.yaw - look.yaw, 0); q2.setFromEuler(e);
    const agl = fly.p.y - ground(fly.p.x, fly.p.z), speed = drone ? 3 + camDist() * 0.4 : 14 * clamp(1 + agl / 18, 1, 22); want.set(pad.lx, 0, pad.ly).multiplyScalar(speed).applyQuaternion(q2); fly.v.lerp(want, k); fly.p.addScaledVector(fly.v, dt);
    if (drone) { const lim = camDist() * 6; if (fly.p.length() > lim) fly.p.setLength(lim); camera.position.copy(fly.p).applyQuaternion(qp); camera.position.x += s.p[0]; camera.position.y += s.p[1]; camera.position.z += s.p[2]; camera.quaternion.copy(qp).multiply(q2); camera.position.y = Math.max(camera.position.y, ground(camera.position.x, camera.position.z) + 0.6); }
    else { fly.p.y = Math.max(fly.p.y, ground(fly.p.x, fly.p.z) + 0.8); camera.position.copy(fly.p); camera.quaternion.copy(q2); }
  }

  function update(dt) {
    if (id === 'movie') { film.left -= dt; if (film.left <= 0) cut(); }
    t += dt; qp.set(s.q[0], s.q[1], s.q[2], s.q[3]); zoom += (look.zoom - zoom) * (1 - Math.exp(-dt * 14)); const c = C(), p = P(); let near = null;
    if (c.orbit) { orbit(c, dt); setFov(62); }
    else if (c.world) standing(dt);
    else if (c.walk) { near = onFoot(dt); setFov(zoomed(66, zoom)); }
    else if (c.free) { flying(dt); setFov(zoomed(62, zoom)); }
    else if (c.down) {
      const h = (c.noseUp ? camDist() * c.down : Math.max(500, camDist() * c.down)) / zoom, f = rot(s.q, [0, 0, -1]); if (Math.hypot(f[0], f[2]) > 0.2) { dir.set(f[0], 0, f[2]).normalize(); if (fresh) camDir.copy(dir); else camDir.lerp(dir, 1 - Math.exp(-dt * 6)); }
      camera.position.set(s.p[0], s.p[1] + h, s.p[2]); if (c.noseUp) camera.up.set(camDir.x, 0, camDir.z).normalize(); else camera.up.set(0, 0, -1); camera.up.applyAxisAngle(Y, look.yaw); camera.lookAt(v.set(s.p[0], s.p[1], s.p[2])); camera.up.copy(Y); setFov(50);
    } else if (c.mount) {
      const m = (MOUNT[p.id] || MOUNT.c172)[cur]; camera.position.set(m[0], m[1], m[2]).applyQuaternion(qp); camera.position.x += s.p[0]; camera.position.y += s.p[1]; camera.position.z += s.p[2];
      e.set(clamp(m[4] * DEG + look.pitch, -1.5, 1.5), -m[3] * DEG - look.yaw, 0); camera.quaternion.copy(qp).multiply(q2.setFromEuler(e)); setFov(zoomed(62, zoom));
    } else {                      // in a seat, or the head-up display
      // the head: the seat's eye point, turned on its neck, plus what the plane's movement does to it. The cockpit is drawn from this very same spot
      const sa = seatsOf()[api.seat].at, sw = api.sway, h = api.head, on = feel && !c.hud, up = c.roam && p.kind === 'airliner' && !p.mil; if (up || c.hud) nk[0] = nk[1] = nk[2] = 0; else neck(-look.yaw, look.pitch, nk); for (let i = 0; i < 3; i++) h.at[i] = sa[i] + sw[i] + nk[i] + (on ? feel.x[i] * (up ? 0.5 : 1) : 0);
      const eye = rot(s.q, [p.eye[0] + h.at[0], p.eye[1] + h.at[1], p.eye[2] + h.at[2]]); camera.position.set(s.p[0] + eye[0], s.p[1] + eye[1], s.p[2] + eye[2]);
      e.set(look.pitch + (on ? feel.nod[0] : 0), -look.yaw, on ? feel.nod[2] : 0); h.q.setFromEuler(e); camera.quaternion.copy(qp).multiply(q2.setFromEuler(e)); setFov(zoomed(62, zoom)); near = 0.2;
    }
    // start drawing a little further from the eye when nothing is close: far hills and shores then stop flickering
    if (near === null) near = clamp(Math.min(gap(p) * 0.45, (camera.position.y - env.height(camera.position.x, camera.position.z)) * 0.8), 0.12, 9);
    if (Math.abs(near / camera.near - 1) > 0.15 || (c.walk && camera.near !== near)) { camera.near = near; camera.updateProjectionMatrix(); }
    fresh = false;
  }

  const api = {
    head: { at: [0, 0, 0], q: new THREE.Quaternion() }, sway: [0, 0, 0], leanSeat: 0,      // how far the head is from the seat's eye point; which seat you lean from
    shift(move) { for (const v of [spot, ...(cur === 'drone' ? [] : [fly.p]), camera.position]) { const [x, z] = move(v.x, v.z); v.x = x; v.z = z; } },      // the middle of the real map has moved
    CAMS, set, update, pad, all, film,
    next(d = 1) { const a = all(), i = a.indexOf(id); set(a[(i + d + a.length) % a.length]); },
    peek(d = 1) { const a = all(); return nameOf(a[(a.indexOf(id) + d + a.length) % a.length]); },
    // after a restart: point the same way as the plane and jump there at once
    reset() { const f = rot(s.q, [0, 0, -1]); camDir.set(f[0], 0, f[2]).normalize(); fresh = true; spotSet = false; if (!has(id)) set('captain'); if (cur === 'free') { fly.p.set(s.p[0] - f[0] * camDist(), s.p[1] + camDist() * 0.3, s.p[2] - f[2] * camDist()); fly.yaw = Math.atan2(-f[0], -f[2]); fly.pitch = -0.18; } },
    get id() { return id; }, get shown() { return cur; }, get name() { return nameOf(id); }, nameOf, walker(fn) { onFoot = fn; }, get walk() { return !!C().walk; }, get fresh() { return fresh; }, get zoom() { return zoom; }, get fov() { return fov; },
    again() { fresh = true; }, get panel() { return C().seat !== undefined; }, get seat() { return C().roam ? api.leanSeat : C().seat || 0; }, get part() { return C().view; }, get mounted() { return !!C().mount || !!C().free; }, get inside() { return C().seat !== undefined || !!C().inside; }, get hud() { return !!C().hud; }, get roam() { return !!C().roam; }, get moves() { return !!C().free || !!C().walk || !!C().roam; },
  };
  return api;
}

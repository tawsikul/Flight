// The cockpit: what you see from the pilot's seat, and the levers you can grab.
// It is drawn on top of the outside world as its own small scene, with the
// pilot's eye at 0,0,0 looking along -Z. Every lever reads and writes the same
// settings as the buttons outside, so the two always agree.
import * as THREE from 'https://cdnjs.cloudflare.com/ajax/libs/three.js/0.160.0/three.module.min.js';

const DEG = Math.PI / 180;
const box = (w, h, d, mat, x, y, z) => { const m = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), mat); m.position.set(x, y, z); return m; };
function sign(text, w, h, x, y, z, flat) {           // a small printed label
  const c = document.createElement('canvas'); c.width = 256; c.height = 64; const g = c.getContext('2d');
  g.fillStyle = '#e8eaec'; g.font = '700 34px sans-serif'; g.textAlign = 'center'; g.textBaseline = 'middle'; g.fillText(text, 128, 34);
  const t = new THREE.CanvasTexture(c), m = new THREE.Mesh(new THREE.PlaneGeometry(w, h), new THREE.MeshBasicMaterial({ map: t, transparent: true }));
  m.position.set(x, y, z); if (flat) m.rotation.x = -Math.PI / 2; return m;
}

// controls: [{ id, label, get() -> 0..1, set(v), steps (0 = smooth) }] in this order:
// power, spoilers, flaps, brakes, trim, gear. Returns the scene and what the game needs.
export function buildCockpit(controls, open) {
  const scene = new THREE.Scene(), camera = new THREE.PerspectiveCamera(68, 1, 0.05, 30);
  camera.rotation.order = 'YXZ';
  scene.add(new THREE.HemisphereLight(0xdfe8f5, 0x30343a, 1.1)); const sun = new THREE.DirectionalLight(0xffffff, 0.7); sun.position.set(0.3, 1, 0.5); scene.add(sun);
  const M = c => new THREE.MeshLambertMaterial({ color: c }), shell = M(0x3a3f46), panel = M(0x24282d), black = M(0x121416), slotM = M(0x0c0d0f);

  scene.add(box(1.7, 0.44, 0.06, panel, 0.25, -0.44, -0.78), box(1.75, 0.04, 0.36, black, 0.25, -0.21, -0.66));       // panel, glare shield
  scene.add(box(0.4, 0.34, 0.86, shell, 0.45, -0.72, -0.34));                                                         // pedestal between the seats
  scene.add(box(0.5, 0.5, 0.5, shell, -0.72, -0.62, -0.25), box(0.06, 0.4, 1.4, shell, -0.62, -0.42, -0.1));          // left side wall
  scene.add(box(4, 0.05, 4, black, 0.25, -0.92, 0), box(0.06, 0.4, 1.4, shell, 1.12, -0.42, -0.1), box(0.5, 0.5, 0.5, shell, 1.22, -0.62, -0.25));   // floor, right side wall
  if (!open) {
    scene.add(box(2.4, 0.05, 1.6, shell, 0.25, 0.62, -0.1));                                                           // roof
    for (const x of [-0.6, 0.25, 1.1]) { const p = box(0.045, 0.9, 0.05, shell, x, 0.2, -0.72); p.rotation.x = 0.28; scene.add(p); }
  }
  // two screens: flying instruments in front, aircraft status beside them
  const screens = ['pfd', 'sys'].map((n, i) => {
    const c = document.createElement('canvas'); c.width = 320; c.height = 256;
    const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace;
    const m = new THREE.Mesh(new THREE.PlaneGeometry(0.32, 0.256), new THREE.MeshBasicMaterial({ map: t })); m.position.set(i * 0.37, -0.42, -0.745); scene.add(m);
    return { g: c.getContext('2d'), t };
  });

  // levers: each slides between two points a and b
  const TOP = -0.545, place = { thr: [[0.45, TOP, -0.38], [0.45, TOP, -0.66]], spoil: [[0.33, TOP, -0.62], [0.33, TOP, -0.4]], flaps: [[0.57, TOP, -0.64], [0.57, TOP, -0.38]], brake: [[0.36, TOP, -0.26], [0.36, TOP, -0.14]], trim: [[0.56, TOP, -0.12], [0.56, TOP, -0.3]], gear: [[0.64, -0.36, -0.745], [0.64, -0.52, -0.745]] };
  const colour = { thr: 0xd9dde2, spoil: 0x9aa3ad, flaps: 0xf4f4f4, brake: 0xd23b2e, trim: 0x70777f, gear: 0xe9e9e9 };
  const levers = controls.map(c => {
    const [a, b] = place[c.id].map(p => new THREE.Vector3(...p)), up = c.id !== 'gear', len = a.distanceTo(b);
    const slot = up ? box(0.03, 0.006, len + 0.04, slotM, (a.x + b.x) / 2, TOP + 0.002, (a.z + b.z) / 2) : box(0.03, len + 0.04, 0.006, slotM, a.x, (a.y + b.y) / 2, a.z + 0.004);
    const handle = new THREE.Group(), knob = M(colour[c.id]);
    if (up) handle.add(box(0.02, 0.1, 0.02, black, 0, 0.05, 0), c.id === 'thr' ? box(0.13, 0.045, 0.05, knob, 0, 0.115, 0) : box(0.075, 0.04, 0.055, knob, 0, 0.115, 0));
    else { handle.add(box(0.014, 0.014, 0.07, black, 0, 0, 0.035)); const w = new THREE.Mesh(new THREE.CylinderGeometry(0.04, 0.04, 0.03, 14), knob); w.rotation.z = Math.PI / 2; w.position.z = 0.08; handle.add(w); }
    const L = { c, a, b, handle, up, plane: new THREE.Plane().setFromNormalAndCoplanarPoint(up ? new THREE.Vector3(0, 1, 0) : new THREE.Vector3(0, 0, 1), new THREE.Vector3(a.x, up ? TOP + 0.09 : a.y, up ? a.z : a.z + 0.08)) };
    scene.add(slot, handle, up ? sign(c.label, 0.13, 0.033, (a.x + b.x) / 2, TOP + 0.003, Math.max(a.z, b.z) + 0.055, true) : sign(c.label, 0.13, 0.033, a.x, a.y + 0.06, a.z + 0.004, false));
    return L;
  });

  const ray = new THREE.Raycaster(), v2 = new THREE.Vector2(), pt = new THREE.Vector3();
  // where on the screen the top of a lever is when it sits at t (0..1) along its slot
  const px = (L, t) => { pt.lerpVectors(L.a, L.b, t); if (L.up) pt.y += 0.09; else pt.z += 0.08; pt.project(camera); return [(pt.x + 1) / 2 * innerWidth, (1 - pt.y) / 2 * innerHeight, pt.z]; };
  const aim = (x, y) => { v2.set(x / innerWidth * 2 - 1, 1 - y / innerHeight * 2); camera.updateMatrixWorld(); ray.setFromCamera(v2, camera); };
  return {
    scene, camera, screens,
    look(yaw, pitch) { camera.rotation.set(pitch, yaw, 0); },
    resize(aspect) { camera.aspect = aspect; camera.fov = aspect < 1.5 ? 78 : 68; camera.updateProjectionMatrix(); },
    // which lever is under this point of the screen, if any
    pick(x, y) {       // the lever whose slot passes closest to the finger, if it is close enough
      camera.updateMatrixWorld(); let best = null, bd = Math.max(44, innerHeight * 0.06);
      for (const L of levers) {
        const [ax, ay] = px(L, 0), [bx, by] = px(L, 1), dx = bx - ax, dy = by - ay, t = THREE.MathUtils.clamp(((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy || 1), 0, 1), d = Math.hypot(x - ax - t * dx, y - ay - t * dy);
        if (d < bd && px(L, 0.5)[2] < 1) { bd = d; best = L; }
      }
      return best;
    },
    // where along its slot (0..1) the finger is pointing
    along(L, x, y) { aim(x, y); if (!ray.ray.intersectPlane(L.plane, pt)) return null; const ab = L.b.clone().sub(L.a); return THREE.MathUtils.clamp(pt.sub(L.a).dot(ab) / ab.lengthSq(), 0, 1); },
    where(id, t) { camera.updateMatrixWorld(); return px(levers.find(l => l.c.id === id), t); },     // used by the tests
    handleAt(id) { const L = levers.find(l => l.c.id === id); return L.handle.position.clone().sub(L.a).length() / L.a.distanceTo(L.b); },
    // move every handle to match the real settings
    sync() { for (const L of levers) L.handle.position.lerpVectors(L.a, L.b, L.c.get()); },
  };
}

// Draw the two cockpit screens. d: speed kt, alt ft, vs ft/min, heading, pitch, bank, and status lines.
export function drawScreens(screens, d) {
  const [{ g, t }, sys] = screens, W = 320, H = 256;
  g.save(); g.fillStyle = '#000'; g.fillRect(0, 0, W, H);
  g.translate(W / 2, H / 2); g.rotate(-d.bank * DEG); g.translate(0, d.pitch * 4);
  g.fillStyle = '#2f7fd0'; g.fillRect(-400, -800, 800, 800); g.fillStyle = '#8a5a2b'; g.fillRect(-400, 0, 800, 800);
  g.strokeStyle = g.fillStyle = '#fff'; g.lineWidth = 2; g.font = '600 13px sans-serif'; g.textAlign = 'center';
  g.beginPath(); g.moveTo(-400, 0); g.lineTo(400, 0);
  for (let p = -30; p <= 30; p += 10) if (p) { g.moveTo(-28, -p * 4); g.lineTo(28, -p * 4); g.fillText(Math.abs(p), 44, -p * 4 + 5); }
  g.stroke(); g.restore();
  g.fillStyle = '#ffd400'; g.fillRect(W / 2 - 60, H / 2 - 2, 40, 4); g.fillRect(W / 2 + 20, H / 2 - 2, 40, 4); g.fillRect(W / 2 - 3, H / 2 - 3, 6, 6);
  g.fillStyle = 'rgba(0,0,0,.6)'; g.fillRect(0, 0, 76, H); g.fillRect(W - 86, 0, 86, H); g.fillRect(76, H - 34, W - 162, 34);
  g.fillStyle = '#fff'; g.textAlign = 'center'; g.font = '600 13px sans-serif'; g.fillText('SPEED', 38, 22); g.fillText('HEIGHT', W - 43, 22); g.fillText('CLIMB', W - 43, H - 50);
  g.font = '700 30px sans-serif'; g.fillText(d.speed, 38, H / 2 + 10); g.font = '700 24px sans-serif'; g.fillText(d.alt, W - 43, H / 2 + 8);
  g.font = '700 17px sans-serif'; g.fillText(d.vs, W - 43, H - 28); g.font = '700 22px sans-serif'; g.fillText(d.heading + '°', W / 2 - 5, H - 9);
  t.needsUpdate = true;
  const s = sys.g; s.fillStyle = '#0b0f14'; s.fillRect(0, 0, W, H); s.textAlign = 'left';
  d.lines.forEach(([k, v, warn], i) => { s.font = '600 16px sans-serif'; s.fillStyle = '#8fa3b8'; s.fillText(k, 14, 34 + i * 38); s.font = '700 22px sans-serif'; s.fillStyle = warn ? '#ff9b3d' : '#7dff9a'; s.fillText(v, 140, 36 + i * 38); });
  sys.t.needsUpdate = true;
}

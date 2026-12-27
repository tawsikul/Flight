// The planes you see. Simple shapes for now, but each one is built to its real
// size from the figures in planes.js. Same axes as the flight model: forward -Z,
// up +Y, right +X, centre of gravity at 0,0,0, wheels touching down at y = -gearH.
import * as THREE from 'https://cdnjs.cloudflare.com/ajax/libs/three.js/0.160.0/three.module.min.js';

const DEG = Math.PI / 180;
// outline of a wing slice: [how far back along the chord, height] as fractions
const FOIL = [[0, 0], [0.06, 0.55], [0.28, 1], [0.62, 0.72], [1, 0.05], [0.62, -0.4], [0.28, -0.55], [0.06, -0.4]];

// Stretch a wing-shaped skin over a row of slices: x (along the span), y, z (front edge), chord, thick.
function loft(slices) {
  const M = FOIL.length, pos = [], idx = [];
  for (const s of slices) for (const [cz, cy] of FOIL) pos.push(s.x, s.y + cy * s.thick / 2, s.z + cz * s.chord);
  for (let i = 0; i < slices.length - 1; i++) for (let k = 0; k < M; k++) { const a = i * M + k, b = i * M + (k + 1) % M, c = a + M, d = b + M; idx.push(a, c, b, b, c, d); }
  for (const i of [0, slices.length - 1]) for (let k = 1; k < M - 1; k++) idx.push(i * M, i * M + k, i * M + k + 1);
  const g = new THREE.BufferGeometry();
  g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3)); g.setIndex(idx); g.computeVertexNormals(); return g;
}
// A swept, tapered wing of a given span and area, as three slices (tip, middle, tip).
function wing({ span, area, taper, sweep, y, dihedral = 0, thick = 0.12, zAt }) {
  const cr = 2 * area / (span * (1 + taper)), ct = cr * taper, tl = Math.tan(sweep * DEG) + 0.25 * (cr - ct) / (span / 2);
  const mac = 2 / 3 * cr * (1 + taper + taper * taper) / (1 + taper), ym = span / 6 * (1 + 2 * taper) / (1 + taper);
  const z0 = zAt - ym * tl - 0.25 * mac, tip = { x: span / 2, y: y + span / 2 * Math.tan(dihedral * DEG), z: z0 + span / 2 * tl, chord: ct, thick: ct * thick };
  return { geo: loft([{ ...tip, x: -tip.x }, { x: 0, y, z: z0, chord: cr, thick: cr * thick }, tip]), le: x => z0 + Math.abs(x) * tl, yAt: x => y + Math.abs(x) * Math.tan(dihedral * DEG), cr };
}
// A body: a profile spun around the long axis. prof = [fraction along the length, fraction of the radius]
function body(prof, L, radius, zNose, mat, sx = 1, sy = 1) {
  const g = new THREE.LatheGeometry(prof.map(([f, r]) => new THREE.Vector2(Math.max(r * radius, 0.001), zNose + f * L)), 20);
  g.rotateX(Math.PI / 2); g.scale(sx, sy, 1); g.computeVertexNormals(); return new THREE.Mesh(g, mat);
}
function strut(a, b, r, mat) {
  const A = new THREE.Vector3(...a), B = new THREE.Vector3(...b), m = new THREE.Mesh(new THREE.CylinderGeometry(r, r, A.distanceTo(B), 8), mat);
  m.position.copy(A).add(B).multiplyScalar(0.5); m.quaternion.setFromUnitVectors(new THREE.Vector3(0, 1, 0), B.clone().sub(A).normalize()); return m;
}
function wheels(group, at, r, n, mat) {       // n wheels side by side at a point on the ground line
  const g = new THREE.CylinderGeometry(r, r, r * 0.55, 14); g.rotateZ(Math.PI / 2);
  for (let i = 0; i < n; i++) { const w = new THREE.Mesh(g, mat); w.position.set(at[0] + (i - (n - 1) / 2) * r * 0.75, at[1] + r, at[2]); group.add(w); }
}
function fin(height, rootChord, tipChord, sweepBack, thick, mat) {
  const g = loft([{ x: 0, y: 0, z: 0, chord: rootChord, thick: rootChord * thick }, { x: height, y: 0, z: sweepBack, chord: tipChord, thick: tipChord * thick }]);
  g.rotateZ(Math.PI / 2); return new THREE.Mesh(g, mat);
}

export function buildPlane(P, accent = 0xff7a1a) {
  const group = new THREE.Group(), gear = new THREE.Group(); group.add(gear);
  const M = (c, sh = 50) => new THREE.MeshPhongMaterial({ color: c, shininess: sh, specular: 0x444444, side: THREE.DoubleSide });
  const white = M(0xf1f2f4), grey = M(0xc5cad0), acc = M(accent), dark = M(0x23272d, 15), glass = M(0x17283a, 140), metal = M(0x8f969d);
  const L = P.length, b = P.span, d = P.body, h = P.gearH, zn = P.wheels[0].r[2], zm = P.wheels[1].r[2], tr = P.track / 2;
  let spinner = null, disc = null, flame = null;

  if (P.kind === 'prop') {
    group.add(body([[0, 0], [0.02, 0.3], [0.05, 0.62], [0.06, 0.8], [0.2, 1], [0.42, 1], [0.6, 0.66], [0.85, 0.3], [1, 0.1]], L, d / 2, P.zNose, white, 0.9, 1));
    const cab = new THREE.Mesh(new THREE.SphereGeometry(1, 16, 10), glass); cab.scale.set(d * 0.4, d * 0.34, L * 0.13); cab.position.set(0, d * 0.3, P.zNose + L * 0.3); group.add(cab);
    const w = wing({ span: b, area: P.S, taper: 0.7, sweep: 0, y: P.wingY, dihedral: P.dihedral, zAt: 0.1 }); group.add(new THREE.Mesh(w.geo, white));
    for (const sx of [-1, 1]) group.add(strut([sx * d * 0.4, -d * 0.35, 0], [sx * b * 0.24, w.yAt(b * 0.24) - 0.05, w.le(0) + w.cr * 0.4], 0.035, grey));
    const t = wing({ span: 3.4, area: 2.0, taper: 0.6, sweep: 5, y: 0.1, zAt: P.zTail - 0.75 }); group.add(new THREE.Mesh(t.geo, white));
    const f = fin(1.55, 1.25, 0.6, 0.75, 0.09, acc); f.position.set(0, 0.2, P.zTail - 1.5); group.add(f);
    spinner = new THREE.Group(); spinner.position.set(0, 0, P.zNose - 0.02);
    spinner.add(new THREE.Mesh(new THREE.BoxGeometry(1.9, 0.16, 0.03), dark), new THREE.Mesh(new THREE.BoxGeometry(0.16, 1.9, 0.03), dark));
    disc = new THREE.Mesh(new THREE.CircleGeometry(0.95, 28), new THREE.MeshBasicMaterial({ color: 0x9aa0a6, transparent: true, opacity: 0, side: THREE.DoubleSide, depthWrite: false }));
    disc.position.z = P.zNose - 0.03; group.add(spinner, disc);
    wheels(gear, [0, -h, zn], 0.19, 1, dark); gear.add(strut([0, -d * 0.4, zn], [0, -h + 0.2, zn], 0.035, dark));
    for (const sx of [-1, 1]) { wheels(gear, [sx * tr, -h, zm], 0.19, 1, dark); gear.add(strut([sx * d * 0.35, -d * 0.45, zm], [sx * tr, -h + 0.2, zm], 0.04, dark)); }
  } else if (P.kind === 'airliner') {
    group.add(body([[0, 0], [0.008, 0.18], [0.03, 0.52], [0.06, 0.8], [0.1, 0.97], [0.13, 1], [0.62, 1], [0.78, 0.8], [0.9, 0.45], [0.97, 0.2], [1, 0.06]], L, d / 2, P.zNose, white, 1, P.bodyTall || 1));
    const ws = new THREE.Mesh(new THREE.SphereGeometry(1, 16, 10), glass); ws.scale.set(d * 0.3, d * 0.16, d * 0.4); ws.position.set(0, d * 0.2 * (P.bodyTall || 1), P.zNose + L * 0.05); group.add(ws);
    const w = wing({ span: b, area: P.S, taper: 0.2, sweep: P.sweep, y: P.wingY, dihedral: P.dihedral, thick: 0.13, zAt: L * 0.01 }); group.add(new THREE.Mesh(w.geo, grey));
    const R = P.engineR, pod = new THREE.CylinderGeometry(R, R * 0.8, R * 2.9, 18); pod.rotateX(Math.PI / 2);
    for (const fr of (P.engines === 4 ? [0.3, 0.53] : [0.33])) for (const sx of [-1, 1]) {
      const x = sx * fr * b / 2, e = new THREE.Mesh(pod, white), y = -h + P.podClear + R; e.position.set(x, y, w.le(x) - R * 0.6); group.add(e);
      const lip = new THREE.Mesh(new THREE.CircleGeometry(R * 0.86, 18), dark); lip.position.set(x, y, w.le(x) - R * 2.06); lip.rotation.y = Math.PI; group.add(lip);
      const py = new THREE.Mesh(new THREE.BoxGeometry(0.3, Math.max(0.3, w.yAt(x) - y - R * 0.7), R * 2), grey); py.position.set(x, (w.yAt(x) + y + R * 0.7) / 2, w.le(x) + R * 0.2); group.add(py);
    }
    const t = wing({ span: b * 0.33, area: P.S * 0.2, taper: 0.35, sweep: 34, y: d * 0.12, dihedral: 6, thick: 0.1, zAt: P.zTail - L * 0.075 }); group.add(new THREE.Mesh(t.geo, grey));
    const f = fin(L * 0.135, L * 0.15, L * 0.05, L * 0.11, 0.1, acc); f.position.set(0, d * 0.4 * (P.bodyTall || 1), P.zTail - L * 0.2); group.add(f);
    const wr = 0.68;
    wheels(gear, [0, -h, zn], wr * 0.8, 2, dark); gear.add(strut([0, -d * 0.4, zn], [0, -h + wr, zn], 0.16, grey));
    const legs = P.engines === 4 ? [[tr, zm - 1.5], [tr * 0.45, zm + 2.2]] : [[tr, zm]];
    for (const [lx, lz] of legs) for (const sx of [-1, 1]) {
      for (const dz of (P.id === 'b77w' ? [-1.5, 0, 1.5] : [-0.8, 0.8])) wheels(gear, [sx * lx, -h, lz + dz], wr, 2, dark);
      gear.add(strut([sx * lx, P.wingY, lz], [sx * lx, -h + wr, lz], 0.22, grey));
    }
  } else {
    group.add(body([[0, 0], [0.03, 0.2], [0.1, 0.5], [0.22, 0.8], [0.35, 1], [0.75, 1], [0.92, 0.85], [1, 0.72]], L, d / 2, P.zNose, metal, P.engines === 2 ? 1.5 : 1.1, 0.85));
    const cab = new THREE.Mesh(new THREE.SphereGeometry(1, 16, 10), glass); cab.scale.set(d * 0.3, d * 0.34, L * 0.1); cab.position.set(0, d * 0.34, P.zNose + L * 0.27); group.add(cab);
    const w = wing({ span: b, area: P.S, taper: 0.2, sweep: P.sweep, y: 0, thick: 0.05, zAt: L * 0.03 }); group.add(new THREE.Mesh(w.geo, metal));
    const t = wing({ span: b * 0.58, area: P.S * 0.22, taper: 0.3, sweep: 34, y: 0, thick: 0.05, zAt: P.zTail - L * 0.07 }); group.add(new THREE.Mesh(t.geo, metal));
    const fh = L * 0.17;
    if (P.fins === 2) for (const sx of [-1, 1]) { const f = fin(fh, L * 0.2, L * 0.08, L * 0.12, 0.05, acc); f.rotation.z = -sx * 26 * DEG; f.position.set(sx * d * 0.55, d * 0.2, P.zTail - L * 0.27); group.add(f); }
    else { const f = fin(fh * 1.15, L * 0.22, L * 0.07, L * 0.15, 0.05, acc); f.position.set(0, d * 0.3, P.zTail - L * 0.26); group.add(f); }
    const noz = new THREE.CylinderGeometry(d * 0.3, d * 0.36, L * 0.06, 14); noz.rotateX(Math.PI / 2);
    const fl = new THREE.ConeGeometry(d * 0.26, L * 0.3, 12, 1, true); fl.rotateX(Math.PI / 2); fl.translate(0, 0, L * 0.15);
    flame = new THREE.Group();
    for (const x of (P.engines === 2 ? [-d * 0.38, d * 0.38] : [0])) {
      const n = new THREE.Mesh(noz, dark); n.position.set(x, 0, P.zTail + L * 0.02); group.add(n);
      const fm = new THREE.Mesh(fl, new THREE.MeshBasicMaterial({ color: 0xffa040, transparent: true, opacity: 0.85, depthWrite: false, side: THREE.DoubleSide })); fm.position.set(x, 0, P.zTail + L * 0.04); flame.add(fm);
    }
    flame.visible = false; group.add(flame);
    wheels(gear, [0, -h, zn], 0.24, 1, dark); gear.add(strut([0, -d * 0.3, zn], [0, -h + 0.25, zn], 0.05, grey));
    for (const sx of [-1, 1]) { wheels(gear, [sx * tr, -h, zm], 0.33, 1, dark); gear.add(strut([sx * d * 0.3, -d * 0.3, zm], [sx * tr, -h + 0.33, zm], 0.06, grey)); }
  }

  let spin = 0;
  // show what the engine and the wheels are doing
  function pose(thr, gearPos, burner, dt) {
    gear.visible = gearPos > 0.5;
    if (spinner) { spin += (6 + thr * 60) * dt; spinner.rotation.z = spin; disc.material.opacity = 0.08 + thr * 0.22; }
    if (flame) { flame.visible = burner > 0.05; flame.scale.set(1, 1, 0.4 + burner * (0.8 + 0.2 * Math.sin(spin += dt * 40))); }
  }
  return { group, pose };
}

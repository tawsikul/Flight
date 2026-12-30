// People: a real human shape with a skeleton. Nothing here is recorded; walking, running, standing and sitting are worked out
// from where the feet and hands should be, so feet never slide and hands stay on the controls.
import * as THREE from 'https://cdnjs.cloudflare.com/ajax/libs/three.js/0.160.0/three.module.min.js';
import { mod } from './gfx.js';
const V = (x = 0, y = 0, z = 0) => new THREE.Vector3(x, y, z), clamp = (x, a, b) => (x < a ? a : x > b ? b : x), smooth = (a, b, x) => { const t = clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); }, TAU = Math.PI * 2;
const tl = new THREE.TextureLoader(), pics = {}, pic = (f, srgb) => pics[f] || (pics[f] = new Promise(done => tl.load('m/' + f, t => { t.colorSpace = srgb ? THREE.SRGBColorSpace : THREE.NoColorSpace; t.anisotropy = 4; t.wrapS = t.wrapT = THREE.RepeatWrapping; done(t); }, undefined, () => done(null))));
const store = {};
function load(id) {
  return store[id] || (store[id] = (async () => {
    const j = await (await fetch('m/' + id + '.json')).json(), H = j.head, s = atob(j.gz), z = new Uint8Array(s.length); for (let i = 0; i < s.length; i++) z[i] = s.charCodeAt(i);
    const b = typeof DecompressionStream !== 'undefined' ? await new Response(new Blob([z]).stream().pipeThrough(new DecompressionStream('gzip'))).arrayBuffer() : (await import('https://cdn.jsdelivr.net/npm/fflate@0.8.2/esm/browser.js')).gunzipSync(z).buffer;
    const mats = {}; for (const k in H.mats) { const m = H.mats[k], [map, nrm] = await Promise.all([m.map && pic(m.map, true), m.nrm && pic(m.nrm)]); mats[k] = [map, nrm, m]; }
    const parts = H.meshes.map(m => {
      const g = new THREE.BufferGeometry(), p = new Uint16Array(b, m.p, m.n * 4), P = new Float32Array(m.n * 3), uv = new Uint16Array(b, m.uv, m.n * 2), U = new Float32Array(m.n * 2); for (let i = 0; i < m.n; i++) { for (let k = 0; k < 3; k++) P[i * 3 + k] = p[i * 4 + k] / 65535 * m.s + m.mn[k]; U[i * 2] = m.u[0] + uv[i * 2] / 65535 * m.u[1]; U[i * 2 + 1] = m.u[2] + uv[i * 2 + 1] / 65535 * m.u[3]; }
      g.setAttribute('position', new THREE.BufferAttribute(P, 3)); g.setAttribute('normal', new THREE.BufferAttribute(new Int8Array(b, m.nn, m.n * 4), 4, true)); g.setAttribute('uv', new THREE.BufferAttribute(U, 2)); g.setAttribute('skinIndex', new THREE.BufferAttribute(new Uint8Array(b, m.j, m.n * 4), 4)); g.setAttribute('skinWeight', new THREE.BufferAttribute(new Uint8Array(b, m.w, m.n * 4), 4, true)); g.setIndex(new THREE.BufferAttribute(new Uint16Array(b, m.ix, m.i), 1)); return [m.mat, g, m.tag];
    });
    return { bones: H.bones, palm: H.palm, ends: H.ends, parts, mats };
  })());
}
// a turn that takes one direction (and the way its joint bends) onto another
const mA = new THREE.Matrix4(), mB = new THREE.Matrix4(), x = V(), y = V(), z = V();
const frame = (d, n, m) => { x.copy(d).normalize(); y.copy(n).addScaledVector(x, -x.dot(n)); if (y.lengthSq() < 1e-8) y.set(0.01, 0.02, 1).addScaledVector(x, -x.z); y.normalize(); z.crossVectors(x, y); return m.makeBasis(x, y, z); };
const aim = (d0, n0, d1, n1, q) => { frame(d0, n0, mA).invert(); q.setFromRotationMatrix(mB.multiplyMatrices(frame(d1, n1, mB), mA)); return q; };

// skin: 'a', 'b' or 'c'. first: this is your own body, seen from its own eyes
export function makePerson({ outfit = 'ga', skin = 'a' } = {}) {
  const gear = outfit === 'jet' ? 'helmet' : 'headset', group = new THREE.Group(), api = { group, ready: null, body: [], tall: 1.8, ok: false, steps: 1 }; let B = null, R = null, Q = null, P = null, F = null, phase = 0, amt = 0, clock = Math.random() * 20, lookY = 0, lookP = 0;
  api.ready = load('man-' + outfit).then(async M => {
    const face = skin !== 'a' ? await pic('man-skin-' + skin + '.webp', true) : null, by = {}, list = M.bones.map(b => { const o = new THREE.Bone(); o.name = b.name; by[b.name] = o; return o; }); R = {}; Q = {}; P = {}; F = {};
    for (const b of M.bones) { R[b.name] = V(...b.p); Q[b.name] = new THREE.Quaternion(); P[b.name] = V(...b.p); const q = b.parent ? M.bones.find(k => k.name === b.parent).p : [0, 0, 0]; by[b.name].position.set(b.p[0] - q[0], b.p[1] - q[1], b.p[2] - q[2]); by[b.name].userData = { parent: b.parent }; if (b.parent) by[b.parent].add(by[b.name]); else group.add(by[b.name]); }
    for (const f of ['L', 'R']) { const palm = V(...M.palm[f]), J = (a, c) => (c < 4 ? R['f' + a + c + f] : V(...M.ends[f][a - 1])), d = J(3, 1).clone().sub(R['hand' + f]).normalize(), over = J(5, 1).clone().sub(J(1, 1)).normalize(), ax = [], tip = J(2, 4).clone().sub(J(2, 3));
      for (let a = 1; a < 6; a++) for (let c = 1; c < 4; c++) ax.push(V().crossVectors(J(a, c + 1).clone().sub(J(a, c)).normalize(), a > 1 ? palm : over).normalize());
      const across = d.clone(); if (V().crossVectors(d, J(1, 2).clone().sub(J(1, 1))).dot(palm) < 0) across.negate(); F[f] = { palm, d, ax, across, tip, arm: V().subVectors(R['hand' + f], R['fore' + f]) }; }
    group.updateMatrixWorld(true); const inv = M.bones.map(b => new THREE.Matrix4().makeTranslation(-b.p[0], -b.p[1], -b.p[2])), sk = new THREE.Skeleton(list, inv);
    for (const [k, g, tag] of M.parts) {
      const [map, nrm, m] = M.mats[k]; if (gear === 'helmet' && k === 'hair') continue;
      const mt = new THREE.MeshStandardMaterial({ map: (k === 'skin' && face) || map || null, normalMap: nrm || null, roughness: m.rough, side: k === 'suit' || m.cut ? THREE.DoubleSide : THREE.FrontSide, alphaTest: m.cut ? 0.35 : 0, alphaToCoverage: !!m.cut }); if (m.col) mt.color.setRGB(...m.col); if (nrm) mt.normalScale.setScalar(1.3);
      if (k === 'skin') mod(mt, 'skin', sh => { sh.fragmentShader = sh.fragmentShader.replace('#include <lights_fragment_end>', '#include <lights_fragment_end>\nreflectedLight.directDiffuse*=vec3(1.04,.98,.95);reflectedLight.indirectDiffuse*=vec3(1.05,.98,.95);'); });
      const o = new THREE.SkinnedMesh(g, mt); o.bind(sk, new THREE.Matrix4()); o.castShadow = o.receiveShadow = true; o.frustumCulled = false; o.name = tag; o.userData.head = !/suit|shoe|hand/.test(tag); group.add(o); api.body.push(o);
    }
    B = by; wear(by.head, gear); api.pose({ mode: 'walk', speed: 0 }, 0.001); api.ok = true; return api;
  }).catch(e => console.warn('person', e));
  // what is worn on the head
  function wear(head, kind) {
    const add = (g, m, px, py, pz) => { const o = new THREE.Mesh(g, m); o.position.set(px, py, pz); o.castShadow = true; o.userData.head = true; head.add(o); api.body.push(o); return o; }, dark = new THREE.MeshStandardMaterial({ color: 0x15171a, roughness: 0.55 }), soft = new THREE.MeshStandardMaterial({ color: 0x0c0d0e, roughness: 0.95 });
    if (kind === 'headset') {
      const y0 = 0.034, z0 = -0.026, band = add(new THREE.TorusGeometry(0.096, 0.0055, 8, 34, Math.PI), dark, 0, y0 + 0.004, z0); band.scale.set(1, 1.42, 1.9); const pad = add(new THREE.TorusGeometry(0.096, 0.010, 8, 16, Math.PI * 0.34), soft, 0, y0, z0); pad.scale.set(1, 1.40, 1.4); pad.rotation.z = Math.PI * 0.33;
      for (const s of [-1, 1]) { const c = add(new THREE.CylinderGeometry(0.030, 0.037, 0.024, 24), dark, s * 0.104, y0, z0); c.rotation.z = -s * Math.PI / 2; c.scale.set(1.15, 1, 0.92); const f = add(new THREE.TorusGeometry(0.028, 0.011, 8, 22), soft, s * 0.090, y0, z0); f.rotation.y = Math.PI / 2; f.scale.set(1, 1.15, 1); }
      const c = new THREE.QuadraticBezierCurve3(V(-0.108, y0 - 0.02, z0 - 0.01), V(-0.110, -0.030, -0.100), V(-0.030, -0.030, -0.166)); add(new THREE.TubeGeometry(c, 18, 0.0026, 6), dark, 0, 0, 0); add(new THREE.SphereGeometry(0.010, 12, 10), soft, -0.026, -0.030, -0.167);
    } else if (kind === 'helmet') {
      const shell = new THREE.MeshPhysicalMaterial({ color: 0x565c60, roughness: 0.40, clearcoat: 0.5, clearcoatRoughness: 0.25, side: THREE.DoubleSide }), visor = new THREE.MeshPhysicalMaterial({ color: 0x120d07, roughness: 0.05, metalness: 0.75, clearcoat: 1, side: THREE.DoubleSide }), rubber = new THREE.MeshStandardMaterial({ color: 0x1b1d1e, roughness: 0.72 }), C = [0, 0.062, -0.046], RX = 0.123, RY = 0.126, RZ = 0.140;
      // the shell is an egg with an opening cut for the face
      const g = new THREE.SphereGeometry(1, 64, 44, 0, TAU, 0, Math.PI * 0.80), p = g.attributes.position, ix = g.index.array, keepI = [], hole = i => { const a = p.getX(i) * RX, b = p.getY(i) * RY, c = p.getZ(i) * RZ; return c < -0.030 && b < 0.040 - Math.max(0, Math.abs(a) - 0.05) * 0.35 && Math.abs(a) < 0.106; };
      for (let i = 0; i < p.count; i++) { const b = p.getY(i); if (b < -0.45) { const k = 1 - (-0.45 - b) * 0.12; p.setX(i, p.getX(i) * k * 1.02); } } for (let i = 0; i < ix.length; i += 3) if (!(hole(ix[i]) && hole(ix[i + 1]) && hole(ix[i + 2]))) keepI.push(ix[i], ix[i + 1], ix[i + 2]); g.setIndex(keepI); const sh = add(g, shell, ...C); sh.scale.set(RX, RY, RZ);
      const v = add(new THREE.SphereGeometry(1, 40, 16, Math.PI * 1.13, Math.PI * 0.74, Math.PI * 0.355, Math.PI * 0.27), visor, ...C); v.scale.set(RX * 1.035, RY * 1.035, RZ * 1.045); const ridge = add(new THREE.TorusGeometry(1, 0.022, 8, 40, Math.PI * 0.80), rubber, C[0], C[1] + 0.055, C[2]); ridge.rotation.set(-Math.PI / 2, 0, Math.PI * 0.10); ridge.scale.set(RX * 0.95, RZ * 0.95, 0.1);
      for (const s of [-1, 1]) { const q = add(new THREE.CylinderGeometry(0.034, 0.042, 0.016, 26), shell, s * 0.124, 0.030, -0.030); q.rotation.z = -s * Math.PI / 2; const k = add(new THREE.CylinderGeometry(0.010, 0.010, 0.012, 16), rubber, s * 0.127, 0.062, -0.085); k.rotation.z = Math.PI / 2; }
      const mk = [add(new THREE.SphereGeometry(1, 26, 20), rubber, 0, -0.022, -0.146), add(new THREE.CylinderGeometry(0.019, 0.022, 0.026, 18), rubber, 0, -0.030, -0.192)]; mk[0].scale.set(0.043, 0.050, 0.044); mk[1].rotation.x = Math.PI / 2;
      const hose = new THREE.CatmullRomCurve3([V(0, -0.050, -0.178), V(0.012, -0.110, -0.186), V(0.070, -0.215, -0.165), V(0.130, -0.360, -0.110)]), hg = new THREE.TubeGeometry(hose, 90, 0.0135, 12), hp = hg.attributes.position, hn2 = hg.attributes.normal; for (let i = 0; i < hp.count; i++) { const r = Math.floor(i / 13) % 2 ? 0.0022 : 0; hp.setXYZ(i, hp.getX(i) + hn2.getX(i) * r, hp.getY(i) + hn2.getY(i) * r, hp.getZ(i) + hn2.getZ(i) * r); } mk.push(add(hg, rubber, 0, 0, 0));
      for (const s of [-1, 1]) { const st = add(new THREE.CylinderGeometry(0.006, 0.006, 0.09, 8), rubber, s * 0.080, -0.006, -0.118); st.rotation.set(0.9, 0, s * -0.55); mk.push(st); } api.mask = on => { for (const o of mk) o.visible = on; }; api.mask(false);
    }
  }
  const e = new THREE.Euler(0, 0, 0, 'YXZ'), d = V(), n = V(), t = V(), k1 = V(), u = V(), DOWN = V(0, -1, 0), q0 = new THREE.Quaternion(), RAD = Math.PI / 180;
  const SHORT = { chest: 1, neck: 1, clavL: 1, clavR: 1 }; let short = 0;
  const child = (c, p, k = SHORT[c] || 1) => P[c].copy(R[c]).sub(R[p]).multiplyScalar(k).applyQuaternion(Q[p]).add(P[p]);      // where a joint sits once its parent has turned
  // two bones that must reach a point: the first two turns, and the joint between them bends towards `pole`
  function reach(a, b, c, goal, pole, bend, ln = 1) {
    const L1 = R[b].distanceTo(R[a]) * ln, L2 = R[c].distanceTo(R[b]) * ln; d.copy(goal).sub(P[a]); const D = clamp(d.length(), Math.abs(L1 - L2) + 0.01, (L1 + L2) * 0.9985); d.normalize(); const k = (D * D + L1 * L1 - L2 * L2) / (2 * D), h = Math.sqrt(Math.max(0, L1 * L1 - k * k)); n.copy(pole).addScaledVector(d, -d.dot(pole)).normalize();
    P[b].copy(P[a]).addScaledVector(d, k).addScaledVector(n, h); u.copy(P[a]).addScaledVector(d, D); t.copy(R[b]).sub(R[a]); aim(t, bend, k1.copy(P[b]).sub(P[a]), n, Q[a]); t.copy(R[c]).sub(R[b]); P[c].copy(u); aim(t, bend, k1.copy(u).sub(P[b]), n, Q[b]);
  }
  const NOBEND = [0, 0, 0], BACK = V(0, 0, 1), FRONT = V(0, 0, -1), goal = V(), pole = V(), hd = V(), hn = V(), off = V();
  // s: { mode: walk | sit, speed, look: [yaw, pitch], seat, tuck: how far the chest leans back out of the way of your own eyes }. A seat is measured from the pilot's eye: { lean, feet: { L, R }: ankles [x, y, z, tilt], hands: { L, R }: { p: point held, f: way the fingers point, n: way the palm faces, c: curl } }
  api.pose = (s, dt) => {
    if (!B) return; clock += dt; const v = s.speed || 0, sit = s.mode === 'sit'; amt += ((sit ? 0 : smooth(0.05, 0.5, Math.abs(v))) - amt) * (1 - Math.exp(-dt * 9)); const run = smooth(2.2, 3.4, Math.abs(v)), T = clamp(1.30 - 0.17 * Math.abs(v), 0.66, 1.25); const was = phase; phase = (phase + dt / T * Math.sign(v || 1) * (Math.abs(v) > 0.02 ? 1 : 0) + 1) % 1; if ((was < 0.5) !== (phase < 0.5)) api.steps++; const c2 = Math.cos(phase * 2 * TAU), s1 = Math.sin(phase * TAU), c1 = Math.cos(phase * TAU), br = Math.sin(clock * 1.5), sway = Math.sin(clock * 0.43);
    const ly = s.look ? s.look[0] : Math.sin(clock * 0.31) * 0.25 * (1 - amt), lp = s.look ? s.look[1] : 0; lookY += (clamp(ly, -1.25, 1.25) - lookY) * (1 - Math.exp(-dt * 8)); lookP += (clamp(lp, -0.8, 0.6) - lookP) * (1 - Math.exp(-dt * 8));
    // bend: [forward, to the right, twist to the right] in radians. low: metres the hips are lowered, for a low ceiling or a low switch
    const b = s.bend || NOBEND, low = sit ? 0 : s.low || 0; const S = s.seat, lean = sit ? (S.lean ?? 0.16) : -0.035 * amt - 0.20 * run;
    // hips
    if (sit) { if (api.lean !== lean || short !== (S.short || 0)) { build(S.short || 0); api.lean = lean; settle(lean); } off.copy(sitEye); P.hips.copy(R.hips); P.hips.y += s.up || 0; P.hips.z -= (s.up || 0) * 0.5; Q.hips.setFromEuler(e.set(lean + 0.10, 0, -b[1] * 0.12)); }
    else { if (short) { build(0); api.lean = null; } off.set(0, 0, 0); P.hips.copy(R.hips); P.hips.z += b[0] * 0.17; P.hips.x -= b[1] * 0.10; P.hips.y += -low - 0.012 - amt * (0.026 + run * 0.05) - c2 * amt * (0.016 + run * 0.022) ; P.hips.x += amt * s1 * 0.022 * (1 - run * 0.6) + (1 - amt) * sway * 0.012; Q.hips.setFromEuler(e.set(lean * 0.5 - b[0] * 0.4 - low * 0.3, amt * c1 * 0.11, amt * s1 * 0.035 - b[1] * 0.25)); }
    const tk = sit ? s.tuck || 0 : 0; child('spine', 'hips'); Q.spine.setFromEuler(e.set(lean + tk - b[0] * 0.62 - low * 0.5, amt * c1 * 0.02 - b[2] * 0.5, -amt * s1 * 0.02 - b[1] * 0.62)); child('chest', 'spine'); Q.chest.setFromEuler(e.set(lean + tk + (sit ? -0.05 : 0) + br * 0.008 - b[0] - low * 0.5, -amt * c1 * 0.13 + lookY * 0.10 - b[2], -amt * s1 * 0.02 - b[1])); child('neck', 'chest'); Q.neck.setFromEuler(e.set(lean * 0.4 + lookP * 0.35 - b[0] * 0.4, lookY * 0.45 - b[2] * 0.4, -b[1] * 0.35)); child('head', 'neck'); Q.head.setFromEuler(e.set(lookP * 0.95, lookY, -amt * s1 * 0.01 - b[1] * 0.12));
    for (const f of ['L', 'R']) {
      const sd = f === 'L' ? -1 : 1, ph = (phase + (f === 'L' ? 0 : 0.5)) % 1;
      // legs
      child('leg' + f, 'hips'); let fp = 0, toe = 0;
      if (sit) { const t0 = S.feet[f]; goal.set(t0[0], t0[1], t0[2]).add(off); pole.set(sd * 0.22, 1, -0.4); fp = t0[3] ?? 0.4; }
      else {
        const duty = 0.62 - run * 0.25, stride = Math.abs(v) * T * duty, ay = R['foot' + f].y, wide = lerp(0.105, 0.075, amt); let zf, yf;
        if (ph < duty) { const q = ph / duty; zf = -stride / 2 + stride * q; const off = smooth(0.70, 1, q); yf = ay + off * (0.062 + run * 0.03); fp = (1 - smooth(0, 0.16, q)) * 0.30 * (1 - run * 0.8) - off * 0.72; toe = off * 0.55; }
        else { const q = (ph - duty) / (1 - duty), w = q * q * (3 - 2 * q); zf = stride / 2 - stride * w; yf = ay + (0.062 + run * 0.03) * (1 - w) + Math.sin(Math.PI * q) * (0.055 + run * 0.16); fp = -0.72 * (1 - smooth(0, 0.55, q)) + 0.30 * smooth(0.55, 1, q) * (1 - run * 0.8); }
        goal.set(sd * wide + P.hips.x * 0.4, lerp(ay, yf, amt), lerp(sd * 0.03, zf, amt)); fp *= amt; pole.set(sd * 0.10, 0, -1);
      }
      reach('leg' + f, 'shin' + f, 'foot' + f, goal, pole, FRONT); Q['foot' + f].setFromEuler(e.set(fp, -sd * (sit ? 0.08 : 0.13), 0)); child('toe' + f, 'foot' + f); Q['toe' + f].setFromEuler(e.set(fp + toe, -sd * 0.1, 0));
      // arms, then the hand: which way the fingers point and which way the palm faces
      const H = S && S.hands && S.hands[f]; let k = 1.07; child('clav' + f, 'chest');
      if (H) { hd.set(...H.f).normalize(); hn.set(...H.n).normalize(); if (H.w) goal.set(...H.w).add(off); else goal.set(...H.p).add(off).addScaledVector(hd, -0.092).addScaledVector(hn, -0.022); }
      const full = (R['arm' + f].distanceTo(R['fore' + f]) + R['fore' + f].distanceTo(R['hand' + f])), turnIn = v2 => { Q['clav' + f].setFromEuler(e.set(0, sd * v2, sd * (H ? 0.02 : -0.12))).premultiply(Q.chest); child('arm' + f, 'clav' + f); return P['arm' + f].distanceTo(goal); }; let miss = turnIn(0) - full * 1.07; if (H && miss > -0.02) { miss = turnIn(clamp((miss + 0.02) * 5.5, 0, 0.55)) - full * 1.07; if (miss > -0.004) k = Math.min(H.most || 1.24, (P['arm' + f].distanceTo(goal) + 0.004) / full); } let curl = 0.55;
      if (H) {
        pole.set(sd * (S.elbow ?? 0.85), -0.75, 0.25); reach('arm' + f, 'fore' + f, 'hand' + f, goal, pole, BACK, k); curl = H.c ?? 1.05;
      } else {
        const a = Math.cos((phase + (f === 'L' ? 0.5 : 0)) * TAU), sw = amt * a * (0.40 + run * 0.35) + (sit ? 0.5 : 0.02), fl = 0.16 + amt * (0.14 + 0.12 * a) + run * 1.2 + (sit ? 0.95 : 0), wx = sd * (0.13 - amt * 0.02);
        d.set(wx, -Math.cos(sw), -Math.sin(sw)).normalize(); k1.set(wx * 0.35 - sd * run * 0.25, -Math.cos(sw + fl), -Math.sin(sw + fl)).normalize(); goal.copy(P['arm' + f]).addScaledVector(d, k * R['fore' + f].distanceTo(R['arm' + f])).addScaledVector(k1, k * F[f].arm.length()); pole.set(sd * 0.22, 0, 1); reach('arm' + f, 'fore' + f, 'hand' + f, goal, pole, BACK, k);
        hd.copy(P['hand' + f]).sub(P['fore' + f]).normalize(); hn.set(-sd, sit ? -1.2 : 0, 0.25); curl = 0.42 + run * 0.6;
      }
      aim(F[f].d, F[f].palm, hd, hn, Q['hand' + f]); Q['sho' + f].copy(Q['clav' + f]).slerp(Q['arm' + f], 0.5); child('sho' + f, 'clav' + f); child('twi' + f, 'fore' + f, k); for (const [c, p] of [['fore' + f, 'arm' + f], ['hand' + f, 'fore' + f], ['twi' + f, 'fore' + f]]) B[c].position.copy(R[c]).sub(R[p]).multiplyScalar(k); aim(F[f].arm, F[f].palm, u.copy(P['hand' + f]).sub(P['fore' + f]), hn, q0); Q['twi' + f].copy(Q['fore' + f]).slerp(q0, 0.6);
      fingers(f, H && H.g ? H.g : loose(curl));
    }
    for (const k in B) { const o = B[k], p = o.userData.parent; if (p) { o.quaternion.copy(Q[p]).invert().multiply(Q[k]); } else { o.quaternion.copy(Q[k]); o.position.copy(P[k]); } }
  };
  const lerp = (a, b, k) => a + (b - a) * k;
  // ---- can this hand get there? Try leaning, twisting and crouching, and take the smallest movement that does it ----
  // to: the spot, from the seat's eye point (sitting) or from the feet (standing). most: { fwd, back, side, low }. Gives { b, low, miss }: miss = how many metres short
  const tb = [0, 0, 0], sh = V();
  function shoulder(sit, lean, b, low, f) {
    P.hips.copy(R.hips); if (sit) { P.hips.y -= low; P.hips.z += low * 0.5; } else { P.hips.z += b[0] * 0.17; P.hips.x -= b[1] * 0.10; P.hips.y -= low + 0.012; } Q.hips.setFromEuler(sit ? e.set(lean + 0.10, 0, -b[1] * 0.12) : e.set(-b[0] * 0.4 - low * 0.3, 0, -b[1] * 0.25)); child('spine', 'hips'); Q.spine.setFromEuler(e.set(lean - b[0] * 0.62 - (sit ? 0 : low * 0.5), -b[2] * 0.5, -b[1] * 0.62)); child('chest', 'spine'); Q.chest.setFromEuler(e.set(lean + (sit ? -0.05 : 0) - b[0] - (sit ? 0 : low * 0.5), -b[2], -b[1])); child('clav' + f, 'chest'); Q['clav' + f].copy(Q.chest); child('arm' + f, 'clav' + f); return sh.copy(P['arm' + f]);
  }
  api.stretch = (f, to, sit, lean, most, low0 = 0) => {
    if (!B) return { b: [0, 0, 0], low: low0, miss: 0 }; if (sit) { if (api.lean !== lean) { api.lean = lean; settle(lean); } goal.copy(to).add(sitEye); } else goal.copy(to); const far = (R['arm' + f].distanceTo(R['fore' + f]) + R['fore' + f].distanceTo(R['hand' + f])) * 1.05 + 0.205; let best = null, bc = 1e9;
    // sitting, the last bit comes from half getting up: hips up to 14 cm off the seat (a negative low)
    for (const l of sit ? (most.fwd > 0.4 ? [0, -0.07, -0.14] : [0]) : [0, 0.12, 0.24, 0.36, 0.48].map(q => low0 + q).filter(q => q <= Math.max(low0, most.low) + 1e-6)) for (let i = -2; i <= 8; i++) for (let j = -6; j <= 6; j++) for (let k = -1; k <= 1; k++) { tb[0] = i < 0 ? most.back * -i / -2 : most.fwd * i / 8; tb[1] = most.side * j / 6; tb[2] = 0.35 * k * (most.side > 0.3 ? 1 : 0.4); const miss = Math.max(0, shoulder(sit, lean, tb, l, f).distanceTo(goal) - far), c = miss * 60 + Math.abs(tb[0]) + Math.abs(tb[1]) * 1.15 + Math.abs(tb[2]) * 0.5 + Math.abs(l - low0) * (sit ? 4 : 1.6); if (c < bc) { bc = c; best = { b: [...tb], low: l, miss }; } }
    return best;
  };
  // where a hand is now, measured from the feet: wrist, finger direction, palm direction
  api.handNow = (f, o) => { if (!B) return; P['hand' + f].toArray(o.w); t.copy(F[f].d).applyQuaternion(Q['hand' + f]).toArray(o.f); t.copy(F[f].palm).applyQuaternion(Q['hand' + f]).toArray(o.n); };
  // bend every joint of a hand. g: see seats.js
  const qj = new THREE.Quaternion(), qk = new THREE.Quaternion(), soft = new Array(20).fill(0);
  const joint = (f, a, c, g) => { const h = F[f]; qj.setFromAxisAngle(h.ax[(a - 1) * 3 + c - 1], g[(a - 1) * 3 + c] * RAD); if (c === 1) qj.premultiply(a === 1 ? qk.setFromAxisAngle(h.across, g[0] * RAD) : qk.setFromAxisAngle(h.palm, (g[14 + a] || 0) * RAD)); return qj; };
  function fingers(f, g) { for (let a = 1; a < 6; a++) for (let c = 1; c < 4; c++) { const k = 'f' + a + c + f, p = c > 1 ? 'f' + a + (c - 1) + f : 'hand' + f; child(k, p); Q[k].copy(Q[p]).multiply(joint(f, a, c, g)); } }
  // a hand at rest: the little finger bends a bit more than the first
  function loose(c) { const d = c * 57; soft[0] = d * 0.3; soft[1] = -6; soft[2] = d * 0.2; soft[3] = d * 0.3; for (let a = 0; a < 4; a++) { const k = 0.72 + a * 0.12; soft[4 + a * 3] = d * 0.75 * k; soft[5 + a * 3] = d * 0.95 * k; soft[6 + a * 3] = d * 0.5 * k; } return soft; }
  // where the wrist has to be for the first finger's tip to touch a spot. All measured from the eye
  const qh = new THREE.Quaternion(), at0 = V();
  api.wristFor = (f, tip, fd, pn, g, out) => {
    if (!B) return out.copy(tip); aim(F[f].d, F[f].palm, hd.copy(fd).normalize(), hn.copy(pn), qh); at0.set(0, 0, 0); let p = 'hand' + f; for (let c = 1; c < 4; c++) { const k = 'f2' + c + f; at0.add(t.copy(R[k]).sub(R[p]).applyQuaternion(qh)); qh.multiply(joint(f, 2, c, g)); p = k; } return out.copy(tip).sub(at0).sub(t.copy(F[f].tip).applyQuaternion(qh));
  };
  // a seat with a low roof over it takes a shorter back: that many metres come out between the hips and the neck
  function build(m) { short = m; SHORT.chest = 1 - m * 2.4; SHORT.neck = SHORT.clavL = SHORT.clavR = 1 - m * 1.75; for (const [c, p] of [['chest', 'spine'], ['neck', 'chest'], ['clavL', 'chest'], ['clavR', 'chest']]) B[c].position.copy(R[c]).sub(R[p]).multiplyScalar(SHORT[c]); }
  // where the eyes are when sitting with this lean and looking ahead: the seat is measured from there
  const sitEye = V(); function settle(lean) { P.hips.copy(R.hips); Q.hips.setFromEuler(e.set(lean + 0.10, 0, 0)); child('spine', 'hips'); Q.spine.setFromEuler(e.set(lean, 0, 0)); child('chest', 'spine'); Q.chest.setFromEuler(e.set(lean - 0.05, 0, 0)); child('neck', 'chest'); Q.neck.setFromEuler(e.set(lean * 0.4, 0, 0)); child('head', 'neck'); sitEye.set(0, 0.034, -0.126).add(P.head); }
  api.sitEye = sitEye; api.hand = f => (B ? { bone: B['hand' + f], d: F[f].d, palm: F[f].palm, across: F[f].across } : null);
  api.eye = out => (B ? out.set(0, 0.034, -0.126).applyQuaternion(Q.head).add(P.head) : out.set(0, 1.6, -0.1));
  // looking out of your own eyes, the head is not drawn but still throws its shadow
  const ghost = new THREE.MeshBasicMaterial({ colorWrite: false, depthWrite: false, side: THREE.DoubleSide }); let own = false;
  api.first = on => { if (own === on || !B) return; own = on; for (const o of api.body) if (o.userData.head) { if (on) { o.userData.mat = o.material; o.material = ghost; } else o.material = o.userData.mat; } else if (o.material.side === THREE.DoubleSide && !o.material.alphaTest || o.userData.thin) {
    // from your own eyes: only the outside of the clothes. Lean your head over a shoulder and you look past it, never into the sleeve
    if (on) { const m = o.material; if (!o.userData.thin) { const t = o.userData.thin = m.clone(); t.side = THREE.FrontSide; t.onBeforeCompile = m.onBeforeCompile; const key = m.customProgramCacheKey(); t.customProgramCacheKey = () => key; } o.userData.mat = m; o.material = o.userData.thin; } else if (o.userData.mat) o.material = o.userData.mat; } };
  api.free = () => { group.removeFromParent(); for (const o of api.body) { (o.userData.mat || o.material).dispose(); if (!o.isSkinnedMesh) o.geometry.dispose(); } };
  return api;
}

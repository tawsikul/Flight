import * as THREE from 'https://cdnjs.cloudflare.com/ajax/libs/three.js/0.160.0/three.module.min.js';
// ---------- only what can be seen ----------
// A big building is one skin of a hundred thousand and more triangles. It is cut into pieces by place, so what is behind you is not drawn, and by size:
// parts smaller than a dot on the screen are left out when you are far away
export const FAR = new Set();
const halve = (L, most, at, out) => { let n = 0; for (const q of L) n += q[1]; if (n <= most || L.length < 2) { out.push(L); return; } const lo = [1e9, 1e9, 1e9], hi = [-1e9, -1e9, -1e9]; for (const q of L) for (let i = 0; i < 3; i++) { const v = q[at + i]; if (v < lo[i]) lo[i] = v; if (v > hi[i]) hi[i] = v; } const d = [0, 1, 2].map(i => hi[i] - lo[i]), ax = d.indexOf(Math.max(...d)); L.sort((a, b) => a[at + ax] - b[at + ax]); let h = 0, k = 0; while (h < n / 2 && k < L.length - 1) h += L[k++][1]; halve(L.slice(0, k), most, at, out); halve(L.slice(k), most, at, out); };
const slice = (g, start, count, ball) => { const c = new THREE.BufferGeometry(); for (const k in g.attributes) c.setAttribute(k, g.attributes[k]); c.setIndex(g.index); c.setDrawRange(start, count); c.boundingSphere = ball; c.userData.cell = true; return c; };
const ballOf = L => { const c = new THREE.Vector3(), lo = new THREE.Vector3(1e9, 1e9, 1e9), hi = new THREE.Vector3(-1e9, -1e9, -1e9); for (const q of L) { lo.min(c.set(q[2] - q[5], q[3] - q[5], q[4] - q[5])); hi.max(c.set(q[2] + q[5], q[3] + q[5], q[4] + q[5])); } const m = lo.clone().add(hi).multiplyScalar(0.5); let r = 0; for (const q of L) r = Math.max(r, m.distanceTo(c.set(q[2], q[3], q[4])) + q[5]); return new THREE.Sphere(m, r); };
export function cells(g, b) {
  const I = [], groups = [], tiers = [[3, 1e9, 0], [0.8, 3, 7000], [0, 0.8, 2000]]; for (const [a, z, far] of tiers) { const L = b.R.filter(q => q[5] >= a && q[5] < z); if (!L.length) continue; const out = []; halve(L, far ? 60000 : 36000, 2, out); for (const l of out) { const s = I.length; for (const q of l) for (let i = 0; i < q[1]; i++) I.push(b.I[q[0] + i]); groups.push([s, I.length - s, ballOf(l), far]); } }
  g.setIndex(I); return groups.map(([s, n, ball, far]) => { const c = slice(g, s, n, ball); c.userData.far = far; return c; });
}
// once a frame: which small parts are near enough. A narrow view (zoom) sees further
const cW = new THREE.Vector3(); export function nearParts(cam) { const z = Math.max(1, 0.6 / Math.tan(cam.fov * Math.PI / 360)); for (const m of FAR) { if (!m.parent) { if (++m.userData.lone > 600) FAR.delete(m); else m.userData.lone |= 0; continue; } m.userData.lone = 0; const b = m.geometry.boundingSphere; m.layers.mask = cW.copy(b.center).applyMatrix4(m.matrixWorld).distanceTo(cam.position) - b.radius < m.geometry.userData.far * z ? 1 : 0; } }
// The same for a mesh out of a file: cut by place only. The pieces hang under the old mesh and follow its skin and its shadow setting
export function cutUp(o, most = 36000) {
  const g = o.geometry, X = g.index, p = g.attributes.position; if (!X || X.count < most * 1.6) return o; const n = X.count / 3, C = new Float32Array(n * 3), A = X.array; for (let t = 0; t < n; t++) for (let i = 0; i < 3; i++) { const a = A[t * 3 + i]; C[t * 3] += p.getX(a) / 3; C[t * 3 + 1] += p.getY(a) / 3; C[t * 3 + 2] += p.getZ(a) / 3; }
  const N = new A.constructor(X.count), order = new Uint32Array(n).map((_, i) => i), leaf = []; const go = (a, b) => { if ((b - a) * 3 <= most) { leaf.push([a, b]); return; } const lo = [1e9, 1e9, 1e9], hi = [-1e9, -1e9, -1e9]; for (let k = a; k < b; k++) for (let i = 0; i < 3; i++) { const v = C[order[k] * 3 + i]; if (v < lo[i]) lo[i] = v; if (v > hi[i]) hi[i] = v; } const d = [0, 1, 2].map(i => hi[i] - lo[i]), ax = d.indexOf(Math.max(...d)); order.subarray(a, b).sort((x, y) => C[x * 3 + ax] - C[y * 3 + ax]); const m = (a + b) >> 1; go(a, m); go(m, b); }; go(0, n);
  for (let k = 0; k < n; k++) for (let i = 0; i < 3; i++) N[k * 3 + i] = A[order[k] * 3 + i]; const whole = new THREE.BufferGeometry(); for (const k in g.attributes) whole.setAttribute(k, g.attributes[k]); whole.setIndex(new THREE.BufferAttribute(N, 1)); whole.boundingSphere = g.boundingSphere; whole.boundingBox = g.boundingBox; const v = new THREE.Vector3();
  for (const [a, b] of leaf) { const box = new THREE.Box3(); for (let k = a * 3; k < b * 3; k++) box.expandByPoint(v.fromBufferAttribute(p, N[k])); const m = new THREE.Mesh(slice(whole, a * 3, (b - a) * 3, box.getBoundingSphere(new THREE.Sphere())), o.material); Object.defineProperty(m, 'material', { get: () => o.material, set() {} }); m.castShadow = o.castShadow; m.receiveShadow = o.receiveShadow; m.renderOrder = o.renderOrder; m.layers.mask = o.layers.mask; m.matrixAutoUpdate = false; m.userData.piece = true; o.add(m); }
  whole.setDrawRange(0, 0); o.geometry = whole; o.userData.cut = true; return o;      // the old one is only a holder now: it keeps the whole shape for those who ask, and draws nothing
}

// ---------- the hems of the land ----------
// Every square of land has a hem that hangs down at its edges, so there is never a gap to look through. The ground itself is drawn a little further back
// than it is (runways lie on it), and seen from low down that is a lot: then the hem of the next square stood in front of the ground as a striped band.
// So the hem gets corners of its own and is pushed back further than the ground. pos: x, 1 = hangs down, z. Gives the corners that were doubled
export function hem(W, pos, idx) {
  const dup = [], known = new Map(), P = Array.from(pos), low = i => P[i * 3 + 1] === 1; for (let t = 0; t < idx.length; t += 3) { if (!low(idx[t]) && !low(idx[t + 1]) && !low(idx[t + 2])) continue; for (let k = 0; k < 3; k++) { const i = idx[t + k]; if (i < W * W && !low(i)) { let d = known.get(i); if (d === undefined) { d = W * W + dup.length; known.set(i, d); dup.push(i); P.push(P[i * 3], 2, P[i * 3 + 2]); } idx[t + k] = d; } } } return { pos: P, idx, dup };
}
export const HANGS = '(step(.5,position.y)*step(position.y,1.5))';
export const HEM_GLSL = '\nif(position.y>.5&&gl_Position.w>.01){float sD=length(mvPosition.xyz),sH=max(abs(cameraPosition.y-(modelMatrix*vec4(transformed,1.)).y),3.),sS=1.+min(sD*.012/sH+4./max(sD,1.),2.);vec4 sQ=projectionMatrix*vec4(mvPosition.xyz*sS,1.);gl_Position.z=sQ.z/max(sQ.w,1e-4)*gl_Position.w;}\n';

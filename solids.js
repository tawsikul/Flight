// Building blocks for things we make ourselves: vehicles, stairs, the cabin, the hall, the tower.
// Many boxes, tubes and plates are joined into one mesh per kind of surface, so a whole room is only a few draws.
import * as THREE from 'https://cdnjs.cloudflare.com/ajax/libs/three.js/0.160.0/three.module.min.js';
import { mod } from './gfx.js';

// one over the exposure, so rooms with their own lamps look the same by day and by night; and how much light comes in from outside
export const ROOM = { uEx: { value: 1 }, uOut: { value: new THREE.Color(0.5, 0.5, 0.5) }, uLit: { value: 1 } };
const std = {
  body: { roughness: 0.45, metalness: 0.05 }, matt: { roughness: 0.88 }, steel: { roughness: 0.32, metalness: 0.75 }, rubber: { roughness: 0.95 }, black: { roughness: 0.12, metalness: 0.3 },
}, mats = {};
// inside a lit room: light from the ceiling, softer from below, a little of the day through the windows, and fine cloth, carpet or wood grain
const GRAIN = {
  wall: 'c*=.97+.03*nz(p*9.);', cloth: 'float t=sin(p.x*620.)*sin((p.y+p.z)*620.);c*=.9+.07*nz(p*60.)+.06*t*fa;', carpet: 'c*=.80+.30*nz(p*46.)+.10*nz(p*7.);', tile: 'vec2 q=fract(p.xz/.9);float e=min(min(q.x,1.-q.x),min(q.y,1.-q.y))*.9;c*=mix(.70,1.,smoothstep(.003,.007+fwidth(e),e))*(.95+.07*nz(floor(p*1.111)*7.));gl=.5;', wood: 'float w=nz(vec3(p.x*3.,p.y*40.,p.z*40.));c*=.78+.32*w;gl=.25;', gloss: 'gl=.7;', lamp: '',
};
const ROOMFRAG = k => `varying vec3 kO,kW,kM;uniform float uEx,uLit;uniform vec3 uOut;float h3(vec3 i){return fract(sin(dot(i,vec3(12.71,31.17,74.7)))*43758.5);}float nz(vec3 p){vec3 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(mix(h3(i),h3(i+vec3(1,0,0)),f.x),mix(h3(i+vec3(0,1,0)),h3(i+vec3(1,1,0)),f.x),f.y),mix(mix(h3(i+vec3(0,0,1)),h3(i+vec3(1,0,1)),f.x),mix(h3(i+vec3(0,1,1)),h3(i+vec3(1,1,1)),f.x),f.y),f.z);}`;
// The indoor kinds share one material as well: every corner carries the number of its kind
const INSIDE = Object.keys(GRAIN);
const PATCH = (sh, more) => { sh.vertexShader = sh.vertexShader.replace('#include <common>', '#include <common>\nattribute vec2 rm;varying vec2 vRM;').replace('#include <begin_vertex>', '#include <begin_vertex>\nvRM=rm;'); sh.fragmentShader = sh.fragmentShader.replace('#include <common>', '#include <common>\nvarying vec2 vRM;').replace('#include <roughnessmap_fragment>', 'float roughnessFactor=vRM.x;').replace('#include <metalnessmap_fragment>', 'float metalnessFactor=vRM.y;'); void more; };
export function matOf(k) {
  if (mats[k]) return mats[k]; if (k === 'out') return (mats[k] = mod(new THREE.MeshStandardMaterial({ vertexColors: true }), 'solid-out', PATCH));
  if (mats[k]) return mats[k]; if (std[k]) return (mats[k] = new THREE.MeshStandardMaterial({ vertexColors: true, ...std[k] })); if (k === 'pane') return (mats[k] = new THREE.MeshStandardMaterial({ color: 0x1c2a30, roughness: 0.04, metalness: 0, transparent: true, opacity: 0.13, depthWrite: false, side: THREE.DoubleSide }));
  const m = new THREE.MeshBasicMaterial({ vertexColors: true, side: THREE.FrontSide }); m.fog = false; m.userData.own = true;
  return (mats[k] = mod(m, 'room-' + k, sh => {
    Object.assign(sh.uniforms, ROOM); sh.vertexShader = sh.vertexShader.replace('#include <common>', '#include <common>\nattribute float kd;varying float vKD;varying vec3 kO,kW,kM;').replace('#include <begin_vertex>', '#include <begin_vertex>\nkO=position;kM=normal;vKD=kd;\n#ifdef USE_INSTANCING\nkW=(modelMatrix*(instanceMatrix*vec4(position,1.))).xyz;\n#else\nkW=(modelMatrix*vec4(position,1.)).xyz;\n#endif\n');
    sh.fragmentShader = sh.fragmentShader.replace('#include <common>', '#include <common>\nvarying float vKD;' + ROOMFRAG(k)).replace('#include <opaque_fragment>', `
      int kn=int(vKD+.5);if(kn==${INSIDE.indexOf('lamp')})gl_FragColor=vec4(diffuseColor.rgb*(1.6*uLit+.06)*uEx+diffuseColor.rgb*uOut*.12,1.);else{
      vec3 p=kO,c=diffuseColor.rgb,n=normalize(kM);float gl=0.,dist=length(kW-cameraPosition),fa=clamp(1.-dist/5.,0.,1.);
      ${INSIDE.filter(q => GRAIN[q]).map(q => `if(kn==${INSIDE.indexOf(q)}){${GRAIN[q]}}`).join('else ')}
      float up=n.y,l=.62+.30*up+.10*abs(n.x);vec3 v=normalize(kW-cameraPosition),r=reflect(v,n);float sheen=gl*smoothstep(.55,1.,r.y)*.22*(.3+.7*pow(1.-abs(dot(v,n)),2.));
      gl_FragColor=vec4((c*l*vec3(1.,.985,.96)+sheen)*(uLit*.62+.02)*uEx+c*mix(vec3(dot(uOut,vec3(.3,.6,.1))),uOut,.3)*(.11+.08*abs(n.x)),1.);}`);
  }));
}
const col = new THREE.Color(), M = new THREE.Matrix4(), Q = new THREE.Quaternion(), E = new THREE.Euler(), p0 = new THREE.Vector3(), s0 = new THREE.Vector3(1, 1, 1), n0 = new THREE.Vector3(), N3 = new THREE.Matrix3();
export function makeSolid() {
  const B = new Map(), at = [new THREE.Matrix4()], top = () => at[at.length - 1], bucket = k => { if (!B.has(k)) B.set(k, { P: [], N: [], C: [], I: [], X: [] }); return B.get(k); };
  const add = (g, k, c) => { const b = bucket(std[k] ? 'out' : k in GRAIN ? 'room' : k), out = std[k], kn = INSIDE.indexOf(k), T = top().clone().multiply(M), o = b.P.length / 3, p = g.attributes.position, n = g.attributes.normal; N3.getNormalMatrix(T); col.set(c); for (let i = 0; i < p.count; i++) { p0.fromBufferAttribute(p, i).applyMatrix4(T); b.P.push(p0.x, p0.y, p0.z); n0.fromBufferAttribute(n, i).applyMatrix3(N3).normalize(); b.N.push(n0.x, n0.y, n0.z); b.C.push(col.r, col.g, col.b); if (out) b.X.push(out.roughness, out.metalness || 0); else if (kn >= 0) b.X.push(kn); } if (g.index) for (let i = 0; i < g.index.count; i++) b.I.push(o + g.index.getX(i)); else for (let i = 0; i < p.count; i++) b.I.push(o + i); if (k === 'lamp' && g.type !== 'BoxGeometry') { const m = b.I.length; for (let i = (g.index ? g.index.count : p.count) ; i > 0; i -= 3) b.I.push(b.I[m - i + 1], b.I[m - i], b.I[m - i + 2]); } return api; };      // lamps shine to both sides
  const put = (x, y, z, r) => M.compose(p0.set(x, y, z), Q.setFromEuler(E.set(...(r || [0, 0, 0]))), s0);
  const api = {
    push(x = 0, y = 0, z = 0, r) { put(x, y, z, r); at.push(top().clone().multiply(M)); return api; }, pop() { at.pop(); return api; },
    box(k, c, w, h, d, x, y, z, r) { put(x, y, z, r); return add(new THREE.BoxGeometry(w, h, d), k, c); },
    // a box with soft edges, for seats and cushions
    soft(k, c, w, h, d, x, y, z, r, e = 0.03) { put(x, y, z, r); const g = new THREE.BoxGeometry(w, h, d, 3, 3, 3), p = g.attributes.position, n = g.attributes.normal, H = [w / 2, h / 2, d / 2]; e = Math.min(e, ...H); for (let i = 0; i < p.count; i++) { const q = [p.getX(i), p.getY(i), p.getZ(i)], b = q.map((v, j) => { const u = Math.abs(v) / H[j]; return Math.sign(v) * (u > 0.9 ? H[j] - e : u > 0.2 ? (H[j] - e) : 0); }), o = q.map((v, j) => (Math.abs(Math.abs(v) - H[j]) < 1e-6 ? Math.sign(v) : 0)), l = Math.hypot(...o) || 1; for (let j = 0; j < 3; j++) q[j] = b[j] + o[j] / l * e; p.setXYZ(i, ...q); n.setXYZ(i, o[0] / l, o[1] / l, o[2] / l); } return add(g, k, c); },
    tube(k, c, r1, r2, h, x, y, z, r, n = 14) { put(x, y, z, r); return add(new THREE.CylinderGeometry(r1, r2, h, n), k, c); },
    ball(k, c, r, x, y, z, sy = 1) { put(x, y, z); M.scale(n0.set(1, sy, 1)); return add(new THREE.SphereGeometry(r, 14, 10), k, c); },
    // a plate through four corners, seen from the side where they run anticlockwise
    quad(k, c, a, b, d, e, both) { M.identity(); const g = new THREE.BufferGeometry(), P = both ? [a, b, d, a, d, e, a, d, b, a, e, d] : [a, b, d, a, d, e]; g.setAttribute('position', new THREE.Float32BufferAttribute(P.flat(), 3)); g.computeVertexNormals(); return add(g, k, c); },
    // a wheel standing on the ground
    wheel(r, w, x, z) { return api.tube('rubber', 0x17181a, r, r, w, x, r, z, [0, 0, Math.PI / 2], 20).tube('steel', 0xb9bcc0, r * 0.55, r * 0.55, w * 1.04, x, r, z, [0, 0, Math.PI / 2], 14); },
    done(shadow = true) { const G = new THREE.Group(); for (const [k, b] of B) { const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(b.P, 3)); g.setAttribute('normal', new THREE.Float32BufferAttribute(b.N, 3)); g.setAttribute('color', new THREE.Float32BufferAttribute(b.C, 3)); if (k === 'out') g.setAttribute('rm', new THREE.Float32BufferAttribute(b.X, 2)); if (k === 'room') g.setAttribute('kd', new THREE.Float32BufferAttribute(b.X, 1)); g.setIndex(b.I); const m = new THREE.Mesh(g, matOf(k)); m.castShadow = shadow && k === 'out'; m.receiveShadow = k === 'out'; m.name = 'solid'; G.add(m); } return G; },
  };
  return api;
}
// Many things that stand still, joined into one mesh per material, in the world's own coordinates. Signs keep their own picture and are left out
export function joined(roots) {
  const by = new Map(), m4 = new THREE.Matrix4(), n3 = new THREE.Matrix3(), v = new THREE.Vector3(), out = new THREE.Group(); let box = null;
  const take = (o, W) => { const k = o.material.uuid, g = o.geometry; let b = by.get(k); if (!b) by.set(k, b = { mat: o.material, cast: false, P: [], N: [], C: [], X: [], I: [], name: null }); b.cast = b.cast || o.castShadow; const p = g.attributes.position, n = g.attributes.normal, c = g.attributes.color, x = g.attributes.rm || g.attributes.kd, e = b.P.length / 3; b.name = g.attributes.rm ? 'rm' : g.attributes.kd ? 'kd' : null; n3.getNormalMatrix(W); if (!box) box = [W.elements[12], W.elements[13], W.elements[14]]; for (let i = 0; i < p.count; i++) { v.fromBufferAttribute(p, i).applyMatrix4(W); b.P.push(v.x - box[0], v.y - box[1], v.z - box[2]); v.fromBufferAttribute(n, i).applyMatrix3(n3).normalize(); b.N.push(v.x, v.y, v.z); if (c) b.C.push(c.getX(i), c.getY(i), c.getZ(i)); else b.C.push(1, 1, 1); if (x) for (let q = 0; q < x.itemSize; q++) b.X.push(x.getComponent(i, q)); } for (let i = 0; i < g.index.count; i++) b.I.push(e + g.index.getX(i)); };
  for (const r of roots) { r.updateMatrixWorld(true); (function go(o) { if (!o.visible) return; if (o.isMesh && o.name === 'solid') { if (o.isInstancedMesh) for (let i = 0; i < o.count; i++) { o.getMatrixAt(i, m4); take(o, m4.premultiply(o.matrixWorld)); } else take(o, o.matrixWorld); } o.children.forEach(go); })(r); }
  for (const b of by.values()) { const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(b.P, 3)); g.setAttribute('normal', new THREE.Float32BufferAttribute(b.N, 3)); g.setAttribute('color', new THREE.Float32BufferAttribute(b.C, 3)); if (b.name) g.setAttribute(b.name, new THREE.Float32BufferAttribute(b.X, b.name === 'rm' ? 2 : 1)); g.setIndex(b.I); g.computeBoundingSphere(); const m = new THREE.Mesh(g, b.mat); m.castShadow = b.cast; m.receiveShadow = b.name === 'rm'; m.name = 'solid'; if (box) m.position.set(...box); out.add(m); }
  return out;
}
// flat writing on a plate: signs, gate numbers
export function sign(text, w, h, bg = '#10202c', fg = '#fff', size = 0.7, align = 'center') {
  const c = document.createElement('canvas'), k = Math.min(256, 1024 / w); c.width = Math.round(w * k); c.height = Math.round(h * k); const g = c.getContext('2d'); g.fillStyle = bg; g.fillRect(0, 0, c.width, c.height); g.fillStyle = fg; g.textBaseline = 'middle'; g.textAlign = align; const L = String(text).split('\n'); let f = c.height * size / L.length; g.font = `700 ${f}px "Barlow Semi Condensed",system-ui,sans-serif`; const wide = Math.max(...L.map(t => g.measureText(t).width)); if (wide > c.width * 0.92) { f *= c.width * 0.92 / wide; g.font = `700 ${f}px "Barlow Semi Condensed",system-ui,sans-serif`; } L.forEach((t, i) => g.fillText(t, align === 'left' ? c.width * 0.04 : c.width / 2, c.height * (i + 0.53) / L.length));
  const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = 4; const m = new THREE.MeshBasicMaterial({ map: t, color: 0xffffff }); m.fog = false; m.userData.own = true; mod(m, 'room-sign', sh => { Object.assign(sh.uniforms, ROOM); sh.fragmentShader = sh.fragmentShader.replace('#include <common>', '#include <common>\nuniform float uEx,uLit;uniform vec3 uOut;').replace('#include <opaque_fragment>', 'gl_FragColor=vec4(diffuseColor.rgb*(.75*uLit*uEx+.35*uOut),1.);'); }); return new THREE.Mesh(new THREE.PlaneGeometry(w, h), m);
}
// ---------- places you can walk on that are not the bare ground ----------
// a floor: a frame (x, z, turn, height) with flat or sloping plates in it: [left, right, back, front, height at the back, height at the front].
// u = to the right, v = forward. solids: [left, right, back, front] that stand in the way
export function makeFloor(o) { return { x: 0, y: 0, z: 0, h: 0, plates: [], solids: [], on: true, ...o }; }
export function floorAt(F, x, z, y, step = 0.5) {
  let best = null, by = -1e9; for (const f of F) { if (!f.on) continue; const c = Math.cos(f.h), n = Math.sin(f.h), dx = x - f.x, dz = z - f.z, u = dx * c + dz * n, v = dx * n - dz * c; for (const p of f.plates) if (u >= p[0] && u <= p[1] && v >= p[2] && v <= p[3]) { const g = f.y + p[4] + (p[5] - p[4]) * (v - p[2]) / Math.max(1e-6, p[3] - p[2]); if (g <= y + step && g > by) { by = g; best = f; } } } return best && { y: by, f: best };
}
export function floorBlocks(f, x, z, r) { const c = Math.cos(f.h), n = Math.sin(f.h), dx = x - f.x, dz = z - f.z, u = dx * c + dz * n, v = dx * n - dz * c; for (const p of f.solids) if (u > p[0] - r && u < p[1] + r && v > p[2] - r && v < p[3] + r) return true; return false; }

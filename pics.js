// Picture files for the 3D things. On chips that read ASTC (every iPad, most phones) a helper beside the game squeezes them first: a quarter of the graphics memory, and nothing to see of it.
// Everywhere else, and whenever anything goes wrong, they are loaded the ordinary way.
import * as THREE from 'https://cdnjs.cloudflare.com/ajax/libs/three.js/0.160.0/three.module.min.js';
const tl = new THREE.TextureLoader(), PLAIN = /b77w-print-in|cloud\.webp|detail\.webp|waves\.webp|slope\.webp|cover\.webp/, MAX = 17e6;
export const SMALL = { on: false, did: 0, ms: 0, no: 0 };
export function allow(renderer) { let ok = false; try { ok = renderer.extensions.has('WEBGL_compressed_texture_astc'); } catch (e) { /* then not */ } SMALL.on = ok && !/[?&]plain\b/.test(location.search); return SMALL.on; }
let staff = [], ids = 0, idle = 0, load = 0; const wait = new Map(), queue = [];
function helper() { const w = new Worker(new URL('./squeezer.js', import.meta.url), { type: 'module' }), o = { w, busy: 0 }; w.onmessage = e => { const j = wait.get(e.data.id); if (!j) return; wait.delete(e.data.id); o.busy--; load -= j.px; j.done(e.data); next(); }; w.onerror = () => { staff = staff.filter(q => q !== o); for (const [k, j] of [...wait]) if (j.o === o) { wait.delete(k); load -= j.px; j.done(null); } next(); }; staff.push(o); return o; }
// one big picture at a time, or a few small ones: unpacked they are large for a moment
function next() {
  while (queue.length) { let i = queue.findIndex(j => load + j.px <= MAX); if (i < 0) { if (load) return; i = 0; } let o = staff.filter(q => !q.busy)[0]; if (!o) { if (staff.length >= 3) return; o = helper(); } const [j] = queue.splice(i, 1), id = ++ids; j.o = o; o.busy++; load += j.px; wait.set(id, j); o.w.postMessage({ id, url: j.url, flip: j.flip, srgb: j.srgb }); }
  clearTimeout(idle); if (!wait.size) idle = setTimeout(() => { if (wait.size || queue.length) return; for (const o of staff) o.w.terminate(); staff = []; }, 6000);
}
const BIG = /-in\.webp|c172-fus\.webp|f35-skin|b789-hull|a225-hull|conc-hull|mig29-skin/;
function small(url, srgb, flip) { return new Promise(done => { const far = new URL(url, location.href).href, t = performance.now(); queue.push({ url: far, srgb, flip, px: BIG.test(url) ? 16e6 : 4.2e6, done: r => { if (!r || !r.data) { SMALL.no++; if (r && r.bad && !SMALL.bad) SMALL.bad = r.bad; done(null); return; } SMALL.did++; if (r.why) SMALL.odd = r.why; SMALL.ms += performance.now() - t; done(r); } }); next(); }); }
export function wrap(r, srgb) { const T = new THREE.CompressedTexture(r.sizes.map(([from, n, w, h]) => ({ data: new Uint8Array(r.data.buffer, from, n), width: w, height: h })), r.sizes[0][2], r.sizes[0][3], THREE.RGBA_ASTC_4x4_Format); T.colorSpace = srgb ? THREE.SRGBColorSpace : THREE.NoColorSpace; T.magFilter = THREE.LinearFilter; T.minFilter = THREE.LinearMipmapLinearFilter; T.needsUpdate = true; T.onUpdate = () => { T.onUpdate = null; for (const m of T.mipmaps) m.data = null; }; return T; }
// o: { srgb, clamp, flip, aniso }. Gives the texture, or null when the file is missing
export async function pic(url, o = {}) {
  const set = t => { t.wrapS = t.wrapT = o.clamp ? THREE.ClampToEdgeWrapping : THREE.RepeatWrapping; t.anisotropy = o.aniso || 1; return t; };
  if (SMALL.on && !PLAIN.test(url)) { const r = await small(url, !!o.srgb, o.flip !== false).catch(() => null); if (r) return set(wrap(r, o.srgb)); }
  return new Promise(done => tl.load(url, t => { t.colorSpace = o.srgb ? THREE.SRGBColorSpace : THREE.NoColorSpace; if (o.flip === false) t.flipY = false; set(t); done(t); }, undefined, () => done(null)));
}

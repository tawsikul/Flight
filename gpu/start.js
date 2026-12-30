// Starts the WebGPU engine: the translator for the shaders, the store of shaders and pipelines that are known already, and the graphics object three.js draws with.
import { openGPU } from './gpu.js';
import init, * as naga from './naga.js';
import { makeBuilder } from './build.js';

// What this device had to build by itself last time is kept on it, so it is ready before it is needed
const DB = 'flight-gpu', VER = 1;
const base = () => new Promise((ok, no) => { const r = indexedDB.open(DB, VER); r.onupgradeneeded = () => { r.result.createObjectStore('kv'); }; r.onsuccess = () => ok(r.result); r.onerror = () => no(r.error); });
const get = async k => { const d = await base(); try { return await new Promise((ok, no) => { const r = d.transaction('kv').objectStore('kv').get(k); r.onsuccess = () => ok(r.result); r.onerror = () => no(r.error); }); } finally { d.close(); } };
const put = async (k, v) => { const d = await base(); try { await new Promise((ok, no) => { const t = d.transaction('kv', 'readwrite'); t.objectStore('kv').put(v, k); t.oncomplete = ok; t.onerror = () => no(t.error); }); } finally { d.close(); } };
const soon = (p, ms, other) => Promise.race([p.catch(() => other), new Promise(r => setTimeout(r, ms, other))]);

// the shaders share most of their lines: every line is there once, and a shader is a row of steps through them ("a" = four times one on)
function unpack(S, cache) { const L = S.lines.split('\n'); for (const k in S.words) { let p = 0, t = ''; for (const q of S.words[k].split(' ')) { if (q === 'a') for (let i = 0; i < 4; i++) t += L[++p] + '\n'; else t += L[p += +q] + '\n'; } cache.set(k, t); } }
export async function openEngine(canvas) {
  if (/[?&]rec\b/.test(location.search)) await import('./rec.js');      // for tests only
  if (!navigator.gpu) throw Error('this browser has no WebGPU');
  // seed.json: every shader and pipeline the game was seen to use while it was tested
  const seed = soon(fetch(new URL('seed.json', import.meta.url)).then(r => (r.ok ? r.json() : null)), 9000, null), own = soon(get('own'), 1500, null);
  await init({ module_or_path: new URL('naga_bg.wasm', import.meta.url) });
  const words = (src, stage) => { const m = naga.parseGlsl(src, { stage }); try { const i = naga.validate(m); try { return naga.writeWgsl(m, i); } finally { i.free(); } } finally { m.free(); } };
  const cache = new Map(), S = await seed, O = await own; if (S) unpack(S, cache); const stamp = S ? S.stamp : ''; if (O && O.stamp === stamp) for (const k in O.words) cache.set(k, O.words[k]);
  const gl = await openGPU(canvas, words, { cache }), pipes = S ? S.pipes : []; gl.known = [...pipes, ...(O && O.stamp === stamp ? O.pipes.map(t => [t, '', 7]) : [])];
  // [recipe, for each plane the first situation that needs it, the picture qualities it was seen with as bits]
  // situations: 0 at the stand, 1 on the runway and in the air, 2 the other cameras, 3 night, 4 weather, 5 weather at night, 6 on foot, 7 effects, 8 a lighter picture, 9 not with this plane. An 'e' at the end: only over the real Earth
  const at = S && S.planes || []; gl.builder = makeBuilder(gl); gl.list = (plane, lev, tags) => { const i = at.indexOf(plane); return gl.known.filter(([, d, l, x]) => { if (!(l & lev)) return false; if (x) return !tags || tags.includes(x); const g = !d ? 0 : i < 0 ? Math.min(...d) : +d[i]; return g < 9 && (!tags || tags.includes(g)); }).map(q => q[0]); }; gl.miss = (plane, lev, tags) => gl.list(plane, lev, tags).filter(t => !gl.ready.has(t));
  gl.keep = async () => { if (!gl.late.length) return; const w = {}, had = O && O.stamp === stamp ? O : { words: {}, pipes: [] }; const all = new Set([...had.pipes, ...gl.late]); for (const t of all) { const R = JSON.parse(t); for (const k of [R.v, R.f]) if (!(S && S.words[k]) && cache.has(k)) w[k] = cache.get(k); } if (all.size > 600) return; try { await put('own', { stamp, words: w, pipes: [...all] }); } catch (e) { /* no room: it is built again next time */ } };
  setInterval(() => gl.pulse(), 1000);
  gl.slow = gl.apple;      // everything until the first picture goes in small steps as well
  return gl;
}

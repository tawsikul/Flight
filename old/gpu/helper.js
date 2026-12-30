// A helper on its own thread with its own line to the graphics chip. It builds a pipeline first; the system remembers the result,
// so the engine gets the same one almost for free, and its own line, the one that draws the picture, is not held up.
import { cook } from './cook.js';
let K = null;
self.onmessage = async e => {
  const m = e.data;
  if (m.start) {
    try { const ad = await navigator.gpu.requestAdapter({ powerPreference: 'high-performance' }); let dev; try { dev = await ad.requestDevice({ requiredFeatures: m.feats, requiredLimits: m.want }); } catch { dev = await ad.requestDevice(); } K = { dev, cfmt: m.cfmt, opt: { cache: new Map() }, mods: new Map(), g0L: new Map(), g1L: new Map() }; dev.lost.then(() => { K = null; }); self.postMessage({ up: true }); } catch (x) { self.postMessage({ down: String(x && x.message || x) }); }
    return;
  }
  const t = performance.now(); let ok = false;
  try { const R = JSON.parse(m.r); K.opt.cache.set(R.v, m.v); K.opt.cache.set(R.f, m.f); K.dev.pushErrorScope('validation'); let P = null; try { P = await cook(K, R, true); } finally { ok = !(await K.dev.popErrorScope()) && !!P; } } catch { ok = false; }
  self.postMessage({ n: m.n, ok, ms: performance.now() - t });
};

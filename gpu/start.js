// Starts the WebGPU engine: the translator for the shaders, and the graphics object three.js draws with.
import { openGPU } from './gpu.js';
import init, * as naga from './naga.js';
export async function openEngine(canvas) {
  if (!navigator.gpu) throw Error('this browser has no WebGPU');
  await init({ module_or_path: new URL('naga_bg.wasm', import.meta.url) });
  const words = (src, stage) => { const m = naga.parseGlsl(src, { stage }); try { const i = naga.validate(m); try { return naga.writeWgsl(m, i); } finally { i.free(); } } finally { m.free(); } };
  return openGPU(canvas, words, { cache: new Map() });
}

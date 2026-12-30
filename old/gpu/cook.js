// Builds one pipeline from its recipe. The engine uses this, and so do its helpers, so both build exactly the same thing.
// k: { dev, cfmt, opt: { cache }, mods, g0L, g1L }
export const lay0 = (k, n) => { let l = k.g0L.get(n); if (!l) k.g0L.set(n, l = k.dev.createBindGroupLayout({ entries: [{ binding: 0, visibility: 3, buffer: { hasDynamicOffset: true, minBindingSize: n } }] })); return l; };
// which pictures a program looks at, as a layout. The same kinds always give the same object
export const lay1 = (k, kinds) => { let l = k.g1L.get(kinds); if (!l) k.g1L.set(kinds, l = k.dev.createBindGroupLayout({ entries: kinds.split(' ').flatMap((q, i) => { const [f, vis, dim] = q.split(':'); return [{ binding: i * 2, visibility: +vis, texture: { sampleType: f === 'f' ? 'float' : 'unfilterable-float', viewDimension: dim } }, { binding: i * 2 + 1, visibility: +vis, sampler: { type: f === 'f' ? 'filtering' : 'non-filtering' } }]; }) })); return l; };
export const mod = (k, key, name) => { let m = k.mods.get(key); if (!m) k.mods.set(key, m = k.dev.createShaderModule({ label: name, code: 'diagnostic(off, derivative_uniformity);\n' + k.opt.cache.get(key) })); return m; };
export function cook(k, R, later) {
  const G = [lay0(k, R.u)]; if (R.k) G.push(lay1(k, R.k)); const d = { label: R.n, layout: k.dev.createPipelineLayout({ bindGroupLayouts: G }), vertex: { module: mod(k, R.v, R.n), entryPoint: 'main', buffers: R.b }, fragment: { module: mod(k, R.f, R.n), entryPoint: 'main', targets: R.c.map(t => ({ ...t, format: t.format === 'canvas' ? k.cfmt : t.format })) }, primitive: R.p, depthStencil: R.d || undefined, multisample: R.m };
  return later ? k.dev.createRenderPipelineAsync(d) : k.dev.createRenderPipeline(d);
}

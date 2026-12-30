// For tests only (?rec in the address): writes down every batch of work sent to the graphics chip, how big it was and how long the chip needed.
// Safari ends its graphics process when one batch is not finished 3 seconds after it was sent, waiting time included
export const rec = window.__rec = { t0: performance.now(), L: [], say: '' };
const now = () => Math.round(performance.now() - rec.t0), fresh = () => ({ up: 0, tx: 0, bf: 0, pipe: 0, pms: 0, pass: 0, draw: 0, px: 0, tri: 0, tag: '' }); let c = fresh();
const wrap = (P, k, f) => { const o = P[k]; P[k] = function (...a) { return f.call(this, o, a); }; };
wrap(GPUQueue.prototype, 'writeTexture', function (o, a) { const d = a[1]; c.up += (d.byteLength || 0) / 1024; c.tx++; return o.apply(this, a); });
wrap(GPUQueue.prototype, 'writeBuffer', function (o, a) { const d = a[2]; c.up += (a[4] !== undefined ? a[4] * (d.BYTES_PER_ELEMENT || 1) : d.byteLength) / 1024; c.bf++; return o.apply(this, a); });
wrap(GPUQueue.prototype, 'copyExternalImageToTexture', function (o, a) { const s = a[2]; c.up += (s.width || s[0] || 0) * (s.height || s[1] || 0) * 4 / 1024; c.tx++; return o.apply(this, a); });
wrap(GPUQueue.prototype, 'submit', function (o, a) { const r = o.apply(this, a), e = { t: now(), ...c, up: Math.round(c.up), pms: Math.round(c.pms), n: a[0].length, done: 0 }; c = fresh(); rec.L.push(e); if (rec.L.length > 3000) rec.L.splice(0, 1000); this.onSubmittedWorkDone().then(() => { e.done = now(); }, () => { e.done = -now(); }); return r; });
for (const k of ['createRenderPipeline', 'createShaderModule']) wrap(GPUDevice.prototype, k, function (o, a) { const t = performance.now(), r = o.apply(this, a); c.pms += performance.now() - t; if (k[6] === 'R') c.pipe++; return r; });
wrap(GPUCommandEncoder.prototype, 'beginRenderPass', function (o, a) { c.pass++; return o.apply(this, a); });
wrap(GPURenderPassEncoder.prototype, 'draw', function (o, a) { c.draw++; c.tri += a[0] / 3 * (a[1] || 1); return o.apply(this, a); });
wrap(GPURenderPassEncoder.prototype, 'drawIndexed', function (o, a) { c.draw++; c.tri += a[0] / 3 * (a[1] || 1); return o.apply(this, a); });
// the batches the chip needed longest for, and what was still waiting
rec.slow = (ms = 250, n = 40) => { const L = rec.L, t = now(); let was = 0; const o = []; for (const e of L) { const end = e.done > 0 ? e.done : t, run = end - Math.max(e.t, was); if (e.done > 0) was = Math.max(was, e.done); if (end - e.t > ms) o.push([e.t, end - e.t, run, e.done > 0 ? '' : e.done < 0 ? 'LOST' : 'WAITS', `${e.up} KB in ${e.tx}+${e.bf}`, `${e.pass} passes ${e.draw} draws ${Math.round(e.tri / 1000)}k tri`, `${e.pipe} built ${e.pms} ms`]); } return { of: L.length, last: L.length ? L[L.length - 1].t : 0, now: t, list: o.slice(0, n) }; };

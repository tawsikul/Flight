// Bakes the browser game's clear skies (the sums of skyTexture() in gfx.js, unchanged) for a list of sun heights, sun due north (az 0).
// node sky_bake.mjs out.bin   -> uint32 n, then n x (float32 el, float32 dust, 192*64*3 float16)
import fs from 'fs';
const RE = 6371e3, RA = 6471e3, BR = [5.8e-6, 13.5e-6, 33.1e-6], BO = [0.65e-6, 1.88e-6, 0.085e-6];
const hit = (o, d, r) => { const b = o[0] * d[0] + o[1] * d[1] + o[2] * d[2], c = o[0] ** 2 + o[1] ** 2 + o[2] ** 2 - r * r, q = b * b - c; return q < 0 ? -1 : -b + Math.sqrt(q); };
function depth(o, d, n) { const L = hit(o, d, RA), s = L / n; let r = 0, m = 0, z = 0;
  for (let i = 0; i < n; i++) { const t = (i + 0.5) * s, h = Math.hypot(o[0] + d[0] * t, o[1] + d[1] * t, o[2] + d[2] * t) - RE; if (h < 0) return null; r += Math.exp(-h / 8000); m += Math.exp(-h / 1200); z += Math.max(0, 1 - Math.abs(h - 25000) / 15000); }
  return [r * s, m * s, z * s]; }
function raw(dir, dust) { const W = 192, H = 128, out = new Float32Array(192 * 64 * 3), g = 0.78, o = [0, RE + 200, 0];
  for (let j = 0; j < H / 2; j++) { const y = Math.max(((j + 0.5) / (H / 2)) ** 2, 0.0008), cy = Math.sqrt(1 - y * y);
    for (let i = 0; i < W; i++) { const a = ((i + 0.5) / W - 0.5) * 2 * Math.PI, d = [Math.cos(a) * cy, y, Math.sin(a) * cy], mu = d[0] * dir[0] + d[1] * dir[1] + d[2] * dir[2];
      const pr = 0.0596831 * (1 + mu * mu), pm = 0.1193662 * ((1 - g * g) * (1 + mu * mu)) / ((2 + g * g) * (1 + g * g - 2 * g * mu) ** 1.5);
      const L = hit(o, d, RA), n = 14, c = [0, 0, 0], at = (j * W + i) * 3; let r = 0, m = 0, z = 0, t0 = 0;
      for (let k = 0; k < n; k++) { const t1 = L * ((k + 1) / n) ** 2, t = (t0 + t1) / 2, s = t1 - t0; t0 = t1;
        const p = [o[0] + d[0] * t, o[1] + d[1] * t, o[2] + d[2] * t], h = Math.hypot(...p) - RE, er = Math.exp(-h / 8000) * s, em = Math.exp(-h / 1200) * s; r += er; m += em; z += Math.max(0, 1 - Math.abs(h - 25000) / 15000) * s;
        const q = depth(p, dir, 5);
        for (let x = 0; x < 3; x++) { const view = Math.exp(-(BR[x] * r + dust * 1.1 * m + BO[x] * z)), sun = q ? Math.exp(-(BR[x] * q[0] + dust * 1.1 * q[1] + BO[x] * q[2])) : 0;
          c[x] += view * (sun * (BR[x] * er * pr + dust * em * pm) + (BR[x] * er + dust * em) * 0.0265 * Math.max(0.03, dir[1] + 0.12) * Math.exp(-(BR[x] * 9000))); } }
      for (let x = 0; x < 3; x++) out[at + x] = c[x]; } }
  return out; }
const STEPS = [[-7, 6e-6], [-4, 6e-6], [-1.5, 6e-6], [2, 7e-6], [5.5, 8e-6], [12, 7e-6], [24, 6e-6], [56, 4e-6]];
const dustAt = el => { const e = Math.min(56, el); let i = 1; while (STEPS[i][0] < e) i++; const a = STEPS[i - 1], b = STEPS[i], k = Math.max(0, (e - a[0]) / (b[0] - a[0])); return a[1] + (b[1] - a[1]) * k; };
const ELS = [-7, -5.5, -4, -2.75, -1.5, 0.25, 2, 3.75, 5.5, 8.5, 12, 16, 20, 24, 30, 36, 42, 49, 56], list = ELS.map(e => [e, dustAt(e)]); list.push([40, 3e-6]);      // the last one is the moonlit night
const f16 = new Float32Array(1), u32 = new Uint32Array(f16.buffer);
const half = v => { f16[0] = v; const x = u32[0], s = (x >> 16) & 0x8000; let e = ((x >> 23) & 0xff) - 112, m = x & 0x7fffff; if (e <= 0) { if (e < -10) return s; m = (m | 0x800000) >> (1 - e); return s | ((m + 0x1000) >> 13); } if (e >= 31) return s | 0x7c00; return (s | (e << 10) | (m >> 13)) + ((m & 0x1000) ? 1 : 0); };
const bufs = [Buffer.alloc(4)]; bufs[0].writeUInt32LE(list.length, 0);
for (const [el, dust] of list) { const e = el * Math.PI / 180, dir = [0, Math.sin(e), -Math.cos(e)], r = raw(dir, dust), b = Buffer.alloc(8 + r.length * 2); b.writeFloatLE(el, 0); b.writeFloatLE(dust, 4); let mx = 0; for (let i = 0; i < r.length; i++) { b.writeUInt16LE(half(r[i]), 8 + i * 2); mx = Math.max(mx, r[i]); } bufs.push(b); console.log(el, dust.toExponential(2), 'max', mx.toFixed(4), 'zenith', r[(63 * 192 + 0) * 3 + 2].toFixed(5)); }
fs.writeFileSync(process.argv[2], Buffer.concat(bufs));

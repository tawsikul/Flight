// Pictures made four times smaller for the graphics chip, on the device itself: ASTC, blocks of 4 x 4 dots in 16 bytes. Every iPad and most phones read it directly,
// so it stays that small in memory. One line of colours per block with eight steps between its two ends, or four steps where the water mask changes inside the block
const S2L = new Float32Array(256), L2S = new Uint8Array(4097); for (let i = 0; i < 256; i++) { const c = i / 255; S2L[i] = c <= 0.04045 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4; } for (let i = 0; i <= 4096; i++) { const c = i / 4096; L2S[i] = Math.round(255 * (c <= 0.0031308 ? c * 12.92 : 1.055 * c ** (1 / 2.4) - 0.055)); }
const T8 = new Float32Array(8), T4 = new Float32Array(4); for (let i = 0; i < 8; i++) { const v = i << 3 | i; T8[i] = (v > 32 ? v + 1 : v) / 64; } for (let i = 0; i < 4; i++) { const v = i << 4 | i << 2 | i; T4[i] = (v > 32 ? v + 1 : v) / 64; }
const R3 = [0, 4, 2, 6, 1, 5, 3, 7], R2 = [0, 2, 1, 3], P = new Float32Array(64), Wt = new Uint8Array(16), E0 = new Float32Array(4), E1 = new Float32Array(4), A0 = new Int32Array(4), A1 = new Int32Array(4);
const clamp8 = v => (v < 0 ? 0 : v > 255 ? 255 : Math.round(v));
function block(o, at, n) {      // n: 3 or 4 colours. The dots are in P, four numbers each
  let m0 = 0, m1 = 0, m2 = 0, m3 = 0; for (let i = 0; i < 64; i += 4) { m0 += P[i]; m1 += P[i + 1]; m2 += P[i + 2]; m3 += P[i + 3]; } m0 /= 16; m1 /= 16; m2 /= 16; m3 /= 16;
  let c00 = 0, c01 = 0, c02 = 0, c11 = 0, c12 = 0, c22 = 0, c03 = 0, c13 = 0, c23 = 0, c33 = 0;
  for (let i = 0; i < 64; i += 4) { const a = P[i] - m0, b = P[i + 1] - m1, c = P[i + 2] - m2, d = P[i + 3] - m3; c00 += a * a; c01 += a * b; c02 += a * c; c11 += b * b; c12 += b * c; c22 += c * c; if (n > 3) { c03 += a * d; c13 += b * d; c23 += c * d; c33 += d * d; } }
  // the direction in which the colours differ most
  let x = c00 + 1e-3, y = c01 + 1e-3, z = c02 + 1e-3, w = c03; if (c11 > c00 && c11 >= c22 && c11 >= c33) { x = c01; y = c11; z = c12; w = c13; } else if (c22 > c00 && c22 > c11 && c22 >= c33) { x = c02; y = c12; z = c22; w = c23; } else if (c33 > c00 && c33 > c11 && c33 > c22) { x = c03; y = c13; z = c23; w = c33; }
  for (let k = 0; k < 3; k++) { const a = c00 * x + c01 * y + c02 * z + c03 * w, b = c01 * x + c11 * y + c12 * z + c13 * w, c = c02 * x + c12 * y + c22 * z + c23 * w, d = c03 * x + c13 * y + c23 * z + c33 * w, l = Math.max(Math.abs(a), Math.abs(b), Math.abs(c), Math.abs(d)); if (l < 1e-6) break; x = a / l; y = b / l; z = c / l; w = d / l; }
  const l = Math.sqrt(x * x + y * y + z * z + w * w) || 1; x /= l; y /= l; z /= l; w /= l; if (x + y + z < 0) { x = -x; y = -y; z = -z; w = -w; }
  let lo = 1e9, hi = -1e9; for (let i = 0; i < 64; i += 4) { const t = (P[i] - m0) * x + (P[i + 1] - m1) * y + (P[i + 2] - m2) * z + (P[i + 3] - m3) * w; if (t < lo) lo = t; if (t > hi) hi = t; }
  const N = n > 3 ? 3 : 7, T = n > 3 ? T4 : T8; E0[0] = m0 + lo * x; E0[1] = m1 + lo * y; E0[2] = m2 + lo * z; E0[3] = m3 + lo * w; E1[0] = m0 + hi * x; E1[1] = m1 + hi * y; E1[2] = m2 + hi * z; E1[3] = m3 + hi * w;
  for (let k = 0; ; k++) {
    for (let c = 0; c < 4; c++) { A0[c] = clamp8(E0[c]); A1[c] = clamp8(E1[c]); } const d0 = A1[0] - A0[0], d1 = A1[1] - A0[1], d2 = A1[2] - A0[2], d3 = n > 3 ? A1[3] - A0[3] : 0, dd = d0 * d0 + d1 * d1 + d2 * d2 + d3 * d3;
    if (dd < 1) { Wt.fill(0); break; } let aa = 0, ab = 0, bb = 0, p0 = 0, p1 = 0, p2 = 0, p3 = 0, q0 = 0, q1 = 0, q2 = 0, q3 = 0;
    for (let i = 0; i < 16; i++) { const j = i * 4, r = P[j], g = P[j + 1], b = P[j + 2], a = P[j + 3]; let t = ((r - A0[0]) * d0 + (g - A0[1]) * d1 + (b - A0[2]) * d2 + (n > 3 ? (a - A0[3]) * d3 : 0)) / dd * N + 0.5; t = t < 0 ? 0 : t > N ? N : t | 0; Wt[i] = t; const f = T[t], e = 1 - f; aa += e * e; ab += e * f; bb += f * f; p0 += e * r; p1 += e * g; p2 += e * b; p3 += e * a; q0 += f * r; q1 += f * g; q2 += f * b; q3 += f * a; }
    if (k) break; const D = aa * bb - ab * ab; if (Math.abs(D) < 1e-4) break;      // with the steps fixed, the best two ends can be worked out exactly
    E0[0] = (p0 * bb - q0 * ab) / D; E0[1] = (p1 * bb - q1 * ab) / D; E0[2] = (p2 * bb - q2 * ab) / D; E1[0] = (q0 * aa - p0 * ab) / D; E1[1] = (q1 * aa - p1 * ab) / D; E1[2] = (q2 * aa - p2 * ab) / D; if (n > 3) { E0[3] = (p3 * bb - q3 * ab) / D; E1[3] = (q3 * aa - p3 * ab) / D; }
  }
  let a = A0, b = A1, turn = 0; if (b[0] + b[1] + b[2] < a[0] + a[1] + a[2]) { a = A1; b = A0; turn = N; }
  // the 128 bits: kind of block, kind of colour, the two ends, and from the other side backwards the steps
  const kind = n > 3 ? 12 : 8; let w0 = (n > 3 ? 0x42 : 0x53) | kind << 13, w1 = 0, w2 = 0, w3 = 0, bit = 17; for (let c = 0; c < n; c++) for (let e = 0; e < 2; e++) { const v = e ? b[c] : a[c], i = bit >> 5, s = bit & 31; if (i === 0) { w0 |= v << s; if (s > 24) w1 |= v >>> (32 - s); } else if (i === 1) { w1 |= v << s; if (s > 24) w2 |= v >>> (32 - s); } else w2 |= v << s; bit += 8; }
  if (n > 3) { for (let i = 0; i < 16; i++) { const v = R2[turn ? 3 - Wt[i] : Wt[i]], p = 126 - i * 2; w3 |= v << (p - 96); } }
  else for (let i = 0; i < 16; i++) { const v = R3[turn ? 7 - Wt[i] : Wt[i]], p = 125 - i * 3; if (p >= 96) w3 |= v << (p - 96); else if (p > 93) { w3 |= v >>> (96 - p); w2 |= v << (p - 64); } else w2 |= v << (p - 64); }
  o[at] = w0; o[at + 1] = w1; o[at + 2] = w2; o[at + 3] = w3;
}
// d: dots, four bytes each. Gives all sizes down to one dot in one piece: { data, sizes: [[from, bytes, w, h], ...] }
export function squeeze(d, w, h, srgb = true) {
  const sizes = []; let n = 0; for (let a = w, b = h; ; a = Math.max(1, a >> 1), b = Math.max(1, b >> 1)) { const m = Math.ceil(a / 4) * Math.ceil(b / 4) * 16; sizes.push([n, m, a, b]); n += m; if (a === 1 && b === 1) break; }
  const data = new Uint8Array(n), o = new Int32Array(data.buffer);
  for (let l = 0; l < sizes.length; l++) {
    const [from, , a, b] = sizes[l]; if (l) { const [, , pa, pb] = sizes[l - 1], q = new Uint8ClampedArray(a * b * 4); for (let y = 0; y < b; y++) for (let x = 0; x < a; x++) { const x0 = Math.min(pa - 1, x * 2), x1 = Math.min(pa - 1, x * 2 + 1), y0 = Math.min(pb - 1, y * 2) * pa, y1 = Math.min(pb - 1, y * 2 + 1) * pa, i0 = (y0 + x0) * 4, i1 = (y0 + x1) * 4, i2 = (y1 + x0) * 4, i3 = (y1 + x1) * 4, t = (y * a + x) * 4; for (let c = 0; c < 3; c++) q[t + c] = srgb ? L2S[(S2L[d[i0 + c]] + S2L[d[i1 + c]] + S2L[d[i2 + c]] + S2L[d[i3 + c]]) * 1024 + 0.5 | 0] : (d[i0 + c] + d[i1 + c] + d[i2 + c] + d[i3 + c] + 2) >> 2; q[t + 3] = (d[i0 + 3] + d[i1 + 3] + d[i2 + 3] + d[i3 + 3] + 2) >> 2; } d = q; }
    let at = from / 4; for (let y = 0; y < b; y += 4) for (let x = 0; x < a; x += 4) { let k = 0, all = 255; for (let j = 0; j < 4; j++) { const r = Math.min(b - 1, y + j) * a; for (let i = 0; i < 4; i++) { const s = (r + Math.min(a - 1, x + i)) * 4; P[k++] = d[s]; P[k++] = d[s + 1]; P[k++] = d[s + 2]; const v = d[s + 3]; P[k++] = v; all &= v; } } block(o, at, all === 255 ? 3 : 4); at += 4; }
  }
  return { data, sizes };
}

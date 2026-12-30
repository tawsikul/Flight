// Speech made small enough to go through the relay: 8,000 samples a second, four bits each (IMA ADPCM). Every packet can be read on its own.
const ST = [7, 8, 9, 10, 11, 12, 13, 14, 16, 17, 19, 21, 23, 25, 28, 31, 34, 37, 41, 45, 50, 55, 60, 66, 73, 80, 88, 97, 107, 118, 130, 143, 157, 173, 190, 209, 230, 253, 279, 307, 337, 371, 408, 449, 494, 544, 598, 658, 724, 796, 876, 963, 1060, 1166, 1282, 1411, 1552, 1707, 1878, 2066, 2272, 2499, 2749, 3024, 3327, 3660, 4026, 4428, 4871, 5358, 5894, 6484, 7132, 7845, 8630, 9493, 10442, 11487, 12635, 13899, 15289, 16818, 18500, 20350, 22385, 24623, 27086, 29794, 32767], IX = [-1, -1, -1, -1, 2, 4, 6, 8];
const lim = (x, a, b) => (x < a ? a : x > b ? b : x);
function turn(S, n) { const st = ST[S.i]; let d = st >> 3; if (n & 4) d += st; if (n & 2) d += st >> 1; if (n & 1) d += st >> 2; S.p = lim(S.p + (n & 8 ? -d : d), -32768, 32767); S.i = lim(S.i + IX[n & 7], 0, 88); return S.p; }
// S: what the coder remembers from one packet to the next
export function squeeze(f32, S) {
  const n = f32.length & ~1, o = new Uint8Array(3 + n / 2); o[0] = S.p & 255; o[1] = (S.p >> 8) & 255; o[2] = S.i; for (let k = 0; k < n; k++) { const st = ST[S.i]; let d = Math.round(lim(f32[k], -1, 1) * 32767) - S.p, c = 0; if (d < 0) { c = 8; d = -d; } if (d >= st) { c |= 4; d -= st; } if (d >= st >> 1) { c |= 2; d -= st >> 1; } if (d >= st >> 2) c |= 1; turn(S, c); if (k & 1) o[3 + (k >> 1)] |= c << 4; else o[3 + (k >> 1)] = c; }
  let t = ''; for (const b of o) t += String.fromCharCode(b); return btoa(t);
}
export function open(text, most = 2400) {
  if (typeof text !== 'string' || text.length > most || text.length < 8) return null; let t; try { t = atob(text); } catch (e) { return null; } const S = { p: (t.charCodeAt(0) | t.charCodeAt(1) << 8) << 16 >> 16, i: lim(t.charCodeAt(2), 0, 88) }, o = new Float32Array((t.length - 3) * 2); for (let k = 0; k < o.length; k++) { const b = t.charCodeAt(3 + (k >> 1)); o[k] = turn(S, k & 1 ? b >> 4 : b & 15) / 32768; } return o;
}

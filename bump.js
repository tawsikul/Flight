// Planes that touch. Each player's game works out what happens to its own plane; the one that notices first tells the other,
// so both feel the same knock even when the internet is a little behind.
import { SHAPES } from './shapes.js';
import { rot, rotInv } from './phys.js';
const clamp = (x, a, b) => (x < a ? a : x > b ? b : x), cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]], dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2], len = a => Math.hypot(a[0], a[1], a[2]);
export const PARTS = ['Left wing', 'Right wing', 'Tail', 'Engine'], TOUGH = 25;      // joules for each kilogram of plane that wreck it: two equal planes meeting at 10 m/s

const A3 = new Float32Array(1500), B3 = new Float32Array(1500);
function place(S, q, d, far, out) { // the balls that could touch, turned the way the plane is turned
  let n = 0; const [x, y, z, w] = q, m0 = 1 - 2 * (y * y + z * z), m1 = 2 * (x * y - w * z), m2 = 2 * (x * z + w * y), m3 = 2 * (x * y + w * z), m4 = 1 - 2 * (x * x + z * z), m5 = 2 * (y * z - w * x), m6 = 2 * (x * z - w * y), m7 = 2 * (y * z + w * x), m8 = 1 - 2 * (x * x + y * y), P = S.p;
  for (let i = 0; i < P.length; i += 3) { const a = P[i] / 100, b = P[i + 1] / 100, c = P[i + 2] / 100, X = m0 * a + m1 * b + m2 * c + d[0], Y = m3 * a + m4 * b + m5 * c + d[1], Z = m6 * a + m7 * b + m8 * c + d[2], ex = X - far[0], ey = Y - far[1], ez = Z - far[2]; if (ex * ex + ey * ey + ez * ez < far[3]) { out[n++] = X; out[n++] = Y; out[n++] = Z; } } return n;
}
// where two planes overlap, seen from the middle of the first: n = the way out for the first, c = the spot, pen = how deep
export function meet(ida, pa, qa, idb, pb, qb) {
  const S = SHAPES[ida], T = SHAPES[idb]; if (!S || !T) return null; const d = [pb[0] - pa[0], pb[1] - pa[1], pb[2] - pa[2]], D = len(d); if (D > S.reach + T.reach) return null;
  const na = place(S, qa, [0, 0, 0], [...d, (T.reach + S.r) ** 2], A3); if (!na) return null; const nb = place(T, qb, d, [0, 0, 0, (S.reach + T.r) ** 2], B3), R = S.r + T.r, R2 = R * R; let W = 0, pen = 0, nx = 0, ny = 0, nz = 0, cx = 0, cy = 0, cz = 0;
  for (let i = 0; i < na; i += 3) for (let j = 0; j < nb; j += 3) { const x = A3[i] - B3[j], y = A3[i + 1] - B3[j + 1], z = A3[i + 2] - B3[j + 2], q = x * x + y * y + z * z; if (q >= R2) continue; const l = Math.sqrt(q) || 1e-6, p = R - l, u = p / l; W += p; if (p > pen) pen = p; nx += x * u; ny += y * u; nz += z * u; const f = T.r / R; cx += (B3[j] + x * f) * p; cy += (B3[j + 1] + y * f) * p; cz += (B3[j + 2] + z * f) * p; }
  if (!W) return null; const l = Math.hypot(nx, ny, nz); return { n: l > W * 0.05 ? [nx / l, ny / l, nz / l] : D > 0.1 ? [-d[0] / D, -d[1] / D, -d[2] / D] : [0, 1, 0], c: [cx / W, cy / W, cz / W], pen };
}
// a knock on my own plane: J = push (newton seconds), at = where, from the middle of the plane. All in world directions
export function knock(s, J, at) { const P = s.P, L = rotInv(s.q, cross(at, J)), I = [P.Ix, P.Iy, P.Iz], k = [0, 1, 2].map(i => clamp(L[i] / I[i], -2.6, 2.6)); for (let i = 0; i < 3; i++) { s.v[i] += clamp(J[i] / P.mass, -60, 60); s.w[i] += k[i]; } }
export const partAt = (P, l) => (l[2] > P.length * 0.27 ? 2 : Math.abs(l[0]) > P.span * 0.16 ? (l[0] < 0 ? 0 : 1) : 3);

export function makeBump({ s, plane, planes, felt }) {
  const seen = new Map(); let quiet = 0, id = Math.floor(Math.random() * 1e6), out = null, outT = 0;
  // energy: joules shared in the hit. Gives what broke
  function hurt(J, at, energy, d) {
    const P = plane(), e = energy / P.mass, hit = Math.sqrt(e / TOUGH), part = partAt(P, rotInv(s.q, at)); knock(s, J, at); let gone = false, more = 0; if (hit > 0.07) { more = hit; s.dmg[part] = Math.min(1, s.dmg[part] + hit); gone = s.dmg[part] >= 1; }
    if (gone && !s.crashed) { s.fall = true; for (let i = 0; i < 3; i++) s.w[i] = clamp(s.w[i] + (Math.random() - 0.5) * 3, -4, 4); } felt({ d, part, hit: more, gone, at: [s.p[0] + at[0], s.p[1] + at[1], s.p[2] + at[2]], force: hit });
  }
  function check(k, d, pb, qb, now, dt) {
    let m = seen.get(k); if (!m) seen.set(k, m = { loose: false, until: now + 2500, hitT: -1e9, last: d.ht ? d.ht[0] : -1, p: [...pb] }); const P = plane(), Q = planes[d.plane], vb = [d.f[3], d.f[4], d.f[5]];
    if (Math.hypot(pb[0] - m.p[0], pb[1] - m.p[1], pb[2] - m.p[2]) > 60 + len(vb) * 0.6) { m.loose = false; m.until = now + 2500; } m.p = [...pb];      // they started again somewhere else
    // the other game felt a knock with me: take my half of it
    if (d.ht && d.ht[0] !== m.last) { m.last = d.ht[0]; if (d.ht[1] === s.luck && now - m.hitT > 900 && now > quiet && !s.crashed) { m.hitT = now; hurt([d.ht[2] * 1000, d.ht[3] * 1000, d.ht[4] * 1000], rot(s.q, [d.ht[5], d.ht[6], d.ht[7]]), Math.max(0, d.ht[8]) * 1000, d); return; } }
    if (d.down || s.crashed) { m.loose = false; m.until = now + 1500; return; }
    const rel = [s.v[0] - vb[0], s.v[1] - vb[1], s.v[2] - vb[2]], n = clamp(Math.ceil(len(rel) * dt / 0.5), 1, 14); let c = null, back = 0; for (let i = n - 1; i >= 0 && !c; i--) { back = i / n * dt; c = meet(P.id, [s.p[0] - s.v[0] * back, s.p[1] - s.v[1] * back, s.p[2] - s.v[2] * back], s.q, d.plane, [pb[0] - vb[0] * back, pb[1] - vb[1] * back, pb[2] - vb[2] * back], qb); }
    if (!m.loose) { if (!c && now > m.until && now > quiet) m.loose = true; return; } if (!c) return;      // planes that start inside each other pass through until they are apart
    const wa = rot(s.q, cross(s.w, rotInv(s.q, c.c))), v = [rel[0] + wa[0], rel[1] + wa[1], rel[2] + wa[2]], vn = dot(v, c.n), M = P.mass * Q.mass / (P.mass + Q.mass), mine = Q.mass / (P.mass + Q.mass); for (let i = 0; i < 3; i++) s.p[i] += c.n[i] * Math.min(c.pen, 0.6) * mine; if (vn > -0.05) return;
    const vt = [v[0] - vn * c.n[0], v[1] - vn * c.n[1], v[2] - vn * c.n[2]], T = len(vt), slide = Math.min(0.3 * -vn, T * 0.2), Jn = -1.15 * vn * M, J = [0, 1, 2].map(i => c.n[i] * Jn - (T > 0.01 ? vt[i] / T * slide * M : 0)), E = 0.5 * M * (vn * vn + 0.25 * Math.min(T, 160) ** 2 * smooth(vn)), first = now - m.hitT > 250; m.hitT = now;
    const there = rotInv(qb, [c.c[0] + s.p[0] - pb[0], c.c[1] + s.p[1] - pb[1], c.c[2] + s.p[2] - pb[2]]), r = (x, k = 100) => Math.round(x * k) / k; if (first || E > (out ? out.E : 0)) { out = { E, m: [++id, d.r, r(-J[0] / 1000, 1000), r(-J[1] / 1000, 1000), r(-J[2] / 1000, 1000), r(there[0]), r(there[1]), r(there[2]), r(E / 1000, 1000)] }; outT = now + 1500; }
    hurt(J, c.c, first ? E : E * 0.25, d);
  }
  const smooth = vn => clamp((-vn - 0.3) / 2, 0, 1);      // sliding along each other only tears metal when you also press
  return { check, get out() { return out && performance.now() < outT ? out.m : null; }, rest(ms = 3000) { quiet = performance.now() + ms; for (const m of seen.values()) { m.loose = false; m.until = quiet; } }, gone(k) { seen.delete(k); }, seen };
}

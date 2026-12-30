// Flying over the real Earth: puts the island away, brings in the ground, the real airports, houses and trees around you,
// and moves the middle of the flat map along on long flights.
import * as THREE from 'https://cdnjs.cloudflare.com/ajax/libs/three.js/0.160.0/three.module.min.js';
import { makeEarth, X_, Y_, latOf, lonOf, metres } from './earth.js';
import { findTerminal, terminalGates } from './terminal.js';
import { dacSite } from './dhaka.js';
import { AIRPORTS, PAVED, swap, DEG } from './world.js';
import { U, mod, SOFT, lend } from './gfx.js';
import { SURF, SURF_GLSL, LAYER } from './surf.js';
import { G } from './terrain.js';
import { findStands } from './stands.js';
import { tarmac, paint, runwayPicture, lampSkin, lampSet, PATCH } from './scenery.js';

const ROUND = 40075016.7, Z = 16384, clamp = (x, a, b) => (x < a ? a : x > b ? b : x), smooth = (a, b, x) => { const t = clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); }, nap = ms => new Promise(r => setTimeout(r, ms));
export { metres };

// ---- the list of real airports ----
let book = null;
export async function openBook() {
  if (book) return book; const r = await fetch('e/ports.json').then(q => q.json()), L = r.ports.map((p, i) => ({ i, icao: p[0], iata: p[1], name: p[2], city: p[3], land: r.countries[p[4]] || '', size: p[5], lat: p[6], lon: p[7], elev: p[8], rw: p[9], len: 0 })), grid = new Map();
  for (const p of L) { for (const w of p.rw) p.len = Math.max(p.len, metres(w[2], w[3], w[4], w[5])); const k = Math.floor(p.lat) * 1000 + Math.floor(p.lon); if (!grid.has(k)) grid.set(k, []); grid.get(k).push(p); }
  const plain = t => t.normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase();
  for (const p of L) p.words = plain([p.icao, p.iata, p.name, p.city, p.land].join(' '));
  book = { list: L, code: c => L.find(p => p.icao === c || p.iata === c) || null,
    near(lat, lon, far) { const out = [], n = Math.ceil(far / 111000), m = Math.min(180, Math.ceil(far / (111000 * Math.max(0.05, Math.cos(lat * DEG))))); for (let j = -n; j <= n; j++) for (let i = -m; i <= m; i++) { let o = Math.floor(lon) + i; o = ((o + 180) % 360 + 360) % 360 - 180; for (const p of grid.get((Math.floor(lat) + j) * 1000 + o) || []) { const d = metres(lat, lon, p.lat, p.lon); if (d < far) out.push([d, p]); } } return out.sort((a, b) => a[0] - b[0]); },
    find(q, most = 30) { const w = plain(q).split(/\s+/).filter(Boolean); if (!w.length) return []; const code = w.length === 1 ? w[0].toUpperCase() : ''; return L.filter(p => w.every(x => p.words.includes(x))).sort((a, b) => ((b.iata === code || b.icao === code) - (a.iata === code || a.icao === code)) || b.size - a.size || b.len - a.len).slice(0, most); } };
  return book;
}
export const nameOf = p => p.name.replace(/\b(International|Intl|Domestic|Regional|Municipal)\b\s*/g, '').replace(/\s*(Airport|Airfield|Aerodrome)\b/, '').trim() || p.name;

export function makeGlobe({ gfx, terrain, airports, trees, camera, s, onPorts, onMove }) {
  const { scene } = gfx, E = makeEarth(gfx), { staff, A } = E; E.use(terrain);
  const home = { ports: [...AIRPORTS], paved: [...PAVED], sun: null, hgt: null }, built = new Map(), q = gfx.level;
  let on = false, here = null, clock = 0, busy = false, bare = false, B = null;
  const low = new THREE.DataTexture(new Uint16Array([0]), 1, 1, THREE.RedFormat, THREE.HalfFloatType); low.needsUpdate = true;

  // ---------- one real airport ----------
  const asphalt = tarmac('a', null, '.100,.102,.106'), slab = tarmac('s', null, '.245,.24,.228', true), pale = tarmac('p', null, '.56,.52,.445', true), yellow = paint(0xc98a08); slab.polygonOffsetFactor += 1.5; slab.polygonOffsetUnits += 12; pale.polygonOffsetFactor += 1.5; pale.polygonOffsetUnits += 12;      // where they overlap, the taxiway shows
  // a strip laid over the ground: middle line, width, height above the ground
  function ribbon(out, pts, w, up, high, step = 30, square = false) {
    const P = []; for (let i = 0; i < pts.length; i += 2) { const x = pts[i], z = pts[i + 1], n = P.length; if (n && Math.hypot(P[n - 1][0] - x, P[n - 1][1] - z) < 0.4) continue; if (n) { const [a, b] = P[n - 1], l = Math.hypot(x - a, z - b), m = Math.floor(l / step); for (let k = 1; k <= m; k++) if (l - k * step > step * 0.3) P.push([a + (x - a) * k * step / l, b + (z - b) * k * step / l]); } P.push([x, z]); }
    if (P.length < 2) return; const { p, u, i: I } = out; let along = 0;
    for (let k = 0; k < P.length; k++) {
      const a = P[Math.max(0, k - 1)], b = P[Math.min(P.length - 1, k + 1)], c = P[k]; let dx = b[0] - a[0], dz = b[1] - a[1]; const l = Math.hypot(dx, dz) || 1; dx /= l; dz /= l; let f = 1; if (k && k < P.length - 1) { const ex = c[0] - a[0], ez = c[1] - a[1], m = Math.hypot(ex, ez) || 1; f = Math.min(1.5, 1 / Math.max(0.4, (ex * dx + ez * dz) / m)); } if (k) along += Math.hypot(c[0] - a[0], c[1] - a[1]);
      const n = p.length / 3; for (const s of [-1, 1]) { const x = c[0] - dz * s * w / 2 * f, z = c[1] + dx * s * w / 2 * f; p.push(x, up(x, z) + high, z); u.push(s * 0.5 + 0.5, along); } if (k) I.push(n - 2, n - 1, n, n - 1, n + 1, n);
    }
    if (w > 5 && !square) for (const c of [P[0], P[P.length - 1]]) { const n = p.length / 3; p.push(c[0], up(c[0], c[1]) + high, c[1]); u.push(0, 0); for (let a = 0; a <= 12; a++) { const x = c[0] + Math.cos(a / 6 * Math.PI) * w / 2, z = c[1] + Math.sin(a / 6 * Math.PI) * w / 2; p.push(x, up(x, z) + high, z); u.push(0, 0); if (a) I.push(n, n + a + 1, n + a); } }
  }
  // spots all over a paved piece: its corners and the middle of every triangle
  function spots({ p, i: I }, out) { for (let i = 0; i < p.length; i += 3) out.push(p[i], p[i + 2], p[i + 1]); for (let t = 0; t < I.length; t += 3) { const a = I[t] * 3, b = I[t + 1] * 3, c = I[t + 2] * 3; out.push((p[a] + p[b] + p[c]) / 3, (p[a + 2] + p[b + 2] + p[c + 2]) / 3, (p[a + 1] + p[b + 1] + p[c + 1]) / 3); } }
  const shapeOf = (o, mat, order) => { const g = new THREE.BufferGeometry(), N = new Float32Array(o.p.length); for (let i = 1; i < N.length; i += 3) N[i] = 1; g.setAttribute('position', new THREE.BufferAttribute(new Float32Array(o.p), 3)); g.setAttribute('normal', new THREE.BufferAttribute(N, 3)); g.setAttribute('uv', new THREE.BufferAttribute(new Float32Array(o.u), 2)); g.setIndex(o.i); const m = new THREE.Mesh(g, mat); m.receiveShadow = true; m.renderOrder = order; return m; };

  async function build(p) {
    const X0 = X_(p.lon), Y0 = Y_(p.lat), k = ROUND * Math.cos(p.lat * DEG), lx = X => (X - X0) * k, lz = Y => (Y - Y0) * k, port = { p, X0, Y0, k, dead: false, group: new THREE.Group(), ox: 0, oz: 0, sc: 1 };
    const rw = p.rw.map(r => ({ ids: [r[0], r[1]], a: [lx(X_(r[3])), lz(Y_(r[2]))], b: [lx(X_(r[5])), lz(Y_(r[4]))], wid: r[6] || (p.size ? 45 : 23), soft: r[7] === 2, hard: r[7] === 1, lit: !!r[8] || p.size === 2 }));
    let x0 = 1e9, x1 = -1e9, z0 = 1e9, z1 = -1e9; for (const r of rw) for (const e of [r.a, r.b]) { x0 = Math.min(x0, e[0]); x1 = Math.max(x1, e[0]); z0 = Math.min(z0, e[1]); z1 = Math.max(z1, e[1]); } x0 -= 900; x1 += 900; z0 -= 900; z1 += 900;
    const ti0 = Math.floor((X0 + x0 / k) * Z), ti1 = Math.floor((X0 + x1 / k) * Z), tj0 = Math.floor((Y0 + z0 / k) * Z), tj1 = Math.floor((Y0 + z1 / k) * Z), jobs = [], lines = { runway: [], taxiway: [] }, areas = [], houses = [];
    for (let j = tj0; j <= tj1; j++) for (let i = ti0; i <= ti1; i++) jobs.push(staff.ask('strips', [i, j], 300).then(o => { const loc = r => { const t = new Float64Array(r.length); for (let n = 0; n < r.length; n += 2) { t[n] = lx((i + r[n]) / Z); t[n + 1] = lz((j + r[n + 1]) / Z); } return t; }; for (const n of ['runway', 'taxiway']) for (const r of o[n]) lines[n].push(loc(r)); for (const r of o.area) areas.push(loc(r)); for (const r of o.house) houses.push(loc(r)); }, () => {}));
    for (let j = Math.floor(tj0 / 4); j <= Math.floor(tj1 / 4); j++) for (let i = Math.floor(ti0 / 4); i <= Math.floor(ti1 / 4); i++) { const t = E.demTile(12, i, j, 300); if (t) jobs.push(t.wait); }
    await Promise.all(jobs); if (port.dead) return null;
    // the map drawing knows better than the list where each runway lies: slide it onto the drawn line
    for (const r of rw) {
      let dx = r.b[0] - r.a[0], dz = r.b[1] - r.a[1], L = Math.hypot(dx, dz) || 1; dx /= L; dz /= L; let lo = 1e9, hi = -1e9, sx = 0, sy = 0, sxx = 0, sxy = 0, n = 0;
      for (const t of lines.runway) for (let i = 2; i < t.length; i += 2) { const ex = t[i] - t[i - 2], ez = t[i + 1] - t[i - 1], l = Math.hypot(ex, ez); if (l < 20 || Math.abs(ex * dz - ez * dx) / l > 0.07) continue; for (const j of [i - 2, i]) { const px = t[j] - r.a[0], pz = t[j + 1] - r.a[1], al = px * dx + pz * dz, ac = pz * dx - px * dz; if (Math.abs(ac) > 90 || al < -700 || al > L + 700) continue; lo = Math.min(lo, al); hi = Math.max(hi, al); sx += al * l; sy += ac * l; sxx += al * al * l; sxy += al * ac * l; n += l; } }
      if (n && hi - lo > L * 0.72 && hi - lo < L * 1.45) { const d = n * sxx - sx * sx, m = Math.abs(d) > 1 ? (n * sxy - sx * sy) / d : 0, c = (sy - m * sx) / n, pt = al => [r.a[0] + dx * al - dz * (m * al + c), r.a[1] + dz * al + dx * (m * al + c)]; const a = pt(lo), b = pt(hi); r.a = a; r.b = b; }
      dx = r.b[0] - r.a[0]; dz = r.b[1] - r.a[1]; L = Math.hypot(dx, dz) || 1; r.len = L; r.dx = dx / L; r.dz = dz / L; r.x = (r.a[0] + r.b[0]) / 2; r.z = (r.a[1] + r.b[1]) / 2; r.hdg = (Math.atan2(r.dx, -r.dz) / DEG + 360) % 360; r.big = L > 2000;
    }
    rw.sort((a, b) => a.soft - b.soft || b.len * (b.wid > 25 ? 1 : 0.7) - a.len * (a.wid > 25 ? 1 : 0.7)); const main = rw[0];
    const reach = (x, z) => { let d = 1e9; for (const r of rw) { const px = x - r.x, pz = z - r.z, al = Math.abs(px * r.dx + pz * r.dz) - r.len / 2, ac = Math.abs(pz * r.dx - px * r.dz); d = Math.min(d, Math.hypot(Math.max(0, al), ac)); } return d; };
    const tw = p.size === 2 ? 23 : p.size === 1 ? 17 : 10, taxi = lines.taxiway.filter(t => reach(t[0], t[1]) < 2300 && reach(t[t.length - 2], t[t.length - 1]) < 2300);
    for (const t of taxi) for (let i = 0; i < t.length; i += 2) { x0 = Math.min(x0, t[i] - 300); x1 = Math.max(x1, t[i] + 300); z0 = Math.min(z0, t[i + 1] - 300); z1 = Math.max(z1, t[i + 1] + 300); }

    // ---- where planes park ----
    const own = p.icao === 'VGHS' ? dacSite(lx, lz) : null; if (own) taxi.push(...own.lanes);      // Dhaka has its real new terminal
    { const f = await findStands({ code: p.icao, size: p.size, lx: v => lx(X_(v)), lz: v => lz(Y_(v)), taxi, rw, houses }); if (port.dead) return null; port.stands = f.stands; port.web = f.web; }
    for (const q of port.stands) { x0 = Math.min(x0, q.x - 200); x1 = Math.max(x1, q.x + 200); z0 = Math.min(z0, q.z - 200); z1 = Math.max(z1, q.z + 200); }
    // ---- the terminal: the building that looks at the planes ----
    const term = port.term = own || findTerminal({ houses, stands: port.stands, taxi, rw, tw, size: p.size }), nGates = own ? own.join(port) : term && p.size ? terminalGates(term, port.web, port.stands, p.size) : 0, termBox = term && [[-1, -term.apron], [1, -term.apron], [1, term.D + 20], [-1, term.D + 20]].map(([s, b]) => term.at(s * (term.L / 2 + 16), b)); if (term) for (const [x, z] of termBox) { x0 = Math.min(x0, x - 200); x1 = Math.max(x1, x + 200); z0 = Math.min(z0, z - 200); z1 = Math.max(z1, z + 200); }
    const pad = q => { const u = q.l / 2, w = q.w / 2, at = (a, b) => [q.x + q.dx * a - q.dz * b, q.z + q.dz * a + q.dx * b]; return [at(u, -w), at(u, w), at(-u, w), at(-u, -w)]; };

    // ---- level the ground: the free height map has every hangar and tree in it, so smooth it out under the airport ----
    const C = 40, gw = Math.ceil((x1 - x0) / C) + 1, gh = Math.ceil((z1 - z0) / C) + 1, raw = new Float32Array(gw * gh); let H = new Float32Array(gw * gh);
    for (let j = 0; j < gh; j++) for (let i = 0; i < gw; i++) raw[j * gw + i] = Math.max(0, E.rawAt(X0 + (x0 + i * C) / k, Y0 + (z0 + j * C) / k));
    { const w = []; for (let j = 0; j < gh; j++) for (let i = 0; i < gw; i++) { w.length = 0; for (let b = -2; b <= 2; b++) for (let a = -2; a <= 2; a++) w.push(raw[clamp(j + b, 0, gh - 1) * gw + clamp(i + a, 0, gw - 1)]); w.sort((a, b) => a - b); H[j * gw + i] = w[9]; } }
    const blur = (S, R, times) => { let a = S, b = new Float32Array(S.length); for (let t = 0; t < times; t++) { for (let j = 0; j < gh; j++) for (let i = 0; i < gw; i++) { let v = 0; for (let e = -R; e <= R; e++) v += a[j * gw + clamp(i + e, 0, gw - 1)]; b[j * gw + i] = v / (2 * R + 1); } [a, b] = [b, a]; for (let j = 0; j < gh; j++) for (let i = 0; i < gw; i++) { let v = 0; for (let e = -R; e <= R; e++) v += a[clamp(j + e, 0, gh - 1) * gw + i]; b[j * gw + i] = v / (2 * R + 1); } [a, b] = [b, a]; } return a; };
    // the height map still has the real terminal in it as a hill. Round it take the low ground, not the roofs
    if (term) { const w = [], src = H, out = Float32Array.from(H), R = Math.hypot(term.L / 2 + 70, term.D + 90); for (let j = 0; j < gh; j++) for (let i = 0; i < gw; i++) { const x = x0 + i * C - term.x, z = z0 + j * C - term.z; if (Math.hypot(x, z) > R + 60) continue; const a = Math.abs(x * term.ux + z * term.uz) - term.L / 2, b = -(x * term.nx + z * term.nz), k = 1 - smooth(40, 110, Math.max(a, b - term.D - 20, -b - term.apron, 0)); if (k <= 0) continue; w.length = 0; for (let n = -4; n <= 4; n++) for (let m = -4; m <= 4; m++) w.push(src[clamp(j + n, 0, gh - 1) * gw + clamp(i + m, 0, gw - 1)]); w.sort((p, q) => p - q); out[j * gw + i] += (Math.min(src[j * gw + i], w[14] + 0.3) - src[j * gw + i]) * k; } H = out; }
    H = blur(H, 4, 2); let K = new Float32Array(gw * gh); const stamp = (x, z, r) => { const ci = (x - x0) / C, cj = (z - z0) / C, R = Math.ceil(r / C); for (let j = Math.max(0, Math.floor(cj) - R); j <= Math.min(gh - 1, Math.ceil(cj) + R); j++) for (let i = Math.max(0, Math.floor(ci) - R); i <= Math.min(gw - 1, Math.ceil(ci) + R); i++) if (Math.hypot(i - ci, j - cj) * C < r) K[j * gw + i] = 1; };
    for (const r of rw) for (let al = -r.len / 2 - 90; al <= r.len / 2 + 90; al += 40) stamp(r.x + r.dx * al, r.z + r.dz * al, 190); for (const t of taxi) for (let i = 2; i < t.length; i += 2) { const l = Math.hypot(t[i] - t[i - 2], t[i + 1] - t[i - 1]), n = Math.ceil(l / 40); for (let e = 0; e <= n; e++) stamp(t[i - 2] + (t[i] - t[i - 2]) * e / n, t[i - 1] + (t[i + 1] - t[i - 1]) * e / n, 130); }
    for (const q of port.stands) { stamp(q.x, q.z, q.l * 0.5 + 70); const t = q.lead || []; for (let i = 2; i < t.length; i += 2) { const l = Math.hypot(t[i] - t[i - 2], t[i + 1] - t[i - 1]), n = Math.ceil(l / 40); for (let e = 0; e <= n; e++) stamp(t[i - 2] + (t[i] - t[i - 2]) * e / n, t[i - 1] + (t[i + 1] - t[i - 1]) * e / n, 110); } }
    if (term) for (let a = -term.L / 2 - 10; a <= term.L / 2 + 10.1; a += 30) for (let b = -term.apron; b <= term.D + 20; b += 30) stamp(...term.at(a, b), 100);
    K = blur(K, 1, 2);
    const grid = (S, x, z) => { const gx = clamp((x - x0) / C, 0, gw - 1.001), gz = clamp((z - z0) / C, 0, gh - 1.001), i = gx | 0, j = gz | 0, u = gx - i, v = gz - j, o = j * gw + i; return (S[o] * (1 - u) + S[o + 1] * u) * (1 - v) + (S[o + gw] * (1 - u) + S[o + gw + 1] * u) * v; };
    // each runway gets one even line of heights along its middle, and is flat from side to side
    for (const r of rw) { const n = Math.max(2, Math.ceil(r.len / 60)), v = []; for (let i = -2; i <= n + 2; i++) { const al = (i / n - 0.5) * r.len; v.push(grid(H, r.x + r.dx * al, r.z + r.dz * al)); } for (let t = 0; t < 6; t++) for (let i = 1; i < v.length - 1; i++) v[i] = (v[i - 1] + v[i] * 2 + v[i + 1]) / 4; r.line = v; r.n = n; r.high = al => { const e = clamp((al / r.len + 0.5) * n + 2, 0, v.length - 1.001), i = e | 0, u = e - i, a = v[i], b = v[i + 1]; return a + (b - a) * u; }; }
    const inBox = (x, z) => x > x0 && x < x1 && z > z0 && z < z1;
    port.shape = (x, z, h) => { if (!inBox(x, z)) return h; const m = grid(K, x, z); if (m > 0.002) h += (grid(H, x, z) - h) * smooth(0, 0.8, m); for (const r of rw) { const px = x - r.x, pz = z - r.z, al = px * r.dx + pz * r.dz, ac = Math.abs(pz * r.dx - px * r.dz), e = Math.max(0, Math.abs(al) - r.len / 2 - 40); if (ac < r.wid / 2 + 90 && e < 160) { const w = (1 - smooth(r.wid / 2 + 14, r.wid / 2 + 90, ac)) * (1 - smooth(0, 160, e)); h += (r.high(clamp(al, -r.len / 2 - 60, r.len / 2 + 60)) - h) * w; } } return h; };
    // the terminal stands on dead level ground, and under its floor the ground is a little lower, so that it never comes up through the tiles
    if (term) { const lay = port.shape, raw = (x, z) => lay(x, z, Math.max(0, E.rawAt(X0 + x / k, Y0 + z / k))), S = []; for (const a of [-0.4, -0.2, 0, 0.2, 0.4]) S.push(raw(...term.at(term.L * a, -5))); S.push(raw(...term.at(term.well, -5))); S.sort((p, q) => p - q); term.y = (S[2] + S[3]) / 2; const hw = term.L / 2;
      port.shape = (x, z, h) => { h = lay(x, z, h); const px = x - term.x, pz = z - term.z; if (Math.abs(px) + Math.abs(pz) > (own ? 1500 : 700)) return h; const a = Math.abs(px * term.ux + pz * term.uz), b = -(px * term.nx + pz * term.nz), out = Math.max(a - hw - 10, -14 - b, b - term.D - 20, 0); if (out > 45) return h; h += (term.y - h) * (1 - smooth(0, 45, out)); const inn = Math.min(hw - 1 - a, b - 0.8, term.D - 0.8 - b); return inn > 0 ? h - 0.45 * Math.min(1, inn / 1.2) : h; }; }
    const up = (x, z) => port.shape(x, z, Math.max(0, E.rawAt(X0 + x / k, Y0 + z / k)));
    port.box = [x0, z0, x1, z1]; port.rw = rw; port.reach = reach;

    // ---- a small map of what is paved ----
    { const cell = Math.max(3, (x1 - x0) / 1500, (z1 - z0) / 1500), cw = Math.ceil((x1 - x0) / cell), ch = Math.ceil((z1 - z0) / cell), c = document.createElement('canvas'); c.width = cw; c.height = ch; const g = c.getContext('2d', { willReadFrequently: true }); g.scale(1 / cell, 1 / cell); g.translate(-x0, -z0); g.lineCap = g.lineJoin = 'round'; g.lineWidth = tw; for (const q of port.stands) { g.beginPath(); for (const c of pad(q)) g.lineTo(...c); g.fill(); } for (const t of [...taxi, ...port.stands.map(q => q.lead || [])]) { g.beginPath(); for (let i = 0; i < t.length; i += 2) g.lineTo(t[i], t[i + 1]); g.stroke(); } for (const t of areas) { g.beginPath(); for (let i = 0; i < t.length; i += 2) g.lineTo(t[i], t[i + 1]); g.fill(); } if (term) { g.beginPath(); for (const [a, b] of [[-1, -term.apron], [1, -term.apron], [1, 0], [-1, 0]]) g.lineTo(...term.at(a * (term.L / 2 + 10), b)); g.fill(); } const d = g.getImageData(0, 0, cw, ch).data, m = new Uint8Array(cw * ch); for (let i = 0; i < m.length; i++) m[i] = d[i * 4 + 3] > 127 ? 1 : 0; port.paved = (x, z) => inBox(x, z) && !!m[Math.min(ch - 1, (z - z0) / cell | 0) * cw + Math.min(cw - 1, (x - x0) / cell | 0)]; }
    // ---- the open field: a wide strip beside everything planes roll on, and whatever that closes in. No trees there ----
    { const R = p.size === 2 ? 170 : p.size ? 110 : 60, S = 20, M = R + 340, fx = x0 - M, fz = z0 - M, fw = Math.ceil((x1 - x0 + 2 * M) / S), fh = Math.ceil((z1 - z0 + 2 * M) / S), c = document.createElement('canvas'); c.width = fw; c.height = fh; const g = c.getContext('2d', { willReadFrequently: true }); g.scale(1 / S, 1 / S); g.translate(-fx, -fz); g.lineCap = g.lineJoin = 'round';
      const path = t => { g.beginPath(); for (let i = 0; i < t.length; i += 2) g.lineTo(t[i], t[i + 1]); }; g.lineWidth = tw + R * 1.3; for (const t of taxi) { path(t); g.stroke(); } for (const q of port.stands) if (q.lead) { path(q.lead); g.stroke(); } else { g.beginPath(); g.arc(q.x, q.z, q.l, 0, 7); g.fill(); } g.lineWidth = R * 0.6; for (const t of term ? [...areas, termBox.flat()] : areas) { path(t); g.closePath(); g.fill(); g.stroke(); } for (const r of rw) { g.lineWidth = r.wid + R * 2; const l = r.len / 2 + R * 0.6; path([r.x - r.dx * l, r.z - r.dz * l, r.x + r.dx * l, r.z + r.dz * l]); g.stroke(); }
      const d = g.getImageData(0, 0, fw, fh).data, m = new Uint8Array(fw * fh), todo = [0]; for (let i = 0; i < m.length; i++) m[i] = d[i * 4 + 3] > 100 ? 1 : 0; m[0] = 2; while (todo.length) { const i = todo.pop(), x = i % fw; for (const j of [x ? i - 1 : -1, x < fw - 1 ? i + 1 : -1, i - fw, i + fw]) if (j >= 0 && j < m.length && !m[j]) { m[j] = 2; todo.push(j); } }
      port.open = (x, z) => { const a = Math.floor((x - fx) / S), b = Math.floor((z - fz) / S); return a >= 0 && b >= 0 && a < fw && b < fh && m[b * fw + a] !== 2; }; port.reach = M; }
    // How rough is it here? A big airport keeps its runways smooth, a small or narrow strip is patched and wavy. Concrete is laid in slabs, so
    // you feel and hear the joints; asphalt has none. Every runway gets its own bit of age, always the same one
    for (const r of rw) { let h = 0; for (const c of (p.icao || p.name || '') + r.ids[0]) h = (h * 31 + c.charCodeAt(0)) % 9973; const age = 0.7 + 0.75 * h / 9973, base = Math.max(p.size === 2 ? 0.15 : p.size === 1 ? 0.3 : 0.7, r.len < 1500 ? 0.55 : 0, r.wid < 25 ? 0.8 : 0); r.deck = r.soft ? { k: 1, joint: 0 } : { k: base * age * (r.hard ? 1.15 : 1), joint: r.hard ? Math.min(1, 0.25 + base * age) : 0 }; }
    const way = { k: p.size === 2 ? 0.35 : p.size ? 0.5 : 0.9, joint: 0.45 };      // taxiways and aprons: slabs, rolled over slowly
    port.deck = (x, z) => { for (const r of rw) { const px = x - r.x, pz = z - r.z; if (Math.abs(px * r.dx + pz * r.dz) < r.len / 2 + 20 && Math.abs(pz * r.dx - px * r.dz) < r.wid / 2 + 3) return r.deck; } return way; };
    port.strip = (x, z) => { let d = -99; for (const r of rw) { if (r.soft) continue; const px = x - r.x, pz = z - r.z; d = Math.max(d, Math.min(r.len / 2 - Math.abs(px * r.dx + pz * r.dz), r.wid / 2 - Math.abs(pz * r.dx - px * r.dz))); } return d; };

    // ---- draw it ----
    const pin = [], g = port.group, o1 = { p: [], u: [], i: [] }, o2 = { p: [], u: [], i: [] };
    const o0 = { p: [], u: [], i: [] }; for (const q of port.stands) { ribbon(o0, [q.x - q.dx * q.l / 2, q.z - q.dz * q.l / 2, q.x + q.dx * q.l / 2, q.z + q.dz * q.l / 2], q.w, up, 0.03, 12, true); if (!q.lead) continue; ribbon(o0, q.lead, tw, up, 0.03, 15); if (p.size) { ribbon(o2, q.lead, 0.3, up, 0.06, 15); const f = q.in ? 0.32 : -0.32, X = q.x + q.dx * q.l * f, Zz = q.z + q.dz * q.l * f; ribbon(o2, [q.x, q.z, X, Zz], 0.3, up, 0.06, 15); ribbon(o2, [X - q.dz * -3, Zz + q.dx * -3, X - q.dz * 3, Zz + q.dx * 3], 0.45, up, 0.06, 15); } }
    // the paving between the terminal and the planes
    if (term) { const na = Math.ceil((term.L + 20) / 15), nb = Math.ceil(term.apron / 12), o = { p: [], u: [], i: [] }; for (let j = 0; j <= nb; j++) for (let i = 0; i <= na; i++) { const a = (i / na - 0.5) * (term.L + 20), b = -term.apron * j / nb, [x, z] = term.at(a, b + 0.4); o.p.push(x, up(x, z) + 0.022, z); o.u.push(0.5, a); } for (let j = 0; j < nb; j++) for (let i = 0; i < na; i++) { const a = j * (na + 1) + i, b = a + 1, c = a + na + 1, d = c + 1; o.i.push(a, c, b, b, c, d); } for (const [u0, u1, v0, v1] of own ? own.pads : []) { const na = Math.ceil((u1 - u0) / 15), nb = Math.ceil((v1 - v0) / 12), k = o.p.length / 3; for (let j = 0; j <= nb; j++) for (let i = 0; i <= na; i++) { const a = u0 + (u1 - u0) * i / na, [x, z] = term.at(a, v1 + (v0 - v1) * j / nb); o.p.push(x, up(x, z) + 0.022, z); o.u.push(0.5, a); } for (let j = 0; j < nb; j++) for (let i = 0; i < na; i++) { const a = k + j * (na + 1) + i, b = a + 1, c = a + na + 1, d = c + 1; o.i.push(a, c, b, b, c, d); } } spots(o, pin); const m = shapeOf(o, own ? pale : slab, -2.97); g.add(m); }
    if (own) for (const t of own.lanes) ribbon(o0, t, tw, up, 0.03, 15); spots(o0, pin); if (o0.p.length) g.add(shapeOf(o0, own ? pale : slab, -2.95));
    for (const t of taxi) { if (!t.slab) ribbon(o1, t, tw, up, 0.03, 15); if (p.size) ribbon(o2, t, 0.32, up, 0.06, 15); } spots(o1, pin); if (o1.p.length) g.add(shapeOf(o1, asphalt, -2.9)); if (o2.p.length) g.add(shapeOf(o2, yellow, -2.7));
    rw.forEach((r, ri) => {
      if (r.soft) return; const o = { p: [], u: [], i: [] }, n = Math.ceil(r.len / 30), W = 4; for (let j = 0; j <= n; j++) for (let i = 0; i <= W; i++) { const al = (j / n - 0.5) * r.len, ac = (i / W - 0.5) * r.wid; o.p.push(r.x + r.dx * al - r.dz * ac, r.high(al) + 0.05, r.z + r.dz * al + r.dx * ac); o.u.push(i / W, j / n); } for (let j = 0; j < n; j++) for (let i = 0; i < W; i++) { const a = j * (W + 1) + i, b = a + 1, c = a + W + 1, d = c + 1; o.i.push(a, b, c, b, d, c); } spots(o, pin);
      r.sign = { len: r.len, wid: r.wid, hdg: r.hdg, ids: r.ids.map((v, e) => (v && /^\d/.test(v) ? v.replace(/^(\d)(?!\d)/, '0$1') : String(Math.round(((r.hdg + e * 180) % 360) / 10) || 36).padStart(2, '0'))) }; r.pic = lend(runwayPicture(r.sign, true)); r.skin = tarmac('r', r.pic, '.088,.089,.093'); g.add(shapeOf(o, r.skin, -2.8 + ri * 0.01));
    });
    port.pins = new Float32Array(pin);
    // lights: [across, up, back, colour, strength, slope that turns it red (0 = never), shines towards]
    const pts = [], Wh = [1, 0.86, 0.62], Gn = [0.15, 1, 0.35], Rd = [1, 0.08, 0.04], Bl = [0.12, 0.28, 1], Ap = [1, 0.95, 0.85];
    for (const r of rw) {
      if (!r.lit || r.soft) continue; const half = r.len / 2, L = (al, ac, y, c, s, papi = 0, dir = 0) => { const x = r.x + r.dx * al - r.dz * ac, z = r.z + r.dz * al + r.dx * ac; pts.push([x, (Math.abs(al) <= half ? r.high(al) : up(x, z)) + y, z, c, s, papi, dir * r.dx, dir * r.dz]); };
      for (let al = -half; al <= half; al += 60) for (const s of [-1, 1]) L(al, s * (r.wid / 2 + 1), 0.35, Wh, 1); for (let i = -8; i <= 8; i++) for (const e of [-1, 1]) { L(e * half, i * r.wid / 17, 0.3, Gn, 1.2, 0, e); L(e * (half - 1), i * r.wid / 17, 0.3, Rd, 1, 0, -e); }
      if (p.size === 2 && r.big) for (const e of [-1, 1]) { for (let d = 60; d <= 840; d += 60) for (let i = -2; i <= 2; i++) L(e * (half + d), i * 1.2, 0.6, Ap, 1.8, 0, e); for (let i = -6; i <= 6; i++) if (Math.abs(i) > 2) L(e * (half + 300), i * 2.6, 0.6, Ap, 1.8, 0, e); }
      if (r.len > 900) for (const e of [-1, 1]) for (let i = 0; i < 4; i++) L(e * (half - (r.big ? 330 : 120)), -e * (r.wid / 2 + 15 + i * 9), 0.8, [1, 1, 1], 3, (3.5 - i / 3) * DEG, e);
    }
    if (p.size === 2) { let n = 0; for (const t of taxi) for (let i = 2; i < t.length && n < 1400; i += 2) { const ex = t[i] - t[i - 2], ez = t[i + 1] - t[i - 1], l = Math.hypot(ex, ez); if (l < 8) continue; for (let e = 20; e < l; e += 45) for (const s of [-1, 1]) { const x = t[i - 2] + ex * e / l - ez / l * s * (tw / 2 + 1.5), z = t[i - 1] + ez * e / l + ex / l * s * (tw / 2 + 1.5); if (port.paved(x, z) || port.strip(x, z) > 0) continue; pts.push([x, up(x, z) + 0.35, z, Bl, 0.5, 0, 0, 0]); n++; } } }
    if (pts.length) { const n = pts.length, P = new Float32Array(n * 3), Cc = new Float32Array(n * 4), D = new Float32Array(n * 3); pts.forEach((t, i) => { P.set([t[0], t[1], t[2]], i * 3); Cc.set([...t[3], t[4]], i * 4); D.set([t[5], t[6], t[7]], i * 3); }); const b = new THREE.BufferGeometry(); b.setAttribute('position', new THREE.BufferAttribute(P, 3)); b.setAttribute('c', new THREE.BufferAttribute(Cc, 4)); b.setAttribute('d', new THREE.BufferAttribute(D, 3)); const l = lampSet(new THREE.Points(b, lampSkin()), pts); l.frustumCulled = false; l.renderOrder = 9; g.add(l); }
    port.plan = { taxi, tw, houses: term ? [...houses, [[-1, 0], [1, 0], [1, term.D], [-1, term.D]].map(([s, b]) => term.at(s * term.L / 2, b)).flat()] : houses, areas };
    port.main = main; port.elev = main.high(0); port.entry = { real: port, code: p.iata || p.icao, name: nameOf(p) + (p.iata || p.icao ? ' (' + (p.iata || p.icao) + ')' : ''), wid: main.wid, more: [], x: 0, z: 0, hdg: main.hdg, len: main.len, dx: main.dx, dz: main.dz, elev: port.elev }; return port;
  }
  // the sharp paint on a runway takes a lot of memory, so only the two main runways close by get it
  const crisp = () => { for (const b of built.values()) { const d = Math.hypot(b.ox - s.p[0], b.oz - s.p[2]); for (const r of b.rw.slice(0, 2)) { if (!r.skin) continue; const want = d < 7000 ? true : d > 14000 ? false : !!r.fine; if (want === !!r.fine) continue; const old = r.pic; r.fine = want; r.pic = r.skin.map = lend(runwayPicture(r.sign, !want)); old.dispose(); old.version = 0 /* the material still points at it until the next picture: do not send it again */; return; } } };
  function seat(port) {                // put an airport where it belongs on the flat map
    port.ox = E.toX(port.X0); port.oz = E.toZ(port.Y0); port.sc = A.k / port.k; const g = port.group, e = port.entry; g.position.set(port.ox, 0, port.oz); g.scale.set(port.sc, 1, port.sc); g.updateMatrixWorld(true); Object.assign(e, { x: port.ox + port.main.x * port.sc, z: port.oz + port.main.z * port.sc, len: port.main.len * port.sc, wid: port.main.wid * port.sc });
  }
  function add(port) { built.set(port.p.i, port); seat(port); scene.add(port.group); const b = port.box; const e = port.reach; trees().replant([port.ox + b[0] - e, port.oz + b[1] - e, port.ox + b[2] + e, port.oz + b[3] + e]); E.reshape(n => { const x = E.toX(n.X), z = E.toZ(n.Y), s = n.w * A.k; return x < port.ox + b[2] && x + s > port.ox + b[0] && z < port.oz + b[3] && z + s > port.oz + b[1]; }); for (const t of blocks.values()) if (t.mesh && Math.hypot(t.mesh.position.x - port.ox, t.mesh.position.z - port.oz) < 9000) { drop(t); } sort(); }
  function remove(port) { port.dead = true; built.delete(port.p.i); scene.remove(port.group); port.group.traverse(o => { if (o.geometry) o.geometry.dispose(); }); for (const r of port.rw) if (r.pic) { r.pic.dispose(); r.pic.version = 0; } }
  function sort() { const L = [...built.values()].map(b => b.entry).sort((a, b) => Math.hypot(a.x - s.p[0], a.z - s.p[2]) - Math.hypot(b.x - s.p[0], b.z - s.p[2])); if (here && built.has(here.i) && s.wheelsDown) { const e = built.get(here.i).entry; L.splice(L.indexOf(e), 1); L.unshift(e); } if (L.length && !s.wheelsDown) here = L[0].real.p; if (L.length && (L.length !== AIRPORTS.length || L.some((e, i) => e !== AIRPORTS[i]))) { AIRPORTS.splice(0, AIRPORTS.length, ...L); onPorts(); } }
  const shape = (x, z, h) => { for (const b of built.values()) h = b.shape((x - b.ox) / b.sc, (z - b.oz) / b.sc, h); return h; };
  // every paved spot inside a square of ground
  const pins = (x0, z0, x1, z1, tell) => { for (const b of built.values()) { const q = b.box, c = b.sc, X = b.ox, Zz = b.oz; if (x0 > X + q[2] * c || x1 < X + q[0] * c || z0 > Zz + q[3] * c || z1 < Zz + q[1] * c) continue; const P = b.pins, u0 = (x0 - X) / c, u1 = (x1 - X) / c, v0 = (z0 - Zz) / c, v1 = (z1 - Zz) / c; for (let i = 0; i < P.length; i += 3) if (P[i] >= u0 && P[i] <= u1 && P[i + 1] >= v0 && P[i + 1] <= v1) tell(X + P[i] * c, Zz + P[i + 1] * c, P[i + 2]); } };
  const paved = (x, z) => { for (const b of built.values()) { const u = (x - b.ox) / b.sc, v = (z - b.oz) / b.sc; if (b.strip(u, v) > 0 || b.paved(u, v)) return true; } return false; };
  const lift = (x, z) => { for (const b of built.values()) { const u = (x - b.ox) / b.sc, v = (z - b.oz) / b.sc, d = b.strip(u, v); if (d > -1.4) return 0.05 * clamp(1 + d / 1.4, 0, 1); if (b.paved(u, v)) return 0.03; } return 0; };

  // ---------- houses ----------
  const blocks = new Map(), wall = mod(new THREE.MeshLambertMaterial({ vertexColors: true }), 'blocks', sh => {
    SOFT(sh); Object.assign(sh.uniforms, G); sh.vertexShader = sh.vertexShader.replace('#include <common>', '#include <common>\nvarying vec2 vW;varying vec3 vWN0;').replace('#include <begin_vertex>', '#include <begin_vertex>\nvW=uv;vWN0=normal;');
    // Every house has a wall of its own (plaster, brick, concrete or sheets), windows of its own size with frames, sills, curtains and now and then a
    // balcony, and in some streets shops on the ground floor. Nothing of that is built: it is worked out from the metres along the wall and up it
    Object.assign(sh.uniforms, SURF); sh.fragmentShader = sh.fragmentShader.replace('#include <common>', `#include <common>
varying vec2 vW;varying vec3 vWN0;uniform vec3 uSunE;uniform sampler2D uDetail;uniform float uWet,uSnow;float gWin,gGls,gShop,gNear;vec2 gId;float h1(vec2 p){return fract(sin(dot(p,vec2(12.9898,78.233)))*43758.5453);}` + SURF_GLSL).replace('#include <map_fragment>', '').replace('#include <color_fragment>', `vec3 wp=cameraPosition+vRel;float dist=length(vRel),roof=step(.5,vColor.a);vec3 c=pow(vColor.rgb,vec3(2.2));gWin=gGls=gShop=0.;vec3 dt=texture2D(uDetail,roof>.5?wp.xz/9.:vec2(vW.x/11.,vW.y/9.)).rgb;c*=.80+.40*mix(.5,dt.r,1.-smoothstep(200.,900.,dist));
      float hid=h1(floor(vColor.rg*251.)),hi2=h1(floor(vColor.gb*251.)+7.);gNear=1.-smoothstep(150.,330.,dist);sfC=vec3(1.);sfR=1.;sfB=vec2(0.);sfX=vec3(1.,0.,0.);sfY=vec3(0.,1.,0.);
      if(gNear>.01){if(roof>.5)surf(hid<.5?${LAYER.roof}.:${LAYER.conc}.,0.,vec3(wp.x,0.,wp.z),vec3(0.,1.,0.));else surf(hid<.46?${LAYER.plaster}.:hid<.64?${LAYER.brick}.:hid<.86?${LAYER.conc}.:${LAYER.panel}.,0.,vec3(vW,0.),vec3(0.,0.,1.));c*=mix(vec3(1.),sfC,gNear);if(roof<.5&&hid>.46&&hid<.64)c=mix(c,c*vec3(1.16,.86,.72),gNear);}
      if(roof<.5){float wd=mix(2.5,3.9,hi2);vec2 q=vW/vec2(wd,3.2);gId=floor(q);vec2 g=fract(q)-.5,f=abs(g),aa=fwidth(q)+.0008;float k=1.-smoothstep(180.,900.,dist),r=h1(gId+hid*31.),r2=h1(gId*1.7+hid*11.);vec2 hs=vec2(mix(.20,.36,h1(vec2(hid,3.))),mix(.21,.30,h1(vec2(hid,5.))));
       bool shop=hi2>.42&&vW.y<3.15&&vW.y>0.;float on=step(.14,r);if(shop){hs=vec2(.45,.40);on=1.;}
       float w=(1.-smoothstep(hs.x-aa.x*.5,hs.x+aa.x*.5,f.x))*(1.-smoothstep(hs.y-aa.y*.5,hs.y+aa.y*.5,f.y))*on;gWin=mix(.24,w,k);
       float fw=min((hs.x-f.x)*wd,(hs.y-f.y)*3.2);float ln=gNear*w;vec3 pane=vec3(.035,.05,.062);float curt=step(.45,r2)*smoothstep(-.02,.02,(r2-.45)*1.1-(.5+g.y/hs.y*-.5)*.55);pane=mix(pane,vec3(.30,.28,.25)*(.6+.5*h1(gId+3.)),curt*.55);
       if(shop){float ky=vW.y;bool shut=r>.55;vec3 sc=r2<.2?vec3(.05,.17,.11):r2<.4?vec3(.06,.13,.27):r2<.6?vec3(.27,.28,.28):r2<.75?vec3(.29,.06,.045):r2<.9?vec3(.40,.25,.06):vec3(.08,.21,.23);if(ky>2.45){pane=mix(vec3(.42),sc,.80)*1.15;gGls=0.;}else if(shut){float s=fract(ky/.095);pane=mix(vec3(.24,.255,.26),sc*.7,step(.4,h1(gId+5.))*.75)*(.70+.45*s);}else{gGls=1.;gShop=1.;pane=vec3(.05,.055,.06);}}else gGls=1.;
       float fr=(1.-smoothstep(.055,.075,fw))+(shop?0.:1.-smoothstep(.02,.03,abs(g.x)*wd));vec3 fc=hid<.5?vec3(.62):hid<.8?vec3(.20,.13,.08):vec3(.10,.11,.12);if(!shop||pane.r<.06){pane=mix(pane,fc,clamp(fr,0.,1.)*gNear);gGls*=1.-clamp(fr,0.,1.)*gNear;}
       float sh=smoothstep(hs.y-.10,hs.y,g.y)*.6*gNear;pane*=1.-sh;                                       // the shade of the wall above, on the glass
       c=mix(c,pane,gWin*mix(.82,1.,gNear));gGls*=gWin*mix(.7,1.,gNear);
       if(!shop&&gNear>.01){float sl=step(f.x,hs.x+.03)*on;float d1=(-g.y-hs.y)*3.2;c=mix(c,vec3(.50,.49,.46),gNear*sl*smoothstep(.0,.01,d1)*(1.-smoothstep(.07,.08,d1)));c*=1.-gNear*sl*.35*smoothstep(.08,.09,d1)*(1.-smoothstep(.09,.30,d1));
        if(hid>.30&&hid<.62&&vW.y>3.2&&h1(vec2(gId.x,hid*9.))>.52){float by=(g.y+.5)*3.2;float sb=1.-smoothstep(.16,.17,by);c=mix(c,vec3(.44,.43,.40),sb*gNear);if(by>.17&&by<1.15&&f.x<.47){float bar=max(1.-smoothstep(.012,.022,abs(fract(vW.x/.13)-.5)*.13),1.-smoothstep(.02,.03,abs(by-1.10)));c=mix(c*.80,hid<.45?vec3(.05,.055,.06):vec3(.34,.35,.35),bar*gNear*.9);gGls*=1.-bar*gNear;}}
        float pipe=1.-smoothstep(.05,.07,abs(vW.x-floor(vW.x/14.+.5)*14.-1.1));c=mix(c,vec3(.33,.34,.33),pipe*gNear*.7*(1.-w));}
       float base=1.-smoothstep(.55,.60,vW.y);c=mix(c,c*vec3(.55,.54,.52),base*gNear*(1.-w));c*=mix(.62,1.,smoothstep(0.,2.6,vW.y));float drip=texture2D(uDetail,vec2(vW.x*.10,vW.y*.012)).g;c*=1.-.13*gNear*smoothstep(.50,.85,drip)*(1.-w)*smoothstep(0.,6.,vW.y);}
      else c=mix(c,vec3(.78,.82,.88),uSnow*.9);diffuseColor=vec4(c,1.);`).replace('#include <normal_fragment_maps>', `if(gNear>.02&&gWin<.5){vec3 up1=vec3(0.,1.,0.);vec3 gn=normalize(vWN0),tx=roof>.5?vec3(1.,0.,0.):normalize(cross(up1,gn)+1e-5),ty=roof>.5?vec3(0.,0.,1.):up1;normal=normalize(normal+(viewMatrix*vec4((tx*sfB.x+ty*sfB.y)*gNear*.8,0.)).xyz);}`)
      .replace('#include <emissivemap_fragment>', `float nightK=1.-smoothstep(.0,1.6,dot(uSunE,vec3(.33)));{float r=h1(gId+floor(vColor.r*97.)*7.);totalEmissiveRadiance+=mix(vec3(1.,.70,.38),vec3(1.,.90,.72),step(.5,h1(gId+9.)))*nightK*gWin*step(.55,mix(max(r,gShop*.9),.62,smoothstep(500.,900.,dist)))*(.24-.08*gShop)*(.55+.45*fract(r*7.3))*mix(1.,gGls*(.55+.45*smoothstep(-.4,.3,fract(vW.y/3.2)-.5)),gNear);
       if(gGls>.01){vec3 vd=vRel/dist,rr=reflect(vd,normalize(vWN0));float F=.06+.94*pow(1.-clamp(-dot(vd,normalize(vWN0)),0.,1.),5.);totalEmissiveRadiance+=skyAt(normalize(vec3(rr.x,abs(rr.y)+.04,rr.z)))*F*gGls*.75;}}`); });
  const touch = matchMedia('(pointer:coarse)').matches, FAR = gfx.level.q > 1 ? (touch ? 3600 : 4600) : 2600, MOST = gfx.level.q > 1 ? (touch ? 2000 : 2600) : 1500;
  function raise(t, b) {
    // no other house may stand where our terminal and its apron are
    { const T = []; for (const q of built.values()) if (q.term) T.push(q); if (T.length) { const w = A.k / Z, X = E.toX(t.i / Z), Y = E.toZ(t.j / Z), gone = new Set(); for (const q of T) { const e = q.term, cx = q.ox + e.x * q.sc - X, cz = q.oz + e.z * q.sc - Y; if (Math.hypot(cx, cz) > 3500) continue; for (let i = 0; i < b.P.length / 3; i++) { const x = b.P[i * 3] * w - cx, z = b.P[i * 3 + 2] * w - cz, a = x * e.ux + z * e.uz, d = -(x * e.nx + z * e.nz); if (Math.abs(a) < e.L / 2 + 12 && d > -e.apron && d < e.D + 19) gone.add(b.G[i * 2] * 9e5 + b.G[i * 2 + 1]); } } if (gone.size) b.I = b.I.filter((v, i, L) => !gone.has(b.G[L[i - i % 3] * 2] * 9e5 + b.G[L[i - i % 3] * 2 + 1])); } }
    const n = b.P.length / 3, w = A.k / Z, X = t.i / Z, Y = t.j / Z; let gx = -1, gz = -1, h = 0; for (let i = 0; i < n; i++) { if (b.G[i * 2] !== gx || b.G[i * 2 + 1] !== gz) { gx = b.G[i * 2]; gz = b.G[i * 2 + 1]; h = E.groundAt(E.toX(X + gx / Z), E.toZ(Y + gz / Z)); } b.P[i * 3] *= w; b.P[i * 3 + 2] *= w; b.P[i * 3 + 1] = b.P[i * 3 + 1] <= 0 ? h - 2.5 : h + b.P[i * 3 + 1]; }
    const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.BufferAttribute(b.P, 3)); g.setAttribute('normal', new THREE.BufferAttribute(b.N, 4, true)); g.setAttribute('color', new THREE.BufferAttribute(b.C, 4, true)); g.setAttribute('uv', new THREE.BufferAttribute(b.K, 2)); g.setIndex(new THREE.BufferAttribute(b.I, 1)); const m = new THREE.Mesh(g, wall); m.castShadow = gfx.level.q > 0; m.receiveShadow = true; m.name = 'houses'; t.k = A.k; t.mesh = m; place(t); scene.add(m);
  }
  const place = t => { const s = A.k / t.k; t.mesh.position.set(E.toX(t.i / Z), 0, E.toZ(t.j / Z)); t.mesh.scale.set(s, 1, s); t.mesh.updateMatrixWorld(true); };
  function drop(t) { if (t.mesh) { scene.remove(t.mesh); t.mesh.geometry.dispose(); t.mesh = null; } blocks.delete(t.key); t.gone = true; }
  function town() {
    const p = camera.position, w = A.k / Z, cx = E.mX(p.x) * Z, cy = E.mY(p.z) * Z, R = Math.ceil(FAR / w), high = p.y - E.groundAt(p.x, p.z) > 3500, want = [];
    if (!high && gfx.level.q > 0 && !gfx.off.trees) for (let j = Math.floor(cy) - R; j <= Math.floor(cy) + R; j++) for (let i = Math.floor(cx) - R; i <= Math.floor(cx) + R; i++) { const d = Math.hypot(Math.max(i - cx, 0, cx - i - 1), Math.max(j - cy, 0, cy - j - 1)) * w; if (d < FAR) want.push([d, i, j]); } want.sort((a, b) => a[0] - b[0]);
    for (const [d, i, j] of want) { const key = i * 1e6 + j; let t = blocks.get(key); if (t) { t.seen = clock; continue; } t = { key, i, j, mesh: null, seen: clock, gone: false }; blocks.set(key, t); staff.ask('blocks', [i, j, d < 2500 ? MOST : MOST >> 1], 8 - d / 1000, () => t.gone).then(b => { if (t.gone || !on) return; t.wait = b; }, () => blocks.delete(key)); }
    for (const t of [...blocks.values()]) if (clock - t.seen > 6) drop(t);
  }

  // ---------- where plants grow ----------
  const plants = new Map(), plant = (i, j) => { const k = i * 1e6 + j; let t = plants.get(k); if (!t) { t = { m: null, bad: false }; plants.set(k, t); if (plants.size > 60) plants.delete(plants.keys().next().value); staff.ask('cover', [i, j], 30, () => plants.get(k) !== t).then(m => { t.m = m; }, () => { t.m = new Uint8Array(262144); }); } return t; };
  const cover = (x, z, ch) => { if (!ch) for (const b of built.values()) if (b.open((x - b.ox) / b.sc, (z - b.oz) / b.sc)) return 0; const X = E.mX(x) * Z, Y = E.mY(z) * Z, i = Math.floor(X), j = Math.floor(Y), t = plants.get(i * 1e6 + j); return t && t.m ? t.m[(Math.floor((Y - j) * 256) * 256 + Math.floor((X - i) * 256)) * 4 + ch] / 255 : ch === 2 ? 1 : 0; };
  cover.ready = (x, z, w) => { if (bare) return false; let ok = true; for (const v of [0, w]) for (const u of [0, w]) if (!plant(Math.floor(E.mX(x + u) * Z), Math.floor(E.mY(z + v) * Z)).m) ok = false; return ok; };
  cover.pines = h => { const l = Math.abs(A.lat); return clamp((l - 38) / 26, 0, 0.8) + clamp((h - 500 - Math.max(0, 40 - l) * 55) / 900, 0, 0.9); };

  // ---------- grass right around you ----------
  const pn = 64, pa = new Float32Array(pn * pn * 4), pt = new THREE.DataTexture(pa, pn, pn, THREE.RGBAFormat, THREE.FloatType), pc = [1e9, 0]; PATCH.uPat.value = pt;
  function mow() {
    const p = camera.position; if (Math.hypot(p.x - pc[0], p.z - pc[1]) < 18 || p.y - E.groundAt(p.x, p.z) > 20) return; pc[0] = p.x; pc[1] = p.z; const x0 = Math.round(p.x / 2) * 2 - 64, z0 = Math.round(p.z / 2) * 2 - 64; cover.ready(p.x - 64, p.z - 64, 128);
    for (let j = 0; j < pn; j++) for (let i = 0; i < pn; i++) { const x = x0 + i * 2, z = z0 + j * 2, o = (j * pn + i) * 4; pa[o] = E.groundAt(x, z); pa[o + 1] = paved(x, z) ? 0 : cover(x, z, 1); } if (!cover.ready(p.x - 64, p.z - 64, 128)) pc[0] = 1e9; pt.needsUpdate = true; PATCH.uPatch.value.set(x0, z0, 2, 1);
  }

  // ---------- going there and coming back ----------
  function away(v) {
    if (v && !on) { home.sun = U.uSunH.value; home.hgt = gfx.HGT.value; U.uSunH.value = E.flatSun; gfx.HGT.value = low; terrain.land.visible = terrain.sea.visible = false; airports.show(false); PAVED.length = 0; swap.paved = paved; swap.lift = lift; swap.cover = cover; E.setShape(shape, pins); camera.far = 450000; on = true; E.turn(true); { const w = swap.water; swap.water = (x, z) => !paved(x, z) && w(x, z); } PATCH.uPatch.value.w = 0; }
    if (!v && on) { on = false; here = null; E.turn(false); U.uSunH.value = home.sun; gfx.HGT.value = home.hgt; terrain.land.visible = terrain.sea.visible = true; airports.show(true); for (const b of [...built.values()]) remove(b); for (const t of [...blocks.values()]) drop(t); swap.paved = swap.lift = swap.cover = null; PATCH.uPatch.value.w = 0; pc[0] = 1e9; camera.far = 250000; AIRPORTS.splice(0, AIRPORTS.length, ...home.ports); PAVED.splice(0, 0, ...home.paved); trees().replant(); onPorts(); }
    camera.updateProjectionMatrix();
  }
  const api = {
    E, built, blocks, deck: (x, z) => { for (const b of built.values()) { const u = (x - b.ox) / b.sc, v = (z - b.oz) / b.sc; if (b.deck && (b.strip(u, v) > 0 || b.paved(u, v))) return b.deck(u, v); } return null; }, houses(v) { wall.visible = v; }, get on() { return on; }, get here() { return here; }, get at() { return on ? [A.lat, A.lon] : [0, 0]; }, get spot() { return on ? [latOf(E.mY(s.p[2])), lonOf(E.mX(s.p[0]))] : null; }, home: () => away(false),
    // fetch everything for one airport and settle there. tell(0..1) reports how far along it is
    async go(p, tell = () => {}) {
      if (busy) return false; busy = true; try {
        B = B || await openBook(); tell(0.05); for (const b of [...built.values()]) remove(b); for (const t of [...blocks.values()]) drop(t); bare = true; away(true); here = p; E.leave(); E.anchor(p.lat, p.lon); trees().replant(); pc[0] = 1e9; E.prime(0, 0, 13); const port = await build(p); if (!port) return false; tell(0.4); add(port); bare = false; AIRPORTS.splice(0, AIRPORTS.length, port.entry); onPorts(); const q0 = s.p; s.p = [port.entry.x, 0, port.entry.z]; crisp(); crisp(); s.p = q0; return port;
      } finally { busy = bare = false; }
    },
    // wait until the ground in view is sharp enough to look at
    async settle(tell = () => {}, most = 25000) { const t0 = performance.now(); let calm = 0, top = 1; while (performance.now() - t0 < (E.stats.shown ? most : most * 2.4)) { camera.updateMatrixWorld(); E.prime(s.p[0], s.p[2]); api.draw(); const st = E.stats, left = st.missing + st.fresh; top = Math.max(top, left); if (st.shown && (st.best >= 13 ? left < 3 : !left && !st.waiting)) { if (++calm > 3) break; } else calm = 0; tell(0.4 + 0.6 * clamp(1 - left / top, 0, 1)); await nap(50); } },
    toHere(at, x, z) { const la = at[0], k0 = ROUND * Math.cos(la * DEG); return [E.toX(X_(at[1]) + x / k0), E.toZ(Y_(la) + z / k0)]; },
    draw() { if (on) { E.update(camera); mow(); } },
    step(dt) {
      if (!on) return; const was = clock; clock += dt; const p = s.p; for (const t of blocks.values()) if (t.wait) { const b = t.wait; t.wait = null; if (b.count) raise(t, b); break; }
      if (Math.floor(clock * 2) !== Math.floor(was * 2)) { town(); const c = camera.position; low.image.data[0] = THREE.DataUtils.toHalfFloat(E.groundAt(c.x, c.z)); low.needsUpdate = true; }
      if (Math.floor(clock / 2) !== Math.floor(was / 2) && B && !busy) {
        // a long way from the middle of the flat map: bring the middle along
        if (Math.hypot(p[0], p[2]) > 45000 && !s.wheelsDown) { const la = latOf(E.mY(p[2])), lo = lonOf(E.mX(p[0])), move = E.anchor(la, lo); for (const b of built.values()) seat(b); for (const t of blocks.values()) if (t.mesh) place(t); trees().replant(); pc[0] = 1e9; onMove(move); }
        const la = latOf(E.mY(p[2])), lo = lonOf(E.mX(p[0])), near = B.near(la, lo, 32000).filter(e => e[1].size > 0 || e[0] < 14000).slice(0, 5); for (const b of [...built.values()]) if (metres(la, lo, b.p.lat, b.p.lon) > 60000) remove(b); crisp();
        const next = near.find(e => !built.has(e[1].i) && !e[1].fail); if (next && built.size < 7) { busy = true; const q = next[1]; build(q).then(b => { if (b && on) add(b); }, () => { q.fail = true; }).finally(() => { busy = false; }); } sort();
      }
    },
  };
  return api;
}

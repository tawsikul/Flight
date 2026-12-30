// Where planes park, the way from there to the runway, and the green line on the ground that shows it.
import * as THREE from 'https://cdnjs.cloudflare.com/ajax/libs/three.js/0.160.0/three.module.min.js';
import { AIRPORTS, PAVED, env, DEG } from './world.js';

const clamp = (x, a, b) => (x < a ? a : x > b ? b : x);

// ---------- the web of taxiways: points joined by lines, and the shortest way through ----------
export function makeWeb() {
  const P = [], grid = new Map(), S = 24, cell = (x, z) => Math.floor(x / S) * 1000003 + Math.floor(z / S);
  const around = (x, z, r, tell) => { const n = Math.ceil(r / S), i0 = Math.floor(x / S), j0 = Math.floor(z / S); for (let i = i0 - n; i <= i0 + n; i++) for (let j = j0 - n; j <= j0 + n; j++) for (const k of grid.get(i * 1000003 + j) || []) { const d = Math.hypot(P[k].x - x, P[k].z - z); if (d <= r) tell(k, d); } };
  const point = (x, z, snap = 2.5) => { let b = -1, bd = snap; around(x, z, snap, (k, d) => { if (d < bd) { bd = d; b = k; } }); if (b >= 0) return b; P.push({ x, z, e: [] }); const c = cell(x, z); if (!grid.has(c)) grid.set(c, []); grid.get(c).push(P.length - 1); return P.length - 1; };
  const join = (a, b, w = 1) => { if (a === b || P[a].e.some(e => e[0] === b)) return; const l = Math.hypot(P[a].x - P[b].x, P[a].z - P[b].z) * w; P[a].e.push([b, l]); P[b].e.push([a, l]); };
  const web = {
    P, join, point,
    line(t, w = 1) { let was = -1; for (let i = 0; i < t.length; i += 2) { if (was < 0) { was = point(t[i], t[i + 1]); continue; } const ax = t[i - 2], az = t[i - 1], l = Math.hypot(t[i] - ax, t[i + 1] - az), n = Math.max(1, Math.round(l / 40)); for (let k = 1; k <= n; k++) { const j = point(ax + (t[i] - ax) * k / n, az + (t[i + 1] - az) * k / n); join(was, j, w); was = j; } } return was; },
    nearest(x, z, r = 400, ok = null) { let b = -1, bd = 1e9; for (let q = 40; b < 0; q *= 2) { around(x, z, Math.min(q, r), (k, d) => { if (d < bd && (!ok || ok(P[k]))) { bd = d; b = k; } }); if (q >= r) break; } return b; },
    // a line that stops just beside another one belongs to it
    knit(r = 30) { for (let k = 0; k < P.length; k++) { if (P[k].e.length > 1) continue; const mine = new Set([k]); for (const [a] of P[k].e) { mine.add(a); for (const [b] of P[a].e) mine.add(b); } let b = -1, bd = r; around(P[k].x, P[k].z, r, (j, d) => { if (!mine.has(j) && d < bd) { bd = d; b = j; } }); if (b >= 0) join(k, b, 1); } },
    way(from, to) {
      const D = new Float64Array(P.length).fill(1e18), W = new Int32Array(P.length).fill(-1), H = [[0, from]]; D[from] = 0;
      const push = v => { H.push(v); let i = H.length - 1; while (i) { const p = (i - 1) >> 1; if (H[p][0] <= H[i][0]) break; [H[p], H[i]] = [H[i], H[p]]; i = p; } }, pop = () => { const v = H[0], l = H.pop(); if (H.length) { H[0] = l; let i = 0; for (;;) { let c = i * 2 + 1; if (c >= H.length) break; if (c + 1 < H.length && H[c + 1][0] < H[c][0]) c++; if (H[i][0] <= H[c][0]) break; [H[c], H[i]] = [H[i], H[c]]; i = c; } } return v; };
      while (H.length) { const [d, a] = pop(); if (a === to) break; if (d > D[a]) continue; for (const [b, l] of P[a].e) if (d + l < D[b]) { D[b] = d + l; W[b] = a; push([d + l, b]); } }
      if (D[to] > 1e17) return null; const out = []; for (let k = to; k >= 0; k = W[k]) out.push([P[k].x, P[k].z]); return out.reverse();
    },
  };
  return web;
}
// take the corners off a path
export function round(L, times = 3) { for (let t = 0; t < times; t++) { const o = [L[0]]; for (let i = 0; i < L.length - 1; i++) { const [a, b] = [L[i], L[i + 1]], q = Math.min(0.25, 26 / Math.max(1, Math.hypot(b[0] - a[0], b[1] - a[1]))); if (i) o.push([a[0] + (b[0] - a[0]) * q, a[1] + (b[1] - a[1]) * q]); if (i < L.length - 2) o.push([b[0] - (b[0] - a[0]) * q, b[1] - (b[1] - a[1]) * q]); } o.push(L[L.length - 1]); L = o; } return L; }

// ---------- stands at a real airport ----------
let book = null; const openStands = async () => (book = book || await fetch('e/stands.json').then(r => r.json()).catch(() => ({})));
// size: 2 big, 1 middle, 0 small. taxi: lines [x,z,x,z..]. rw: runways. houses: outlines [x,z,x,z..]. Everything in metres around the airport
export async function findStands({ code, size, lx, lz, taxi, rw, houses }) {
  const out = [], web = makeWeb(), G = size === 2 ? { away: 125, off: 50, room: 40, gap: 74, w: 64, l: 80 } : size === 1 ? { away: 70, off: 42, room: 32, gap: 58, w: 48, l: 62 } : { away: 42, off: 24, room: 13, gap: 26, w: 20, l: 24 };
  for (const t of taxi) web.line(t); web.knit(); const nT = web.P.length;
  const fromRw = (x, z) => { let d = 1e9; for (const r of rw) { const px = x - r.x, pz = z - r.z, al = Math.max(0, Math.abs(px * r.dx + pz * r.dz) - r.len / 2), ac = Math.abs(pz * r.dx - px * r.dz); d = Math.min(d, Math.hypot(al, ac)); } return d; };
  // corners of houses, to keep wings out of walls
  const hg = new Map(), HS = 40; for (const h of houses) for (let i = 0; i < h.length; i += 2) { const j = (i + 2) % h.length, l = Math.hypot(h[j] - h[i], h[j + 1] - h[i + 1]), n = Math.max(1, Math.ceil(l / 14)); for (let e = 0; e < n; e++) { const x = h[i] + (h[j] - h[i]) * e / n, z = h[i + 1] + (h[j + 1] - h[i + 1]) * e / n, k = Math.floor(x / HS) * 100003 + Math.floor(z / HS); if (!hg.has(k)) hg.set(k, []); hg.get(k).push(x, z); } }
  const wall = (x, z, r) => { let d = 1e9; const n = Math.ceil(r / HS), i0 = Math.floor(x / HS), j0 = Math.floor(z / HS); for (let i = i0 - n; i <= i0 + n; i++) for (let j = j0 - n; j <= j0 + n; j++) { const q = hg.get(i * 100003 + j); if (q) for (let k = 0; k < q.length; k += 2) d = Math.min(d, Math.hypot(q[k] - x, q[k + 1] - z)); } return d; };
  // large buildings are most likely the terminal and the hangars
  const big = []; for (const h of houses) { let a = 0; for (let i = 0; i < h.length; i += 2) { const j = (i + 2) % h.length; a += h[i] * h[j + 1] - h[j] * h[i + 1]; } a = Math.abs(a / 2); if (a > (size === 2 ? 3500 : size ? 900 : 300)) for (let i = 0; i < h.length; i += 2) big.push(h[i], h[i + 1], Math.min(1, 0.45 + a / 16000)); }
  const hall = (x, z) => { let v = 0; for (let i = 0; i < big.length; i += 3) { const d = Math.hypot(big[i] - x, big[i + 1] - z); if (d < 420) v = Math.max(v, big[i + 2] * (1 - d / 420)); } return v * 6; };
  const add = (x, z, hdg, name, real) => { const dx = Math.sin(hdg * DEG), dz = -Math.cos(hdg * DEG); if (out.some(o => Math.hypot(o.x - x, o.z - z) < (real ? 18 : G.gap))) return; out.push({ x, z, hdg: (hdg + 360) % 360, dx, dz, name, real, w: G.w, l: G.l, near: wall(x, z, 90) }); };
  // the ones people have written down
  const list = (await openStands())[code]; if (list) for (const q of list.split(';')) { const [la, lo, h, n] = q.split(','), x = lx(+lo), z = lz(+la); if (fromRw(x, z) > (size ? 75 : 32)) add(x, z, +h, n || 'Stand', true); }
  // none known: beside a taxiway, away from the runway, where nothing is in the way
  for (let pass = 0; pass < 2 && out.length < (pass ? 1 : 4) && nT; pass++) {
    if (pass) { if (!size) break; Object.assign(G, { away: 46, off: 30, room: 22, gap: 40, w: 34, l: 42 }); }      // a small apron close to the runway: look again with less room
    const L = []; for (let k = 0; k < nT; k++) { const p = web.P[k]; if (!p.e.length || p.e.length > 2 || fromRw(p.x, p.z) < G.away) continue; const q = web.P[p.e[0][0]], q2 = p.e.length > 1 ? web.P[p.e[1][0]] : p; let ux = q2.x - q.x, uz = q2.z - q.z; const ul = Math.hypot(ux, uz) || 1; ux /= ul; uz /= ul;
      if (p.e.length === 1) { let on = false; for (let i = 0; i < nT && !on; i++) { const t = web.P[i], ex = t.x - p.x, ez = t.z - p.z; if (Math.hypot(ex, ez) < G.off * 1.6 && ex * ux + ez * uz > 6) on = true; } if (!on && wall(p.x, p.z, G.room) > G.room * 0.8) L.push([1.5 + hall(p.x, p.z), p.x, p.z, Math.atan2(ux, -uz) / DEG]); continue; }
      for (const s of [-1, 1]) { const nx = -uz * s, nz = ux * s, x = p.x + nx * G.off, z = p.z + nz * G.off; if (fromRw(x, z) < G.away + G.off * 0.5) continue; let busy = false; for (let i = 0; i < nT && !busy; i++) { const t = web.P[i]; if (Math.hypot(t.x - x, t.z - z) < G.off * 0.86) busy = true; } if (busy) continue; const here = wall(x, z, 130); if (here < G.room) continue; const front = wall(x + nx * G.l * 0.75, z + nz * G.l * 0.75, 90); L.push([(front < 60 ? 0.6 : 0) + hall(x + nx * G.l * 0.6, z + nz * G.l * 0.6) - fromRw(x, z) / 4000, x, z, Math.atan2(nx, -nz) / DEG]); } }
    L.sort((a, b) => b[0] - a[0]); for (const [, x, z, h] of L) { if (out.length >= 14) break; add(x, z, h, 'Stand ' + (out.length + 1), false); }
  }
  // no taxiways at all: on the grass beside the runway, facing it
  if (!out.length) { const r = rw[0]; for (const [e, s] of [[-0.36, 1], [-0.36, -1], [0.36, 1]]) { const o = r.wid / 2 + G.off + 8, x = r.x + r.dx * r.len * e - r.dz * s * o, z = r.z + r.dz * r.len * e + r.dx * s * o; if (wall(x, z, G.room) > G.room * 0.7) { add(x, z, Math.atan2(r.dz * s, r.dx * s) / DEG, 'Beside the runway', false); const q = out[out.length - 1]; if (q) q.lead = [x, z, x + r.dz * s * o, z - r.dx * s * o]; } } }
  // runways belong to the web too, but rolling along one costs more
  for (const r of rw) web.line([r.x - r.dx * r.len / 2, r.z - r.dz * r.len / 2, r.x + r.dx * r.len / 2, r.z + r.dz * r.len / 2], 1.8);
  for (let k = 0; k < nT; k++) { const p = web.P[k]; if (p.e.length > 1) continue; for (const r of rw) { const px = p.x - r.x, pz = p.z - r.z, al = px * r.dx + pz * r.dz, ac = pz * r.dx - px * r.dz; if (Math.abs(ac) > r.wid / 2 + 45 || Math.abs(al) > r.len / 2 + 40) continue; const c = clamp(al, -r.len / 2, r.len / 2), n = web.nearest(r.x + r.dx * c, r.z + r.dz * c, 60, q => q !== p && Math.abs((q.z - r.z) * r.dx - (q.x - r.x) * r.dz) < 1); if (n >= 0) web.join(k, n, 1); } }
  // the way in to each stand
  for (const q of out) {
    if (!q.lead) { const bx = q.x - q.dx * G.l * 0.5, bz = q.z - q.dz * G.l * 0.5; let n = web.nearest(bx, bz, 320, p => fromRw(p.x, p.z) > 30), n2 = web.nearest(q.x, q.z, 60, p => fromRw(p.x, p.z) > 30); if (n2 >= 0 && Math.hypot(web.P[n2].x - q.x, web.P[n2].z - q.z) < 4) { q.k = n2; q.in = true; const a = web.P[n2].e[0]; if (a) { const b = web.P[a[0]]; q.in = (b.x - q.x) * q.dx + (b.z - q.z) * q.dz < 0; } continue; }
      if (n < 0) { q.lead = null; q.k = -1; continue; } const p = web.P[n]; q.in = (p.x - q.x) * q.dx + (p.z - q.z) * q.dz < 0; const m = q.in ? -0.32 : 0.32; q.lead = [q.x, q.z, q.x + q.dx * G.l * m, q.z + q.dz * G.l * m, p.x, p.z]; } else q.in = false;
    web.line(q.lead); q.k = web.nearest(q.x, q.z, 6);
  }
  web.knit(30); return { stands: out.filter(q => q.k >= 0), web };
}

// ---------- the island ----------
const ISLE = [
  () => { const L = []; for (let i = 0; i < 7; i++) L.push({ al: -30 + i * 110, nose: 390, turn: 90, name: 'Gate ' + (i + 1), kind: 'airliner', in: true }); for (let i = 0; i < 6; i++) L.push({ al: -1470 + i * 62, ac: 300, turn: 270, name: 'Hangar ' + (i + 1), kind: 'fighter' }); for (let i = 0; i < 6; i++) L.push({ al: -740 + i * 34, ac: 330, turn: 270, name: 'Parking ' + (i + 1), kind: 'prop' }); L.push({ al: -514, ac: 296, turn: 270, name: 'Cargo 1', kind: 'cargo' }); return L; },
  () => [0, 1, 2, 3].map(i => ({ al: -345 + i * 30, ac: 64, turn: 270, name: 'Parking ' + (i + 1), kind: 'prop' })),
];
const webs = new Map();
function isleWeb(a, i) {
  if (webs.has(i)) return webs.get(i); const w = makeWeb(), at = (al, ac) => [a.x + a.dx * al - a.dz * ac, a.z + a.dz * al + a.dx * ac], line = (...q) => { const t = []; for (let k = 0; k < q.length; k += 2) t.push(...at(q[k], q[k + 1])); w.line(t); };
  if (!i) { line(-1775, 200, 1775, 200); for (const al of [-1750, -900, 0, 900, 1750]) line(al, 200, al, 0); line(-100, 262, 700, 262); for (const al of [-100, 80, 300, 520, 700]) line(al, 262, al, 200); for (const [k, al, ac, l, d] of PAVED) if (k === 0 && ac > 270 && l < 500) { line(al - l / 2 + 10, ac - d / 2 + 16, al + l / 2 - 10, ac - d / 2 + 16); line(al, ac - d / 2 + 16, al, 200); line(al - l / 2 + 40, ac - d / 2 + 16, al - l / 2 + 40, 200); } }
  else { line(-300, 46, 130, 46); line(120, 46, 120, 0); }
  { const t = [...at(-a.len / 2, 0), ...at(a.len / 2, 0)]; w.line(t, 1.8); } w.knit(24); webs.set(i, w); return w;
}

// ---------- everything the game asks for ----------
export function makeStands({ scene }) {
  // the airport's own coordinates -> the world
  const out = (a, x, z) => (a.real ? [a.real.ox + x * a.real.sc, a.real.oz + z * a.real.sc] : [x, z]), into = (a, x, z) => (a.real ? [(x - a.real.ox) / a.real.sc, (z - a.real.oz) / a.real.sc] : [x, z]);
  const webOf = a => (a.real ? a.real.web : isleWeb(a, Math.max(0, AIRPORTS.indexOf(a))));
  const FIT = { cargo: [/cargo|freight|apron|ramp/i, /\bga\b|gate|dock|pier|terminal|general|tie|private|fbo/i], airliner: [/gate|stand|dock|pier|terminal|^[a-z]?\s?\d+[a-z]?$/i, /\bga\b|general|cargo|freight|hangar|maint|tie|milit|private|fbo/i], prop: [/\bga\b|general|tie|ramp|hangar|parking|private|fbo|apron/i, /gate|dock|pier|terminal|cargo|freight/i], fighter: [/milit|hangar|ramp|apron|cargo|air force|afb/i, /gate|dock|pier|terminal/i] };
  function all(a) {
    if (!a.real) { const i = Math.max(0, AIRPORTS.indexOf(a)); return (ISLE[i] ? ISLE[i]() : []).map(q => { const at = (al, ac) => [a.x + a.dx * al - a.dz * ac, a.z + a.dz * al + a.dx * ac]; return { ...q, at, hdg: (a.hdg + q.turn) % 360 }; }); }
    return a.real.stands || [];
  }
  // a free stand that suits this plane: { x, z, hdg, name, in }. free(x, z) says whether a friend is not standing there
  function pick(a, P, free = () => true, luck = Math.random()) {
    const K = P.mil ? 'fighter' : P.cargo ? 'cargo' : P.kind, L = all(a); if (!L.length) return null; const [yes, no] = FIT[K], half = P.length / 2;
    const S = L.map((q, i) => { let score = 0; if (q.kind) score = q.kind === K ? 5 : K === 'cargo' && q.kind === 'airliner' ? 2 : (K === 'airliner' || K === 'cargo') && q.kind === 'prop' ? -5 : q.kind === 'cargo' ? -9 : 0; else { if (yes.test(q.name)) score += 2; if (no.test(q.name)) score -= 2; if (q.real) score += 1; if (P.span > 30 && q.near < P.span / 2 - 4) score -= 3; } if (K === 'airliner' && a.real && a.real.term && a.real.term.gates.some(g => g[1] === q)) score += 4;      // right in front of the terminal
      return [score, q, i]; }).sort((x, y) => y[0] - x[0]);
    const top = S.filter(q => q[0] >= S[0][0] - 0.5).slice(0, 12), n = Math.floor(luck * top.length) % top.length, order = [...top.slice(n), ...top.slice(0, n), ...S.filter(q => !top.includes(q))];
    for (const [, q] of order) { let x, z, h = q.hdg, inn = !!q.in; if (q.at) [x, z] = q.at(q.al, q.ac ?? q.nose - half - 2); else { [x, z] = out(a, q.x, q.z); if (inn && K !== 'airliner' && K !== 'cargo') { h = (h + 180) % 360; inn = false; } } if (!free(x, z)) continue; return { x, z, hdg: h, name: /^\d|^[A-Z]\d/.test(q.name) ? 'Stand ' + q.name : q.name, in: inn, a }; }
    return null;
  }
  // the way from here to the start of a runway end (nav.js), or to a stand
  function way(a, x, z, to) { const w = webOf(a); if (!w) return null; const [x0, z0] = into(a, x, z), [x1, z1] = into(a, to.x, to.z), f = w.nearest(x0, z0, 700), t = w.nearest(x1, z1, 900); if (f < 0 || t < 0) return null; const L = w.way(f, t); if (!L) return null; L.push([x1, z1]); return L.map(p => out(a, p[0], p[1])); }

  // ---- the green line ----
  const mat = new THREE.MeshBasicMaterial({ color: new THREE.Color(0.25, 2.6, 0.7), transparent: true, opacity: 0.85, polygonOffset: true, polygonOffsetFactor: -2, polygonOffsetUnits: -30, depthWrite: false, side: THREE.DoubleSide }); let mesh = null, path = null;
  // Far ahead the line is thinner than a dot, and a line like that comes and goes from picture to picture, with all its glow.
  // So it never gets thinner than a dot and a half: it is drawn wider and that much fainter
  const uPx = { value: new THREE.Vector2(500, 400) }, vp = new THREE.Vector4(); mat.customProgramCacheKey = () => 'greenline';
  mat.onBeforeCompile = sh => { THREE.Material.prototype.onBeforeCompile.call(mat, sh); sh.uniforms.uPx = uPx;
    sh.vertexShader = sh.vertexShader.replace('void main() {', 'attribute vec2 sd;uniform vec2 uPx;varying float vThin;\nvoid main() {').replace('#include <begin_vertex>', `#include <begin_vertex>
      { vec3 sv=vec3(sd.x,0.,sd.y),dv=vec3(sd.y,0.,-sd.x)*4.;vec4 c0=projectionMatrix*modelViewMatrix*vec4(position-sv,1.),c1=projectionMatrix*modelViewMatrix*vec4(position,1.),c2=projectionMatrix*modelViewMatrix*vec4(position-sv+dv,1.);float k=1.;
        if(c0.w>1.&&c1.w>1.&&c2.w>1.){vec2 a=(c1.xy/c1.w-c0.xy/c0.w)*uPx,b=normalize((c2.xy/c2.w-c0.xy/c0.w)*uPx+vec2(1e-6));k=clamp(.75/max(abs(a.x*b.y-a.y*b.x),1e-4),1.,120.);}
        transformed+=sv*(k-1.);vThin=1./k; }`);
    sh.fragmentShader = sh.fragmentShader.replace('void main() {', 'varying float vThin;\nvoid main() {').replace('#include <opaque_fragment>', 'diffuseColor.a*=vThin;\n#include <opaque_fragment>'); };
  function hide() { if (mesh) { scene.remove(mesh); mesh.geometry.dispose(); mesh = null; } path = null; }
  function show(L, w = 0.5) {
    hide(); if (!L || L.length < 2) return; path = round(L); const P = [], I = [], D = [], step = 12, pts = [path[0]]; for (let i = 1; i < path.length; i++) { const a = path[i - 1], b = path[i], l = Math.hypot(b[0] - a[0], b[1] - a[1]), n = Math.max(1, Math.ceil(l / step)); for (let k = 1; k <= n; k++) pts.push([a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n]); }
    const o = pts[0]; for (let i = 0; i < pts.length; i++) { const a = pts[Math.max(0, i - 1)], b = pts[Math.min(pts.length - 1, i + 1)]; let dx = b[0] - a[0], dz = b[1] - a[1]; const l = Math.hypot(dx, dz) || 1; dx /= l; dz /= l; for (const s of [-1, 1]) { const x = pts[i][0] - dz * s * w / 2, z = pts[i][1] + dx * s * w / 2; P.push(x - o[0], env.height(x, z) + 0.09, z - o[1]); D.push(-dz * s * w / 2, dx * s * w / 2); } if (i) { const n = i * 2; I.push(n - 2, n - 1, n, n - 1, n + 1, n); } }
    const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(P, 3)); g.setAttribute('sd', new THREE.Float32BufferAttribute(D, 2)); g.setIndex(I); mesh = new THREE.Mesh(g, mat); mesh.onBeforeRender = r => { r.getCurrentViewport(vp); uPx.value.set(vp.z / 2, vp.w / 2); }; mesh.position.set(o[0], 0, o[1]); mesh.frustumCulled = false; mesh.renderOrder = -1; scene.add(mesh);
  }
  // how far a spot is from the line, how much of the line is left from there, and which way it goes there
  function along(x, z, ahead = 0) { if (!path) return null; let bd = 1e9, bi = 0, bt = 0; for (let i = 1; i < path.length; i++) { const a = path[i - 1], b = path[i], ex = b[0] - a[0], ez = b[1] - a[1], l2 = ex * ex + ez * ez || 1, t = clamp(((x - a[0]) * ex + (z - a[1]) * ez) / l2, 0, 1), d = Math.hypot(a[0] + ex * t - x, a[1] + ez * t - z); if (d < bd) { bd = d; bi = i; bt = t; } } let left = 0; for (let i = bi; i < path.length; i++) { const l = Math.hypot(path[i][0] - path[i - 1][0], path[i][1] - path[i - 1][1]); left += i === bi ? l * (1 - bt) : l; } let i = bi, t = bt, go = ahead; for (;;) { const l = Math.hypot(path[i][0] - path[i - 1][0], path[i][1] - path[i - 1][1]), r = l * (1 - t); if (go <= r || i === path.length - 1) { t = Math.min(1, t + go / (l || 1)); break; } go -= r; i++; t = 0; } const a = path[i - 1], b = path[i]; return { d: bd, left, x: a[0] + (b[0] - a[0]) * t, z: a[1] + (b[1] - a[1]) * t, hdg: (Math.atan2(b[0] - a[0], -(b[1] - a[1])) / DEG + 360) % 360 }; }
  return { all, pick, way, show, hide, along, see(v) { if (mesh) mesh.visible = v; }, webOf, get path() { return path; }, move(shift) { if (!path) return; const p = path.map(q => shift(q[0], q[1])); show(p); } };
}

// The world: one fixed island that every player sees the same way.
// No drawing here. game.js draws it, phys.js lands on it.

// The heights come from w/height.json: ridges and rain erosion worked out beforehand.

export const SIZE = 36000, DEG = Math.PI / 180;

// hdg is the compass direction the runway points (0 = north = -Z, 90 = east = +X)
export const AIRPORTS = [
  { name: 'Home', x: 0, z: 0, hdg: 0, len: 3600, wid: 60, elev: 14, plain: 7500 },   // a wide plain, so heavy jets have room to climb
  { name: 'Ridge', x: 9500, z: -9500, hdg: 60, len: 1000, wid: 26, elev: 320, plain: 2300 },
];
for (const a of AIRPORTS) { a.dx = Math.sin(a.hdg * DEG); a.dz = -Math.cos(a.hdg * DEG); }

const clamp = (x, a, b) => (x < a ? a : x > b ? b : x);
const smooth = (a, b, x) => { const t = clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); };

// repeatable random numbers, so trees and hills are the same for everyone
export function rng(seed) { return () => { seed = (seed + 0x6D2B79F5) | 0; let t = Math.imul(seed ^ (seed >>> 15), 1 | seed); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; }; }
function hash(ix, iz) { let n = Math.imul(ix, 374761393) + Math.imul(iz, 668265263); n = Math.imul(n ^ (n >>> 13), 1274126177); return ((n ^ (n >>> 16)) >>> 0) / 4294967296; }
function noise(x, z) {
  const ix = Math.floor(x), iz = Math.floor(z), fx = x - ix, fz = z - iz, u = fx * fx * (3 - 2 * fx), v = fz * fz * (3 - 2 * fz);
  const a = hash(ix, iz), b = hash(ix + 1, iz), c = hash(ix, iz + 1), d = hash(ix + 1, iz + 1);
  return a + (b - a) * u + (c - a) * v + (a - b - c + d) * u * v;
}
export function fbm(x, z, oct = 5) { let s = 0, a = 0.5, t = 0; for (let i = 0; i < oct; i++) { s += a * noise(x, z); t += a; a *= 0.5; x = x * 2.03 + 17.1; z = z * 2.03 + 9.7; } return s / t; }

// where a point is, measured along and across an airport's runway
export function onRunway(a, x, z) { const px = x - a.x, pz = z - a.z; return { along: px * a.dx + pz * a.dz, across: px * -a.dz + pz * a.dx }; }

// hard surfaces besides the runways: [airport, along, across, length along, width across, kind]
export const PAVED = [
  [0, 0, 200, 3560, 25, 'taxi'], [0, -1750, 121, 26, 182, 'link'], [0, -900, 121, 26, 182, 'link'], [0, 0, 121, 26, 182, 'link'], [0, 900, 121, 26, 182, 'link'], [0, 1750, 121, 26, 182, 'link'],
  [0, 300, 322, 860, 220, 'apron'], [0, -1300, 276, 420, 128, 'apron'], [0, -620, 300, 300, 176, 'apron'],
  [1, -300, 52, 130, 78, 'apron'], [1, 120, 30, 16, 34, 'link'], [1, -90, 46, 440, 12, 'taxi'],
];
const raw = typeof document === 'undefined' ? JSON.parse(await (await import('node:fs')).promises.readFile(new URL('./w/height.json', import.meta.url), 'utf8')) : await (await fetch('w/height.json')).json();
export const N = raw.N, CELL = SIZE / N, heights = new Float32Array((N + 1) * (N + 1));
{ const s = atob(raw.data); for (let i = 0; i < heights.length; i++) heights[i] = (s.charCodeAt(i * 2) + s.charCodeAt(i * 2 + 1) * 256) * raw.k + raw.off; raw.data = null; }

// on the real Earth the ground comes from somewhere else (earth.js); these take over when they are filled in
export const swap = { ground: null, water: null, paved: null, lift: null, cover: null };
// height of the land (below 0 means sea bed)
export function land(x, z) {
  if (swap.ground) return swap.ground(x, z);
  const gx = (x + SIZE / 2) / CELL, gz = (z + SIZE / 2) / CELL;
  if (gx < 0 || gz < 0 || gx >= N || gz >= N) return -60;
  const i = Math.floor(gx), j = Math.floor(gz), u = gx - i, v = gz - j, k = j * (N + 1) + i;
  const a = heights[k], b = heights[k + 1], c = heights[k + N + 1], d = heights[k + N + 2];
  return u + v <= 1 ? a + (b - a) * u + (c - a) * v : d + (c - d) * (1 - u) + (b - d) * (1 - v);   // the same two triangles that are drawn
}

// the runway lies 5 cm above the grass and the taxiways 3 cm, with a gentle lip, so tyres stand on it and not in it
const lip = (d, h) => h * clamp(1 + d / 1.4, 0, 1);
function slab(x, z) {
  let h = 0; for (let i = 0; i < AIRPORTS.length; i++) { const a = AIRPORTS[i], px = x - a.x, pz = z - a.z; if (px * px + pz * pz > 6.3e6) continue; const al = px * a.dx + pz * a.dz, ac = pz * a.dx - px * a.dz;
    h = Math.max(h, lip(Math.min(a.len / 2 - Math.abs(al), a.wid / 2 - Math.abs(ac)), 0.05)); for (const [k, l0, c0, l, wd] of PAVED) if (k === i) h = Math.max(h, lip(Math.min(l / 2 - Math.abs(al - l0), wd / 2 - Math.abs(ac - c0)), 0.03)); }
  return h;
}
// what the flight model needs to know about the ground
export const env = {
  wet: false,
  height: (x, z) => (swap.ground ? swap.ground(x, z) + (swap.lift ? swap.lift(x, z) : 0) : Math.max(land(x, z), 0) + slab(x, z)),
  // long gentle waves in the surface, in metres. The short ones a wide tyre rolls over without noticing; grass is five times rougher
  // than an old narrow strip, and a big airport's runway is several times smoother. deck: what is under the wheels now (game.js, deckNow)
  deck: { k: 1, joint: 0 },
  rough: (x, z) => { const k = env.paved(x, z) ? env.deck.k : 5; return k * (0.011 * Math.sin(x * 0.112 + z * 0.093 + 1.3 * Math.sin(z * 0.021)) + 0.0035 * Math.sin(x * 0.31 - z * 0.27 + 0.7) + (k > 1 ? 0.002 : 0.0005) * Math.sin(x * 1.21 + z * 0.97)); },
  isWater: (x, z) => (swap.water ? swap.water(x, z) : land(x, z) < 0),
  paved: (x, z) => swap.paved ? swap.paved(x, z) : AIRPORTS.some(a => { const r = onRunway(a, x, z); return Math.abs(r.along) < a.len / 2 && Math.abs(r.across) < a.wid / 2; })
    || PAVED.some(([k, al, ac, l, w]) => { const r = onRunway(AIRPORTS[k], x, z); return Math.abs(r.along - al) < l / 2 && Math.abs(r.across - ac) < w / 2; }),
};

// where a plane starts: near the runway's end, or in the air lined up to land.
// room = metres to leave behind the plane; out = how far out an air start begins
export function startPoint(a, inAir, room = 115, out = 2600) {
  const back = inAir ? a.len / 2 + out : a.len / 2 - room;
  return { x: a.x - a.dx * back, z: a.z - a.dz * back, hdg: a.hdg };
}

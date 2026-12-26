// The world: one fixed island that every player sees the same way.
// No drawing here. game.js draws it, phys.js lands on it.

export const SIZE = 36000, N = 240, CELL = SIZE / N;   // metres across, grid squares
export const DEG = Math.PI / 180;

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

function rawHeight(x, z) {
  const n = fbm(x / 7000 + 3.1, z / 7000 + 1.7);
  let h = (n - 0.36) * 1500;
  const ridge = 1 - Math.abs(2 * fbm(x / 2600 + 8.3, z / 2600 + 2.9, 4) - 1);
  h += smooth(0.5, 0.72, n) * ridge * ridge * 650;
  h -= smooth(13000, 17500, Math.hypot(x, z)) * 900;         // the island ends in sea
  for (const a of AIRPORTS) {                                // flat land around each runway
    const r = onRunway(a, x, z), over = Math.max(0, Math.abs(r.along) - a.len / 2 - 500), d = Math.hypot(over, r.across);
    h = a.elev + (h - a.elev) * smooth(450, a.plain, d);
  }
  return h;
}

export const heights = new Float32Array((N + 1) * (N + 1));
for (let j = 0; j <= N; j++) for (let i = 0; i <= N; i++) heights[j * (N + 1) + i] = rawHeight(-SIZE / 2 + i * CELL, -SIZE / 2 + j * CELL);

// height of the land (below 0 means sea bed)
export function land(x, z) {
  const gx = (x + SIZE / 2) / CELL, gz = (z + SIZE / 2) / CELL;
  if (gx < 0 || gz < 0 || gx >= N || gz >= N) return -30;
  const i = Math.floor(gx), j = Math.floor(gz), u = gx - i, v = gz - j, k = j * (N + 1) + i;
  const a = heights[k], b = heights[k + 1], c = heights[k + N + 1], d = heights[k + N + 2];
  return a + (b - a) * u + (c - a) * v + (a - b - c + d) * u * v;
}

// what the flight model needs to know about the ground
export const env = {
  height: (x, z) => Math.max(land(x, z), 0),
  isWater: (x, z) => land(x, z) < 0,
  paved: (x, z) => AIRPORTS.some(a => { const r = onRunway(a, x, z); return Math.abs(r.along) < a.len / 2 && Math.abs(r.across) < a.wid / 2; }),
};

// where a plane starts: near the runway's end, or in the air lined up to land.
// room = metres to leave behind the plane; out = how far out an air start begins
export function startPoint(a, inAir, room = 115, out = 2600) {
  const back = inAir ? a.len / 2 + out : a.len / 2 - room;
  return { x: a.x - a.dx * back, z: a.z - a.dz * back, hdg: a.hdg };
}

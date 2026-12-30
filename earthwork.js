// The heavy lifting for the real Earth, done beside the game so it never holds up a frame:
// fetching ground heights, pictures and map drawings, and painting sharp ground where the free pictures are blurry.
const VT = 'https://tiles.versatiles.org/tiles/', EOX = 'https://tiles.maps.eox.at/wmts/1.0.0/s2cloudless-2024_3857/default/g/', USGS = 'https://basemap.nationalmap.gov/arcgis/rest/services/USGSImageryOnly/MapServer/tile/';
import { squeeze } from './squeeze.js';
const PX = 512, clamp = (x, a, b) => (x < a ? a : x > b ? b : x), canvas = (w, h = w) => { if (typeof OffscreenCanvas !== 'undefined') return new OffscreenCanvas(w, h); const c = document.createElement('canvas'); c.width = w; c.height = h; return c; };
const cache = new Map();             // the last things fetched, so neighbours can share them
function keep(key, make, most = 36) { let p = cache.get(key); if (p) { cache.delete(key); cache.set(key, p); return p; } p = make(); cache.set(key, p); p.catch(() => cache.delete(key)); while (cache.size > most) { const k = cache.keys().next().value, o = cache.get(k); cache.delete(k); void o; } return p; }
async function get(url) { for (let t = 0; ; t++) { let r; try { r = await fetch(url); } catch (e) { if (t > 1) throw e; await new Promise(k => setTimeout(k, 700 * (t + 1))); continue; } if (r.ok) return r; if (r.status === 404 || r.status === 204) return null; if (t > 1) throw new Error('answer ' + r.status); await new Promise(k => setTimeout(k, 1200 * (t + 1))); } }
const picture = (url, raw) => keep(url, async () => { const r = await get(url); if (!r) return null; return createImageBitmap(await r.blob(), raw ? { colorSpaceConversion: 'none', premultiplyAlpha: 'none' } : undefined); });

// ---- ground heights: a picture whose colours spell out metres ----
export const H0 = 1000, HK = 6;      // stored as whole numbers: (metres + 1000) * 6
async function heights(z, x, y) {
  const im = await picture(`${VT}elevation-raster/${z}/${x}/${y}`, true), out = new Uint16Array(PX * PX); if (!im) return out.fill(H0 * HK);
  const c = canvas(PX), g = c.getContext('2d', { willReadFrequently: true }); g.drawImage(im, 0, 0, PX, PX); const d = g.getImageData(0, 0, PX, PX).data; for (let i = 0; i < out.length; i++) out[i] = clamp(Math.round((d[i * 4] * 256 + d[i * 4 + 1] + d[i * 4 + 2] / 256 - 32768 + H0) * HK), 0, 65535); return out;
}

// ---- map drawings (OpenStreetMap, packed as vector tiles) ----
export function parse(buf, want) {
  const b = new Uint8Array(buf), dv = new DataView(b.buffer, b.byteOffset, b.byteLength), td = new TextDecoder(); let p = 0;
  const vi = () => { let r = 0, m = 1, c; do { c = b[p++]; r += (c & 127) * m; m *= 128; } while (c & 128); return r; }, skip = w => { if (w === 0) vi(); else if (w === 1) p += 8; else if (w === 2) { const n = vi(); p += n; } else if (w === 5) p += 4; }, out = {};
  while (p < b.length) {
    const t = vi(); if (t !== 26) { skip(t & 7); continue; } const end = vi() + p, L = { name: '', keys: [], vals: [], ext: 4096, f: [] }; const at = p; let k;
    while (p < end) { k = vi(); if (k === 10) { const n = vi(); L.name = td.decode(b.subarray(p, p + n)); p += n; } else skip(k & 7); } if (want && !want.includes(L.name)) { p = end; continue; } p = at;
    while (p < end) {
      k = vi(); if (k === 18) { const n = vi(); L.f.push([p, p + n]); p += n; } else if (k === 26) { const n = vi(); L.keys.push(td.decode(b.subarray(p, p + n))); p += n; } else if (k === 40) L.ext = vi();
      else if (k === 34) { const e = vi() + p; let v = null; while (p < e) { const q = vi(), w = q >> 3; if (w === 1) { const n = vi(); v = td.decode(b.subarray(p, p + n)); p += n; } else if (w === 2) { v = dv.getFloat32(p, true); p += 4; } else if (w === 3) { v = dv.getFloat64(p, true); p += 8; } else if (w === 4 || w === 5) v = vi(); else if (w === 6) { const n = vi(); v = n % 2 ? -(n + 1) / 2 : n / 2; } else if (w === 7) v = !!vi(); else skip(q & 7); } L.vals.push(v); } else skip(k & 7);
    }
    p = end; const F = []; const back = p;
    for (const [a, e] of L.f) {
      p = a; let type = 0, tg = null, ge = null; while (p < e) { k = vi(); if (k === 24) type = vi(); else if (k === 18) { const n = vi(); tg = [p, p + n]; p += n; } else if (k === 34) { const n = vi(); ge = [p, p + n]; p += n; } else skip(k & 7); }
      const props = {}; if (tg) { p = tg[0]; while (p < tg[1]) { const i = vi(), j = vi(); props[L.keys[i]] = L.vals[j]; } }
      const rings = []; let cur = null, X = 0, Y = 0; if (ge) { p = ge[0]; while (p < ge[1]) { const c = vi(), id = c & 7, n = c >> 3; if (id === 7) { if (cur) cur.closed = true; continue; } for (let i = 0; i < n; i++) { const dx = vi(), dy = vi(); X += (dx >>> 1) ^ -(dx & 1); Y += (dy >>> 1) ^ -(dy & 1); if (id === 1) rings.push(cur = []); cur.push(X / L.ext, Y / L.ext); } } }
      F.push({ type, props, rings });
    }
    p = back; out[L.name] = F;
  }
  return out;
}
const LAYERS = ['ocean', 'water_polygons', 'water_lines', 'land', 'sites', 'streets', 'street_polygons', 'buildings', 'bridges', 'pier_polygons'];
export const drawing = (z, x, y) => keep(`v${z}/${x}/${y}`, async () => { const r = await get(`${VT}osm-vector/${z}/${x}/${y}`); return r ? parse(await r.arrayBuffer(), LAYERS) : {}; }, 90);

// ---- pictures of the ground ----
const usa = (la, lo) => (la > 24.4 && la < 49.4 && lo > -125 && lo < -66.8) || (la > 18.8 && la < 22.4 && lo > -160.6 && lo < -154.6) || (la > 17.8 && la < 18.6 && lo > -67.4 && lo < -65.1), lat = Y => Math.atan(Math.sinh(Math.PI * (1 - 2 * Y))) * 180 / Math.PI;
const sharp = new Map();             // is there a real air photo here? asked once per 5 km square
const photo = (z, x, y) => picture(`${VT}satellite-raster/${z}/${x}/${y}`);
const isSharp = (z, x, y) => { const s = z - 13, k = (x >> s) + '/' + (y >> s); if (!sharp.has(k)) sharp.set(k, photo(13, x >> s, y >> s).then(i => !!i, () => false)); return sharp.get(k); };
// the picture itself, and how deep it goes: 'photo' keeps sharpening, 'end' is as sharp as it gets
async function image(z, x, y) {
  if (z <= 12) { const im = await photo(z, x, y); return im ? { im, more: true } : null; }
  if (await isSharp(z, x, y)) { const im = await photo(z, x, y); if (im) return { im, more: z < 17 }; }
  const la = lat((y + 0.5) / 2 ** z), lo = (x + 0.5) / 2 ** z * 360 - 180, us = usa(la, lo);
  if (us && z <= 15) { const im = await quads((X, Y) => picture(`${USGS}${z + 1}/${Y}/${X}`), x, y); if (im) return { im: await fit(im, z, x, y), more: z < 15 }; }
  if (us && z > 15) return null; if (z > 16) return null;
  if (z === 13) { const im = await quads((X, Y) => picture(`${EOX}14/${Y}/${X}.jpg`), x, y); return im ? { im: await fit(calmed(im), z, x, y), more: true } : null; }
  return { im: await painted(z, x, y), more: z < 16 };
}
async function quads(one, x, y) { const q = await Promise.all([one(2 * x, 2 * y), one(2 * x + 1, 2 * y), one(2 * x, 2 * y + 1), one(2 * x + 1, 2 * y + 1)]); if (q.some(i => !i)) return null; const c = canvas(PX), g = c.getContext('2d', { willReadFrequently: true }); q.forEach((im, i) => g.drawImage(im, i % 2 * 256, (i >> 1) * 256, 256, 256)); return c; }
const calmed = c => { calm(c.getContext('2d', { willReadFrequently: true })); return c; };
// two sources never have quite the same colours: move the sharper one to the tone of the wide one
const small = canvas(16), sg = small.getContext('2d', { willReadFrequently: true });
const tone = (im, sx, sy, s) => { sg.drawImage(im, sx, sy, s, s, 0, 0, 16, 16); const d = sg.getImageData(0, 0, 16, 16).data, m = [0, 0, 0]; for (let i = 0; i < 256; i++) for (let k = 0; k < 3; k++) m[k] += d[i * 4 + k] / 256; return m; };
async function gainFor(im, z, x, y) { const s = z - 12, up = await photo(12, x >> s, y >> s).catch(() => null); if (!up) return [1, 1, 1]; const n = PX >> s, a = tone(up, (x & ((1 << s) - 1)) * n, (y & ((1 << s) - 1)) * n, n), b = tone(im, 0, 0, im.width); const s0 = clamp((a[0] + a[1] + a[2] + 18) / (b[0] + b[1] + b[2] + 18), 0.6, 1.35); return a.map((v, k) => clamp(s0 * ((v + 14) / (b[k] + 14) / s0) ** 0.45, 0.55, 1.4)); }
// free satellite pictures are pushed hard: bring back bare ground that burnt out to white, and calm the greens
function calm(g, w = PX) { const im = g.getImageData(0, 0, w, w), d = im.data; for (let i = 0; i < d.length; i += 4) { let r = d[i], G = d[i + 1], b = d[i + 2]; const l = r * 0.3 + G * 0.59 + b * 0.11, k = l > 120 ? (120 + (l - 120) * 0.42) / l : 1, s = 0.72; r = (l + (r - l) * s) * k; G = (l + (G - l) * s) * k; b = (l + (b - l) * s) * k; const h = Math.max(0, l - 110) / 145; d[i] = r + h * 6; d[i + 1] = G - h * 6; d[i + 2] = b - h * 26; } g.putImageData(im, 0, 0); }
function tint(g, k, w = PX) { // multiply each colour a little, up or down
  const dn = k.map(v => Math.round(255 * Math.min(1, v))), up = k.map(v => Math.round(255 * Math.max(0, v - 1))); g.globalCompositeOperation = 'multiply'; g.fillStyle = `rgb(${dn})`; g.fillRect(0, 0, w, w); if (up.some(v => v > 2)) { const c = canvas(w), h = c.getContext('2d'); h.drawImage(g.canvas, 0, 0); h.globalCompositeOperation = 'multiply'; h.fillStyle = `rgb(${up})`; h.fillRect(0, 0, w, w); g.globalCompositeOperation = 'lighter'; g.drawImage(c, 0, 0); } g.globalCompositeOperation = 'source-over';
}
// the same colour step for every square cut from one 2 km picture
const toneOf = (x, y, im) => keep(`t${x}/${y}`, async () => { if (!im) return [1, 1, 1]; const c = canvas(256), g = c.getContext('2d', { willReadFrequently: true }); g.drawImage(im, 0, 0, 256, 256); calm(g, 256); return gainFor(c, 14, x, y); });
async function fit(c, z, x, y) { const k = await gainFor(c, z, x, y); tint(c.getContext('2d'), k); return c; }

// where no air photo exists, paint one: the soft satellite picture below, and the real roads, water, fields and roofs drawn over it
let leaf = null, crop = null;
function patterns() {
  let s = 7; const r = () => { s = (s * 16807) % 2147483647; return s / 2147483647; }, make = (n, f) => { const c = canvas(256), g = c.getContext('2d'); f(g); return c; };
  leaf = make(256, g => { for (let i = 0; i < 1500; i++) { const x = r() * 256, y = r() * 256, q = 3 + r() * 5, d = r(); for (const ox of [0, 256, -256]) for (const oy of [0, 256, -256]) { g.fillStyle = `rgba(6,14,4,${0.30 + d * 0.2})`; g.beginPath(); g.arc(x + ox + q * 0.35, y + oy + q * 0.35, q, 0, 7); g.fill(); g.fillStyle = `rgba(${70 + d * 40 | 0},${92 + d * 40 | 0},${40 + d * 20 | 0},.34)`; g.beginPath(); g.arc(x + ox - q * 0.2, y + oy - q * 0.2, q * 0.72, 0, 7); g.fill(); } } });
  crop = make(256, g => { for (let i = 0; i < 64; i++) { g.fillStyle = `rgba(${i % 2 ? '255,245,200' : '10,20,0'},${0.05 + r() * 0.05})`; g.fillRect(0, i * 4, 256, 2.6); } });
}
const ROAD = { motorway: 24, trunk: 18, primary: 13, secondary: 11, tertiary: 9, unclassified: 6, residential: 6, living_street: 5, service: 4, pedestrian: 5, track: 3, footway: 1.8, path: 1.5, steps: 2, cycleway: 2.2, rail: 4, light_rail: 3, subway: 0, tram: 2.5, busway: 7 };
const LAND = { forest: 'w', wood: 'w', orchard: 'w', vineyard: 'c', farmland: 'c', grass: 'g', meadow: 'g', park: 'g', golf_course: 'g', scrub: 's', heath: 's', beach: 'b', sand: 'b', residential: 'u', commercial: 'u', industrial: 'u', retail: 'u', railway: 'u', quarry: 'q', cemetery: 'g' };
const trace = (g, R, S, ox, oy) => { for (const r of R) { for (let i = 0; i < r.length; i += 2) { const x = (r[i] - ox) * S, y = (r[i + 1] - oy) * S; if (i) g.lineTo(x, y); else g.moveTo(x, y); } if (r.closed) g.closePath(); } };
export const runwayWide = p => p.kind === 'runway' ? 26 : 11;      // a little narrower than the real thing: the airport's own surface lies on top
async function painted(z, x, y) {
  const s = z - 14, n = 1 << s, tx = x >> s, ty = y >> s, ox = (x & (n - 1)) / n, oy = (y & (n - 1)) / n, S = PX * n, metre = S / (40075016.7 * Math.cos(lat((y + 0.5) / 2 ** z) * Math.PI / 180) / 2 ** 14);      // dots for each metre
  const [near, V] = await Promise.all([Promise.all([-1, 0, 1].flatMap(j => [-1, 0, 1].map(i => picture(`${EOX}14/${ty + j}/${tx + i}.jpg`).catch(() => null)))), drawing(14, tx, ty).catch(() => ({}))]);
  if (!leaf) patterns(); const c = canvas(PX), g = c.getContext('2d', { willReadFrequently: true }); g.imageSmoothingEnabled = true; g.imageSmoothingQuality = 'high';
  near.forEach((im, k) => { if (im) g.drawImage(im, ((k % 3) - 1 - ox) * S, ((k / 3 | 0) - 1 - oy) * S, S + 0.5, S + 0.5); }); calm(g); tint(g, await toneOf(tx, ty, near[4]));
  g.lineJoin = 'round'; g.lineCap = 'round'; const poly = (F, fill, stroke, w) => { g.beginPath(); trace(g, F.rings, S, ox, oy); if (fill) { g.fillStyle = fill; g.fill('evenodd'); } if (stroke) { g.strokeStyle = stroke; g.lineWidth = w; g.stroke(); } };
  const lp = g.createPattern(leaf, 'repeat'), cp = g.createPattern(crop, 'repeat'), k1 = Math.max(0.35, metre * 0.95), M = new DOMMatrix([k1, 0, 0, k1, -ox * S, -oy * S]); lp.setTransform(M);
  const wets = []; for (const F of V.land || []) { const k = LAND[F.props.kind]; if (!k) continue; if (k === 'w') { poly(F, 'rgba(34,50,22,.34)'); poly(F, lp); } else if (k === 'c') { const a = (F.rings[0][0] * 997 + F.rings[0][1] * 577) % 3; cp.setTransform(M.rotate(a * 57)); poly(F, cp, 'rgba(60,70,30,.25)', Math.max(0.8, metre * 1.5)); } else if (k === 'b') poly(F, 'rgba(214,196,150,.35)'); else if (k === 'g') poly(F, 'rgba(92,116,52,.18)'); }
  for (const F of V.water_lines || []) if (!F.props.tunnel) poly(F, null, 'rgba(38,58,54,.8)', Math.max(0.8, metre * ({ river: 14, canal: 9, stream: 2.5, ditch: 1.6 }[F.props.kind] || 2.5)));
  for (const F of [...(V.ocean || []), ...(V.water_polygons || [])]) if (!/swimming|glacier/.test(F.props.kind || '')) { poly(F, 'rgba(40,62,60,.42)', 'rgba(120,112,84,.35)', Math.max(0.6, metre * 1.2)); wets.push(F); }
  for (const F of V.pier_polygons || []) poly(F, 'rgb(128,122,112)');
  for (const F of V.street_polygons || []) poly(F, /runway|taxiway/.test(F.props.kind) ? 'rgb(92,93,94)' : 'rgba(128,124,118,.8)');
  const roads = (V.streets || []).filter(F => !F.props.tunnel).map(F => [F, F.props.kind === 'runway' || F.props.kind === 'taxiway' ? runwayWide(F.props) : F.props.link ? 6 : ROAD[F.props.kind] ?? 0]).filter(q => q[1] * metre > 0.45).sort((a, b) => a[1] - b[1]);
  for (const [F, w] of roads) if (w * metre > 1.6 && F.props.kind !== 'track' && !F.props.rail) poly(F, null, 'rgba(50,48,44,.32)', w * metre + Math.max(1, metre * 1.6));
  for (const [F, w] of roads) { const q = F.props, dirt = q.kind === 'track' || q.kind === 'path' || q.kind === 'footway' || /unpaved|dirt|gravel|ground|sand|earth/.test(q.surface || ''); poly(F, null, q.kind === 'runway' ? 'rgb(84,85,87)' : q.kind === 'taxiway' ? 'rgb(98,99,100)' : q.rail || /rail|tram/.test(q.kind) ? 'rgb(94,86,78)' : dirt ? 'rgba(172,148,112,.75)' : w > 12 ? 'rgb(112,112,114)' : 'rgb(130,128,124)', Math.max(0.8, w * metre)); }
  for (const [F, w] of roads) if (w > 12 && w * metre > 6 && F.props.kind !== 'runway' && F.props.kind !== 'taxiway') { g.setLineDash([metre * 4, metre * 7]); poly(F, null, 'rgba(230,228,220,.75)', Math.max(0.7, metre * 0.22)); g.setLineDash([]); }
  const B = (V.buildings || []).filter(F => F.type === 3), sh = clamp(metre * 4, 1, 9); if (metre * 9 > 1.5) { g.fillStyle = 'rgba(10,14,20,.34)'; g.beginPath(); for (const F of B) for (const r of F.rings) for (let i = 0; i < r.length; i += 2) { const X = (r[i] - ox) * S + sh * 0.7, Y = (r[i + 1] - oy) * S - sh * 0.5; if (i) g.lineTo(X, Y); else g.moveTo(X, Y); } g.fill(); }
  for (const F of B) { const q = roof(F); poly(F, `rgb(${q})`, 'rgba(30,30,34,.35)', Math.max(0.4, metre * 0.35)); }
  // where the water is, for the ripples and the sky in it
  let wm = null; if (wets.length) { const c2 = canvas(PX), h = c2.getContext('2d', { willReadFrequently: true }); h.fillStyle = '#000'; for (const F of wets) { h.beginPath(); trace(h, F.rings, S, ox, oy); h.fill('evenodd'); } h.globalCompositeOperation = 'destination-out'; for (const [F, w] of roads) if (w * metre > 0.8) { h.lineWidth = w * metre; h.beginPath(); trace(h, F.rings, S, ox, oy); h.stroke(); } for (const F of V.pier_polygons || []) { h.beginPath(); trace(h, F.rings, S, ox, oy); h.fill(); } wm = h.getImageData(0, 0, PX, PX).data; }
  // fine grain, so nothing looks like a flat colour
  const id = g.getImageData(0, 0, PX, PX), d = id.data; let q = (x * 73856093 ^ y * 19349663) >>> 0; for (let i = 0; i < d.length; i += 4) { q = (Math.imul(q, 1664525) + 1013904223) >>> 0; const e = ((q >>> 24) - 128) * 0.055; d[i] += e; d[i + 1] += e; d[i + 2] += e; if (wm && wm[i + 3]) d[i + 3] = 255 - Math.round(wm[i + 3] * 0.2); } g.putImageData(id, 0, 0); return c;
}
const hash = r => { const a = Math.sin(r[0] * 12989.8 + r[1] * 78233.1) * 43758.5; return a - Math.floor(a); };
const ROOFS = [[150, 146, 140], [168, 160, 150], [134, 130, 126], [176, 170, 164], [140, 92, 74], [158, 108, 84], [120, 122, 126], [186, 182, 176], [112, 104, 98], [150, 128, 108]];
export const roof = F => ROOFS[Math.floor(hash(F.rings[0]) * ROOFS.length)];

// ---- buildings as real blocks: walls and roofs for one 2 km square ----
function flatRoof(ring) {            // cut a flat outline into triangles, one ear at a time
  const n = ring.length / 2, I = [...Array(n).keys()], out = [], X = i => ring[i * 2], Y = i => ring[i * 2 + 1], area = (a, b, c) => (X(b) - X(a)) * (Y(c) - Y(a)) - (X(c) - X(a)) * (Y(b) - Y(a)); let guard = 0;
  while (I.length > 3 && guard++ < 4000) { let cut = false; for (let i = 0; i < I.length; i++) { const a = I[(i + I.length - 1) % I.length], b = I[i], c = I[(i + 1) % I.length]; if (area(a, b, c) <= 0) continue; let ok = true; for (const p of I) if (p !== a && p !== b && p !== c && area(a, b, p) >= 0 && area(b, c, p) >= 0 && area(c, a, p) >= 0) { ok = false; break; } if (ok) { out.push(a, b, c); I.splice(i, 1); cut = true; break; } } if (!cut) break; } if (I.length === 3) out.push(I[0], I[1], I[2]); return out;
}
async function blocks(x, y, most = 2600) {
  const V = await drawing(14, x, y), size = 40075016.7 * Math.cos(lat((y + 0.5) / 2 ** 14) * Math.PI / 180) / 2 ** 14, L = [];
  for (const F of V.buildings || []) { if (F.type !== 3 || F.props.hide_3d) continue; const r = F.rings[0]; if (!r || r.length < 6) continue; let a = 0, cx = 0, cy = 0; const m = r.length; for (let i = 0; i < m; i += 2) { const j = (i + 2) % m; a += r[i] * r[j + 1] - r[j] * r[i + 1]; cx += r[i]; cy += r[i + 1]; } cx /= m / 2; cy /= m / 2; if (cx < 0 || cy < 0 || cx >= 1 || cy >= 1) continue; const A = Math.abs(a) / 2 * size * size; if (A < 18) continue; L.push([F, A, a, cx, cy]); }
  L.sort((p, q) => q[1] - p[1]); L.length = Math.min(L.length, most); const P = [], N = [], C = [], K = [], G = [], I = []; let v = 0;
  for (const [F, A, a, cx, cy] of L) {
    let r = F.rings[0]; if (r[0] === r[r.length - 2] && r[1] === r[r.length - 1]) r = r.slice(0, -2); if (a < 0) { const q = []; for (let i = r.length - 2; i >= 0; i -= 2) q.push(r[i], r[i + 1]); r = q; } if (r.length > 120) continue;
    const h0 = hash(r), H = clamp(F.props.height > 1 ? +F.props.height : A > 3000 ? 9 + h0 * 7 : A > 500 ? 7 + h0 * 11 : 3.6 + h0 * 5, 2.5, 830), lo = clamp(+F.props.min_height || 0, 0, H - 1), q = roof(F), w = [q[0] * 0.55 + 96, q[1] * 0.55 + 94, q[2] * 0.55 + 92], n = r.length / 2;
    for (let i = 0; i < n; i++) { const j = (i + 1) % n, x0 = r[i * 2], y0 = r[i * 2 + 1], x1 = r[j * 2], y1 = r[j * 2 + 1], dx = x1 - x0, dy = y1 - y0, l = Math.hypot(dx, dy) || 1e-9, len = l * size; if (len < 0.3) continue; for (const [X, Y, h, u] of [[x0, y0, lo, 0], [x1, y1, lo, len], [x1, y1, H, len], [x0, y0, H, 0]]) { P.push(X, h, Y); N.push(dy / l * 127, 0, -dx / l * 127, 0); C.push(w[0], w[1], w[2], 0); K.push(u, h); G.push(cx, cy); } I.push(v, v + 2, v + 1, v, v + 3, v + 2); v += 4; }
    const T = flatRoof(r); for (let i = 0; i < n; i++) { P.push(r[i * 2], H, r[i * 2 + 1]); N.push(0, 127, 0, 0); C.push(q[0], q[1], q[2], 255); K.push(0, 0); G.push(cx, cy); } for (let i = 0; i < T.length; i += 3) I.push(v + T[i], v + T[i + 2], v + T[i + 1]); v += n;
  }
  return { P: new Float32Array(P), N: new Int8Array(N), C: new Uint8Array(C), K: new Float32Array(K), G: new Float32Array(G), I: new Uint32Array(I), count: L.length };
}
// which spots are water, on a grid of 256 by 256 for one 2 km square
async function wetMap(x, y) { const V = await drawing(14, x, y), c = canvas(256), g = c.getContext('2d', { willReadFrequently: true }); g.fillStyle = '#000'; for (const F of [...(V.ocean || []), ...(V.water_polygons || [])]) { if (/swimming|glacier/.test(F.props.kind || '')) continue; g.beginPath(); trace(g, F.rings, 256, 0, 0); g.fill('evenodd'); } const d = g.getImageData(0, 0, 256, 256).data, o = new Uint8Array(65536); for (let i = 0; i < 65536; i++) o[i] = d[i * 4 + 3] > 127 ? 1 : 0; return o; }
// where trees, grass and nothing grow, on a grid of 256 by 256: [trees, fields, keep clear, water]
async function cover(x, y) {
  const V = await drawing(14, x, y).catch(() => ({})), real = await isSharp(14, x, y), im = real ? await photo(14, x, y).catch(() => null) : await picture(`${EOX}14/${y}/${x}.jpg`).catch(() => null), c = canvas(256), g = c.getContext('2d', { willReadFrequently: true }), m = 256 / (40075016.7 * Math.cos(lat((y + 0.5) / 2 ** 14) * Math.PI / 180) / 2 ** 14), o = new Uint8Array(65536 * 4);
  if (im) { g.drawImage(im, 0, 0, 256, 256); const d = g.getImageData(0, 0, 256, 256).data; for (let i = 0; i < 65536; i++) { const r = d[i * 4], G = d[i * 4 + 1], b = d[i * 4 + 2], l = r * 0.3 + G * 0.59 + b * 0.11, gr = G - Math.max(r, b * 1.02), t = real ? clamp((92 - l) / 34, 0, 1) * clamp((gr + 5) / 7, 0, 1) * (l > 16 ? 1 : 0) : clamp((66 - l) / 26, 0, 1) * clamp((gr + 2) / 9, 0, 1) * (l > 9 ? 1 : 0); o[i * 4] = t * 235; o[i * 4 + 1] = clamp((gr - (l > 125 ? 6 : 0)) * 22 + 90, 0, 255); } }
  g.lineJoin = g.lineCap = 'round'; const mark = (F, w) => { g.beginPath(); trace(g, F.rings, 256, 0, 0); if (w) { g.lineWidth = w * m; g.stroke(); } else g.fill('evenodd'); };
  g.clearRect(0, 0, 256, 256); g.fillStyle = g.strokeStyle = '#f00'; for (const F of V.land || []) if (LAND[F.props.kind] === 'w') mark(F); g.globalCompositeOperation = 'lighter'; g.fillStyle = '#00f'; for (const F of [...(V.ocean || []), ...(V.water_polygons || [])]) mark(F); g.fillStyle = g.strokeStyle = '#0f0';
  for (const F of V.street_polygons || []) mark(F); for (const F of V.buildings || []) { mark(F); mark(F, 5); } for (const F of V.streets || []) { if (F.props.tunnel) continue; const k = F.props.kind, w = k === 'runway' ? 330 : k === 'taxiway' ? 150 : (ROAD[k] || 0); if (w > 2) mark(F, w + 5); } for (const F of V.water_lines || []) if (F.props.kind === 'river' || F.props.kind === 'canal') mark(F, 14);
  const d = g.getImageData(0, 0, 256, 256).data; for (let i = 0; i < 65536; i++) { if (d[i * 4] > 127) o[i * 4] = Math.max(o[i * 4], 225); if (d[i * 4 + 1] > 90 || d[i * 4 + 2] > 90) { o[i * 4 + 2] = 255; o[i * 4] = 0; } if (d[i * 4 + 2] > 127) o[i * 4 + 3] = 255; }
  // no grass on anything hard
  g.globalCompositeOperation = 'source-over'; g.clearRect(0, 0, 256, 256); g.fillStyle = g.strokeStyle = '#000'; for (const F of [...(V.ocean || []), ...(V.water_polygons || []), ...(V.street_polygons || []), ...(V.buildings || [])]) mark(F); for (const F of V.streets || []) { const w = F.props.tunnel ? 0 : ROAD[F.props.kind] || 0; if (w > 2) mark(F, w); } const h = g.getImageData(0, 0, 256, 256).data; for (let i = 0; i < 65536; i++) o[i * 4 + 1] = o[i * 4 + 1] * (255 - h[i * 4 + 3]) / 255; return o;
}
// runways, taxiways and aprons in a square
async function strips(x, y) { const V = await drawing(14, x, y), o = { runway: [], taxiway: [], area: [], house: [] }; for (const F of V.streets || []) if (o[F.props.kind] && F.type === 2) for (const r of F.rings) o[F.props.kind].push([...r]); for (const F of V.street_polygons || []) if (/runway|taxiway|apron/.test(F.props.kind)) for (const r of F.rings) o.area.push([...r]); if (o.runway.length || o.taxiway.length || o.area.length) for (const F of V.buildings || []) if (F.rings[0] && F.rings[0].length > 6) o.house.push([...F.rings[0]]); return o; }

const JOBS = {
  async dem([z, x, y]) { const h = await heights(z, x, y); return [h, [h.buffer]]; },
  async img([z, x, y, tight]) { const r = await image(z, x, y); if (!r) return [null]; if (tight) { let c = r.im, g = c.getContext && c.getContext('2d'); if (!g || c.width !== PX) { c = canvas(PX); g = c.getContext('2d', { willReadFrequently: true }); g.drawImage(r.im, 0, 0, PX, PX); } const o = squeeze(g.getImageData(0, 0, PX, PX).data, PX, PX); return [{ im: o, more: r.more }, [o.data.buffer]]; } const im = r.im instanceof ImageBitmap ? await createImageBitmap(r.im) : r.im.transferToImageBitmap ? r.im.transferToImageBitmap() : await createImageBitmap(r.im); return [{ im, more: r.more }, [im]]; },
  async blocks([x, y, most]) { const b = await blocks(x, y, most); return [b, [b.P.buffer, b.N.buffer, b.C.buffer, b.K.buffer, b.G.buffer, b.I.buffer]]; },
  async wet([x, y]) { const o = await wetMap(x, y); return [o, [o.buffer]]; }, async cover([x, y]) { const o = await cover(x, y); return [o, [o.buffer]]; }, async strips([x, y]) { return [await strips(x, y)]; },
};
export async function work(job, args) { return (await JOBS[job](args))[0]; }
if (typeof document === 'undefined' && typeof self !== 'undefined' && self.postMessage) self.onmessage = async e => { const { id, job, args } = e.data; try { const [r, t] = await JOBS[job](args); self.postMessage({ id, r }, t || []); } catch (x) { self.postMessage({ id, bad: String(x && x.message || x) }); } };

// The map you pick an airport on: drag it, zoom it, search, tap an airport.
import { X_, Y_, latOf, lonOf } from './earth.js';
import { openBook, nameOf, metres } from './globe.js';

const clamp = (x, a, b) => (x < a ? a : x > b ? b : x), QUICK = ['VGRJ', 'VGHS', 'VGEG', 'VGCB', 'VGSY', 'LOWI', 'EVRA', 'LFPG', 'EHAM', 'EGLL', 'KJFK', 'KSFO', 'OMDB', 'VNKT', 'RJTT', 'YSSY'];
const town = p => (p.city || '').replace(/\s*\(.*$/, '') || nameOf(p), el = (tag, text, cls) => { const e = document.createElement(tag); if (text) e.textContent = text; if (cls) e.className = cls; return e; };

// where: () => [lat, lon, heading] or null. pals: () => [{ name, at: [lat, lon] }]. go(airport or null for the island, inAir)
export function makeAtlas({ box, where, pals, go, fly, onEarth }) {
  let mode = null;                     // set while the map is open to pick an airport for the menu or the autopilot: { label, done }
  let B = null, open = false, cx = 0.75, cy = 0.44, z = 3, pick = null, W = 1, H = 1, raf = 0, words = ''; const tiles = new Map(), fingers = new Map();
  const head = el('div', '', 'top'), find = el('input'), shut = el('button', 'Close'), cv = el('canvas'), list = el('div', '', 'list'), card = el('div', '', 'card'), note = el('small', 'Sentinel-2 cloudless, s2maps.eu by EOX IT Services GmbH (contains modified Copernicus Sentinel data 2024). USGS. VersaTiles. Mapterhorn. OurAirports. © OpenStreetMap contributors', 'src');
  find.type = 'search'; find.placeholder = 'Search city, airport or code'; find.setAttribute('aria-label', 'Search for an airport'); find.autocomplete = 'off'; head.append(find, shut); box.append(cv, head, list, card, note); const g = cv.getContext('2d'); shut.onclick = hide;
  const size = () => 2 ** z * 512, sx = X => { let d = X - cx; d -= Math.round(d); return W / 2 + d * size(); }, sy = Y => H / 2 + (Y - cy) * size(), again = () => { if (!raf && open) raf = requestAnimationFrame(() => { raf = 0; paint(); }); };
  function tile(tz, x, y) { const k = `${tz}/${x}/${y}`; let t = tiles.get(k); if (!t) { t = new Image(); t.crossOrigin = 'anonymous'; t.onload = again; t.src = 'https://tiles.versatiles.org/tiles/satellite-raster/' + k; tiles.set(k, t); if (tiles.size > 160) tiles.delete(tiles.keys().next().value); } return t.complete && t.naturalWidth ? t : null; }
  function paint() {
    const r = Math.min(2, devicePixelRatio || 1); W = cv.clientWidth; H = cv.clientHeight; if (cv.width !== Math.round(W * r) || cv.height !== Math.round(H * r)) { cv.width = Math.round(W * r); cv.height = Math.round(H * r); } g.setTransform(r, 0, 0, r, 0, 0); g.fillStyle = '#0b1a26'; g.fillRect(0, 0, W, H); cy = clamp(cy, 0.02, 0.98);
    const tz = clamp(Math.round(z), 0, 12), n = 2 ** tz, s = size() / n, x0 = Math.floor((cx - W / 2 / size()) * n), x1 = Math.floor((cx + W / 2 / size()) * n), y0 = Math.max(0, Math.floor((cy - H / 2 / size()) * n)), y1 = Math.min(n - 1, Math.floor((cy + H / 2 / size()) * n));
    for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++) { const px = W / 2 + (x / n - cx) * size(), py = sy(y / n), wx = ((x % n) + n) % n; let t = tile(tz, wx, y); if (t) { g.drawImage(t, px, py, s + 0.6, s + 0.6); continue; } for (let u = 1; u <= Math.min(5, tz); u++) { const im = tiles.get(`${tz - u}/${wx >> u}/${y >> u}`); if (im && im.complete && im.naturalWidth) { const m = 2 ** u, q = 512 / m; g.drawImage(im, (wx % m) * q, (y % m) * q, q, q, px, py, s + 0.6, s + 0.6); break; } } }
    if (!B) return; g.font = '600 13px "Barlow Semi Condensed",system-ui,sans-serif'; g.textBaseline = 'middle'; g.lineJoin = 'round'; const least = z < 3.4 ? 2 : z < 6 ? 2 : z < 7.6 ? 1 : 0, far = [], used = []; seen.length = 0; const minLen = z < 3.4 ? 3300 : z < 4.6 ? 2900 : 0;
    for (const p of B.list) { if (p.size < least || (p.size === 2 && p.len < minLen)) continue; p.X = p.X || X_(p.lon); p.Y = p.Y || Y_(p.lat); const x = sx(p.X), y = sy(p.Y); if (x < -20 || y < -20 || x > W + 20 || y > H + 20) continue; seen.push([x, y, p]); }
    g.lineWidth = 1.5; for (const [x, y, p] of seen) { const R = p.size === 2 ? 4 : p.size ? 3 : 2.2; g.beginPath(); g.arc(x, y, R, 0, 7); g.fillStyle = '#fff'; g.fill(); g.strokeStyle = 'rgba(0,0,0,.55)'; g.stroke(); }
    const label = (x, y, text, col) => { const w = g.measureText(text).width, a = [x + 8, y - 8, x + 12 + w, y + 8]; if (used.some(b => a[0] < b[2] && a[2] > b[0] && a[1] < b[3] && a[3] > b[1])) return; used.push(a); g.strokeStyle = 'rgba(0,0,0,.75)'; g.lineWidth = 3.5; g.strokeText(text, x + 9, y); g.fillStyle = col; g.fillText(text, x + 9, y); };
    const me = where(); if (me) { const x = sx(X_(me[1])), y = sy(Y_(me[0])); g.save(); g.translate(x, y); g.rotate(me[2] * Math.PI / 180); g.fillStyle = '#ff8a2a'; g.strokeStyle = '#000'; g.lineWidth = 1.5; g.beginPath(); g.moveTo(0, -11); g.lineTo(7, 9); g.lineTo(0, 5); g.lineTo(-7, 9); g.closePath(); g.fill(); g.stroke(); g.restore(); used.push([x - 9, y - 11, x + 9, y + 11]); }
    for (const f of pals()) { const x = sx(X_(f.at[1])), y = sy(Y_(f.at[0])); g.beginPath(); g.arc(x, y, 6, 0, 7); g.fillStyle = '#4da3ff'; g.fill(); g.strokeStyle = '#000'; g.stroke(); label(x, y, f.name, '#bfe0ff'); }
    if (pick) { const x = sx(X_(pick.lon)), y = sy(Y_(pick.lat)); g.beginPath(); g.arc(x, y, 9, 0, 7); g.strokeStyle = '#ff8a2a'; g.lineWidth = 3; g.stroke(); label(x + 2, y, nameOf(pick), '#ffd2a8'); }
    for (const [x, y, p] of seen.sort((a, b) => b[2].size - a[2].size || b[2].len - a[2].len).slice(0, 90)) label(x, y, z < 5 ? town(p) : nameOf(p), '#fff');
  }
  const seen = [];
  function choose(p, fly) { pick = p; if (p && fly) { cx = X_(p.lon); cy = Y_(p.lat); z = Math.max(z, 8.5); } cards(); lists(); again(); }
  function cards() {
    card.textContent = ''; card.classList.toggle('on', !!pick); box.classList.toggle('picked', !!pick); if (!pick) return; const p = pick, len = Math.round(p.len / 10) * 10; card.append(el('h3', nameOf(p) + (p.iata || p.icao ? ' (' + (p.iata || p.icao) + ')' : ''))); card.append(el('p', [town(p), p.land].filter(Boolean).join(', ') + '. Longest runway ' + (p.len < 60 ? 'not known' : len.toLocaleString('en') + ' m') + ', height ' + Math.round((p.elev || 0) * 3.28084).toLocaleString('en') + ' ft.'));
    const r = el('div', '', 'row'), but = (text, fn, big) => { const b = el('button', text, big ? 'big' : ''); b.onclick = () => { hide(); fn(); }; r.append(b); }; if (mode) { const m = mode; but(m.label, () => m.done(p), true); card.append(r); return; }
    if (onEarth() && fly) but('Fly there', () => fly(p), true); but('Start at a stand', () => go(p, 'stand'), !onEarth()); but('On the runway', () => go(p, false)); but('In the air', () => go(p, true)); card.append(r);
  }
  function lists() {
    list.textContent = ''; const row = (t, sub, fn, cur) => { const b = el('button', t); if (sub) b.append(el('small', sub)); if (cur) b.className = 'cur'; b.onclick = fn; list.append(b); };
    if (!words && (!mode || !mode.earth)) row('The island', 'The first world, works offline', () => { const m = mode; hide(); if (m) m.done(null); else go(null, 'stand'); }, !onEarth());
    if (!B) { list.append(el('p', 'Loading airports')); return; } const L = words ? B.find(words, 24) : QUICK.map(c => B.code(c)).filter(Boolean); if (!L.length) list.append(el('p', 'No airport with that name'));
    for (const p of L) row(words ? nameOf(p) : town(p), [p.iata || p.icao, words && town(p), p.land].filter(Boolean).join(', '), () => { find.blur(); choose(p, true); }, pick === p);
  }
  find.oninput = () => { words = find.value.trim(); lists(); list.scrollTop = 0; }; find.onkeydown = e => { e.stopPropagation(); if (e.key === 'Enter') { const b = list.querySelector('button'); if (b && words) b.click(); } if (e.key === 'Escape') hide(); };
  // fingers and mouse
  let moved = 0, pinch = null; const zoomAt = (k, x, y) => { const X = cx + (x - W / 2) / size(), Y = cy + (y - H / 2) / size(); z = clamp(z + k, 1.2, 12.5); cx = X - (x - W / 2) / size(); cy = Y - (y - H / 2) / size(); again(); };
  cv.addEventListener('pointerdown', e => { try { cv.setPointerCapture(e.pointerId); } catch (x) { /* older browsers */ } find.blur(); fingers.set(e.pointerId, [e.offsetX, e.offsetY]); if (fingers.size === 1) moved = 0; else moved = 99; if (fingers.size === 2) { const [a, b] = [...fingers.values()]; pinch = Math.hypot(a[0] - b[0], a[1] - b[1]); } });
  cv.addEventListener('pointermove', e => { const f = fingers.get(e.pointerId); if (!f) return; const x = e.offsetX, y = e.offsetY; if (fingers.size === 1) { moved += Math.hypot(x - f[0], y - f[1]); cx -= (x - f[0]) / size(); cy -= (y - f[1]) / size(); } f[0] = x; f[1] = y; if (fingers.size === 2) { const [a, b] = [...fingers.values()], d = Math.hypot(a[0] - b[0], a[1] - b[1]); if (pinch > 10 && d > 10) zoomAt(Math.log2(d / pinch), (a[0] + b[0]) / 2, (a[1] + b[1]) / 2); pinch = d; } cx -= Math.floor(cx); again(); });
  const lift = e => { if (!fingers.delete(e.pointerId)) return; if (moved < 9 && e.type === 'pointerup') { let b = null, bd = 26; for (const [x, y, p] of seen) { const d = Math.hypot(x - e.offsetX, y - e.offsetY) - p.size * 2; if (d < bd) { bd = d; b = p; } } if (b) choose(b, false); else if (pick) choose(null); } }; cv.addEventListener('pointerup', lift); cv.addEventListener('pointercancel', lift);
  cv.addEventListener('wheel', e => { e.preventDefault(); zoomAt(-e.deltaY * 0.0035, e.offsetX, e.offsetY); }, { passive: false }); cv.addEventListener('dblclick', e => zoomAt(1, e.offsetX, e.offsetY)); addEventListener('resize', again);
  async function show() { if (open) return; open = true; box.classList.add('on'); const me = where(); if (me) { cx = X_(me[1]); cy = Y_(me[0]); z = 8; } lists(); cards(); again(); if (!B) { try { B = await openBook(); } catch (e) { list.append(el('p', 'The airport list did not load. Check the internet and open the map again.')); return; } lists(); again(); } }
  function hide() { open = false; mode = null; box.classList.remove('on'); find.blur(); }
  setInterval(() => { if (open && (where() || pals().length)) again(); }, 500);
  return { show, hide, ask(label, done, earth) { mode = { label, done, earth }; pick = null; show(); }, friends: pals, get open() { return open; }, choose, get pick() { return pick; } };
}
export { metres };

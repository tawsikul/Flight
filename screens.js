// What the cockpit screens show. Every page draws from the same live figures.
import { land, AIRPORTS, SIZE } from './world.js';
const DEG = Math.PI / 180, F = (n, w = 600) => `${w} ${n}px "Barlow Semi Condensed",system-ui,sans-serif`, wrap = a => ((a % 360) + 360) % 360, pad3 = a => String(Math.round(wrap(a)) % 360).padStart(3, '0');
const G = '#5dff8f', C = '#46d9ff', M = '#ff5cf0', A = '#ffb02e', R = '#ff4438', W = '#f2f5f7';

// the island seen from above, drawn once and used by every map page
let mapPic = null; const MAP = 384;
function island() {
  if (mapPic) return mapPic; const c = mapPic = document.createElement('canvas'); c.width = c.height = MAP; const g = c.getContext('2d'), im = g.createImageData(MAP, MAP), d = im.data;
  for (let j = 0; j < MAP; j++) for (let i = 0; i < MAP; i++) {
    const x = (i / MAP - 0.5) * SIZE, z = (j / MAP - 0.5) * SIZE, h = land(x, z), k = (j * MAP + i) * 4, s = Math.max(-1, Math.min(1, (h - land(x - 90, z - 90)) / 70)) * 16;
    const c3 = h < 0 ? [6, 26, 48] : h < 250 ? [20, 58, 30] : h < 700 ? [62, 70, 26] : h < 1300 ? [92, 62, 28] : [120, 104, 92]; for (let q = 0; q < 3; q++) d[k + q] = c3[q] + (h < 0 ? 0 : s); d[k + 3] = 255;
  }
  g.putImageData(im, 0, 0); return c;
}
const text = (g, s, x, y, col = W, size = 18, al = 'center', w = 600) => { g.font = F(size, w); g.fillStyle = col; g.textAlign = al; g.textBaseline = 'middle'; g.fillText(s, x, y); };
function tape(g, x, w, H, val, step, px, big, left, label, bug) {
  g.save(); g.beginPath(); g.rect(x, 44, w, H - 100); g.clip(); g.fillStyle = 'rgba(50,60,72,.62)'; g.fillRect(x, 0, w, H); const cy = H * 0.46, edge = left ? x + w : x; g.strokeStyle = W; g.lineWidth = 2; g.beginPath();
  for (let n = Math.ceil((val - H * 0.5 / px) / step); n * step < val + H * 0.5 / px; n++) { if (n < 0) continue; const y = cy - (n * step - val) * px, m = n % big === 0; g.moveTo(edge, y); g.lineTo(edge + (left ? -1 : 1) * (m ? 14 : 8), y); if (m) text(g, n * step, left ? x + w - 20 : x + 20, y, W, 19, left ? 'right' : 'left'); }
  g.stroke(); g.restore(); g.fillStyle = '#000'; g.strokeStyle = W; g.lineWidth = 2; g.fillRect(x + 2, cy - 19, w - 4, 38); g.strokeRect(x + 2, cy - 19, w - 4, 38); text(g, label, x + w / 2, cy + 1, G, left ? 28 : 24, 'center', 700);
}
function pfd(g, S, H, d) {
  g.fillStyle = '#05070a'; g.fillRect(0, 0, S, H); if (d.ap) text(g, d.ap, S * 0.47, H * 0.045, G, S * 0.042, 'center', 700); const cx = S * 0.47, cy = H * 0.46, r = Math.min(S * 0.27, H * 0.33), k = r / 24;
  g.save(); g.beginPath(); g.roundRect ? g.roundRect(cx - r, cy - r, r * 2, r * 2, 26) : g.rect(cx - r, cy - r, r * 2, r * 2); g.clip(); g.translate(cx, cy); g.rotate(-d.bank * DEG); g.translate(0, d.pitch * k);
  const sky = g.createLinearGradient(0, -r * 2, 0, 0); sky.addColorStop(0, '#0d4fa3'); sky.addColorStop(1, '#3f96e6'); g.fillStyle = sky; g.fillRect(-900, -2400, 1800, 2400); g.fillStyle = '#6e451d'; g.fillRect(-900, 0, 1800, 2400); g.strokeStyle = W; g.lineWidth = 2.5; g.beginPath(); g.moveTo(-900, 0); g.lineTo(900, 0);
  for (let p = -90; p <= 90; p += 5) if (p && Math.abs(p - d.pitch) < 28) { const w = p % 10 ? 18 : 44; g.moveTo(-w, -p * k); g.lineTo(w, -p * k); if (p % 10 === 0) { text(g, Math.abs(p), w + 18, -p * k, W, 16); text(g, Math.abs(p), -w - 18, -p * k, W, 16); } } g.stroke(); g.restore();
  g.save(); g.translate(cx, cy); g.strokeStyle = W; g.lineWidth = 2; g.beginPath(); for (const b of [-60, -45, -30, -20, -10, 0, 10, 20, 30, 45, 60]) { const a = (b - 90) * DEG, l = b % 30 ? 7 : 13; g.moveTo(Math.cos(a) * (r + 2), Math.sin(a) * (r + 2)); g.lineTo(Math.cos(a) * (r + 2 + l), Math.sin(a) * (r + 2 + l)); } g.stroke(); g.rotate(-Math.max(-62, Math.min(62, d.bank)) * DEG); g.fillStyle = A; g.beginPath(); g.moveTo(0, -r + 1); g.lineTo(-9, -r + 16); g.lineTo(9, -r + 16); g.fill(); g.restore();
  g.fillStyle = '#111'; g.strokeStyle = A; g.lineWidth = 3; for (const s of [-1, 1]) { g.beginPath(); g.moveTo(cx + s * r * 0.75, cy - 4); g.lineTo(cx + s * r * 0.3, cy - 4); g.lineTo(cx + s * r * 0.3, cy + 12); g.lineTo(cx + s * (r * 0.3 + 7), cy + 12); g.lineTo(cx + s * (r * 0.3 + 7), cy + 4); g.lineTo(cx + s * r * 0.75, cy + 4); g.closePath(); g.fill(); g.stroke(); } g.fillStyle = A; g.fillRect(cx - 4, cy - 4, 8, 8);
  tape(g, S * 0.02, S * 0.15, H, d.speed, 10, H * 0.0062, 2, true, String(Math.round(d.speed))); tape(g, S * 0.79, S * 0.155, H, d.alt, 100, H * 0.00066, 2, false, String(Math.round(d.alt / 10) * 10));
  g.fillStyle = 'rgba(50,60,72,.5)'; g.fillRect(S * 0.955, H * 0.2, S * 0.04, H * 0.52); g.strokeStyle = G; g.lineWidth = 4; g.beginPath(); g.moveTo(S * 0.995, cy); g.lineTo(S * 0.957, cy - Math.max(-1, Math.min(1, d.vs / 4000)) * H * 0.24); g.stroke(); if (Math.abs(d.vs) > 250) text(g, (d.vs > 0 ? '+' : '') + Math.round(d.vs / 100) * 100, S * 0.93, H * 0.79, G, 17);
  g.save(); g.beginPath(); g.rect(cx - r, H * 0.86, r * 2, H * 0.12); g.clip(); g.fillStyle = 'rgba(50,60,72,.62)'; g.fillRect(cx - r, H * 0.86, r * 2, H * 0.12); g.strokeStyle = W; g.lineWidth = 2; g.beginPath(); const q = r / 26; for (let h = Math.ceil((d.heading - 30) / 5) * 5; h < d.heading + 30; h += 5) { const x = cx + (h - d.heading) * q; g.moveTo(x, H * 0.86); g.lineTo(x, H * (h % 10 ? 0.875 : 0.885)); if (h % 10 === 0) text(g, wrap(h) / 10, x, H * 0.92, W, 18); } g.stroke(); g.restore(); g.fillStyle = A; g.beginPath(); g.moveTo(cx, H * 0.865); g.lineTo(cx - 8, H * 0.85); g.lineTo(cx + 8, H * 0.85); g.fill();
  text(g, d.mach > 0.3 ? 'M ' + d.mach.toFixed(2) : '', S * 0.095, H * 0.92, G, 20); text(g, d.ground ? 'GND' : 'AGL ' + Math.round(Math.min(d.agl, 2500) / 10) * 10, cx, cy + r - 16, d.agl < 2500 || d.ground ? G : 'transparent', 19, 'center', 700); if (d.stall) text(g, 'STALL', cx, cy - r * 0.55, R, 34, 'center', 700); if (d.ils) beams(g, cx, cy, r, S, H, d.ils);
}
// the runway's beams on the edge of the horizon picture: d.ils = { loc, gs } in degrees
function beams(g, cx, cy, r, S, H, q) {
  const dm = (x, y) => { g.beginPath(); g.moveTo(x, y - 9); g.lineTo(x + 7, y); g.lineTo(x, y + 9); g.lineTo(x - 7, y); g.closePath(); g.fill(); }, c = v => Math.max(-1.06, Math.min(1.06, v)); g.strokeStyle = W; g.lineWidth = 2; const y = cy + r + H * 0.022, x = cx + r + S * 0.022, u = r * 0.72;
  g.beginPath(); for (const i of [-1, -0.5, 0.5, 1]) { g.moveTo(cx + u * i + 4, y); g.arc(cx + u * i, y, 4, 0, 7); g.moveTo(x + 4, cy + u * i); g.arc(x, cy + u * i, 4, 0, 7); } g.moveTo(cx, y - 8); g.lineTo(cx, y + 8); g.moveTo(x - 8, cy); g.lineTo(x + 8, cy); g.stroke(); g.fillStyle = M; dm(cx - u * c(q.loc / 2.5), y); if (q.gsOn) dm(x, cy + u * c(q.gs / 0.7)); text(g, q.name, cx - r + 4, cy - r - H * 0.018, M, S * 0.036, 'left', 700);
}
function nd(g, S, H, d, full) {
  g.fillStyle = '#03060a'; g.fillRect(0, 0, S, H); const cx = S / 2, cy = full ? H * 0.52 : H * 0.72, r = full ? Math.min(S, H) * 0.41 : Math.min(S * 0.47, H * 0.6), km = d.range, px = r / (km * 1000), pic = island();
  g.save(); g.beginPath(); g.arc(cx, cy, r, 0, 7); g.clip(); g.translate(cx, cy); g.rotate(-d.heading * DEG); g.scale(px, px); g.globalAlpha = 0.85; g.imageSmoothingEnabled = true; g.fillStyle = '#061a30'; g.fillRect(d.x - 9e4, d.z - 9e4, 1, 1); g.drawImage(pic, -SIZE / 2 - d.x, -SIZE / 2 - d.z, SIZE, SIZE); g.globalAlpha = 1;
  for (const a of AIRPORTS) { g.save(); g.translate(a.x - d.x, a.z - d.z); g.rotate(a.hdg * DEG); g.fillStyle = W; const w = Math.max(a.wid, 5 / px); g.fillRect(-w / 2, -a.len / 2, w, a.len); g.strokeStyle = C; g.lineWidth = 1.5 / px; g.setLineDash([9 / px, 7 / px]); g.beginPath(); g.moveTo(0, a.len / 2); g.lineTo(0, a.len / 2 + 9000); g.moveTo(0, -a.len / 2); g.lineTo(0, -a.len / 2 - 9000); g.stroke(); g.restore(); }
  if (d.route) { g.strokeStyle = M; g.lineWidth = 3 / px; g.setLineDash([]); g.beginPath(); d.route.forEach(([x, z], i) => (i ? g.lineTo(x - d.x, z - d.z) : g.moveTo(x - d.x, z - d.z))); g.stroke(); }
  g.restore(); g.save(); g.translate(cx, cy); g.strokeStyle = W; g.lineWidth = 2; g.beginPath(); g.arc(0, 0, r, 0, 7); for (let h = 0; h < 360; h += 10) { const a = (h - d.heading - 90) * DEG, l = h % 30 ? 8 : 15; g.moveTo(Math.cos(a) * r, Math.sin(a) * r); g.lineTo(Math.cos(a) * (r - l), Math.sin(a) * (r - l)); } g.stroke();
  for (let h = 0; h < 360; h += 30) { const a = (h - d.heading - 90) * DEG; text(g, { 0: 'N', 90: 'E', 180: 'S', 270: 'W' }[h] || h / 10, Math.cos(a) * (r - 28), Math.sin(a) * (r - 28), h % 90 ? W : G, 20, 'center', 700); }
  for (const a of AIRPORTS) { const dx = a.x - d.x, dz = a.z - d.z, b = (Math.atan2(dx, -dz) / DEG - d.heading - 90) * DEG, D = Math.hypot(dx, dz) * px, q = Math.min(D, r - 46); text(g, a.name.toUpperCase(), Math.cos(b) * q + 8, Math.sin(b) * q - 16, C, 17, 'left', 700); }
  g.strokeStyle = 'rgba(255,255,255,.35)'; g.setLineDash([6, 8]); g.beginPath(); g.arc(0, 0, r / 2, 0, 7); g.stroke(); g.setLineDash([]); g.strokeStyle = A; g.lineWidth = 3; g.beginPath(); g.moveTo(0, -16); g.lineTo(0, 16); g.moveTo(-16, -2); g.lineTo(16, -2); g.moveTo(-7, 12); g.lineTo(7, 12); g.stroke(); g.restore();
  g.fillStyle = '#000'; g.fillRect(cx - 34, 6, 68, 28); g.strokeStyle = W; g.lineWidth = 2; g.strokeRect(cx - 34, 6, 68, 28); text(g, pad3(d.heading), cx, 21, G, 22, 'center', 700); text(g, 'GS ' + Math.round(d.gs), 10, 20, W, 18, 'left'); text(g, km + ' km', S - 10, 20, C, 18, 'right'); text(g, (d.to || 'HOME').toUpperCase() + ' ' + d.home, S - 10, H - 18, M, 18, 'right');
}
function dial(g, x, y, r, v, label, val, col = G, red = 1.01) {
  const a0 = -210 * DEG, a1 = 30 * DEG, k = Math.max(0, Math.min(1, v)); g.lineWidth = r * 0.13; g.strokeStyle = '#2b3540'; g.beginPath(); g.arc(x, y, r, a0, a1); g.stroke(); g.strokeStyle = v > red ? R : col; g.beginPath(); g.arc(x, y, r, a0, a0 + (a1 - a0) * Math.max(0.004, k)); g.stroke(); const a = a0 + (a1 - a0) * k; g.strokeStyle = W; g.lineWidth = 4; g.beginPath(); g.moveTo(x + Math.cos(a) * r * 0.35, y + Math.sin(a) * r * 0.35); g.lineTo(x + Math.cos(a) * r * 1.02, y + Math.sin(a) * r * 1.02); g.stroke(); text(g, val, x + r * 0.42, y + r * 0.42, W, r * 0.36, 'center', 700); text(g, label, x, y + r * 0.86, C, r * 0.26);
}
function eng(g, S, H, d) {
  g.fillStyle = '#05070a'; g.fillRect(0, 0, S, H); const n = d.engines, r = Math.min(S / (n * 2.45), H * 0.19); text(g, 'ENGINE', S / 2, 18, C, 20, 'center', 700);
  for (let i = 0; i < n; i++) { const x = S * (i + 0.5) / n; dial(g, x, H * 0.26, r, d.n1 / 110, d.prop ? 'RPM' : 'N1 %', d.prop ? Math.round(d.rpm) : d.n1.toFixed(1), G, 0.96); dial(g, x, H * 0.62, r * 0.82, (d.egt - 200) / 800, 'EGT °C', Math.round(d.egt), d.burner > 0.05 ? A : G, 0.92); }
  if (d.burner > 0.05) { g.fillStyle = A; g.fillRect(S * 0.3, H * 0.845, S * 0.4, 30); text(g, 'AFTERBURNER ' + Math.round(d.burner * 100) + '%', S / 2, H * 0.845 + 16, '#000', 19, 'center', 700); } else text(g, 'POWER ' + Math.round(d.power * 100) + '%', S / 2, H * 0.88, W, 22, 'center', 700);
  text(g, (d.fuel === undefined ? 'FUEL' : 'FUEL ' + Math.round(d.fuel).toLocaleString('en') + ' kg') + '   FLOW ' + Math.round(d.flow).toLocaleString('en') + ' kg/h', S / 2, H * 0.955, d.low ? A : '#9fb2c4', 17);
}
function sys(g, S, H, d) {
  g.fillStyle = '#05070a'; g.fillRect(0, 0, S, H); text(g, 'SYSTEMS', S / 2, 18, C, 20, 'center', 700); const cx = S * 0.5, y0 = H * 0.27, u = Math.min(S, H) / 400;
  // small picture of the plane with its wheels: green down, yellow moving, empty up
  g.strokeStyle = '#7f92a5'; g.lineWidth = 3; g.beginPath(); g.moveTo(cx, y0 - 60 * u); g.lineTo(cx, y0 + 66 * u); g.moveTo(cx - 92 * u, y0 + 22 * u); g.lineTo(cx, y0 - 14 * u); g.lineTo(cx + 92 * u, y0 + 22 * u); g.moveTo(cx - 34 * u, y0 + 66 * u); g.lineTo(cx, y0 + 52 * u); g.lineTo(cx + 34 * u, y0 + 66 * u); g.stroke();
  for (const [x, y] of [[0, -40], [-26, 16], [26, 16]]) { g.beginPath(); g.arc(cx + x * u, y0 + y * u, 10 * u, 0, 7); g.lineWidth = 3; g.strokeStyle = g.fillStyle = d.gear > 0.98 ? G : d.gear > 0.02 ? A : '#54616e'; if (d.gear > 0.02) g.fill(); else g.stroke(); }
  d.lines.forEach(([k, v, warn], i) => { const y = H * 0.52 + i * H * 0.079; text(g, k, S * 0.09, y, '#9fb2c4', 19 * u + 2, 'left'); text(g, v, S * 0.91, y, warn ? A : G, 21 * u + 2, 'right', 700); });
}
function fms(g, S, H, d) {
  g.fillStyle = '#05070a'; g.fillRect(0, 0, S, H); text(g, 'FLIGHT', S / 2, 22, C, 24, 'center', 700); const L = [[(d.to || 'HOME').toUpperCase(), d.home], ['HEADING THERE', pad3(d.homeHdg) + '°'], ['GROUND SPEED', Math.round(d.gs) + ' kt'], ['HEIGHT', Math.round(d.alt).toLocaleString('en') + ' ft'], ['LAND AT', d.vapp + ' kt'], ['LIFT OFF AT', d.vr + ' kt']]; L.forEach(([a, b], i) => { const y = H * 0.2 + i * H * 0.135; text(g, a, 18, y, '#9fb2c4', 22, 'left'); text(g, b, S - 18, y, G, 24, 'right', 700); });
}
function ded(g, S, H, d) { g.fillStyle = '#020603'; g.fillRect(0, 0, S, H); const s = H / 5.4; [`HDG ${pad3(d.heading)}   GS ${Math.round(d.gs)}`, `${(d.to || 'HOME').toUpperCase().slice(0, 9)} ${pad3(d.homeHdg)}  ${d.home}`, `ALT ${Math.round(d.alt)}  M ${d.mach.toFixed(2)}`, `LAND ${d.vapp}  G ${d.g.toFixed(1)}`].forEach((t, i) => text(g, t, S * 0.05, s * (i + 0.9), '#b8ff5a', s * 0.86, 'left', 600)); }
function hud(g, S, H, d, q) {
  // green figures on the glass in front of the pilot, lined up with the world outside
  g.clearRect(0, 0, S, H); const k = S / q.w * q.dist * Math.tan(DEG), cx = S / 2 - q.x / q.w * S, cy = H / 2 + q.y / q.h * H; g.strokeStyle = g.fillStyle = G; g.lineWidth = 5; g.lineCap = 'round'; g.save(); g.beginPath(); g.ellipse(S / 2, H / 2, S * 0.47, H * 0.48, 0, 0, 7); g.clip(); g.save(); g.translate(cx, cy); g.rotate(-d.bank * DEG); g.beginPath();
  for (let p = -90; p <= 90; p += 5) { const y = (d.pitch - p) * k; if (Math.abs(y) > H) continue; const w = p ? S * 0.12 : S * 0.3, gap = S * 0.08; for (const s of [-1, 1]) { if (p < 0) for (let i = 0; i < 3; i++) { g.moveTo(s * (gap + w * i / 3), y); g.lineTo(s * (gap + w * i / 3 + w * 0.18), y); } else { g.moveTo(s * gap, y); g.lineTo(s * (gap + w), y); if (p) g.lineTo(s * (gap + w), y + 14); } } if (p) text(g, Math.abs(p), gap + w + 30, y, G, 32); } g.stroke(); g.restore();
  const fx = cx + d.slip / DEG * k, fy = cy - d.path / DEG * k; g.beginPath(); g.arc(fx, fy, 14, 0, 7); g.moveTo(fx - 14, fy); g.lineTo(fx - 36, fy); g.moveTo(fx + 14, fy); g.lineTo(fx + 36, fy); g.moveTo(fx, fy - 14); g.lineTo(fx, fy - 28); g.stroke();
  const y = H * 0.6; text(g, Math.round(d.speed), S * 0.1, y, G, 50, 'left', 700); text(g, Math.round(d.alt / 10) * 10, S * 0.9, y, G, 50, 'right', 700); text(g, 'M' + d.mach.toFixed(2), S * 0.14, y + 50, G, 34, 'left'); text(g, d.g.toFixed(1) + ' G', S * 0.86, y + 50, G, 34, 'right'); text(g, pad3(d.heading), S / 2, H * 0.93, G, 44, 'center', 700); g.restore();
}
export const PAGES = { pfd, nd, eng, sys, fms, ded, hud, map: (g, S, H, d) => nd(g, S, H, { ...d, range: 20 }, true), wideL: (g, S, H, d) => { const w = S / 2; g.save(); pfd(g, w, H * 0.99, d); g.translate(w, 0); eng(g, w, H, d); g.restore(); }, wideR: (g, S, H, d) => { const w = S / 2; g.save(); g.beginPath(); g.rect(0, 0, w, H); g.clip(); nd(g, w, H, d, true); g.restore(); g.save(); g.translate(w, 0); sys(g, w, H, d); g.restore(); } };

// The head-up display: green flight figures drawn over the outside view, lined up with the real horizon.
const DEG = Math.PI / 180;
export function makeHud(canvas) {
  const g = canvas.getContext('2d'); let S = 0, R = 1, on = false;
  const clear = () => { if (on) { g.setTransform(1, 0, 0, 1, 0, 0); g.clearRect(0, 0, canvas.width, canvas.height); on = false; } };
  // d: speed kt, mach, alt ft, vs ft/min, heading, pitch, bank (degrees), slip and climb angle of the flight path, look yaw/pitch, fov, g, power text
  function draw(d) {
    if (!d) { clear(); return; }
    const size = Math.min(560, innerWidth - 230, innerHeight - 96), dpr = Math.min(devicePixelRatio || 1, 2);
    if (size !== S || dpr !== R) { S = size; R = dpr; canvas.width = canvas.height = Math.round(S * R); canvas.style.width = canvas.style.height = S + 'px'; }
    on = true; g.setTransform(R, 0, 0, R, 0, 0); g.clearRect(0, 0, S, S);
    const c = S / 2, F = innerHeight / 2 / Math.tan(d.fov * DEG / 2), ox = -F * Math.tan(Math.max(-1.2, Math.min(1.2, d.yaw))), oy = F * Math.tan(Math.max(-1.2, Math.min(1.2, d.look))), u = Math.max(0.72, S / 560);
    g.strokeStyle = g.fillStyle = '#6dff9c'; g.lineWidth = 1.7; g.shadowColor = 'rgba(0,25,8,.85)'; g.shadowBlur = 2.5; g.textBaseline = 'middle'; const font = (n, w = 600) => { g.font = `${w} ${Math.round(n * u)}px "Barlow Semi Condensed",system-ui,sans-serif`; };
    // pitch ladder and horizon, inside the middle part only
    g.save(); g.beginPath(); g.rect(S * 0.2, S * 0.13, S * 0.6, S * 0.72); g.clip(); g.translate(c + ox, c + oy); g.rotate(-d.bank * DEG); font(14); g.beginPath();
    for (let p = -90; p <= 90; p += 5) {
      const a = (p - d.pitch) * DEG; if (Math.abs(a) > 0.9) continue; const y = -F * Math.tan(a), w = (p ? (p % 10 ? 34 : 56) : 200) * u, gap = (p ? 26 : 34) * u;
      if (p < 0) for (const s of [-1, 1]) for (let i = 0; i < 3; i++) { const x0 = gap + (w - 0) * i / 3, x1 = x0 + w / 4.6; g.moveTo(s * x0, y); g.lineTo(s * x1, y); } else for (const s of [-1, 1]) { g.moveTo(s * gap, y); g.lineTo(s * (gap + w), y); if (p) g.lineTo(s * (gap + w), y + 7 * u); }
      if (p && p % 10 === 0) { g.textAlign = 'left'; g.fillText(Math.abs(p), gap + w + 6, y); g.textAlign = 'right'; g.fillText(Math.abs(p), -gap - w - 6, y); }
    }
    g.stroke(); g.restore();
    // where the plane is really going: a small circle with wings
    const fx = c + ox + F * Math.tan(d.slip), fy = c + oy - F * Math.tan(d.path); if (fx > S * 0.2 && fx < S * 0.8 && fy > S * 0.13 && fy < S * 0.87) { g.beginPath(); g.arc(fx, fy, 6 * u, 0, 7); g.moveTo(fx - 6 * u, fy); g.lineTo(fx - 17 * u, fy); g.moveTo(fx + 6 * u, fy); g.lineTo(fx + 17 * u, fy); g.moveTo(fx, fy - 6 * u); g.lineTo(fx, fy - 13 * u); g.stroke(); }
    if (Math.abs(ox) < S * 0.3 && Math.abs(oy) < S * 0.35) { g.beginPath(); g.moveTo(c + ox - 20 * u, c + oy); g.lineTo(c + ox - 8 * u, c + oy); g.lineTo(c + ox, c + oy + 7 * u); g.lineTo(c + ox + 8 * u, c + oy); g.lineTo(c + ox + 20 * u, c + oy); g.stroke(); }
    // the runway's beams: dots, and a diamond that shows where the line is
    if (d.ils) { const w = S * 0.13, y0 = S * 0.845, x0 = S * 0.765, dm = (x, y) => { g.beginPath(); g.moveTo(x, y - 6 * u); g.lineTo(x + 5 * u, y); g.lineTo(x, y + 6 * u); g.lineTo(x - 5 * u, y); g.closePath(); g.fill(); }, k = v => Math.max(-1.05, Math.min(1.05, v)); g.beginPath(); for (const i of [-1, -0.5, 0.5, 1]) { g.moveTo(c + w * i + 2.5, y0); g.arc(c + w * i, y0, 2.5, 0, 7); g.moveTo(x0 + 2.5, S * 0.48 + w * i); g.arc(x0, S * 0.48 + w * i, 2.5, 0, 7); } g.moveTo(c, y0 - 6 * u); g.lineTo(c, y0 + 6 * u); g.moveTo(x0 - 6 * u, S * 0.48); g.lineTo(x0 + 6 * u, S * 0.48); g.stroke(); dm(c - w * k(d.ils.loc / 2.5), y0); if (d.ils.gsOn) dm(x0, S * 0.48 + w * k(d.ils.gs / 0.7)); font(14); g.textAlign = 'center'; g.fillText(d.ils.name, c, y0 - 15 * u); }
    // moving scales: speed on the left, height on the right
    const tape = (x, side, val, step, px, big, label) => {
      g.save(); g.beginPath(); g.rect(x - (side < 0 ? 62 : 4) * u, S * 0.2, 66 * u, S * 0.56); g.clip(); g.beginPath(); font(14); g.textAlign = side < 0 ? 'right' : 'left';
      const n0 = Math.ceil((val - 0.28 * S / px) / step); for (let n = n0; n * step < val + 0.28 * S / px; n++) { if (n < 0 && side < 0) continue; const y = S * 0.48 - (n * step - val) * px, m = n % big === 0; g.moveTo(x, y); g.lineTo(x + side * (m ? 12 : 7) * u, y); if (m && Math.abs(y - S * 0.48) > 17 * u) g.fillText(n * step, x + side * 17 * u, y); }
      g.moveTo(x, S * 0.2); g.lineTo(x, S * 0.76); g.stroke(); g.restore();
      const w = 62 * u, h = 24 * u, bx = side < 0 ? x - w - 8 * u : x + 8 * u; g.fillStyle = 'rgba(4,20,10,.62)'; g.fillRect(bx, S * 0.48 - h / 2, w, h); g.fillStyle = '#6dff9c'; g.strokeRect(bx, S * 0.48 - h / 2, w, h); font(19, 700); g.textAlign = 'center'; g.fillText(label, bx + w / 2, S * 0.48 + 1);
    };
    tape(S * 0.15, -1, d.speed, 10, S * 0.0052, 2, String(Math.round(d.speed))); tape(S * 0.85, 1, d.alt, 100, S * 0.00052, 5, Math.round(d.alt / 10) * 10 + '');
    const yb = d.helmet ? 0.11 : 0.8; font(15); g.textAlign = 'right'; g.fillText('M ' + d.mach.toFixed(2), S * 0.15, yb * S); g.fillText('G ' + d.g.toFixed(1), S * 0.15, (yb + 0.04) * S); g.textAlign = 'left'; g.fillText((d.vs > 0 ? '+' : '') + d.vs, S * 0.85, yb * S); g.fillText('ft/min', S * 0.85, (yb + 0.04) * S);
    // compass strip along the bottom, bank scale along the top
    if (!d.helmet) { g.save(); g.beginPath(); g.rect(S * 0.26, S * 0.88, S * 0.48, S * 0.12); g.clip(); g.beginPath(); g.textAlign = 'center'; font(14); const k = S * 0.48 / 60;
    for (let h = Math.ceil((d.heading - 32) / 5) * 5; h < d.heading + 32; h += 5) { const x = c + (h - d.heading) * k, m = h % 10 === 0, n = ((h % 360) + 360) % 360; g.moveTo(x, S * 0.9); g.lineTo(x, S * (m ? 0.918 : 0.91)); if (n % 30 === 0) g.fillText({ 0: 'N', 90: 'E', 180: 'S', 270: 'W' }[n] || n / 10, x, S * 0.942); }
    g.moveTo(c - 6 * u, S * 0.885); g.lineTo(c, S * 0.898); g.lineTo(c + 6 * u, S * 0.885); g.stroke(); g.restore(); }
    const r = S * 0.4; g.beginPath(); for (const b of [-60, -45, -30, -20, -10, 0, 10, 20, 30, 45, 60]) { const a = (b - 90) * DEG, l = b % 30 ? 6 : 11; g.moveTo(c + Math.cos(a) * r, c + Math.sin(a) * r); g.lineTo(c + Math.cos(a) * (r + l * u), c + Math.sin(a) * (r + l * u)); }
    const a = (Math.max(-65, Math.min(65, -d.bank)) - 90) * DEG, tx = c + Math.cos(a) * (r - 2), ty = c + Math.sin(a) * (r - 2); g.moveTo(tx, ty); g.lineTo(c + Math.cos(a - 0.03) * (r - 12 * u), c + Math.sin(a - 0.03) * (r - 12 * u)); g.lineTo(c + Math.cos(a + 0.03) * (r - 12 * u), c + Math.sin(a + 0.03) * (r - 12 * u)); g.closePath(); g.stroke();
  }
  return { draw };
}

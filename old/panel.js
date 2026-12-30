// The autopilot panel: four targets on top (tap one to hold it, drag it or use the buttons to change it), the modes underneath,
// and a small picture of where you are against the runway's beams.
const el = (tag, text, cls) => { const e = document.createElement(tag); if (text) e.textContent = text; if (cls) e.className = cls; return e; };
const DIALS = [['tSpd', 'Speed', 'apSpd', 5], ['tHdg', 'Heading', 'apHdg', 1], ['tAlt', 'Altitude', 'apAlt', 1], ['tVs', 'Climb', 'apVs', 1]];
const MODES = [['ap', 'AP'], ['nav', 'NAV'], ['vnav', 'VNAV'], ['loc', 'LOC'], ['app', 'APP']];
export function makePanel({ box, sys, nav, tell, click, places, runways }) {
  const ap = sys.ap, top = el('div', '', 'top'), r1 = el('div', '', 'r'), r2 = el('div', '', 'r'), ils = el('canvas'), dial = {}, mode = {}; ils.id = 'ils'; top.append(r1, ils); box.append(top, r2); let on = false; const g = ils.getContext('2d');
  // turn a target by n steps. Turning one while the autopilot is off keeps it for when you switch it on
  const turn = (k, n) => { if (!n) return; const step = k === 'tSpd' ? 2.5 : 1; let left = Math.abs(n); while (left-- > 0) sys.write(k, 0, {}, Math.sign(n) * step); ap.mine[k] = true; if (k === 'tVs') ap.vs = true; draw(); };
  for (const [k, name, hold] of DIALS) {
    const d = el('div', '', 'd'), v = el('button', '', 'v'), t = el('small', name), b = el('b'); v.id = 'a' + k; v.append(b, t); d.append(v); dial[k] = { v, b };
    let id = null, x0 = 0, was = 0; v.onpointerdown = e => { id = e.pointerId; x0 = e.clientX; was = 0; try { v.setPointerCapture(id); } catch (x) { /* older browsers */ } }; v.onpointermove = e => { if (e.pointerId !== id) return; const n = Math.trunc((e.clientX - x0) / 9); if (n !== was) { turn(k, n - was); was = n; } }; const up = e => { if (e.pointerId !== id) return; id = null; if (was || e.type !== 'pointerup') return; click(); tell(sys.write(hold, 1, {}, 0, !!ap.mine[k])); ap.mine[k] = false; draw(); }; v.onpointerup = v.onpointercancel = up;
    v.onkeydown = e => { if (e.key === 'Enter' || e.key === ' ') { tell(sys.write(hold, 1, {}, 0, !!ap.mine[k])); draw(); e.preventDefault(); } };
    for (const s of [-1, 1]) { const q = el('button', s < 0 ? '\u2212' : '+', 'q'); q.setAttribute('aria-label', name + (s < 0 ? ' down' : ' up')); let T = 0, n = 0; const stop = () => { clearTimeout(T); T = 0; }; const go = () => { n++; turn(k, s * (n > 26 ? 10 : n > 9 ? 5 : 1)); T = setTimeout(go, n === 1 ? 380 : 90); }; q.onpointerdown = e => { try { q.setPointerCapture(e.pointerId); } catch (x) { /* older browsers */ } n = 0; click(); go(); e.preventDefault(); }; q.onpointerup = q.onpointercancel = q.onlostpointercapture = stop; d.append(q); }
    r1.append(d);
  }
  for (const [k, name] of MODES) { const b = el('button', name, 'm'), s = el('small'); b.id = 'a' + k; b.append(s); b.onclick = () => { click(); tell(nav.press(k)); draw(); }; mode[k] = { b, s }; r2.append(b); }
  const to = el('button', '', 'm'), toT = el('span'), toS = el('small'); to.id = 'apTo'; to.append(toT, toS); to.onclick = () => places(to); r2.append(to); const rw = el('button', '', 'm'), rwT = el('span'), rwS = el('small', 'runway'); rw.id = 'apRw'; rw.append(rwT, rwS); rw.onclick = () => runways(rw); r2.append(rw);
  const put = (e, t) => { if (e.textContent !== t) e.textContent = t; }, lit = (b, s) => { b.classList.toggle('on', s === 'on'); b.classList.toggle('arm', s === 'arm'); };
  function draw() {
    if (!on) return; const lat = ap.loc === 'on' ? 'loc' : ap.nav ? 'nav' : 'hdg', v = ap.vnav, gs = ap.gs === 'on';
    put(dial.tSpd.b, Math.round(ap.tSpd) + ' kt'); put(dial.tHdg.b, String(Math.round(ap.tHdg) % 360).padStart(3, '0') + '\u00b0'); put(dial.tAlt.b, ap.tAlt.toLocaleString('en') + ' ft'); put(dial.tVs.b, (ap.tVs > 0 ? '+' : '') + ap.tVs.toLocaleString('en'));
    lit(dial.tSpd.v, ap.on && ap.spd ? (v || gs ? 'arm' : 'on') : ''); lit(dial.tHdg.v, ap.on && ap.hdg && lat === 'hdg' ? 'on' : ''); lit(dial.tAlt.v, ap.on && ap.alt && !gs ? (v || ap.vs ? 'arm' : 'on') : ''); lit(dial.tVs.v, ap.on && ap.vs && !gs ? 'on' : '');
    const st = { ap: ap.on ? 'on' : '', nav: ap.nav ? 'on' : '', vnav: v ? 'on' : '', loc: ap.loc || '', app: gs ? 'on' : ap.app ? 'arm' : '' }; for (const k in mode) { lit(mode[k].b, st[k]); put(mode[k].s, st[k] === 'on' ? 'on' : st[k] === 'arm' ? 'waiting' : 'off'); }
    const far = nav.far(), q = nav.end(); put(toT, nav.dest ? 'To ' + nav.name : 'To'); put(toS, nav.dest && far !== null ? (far < 950 ? Math.round(far / 10) * 10 + ' m' : far < 1e5 ? (far / 1000).toFixed(1) + ' km' : Math.round(far / 1000).toLocaleString('en') + ' km') : 'pick one'); rw.hidden = !q; if (q) put(rwT, q.name); beams();
  }
  // the beams: the diamond below shows left and right, the one beside it high and low
  function beams() {
    const S = ils.clientWidth; if (!S) return; const R = Math.min(2, devicePixelRatio || 1); if (ils.width !== Math.round(S * R)) ils.width = ils.height = Math.round(S * R); g.setTransform(R, 0, 0, R, 0, 0); g.clearRect(0, 0, S, S); const d = nav.dev(), ok = d && d.t > -d.q.len * 0.6 && d.t < 46000 && Math.abs(d.loc) < 30 && Math.abs(d.facing) < 100, a = S * 0.42, u = S * 0.32, y = S * 0.88, x = S * 0.88;
    g.strokeStyle = g.fillStyle = '#fff'; g.lineWidth = 1.5; g.globalAlpha = ok ? 0.9 : 0.35; g.beginPath(); for (const i of [-1, -0.5, 0.5, 1]) { g.moveTo(a + u * i + 2.4, y); g.arc(a + u * i, y, 2.4, 0, 7); g.moveTo(x + 2.4, a + u * i); g.arc(x, a + u * i, 2.4, 0, 7); } g.moveTo(a, y - 6); g.lineTo(a, y + 6); g.moveTo(x - 6, a); g.lineTo(x + 6, a); g.stroke();
    // your plane and the runway, seen from above: how the nose lies to the middle line
    g.save(); g.translate(a, a); g.beginPath(); g.moveTo(0, -9); g.lineTo(0, 9); g.moveTo(-9, 0); g.lineTo(9, 0); g.moveTo(-4, 8); g.lineTo(4, 8); g.stroke(); g.restore(); if (!ok) { g.globalAlpha = 1; return; }
    const lx = Math.max(-1, Math.min(1, -d.loc / 2.5)), gy = Math.max(-1, Math.min(1, d.gs / 0.7)); g.globalAlpha = 1; g.strokeStyle = '#ff8a2a'; g.fillStyle = '#ff8a2a'; const dm = (cx, cy, full) => { g.beginPath(); g.moveTo(cx, cy - 6); g.lineTo(cx + 5, cy); g.lineTo(cx, cy + 6); g.lineTo(cx - 5, cy); g.closePath(); g.lineWidth = 1.8; if (full) g.fill(); g.stroke(); }; dm(a + u * lx, y, Math.abs(d.loc) < 2.5); if (d.t > 0) dm(x, a + u * gy, Math.abs(d.gs) < 0.7);
    g.save(); g.beginPath(); g.rect(0, 0, S * 0.8, S * 0.8); g.clip(); g.translate(a + u * lx, a); g.rotate(-d.facing * Math.PI / 180); g.lineWidth = 2; g.beginPath(); g.moveTo(0, -S); g.lineTo(0, S); g.stroke(); g.restore();
  }
  return { draw, get on() { return on; }, toggle(v = !on) { on = v; box.classList.toggle('on', on); draw(); } };
}

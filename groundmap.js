// The airport seen from above: a small map in the corner, a big one you can move and zoom, and the plan for the push back.
// All drawn from the same lines the game itself uses, so what you see here is what lies on the ground.
import { AIRPORTS, PAVED, DEG } from './world.js';
const clamp = (x, a, b) => (x < a ? a : x > b ? b : x), el = (t, x, c) => { const e = document.createElement(t); if (x) e.textContent = x; if (c) e.className = c; return e; };
const INK = { land: '#22332b', apron: '#59616a', taxi: '#4a525b', run: '#2b2f34', house: '#8b97a2', gate: '#cfd8de', line: '#e2b13c', me: '#ff8a2a', pal: '#5fb4ff', way: '#4dff9a', route: '#ff72f0' };

// what lies on the ground at one airport, in world metres
function shapesOf(a, i, ways) {
  const S = { runs: [], taxi: [], pads: [], houses: [], stands: [], box: [1e9, 1e9, -1e9, -1e9] }, grow = (x, z) => { const b = S.box; b[0] = Math.min(b[0], x); b[1] = Math.min(b[1], z); b[2] = Math.max(b[2], x); b[3] = Math.max(b[3], z); };
  if (a.real) {
    const q = a.real, X = v => q.ox + v * q.sc, Z = v => q.oz + v * q.sc, L = t => { const o = []; for (let k = 0; k < t.length; k += 2) o.push([X(t[k]), Z(t[k + 1])]); return o; }, pl = q.plan || {};
    for (const r of q.rw) { S.runs.push({ a: [X(r.a[0]), Z(r.a[1])], b: [X(r.b[0]), Z(r.b[1])], w: r.wid, soft: r.soft, ids: (r.sign && r.sign.ids) || r.ids || [] }); grow(X(r.a[0]), Z(r.a[1])); grow(X(r.b[0]), Z(r.b[1])); }
    for (const t of pl.taxi || []) S.taxi.push([L(t), pl.tw || 18]); for (const s of q.stands || []) if (s.lead) S.taxi.push([L(s.lead), (pl.tw || 18) * 0.8]); for (const h of pl.houses || []) S.houses.push(L(h)); for (const t of pl.areas || []) S.pads.push(L(t));
    for (const s of q.stands || []) { const at = (u, v) => [X(s.x + s.dx * u - s.dz * v), Z(s.z + s.dz * u + s.dx * v)]; S.pads.push([at(s.l / 2, -s.w / 2), at(s.l / 2, s.w / 2), at(-s.l / 2, s.w / 2), at(-s.l / 2, -s.w / 2)]); }
  } else {
    const at = (al, ac) => [a.x + a.dx * al - a.dz * ac, a.z + a.dz * al + a.dx * ac], box = (al, ac, l, w) => [at(al - l / 2, ac - w / 2), at(al + l / 2, ac - w / 2), at(al + l / 2, ac + w / 2), at(al - l / 2, ac + w / 2)], h = a.len / 2; S.runs.push({ a: at(-h, 0), b: at(h, 0), w: a.wid, ids: [String(Math.round(a.hdg / 10) || 36).padStart(2, '0'), String((Math.round(a.hdg / 10) + 18) % 36 || 36).padStart(2, '0')] }); grow(...at(-h, 0)); grow(...at(h, 0)); grow(...at(0, 460));
    for (const [k, al, ac, l, w] of PAVED) if (k === i) S.pads.push(box(al, ac, l, w)); const T = [];
    if (!i) { T.push([at(-1775, 200), at(1775, 200)]); for (const al of [-1750, -900, 0, 900, 1750]) T.push([at(al, 200), at(al, 20)]); T.push([at(-100, 262), at(700, 262)]); for (let g = 0; g < 7; g++) T.push([at(-30 + g * 110, 262), at(-30 + g * 110, 388)]); S.houses.push(box(300, 458, 560, 34), box(-190, 452, 18, 18), box(-225, 440, 24, 30), box(-640, 432, 54, 124)); for (let g = 0; g < 6; g++) S.houses.push(box(-1470 + g * 62, 356, 44, 44)); }
    else { T.push([at(-300, 46), at(130, 46)], [at(120, 46), at(120, 0)]); S.houses.push(box(-330, 104, 12, 12), box(-279, 104, 46, 24), box(-386, 96, 26, 26)); }
    for (const t of T) S.taxi.push([t, 0]);
  }
  for (const s of ways.all(a)) { let x, z; if (s.at) [x, z] = s.at(s.al, s.ac ?? s.nose - 30); else { x = a.real.ox + s.x * a.real.sc; z = a.real.oz + s.z * a.real.sc; } S.stands.push([x, z, s.name.replace(/^(Gate|Stand|Parking|Hangar)\s+/, '')]); grow(x, z); }
  return S;
}
// the outline of a plane from above, to scale: nose up at 0,0 = the balance point
export function planShape(g, P) {
  if (P.id === 'b2') { const H = [[0, -12.5], [26.2, 4.5], [24.5, 5.6], [15.2, -0.4], [8.4, 7.1], [4.8, 4.8], [0, 8.4]]; g.beginPath(); H.forEach(([a, b], i) => (i ? g.lineTo(a, b) : g.moveTo(a, b))); H.slice(1, -1).reverse().forEach(([a, b]) => g.lineTo(-a, b)); g.closePath(); return; }
  const L = P.length, W = P.span / 2, b = (P.kind === 'airliner' ? 0.044 : 0.05) * L, f = -L * (P.cgFrac ? 1 - P.cgFrac * 0.86 : 0.45), t = f + L, sw = Math.tan((P.sweep || (P.kind === 'airliner' ? 32 : 2)) * DEG) * W, c = P.S / P.span, r = -c * 0.75, tip = c * (P.kind === 'fighter' ? 0.35 : 0.42);
  g.beginPath(); g.moveTo(0, f); g.quadraticCurveTo(b, f + L * 0.05, b, f + L * 0.13); g.lineTo(b, r); g.lineTo(W, r + sw); g.lineTo(W, r + sw + tip); g.lineTo(b, r + c * 1.55); g.lineTo(b * 0.8, t - L * 0.13); g.lineTo(W * 0.36, t - L * 0.045); g.lineTo(W * 0.36, t); g.lineTo(0, t - L * 0.02); g.lineTo(-W * 0.36, t); g.lineTo(-W * 0.36, t - L * 0.045); g.lineTo(-b * 0.8, t - L * 0.13); g.lineTo(-b, r + c * 1.55); g.lineTo(-W, r + sw + tip); g.lineTo(-W, r + sw); g.lineTo(-b, r); g.lineTo(-b, f + L * 0.13); g.quadraticCurveTo(-b, f + L * 0.05, 0, f); g.closePath();
}
// v: { x, z: what is in the middle, k: dots per metre, turn: which way is up (radians) }
function paint(g, S, H, v, shapes, D) {
  g.save(); g.fillStyle = INK.land; g.fillRect(0, 0, S, H); g.translate(S / 2, H / 2); g.rotate(-(v.turn || 0)); g.scale(v.k, v.k); g.translate(-v.x, -v.z); g.lineJoin = 'round'; const px = 1 / v.k, poly = p => { g.beginPath(); p.forEach((q, i) => (i ? g.lineTo(...q) : g.moveTo(...q))); g.closePath(); }, line = p => { g.beginPath(); p.forEach((q, i) => (i ? g.lineTo(...q) : g.moveTo(...q))); };
  for (const M of shapes) { g.fillStyle = INK.apron; for (const p of M.pads) { poly(p); g.fill(); } g.lineCap = 'round'; g.strokeStyle = INK.taxi; for (const [t, w] of M.taxi) if (w) { line(t); g.lineWidth = Math.max(w, 1.6 * px); g.stroke(); } }
  for (const M of shapes) { if (v.k > 0.05) { g.fillStyle = INK.house; for (const p of M.houses) { poly(p); g.fill(); } } if (v.k > 0.12) { g.strokeStyle = INK.line; g.lineWidth = Math.max(0.35, 0.8 * px); for (const [t] of M.taxi) { line(t); g.stroke(); } } g.lineCap = 'butt';
    for (const r of M.runs) { g.strokeStyle = r.soft ? '#4c6b46' : INK.run; g.lineWidth = Math.max(r.w, 3 * px); line([r.a, r.b]); g.stroke(); if (v.k > 0.03 && !r.soft) { g.strokeStyle = '#e8edf0'; g.lineWidth = Math.max(0.9, px); g.setLineDash([30, 20]); line([r.a, r.b]); g.stroke(); g.setLineDash([]); } } }
  if (D.way) { g.strokeStyle = INK.way; g.lineWidth = Math.max(1.2, 3 * px); g.lineCap = 'round'; line(D.way); g.stroke(); } if (D.route) { g.strokeStyle = INK.route; g.lineWidth = 2.5 * px; line(D.route); g.stroke(); }
  if (D.under) D.under(g, px);
  for (const o of D.pals || []) { g.save(); g.translate(o.x, o.z); g.rotate(o.h); const s = Math.max(1, 15 * px / o.P.span); g.scale(s, s); planShape(g, o.P); g.fillStyle = INK.pal; g.fill(); g.restore(); }
  { const o = D.me; g.save(); g.translate(o.x, o.z); g.rotate(o.h); const s = Math.max(1, 20 * px / o.P.span); g.scale(s, s); planShape(g, o.P); g.fillStyle = INK.me; g.fill(); g.lineWidth = 1.2 * px / s; g.strokeStyle = '#fff'; g.stroke(); g.restore(); }
  if (D.foot) { g.beginPath(); g.arc(D.foot[0], D.foot[1], 5 * px, 0, 7); g.fillStyle = '#fff'; g.fill(); } if (D.over) D.over(g, px); g.restore();
  // words stay upright and the same size
  const c = Math.cos(-(v.turn || 0)), n = Math.sin(-(v.turn || 0)), at = (x, z) => { const a = (x - v.x) * v.k, b = (z - v.z) * v.k; return [S / 2 + a * c - b * n, H / 2 + a * n + b * c]; }, word = (t, x, z, size, col, box) => { const [u, w] = at(x, z); if (u < -40 || w < -20 || u > S + 40 || w > H + 20) return; g.font = `700 ${size}px "Barlow Semi Condensed",system-ui,sans-serif`; g.textAlign = 'center'; g.textBaseline = 'middle'; if (box) { const m = g.measureText(t).width + 8; g.fillStyle = box; g.fillRect(u - m / 2, w - size * 0.62, m, size * 1.24); } g.fillStyle = col; g.fillText(t, u, w + 1); };
  const fs = D.size || 12; for (const M of shapes) { if (v.k > 0.022) for (const r of M.runs) { const dx = r.b[0] - r.a[0], dz = r.b[1] - r.a[1], l = Math.hypot(dx, dz) || 1, o = Math.max(40, 26 / v.k); word(r.ids[0] || '', r.a[0] - dx / l * o, r.a[1] - dz / l * o, fs * 1.15, '#fff', 'rgba(150,24,16,.92)'); word(r.ids[1] || '', r.b[0] + dx / l * o, r.b[1] + dz / l * o, fs * 1.15, '#fff', 'rgba(150,24,16,.92)'); } if (v.k > 0.42) for (const s of M.stands) word(s[2], s[0], s[1], fs, INK.gate, 'rgba(20,28,34,.65)'); }
  for (const o of D.pals || []) if (o.name && v.k > 0.004) word(o.name, o.x, o.z - 26 / v.k, fs, '#d6ebff'); return at;
}

// x: { ways, me() -> { x, z, h, P }, pals(), foot(), route(), home1(), tell, onWorld(), push(L), canPush(), ok(x, z) }
export function makeGroundMap(x) {
  const cache = new WeakMap(), shapes = () => AIRPORTS.map((a, i) => { let s = cache.get(a), key = a.real ? a.real.ox + ',' + a.real.oz : ''; if (!s || s.key !== key) { s = shapesOf(a, i, x.ways); s.key = key; cache.set(a, s); } return s; }), dpr = () => Math.min(2, devicePixelRatio || 1);
  const live = () => ({ me: x.me(), pals: x.pals(), foot: x.foot(), way: x.ways.path, route: x.route() });
  // ---- the small one ----
  const mini = x.mini, mg = mini.getContext('2d'); let on = x.on, mt = 0, zoom = 0;
  function small(dt) {
    mini.hidden = !on || x.hide(); if (mini.hidden) return; mt -= dt; if (mt > 0) return; mt = 0.1; const R = dpr(), S = mini.clientWidth, H = mini.clientHeight; if (!S) return; if (mini.width !== Math.round(S * R)) { mini.width = Math.round(S * R); mini.height = Math.round(H * R); } mg.setTransform(R, 0, 0, R, 0, 0);
    const D = live(), m = D.me, want = m.air ? clamp(5200 / Math.max(900, m.agl * 9), 0.006, 0.09) * S / 170 : D.foot ? 0.9 : m.v > 25 ? 0.09 : 0.32, c = D.foot || [m.x, m.z]; zoom = zoom ? zoom + (want - zoom) * 0.12 : want; D.size = 10.5; const f = [Math.sin(m.h), -Math.cos(m.h)], up = D.foot ? 0 : S * 0.16 / zoom; paint(mg, S, H, { x: c[0] + f[0] * up, z: c[1] + f[1] * up, k: zoom, turn: D.foot ? 0 : m.h }, shapes(), D);
    // north, and how far a finger's width is
    mg.save(); mg.translate(S - 15, 15); mg.rotate(D.foot ? 0 : -m.h); mg.fillStyle = '#fff'; mg.beginPath(); mg.moveTo(0, -9); mg.lineTo(4, 5); mg.lineTo(0, 2); mg.lineTo(-4, 5); mg.fill(); mg.restore(); const b = [20, 50, 100, 200, 500, 1000, 2000, 5000, 10000, 20000].find(v => v * zoom > 34) || 20000; mg.fillStyle = 'rgba(255,255,255,.9)'; mg.fillRect(8, H - 8, b * zoom, 2); mg.font = '600 10px system-ui'; mg.textAlign = 'left'; mg.textBaseline = 'alphabetic'; mg.fillText(b < 1000 ? b + ' m' : b / 1000 + ' km', 8, H - 12);
  }
  // ---- the big one ----
  const box = x.box, cv = el('canvas'), g = cv.getContext('2d'), bar = el('div', '', 'tp'), title = el('b', ''), foot = el('div', '', 'ft'), note = el('p', ''); let open = '', V = { x: 0, z: 0, k: 1, turn: 0 }, G = null, raf = 0; const mk = (t, f, c) => { const b = el('button', t, c); b.onclick = f; return b; };
  const bMini = mk('', () => { set(!on); names(); }), bWorld = mk('World map', () => { close(); x.onWorld(); }), bMe = mk('Where am I', () => { const m = x.me(); V.x = m.x; V.z = m.z; V.k = 0.5; }), bX = mk('Close', () => close()); const spots = el('span', '', 'wk'); bar.append(title, spots, bMini, bMe, bWorld, bX);
  const bGo = mk('Push back', () => send(), 'big'), bL = mk('\u21ba', () => spin(-15)), bR = mk('\u21bb', () => spin(15)), bQ = mk('Straight back', () => { close(); x.quick(); }); bL.setAttribute('aria-label', 'Turn left'); bR.setAttribute('aria-label', 'Turn right'); foot.append(note, bL, bR, bQ, bGo); box.append(cv, bar, foot);
  const names = () => { bMini.textContent = on ? 'Small map: on' : 'Small map: off'; };
  function set(v) { on = v; x.save(v); if (!v) mini.hidden = true; }
  // the way the tail goes: out along the way the plane stands now, into the spot along the way it shall stand there
  function curve() {
    const m = x.me(), d = Math.hypot(G.x - m.x, G.z - m.z), k = clamp(d * 0.46, 6, 90), a = [m.x, m.z], b = [m.x - Math.sin(m.h) * k, m.z + Math.cos(m.h) * k], c = [G.x + Math.sin(G.h) * k, G.z - Math.cos(G.h) * k], e = [G.x, G.z], L = []; let ok = d > 8, why = ''; for (let i = 0; i <= 26; i++) { const t = i / 26, u = 1 - t; L.push([u * u * u * a[0] + 3 * u * u * t * b[0] + 3 * u * t * t * c[0] + t * t * t * e[0], u * u * u * a[1] + 3 * u * u * t * b[1] + 3 * u * t * t * c[1] + t * t * t * e[1]]); }
    let r = 1e9; for (let i = 1; i < 26; i++) { const p = L[i - 1], q = L[i], s = L[i + 1], a1 = Math.atan2(q[1] - p[1], q[0] - p[0]), a2 = Math.atan2(s[1] - q[1], s[0] - q[0]), da = Math.abs(Math.atan2(Math.sin(a2 - a1), Math.cos(a2 - a1))), l = Math.hypot(s[0] - q[0], s[1] - q[1]); if (da > 1e-3) r = Math.min(r, l / da); } const need = (m.P.wheelbase || 6) / Math.tan(Math.min(52, (m.P.steer || 45) * 0.94) * DEG); if (d <= 8) why = 'Drag the outline to where the plane should stand'; else if (r < need) { ok = false; why = 'Too tight a turn for the nose wheel'; } else for (const q of L) if (!x.ok(q[0], q[1])) { ok = false; why = 'That leads over the grass'; break; }
    if (ok) for (const o of x.pals()) if (Math.hypot(o.x - G.x, o.z - G.z) < (o.P.span + m.P.span) * 0.45) { ok = false; why = 'Somebody stands there'; } return { L, ok, why };
  }
  // the first idea does not always fit (a corner too tight, grass behind the stand): look for the nearest one that does
  function better(m) {
    const first = G, len = m.P.length, R = Math.max(12, (m.P.wheelbase || 6) * 1.6), bx = -Math.sin(m.h), bz = Math.cos(m.h);
    for (const h of [first.h, first.h + Math.PI, m.h, m.h + Math.PI / 2, m.h - Math.PI / 2]) for (const k of [1.6, 1.3, 2, 1, 2.5, 0.75, 0.5]) for (const o of [1, 1.5, 2.1, 0.6, 0]) { G = { x: m.x + bx * len * k - Math.sin(h) * R * o, z: m.z + bz * len * k + Math.cos(h) * R * o, h }; if (curve().ok) return; }
    G = first;
  }
  const spin = d => { if (G) G.h += d * DEG; };
  function send() { const c = curve(); if (!c.ok) { x.tell(c.why); return; } close(); x.push(c.L, G.h); }
  function draw() {
    if (!open) return; raf = requestAnimationFrame(draw); const R = dpr(), S = cv.clientWidth, H = cv.clientHeight; if (!S) return; if (cv.width !== Math.round(S * R) || cv.height !== Math.round(H * R)) { cv.width = Math.round(S * R); cv.height = Math.round(H * R); } g.setTransform(R, 0, 0, R, 0, 0); const D = live(); D.size = 14;
    if (open === 'push') { const m = D.me, c = curve(); D.way = null; D.under = (q, px) => { q.lineCap = 'round'; q.strokeStyle = c.ok ? 'rgba(77,255,154,.28)' : 'rgba(255,90,70,.28)'; q.lineWidth = m.P.track || 6; q.beginPath(); c.L.forEach((p, i) => (i ? q.lineTo(...p) : q.moveTo(...p))); q.stroke(); q.strokeStyle = c.ok ? INK.way : '#ff6a52'; q.lineWidth = 2.4 * px; q.setLineDash([9 * px, 7 * px]); q.stroke(); q.setLineDash([]); };
      D.over = (q, px) => { q.save(); q.translate(G.x, G.z); q.rotate(G.h); planShape(q, m.P); q.fillStyle = c.ok ? 'rgba(77,255,154,.30)' : 'rgba(255,90,70,.30)'; q.fill(); q.strokeStyle = c.ok ? INK.way : '#ff6a52'; q.lineWidth = 2.4 * px; q.stroke(); const r = m.P.length * 0.62 + 16 * px; q.beginPath(); q.moveTo(0, -m.P.length * 0.5); q.lineTo(0, -r); q.stroke(); q.beginPath(); q.arc(0, -r, 13 * px, 0, 7); q.fillStyle = '#fff'; q.fill(); q.stroke(); q.restore(); }; note.textContent = c.ok ? 'Drag the outline, turn it with the white dot. The tug does the rest' : c.why; bGo.classList.toggle('no', !c.ok); }
    paint(g, S, H, V, shapes(), D);
  }
  const world = (u, w) => { const r = cv.getBoundingClientRect(); return [V.x + (u - r.left - r.width / 2) / V.k, V.z + (w - r.top - r.height / 2) / V.k]; };
  function show(mode = 'map') { open = mode; box.className = 'on ' + mode; const m = x.me(), f = x.foot(); V = { x: f ? f[0] : m.x, z: f ? f[1] : m.z, k: 0.5, turn: 0 }; names(); foot.hidden = mode !== 'push'; bWorld.hidden = mode === 'push' || !x.world(); title.textContent = mode === 'push' ? 'Push back plan' : 'Airport map'; spots.textContent = ''; if (mode !== 'push') for (const [t, f] of x.places()) spots.append(mk('Walk to: ' + t, () => { close(); x.walkTo(f); }));
    if (mode === 'push') { const w = x.guess(); G = { x: w[0], z: w[1], h: w[2] }; if (!curve().ok) better(m); V.x = (m.x + G.x) / 2; V.z = (m.z + G.z) / 2; const S = Math.min(cv.clientWidth, cv.clientHeight - 120) || 500; V.k = clamp(S / (Math.hypot(G.x - m.x, G.z - m.z) + m.P.length * 2.2), 0.4, 6); } else if (m.air) V.k = 0.05; cancelAnimationFrame(raf); draw(); }
  function close() { open = ''; box.className = ''; cancelAnimationFrame(raf); }
  // fingers: one moves the map or the outline, two zoom, and turn the outline in the plan
  const F = new Map(); let grab = null, two = null; const pair = () => { const [a, b] = [...F.values()]; return { d: Math.max(20, Math.hypot(a.x - b.x, a.y - b.y)), a: Math.atan2(b.y - a.y, b.x - a.x), x: (a.x + b.x) / 2, y: (a.y + b.y) / 2 }; };
  cv.onpointerdown = e => { e.preventDefault(); try { cv.setPointerCapture(e.pointerId); } catch (q) { /* older browsers */ } F.set(e.pointerId, { x: e.clientX, y: e.clientY }); if (F.size === 2) { two = { ...pair(), k: V.k, h: G ? G.h : 0, on: grab === 'plane' }; grab = null; return; } if (F.size > 2) return; const [a, b] = world(e.clientX, e.clientY); grab = 'map';
    if (open === 'push') { const P = x.me().P, r = P.length * 0.62 + 16 / V.k, hx = G.x + Math.sin(G.h) * r, hz = G.z - Math.cos(G.h) * r; if (Math.hypot(a - hx, b - hz) < 34 / V.k) grab = 'turn'; else if (Math.hypot(a - G.x, b - G.z) < Math.max(P.length * 0.55, 34 / V.k)) grab = 'plane'; } };
  cv.onpointermove = e => { const f = F.get(e.pointerId); if (!f) return; const dx = e.clientX - f.x, dy = e.clientY - f.y; f.x = e.clientX; f.y = e.clientY; if (two && F.size >= 2) { const p = pair(); if (two.on) G.h = two.h + p.a - two.a; else { const [a, b] = world(p.x, p.y); V.k = clamp(two.k * p.d / two.d, 0.004, 14); const [c, d] = world(p.x, p.y); V.x += a - c; V.z += b - d; V.x -= (p.x - two.x) / V.k; V.z -= (p.y - two.y) / V.k; two.x = p.x; two.y = p.y; } return; }
    if (grab === 'plane') { G.x += dx / V.k; G.z += dy / V.k; } else if (grab === 'turn') { const [a, b] = world(e.clientX, e.clientY); G.h = Math.atan2(a - G.x, -(b - G.z)); } else if (grab) { V.x -= dx / V.k; V.z -= dy / V.k; } };
  const up = e => { if (!F.delete(e.pointerId)) return; if (F.size < 2) two = null; if (!F.size) grab = null; else grab = 'map'; }; cv.onpointerup = cv.onpointercancel = up;
  cv.addEventListener('wheel', e => { e.preventDefault(); const [a, b] = world(e.clientX, e.clientY); V.k = clamp(V.k * Math.exp(-e.deltaY * 0.0016), 0.004, 14); const [c, d] = world(e.clientX, e.clientY); V.x += a - c; V.z += b - d; }, { passive: false }); mini.onclick = () => show('map');
  return { small, show, close, set, curve, paint(g2, S, H, v) { const D = live(); D.size = 15; paint(g2, S, H, v, shapes(), D); }, get on() { return on; }, get open() { return open; }, get ghost() { return G; }, set ghost(v) { G = v; }, send, draw() { const o = open; if (o) { cancelAnimationFrame(raf); draw(); } } };
}

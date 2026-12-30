// The main menu. Your aircraft stands behind it in the real scene; everything you choose is on one flight strip along the bottom.
const el = (tag, text, cls) => { const e = document.createElement(tag); if (text) e.textContent = text; if (cls) e.className = cls; return e; };
export const STARTS = [['stand', 'Stand', 'Parked, engines off. Start up, taxi out, take off'], ['runway', 'Runway', 'Lined up, engines running'], ['far', 'Approach', 'Out to one side, on the autopilot'], ['high', 'Up high', 'Already at cruising height and speed. The Blackbird: Mach 3.2, 79,000 ft'], ['final', 'Short final', 'A few kilometres out, about to land']];
// g: what the menu needs from the game (see game.js)
export function makeHome({ box, strip, pick, g }) {
  let open = '', on = false; const t = g.trip, cells = [];
  const cell = (id, label, val, sub, tap) => { const b = el('button'); b.id = 'h' + id; const s = el('span', label), v = el('b'), i = el('i'); b.append(s, v, i); b.onclick = () => (open === id ? shut() : tap(b)); cells.push(() => { v.textContent = val(); i.textContent = sub ? sub() : ''; b.classList.toggle('cur', open === id); b.setAttribute('aria-label', label + ': ' + val()); }); strip.append(b); return b; };
  const shut = () => { open = ''; pick.classList.remove('on'); draw(); }, draw = () => { for (const c of cells) c(); g.friends(); };
  // a list that opens over the cell you tapped. items: [text, note, is it chosen, what to do, keep open]
  function list(id, at, items) {
    open = id; pick.textContent = ''; for (const q of items) { if (typeof q === 'string') { pick.append(el('h4', q)); continue; } const [text, note, cur, go, stay] = q, b = el('button', text, cur ? 'cur' : ''); if (note) b.append(el('small', note)); b.onclick = () => { go(); if (stay) { draw(); open = id; } else shut(); }; pick.append(b); }
    pick.classList.add('on'); draw(); const r = at.getBoundingClientRect(), s = strip.getBoundingClientRect(), w = pick.offsetWidth; pick.style.left = Math.max(14, Math.min(innerWidth - w - 14, r.left)) + 'px'; pick.style.bottom = innerHeight - s.top + 8 + 'px'; const c = pick.querySelector('.cur'); pick.scrollTop = 0; if (c && id !== 'From' && id !== 'To') pick.scrollTop = c.offsetTop - 60;
  }
  const planes = b => list('Plane', b, g.planes().map(p => [p.name, p.note, p.id === t.plane, () => { t.plane = p.id; g.setPlane(p.id); save(); planes(b); }, true]));
  cell('Plane', 'Aircraft', () => g.planes().find(p => p.id === t.plane).short, () => '', planes);
  const isle = d => (d && d.i !== undefined ? g.isle(d.i) : ''), nameOf = d => (!d ? '' : d.p ? g.town(d.p) : isle(d)), code = d => (d && d.p ? [d.p.iata || d.p.icao, d.p.land].filter(Boolean).join(', ') : d ? 'The island' : '');
  cell('From', 'From', () => nameOf(t.from), () => code(t.from), b => list('From', b, [...g.pals().map(([n, go]) => ['Where ' + n + ' is', 'Fly together', false, () => { hide(); go(); }]), ...(g.map ? [['Choose on the map', 'Any airport in the world', false, () => g.choose('Fly from here', p => { t.from = p ? { p } : { i: 0 }; if (t.to && !!t.to.p !== !!t.from.p) t.to = null; t.rw = ''; save(); })]] : []), ...recent().map(p => [g.town(p), [p.iata || p.icao, p.land].join(', '), t.from.p === p, () => { t.from = { p }; if (t.to && !t.to.p) t.to = null; t.rw = ''; save(); }]), 'The island, works offline', ...g.isles().map((n, i) => [n, i ? 'Short runway in the hills' : 'Long runway by the sea', t.from.i === i, () => { t.from = { i }; if (t.to && t.to.p) t.to = null; t.rw = ''; save(); }])]));
  cell('To', 'To', () => (t.to ? nameOf(t.to) : 'Anywhere'), () => (t.to ? g.gap(t.from, t.to) : 'Just fly around'), b => list('To', b, [['Anywhere', 'Just fly around', !t.to, () => { t.to = null; save(); }], ...(t.from.p ? [...(g.map ? [['Choose on the map', 'The autopilot can fly you there', false, () => g.choose('Fly to here', p => { t.to = p ? { p } : null; save(); }, true)]] : []), ...recent().filter(p => p !== t.from.p).map(p => [g.town(p), g.gap(t.from, { p }), !!t.to && t.to.p === p, () => { t.to = { p }; save(); }])] : g.isles().map((n, i) => [n, i === t.from.i ? 'Round and back' : g.gap(t.from, { i }), !!t.to && t.to.i === i, () => { t.to = { i }; save(); }]))]));
  cell('Start', 'Start at', () => STARTS.find(q => q[0] === t.start)[1], () => (t.rw ? 'Runway ' + t.rw : ''), b => list('Start', b, [...STARTS.map(([id, name, note]) => [name, note, t.start === id, () => { t.start = id; save(); }]), 'Runway', ['Best for the wind', '', !t.rw, () => { t.rw = ''; save(); }], ...g.runways(t.from).map(n => ['Runway ' + n, '', t.rw === n, () => { t.rw = n; save(); }])]));
  cell('Time', 'Time', () => g.times().find(q => q[0] === g.time())[1], () => '', b => list('Time', b, g.times(t.from).map(([id, name, note]) => [name, note || '', g.time() === id, () => { g.setTime(id); }])));
  cell('Wx', 'Weather', () => g.sky(t.from)[1], () => '', b => list('Wx', b, g.skies(t.from).map(([id, name, note]) => [name, note, g.sky(t.from)[0] === id, () => g.setSky(id, t.from)])));
  if (g.fact) { const b = el('button'), h = el('b'), n = el('small', 'More about this plane'); b.id = 'hFact'; b.append(h, n); b.onclick = () => { shut(); g.about(); }; box.append(b); cells.push(() => { h.textContent = g.fact(); b.hidden = !h.textContent; }); }
  const fly = el('button', 'Fly'); fly.id = 'hFly'; fly.onclick = () => { shut(); hide(); g.fly(); }; strip.append(fly);
  // the airports you used last, newest first
  function recent() { return g.recent(); }
  function save() { g.save(); draw(); }
  function show() { on = true; box.classList.add('on'); document.body.classList.add('home'); shut(); } function hide() { on = false; box.classList.remove('on'); document.body.classList.remove('home'); shut(); }
  box.addEventListener('pointerdown', e => { if (open && !pick.contains(e.target) && !strip.contains(e.target)) shut(); });
  return { show, hide, draw, shut, get on() { return on; } };
}

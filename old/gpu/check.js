// The check: the same views drawn by the old engine and by the new one on this very device, side by side.
// First round with the old engine, then the game reloads and does it again with the new one, compares, and shows a sheet to look at.
const DB = 'flight-gpu', open = () => new Promise((ok, no) => { const r = indexedDB.open(DB, 1); r.onupgradeneeded = () => r.result.createObjectStore('kv'); r.onsuccess = () => ok(r.result); r.onerror = () => no(r.error); });
const kv = async (k, v) => { const d = await open(); try { return await new Promise((ok, no) => { const t = d.transaction('kv', v === undefined ? 'readonly' : 'readwrite'), s = t.objectStore('kv'), r = v === undefined ? s.get(k) : s.put(v, k); r.onsuccess = () => ok(r.result); r.onerror = () => no(r.error); }); } finally { d.close(); } };
const wait = ms => new Promise(r => setTimeout(r, ms)), W = 480;
// [name, plane, what to set up]
const VIEWS = [
  ['777 on its stand', 'b77w', S => { S.setTime('morning'); S.weather.set('fair', true); S.start('stand'); S.view('chase'); }],
  ['777 cockpit on the stand', 0, S => { S.view('captain'); }],
  ['777 stand at night', 0, S => { S.setTime('night'); S.view('chase'); }],
  ['777 cockpit in the air', 0, S => { S.setTime('morning'); S.start('far'); S.view('captain'); }],
  ['777 in the air', 0, S => { S.view('chase'); }],
  ['777 in a storm', 0, S => { S.weather.set('storm', true); }],
  ['777 cockpit in a storm', 0, S => { S.view('captain'); }],
  ['Cessna low over the land', 'c172', S => { S.weather.set('fair', true); S.setTime('evening'); S.start('far'); S.s.p[1] = S.env.height(S.s.p[0], S.s.p[2]) + 70; S.view('chase'); }],
  ['Cessna cockpit in rain', 0, S => { S.setTime('morning'); S.weather.set('rain', true); S.view('captain'); }],
  ['F-22 with the burner lit', 'f22', S => { S.weather.set('fair', true); S.setTime('noon'); S.start('far'); S.inp.throttle = 1; S.view('chase'); }],
  ['F-22 on the runway', 0, S => { S.start(false); S.setTime('evening'); }],
];
const small = (c, src) => { c.width = W; c.height = Math.round(W * src.height / src.width); const g = c.getContext('2d', { willReadFrequently: true }); g.drawImage(src, 0, 0, c.width, c.height); return g; };
async function take(S, gl) {
  const c = document.createElement('canvas'), src = S.gfx.renderer.domElement; let g;
  for (let i = 0; i < 14; i++) { S.tick(2, 1 / 60); S.draw(1 / 30); }
  if (gl.isGPU) { const im = new Image(); im.src = await gl.grab('image/jpeg', 0.95); await im.decode(); g = small(c, im); } else { S.draw(1 / 30); g = small(c, src); }
  return { jpg: c.toDataURL('image/jpeg', 0.8), px: g.getImageData(0, 0, c.width, c.height).data, w: c.width, h: c.height };
}
// two seconds of real flying: how many pictures, and the longest wait for one
const real = async (S, sec = 3) => { S.manual = false; const L = []; let t0 = 0; await new Promise(done => { const f = t => { if (!t0) t0 = t; L.push(t); if (t - t0 > sec * 1000) done(); else requestAnimationFrame(f); }; requestAnimationFrame(f); }); S.manual = true; return L; };
const differ = (a, b) => { const B = 16, nx = Math.floor(a.w / B), ny = Math.floor(a.h / B); let sum = 0, bad = 0, worst = 0; for (let y = 0; y < ny; y++) for (let x = 0; x < nx; x++) { let d = 0; for (let j = 0; j < B; j++) for (let i = 0; i < B; i++) { const k = ((y * B + j) * a.w + x * B + i) * 4; d += Math.abs(a.px[k] - b.px[k]) + Math.abs(a.px[k + 1] - b.px[k + 1]) + Math.abs(a.px[k + 2] - b.px[k + 2]); } d /= B * B * 3; sum += d; worst = Math.max(worst, d); if (d > 14) bad++; } return { mean: sum / (nx * ny), bad: bad / (nx * ny), worst }; };

export async function check({ S, store, say, engine, frames }) {
  const round = store.get('check', ''), gl = S.gfx.renderer.getContext(); if (!round) return; if ((round === '2') !== !!engine) { store.set('check', ''); store.set('engine', store.get('check-was', '')); if (round === '2') say('The new engine did not start, so there is nothing to compare'); return; }
  const box = document.createElement('div'); box.style.cssText = 'position:fixed;left:50%;top:14px;transform:translateX(-50%);z-index:99;background:#0b1a24;color:#fff;font:600 16px system-ui;padding:10px 18px;border-radius:12px;max-width:80vw;text-align:center'; document.body.append(box);
  const out = [], was = S.manual; S.manual = true; try { S.menu.hide(); } catch (e) { /* not open */ } let errs = 0; const id = S.plane().id;
  // chance picks the gate, the clouds and the birds: for both rounds it has to pick the same ones. And the plane starts from the very same spot
  const luck = Math.random, dice = n => { let z = n; Math.random = () => { z = (z + 0x6D2B79F5) | 0; let t = Math.imul(z ^ (z >>> 15), 1 | z); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; }; }, first = round === '2' ? await kv('check').catch(() => 0) : 0;
  // the same picture quality for both, the full one, and no tuning in between. The new engine first builds all it needs: that is not a part of flying
  const lev = Object.keys(S.gfx.LEVELS).find(k => S.gfx.LEVELS[k] === S.gfx.level), had = [...S.gfx.given]; S.test(true); let built = 0;
  try {
    S.gfx.setLevel(lev, []); if (gl.isGPU) { const t = performance.now(); await S.build(['b77w', 'c172', 'f22'], (a, n) => { box.textContent = `New engine: building the graphics, ${a} of ${n}. Leave the screen on`; }); built = (performance.now() - t) / 1000; }
    for (const [i, [name, plane, set]] of VIEWS.entries()) {
      box.textContent = `${round === '1' ? 'Old engine' : 'New engine'}: ${name} (${i + 1} of ${VIEWS.length}). Leave the screen on and do not touch it`; await wait(30);
      if (plane && S.plane().id !== plane) S.setPlane(plane); if (plane) for (let k = 0; k < 30; k++) { S.draw(1 / 60); await wait(100); }
      dice(i * 97 + 5); set(S); if (first && first.out[i] && first.out[i].at) { const q = first.out[i].at; S.s.p = [...q[0]]; S.s.v = [...q[1]]; S.s.q = [...q[2]]; S.s.w = [...q[3]]; } const at = [S.s.p, S.s.v, S.s.q, S.s.w].map(v => [...v]); S.look.yaw = 0; S.look.pitch = 0; for (let k = 0; k < 8; k++) { S.draw(1 / 60); await wait(90); } const p = await take(S, gl); const n0 = frames(), L = await real(S, 2.5), n = frames() - n0; p.fps = n / ((L[L.length - 1] - L[0]) / 1000); p.chip = gl.gms || 0; p.late = gl.isGPU ? gl.late.length : 0; { const c = performance.now(); for (let k = 0; k < 10; k++) S.draw(1 / 60); p.js = (performance.now() - c) / 10; } p.name = name; p.at = at; out.push(p);
    }
  } catch (e) { errs = String(e.message || e); }
  Math.random = luck; S.test(false); S.gfx.setLevel(lev, had);
  if (round === '1') { await kv('check', { out, errs }); store.set('check', '2'); store.set('engine', 'gpu'); store.set('engine-try', ''); location.reload(); return; }
  store.set('check', ''); store.set('engine', store.get('check-was', '')); const A = first || await kv('check'); box.remove(); await kv("check", 0);
  const rows = A.out.map((a, i) => ({ a, b: out[i], d: out[i] ? differ(a, out[i]) : null })).filter(r => r.d); rows.sort((x, y) => y.d.bad - x.d.bad || y.d.mean - x.d.mean);
  const sheet = document.createElement('div'); sheet.style.cssText = 'position:fixed;inset:0;z-index:100;background:#0b141b;color:#e8eef2;font:14px/1.35 system-ui;overflow:auto;padding:12px 16px'; const avg = k => rows.reduce((s, r) => s + r[k].fps, 0) / Math.max(1, rows.length), E = gl, info = E.info || {};
  const T = (t, css = '') => { const e = document.createElement('div'); e.textContent = t; e.style.cssText = css; sheet.append(e); return e; };
  T(rows.every(r => r.d.bad < 0.01) ? 'Both engines draw the same picture' : 'The two engines differ here', 'font-weight:700;font-size:20px'); T(`Old engine ${avg('a').toFixed(0)} pictures a second, new engine ${avg('b').toFixed(0)}. ${innerWidth} x ${innerHeight} at ${devicePixelRatio}. Building: ${built.toFixed(0)} s, ${E.builder.report()}. Built late: ${E.late.length}. Store: ${E.known.length} known, ${E.cold || 0} refused${E.coldWhy ? ' (' + E.coldWhy.slice(0, 120) + ')' : ''}. ${info.vendor || ''} ${info.architecture || ''} ${navigator.userAgent.replace(/.*(CPU OS|Version|Chrome)\/?/, '$1 ').slice(0, 60)}`);
  T('Take a picture of this page and send it to Claude. Tap here to go back to the game', 'margin:8px 0;padding:10px;background:#17425e;border-radius:10px;font-weight:600;cursor:pointer').onclick = () => location.reload();
  for (const m of [A.errs, errs, ...E.errs.slice(0, 5)].filter(Boolean)) T(m.slice(0, 220), 'color:#ffb0a0');
  const grid = document.createElement('div'); grid.style.cssText = 'display:grid;grid-template-columns:repeat(auto-fill,minmax(420px,1fr));gap:10px'; sheet.append(grid);
  for (const r of rows) { const e = document.createElement('div'); e.innerHTML = `<div style="margin:2px 0">${r.a.name}: ${(r.d.bad * 100).toFixed(1)}% differs, ${r.d.mean.toFixed(1)} on average. ${r.a.fps.toFixed(r.a.fps < 10 ? 1 : 0)} / ${r.b.fps.toFixed(r.b.fps < 10 ? 1 : 0)} a second. One picture: ${(r.a.js || 0).toFixed(0)} / ${r.b.js.toFixed(0)} ms to prepare, ${r.b.chip.toFixed(0)} ms on the chip</div><div style="display:flex;gap:4px"></div>`; for (const q of [r.a, r.b]) { const im = new Image(); im.src = q.jpg; im.style.cssText = 'width:50%'; e.lastChild.append(im); } grid.append(e); }
  document.body.append(sheet); if (S.plane().id !== id) S.setPlane(id); S.manual = was; window.__checked = rows.map(r => [r.a.name, +(r.d.bad * 100).toFixed(1), +r.d.mean.toFixed(2), Math.round(r.a.fps), Math.round(r.b.fps)]);
}

// Gets shaders and pipelines ready before they are needed, without ever costing a picture in flight.
// Some browsers build a pipeline on the very line that draws the picture: "in the background" then means that the game stands still for each one.
// So this is found out on the device itself. how: 'free' builds do not hold up the drawing. 'help' they do, but helpers can take the weight. 'hold' they do, and nothing is built while somebody flies.
const wait = ms => new Promise(r => setTimeout(r, ms)), mid = a => (a.length ? [...a].sort((x, y) => x - y)[a.length >> 1] : 0);
// helpers bring a graphics device each: on a tablet that is short of memory they can do more harm than good, so they are only used when asked for
const HELP = /[?&]helpers\b/.test(globalThis.location ? location.search : '');
const KEY = 'fs-gpu-build2', who = () => (navigator.userAgent.match(/OS [\d_]+|Version\/[\d.]+|Chrome\/\d+/g) || []).join(' ');
export function makeBuilder(gl) {
  const cache = gl.opt.cache, has = s => gl.ready.has(s), B = { how: '', plain: 0, held: 0, helped: 0, n: 0, ms: 0, said: '', queue: [], active: 0, last: -1e9, resting: () => false }; let crew = [], on = false;
  try { const o = JSON.parse(localStorage.getItem(KEY) || '{}'); if (o.who === who() && (o.how === 'help' || o.how === 'hold')) Object.assign(B, { how: o.how, plain: o.plain, held: o.held, helped: o.helped }); } catch { /* found out again */ }
  const settle = how => { B.how = how; try { localStorage.setItem(KEY, JSON.stringify({ who: who(), how, plain: Math.round(B.plain), held: Math.round(B.held), helped: Math.round(B.helped) })); } catch { /* private mode */ } };
  // one pipeline on the engine's own line: how long it took, and how long that line was held up
  async function one(s) {
    if (has(s)) return null; let R; const t = performance.now(); B.active++;
    try {
      R = JSON.parse(s); if (!cache.has(R.v) || !cache.has(R.f)) return null; gl.dev.pushErrorScope('validation'); const p0 = gl.cook(R, true), no = gl.dev.popErrorScope(), ping = gl.q.onSubmittedWorkDone().then(() => performance.now() - t, () => 0);
      const P = await p0, ms = performance.now() - t, held = await ping; if (await no) throw Error('shader'); if (!has(s)) gl.ready.set(s, P); B.n++; B.ms += ms; return { ms, held };
    } catch (e) { if (gl.fell(e)) return null; gl.cold = (gl.cold || 0) + 1; gl.coldWhy = (R && R.n || '?') + ': ' + (e.message || e); if (R) for (const k of [R.v, R.f]) { cache.delete(k); gl.mods.delete(k); } return null; } finally { B.active--; B.last = performance.now(); }
  }
  // ---- helpers
  const hire = n => Promise.all(Array.from({ length: n }, () => new Promise(done => {
    let w; const t = setTimeout(() => { if (w) w.terminate(); done(null); }, 5000); try { w = new Worker(new URL('./helper.js', import.meta.url), { type: 'module' }); } catch (e) { clearTimeout(t); B.said = String(e.message || e); done(null); return; }
    const H = { w, jobs: new Map(), k: 0, build(s) { const R = JSON.parse(s); if (!cache.has(R.v) || !cache.has(R.f)) return Promise.resolve(false); return new Promise(ok => { const n = ++H.k, q = setTimeout(() => { H.jobs.delete(n); ok(false); }, 8000); H.jobs.set(n, v => { clearTimeout(q); ok(v); }); w.postMessage({ n, r: s, v: cache.get(R.v), f: cache.get(R.f) }); }); } };
    w.onerror = e => { clearTimeout(t); B.said = e.message || 'helper'; w.terminate(); done(null); };
    w.onmessage = e => { const m = e.data; if (m.up) { clearTimeout(t); done(H); } else if (m.down) { clearTimeout(t); B.said = m.down; w.terminate(); done(null); } else { const f = H.jobs.get(m.n); H.jobs.delete(m.n); if (f) f(m.ok); } };
    w.postMessage({ start: true, cfmt: gl.cfmt, feats: gl.asked.feats, want: gl.asked.want });
  }))).then(L => L.filter(Boolean));
  const goHome = () => { for (const h of crew) h.w.terminate(); crew = []; };
  const staff = async () => { if (!HELP) return 0; if (!crew.length) crew = await hire((navigator.hardwareConcurrency || 4) > 3 ? 3 : 2); return crew.length; };
  // finds out how this device behaves, with pipelines that are needed anyway. Nothing is drawn meanwhile
  async function find(list) {
    // the long shaders come first: they show it best. And the shortest hold counts, because while the game loads other work gets in the way, which can only make a hold look longer
    const size = s => { const R = JSON.parse(s); return (cache.get(R.f) || '').length + (cache.get(R.v) || '').length; }, low = a => (a.length ? Math.min(...a) : 1e9); { const z = new Map(list.map(s => [s, size(s)])); list.sort((x, y) => z.get(y) - z.get(x)); }
    const a = []; for (let i = 0; i < 5 && list.length; i++) { const r = await one(list.shift()); if (r) a.push(r); } B.plain = mid(a.map(r => r.ms)); B.held = low(a.map(r => r.held)); if (B.held < 10 || B.held < B.plain * 0.3) { settle('free'); return; }
    if (await staff()) { const b = await Promise.all(crew.map(async h => { const out = []; for (let i = 0; i < 2 && list.length; i++) { const s = list.shift(); await h.build(s); const r = await one(s); if (r) out.push(r.held); } return out; })); B.helped = low(b.flat()); if (B.helped < Math.max(8, B.held * 0.3)) { settle('help'); return; } }
    goHome(); settle('hold');
  }
  // all of these, as fast as the device can. Nothing should be drawn meanwhile
  B.need = async (list, step) => {
    const L = list.filter(s => !has(s)), n = L.length; if (!n) return 0; await gl.idle(); /* building and drawing get in each other's way, and Safari only gives a batch 3 seconds */ const left = () => { let k = 0; for (const s of list) if (!has(s)) k++; return k; }, say = () => { if (step) step(n - left(), n); };
    if (!B.how && L.length > 10) { await find(L); say(); } if (B.how === 'help' && !(await staff())) B.how = 'hold';
    const run = async h => { while (L.length && !gl.lost) { const s = L.shift(); if (h) await h.build(s); await one(s); say(); } };
    await Promise.all(B.how === 'help' ? crew.flatMap(h => [run(h), run(h)]) : Array.from({ length: B.how === 'hold' ? 2 : 6 }, () => run(null))); return n;
  };
  // the rest, one after the other. On a device where building costs pictures only while nobody flies
  B.later = list => { B.queue = list.filter(s => !has(s)); if (!on) { on = true; idle().finally(() => { on = false; }); } };
  async function idle() {
    let slow = 0, loud = false;      // loud: it does cost pictures after all
    while (B.queue.length && !gl.lost) {
      const quiet = !loud && ((B.how === 'free' && B.held < 12) || (B.how === 'help' && B.helped < 12)); if (B.active || !B.how || (!quiet && !B.resting())) { await wait(300); continue; } const s = B.queue.shift(); if (has(s)) continue;
      if (B.how === 'help' && await staff()) await crew[0].build(s); const r = await one(s); if (r && quiet && r.held > 70 && !B.resting() && ++slow > 2) loud = true; await wait(quiet ? 80 : 260);
    }
    goHome();
  }
  // has nothing been built just now, so that the speed of the game says something about the device?
  B.steady = now => !B.active && now - B.last > 700;
  B.report = () => `${B.how || '?'}: ${B.n} built, ${(B.ms / Math.max(1, B.n)).toFixed(0)} ms each, line held ${B.held.toFixed(0)} ms, with helpers ${B.helped.toFixed(0)} ms${B.said ? ' (' + B.said.slice(0, 80) + ')' : ''}`;
  return B;
}

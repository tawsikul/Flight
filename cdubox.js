// The big copy of the flight computer on your own glass: same pages, same keys as the one between the seats.
const KEYS = [...'ABCDEFG', '1', '2', ...'HIJKLMN', '3', '4', ...'OPQRSTU', '5', '6', ...'VWXYZ/', ' ', '7', '8', '.', '-', 'DEL', 'CLR', '', '', 'EXEC', '9', '0'];
const PGS = [['INIT', 'INIT'], ['RTE', 'RTE'], ['DEP', 'DEP ARR'], ['LEGS', 'LEGS'], ['PROG', 'PROG'], ['VNAV', 'VNAV'], ['RAD', 'NAV RAD'], ['ALTN', 'ALTN'], ['MENU', 'MENU'], ['PREV', 'PREV'], ['NEXT', 'NEXT'], ['HIDE', 'CLOSE']];
const el = (t, x, c) => { const e = document.createElement(t); if (x) e.textContent = x; if (c) e.className = c; return e; };
export function makeCduBox({ box, cdu, click }) {
  let on = false, seen = -1, last = 0; const sc = el('div', '', 'sc'), cv = el('canvas'), g = cv.getContext('2d'), side = q => { const d = el('div', '', 'ls'); for (let i = 1; i <= 6; i++) { const b = el('button', q === 'L' ? '\u2212' : '\u2212'); b.setAttribute('aria-label', (q === 'L' ? 'Left' : 'Right') + ' line ' + i); tap(b, q + i); d.append(b); } return d; };
  function tap(b, k) { b.onpointerdown = e => { e.preventDefault(); click(); if (k === 'HIDE') toggle(false); else { cdu.key(k); draw(true); } }; b.onkeydown = e => { if (e.key === 'Enter') { cdu.key(k); draw(true); } }; }
  sc.append(side('L'), cv, side('R')); const pg = el('div', '', 'pg'), ky = el('div', '', 'ky'); let ex = null;
  for (const [k, t] of PGS) { const b = el('button', t); tap(b, k); pg.append(b); } for (const k of KEYS) { if (!k) continue; const b = el('button', k === ' ' ? 'SP' : k); if (k === 'EXEC') { b.className = 'ex'; b.style.gridColumn = 'span 3'; ex = b; } if (k === 'DEL' || k === 'CLR') b.style.fontSize = '13px'; tap(b, k === '-' ? '+-' : k); ky.append(b); } box.append(sc, pg, ky);
  // a tap on a line of the picture works like the key beside it
  cv.onpointerdown = e => { e.preventDefault(); const r = cv.getBoundingClientRect(), y = (e.clientY - r.top) / r.height * 14.4, i = Math.round((y - 2.2) / 2 + 0.5); if (i < 1 || i > 6) return; click(); cdu.key((e.clientX - r.left < r.width / 2 ? 'L' : 'R') + i); draw(true); };
  function draw(now) { if (!on) return; const t = performance.now(); if (!now && t - last < (seen === cdu.version ? 500 : 60)) return; last = t; seen = cdu.version; const R = Math.min(2, devicePixelRatio || 1), w = Math.round(cv.clientWidth * R), h = Math.round(w * 0.73); if (!w) return; if (cv.width !== w || cv.height !== h) { cv.width = w; cv.height = h; } cdu.draw(g, w, h); ex.classList.toggle('on', cdu.pending); }
  function toggle(v = !on) { on = v; box.classList.toggle('on', on); if (on) draw(true); }
  // a real keyboard types into it while it is open
  addEventListener('keydown', e => { if (!on || e.metaKey || e.ctrlKey || e.altKey || /INPUT|TEXTAREA/.test(e.target.tagName || '')) return; const k = e.key.length === 1 && /[a-z0-9./ ]/i.test(e.key) ? e.key.toUpperCase() : { Backspace: 'CLR', Enter: 'EXEC', Delete: 'DEL', Escape: 'HIDE', '-': '+-' }[e.key]; if (!k) return; e.stopImmediatePropagation(); e.preventDefault(); if (k === 'HIDE') toggle(false); else { cdu.key(k); draw(true); } }, true);
  return { draw, toggle, get on() { return on; } };
}

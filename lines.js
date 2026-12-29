// The radio in your own voice. For whoever works in the tower: real words to say, made up for the plane you talk to and for what it is doing right now.
// Numbers are written out the way controllers speak them, so you only have to read.
import { SIGNS } from './radio.js';
const ONE = ['zero', 'one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight', 'niner'], spell = (n, w = 1) => String(Math.round(n)).padStart(w, '0').split('').map(c => ONE[+c]).join(' ');
export const sayRunway = n => { const m = /^(\d+)([LRC]?)/.exec(n || ''); return m ? 'runway ' + spell(+m[1], 2) + ({ L: ' left', R: ' right', C: ' centre' }[m[2]] || '') : 'the runway'; };
export const sayWind = ([v, , from]) => (v * 1.944 < 3 ? 'wind calm' : `wind ${spell((Math.round(from / 10) * 10 + 359) % 360 + 1, 3)} degrees, ${spell(v * 1.944)} knots`);
export const sign = d => (SIGNS[d.plane] || 'Traffic').replace(/\d+/g, n => spell(+n));
// what the pilot asked for last -> which line answers it
const ASKED = [['rpush', 'push', 'push back'], ['rtaxi', 'taxi', 'taxi'], ['rwash', 'wash', 'the wash bay'], ['ready', 'to', 'take-off'], ['inb', 'cont', 'landing'], ['final', 'land', 'landing, on final'], ['rlow', 'low', 'a low pass'], ['rwind', 'wind', 'the wind'], ['radio', 'read', 'a radio check'], ['mayday', 'may', 'help: mayday'], ['goa', 'gack', 'going around'], ['vac', 'vac', 'the way to the stand']];
export const askedFor = keys => { const k = ' ' + (keys || '') + ' ', q = ASKED.find(a => k.includes(' ' + a[0] + ' ')); return q ? { key: q[1], what: q[2] } : null; };
// d: the friend. st: 'stand' | 'wait' | 'taxi' | 'runway' | 'roll' | 'climb' | 'near' | 'final' | 'away'. x: { out, in: names of runways, wind, busy, height in feet, speed in knots }
export function linesFor(d, st, x) {
  const c = sign(d), W = sayWind(x.wind), O = sayRunway(x.out), I = sayRunway(x.in), hour = x.hour < 12 ? 'good morning' : x.hour < 18 ? 'good afternoon' : 'good evening';
  const L = {
    push: `${c}, ${hour}. Push back and start approved. Advise when ready to taxi.`, taxi: `${c}, taxi to holding point ${O}. Follow the green line.`, hold: `${c}, hold position.`, lineup: `${c}, ${O}, line up and wait.`, to: `${c}, ${W}. ${O[0].toUpperCase() + O.slice(1)}, cleared for take-off.`,
    abort: `${c}, stop immediately. I say again, stop immediately.`, bye: `${c}, airborne. Contact departure. Have a good flight.`, radar: `${c}, radar contact. Climb as you like. Report when you come back.`, cont: `${c}, continue approach, ${I}. ${W[0].toUpperCase() + W.slice(1)}. Report on final.`, gear: `${c}, check wheels down.`, land: `${c}, ${W}. ${I[0].toUpperCase() + I.slice(1)}, cleared to land.`, around: `${c}, go around. I say again, go around. Traffic on the runway.`, low: `${c}, low pass approved, ${I}. ${W[0].toUpperCase() + W.slice(1)}. Not below two hundred feet.`,
    vac: `${c}, welcome. Leave the runway at the next exit and taxi to your stand.`, wash: `${c}, roger. Taxi to the wash bay, behind the hangars.`, wind: `${c}, ${W}.`, read: `${c}, reading you five by five.`, may: `${c}, roger your mayday. The runway is yours. Fire trucks are standing by.`, gack: `${c}, roger. Climb straight ahead, and report on final again.`, again: `${c}, say again.`, wait: `${c}, stand by.`, orbit: `${c}, make one orbit to the left. Number two for landing.`, slow: `${c}, reduce speed.`,
  };
  const FIT = { stand: ['push', 'taxi', 'wash', 'wind'], wait: x.busy ? ['hold', 'lineup', 'to', 'taxi'] : ['to', 'lineup', 'taxi', 'hold'], taxi: ['hold', 'lineup', 'to', 'wind'], runway: x.busy2 ? ['hold', 'to', 'abort'] : ['to', 'hold', 'abort'], roll: x.landed ? ['vac', 'abort'] : ['abort', 'bye'], climb: ['bye', 'radar', 'low'], near: ['cont', 'low', 'orbit', 'slow'], final: x.busy ? ['around', 'cont', 'gear'] : ['land', 'gear', 'cont', 'around'], away: ['radar', 'read', 'wind'] }[st] || ['read'];
  const ask = x.asked && x.asked.key, keys = [...new Set([...(ask ? [ask] : []), ...FIT, 'again', 'wait'])]; return keys.slice(0, 6).map(k => ({ k, t: L[k] })).filter(q => q.t);
}
// which ready-made clip says the same thing
export const CLIP = { push: 'push', taxi: 'taxi', lineup: 'lineup', to: 'to', hold: 'hold', cont: 'cont', land: 'land', around: 'gor', gear: 'chk', vac: 'vac', abort: 'stop', low: 'low', read: 'read', bye: 'bye' };

// ---------- the box on the screen ----------
// x: { friends(), state(d) -> [st, info], called(d), clip(d, key), typing() } . rows: said ones get a tick
export function makeLines({ box, x }) {
  let who = 0, key = '', on = true; const said = new Map(), el = (t, c, s) => { const e = document.createElement(t); if (c) e.className = c; if (s) e.textContent = s; return e; };
  function draw() {
    const L = x.friends(); if (!on || !L.length) { const k = on ? 'none' : 'off'; if (key !== k) { key = k; box.textContent = ''; if (on) box.append(el('b', '', 'Tower'), el('p', '', 'Nobody is on the radio yet. Send a friend your link from the Friends button.')); } return on; }
    let d = L.find(q => q.r === who); const call = L.find(q => q.tx && q.tx[2] && askedFor(q.tx[2]) && q.tx[0] !== (said.get(q.r) || {}).heard); if (call && (!d || call !== d) && !(d && x.state(d)[0] === 'final')) d = call; if (!d) d = L[0]; who = d.r; const S = said.get(d.r) || { L: new Set(), st: '', heard: -1, asked: null }; said.set(d.r, S); if (d.tx && d.tx[0] !== S.heard) { S.heard = d.tx[0]; const a = askedFor(d.tx[2]); if (a) { S.asked = a; S.L.clear(); } }
    const [st, info] = x.state(d); if (st !== S.st) { if (S.st) S.asked = null; S.st = st; S.L.clear(); } const rows = linesFor(d, st, { ...info, asked: S.asked }), now = JSON.stringify([L.length, d.r, info.now, S.asked && S.asked.what, rows, [...S.L]]); if (now === key) return true; key = now; box.textContent = '';
    const head = el('div', 'hd'), nm = el('button', 'nm', x.called(d) + (L.length > 1 ? '  \u25be' : '')); nm.onclick = () => { const i = L.findIndex(q => q.r === who); who = L[(i + 1) % L.length].r; key = ''; draw(); }; head.append(nm, el('small', '', info.now)); box.append(head); if (S.asked && !S.L.has(S.asked.key)) box.append(el('p', 'ask', 'Asked for ' + S.asked.what)); let next = true;
    for (const q of rows) { const r = el('div', 'ln' + (S.L.has(q.k) ? ' ok' : next ? ' next' : '')), b = el('button', 'tx', q.t); if (!S.L.has(q.k)) next = false; b.onclick = () => { S.L.has(q.k) ? S.L.delete(q.k) : S.L.add(q.k); key = ''; draw(); }; r.append(b); if (CLIP[q.k]) { const v = el('button', 'vo', 'Say it'); v.setAttribute('aria-label', 'Let the recorded voice say it'); v.onclick = () => { x.clip(d, CLIP[q.k]); S.L.add(q.k); key = ''; draw(); }; r.append(v); } box.append(r); }
    box.append(el('p', 'tip', 'Hold Talk and read a line out loud. Tap it when you have said it.')); return true;
  }
  return { draw, get on() { return on; }, set on(v) { on = v; key = ''; }, get who() { return who; } };
}

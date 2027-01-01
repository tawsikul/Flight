// The words of radio messages, and the clips for runways and winds, from the browser game's own code: to compare with Godot's.
import { makeRadio, runway, windOf } from '/home/claude/flightsim/radio.js';
const R = makeRadio({ audio: {}, show() {} }), out = [];
const K = ['ground cs-b77w rpush', 'cs-b77w gm push face', 'xpush ce-b77w', 'cs-c172 taxi rw d3 e6 green wind d2 d4 d0 deg d1 e2 knots', 'xtaxi rw d3 e6 xgreen ce-c172', 'tower cs-f22 ready rw d1 e8', 'cs-f22 calm rw d1 e8 to', 'xto rw d1 e8 ce-f22', 'cs-a388 holdr', 'cs-sr71 up gate2', 'thanks', 'approach cs-conc inb', 'cs-conc ga in rw d0 d6 left wind d3 d6 d0 deg d0 e8 knots cont', 'rw d0 d6 left xcont ce-conc', 'tower cs-a225 final rw d2 e4', 'cs-a225 wind d0 d9 d0 deg d2 e5 knots rw d2 e4 land', 'xland rw d2 e4 ce-a225', 'cs-mig29 gor', 'xgo ce-mig29', 'cs-su35 gack', 'cs-b789 vac green', 'cs-f35 low calm', 'cs-f16 read', 'mayday cs-b2 emerg', 'cs-b2 may rw d3 e6 fire', 'cs-a359 lineup rw d1 d8 centre', 'cs-c172 air', 'cs-c172 vac', 'cs-b77w stop', 'cs-b77w chk', 'cs-c172 wash', 'cs-b77w ge push face'];
for (const v of ['twr', 'gnd', 'pil', 'pal']) for (const k of K) out.push(v + ' | ' + k + ' | ' + R.words(k, v));
for (const n of ['36', '18', '06', '24', '09L', '27R', '14C', '', '5']) out.push('rw ' + n + ' | ' + runway(n) + ' | ' + runway(n, false));
for (const w of [[0, 0, 0], [1.2, 0, 90], [3, 0, 4], [6.4, 0, 247], [12, 0, 355], [8, 0, 360], [20.6, 0, 123]]) out.push('wind ' + w.join(',') + ' | ' + windOf(w));
console.log(out.join('\n'));

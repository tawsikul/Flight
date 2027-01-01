import { burn } from '/home/claude/flightsim/wing.js';
import { PLANES } from '/home/claude/flightsim/planes.js';
const out = [];
for (const id of ['c172', 'b77w', 'f22', 'conc', 'sr71', 'a225']) for (const q of [[0, 0, 0.3], [3000, 0.5, 0.7], [11000, 0.85, 0.9], [15000, 1.6, 1.0]]) out.push(`${id} ${q[0]} ${q[1].toFixed(2)} ${q[2].toFixed(2)} ${burn(PLANES[id], { p: [0, q[0], 0], mach: q[1], thr: q[2], run: 1 }).toFixed(5)}`);
console.log(out.join('\n'));

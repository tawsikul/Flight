// the true stories about each plane, out of the browser game's facts.js, for the Godot game
import fs from 'node:fs';
const src = fs.readFileSync('/home/claude/flightsim/facts.js', 'utf8'), a = src.indexOf('export const FACTS'), b = src.indexOf('export function makeFacts');
const m = await import('data:text/javascript,' + encodeURIComponent(src.slice(a, b)));
fs.writeFileSync(process.argv[2], JSON.stringify({ facts: m.FACTS, best: m.BEST })); console.log(Object.keys(m.FACTS).length, 'planes', Object.values(m.FACTS).reduce((n, l) => n + l.length, 0), 'stories');

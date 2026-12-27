// Joins the live relay as two players and checks that a message gets across: node relay/check.mjs
const url = (process.argv[2] || 'wss://flight-relay.tawsikul.workers.dev') + '/room/flightsim-' + [...crypto.getRandomValues(new Uint8Array(12))].map(x => x.toString(16).padStart(2, '0')).join('');
const { default: WebSocket } = await import('ws'), join = origin => new Promise((ok, no) => { const w = new WebSocket(url, { headers: { Origin: origin } }); w.on('open', () => ok(w)); w.on('unexpected-response', (q, r) => no(new Error('answer ' + r.statusCode))); w.on('error', no); });
const a = await join('https://tawsikul.github.io'), b = await join('https://tawsikul.github.io'), times = [];
for (let i = 0; i < 40; i++) { const t = performance.now(); await new Promise((ok, no) => { const stop = setTimeout(() => no(new Error('no message')), 5000); b.once('message', () => { clearTimeout(stop); ok(); }); a.send(Buffer.from('hello ' + i)); }); times.push(performance.now() - t); }
times.sort((x, y) => x - y); console.log('RELAY OK, middle time', times[20].toFixed(0), 'ms, slowest', times[39].toFixed(0), 'ms');
await join('https://example.com').then(() => { throw new Error('a stranger got in'); }, e => console.log('stranger refused:', e.message)); a.close(); b.close(); process.exit(0);

// The radio: ready-made calls, spoken by recorded voices joined word by word, with the sound of a real aircraft radio.
// The tower answers by itself. When a friend works in the tower, they answer instead, with ready calls or with their own voice.
import { squeeze, open } from './adpcm.js';
const clamp = (x, a, b) => (x < a ? a : x > b ? b : x), pad = (n, w) => String(Math.round(n)).padStart(w, '0');
export const SIGNS = { c172: 'Foxtrot Lima Yankee', b77w: 'Skyliner 21 heavy', a388: 'Skyliner 8 super', a359: 'Skyliner 35 heavy', f16: 'Falcon 1', f22: 'Raptor 1', f35: 'Lightning 1', b2: 'Spirit 1' };
const VOICES = ['twr', 'gnd', 'pil', 'pal'], WHO = { twr: 'Tower', gnd: 'Ground' };

export function makeRadio({ audio, show, send }) {
  let T = null, B = {}, loading = null, noise = null, end = 0, chain = null, talkBus = null; const heard = [];
  function load() { const ctx = audio.ctx; if (loading || !ctx) return loading; return (loading = Promise.all([fetch('s/radio.json').then(r => r.json()).then(j => { T = j; }), ...VOICES.map(v => fetch('s/r-' + v + '.mp3').then(r => r.arrayBuffer()).then(b => new Promise((ok, no) => ctx.decodeAudioData(b, ok, no))).then(b => { B[v] = b; }))]).catch(() => { loading = null; })); }
  // two voices that are only fetched when you fly in formation or go to a tanker
  const extra = new Set(); function more(list) { const ctx = audio.ctx; load(); if (!ctx) return; for (const v of list) { if (extra.has(v)) continue; extra.add(v); fetch('s/r-' + v + '.mp3').then(r => r.arrayBuffer()).then(b => new Promise((ok, no) => ctx.decodeAudioData(b, ok, no))).then(b => { B[v] = b; }).catch(() => extra.delete(v)); } }
  // a narrow, slightly rough sound, the way a voice comes out of a headset
  function wires() {
    const c = audio.ctx, i = c.createGain(), h = c.createBiquadFilter(), l = c.createBiquadFilter(), w = c.createWaveShaper(), g = c.createGain(), q = new Float32Array(257); for (let k = 0; k < 257; k++) { const x = k / 128 - 1; q[k] = Math.tanh(x * 2.6) / Math.tanh(2.6); } h.type = 'highpass'; h.frequency.value = 420; l.type = 'lowpass'; l.frequency.value = 2900; l.Q.value = 1.1; w.curve = q; i.gain.value = 1.5; g.gain.value = 0.5; i.connect(h); h.connect(l); l.connect(w); w.connect(g); g.connect(audio.bus); return i;
  }
  function hiss() { const c = audio.ctx, n = c.sampleRate * 2, b = c.createBuffer(1, n, c.sampleRate), d = b.getChannelData(0); for (let i = 0; i < n; i++) d[i] = Math.random() * 2 - 1; return b; }
  const burst = (t0, dur, vol) => { const c = audio.ctx, s = c.createBufferSource(), g = c.createGain(); noise = noise || hiss(); s.buffer = noise; s.loop = true; g.gain.setValueAtTime(vol, t0); g.gain.setValueAtTime(vol, t0 + dur - 0.02); g.gain.linearRampToValueAtTime(0, t0 + dur); s.connect(g); g.connect(chain); s.start(t0, Math.random()); s.stop(t0 + dur); };
  const words = (keys, voice) => { let o = '', dig = ''; const flush = () => { if (dig) { o += ' ' + dig; dig = ''; } }; for (const k of keys.split(' ')) { if (/^[de]\d$/.test(k)) { dig += k[1]; continue; } if (dig && /^(left|right|centre)$/.test(k)) { dig += k[0].toUpperCase(); if (k === 'centre') dig = dig.slice(0, -1) + 'C'; continue; } flush(); const t = /^c[se]-/.test(k) ? (SIGNS[k.slice(3)] || '') + (k[1] === 's' ? ',' : '.') : ((VTEXT[voice] && VTEXT[voice][k]) || (voice[0] === 'p' && PTEXT[k]) || TEXT[k] || ''); o += ' ' + t; } flush(); return o.trim().replace(/ ([,.])/g, '$1').replace(/(\d[LRC]?) (?=[A-Z])/g, '$1. ').replace(/(runway \d+[LRC]?) (?=[a-z])/gi, '$1, ').replace(/(Skyliner|Falcon|Raptor|Lightning) (\d+)\. /g, '$1 $2 ').replace(/(\d[LRC]?\.) (Skyliner|Falcon|Raptor|Lightning|Foxtrot)/g, (m, a, b) => a.slice(0, -1) + ', ' + b).replace(/(^|\. )([a-z])/g, (m, a, b) => a + b.toUpperCase()).replace(/(\d)$/, '$1.'); };
  // one message. voice: whose voice, keys: the clips. who: what to show in front of it. Gives how long it lasts
  function play(voice, keys, who) {
    show((who ? who + ': ' : '') + words(keys, voice)); heard.push([voice, keys]); if (heard.length > 60) heard.shift(); const c = audio.ctx; if (!c || !T || !B[voice] || c.state !== 'running') { if (VTEXT[voice]) more([voice]); else load(); return 2.4; } if (!chain) chain = wires();
    let t = Math.max(c.currentTime + 0.05, end + 0.35); const t0 = t; t += 0.09; for (const k of keys.split(' ')) { const q = T[voice][k]; if (!q) continue; const s = c.createBufferSource(); s.buffer = B[voice]; s.connect(chain); s.start(t, q[0], q[1]); t += q[1] - (/^d\d$/.test(k) ? 0.07 : 0.015); } burst(t0, t - t0 + 0.05, 0.022); burst(t + 0.05, 0.085, 0.16); end = t + 0.14; return end - c.currentTime;
  }
  // ---- a typed message, read out loud ----
  // The words go to our relay, which gives them back spoken; every device then puts the radio on top. Without that voice, or for words in another alphabet, the device's own voice reads.
  async function speak(text, v, who, url) {
    show((who ? who + ': ' : '') + text, Math.max(6, text.length / 11)); heard.push(['say', text]); if (heard.length > 60) heard.shift(); const c = audio.ctx; if (!c || c.state !== 'running') return 0; if (!chain) chain = wires(); let b = null;
    if (url && !/[^\u0000-\u024f\u2000-\u206f]/.test(text)) try { const stop = new AbortController(), late = setTimeout(() => stop.abort(), 7000), r = await fetch(url + '/say?v=' + v, { method: 'POST', body: text, signal: stop.signal }); if (r.ok && /^audio/.test(r.headers.get('content-type') || '')) { const a = await r.arrayBuffer(); b = await new Promise((ok, no) => c.decodeAudioData(a, ok, no)); } clearTimeout(late); } catch (e) { b = null; }
    if (!b) return own(text, v); const d = b.getChannelData(0); let sum = 0, n = 0; for (let i = 0; i < d.length; i += 3) if (Math.abs(d[i]) > 0.01) { sum += d[i] * d[i]; n++; } const s = c.createBufferSource(), g = c.createGain(), t0 = Math.max(c.currentTime + 0.05, end + 0.35); g.gain.value = clamp(0.17 / Math.sqrt(sum / (n || 1) || 1), 0.4, 4); s.buffer = b; s.connect(g); g.connect(chain); s.start(t0 + 0.12); const t = t0 + 0.12 + b.duration; burst(t0, 0.05, 0.12); burst(t0 + 0.05, t - t0, 0.022); burst(t + 0.05, 0.1, 0.18); end = t + 0.16; spoken++; return end - c.currentTime;
  }
  function own(text, v) {
    const c = audio.ctx, S = globalThis.speechSynthesis; if (!S || typeof SpeechSynthesisUtterance === 'undefined') return 0; const u = new SpeechSynthesisUtterance(text), len = 0.6 + text.length / 13; let h = null; u.lang = /[\u0980-\u09ff]/.test(text) ? 'bn-BD' : /[^\u0000-\u024f\u2000-\u206f]/.test(text) ? '' : 'en-US'; u.rate = 1.08; u.pitch = v < 7 ? 0.75 + v * 0.05 : 1.1 + (v - 7) * 0.06;
    const off = () => { if (h) { try { h.stop(); } catch (e) { /* it ended */ } h = null; burst(c.currentTime + 0.02, 0.12, 0.18); } }; u.onstart = () => { noise = noise || hiss(); burst(c.currentTime + 0.01, 0.05, 0.12); const g = c.createGain(); h = c.createBufferSource(); h.buffer = noise; h.loop = true; g.gain.value = 0.02; h.connect(g); g.connect(chain); h.start(); setTimeout(off, len * 2500); }; u.onend = u.onerror = off; S.speak(u); end = Math.max(end, c.currentTime) + len; return len;
  }
  let spoken = 0;
  // ---- live voice of a friend, or mine to them ----
  const lines = new Map(); let mic = null;
  function onVoice(id, stream) { const a = document.createElement('audio'); a.srcObject = stream; a.muted = true; a.play().catch(() => {}); lines.set(id, { stream, node: null }); plug(); }
  function plug() { const c = audio.ctx; if (!c) return; if (!talkBus) talkBus = wires(); for (const l of lines.values()) if (!l.node) try { l.node = c.createMediaStreamSource(l.stream); l.node.connect(talkBus); } catch (e) { /* no sound from this one */ } }
  // My own voice. Friends with a straight line to me get it down that line; for anybody else it goes through the relay in small packets.
  // Gives 'on', 'ready' (the browser had to ask first, so press again) or '' when it cannot be done.
  let live = false, cut = null, code = { p: 0, i: 0 }, seq = 0, heldNow = null;
  async function talk(on, sky) {
    if (!on) { live = false; if (mic) mic.enabled = false; return ''; } if (!sky) { show('Your own voice works on the game\'s web page, with a friend who used your link'); return ''; } heldNow = sky; live = true;
    if (!mic) { const t0 = Date.now(); try { const st = await navigator.mediaDevices.getUserMedia({ audio: { echoCancellation: true, noiseSuppression: true, autoGainControl: true } }); mic = st.getAudioTracks()[0]; mic.enabled = false; sky.voice(mic); await tap(st); } catch (e) { live = false; mic = null; show('The microphone is not allowed. Switch it on for this page in the browser settings'); return ''; } if (!live || Date.now() - t0 > 900) { live = false; return 'ready'; } }
    sky.voice(mic); mic.enabled = live; code = { p: 0, i: 0 }; return live ? 'on' : '';
  }
  // the microphone, cut down to what a radio carries: 8,000 samples a second, a packet every 120 thousandths of a second
  async function tap(st) {
    const c = audio.ctx; if (!c) return; const src = c.createMediaStreamSource(st), l = c.createBiquadFilter(), h = c.createBiquadFilter(), quiet = c.createGain(), k = c.sampleRate / 8000, box = new Float32Array(960); let n = 0, at = 0, was = 0; l.type = 'lowpass'; l.frequency.value = 3100; h.type = 'highpass'; h.frequency.value = 200; quiet.gain.value = 0; src.connect(h); h.connect(l);
    const take = f => { if (!live || !heldNow || !heldNow.packets) { n = 0; return; } for (; at < f.length; at += k) { const i = Math.floor(at), a = i ? f[i - 1] : was; box[n++] = clamp((a + (f[i] - a) * (at - i)) * 1.6, -1, 1); if (n === 960) { n = 0; heldNow.sound(squeeze(box, code), ++seq); } } at -= f.length; was = f[f.length - 1]; };
    try { const u = URL.createObjectURL(new Blob(["registerProcessor('tap',class extends AudioWorkletProcessor{constructor(){super();this.b=new Float32Array(2048);this.n=0}process(i){const a=i[0][0];if(a)for(let k=0;k<a.length;k++){this.b[this.n++]=a[k];if(this.n===2048){this.port.postMessage(this.b.slice());this.n=0}}return true}})"], { type: 'text/javascript' })); await c.audioWorklet.addModule(u); URL.revokeObjectURL(u); cut = new AudioWorkletNode(c, 'tap'); cut.port.onmessage = e => take(e.data); }
    catch (e) { cut = c.createScriptProcessor(2048, 1, 1); cut.onaudioprocess = e => take(e.inputBuffer.getChannelData(0)); }
    l.connect(cut); cut.connect(quiet); quiet.connect(c.destination);
  }
  // a packet from a friend: played a moment later, so small delays on the way are not heard
  const next = new Map(); function onSound(id, a) {
    const c = audio.ctx; if (!c || c.state !== 'running') return; const f = open(a); if (!f) return; if (!talkBus) talkBus = wires(); const up = 3, b = c.createBuffer(1, f.length * up, 8000 * up), d = b.getChannelData(0); let p = next.has(id) ? next.get(id).last : 0; for (let i = 0; i < f.length; i++) { for (let k = 0; k < up; k++) d[i * up + k] = p + (f[i] - p) * (k + 1) / up; p = f[i]; }
    const q = next.get(id) || { t: 0, last: 0 }; if (q.t < c.currentTime + 0.02) q.t = c.currentTime + 0.22; else if (q.t > c.currentTime + 0.9) return; const s = c.createBufferSource(), g = c.createGain(); g.gain.value = 1.5; s.buffer = b; s.connect(g); g.connect(talkBus); s.start(q.t); q.t += b.duration; q.last = p; next.set(id, q); got++;
  }
  // a friend presses the button: a click and a soft hiss under the voice, and a crackle when they let go
  let got = 0; const open1 = new Map(); function keyed(id, on) {
    const c = audio.ctx; if (!c || c.state !== 'running') return; plug(); if (!chain) chain = wires(); noise = noise || hiss();
    if (on && !open1.has(id)) { burst(c.currentTime + 0.01, 0.05, 0.14); const s = c.createBufferSource(), g = c.createGain(); s.buffer = noise; s.loop = true; g.gain.value = 0.017; s.connect(g); g.connect(chain); s.start(c.currentTime + 0.05); open1.set(id, s); } else if (!on && open1.has(id)) { const late = next.has(id) ? Math.max(0, next.get(id).t - c.currentTime) : 0.12, s = open1.get(id); open1.delete(id); s.stop(c.currentTime + late + 0.05); burst(c.currentTime + late + 0.04, 0.13, 0.2); }
    audio.duck(open1.size > 0);
  }
  const mine = on => { const c = audio.ctx; if (!c || c.state !== 'running') return; if (!chain) chain = wires(); burst(c.currentTime + 0.01, on ? 0.04 : 0.09, on ? 0.09 : 0.12); };
  return { load, more, play, speak, get spoken() { return spoken; }, words, heard, talk, onVoice, onSound, keyed, mine, plug, get packets() { return got; }, get voices() { return talkBus; }, get ready() { return !!T; }, get busy() { return audio.ctx && audio.ctx.state === 'running' ? Math.max(0, end - audio.ctx.currentTime) : 0; }, stop() { if (mic) { mic.stop(); mic = null; } } };
}
// what each clip says, for the line of text
// the boom operator of the tanker, and the leader of a formation
const VTEXT = { bom: { n50: 'fifty.', n40: 'forty.', n30: 'thirty.', n20: 'twenty.', n10: 'ten.', n5: 'five.', n4: 'four.', n3: 'three.', n2: 'two.', n1: 'one.', fwd: 'forward,', back: 'back,', up: 'up,', down: 'down,', left: 'left,', right: 'right,', hi: 'Good to see you. The boom is ready.', pre: 'Stop behind the boom, and hold there.', clr: 'You are steady. Cleared to contact.', steady: 'Steady.', contact: 'Contact.', flow: 'Taking fuel. Hold it right there.', half: 'Half full.', full: 'Tanks full. Disconnect.', disc: 'Disconnect.', brk: 'Breakaway, breakaway, breakaway!', bye: 'Good flying. You are cleared to leave.', again: 'Move back, and try again.', slow: 'Too fast. Slow down.', tl: 'Tanker turning left.', tr: 'Tanker turning right.', out: 'Tanker rolling out.' },
  lea: { join: 'You are cleared to join.', rightw: 'Take the right wing.', leftw: 'Take the left wing.', trailw: 'Go line astern.', tl: 'Turning left.', tr: 'Turning right.', out: 'Rolling out.', good: 'Good position. Hold it there.', smon: 'Smoke on.', smoff: 'Smoke off.', close: 'Too close. Ease out.', far: 'You are falling behind. Close up.', bye: 'Nice flying. You are free to leave.' } };
VTEXT.com = { bo: 'Bay doors open.', bc: 'Bay doors closed.', one: 'Bomb gone.', away: 'Bombs away!', ten: 'Ten seconds.', five: 'Five seconds. Hold it steady.', now: 'Release.', hit: 'Direct hit! Nice.', near: 'Good drop. Very close.', miss: 'That one missed.', out: 'All bombs gone.', load: 'Bombs loaded. We are ready.', shut: 'The doors are still closed.', rng: 'The range is ahead of us.', left: 'Come left a little.', right: 'Come right a little.', line: 'On line.', fast: 'Too fast for the doors. Slow down.', away2: 'Turning for home.', lock: 'Locked.', rdy: 'In range. Shoot!', gone: 'Missile away.', splash: 'Target destroyed!', mist: 'It missed. Try again.', wide: 'We are too close. Flying out first, then we turn in.', next: 'Next target.', done: 'Everything is hit. Well done.', turn: 'Turning to the target.' };
const PTEXT = { air: 'airborne.', vac: 'runway vacated.', stop: 'stopping.' };
const TEXT = { left: 'left', right: 'right', centre: 'centre', rw: 'runway', wind: 'wind', deg: 'degrees,', knots: 'knots.', calm: 'wind calm.', stand: 'stand', gate: 'gate', push: 'push back and start approved.', face: 'Advise when ready to taxi.', start: 'start up approved.', taxi: 'taxi to holding point,', green: 'Follow the green line.', hold: 'hold position.', holdr: 'hold position. Traffic on the runway.', lineup: 'line up and wait,', to: 'cleared for takeoff.', land: 'cleared to land.', cont: 'continue approach. Report on final.', gor: 'go around. I say again, go around.', gack: 'roger. Climb straight ahead, and report on final again.', air: 'airborne. Contact departure. Have a good flight.', up: 'radar contact. Climb as you like.', in: 'good day. Expect', vac: 'welcome. Taxi to your stand.', low: 'low pass approved.', read: 'reading you five by five.', may: 'roger your mayday. The runway is yours. All other traffic is held.', fire: 'Fire trucks are standing by.', bye: 'good day.', gm: 'good morning.', ga: 'good afternoon.', ge: 'good evening.', gate2: 'You are number one.', stop: 'stop immediately.', say: 'say again.', rog: 'roger.', wash: 'roger. Taxi to the wash bay, behind the hangars.', tug: 'the tug is on its way.', chk: 'check wheels down.',
  tower: 'Tower,', ground: 'Ground,', approach: 'Approach,', rpush: 'at the gate, request push back and start.', rtaxi: 'request taxi.', ready: 'ready for departure.', inb: 'inbound for landing.', final: 'on final.', goa: 'going around.', rwind: 'request wind check.', radio: 'radio check.', mayday: 'Mayday, mayday, mayday.', emerg: 'returning to land.', rlow: 'request low pass.', thanks: 'thank you. Good day.', xpush: 'push and start approved.', xtaxi: 'taxi to holding point,', xgreen: 'follow the greens.', xto: 'cleared for takeoff.', xland: 'cleared to land.', xcont: 'continue approach.', xgo: 'going around.', xhold: 'holding position.', xline: 'lining up,', xrog: 'roger.', xstop: 'stopping.', rwash: 'request taxi to the wash bay.' };
const digits = (n, w, last) => pad(n, w).split('').map((c, i, a) => (last && i === a.length - 1 ? 'e' : 'd') + c).join(' ');
export const runway = (name, last = true) => { const m = /^(\d+)([LRC]?)/.exec(name || ''); return m ? 'rw ' + digits(+m[1], 2, last && !m[2]) + (m[2] ? ' ' + { L: 'left', R: 'right', C: 'centre' }[m[2]] : '') : 'rw'; };
export const windOf = ([v, , from]) => (v * 1.944 < 3 ? 'calm' : `wind ${digits((Math.round(from / 10) * 10 + 359) % 360 + 1, 3)} deg ${digits(v * 1.944, 2, true)} knots`);

// ---------- what to say, and what the tower answers ----------
// x: { id(), luck, phase(): what I am doing, rwOut(), rwIn(), wind(), busyRunway(), towerMan(): the friend who works as ATC, or null, did(what), now() }
export function makeAtc({ radio, x, send }) {
  let given = {}, later = [], last = null, n = 0, mine = null; const seen = new Map(), cs = () => 'cs-' + x.id(), ce = () => 'ce-' + x.id();
  const out = (voice, keys, to = 0) => { const d = radio.play(voice, keys, voice === 'pil' ? 'You' : WHO[voice]); mine = { n: ++n, v: voice, k: keys, to, t: Date.now() }; send(); return d; }, wait = (s, fn) => later.push({ t: s, fn }), busy = () => later.length > 0;
  // you call; if no friend sits in the tower, the tower answers, and you read it back
  function ask(what) {
    const C = CALLS[what], man = x.towerMan(); let d = out('pil', C.say()); given.asked = what; if (man) return; const A = C.answer(); if (!A) { if (C.then) C.then(); return; }
    wait(d + 0.7 + Math.random() * 0.8, () => { if (x.towerMan()) return; d = out(A[0], A[1]); last = A; if (A[3]) A[3](); if (A[2]) wait(d + 0.45, () => { out('pil', A[2]); }); });
  }
  const hour = () => { const h = x.now().getHours(); return h < 12 ? 'gm' : h < 18 ? 'ga' : 'ge'; };
  const CALLS = {
    push: { label: 'Request push back', say: () => `ground ${cs()} rpush`, answer: () => ['gnd', `${cs()} ${hour()} push face`, `xpush ${ce()}`, () => { given.push = 1; x.did('push'); }] },
    taxi: { label: 'Request taxi', say: () => `ground ${cs()} rtaxi`, answer: () => ['gnd', `${cs()} taxi ${runway(x.rwOut())} green ${windOf(x.wind())}`, `xtaxi ${runway(x.rwOut())} xgreen ${ce()}`, () => { given.taxi = 1; x.did('taxi'); }] },
    ready: { label: 'Ready for departure', say: () => `tower ${cs()} ready ${runway(x.rwOut())}`, answer: () => (x.busyRunway() ? ['twr', `${cs()} holdr`, `xhold ${ce()}`, () => wait(9, () => { if (!x.busyRunway()) CLEAR(); else wait(8, CLEAR); })] : [...TO()]) },
    air: { label: 'Airborne', say: () => `${cs()} air`, answer: () => ['twr', `${cs()} up gate2`, `thanks`, () => { given = {}; }] },
    in: { label: 'Inbound to land', say: () => `approach ${cs()} inb`, answer: () => ['gnd', `${cs()} ${hour()} in ${runway(x.rwIn())} ${windOf(x.wind())} cont`, `${runway(x.rwIn())} xcont ${ce()}`, () => { given.in = 1; }] },
    final: { label: 'On final', say: () => `tower ${cs()} final ${runway(x.rwIn())}`, answer: () => (x.busyRunway() ? ['twr', `${cs()} gor`, `xgo ${ce()}`] : ['twr', `${cs()} ${windOf(x.wind())} ${runway(x.rwIn())} land`, `xland ${runway(x.rwIn())} ${ce()}`, () => { given.land = 1; }]) },
    around: { label: 'Going around', say: () => `${cs()} goa`, answer: () => ['twr', `${cs()} gack`, `xrog ${ce()}`, () => { given.land = 0; }] },
    vac: { label: 'Runway vacated', say: () => `ground ${cs()} vac`, answer: () => ['gnd', `${cs()} vac green`, `thanks`, () => { given = {}; }] },
    low: { label: 'Ask for a low pass', say: () => `tower ${cs()} rlow`, answer: () => ['twr', `${cs()} low ${windOf(x.wind())}`, `thanks`] },
    wash: { label: 'Go to the wash bay', say: () => `ground ${cs()} rwash`, answer: () => ['gnd', `${cs()} wash`, `xrog ${ce()}`, () => x.did('wash')] },
    wind: { label: 'Wind check', say: () => `tower ${cs()} rwind`, answer: () => ['twr', `${cs()} ${windOf(x.wind())}`, null] },
    radio: { label: 'Radio check', say: () => `tower ${cs()} radio`, answer: () => ['twr', `${cs()} read`, null] },
    mayday: { label: 'Mayday', note: 'Something is badly wrong', say: () => `mayday ${cs()} emerg`, answer: () => ['twr', `${cs()} may ${runway(x.rwIn())} fire`, null, () => { given.land = 1; x.did('mayday'); }] },
  };
  const TO = () => ['twr', `${cs()} ${windOf(x.wind())} ${runway(x.rwOut())} to`, `xto ${runway(x.rwOut())} ${ce()}`, () => { given.to = 1; }], CLEAR = () => { const A = TO(), d = out(A[0], A[1]); A[3](); last = A; wait(d + 0.45, () => out('pil', A[2])); };
  // the calls that make sense now, the likely one first
  const FIT = { gate: ['push'], stand: ['taxi'], taxi: ['ready', 'taxi'], line: ['ready'], climb: ['air'], fly: ['in', 'low'], final: ['final', 'around'], landed: ['vac'] };
  function menu() {
    const p = x.phase(), man = x.towerMan(), first = (FIT[p] || []).filter(k => !(k === 'push' && given.push)), L = first.map(k => [k, CALLS[k]]); if (p === 'gate' && given.push) L.push(['taxi', CALLS.taxi]); if (/gate|stand|taxi|landed/.test(p) && x.hasWash()) L.push(['wash', CALLS.wash]); L.push(['wind', CALLS.wind], ['radio', CALLS.radio]); if (/climb|fly|final/.test(p)) L.push(['mayday', CALLS.mayday]);
    const o = L.map(([k, C], i) => ({ label: C.label, note: i === 0 && first.length ? 'Fits what you are doing' : C.note, pick: () => ask(k) })); if (last && !man) o.push({ label: 'Hear it again', note: 'The last answer from the tower', pick: () => { out(last[0], last[1]); } }); return o;
  }
  // ---- working in the tower: ready answers to a friend's plane ----
  const TWR = { push: ['Push back approved', d => ['gnd', `cs-${d.plane} push face`]], taxi: ['Taxi to the runway', d => ['gnd', `cs-${d.plane} taxi ${runway(x.rwOut())} green ${windOf(x.wind())}`]], lineup: ['Line up and wait', d => ['twr', `cs-${d.plane} lineup ${runway(x.rwOut())}`]], to: ['Cleared for takeoff', d => ['twr', `cs-${d.plane} ${windOf(x.wind())} ${runway(x.rwOut())} to`]], hold: ['Hold position', d => ['twr', `cs-${d.plane} hold`]], cont: ['Continue approach', d => ['twr', `cs-${d.plane} ${runway(x.rwOut())} cont`]], land: ['Cleared to land', d => ['twr', `cs-${d.plane} ${windOf(x.wind())} ${runway(x.rwOut())} land`]], gor: ['Go around', d => ['twr', `cs-${d.plane} gor`]], chk: ['Check wheels down', d => ['twr', `cs-${d.plane} chk`]], vac: ['Welcome, taxi to your stand', d => ['gnd', `cs-${d.plane} vac`]], stop: ['Stop at once', d => ['twr', `cs-${d.plane} stop`]], low: ['Low pass approved', d => ['twr', `cs-${d.plane} low`]], read: ['Reading you 5 by 5', d => ['twr', `cs-${d.plane} read`]], bye: ['Good day', d => ['twr', `cs-${d.plane} bye`]] };
  const give = (d, k) => { const [v, q] = TWR[k][1](d); out(v, q, d.r); }, desk = d => Object.entries(TWR).map(([, [label, f]]) => ({ label, stay: true, pick: () => { const [v, k] = f(d); out(v, k, d.r); } }));
  const BACK = [[' push ', () => [`xpush ${ce()}`, 'push']], [' taxi ', () => [`xtaxi ${runway(x.rwOut())} ${ce()}`, 'taxi']], [' lineup ', () => [`xline ${runway(x.rwOut())} ${ce()}`]], [' to ', () => [`xto ${ce()}`, 'to']], [' land ', () => [`xland ${ce()}`, 'land']], [' gor ', () => [`xgo ${ce()}`]], [' hold ', () => [`xhold ${ce()}`]], [' stop ', () => [`xstop ${ce()}`]], [' cont ', () => [`xcont ${ce()}`]], [' chk ', () => [`xrog ${ce()}`]], [' low ', () => ['thanks']], [' vac ', () => ['thanks']]];
  return {
    menu, ask, desk, give, CALLS, get given() { return given; }, busy, reset() { given = {}; later = []; last = null; }, sent: () => (mine && Date.now() - mine.t < 5000 ? [mine.n, VOICES.indexOf(mine.v), mine.k, mine.to] : null),
    // what a friend said on the radio
    hear(d) { const t = d.tx; if (!t || seen.get(d.r) === t[0]) return; seen.set(d.r, t[0]); const v = VOICES[t[1]]; radio.play(v === 'pil' ? 'pal' : v, t[2], v === 'pil' || v === 'pal' ? d.n || 'A friend' : (d.n ? d.n + ', ' : '') + WHO[v].toLowerCase()); if (t[3] === x.luck) { const b = BACK.find(q => (t[2] + ' ').includes(q[0])); if (b) { const [k, act] = b[1](); wait(radio.busy + 0.5, () => { out('pil', k); if (act) { given[act] = 1; x.did(act); } }); } } },
    update(dt) { for (const l of later) l.t -= dt; const go = later.filter(l => l.t <= 0); if (go.length) { later = later.filter(l => l.t > 0); go.forEach(l => l.fn()); } },
  };
}
// a typed message: a number, the words, whose voice
export const goodTy = t => (Array.isArray(t) && t.length === 3 && Number.isInteger(t[0]) && typeof t[1] === 'string' && t[1].length > 0 && t[1].length <= 140 && !/[\u0000-\u001f\u007f]/.test(t[1]) && Number.isInteger(t[2]) && t[2] >= 0 && t[2] < 12 ? t : null);
export const goodTx = t => (Array.isArray(t) && t.length === 4 && Number.isInteger(t[0]) && Number.isInteger(t[1]) && t[1] >= 0 && t[1] < 4 && typeof t[2] === 'string' && t[2].length < 160 && /^[a-z0-9 -]+$/.test(t[2]) && Number.isFinite(t[3]) ? t : null);

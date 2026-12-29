// Music on the plane. You pick a song file from your own device; it stays on your device. The loudspeakers are on the plane:
// people near it hear it, live, softer and duller the further away they are, and somebody on the ground far below hears nothing.
import { squeeze, open } from './adpcm.js';
const RATE = 22050, LEN = 4410, LAP = 44, REACH = 900, clamp = (x, a, b) => (x < a ? a : x > b ? b : x);
// how loud and how dull a loudspeaker is from d metres away
export const loud = d => (1 - clamp(d / REACH, 0, 1)) ** 2 / (1 + d / 130), dull = d => 1100 + 16000 * Math.exp(-d / 210);

// ---------- the songs, kept on this device ----------
// Every aircraft has music. A song belongs to the aircraft it was loaded in; one without songs of its own plays any of yours: { id, name, plane, type, data }. The bytes themselves are kept, not a link to the file, so it is there again next time.
const shelf = (mode, fn) => new Promise((ok, no) => { const r = indexedDB.open('flight-music', 1); r.onupgradeneeded = () => r.result.createObjectStore('songs', { keyPath: 'id' }); r.onerror = r.onblocked = () => no(r.error || new Error('blocked')); r.onsuccess = () => { const d = r.result; try { const t = d.transaction('songs', mode), q = fn(t.objectStore('songs')); t.oncomplete = () => { d.close(); ok(q.result); }; t.onerror = t.onabort = () => { d.close(); no(t.error || new Error('not saved')); }; } catch (e) { d.close(); no(e); } }; });

// x: audio, store, tell, plane() -> id of the aircraft I am in, where(id) -> { d, in, x } how far that plane is from my ears, net, near() -> is anybody close enough to hear mine
export function makeMusic(x) {
  const { audio, store, tell, net } = x; let songs = [], el = null, src = null, G = null, url = '', host = 0, on = false, craft = x.plane(); const own0 = () => songs.filter(q => q.plane === craft), mine = () => (x.riding() || !own0().length ? songs : own0()), wasOn = new Set(), chosen = () => { const L = mine(), id = +store.get('song-' + craft, '0'); return L.find(q => q.id === id) || L[L.length - 1] || null; }; let slowed = store.get('slowed', 'on') !== 'off', vol = +store.get('song-vol', '1'), hear = store.get('song-hear', 'on') !== 'off', seq = 0, code = { p: 0, i: 0 }, cut = null;
  const ready = (async () => { try { songs = ((await shelf('readonly', s => s.getAll())) || []).sort((a, b) => a.id - b.id); } catch (e) { songs = []; } for (const S of songs) if (!S.plane) { S.plane = craft; if (S.file && !S.data) try { S.data = await S.file.arrayBuffer(); S.type = S.file.type; delete S.file; } catch (e) { S.gone = true; } if (!S.gone) keep(S).catch(() => {}); } songs = songs.filter(q => !q.gone && q.data); x.changed(); })();
  const keep = S => shelf('readwrite', s => s.put({ id: S.id, name: S.name, plane: S.plane, type: S.type, data: S.data }));

  // ---------- a loudspeaker: tone, loudness and side ----------
  const speaker = c => { const f = c.createBiquadFilter(), g = c.createGain(), p = c.createStereoPanner ? c.createStereoPanner() : c.createGain(); f.type = 'lowpass'; f.frequency.value = 18000; g.gain.value = 0; f.connect(g); g.connect(p); p.connect(audio.bus); return { in: f, set(w, on1) { const t = c.currentTime, k = !w || !on1 ? 0 : w.in ? 0.62 : loud(w.d) * 0.95 * (w.shut ? 0.45 : 1); g.gain.setTargetAtTime(k * vol * (x.quiet() ? 0.4 : 1), t, 0.15); f.frequency.setTargetAtTime(!w || w.in ? 18000 : Math.min(dull(w.d), w.shut ? 1500 : 18000), t, 0.15); if (p.pan) p.pan.setTargetAtTime(w && !w.in ? clamp(w.x * Math.min(1, w.d / 40), -0.8, 0.8) : 0, t, 0.2); return k; }, off() { f.disconnect(); g.disconnect(); p.disconnect(); } }; };
  // a soft hall for the slowed sound
  const hall = c => { const n = Math.floor(c.sampleRate * 2.4), b = c.createBuffer(2, n, c.sampleRate); for (let k = 0; k < 2; k++) { const d = b.getChannelData(k); let v = 0; for (let i = 0; i < n; i++) { const e = Math.exp(-i / n * 5.2), a = 0.75 - 0.5 * i / n; v += (Math.random() * 2 - 1 - v) * a; d[i] = v * e; } } const h = c.createConvolver(); h.buffer = b; return h; };
  async function build() {
    if (G) return true; await audio.wake(); const c = audio.ctx; if (!c) return false; el = document.createElement('audio'); el.loop = true; el.playsInline = true; el.setAttribute('playsinline', ''); src = c.createMediaElementSource(el); const dry = c.createGain(), wet = c.createGain(), h = hall(c), mix = c.createGain(), sp = speaker(c); src.connect(dry); src.connect(h); h.connect(wet); dry.connect(mix); wet.connect(mix); mix.connect(sp.in); G = { c, dry, wet, mix, sp }; tone(); await tap(c, mix); return true;
  }
  function tone() { if (!G) return; el.preservesPitch = el.webkitPreservesPitch = el.mozPreservesPitch = !slowed; el.defaultPlaybackRate = el.playbackRate = slowed ? 0.8 : 1; G.dry.gain.value = slowed ? 0.86 : 1; G.wet.gain.value = slowed ? 0.42 : 0; }

  // ---------- mine, sent to the friends who are near ----------
  // small packets, five a second. Each one laps a little over the one before, so the joins are not heard
  async function tap(c, from) {
    const l = c.createBiquadFilter(), l2 = c.createBiquadFilter(), quiet = c.createGain(), k = c.sampleRate / RATE, box = new Float32Array(LEN + LAP); let n = 0, at = 0, was = 0; for (const f of [l, l2]) { f.type = 'lowpass'; f.frequency.value = 8800; } quiet.gain.value = 0; from.connect(l); l.connect(l2);
    const take = f => { const sky = net.sky; if (!on || !sky || !sky.music || !x.near()) { n = 0; was = f[f.length - 1]; return; } for (; at < f.length; at += k) { const i = Math.floor(at), a = i ? f[i - 1] : was; box[n++] = clamp((a + (f[i] - a) * (at - i)) * 0.92, -1, 1); if (n === LEN + LAP) { sky.music(squeeze(box, code), ++seq, host); box.copyWithin(0, LEN); n = LAP; } } at -= f.length; was = f[f.length - 1]; };
    try { const u = URL.createObjectURL(new Blob(["registerProcessor('song',class extends AudioWorkletProcessor{constructor(){super();this.b=new Float32Array(2048);this.n=0}process(i){const a=i[0][0],b=i[0][1]||a;if(a)for(let k=0;k<a.length;k++){this.b[this.n++]=(a[k]+b[k])*.5;if(this.n===2048){this.port.postMessage(this.b.slice());this.n=0}}return true}})"], { type: 'text/javascript' })); await c.audioWorklet.addModule(u); URL.revokeObjectURL(u); cut = new AudioWorkletNode(c, 'song'); cut.port.onmessage = e => take(e.data); }
    catch (e) { cut = c.createScriptProcessor(2048, 1, 1); cut.onaudioprocess = e2 => take(e2.inputBuffer.getChannelData(0)); }
    l2.connect(cut); cut.connect(quiet); quiet.connect(c.destination);
  }

  // ---------- a friend's, played at their plane ----------
  const from = new Map(); let got = 0; function onMusic(id, a, q, o = 0) {
    const c = audio.ctx; if (!hear || !c || c.state !== 'running' || typeof q !== 'number') return; let F = from.get(id); if (!F) { if (from.size > 7) return; from.set(id, F = { sp: speaker(c), t: 0, q: 0, told: false, at: 0 }); } if (q <= F.q && q > F.q - 200) return; F.q = q; F.o = typeof o === 'number' ? o : 0; F.at = performance.now(); const f = open(a, 3400); if (!f || f.length <= LAP * 2) return;
    const b = c.createBuffer(1, f.length, RATE), d = b.getChannelData(0); d.set(f); for (let i = 0; i < LAP; i++) { d[i] *= (i + 0.5) / LAP; d[f.length - 1 - i] *= (i + 0.5) / LAP; } if (F.t < c.currentTime + 0.03) F.t = c.currentTime + 0.5; else if (F.t > c.currentTime + 1.6) return; const s = c.createBufferSource(); s.buffer = b; s.connect(F.sp.in); s.start(F.t); F.t += (f.length - LAP) / RATE; got++;
  }

  // ---------- on and off ----------
  async function play(v, song) {
    if (!v) { on = false; wasOn.delete(craft); if (el) el.pause(); return; } await ready; const S = song || chosen(), at = craft; if (!S) { choose(); return; } if (!await build()) { tell('No sound on this device'); return; }
    if (!url || el.dataset.id !== String(S.id)) { if (url) URL.revokeObjectURL(url); url = URL.createObjectURL(new Blob([S.data], { type: S.type || 'audio/mpeg' })); el.src = url; el.dataset.id = S.id; } store.set('song-' + S.plane, String(S.id)); tone(); try { await el.play(); tone(); if (craft !== at) return; on = true; wasOn.add(craft); tell('Music on: ' + S.name); } catch (e) { on = false; tell(e.name === 'NotAllowedError' ? 'Tap Music once more' : 'This file does not play. Try an MP3 or M4A'); }
  }
  // I am in another aircraft now: its own song waits there. It plays on if it was playing when I left it
  function board(id) { if (id === craft) return; on = false; if (el) el.pause(); craft = id; if (wasOn.has(id) && chosen()) play(true).then(() => x.changed()); x.changed(); }
  // pick a song file. The button that opens it must be tapped by a finger, so this runs straight from the tap
  const pick = document.createElement('input'); pick.type = 'file'; pick.accept = 'audio/*,.mp3,.m4a,.aac,.wav,.ogg'; pick.hidden = true; document.body.append(pick); const choose = () => { audio.wake(); pick.value = ''; pick.click(); };
  pick.onchange = async () => { const f = pick.files && pick.files[0]; if (f) await add(f, f.name); };
  async function add(f, title) {
    await ready; if (f.size > 40e6) { tell('That file is too big (over 40 MB)'); return; } let data; try { data = await f.arrayBuffer(); } catch (e) { tell('This file cannot be read'); return; } const S = { id: Date.now(), name: title.replace(/\.[^.]+$/, '').slice(0, 60), plane: craft, type: f.type, data }; songs.push(S);
    while (own0().length > 5) { const old = own0()[0]; songs = songs.filter(q => q !== old); shelf('readwrite', s => s.delete(old.id)).catch(() => {}); } let kept = true; try { await keep(S); if (navigator.storage && navigator.storage.persist) navigator.storage.persist().catch(() => {}); } catch (e) { kept = false; } await play(true, S); if (kept && on) tell('Saved in the ' + x.called() + ': ' + S.name); if (!kept) tell('This song could not be saved. It stays until you close the game'); x.changed();
  }
  async function drop(S) { if (chosen() === S) await play(false); songs = songs.filter(q => q !== S); try { await shelf('readwrite', s => s.delete(S.id)); } catch (e) { /* gone anyway */ } x.changed(); }

  const flip = () => play(!on).then(() => x.changed()), slow = () => { slowed = !slowed; store.set('slowed', slowed ? 'on' : 'off'); tone(); }, LV = [['soft', 0.45], ['normal', 1], ['loud', 1.7]];
  function menu(again) {
    const L = [], own = x.riding() ? songs : own0(), all = mine(), cur = chosen(); if (cur) L.push({ label: on ? 'Turn the music off' : 'Turn the music on', note: cur.name, pick: flip }, { label: 'Slowed: ' + (slowed ? 'on' : 'off'), note: slowed ? 'Slow, deep, with a soft echo' : 'As it was recorded', pick: () => { slow(); again(); } }, { label: 'Loudness: ' + (LV.find(l => l[1] === vol) || LV[1])[0], note: 'For your ears', pick: () => { const i = LV.findIndex(l => l[1] === vol); vol = LV[(i + 1) % 3][1]; store.set('song-vol', String(vol)); again(); } });
    const C = x.crafts(); if (cur && C.length) L.push({ label: 'Plays from: ' + (host ? (C.find(c => c[0] === host) || [0, 'my aircraft'])[1] : 'my aircraft'), note: 'Tap to choose the aircraft', pick: () => again([[0, 'My aircraft'], ...C].map(([r, n]) => ({ label: n, note: r ? 'Your friend hears it on board' : 'Friends close by hear it', cur: host === r, pick: () => { host = r; tell('The music plays from ' + (r ? n : 'my aircraft')); if (!on) play(true).then(() => x.changed()); } }))) });
    L.push({ label: all.length ? 'Add another song' : 'Pick a song', note: 'It stays saved in the ' + x.called(), pick: choose }); if (all.length > 1) for (const S of all.slice(-10)) L.push({ label: S.name, note: on && cur === S ? 'Playing' : 'Tap to play', cur: cur === S, pick: () => play(true, S).then(() => x.changed()) });
    const there = x.riding() || !own.length ? [] : songs.filter(q => q.plane !== craft && !own.some(o => o.name === q.name)); if (there.length) L.push({ label: 'Take a song from another aircraft', note: 'Saves a copy in this one', pick: () => again(there.slice(-8).map(S => ({ label: S.name, note: 'From the ' + x.called(S.plane), pick: () => add(new Blob([S.data], { type: S.type }), S.name + '.x') }))) }); if (own.length) L.push({ label: 'Take a song out', note: 'Removes it from this aircraft', pick: () => again(own.map(S => ({ label: S.name, note: 'Remove', pick: () => drop(S) }))) });
    L.push({ label: 'Friends\' music: ' + (hear ? 'on' : 'off'), note: 'What you hear from their planes', pick: () => { hear = !hear; store.set('song-hear', hear ? 'on' : 'off'); again(); } }); return L;
  }
  function update() {
    const id = x.plane(); if (id !== craft) board(id);
    if (G) { if (host && !x.crafts().some(c => c[0] === host)) host = 0; G.mineLoud = G.sp.set(x.where('me', host), on); } for (const [id, F] of from) { if (performance.now() - F.at > 8000) { F.sp.off(); from.delete(id); continue; } const w = x.where(id, F.o); F.k = F.sp.set(w, hear); if (!F.told && F.k > 0.06) { F.told = true; tell(x.name(id) + ' plays music ' + (F.o && F.o === x.luck() ? 'on your plane' : 'on the plane')); } }
  }
  return { menu, flip, choose, add, play, update, onMusic, ready, get on() { return on; }, board, get has() { return mine().length > 0; }, get slowed() { return slowed; }, slow, get host() { return host; }, set host(v) { host = v; }, get got() { return got; }, get sent() { return seq; }, get from() { return from; }, get mix() { return G; }, get el() { return el; } };
}

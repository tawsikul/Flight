// The line between friends on the open web. Everyone with the same code meets in one private sky.
//
// They meet at our own relay on Cloudflare (see the relay folder). From there the planes also try for a straight
// line from device to device, which is a little quicker; when the two home networks do not allow that, or it
// drops, everything simply keeps going through the relay.
export const RELAY = 'wss://flight-relay.tawsikul.workers.dev';
const ICE = [{ urls: ['stun:stun.l.google.com:19302', 'stun:stun.cloudflare.com:3478'] }];
const te = new TextEncoder(), td = new TextDecoder(), hex = b => [...new Uint8Array(b)].map(x => x.toString(16).padStart(2, '0')).join(''), rnd = n => hex(crypto.getRandomValues(new Uint8Array(n)));

// ---- the relay: whatever one sends, the others in the room get ----
function relay(url, topic, got, state) {
  let ws = null, up = false, dead = false, wait = 800, heard = 0; const beat = setInterval(() => { if (!up) return; if (Date.now() - heard > 26000) ws.close(); else ws.send('ping'); }, 10000);
  (function open() { if (dead) return; ws = new WebSocket(url.replace(/\/$/, '') + '/room/' + topic); ws.binaryType = 'arraybuffer'; ws.onopen = () => { up = true; wait = 800; heard = Date.now(); state(); }; ws.onmessage = e => { heard = Date.now(); if (typeof e.data !== 'string') got(new Uint8Array(e.data)); }; ws.onclose = () => { up = false; state(); setTimeout(open, wait); wait = Math.min(20000, wait * 1.7); }; ws.onerror = () => {}; })();
  return { url, get up() { return up; }, most: 65536, send(b, most = 65536) { if (up && ws.readyState === 1 && ws.bufferedAmount < most) ws.send(b); }, close() { dead = true; clearInterval(beat); if (ws) ws.close(); } };
}

// code: the shared word. onState(id, data): a friend said where they are. onGone(id). onChange(): the connection changed.
export async function joinSky(code, { onState, onGone, onChange, own = RELAY, ice, direct = true, onVoice = null, onSound = null, onMusic = null }) {
  const me = rnd(6), base = await crypto.subtle.digest('SHA-256', te.encode('flight room ' + code)), topic = 'flightsim-' + hex(base).slice(0, 24), key = await crypto.subtle.importKey('raw', await crypto.subtle.digest('SHA-256', te.encode('flight key ' + code)), 'AES-GCM', false, ['encrypt', 'decrypt']);
  const friends = new Map(); let closed = false, n = 0;
  const seal = async o => { const iv = crypto.getRandomValues(new Uint8Array(12)), c = new Uint8Array(await crypto.subtle.encrypt({ name: 'AES-GCM', iv }, key, te.encode(JSON.stringify(o)))), b = new Uint8Array(12 + c.length); b.set(iv); b.set(c, 12); return b; };
  const unseal = async b => { try { return JSON.parse(td.decode(await crypto.subtle.decrypt({ name: 'AES-GCM', iv: b.subarray(0, 12) }, key, b.subarray(12)))); } catch (e) { return null; } };
  // most: with more than this still waiting to go out, it is not sent at all. An old position is worth nothing: the next one is on its way
  let line = null; const say = async (o, most) => { const b = await seal({ ...o, from: me, n: ++n }); if (line) line.send(b, most); };
  const change = () => { if (!closed) onChange(); };
  const hear = async b => {
    if (b.length > 20000) return; const o = await unseal(b); if (!o || closed || typeof o.from !== 'string' || o.from === me || o.from.length > 20) return; if (o.to && o.to !== me) return;
    let f = friends.get(o.from); if (!f) { if (friends.size >= 12) return; f = { id: o.from, at: 0, chAt: 0, pc: null, ch: null, tries: 0, next: 0 }; friends.set(o.from, f); say({ k: 'hi' }); change(); } f.at = Date.now();
    if (o.k === 's') onState(f.id, o.d); else if (o.k === 'bye') gone(f); else if (o.k === 'v') { if (onSound && !line2(f)) onSound(f.id, o.a); } else if (o.k === 'm') { if (onMusic && !(f.ch && f.ch.readyState === 'open')) onMusic(f.id, o.a, o.q, o.o); } else if (o.k === 'offer' || o.k === 'answer') signal(f, o);
  };
  // is there a straight line that also carries the voice?
  const line2 = f => !!(f.tx && f.ch && f.ch.readyState === 'open');
  const gone = f => { hang(f); if (friends.delete(f.id)) { onGone(f.id); change(); } };
  // ---- the direct line ----
  // a line for the voice is always there, silent until somebody presses the talk button
  let mic = null; const lend = f => { if (f.tx) f.tx.sender.replaceTrack(mic).catch(() => {}); };
  const hang = f => { if (f.pc) { f.pc.onconnectionstatechange = null; try { f.pc.close(); } catch (e) { /* already closed */ } } f.pc = f.ch = f.sg = null; };
  const ready = pc => new Promise(ok => { if (pc.iceGatheringState === 'complete') return ok(); const t = setTimeout(ok, 2500); pc.addEventListener('icegatheringstatechange', () => { if (pc.iceGatheringState === 'complete') { clearTimeout(t); ok(); } }); });
  // music has a pipe of its own next to the one for the planes, so a song can never hold up a plane
  function song(f, ch) { f.sg = ch; ch.onclose = () => { if (f.sg === ch) f.sg = null; }; ch.onmessage = e => { if (typeof e.data !== 'string' || e.data.length > 4000) return; let d; try { d = JSON.parse(e.data); } catch (x) { return; } if (d && typeof d.m === 'string' && onMusic) onMusic(f.id, d.m, d.q, d.o); }; }
  function wire(f, ch) { f.ch = ch; ch.onopen = () => { f.chAt = Date.now(); change(); }; ch.onclose = () => { if (f.ch === ch) { hang(f); f.next = Date.now() + 1500; change(); } }; ch.onmessage = e => { if (typeof e.data !== 'string' || e.data.length > 4000) return; let d; try { d = JSON.parse(e.data); } catch (x) { return; } f.at = f.chAt = Date.now(); if (d && typeof d.m === 'string') { if (onMusic) onMusic(f.id, d.m, d.q, d.o); return; } onState(f.id, d); }; }
  function peer(f) { hang(f); const pc = f.pc = new RTCPeerConnection({ iceServers: ice || ICE }); f.tx = null; pc.ontrack = e => { if (e.track.kind === 'audio' && onVoice) onVoice(f.id, new MediaStream([e.track])); }; pc.onconnectionstatechange = () => { if (f.pc === pc && /failed|closed/.test(pc.connectionState)) { hang(f); change(); } }; return pc; }
  async function call(f) { f.tries++; f.next = Date.now() + Math.min(60000, 9000 * f.tries); try { const pc = peer(f); try { f.tx = pc.addTransceiver('audio', { direction: 'sendrecv' }); lend(f); } catch (e) { /* no sound line then */ } wire(f, pc.createDataChannel('p', { ordered: false, maxRetransmits: 0 })); song(f, pc.createDataChannel('m', { ordered: false, maxPacketLifeTime: 1200 })); await pc.setLocalDescription(await pc.createOffer()); await ready(pc); if (f.pc === pc) say({ k: 'offer', to: f.id, sdp: pc.localDescription.sdp }); } catch (e) { hang(f); } }
  async function signal(f, o) { if (typeof o.sdp !== 'string' || !direct || typeof RTCPeerConnection === 'undefined') return; try { if (o.k === 'offer') { const pc = peer(f); pc.ondatachannel = e => (e.channel.label === 'm' ? song(f, e.channel) : wire(f, e.channel)); await pc.setRemoteDescription({ type: 'offer', sdp: o.sdp }); const t = pc.getTransceivers ? pc.getTransceivers().find(q => q.receiver.track && q.receiver.track.kind === 'audio') : null; if (t) { t.direction = 'sendrecv'; f.tx = t; lend(f); } await pc.setLocalDescription(await pc.createAnswer()); await ready(pc); if (f.pc === pc) say({ k: 'answer', to: f.id, sdp: pc.localDescription.sdp }); } else if (f.pc && f.pc.signalingState === 'have-local-offer') await f.pc.setRemoteDescription({ type: 'answer', sdp: o.sdp }); } catch (e) { hang(f); } }

  line = relay(own, topic, hear, () => { change(); say({ k: 'hi' }); });
  let tick = 0; const timer = setInterval(() => {
    const now = Date.now(); if (tick++ % 3 === 0) say({ k: 'hi' });
    for (const f of [...friends.values()]) { if (now - f.at > 9000) { gone(f); continue; } if (direct && typeof RTCPeerConnection !== 'undefined' && me < f.id && !(f.ch && f.ch.readyState === 'open') && now > f.next) call(f); }
  }, 1000);
  const bye = () => say({ k: 'bye' }); addEventListener('pagehide', bye);
  let slow = 0;
  return {
    me, topic, friends, voice(track) { mic = track; for (const f of friends.values()) lend(f); }, get canTalk() { return [...friends.values()].some(line2); },
    // somebody has no straight line: my voice goes through the relay for them
    get packets() { return [...friends.values()].some(f => !line2(f)); }, sound(a, q) { say({ k: 'v', a, q }); },
    // a piece of music, to everybody
    music(a, q, o = 0) { let need = false, t = null; for (const f of friends.values()) { if (f.ch && f.ch.readyState === 'open') { const own = f.sg && f.sg.readyState === 'open', c = own ? f.sg : f.ch; if (c.bufferedAmount < (own ? 60000 : 9000)) c.send(t = t || JSON.stringify({ m: a, q, o })); } else need = true; } if (need) say({ k: 'm', a, q, o }); }, get up() { return line.up; }, get direct() { return [...friends.values()].filter(f => f.ch && f.ch.readyState === 'open').length; },
    // send where we are: down the direct lines, and through the relay for anyone without a live one
    send(d) { const now = Date.now(); let need = false, txt = null; for (const f of friends.values()) { const open = f.ch && f.ch.readyState === 'open'; if (open && f.ch.bufferedAmount < 1400) f.ch.send(txt = txt || JSON.stringify(d)); if (!open || now - f.chAt > 900) need = true; } if (need && now - slow > 45) { slow = now; say({ k: 's', d }, 2600); } },
    close() { closed = true; bye(); clearInterval(timer); removeEventListener('pagehide', bye); for (const f of friends.values()) hang(f); setTimeout(() => { line.close(); }, 250); },
  };
}

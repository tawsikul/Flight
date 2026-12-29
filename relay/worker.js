// The meeting point for friends who fly together. Each code gets one room; whatever one player sends, the others get.
// It cannot read the messages: the game scrambles them with a key made from the code, and only a fingerprint of the code comes here.
import { DurableObject } from 'cloudflare:workers';

const HOMES = ['https://tawsikul.github.io'], MOST = 8, BIG = 16384;
const home = o => HOMES.includes(o) || /^http:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/.test(o || '');

// Real airport weather reports (METAR) around a place, from the US National Weather Service. That service does not answer
// web pages directly, so the game asks here. at=latitude,longitude
async function weather(url, origin) {
  const m = /^(-?\d{1,2}(?:\.\d+)?),(-?\d{1,3}(?:\.\d+)?)$/.exec(url.searchParams.get('at') || ''), head = { 'content-type': 'application/json', 'cache-control': 'public, max-age=300', vary: 'Origin' };
  if (!home(origin)) return new Response('[]', { status: 403, headers: head }); head['access-control-allow-origin'] = origin; if (!m) return new Response('[]', { status: 400, headers: head });
  const la = Math.round(Math.max(-88, Math.min(88, +m[1]))), lo = Math.round(Math.max(-178, Math.min(178, +m[2]))), r = await fetch(`https://aviationweather.gov/api/data/metar?format=json&bbox=${la - 2},${lo - 2},${la + 2},${lo + 2}`, { headers: { 'user-agent': 'flight-game (github.com/tawsikul/Flight)' }, cf: { cacheEverything: true, cacheTtlByStatus: { '200-204': 300, '300-599': 0 } } });
  if (!r.ok) return new Response('[]', { status: 502, headers: { ...head, 'cache-control': 'no-store', 'x-why': String(r.status) } }); let L = []; try { L = await r.json(); } catch (e) { /* nothing reported */ } if (!Array.isArray(L)) L = [];
  return new Response(JSON.stringify(L.slice(0, 80).map(q => ({ id: q.icaoId, lat: q.lat, lon: q.lon, t: q.obsTime, dir: q.wdir, spd: q.wspd, gst: q.wgst, vis: q.visib, temp: q.temp, wx: q.wxString, clouds: (q.clouds || []).map(c => c.cover) }))), { headers: head });
}

// A typed radio message, spoken. POST the words as plain text, v = whose voice (0 to 11). The answer is an mp3; the game puts the radio sound on it.
async function say(request, env, url) {
  const origin = request.headers.get('Origin'), head = { vary: 'Origin', 'cache-control': 'no-store' }; if (!home(origin)) return new Response('Only the game can ask', { status: 403, headers: head }); head['access-control-allow-origin'] = origin;
  if (request.method !== 'POST') return new Response('Send the words with POST', { status: 405, headers: head });
  const t = (await request.text()).slice(0, 400).replace(/[^\p{L}\p{M}\p{N} .,!?'":;()&+%-]/gu, ' ').replace(/\s+/g, ' ').trim().slice(0, 140), v = Math.abs(Math.floor(+url.searchParams.get('v') || 0)) % SPEAKERS.length; if (!t) return new Response('Nothing to say', { status: 400, headers: head });
  const sound = await env.SKY.getByName('voice', { locationHint: 'apac' }).voice(v, t); return sound ? new Response(sound, { headers: { ...head, 'content-type': 'audio/mpeg' } }) : new Response('No voice right now', { status: 503, headers: head });
}
// Two voice models on Workers AI: first the good one with twelve speakers, and when today's share of that is used up, a simpler one.
// Letters a day, chosen so that both together stay under the free 10,000 neurons.
const SPEAKERS = ['arcas', 'orion', 'zeus', 'perseus', 'helios', 'angus', 'orpheus', 'athena', 'luna', 'stella', 'asteria', 'hera'], GOOD_A_DAY = 5000, ALL_A_DAY = 60000;

export default {
  async fetch(request, env) {
    const url = new URL(request.url); if (url.pathname === '/wx') return weather(url, request.headers.get('Origin')); if (url.pathname === '/say') return say(request, env, url);
    const room = /^\/room\/(flightsim-[0-9a-f]{24})$/.exec(url.pathname);
    if (!room) return new Response('Flight relay is running', { headers: { 'content-type': 'text/plain' } });
    if (request.headers.get('Upgrade') !== 'websocket') return new Response('This address is for the game', { status: 426 });
    if (!home(request.headers.get('Origin'))) return new Response('Only the game can join', { status: 403 });
    return env.SKY.getByName(room[1], { locationHint: 'apac' }).fetch(request);
  },
};

export class Sky extends DurableObject {
  constructor(ctx, env) { super(ctx, env); this.ctx.setWebSocketAutoResponse(new WebSocketRequestResponsePair('ping', 'pong')); }
  async fetch() {
    if (this.ctx.getWebSockets().length >= MOST) return new Response('This sky is full', { status: 429 });
    const [mine, theirs] = Object.values(new WebSocketPair()); this.ctx.acceptWebSocket(theirs); return new Response(null, { status: 101, webSocket: mine });
  }
  webSocketMessage(ws, m) {
    if (typeof m === 'string' || m.byteLength > BIG) return;
    for (const o of this.ctx.getWebSockets()) if (o !== ws && o.readyState === 1) try { o.send(m); } catch (e) { /* they just left */ }
  }
  webSocketClose(ws) { try { ws.close(); } catch (e) { /* already closed */ } }
  webSocketError() {}
  // One object, called 'voice', reads the typed messages out. The same words in the same voice are made once, so a room full of friends costs one reading.
  voice(v, t) {
    const L = (this.said ??= new Map()), k = v + '|' + t; if (!L.has(k)) { L.set(k, this.read(v, t).then(b => { if (!b) L.delete(k); return b; })); if (L.size > 24) L.delete(L.keys().next().value); } return L.get(k);
  }
  async read(v, t) {
    const day = new Date().toISOString().slice(0, 10), q = await this.ctx.storage.get('letters'), used = (q && q[0] === day ? q[1] : 0) + t.length; await this.ctx.storage.put('letters', [day, used]);
    if (used <= GOOD_A_DAY) try { const r = await this.env.AI.run('@cf/deepgram/aura-1', { text: t, speaker: SPEAKERS[v], encoding: 'mp3' }, { returnRawResponse: true }), b = r.ok ? await r.arrayBuffer() : null; if (b && b.byteLength) return b; } catch (e) { console.log('first voice: ' + e.message); }
    if (used <= ALL_A_DAY) try { const r = await this.env.AI.run('@cf/myshell-ai/melotts', { prompt: t, lang: 'en' }); if (r && r.audio) return Uint8Array.from(atob(r.audio), c => c.charCodeAt(0)).buffer; } catch (e) { console.log('second voice: ' + e.message); }
    return null;
  }
}

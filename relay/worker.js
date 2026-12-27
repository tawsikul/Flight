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

export default {
  async fetch(request, env) {
    const url = new URL(request.url); if (url.pathname === '/wx') return weather(url, request.headers.get('Origin'));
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
}

// The meeting point for friends who fly together. Each code gets one room; whatever one player sends, the others get.
// It cannot read the messages: the game scrambles them with a key made from the code, and only a fingerprint of the code comes here.
import { DurableObject } from 'cloudflare:workers';

const HOMES = ['https://tawsikul.github.io'], MOST = 8, BIG = 16384;
const home = o => HOMES.includes(o) || /^http:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/.test(o || '');

export default {
  async fetch(request, env) {
    const url = new URL(request.url), room = /^\/room\/(flightsim-[0-9a-f]{24})$/.exec(url.pathname);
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

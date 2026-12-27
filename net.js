// Other players. Each player sends where their own plane is several times a
// second; everyone else draws it. Nothing here decides how a plane flies.
//
// Two ways to reach the others, same messages either way:
//   1. inside Claude: the page's "room" (the people who have it open right now);
//   2. on the open web: a free realtime channel (see ONLINE below).
// With neither, the game simply runs solo.

const SEND_EVERY = 110;   // milliseconds between position reports
// Filled in when the game is put on the open web: { url, key } of the realtime service.
export const ONLINE = null;

const PLANE_ID = /^[a-z0-9]{2,8}$/;
// What one player tells the others. Kept small: position, speed, attitude, engine, wheels, type.
function pack(s, plane, sky, walk) {
  const r = (x, k) => Math.round(x * k) / k;
  return { f: [r(s.p[0], 10), r(s.p[1], 10), r(s.p[2], 10), r(s.v[0], 10), r(s.v[1], 10), r(s.v[2], 10), r(s.q[0], 1e4), r(s.q[1], 1e4), r(s.q[2], 1e4), r(s.q[3], 1e4)],
    thr: r(s.thr, 100), gear: s.gear > 0.5 ? 1 : 0, down: s.crashed ? 1 : 0, plane, ...(walk ? { w: walk } : {}), ...(sky && sky.at ? { wx: sky.id, wt: sky.at } : {}) };
}
// Whatever arrives is checked before use: another player's page could send anything.
function read(d, at) {
  if (!d || !Array.isArray(d.f) || d.f.length !== 10 || !d.f.every(x => typeof x === 'number' && Number.isFinite(x) && Math.abs(x) < 1e6)) return null;
  const w = Array.isArray(d.w) && d.w.length === 5 && d.w.every(x => typeof x === 'number' && Number.isFinite(x) && Math.abs(x) < 1e6) ? [d.w[0], d.w[1], d.w[2], d.w[3], Math.max(-6, Math.min(6, d.w[4]))] : null;
  return { f: d.f, at, w, thr: typeof d.thr === 'number' ? Math.min(1, Math.max(0, d.thr)) : 0.5, gear: d.gear === 0 ? 0 : 1, down: d.down === 1, plane: typeof d.plane === 'string' && PLANE_ID.test(d.plane) ? d.plane : 'c172', wx: typeof d.wx === 'string' && PLANE_ID.test(d.wx) ? d.wx : '', wt: typeof d.wt === 'number' && d.wt > 0 && d.wt < 1e11 ? d.wt : 0 };
}

export function startNet(getState, onChange) {
  const net = { peers: new Map(), online: false, via: null };   // peer label -> last report
  const quiet = () => {}, mine = () => { const g = getState(); return pack(g.s, g.plane, g.sky, g.walk); };

  const c = window.claude;
  if (c && typeof c.use === 'function') {
    c.use('room').then(room => {
      if (!room) return;
      net.via = 'room';
      setInterval(() => { if (room.connected()) room.presence(mine()).catch(quiet); }, SEND_EVERY);
      room.onPeers(change => {
        const seen = new Set();
        for (const p of change.peers) {
          if (p.sameTab || p.kind !== 'viewer') continue;
          const d = read(p.presence, p.updatedAt); if (!d) continue;
          seen.add(p.peer); net.peers.set(p.peer, d);
        }
        for (const id of [...net.peers.keys()]) if (!seen.has(id)) net.peers.delete(id);
        onChange(net);
      }, quiet);
      room.onConnection(on => { net.online = on; onChange(net); }, quiet);
    }).catch(quiet);
    return net;
  }

  if (ONLINE) {
    import('https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2/+esm').then(({ createClient }) => {
      const id = Math.random().toString(36).slice(2, 10), sb = createClient(ONLINE.url, ONLINE.key, { realtime: { params: { eventsPerSecond: 12 } } });
      const ch = sb.channel('sky', { config: { broadcast: { self: false } } });
      ch.on('broadcast', { event: 'at' }, ({ payload }) => {
        if (!payload || typeof payload.id !== 'string' || payload.id.length > 12 || payload.id === id) return;
        const d = read(payload, Date.now()); if (d) { net.peers.set(payload.id, d); onChange(net); }
      });
      ch.subscribe(st => { net.online = st === 'SUBSCRIBED'; net.via = 'web'; onChange(net); });
      setInterval(() => {
        if (net.online && !document.hidden) ch.send({ type: 'broadcast', event: 'at', payload: { id, ...mine() } }).catch(quiet);
        const now = Date.now(); for (const [k, d] of net.peers) if (now - d.at > 4000) net.peers.delete(k);   // gone quiet: they left
      }, SEND_EVERY);
    }).catch(quiet);
  }
  return net;
}

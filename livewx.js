// The real weather at a place on Earth, right now: first from the nearest airport's own report (METAR), otherwise from Open-Meteo.
import { WEATHER } from './weather.js';
import { RELAY } from './wire.js';
const clamp = (x, a, b) => (x < a ? a : x > b ? b : x), KT = 0.514444, far = (a, b, c, d) => { const r = Math.PI / 180, x = (d - b) * Math.cos((a + c) / 2 * r), y = c - a; return Math.hypot(x, y) * 111.2; };
const get = async (u, ms = 9000) => { const c = new AbortController(), t = setTimeout(() => c.abort(), ms); try { const r = await fetch(u, { signal: c.signal }); if (!r.ok) throw new Error('answer ' + r.status); return await r.json(); } finally { clearTimeout(t); } };
WEATHER.live = { ...WEATHER.fair, name: 'Live', note: 'The real weather there right now' };

// cover 0..1, see in metres (0 = far), rain and snow 0..1, wind in m/s
function set(o) {
  const c = o.cover, wet = Math.max(o.rain, 0), sn = o.snow, W = { name: 'Live', wind: [o.wind, Math.max(0.15, o.gust), o.from], puffs: c < 0.12 ? 0.12 : c < 0.3 ? 0.45 : c < 0.6 ? 1 : 0.5 };
  if (c >= 0.88) Object.assign(W, { cover: 1, light: wet > 0.5 ? 0.3 : 0.45, puffs: 0, see: 24000, low: 2400 }); else if (c >= 0.6) Object.assign(W, { cover: 0.72, light: 0.55, see: 36000, low: 2600 });
  if (o.see) { W.see = o.see < 1100 ? clamp(o.see * 1.1, 250, 1200) : clamp(o.see * 2.1, 3500, 40000); W.low = o.see < 1100 ? 90 : 750; W.foggy = o.see < 1100; if (!W.light) W.light = 0.9; }
  if (wet) { W.rain = wet; W.wet = clamp(0.4 + wet * 0.6, 0, 1); W.see = Math.min(W.see || 1e9, 16000 - wet * 9000); W.low = 2400; } if (sn) { W.snow = sn; W.see = Math.min(W.see || 1e9, 9000 - sn * 6500); W.low = 2400; } if (o.storm) { W.bolt = true; W.light = 0.2; }
  const w = Math.round(o.wind / KT), v = o.see ? (o.see < 5000 ? Math.round(o.see / 100) * 100 + ' m' : Math.round(o.see / 1000) + ' km') : 'over 10 km'; W.note = `${o.from_}: ${o.storm ? 'thunderstorm, ' : sn ? 'snow, ' : wet ? 'rain, ' : ''}${c < 0.12 ? 'clear sky' : c < 0.6 ? 'some cloud' : c < 0.88 ? 'mostly cloudy' : 'overcast'}, ${w < 2 ? 'calm' : 'wind ' + String(Math.round(o.from / 10) * 10 || 360).padStart(3, '0') + '° ' + w + ' kt'}, you see ${v}${o.temp === null ? '' : ', ' + Math.round(o.temp) + ' °C'}`;
  for (const k of Object.keys(WEATHER.live)) delete WEATHER.live[k]; Object.assign(WEATHER.live, W); return W;
}
export function readReport(m) {
  const x = m.wx || '', C = { CLR: 0, SKC: 0, NSC: 0, NCD: 0, CAVOK: 0, FEW: 0.2, SCT: 0.45, BKN: 0.75, OVC: 1, VV: 1, OVX: 1 }, cover = (m.clouds || []).reduce((a, q) => Math.max(a, (C[q] ?? 0)), 0), mi = parseFloat(m.vis), see = !Number.isFinite(mi) || mi >= 6 || /\+/.test(String(m.vis)) ? 0 : mi * 1609, hard = /\+/.test(x) ? 1 : /-/.test(x) ? 0.3 : 0.6, w = (+m.spd || 0) * KT, g = (+m.gst || 0) * KT;
  return { cover, see: /MIFG|BCFG|PRFG/.test(x) && see ? Math.max(see, 2500) : see, rain: /RA|DZ|SH/.test(x) && !/SN/.test(x) ? (/DZ/.test(x) ? 0.25 : hard) : 0, snow: /SN|SG/.test(x) ? hard : 0, storm: /TS/.test(x), wind: w, gust: g > w ? (g - w) * 0.8 : w * 0.16, from: Number.isFinite(+m.dir) ? +m.dir : 0, temp: Number.isFinite(m.temp) ? m.temp : null, from_: m.id };
}
export async function liveWeather(lat, lon) {
  let spare = null; try { return await report(lat, lon, m => { spare = m; }) || await model(lat, lon); } catch (e) { if (spare) return set(readReport(spare)); throw e; }
}
async function report(lat, lon, keep) {
  try {
    const L = await get(`${RELAY.replace('wss:', 'https:').replace('ws:', 'http:')}/wx?at=${lat.toFixed(1)},${lon.toFixed(1)}`), now = Date.now() / 1000, near = L.filter(m => now - m.t < 3 * 3600).map(m => [far(lat, lon, m.lat, m.lon), m]).filter(q => q[0] < 170).sort((a, b) => a[0] - b[0])[0]; if (near) { if (near[0] < 60) return set(readReport(near[1])); keep(near[1]); }
  } catch (e) { /* no report: ask the other service */ } return null;
}
// no airport close by reports: a weather model knows this very spot better than a report from far away
async function model(lat, lon) {
  const j = await get(`https://api.open-meteo.com/v1/forecast?latitude=${lat.toFixed(2)}&longitude=${lon.toFixed(2)}&current=temperature_2m,weather_code,cloud_cover,wind_speed_10m,wind_direction_10m,wind_gusts_10m,visibility&wind_speed_unit=ms`), c = j.current, k = c.weather_code, rn = { 51: 0.15, 53: 0.25, 55: 0.35, 61: 0.3, 63: 0.6, 65: 1, 66: 0.4, 67: 0.8, 80: 0.4, 81: 0.7, 82: 1, 95: 0.8, 96: 0.9, 99: 1 }[k] || 0, sn = { 71: 0.3, 73: 0.6, 75: 1, 77: 0.4, 85: 0.4, 86: 0.9 }[k] || 0;
  return set({ cover: (c.cloud_cover || 0) / 100, see: c.visibility >= 10000 ? 0 : c.visibility || 0, rain: rn, snow: sn, storm: k >= 95, wind: c.wind_speed_10m || 0, gust: Math.max(0.1, ((c.wind_gusts_10m || 0) - (c.wind_speed_10m || 0)) * 0.6), from: c.wind_direction_10m || 0, temp: Number.isFinite(c.temperature_2m) ? c.temperature_2m : null, from_: 'Open-Meteo' });
}

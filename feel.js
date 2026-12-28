// What your body feels. The seat pushes you: forwards on take-off, up at the touchdown, sideways in a turn. Your head sits on a springy
// neck, so it gives way a little and swings back. All of it comes from the forces in phys.js, nothing is acted.
import { rotInv } from './phys.js';
const clamp = (x, a, b) => (x < a ? a : x > b ? b : x), G = 9.81;
// The body in its seat takes the buzz out before it reaches the head.
// how far the head goes for one g (metres), and the most it can go: sideways, up and down, forwards and back
const GIVE = [0.06, 0.07, 0.075], MOST = [0.05, 0.055, 0.06], SPRING = 88, DAMP = 9.5;
export function makeFeel(s) {
  const y = [0, 0, 0], x = [0, 0, 0], v = [0, 0, 0], up = [0, 0, 0], slow = [0, 0, 0], api = { x, nod: [0, 0, 0], push: [0, 0], jolt: 0, on: true, reset() { x.fill(0); y.fill(0); slow.fill(0); v.fill(0); api.nod.fill(0); api.push.fill(0); api.jolt = 0; } };
  // dt: seconds since the last picture. still: nothing moves (paused, or outside)
  api.update = dt => {
    if (dt <= 0) return; const g0 = rotInv(s.q, [0, G, 0]), f = s.feel; let t = Math.min(dt, 0.1);
    // on the ground gravity pulls straight at your feet; in the air you only feel what differs from sitting still
    for (let i = 0; i < 3; i++) up[i] = clamp(f[i] - (s.wheelsDown ? g0[i] : i === 1 ? G : 0), -40, 90);
    while (t > 0) { const h = Math.min(t, 1 / 120); t -= h; for (let i = 0; i < 3; i++) { slow[i] += (up[i] - slow[i]) * Math.min(1, h * 28); v[i] += (-slow[i] * GIVE[i] * SPRING / G - SPRING * y[i] - DAMP * v[i]) * h; y[i] += v[i] * h; } }
    for (let i = 0; i < 3; i++) x[i] = MOST[i] * Math.tanh(y[i] / MOST[i]);      // the further it goes, the harder it gets, without a sudden stop
    if (!y.every(Number.isFinite)) api.reset();
    // the head tips a little with it: chin down when it is pushed down, over to the side in a turn
    const k = api.on ? 1 : 0; api.nod[0] = clamp(x[1] * 0.55 - x[2] * 0.25, -0.05, 0.04) * k; api.nod[1] = 0; api.nod[2] = clamp(-x[0] * 0.75, -0.04, 0.04) * k;
    const e = 1 - Math.exp(-dt * 6); api.push[0] += (-up[0] - api.push[0]) * e; api.push[1] += (-up[2] - api.push[1]) * e; api.jolt += (Math.abs(up[1]) - api.jolt) * e;
  };
  return api;
}
// Your eyes sit in front of and above the top of your neck. Turn your head and they move, so near things slide against far things.
// Without this a cockpit looks like a picture stuck on the screen.
const NECK = [0, 0.085, -0.115];
export function neck(yaw, pitch, out) {
  const cp = Math.cos(pitch), sp = Math.sin(pitch), cy = Math.cos(yaw), sy = Math.sin(yaw), y = NECK[1] * cp - NECK[2] * sp, z = NECK[1] * sp + NECK[2] * cp;
  // the shoulders come along a little as well
  out[0] = -sy * -z * 1 - sy * 0.035; out[1] = y - NECK[1] - Math.max(0, -pitch - 0.5) * 0.02; out[2] = z * cy - NECK[2] + (1 - cy) * 0.02; return out;
}

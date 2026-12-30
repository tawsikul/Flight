// What a fast plane does to the world, and to whoever stands in it.
// 1. Sound takes its time. Every plane leaves a trail of moments behind it; a moment is heard when its sound has reached your ears. A plane that
//    outruns its own sound is silent until its cone sweeps over you: then all of it arrives at once. Two people in two places hear that at two times.
// 2. The bang itself: the air hits you. The eyes snap shut, the head goes down, the ears go dull, dust and grass fly past.
// 3. Low over water the surface is torn open, low over dry land the earth is ripped up, in two walls behind the plane.
import * as THREE from 'https://cdnjs.cloudflare.com/ajax/libs/three.js/0.160.0/three.module.min.js';
import { mod, U } from './gfx.js';
import { G } from './terrain.js';
import { air } from './phys.js';
const clamp = (x, a, b) => (x < a ? a : x > b ? b : x), smooth = (a, b, x) => { const t = clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); }, rnd = Math.random, rs = () => rnd() * 2 - 1, SOUND = 338;
const BELLY = { airliner: 3.4, fighter: 0.9, prop: 0.7 };

// ---------- the torn water and the walls of dust ----------
const N = 96, STRIP = [-1, -0.8, -0.5, 0, 0.5, 0.8, 1], ROWS = [0, 0.18, 0.4, 0.68, 1], COLS = [...STRIP.map(u => [u, 0, 0]), ...[-1, 1].flatMap(s => ROWS.map(v => [s, v, 1])), ...[-1, 1].flatMap(s => ROWS.map(v => [s, v, 1.25])), ...[-1, 1].flatMap(s => [[s, 0, 2], [s, 1, 2]])], M = COLS.length;
const LINKS = COLS.map((c, i) => i).filter(i => i + 1 < M && COLS[i][2] === COLS[i + 1][2] && (COLS[i][2] === 0 || COLS[i][0] === COLS[i + 1][0]));
let look = null; const wakeLook = () => look || (look = mod(new THREE.MeshBasicMaterial({ transparent: true, depthWrite: false, side: THREE.DoubleSide, polygonOffset: true, polygonOffsetFactor: -2, polygonOffsetUnits: -20 }), 'torn', sh => {
  Object.assign(sh.uniforms, G);
  sh.vertexShader = sh.vertexShader.replace('#include <common>', `#include <common>
attribute vec4 pt,ln,sz;attribute vec3 cl;uniform float uTime;varying vec4 tq,tk;`).replace('#include <begin_vertex>', `float a=max(0.,uTime-pt.w),k=ln.z,kind=ln.w,wet=step(abs(kind-1.),.5)<.5&&kind<2.5?1.:0.;vec2 l=ln.xy,d=vec2(l.y,-l.x);float w0=sz.x,V=sz.y,run=sz.z,sup=sz.w,u=cl.x,v=cl.y;vec3 transformed=pt.xyz;
 float open=.10+.34*smoothstep(0.,.16,a)+.95*(1.-exp(-a*1.4)),h=0.,in1=step(1.1,cl.z);if(cl.z<.5){transformed.xz+=l*(u*w0*open*1.12+(v)*0.);transformed.y+=.07;}
 else if(cl.z<1.5){float up=wet>.5?(1.-exp(-a*6.))*exp(-a*.42):(1.-exp(-a*2.8))*(1.+.22*a);h=k*(3.6+w0*.78)*(1.+.7*sup)*up*mix(1.,1.45,in1);float wob=sin(run*.19+v*3.+a*2.3)*.5+sin(run*.47-a*3.1)*.3;transformed.xz+=l*(u*(w0*open*mix(.94,.50,in1)+h*(.12*v+mix(.46,.22,in1)*v*v)+wob*h*.13*v))+d*(min(V,130.)*.16*(1.-exp(-a*1.7))*v+wob*h*.10*v);transformed.y+=h*v*(1.+.16*wob);}
 else{float off=w0*.6+330.*a;h=1.2+1.6*sup;transformed.xz+=l*(u*(off+(v-.5)*2.4));transformed.y+=.1+v*h;}
 tq=vec4(cl.z<.5?u:cl.z<1.5?u:u*(330.*a),v,run,a);tk=vec4(k,kind,cl.z,sup);`);
  sh.fragmentShader = sh.fragmentShader.replace('#include <common>', '#include <common>\nuniform sampler2D uDetail;uniform vec3 uSunE;varying vec4 tq,tk;').replace('#include <opaque_fragment>', `float a=tq.w,run=tq.z,v=tq.y,k=tk.x,kind=tk.y,wet=kind<.5||(kind>1.5&&kind<2.5)?1.:0.,al=0.;vec3 dv=normalize(vRel);float glow=pow(max(dot(dv,uSunDir),0.),6.);
 vec3 day=uSunE*(.185+.30*glow)+skyAt(vec3(0.,1.,0.))*1.05,base=wet>.5?vec3(.95,.985,1.):kind>2.5?vec3(.97):vec3(.56,.45,.31);
 if(tk.z<.5){float u=abs(tq.x),n=texture2D(uDetail,vec2(run*.011,tq.x*.75+.2)).r*.55+texture2D(uDetail,vec2(run*.034,tq.x*2.3-a*.04)).g*.60,u1=u+(n-.55)*.55,rim=smoothstep(.42,.86,u)*smoothstep(1.,.80,u1)*smoothstep(1.,.95,u);
  if(wet>.5){float torn=smoothstep(.50-.22*rim,.78-.22*rim,n+.10*rim),fade=exp(-a*.40)*smoothstep(0.,.14,a);al=k*fade*(torn*(.42+.55*rim)+.16*(1.-u))*smoothstep(1.02,.86,u1);base=mix(vec3(.10,.17,.19),base,clamp(torn*1.5+rim*.4,0.,1.));}
  else al=k*exp(-a*.55)*smoothstep(0.,.16,a)*smoothstep(.36,.80,n)*(1.-u*u)*.70;}
 else if(tk.z<1.5){float in1=step(1.1,tk.z),s=tq.x*.31+in1*.47,n1=texture2D(uDetail,vec2(run*.024+s,v*.26-a*.20)).r,n2=texture2D(uDetail,vec2(run*.085+s,v*.50-a*.42)).g,n3=texture2D(uDetail,vec2(run*.29,v*.10+s-a*.09)).b,n=n1*.55+n2*.40+n3*.28;
  float e=wet>.5?mix(.34,.84,v)+.05*a:mix(.27,.74,v)+.02*a;al=smoothstep(e-.12,e+(wet>.5?.30:.36)+in1*.12,n+.10*(1.-v))*mix(1.,.60,in1)*mix(1.,.62,v)*smoothstep(0.,.13,a)*(wet>.5?exp(-a*.62):exp(-a*.34))*min(1.,k*1.5)*(wet>.5?.92:.84)*smoothstep(-.02,.20,v+(n-.52)*.5);day*=.74+.46*n;}
 else al=tk.w*k*exp(-abs(tq.x)/85.)*(1.-v)*.40*smoothstep(.30,.74,texture2D(uDetail,vec2(run*.019+v*.35,v*.9-run*.013)).r*.6+texture2D(uDetail,vec2(run*.052+v*.8,v*1.7+run*.031)).g*.45);
 if(al<.005)discard;gl_FragColor=vec4(base*day,min(al,.96));`);
}));
function makeTear(scene) {
  const g = new THREE.BufferGeometry(), dyn = n => { const a = new THREE.BufferAttribute(new Float32Array(N * M * n), n); a.setUsage(THREE.DynamicDrawUsage); return a; }, pt = dyn(4), ln = dyn(4), sz = dyn(4), cl = new Float32Array(N * M * 3), ix = []; for (let i = 0; i < N; i++) COLS.forEach((c, j) => cl.set(c, (i * M + j) * 3));
  for (let q = 0; q < N * 2 - 1; q++) { const a = (q % N) * M, b = ((q + 1) % N) * M; for (const j of LINKS) ix.push(a + j, b + j, a + j + 1, a + j + 1, b + j, b + j + 1); } const per = LINKS.length * 6;
  g.setAttribute('position', new THREE.BufferAttribute(new Float32Array(N * M * 3), 3)); g.setAttribute('pt', pt); g.setAttribute('ln', ln); g.setAttribute('sz', sz); g.setAttribute('cl', new THREE.BufferAttribute(cl, 3)); g.setIndex(ix); const o = new THREE.Mesh(g, wakeLook()); o.frustumCulled = false; o.renderOrder = 9.4; o.visible = false; o.name = 'torn'; scene.add(o);
  let first = 0, n = 0, run = rnd() * 500, last = null, live = 0; const all = [];
  const put = (i, p) => { for (let j = 0; j < M; j++) { const q = (i * M + j) * 4; pt.array[q] = p[0]; pt.array[q + 1] = p[1]; pt.array[q + 2] = p[2]; pt.array[q + 3] = p[3]; ln.array[q] = p[4]; ln.array[q + 1] = p[5]; ln.array[q + 2] = p[6]; ln.array[q + 3] = p[7]; sz.array[q] = p[8]; sz.array[q + 1] = p[9]; sz.array[q + 2] = p[10]; sz.array[q + 3] = p[11]; } for (const a of [pt, ln, sz]) { a.needsUpdate = true; } all[i] = p; };
  return { get live() { return n > 0; },
    // one more place under the plane. The newest one moves with it until the next is due
    lay(x, y, z, lx, lz, k, kind, w0, V, sup, t) { if (k < 0.03 && live < 0.03) { last = null; return; } if (last && Math.hypot(x - last[0], z - last[2]) > 160) last = null; if (!last) { if (n) this.lay2([x, y, z, t, lx, lz, 0, kind, w0, V, run, 0]); last = [x, y, z]; this.lay2([x, y, z, t, lx, lz, 0, kind, w0, V, run, sup]); this.lay2([x, y, z, t, lx, lz, k, kind, w0, V, run, sup]); live = k; return; }
      const d = Math.hypot(x - last[0], z - last[2]), i = (first + n - 1) % N; put(i, [x, y, z, t, lx, lz, k, kind, w0, V, run + d, sup]); if (d > Math.max(3.5, V * 0.055)) { run += d; if (run > 4000) run -= 4000; last = [x, y, z]; this.lay2([x, y, z, t, lx, lz, k, kind, w0, V, run, sup]); } live = k; },
    lay2(p) { if (n === N) { first = (first + 1) % N; n--; } put((first + n) % N, p); n++; },
    end() { live = 0; last = null; }, draw(t) { while (n && t - all[first][3] > 9) { first = (first + 1) % N; n--; } if (n < 2) { o.visible = false; if (!last) n = 0; return; } o.visible = true; g.setDrawRange(first * per, (n - 1) * per); }, free() { scene.remove(o); g.dispose(); }, clear() { n = 0; last = null; live = 0; o.visible = false; } };
}
// how hard the air under a plane hits the ground, 0 to about 1.3. h: metres under the belly
export function press(P, V, h, mach) { const R = P.span * 0.15, load = Math.min(1.15, Math.pow(P.mass * 9.81 / P.S / 4500, 0.7)), blow = 1.25 * V * (R / (Math.max(h, 0.2) + R)) ** 2 * load; return smooth(3.2, 20, blow) * (1 + 0.35 * smooth(0.96, 1.03, mach)); }

export function makeShock({ scene, camera, s, env, plane, net, others, fx, audio, cams, crew, feel, canvas }) {
  const trails = new Map(), gusts = [], v = new THREE.Vector3(), f = new THREE.Vector3(), r = new THREE.Vector3(), e = new THREE.Euler(), q = new THREE.Quaternion(), ear = new THREE.Vector3(), old = new THREE.Vector3(1e9, 0, 0); let t = 0, camId = '', hush = 0, kick = 0, kt = 9, dir = [0, 0, 0], lid = 0, lidT = 9, grit = 0, rumble = 0, log = [];
  // the eyelids, under the buttons
  const box = document.createElement('div'), slit = document.createElement('i'), dust = document.createElement('b'); box.append(dust, slit); box.id = 'lids'; canvas.after(box); box.hidden = true;
  const trail = k => { let T = trails.get(k); if (!T) trails.set(k, T = { L: [], ep: 0, sup: false, hit: new Map(), next: 0, tear: null, seen: 0, sound: null }); return T; };
  // the plane was here at this moment
  function mark(T, P, p, vel, thr, burn, dt) {
    const V = Math.hypot(vel[0], vel[1], vel[2]), mach = V / air(p[1]).sound, sup = mach >= 1 && P.kind !== 'prop'; T.P = P; T.V = V; T.mach = mach; if (sup && !T.sup) { T.ep++; T.next = 0; } T.sup = sup; T.next -= dt; const L = T.L, z = L[L.length - 1]; if (z && Math.hypot(p[0] - z[1], p[1] - z[2], p[2] - z[3]) > 400 + V * 0.6) { L.length = 0; T.hit.clear(); if (T.tear) T.tear.end(); }
    if (T.next <= 0 || !L.length) { T.next = V > 180 ? 0.05 : 0.12; L.push([t, p[0], p[1], p[2], thr, burn, sup ? T.ep : 0, V]); if (L.length > 900) L.splice(0, 100); while (L.length && t - L[0][0] > 60) L.shift(); }
  }
  // what of it reaches these ears right now
  function listen(T, me) {
    const L = T.L; let i, now = null, open = false; const best = new Map(); for (i = L.length - 1; i >= 0; i--) { const m = L[i], d = Math.hypot(m[1] - ear.x, m[2] - ear.y, m[3] - ear.z), a = m[0] + d / SOUND - t; if (a <= 0 && !now) now = [m, d, a, L[i + 1]]; if (m[6]) { const b = best.get(m[6]); if (!b || a < b[0]) best.set(m[6], [a, m, d]); } if (now && !L[0][6] && best.size === 0 && !T.sup) break; }
    if (T.sup) { const m = L[L.length - 1]; if (m) { const d = Math.hypot(m[1] - ear.x, m[2] - ear.y, m[3] - ear.z); open = d > 6 && ![...best].some(([k, b]) => k === T.ep && b[0] <= 0); } }
    for (const [k, [a, m, d]] of best) { if (a > 0) T.hit.set(k, 0); else if (!T.hit.get(k)) { T.hit.set(k, 1); if (a > -0.18 && T.hit.size && !(me && cams.inside)) bang(T.P, m, d, me); } }
    for (const k of [...T.hit.keys()]) if (!best.has(k)) T.hit.delete(k); return { now, quiet: open };
  }
  // ---- the pilot under g ----
  // The heart cannot lift the blood to the eyes for long. It takes some seconds to feel it and some more to come back. A fighter pilot wears a suit that
  // squeezes the legs, and strains against it: he goes grey, he looks through a tube, he pants, but he does not pass out.
  const body = [0, 0, 0]; let low1 = 0, red = 0, strain = 0, bt = 0;
  function heavy(dt) {
    const g = s.wheelsDown || s.crashed ? 1 : s.g, ft = plane().kind === 'fighter', a = ft ? 5.2 : 3.4, b = ft ? 9.4 : 6.2, want = clamp((g - a) / (b - a), 0, 1.1), w2 = clamp((-0.9 - g) / 2.4, 0, 1); bt += dt * (0.32 + 0.22 * strain); low1 += (want - low1) * (1 - Math.exp(-dt / (want > low1 ? 1.9 : 1.5))); red += (w2 - red) * (1 - Math.exp(-dt / (w2 > red ? 1.1 : 1.8)));
    const work = clamp((g - 3) / 4, 0, 1); strain += (Math.max(work, low1) - strain) * (1 - Math.exp(-dt / (work > strain ? 0.7 : 5)));      // the panting stays for a while
    const puff1 = 0.05 * low1 * Math.sin(bt * 6.283), on = cams.inside && !(crew() && crew().on) ? 1 : 0; body[0] = on * smooth(0.05, 0.62, low1 + puff1); body[1] = on * Math.min(0.88, smooth(0.30, 1.1, low1 + puff1 * 1.6) * 1.05); body[2] = on * smooth(0.05, 0.95, red) * 0.85; api.strain = on * strain; if (on && low1 > 0.45) audio.ring = Math.max(audio.ring || 0, (low1 - 0.45) * 0.55);
  }
  let lastBang = -9;
  function bang(P, m, d, me) {
    if (t - lastBang < 0.8) return; lastBang = t; const size = P.kind === 'airliner' ? 1.2 : 0.95, k = Math.min(1.3, size * Math.pow(110 / Math.max(d, 60), 0.62)), foot = !!(crew() && crew().on && !crew().walker.cab), follow = me && !foot && !cams.mounted;
    f.set(m[1] - ear.x, m[2] - ear.y, m[3] - ear.z).normalize(); r.set(1, 0, 0).applyQuaternion(camera.quaternion); v.set(0, 0, -1).applyQuaternion(camera.quaternion); const pan = clamp(f.dot(r), -1, 1), face = f.dot(v), hood = !foot && cams.panel ? 0.45 : cams.inside ? 0.3 : 1, K = k * hood;
    audio.blast(clamp(1.15 * Math.pow(k, 0.55), 0, 1.2) * (hood < 1 ? 0.55 : 1) * (follow ? 0.8 : 1), pan * 0.8, 16000 * Math.exp(-d / 1900) + 170, 0.035 + P.length / m[7] + 0.03 * Math.pow(d / 300, 0.4)); if (K > 0.4) audio.ring = Math.max(audio.ring || 0, smooth(0.4, 1, K) * (follow ? 0.4 : 1));
    log.push({ t, k, d, pan, face, foot }); if (log.length > 20) log.shift(); if (K < 0.05) return; kick = Math.max(kick, K * (follow ? 0.45 : 1)); kt = 0; dir = [-f.x, -Math.min(0.2, f.y), -f.z];
    const eyes = foot || cams.panel; if (eyes && K > 0.2) { lid = clamp((face > 0.15 ? 0.75 + 0.6 * K : 0.35 + 0.65 * K), 0, 1); lidT = 0; if (K > 0.5 && foot && !env.wet) grit = 0.5 * K; } try { if (foot && K > 0.3 && navigator.vibrate) navigator.vibrate([50, 30, Math.round(160 * K)]); } catch (x) { /* no motor in this device */ }
    // the wind of it: grass bends, dust and straw fly past, away from where it came
    const gy = Math.max(0, env.height(ear.x, ear.z)), low = ear.y - gy; const l = Math.hypot(f.x, f.z) || 1, wx = -f.x / l, wz = -f.z / l; gusts.push([ear.x, ear.z, 55, Math.min(1.2, K * 1.3), wx, wz], [ear.x + wx * 40, ear.z + wz * 40, 60, Math.min(1, K), wx, wz]); if (low > 14 || K < 0.14) return; audio.gust(K);
    const water = env.isWater(ear.x, ear.z), hard = env.paved(ear.x, ear.z), wet = G.uWet.value > 0.35, c = water || wet ? [0.93, 0.97, 1] : hard ? [0.70, 0.65, 0.57] : [0.50, 0.40, 0.27];
    for (let i = 0; i < 26 + 50 * K; i++) { const a = rnd() * 6.28, R = 2 + rnd() * 30, x = ear.x + Math.cos(a) * R - wx * 16, z = ear.z + Math.sin(a) * R - wz * 16, u = (12 + 26 * rnd()) * K; fx.puff({ x, y: Math.max(0, env.height(x, z)) + 0.15 + rnd() * 0.4, z, vx: wx * u + rs() * 2, vy: 0.6 + rnd() * 1.8, vz: wz * u + rs() * 2, s: 0.3 + rnd() * 0.6, gr: 2.8 + rnd() * 3, life: 1.2 + rnd() * 2, c, a: (hard ? 0.44 : 0.56) * Math.min(1, K + 0.25), up: 0.3, drag: 1.2 }); }
    if (!hard && !water) for (let i = 0; i < 30 * K; i++) { const x = ear.x + rs() * 9 - wx * 5, z = ear.z + rs() * 9 - wz * 5, u = 8 + 14 * rnd(); fx.puff({ x, y: Math.max(0, env.height(x, z)) + 0.2 + rnd(), z, vx: wx * u, vy: 1.5 + rnd() * 3, vz: wz * u, s: 0.02 + rnd() * 0.03, gr: 0.01, life: 1 + rnd(), c: rnd() < 0.5 ? [0.20, 0.17, 0.08] : [0.28, 0.27, 0.10], a: 0.95, up: -5, drag: 0.7 }); }
  }
  // the trail on the ground under a low plane
  function tear(T, P, p, vel, qt, thr, burn, wheels, dt) {
    const h = p[1] - env.height(p[0], p[2]) - (wheels ? P.gearH : BELLY[P.kind]), V = Math.hypot(vel[0], vel[2]); let k = V < 22 || h > P.span * 1.6 + 20 ? 0 : press(P, V, h, T.mach); if (k > 0.02) { const water = env.isWater(p[0], p[2]), hard = !water && env.paved(p[0], p[2]), wet = G.uWet.value > 0.35, snow = G.uSnow.value > 0.4; const kind = water ? 0 : snow && !hard ? 3 : wet ? 2 : 1; k *= water ? 1 : hard ? (wet ? (wheels ? 0.5 : 0.7) : 0.10) : wet ? 0.35 : wheels ? 0.6 : 1; k *= 0.92 + 0.16 * rnd(); T.k = k;
      if (k > 0.03) { if (!T.tear) T.tear = makeTear(scene); const l = V || 1, back = P.length * 0.12, x = p[0] - vel[0] / l * back, z = p[2] - vel[2] / l * back; T.tear.lay(x, Math.max(0, env.height(x, z)), z, -vel[2] / l, vel[0] / l, Math.min(1.35, k), kind, P.span * 0.30 + 1.8, V, smooth(0.97, 1.04, T.mach), U.uTime.value);
        // loose mist over the walls, and drops that fly ahead of them
        T.pf = (T.pf || 0) + dt * (6 + 26 * k); const big = Math.min(2.6, 0.6 + P.span * 0.035); while (T.pf > 1) { T.pf--; const u = rs() > 0 ? 1 : -1, b = P.length * (0.4 + rnd() * 1.6), w = (P.span * 0.24 + 1.5) * (0.7 + rnd() * 0.6), X = p[0] - vel[0] / l * b - vel[2] / l * u * w, Z = p[2] - vel[2] / l * b + vel[0] / l * u * w, Y = Math.max(0, env.height(X, Z)), drop = kind !== 1 && rnd() < 0.45; fx.puff(drop ? { x: X, y: Y + 0.3, z: Z, vx: vel[0] * 0.18 - vel[2] / l * u * 6 + rs() * 3, vy: 5 + rnd() * 9 * k, vz: vel[2] * 0.18 + vel[0] / l * u * 6 + rs() * 3, s: 0.05 + rnd() * 0.10 * big, gr: 0.05, life: 1.1 + rnd() * 0.6, c: [1.1, 1.14, 1.18], a: 0.7, up: -9.5, drag: 0.5 } : { x: X, y: Y + 0.5, z: Z, vx: vel[0] * 0.10 - vel[2] / l * u * 3 + rs(), vy: 1.4 + rnd() * 3.4 * k, vz: vel[2] * 0.10 + vel[0] / l * u * 3 + rs(), s: (0.7 + rnd() * 0.7) * big, gr: (2 + rnd() * 2) * big, life: 1.3 + rnd() * 1.6, c: kind === 1 ? [0.52, 0.42, 0.28] : [0.95, 0.98, 1.02], a: (kind === 1 ? 0.24 : 0.17) * Math.min(1, k + 0.3), up: kind === 1 ? 0.5 : -0.4, drag: 1 }); }
        return k; } }
    T.k = 0; if (T.tear) T.tear.end(); return 0;
  }
  function step(dt) {
    if (dt <= 0) return; t += dt; ear.copy(camera.position); if (cams.id !== camId || ear.distanceTo(old) > 60 + (s.ias || 0) * 0.4) { camId = cams.id; for (const T of trails.values()) for (const m of T.L) if (m[6]) T.hit.set(m[6], 1); } old.copy(ear);
    const P = plane(), T = trail('me'); T.seen = t; if (!s.crashed) { mark(T, P, s.p, s.v, s.thr * (s.run ?? 1), s.burner || 0, dt); rumble = tear(T, P, s.p, s.v, s.q, s.thr, s.burner || 0, s.wheelsDown > 0, dt); } else if (T.tear) T.tear.end();
    heavy(dt); const M0 = listen(T, true); hush += ((M0.quiet && !cams.inside ? 1 : 0) - hush) * (1 - Math.exp(-dt * 30)); api.hush = hush;
    const heard = []; for (const [id, d] of net.peers) { const o = others.get(id); if (!o || o.in || o.away || d.down || !d.f) continue; const g = o.plane.group.position, Q = trail(id), vel = [d.f[3], d.f[4], d.f[5]], p = [g.x, g.y, g.z]; Q.seen = t; mark(Q, o.P, p, vel, d.thr || 0, d.c ? d.c[5] : 0, dt); tear(Q, o.P, p, vel, null, d.thr || 0, 0, p[1] - env.height(p[0], p[2]) < o.P.gearH + 0.5, dt); const H = listen(Q, false); if (H.now) { const [m, D, a, n] = H.now, x = n ? n : m, V = m[7]; r.set(1, 0, 0).applyQuaternion(camera.quaternion); f.set(m[1] - ear.x, m[2] - ear.y, m[3] - ear.z).normalize(); let rate = 1; if (n && n !== m) { const D2 = Math.hypot(n[1] - ear.x, n[2] - ear.y, n[3] - ear.z), da = (n[0] - m[0]) + (D2 - D) / SOUND; rate = clamp((n[0] - m[0]) / Math.max(da, 0.004), 0.55, 1.9); } heard.push({ id, P: o.P, d: D, rate, pan: clamp(f.dot(r), -1, 1) * 0.8, thr: m[4], burn: m[5], V, x }); } }
    audio.others(heard, cams.inside ? 0.14 : 1, dt); for (const [k, Q] of trails) if (t - Q.seen > 3) { if (Q.tear) Q.tear.free(); trails.delete(k); } for (const Q of trails.values()) if (Q.tear) Q.tear.draw(U.uTime.value);
  }
  // the head and the eyes, after every camera has found its place
  function eye(dt) {
    if (dt > 0) { kt += dt; lidT += dt; grit *= Math.exp(-dt * 1.1); } const calm = feel && !feel.on ? 0.35 : 1, foot = !!(crew() && crew().on);
    if (kick > 0.004) { const E = kick * Math.exp(-kt * 2.6) * calm, E1 = kick * Math.exp(-kt * 7) * calm, w = kt * 61; if (kt > 2.4) kick = 0; const hit = Math.min(1, kt / 0.03) * Math.exp(-kt * 5) * kick * calm; camera.position.x += dir[0] * hit * 0.38; camera.position.z += dir[2] * hit * 0.38; if (foot) camera.position.y -= 0.20 * smooth(0, 0.12, kt) * Math.exp(-kt * 1.9) * Math.min(1, kick * 1.3); const n = i => Math.sin(w * (1 + i * 0.23) + i * 2.1) * 0.6 + Math.sin(w * (2.3 + i * 0.31) + i * 5.7) * 0.4; e.set(E * 0.050 * n(0) + E1 * 0.070 * n(3) + (foot ? hit * 0.13 - 0.16 * smooth(0.03, 0.2, kt) * Math.exp(-kt * 2) * Math.min(1, kick) : 0), E * 0.040 * n(1), E * 0.060 * n(2) + E1 * 0.055 * n(4)); camera.quaternion.multiply(q.setFromEuler(e)); }
    if (rumble > 0.35 && !cams.mounted && calm === 1 && dt > 0) { const a = (rumble - 0.35) * (cams.inside ? 0.0016 : 0.0030); e.set(rs() * a, rs() * a * 0.6, rs() * a); camera.quaternion.multiply(q.setFromEuler(e)); }
    if (body[0] > 0.02 && calm === 1 && dt > 0) { const a = 0.0011 * body[0] + 0.0016 * body[1]; e.set(-0.022 * body[1] + rs() * a, rs() * a, rs() * a); camera.quaternion.multiply(q.setFromEuler(e)); }
    // shut in a twentieth of a second, held, then opened again with a flutter
    let c = 0; if (lid > 0) { const u = lidT, hold = 0.10 + 0.16 * lid; c = u < 0.055 ? u / 0.055 : u < hold ? 1 : u < hold + 0.26 ? 1 - 0.72 * smooth(0, 0.26, u - hold) : u < hold + 0.36 ? 0.28 + 0.45 * smooth(0, 0.1, u - hold - 0.26) : u < hold + 1.1 ? 0.73 * (1 - smooth(0, 0.74, u - hold - 0.36)) : 0; if (u > hold + 1.1) lid = 0; c *= lid; }
    const on = c > 0.002 || grit > 0.01; if (box.hidden === on) box.hidden = !on; if (on) { slit.style.background = c > 0.985 ? '#0d0705' : `radial-gradient(ellipse 90% ${(132 * Math.pow(1 - c, 1.25) + 0.5).toFixed(1)}% at 50% 47%, transparent 70%, #0d0705 ${(100 - 12 * c).toFixed(0)}%)`; dust.style.opacity = (grit * 0.55).toFixed(3); } api.lid = c;
  }
  const api = { step, eye, gusts, hush: 0, lid: 0, body, strain: 0, get log() { return log; }, trails, bang, clear() { for (const T of trails.values()) { T.L.length = 0; T.hit.clear(); if (T.tear) T.tear.clear(); } kick = lid = low1 = red = strain = 0; body.fill(0); }, get t() { return t; } }; return api;
}

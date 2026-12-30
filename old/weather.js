// The weather: clouds, rain, storm, fog and snow, with wind that really pushes the plane.
import * as THREE from 'https://cdnjs.cloudflare.com/ajax/libs/three.js/0.160.0/three.module.min.js';
import { U, mod } from './gfx.js';
import { G } from './terrain.js';
import { rng, AIRPORTS } from './world.js';

// cover: how much of the sky is one grey layer. light: how much daylight gets through. see: how far you can see, in metres.
// low: how high the murk reaches. puffs: how many of the single clouds. fall: rain or snow in the air. wind: metres a second, gusts, and where from
export const WEATHER = {
  clear: { name: 'Clear', note: 'Hardly a cloud', puffs: 0.2, wind: [2, 0.2, 20] },
  fair: { name: 'Fair', note: 'White clouds, good for flying', puffs: 1, wind: [3, 0.5, 30] },
  cloudy: { name: 'Cloudy', note: 'A grey layer with gaps', cover: 0.72, light: 0.5, puffs: 0.5, see: 32000, low: 2600, wind: [5, 1, 40] },
  rain: { name: 'Rain', note: 'Steady rain, wet runway', cover: 1, light: 0.3, puffs: 0, see: 11000, low: 2400, rain: 0.6, wet: 0.7, wind: [7, 1.6, 40] },
  storm: { name: 'Thunderstorm', note: 'Heavy rain, lightning, strong gusts', cover: 1, light: 0.15, puffs: 0, see: 6500, low: 2400, rain: 1, wet: 1, wind: [11, 4, 50], bolt: true },
  fog: { name: 'Fog', note: 'You see about 600 m. Clear above it', cover: 0, light: 0.8, puffs: 0.3, see: 620, low: 70, wet: 0.15, wind: [1, 0.1, 0] },
  snow: { name: 'Snow', note: 'Snowfall, white land, slippery runway', cover: 1, light: 0.42, puffs: 0, see: 3200, low: 2400, snow: 1, wind: [5, 1.2, 35] },
};
const DECK = 1750, THICK = 170, clamp = (x, a, b) => (x < a ? a : x > b ? b : x), smooth = (a, b, x) => { const t = clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); };

export function makeWeather(gfx, terrain, env, audio) {
  const { scene } = gfx; let id = 'fair', W = WEATHER.fair, above = false, murk = 0, wetNow = 0, snowNow = 0, fallNow = 0, clock = 0, next = 6, flash = 0; const claps = [];
  // ---- the grey layer: dark from below, a white floor from above ----
  const ring = new THREE.RingGeometry(0.5, 90000, 64, 24); { const p = ring.attributes.position; for (let i = 0; i < p.count; i++) { const x = p.getX(i), y = p.getY(i), r = Math.hypot(x, y), k = r < 1 ? 0 : (r / 90000) ** 1.6; p.setXY(i, x * k, y * k); } } ring.rotateX(-Math.PI / 2);
  const uCov = { value: 0 }, uLow = { value: 0 }, layer = new THREE.Mesh(ring, mod(new THREE.MeshBasicMaterial({ transparent: true, depthWrite: false, side: THREE.DoubleSide }), 'deck', sh => {
    Object.assign(sh.uniforms, G, { uCov, uLow });
    sh.fragmentShader = sh.fragmentShader.replace('#include <common>', '#include <common>\nuniform sampler2D uDetail;uniform float uCov,uLow,uTime;uniform vec3 uSunE;').replace('#include <opaque_fragment>', `vec3 wp=cameraPosition+vRel;vec2 d1=vec2(uTime*.00022,uTime*.0001);
      vec2 g=wp.xz+(vec2(textureLod(uDetail,wp.zx/21000.,3.).g,textureLod(uDetail,wp.xz/17000.,3.).b)-.5)*1500.;      // soft rolls and folds, large ones first
      float a=textureLod(uDetail,g/38000.+d1*.3,3.5).r,b=textureLod(uDetail,g.yx/14000.-d1,3.5).g,c=textureLod(uDetail,g/4700.+d1*2.,3.).b,n=.5+((a-.5)*1.0+(b-.5)*.8+(c-.5)*.30);
      // Right under the layer, or looking along it, you see grey wool and no pattern: drawn sharp, the big folds would become long streaks
      float gap=abs(vRel.y),near=smoothstep(140.,1100.,gap)*smoothstep(.05,.42,gap/max(1.,length(vRel)));n=mix(.5+(n-.5)*.10,n,near);
      if(near<.98){float s=gap*5.+400.,m1=textureLod(uDetail,wp.xz/s/3.1+d1*4.,4.).g,m2=textureLod(uDetail,wp.zx/s/1.3-d1*6.,4.).r;n+=((m1-.5)*.16+(m2-.5)*.09)*(1.-near)*smoothstep(.10,.5,gap/max(1.,length(vRel)));}
      float al=smoothstep(1.02-uCov-.10,1.02-uCov+.16,n)*step(.01,uCov);float dist=length(vRel);
      vec3 under=uFogC*(1.16-.46*smoothstep(.38,.62,n))*mix(1.,.72,uLow),over=(uSunE*max(uSunDir.y,.02)*.30+skyAt(vec3(0.,1.,0.))*1.5)*(.62+.8*smoothstep(.36,.66,n));
      gl_FragColor=vec4(mix(under,over,step(${DECK}.,cameraPosition.y)),al*smoothstep(0.,160.,abs(vRel.y)+dist*.02));`);
  })); layer.frustumCulled = false; layer.renderOrder = 7.5; layer.visible = false; scene.add(layer);

  // ---- what falls: one box of drops that moves with you ----
  const N = { high: 9000, medium: 5000, low: 2400 }, MAXN = 9000, BOX = 22, r = rng(91), seed = new Float32Array(MAXN * 4); for (let i = 0; i < seed.length; i++) seed[i] = r();
  const fg = new THREE.InstancedBufferGeometry(); fg.setAttribute('position', new THREE.Float32BufferAttribute([-1, 0, 0, 1, 0, 0, 1, 1, 0, -1, 1, 0], 3)); fg.setIndex([0, 1, 2, 0, 2, 3]); fg.setAttribute('sd', new THREE.InstancedBufferAttribute(seed, 4)); fg.instanceCount = 0;
  const uOff = { value: new THREE.Vector3() }, uRun = { value: new THREE.Vector3() }, uKind = { value: 0 }, uAmt = { value: 0 }, uIn = { value: 0 }, uPix = { value: 0.0008 };
  // rooms you stand in, where nothing falls: up to six boxes. M: from a spot measured from the camera to the box, B: half its size
  const DRY = 6, uDry = { value: Array.from({ length: DRY }, () => new THREE.Matrix4()) }, uDryB = { value: Array.from({ length: DRY }, () => new THREE.Vector3()) }, uDryN = { value: 0 };
  const drops = new THREE.Mesh(fg, new THREE.ShaderMaterial({ transparent: true, depthWrite: false, side: THREE.DoubleSide, fog: false, uniforms: { ...U, uOff, uRun, uKind, uAmt, uIn, uPix, uDry, uDryB, uDryN },
    vertexShader: `attribute vec4 sd;uniform vec3 uOff,uRun;uniform float uKind,uIn,uTime,uPix;uniform mat4 uDry[6];uniform vec3 uDryB[6];uniform int uDryN;varying float a;varying vec2 q;void main(){vec3 p=(fract(sd.xyz+uOff)-.5)*${BOX}.;
      if(uKind>.5)p+=vec3(sin(uTime*1.3+sd.w*40.),0.,cos(uTime*1.1+sd.w*63.))*.35;vec3 run=uRun;float L=length(run);float rad=uKind>.5?.013+.020*sd.w:.0021;vec3 dir=L>1e-4?run/L:vec3(0.,-1.,0.);vec3 al=dir*max(L,rad*2.);
      vec3 sd2=cross(dir,normalize(p));float sl=length(sd2);sd2=sl>1e-3?sd2/sl:vec3(1.,0.,0.);float d=length(p);float px=d*max(.00085,uPix),w=max(rad,px);
      vec3 c=p+al*(position.y-.5)+sd2*position.x*w;q=vec2(position.x,position.y*2.-1.);a=(uKind>.5?.95:1.)*pow(rad/w,uKind>.5?.55:.7)*smoothstep(${BOX / 2}.,${BOX / 2 - 5}.,d)*smoothstep(uIn,uIn+1.2,d);a*=uKind>.5?1.:1./(1.+L*.6);
      for(int i=0;i<uDryN;i++){vec3 e=abs((uDry[i]*vec4(c,1.)).xyz)-uDryB[i];if(max(e.x,max(e.y,e.z))<0.)a=0.;}
      gl_Position=a<=0.?vec4(2.,2.,2.,1.):projectionMatrix*vec4(mat3(viewMatrix)*c,1.);}`,
    fragmentShader: `uniform vec3 uFogC;uniform float uKind,uAmt;varying float a;varying vec2 q;void main(){float k=uKind>.5?smoothstep(1.,.35,length(q)):(1.-q.x*q.x)*(1.-q.y*q.y);gl_FragColor=vec4(uFogC*(uKind>.5?1.9:2.3),a*k*uAmt);}` })); drops.frustumCulled = false; drops.renderOrder = 9.5; drops.visible = false; scene.add(drops);

  // ---- lightning ----
  const BN = 96, bp = new Float32Array(BN * 4 * 3), bg = new THREE.BufferGeometry(); bg.setAttribute('position', new THREE.BufferAttribute(bp, 3).setUsage(THREE.DynamicDrawUsage)); { const ix = []; for (let i = 0; i < BN; i++) ix.push(i * 4, i * 4 + 1, i * 4 + 2, i * 4 + 1, i * 4 + 3, i * 4 + 2); bg.setIndex(ix); }
  const bolt = new THREE.Mesh(bg, new THREE.MeshBasicMaterial({ color: new THREE.Color(1, 1, 1), transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, side: THREE.DoubleSide, fog: false })); bolt.frustumCulled = false; bolt.renderOrder = 7.6; bolt.visible = false; scene.add(bolt);
  function strike(cam) {
    const yaw = Math.atan2(-cam.matrixWorld.elements[8], -cam.matrixWorld.elements[10]) + (Math.random() - 0.5) * 2.4, D = 2200 + Math.random() * 5200, x0 = cam.position.x + Math.sin(yaw) * D, z0 = cam.position.z + Math.cos(yaw) * D, y1 = Math.max(0, env.height(x0, z0)), rx = Math.cos(yaw), rz = -Math.sin(yaw); let n = 0;
    const seg = (a, b, w) => { if (n >= BN) return; const dx = b[0] - a[0], dy = b[1] - a[1], l = Math.hypot(dx, dy) || 1, ux = -dy / l * w, uy = dx / l * w; [[a, 1], [a, -1], [b, 1], [b, -1]].forEach(([p, s], i) => { bp[(n * 4 + i) * 3] = x0 + rx * (p[0] + ux * s); bp[(n * 4 + i) * 3 + 1] = p[1] + uy * s; bp[(n * 4 + i) * 3 + 2] = z0 + rz * (p[0] + ux * s); }); n++; };
    const arm = (x, y, end, w, lean, depth) => { let p = [x, y]; const st = 34 + Math.random() * 14; while (p[1] > end && n < BN) { const q = [p[0] + (Math.random() - 0.5) * st * 1.7 + lean * st, p[1] - st * (0.6 + Math.random() * 0.8)]; seg(p, q, w); if (depth && Math.random() < 0.13) arm(q[0], q[1], Math.max(end, q[1] - 200 - Math.random() * 350), w * 0.45, (Math.random() - 0.5) * 1.8, 0); p = q; } };
    arm(0, DECK + 30, y1, 2 + D * 0.0008, (Math.random() - 0.5) * 0.3, 1); bp.fill(0, n * 12); bg.attributes.position.needsUpdate = true; const far = Math.exp(-3.9 / W.see * D * 0.5); bolt.material.color.setRGB(26 * far, 29 * far, 36 * far); flash = 1; claps.push([D / 343, clamp(1.15 - D / 9000, 0.25, 1), 1 + (Math.random() * 3 | 0)]);
  }

  // ---- wind: the same gusts for the same place and time, so it feels like air and not like noise ----
  const out = [0, 0, 0, 0];
  // How rough the air is here, from the weather itself: gusts, warm air rising on a sunny day, wind tumbling over hills, and the inside of cloud.
  const air = { hill: 0, heat: 0, at: [1e9, 0, 0], total: 0 };
  function roughAir(p, up) {
    if (Math.hypot(p[0] - air.at[0], p[2] - air.at[2]) > 60) { air.at[0] = p[0]; air.at[2] = p[2]; let lo = 1e9, hi = -1e9; for (let i = 0; i < 6; i++) { const a = i * 1.047, h = Math.max(0, env.height(p[0] + Math.cos(a) * 900, p[2] + Math.sin(a) * 900)); lo = Math.min(lo, h); hi = Math.max(hi, h); } air.hill = clamp((hi - lo) / 500, 0, 1.4); air.heat = env.isWater(p[0], p[2]) ? 0 : clamp(U.uSunDir.value.y * 1.3, 0, 1) * (1 - U.uNight.value) * (1 - (W.cover || 0)); }
    const mean = W.wind[0], hill = mean * 0.13 * air.hill * (1 - smooth(500, 2200, up)), heat = 0.75 * air.heat * smooth(20, 250, up) * (1 - smooth(1300, 2300, p[1])), cloud = (W.cover || 0) > 0.5 && Math.abs(p[1] - DECK) < THICK * 1.4 ? 1.1 + (W.bolt ? 2.6 : 0) : 0; return hill + heat + cloud;
  }
  // ---- wind shear: under a thunderstorm, or with really strong gusts, a column of cold air falls on the approach and spreads out along the ground.
  // First it pushes you up from the front, then it presses you down, then the wind comes from behind. Everyone in the sky gets the same one.
  const cell = { on: false, x: 0, z: 0, R: 850, A: 0, key: '' };
  function shearNow(p) {
    const bad = W.bolt || W.wind[1] > 4.6; if (!bad) { cell.on = false; return; } let a = null, bd = 9000; for (const q of AIRPORTS) { const d = Math.hypot(q.x - p[0], q.z - p[2]); if (d < bd) { bd = d; a = q; } } if (!a) { cell.on = false; return; }
    const slot = Math.floor(Date.now() / 6e5), r = rng((slot * 7919 + Math.round(a.len) * 31) >>> 0), key = slot + a.name + Math.round(a.x); if (key === cell.key) return; cell.key = key; const h1 = r(), h2 = r(), h3 = r(); cell.on = W.bolt ? h1 < 0.8 : h1 < 0.4;
    // on the side you land from: against the wind
    const wx = -Math.sin(W.wind[2] * Math.PI / 180), wz = Math.cos(W.wind[2] * Math.PI / 180), sg = a.dx * wx + a.dz * wz > 0 ? -1 : 1, al = sg * (a.len / 2 + 900 + h2 * 1500), ac = (h3 - 0.5) * 900; cell.x = a.x + a.dx * al - a.dz * ac; cell.z = a.z + a.dz * al + a.dx * ac; cell.A = W.bolt ? 15 : 10;
  }
  env.wind = (p, t) => {
    const [mean, gust, from] = W.wind, up = p[1] - Math.max(0, env.height(p[0], p[2])), k = (0.45 + 0.55 * smooth(0, 300, up)) * (above && W.cover ? 0.7 : 1), a = from * Math.PI / 180, rA = roughAir(p, up), g = gust * (0.35 + 0.65 * smooth(4, 90, up)) * (above ? 0.3 : 1) + rA, q = p[0] * 0.011 + p[2] * 0.009, h = p[1] * 0.013;
    const gx = Math.sin(q + t * 0.9) + 0.6 * Math.sin(q * 2.3 - t * 1.7 + h) + 0.35 * Math.sin(q * 5.1 + t * 3.1), gz = Math.sin(q * 0.8 - t * 0.7 + 2) + 0.6 * Math.sin(q * 2.9 + t * 1.3 + 1) + 0.35 * Math.sin(q * 4.7 - t * 2.7), gy = Math.sin(q * 1.4 + t * 0.6 + 4) + 0.7 * Math.sin(q * 3.7 - t * 2.1 + h * 2);
    out[0] = -Math.sin(a) * mean * k + gx * g * 0.5; out[1] = gy * g * 0.42 * smooth(3, 60, up); out[2] = Math.cos(a) * mean * k + gz * g * 0.5; out[3] = (Math.sin(q * 1.9 + t * 1.6 + 1.3) + 0.6 * Math.sin(q * 4.3 - t * 2.9)) * g * 0.05 * smooth(3, 40, up);
    // short sharp bumps on top of the long swells
    { const b = g * 0.2 * smooth(3, 40, up); out[0] += Math.sin(q * 13 + t * 4.1) * b * 0.6; out[1] += (Math.sin(q * 17 - t * 5.3 + h * 5) + 0.7 * Math.sin(q * 29 + t * 7.7)) * b * 0.7; } air.total = g;
    if (cell.on) { const dx = p[0] - cell.x, dz = p[2] - cell.z, r = Math.hypot(dx, dz) / cell.R; if (r < 3) { const e = Math.exp(-r * r), low = 1 - smooth(120, 700, up); const vr = cell.A * 1.9 * r * e * low / Math.max(r * cell.R, 1); out[0] += dx * vr; out[2] += dz * vr; out[1] -= cell.A * 0.62 * e * smooth(5, 220, up) * (1 - smooth(900, 1700, up)); } }
    return out;
  };

  const light = () => { const c = above ? 0 : W.cover || 0; gfx.setSky({ cover: c * (W.cover === 1 ? 1 : 0.86), light: above ? 1 : W.light || 1, fog: id === 'fog' || W.foggy ? 1 : 0 }); gfx.setTime(gfx.time); };
  function set(n, quick) {
    id = WEATHER[n] ? n : 'fair'; W = WEATHER[id]; above = false; terrain.setPuffs(W.puffs ?? 1); U.uCloudP.value.w = (W.cover || 0) > 0.9 ? 0 : 0.72 * (id === 'cloudy' ? 0.5 : 1); if (quick) { wetNow = W.wet || 0; snowNow = W.snow || 0; fallNow = W.rain || W.snow || 0; murk = W.see ? 3 / W.see : 0; } light();
  }
  let tick = 0, carried = 0; const mCam = new THREE.Matrix4(); const cv = new THREE.Vector3(), lastC = new THREE.Vector3(), off = [0, 0, 0]; let had = false;
  function update(dt, cam, vel, inside, wash = 0, rooms = null) {
    clock += dt; tick -= dt; if (tick < 0) { tick = 2; shearNow([cam.position.x, cam.position.y, cam.position.z]); } const y = cam.position.y, hi = (W.cover || 0) > 0.5; if (hi && (above ? y < DECK - 25 : y > DECK + 25)) { above = !above; light(); }
    const k = 1 - Math.exp(-dt / 2.5); wetNow += ((W.wet || 0) - wetNow) * k * 0.4; snowNow += ((W.snow || 0) - snowNow) * k * 0.4; fallNow += ((above ? 0 : W.rain || W.snow || 0) - fallNow) * Math.min(1, k * 3); G.uWet.value = Math.max(wetNow, env.hose ? 0.6 : 0); G.uSnow.value = snowNow; env.wet = G.uWet.value > 0.35; env.grip = snowNow > 0.4 ? 0.42 : env.wet ? 0.62 : 1;
    // the murk, and the white-out inside the grey layer
    const inCloud = hi ? 1 - smooth(THICK * 0.35, THICK, Math.abs(y - DECK)) : 0, want = above ? 0 : W.see ? 3.0 / W.see : 0; murk += (want - murk) * k; const f = U.uFog.value; f.set(Math.max(murk, inCloud * 0.022 * (W.cover || 0)), inCloud > 0.02 ? 9000 : W.low || 2400, 0, 0); if (f.x < 2e-6) f.x = 0;
    uCov.value = W.cover ? (W.cover === 1 ? 1.25 : 0.62) : 0; uLow.value = W.bolt ? 1 : 0; layer.visible = !!W.cover; layer.position.set(cam.position.x, DECK, cam.position.z);
    // drops: fall and wind, seen from a moving camera
    const kind = snowNow > 0.4 && !W.rain ? 1 : 0, fall = kind ? 1.3 : 8.5, wd = env.wind([cam.position.x, cam.position.y, cam.position.z], clock); cv.copy(cam.position).sub(lastC); lastC.copy(cam.position); const jump = cv.length() > 40 || !had || dt <= 0; had = true;
    const D = [wd[0] * dt, -fall * dt, wd[2] * dt]; for (let i = 0; i < 3; i++) { off[i] += (D[i] - (jump ? 0 : cv.getComponent(i))) / BOX; off[i] -= Math.floor(off[i]); } uOff.value.set(off[0], off[1], off[2]); const shut = kind ? 0.006 : 0.02, lim = 2.2; uRun.value.set(wd[0] - vel[0], -fall - vel[1], wd[2] - vel[2]).multiplyScalar(shut); if (uRun.value.length() > lim) uRun.value.setLength(lim);
    { const n = rooms ? Math.min(DRY, rooms.length) : 0; for (let i = 0; i < n; i++) { uDry.value[i].copy(rooms[i].m).multiply(mCam.makeTranslation(cam.position.x, cam.position.y, cam.position.z)); uDryB.value[i].copy(rooms[i].b); } uDryN.value = n; }
    uKind.value = kind; uAmt.value = Math.min(1, fallNow * 1.6) * (1 - 0.6 * smooth(110, 330, Math.hypot(vel[0], vel[1], vel[2])));      // very fast, you pass each drop too quickly to see much of it
    uPix.value = 1.7 * Math.tan(cam.fov * Math.PI / 360) / (gfx.info.h || 900);      // never thinner than a dot and a half: a thinner line breaks up into dashes
    uIn.value = inside ? 1.6 : 0.3; drops.visible = fallNow > 0.02; fg.instanceCount = Math.round((N[Object.keys(N).find(n => gfx.level === gfx.LEVELS[n])] || 2600) * clamp(0.25 + fallNow * 0.75, 0, 1));
    // rain on the glass: what the air that blows over it does to the drops
    { const v = Math.max(Math.hypot(vel[0] - wd[0], vel[1], vel[2] - wd[2]), wash); gfx.drop.value = inside && !kind ? fallNow : 0; carried = (carried + dt * Math.min(5, 0.4 + v * 0.036)) % 900; gfx.blow.value.set(1 - smooth(11, 27, v), smooth(9, 24, v), smooth(35, 230, v), carried); }
    // lightning now and then, thunder when the sound gets here
    if (W.bolt && !above && (next -= dt) < 0) { next = 5 + Math.random() * 11; strike(cam); } if (flash > 0) flash = Math.max(0, flash - dt * 2.6); bolt.visible = flash > 0.55 || (flash > 0.25 && flash < 0.4); U.uFogC.value.copy(gfx.fogC).multiplyScalar(1 + flash * 0.9);
    for (let i = claps.length - 1; i >= 0; i--) if ((claps[i][0] -= dt) < 0) { audio.shot('thunder' + claps[i][2], claps[i][1], 0.85 + Math.random() * 0.25); claps.splice(i, 1); }
    audio.weather(kind ? 0 : fallNow, inside || !!(rooms && rooms.length));
  }
  return { set, update, strike, cell, get rough() { return air.total; }, get fall() { return W.rain ? fallNow : 0; }, get id() { return id; }, get above() { return above; }, get wind() { return W.wind; } };
}

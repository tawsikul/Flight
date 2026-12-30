// The real Earth. The whole planet is there, but only the part around the plane is on the device: squares of ground
// load as you come near, each one splitting into four sharper ones while you get closer.
import * as THREE from 'https://cdnjs.cloudflare.com/ajax/libs/three.js/0.160.0/three.module.min.js';
import { SMALL, wrap } from './pics.js';
import { U, mod, SOFT, ISLAND } from './gfx.js';
import { G } from './terrain.js';
import { hem, HANGS, HEM_GLSL } from './cells.js';
import { swap } from './world.js';

const RAD = Math.PI / 180, ROUND = 40075016.7, clamp = (x, a, b) => (x < a ? a : x > b ? b : x), smooth = (a, b, x) => { const t = clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); };
export const X_ = lon => (lon + 180) / 360, Y_ = lat => (1 - Math.asinh(Math.tan(lat * RAD)) / Math.PI) / 2, lonOf = X => X * 360 - 180, latOf = Y => Math.atan(Math.sinh(Math.PI * (1 - 2 * Y))) / RAD;
export const metres = (la1, lo1, la2, lo2) => { const a = Math.sin((la2 - la1) * RAD / 2) ** 2 + Math.cos(la1 * RAD) * Math.cos(la2 * RAD) * Math.sin((lo2 - lo1) * RAD / 2) ** 2; return 12742000 * Math.asin(Math.sqrt(a)); };
const TOUCH = typeof matchMedia !== 'undefined' && matchMedia('(pointer:coarse)').matches;      // tablets and phones have less memory
const DEM = 512, H0 = 1000, HK = 6, DEEP = 12;

// ---- the helpers that work beside the game ----
function makeStaff(n) {
  let id = 0, staff = [], local = null; const wait = new Map(), queue = [];
  try { for (let i = 0; i < n; i++) { const w = new Worker(new URL('./earthwork.js', import.meta.url), { type: 'module' }); const o = { w, busy: 0 }; w.onmessage = e => { const { id, r, bad } = e.data, j = wait.get(id); if (!j) return; wait.delete(id); o.busy--; bad === undefined ? j.ok(r) : j.no(new Error(bad)); next(); }; w.onerror = () => { local = local || import('./earthwork.js'); for (const [k, j] of [...wait]) if (j.o === o) { wait.delete(k); o.busy = 0; run(j, null); } staff = staff.filter(q => q !== o); }; staff.push(o); } } catch (e) { local = import('./earthwork.js'); staff = []; }
  function run(j, o) { if (!o) { (local = local || import('./earthwork.js')).then(M => M.work(j.job, j.args)).then(j.ok, j.no); return; } o.busy++; j.o = o; const k = ++id; wait.set(k, j); o.w.postMessage({ id: k, job: j.job, args: j.args }); }
  function next() { while (queue.length) { let b = null; for (const o of staff) if (o.busy < 6 && (!b || o.busy < b.busy)) b = o; if (!b && staff.length) return; queue.sort((p, q) => q.pri - p.pri); const j = queue.shift(); if (j.drop && j.drop()) { j.no(new Error('dropped')); continue; } run(j, b); } }
  return { ask(job, args, pri = 0, drop) { return new Promise((ok, no) => { queue.push({ job, args, pri, drop, ok, no }); next(); }); }, get waiting() { return queue.length + wait.size; } };
}

export function makeEarth(gfx) {
  const { scene } = gfx, staff = makeStaff(Math.min(3, Math.max(1, (navigator.hardwareConcurrency || 4) - 2)));
  const A = { lat: 0, lon: 0, X: 0.5, Y: 0.5, k: ROUND }; let on = false, stamp = 0, frame = 0, era = 0;
  // from the map to metres around the anchor and back. x is east, z is south
  const toX = X => (X - A.X) * A.k, toZ = Y => (Y - A.Y) * A.k, mX = x => A.X + x / A.k, mY = z => A.Y + z / A.k;

  // ---- ground heights ----
  const dem = new Map(), demKey = (z, x, y) => z * 1e10 + x * 1e5 + y;
  function demTile(z, x, y, pri = 5) {
    const n = 2 ** z; if (y < 0 || y >= n) return null; x = ((x % n) + n) % n; const k = demKey(z, x, y); let t = dem.get(k); if (!t) { t = { k, h: null, done: false, used: frame }; dem.set(k, t); const e = era; t.wait = staff.ask('dem', [z, x, y], pri + 100, () => (era !== e && z > 8) || frame - t.used > 400).then(h => { t.h = h; t.done = true; }, () => { t.done = true; t.bad = true; setTimeout(() => dem.delete(k), 5000); }); } t.used = frame; return t;
  }
  const peek = (z, x, y) => { const n = 2 ** z, t = dem.get(demKey(z, ((x % n) + n) % n, y)); if (t) t.used = frame; return t && t.h; };
  function level(z, X, Y) {              // height at one level of detail, or null if that square is not here yet
    const n = 2 ** z * DEM, gx = X * n - 0.5, gy = Y * n - 0.5, i = Math.floor(gx), j = Math.floor(gy), u = gx - i, v = gy - j, tx = Math.floor(i / DEM), ty = Math.floor(j / DEM), T = peek(z, tx, ty), a = i - tx * DEM, b = j - ty * DEM; if (!T) return null;
    if (a < DEM - 1 && b < DEM - 1) { const o = b * DEM + a; return ((T[o] * (1 - u) + T[o + 1] * u) * (1 - v) + (T[o + DEM] * (1 - u) + T[o + DEM + 1] * u) * v) / HK - H0; }
    const get = (p, q) => { const s = Math.floor(p / DEM), t = Math.floor(q / DEM), W = s === tx && t === ty ? T : peek(z, s, t); return W ? W[(q - t * DEM) * DEM + p - s * DEM] : T[Math.min(b, DEM - 1) * DEM + Math.min(a, DEM - 1)]; };
    return ((get(i, j) * (1 - u) + get(i + 1, j) * u) * (1 - v) + (get(i, j + 1) * (1 - u) + get(i + 1, j + 1) * u) * v) / HK - H0;
  }
  const rawAt = (X, Y) => { for (let z = DEEP; z >= 5; z--) { const h = level(z, X, Y); if (h !== null) return h; } return 0; };
  // flat places (runways) push the ground into shape. shape(x, z, h) gives the final height
  let shape = null, pins = null; const groundAt = (x, z) => { const h = Math.max(0, rawAt(mX(x), mY(z))); return shape ? shape(x, z, h) : h; };

  // ---- squares of ground ----
  const Q = gfx.level.q > 1 ? 56 : 40, W = Q + 3, pos = new Float32Array(W * W * 3), idx = [];
  for (let j = 0; j < W; j++) for (let i = 0; i < W; i++) { const o = (j * W + i) * 3, e = i === 0 || j === 0 || i === W - 1 || j === W - 1; pos[o] = clamp(i - 1, 0, Q) / Q; pos[o + 1] = e ? 1 : 0; pos[o + 2] = clamp(j - 1, 0, Q) / Q; }
  for (let j = 0; j < W - 1; j++) for (let i = 0; i < W - 1; i++) { const a = j * W + i, b = a + 1, c = a + W, d = c + 1; idx.push(a, c, b, b, c, d); }
  const hm = hem(W, pos, idx), more = (a, k) => { const o = new a.constructor(a.length + hm.dup.length * k); o.set(a); hm.dup.forEach((i, j) => { for (let q = 0; q < k; q++) o[a.length + j * k + q] = a[i * k + q]; }); return o; };
  const aPos = new THREE.BufferAttribute(new Float32Array(hm.pos), 3), aIdx = new THREE.BufferAttribute(new Uint16Array(idx), 1), field = { value: null }, wood = { value: null }, close = { value: null }, waves = { value: null }, blank = new THREE.DataTexture(new Uint8Array([90, 100, 80, 255]), 1, 1); blank.needsUpdate = true;
  const maker = tex => { const m = new THREE.MeshLambertMaterial({ map: tex, polygonOffset: true, polygonOffsetFactor: 6, polygonOffsetUnits: 60 }); m.userData.box = { value: new THREE.Vector4(1, 0, 0, 0) }; m.userData.pic = { value: new THREE.Vector3(1, 0, 0) }; return mod(m, 'earth', sh => {
    SOFT(sh); Object.assign(sh.uniforms, G, { uBox: m.userData.box, uPic: m.userData.pic, tClose: close, tWave: waves, tWood: wood });
    sh.vertexShader = sh.vertexShader.replace('#include <common>', '#include <common>\nattribute float hgt;attribute vec4 nrm;uniform vec4 uBox;varying vec4 vNw;varying vec2 vUvE;').replace('#include <begin_vertex>', 'vec3 transformed=vec3(position.x,hgt-' + HANGS + '*uBox.y,position.z);vNw=vec4(nrm.xyz,nrm.w);vUvE=position.xz;').replace('#include <logdepthbuf_vertex>', HEM_GLSL + '#include <logdepthbuf_vertex>');
    sh.fragmentShader = sh.fragmentShader.replace('#include <common>', `#include <common>
      uniform sampler2D uDetail,tWave,tWood;uniform highp sampler2DArray tClose;uniform float uWet,uSnow,uTime;uniform vec4 uBox;uniform vec3 uPic;uniform vec3 uSunE;varying vec4 vNw;varying vec2 vUvE;vec3 gN;float gWater,gSn;`)
      .replace('#include <map_fragment>', `
      vec3 wp=cameraPosition+vRel;float dist=length(vRel);gN=normalize(vNw.xyz);vec2 pu=vUvE*uPic.x+uPic.yz,q=pu*512.;vec2 dx=dFdx(q),dy=dFdy(q);
      vec4 pic=texture2D(map,pu);vec3 img=pic.rgb;img=img*1.12/(1.+img*.75);      // tame the blown-out sand and roofs
      float lum=dot(img,vec3(.3,.59,.11)),soft=smoothstep(.75,.18,sqrt(max(dot(dx,dx),dot(dy,dy))));      // soft: how far one dot of the picture is stretched
      float flatK=smoothstep(.9965,.9997,gN.y),bl=(img.b-img.r)/(img.r+img.b+.004);gWater=clamp(vNw.w+smoothstep(.16,.42,bl)*smoothstep(.105,.055,lum)*flatK+smoothstep(.97,.82,pic.a),0.,1.);
      vec2 gx=dFdx(wp.xz),gy=dFdy(wp.xz);vec3 big=texture2D(uDetail,wp.xz/610.).rgb,mid=vec3(.5),fine=vec3(.5);if(dist<5000.)mid=textureGrad(uDetail,wp.xz/47.,gx/47.,gy/47.).rgb;if(dist<260.)fine=textureGrad(uDetail,wp.xz/3.7,gx/3.7,gy/3.7).rgb;
      float midK=1.-smoothstep(700.,4200.,dist),nearK=1.-smoothstep(30.,240.,dist),green=smoothstep(.015,.16,(img.g-max(img.r,img.b)*.96)/(lum+.02)),dark=smoothstep(.075,.03,lum)*green;
      vec3 col=img;
      if(soft>.01&&dist<4200.){      // give the soft picture a grain: tree tops where it is dark green, tufts and furrows elsewhere
        float k=soft*midK*(1.-gWater);vec3 wd=textureGrad(tWood,wp.xz/420.,gx/420.,gy/420.).rgb;float wl=dot(wd,vec3(.3,.6,.1))/.055;col*=mix(1.,clamp(wl,.35,1.9),k*dark*.8);col*=mix(1.,.55+.9*mix(mid.r,mid.g,.5),k*(1.-dark)*.75); }
      col*=mix(1.,.62+.76*fine.r,nearK*(1.-gWater)*.8);
      float cK=(1.-smoothstep(28.,120.,dist))*(1.-gWater)*soft;if(uQ<.5)cK=0.;if(cK>.004){vec2 cu=wp.xz/3.2,cx=gx/3.2,cy=gy/3.2;float so=(1.-green)*.9,wk=dark;vec4 A=textureGrad(tClose,vec3(cu,0.),cx,cy),B=vec4(0.),D=vec4(0.);if(so>.01)B=textureGrad(tClose,vec3(cu*.8+.13,1.),cx*.8,cy*.8);if(wk>.01)D=textureGrad(tClose,vec3(cu.yx,2.),cx.yx,cy.yx);
        vec3 h=vec3(A.a*.8+.25,B.a,D.a)*.8+vec3(1.,so,wk*1.1)*1.5;h*=step(.01,vec3(1.,so,wk));float mh=max(h.x,max(h.y,h.z))-.22;h=max(h-mh,0.);h/=dot(h,vec3(1.));vec3 dt=(A.rgb*h.x+B.rgb*h.y+D.rgb*h.z)*2.38;col*=mix(vec3(1.),dt*dt*.35+dt*.65,cK*.9); }
      float edge=(mid.r-.5)*.5+(big.g-.5)*.4;gSn=smoothstep(.0,.9,uSnow*1.25-(1.-smoothstep(.35,.8,gN.y))*.9-abs(edge)*.5-(mid.b-.5)*.8*(1.-uSnow*.4))*smoothstep(.0,.2,uSnow)*(1.-gWater);col=mix(col,vec3(.80,.84,.90)*(.9+.2*mid.g),gSn);
      col*=mix(1.,.66,uWet*(1.-gSn)*(1.-gWater));diffuseColor.rgb=col;`)
      .replace('#include <normal_fragment_maps>', `{vec3 n=gN;n.xz*=.85;n.xz+=(vec2(mid.r,mid.g)-.5)*.26*midK*soft*(1.-gWater)+(vec2(fine.r,fine.g)-.5)*.5*nearK*(1.-gWater);normal=normalize((viewMatrix*vec4(normalize(n),0.)).xyz);}`)
      .replace('#include <opaque_fragment>', `
      if(gWater>.01){      // water: sky in it, ripples and the sun's glitter
        vec3 v=-vRel/dist;vec3 a=texture2D(tWave,wp.xz/61.+vec2(.013,.008)*uTime).xyz,b=texture2D(tWave,wp.zx/23.+vec2(-.03,.021)*uTime).xyz,c=texture2D(tWave,wp.xz/340.+vec2(.004,-.003)*uTime).xyz;float f1=1.-smoothstep(150.,2500.,dist),f2=1.-smoothstep(40.,500.,dist),f3=1.-smoothstep(1500.,16000.,dist);
        float calm=mix(.34,1.,clamp(vNw.w,0.,1.));vec2 s=((a.xy-.5)*.30*f1+(b.xy-.5)*.22*f2+(c.xy-.5)*.18*f3)*calm;vec3 n=normalize(vec3(-s.x,1.,-s.y));float nv=max(dot(n,v),.02),fr=.02+.98*pow(1.-nv,5.);fr*=mix(.72,1.,f1);vec3 r=reflect(-v,n);r.y=abs(r.y)+.01;
        float sh=cloudShade(wp);vec3 light=uSunE*sh*max(uSunDir.y,0.)/3.14159+skyAt(vec3(0.,1.,0.))*.9;vec3 body=min(img,vec3(.16))*.8*light;vec3 h=normalize(uSunDir+v);float nh=max(dot(n,h),0.),ro=mix(.0016,.012,1.-f1);float D=ro/(3.14159*pow(nh*nh*(ro-1.)+1.,2.));
        vec3 w=mix(body,skyAt(normalize(r)),fr)+uSunE*sh*min(D*.05*(.02+.98*pow(1.-max(dot(h,v),0.),5.)),6.)*step(0.,uSunDir.y);outgoingLight=mix(outgoingLight,w,gWater); }
      #include <opaque_fragment>`);
  }); };

  let own = 0;      // how many pictures lie on the graphics chip
  const nodes = new Map(), group = new THREE.Group(); group.matrixAutoUpdate = false; group.visible = false; scene.add(group);
  const MAXZ = 17, key = (z, x, y) => z * 1e12 + x * 1e6 + y;
  function node(z, x, y) { const k = key(z, x, y); let n = nodes.get(k); if (!n) { n = { k, z, x, y, X: x / 2 ** z, Y: y / 2 ** z, w: 1 / 2 ** z, mesh: null, ready: false, asked: false, none: false, more: true, lo: 0, hi: 0, used: 0, at: -1, x0: 0, z0: 0, s: 1, tries: 0, need: -1e9 }; nodes.set(k, n); } return n; }
  const put = n => { if (n.at === stamp) return; n.at = stamp; n.x0 = toX(n.X); n.z0 = toZ(n.Y); n.s = n.w * A.k; if (n.mesh) { n.mesh.matrixWorld.set(n.s, 0, 0, n.x0, 0, 1, 0, 0, 0, 0, n.s, n.z0, 0, 0, 0, 1); n.mesh.matrix.copy(n.mesh.matrixWorld); n.mesh.material.userData.box.value.set(n.s, Math.max(6, n.s * 0.02), 0, 0); } };
  // shape one square: heights and the way each spot faces
  function sculpt(n) {
    const zd = clamp(n.z - 2, 0, DEEP), h = new Float32Array(W * W), nr = new Int8Array(W * W * 4), E = Q + 2, P = new Float32Array((Q + 3) * (Q + 3)), step = n.w / Q, dm = n.w * A.k / Q; put(n); let lo = 1e9, hi = -1e9, low = false;
    for (let j = -1; j <= Q + 1; j++) for (let i = -1; i <= Q + 1; i++) { const X = n.X + i * step, Y = n.Y + j * step; let q = level(zd, X, Y); if (q === null) q = rawAt(X, Y); q = Math.max(0, q); if (shape) q = shape(toX(X), toZ(Y), q); P[(j + 1) * (E + 1) + i + 1] = q; }
    for (let j = 0; j < W; j++) for (let i = 0; i < W; i++) { const a = clamp(i - 1, 0, Q) + 1, b = clamp(j - 1, 0, Q) + 1, o = b * (E + 1) + a, q = P[o], t = j * W + i; h[t] = q; if (q < lo) lo = q; if (q > hi) hi = q; const sx = (P[o - 1] - P[o + 1]) / (2 * dm), sz = (P[o - E - 1] - P[o + E + 1]) / (2 * dm), l = 127 / Math.hypot(sx, 1, sz); nr[t * 4] = sx * l; nr[t * 4 + 1] = l; nr[t * 4 + 2] = sz * l; nr[t * 4 + 3] = q <= 0.001 && P[o - 1] <= 0.001 && P[o + 1] <= 0.001 && P[o - E - 1] <= 0.001 && P[o + E + 1] <= 0.001 ? 127 : 0; }
    // big squares have few corners, so a runway could end up under the slope between two of them: push those corners down below everything that is paved
    if (pins) pins(n.x0, n.z0, n.x0 + n.s, n.z0 + n.s, (x, z, y) => {
      const u = (x - n.x0) / dm, v = (z - n.z0) / dm; if (u < 0 || v < 0 || u > Q || v > Q) return; const i = Math.min(Q - 1, u | 0), j = Math.min(Q - 1, v | 0), a = u - i, b = v - j, o = (j + 1) * W + i + 1, up = a + b <= 1, h0 = up ? h[o] : h[o + W + 1], g = up ? h0 + (h[o + 1] - h0) * a + (h[o + W] - h0) * b : h0 + (h[o + W] - h0) * (1 - a) + (h[o + 1] - h0) * (1 - b), e = g - y + 0.045 + Math.min(1.5, dm * 0.003); if (e <= 0) return;
      h[up ? o : o + W + 1] -= e; h[o + 1] -= e; h[o + W] -= e; low = true; });
    if (low) for (let j = 0; j < W; j++) for (let i = 0; i < W; i++) if (!i || !j || i === W - 1 || j === W - 1) h[j * W + i] = h[clamp(j, 1, W - 2) * W + clamp(i, 1, W - 2)];
    n.lo = lo; n.hi = hi; return [h, nr];
  }
  function build(n) {
    const [h, nr] = sculpt(n), g = new THREE.BufferGeometry(); g.setAttribute('position', aPos); g.setAttribute('normal', aPos); g.setAttribute('uv', aUv); g.setAttribute('hgt', new THREE.BufferAttribute(more(h, 1), 1)); g.setAttribute('nrm', new THREE.BufferAttribute(more(nr, 4), 4, true)); g.setIndex(aIdx);
    const m = new THREE.Mesh(g, maker(n.tex)); m.matrixAutoUpdate = false; m.matrixWorldAutoUpdate = false; m.frustumCulled = false; m.receiveShadow = true; m.renderOrder = 5; m.visible = false; m.name = 'earth'; if (n.pic) m.material.userData.pic.value.fromArray(n.pic); group.add(m); n.mesh = m; n.at = -1; put(n);
  }
  const aUv = new THREE.BufferAttribute(new Float32Array(hm.pos.length / 3 * 2), 2);
  function reshape(test) { for (const n of nodes.values()) if (n.mesh && test(n)) { const [h, nr] = sculpt(n), a = n.mesh.geometry.attributes; a.hgt.array.set(more(h, 1)); a.nrm.array.set(more(nr, 4)); a.hgt.needsUpdate = a.nrm.needsUpdate = true; } }
  const fresh = [];                  // pictures that have arrived and wait for their turn to go to the graphics chip
  function ask(n, pri) {
    n.pri = pri; if (n.asked || n.none) return; n.asked = true; const zd = clamp(n.z - 2, 0, DEEP), k = 2 ** zd, e = 1.5 / (k * DEM), ts = []; for (const Y of [n.Y - e, n.Y + n.w + e]) for (const X of [n.X - e, n.X + n.w + e]) { const t = demTile(zd, Math.floor(X * k), Math.floor(Y * k), pri); if (t && !ts.includes(t)) ts.push(t); }
    const e0 = era, job = { ask: staff.ask('img', [n.z, n.x, n.y, SMALL.on], pri, () => (era !== e0 || frame - n.used > 240) && n.z > 7) }; Promise.all([job.ask, ...ts.map(t => t.wait)]).then(([r]) => { if (r && !r.im) throw 0; /* Safari can lose a picture on its way from the helper: ask again */ return [r]; }).then(([r]) => { if (!r) { n.none = true; return; } n.more = r.more; fresh.push([n, r.im]); }, () => { n.asked = false; n.tries++; if (n.tries > 4) { n.asked = true; setTimeout(() => { n.asked = false; n.tries = 0; }, 20000); } });
  }
  function admit(most) {
    let c = 0; fresh.sort((a, b) => b[0].pri - a[0].pri); while (fresh.length && c < most) { const [n, im] = fresh.shift(); if (n.ready) { im.close && im.close(); continue; } const tight = !!im.sizes, t = tight ? wrap(im, true) : new THREE.Texture(im); t.colorSpace = THREE.SRGBColorSpace; t.flipY = false; if (tight) t.wrapS = t.wrapT = THREE.ClampToEdgeWrapping; t.anisotropy = gfx.level.aniso >= 8 ? 8 : gfx.level.aniso; t.generateMipmaps = !tight; t.minFilter = THREE.LinearMipmapLinearFilter; t.needsUpdate = true; n.tex = t; gfx.renderer.initTexture(t); if (im.close) im.close(); if (!tight) { t.image = null; t.source.data = { width: 512, height: 512 }; } build(n); n.ready = true; own++; c++; }
  }
  // no picture for this square (open sea next to a coast): it takes its corner of the bigger picture above it, so the squares beside it can still get sharper
  function borrow(q, n) { const o = n.from || n, p = n.pic || [1, 0, 0]; q.from = o; o.lent = (o.lent || 0) + 1; q.pic = [p[0] / 2, p[1] + (q.x & 1) * p[0] / 2, p[2] + (q.y & 1) * p[0] / 2]; q.tex = o.tex; q.more = q.z < 12; build(q); q.ready = true; }
  function forget(n) { if (n.from) { n.from.lent--; n.tex = n.from = null; } if (n.mesh) { group.remove(n.mesh); n.mesh.geometry.dispose(); n.mesh.material.dispose(); n.mesh = null; } if (n.tex) { n.tex.dispose(); n.tex = null; own--; } nodes.delete(n.k); }

  // ---- choose the squares to draw ----
  const fr = new THREE.Frustum(), pm = new THREE.Matrix4(), box = new THREE.Box3(), list = []; let split = 1.25, shown = 0, best = 0, missing = 0;
  function update(cam) {
    if (!on) return; frame++; admit(gfx.level.q > 1 ? 3 : 2); pm.multiplyMatrices(cam.projectionMatrix, cam.matrixWorldInverse); fr.setFromProjectionMatrix(pm); const p = cam.position, g = groundAt(p.x, p.z), hi = Math.max(0, p.y - g), H = gfx.info.h || 800, pix = 2 * Math.tan(cam.fov * RAD / 2) / H; split = clamp(1 / (512 * 1.5 * pix) * (gfx.level.q > 1 ? 1 : 0.7), 0.85, 5); const reach = Math.min(420000, 60000 + 3570 * Math.sqrt(p.y + 50) * 1.05);
    const cap = SMALL.on ? (gfx.level.q > 1 ? 250 : 150) : gfx.level.q > 1 ? (TOUCH ? 112 : 210) : TOUCH ? 72 : 90, room = own + fresh.length + staff.waiting < cap * 0.92;
    for (const n of list) if (n.mesh) n.mesh.visible = false; list.length = 0; shown = best = missing = 0; const drop = d => d * d * U.uCurve.value;
    const go = n => {
      put(n); n.used = frame; const dx = Math.max(n.x0 - p.x, 0, p.x - n.x0 - n.s), dz = Math.max(n.z0 - p.z, 0, p.z - n.z0 - n.s), flat = Math.hypot(dx, dz), up = n.ready ? Math.max(0, p.y - n.hi) : Math.max(0, hi), d = Math.hypot(flat, up * 0.9); if (flat > reach) return;
      const lo = n.ready ? n.lo : -100, top = n.ready ? n.hi : 9000, far = flat + n.s * 1.42; box.min.set(n.x0, lo - drop(far) - 60, n.z0); box.max.set(n.x0 + n.s, top + 5, n.z0 + n.s); const see = fr.intersectsBox(box), pri = n.s / (d + n.s * 0.15) * (see ? 3 : 1) + (n.z < 9 ? 20 : 0);
      if (see) n.need = frame; if (!n.ready) { if (see || room || n.z < 9) ask(n, pri); if (see) missing++; return; }
      if (d < n.s * split && n.more && n.z < MAXZ) { const c = [0, 1, 2, 3].map(i => node(n.z + 1, n.x * 2 + (i & 1), n.y * 2 + (i >> 1))); let all = true, no = 0; for (const q of c) { if (q.none) { no++; if (!q.ready) { q.used = frame; borrow(q, n); } } else if (!q.ready) { all = false; } } if (no === 4 && n.z >= 12) n.more = false; else if (all) { if (see) for (const q of c) q.need = frame; for (const q of c) go(q); return; } else if (see || room) for (const q of c) { q.used = frame; if (see) q.need = frame; if (!q.ready) { ask(q, n.s / 2 / (d + n.s * 0.1) * (see ? 3 : 1)); if (see) missing++; } } }
      if (see) { n.mesh.visible = true; list.push(n); shown++; best = Math.max(best, n.z); }
    };
    const z = 7, k = 2 ** z, r = reach / A.k; for (let y = Math.floor((mY(p.z) - r) * k); y <= Math.floor((mY(p.z) + r) * k); y++) for (let x = Math.floor((mX(p.x) - r) * k); x <= Math.floor((mX(p.x) + r) * k); x++) if (y >= 0 && y < k) go(node(z, ((x % k) + k) % k, y));
    // always know the ground right under the plane, and roughly for a long way ahead
    if (frame % 20 === 1) { const q = 2 ** DEEP, cx = mX(p.x) * q, cy = mY(p.z) * q; for (let j = -1; j < 2; j++) for (let i = -1; i < 2; i++) if (Math.abs(cx - Math.floor(cx) - 0.5 - i) < 0.85 && Math.abs(cy - Math.floor(cy) - 0.5 - j) < 0.85) demTile(DEEP, Math.floor(cx) + i, Math.floor(cy) + j, 60); const w = 2 ** 8, ax = mX(p.x) * w, ay = mY(p.z) * w; for (let j = -1; j < 2; j++) for (let i = -1; i < 2; i++) demTile(8, Math.floor(ax) + i, Math.floor(ay) + j, 40); }
    // let go of what has not been needed for the longest time
    if (frame % 15 === 0) { if (own > cap) { const busy = new Set(); for (const n of nodes.values()) if (n.ready) busy.add(key(n.z - 1, n.x >> 1, n.y >> 1)); const L = [...nodes.values()].filter(n => n.ready && !n.lent && n.z > 8 && !busy.has(n.k) && frame - n.need > 45).sort((a, b) => a.need - b.need || b.z - a.z); for (let i = 0; i < Math.min(L.length, own - cap); i++) forget(L[i]); } if (nodes.size > 1500) for (const n of nodes.values()) if (!n.ready && frame - n.used > 600) nodes.delete(n.k); const D = [...dem.values()].filter(t => t.done); if (D.length > 46) { D.sort((a, b) => a.used - b.used); for (let i = 0; i < D.length - 46; i++) if (frame - D[i].used > 120) dem.delete(D[i].k); } }
  }

  // ask for every level of detail at one spot at the same time, instead of waiting for one before asking for the next
  function prime(x, z, to = 15) { const X = mX(x), Y = mY(z); for (let k = 7; k <= to; k++) { const n = 2 ** k, i = Math.floor(X * n) >> 1, j = Math.floor(Y * n) >> 1; for (let c = 0; c < (k > 7 ? 4 : 1); c++) { const q = k > 7 ? node(k, i * 2 + (c & 1), j * 2 + (c >> 1)) : node(k, Math.floor(X * n), Math.floor(Y * n)); q.used = frame; ask(q, 200 - k); } } }

  const flatSun = new THREE.DataTexture(new Float32Array([-9000]), 1, 1, THREE.RedFormat, THREE.FloatType); flatSun.needsUpdate = true;
  // the plane's own height above the wet map: water or land
  const wet = new Map(); function isWater(x, z) { const X = mX(x) * 16384, Y = mY(z) * 16384, i = Math.floor(X), j = Math.floor(Y), k = i * 1e6 + j; let t = wet.get(k); if (!t) { t = { m: null }; wet.set(k, t); if (wet.size > 40) wet.delete(wet.keys().next().value); staff.ask('wet', [i, j], 50).then(m => { t.m = m; }, () => wet.delete(k)); } return t.m ? !!t.m[Math.floor((Y - j) * 256) * 256 + Math.floor((X - i) * 256)] : rawAt(X / 16384, Y / 16384) <= 0; }
  return {
    A, staff, group, nodes, dem, toX, toZ, mX, mY, groundAt, rawAt, isWater, reshape, demTile, update, use(o) { field.value = o.field; wood.value = o.wood; close.value = o.close; waves.value = o.waves; },
    leave() { era++; }, setShape(f, p) { shape = f; pins = p; }, prime, get on() { return on; }, get stats() { return { shown, best, missing, waiting: staff.waiting, ready: [...nodes.values()].filter(n => n.ready).length, own, dem: dem.size, fresh: fresh.length }; },
    // put the middle of the flat map here. gives how far everything has to move
    anchor(lat, lon) { const o = { X: A.X, Y: A.Y, k: A.k }; A.lat = lat; A.lon = lon; A.X = X_(lon); A.Y = Y_(lat); A.k = ROUND * Math.cos(lat * RAD); stamp++; return (x, z) => [(o.X + x / o.k - A.X) * A.k, (o.Y + z / o.k - A.Y) * A.k]; },
    turn(v) { on = v; if (v) for (const t of ISLAND) if (!t.isCompressedTexture) t.dispose(); group.visible = v; U.uCurve.value = v ? 1 / 12742000 : 0; swap.ground = v ? groundAt : null; swap.water = v ? isWater : null; if (v) { this.sunH = this.sunH || U.uSunH.value; } }, flatSun,
  };
}

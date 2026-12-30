// Airports (surfaces, buildings, vehicles, lights), trees and grass.
import * as THREE from 'https://cdnjs.cloudflare.com/ajax/libs/three.js/0.160.0/three.module.min.js';
import { U, mod, SOFT, FOG_GLSL, ISLAND } from './gfx.js';
import { AIRPORTS, PAVED, SIZE, land, onRunway, rng, DEG, swap, env } from './world.js';
import { loadModel } from './models.js';
import { G, HEIGHT_GLSL, pic } from './terrain.js';
import { hangar } from './arch.js';
import { makeSolid } from './solids.js';

const at = (a, along, across) => [a.x + a.dx * along - a.dz * across, a.z + a.dz * along + a.dx * across];
// Flat things that lie on each other are kept apart by pushing the lower ones a hair further away: land furthest, then taxiway, runway, paint.
// Nothing is pulled towards you, or it would cut through the tyres that stand on it.
const off = (f, u) => ({ polygonOffset: true, polygonOffsetFactor: f + 6, polygonOffsetUnits: u + 60 });

// ---------- tarmac ----------
// m: a picture in metres with paint in red and tyre rubber in green
export function tarmac(key, m, tint, slabs) {
  return mod(new THREE.MeshStandardMaterial({ roughness: 0.9, metalness: 0, map: m || null, ...off(m ? -4 : -3, m ? -40 : -24) }), 'tar' + key, sh => {
    Object.assign(sh.uniforms, G);
    sh.fragmentShader = sh.fragmentShader.replace('#include <common>', '#include <common>\nuniform sampler2D uDetail;uniform float uWet,uSnow,uTime;float tPaint,tPud,gSn;')
      .replace('#include <map_fragment>', `vec3 wp=cameraPosition+vRel;float dist=length(vRel);vec3 vd=vRel/dist;
        float h0=texture2D(uDetail,wp.xz/1.9).b;vec2 uvp=wp.xz/1.9+vd.xz/max(-vd.y,.3)*(h0-.5)*.012*step(dist,25.);vec3 f=texture2D(uDetail,uvp).rgb,m=texture2D(uDetail,wp.xz/23.).rgb,l=texture2D(uDetail,wp.zx/170.).rgb;
        float k=1.-smoothstep(12.,110.,dist),k1=1.-smoothstep(2.,15.,dist);vec3 c=vec3(${tint})*(.80+.40*l.r)*(.84+.32*m.g);
        // the stones in the tar: light and dark chips, each its own shade, with worn tops
        vec3 st=vec3(.5);float chip=0.;if(k1>0.){vec2 q=wp.xz*82.,i=floor(q),fr=fract(q);float d1=9.;vec2 w=vec2(0.);for(int y=-1;y<2;y++)for(int x=-1;x<2;x++){vec2 o=vec2(float(x),float(y)),h=fract(sin(vec2(dot(mod(i+o,997.),vec2(12.71,31.17)),dot(mod(i+o,997.),vec2(26.95,18.33))))*43758.5);float d=length(o+h*.8+.1-fr);if(d<d1){d1=d;w=h;}}chip=smoothstep(.62,.30,d1);st=vec3(mix(.55,1.75,w.x*w.x),w.y,chip);c*=mix(1.,mix(.55,st.x,chip),k1*.62);}
        c*=mix(1.,.70+.60*f.b,k*(1.-k1*.55));
        // roller lanes along the paving, old patches, sealed cracks and drips of oil
        float lane=texture2D(uDetail,vec2(wp.x/9.3,wp.z/900.)).r;c*=mix(1.,.90+.20*lane,.8*(1.-smoothstep(150.,900.,dist)));
        ${m ? `vec2 pq=vMapUv*vec2(2.4,100.),pi=floor(pq),pf=abs(fract(pq)-.5);float ph=fract(sin(dot(mod(pi,331.),vec2(12.9,78.2)))*43758.5);float patchy=step(.93,ph)*step(max(pf.x/.34,pf.y/.27),1.);c*=mix(1.,.74+.3*fract(ph*57.),patchy);` : ''}
        float cr=abs(texture2D(uDetail,wp.xz/61.).g-.5),near=1.-smoothstep(22.,95.,dist);float seal=(1.-smoothstep(.0,.014,cr))*smoothstep(.46,.58,l.g);c*=mix(1.,.45,seal*near);
        float hair=abs(texture2D(uDetail,wp.zx/13.7).r-.5);c*=mix(1.,.62,(1.-smoothstep(.0,.010,hair))*smoothstep(.52,.64,m.b)*(1.-smoothstep(6.,26.,dist)));
        float oil=smoothstep(.70,.78,texture2D(uDetail,wp.xz/7.7+.4).g)*smoothstep(.5,.62,m.r);c*=mix(1.,.60,oil*near*.7);
        ${slabs ? 'vec2 g=abs(fract(wp.xz/7.5)-.5)*7.5;float jn=smoothstep(3.70,3.74,max(g.x,g.y));c*=mix(1.,.6,jn*(1.-smoothstep(80.,420.,dist)));' : ''}
        tPaint=0.;
        ${m ? 'vec3 t=texture2D(map,vMapUv).rgb;c*=mix(1.,.42,t.g*(.6+.5*m.r));tPaint=smoothstep(.32,.62,t.r)*mix(1.,smoothstep(.12,.42,f.b*.6+m.b*.5+.1),.75);c=mix(c,vec3(.74,.74,.71)*(.82+.3*m.r),tPaint);' : ''}
        // after rain: darker, a dull sheen, and water only in the low spots
        float lowS=l.b*.5+m.r*.35+(1.-f.b)*.15;tPud=smoothstep(.0,.16,uWet*.52-(1.-smoothstep(.42,.70,lowS)));c*=mix(1.,.66,uWet*(1.-tPaint*.6));
        gSn=uSnow*smoothstep(.34,.60,l.r*.5+m.b*.38+f.r*.12+uSnow*.12-${m ? '.24' : '.02'});c=mix(c,vec3(.78,.82,.88)*(.88+.24*f.g),gSn);tPud*=1.-gSn;diffuseColor.rgb=c;`)
      .replace('#include <roughnessmap_fragment>', 'float roughnessFactor=mix(.92-.12*f.b,.62,tPaint*.6);roughnessFactor=mix(roughnessFactor,mix(.58,.07,tPud),max(uWet,tPud));roughnessFactor=mix(roughnessFactor,.85,gSn);')
      .replace('#include <normal_fragment_maps>', `vec2 rn=vec2(0.);if(uWet>.6&&tPud>.1&&dist<45.){for(int i=0;i<2;i++){vec2 q=wp.xz*(2.6+float(i)*1.9)+float(i)*3.7,c0=floor(q),e=fract(q)-.5;float h=fract(sin(dot(mod(c0,499.),vec2(12.9,78.2)))*43758.5),t=fract(uTime*(1.1+h*.5)+h);float d=length(e-(vec2(h,fract(h*17.3))-.5)*.4);rn+=normalize(e+1e-3)*sin((d-t*.45)*46.)*smoothstep(.09,.0,abs(d-t*.45))*(1.-t);}rn*=.16*(1.-dist/45.);}
        normal=normalize((viewMatrix*vec4(normalize(vec3((f.r-.5)*.5*k*(1.-tPud)+(st.y-.5)*.35*k1*(1.-tPud)+rn.x,1.,(f.g-.5)*.5*k*(1.-tPud)+(st.x-1.)*.18*k1*(1.-tPud)+rn.y)),0.)).xyz);`);
  });
}
export const paint = (c, o) => { const m = new THREE.MeshStandardMaterial({ color: c, roughness: 0.65, ...off(-6, -60) }); return mod(m, 'paint2', sh => { Object.assign(sh.uniforms, G); sh.fragmentShader = sh.fragmentShader.replace('#include <common>', '#include <common>\nuniform sampler2D uDetail;').replace('#include <map_fragment>', 'vec3 wp=cameraPosition+vRel;diffuseColor.rgb*=.78+.4*texture2D(uDetail,wp.xz/1.9).b;'); }); };

export function runwayPicture(a, light) {
  const num = h => String(Math.round(((h % 360) + 360) % 360 / 10) || 36).padStart(2, '0');
  const big = a.len > 2000, tw = big && !light ? 512 : 256, th = big && !light ? 8192 : 4096, c = document.createElement('canvas'); c.width = tw; c.height = th;
  const x = c.getContext('2d'), W = a.wid, L = a.len, r = rng(3); x.scale(tw / W, th / L); x.fillStyle = '#000'; x.fillRect(0, 0, W, L);
  // black tyre marks where planes touch down
  x.globalCompositeOperation = 'lighter';
  for (const e of [0, 1]) for (let i = 0; i < (big ? 420 : 160); i++) { const t = (big ? 300 : 90) + Math.abs(r() + r() - 1) * (big ? 620 : 240) * (r() < 0.5 ? 1 : 0.4), s = (r() < 0.5 ? -1 : 1) * (W * 0.09 + r() * W * 0.06) + (r() - 0.5) * W * 0.08, l = 18 + r() * 80; x.fillStyle = `rgba(0,${120 + r() * 135 | 0},0,${0.05 + r() * 0.16})`; x.fillRect(W / 2 + s, e ? L - t - l : t, 0.35 + r() * 0.5, l); }
  x.globalCompositeOperation = 'source-over'; x.fillStyle = '#f00'; const lw = big ? 0.9 : 0.45;
  x.fillRect(1.2, 0, lw, L); x.fillRect(W - 1.2 - lw, 0, lw, L);
  for (let y = big ? 150 : 90; y < L - (big ? 150 : 90); y += 50) x.fillRect(W / 2 - lw * 0.5, y, lw, 30);
  const end = (flip, label) => {
    x.save(); if (flip) { x.translate(W, L); x.rotate(Math.PI); }
    const n = big ? 8 : 6, bw = (W - 5) / (n * 2 + 1); for (let i = 0; i < n; i++) x.fillRect(2.5 + (i + (i >= n / 2 ? 0.5 : 0) + 0.25) * bw * 2, L - (big ? 36 : 24), bw, big ? 30 : 18);
    x.translate(W / 2, L - (big ? 48 : 30)); x.scale(1, 1.9); x.font = `700 ${big ? 14 : 8}px "Barlow Semi Condensed",sans-serif`; x.textAlign = 'center'; const lt = /[LRC]$/.exec(label), dg = label.replace(/\D/g, ''); if (lt) x.fillText(lt[0], 0, 0); x.fillText(dg, 0, lt ? (big ? -12.6 : -7.4) : 0); x.scale(1, 1 / 1.9); x.translate(-W / 2, -(L - (big ? 48 : 30)));
    if (big) { for (const s of [-1, 1]) { x.fillRect(W / 2 + s * 13.5 - 4.5, L - 460, 9, 60); for (const [d, k] of [[150, 3], [300, 2], [600, 2], [750, 1]]) for (let i = 0; i < k; i++) x.fillRect(W / 2 + s * (10 + i * 3) - 0.9, L - d - 22.5, 1.8, 22.5); } } else for (const s of [-1, 1]) x.fillRect(W / 2 + s * 5 - 1.5, L - 210, 3, 30);
    x.restore();
  };
  end(false, a.ids ? a.ids[0] : num(a.hdg)); end(true, a.ids ? a.ids[1] : num(a.hdg + 180));
  const t = new THREE.CanvasTexture(c); t.anisotropy = 16; return t;
}

// Every separate thing costs the processor time, however small it is. So all pieces with the same skin, at every
// airport, are poured into one shape and drawn in one go. The picture is exactly the same.
const fine = [];
function fuse(groups, scene) {
  const by = new Map(), v = new THREE.Vector3(), nm = new THREE.Matrix3();
  for (const g of groups) { g.updateMatrixWorld(true); g.traverse(o => { if (!o.isMesh || o.material.userData.own || o.geometry.attributes.rm) return; const k = [o.material.uuid, o.renderOrder, o.castShadow, o.receiveShadow].join(); if (!by.has(k)) by.set(k, []); by.get(k).push(o); }); }
  for (const list of by.values()) {
    let n = 0, k = 0; for (const o of list) { n += o.geometry.attributes.position.count; k += o.geometry.index.count; }
    const A = list[0], col = A.geometry.attributes.color, P = new Float32Array(n * 3), N = new Float32Array(n * 3), T = new Float32Array(n * 2), C = col ? new Uint8Array(n * 4) : null, I = new Uint32Array(k); let b = 0, e = 0;
    for (const o of list) { const q = o.geometry.attributes, ix = o.geometry.index, m = o.matrixWorld; nm.getNormalMatrix(m); for (let i = 0; i < q.position.count; i++) { v.fromBufferAttribute(q.position, i).applyMatrix4(m).toArray(P, (b + i) * 3); v.fromBufferAttribute(q.normal, i).applyMatrix3(nm).normalize().toArray(N, (b + i) * 3); T[(b + i) * 2] = q.uv.getX(i); T[(b + i) * 2 + 1] = q.uv.getY(i); } if (C) C.set(q.color.array, b * 4); for (let i = 0; i < ix.count; i++) I[e + i] = ix.getX(i) + b; b += q.position.count; e += ix.count; o.removeFromParent(); o.geometry.dispose(); }
    const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.BufferAttribute(P, 3)); g.setAttribute('normal', new THREE.BufferAttribute(N, 3)); g.setAttribute('uv', new THREE.BufferAttribute(T, 2)); if (C) g.setAttribute('color', new THREE.BufferAttribute(C, 4, true)); g.setIndex(new THREE.BufferAttribute(I, 1));
    const m = new THREE.Mesh(g, A.material); m.renderOrder = A.renderOrder; m.castShadow = A.castShadow; m.receiveShadow = A.receiveShadow; m.name = 'port'; m.matrixAutoUpdate = false; scene.add(m);
    // low, finely made rows (lamps, signs, fences) are smaller than a dot from a few kilometres away: leave them out there
    g.computeBoundingBox(); const h = g.boundingBox.max.y - g.boundingBox.min.y; if (h < 5 && k > 24000) { g.computeBoundingSphere(); const c = g.boundingSphere, F = m.layers; m.userData.fine = p => { const d = Math.hypot(p.x - c.center.x, p.y - c.center.y, p.z - c.center.z) - c.radius; if (d > 4200) F.disable(0); else F.enable(0); }; fine.push(m); }
  }
}
// every lamp is at least a pixel or two wide, however far away. The brightest one wins where they overlap: added up, a whole runway seen from the side would glow like one neon tube
let skin = null; export const lampSkin = () => skin || (skin = new THREE.ShaderMaterial({ transparent: true, depthWrite: false, blending: THREE.CustomBlending, blendEquation: THREE.MaxEquation, blendSrc: THREE.OneFactor, blendDst: THREE.OneFactor, uniforms: { ...G, uFog: U.uFog, uFogC: U.uFogC, uCurve: U.uCurve, uH: { value: 800 }, uDark: { value: 0 } },
    vertexShader: FOG_GLSL + `attribute vec4 c;attribute vec3 d;uniform float uH,uDark,uCurve;varying vec3 v;varying float nK;void main(){vec3 at=(modelMatrix*vec4(position,1.)).xyz;vec2 far=at.xz-cameraPosition.xz;at.y-=uCurve*dot(far,far);vec4 m=viewMatrix*vec4(at,1.);gl_Position=projectionMatrix*m;gl_Position.z-=.0004*gl_Position.w;float z=max(-m.z,1.);vec3 r=cameraPosition-at;float h=length(r.xz);float px=uH*(.32+.05*c.a)/z,nr=uH*(.052+.006*min(c.a,3.))/z;nK=smoothstep(3.,16.,nr*6.);gl_PointSize=mix(clamp(px*2.4,2.6,40.),clamp(nr*9.,2.6,120.),nK);
      float k=c.a*mix(.45,5.,uDark)*exp(-z/mix(9000.,17000.,uDark))*min(1.,pow(max(px*2.4/2.6,.05),.45));if(dot(d.yz,d.yz)>.1)k*=smoothstep(-.02,.25,dot(normalize(r.xz),d.yz));k*=pow(fogT(at-cameraPosition,cameraPosition.y),.45);v=c.rgb*k;if(d.x>0.)v=mix(vec3(1.,.05,.03),vec3(1.,.95,.88),smoothstep(d.x-.0008,d.x+.0008,atan(r.y,h)))*k;}`,
    // from far away a dot; from close by the lens itself is the bright part, with a faint shine round it that fades out softly
    fragmentShader: 'varying vec3 v;varying float nK;void main(){float r=length(gl_PointCoord-.5)*2.;float a=smoothstep(1.,.0,r)*.35+smoothstep(.45,.1,r)*2.;float hot=smoothstep(.17,.06,r);float b=hot*2.6+(exp(-r*r*16.)*.42+exp(-r*4.2)*.07)*smoothstep(1.,.55,r);gl_FragColor=vec4(mix(v,vec3(max(v.r,max(v.g,v.b))),hot*nK*.55)*mix(a,b,nK),1.);}' }));
// ---- the lamps themselves: a base bolted to the ground, a thin stem that snaps if a wheel hits it, and a glass dome ----
// Only the ones near you are drawn. PAPI lights are boxes on legs.
const sets = new Set(); export const lampSet = (points, pts) => { points.userData.lamps = pts; sets.add(points); return points; };
export function makeFixtures(scene) {
  const MAX = 170, FAR = 260, metal = new THREE.MeshStandardMaterial({ roughness: 0.55, metalness: 0.25, vertexColors: true }), merge = (L, col) => { const P = [], N = [], C = [], I = []; for (const [g, c, y] of L) { const o = P.length / 3, p = g.attributes.position, n = g.attributes.normal, x = g.index; for (let i = 0; i < p.count; i++) { P.push(p.getX(i), p.getY(i) + y, p.getZ(i)); N.push(n.getX(i), n.getY(i), n.getZ(i)); C.push(...c); } for (let i = 0; i < x.count; i++) I.push(x.getX(i) + o); } const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(P, 3)); g.setAttribute('normal', new THREE.Float32BufferAttribute(N, 3)); g.setAttribute('color', new THREE.Float32BufferAttribute(C, 3)); g.setIndex(I); return g; };
  const yel = [0.62, 0.36, 0.02], dark = [0.06, 0.06, 0.065], grey = [0.34, 0.35, 0.36], C = (a, b, h, n = 12) => new THREE.CylinderGeometry(a, b, h, n);
  // one metre high: stretched to the real height of each lamp. The dome keeps its own size
  const post = new THREE.InstancedMesh(merge([[C(0.032, 0.032, 0.86, 8), yel, 0.43], [C(0.05, 0.05, 0.07, 10), yel, 0.10]]), metal, MAX), foot = new THREE.InstancedMesh(merge([[C(0.15, 0.165, 0.035, 16), dark, 0.0175], [C(0.07, 0.09, 0.04, 12), grey, 0.05]]), metal, MAX), cup = new THREE.InstancedMesh(merge([[C(0.088, 0.062, 0.055, 14), yel, -0.055], [C(0.094, 0.094, 0.014, 14), grey, -0.026]]), metal, MAX);
  const glassG = new THREE.SphereGeometry(0.078, 14, 8, 0, 6.2832, 0, 1.75); glassG.scale(1, 1.25, 1); const dome = new THREE.InstancedMesh(glassG, new THREE.MeshBasicMaterial({ color: 0xffffff }), MAX), box = new THREE.InstancedMesh(merge([[new THREE.BoxGeometry(0.95, 0.30, 0.62), [0.72, 0.72, 0.70], 0], [new THREE.BoxGeometry(0.99, 0.05, 0.70), [0.60, 0.30, 0.02], 0.17], [new THREE.BoxGeometry(0.84, 0.16, 0.04), dark, 0]].map(([g, c, y], i) => { if (i === 2) g.translate(0, 0, 0.31); return [g, c, y]; })), metal, 24);
  const all = [post, foot, cup, dome, box]; for (const o of all) { o.count = 0; o.frustumCulled = false; o.receiveShadow = o !== dome; o.castShadow = false; o.name = 'lamp'; o.setColorAt && o === dome && o.setColorAt(0, new THREE.Color(1, 1, 1)); scene.add(o); }
  const m = new THREE.Matrix4(), q = new THREE.Quaternion(), v = new THREE.Vector3(), s = new THREE.Vector3(), up = new THREE.Vector3(0, 1, 0), col = new THREE.Color(), last = new THREE.Vector3(1e9, 0, 0); let dk = -1, hidden = false;
  return { update(cam, night, off) {
    const p = cam.position; if (off !== hidden) { hidden = off; for (const o of all) o.visible = !off; } if (off || (last.distanceToSquared(p) < 36 && Math.abs(night - dk) < 0.02)) return; last.copy(p); dk = night; const L = [];
    for (const o of sets) { if (!o.parent) { sets.delete(o); continue; } if (!o.visible) continue; const e = o.matrixWorld.elements; for (const t of o.userData.lamps) { const x = t[0] + e[12], y = t[1] + e[13], z = t[2] + e[14], d = (x - p.x) ** 2 + (y - p.y) ** 2 + (z - p.z) ** 2; if (d < FAR * FAR) L.push([d, x, y, z, t]); } }
    L.sort((a, b) => a[0] - b[0]); let n = 0, k = 0; for (const [, x, y, z, t] of L) { const g = env.height(x, z), h = y - g; if (h > 1.7 || h < 0.05) continue; if (t[5]) { if (k >= 24) continue; q.setFromAxisAngle(up, Math.atan2(t[6], t[7])); const back = 0.33; m.compose(v.set(x - t[6] * back, y, z - t[7] * back), q, s.set(1, 1, 1)); box.setMatrixAt(k++, m); if (n < MAX - 2) for (const sd of [-0.36, 0.36]) { m.compose(v.set(x - t[6] * back + t[7] * sd, g, z - t[7] * back - t[6] * sd), q.identity(), s.set(1.1, h - 0.1, 1.1)); post.setMatrixAt(n, m); m.compose(v, q, s.set(0.8, 1, 0.8)); foot.setMatrixAt(n, m); m.makeScale(0, 0, 0); cup.setMatrixAt(n, m); dome.setMatrixAt(n, m); n++; } continue; }
      if (n >= MAX) break; q.identity(); m.compose(v.set(x, g, z), q, s.set(1, Math.max(0.05, h - 0.05), 1)); post.setMatrixAt(n, m); m.compose(v, q, s.set(1, 1, 1)); foot.setMatrixAt(n, m); m.compose(v.set(x, y - 0.02, z), q, s); cup.setMatrixAt(n, m); m.compose(v.set(x, y - 0.045, z), q, s); dome.setMatrixAt(n, m); dome.setColorAt(n, col.setRGB(...t[3].map(c => (0.12 + c) * (0.55 + 0.5 * night)))); n++; }
    for (const o of [post, foot, cup, dome]) { o.count = n; o.instanceMatrix.needsUpdate = true; } if (dome.instanceColor) dome.instanceColor.needsUpdate = true; box.count = k; box.instanceMatrix.needsUpdate = true;
  } };
}
export async function makeAirports(gfx) {
  const { scene } = gfx, kit = await loadModel('kit'), groups = [], pts = [];
  const asphalt = tarmac('a', null, '.100,.102,.106'), slab = tarmac('s', null, '.245,.24,.228', true), yellow = paint(0xc98a08), white = paint(0xc4c4bd), red = paint(0x9c1f14);
  AIRPORTS.forEach((a, ai) => {
    const g = new THREE.Group(); g.position.set(a.x, a.elev, a.z); g.rotation.y = -a.hdg * DEG; g.updateMatrixWorld(); groups.push(g); scene.add(g);     // inside g: right = across, back = -along
    const flat = (along, across, l, w, mat, lift) => { const q = new THREE.PlaneGeometry(w, l); q.rotateX(-Math.PI / 2); const m = new THREE.Mesh(q, mat); m.position.set(across, lift, -along); m.receiveShadow = true; m.renderOrder = -3; g.add(m); return m; };
    for (const [k, al, ac, l, w, kind] of PAVED) if (k === ai) { const m = flat(al, ac, l, w, kind === 'apron' ? slab : asphalt, 0.03); m.renderOrder = kind === 'apron' ? -3 : -2.9; }
    const rp = runwayPicture(a); ISLAND.add(rp); const rw = flat(0, 0, a.len, a.wid, tarmac('r', rp, '.088,.089,.093'), 0.05); rw.renderOrder = -2.8;
    const line = (al, ac, l, w, m = yellow) => { const o = flat(al, ac, l, w, m, 0.06); o.renderOrder = -2.7; };
    const box = [], put = (name, al, ac, rot = 0, y = 0, s = 1) => box.push([name, al, ac, rot, y, s]);
    // a hangar with its doors towards the runway: [along, across to the doors, wide, deep, high]
    const sheds = makeSolid(), shed = (al, ac, w, d, h, rot, key, no) => { sheds.push(ac, 0, -al, [0, -rot * DEG, 0]); const n = hangar(sheds, w, d, h, key + a.name, no); sheds.pop(); if (n) { const q = new THREE.Group(); q.rotation.y = -rot * DEG; q.position.set(ac, 0, -al); q.add(n); g.add(q); } };
    if (!ai) {
      line(0, 200, 3530, 0.35); for (const s of [-12, 12]) line(0, 200 + s, 3530, 0.25);
      for (const al of [-1750, -900, 0, 900, 1750]) { line(al, 100, 0.35, 200); line(al, 52, 26, 0.35); line(al, 53.2, 26, 0.35); for (let i = 0; i < 9; i++) line(al - 12 + i * 3, 54.6, 1.5, 0.35); }
      line(300, 262, 800, 0.35); for (let i = 0; i < 7; i++) { const al = -30 + i * 110; line(al, 326, 0.35, 128); line(al, 388, 6, 0.5, white); line(al + 52, 345, 0.25, 130, red); }
      put('radar2', -330, 470); put('radar', -400, 455); put('fire', -210, 402, 200); put('crash', -224, 404, 200); put('fire', -238, 402, 190); shed(-225, 428, 26, 24, 9, 90, 'fire', ''); for (let i = 0; i < 6; i++) shed(-1470 + i * 62, 338, 46, 38, 11.5, 90, 'row' + i, i + 1); shed(-640, 405, 116, 56, 19, 90, 'big', '7'); shed(-480, 405, 38, 34, 12, 90, 'mid', '8');
      put('tank', -760, 440); put('tank', -790, 440); put('tank', -760, 470); put('tank', -790, 470); put('fuel', -1090, 350, 90, 1); put('water', -1060, 420, 0, 0.4); put('tee', -1300, 422, 90, 3.2);
      for (let i = 0; i < 6; i++) { const al = 0 + i * 110; put('gpu', al - 14, 362, 30 + i * 47); put(i % 2 ? 'bags' : 'bowser', al + 26, 356, 90 + i * 31, i % 2 ? -1.6 : 0); if (i % 3 === 0) put('tug', al - 26, 344, 80); }
      put('car', -90, 236, 90); put('car', -1200, 238, 80); put('bowser', -1240, 300, 30); for (let i = 0; i < 8; i++) put('mast', -90 + i * 112, 418, 90); for (const al of [-1480, -1300, -1120, -700, -540]) put('mast', al, al < -1000 ? 338 : 386, 90);
      put('sock', -1500, -90); put('sock', 1480, -90); put('loc', 2080, 0, 90); put('loc', -2080, 0, 90);
    } else {
      line(-90, 46, 440, 0.25); line(120, 24, 0.25, 40); put('tower2', -330, 104, 0); shed(-291, 92, 19, 22, 6.5, 90, 'r1', '1'); shed(-268, 92, 19, 22, 6.5, 90, 'r2', '2'); shed(-386, 92, 30, 26, 9, 90, 'r3', '3'); put('fuel', -236, 84, 90, 1); put('sock', -200, -40); put('tee', -120, 82, 90, 3.2); put('car', -250, 66, 40); put('bowser', -262, 74, 90); put('water', -200, 150, 0, 0.4);
    }
    g.add(sheds.done()); // join everything that shares a skin, so the whole airport is a few draws
    const by = new Map(), v = new THREE.Vector3(), nn = new THREE.Vector3(), M = new THREE.Matrix4(), q = new THREE.Quaternion(), Y = new THREE.Vector3(0, 1, 0);
    for (const [name, al, ac, rot, y, s] of box) {
      M.compose(v.set(ac, y * s, -al), q.setFromAxisAngle(Y, rot * DEG), nn.set(s, s, s));
      for (const m of kit.meshes) if (m.part === name) { if (!by.has(m.mat)) by.set(m.mat, []); by.get(m.mat).push([m, M.clone(), q.clone()]); }
    }
    for (const [mat, list] of by) {
      let n = 0, k = 0; for (const [m] of list) { n += m.g.attributes.position.count; k += m.g.index.count; }
      const P = new Float32Array(n * 3), Nn = new Float32Array(n * 3), T = new Float32Array(n * 2), C = new Uint8Array(n * 4), I = new Uint32Array(k); let o = 0, e = 0;
      for (const [m, X, R] of list) { const p = m.g.attributes.position, r = m.g.attributes.normal, u = m.g.attributes.uv, c = m.g.attributes.color, ix = m.g.index; for (let i = 0; i < p.count; i++) { v.set(p.getX(i) * m.s + m.mn[0], p.getY(i) * m.s + m.mn[1], p.getZ(i) * m.s + m.mn[2]).applyMatrix4(X).toArray(P, (o + i) * 3); nn.set(r.getX(i), r.getY(i), r.getZ(i)).applyQuaternion(R).toArray(Nn, (o + i) * 3); T[(o + i) * 2] = u.getX(i); T[(o + i) * 2 + 1] = u.getY(i); } C.set(c.array, o * 4); for (let i = 0; i < ix.count; i++) I[e + i] = ix.getX(i) + o; o += p.count; e += ix.count; }
      const b = new THREE.BufferGeometry(); b.setAttribute('position', new THREE.BufferAttribute(P, 3)); b.setAttribute('normal', new THREE.BufferAttribute(Nn, 3)); b.setAttribute('uv', new THREE.BufferAttribute(T, 2)); b.setAttribute('color', new THREE.BufferAttribute(C, 4, true)); b.setIndex(new THREE.BufferAttribute(I, 1));
      const o3 = new THREE.Mesh(b, kit.mats[mat]); o3.castShadow = o3.receiveShadow = true; g.add(o3);
    }
    // lights: [across, up, back, colour, strength, slope that turns it red (0 = never), shines towards]
    const L = (al, ac, y, c, s, papi = 0, dir = 0) => { const [x, z] = at(a, al, ac); pts.push([x, a.elev + y, z, c, s, papi, dir ? dir * a.dx : 0, dir ? dir * a.dz : 0]); };
    const W = [1, 0.86, 0.62], Gn = [0.15, 1, 0.35], Rd = [1, 0.08, 0.04], Bl = [0.12, 0.28, 1], half = a.len / 2;
    for (let al = -half; al <= half; al += 60) for (const s of [-1, 1]) L(al, s * (a.wid / 2 + 1), 0.35, W, 1);
    for (let i = -8; i <= 8; i++) for (const e of [-1, 1]) L(e * half, i * a.wid / 17, 0.3, Gn, 1.2, 0, e), L(e * (half - 1), i * a.wid / 17, 0.3, Rd, 1, 0, -e);
    if (!ai) { for (const e of [-1, 1]) for (let d = 60; d <= 900; d += 30) for (let i = -2; i <= 2; i++) L(e * (half + d), i * 1.2, 0.6, [1, 0.95, 0.85], 1.8, 0, e); for (const e of [-1, 1]) for (let i = -6; i <= 6; i++) if (Math.abs(i) > 2) L(e * (half + 300), i * 2.6, 0.6, [1, 0.95, 0.85], 1.8, 0, e);
      for (let al = -half; al <= half; al += 40) for (const s of [-1, 1]) L(al, 200 + s * 14, 0.35, Bl, 0.5); for (let i = 0; i < 8; i++) L(-90 + i * 112, 416, 29, [1, 0.8, 0.5], 9); }
    for (const e of [-1, 1]) for (let i = 0; i < 4; i++) L(e * (half - (ai ? 120 : 330)), -e * (a.wid / 2 + 15 + i * 9), 0.8, [1, 1, 1], 3, (3.5 - i / 3) * DEG, e);
  });
  fuse(groups, scene);
  // every lamp in one draw: at least a pixel or two wide however far away
  const n = pts.length, P = new Float32Array(n * 3), C = new Float32Array(n * 4), D = new Float32Array(n * 3); pts.forEach((p, i) => { P.set([p[0], p[1], p[2]], i * 3); C.set([...p[3], p[4]], i * 4); D.set([p[5], p[6], p[7]], i * 3); });
  const b = new THREE.BufferGeometry(); b.setAttribute('position', new THREE.BufferAttribute(P, 3)); b.setAttribute('c', new THREE.BufferAttribute(C, 4)); b.setAttribute('d', new THREE.BufferAttribute(D, 3));
  const lamps = lampSet(new THREE.Points(b, lampSkin()), pts), real = makeFixtures(scene); lamps.frustumCulled = false; lamps.renderOrder = 9; scene.add(lamps); let away = false;
  const shell = []; scene.traverse(o => { if (o.isMesh && o.material.userData && o.material.userData.hall) shell.push(o); });
  return { groups, lamps, shell, show(v) { away = !v; lamps.visible = v; groups.forEach(g => { g.visible = v; }); scene.children.forEach(o => { if (o.name === 'port') o.visible = v; }); }, get away() { return away; },
    update(cam) { for (const m of fine) m.userData.fine(cam.position); if (!away) groups.forEach((g, i) => { g.visible = Math.hypot(cam.position.x - AIRPORTS[i].x, cam.position.z - AIRPORTS[i].z) < 16000; }); lamps.material.uniforms.uH.value = gfx.renderer.domElement.height * gfx.scale / (2 * Math.tan(cam.fov * DEG / 2)); const e = G.uSunE.value; const dark = lamps.material.uniforms.uDark.value = 1 - Math.min(1, (e.r + e.g + e.b) / 5); real.update(cam, dark, false); } };
}

// ---------- trees ----------
const none = new THREE.DataTexture(new Float32Array(4), 1, 1, THREE.RGBAFormat, THREE.FloatType); none.needsUpdate = true;
export const PATCH = { uPat: { value: none }, uPatch: { value: new THREE.Vector4(0, 0, 2, 0) } };      // on the real Earth: [height, how much grass] every 2 m around you
const KIND = [[17, 8.33], [15, 6.8], [14, 3.84], [16, 5.29], [22, 6.72], [9, 3.9]];   // height and half width of each kind in the pictures
// light through leaves: they glow when the sun is behind them
const LEAFY = `#include <lights_fragment_begin>
  { float bk=pow(saturate(dot(geometryViewDir,-directLight.direction)),3.), wr=saturate(.5-dot(geometryNormal,directLight.direction)); reflectedLight.directDiffuse+=directLight.color*diffuseColor.rgb*vec3(1.15,1.2,.55)*(bk*.62+wr*.20)*.3183*2.; }`;
const TINT = 'mix(vec3(.78,.86,.84),vec3(1.30,1.13,.94),tv)', tintOf = (t, c) => c.setRGB(0.78 + 0.52 * t, 0.86 + 0.27 * t, 0.84 + 0.10 * t);      // every tree has its own shade
// leaf edges: let the edge smoothing blend them, and keep far leaves from thinning out
// Where a pixel and its three neighbours are all empty, the rest (light, shadows, haze) is not worked out. (WebGPU goes on after a discard)
const GONE = 'float da=diffuseColor.a;if(da+abs(dFdx(da))+abs(dFdy(da))+abs(dFdx(dFdy(da)))<.002){gl_FragColor=vec4(0.);return;}';
const CUT = (sh, uv, size, cut) => { sh.fragmentShader = sh.fragmentShader.replace('#include <alphatest_fragment>', `{ vec2 q=${uv}*${size}; float lod=max(0.,.5*log2(max(dot(dFdx(q),dFdx(q)),dot(dFdy(q),dFdy(q))))); float a=diffuseColor.a*(1.+lod*.22); diffuseColor.a=clamp((a-${cut})/max(fwidth(a),.001)+.5,0.,1.); if(diffuseColor.a<.02)discard; ${GONE} }`).replace('#include <opaque_fragment>', 'gl_FragColor=vec4(outgoingLight,diffuseColor.a);'); };
// light bounces around inside a crown, so leaves in the shade are never as dark as a wall would be
const GLOW = sh => { sh.fragmentShader = sh.fragmentShader.replace('irradiance+=skyFill(', 'irradiance+=1.45*skyFill('); };
// Every corner of every tree and blade hands its data to the pixels through a small store on the chip. If it runs full, a tablet draws the picture in pieces, and that is very slow.
// So only what cannot be worked out again is handed over: the place (vRel) gives the way to the eye and the spot in the three shadow maps
const LEAN = sh => {
  const V = 'varying vec4 vDirectionalShadowCoord[ NUM_DIR_LIGHT_SHADOWS ];', C = THREE.ShaderChunk; if (!C.shadowmap_pars_fragment.includes(V)) console.error('lean shadows not placed');
  sh.vertexShader = sh.vertexShader.replace('#include <shadowmap_pars_vertex>', '').replace('#include <shadowmap_vertex>', '').replace('varying vec3 vViewPosition;', '').replace('vViewPosition = - mvPosition.xyz;', '');
  sh.fragmentShader = '#define vViewPosition (-(mat3(viewMatrix)*vRel))\n' + sh.fragmentShader.replace('#include <lights_lambert_pars_fragment>', C.lights_lambert_pars_fragment.replace('varying vec3 vViewPosition;', '')).replace('#include <shadowmap_pars_fragment>', C.shadowmap_pars_fragment.replace(V, 'uniform mat4 directionalShadowMatrix[ NUM_DIR_LIGHT_SHADOWS ];\nvec4 vDirectionalShadowCoord[ NUM_DIR_LIGHT_SHADOWS ];'))
    .replace('#include <lights_fragment_begin>', `
#if defined( USE_SHADOWMAP ) && NUM_DIR_LIGHT_SHADOWS == 3
 { vec3 wp=cameraPosition+vRel; vDirectionalShadowCoord[0]=directionalShadowMatrix[0]*vec4(wp+uSunDir*.02,1.); vDirectionalShadowCoord[1]=directionalShadowMatrix[1]*vec4(wp+uSunDir*.10,1.); vDirectionalShadowCoord[2]=directionalShadowMatrix[2]*vec4(wp+uSunDir*.55,1.); }
#endif
#include <lights_fragment_begin>`);
};
// ---- air that a plane throws about: trees and grass lean away from it, swing, and come to rest ----
// The newest gusts first. uGust: where (x, z), how wide, how strong. uGustD: which way it pushes, and how old it is.
export const GUST = { uGust: { value: [0, 1, 2, 3, 4, 5, 6, 7].map(() => new THREE.Vector4(0, 0, 1, 0)) }, uGustD: { value: [0, 1, 2, 3, 4, 5, 6, 7].map(() => new THREE.Vector4()) }, uGustN: { value: 0 } };
let gustT = 0;
export function stir(dt, L) {      // L: what blows right now: [x, z, width, strength 0..1, push x, push z]
  const A = GUST.uGust.value, D = GUST.uGustD.value; let n = 0; for (let i = 0; i < 8; i++) { D[i].z += dt; A[i].w *= Math.exp(-dt * (D[i].z < 0.4 ? 0.2 : 0.95)); if (A[i].w < 0.012) A[i].w = 0; else n = i + 1; }
  gustT -= dt; if (L.length && gustT <= 0) { gustT = 0.16; for (const l of L) { let k = 0; for (let i = 0; i < 8; i++) if (A[i].w < A[k].w || (A[i].w === A[k].w && D[i].z > D[k].z)) k = i; for (let i = 0; i < 8; i++) if (Math.hypot(A[i].x - l[0], A[i].y - l[1]) < l[2] * 0.3) { k = i; break; } if (l[3] < A[k].w * 0.7) continue; A[k].set(l[0], l[1], l[2], l[3]); D[k].set(l[4], l[5], Math.min(D[k].z, 0.3) * (A[k].w > 0.05 ? 1 : 0), 0); n = Math.max(n, k + 1); } }
  GUST.uGustN.value = n;
}
export const GUST_GLSL = 'uniform vec4 uGust[8],uGustD[8];uniform int uGustN;vec2 gustAt(vec2 p){vec2 s=vec2(0.);for(int i=0;i<8;i++){if(i>=uGustN)break;vec4 g=uGust[i],d=uGustD[i];if(g.w<=0.)continue;vec2 e=p-g.xy;float q=dot(e,e)/(g.z*g.z);if(q>4.)continue;float k=g.w*exp(-q*1.6);vec2 away=e/max(length(e),1.);s+=k*(d.xy*(.75+.25*sin(d.z*6.+p.x*.7))*cos(min(d.z,6.)*2.1*step(.8,d.z))+away*.35*sin(d.z*7.+p.y*.9));}return s;}';
export const CLEARED = [];      // round places without trees: { x, z, r }
export async function makeTrees(gfx, cover) {
  const { scene } = gfx, [far, farN, M] = await Promise.all([pic('m/tree-far.webp', { srgb: 1, aniso: 4 }), pic('m/tree-farn.webp', { aniso: 2 }), loadModel('trees')]);
  // Far away a tree is a few pixels high, and most of them only show their tops. There fewer stand, a little broader, and they come and go one by one in a fine grain.
  // Each tree has a rank, spread evenly over the land; the lower ranks stay longest. The same rule here and on the chip
  const THIN = 850, keepAt = d => (d <= THIN ? 1 : Math.pow(THIN / d, 1.2)), KEEP = `(dE<=${THIN}.?1.:pow(${THIN}./dE,1.2))`;
  const cv = document.createElement('canvas'), CS = cv.width = cv.height = 1024, cx = cv.getContext('2d', { willReadFrequently: true }); cx.drawImage(cover.image, 0, 0, CS, CS); const px = cx.getImageData(0, 0, CS, CS).data;
  const cov = (x, z, ch) => { if (swap.cover) return swap.cover(x, z, ch); const i = ((x / SIZE + 0.5) * CS) | 0, j = ((z / SIZE + 0.5) * CS) | 0; return i < 0 || j < 0 || i >= CS || j >= CS ? 0 : px[(j * CS + i) * 4 + ch] / 255; };
  const lv = gfx.level.trees, T = 300, K = lv > 0.8 ? 17 : lv > 0.5 ? 11 : 9, R = K * T / 2 - T * 0.6, STEP = lv > 0.8 ? 12 : lv > 0.5 ? 14 : 17, m = Math.floor(T / STEP), MAX = m * m, NEAR = lv > 0.8 ? 105 : lv > 0.5 ? 60 : 35, MANY = lv > 0.8 ? 110 : 60;
  // far trees: two crossed pictures from the side and one from above, each with its own surface directions, so light falls on them as on the real ones
  const pos = [], uv = [], idx = []; for (let k = 0; k < 3; k++) { for (const [u, v] of [[-1, 0], [1, 0], [1, 1], [-1, 1]]) { pos.push(k === 1 ? 0 : u, k === 2 ? -1 : v, k === 2 ? 1 - 2 * v : k ? -u : 0); uv.push(u * 0.5 + 0.5, k === 2 ? v * 340 / 1365 : (k ? 853 : 341) / 1365 + v * 512 / 1365); } const o = k * 4; idx.push(o, o + 1, o + 2, o, o + 2, o + 3); }
  const baseP = new THREE.Float32BufferAttribute(pos, 3), baseU = new THREE.Float32BufferAttribute(uv, 2), baseN = new THREE.Float32BufferAttribute(new Float32Array(36).map((_, i) => ((i / 12 | 0) === [2, 0, 1][i % 3] ? 1 : 0)), 3);
  const uR = { value: new THREE.Vector3(NEAR, R, 0) }, uKind = { value: KIND.map((k, i) => new THREE.Vector3(...k, [0.60, 0.60, 0.74, 0.30, 0.27, 0.62][i])) }, uEye = { value: new THREE.Vector3() };
  const VERT = (sh, still) => { Object.assign(sh.uniforms, { uR, uKind, uEye, uTime: U.uTime }, GUST); sh.vertexShader = sh.vertexShader.replace('#include <common>', '#include <common>\n' + GUST_GLSL + 'varying float tf;attribute vec4 tr;attribute vec2 kd;uniform vec3 uR;uniform vec3 uEye;uniform vec3 uKind[6];uniform float uTime;varying vec2 tq;varying float tv;varying vec2 tcs;')
    .replace('#include <begin_vertex>', `int ki=int(kd.x);vec3 hw=uKind[ki];vec3 te=uEye-tr.xyz;float dE=length(te);tf=smoothstep(uR.y,uR.y*.82,dE);float kp=${still ? '1.' : KEEP},rk=fract(kd.x)*1.0204;tf=min(tf,clamp((kp-rk)*14.+1.,0.,1.));float gs=tr.w*step(uR.x,dE)*step(dE,uR.y)*step(.001,tf);      // a tree always stands at its full height; far away it fades in
     float top=step(position.y,-.5),an=kd.y,one=1.;
      ${still ? '' : 'float far1=smoothstep(360.,640.,dE)*(1.-smoothstep(.12,.30,te.y/dE)); if(far1>0.){float to=atan(te.x,te.z)-an;an+=(to-3.14159265*floor(to/3.14159265+.5))*far1;one=1.-far1*step(.5,abs(position.z))*(1.-top);}      // further away the two crossed pictures slowly become one that faces you, but not when you look down on them'}
      float ca=cos(an),sa=sin(an);
      vec3 lp=vec3(position.x*hw.y,mix(position.y*hw.x,hw.z*hw.x,top),position.z*hw.y)*gs*one; lp.xz*=1.+.4*(1.-kp); lp.y*=1.+.04*(1.-kp); lp*=mix(1.,smoothstep(.16,.42,te.y/dE),top);
      float hy=lp.y/hw.x; lp.xz+=(vec2(fract(kd.y*3.7),fract(kd.y*5.3))-.5)*.10*lp.y+hy*hy*vec2(.16,.07)*(1.+sin(uTime*1.3+tr.x*.05+tr.z*.04)+.4*sin(uTime*2.9+tr.x*.31)); vec2 gu=dE<420.?gustAt(tr.xz)*hy*hy*4.6:vec2(0.),lg=vec2(ca*gu.x-sa*gu.y,sa*gu.x+ca*gu.y); lp.xz+=lg; lp.y-=dot(gu,gu)*.05; vec3 transformed=tr.xyz+vec3(ca*lp.x+sa*lp.z,lp.y,-sa*lp.x+ca*lp.z);
      tq=vec2((float(ki)*341.+1.+uv.x*339.)/2048.,uv.y); tcs=vec2(ca,sa); vec3 pn=vec3(ca*normal.x+sa*normal.z,normal.y,-sa*normal.x+ca*normal.z); tv=fract(kd.y*7.7)*.9+step(dot(pn,te),0.)*dot(normal,vec3(1.,2.,3.));`); };
  const isGPU = !!gfx.renderer.getContext().isGPU, WHOLE = sh => { sh.fragmentShader = sh.fragmentShader.replace('#include <alphatest_fragment>', '').replace('#include <opaque_fragment>', 'gl_FragColor=vec4(outgoingLight,1.);'); };      // no holes to cut: the shape has done that. (alphaTest stays, the shadow maps take it from here)
  const mat = mod(new THREE.MeshLambertMaterial({ map: far, alphaTest: 0.4, side: THREE.DoubleSide, alphaToCoverage: !isGPU, ...(isGPU ? { depthFunc: THREE.EqualDepth, depthWrite: false } : {}) }), 'treefar', sh => { VERT(sh); sh.uniforms.tFarN = { value: farN }; sh.uniforms.uSnow = G.uSnow; SOFT(sh); GLOW(sh); if (isGPU) WHOLE(sh); else { CUT(sh, 'tq', 'vec2(2048.,1365.)', '.4'); sh.fragmentShader = sh.fragmentShader.replace('if(diffuseColor.a<.02)discard;', () => FADE); }
    sh.fragmentShader = sh.fragmentShader.replace('#include <common>', '#include <common>\nvarying float tf;varying vec2 tq;varying float tv;varying vec2 tcs;uniform sampler2D tFarN;uniform float uSnow;').replace('#include <map_fragment>', 'float ax=floor(tv+.02),tv1=(tv-ax)/.9;vec3 tfl=1.-2.*vec3(ax==1.?1.:0.,ax==2.?1.:0.,ax==3.?1.:0.);vec4 t=texture2D(map,tq);diffuseColor=vec4(mix(t.rgb*' + TINT.replace(/tv/g, 'tv1') + ',vec3(.74,.79,.86),uSnow*smoothstep(.30,.75,t.g*2.2+tv1*.35)*.8),t.a);').replace('#include <normal_fragment_begin>', 'vec3 tn=(texture2D(tFarN,tq).xyz*2.-1.)*tfl;tn=normalize(tn+vec3(0.,.12,0.));vec3 normal=normalize(mat3(viewMatrix)*vec3(tcs.x*tn.x+tcs.y*tn.z,tn.y,-tcs.y*tn.x+tcs.x*tn.z));vec3 nonPerturbedNormal=normal;').replace('#include <lights_fragment_begin>', LEAFY); LEAN(sh); });
  const dm = new THREE.MeshDepthMaterial({ depthPacking: THREE.RGBADepthPacking, map: far, alphaTest: 0.4, side: THREE.DoubleSide }); mod(dm, 'treedepth', sh => { VERT(sh, true); sh.vertexShader = sh.vertexShader.replace('step(uR.x,dE)', '1.'); sh.fragmentShader = sh.fragmentShader.replace('#include <common>', '#include <common>\nvarying vec2 tq;').replace('#include <map_fragment>', 'diffuseColor=vec4(1.,1.,1.,texture2D(map,tq).a);'); });
  const FADE = 'if(tf<.995){float ig=fract(52.9829189*fract(dot(gl_FragCoord.xy,vec2(.06711056,.00583715))));diffuseColor.a*=clamp(tf*1.25-ig*.25,0.,1.);} if(diffuseColor.a<.02)discard;';
  // With the new engine only the shape of the forest is drawn first, which costs next to nothing (measured in Safari on a Mac: under 1 of 105 ms).
  // After that light is worked out only for the very spots that are seen, not for the dozens of trees behind them or for the holes between the leaves.
  // Both passes work out the corners with the same words, and the engine marks positions as "invariant", so the depths are equal to the last bit
  const BARE = sh => { sh.fragmentShader = sh.fragmentShader.replace('#include <fog_fragment>', ''); };      // haze stays switched on, because the curve of the Earth comes with it; only its colour is left out
  const shape = o => new THREE.MeshBasicMaterial({ side: THREE.DoubleSide, alphaToCoverage: true, colorWrite: false, ...o }), SEEN = { depthFunc: THREE.EqualDepth, depthWrite: false };
  const zmat = isGPU ? mod(shape({ map: far, alphaTest: 0.4 }), 'treeshape', sh => { BARE(sh); VERT(sh); CUT(sh, 'tq', 'vec2(2048.,1365.)', '.4'); sh.fragmentShader = sh.fragmentShader.replace('if(diffuseColor.a<.02)discard;', FADE).replace(GONE, '').replace('#include <common>', '#include <common>\nvarying float tf;varying vec2 tq;').replace('#include <map_fragment>', 'diffuseColor=vec4(1.,1.,1.,texture2D(map,tq).a);'); }) : null;
  const group = new THREE.Group(); scene.add(group);
  // The land is covered in square patches of trees. The patches in sight are poured into one list, so the whole forest is a
  // single draw. The nearest patches come first, because the shadow maps need those whichever way you look.
  const slots = []; for (let i = 0; i < K * K; i++) slots.push({ tr: new Float32Array(MAX * 4), kd: new Float32Array(MAX * 2), i: 1e9, j: 1e9, n: 0, c: new THREE.Vector3(), c2: new THREE.Vector3(), r: 0 });
  let room = 0, tr = null, kd = null, castN = 0, drawN = 0; const fg = new THREE.InstancedBufferGeometry(); fg.setAttribute('position', baseP); fg.setAttribute('uv', baseU); fg.setAttribute('normal', baseN); fg.setIndex(idx); fg.instanceCount = 0;
  const forest = new THREE.Mesh(fg, mat); forest.customDepthMaterial = dm; forest.castShadow = lv > 0.5; forest.receiveShadow = true; forest.frustumCulled = false; group.add(forest); const forestZ = zmat ? new THREE.Mesh(fg, zmat) : null; if (forestZ) { forestZ.frustumCulled = false; forestZ.renderOrder = -5; group.add(forestZ); }
  forest.onBeforeShadow = () => { fg.instanceCount = castN; }; forest.onAfterShadow = () => { fg.instanceCount = drawN; };
  const wide = new THREE.PerspectiveCamera(), wf = new THREE.Frustum(), wm = new THREE.Matrix4(), ball = new THREE.Sphere(), packQ = new THREE.Quaternion(9, 9, 9, 9), packP = new THREE.Vector3(1e9, 0, 0); let packF = 0;
  function pack(cam, force) {
    const p = cam.position, turned = Math.abs(packQ.dot(cam.quaternion)) < 0.99955; if (!force && !turned && packP.distanceToSquared(p) < 900 && Math.abs(cam.fov - packF) < 3) return;      // the list covers a little more than the view, so it lasts until you have turned 3 degrees or moved 30 m
    packQ.copy(cam.quaternion); packP.copy(p); packF = cam.fov;
    wide.fov = Math.min(150, cam.fov + 9); wide.aspect = Math.tan(Math.min(2.7, 2 * Math.atan(Math.tan(cam.fov * DEG / 2) * cam.aspect) + 0.16) / 2) / Math.tan(wide.fov * DEG / 2); wide.near = 0.1; wide.far = 60000; wide.position.copy(p); wide.quaternion.copy(cam.quaternion); wide.updateProjectionMatrix(); wide.updateMatrixWorld(); wf.setFromProjectionMatrix(wm.multiplyMatrices(wide.projectionMatrix, wide.matrixWorldInverse));
    const near = [], rest = []; let n = 0;
    for (const s of slots) { if (!s.n) continue; if (Math.hypot((s.i + 0.5) * T - p.x, (s.j + 0.5) * T - p.z) < 620) near.push(s); else { ball.set(s.c, s.r + 40); let on = wf.intersectsSphere(ball); if (!on && p.y < 700) { ball.center.y = -s.c.y; on = wf.intersectsSphere(ball); } if (!on) continue; rest.push(s); } n += s.n; }      // (room for all of them, though far patches use less)      // the lower test keeps trees that only show as a reflection in the water
    { const D = s => (s.c.x - p.x) ** 2 + (s.c.z - p.z) ** 2, by = (a, b) => D(a) - D(b); near.sort(by); rest.sort(by); }      // near ones first: what stands behind them is then left out at once
    if (n > room) { room = Math.ceil(n * 1.35) + 500; tr = new THREE.InstancedBufferAttribute(new Float32Array(room * 4), 4); kd = new THREE.InstancedBufferAttribute(new Float32Array(room * 2), 2); tr.setUsage(THREE.DynamicDrawUsage); kd.setUsage(THREE.DynamicDrawUsage); fg.deleteAttribute('tr'); fg.deleteAttribute('kd'); fg.setAttribute('tr', tr); fg.setAttribute('kd', kd); fg._maxInstanceCount = undefined; }
    let o = 0; castN = 0; for (const l of [near, rest]) { for (const s of l) { const dn = l === near ? 0 : Math.hypot(s.c.x - p.x, s.c.y - p.y, s.c.z - p.z) - s.r - 45, c = Math.min(s.n, Math.ceil(s.n * (keepAt(dn) + 0.08)) + 2); tr.array.set(c === MAX ? s.tr : s.tr.subarray(0, c * 4), o * 4); kd.array.set(c === MAX ? s.kd : s.kd.subarray(0, c * 2), o * 2); o += c; } if (l === near) castN = o; }
    drawN = o; fg.instanceCount = o; forest.visible = o > 0; if (forestZ) forestZ.visible = o > 0; if (o) { tr.clearUpdateRanges(); tr.addUpdateRange(0, o * 4); tr.needsUpdate = true; kd.clearUpdateRanges(); kd.addUpdateRange(0, o * 2); kd.needsUpdate = true; }
  }
  const clear = AIRPORTS.map(a => a.len / 2 + 900), rk = new Float32Array(MAX);
  function fill(s, ti, tj) {
    if (swap.cover && !swap.cover.ready(ti * T, tj * T, T)) return; s.i = ti; s.j = tj; const r = rng(ti * 7919 + tj * 104729 + 5); let n = 0, lo = 1e9, hi = -1e9; const X = ti * T, Z = tj * T;
    for (let j = 0; j < m; j++) for (let i = 0; i < m; i++) {
      const x = X + (i + r()) * STEP, z = Z + (j + r()) * STEP, p = r(), q = r(), w = r(); const f = cov(x, z, 0); let ok = p < Math.max(0, f - 0.25) * 1.35; const field = cov(x, z, 1);
      if (!ok && !swap.cover && p < 0.012 + field * 0.008) ok = cov(x, z, 2) < 0.4 && !AIRPORTS.some((a, k) => { const e = onRunway(a, x, z); return Math.abs(e.along) < clear[k] + 600 && e.across > -260 && e.across < 520; });
      if (!ok || !swap.cover && CLEARED.some(c => (x - c.x) ** 2 + (z - c.z) ** 2 < c.r * c.r)) continue; const h = land(x, z); if (swap.cover ? cov(x, z, 2) > 0.4 : h < 5 || h > 1050 || cov(x, z, 2) > 0.55) continue;
      const pine = swap.cover ? w < swap.cover.pines(h) : h + (w - 0.5) * 260 > 210, k = pine ? (q < 0.55 ? 3 : 4) : q < 0.42 ? 0 : q < 0.74 ? 1 : q < 0.86 ? 2 : 5, sc = (0.72 + w * 0.6) * (h > 800 && !swap.cover ? 0.7 : 1);
      s.tr[n * 4] = x; s.tr[n * 4 + 1] = h - 0.25; s.tr[n * 4 + 2] = z; s.tr[n * 4 + 3] = sc; { const a = (ti * m + i) * 0.7548776662466927 + (tj * m + j) * 0.5698402909980532; rk[n] = a - Math.floor(a); } s.kd[n * 2] = k + rk[n] * 0.98; s.kd[n * 2 + 1] = q * 41 % 6.283; n++; lo = Math.min(lo, h); hi = Math.max(hi, h);
    }
    // the ones that stay longest come first, so a far patch only hands over the start of its list
    if (n > 1) { const o = Array.from({ length: n }, (_, i) => i).sort((a, b) => rk[a] - rk[b]), A = s.tr.slice(0, n * 4), B = s.kd.slice(0, n * 2); for (let i = 0; i < n; i++) { const e = o[i] * 4, f = o[i] * 2; s.tr[i * 4] = A[e]; s.tr[i * 4 + 1] = A[e + 1]; s.tr[i * 4 + 2] = A[e + 2]; s.tr[i * 4 + 3] = A[e + 3]; s.kd[i * 2] = B[f]; s.kd[i * 2 + 1] = B[f + 1]; } }
    s.n = n; if (n) { s.c.set(X + T / 2, (lo + hi) / 2 + 9, Z + T / 2); s.r = Math.hypot(T * 0.72, (hi - lo) / 2 + 14); }
  }
  // close trees are full models
  const SWAY = (sh, leaf) => {
      sh.vertexShader = sh.vertexShader.replace('#include <common>', '#include <common>\nuniform float uTime;' + GUST_GLSL).replace('#include <begin_vertex>', `#include <begin_vertex>
      { vec2 tp=instanceMatrix[3].xz; float hy=position.y*.06,g=1.+sin(uTime*1.3+tp.x*.05+tp.y*.04)+.4*sin(uTime*2.9+tp.x*.31); ${leaf ? 'transformed+=vec3(sin(uTime*3.1+position.x*2.3+position.y*1.7+tp.x),sin(uTime*2.6+position.z*2.1),cos(uTime*3.4+position.z*1.9+position.y))*.035;' : ''} transformed.xz+=hy*hy*vec2(.16,.07)*g; if(uGustN>0){vec2 gu=gustAt(tp);float g2=dot(gu,gu);if(g2>1e-5){vec2 a=normalize(instanceMatrix[0].xz);gu=vec2(dot(gu,a),dot(gu,vec2(-a.y,a.x)));transformed.xz+=hy*hy*gu*4.6;transformed.y-=g2*hy*.25;${leaf ? 'transformed+=vec3(sin(uTime*17.+position.x*5.),sin(uTime*21.+position.y*4.),cos(uTime*19.+position.z*5.))*.10*min(1.,sqrt(g2));' : ''}}} }`);
  };
  const STREAK = v => `float a=diffuseColor.a*(1.+lod*.22)*smoothstep(.06,.34,abs(dot(normalize(cross(dFdx(${v}),dFdy(${v}))),normalize(${v}))));`;
  const close = KIND.map((_, k) => M.meshes.filter(x => x.part === 't' + k).map(x => { const g = new THREE.BufferGeometry(), p = x.g.attributes.position, P = new Float32Array(p.count * 3); for (let i = 0; i < p.count; i++) P.set([p.getX(i) * x.s + x.mn[0], p.getY(i) * x.s + x.mn[1], p.getZ(i) * x.s + x.mn[2]], i * 3); g.setAttribute('position', new THREE.BufferAttribute(P, 3)); for (const a of ['normal', 'uv', 'color']) g.setAttribute(a, x.g.attributes[a]); g.setIndex(x.g.index);
    const base = M.mats[x.mat]; let mt = base.userData.tree; if (!mt) { const leaf = x.mat.startsWith('leaf'); mt = base.userData.tree = mod(new THREE.MeshLambertMaterial({ map: base.map, alphaTest: leaf ? 0.42 : 0, side: THREE.DoubleSide, vertexColors: true, alphaToCoverage: leaf && !isGPU, ...(leaf && isGPU ? SEEN : {}) }), 'tree' + (leaf ? 'leaf' : 'bark'), sh => { sh.uniforms.uSnow = G.uSnow; Object.assign(sh.uniforms, GUST); SOFT(sh); if (leaf) GLOW(sh); if (leaf && isGPU) WHOLE(sh); else if (leaf) { CUT(sh, 'vMapUv', '512.', '.42'); sh.fragmentShader = sh.fragmentShader.replace('float a=diffuseColor.a*(1.+lod*.22);', STREAK('vViewPosition')); }      // a branch seen edge-on fades out instead of showing as a streak sh.uniforms.uTime = U.uTime;
      SWAY(sh, leaf); sh.fragmentShader = sh.fragmentShader.replace('#include <color_fragment>', 'diffuseColor.rgb*=vColor.rgb;diffuseColor.rgb=mix(diffuseColor.rgb,vec3(.76,.81,.88),uSnow*smoothstep(.1,.7,(vNormal*mat3(viewMatrix)).y)*.85);').replace('#include <common>', '#include <common>\nuniform float uSnow;'); if (leaf) sh.fragmentShader = sh.fragmentShader.replace('#include <normal_fragment_begin>', 'vec3 normal=normalize(vNormal);vec3 nonPerturbedNormal=normal;').replace('#include <lights_fragment_begin>', LEAFY); LEAN(sh); }); }
    const o = new THREE.InstancedMesh(g, mt, MANY); o.count = 0; o.frustumCulled = false; o.castShadow = o.receiveShadow = true; group.add(o);
    if (isGPU && x.mat.startsWith('leaf')) { const zt = base.userData.shape || (base.userData.shape = mod(shape({ map: base.map, alphaTest: 0.42 }), 'leafshape', sh => { BARE(sh); Object.assign(sh.uniforms, GUST); SWAY(sh, true); sh.vertexShader = sh.vertexShader.replace('#include <common>', '#include <common>\nvarying vec3 vq;').replace('#include <project_vertex>', '#include <project_vertex>\nvq=-mvPosition.xyz;'); CUT(sh, 'vMapUv', '512.', '.42'); sh.fragmentShader = sh.fragmentShader.replace('#include <common>', '#include <common>\nvarying vec3 vq;').replace('float a=diffuseColor.a*(1.+lod*.22);', STREAK('vq')).replace(GONE, ''); })), z = o.shape = new THREE.InstancedMesh(g, zt, MANY); z.instanceMatrix = o.instanceMatrix; z.count = 0; z.frustumCulled = false; z.renderOrder = -6; group.add(z); }
    return o; }));
  const lean = new THREE.Matrix4(), tc = new THREE.Color(), mx = new THREE.Matrix4(), qq = new THREE.Quaternion(), Y = new THREE.Vector3(0, 1, 0), pv = new THREE.Vector3(), sv = new THREE.Vector3(); let first = true; const lastN = new THREE.Vector3(1e9, 0, 0);
  function update(cam) {
    const p = cam.position; uEye.value.copy(p); const ci = Math.floor(p.x / T - (K - 1) / 2), cj = Math.floor(p.z / T - (K - 1) / 2), todo = [];
    for (let j = 0; j < K; j++) for (let i = 0; i < K; i++) { const ti = ci + i, tj = cj + j, s = slots[((tj % K) + K) % K * K + ((ti % K) + K) % K]; if (s.i !== ti || s.j !== tj) todo.push([Math.hypot((ti + 0.5) * T - p.x, (tj + 0.5) * T - p.z), s, ti, tj]) }
    todo.sort((a, b) => a[0] - b[0]); for (let k = 0; k < todo.length && (first || k < (swap.cover ? 6 : 2)); k++) fill(todo[k][1], todo[k][2], todo[k][3]); first = false;
    group.visible = p.y < 5000 && !gfx.off.trees; pack(cam, todo.length > 0);
    if (lastN.distanceToSquared(p) < 9 && !todo.length) return; lastN.copy(p); const cnt = KIND.map(() => 0);
    for (const s of slots) { if (!s.n || Math.hypot((s.i + 0.5) * T - p.x, (s.j + 0.5) * T - p.z) > NEAR + 230) continue; const a = s.tr, d = s.kd; for (let i = 0; i < s.n; i++) { const x = a[i * 4], y = a[i * 4 + 1], z = a[i * 4 + 2]; if ((x - p.x) ** 2 + (y - p.y) ** 2 + (z - p.z) ** 2 > (NEAR + 5) ** 2) continue; const k = d[i * 2] | 0; if (cnt[k] >= MANY) continue; const an = d[i * 2 + 1], fr = v => v - Math.floor(v); mx.compose(pv.set(x, y, z), qq.setFromAxisAngle(Y, an), sv.setScalar(a[i * 4 + 3])); lean.set(1, (fr(an * 3.7) - 0.5) * 0.1, 0, 0, 0, 1, 0, 0, 0, (fr(an * 5.3) - 0.5) * 0.1, 1, 0, 0, 0, 0, 1); mx.multiply(lean); tintOf(fr(an * 7.7), tc); for (const o of close[k]) { o.setMatrixAt(cnt[k], mx); o.setColorAt(cnt[k], tc); } cnt[k]++; } }
    close.forEach((l, k) => { for (const o of l) { o.count = cnt[k]; o.visible = cnt[k] > 0; if (o.shape) { o.shape.count = cnt[k]; o.shape.visible = o.visible; } o.instanceMatrix.needsUpdate = true; if (o.instanceColor) o.instanceColor.needsUpdate = true; } });
  }

  // ---- real grass blades around you, when you are low: no pictures, so nothing to cut out and little to pay ----
  let grass = null, mow = null; const uFwd = { value: new THREE.Vector2() }; if (lv > 0.5) {
    const GN = lv > 0.8 ? 132 : 64, GS = 0.4, NB = lv > 0.8 ? 8 : 7, RG = GN * GS / 2, gg = new THREE.InstancedBufferGeometry(), P2 = [], N2 = [], U2 = [], I2 = [], q = rng(77);
    for (let b = 0; b < NB; b++) { const a = b / NB * 6.283 + q(), d = 0.06 + 0.2 * q(), f = q() * 6.283, u = [0.55 + 0.45 * q(), q()], o = b * 5; for (const [t, sd] of [[0, -1], [0, 1], [0.52, -0.8], [0.52, 0.8], [1, 0]]) { P2.push(Math.cos(a) * d, t, Math.sin(a) * d); N2.push(Math.cos(f), sd, Math.sin(f)); U2.push(...u); } I2.push(o, o + 1, o + 2, o + 1, o + 3, o + 2, o + 2, o + 3, o + 4); }
    gg.setAttribute('position', new THREE.Float32BufferAttribute(P2, 3)); gg.setAttribute('normal', new THREE.Float32BufferAttribute(N2, 3)); gg.setAttribute('uv', new THREE.Float32BufferAttribute(U2, 2)); gg.setIndex(I2);
    const cell = new Float32Array(GN * GN * 2); for (let i = 0; i < GN * GN; i++) { cell[i * 2] = i % GN; cell[i * 2 + 1] = i / GN | 0; } const cellA = new THREE.InstancedBufferAttribute(cell, 2); cellA.setUsage(THREE.DynamicDrawUsage); gg.setAttribute('cell', cellA); gg.instanceCount = GN * GN;
    // only the patches of grass you can see are drawn: not behind you, not where there is tarmac
    const B = 12, gm = new THREE.Matrix4(), gf = new THREE.Frustum(), gb = new THREE.Sphere(new THREE.Vector3(), B * GS * 0.75 + 0.7), wrap = v => ((v % GN) + GN) % GN; let near = [];
    mow = cam => {
      const p = cam.position, mx = p.x + uFwd.value.x * RG * 0.7, mz = p.z + uFwd.value.y * RG * 0.7, ox = Math.floor(mx / GS) - GN / 2, oz = Math.floor(mz / GS) - GN / 2; let n = 0; gf.setFromProjectionMatrix(gm.multiplyMatrices(cam.projectionMatrix, cam.matrixWorldInverse));
      near = AIRPORTS.map((a, k) => k).filter(k => Math.hypot(p.x - AIRPORTS[k].x, p.z - AIRPORTS[k].z) < AIRPORTS[k].len / 2 + 900);
      for (let bz = Math.floor(oz / B); bz * B < oz + GN; bz++) for (let bx = Math.floor(ox / B); bx * B < ox + GN; bx++) {
        const x = (bx + 0.5) * B * GS, z = (bz + 0.5) * B * GS; if (Math.hypot(x - mx, z - mz) > RG + B * GS * 0.72) continue; gb.center.set(x, land(x, z) + 0.2, z); if (!gf.intersectsSphere(gb)) continue;
        let paved = false; for (const k of near) { const a = AIRPORTS[k], c = [[0, 0], [1, 0], [0, 1], [1, 1]].map(([u, v]) => onRunway(a, (bx + u) * B * GS, (bz + v) * B * GS)); if (c.every(e => Math.abs(e.along) < a.len / 2 && Math.abs(e.across) < a.wid / 2 + 0.6) || PAVED.some(q => q[0] === k && c.every(e => Math.abs(e.along - q[1]) < q[3] / 2 + 0.5 && Math.abs(e.across - q[2]) < q[4] / 2 + 0.5))) { paved = true; break; } } if (paved) continue;
        for (let j = Math.max(oz, bz * B), je = Math.min(oz + GN, bz * B + B); j < je; j++) { const v = wrap(j); for (let i = Math.max(ox, bx * B), ie = Math.min(ox + GN, bx * B + B); i < ie; i++) { cell[n++] = wrap(i); cell[n++] = v; } }
      }
      gg.instanceCount = n >> 1; grass.visible = n > 0; if (n) { cellA.clearUpdateRanges(); cellA.addUpdateRange(0, n); cellA.needsUpdate = true; }
    };
    const mt = mod(new THREE.MeshLambertMaterial({ side: THREE.DoubleSide }), 'grass', sh => { Object.assign(sh.uniforms, G, PATCH, { uEye, uFwd, uTime: U.uTime }, GUST); SOFT(sh);
      sh.vertexShader = sh.vertexShader.replace('#include <common>', '#include <common>\n' + GUST_GLSL + 'attribute vec2 cell;uniform vec3 uEye;uniform vec2 uFwd;uniform sampler2D uCover,uDetail;uniform float uTime,uSnow;varying vec3 gc;' + HEIGHT_GLSL + 'uniform highp sampler2D uPat;uniform vec4 uPatch;vec2 pAt(vec2 p){vec2 g=clamp((p-uPatch.xy)/uPatch.z,vec2(0.),vec2(62.999));ivec2 i=ivec2(g);vec2 f=g-vec2(i);return mix(mix(texelFetch(uPat,i,0).rg,texelFetch(uPat,i+ivec2(1,0),0).rg,f.x),mix(texelFetch(uPat,i+ivec2(0,1),0).rg,texelFetch(uPat,i+ivec2(1,1),0).rg,f.x),f.y);} float gAt(vec2 p){return uPatch.w>.5?pAt(p).x:hAt(p);}')
        .replace('#include <beginnormal_vertex>', 'vec3 objectNormal=normalize(vec3(normal.x*.45,1.,normal.z*.45));')
        .replace('#include <begin_vertex>', `const float GS=${GS.toFixed(2)};vec2 mc=uEye.xz+uFwd*${(RG * 0.7).toFixed(2)};vec2 o=floor(mc/GS)-${(GN / 2).toFixed(1)};vec2 c=o+mod(cell-o,vec2(${GN}.));vec2 cm=mod(c,1021.);vec4 h=fract(sin(vec4(dot(cm,vec2(12.71,31.17)),dot(cm,vec2(26.95,18.33)),dot(cm,vec2(41.92,37.19)),dot(cm,vec2(7.77,15.73))))*43758.5453);vec2 w=(c+h.xy)*GS;
          bool real=uPatch.w>.5;float gy=gAt(w);vec2 ev=w-uEye.xz;float dn=length(vec3(ev.x,uEye.y-gy,ev.y));float s=(.17+.31*h.z*h.z)*smoothstep(${RG.toFixed(1)},${(RG * 0.72).toFixed(1)},length(w-mc));vec3 cv=real?vec3(0.):texture2D(uCover,(w+${(SIZE / 2).toFixed(1)})/${SIZE.toFixed(1)}).rgb;s*=real?smoothstep(.2,.75,pAt(w).y):step(cv.b,.4)*step(4.,gy);s*=1.-smoothstep(6.,18.,uEye.y-gAt(uEye.xz));
          vec3 big=texture2D(uDetail,w/610.).rgb,mid=texture2D(uDetail,w/47.).rgb;float mixN=smoothstep(.42,.58,big.r*.6+mid.g*.4),wK=smoothstep(.35,.62,cv.r+(mid.r-.5)*.35),fK=smoothstep(.35,.6,cv.g);s*=(1.-.72*wK)*mix(1.,.55,smoothstep(.50,.66,mid.b*.62+big.b*.38));
          if(!real){${AIRPORTS.map((a, k) => `{vec2 d=w-vec2(${a.x.toFixed(1)},${a.z.toFixed(1)});vec2 q=vec2(dot(d,vec2(${a.dx.toFixed(6)},${a.dz.toFixed(6)})),dot(d,vec2(${(-a.dz).toFixed(6)},${a.dx.toFixed(6)})));vec2 e=abs(q)-vec2(${(a.len / 2).toFixed(1)},${(a.wid / 2 + 0.6).toFixed(1)});float in1=max(e.x,e.y);${PAVED.filter(p => p[0] === k).map(p => `in1=min(in1,max(abs(q.x-(${p[1].toFixed(1)}))-${(p[3] / 2 + 0.5).toFixed(1)},abs(q.y-(${p[2].toFixed(1)}))-${(p[4] / 2 + 0.5).toFixed(1)}));`).join('')}s*=step(0.,in1)*mix(.45,1.,smoothstep(0.,60.,in1));}`).join('\n')}}
          float an=h.w*6.283;vec2 rt=vec2(cos(an)*position.x-sin(an)*position.z,sin(an)*position.x+cos(an)*position.z),ld=vec2(cos(an)*normal.x-sin(an)*normal.z,sin(an)*normal.x+cos(an)*normal.z);float t=position.y,H=s*uv.x;
          s*=1.-uSnow*.62;H=s*uv.x;float gust=sin(uTime*1.7+w.x*.31+w.y*.22)+.45*sin(uTime*3.9+w.x*.9-w.y*.7);vec2 vd=normalize(ev+1e-4),sd=normalize(vec2(-ld.y,ld.x)*.55+vec2(-vd.y,vd.x)*.85);
          vec2 xz=w+rt+(ld*(.18+.55*uv.y)+vec2(.10,.05)*(1.1+gust)+gustAt(w)*(1.5+.5*sin(uTime*23.+w.x*3.1)))*H*t*t+sd*normal.y*.0080*(1.+dn*.09/max(1.,length(uFwd)))*step(.001,s);vec3 transformed=vec3(xz.x,gAt(w+rt)-.015+H*t*(1.-.14*t),xz.y);
          vec3 gr=mix(vec3(.112,.150,.044),vec3(.190,.196,.075),mixN)*(.78+.44*big.g);gr=mix(gr,mix(vec3(.17,.17,.065),vec3(.23,.19,.10),mixN)*(.7+.6*mid.r),fK*.55);float dry=step(.86,fract(uv.x*7.3+h.z*3.1));gr=mix(gr*vec3(.92,1.04,.9),vec3(.30,.25,.12),dry*.75);
          gc=mix(gr*(.72+.6*fract(uv.y*5.1+h.x))*mix(.38,1.42,t),vec3(.75,.8,.87),uSnow*(.35+.6*t));`);
      sh.fragmentShader = sh.fragmentShader.replace('#include <common>', '#include <common>\nvarying vec3 gc;').replace('#include <map_fragment>', 'diffuseColor=vec4(gc,1.);').replace('#include <normal_fragment_begin>', 'vec3 normal=normalize(vNormal);vec3 nonPerturbedNormal=normal;').replace('#include <lights_fragment_begin>', LEAFY); LEAN(sh); });
    grass = new THREE.Mesh(gg, mt); grass.frustumCulled = false; grass.receiveShadow = true; scene.add(grass);
  }
  return { dense: (x, z) => cov(x, z, 0), group, grass, replant(b) { for (const s of slots) { if (b && (s.i * T > b[2] || s.i * T + T < b[0] || s.j * T > b[3] || s.j * T + T < b[1])) continue; s.i = s.j = 1e9; s.n = 0; } packP.x = 1e9; lastN.x = 1e9; }, update(cam) { update(cam); if (grass && (grass.visible = !gfx.off.trees && cam.fov > 24 && cam.position.y - Math.max(0, land(cam.position.x, cam.position.z)) < 18)) { cam.getWorldDirection(pv); uFwd.value.set(pv.x, pv.z); mow(cam); } }, dispose() { scene.remove(group); if (grass) scene.remove(grass); } };
}

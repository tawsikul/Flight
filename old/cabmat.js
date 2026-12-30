// What the inside of the cabin is made of, and how it is lit. Everything in it is one material: each corner carries a number that says
// cloth, leather, wood and so on. The light comes from the strips in the ceiling, from the lamps along the walls and through the windows;
// the sun really falls through each window, so its spots wander over the seats when the plane turns.
import * as THREE from 'https://cdnjs.cloudflare.com/ajax/libs/three.js/0.160.0/three.module.min.js';
import { mod } from './gfx.js';
import { ROOM } from './solids.js';
import { HOLE } from './models.js';

export const KIND = { plas: 0, cloth: 1, leather: 2, carpet: 3, wood: 4, metal: 5, lamp: 6, glass: 7, gloss: 8, curtain: 9, tile: 10, mirror: 11, belt: 12, stone: 13, glow: 14 };
const dots = (() => { const d = new Uint8Array(4096); let q = 7; for (let i = 0; i < 4096; i++) { q = (q * 16807) % 2147483647; d[i] = q & 255; } const t = new THREE.DataTexture(d, 64, 64, THREE.RedFormat); t.wrapS = t.wrapT = THREE.RepeatWrapping; t.magFilter = t.minFilter = THREE.LinearFilter; t.needsUpdate = true; return t; })();
const v4 = () => new THREE.Vector4(), v3 = () => new THREE.Vector3();
// uA: floor, ceiling, middle of the aisle, middle of the windows (heights on the plane), one for each deck. uB: half the width at the windows, how far the windows are apart, where one of them is, brightness.
// uZ: where the doors are (no windows there). uLen: first and last window. uMood: the colour of the lamps, and how bright they are
export const CAB = { uEye: { value: v3() }, uSun: { value: v3() }, uSunC: { value: v3() }, uA: { value: [v4(), v4()] }, uB: { value: [v4(), v4()] }, uZ: { value: [v4(), v4()] }, uLen: { value: [new THREE.Vector2(), new THREE.Vector2()] }, uSplit: { value: 99 }, uMood: { value: new THREE.Color(1, 0.96, 0.9) }, uWash: { value: new THREE.Color(1, 0.9, 0.78) }, uDim: { value: 1 }, uRead: { value: v4() }, uRdir: { value: v3() }, uBelt: { value: 1 }, uSky: { value: new THREE.Color(0.6, 0.7, 0.9) }, uGr: { value: dots }, uPort: { value: v4() }, uPortY: { value: new THREE.Vector3() } };      // uPort: the open front door [x, z, half its width], for somebody who looks in from outside. uPortY: its bottom, its top, 1 = I am outside

const VERT = `attribute float kd;varying float vK;varying vec3 vO,vP,vQ;uniform mat4 uPl;`;
const BODY = `
varying float vK;varying vec3 vO,vP,vQ;uniform float uEx,uLit,uSplit,uDim,uBelt;uniform vec3 uOut,uEye,uSun,uSunC,uMood,uWash,uRdir,uSky;uniform vec4 uA[2],uB[2],uZ[2],uRead;uniform vec2 uLen[2];uniform vec4 uPort;uniform vec3 uPortY;
uniform sampler2D uGr;
// soft noise out of a small picture of random dots: two looks at it instead of eight sums
float nz(vec3 p){vec3 i=floor(p),f=p-i;f=f*f*(3.-2.*f);vec2 u=(i.xy+f.xy+.5+i.z*vec2(17.,37.))/64.;return mix(texture2D(uGr,u).r,texture2D(uGr,u+vec2(17.,37.)/64.).r,f.z);}
// is there a window where this ray leaves through the wall? soft: how blurred its edge is
float pane2(vec3 q,vec4 B,vec4 Z,vec2 L,float wy,float soft){if(q.z<L.x||q.z>L.y)return 0.;vec4 dz=abs(vec4(q.z)-Z);if(min(min(dz.x,dz.y),min(dz.z,dz.w))<1.)return 0.;float a=(fract((q.z-B.z)/B.y+.5)-.5)*B.y,b=q.y-wy;float r=pow(pow(abs(a)/.135,3.)+pow(abs(b)/.195,3.),.3333);return 1.-smoothstep(1.-soft,1.+soft,r);}
`;
const MAIN = `
{ int k=int(vK+.5);vec3 p=vP;
#ifndef OUTER
if(uPortY.z>.5){float t=(uPort.x-uEye.x)/(p.x-uEye.x);vec3 q=mix(uEye,p,t);if(uEye.x>uPort.x||t<0.||t>1.||abs(q.z-uPort.y)>uPort.z||q.y<uPortY.x||q.y>uPortY.y)discard;}
#endif
vec3 c=diffuseColor.rgb,n=normalize(vQ);if(!gl_FrontFacing)n=-n;int d=p.y>uSplit&&p.z>-24.09?1:0;vec4 A=d==1?uA[1]:uA[0],B=d==1?uB[1]:uB[0],Z=d==1?uZ[1]:uZ[0];vec2 LN=d==1?uLen[1]:uLen[0];
if(k==6)gl_FragColor=vec4(c*mix(vec3(1.),uMood,.7)*(1.7*uLit*uDim*uDim+.05)*uEx+c*uOut*.1,1.);
else if(k==12)gl_FragColor=vec4(c*(uBelt*1.5*uLit+.05)*uEx+c*uOut*.05,1.);
else if(k==14)gl_FragColor=vec4(c*(1.4*uLit+.04)*uEx,1.);
else{
 float h=p.y-A.x,dist=length(p-uEye),fa=clamp(1.-dist/4.5,0.,1.),nr=clamp(1.-dist/1.6,0.,1.);vec3 v=(p-uEye)/max(dist,1e-4);float ro=.5,f0=.04,sh=0.,gl=.35;
 if(k==1){float w=sin(vO.x*1150.)*sin((vO.y+vO.z)*1150.);c*=.90+.13*nz(vO*70.)+.10*w*nr;c*=.95+.08*nz(vO*9.);gl=0.;sh=.22;}
 else if(k==2){float g=nz(vO*210.);c*=.93+.10*g*fa+.05*nz(vO*14.);n=normalize(n+(vec3(g,nz(vO.zxy*230.),nz(vO.yzx*190.))-.5)*.16*fa);ro=.42;gl=.55;}
 else if(k==3){float g=nz(p*130.),s=smoothstep(.42,.5,abs(fract(p.x*2.6+.18*sin(p.z*5.2))-.5));vec2 m=fract(p.xz*vec2(5.2,5.2)+vec2(0.,step(.5,fract(p.x*2.6))*.5))-.5;float dot1=1.-smoothstep(.07,.10,length(m));c*=.74+.42*g*(.35+.65*fa)+.10*nz(p*6.);c*=1.+.45*dot1+.22*s;gl=0.;}
 else if(k==4){vec3 q=vO*vec3(1.7,34.,34.);float w=nz(vO*vec3(.9,4.,4.)),g=nz(q+3.*w),g2=nz(vO*vec3(5.,190.,190.));c*=.80+.20*g+.12*(g2-.5)*(.4+.6*fa)+.12*(w-.5);c*=1.-.16*smoothstep(.62,.78,nz(vec3(vO.x*3.,vO.y*95.,vO.z*95.)))*fa;ro=.16;gl=.9;}
 else if(k==5){c*=.93+.09*nz(vec3(vO.x*30.,vO.y*900.,vO.z*30.))*fa+.03;ro=.30;f0=.55;gl=1.;}
 else if(k==7){ro=.05;f0=.05;gl=1.2;}
 else if(k==8){ro=.18;gl=.8;}
 else if(k==9){c*=.86+.16*nz(vO*vec3(60.,8.,60.));float w=sin(vO.x*900.)*sin(vO.y*900.);c*=1.+.07*w*nr;gl=0.;sh=.3;}
 else if(k==10){vec2 q=fract(p.xz/.30);float e=min(min(q.x,1.-q.x),min(q.y,1.-q.y))*.30;c*=mix(.80,1.,smoothstep(.001,.003+fwidth(e),e))*(.92+.12*nz(p*90.)+.05*nz(p*11.));ro=.35;gl=.5;}
 else if(k==11){ro=.02;f0=.8;gl=1.;}
 else if(k==13){float g=nz(vO*7.+3.*nz(vO*3.));c*=.84+.22*smoothstep(.42,.5,g)-.16*(1.-smoothstep(.0,.05,abs(g-.5)));ro=.10;gl=1.;}
 else {c*=.965+.05*nz(vO*160.)*fa+.02*nz(vO*5.);ro=.45;gl=.30;}
 // the strips in the ceiling over both aisles, the lamps under the lockers, and the ones that shine up at the ceiling
 float E=0.,Ew=0.,hi=smoothstep(1.45,2.0,h);for(int i=0;i<2;i++){float s=i==0?-1.:1.;vec2 a=vec2(s*A.z,A.y-.03)-p.xy;float r=length(a)+1e-3;E+=max(0.,dot(n.xy,a)/r*.82+.18)/(.62+r);
  a=vec2(s*(B.x-.24),A.x+1.70)-p.xy;r=length(a)+1e-3;Ew+=max(0.,dot(n.xy,a)/r*.85+.10)/(.30+r)*.34*(1.-hi);a=vec2(s*(B.x-.42),A.x+2.12)-p.xy;r=length(a)+1e-3;Ew+=max(0.,dot(n.xy,a)/r*.8+.2)/(.34+r)*.36*hi;}
 float ao=k==3?mix(.80,1.,smoothstep(-.02,.3,h)):mix(.36,1.,smoothstep(-.02,1.02,h));ao*=.90+.10*n.y;
 vec3 l=(uMood*(E*.74+.15)*ao+uWash*Ew*mix(.6,1.,ao))*uDim*uLit*uEx+vec3(.012)*uEx;if(h>2.05&&n.y<-.3)l+=(uMood*.22+uWash*.16+uMood*.05*smoothstep(2.4,2.6,h))*uDim*uLit*uEx;
 if(uRead.w>.5){vec3 a=uRead.xyz-p;float r=length(a);a/=r;float cone=smoothstep(.86,.97,dot(-a,uRdir));l+=vec3(1.,.88,.70)*cone*max(0.,dot(n,a))*.85/(.25+r*r)*uEx*uLit;}
 // the day outside, through the windows: soft light from both sides, and the sun itself
 float lo=step(LN.x-.6,p.z)*step(p.z,LN.y+.6);vec3 day=vec3(0.);for(int i=0;i<2;i++){float s=i==0?-1.:1.;vec2 a=vec2(s*(B.x-.02),A.w)-p.xy;float r=length(a)+1e-3;day+=uOut*max(0.,dot(n.xy,a)/r*.8+.2)*.16/(.22+r)*lo;}
 day*=mix(.6,1.,ao);day+=uOut*.012;float sd=sign(uSun.x),nl=dot(n,uSun);if(nl>0.&&abs(uSun.x)>.05){float t=(sd*(B.x-.02)-p.x)/uSun.x;if(t>.02&&t<3.4){float w=pane2(p+uSun*t,B,Z,LN,A.w,.06+.07*t);day+=uSunC*nl*w*(1.-smoothstep(1.4,3.4,t))*.8;}}

#ifdef OUTER
 day+=uOut*(.17+.10*n.y)*uPortY.z+uSunC*max(0.,dot(n,uSun))*uPortY.z*.8;
#endif
 vec3 o=c*(l+day);float nv=max(0.,-dot(n,v));o+=c*sh*pow(1.-nv,3.)*(l+day);
 if(gl>0.){vec3 r=reflect(v,n);float F=f0+(1.-f0)*pow(1.-nv,5.);F*=k==5||k==11?1.:(1.-ro*.55);vec3 tint=k==5?c*1.6:vec3(1.),sp=vec3(0.);
  if(r.y>.03){float t=max(0.,(A.y-p.y)/r.y),x=p.x+r.x*t,w=.055+ro*min(t,3.)*.55;float g=exp(-pow((x-A.z)/w,2.))+exp(-pow((x+A.z)/w,2.));sp+=(uMood*g*1.9*(.10/(.05+w))+uMood*.30)*uDim*uLit*uEx;}else sp+=uMood*.10*uDim*uLit*uEx;
  if(k==11){float m=.5+.5*r.y;sp=(uMood*mix(.30,.62,smoothstep(.35,.75,m))+uMood*.5*exp(-pow((m-.93)/.05,2.)))*uDim*uLit*uEx+uOut*.10;}else if(abs(r.x)>.05){float s=sign(r.x),t=(s*B.x-p.x)/r.x;if(t>0.&&t<9.)sp+=uSky*pane2(p+r*t,B,Z,LN,A.w,.10+ro*1.4)*.8*exp(-ro*2.);}
  o+=sp*F*gl*tint*mix(.35,1.,ao);}
 gl_FragColor=vec4(o,1.);
}}`;
const mats = {};
// moving: a thing with a place of its own (a door leaf). Everything else is built where it stands on the plane
// outer: the inside of the front door, which also hangs outside in the daylight
export function cabMat(moving = false, both = false, outer = false) {
  const key = 'cab' + (moving ? 'm' : '') + (both ? 'b' : '') + (outer ? 'o' : ''); if (mats[key]) return mats[key];
  const m = new THREE.MeshBasicMaterial({ vertexColors: true, side: both ? THREE.DoubleSide : THREE.FrontSide }); m.fog = false; m.userData.own = true;
  return (mats[key] = mod(m, key, sh => {
    Object.assign(sh.uniforms, ROOM, CAB, { uPl: HOLE.uPl }); sh.vertexShader = sh.vertexShader.replace('#include <common>', '#include <common>\n' + VERT).replace('#include <begin_vertex>', `#include <begin_vertex>
      vO=position;vK=kd;
      #ifdef USE_INSTANCING
      mat4 kM=instanceMatrix;
      #else
      mat4 kM=${moving ? 'uPl*modelMatrix' : 'mat4(1.)'};
      #endif
      vP=(kM*vec4(position,1.)).xyz;vQ=mat3(kM)*normal;`);
    sh.fragmentShader = sh.fragmentShader.replace('#include <common>', '#include <common>\n' + (outer ? '#define OUTER\n' : '') + BODY).replace('#include <opaque_fragment>', MAIN);
  }));
}
// pictures: the seat screens (they glow) and printed signs (they are lit by the room)
export function picMat(map, glow) {
  const m = new THREE.MeshBasicMaterial({ map, transparent: !glow, depthWrite: !!glow }); m.fog = false; m.userData.own = true; if (!glow) { m.polygonOffset = true; m.polygonOffsetFactor = -2; m.polygonOffsetUnits = -8; }
  return mod(m, 'cabpic' + (glow ? 'g' : 's'), sh => {
    Object.assign(sh.uniforms, ROOM, CAB); if (glow) { sh.vertexShader = sh.vertexShader.replace('#include <common>', '#include <common>\nattribute vec2 pg;').replace('#include <uv_vertex>', '#include <uv_vertex>\nvMapUv=uv*vec2(.5,.5)+pg;'); }
    sh.fragmentShader = sh.fragmentShader.replace('#include <common>', '#include <common>\nuniform float uEx,uLit,uDim;uniform vec3 uOut;').replace('#include <opaque_fragment>', glow ? 'gl_FragColor=vec4(diffuseColor.rgb*(.85*uLit+.02)*uEx,1.);' : 'gl_FragColor=vec4(diffuseColor.rgb*(.62*uLit*mix(.5,1.,uDim)*uEx+.10*uOut+.01*uEx),diffuseColor.a);');
  });
}

// ---------- building ----------
// a box whose edges are round. e: how round. n: how finely the flat parts are cut. bulge: how far each side is puffed up, along x, y, z
function roundBox(w, h, d, e, n = 0, bulge = null, fine = false) {
  const H = [w / 2, h / 2, d / 2], big = Math.max(...H); e = Math.max(0.0005, Math.min(e, ...H.map(q => q * 0.98))); const P = [], N = [], I = [], cut = k => { const a = H[k] - e, L = fine ? [-H[k], -H[k] + e * 0.42, -a] : [-H[k], -a]; const m = H[k] < big * 0.3 ? 0 : n; for (let i = 1; i <= m; i++) L.push(-a + 2 * a * i / (m + 1)); L.push(a); if (fine) L.push(H[k] - e * 0.42); L.push(H[k]); return L; }, C = [cut(0), cut(1), cut(2)];
  for (let ax = 0; ax < 3; ax++) for (const sg of [-1, 1]) {
    const u = (ax + 1) % 3, v = (ax + 2) % 3, A = C[u], B = C[v], o = P.length / 3; for (const b of B) for (const a of A) {
      const p = [0, 0, 0]; p[ax] = sg * H[ax]; p[u] = a; p[v] = b; const q = p.map((c, i) => Math.max(-(H[i] - e), Math.min(H[i] - e, c))), t = p.map((c, i) => c - q[i]), l = Math.hypot(...t) || 1, m = t.map(c => c / l), r = q.map((c, i) => c + m[i] * e);
      if (bulge) for (let i = 0; i < 3; i++) if (bulge[i]) { const j = (i + 1) % 3, k = (i + 2) % 3, x = r[j] / H[j], y = r[k] / H[k], f = (1 - x * x * x * x) * (1 - y * y * y * y), s = Math.sign(r[i]) * Math.abs(m[i]); r[i] += s * bulge[i] * f; m[j] += Math.abs(s) * bulge[i] * 4 * x * x * x * (1 - y ** 4) / H[j]; m[k] += Math.abs(s) * bulge[i] * 4 * y * y * y * (1 - x ** 4) / H[k]; }
      const g = Math.hypot(...m) || 1; P.push(...r); N.push(m[0] / g, m[1] / g, m[2] / g);
    }
    const a = A.length; for (let j = 0; j < B.length - 1; j++) for (let i = 0; i < a - 1; i++) { const k = o + j * a + i; if (sg > 0) I.push(k, k + 1, k + a, k + 1, k + a + 1, k + a); else I.push(k, k + a, k + 1, k + 1, k + a, k + a + 1); }
  }
  return { P, N, I };
}
const of = g => { const p = g.attributes.position.array, n = g.attributes.normal.array, I = g.index ? Array.from(g.index.array) : Array.from({ length: p.length / 3 }, (_, i) => i); return { P: p, N: n, I }; };
const M = new THREE.Matrix4(), T = new THREE.Matrix4(), Q = new THREE.Quaternion(), E = new THREE.Euler(), a3 = v3(), n3 = v3(), s1 = new THREE.Vector3(1, 1, 1), N3 = new THREE.Matrix3(), col = new THREE.Color();
// lo: the simple version for seats far away. Round boxes become plain ones there and `fine` things are left out
export function makeKit(lo = false) {
  const B = { P: [], N: [], C: [], K: [], I: [] }, at = [new THREE.Matrix4()], top = () => at[at.length - 1]; let flip = false;
  const add = (g, k, c, both) => {
    T.multiplyMatrices(top(), M); N3.getNormalMatrix(T); const o = B.P.length / 3, m = g.P.length / 3, kd = KIND[k], neg = T.determinant() < 0; if (kd === undefined) throw new Error('kind ' + k); col.set(c); for (let i = 0; i < m; i++) { a3.set(g.P[i * 3], g.P[i * 3 + 1], g.P[i * 3 + 2]).applyMatrix4(T); B.P.push(a3.x, a3.y, a3.z); n3.set(g.N[i * 3], g.N[i * 3 + 1], g.N[i * 3 + 2]).applyMatrix3(N3).normalize(); B.N.push(n3.x, n3.y, n3.z); B.C.push(col.r, col.g, col.b); B.K.push(kd); }
    for (let i = 0; i < g.I.length; i += 3) { const x = g.I[i] + o, y = g.I[i + 1] + o, z = g.I[i + 2] + o; if (neg) B.I.push(x, z, y); else B.I.push(x, y, z); if (both) B.I.push(x, neg ? y : z, neg ? z : y); } return api;
  };
  const put = (x, y, z, r) => M.compose(a3.set(x, y, z), Q.setFromEuler(E.set(...(r || [0, 0, 0]))), s1);
  const api = {
    lo, get tris() { return B.I.length / 3; }, push(x = 0, y = 0, z = 0, r, sx = 1) { M.compose(a3.set(x, y, z), Q.setFromEuler(E.set(...(r || [0, 0, 0]))), n3.set(sx, 1, 1)); at.push(top().clone().multiply(M)); return api; }, pop() { at.pop(); return api; },
    box(k, c, w, h, d, x, y, z, r) { put(x, y, z, r); return add(of(new THREE.BoxGeometry(w, h, d)), k, c); },
    // hard things with a small round edge
    bev(k, c, w, h, d, x, y, z, r, e = 0.006) { put(x, y, z, r); return add(lo ? of(new THREE.BoxGeometry(w, h, d)) : roundBox(w, h, d, e), k, c); },
    // cushions: round and puffed up
    cush(k, c, w, h, d, x, y, z, r, e = 0.03, bulge = null, n = 2) { put(x, y, z, r); return add(lo ? (Math.max(w, h, d) > 0.2 ? roundBox(w, h, d, e) : of(new THREE.BoxGeometry(w, h, d))) : roundBox(w, h, d, e, bulge ? n : 0, bulge, e > 0.032), k, c); },
    tube(k, c, r1, r2, h, x, y, z, r, n = 14, open = false) { put(x, y, z, r); return add(of(new THREE.CylinderGeometry(r1, r2, h, lo ? 6 : n, 1, open)), k, c); },
    ball(k, c, r, x, y, z, sx = 1, sy = 1, sz = 1) { put(x, y, z); M.scale(n3.set(sx, sy, sz)); return add(of(new THREE.SphereGeometry(r, lo ? 6 : 16, lo ? 4 : 12)), k, c); },
    // turned on a lathe: points are [radius, height]
    turn(k, c, pts, x, y, z, r, n = 20, both = false) { put(x, y, z, r); return add(of(new THREE.LatheGeometry(pts.map(p => new THREE.Vector2(p[0], p[1])), lo ? 8 : n)), k, c, both); },
    // a side view [z, y], made w wide: shells, armrests, steps. soft: the corners are shaded round
    side(k, c, pts, w, x = 0, y = 0, z = 0, r, soft = false) {
      put(x, y, z, r); const g = { P: [], N: [], I: [] }, n = pts.length; let area = 0; for (let i = 0; i < n; i++) { const a = pts[i], b = pts[(i + 1) % n]; area += a[0] * b[1] - b[0] * a[1]; } const L = area < 0 ? pts : [...pts].reverse(), nor = L.map((a, i) => { const b = L[(i + 1) % n], q = [-(b[1] - a[1]), b[0] - a[0]], l = Math.hypot(...q) || 1; return [q[0] / l, q[1] / l]; });
      for (let i = 0; i < n; i++) { const j = (i + 1) % n, A = L[i], C2 = L[j], n0 = soft ? nor[(i + n - 1) % n].map((q, u) => q + nor[i][u]) : nor[i], n1 = soft ? nor[i].map((q, u) => q + nor[j][u]) : nor[i], o = g.P.length / 3; g.P.push(-w / 2, A[1], A[0], w / 2, A[1], A[0], w / 2, C2[1], C2[0], -w / 2, C2[1], C2[0]); for (const q of [n0, n0, n1, n1]) { const l = Math.hypot(...q) || 1; g.N.push(0, q[1] / l, q[0] / l); } g.I.push(o, o + 1, o + 2, o, o + 2, o + 3); }
      const tri = THREE.ShapeUtils.triangulateShape(L.map(q => new THREE.Vector2(q[0], q[1])), []); for (const s of [-1, 1]) { const o = g.P.length / 3; for (const q of L) { g.P.push(s * w / 2, q[1], q[0]); g.N.push(s, 0, 0); } for (const t of tri) { const A = L[t[0]], b = L[t[1]], d = L[t[2]], cr = (b[0] - A[0]) * (d[1] - A[1]) - (d[0] - A[0]) * (b[1] - A[1]), up = cr > 0 ? -1 : 1; if (up * s > 0) g.I.push(o + t[0], o + t[1], o + t[2]); else g.I.push(o + t[0], o + t[2], o + t[1]); } }
      // the winding of the sides, checked against their normals
      { const p = g.P, e = [0, 1, 2].map(q => p[3 + q] - p[q]), f = [0, 1, 2].map(q => p[6 + q] - p[q]), x1 = [e[1] * f[2] - e[2] * f[1], e[2] * f[0] - e[0] * f[2], e[0] * f[1] - e[1] * f[0]]; if (x1[1] * nor[0][1] + x1[2] * nor[0][0] < 0) for (let i = 0; i < n * 6; i += 3) { const t = g.I[i + 1]; g.I[i + 1] = g.I[i + 2]; g.I[i + 2] = t; } } return add(g, k, c);
    },
    // a pipe along points
    pipe(k, c, r, pts, n = 6) { for (let i = 1; i < pts.length; i++) { const a = pts[i - 1], b = pts[i], d = b.map((q, j) => q - a[j]), l = Math.hypot(...d); if (l < 1e-5) continue; Q.setFromUnitVectors(n3.set(0, 1, 0), a3.set(...d).normalize()); M.compose(a3.set((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, (a[2] + b[2]) / 2), Q, s1); add(of(new THREE.CylinderGeometry(r, r, l * 1.02, lo ? 4 : n, 1, true)), k, c); } return api; },
    // plates through four corners, seen from the side where they run anticlockwise
    quad(k, c, a, b, d, e, both, nn) { M.identity(); const u = b.map((q, i) => q - a[i]), w = e.map((q, i) => q - a[i]), x = [u[1] * w[2] - u[2] * w[1], u[2] * w[0] - u[0] * w[2], u[0] * w[1] - u[1] * w[0]], l = Math.hypot(...x) || 1, m = x.map(q => q / l), G = nn || [m, m, m, m]; return add({ P: [...a, ...b, ...d, ...e], N: G.flat(), I: [0, 1, 2, 0, 2, 3] }, k, c, both); },
    raw: add, still() { M.identity(); return api; },
    geometry() { const g = new THREE.BufferGeometry(), f = (n, L, s) => g.setAttribute(n, new THREE.BufferAttribute(new Float32Array(L), s)); f('position', B.P, 3); f('normal', B.N, 3); f('color', B.C, 3); f('kd', B.K, 1); g.setIndex(B.P.length / 3 > 65535 ? new THREE.BufferAttribute(new Uint32Array(B.I), 1) : new THREE.BufferAttribute(new Uint16Array(B.I), 1)); g.computeBoundingSphere(); return g; },
    get empty() { return !B.I.length; },
  };
  void flip; return api;
}
// small printed things: all in one picture, one drawing. put(text, w, h, x, y, z, turn, tilt, look)
export function makePrints(size = 1024) {
  const c = document.createElement('canvas'); c.width = c.height = size; const g = c.getContext('2d'), P = [], U = [], I = [], seen = new Map(); let x0 = 2, y0 = 2, rowH = 0, full = false;
  function room(w, h) { if (x0 + w + 2 > size) { x0 = 2; y0 += rowH + 3; rowH = 0; } if (y0 + h + 2 > size) { full = true; return null; } const r = [x0, y0]; x0 += w + 3; rowH = Math.max(rowH, h); return r; }
  // draw(g, w, h) paints it once; the same key is painted only one time
  function put(key, w, h, px, draw, x, y, z, yaw = 0, pitch = 0) {
    let r = seen.get(key); if (!r) { const W = Math.max(4, Math.round(w * px)), H = Math.max(4, Math.round(h * px)), at = room(W, H); if (!at) return; g.save(); g.translate(...at); g.beginPath(); g.rect(0, 0, W, H); g.clip(); draw(g, W, H); g.restore(); seen.set(key, r = [at[0] / size, 1 - (at[1] + H) / size, (at[0] + W) / size, 1 - at[1] / size]); }
    const o = P.length / 3; E.set(pitch, yaw, 0, 'YXZ'); for (const [a, b, u, v] of [[-1, -1, 0, 1], [1, -1, 2, 1], [1, 1, 2, 3], [-1, 1, 0, 3]]) { a3.set(a * w / 2, b * h / 2, 0).applyEuler(E); P.push(a3.x + x, a3.y + y, a3.z + z); U.push(r[u], r[v]); } E.order = 'XYZ'; I.push(o, o + 1, o + 2, o, o + 2, o + 3);
  }
  const text = (t, w, h, x, y, z, yaw = 0, pitch = 0, { bg = null, fg = '#2a2f33', px = 420, k = 0.74, bold = 700, round = 0 } = {}) => put(t + bg + fg + w.toFixed(3) + h.toFixed(3), w, h, px, (q, W, H) => { if (bg) { q.fillStyle = bg; q.beginPath(); if (q.roundRect) q.roundRect(0, 0, W, H, round * H); else q.rect(0, 0, W, H); q.fill(); } q.fillStyle = fg; q.textAlign = 'center'; q.textBaseline = 'middle'; const L = String(t).split('\n'); let f = H * k / L.length; q.font = `${bold} ${f}px "Barlow Semi Condensed",system-ui,sans-serif`; const m = Math.max(...L.map(s => q.measureText(s).width)); if (m > W * 0.92) { f *= W * 0.92 / m; q.font = `${bold} ${f}px "Barlow Semi Condensed",system-ui,sans-serif`; } L.forEach((s, i) => q.fillText(s, W / 2, H * (i + 0.54) / L.length)); }, x, y, z, yaw, pitch);
  return { put, text, get full() { return full; }, done() { const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = 4; const G = new THREE.BufferGeometry(); G.setAttribute('position', new THREE.Float32BufferAttribute(P, 3)); G.setAttribute('uv', new THREE.Float32BufferAttribute(U, 2)); G.setIndex(I); const m = new THREE.Mesh(G, picMat(t, false)); m.renderOrder = 3; m.frustumCulled = false; return m; } };
}

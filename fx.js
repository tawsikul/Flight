// Flames, smoke, dust, spray and vapour.
import * as THREE from 'https://cdnjs.cloudflare.com/ajax/libs/three.js/0.160.0/three.module.min.js';
import { CABIN } from './models.js';
import { mod } from './gfx.js';
import { G, HEIGHT_GLSL, pic } from './terrain.js';

const clamp = (x, a, b) => (x < a ? a : x > b ? b : x), smooth = (a, b, x) => { const t = clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); };
// where each engine blows out: right, up, back, radius (metres from the plane's centre)
// how much smoke each one coughs when it lights up cold
const SMOKY = { b77w: 1, a388: 0.85, a359: 0.35, c172: 0.8, f16: 1, f22: 0.45, f35: 0.55, mig29: 1.25, su35: 0.8, b2: 0.7, sr71: 0.5, conc: 1, a225: 1.3, b789: 0.35 };
export const JETS = {
  b2: [[-5.35, 0.75, 4.6, 0.8], [5.35, 0.75, 4.6, 0.8]],
  b789: [[-9.42, -1.76, -1.0, 0.9], [9.42, -1.76, -1.0, 0.9]],
  a225: [[-9.46, -0.2, -6.9, 0.8], [9.46, -0.2, -6.9, 0.8], [-17.28, -0.56, -2.2, 0.8], [17.28, -0.56, -2.2, 0.8], [-24.88, -0.84, 2.3, 0.8], [24.88, -0.84, 2.3, 0.8]],
  conc: [[-6.1, -0.60, 12.2, 0.50], [-4.79, -0.55, 12.2, 0.50], [4.77, -0.55, 12.2, 0.50], [6.09, -0.60, 12.2, 0.50]],
  sr71: [[-4.13, -0.05, 7.3, 0.6], [4.13, -0.05, 7.3, 0.6]],
  f35: [[0, 0.19, 3.95, 0.62]], f16: [[0, 0.19, 5.3, 0.42]], f22: [[-0.64, 0.03, 5.6, 0.36], [0.64, 0.03, 5.6, 0.36]], mig29: [[-0.957, -0.105, 5.0, 0.38], [0.957, -0.105, 5.0, 0.38]], su35: [[-1.266, -0.02, 6.15, 0.46], [1.266, -0.02, 6.15, 0.46]],
  b77w: [[-9.89, -2.57, 0, 1.0], [9.89, -2.57, 0, 1.0]], a359: [[-10.37, -2.2, -1.1, 0.95], [10.37, -2.2, -1.1, 0.95]], a388: [[-14.87, -2.95, -1.1, 0.95], [14.87, -2.95, -1.1, 0.95], [-25.43, -1.97, 6.2, 0.95], [25.43, -1.97, 6.2, 0.95]],
};

// ---- afterburner: light marched through a tube of fire, with bright knots where the shock waves cross ----
const flameGeo = new THREE.CylinderGeometry(1, 1, 1, 20, 1); flameGeo.rotateX(Math.PI / 2); flameGeo.translate(0, 0, 0.5);
function flameMat() {
  return new THREE.ShaderMaterial({ transparent: true, depthWrite: false, side: THREE.BackSide, blending: THREE.AdditiveBlending, uniforms: { eye: { value: new THREE.Vector3() }, on: { value: 0 }, t: { value: 0 }, bright: { value: 1 }, len: { value: 12 } },
    vertexShader: 'varying vec3 p;void main(){p=position;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
    // inside the tube: x,y across (1 = tube wall), z along (0 = nozzle, 1 = end)
    fragmentShader: `varying vec3 p;uniform vec3 eye;uniform float on,t,bright,len;
      float n3(vec3 x){vec3 i=floor(x),f=fract(x);f=f*f*(3.-2.*f);vec4 a=vec4(0.,57.,113.,170.)+dot(i,vec3(1.,57.,113.));vec4 l=mix(fract(sin(a)*43758.5),fract(sin(a+1.)*43758.5),f.x);vec2 m=mix(l.xz,l.yw,f.y);return mix(m.x,m.y,f.z);}
      void main(){vec3 d=p-eye;vec3 o=eye;float A=dot(d.xy,d.xy),B=dot(o.xy,d.xy),C=dot(o.xy,o.xy)-1.,q=max(B*B-A*C,0.);float t0=(-B-sqrt(q))/max(A,1e-6),t1=(-B+sqrt(q))/max(A,1e-6);
        float za=(0.-o.z)/d.z,zb=(1.-o.z)/d.z;t0=max(max(t0,min(za,zb)),0.);t1=min(t1,max(za,zb));if(t1<=t0)discard;vec3 s=vec3(0.);float st=(t1-t0)/20.,dl=length(d*vec3(1.,1.,len))*st,jit=fract(52.98*fract(dot(gl_FragCoord.xy,vec2(.0671,.00584))));
        // z in nozzle radii: a supersonic jet, straight and tight, that squeezes and swells in even steps
        for(int i=0;i<20;i++){vec3 x=o+d*(t0+(float(i)+jit)*st);float u=x.z,z=u*len,r=length(x.xy),cell=z/2.45,c=fract(cell),k=floor(cell),die=exp(-z*.075);
          float wall=mix(.80,.36,pow(u,.8))*(1.-.10*sin(c*3.1416)*die);float streak=n3(vec3(x.xy*7.,z*.35-t*46.));
          float body=smoothstep(wall,wall*.55,r)*(1.-smoothstep(.62,1.,u))*(.72+.5*streak);
          float cone=abs(2.*c-1.),dia=smoothstep(.0,.16,(1.-cone)*.60-r*(1.+.05*z))*step(.5,z);                 // the diamond itself
          float disc=exp(-pow((c-.5)*13.,2.))*smoothstep(.34,.04,r);                                            // and the hot spot at its waist
          vec3 cool=mix(vec3(.22,.30,1.),vec3(1.,.40,.13),smoothstep(1.,9.,z)+.35*smoothstep(.35,.75,r));
          s+=(cool*body*.42+vec3(1.,.72,.50)*dia*die*1.25+vec3(1.,.90,.78)*disc*die*3.1*step(.5,z)+vec3(1.,.50,.18)*exp(-z*1.5)*smoothstep(.80,.55,r)*1.5)*dl*.62;}
        gl_FragColor=vec4(s*on*bright*(.96+.04*sin(t*190.)),1.);}` });
}

// ---- the shock cloud near the speed of sound ----
// Damp air is stretched thin as it speeds up round the plane, cools, and turns to mist. It thickens towards the back and ends in a clean
// edge, where the shock wave squeezes the air warm again. Light is marched through it. It is drawn in two halves, behind the
// middle of the plane and in front of it, so the plane really sits inside.
const coneGeo = new THREE.CylinderGeometry(1, 1, 1, 28, 1); coneGeo.rotateX(Math.PI / 2); coneGeo.translate(0, 0, 0.5);
function coneMat(back) {
  return new THREE.ShaderMaterial({ transparent: true, depthWrite: false, side: back ? THREE.BackSide : THREE.FrontSide, uniforms: { ...G, a: { value: 0 }, t: { value: 0 }, amb: { value: new THREE.Color() }, eye: { value: new THREE.Vector3() }, sun: { value: new THREE.Vector3(0, 1, 0) }, tight: { value: 1 } },
    vertexShader: 'varying vec3 p;void main(){p=position;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
    fragmentShader: `varying vec3 p;uniform vec3 eye,uSunE,amb,sun;uniform float a,t,tight;
      float n3(vec3 x){vec3 i=floor(x),f=fract(x);f=f*f*(3.-2.*f);vec4 q=vec4(0.,57.,113.,170.)+dot(i,vec3(1.,57.,113.));vec4 l=mix(fract(sin(q)*43758.5),fract(sin(q+1.)*43758.5),f.x);vec2 m=mix(l.xz,l.yw,f.y);return mix(m.x,m.y,f.z);}
      void main(){vec3 d=p-eye,o=eye;float A=max(dot(d.xy,d.xy),1e-6),B=dot(o.xy,d.xy),C=dot(o.xy,o.xy)-1.,q=B*B-A*C;if(q<=0.)discard;q=sqrt(q);float t0=(-B-q)/A,t1=(-B+q)/A,za=(0.-o.z)/d.z,zb=(1.-o.z)/d.z;t0=max(max(t0,min(za,zb)),0.);t1=min(t1,max(za,zb));if(t1<=t0)discard;
        float tm=clamp(-B/A,t0,t1);${back ? 't0=tm;' : 't1=tm;'}if(t1-t0<1e-4)discard;float st=(t1-t0)/16.,jit=fract(52.98*fract(dot(gl_FragCoord.xy,vec2(.0671,.00584)))),dl=length(d*vec3(1.,1.,1.35))*st,T=1.;vec3 L=vec3(0.);
        for(int i=0;i<16;i++){vec3 x=o+d*(t0+(float(i)+jit)*st);float z=x.z,r=length(x.xy);vec2 n=x.xy/max(r,.001);float w=n3(vec3(n*3.2,z*1.6-t*2.4)),w2=n3(vec3(n*9.,z*3.-t*6.));
          float end=.985-.035*w*tight,R=.14+.86*pow(clamp(z/end,0.,1.),.60)*(.94+.08*w);
          float s=smoothstep(R,R*.80,r)*mix(.22,1.,smoothstep(R*.18,R*.86,r))*smoothstep(.02,.42,z)*mix(.22,1.,smoothstep(.45,.97,z))*smoothstep(end,end-.018,z)*(.55+.55*w+.35*(w2-.5));
          float k=s*dl*a*3.3;if(k<=0.)continue;float e=exp(-k);vec3 c=uSunE*(.205+.10*dot(n,sun.xy)*smoothstep(.2,.9,r))+amb;L+=c*(1.-e)*T;T*=e;}
        float al=1.-T;if(al<.004)discard;gl_FragColor=vec4(L/al,al*.94);}` });
}
// ---- mist that forms on top of the wing in a hard turn: thin, torn, never the same for two moments ----
function vapourMat() {
  return new THREE.ShaderMaterial({ transparent: true, depthWrite: false, side: THREE.DoubleSide, uniforms: { ...G, a: { value: 0 }, t: { value: 0 }, amb: { value: new THREE.Color() } },
    vertexShader: 'varying vec3 p,n,v;varying vec2 q;void main(){q=uv;p=position;n=normalize(normalMatrix*normal);vec4 m=modelViewMatrix*vec4(position,1.);v=-normalize(m.xyz);gl_Position=projectionMatrix*m;}',
    fragmentShader: `varying vec3 p,n,v;varying vec2 q;uniform float a,t;uniform vec3 uSunE,amb;uniform sampler2D uDetail;void main(){float f=abs(dot(normalize(n),v));
      float w=texture2D(uDetail,p.xz*vec2(.21,.055)+vec2(0.,-t*2.9)).r*.5+texture2D(uDetail,p.xz*vec2(.62,.13)+vec2(.3,-t*5.1)).b*.5,puff=texture2D(uDetail,vec2(t*.37,p.x*.05)).g;
      // thickest behind the front edge near the body, torn to threads towards the back edge
      float k=smoothstep(0.,.08,q.x)*smoothstep(1.,.45,q.x)*smoothstep(.02,.20,q.y)*smoothstep(1.,.30,q.y),tear=mix(.30,.60,q.y);
      float al=a*k*smoothstep(.04,.6,f)*smoothstep(tear,tear+.30,w+a*.16+(puff-.5)*.25);if(al<.004)discard;gl_FragColor=vec4(uSunE*.25+amb,al*.46);}` });
}

// the real outline of each wing: [out from the middle, front edge, back edge, height of the top skin]
const WINGS = {
  f16: [[1.05, -2.2, 2.0, 0.42], [1.42, -1.75, 2.02, 0.42], [1.88, -1.34, 2.05, 0.41], [2.81, -0.62, 2.02, 0.35], [3.73, 0.04, 2.03, 0.29], [4.4, 0.45, 2.0, 0.26]],
  f22: [[1.9, -2.6, 4.7, 0.24], [2.54, -2.1, 4.7, 0.23], [3.16, -1.6, 4.45, 0.22], [4.41, -0.45, 3.86, 0.14], [5.65, 0.7, 3.44, 0.07], [6.2, 1.2, 3.12, 0.02]],
  conc: Object.assign([[1.5, -14.3, 12.6, 0.22], [2.5, -12.0, 12.6, 0.16], [4, -6.5, 12.4, 0.08], [6.5, -0.3, 12.1, -0.02], [9, 3.1, 12.0, -0.14], [12, 8.2, 11.6, -0.42]], { thin: 0.42 }),
  sr71: Object.assign([[1.2, -12.0, 8.0, 0.10], [2.2, -3.0, 8.0, 0.06], [5.6, 2.6, 8.0, 0.0], [6.6, 4.9, 8.4, -0.04], [8.1, 7.5, 8.4, -0.06]], { thin: 0.5 }),
  su35: [[1.3, -6.0, 2.6, 0.66], [2.2, -2.4, 2.6, 0.62], [3.4, -1.5, 2.98, 0.60], [4.5, -0.5, 3.2, 0.58], [5.6, 0.44, 3.5, 0.57], [7.1, 1.8, 3.9, 0.56]],
  mig29: [[1.0, -4.6, 2.4, 0.46], [1.75, -1.9, 2.45, 0.41], [2.8, -0.86, 2.59, 0.37], [3.9, 0.1, 2.79, 0.32], [5.0, 1.08, 3.0, 0.27], [5.6, 1.71, 3.08, 0.23]],
  f35: [[1.75, -2.1, 3.0, 0.4], [2.11, -1.75, 2.9, 0.39], [2.63, -1.4, 2.75, 0.37], [3.66, -0.7, 2.63, 0.37], [4.7, 0.0, 2.2, 0.36], [5.15, 0.3, 2.05, 0.35]],
};
function wingSheet(T) {
  const hi = T.thin || 1, NX = 16, NZ = 9, pos = [], uv = [], ix = [], at = u => { const k = u * (T.length - 1), i = Math.min(T.length - 2, k | 0), f = k - i; return T[i].map((v, c) => v + (T[i + 1][c] - v) * f); };
  for (const sd of [-1, 1]) for (let layer = 0; layer < 3; layer++) { const o = pos.length / 3; for (let i = 0; i <= NX; i++) { const u = i / NX, [x, a, b, y] = at(u), c = b - a; for (let j = 0; j <= NZ; j++) { const w = j / NZ; pos.push(sd * x, y + 0.02 + (0.025 + 0.05 * layer) * hi * c * Math.sin(Math.PI * Math.min(1, Math.pow(w * 0.8, 0.6))) ** 1.2, a + c * (0.05 + w * 1.25)); uv.push(u, w); } } for (let i = 0; i < NX; i++) for (let j = 0; j < NZ; j++) { const a = o + i * (NZ + 1) + j, b = a + NZ + 1; ix.push(a, b, a + 1, a + 1, b, b + 1); } }
  const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3)); g.setAttribute('uv', new THREE.Float32BufferAttribute(uv, 2)); g.setIndex(ix); g.computeVertexNormals(); return g;
}

const UP1 = new THREE.Vector3(0, 1, 0);
export async function makeFx(gfx) {
  const { scene } = gfx, tex = await pic('w/cloud.webp', { srgb: 1 }), MAX = gfx.level.trees > 0.5 ? 640 : 320;
  // ---- puffs ----
  const g = new THREE.InstancedBufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute([-1, -1, 0, 1, -1, 0, 1, 1, 0, -1, 1, 0], 3)); g.setIndex([0, 1, 2, 0, 2, 3]);
  const A = new THREE.InstancedBufferAttribute(new Float32Array(MAX * 4), 4), B = new THREE.InstancedBufferAttribute(new Float32Array(MAX * 4), 4), K = new THREE.InstancedBufferAttribute(new Float32Array(MAX * 2), 2); for (const x of [A, B, K]) x.setUsage(THREE.DynamicDrawUsage); g.setAttribute('at', A); g.setAttribute('co', B); g.setAttribute('kd', K); g.instanceCount = 0;
  const m = new THREE.Mesh(g, mod(new THREE.MeshBasicMaterial({ transparent: true, depthWrite: false, premultipliedAlpha: true }), 'puff', sh => {
    Object.assign(sh.uniforms, G, { tC: { value: tex } });
    sh.vertexShader = sh.vertexShader.replace('#include <common>', '#include <common>\nattribute vec4 at,co;attribute vec2 kd;varying vec2 q,pp;varying vec4 cc;varying float hot,gy;' + HEIGHT_GLSL).replace('#include <begin_vertex>', 'vec3 transformed=at.xyz;').replace('#include <project_vertex>', 'vec4 mvPosition=viewMatrix*vec4(at.xyz,1.);float r=kd.x,ca=cos(r),sa=sin(r);pp=position.xy;vec2 oo=mat2(ca,sa,-sa,ca)*position.xy*at.w;mvPosition.xy+=oo;gy=(at.y+(vec3(oo,0.)*mat3(viewMatrix)).y-max(hAt(at.xz),0.))/max(at.w*.55,.05);gl_Position=projectionMatrix*mvPosition;float k=floor(mod(kd.y,16.));q=(vec2(mod(k,4.),floor(k/4.))+position.xy*.47+.5)*.25;cc=co;hot=floor(kd.y/16.);');
    sh.fragmentShader = sh.fragmentShader.replace('#include <common>', '#include <common>\nuniform sampler2D tC;uniform vec3 uSunE;varying vec2 q,pp;varying vec4 cc;varying float hot,gy;').replace('#include <opaque_fragment>', `vec4 t=texture2D(tC,q);float soft=smoothstep(1.,.25,length(pp));float al=mix(t.a,soft,.45)*soft*cc.a*smoothstep(0.,1.,gy);if(al<.004)discard;
      vec3 l=uSunE*(.17+.12*pp.y)+skyAt(vec3(0.,1.,0.))*.75;gl_FragColor=hot>.5?vec4(cc.rgb*al,al*.35):vec4(cc.rgb*l*(.75+.35*t.r)*al,al);`).replace('#include <fog_fragment>', 'gl_FragColor.rgb=mix(gl_FragColor.rgb,haze(gl_FragColor.rgb/max(gl_FragColor.a,.001),vRel)*gl_FragColor.a,1.-hot);').replace('#include <premultiplied_alpha_fragment>', '');
  })); m.frustumCulled = false; m.renderOrder = 10; scene.add(m);
  const P = []; let seed = 1; const rnd = () => { seed = (seed * 16807) % 2147483647; return seed / 2147483647; }, rs = () => rnd() * 2 - 1;
  // one puff: position, speed, size, growth per second, life, colour, strength, how much it rises, drag, glowing or not
  function puff(o) { if (P.length >= MAX) P.shift(); P.push({ age: 0, rot: rnd() * 6.28, k: rnd() * 16 | 0, spin: rs() * 0.5, up: 0, drag: 1.5, hot: 0, a: 0.5, ...o }); }

  // ---- ribbons behind wing tips and engines ----
  const RN = 90; function ribbon(life, w0, w1, mul, rope = false, tint = null) { let run = 0;
    const pts = [], geo = new THREE.BufferGeometry(), pos = new THREE.BufferAttribute(new Float32Array(RN * 6), 3), al = new THREE.BufferAttribute(new Float32Array(RN * 8), 4), ix = []; for (let i = 0; i < RN - 1; i++) { const a = i * 2; ix.push(a, a + 1, a + 2, a + 2, a + 1, a + 3); } geo.setAttribute('position', pos); geo.setAttribute('al', al); geo.setIndex(ix);
    const o = new THREE.Mesh(geo, mod(new THREE.MeshBasicMaterial({ transparent: true, depthWrite: false, side: THREE.DoubleSide }), 'ribbon' + (rope ? 1 : tint ? 2 : 0), sh => { Object.assign(sh.uniforms, G); if (tint) sh.uniforms.uTint = tint; sh.vertexShader = sh.vertexShader.replace('#include <common>', '#include <common>\nattribute vec4 al;varying vec4 vl;').replace('#include <begin_vertex>', '#include <begin_vertex>\nvl=al;'); sh.fragmentShader = sh.fragmentShader.replace('#include <common>', '#include <common>\nuniform vec3 uSunE;uniform sampler2D uDetail;varying vec4 vl;' + (tint ? 'uniform vec3 uTint;' : '')).replace('#include <opaque_fragment>', `float lump=1.;float y=vl.y,e=1.-abs(y),u=vl.w,z=vl.z;float soft=e*e*(3.-2.*e);${rope ? `
        // young: two threads wound round each other. Older: they melt into a loose, patchy tube
        float ph=z*3.4,s1=sin(ph),s2=sin(ph+3.14);float th=exp(-pow((y-s1*.45)*4.2,2.))*(.65+.35*cos(ph))+exp(-pow((y-s2*.45)*4.2,2.))*(.65-.35*cos(ph));float n=texture2D(uDetail,vec2(z*.021,y*.05+.3)).r*.6+texture2D(uDetail,vec2(z*.09,.7+y*.08)).g*.4;soft=mix(mix(soft,th,smoothstep(.02,.18,u)*.4),soft*.75,smoothstep(.25,.7,u))*smoothstep(-.05+.62*u,.30+.55*u,n+.12);` : tint ? 'float bl=texture2D(uDetail,vec2(z*.045,.2+y*.05)).g*.6+texture2D(uDetail,vec2(z*.13,.7+y*.16)).r*.4,n=texture2D(uDetail,vec2(z*.028,y*.13+.3)).r*.5+texture2D(uDetail,vec2(z*.09,.6+y*.3)).g*.5,m=texture2D(uDetail,vec2(z*.012+.4,.1)).g-.5;float yy=y+m*1.2*smoothstep(0.,.12,u);float ee=max(0.,1.-yy*yy*(.85+2.6*max(0.,bl-.28)));soft=smoothstep(0.,.75,ee)*mix(.95,smoothstep(.12+.45*u,.62+.35*u,n+.24),smoothstep(0.,.16,u));lump=.62+.62*n-.16*yy;' : ''}float a=vl.x*soft;if(a<.003)discard;gl_FragColor=vec4((uSunE*.26+skyAt(vec3(0.,1.,0.))*.8)${tint ? '*mix(uTint,vec3(1.),.12)*lump' : ''},a);`); }));
    o.frustumCulled = false; o.renderOrder = 9; o.visible = false; scene.add(o); let last = 0; const d = new THREE.Vector3(), e = new THREE.Vector3(), c = new THREE.Vector3();
    return { push(x, y, z, k, dt) { last += dt; if (last < life / RN) { if (pts.length) Object.assign(pts[pts.length - 1], { x, y, z }); return; } last = 0; if (k <= 0.01 && (!pts.length || pts[pts.length - 1].k <= 0.01)) { if (!pts.length) return; k = 0; } { const q = pts[pts.length - 1]; if (q) run += Math.min(60, Math.hypot(x - q.x, y - q.y, z - q.z)); if (run > 4000) run -= 4000; } pts.push({ x, y, z, k, t: 0, s: run, a: rnd() * 6.28 }); if (pts.length > RN) pts.shift(); },
      clear() { pts.length = 0; o.visible = false; }, live: () => pts.length > 0, free() { scene.remove(o); geo.dispose(); },
      draw(cam, dt) { for (const p of pts) p.t += dt; while (pts.length && pts[0].t > life) pts.shift(); const n = pts.length; o.visible = n > 2 && pts.some(p => p.k > 0.01); if (!o.visible) return;
        for (let i = 0; i < n; i++) { const p = pts[i], a = pts[Math.max(0, i - 1)], b = pts[Math.min(n - 1, i + 1)], u = p.t / life, w = w0 + (w1 - w0) * Math.sqrt(u); d.set(b.x - a.x, b.y - a.y, b.z - a.z); c.set(p.x, p.y, p.z); if (rope) { const g = u * u * 0.55; c.x += Math.sin(p.s * 0.11 + p.t * 2) * g; c.y += Math.cos(p.s * 0.13 + p.t * 2.3) * g - u * 0.5; c.z += Math.sin(p.s * 0.09 + 2) * g; } e.copy(cam.position).sub(c).cross(d).normalize().multiplyScalar(w); if (!Number.isFinite(e.x)) e.set(0, w, 0); pos.setXYZ(i * 2, c.x + e.x, c.y + e.y, c.z + e.z); pos.setXYZ(i * 2 + 1, c.x - e.x, c.y - e.y, c.z - e.z); const k = p.k * mul * (1 - u) * (tint ? 1 : smooth(0, 0.02, u)); al.setXYZW(i * 2, k, 1, p.s, u); al.setXYZW(i * 2 + 1, k, -1, p.s, u); }
        geo.setDrawRange(0, Math.max(0, n - 1) * 6); pos.needsUpdate = al.needsUpdate = true; } };
  }
  const tips = [ribbon(1.4, 0.022, 0.24, 0.55, true), ribbon(1.4, 0.022, 0.24, 0.55, true)], strakes = [ribbon(0.15, 0.03, 0.34, 0.26, true), ribbon(0.15, 0.03, 0.34, 0.26, true)], trails = [ribbon(16, 0.6, 5, 0.6), ribbon(16, 0.6, 5, 0.6)];

  // one set of flames and vapour that rides on a plane
  function rig(plane, id, span, length) {
    const jets = (JETS[id] || []).slice(), fl = [], grp = new THREE.Group(); plane.group.add(grp); const fighter = id[0] === 'f' || id === 'mig29' || id === 'su35', fire = fighter || id === 'sr71' || id === 'conc';
    if (fire) for (const j of jets) { const f = new THREE.Mesh(flameGeo, flameMat()); f.position.set(j[0], j[1], j[2] - 0.35); f.scale.set(j[3], j[3], 6); f.renderOrder = 11; f.visible = false; grp.add(f); const glow = new THREE.Mesh(new THREE.CircleGeometry(j[3] * 0.92, 24), new THREE.MeshBasicMaterial({ color: 0, transparent: true, blending: THREE.AdditiveBlending, depthWrite: false, fog: false, side: THREE.DoubleSide })); glow.position.set(j[0], j[1], j[2] - 0.75); glow.renderOrder = 10.5; grp.add(glow); fl.push({ f, glow, j }); }
    let wing = null, cone = null;
    if (fire) {
      const w = wingSheet(WINGS[id] || WINGS.f16);
      wing = new THREE.Mesh(w, vapourMat()); wing.renderOrder = 7; wing.visible = false; grp.add(wing);
      cone = [true, false].map(back => { const o = new THREE.Mesh(coneGeo, coneMat(back)); if (fighter) { o.scale.set(span * 0.60, span * 0.52, length * 0.44); o.position.set(0, 0.1, -length * 0.17); } else { o.scale.set(span * 0.62, span * 0.50, length * 0.30); o.position.set(0, 0.1, id === 'conc' ? -8 : -3); } o.renderOrder = back ? 6.9 : 11.5; o.visible = false; grp.add(o); return o; });
    }
    // ---- lamps: red left, green right, white tail, turning beacon, flashing strobes, landing light ----
    // Each one is a real glass lens on the plane; the shine is drawn round it, small by day and larger in the dark.
    const NL = 10, lg = new THREE.BufferGeometry(), lp = new THREE.Float32BufferAttribute(new Float32Array(NL * 3), 3), lc = new THREE.Float32BufferAttribute(new Float32Array(NL * 3), 3), lz = new THREE.Float32BufferAttribute(new Float32Array(NL), 1); lg.setAttribute('position', lp); lg.setAttribute('c', lc); lg.setAttribute('z', lz);
    const lamp = new THREE.Points(lg, new THREE.ShaderMaterial({ transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, uniforms: { uH: { value: 800 }, uN: { value: 0 } }, vertexShader: 'attribute vec3 c;attribute float z;uniform float uH,uN;varying vec3 v;varying float core;void main(){vec4 m=modelViewMatrix*vec4(position,1.);float D=max(length(m.xyz),1.);m.xyz*=1.-.16/D;gl_Position=projectionMatrix*m;float px=uH*z/max(-m.z,.5),wide=mix(9.,17.,uN);float s=px*wide;gl_PointSize=clamp(s,2.4,170.);core=clamp(px/max(gl_PointSize,1.)*1.0,.02,1.);v=c*clamp(s/2.4,.25,1.);}', fragmentShader: 'varying vec3 v;varying float core;uniform float uN;void main(){vec2 q=gl_PointCoord*2.-1.;float r=length(q);if(max(v.r,max(v.g,v.b))<.002)discard;float hot=smoothstep(core*1.6,core*.5,r),h=exp(-r*r*22.)*.34+exp(-r*6.)*.10*smoothstep(1.,.5,r);float a=atan(q.y,q.x);h+=uN*pow(abs(cos(a*3.+.4)),46.)*exp(-r*7.)*.10*smoothstep(1.,.4,r);gl_FragColor=vec4(mix(v,vec3(max(v.r,max(v.g,v.b))),hot*.6)*(hot*2.2+h),1.);}' })); lamp.frustumCulled = false; lamp.renderOrder = 12; grp.add(lamp);
    // the size comes from the camera that really looks: worked out earlier, the first picture of a new view used the old zoom and showed the lamps ten times too big
    lamp.onBeforeRender = (r, sc, cm) => { lamp.material.uniforms.uH.value = gfx.info.h * cm.projectionMatrix.elements[5] / 2; lamp.material.uniformsNeedUpdate = true; };
    const small = id === 'c172' ? 0.8 : fighter ? 0.9 : id === 'sr71' ? 0.8 : id === 'conc' ? 1.3 : 2, lensG = new THREE.SphereGeometry(1, 16, 10), lens = new THREE.InstancedMesh(lensG, new THREE.MeshPhysicalMaterial({ roughness: 0.08, metalness: 0, clearcoat: 1, clearcoatRoughness: 0.05 }), NL), seatG = new THREE.CylinderGeometry(1, 1.12, 0.5, 18), rim = new THREE.InstancedMesh(seatG, new THREE.MeshStandardMaterial({ color: 0x9a9c9f, roughness: 0.35, metalness: 0.7 }), 2), lm = new THREE.Matrix4(), lcol = new THREE.Color(); lens.frustumCulled = rim.frustumCulled = false; lens.castShadow = false; grp.add(lens, rim);
    const LENS = [[0.045, 0.035, 0.10, 0x7a0500], [0.045, 0.035, 0.10, 0x00652a], [0.035, 0.035, 0.05, 0xd8dadc], [0.055, 0.075, 0.055, 0x8a0300], [0.055, 0.06, 0.055, 0x8a0300], [0.03, 0.03, 0.045, 0xe4e6e8], [0.03, 0.03, 0.045, 0xe4e6e8], [0.085, 0.085, 0.03, 0xe4e6e8], [0.085, 0.085, 0.03, 0xe4e6e8], [0, 0, 0, 0]]; let placed = '';
    const seatLamps = P => { const k = P.map(p => p[0].map(v => v.toFixed(2)).join()).join('|'); if (k === placed) return; placed = k; P.forEach(([p], i) => { const L = LENS[i]; lm.makeScale(L[0] * small || 1e-5, L[1] * small || 1e-5, L[2] * small || 1e-5).setPosition(p[0], p[1], p[2]); lens.setMatrixAt(i, lm); lens.setColorAt(i, lcol.setHex(L[3])); if (i === 3 || i === 4) { lm.makeScale(0.062 * small, 0.05 * small, 0.062 * small).setPosition(p[0], p[1] + (i === 3 ? -0.045 : 0.035) * small, p[2]); rim.setMatrixAt(i - 3, lm); } }); lens.instanceMatrix.needsUpdate = rim.instanceMatrix.needsUpdate = true; lens.instanceColor.needsUpdate = true; };
    const pool = new THREE.Mesh(new THREE.PlaneGeometry(1, 1, 1, 1).rotateX(-Math.PI / 2), new THREE.ShaderMaterial({ transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, polygonOffset: true, polygonOffsetFactor: -1, polygonOffsetUnits: -10, uniforms: { k: { value: 0 } }, vertexShader: 'varying vec2 q;void main(){q=uv*2.-1.;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}', fragmentShader: 'varying vec2 q;uniform float k;void main(){float w=.35+.65*(q.y*.5+.5);float r=length(vec2(q.x/w,q.y));gl_FragColor=vec4(vec3(1.,.93,.80)*k*pow(max(0.,1.-r),1.6),1.);}' })); pool.frustumCulled = false; pool.visible = false; pool.renderOrder = 6; scene.add(pool);
    const wp = new THREE.Vector3(), wd = new THREE.Vector3(), l0 = new THREE.Vector3(), l1 = new THREE.Vector3();
    function lights(S, tt, cam, env, s) {
      const T = plane.tip || [span / 2, 0, 0], F = plane.fin || [0, 1, length * 0.4], B = plane.tail || [0, 0, length / 2], U = plane.low || [0, -1, 0], on = S.power() ? 1 : 0, L = S.L, night = Math.min(1, gfx.exposure / 2.2), big = id.length === 4 && id !== 'c172' ? 2 : 1, flash = p => (tt * 0.9 + p) % 1 < 0.05 || ((tt * 0.9 + p) % 1 > 0.12 && (tt * 0.9 + p) % 1 < 0.16) ? 1 : 0, turn = Math.pow(Math.max(0, Math.cos(tt * 5.2)), 10), e = (0.5 + night) / gfx.exposure;
      const ok0 = plane.lampAt ? plane.lampAt(0, l0) : false, ok1 = plane.lampAt ? plane.lampAt(1, l1) : false; LENS[7][0] = LENS[7][1] = ok0 ? 0.085 : 0; LENS[8][0] = LENS[8][1] = ok1 ? 0.085 : 0; if (!S.other) CABIN.uCabin.value = on * (0.35 + night) / gfx.exposure * 6;
      const V = plane.nav, w = V ? [V[0], V[1], V[2]] : [T[0], T[1], T[2] - 0.4], v = V ? [V[0], V[1], V[2] + 0.12] : T;      // the coloured lamps, and the white flash beside them
      const P = [[[-w[0], w[1], w[2]], [1, 0.06, 0.03], 3 * L.nav, 0.7], [w, [0.05, 1, 0.35], 2.4 * L.nav, 0.7], [B, [1, 0.95, 0.9], 2 * L.nav, 0.6], [[F[0], F[1] + 0.05, F[2]], [1, 0.05, 0.03], 9 * turn * L.beacon, 1.0], [U, [1, 0.05, 0.03], 9 * turn * L.beacon, 1.0], [[-v[0], v[1], v[2]], [1, 1, 1], 26 * flash(0) * L.strobe, 1.1], [v, [1, 1, 1], 26 * flash(0) * L.strobe, 1.1], [ok0 ? [l0.x, l0.y, l0.z] : B, [1, 0.95, 0.85], ok0 ? 14 * Math.max(L.land, L.taxi * 0.5) : 0, 1.7], [ok1 ? [l1.x, l1.y, l1.z] : B, [1, 0.95, 0.85], ok1 ? 14 * Math.max(L.land, L.taxi * 0.5) : 0, 1.7], [B, [0, 0, 0], 0, 0.1]];
      wd.set(0, 0, 1).applyQuaternion(plane.group.quaternion); wp.copy(cam.position).sub(plane.group.position).normalize(); const front = Math.max(0, -wp.dot(wd));
      P.forEach(([p, c, k, z], i) => { const a = k * on * e * (i > 6 ? 0.06 + Math.pow(front, 6) : 1); lp.setXYZ(i, p[0], p[1], p[2]); lc.setXYZ(i, c[0] * a, c[1] * a, c[2] * a); lz.setX(i, z * 0.055 * small); }); seatLamps(P); lamp.material.uniforms.uN.value = clamp((gfx.exposure - 1) / 4, 0, 1); lp.needsUpdate = lc.needsUpdate = lz.needsUpdate = true; lamp.visible = on > 0;
      // the patch of light on the ground ahead, once it is dark enough to matter
      const h = s.p[1] - env.height(s.p[0], s.p[2]), k = on * Math.max(L.land, L.taxi * 0.4) * clamp((gfx.exposure - 1.2) / 2.5, 0, 1) * clamp(1 - (h - 20) / 160, 0, 1); pool.visible = k > 0.01; if (pool.visible) { const reach = 26 * big + h * 7, l = 40 * big + h * 5; wd.set(0, 0, -1).applyQuaternion(plane.group.quaternion).setY(0).normalize(); const x = s.p[0] + wd.x * reach, z = s.p[2] + wd.z * reach; pool.position.set(x, env.height(x, z) + 0.12, z); pool.rotation.y = Math.atan2(-wd.x, -wd.z); pool.scale.set(l * 0.62, 1, l); pool.material.uniforms.k.value = k * 0.5 / Math.sqrt(1 + h * 0.05); }
    }
    const inv = new THREE.Matrix4(); let t = 0;
    return { grp, jets, lights, free() { scene.remove(pool); }, pose(c, cam, dt) {
      t += dt; const b = c.burner || 0; for (const { f, glow, j } of fl) { f.visible = b > 0.02; const wide = j[3] * (0.82 + 0.18 * (c.noz ?? 1)), len = 6 + 11 * b; f.scale.set(wide, wide, len * wide); f.material.uniforms.len.value = len; f.updateWorldMatrix(true, false); inv.copy(f.matrixWorld).invert(); f.material.uniforms.eye.value.copy(cam.position).applyMatrix4(inv); f.material.uniforms.on.value = smooth(0, 0.25, b); f.material.uniforms.t.value = t % 50; f.material.uniforms.bright.value = 1 / Math.pow(gfx.exposure, 0.55); const h = (smooth(0.4, 1, c.thr) * 0.25 + b * 2.2) / Math.pow(gfx.exposure, 0.55); glow.material.color.setRGB(h, h * 0.36, h * 0.1); }
      if (wing) { const v = c.vapour || 0, k = c.cone || 0, day = gfx.exposure > 3 ? 0.03 : 0.22; wing.visible = v > 0.02; if (wing.visible) { const u = wing.material.uniforms; u.a.value = v; u.t.value = t % 100; u.amb.value.setRGB(day * 0.8, day * 0.95, day * 1.2); }
        for (const o of cone) { o.visible = k > 0.015; if (!o.visible) continue; const u = o.material.uniforms; u.a.value = k; u.t.value = t % 50; u.amb.value.setRGB(day * 1.25, day * 1.5, day * 1.9); o.updateWorldMatrix(true, false); inv.copy(o.matrixWorld).invert(); u.eye.value.copy(cam.position).applyMatrix4(inv); u.sun.value.copy(G.uSunDir ? G.uSunDir.value : UP1).transformDirection(inv); } }
    } };
  }

  const v = new THREE.Vector3(), w = new THREE.Vector3(), toW = (q, p, a) => { v.set(a[0], a[1], a[2]).applyQuaternion(q); return [p.x + v.x, p.y + v.y, p.z + v.z]; };
  let acc = 0, burn = 0, wash = 0, boom = false; const wasDown = [0, 0, 0];
  function update(dt, s, PL, me, R, cam, env, visible) {
    const q = me.group.quaternion, p = me.group.position, sp = Math.hypot(s.v[0], s.v[1], s.v[2]), wet = G.uWet.value, gs = Math.hypot(s.v[0], s.v[2]);
    // tyres: smoke where rubber meets the runway, dust on grass, spray when it is wet
    PL.wheels.forEach((wh, i) => {
      const c = toW(q, p, [wh.r[0], wh.r[1] + (s.comp ? s.comp[i] : 0), wh.r[2]]), dn = s.on && s.on[i], y = env.height(c[0], c[2]) + 0.05, big = PL.kind === 'airliner' ? 2.6 : PL.kind === 'fighter' ? 1 : 0.55, hard = env.paved(c[0], c[2]);
      const sk = s.skid ? s.skid[i] : 0;
      if (dn && sk > 0.12 && hard) for (let k = 0, m = Math.min(5, 1 + sk * 4) | 0; k < m; k++) puff({ x: c[0] + rs() * 0.2 * big - s.v[0] * dt * (k + rnd()) / m, y: y + (0.12 + rnd() * 0.3) * big, z: c[2] + rs() * 0.2 * big - s.v[2] * dt * (k + rnd()) / m, vx: s.v[0] * (0.12 + rnd() * 0.25) + rs(), vy: 0.5 + rnd() * 1.1, vz: s.v[2] * (0.12 + rnd() * 0.25) + rs(), s: (0.22 + rnd() * 0.22) * big, gr: (1.5 + rnd() * 1.6) * big, life: 0.9 + rnd() * 1.9, c: wet > 0.5 ? [0.9, 0.95, 1] : [0.80, 0.82, 0.86], a: (0.16 + rnd() * 0.16) * Math.min(1, sk + 0.3), up: 0.35 });
      if (dn && !hard && gs > 6 && rnd() < gs / 40) puff({ x: c[0], y, z: c[2], vx: s.v[0] * 0.25 + rs(), vy: 0.8 + rnd(), vz: s.v[2] * 0.25 + rs(), s: 0.25 * big, gr: 1.5 * big, life: 1.6, c: [0.46, 0.38, 0.26], a: 0.32 });
      if (dn && hard && wet > 0.3 && gs > 9) for (let k = 0; k < 3; k++) { const f = smooth(9, 60, gs); puff({ x: c[0] + rs() * 0.12 * big, y: y + 0.2 * big, z: c[2] + rs() * 0.12 * big, vx: s.v[0] * (0.35 + rnd() * 0.3) + rs() * (0.6 + f * 2), vy: (0.5 + rnd() * 1.7) * f * 1.3, vz: s.v[2] * (0.35 + rnd() * 0.3) + rs() * (0.6 + f * 2), s: 0.16 * big, gr: (1.0 + f * 1.6) * big, life: 0.35 + rnd() * 0.5, c: [0.95, 0.98, 1.02], a: 0.20 + 0.22 * f, up: -5, drag: 2.6 }); }
      if (dn && !wasDown[i]) wasDown[i] = 1; else if (!dn) wasDown[i] = 0;
    });
    // engine breath: heat shimmer, and grey exhaust at high power
{ // No engine, no heat. At idle a short weak shimmer, at full power a long strong one; behind an afterburner it starts where the flame ends
      const H = gfx.heat, hot = visible && PL.kind !== 'prop' ? smooth(0.12, 0.85, s.run ?? 1) : 0, d = cam.position.distanceTo(p); let any = 0; const f = Math.tan(cam.fov * Math.PI / 360); H.tv.value.set(f * cam.aspect, f);
      for (let i = 0; i < 4; i++) { const j = R.jets[i], k = hot > 0.01 && j && d < 420 ? hot * (0.22 + 0.78 * Math.pow(Math.max(s.thr, (s.rev || 0) * 0.5), 1.2)) : 0; H.D[i].w = k; if (!k) continue; any = 1; v.set(j[0], j[1], j[2]).applyQuaternion(q).add(p).applyMatrix4(cam.matrixWorldInverse); w.set(0, 0, 1).applyQuaternion(q).transformDirection(cam.matrixWorldInverse); H.A[i].set(v.x, v.y, v.z, j[3] * 1.05); const b = s.burner || 0; H.D[i].set(w.x, w.y, w.z, k); H.L[i].set(j[3] * (7 + 30 * s.thr + 26 * b), b * j[3] * 13, 12 + 46 * s.thr, 0); }
      H.on.value = any; }
    acc += dt; if (acc > 0.05) { acc = 0; if (PL.kind !== 'prop' && s.thr > 0.75 && (s.run ?? 1) > 0.8 && (s.burner || 0) < 0.1 && sp < 140) for (const j of R.jets) { const a = toW(q, p, [j[0], j[1], j[2] + 2]); w.set(0, 0, 1).applyQuaternion(q); puff({ x: a[0], y: a[1], z: a[2], vx: s.v[0] + w.x * 60, vy: s.v[1] + w.y * 60, vz: s.v[2] + w.z * 60, s: j[3] * 0.8, gr: 4, life: 0.9, c: [0.35, 0.34, 0.34], a: 0.05, drag: 2.2 }); } }
    // jet blast: near the ground a hard-working engine picks up whatever lies behind it. Dry concrete gives dust, grass gives earth and straw, wet ground gives spray
    { const run = s.run ?? 1, prop = PL.kind === 'prop', pw = prop ? 0 : clamp((s.thr - 0.42) / 0.58, 0, 1) * run + (s.burner || 0) * 0.7 * run, h0 = p.y - env.height(p.x, p.z), low = 1 - smooth(PL.kind === 'airliner' ? 9 : 5, PL.kind === 'airliner' ? 24 : 15, h0); R.blast = (R.blast || 0) + (pw * low > 0.03 ? dt * (14 + 62 * pw) * low : 0); w.set(0, 0, 1).applyQuaternion(q); const wx = w.x, wy = w.y, wz = w.z, big = PL.kind === 'airliner' ? 1.7 : 1;
      while (R.blast > 1) { R.blast -= 1; const j = R.jets[Math.floor(rnd() * R.jets.length)] || [0, 0, 5, 0.5], a = toW(q, p, [j[0], j[1], j[2]]), hj = Math.max(0.4, a[1] - env.height(a[0], a[2])), out = Math.max(5, hj * 4.5) + rnd() * (12 + 52 * pw) * big, x = a[0] + wx * out + rs() * (0.8 + out * 0.10), z = a[2] + wz * out + rs() * (0.8 + out * 0.10), y = env.height(x, z); if (a[1] + wy * out - y > 9 * big) continue; if (env.isWater(x, z)) { puff({ x, y: 0.3, z, vx: wx * 14, vy: 2 + rnd() * 3, vz: wz * 14, s: 0.7, gr: 3.5, life: 1.2, c: [0.95, 0.98, 1], a: 0.22, up: -2, drag: 1.4 }); continue; }
        const hard = env.paved(x, z), v0 = (12 + 26 * pw) * Math.exp(-out / 60) + sp * 0.0, k = wet > 0.35 ? [0.88, 0.92, 0.97] : hard ? [0.70, 0.65, 0.57] : [0.50, 0.39, 0.25], amt = wet > 0.35 ? 0.24 : hard ? 0.30 : 0.40;
        puff({ x, y: y + 0.25, z, vx: wx * v0 + s.v[0] * 0.05 + rs() * 3, vy: 0.4 + rnd() * (0.9 + 2.6 * pw), vz: wz * v0 + s.v[2] * 0.05 + rs() * 3, s: (0.5 + rnd() * 0.6) * big, gr: (3.2 + rnd() * 3.4) * big, life: 1.6 + rnd() * 2.2, c: k, a: amt * (0.55 + 0.45 * pw), up: 0.5, drag: 0.85 });
        if (!hard && wet < 0.3 && rnd() < 0.35 * pw) puff({ x, y: y + 0.1, z, vx: wx * v0 * 1.2 + rs() * 5, vy: 3 + rnd() * 6, vz: wz * v0 * 1.2 + rs() * 5, s: 0.045 + rnd() * 0.05, gr: 0.01, life: 0.9 + rnd() * 0.7, c: rnd() < 0.5 ? [0.16, 0.12, 0.07] : [0.24, 0.24, 0.09], a: 0.95, up: -9, drag: 0.5 }); }
      // starting up: a grey breath out of the tailpipe as the fuel lights
      // Fuel that is sprayed in before it burns comes out as a pale mist, then a short grey cough, then it runs clean. Some engines smoke more than others, a warm one hardly at all
      if (visible && s.eng) s.eng.forEach((e, i) => { if (!e.on || !e.cold || e.r >= 0.62 || e.r < 0.17) return; const r = (e.r - 0.17) / 0.45, m = SMOKY[PL.id] ?? 0.6, k = m * (0.25 + 0.75 * e.cold) * (r < 0.10 ? r * 10 : Math.pow(1 - r, 1.6)), pale = r < 0.22, S = R.jets.filter(j => R.jets.length < 2 || (i ? j[0] > 0 : j[0] < 0));
        if (prop) { if (i || rnd() > dt * 60 * k) return; const a = toW(q, p, [0.36, -0.62, -PL.length * 0.29]); puff({ x: a[0], y: a[1], z: a[2], vx: wx * 5 + rs() * 0.6, vy: -0.2 + rnd() * 0.5, vz: wz * 5 + rs() * 0.6, s: 0.14, gr: 1.1, life: 1.3 + rnd(), c: [0.58, 0.60, 0.66], a: 0.42 * k + 0.08, up: 0.35, drag: 1.5 }); return; }
        for (const j of S) { if (rnd() > dt * (9 + 17 * k)) continue; const a = toW(q, p, [j[0] + rs() * j[3] * 0.4, j[1] + rs() * j[3] * 0.4, j[2] + 0.4]), v = 8 + 22 * r + 5 * rnd(), g = pale ? 0.86 : 0.50 + 0.12 * rnd(); puff({ x: a[0], y: a[1], z: a[2], vx: wx * v + rs() * 0.7, vy: wy * v + 0.3 + rnd() * 0.5, vz: wz * v + rs() * 0.7, s: j[3] * (0.45 + 0.5 * rnd()), gr: (1.0 + 1.3 * rnd()) * big, life: 1.8 + rnd() * 2.6, c: [g, g * 1.01, g * 1.04], a: 0.05 + 0.17 * k, up: 0.42, drag: 0.55 + 0.4 * rnd() }); } }); }
    // vapour: damp air turns to cloud where the wing pulls hard, and near the speed of sound
    const air = Math.exp(-Math.max(0, p.y) / 5200) * (wet > 0.5 ? 1.35 : 1), qn = clamp(sp / 140, 0, 1.2), lift = clamp((s.g - 3.4) / 4.2, 0, 1) * qn * air, ma = s.mach || 0, damp = smooth(0.46, 0.80, air), near = smooth(0.945, 0.985, ma) * (1 - smooth(1.015, 1.07, ma)); R.breath = (R.breath || 0) + dt;
    // it comes and goes as the plane flies through damper and drier air
    if (PL.delta && PL.kind === 'airliner' && !s.wheelsDown) { v.set(0, 1, 0).applyQuaternion(q); const u = -(v.x * s.v[0] + v.y * s.v[1] + v.z * s.v[2]), al = Math.asin(clamp(u / Math.max(20, sp), -1, 1)) * 57.3; R.high = smooth(8.5, 14, al) * smooth(48, 68, sp) * damp * 0.62; } else R.high = 0;      // a slender wing held nose-high tears a sheet of white vapour off its long front edge
    const cone = near * damp * (0.62 + 0.38 * Math.sin(R.breath * 1.9) * Math.sin(R.breath * 0.73 + 1) + 0.15 * Math.sin(R.breath * 7.1));
    R.vap = (R.vap || 0) + (Math.max(lift * 0.85, cone * 0.35, R.high || 0, s.cobra > 0 ? 0.95 * Math.min(1, Math.max(0, s.alpha - 0.3) * 1.6) * smooth(45, 85, Math.hypot(s.v[0], s.v[1], s.v[2])) : 0) - (R.vap || 0)) * Math.min(1, dt * 7); R.con = (R.con || 0) + (Math.max(0, cone) - (R.con || 0)) * Math.min(1, dt * 9);
    const tipK = clamp((s.g - (PL.kind === 'fighter' ? 2.6 : 1.5)) / 2.2, 0, 1) * smooth(45, 95, sp) * air * (PL.kind === 'prop' ? 0 : 1), tx = PL.tipY !== undefined ? PL.tipY : 0, tz = (PL.kind === 'fighter' ? 0.16 : 0.13) * PL.length * (PL.id === 'f35' ? 0.75 : 1);
    // the sharp edges in front of a fighter's wing roll the air up into two thick ropes over the back
    { const F = { f16: [0.95, 0.42, -2.6], f22: [1.35, 0.55, -4.2], f35: [1.35, 0.62, -3.6], mig29: [1.05, 0.48, -4.0], su35: [1.35, 0.65, -5.4] }[PL.id], k = F ? clamp((s.g - 4.2) / 3, 0, 1) * smooth(60, 110, sp) * air : 0; [-1, 1].forEach((sd, i) => { const a = F ? toW(q, p, [sd * F[0], F[1], F[2]]) : [p.x, p.y, p.z]; strakes[i].push(a[0], a[1], a[2], visible ? k * 0.8 : 0, dt); }); }
    [-1, 1].forEach((sd, i) => { const tp = me.tip, a = toW(q, p, tp ? [sd * tp[0], tp[1], tp[2]] : [sd * PL.span / 2, tx, tz]); tips[i].push(a[0], a[1], a[2], visible ? tipK : 0, dt); const c = toW(q, p, R.jets.length ? [sd * (Math.abs(R.jets[R.jets.length - 1][0]) || 0.15), R.jets[R.jets.length - 1][1], R.jets[R.jets.length - 1][2] + (PL.kind === 'airliner' ? 9 : 4)] : [0, 0, PL.length * 0.5]); trails[i].push(c[0], c[1], c[2], PL.kind !== 'prop' ? smooth(7400, 8600, p.y) * clamp(s.thr * 2, 0, 1) : 0, dt); });
    // crash: fire and black smoke
    if (s.again) { s.again = false; boom = false; }
    if (s.crashed && !boom) { boom = true; burn = 9; const water = env.isWater(p.x, p.z); if (water) { burn = 0; for (let k = 0; k < 90; k++) puff({ x: p.x + rs() * 4, y: 0.5, z: p.z + rs() * 4, vx: rs() * 9 + s.v[0] * 0.15, vy: 6 + rnd() * 22, vz: rs() * 9 + s.v[2] * 0.15, s: 0.8, gr: 3.5, life: 1.6 + rnd() * 1.4, c: [0.95, 0.98, 1], a: 0.6, up: -9, drag: 0.7 }); } else for (let k = 0; k < 46; k++) puff({ x: p.x + rs() * 3, y: p.y + rnd() * 2, z: p.z + rs() * 3, vx: rs() * 13, vy: 3 + rnd() * 13, vz: rs() * 13, s: 1.6, gr: 6, life: 0.7 + rnd() * 0.8, c: [7, 2.1, 0.42], a: 0.8, hot: 1, drag: 2.2 }); }
    if (!s.crashed) { boom = false; burn = 0; }
    if (burn > 0) { burn -= dt; if (rnd() < 0.8) puff({ x: p.x + rs() * 2.5, y: p.y + 1, z: p.z + rs() * 2.5, vx: 1.5 + rs() * 1.5, vy: 6 + rnd() * 5, vz: rs() * 1.5, s: 1.6, gr: 3.2, life: 4.5, c: [0.05, 0.048, 0.046], a: 0.75, up: 1.2, drag: 0.35 }); if (rnd() < 0.7) puff({ x: p.x + rs() * 2, y: p.y + 0.4, z: p.z + rs() * 2, vx: rs(), vy: 4 + rnd() * 3, vz: rs(), s: 1.1, gr: 1.4, life: 0.6, c: [6, 1.8, 0.35], a: 0.7, hot: 1 }); }
    // washing the plane
    if (wash > 0) { wash -= dt; for (let k = 0; k < 6; k++) { const a = toW(q, p, [rs() * PL.span * 0.45, 2.5 + rnd() * 2, rs() * PL.length * 0.45]); puff({ x: a[0], y: a[1], z: a[2], vx: rs() * 2, vy: -3 - rnd() * 3, vz: rs() * 2, s: 0.35, gr: 1.6, life: 0.9, c: [0.95, 0.99, 1.05], a: 0.28, up: -4 }); } }
  }
  function draw(dt, cam) {
    for (const p of P) { p.age += dt; const k = Math.exp(-p.drag * dt); p.vx *= k; p.vz *= k; p.vy = p.vy * k + p.up * dt; p.x += p.vx * dt; p.y += p.vy * dt; p.z += p.vz * dt; p.s += p.gr * dt; p.gr *= Math.exp(-1.1 * dt); p.rot += p.spin * dt; }
    for (let i = P.length - 1; i >= 0; i--) if (P[i].age > P[i].life) P.splice(i, 1);
    const c = cam.position; for (const p of P) p.d = (p.x - c.x) ** 2 + (p.y - c.y) ** 2 + (p.z - c.z) ** 2; const L = P.slice().sort((a, b) => b.d - a.d);
    L.forEach((p, i) => { const u = p.age / p.life, a = p.a * (1 - u) * (1 - u * 0.4) * smooth(0, 0.06, u) * smooth(p.s * 0.4, p.s * 1.6, Math.sqrt(p.d)); A.array.set([p.x, p.y, p.z, p.s], i * 4); B.array.set([p.c[0], p.c[1], p.c[2], a], i * 4); K.array[i * 2] = p.rot; K.array[i * 2 + 1] = p.k + (p.hot ? 16 : 0); });
    g.instanceCount = L.length; m.visible = L.length > 0; A.needsUpdate = B.needsUpdate = K.needsUpdate = true; for (const r of [...tips, ...strakes, ...trails]) r.draw(cam, dt);
  }
  // smoke for formation flying, in any colour. Thick at the plane, wider and thinner behind it
  function smoke(w0, w1) { const tint = { value: new THREE.Color(1, 1, 1) }, r = ribbon(13, w0, w1, 0.85, false, tint), d = r.draw; return { push: r.push, clear: r.clear, colour(c) { tint.value.setRGB(...c); }, draw(cam, dt) { d(cam, dt); return r.live(); }, free: r.free }; }
  return { rig, puff, update, draw, smoke, jets: id => JETS[id] || [[0, 0, 2, 0.3]], wash() { wash = 3.2; }, clear() { P.length = 0; for (const r of [...tips, ...strakes, ...trails]) r.clear(); }, get count() { return P.length; } };
}

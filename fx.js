// Flames, smoke, dust, spray and vapour.
import * as THREE from 'https://cdnjs.cloudflare.com/ajax/libs/three.js/0.160.0/three.module.min.js';
import { mod } from './gfx.js';
import { G, HEIGHT_GLSL, pic } from './terrain.js';

const clamp = (x, a, b) => (x < a ? a : x > b ? b : x), smooth = (a, b, x) => { const t = clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); };
// where each engine blows out: right, up, back, radius (metres from the plane's centre)
export const JETS = {
  f35: [[0, 0.19, 3.95, 0.62]], f16: [[0, 0.19, 5.3, 0.42]], f22: [[-0.64, 0.03, 5.6, 0.36], [0.64, 0.03, 5.6, 0.36]],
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

// ---- cloud that hangs on the wing, and the cone near the speed of sound ----
function vapourMat(cone) {
  return new THREE.ShaderMaterial({ transparent: true, depthWrite: false, side: THREE.DoubleSide, uniforms: { ...G, a: { value: 0 }, t: { value: 0 }, amb: { value: new THREE.Color() } },
    vertexShader: 'varying vec3 p,n,v;varying vec2 q;void main(){q=uv;p=position;n=normalize(normalMatrix*normal);vec4 m=modelViewMatrix*vec4(position,1.);v=-normalize(m.xyz);gl_Position=projectionMatrix*m;}',
    fragmentShader: `varying vec3 p,n,v;varying vec2 q;uniform float a,t;uniform vec3 uSunE,amb;uniform sampler2D uDetail;void main(){float f=abs(dot(normalize(n),v));
      float w=texture2D(uDetail,p.xz*vec2(.19,.07)+vec2(0.,-t*2.6)).r*.6+texture2D(uDetail,p.xz*vec2(.55,.16)+vec2(.3,-t*4.3)).b*.4;
      float k=${cone ? 'smoothstep(1.,.70,p.z)*smoothstep(.02,.45,p.z)' : 'smoothstep(0.,.10,q.x)*smoothstep(1.,.72,q.x)*smoothstep(0.,.22,q.y)*smoothstep(1.,.42,q.y)*.62'};
      float al=a*k*${cone ? 'smoothstep(.0,.45,f)*(1.-.35*f)' : 'smoothstep(.05,.7,f)'}*smoothstep(.22,.62,w+a*.18);gl_FragColor=vec4(uSunE*.27+amb,al*.62);}` });
}

// the real outline of each wing: [out from the middle, front edge, back edge, height of the top skin]
const WINGS = {
  f16: [[1.05, -2.2, 2.0, 0.42], [1.42, -1.75, 2.02, 0.42], [1.88, -1.34, 2.05, 0.41], [2.81, -0.62, 2.02, 0.35], [3.73, 0.04, 2.03, 0.29], [4.4, 0.45, 2.0, 0.26]],
  f22: [[1.9, -2.6, 4.7, 0.24], [2.54, -2.1, 4.7, 0.23], [3.16, -1.6, 4.45, 0.22], [4.41, -0.45, 3.86, 0.14], [5.65, 0.7, 3.44, 0.07], [6.2, 1.2, 3.12, 0.02]],
  f35: [[1.75, -2.1, 3.0, 0.4], [2.11, -1.75, 2.9, 0.39], [2.63, -1.4, 2.75, 0.37], [3.66, -0.7, 2.63, 0.37], [4.7, 0.0, 2.2, 0.36], [5.15, 0.3, 2.05, 0.35]],
};
function wingSheet(T) {
  const NX = 16, NZ = 9, pos = [], uv = [], ix = [], at = u => { const k = u * (T.length - 1), i = Math.min(T.length - 2, k | 0), f = k - i; return T[i].map((v, c) => v + (T[i + 1][c] - v) * f); };
  for (const sd of [-1, 1]) for (let layer = 0; layer < 3; layer++) { const o = pos.length / 3; for (let i = 0; i <= NX; i++) { const u = i / NX, [x, a, b, y] = at(u), c = b - a; for (let j = 0; j <= NZ; j++) { const w = j / NZ; pos.push(sd * x, y + 0.02 + (0.03 + 0.055 * layer) * c * Math.sin(Math.PI * Math.pow(w, 0.6)) ** 1.2, a + c * (0.06 + w * 1.02)); uv.push(u, w); } } for (let i = 0; i < NX; i++) for (let j = 0; j < NZ; j++) { const a = o + i * (NZ + 1) + j, b = a + NZ + 1; ix.push(a, b, a + 1, a + 1, b, b + 1); } }
  const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3)); g.setAttribute('uv', new THREE.Float32BufferAttribute(uv, 2)); g.setIndex(ix); g.computeVertexNormals(); return g;
}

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
  const RN = 90; function ribbon(life, w0, w1, mul) {
    const pts = [], geo = new THREE.BufferGeometry(), pos = new THREE.BufferAttribute(new Float32Array(RN * 6), 3), al = new THREE.BufferAttribute(new Float32Array(RN * 4), 2), ix = []; for (let i = 0; i < RN - 1; i++) { const a = i * 2; ix.push(a, a + 1, a + 2, a + 2, a + 1, a + 3); } geo.setAttribute('position', pos); geo.setAttribute('al', al); geo.setIndex(ix);
    const o = new THREE.Mesh(geo, mod(new THREE.MeshBasicMaterial({ transparent: true, depthWrite: false, side: THREE.DoubleSide }), 'ribbon', sh => { Object.assign(sh.uniforms, G); sh.vertexShader = sh.vertexShader.replace('#include <common>', '#include <common>\nattribute vec2 al;varying vec2 vl;').replace('#include <begin_vertex>', '#include <begin_vertex>\nvl=al;'); sh.fragmentShader = sh.fragmentShader.replace('#include <common>', '#include <common>\nuniform vec3 uSunE;varying vec2 vl;').replace('#include <opaque_fragment>', 'float e=1.-abs(vl.y);float a=vl.x*e*e*(3.-2.*e);if(a<.003)discard;gl_FragColor=vec4(uSunE*.26+skyAt(vec3(0.,1.,0.))*.8,a);'); }));
    o.frustumCulled = false; o.renderOrder = 9; o.visible = false; scene.add(o); let last = 0; const d = new THREE.Vector3(), e = new THREE.Vector3(), c = new THREE.Vector3();
    return { push(x, y, z, k, dt) { last += dt; if (last < life / RN) { if (pts.length) Object.assign(pts[pts.length - 1], { x, y, z }); return; } last = 0; if (k <= 0.01 && (!pts.length || pts[pts.length - 1].k <= 0.01)) { if (!pts.length) return; k = 0; } pts.push({ x, y, z, k, t: 0 }); if (pts.length > RN) pts.shift(); },
      clear() { pts.length = 0; o.visible = false; },
      draw(cam, dt) { for (const p of pts) p.t += dt; while (pts.length && pts[0].t > life) pts.shift(); const n = pts.length; o.visible = n > 2 && pts.some(p => p.k > 0.01); if (!o.visible) return;
        for (let i = 0; i < n; i++) { const p = pts[i], a = pts[Math.max(0, i - 1)], b = pts[Math.min(n - 1, i + 1)], u = p.t / life, w = w0 + (w1 - w0) * Math.sqrt(u); d.set(b.x - a.x, b.y - a.y, b.z - a.z); c.set(p.x, p.y, p.z); e.copy(cam.position).sub(c).cross(d).normalize().multiplyScalar(w); if (!Number.isFinite(e.x)) e.set(0, w, 0); pos.setXYZ(i * 2, c.x + e.x, c.y + e.y, c.z + e.z); pos.setXYZ(i * 2 + 1, c.x - e.x, c.y - e.y, c.z - e.z); const k = p.k * mul * (1 - u) * smooth(0, 0.02, u); al.setXY(i * 2, k, 1); al.setXY(i * 2 + 1, k, -1); }
        geo.setDrawRange(0, Math.max(0, n - 1) * 6); pos.needsUpdate = al.needsUpdate = true; } };
  }
  const tips = [ribbon(1.3, 0.015, 0.11, 0.6), ribbon(1.3, 0.015, 0.11, 0.6)], trails = [ribbon(16, 0.6, 5, 0.6), ribbon(16, 0.6, 5, 0.6)];

  // one set of flames and vapour that rides on a plane
  function rig(plane, id, span, length) {
    const jets = (JETS[id] || []).slice(), fl = [], grp = new THREE.Group(); plane.group.add(grp); const fighter = id[0] === 'f';
    if (fighter) for (const j of jets) { const f = new THREE.Mesh(flameGeo, flameMat()); f.position.set(j[0], j[1], j[2] - 0.35); f.scale.set(j[3], j[3], 6); f.renderOrder = 11; f.visible = false; grp.add(f); const glow = new THREE.Mesh(new THREE.CircleGeometry(j[3] * 0.92, 24), new THREE.MeshBasicMaterial({ color: 0, transparent: true, blending: THREE.AdditiveBlending, depthWrite: false, fog: false, side: THREE.DoubleSide })); glow.position.set(j[0], j[1], j[2] - 0.75); glow.renderOrder = 10.5; grp.add(glow); fl.push({ f, glow, j }); }
    let wing = null, cone = null;
    if (fighter) {
      const w = wingSheet(WINGS[id] || WINGS.f16);
      wing = new THREE.Mesh(w, vapourMat(false)); wing.renderOrder = 7; wing.visible = false; grp.add(wing);
      const c = new THREE.CylinderGeometry(1, 0.2, 1, 48, 12, true); c.rotateX(Math.PI / 2); c.translate(0, 0, 0.5); { const p = c.attributes.position; for (let i = 0; i < p.count; i++) { const z = p.getZ(i), l = Math.hypot(p.getX(i), p.getY(i)) || 1, r = 0.2 + 0.8 * Math.sin(z * 1.57) ** 0.8; p.setXY(i, p.getX(i) / l * r, p.getY(i) / l * r); } c.computeVertexNormals(); } cone = new THREE.Mesh(c, vapourMat(true)); cone.scale.set(span * 0.62, span * 0.56, length * 0.42); cone.position.set(0, 0.1, -length * 0.12); cone.renderOrder = 7; cone.visible = false; grp.add(cone);
    }
    // ---- lamps: red left, green right, white tail, turning beacon, flashing strobes, landing light ----
    const lg = new THREE.BufferGeometry(), lp = new THREE.Float32BufferAttribute(new Float32Array(30), 3), lc = new THREE.Float32BufferAttribute(new Float32Array(30), 3), lz = new THREE.Float32BufferAttribute(new Float32Array(10), 1); lg.setAttribute('position', lp); lg.setAttribute('c', lc); lg.setAttribute('z', lz);
    const lamp = new THREE.Points(lg, new THREE.ShaderMaterial({ transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, uniforms: { uH: { value: 800 } }, vertexShader: 'attribute vec3 c;attribute float z;uniform float uH;varying vec3 v;void main(){vec4 m=modelViewMatrix*vec4(position,1.);m.xyz*=1.-.12/max(length(m.xyz),1.);gl_Position=projectionMatrix*m;float px=uH*z/max(-m.z,.5);gl_PointSize=clamp(px,2.2,90.);v=c*min(1.,px/2.2);}', fragmentShader: 'varying vec3 v;void main(){float r=length(gl_PointCoord-.5)*2.;gl_FragColor=vec4(v*(exp(-r*r*18.)*1.6+exp(-r*4.5)*.12*smoothstep(1.,.6,r)),1.);}' })); lamp.frustumCulled = false; lamp.renderOrder = 12; grp.add(lamp);
    const pool = new THREE.Mesh(new THREE.PlaneGeometry(1, 1, 1, 1).rotateX(-Math.PI / 2), new THREE.ShaderMaterial({ transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, polygonOffset: true, polygonOffsetFactor: -6, polygonOffsetUnits: -20, uniforms: { k: { value: 0 } }, vertexShader: 'varying vec2 q;void main(){q=uv*2.-1.;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}', fragmentShader: 'varying vec2 q;uniform float k;void main(){float w=.35+.65*(q.y*.5+.5);float r=length(vec2(q.x/w,q.y));gl_FragColor=vec4(vec3(1.,.93,.80)*k*pow(max(0.,1.-r),1.6),1.);}' })); pool.frustumCulled = false; pool.visible = false; pool.renderOrder = 6; scene.add(pool);
    const wp = new THREE.Vector3(), wd = new THREE.Vector3();
    function lights(S, tt, cam, env, s) {
      const T = plane.tip || [span / 2, 0, 0], F = plane.fin || [0, 1, length * 0.4], B = plane.tail || [0, 0, length / 2], U = plane.low || [0, -1, 0], on = S.power() ? 1 : 0, L = S.L, night = Math.min(1, gfx.exposure / 2.2), big = id.length === 4 && id !== 'c172' ? 2 : 1, flash = p => (tt * 0.9 + p) % 1 < 0.05 || ((tt * 0.9 + p) % 1 > 0.12 && (tt * 0.9 + p) % 1 < 0.16) ? 1 : 0, turn = Math.pow(Math.max(0, Math.cos(tt * 5.2)), 10), e = (0.5 + night) / gfx.exposure;
      const P = [[[-T[0], T[1], T[2] - 0.4], [1, 0.06, 0.03], 3 * L.nav, 0.7], [[T[0], T[1], T[2] - 0.4], [0.05, 1, 0.35], 2.4 * L.nav, 0.7], [B, [1, 0.95, 0.9], 2 * L.nav, 0.6], [[F[0], F[1] + 0.05, F[2]], [1, 0.05, 0.03], 9 * turn * L.beacon, 1.1], [U, [1, 0.05, 0.03], 9 * turn * L.beacon, 1.0], [[-T[0], T[1], T[2]], [1, 1, 1], 30 * flash(0) * L.strobe, 1.5], [[T[0], T[1], T[2]], [1, 1, 1], 30 * flash(0) * L.strobe, 1.5], [[-T[0] * 0.22, U[1] * 0.4, -length * 0.12], [1, 0.95, 0.85], 14 * Math.max(L.land, L.taxi * 0.5), 1.5], [[T[0] * 0.22, U[1] * 0.4, -length * 0.12], [1, 0.95, 0.85], 14 * Math.max(L.land, L.taxi * 0.5), 1.5], [B, [0, 0, 0], 0, 0.1]];
      wd.set(0, 0, 1).applyQuaternion(plane.group.quaternion); wp.copy(cam.position).sub(plane.group.position).normalize(); const front = Math.max(0, -wp.dot(wd));
      P.forEach(([p, c, k, z], i) => { const a = k * on * e * (i > 6 ? 0.06 + Math.pow(front, 6) : 1); lp.setXYZ(i, p[0], p[1], p[2]); lc.setXYZ(i, c[0] * a, c[1] * a, c[2] * a); lz.setX(i, z * big); }); lp.needsUpdate = lc.needsUpdate = lz.needsUpdate = true; lamp.material.uniforms.uH.value = gfx.info.h / (2 * Math.tan(cam.fov * Math.PI / 360)); lamp.visible = on > 0;
      // the patch of light on the ground ahead, once it is dark enough to matter
      const h = s.p[1] - env.height(s.p[0], s.p[2]), k = on * Math.max(L.land, L.taxi * 0.4) * clamp((gfx.exposure - 1.2) / 2.5, 0, 1) * clamp(1 - (h - 20) / 160, 0, 1); pool.visible = k > 0.01; if (pool.visible) { const reach = 26 * big + h * 7, l = 40 * big + h * 5; wd.set(0, 0, -1).applyQuaternion(plane.group.quaternion).setY(0).normalize(); const x = s.p[0] + wd.x * reach, z = s.p[2] + wd.z * reach; pool.position.set(x, env.height(x, z) + 0.12, z); pool.rotation.y = Math.atan2(-wd.x, -wd.z); pool.scale.set(l * 0.62, 1, l); pool.material.uniforms.k.value = k * 0.5 / Math.sqrt(1 + h * 0.05); }
    }
    const inv = new THREE.Matrix4(); let t = 0;
    return { grp, jets, lights, free() { scene.remove(pool); }, pose(c, cam, dt) {
      t += dt; const b = c.burner || 0; for (const { f, glow, j } of fl) { f.visible = b > 0.02; const wide = j[3] * (0.82 + 0.18 * (c.noz ?? 1)), len = 6 + 11 * b; f.scale.set(wide, wide, len * wide); f.material.uniforms.len.value = len; f.updateWorldMatrix(true, false); inv.copy(f.matrixWorld).invert(); f.material.uniforms.eye.value.copy(cam.position).applyMatrix4(inv); f.material.uniforms.on.value = smooth(0, 0.25, b); f.material.uniforms.t.value = t % 50; f.material.uniforms.bright.value = 1 / Math.pow(gfx.exposure, 0.55); const h = (smooth(0.4, 1, c.thr) * 0.25 + b * 2.2) / Math.pow(gfx.exposure, 0.55); glow.material.color.setRGB(h, h * 0.36, h * 0.1); }
      if (wing) { const v = c.vapour || 0, k = c.cone || 0, amb = gfx.exposure > 3 ? 0.03 : 0.22; for (const [o, a] of [[wing, v], [cone, k]]) { o.visible = a > 0.02; if (!o.visible) continue; o.material.uniforms.a.value = a; o.material.uniforms.t.value = t % 100; o.material.uniforms.amb.value.setRGB(amb * 0.8, amb * 0.95, amb * 1.2); } }
    } };
  }

  const toEye = new THREE.Vector3(), look1 = new THREE.Vector3(), v = new THREE.Vector3(), w = new THREE.Vector3(), toW = (q, p, a) => { v.set(a[0], a[1], a[2]).applyQuaternion(q); return [p.x + v.x, p.y + v.y, p.z + v.z]; };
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
    const heatOn = visible && PL.kind !== 'prop'; gfx.heat.forEach((h, i) => { const j = R.jets[i]; if (!heatOn || !j) { h.w = 0; return; } const a = toW(q, p, [j[0], j[1], j[2]]), b = toW(q, p, [j[0], j[1], j[2] + 6]); v.set(...a).project(cam); w.set(...b).project(cam); if (v.z > 1 || w.z > 1) { h.w = 0; return; } const d = cam.position.distanceTo(p) || 1, asp = cam.aspect; const rr = j[3] * 1.5 / (2 * d * Math.tan(cam.fov * Math.PI / 360)); h.set(v.x * 0.5 + 0.5, v.y * 0.5 + 0.5, Math.max(rr, 0.004), (0.35 + 0.65 * s.thr) * (1 - 0.9 * Math.min(1, (s.burner || 0) * 3)) * (d < 160 ? 1 : 0));      // a lit flame is steady; the shimmer belongs to dry power
      gfx.heatAt[i] = Math.max(0.5, toEye.set(...a).sub(cam.position).dot(look1.set(0, 0, -1).applyQuaternion(cam.quaternion)) - 0.4); const dx = (w.x - v.x) * asp, dy = w.y - v.y, l = Math.hypot(dx, dy); gfx.heatDir[i].set(l > 1e-4 ? dx / l : 0, l > 1e-4 ? dy / l : 1); });
    acc += dt; if (acc > 0.05) { acc = 0; if (PL.kind !== 'prop' && s.thr > 0.75 && (s.burner || 0) < 0.1 && sp < 140) for (const j of R.jets) { const a = toW(q, p, [j[0], j[1], j[2] + 2]); w.set(0, 0, 1).applyQuaternion(q); puff({ x: a[0], y: a[1], z: a[2], vx: s.v[0] + w.x * 60, vy: s.v[1] + w.y * 60, vz: s.v[2] + w.z * 60, s: j[3] * 0.8, gr: 4, life: 0.9, c: [0.35, 0.34, 0.34], a: 0.05, drag: 2.2 }); } }
    // vapour: damp air turns to cloud where the wing pulls hard, and near the speed of sound
    const air = Math.exp(-Math.max(0, p.y) / 5200) * (wet > 0.5 ? 1.35 : 1), qn = clamp(sp / 140, 0, 1.2), lift = clamp((s.g - 3.4) / 4.2, 0, 1) * qn * air, ma = s.mach || 0, crack = (R.lastMa ?? ma) < 0.985 && ma >= 0.985 && !R.armed; if (crack) { R.armed = true; R.conT = 1.7; } if (ma < 0.94) R.armed = false; R.lastMa = ma; R.conT = Math.max(0, (R.conT || 0) - dt);
    const cone = smooth(0, 0.35, R.conT) * smooth(1.7, 1.45, R.conT) * air * smooth(0.5, 0.8, air);
    R.vap = (R.vap || 0) + (Math.max(lift, cone * 0.45) - (R.vap || 0)) * Math.min(1, dt * 7); R.con = (R.con || 0) + (cone - (R.con || 0)) * Math.min(1, dt * 14);
    const tipK = clamp((s.g - (PL.kind === 'fighter' ? 2.6 : 1.5)) / 2.2, 0, 1) * smooth(45, 95, sp) * air * (PL.kind === 'prop' ? 0 : 1), tx = PL.tipY !== undefined ? PL.tipY : 0, tz = (PL.kind === 'fighter' ? 0.16 : 0.13) * PL.length * (PL.id === 'f35' ? 0.75 : 1);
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
    g.instanceCount = L.length; m.visible = L.length > 0; A.needsUpdate = B.needsUpdate = K.needsUpdate = true; for (const r of [...tips, ...trails]) r.draw(cam, dt);
  }
  return { rig, puff, update, draw, wash() { wash = 3.2; }, clear() { P.length = 0; for (const r of [...tips, ...trails]) r.clear(); }, get count() { return P.length; } };
}

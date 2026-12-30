// The real aircraft models: load the files in m/, and move their parts the way
// the flight model says (flaps, ailerons, rudder, gear, doors, wheels, propeller).
import * as THREE from 'https://cdnjs.cloudflare.com/ajax/libs/three.js/0.160.0/three.module.min.js';
import { mod } from './gfx.js';
import { buildPlane } from './plane.js';
import { G } from './terrain.js';
import { hasRev, cutRev, cascade } from './revopen.js';

const DEG = Math.PI / 180, clamp = (x, a, b) => (x < a ? a : x > b ? b : x);
export const HAVE = new Set(['c172', 'f35', 'f16', 'f22', 'a388', 'a359', 'b77w', 'b2', 'sr71', 'conc', 'mig29', 'su35', 'a225', 'b789']);
const cache = {}, tl = new THREE.TextureLoader(); let aniso = 8;
export const DIRT = { uDirt: { value: 0 } };
export const setAniso = n => { aniso = n; };
let small = false; export const setSmall = v => { small = v; };      // phones get the cockpit pictures at half size
const shrink = t => { const im = t.image; if (!small || !im || im.width <= 2048) return; const c = document.createElement('canvas'); c.width = im.width / 2; c.height = im.height / 2; const g = c.getContext('2d'); g.imageSmoothingQuality = 'high'; g.drawImage(im, 0, 0, c.width, c.height); t.image = c; };
const pic = (f, srgb) => new Promise(done => tl.load('m/' + f, t => { shrink(t); t.colorSpace = srgb ? THREE.SRGBColorSpace : THREE.NoColorSpace; t.anisotropy = aniso; t.wrapS = t.wrapT = THREE.RepeatWrapping; done(t); }, undefined, () => done(null)));

// paint, metal, rubber: physically based, with the baked shade kept in the corner colours' fourth number
const AO = f => f.replace('#include <color_fragment>', 'diffuseColor.rgb *= vColor.rgb;')
  .replace('#include <aomap_fragment>', `float shade=vColor.a; reflectedLight.indirectDiffuse*=shade; { float nv=saturate(dot(geometryNormal,geometryViewDir)); reflectedLight.indirectSpecular*=saturate(pow(nv+shade,exp2(-16.*material.roughness-1.))-1.+shade); }`);
// Real skin is not one smooth sheet. It is plates with thin gaps, rivets that catch the light, and metal that is never quite flat, so
// what it mirrors wavers a little; every plate took the paint slightly differently. All worked out per dot, so it stays sharp close up.
// sizes in metres: how long and how wide a plate is
const PANEL = { a388: [3.4, 1.5], a359: [3.4, 1.5], b77w: [3.4, 1.5], f22: [1.3, 0.72], f16: [0.92, 0.56], f35: [1.2, 0.7], c172: [1.1, 0.62], sr71: [1.25, 0.8], conc: [2.4, 1.2], mig29: [1.1, 0.7], su35: [1.3, 0.8], a225: [3.6, 1.6], b789: [3.4, 1.5] };
// where the rows of cabin windows are (metres up from the plane's middle): dark glass by day, lit from inside at night
const PANE = { a388: [[-0.2, 0.75, 20.3], [2.6, 3.6, 21]], a359: [[1.0, 1.75, 40]], b77w: [[0.42, 1.1, 40]], b789: [[1.27, 1.88, 40]] };       // third number: how far back they go
export const CABIN = { uCabin: { value: 1 } };
// the open cabin door is a hole in the hull of one plane only: mine. uPl turns a place in the world into a place on it. uIn: I stand inside, so the inside of the skin is not drawn
export const HOLE = { uPl: { value: new THREE.Matrix4() }, uDoor: { value: new THREE.Vector4(0, 0, 0.6, 2) }, uOpen: { value: 0 }, uIn: { value: 0 }, uBack: { value: new THREE.Vector3(0, 0, 0) } };
function doorway(sh) {
  Object.assign(sh.uniforms, HOLE); sh.vertexShader = sh.vertexShader.replace('#include <common>', '#include <common>\nuniform mat4 uPl;varying vec3 kD;').replace('#include <project_vertex>', '#include <project_vertex>\nkD=(uPl*(modelMatrix*vec4(transformed,1.))).xyz;');
  sh.fragmentShader = sh.fragmentShader.replace('#include <common>', '#include <common>\nuniform vec4 uDoor;uniform float uOpen,uIn;uniform vec3 uBack;varying vec3 kD;').replace('#include <clipping_planes_fragment>', '#include <clipping_planes_fragment>\nif(uOpen>.5&&kD.x<-.95&&kD.x>-4.5){vec2 q=abs(vec2(kD.z-uDoor.x,kD.y-uDoor.y-uDoor.w*.5))-vec2(uDoor.z,uDoor.w*.5)+.12;if(length(max(q,0.))+min(max(q.x,q.y),0.)<.12)discard;}if(uIn>.5&&!gl_FrontFacing&&abs(kD.x)<4.5&&abs(kD.y)<6.&&abs(kD.z)<45.)discard;if(uBack.z>.5&&abs(kD.x)<1.7&&kD.y>uBack.y-.4&&kD.y<uBack.y+2.1&&kD.z>uBack.x-.8&&kD.z<uBack.x+4.)discard;');
}
function panes(sh, B) {
  Object.assign(sh.uniforms, CABIN);
  sh.vertexShader = sh.vertexShader.replace('#include <common>', '#include <common>\nattribute vec2 wy;varying vec2 wO;varying float wN;').replace('#include <begin_vertex>', '#include <begin_vertex>\nwO=wy;wN=objectNormal.x;');
  sh.fragmentShader = sh.fragmentShader.replace('#include <common>', '#include <common>\nuniform float uNight,uCabin;varying vec2 wO;varying float wN;float pane;')
    .replace('#include <roughnessmap_fragment>', `#include <roughnessmap_fragment>\n{ float lum=dot(diffuseColor.rgb,vec3(.3,.6,.1)); pane=(1.-smoothstep(${B.length > 1 ? '.12,.26' : '.035,.11'},lum))*step(.7,abs(wN))*(${B.map(b => `step(${b[0].toFixed(2)},wO.x)*step(wO.x,${b[1].toFixed(2)})*step(wO.y,${b[2].toFixed(1)})`).join('+')}); if(pane>.01){ roughnessFactor=mix(roughnessFactor,.045,pane); diffuseColor.rgb=mix(diffuseColor.rgb,vec3(.012,.015,.019),pane*.7); } }`)
    .replace('#include <emissivemap_fragment>', `#include <emissivemap_fragment>\nif(pane>.01){ float id=floor(wO.y/.533),h=fract(sin(id*12.9898+step(1.9,wO.x)*7.)*43758.5453); totalEmissiveRadiance+=vec3(1.,.70,.40)*pane*uNight*uCabin*(.10+.16*h)*(h>.12?1.:.12); }`);
}
// how the paint looks: uneven plates (tone, shine), how wavy the metal is, how much bare metal shines through, how deep lines are
const COAT = { a388: [.022, .05, .0045, 0, 1], a359: [.022, .05, .0045, 0, 1], b77w: [.022, .05, .0050, 0, 1], c172: [.020, .06, .0085, 0, 1], f16: [.050, .10, .0060, .30, 1], f22: [.040, .10, .0040, .42, .5], f35: [.030, .08, .0035, .38, .35], sr71: [.060, .12, .0075, .28, .9], mig29: [.045, .10, .0060, .18, .8], su35: [.035, .10, .0060, .18, .4], conc: [.022, .05, .0040, 0, 1], a225: [.026, .06, .0050, 0, 1], b789: [.022, .05, .0040, 0, 1] };
function panels(sh, P, K) {
  sh.vertexShader = sh.vertexShader.replace('#include <common>', '#include <common>\nvarying vec3 pO,pN;').replace('#include <begin_vertex>', '#include <begin_vertex>\npO=position*length(modelMatrix[0].xyz);pN=objectNormal;');
  sh.fragmentShader = sh.fragmentShader.replace('#include <common>', `#include <common>
    varying vec3 pO,pN;float pH,pV;vec2 pW;float ph1(vec2 p){return fract(sin(dot(p,vec2(12.9898,78.233)))*43758.5453);}
    vec3 pn2(vec2 p){vec2 i=floor(p),f=fract(p),u=f*f*(3.-2.*f),du=6.*f*(1.-f);float a=ph1(i),b=ph1(i+vec2(1.,0.)),c=ph1(i+vec2(0.,1.)),d=ph1(i+1.);return vec3(du*(vec2(b-a,c-a)+(a-b-c+d)*u.yx),mix(mix(a,b,u.x),mix(c,d,u.x),u.y));}`).replace('#include <roughnessmap_fragment>', `#include <roughnessmap_fragment>
    { vec3 an=abs(pN); bool flat1=an.y>.72; vec2 q=flat1?vec2(pO.z,pO.x):vec2(pO.z,pO.y), S=vec2(${P[0].toFixed(2)},${P[1].toFixed(2)}); vec2 q0=q; float row=floor(q.y/S.y); q.x+=fract(sin(row*12.99)*43758.5)*S.x; vec2 id=floor(q/S),f=fract(q/S)*S, e=min(f,S-f); vec2 fw=max(fwidth(q),vec2(1e-5)); float px=max(fw.x,fw.y);
      float w=.0016; vec2 L=(1.-smoothstep(vec2(w),vec2(w)+fw*1.2,e))*min(vec2(1.),w*2.2/fw); float line=max(L.x,L.y)*step(an.z,.8)*${K[4].toFixed(2)};
      float riv=0.; if(px<.006){ vec2 g=vec2(e.x<e.y?q.y:q.x,min(e.x,e.y)); float d=length(vec2((fract(g.x/.032)-.5)*.032,g.y-.014)); riv=(1.-smoothstep(.0030,.0030+px,d))*(1.-smoothstep(.0025,.006,px))*step(an.z,.8)*${K[4].toFixed(2)}; }
      float h1=ph1(id+3.7),h2=ph1(id+19.1); vec3 n1=pn2(q0*1.7),n3=pn2(q0*vec2(4.3,6.1)+7.);
      // long faint streaks where the air drags rain and oil along the body
      float st=pn2(vec2(q0.x*.35,q0.y*9.)).z*.6+pn2(vec2(q0.x*.9,q0.y*31.)).z*.4;
      diffuseColor.rgb*=(1.+(h1-.5)*${(K[0] * 2).toFixed(3)}+(st-.5)*${(K[0] * 1.3).toFixed(3)})*(1.-line*.26-riv*.07);
      roughnessFactor=clamp(roughnessFactor+(h2-.5)*${K[1].toFixed(3)}+(st-.5)*${(K[1] * 0.8).toFixed(3)}+line*.18,.05,1.); pV=line;
      pH=-line*.0011+riv*.0006; pW=(n1.xy*1.7*.6+n3.xy*vec2(4.3,6.1)*.16)*${K[2].toFixed(4)}; if(!flat1)pW.y*=sign(1.); }`)
    .replace('#include <metalnessmap_fragment>', `#include <metalnessmap_fragment>\nmetalnessFactor=max(metalnessFactor,${K[3].toFixed(2)}*(1.-pV));`)
    .replace('#include <normal_fragment_maps>', `#include <normal_fragment_maps>
    { vec3 an=abs(pN); vec3 dv=an.y>.72?vec3(pW.y,0.,pW.x):vec3(0.,pW.y,pW.x); vec3 gx=dFdx(-vViewPosition),gy=dFdy(-vViewPosition); normal=normalize(normal-(viewMatrix*vec4(dv,0.)).xyz);
      // lines and rivets stand out by themselves in the light
      vec2 dh=vec2(dFdx(pH),dFdy(pH)); vec3 r1=cross(gy,normal),r2=cross(normal,gx); float dt=dot(gx,r1); vec3 gr=sign(dt)*(dh.x*r1+dh.y*r2); normal=normalize(abs(dt)*normal-gr*.55); }`);
}
// Night lighting of a panel: lamps behind it shine through the lettering. Lettering is what is finer and brighter than its surroundings, so
// only that glows, with a little light spilling onto the panel round it. Walls, pillars and seats stay dark.
function inks(sh) {
  sh.fragmentShader = sh.fragmentShader.replace('#include <emissivemap_fragment>', `{ vec3 e0=texture2D(map,vMapUv).rgb,e1=texture2D(map,vMapUv,3.5).rgb,e2=texture2D(map,vMapUv,5.).rgb; float l0=dot(e0,vec3(.3,.6,.1)),l1=dot(e1,vec3(.3,.6,.1)),l2=dot(e2,vec3(.3,.6,.1)),ink=smoothstep(.035,.20,l0-l1*1.15)*(1.-smoothstep(.16,.34,l2)); float hue=max(e0.r,max(e0.g,e0.b))-min(e0.r,min(e0.g,e0.b)); totalEmissiveRadiance*=mix(vec3(1.),e0/max(l0,.02),smoothstep(.15,.4,hue)*.8)*min(1.,l0*1.6)*ink+e1*(1.-smoothstep(.05,.22,l2))*.10; }`);
}
// close up, a surface is never flat: leather has pores and creases, cloth has threads, sheepskin has wool, plastic has a moulded grain
function touch(sh) {
  sh.vertexShader = sh.vertexShader.replace('#include <common>', '#include <common>\nattribute float stuff;varying vec3 kO,kN;varying float kS;').replace('#include <begin_vertex>', '#include <begin_vertex>\nkO=position*length(modelMatrix[0].xyz);kN=objectNormal;kS=stuff;');
  sh.fragmentShader = sh.fragmentShader.replace('#include <common>', `#include <common>
    varying vec3 kO,kN;varying float kS;vec2 kg;float kd,kr; vec2 k22(vec2 p){p=mod(p,1021.);return fract(sin(vec2(dot(p,vec2(12.71,31.17)),dot(p,vec2(26.95,18.33))))*43758.5);}
    float kn(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(k22(i).x,k22(i+vec2(1.,0.)).x,f.x),mix(k22(i+vec2(0.,1.)).x,k22(i+1.).x,f.x),f.y);}
    vec2 kgr(vec2 p){float e=.35,c=kn(p);return vec2(kn(p+vec2(e,0.))-c,kn(p+vec2(0.,e))-c)/e;}`)
    .replace('#include <roughnessmap_fragment>', `#include <roughnessmap_fragment>
    { vec3 an=abs(kN); vec2 q=an.y>.6?kO.xz:an.x>an.z?kO.zy:kO.xy; float px=max(fwidth(q.x),fwidth(q.y)); kg=vec2(0.);kd=1.;kr=0.; float s=floor(kS+.5);
      if(s==1.){ float k=1.-smoothstep(.0004,.0016,px); if(k>0.){ vec2 p=q*430.,i=floor(p),f=fract(p),b=vec2(0.);float d1=9.,d2=9.;for(int y=-1;y<2;y++)for(int x=-1;x<2;x++){vec2 o=vec2(float(x),float(y)),r=o+k22(i+o)*.8+.1-f;float d=dot(r,r);if(d<d1){d2=d1;d1=d;b=r;}else if(d<d2)d2=d;} float gap=sqrt(d2)-sqrt(d1),e=1.-smoothstep(0.,.32,gap); kg+=-normalize(b+1e-4)*e*.50*k; kd*=1.-e*.30*k; kr+=e*.15*k; }
        float w=kn(q*38.+kgr(q*9.)*1.6),c=1.-smoothstep(0.,.05,abs(w-.5)); kg+=kgr(q*38.)*.09; kd*=1.-c*.10; kr+=(kn(q*21.)-.5)*.16-.10; }
      else if(s==2.){ float k=1.-smoothstep(.0003,.0011,px); if(k>0.){ vec2 p=q*820.,i=floor(p),f=fract(p)-.5; float up=mod(i.x+i.y,2.); vec2 t=up>.5?vec2(f.x*2.2,f.y*.8):vec2(f.x*.8,f.y*2.2); kg+=t*.62*k; float e=smoothstep(.30,.5,up>.5?abs(f.x):abs(f.y)); kd*=(1.-e*.42*k)*(.94+.12*k22(i).x); } kg+=kgr(q*60.)*.06; kr+=.22; }
      else if(s==3.){ vec2 p=q+kgr(q*160.)*.0016; kg+=(kgr(p*420.)*.5+kgr(p*150.)*.38+kgr(p*45.)*.16)*(1.-smoothstep(.0008,.004,px)*.7); float w=kn(p*300.)*.5+kn(p*110.)*.5; kd*=.74+.46*w; kr+=.30; }
      else { float k=1.-smoothstep(.0003,.0012,px); kg+=kgr(q*620.)*.055*k+kgr(q*210.)*.022; float sc=1.-smoothstep(.0,.012,abs(kn(vec2(q.x*26.+q.y*9.,q.y*310.-q.x*70.))-.5)); kr+=(kn(q*34.)-.5)*.14-sc*.08*k; }
      diffuseColor.rgb*=kd; roughnessFactor=clamp(roughnessFactor+kr,.08,1.); }`)
    .replace('#include <normal_fragment_maps>', `#include <normal_fragment_maps>
    { vec3 an=abs(kN); vec3 d=an.y>.6?vec3(kg.x,0.,kg.y):an.x>an.z?vec3(0.,kg.y,kg.x):vec3(kg.x,kg.y,0.); normal=normalize(normal-(viewMatrix*vec4(d,0.)).xyz); }`);
}
async function material(m, bands, id) {
  if (m.glass) {
    // clear glass: what it reflects is added on top of what you see through it
    const dk = id === 'conc', g = new THREE.MeshStandardMaterial({ color: dk ? 0x0c1216 : m.glass === 2 ? 0x6b4a1c : 0x9fb4b8, roughness: 0.04, metalness: m.glass === 2 ? 0.55 : 0, transparent: true, opacity: dk ? 0.86 : m.glass === 2 ? 0.34 : 0.13, depthWrite: false, side: THREE.DoubleSide, premultipliedAlpha: true, fog: false, envMapIntensity: 1.3 });
    return mod(g, 'glass', sh => { sh.fragmentShader = sh.fragmentShader.replace('#include <opaque_fragment>', 'gl_FragColor=vec4(totalSpecular+totalDiffuse*opacity,opacity);').replace('#include <premultiplied_alpha_fragment>', ''); });
  }
  const [map, nrm, orm] = await Promise.all([m.map && pic(m.map, true), m.nrm && pic(m.nrm), m.orm && pic(m.orm)]);
  const s = new THREE.MeshStandardMaterial({ map: map || null, normalMap: nrm || null, roughnessMap: orm || null, metalnessMap: orm || null, roughness: m.rough ?? 0.6, metalness: m.metal ?? 0, vertexColors: true, side: THREE.DoubleSide, alphaTest: m.cut || 0 });
  if (m.color) s.color.setRGB(...m.color); if (m.emit) { s.emissive.setRGB(...m.emit); }
  if (/^(a388|a359|b77w|c172|f16|f22|f35|sr71|conc|mig29|su35|a225|b789)-/.test(m.map || '') && !/-in\./.test(m.map || '')) s.envMapIntensity = 1.22; s.shadowSide = THREE.DoubleSide; const letters = !!m.cut && /-in\./.test(m.map || ''); if (letters) { s.transparent = true; s.depthWrite = false; s.alphaTest = 0; }      // print on a panel is laid over it softly; cutting it out hard broke the thin strokes
  const pan = PANEL[(m.map || '').split('-')[0]], coat = COAT[(m.map || '').split('-')[0]], part1 = /-(noz|eng|vectorin|bays|gearbay|pilot|seat|seat2|int|int2|bits)/.test(m.map || '');
  // factory-fresh paint: airliners and the Cessna are polished, fighters have an even satin coat
  const who = m.map || '', gloss = /^(a388|a359|b77w|c172|conc|a225|b789)-(hull|tail|extra|fus|eng)/.test(who) ? 'roughnessFactor=.17;' : /^(a388|a359|b77w|c172|conc|a225)-wing/.test(who) ? 'roughnessFactor=.27;' : /^f(16|22|35)-(?!noz|eng|vectorin|bays|gearbay|pilot|seat)/.test(who) ? 'roughnessFactor=mix(roughnessFactor,.36,.8);' : '';
  const liner = m.map ? /^(a388|a359|b77w|conc|b789)-/.test(m.map) && !/-in\./.test(m.map) : /^(a388|a359|b77w|conc|b789)$/.test(id); const own = !m.map || !/^(kit|tree)|-in\./.test(m.map); return mod(s, (m.lit ? 'lit' : '') + 'paint' + (/-in\./.test(m.map || '') ? 'in' : '') + (letters ? 'l' + m.cut : '') + (own && m.map ? 'd' + (pan && !part1 ? (m.map || '').split('-')[0] : '') + gloss : '') + (bands ? 'w' + id : '') + (liner ? 'h' : ''), sh => { if (m.lit) sh.fragmentShader = sh.fragmentShader.replace('#include <emissivemap_fragment>', 'totalEmissiveRadiance*=vColor.rgb;'); if (liner) doorway(sh); sh.fragmentShader = AO(sh.fragmentShader); if (letters) sh.fragmentShader = sh.fragmentShader.replace('#include <alphatest_fragment>', `diffuseColor.a=smoothstep(.06,.62,texture2D(map,vMapUv,-.7).a);if(diffuseColor.a<.015)discard;`); if (/-in\./.test(m.map || '')) { touch(sh); if (!letters) inks(sh); } if (bands) panes(sh, bands); if (own && m.map && pan && !part1) panels(sh, pan, coat); if (own && m.map) { Object.assign(sh.uniforms, DIRT, G); sh.fragmentShader = sh.fragmentShader.replace('#include <common>', '#include <common>\nuniform float uDirt;uniform sampler2D uDetail;float muck;float vh(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}float vn(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(vh(i),vh(i+vec2(1.,0.)),f.x),mix(vh(i+vec2(0.,1.)),vh(i+1.),f.x),f.y);}').replace('#include <roughnessmap_fragment>', `#include <roughnessmap_fragment>\n${gloss}`+'muck=0.;if(uDirt>.01){float a=vn(vMapUv*7.)*.5+vn(vMapUv*17.)*.3+vn(vMapUv*vec2(90.,31.))*.2,b=vn(vMapUv*150.);float belly=dot(normalize(vNormal)*mat3(viewMatrix),vec3(0.,1.,0.));muck=uDirt*smoothstep(.70-.45*uDirt,1.02-.35*uDirt,a+.22*b)*mix(1.,.12,smoothstep(-.35,.25,belly));diffuseColor.rgb=mix(diffuseColor.rgb,vec3(.23,.19,.135)*(.75+.5*b),muck*.55);roughnessFactor=mix(roughnessFactor,.95,muck);}').replace('#include <metalnessmap_fragment>', '#include <metalnessmap_fragment>\nmetalnessFactor*=1.-muck;'); } });
}
// how each jet's nozzle moves: which piece, its middle, and how far the lips close in
const NOZ = { f16: { mat: 'noz', y: 0.19, in: 0.27 }, f35: { mat: 'eng', y: 0.19, in: 0.22 }, f22: { mat: 't_vectorin', y: 0.03, in: 0.42, flat: 1 }, mig29: { mat: 'noz', x: 0.957, y: -0.105, in: 0.26 } };
function squeeze(m, Z) {
  const a = m.g.attributes.position, n = a.count, A = new Float32Array(n * 3), B = new Float32Array(n * 3); let z0 = 1e9, z1 = -1e9; for (let i = 0; i < n; i++) { const z = a.getZ(i) * m.s + m.mn[2]; z0 = Math.min(z0, z); z1 = Math.max(z1, z); }
  for (let i = 0; i < n; i++) { const x = a.getX(i) * m.s + m.mn[0], y = a.getY(i) * m.s + m.mn[1], u = clamp(((a.getZ(i) * m.s + m.mn[2] - z0) / (z1 - z0) - 0.38) / 0.62, 0, 1); if (!Z.flat) A[i * 3] = -(x - (Z.x ? Math.sign(x) * Z.x : 0)) * Z.in * u / m.s; A[i * 3 + 1] = -(y - Z.y) * Z.in * u / m.s; B[i * 3 + 1] = (z1 - z0) * 0.62 * 0.36 * u / m.s; }
  m.g.morphAttributes.position = [new THREE.BufferAttribute(A, 3), new THREE.BufferAttribute(B, 3)]; m.g.morphTargetsRelative = true;
}
// the files hold only the steps between neighbouring numbers, squeezed; put them back together
async function unpack(j) {
  const str = atob(j.gz || j.data), raw = new Uint8Array(str.length); for (let i = 0; i < str.length; i++) raw[i] = str.charCodeAt(i); if (!j.gz) return raw.buffer;
  const z = typeof DecompressionStream !== 'undefined' ? new Uint8Array(await new Response(new Blob([raw]).stream().pipeThrough(new DecompressionStream('gzip'))).arrayBuffer()) : (await import('https://cdn.jsdelivr.net/npm/fflate@0.8.2/esm/browser.js')).gunzipSync(raw);
  const out = new ArrayBuffer(j.head.size); let r = 0;
  const back = (at, T, n, c) => { const B = T.BYTES_PER_ELEMENT, a = new T(out, at, n * c); for (let k = 0; k < c; k++) { let p = 0; for (let i = 0; i < n; i++) { let v = z[r + i]; if (B > 1) v |= z[r + n + i] << 8; if (B > 2) v |= z[r + n * 2 + i] << 16 | z[r + n * 3 + i] << 24; p = p + v | 0; a[i * c + k] = p; } r += n * B; } };
  for (const m of j.head.meshes) { back(m.p, Uint16Array, m.n, 4); back(m.nn, Int8Array, m.n, 4); back(m.uv, Uint16Array, m.n, 2); back(m.c, Uint8Array, m.n, 4); back(m.ix, m.n < 65536 ? Uint16Array : Uint32Array, m.i, 1); }
  return out;
}
// The stored directions of the surface are coarse (a byte each), which shows as ripples in shiny paint. Work them out again from the
// shape: every corner takes the mean of the faces around it that lie nearly its own way, so real edges stay sharp.
function polish(g) {
  const p = g.attributes.position.array, o = g.attributes.normal.array, ix = g.index.array, n = g.attributes.position.count, N = new Float32Array(n * 3), F = new Float32Array(ix.length), own = new Map(), at = new Int32Array(n); let c = 0;
  for (let i = 0; i < n; i++) { const key = p[i * 4] * 4294967296 + p[i * 4 + 1] * 65536 + p[i * 4 + 2]; let q = own.get(key); if (q === undefined) own.set(key, q = c++); at[i] = q; }
  for (let t = 0; t < ix.length; t += 3) { const a = ix[t] * 4, b = ix[t + 1] * 4, d = ix[t + 2] * 4, ux = p[b] - p[a], uy = p[b + 1] - p[a + 1], uz = p[b + 2] - p[a + 2], vx = p[d] - p[a], vy = p[d + 1] - p[a + 1], vz = p[d + 2] - p[a + 2]; F[t] = uy * vz - uz * vy; F[t + 1] = uz * vx - ux * vz; F[t + 2] = ux * vy - uy * vx; }
  const first = new Int32Array(c + 1); for (let i = 0; i < ix.length; i++) first[at[ix[i]] + 1]++; for (let i = 0; i < c; i++) first[i + 1] += first[i]; const fill = first.slice(), list = new Int32Array(ix.length); for (let i = 0; i < ix.length; i++) list[fill[at[ix[i]]]++] = i - i % 3;
  for (let i = 0; i < n; i++) {
    const a = o[i * 4] / 127, b = o[i * 4 + 1] / 127, d = o[i * 4 + 2] / 127; let x = 0, y = 0, z = 0; for (let e = first[at[i]]; e < first[at[i] + 1]; e++) { const t = list[e], fx = F[t], fy = F[t + 1], fz = F[t + 2], l = Math.hypot(fx, fy, fz) || 1, dot = (fx * a + fy * b + fz * d) / l; if (dot > 0.86) { x += fx; y += fy; z += fz; } else if (dot < -0.86) { x -= fx; y -= fy; z -= fz; } }
    const l = Math.hypot(x, y, z), ok = l > 0 && (x * a + y * b + z * d) / l > 0.985; N[i * 3] = ok ? x / l : a; N[i * 3 + 1] = ok ? y / l : b; N[i * 3 + 2] = ok ? z / l : d;
  }
  g.setAttribute('normal', new THREE.BufferAttribute(N, 3));
}
// Some pieces (engine inlets, door insides, the cockpit tub) were stored with their corners going round the wrong way, so the renderer
// took their front for their back and lit them inside out. The stored directions are right: turn the corners to match them.
function wind(g) {
  const p = g.attributes.position.array, o = g.attributes.normal.array, ix = g.index.array;
  for (let t = 0; t < ix.length; t += 3) {
    const a = ix[t] * 4, b = ix[t + 1] * 4, d = ix[t + 2] * 4, ux = p[b] - p[a], uy = p[b + 1] - p[a + 1], uz = p[b + 2] - p[a + 2], vx = p[d] - p[a], vy = p[d + 1] - p[a + 1], vz = p[d + 2] - p[a + 2];
    if ((uy * vz - uz * vy) * (o[a] + o[b] + o[d]) + (uz * vx - ux * vz) * (o[a + 1] + o[b + 1] + o[d + 1]) + (ux * vy - uy * vx) * (o[a + 2] + o[b + 2] + o[d + 2]) < 0) { const k = ix[t + 1]; ix[t + 1] = ix[t + 2]; ix[t + 2] = k; }
  }
}
export function loadModel(id) {
  return cache[id] || (cache[id] = (async () => {
    if (id === 'b2' || id === 'b2-in') { const B = await import('./b2.js'), M = (id === 'b2' ? B.exterior : B.interior)({ mod, panels, AO, doorway }); for (const q of M.meshes) q.g.computeBoundingSphere(); return M; }      // this one is built, not loaded
    if (/-in$/.test(id)) { const C = await import('./classic.js'); if (C.CLASSIC.includes(id.slice(0, -3))) { const M = C.interior(id.slice(0, -3), { mod, AO }); for (const q of M.meshes) q.g.computeBoundingSphere(); return M; } }      // cockpits with round dials are built too
    const j = await (await fetch('m/' + id + '.json')).json(), b = await unpack(j), H = j.head, mats = {}; await Promise.all(Object.keys(H.mats).map(async k => { mats[k] = await material(H.mats[k], PANE[id] && (id === 'a359' ? k === 'dark' : k === 'hull' || id === 'a388' && k === 'extra') ? PANE[id] : null, id); }));
    const meshes = H.meshes.map(m => {
      const g = new THREE.BufferGeometry(), uv = new Uint16Array(b, m.uv, m.n * 2), f = new Float32Array(m.n * 2);
      for (let i = 0; i < m.n; i++) { f[i * 2] = m.u[0] + uv[i * 2] / 65535 * m.u[1]; f[i * 2 + 1] = m.u[2] + uv[i * 2 + 1] / 65535 * m.u[3]; }
      g.setAttribute('position', new THREE.BufferAttribute(new Uint16Array(b, m.p, m.n * 4), 4, true)); if (m.part === 'sw') { const ib = new THREE.InterleavedBuffer(new Uint16Array(b, m.p, m.n * 4), 4); g.setAttribute('sw', new THREE.InterleavedBufferAttribute(ib, 1, 3, false)); } else if (/-in$/.test(id)) { const ib = new THREE.InterleavedBuffer(new Uint16Array(b, m.p, m.n * 4), 4); g.setAttribute('stuff', new THREE.InterleavedBufferAttribute(ib, 1, 3, false)); } g.setAttribute('normal', new THREE.BufferAttribute(new Int8Array(b, m.nn, m.n * 4), 4, true)); g.setAttribute('uv', new THREE.BufferAttribute(f, 2)); g.setAttribute('color', new THREE.BufferAttribute(new Uint8Array(b, m.c, m.n * 4), 4, true));
      g.setIndex(new THREE.BufferAttribute(m.n < 65536 ? new Uint16Array(b, m.ix, m.i) : new Uint32Array(b, m.ix, m.i), 1)); if (/^(a388|a359|b77w|c172|f16|f22|f35|sr71|conc|mig29|su35|a225|b789)(-in)?$/.test(id)) wind(g); if (/^(a388|a359|b77w|c172|f16|f22|f35|sr71|conc|mig29|su35|a225|b789)$/.test(id)) polish(g); if (PANE[id]) { const a = g.attributes.position, w = new Float32Array(m.n * 2); for (let i = 0; i < m.n; i++) { w[i * 2] = m.mn[1] + a.getY(i) * m.s; w[i * 2 + 1] = m.mn[2] + a.getZ(i) * m.s; } g.setAttribute('wy', new THREE.BufferAttribute(w, 2)); } g.computeBoundingSphere(); return { g, part: m.part, mat: m.mat, mn: m.mn, s: m.s, glass: !!H.mats[m.mat].glass };
    });
    return { meshes, mats, parts: H.parts, rigs: H.rigs || [], wheels: H.wheels || [], screens: H.mats.sheet && H.mats.sheet.screens, switches: H.mats.sheet && H.mats.sheet.switches, movers: H.mats.sheet && H.mats.sheet.movers };
  })());
}
export function dropModel(id) { const p = cache[id]; if (!p) return; delete cache[id]; delete cache[id + '!']; p.then(M => { for (const m of M.meshes) m.g.dispose(); for (const k in M.mats) { const q = M.mats[k]; for (const t of ['map', 'normalMap', 'roughnessMap', 'metalnessMap', 'emissiveMap']) if (q[t]) q[t].dispose(); q.dispose(); } }, () => {}); }
// planes that nobody flies any more give their pictures back: one plane is up to 150 MB of graphics memory, and a tablet that runs out of it stops drawing. ids: the planes that are still there
export function keepOnly(ids) { let n = 0; for (const k in cache) if (HAVE.has(k) && !ids.has(k)) { dropModel(k); n++; } return n; }

const steps = (x, t) => { for (let i = 1; i < t.length; i++) if (x <= t[i][0]) { const [a, u] = t[i - 1], [b, v] = t[i]; return u + (v - u) * (x - a) / (b - a || 1); } return t[t.length - 1][1]; };
// how the wheels and their doors fold away: [how far down, angle]
const FOLD = {
  f35: { gearN: [[0, 100], [0.3, 100], [1, 0]], gearL: [[0, 88], [0.1, 88], [0.9, 0], [1, 0]], doorN: [[0, 0], [0.3, 75], [1, 75]], doorA: [[0, 0], [0.1, 80], [0.9, 80], [1, 0]], doorB: [[0, 0], [0.1, 0], [0.7, 90], [1, 90]], twist: 88 },
  f16: { gearN: [[0, -112], [1, 0]], gearL: [[0, 95], [1, 0]], steerFold: 90 },
  f22: { gearN: [[0, 100], [0.2, 100], [1, 0]], gearL: [[0, -86], [1, 0]], gearR: [[0, 86], [1, 0]] },
  conc: { gearN: [[0, 97], [0.17, 97], [0.83, 0], [1, 0]], gearL: [[0, 87], [0.17, 87], [0.83, 0], [1, 0]], gearR: [[0, -87], [0.17, -87], [0.83, 0], [1, 0]], gearT: [[0, -50], [0.17, -50], [0.83, 0], [1, 0]], ramN: [[0, -28], [0.17, -28], [0.83, 0], [1, 0]] },
  su35: { gearN: [[0, 95], [0.15, 95], [1, 0]], gearL: [[0, 92], [0.15, 92], [1, 0]], twist: 88 },
  mig29: { gearN: [[0, -80], [0.15, -80], [1, 0]], gearL: [[0, 115], [0.15, 115], [1, 0]], gearR: [[0, -115], [0.15, -115], [1, 0]] },
  sr71: { gearN: [[0, 90], [0.2, 90], [0.75, 70], [1, 0]], gearL: [[0, 90], [0.2, 90], [0.8, 0], [1, 0]], gearR: [[0, -90], [0.2, -90], [0.8, 0], [1, 0]] },
  b2: { gearN: [[0, -98], [0.12, -98], [0.9, 0], [1, 0]], gearL: [[0, 84], [0.12, 84], [0.9, 0], [1, 0]], gearR: [[0, -84], [0.12, -84], [0.9, 0], [1, 0]] },
  a225: { gearN: [[0, 105], [0.12, 105], [0.9, 0], [1, 0]], gearL: [[0, -110], [0.12, -110], [0.9, 0], [1, 0]], gearR: [[0, 110], [0.12, 110], [0.9, 0], [1, 0]] },
  airliner: { gearN: [[0, 105], [0.12, 105], [0.9, 0], [1, 0]], gearL: [[0, 82], [0.12, 82], [0.9, 0], [1, 0]], gearR: [[0, -82], [0.12, -82], [0.9, 0], [1, 0]], bg: [[0, -92], [0.12, -92], [0.9, 0], [1, 0]] },
};
const WR = { c172: [0.179, 0.179], f35: [0.254, 0.375], f16: [0.23, 0.303], f22: [0.289, 0.417], sr71: [0.335, 0.398], conc: [0.41, 0.61], mig29: [0.317, 0.439], su35: [0.321, 0.528] };      // tyre sizes, nose and main
const FLAP = { a225: 30, c172: 30, f35: 24, f16: 20, f22: 28, mig29: 25, su35: 26, a388: 32, a359: 34, b77w: 30 }, SLAT = { mig29: 20, f35: 16, f16: 20, a388: 16, a359: 18, b77w: 18 };

// ---------- things that slide, fold and bend ----------
// Cylinders, rods, links and hoses are the same few shapes drawn many times, and put in place from where their two ends are right now.
const lathe = (p, n = 14) => { const g = new THREE.LatheGeometry(p.map(q => new THREE.Vector2(q[0], q[1])), n); g.rotateX(Math.PI / 2); return g; };      // along +z, one long, one wide
const SHAPES = {
  tube: () => lathe([[0, 0], [1, 0], [1.16, .012], [1.16, .075], [1.02, .09], [1, .5], [1.02, .90], [1.2, .915], [1.2, .985], [.95, 1], [0, 1]], 16),
  rod: () => lathe([[0, 0], [1, 0], [1, 1], [0, 1]], 14),
  eye: () => { const g = new THREE.CylinderGeometry(1, 1, 1.5, 14); g.rotateZ(Math.PI / 2); return g; },
  bar: () => { const s = new THREE.Shape(); s.moveTo(-1, 0); s.lineTo(1, 0); s.lineTo(.42, 1); s.lineTo(-.42, 1); s.closePath(); const h = new THREE.Path(); h.moveTo(-.42, .16); h.lineTo(-.15, .72); h.lineTo(.15, .72); h.lineTo(.42, .16); h.closePath(); s.holes.push(h); const g = new THREE.ExtrudeGeometry(s, { depth: .22, bevelEnabled: false }); g.translate(0, 0, -.11); g.rotateX(Math.PI / 2); return g; },      // a link plate with a window in it
};
const shape = k => SHAPES[k].g || (SHAPES[k].g = SHAPES[k]());
const TINTS = [[.70, .71, .70], [.42, .44, .45], [.80, .81, .83]], CORD = [[.030, .030, .032], [.20, .20, .21], [.45, .22, .06]];
const vA = new THREE.Vector3(), vB = new THREE.Vector3(), vC = new THREE.Vector3(), vX = new THREE.Vector3(), vY = new THREE.Vector3(), vZ = new THREE.Vector3(), mA = new THREE.Matrix4(), mB = new THREE.Matrix4();
function makeRigs(M, group, nodes, at) {
  const need = { tube: 0, rod: 0, eye: 0, bar: 0 }; let cords = 0; for (const r of M.rigs) if (r[0] === 'ram') { need.tube++; need.rod++; need.eye += 2; } else if (r[0] === 'fold') { need[r[15] ? 'bar' : 'tube'] += 2; need.eye += 3; } else cords++;
  const out = new THREE.Group(), I = {}, white = new THREE.MeshStandardMaterial({ roughness: .42, metalness: .1 }), steel = new THREE.MeshStandardMaterial({ roughness: .22, metalness: .75 }); group.add(out);
  for (const k in need) if (need[k]) { const o = I[k] = new THREE.InstancedMesh(shape(k), k === 'rod' || k === 'eye' ? steel : white, need[k]); o.frustumCulled = false; o.castShadow = k !== 'eye'; o.receiveShadow = true; o.instanceMatrix.setUsage(THREE.DynamicDrawUsage); o.n = 0; out.add(o); }
  const SG = 14, SD = 6; let cg = null, cp = null, cn = null; if (cords) { const n = cords * (SG + 1) * SD, ix = [], cc = new Float32Array(n * 3); cg = new THREE.BufferGeometry(); cp = new Float32Array(n * 3); cn = new Float32Array(n * 3); let c = 0; for (const r of M.rigs) if (r[0] === 'line') { const b = c * (SG + 1) * SD; for (let i = 0; i < (SG + 1) * SD; i++) cc.set(CORD[r[13]] || CORD[0], (b + i) * 3); for (let i = 0; i < SG; i++) for (let j = 0; j < SD; j++) { const a = b + i * SD + j, e = b + i * SD + (j + 1) % SD; ix.push(a, e, a + SD, e, e + SD, a + SD); } c++; } cg.setIndex(ix); cg.setAttribute('position', new THREE.BufferAttribute(cp, 3).setUsage(THREE.DynamicDrawUsage)); cg.setAttribute('normal', new THREE.BufferAttribute(cn, 3).setUsage(THREE.DynamicDrawUsage)); cg.setAttribute('color', new THREE.BufferAttribute(cc, 3)); const o = new THREE.Mesh(cg, new THREE.MeshStandardMaterial({ vertexColors: true, roughness: .75 })); o.frustumCulled = false; o.receiveShadow = true; out.add(o); }
  // where a point of a part is now, seen from the plane
  const where = (part, x, y, z, v) => { const free = part[0] === '~', name = free ? part.slice(1) : part; v.set(x, y, z); let n = nodes[name]; if (!n || name === 'body') return v; const a = at[name]; v.set(x - a[0], y - a[1], z - a[2]); while (n && n !== group) { v.applyQuaternion(n.quaternion); if (free && n.name === name) v.add(n.userData.home); else v.add(n.position); n = n.parent; } return v; };
  const col = new THREE.Color(), put = (k, p, z, x, r, len, tint) => { const o = I[k]; if (!o) return; vX.copy(x).addScaledVector(z, -x.dot(z)); if (vX.lengthSq() < 1e-8) vX.set(1, 0, 0); vX.normalize(); vY.crossVectors(z, vX); mA.makeBasis(vX, vY, z).scale(vC.set(r, k === 'bar' ? .055 : r, len)).setPosition(p); o.setMatrixAt(o.n, mA); if (!o.done) o.setColorAt(o.n, col.setRGB(...TINTS[tint])); o.n++; };
  const right = new THREE.Vector3(1, 0, 0), d = new THREE.Vector3(), k = new THREE.Vector3(), nn = new THREE.Vector3(), q = new THREE.Vector3(), t0 = new THREE.Vector3(), u = new THREE.Vector3(), w = new THREE.Vector3(); let key = '';
  function update(state) {
    if (state === key) return; key = state; for (const s in I) I[s].n = 0; let c = 0;
    for (const r of M.rigs) {
      const a = where(r[1], r[2], r[3], r[4], vA), b = where(r[5], r[6], r[7], r[8], vB); d.copy(b).sub(a); const L = d.length() || 1e-6;
      if (r[0] === 'ram') { const R = r[9], rest = Math.hypot(r[6] - r[2], r[7] - r[3], r[8] - r[4]), Lc = rest * r[10]; vZ.copy(d).divideScalar(L); put('tube', a, vZ, right, R, Math.min(Lc, L * .96), 0); q.copy(b).addScaledVector(vZ, -Math.min(rest * .62, L * .97)); put('rod', q, vZ, right, R * .56, Math.min(rest * .62, L * .97), 2); put('eye', a, vZ, right, R * .95, R * .95, 1); put('eye', b, vZ, right, R * .80, R * .80, 1); }
      else if (r[0] === 'fold') {
        const l1 = r[10], l2 = r[11], D = Math.min(L, (l1 + l2) * .9999), x = (D * D + l1 * l1 - l2 * l2) / (2 * D), h = Math.sqrt(Math.max(0, l1 * l1 - x * x)); vZ.copy(d).divideScalar(L); nn.set(r[12], r[13], r[14]).addScaledVector(vZ, -vZ.dot(nn)); if (nn.lengthSq() < 1e-6) nn.set(0, 0, 1); nn.normalize(); k.copy(a).addScaledVector(vZ, x).addScaledVector(nn, h);
        const R = r[9], kind = r[15] ? 'bar' : 'tube'; q.copy(k).sub(a); let l = q.length(); q.divideScalar(l); u.copy(q); put(kind, a, u, right, R, l, 0); q.copy(k).sub(b); l = q.length(); q.divideScalar(l); u.copy(q); put(kind, b, u, right, R, l, 0); const e = r[15] ? R * .20 : R * 1.05; for (const p of [a, k, b]) put('eye', p, vZ, right, e, e, 1);
      } else {
        const R = r[12], b0 = c * (SG + 1) * SD; w.set(r[9], r[10], r[11]); const slack = Math.max(0, Math.hypot(r[6] - r[2], r[7] - r[3], r[8] - r[4]) - L) * .55; nn.copy(w).normalize(); k.copy(a).add(b).multiplyScalar(.5).add(w).addScaledVector(nn, slack);
        for (let i = 0; i <= SG; i++) { const t = i / SG, s = 1 - t; q.set(0, 0, 0).addScaledVector(a, s * s * s + s * s * t * .9).addScaledVector(b, t * t * t + t * t * s * .9).addScaledVector(k, 3 * s * t - (s * s * t + t * t * s) * .9); t0.copy(b).sub(a).multiplyScalar(.35 + .65 * Math.abs(2 * t - 1)).addScaledVector(k.clone().sub(a).add(k).sub(b), (1 - 2 * t) * .5); if (t0.lengthSq() < 1e-9) t0.set(0, 1, 0); t0.normalize(); vX.crossVectors(t0, w).normalize(); vY.crossVectors(t0, vX); for (let j = 0; j < SD; j++) { const g = j / SD * 6.283, x = Math.cos(g), y = Math.sin(g), o = (b0 + i * SD + j) * 3; for (let e = 0; e < 3; e++) { const v = vX.getComponent(e) * x + vY.getComponent(e) * y; cn[o + e] = v; cp[o + e] = q.getComponent(e) + v * R; } } }
        c++;
      }
    }
    for (const s in I) { I[s].done = true; I[s].instanceMatrix.needsUpdate = true; if (I[s].instanceColor && !I[s].sent) { I[s].instanceColor.needsUpdate = true; I[s].sent = true; } } if (cg) { cg.attributes.position.needsUpdate = cg.attributes.normal.needsUpdate = true; }
  }
  return { group: out, update };
}
// all wheels of one size are one shape, drawn once for every place it is needed
function makeWheels(M, group, nodes) {
  const L = []; for (const W of M.wheels) for (const m of M.meshes) if (m.part === W.part) { const o = new THREE.InstancedMesh(m.g, M.mats[m.mat], W.at.length); o.frustumCulled = false; o.castShadow = o.receiveShadow = true; o.instanceMatrix.setUsage(THREE.DynamicDrawUsage); group.add(o); L.push([o, m, W]); }
  const own = new THREE.Matrix4(), chain = (n, out) => { out.identity(); while (n && n !== group) { n.updateMatrix(); out.premultiply(n.matrix); n = n.parent; } return out; }, seen = n => { while (n && n !== group) { if (!n.visible) return false; n = n.parent; } return true; };
  return { any: L.length > 0, low(root) { let y = 1e9; for (const W of M.wheels) for (const a of W.at) if (root(a[0])) { const p = M.parts.find(p => p.name === a[0]); y = Math.min(y, p.p[1] + a[2] - W.R); } return y; },
    update() { for (const [o, m, W] of L) { let any = false; W.at.forEach((a, i) => { const n = nodes[a[0]]; if (!seen(n)) { o.setMatrixAt(i, own.makeScale(0, 0, 0)); return; } any = true; chain(n, mB); own.makeRotationY(a[4] > 0 ? 0 : Math.PI).setPosition(a[1], a[2], a[3]); mB.multiply(own); own.makeScale(m.s, m.s, m.s).setPosition(m.mn[0], m.mn[1], m.mn[2]); o.setMatrixAt(i, mB.multiply(own)); }); o.visible = any; if (any) o.instanceMatrix.needsUpdate = true; } } };      // wheels that are folded away are not drawn at all
}
// ---------- wings that bend ----------
// On the ground a big wing hangs under its own weight. In the air it carries the whole plane, and its tip rises by d metres. It is a spring:
// hz = how often it swings in a second, z = how soon it comes to rest, root = where the bending starts.
const FLEX = { b77w: { d: 2.3, hz: 1.15, z: 0.10, root: 3.2 }, a388: { d: 2.7, hz: 0.95, z: 0.10, root: 4.2 }, a359: { d: 2.7, hz: 1.15, z: 0.10, root: 3.1 }, b789: { d: 3.3, hz: 1.05, z: 0.10, root: 3.0 }, a225: { d: 3.0, hz: 0.85, z: 0.10, root: 4.0 }, b2: { d: 0.8, hz: 1.7, z: 0.12, root: 6.5 } };
const bentAt = (F, tip, x) => { const u = clamp((Math.abs(x) - F.root) / (tip - F.root), 0, 1.02); return u * u * (1.5 - 0.5 * u); };
// give every wing part a second shape: the bent one. An engine moves as one piece with the place it hangs from
function flexify(M, P) {
  const F = FLEX[P.id]; if (!F || M.bent) return; M.bent = true; const at = {}, pods = [], tip = P.span / 2, back = P.length * 0.3; for (const p of M.parts) { at[p.name] = p; if (p.fan) pods.push([p.p, p.fan]); }
  for (const m of M.meshes) {
    if (m.glass || !/^(body$|slat|ail|fl|sp|fa|el[ABC]|rud[LR][ud])/.test(m.part) || /^elev/.test(m.part)) continue; const a = m.g.attributes.position, n = a.count, Y = new Float32Array(n * 3), Z = m.part === 'body' ? null : new Float32Array(n * 3); let some = false, reach = 0;
    for (let i = 0; i < n; i++) { let x = m.mn[0] + a.getX(i) * m.s; const y = m.mn[1] + a.getY(i) * m.s, z = m.mn[2] + a.getZ(i) * m.s; if (Math.abs(x) < F.root || (P.id !== 'b2' && z > back)) continue; for (const [q, R] of pods) if (Math.hypot(x - q[0], y - q[1]) < R * 1.45 && z < q[2] + 9 && y < q[1] + R * 1.25) x = q[0]; const d = F.d * bentAt(F, tip, x) / m.s; if (d <= 0) continue; some = true; reach = Math.max(reach, d); Y[i * 3 + 1] = d; if (Z) Z[i * 3 + 2] = d; }
    if (!some) continue; m.g.morphAttributes.position = (Z ? [Y, Z] : [Y]).map(q => new THREE.BufferAttribute(q, 3)); m.g.morphTargetsRelative = true; if (m.g.boundingSphere) m.g.boundingSphere.radius += reach * 2;
  }
}
// One aircraft you can see. Shows a simple shape until the real model has loaded.
export function makePlane(P, accent) {
  const group = new THREE.Group(); let nose = 0, simple = null, N = null, spin = 0, propA = 0, noz = 0, bay = 0, gearK = 1; const nodes = {}, doors = [], spins = [], nozz = [], fans = [], stand = [0, 0, 0], roll = {}, ajar = {}, api = { group, tip: null, tub: [] };
  const movers = [], bends = [], wing = { q: 0, v: 0, soft: 0, on: false }; let hung = [];
  const sleeves = []; let slid = 0, shutD = 0; let rigs = null, whl = null, n1 = 0; const uFlat = { value: -1e5 };      // height of the ground: rubber below it is pressed flat and pushed out to the sides
  const old = () => { simple = buildPlane(P, accent); group.add(simple.group); };
  const ready = HAVE.has(P.id) ? loadModel(P.id).then(M => {
    if (simple) group.remove(simple.group); simple = null; N = nodes; cutRev(M, P.id); flexify(M, P);
    const at = { body: [0, 0, 0] }, node = { body: group };
    for (const p of M.parts) { at[p.name] = p.p; const n = node[p.name] = new THREE.Group(), q = p.parent ? at[p.parent] : [0, 0, 0]; n.position.set(p.p[0] - q[0], p.p[1] - q[1], p.p[2] - q[2]); n.name = p.name; n.userData.home = n.position.clone(); n.userData.axis = new THREE.Vector3(...(p.a || [1, 0, 0])); nodes[p.name] = n; if (p.mv) movers.push([p.name, ...p.mv]); if (p.open !== undefined) doors.push([p.name, p.open, p.shut || 0, p.kind]); if (p.spin) spins.push([p.name, p.spin]); if (p.fan || p.turb) fans.push([p.name, p.fan || p.turb, !!p.fan]); }
    for (const p of M.parts) (p.parent ? node[p.parent] : group).add(node[p.name]);
    if (M.mats.tyre) { const t = M.mats.tyre = M.mats.tyre.clone();
      mod(t, 'tyre2', sh => { sh.uniforms.uFlat = uFlat; const SQ = 'vec4 wq=modelMatrix*IM*vec4(transformed,1.);float pen=uFlat-wq.y;if(pen>-.05&&pen<.4){vec3 ax=normalize((modelMatrix*vec4(1.,0.,0.,0.)).xyz);float si=dot(normalize((modelMatrix*IM*vec4(objectNormal,0.)).xyz),ax);wq.xyz+=ax*si*smoothstep(-.05,.03,pen)*(.35*max(pen,0.)+.012);wq.y=max(wq.y,uFlat+.006);transformed=(inverse(modelMatrix*IM)*wq).xyz;}'; sh.vertexShader = sh.vertexShader.replace('#include <common>', '#include <common>\nuniform float uFlat;\n#ifdef USE_INSTANCING\n#define IM instanceMatrix\n#else\n#define IM mat4(1.)\n#endif').replace('#include <begin_vertex>', '#include <begin_vertex>\n' + SQ); }); }
    if (M.rev) for (const k of M.rev) { const n = nodes[k], c = cascade(P.id), h = nodes[k + '#'] = new THREE.Group(); h.position.copy(n.position); h.userData.home = h.position.clone(); h.name = k + '#'; h.add(c.still); n.add(c.moves); if (c.always) { c.always.position.copy(n.position); c.always.userData.home = n.position.clone(); group.add(c.always); } group.add(h); h.visible = c.moves.visible = false; sleeves.push([n, h, c.moves, c.far, c.always]); }      // reversers
    whl = makeWheels(M, group, nodes); if (M.rigs.length) rigs = makeRigs(M, group, nodes, at);
    // at speed the blades melt into a disc
    for (const [n, R, front] of fans) if (front) { const d = nodes[n + '!'] = new THREE.Mesh(new THREE.RingGeometry(R * .24, R * .985, 48, 1), new THREE.MeshBasicMaterial({ transparent: true, depthWrite: false, fog: false, opacity: 0 })); mod(d.material, 'fanblur', sh => { sh.vertexShader = sh.vertexShader.replace('#include <common>', '#include <common>\nvarying vec2 q;').replace('#include <begin_vertex>', `#include <begin_vertex>\nq=position.xy/${R.toFixed(3)};`); sh.fragmentShader = sh.fragmentShader.replace('#include <common>', '#include <common>\nvarying vec2 q;uniform vec3 uAmbUp;').replace('#include <opaque_fragment>', 'float r=length(q),a=atan(q.y,q.x);float s=.5+.5*sin(a*11.+r*7.);gl_FragColor=vec4(uAmbUp*(.012+.020*r+.010*s*(1.-r)),opacity*smoothstep(.24,.34,r)*(.90-.12*s));'); }); d.rotation.y = Math.PI; const at0 = at[n]; d.position.set(at0[0], at0[1], at0[2] - R * .20); d.renderOrder = 4; group.add(d); }
    for (const m of M.meshes) { if (m.part.startsWith('whl') || m.mat === 'pilot') continue;      // our own pilot sits there instead
      const o = new THREE.Mesh(m.g, M.mats[m.mat]), a = at[m.part] || [0, 0, 0]; o.position.set(m.mn[0] - a[0], m.mn[1] - a[1], m.mn[2] - a[2]); o.scale.setScalar(m.s); o.castShadow = !m.glass; o.receiveShadow = true; if (m.glass) { o.renderOrder = 5; o.userData.glass = true; } (node[m.part] || group).add(o); if (FLEX[P.id] && m.g.morphAttributes.position) bends.push([o, node[m.part] && m.part !== 'body' ? node[m.part] : null]); if (m.part === 'prop') o.userData.blade = true; if (m.part === 'tub') api.tub.push(o); }
    // the engine nozzle closes for normal power and opens for idle and afterburner; the F-22's also tips up and down
    const Z = NOZ[P.id]; if (Z) for (const m of M.meshes) if (m.mat === Z.mat && m.part === 'body') { const o = group.children.find(q => q.geometry === m.g); if (o) { nozz.push(o); if (!m.g.morphAttributes.position) squeeze(m, Z); o.updateMorphTargets(); } }
    // stand each leg exactly on its tyre: how far the drawn wheel is from the point the ground pushes on
    { const kin = {}; for (const p of M.parts) kin[p.name] = p.parent; const root = k => { while (kin[k]) k = kin[k]; return k; }; [['gearN', 'lowN'], ['gearL'], ['gearR']].forEach((R0, i) => { let y = 1e9; for (const m of M.meshes) if (R0.includes(root(m.part))) y = Math.min(y, m.mn[1]); y = Math.min(y, whl.low(k => R0.includes(root(k)))); const d = P.wheels[i] ? P.wheels[i].r[1] + P.wheels[i].rest - y : 0; stand[i] = Math.abs(d) < 0.25 ? d : 0; }); }
    // where the wing really ends: the trail of air starts there
    { let mx = 0; for (const m of M.meshes) if (m.part === 'body' && !m.glass) mx = Math.max(mx, m.mn[0] + m.s); let T = [0, 0, -99], top = 0; const all = M.meshes.filter(m => m.part === 'body' && !m.glass); for (const m of all) { const a = m.g.attributes.position; for (let i = 0; i < a.count; i++) top = Math.max(top, m.mn[0] + a.getX(i) * m.s); } for (const m of all) { const a = m.g.attributes.position; for (let i = 0; i < a.count; i++) { const x = m.mn[0] + a.getX(i) * m.s, z = m.mn[2] + a.getZ(i) * m.s; if (x > top * 0.985 && z > T[2]) T = [x, m.mn[1] + a.getY(i) * m.s, z]; } } api.tip = T; api.nav = P.id === 'c172' ? [5.65, 0.8, -0.1] : null; let tail = [0, 0, -99], fin = [0, -99, 0], low = [0, 99, 0]; for (const m of all.concat(M.meshes.filter(m => /^(rud|elev)/.test(m.part)))) { const a = m.g.attributes.position; for (let i = 0; i < a.count; i++) { const x = m.mn[0] + a.getX(i) * m.s, y = m.mn[1] + a.getY(i) * m.s, z = m.mn[2] + a.getZ(i) * m.s; if (Math.abs(x) < P.span * 0.06 && z > tail[2]) tail = [x, y, z]; if (y > fin[1]) fin = [x, y, z]; if (Math.abs(x) < 0.4 && Math.abs(z) < P.length * 0.1 && y < low[1]) low = [x, y, z]; } } api.tail = tail; api.fin = fin; api.low = low; }
    // where the landing lights really sit: in the front edge of the wing root, in the Cessna's left wing, or on a fighter's nose leg
    { const cut = (x0, parts, ymax) => { let best = null; for (const m of M.meshes) { if (m.glass || !parts.test(m.part)) continue; const a = m.g.attributes.position, ix = m.g.index.array, X = i => m.mn[0] + a.getX(i) * m.s, Y = i => m.mn[1] + a.getY(i) * m.s, Z = i => m.mn[2] + a.getZ(i) * m.s; for (let t = 0; t < ix.length; t += 3) for (let e = 0; e < 3; e++) { const i = ix[t + e], j = ix[t + (e + 1) % 3], p = X(i) - x0, q = X(j) - x0; if (p * q > 0 || p === q) continue; const k = p / (p - q), y = Y(i) + (Y(j) - Y(i)) * k, z = Z(i) + (Z(j) - Z(i)) * k; if (y < ymax && (!best || z < best[2])) best = [x0, y, z]; } } return best; };
      const ft = P.kind === 'fighter', w = P.id === 'a388' ? 4.6 : 4.1;
      if (P.id === 'c172') { const p = cut(-3.15, /^body$/, 9); api.land = [p && { n: group, p: [p[0], p[1], p[2] + 0.035] }]; }
      else if (!ft && P.id !== 'b2') api.land = [-1, 1].map(q => { const p = cut(q * w, /^(body|slat)/, 2); return p && { n: group, p: [p[0], p[1] + 0.02, p[2] + 0.03] }; });
      else { const b = nodes.lowN || nodes.gearN; if (b) { const nm = b.name, o = at[nm]; const y0 = P.wheels[0].r[1] + P.wheels[0].rest + 0.62, p = cut(0, new RegExp('^' + nm + '$'), 9); api.land = [{ n: b, leg: 1, p: [0, clamp(y0 - o[1], -0.45, 0.1), clamp((p ? p[2] : o[2]) - o[2], -0.24, -0.06) - 0.03] }]; } } }
    if (P.kind === 'prop' && nodes.prop) {      // blades blur into a disc when the propeller turns fast
      const d = nodes.disc = new THREE.Mesh(new THREE.CircleGeometry(0.95, 40), new THREE.MeshBasicMaterial({ transparent: true, depthWrite: false, side: THREE.DoubleSide, fog: false, blending: THREE.NormalBlending, color: 0x15171a }));
      mod(d.material, 'disc', sh => { sh.vertexShader = sh.vertexShader.replace('#include <common>', '#include <common>\nvarying vec2 q;').replace('#include <begin_vertex>', '#include <begin_vertex>\nq=position.xy/.95;'); sh.fragmentShader = sh.fragmentShader.replace('#include <common>', '#include <common>\nvarying vec2 q;').replace('#include <opaque_fragment>', 'float r=length(q);float a=atan(q.y,q.x);gl_FragColor=vec4(mix(outgoingLight,vec3(.75,.6,.15),smoothstep(.86,.95,r)*.25),opacity*smoothstep(.1,.2,r)*smoothstep(1.,.90,r)*(.55+.45*pow(abs(cos(a)),6.))*(1.-r*.35));'); });
      d.position.copy(nodes.prop.position); d.position.z -= 0.02; d.renderOrder = 6; group.add(d);
    }
  }) : (old(), Promise.resolve());
  if (HAVE.has(P.id) && !cache[P.id + '!']) { cache[P.id + '!'] = 1; }

  const turn = (name, deg) => { const n = nodes[name]; if (n) n.quaternion.setFromAxisAngle(n.userData.axis, deg * DEG); };
  // lamp i in the plane's own axes, or false when it is folded away
  api.lampAt = (i, v) => { const L = api.land && api.land[i]; if (!L) return false; v.set(...L.p); let n = L.n; while (n && n !== group) { v.applyQuaternion(n.quaternion).add(n.position); n = n.parent; } return !L.leg || gearK > 0.85; };
  const lift = (name, y) => { const n = nodes[name]; if (n) n.position.y = n.userData.home.y + y; };
  // the wing as a spring. c.lift: what it carries, 1 = the whole plane. c.heave: how hard the plane is pushed up, in g. Both come from the flight model
  const iq = new THREE.Quaternion(), uy = new THREE.Vector3();
  function bend(c, dt) {
    const F = FLEX[P.id]; if (!F || !bends.length || !(dt > 0)) return; const want = clamp(c.lift ?? (c.down ? Math.min(0.3, ((c.speed || 0) / 90) ** 2 * 0.3) : 1), -0.6, 2.6), w = F.hz * 6.2832, W = wing; if (!W.on || dt > 0.5) { W.on = true; W.q = want; W.v = 0; W.soft = c.heave || 0; }
    for (let t = Math.min(dt, 0.12); t > 0; t -= 1 / 120) { const h = Math.min(t, 1 / 120), k = (c.heave || 0) - W.soft; W.soft += k * h * 2.2; W.v += (w * w * (want - W.q) - 2 * F.z * w * W.v - k * 9.81 * 1.1 / F.d) * h; W.q += W.v * h; } W.q = clamp(W.q, -0.7, 2.6);
    for (const [o, n] of bends) { const I = o.morphTargetInfluences; if (!I) continue; if (!n) I[0] = W.q; else { uy.set(0, 1, 0).applyQuaternion(iq.copy(n.quaternion).invert()); I[0] = W.q * uy.y; I[1] = W.q * uy.z; } }
    if (!hung.length) { hung = [0]; for (const n of [...fans.map(q => nodes[q[0]]), ...sleeves.flatMap(q => [q[0], q[1], q[4]].filter(Boolean))]) hung.push([n, F.d * bentAt(F, P.span / 2, n.userData.home.x)]); if (api.tip) api.tip0 = api.tip[1]; } for (const q of hung) if (q) q[0].position.y = q[0].userData.home.y + q[1] * W.q; if (api.tip) api.tip[1] = api.tip0 + F.d * W.q; api.wing = W.q;
  }
  // c: what the plane is doing. comp = how far each leg is pressed in beyond its resting place (metres)
  function pose(c, dt) {
    if (simple) { simple.pose(c.thr, c.gear, c.burner || 0, dt); return; }
    if (!N) return;
    const ail = (c.ail || 0) * 20, el = -(c.el || 0) * 22, rud = (c.rud || 0) * 22, fl = (c.flap || 0) * (FLAP[P.id] || 30), sp = c.spoil || 0, comp = (c.comp || [0, 0, 0]).map((v, i) => v + stand[i] - (c.sq ? c.sq[i] : 0)), g = clamp(c.gear, 0, 1); gearK = P.fixedGear ? 1 : g;
    if (P.id === 'c172') { turn('ailL', ail); turn('ailR', -ail); turn('flap', fl); const f = nodes.flap; if (f) { f.position.z = f.userData.home.z + (c.flap || 0) * 0.08; f.position.y = f.userData.home.y - (c.flap || 0) * 0.06; } turn('elev', el); turn('rud', rud); }
    else if (P.id === 'b2') {      // no tail: edges at the back do everything. Both halves of an outer edge open like a book to brake that side, and that turns the nose
      const A = (c.ail || 0) * 22, E = -(c.el || 0) * 20, R = c.rud || 0, slow = (c.flap || 0) * 24, brk = sp * (c.down ? 62 : 38), op = q => clamp(slow + brk + Math.max(0, q) * 34, 0, 66), l = op(-R), r = op(R);
      turn('elAL', E * 0.8 + A * 0.25); turn('elAR', E * 0.8 - A * 0.25); turn('elBL', E + A * 0.7); turn('elBR', E - A * 0.7); turn('elCL', E * 0.7 + A); turn('elCR', E * 0.7 - A); turn('tail', E * 0.4 - clamp((c.alpha || 0) * 57 - 4, 0, 10) * 0.6); turn('rudLu', -l * 0.72); turn('rudLd', l * 0.72); turn('rudRu', -r * 0.72); turn('rudRd', r * 0.72);
      bay += ((c.bay ? 1 : 0) - bay) * (1 - Math.exp(-dt * 2.2)); const y = 84 * bay; for (const k of ['L1', 'L2', 'R1', 'R2']) turn('bay' + k, -y); for (const k of ['roomL', 'roomR']) if (nodes[k]) nodes[k].visible = bay > 0.01; api.bay = bay;
    } else if (P.delta) {      // no tailplane: the edges at the back of the wing are elevator and aileron in one
      for (const [k, q] of [['L', 1], ['R', -1]]) { turn('elO' + k, el + ail * q); turn('elM' + k, el + ail * q); turn('elI' + k, el * 0.9 + ail * 0.5 * q); } turn('rudL', rud); turn('rudR', rud); turn('rud', rud);
      if (nodes.nose) { const dn = c.nose || 0; turn('nose', -12.5 * dn); const V1 = nodes.visor, u = c.visor || 0; if (V1) { turn('visor', 17 * u); V1.position.z = V1.userData.home.z - 0.12 * u; V1.position.y = V1.userData.home.y - 0.10 * u; } }
      if (nodes.bT1) { const b = 21 * clamp(1 - (c.speed || 0) / 260, 0, 1) * (1 - (c.rev || 0)) + 73 * (c.rev || 0); for (let i = 1; i < 5; i++) { turn('bT' + i, -b * 0.42); turn('bB' + i, b * 0.42); } }
    } else {
      const ft = P.kind === 'fighter', br = ft ? sp * 25 : 0, own = !!nodes.ailL, mix = ft && !own ? ail * 0.8 : 0; turn('flapL', fl + mix - br); turn('flapR', fl - mix - br); turn('ailL', ail + (ft ? 0 : fl * 0.25)); turn('ailR', -ail + (ft ? 0 : fl * 0.25));
      const sl = -(c.flap || 0) * (SLAT[P.id] || 0) - (ft ? clamp((c.alpha || 0) * 57 - 4, 0, 18) * 0.8 : 0); turn('slatL', sl); turn('slatR', sl);
      const em = ft ? ail * 0.35 : 0; turn('elevL', el * 0.9 + em); turn('elevR', el * 0.9 - em); if (nodes.brkU) { turn('brkU', -56 * sp); turn('brkB', 60 * sp); }
      if (nodes.scrL) {      // the MiG shuts the doors in front of its engines while its weight is on the wheels, and breathes through slots on top
        shutD += ((c.down && (c.run ?? 1) > 0.02 ? 1 : 0) - shutD) * (1 - Math.exp(-dt * 3.2)); for (const q of ['L', 'R']) { turn('scr' + q, -47 * (1 - shutD)); for (let i = 1; i < 6; i++) turn('lv' + q + i, (q === 'L' ? 60 : -60) * shutD); } } turn('rudL', rud - br); turn('rudR', rud + br); turn('rud', rud); turn('elev', el);
      if (nodes.flOL) {                                        // the 777: outer flap, the small one between them, fairings, spoilers
        const f = c.flap || 0;
        for (const q of ['L', 'R']) {
          turn('flO' + q, fl * 0.85); turn('flpr' + q, fl * 0.5); turn('faO' + q, fl * 0.42); turn('faI' + q, fl * 0.42); turn('spl' + q, -sp * 52 - Math.max(0, (q === 'L' ? -ail : ail) - 6) * 0.9);
          for (const [k, z, y] of [['flO', 0.62, 0.17], ['flpr', 0.42, 0.10]]) { const n = nodes[k + q]; if (n) { n.position.z = n.userData.home.z + f * z; n.position.y = n.userData.home.y - f * y; } }
        }
      }
      if (!ft) for (const k of ['flapL', 'flapR', 'slatL', 'slatR']) { const n = nodes[k]; if (n) { const f = c.flap || 0, s = k[0] === 'f' ? 1 : -0.55; n.position.z = n.userData.home.z + f * 0.95 * s; n.position.y = n.userData.home.y - f * (s > 0 ? 0.30 : 0.18); } }
    }
    // parts that carry their own rule: what drives them, how many degrees, how far they slide [right, up, back]
    if (movers.length) { const V = { dropL: (c.flap || 0) + ail * 0.013, dropR: (c.flap || 0) - ail * 0.013, flap: c.flap || 0, rud: c.rud || 0, spoil: sp * (c.down ? 1 : 0.6), spoilL: Math.min(1, sp * (c.down ? 1 : 0.6) + Math.max(0, -ail - 6) * 0.017), spoilR: Math.min(1, sp * (c.down ? 1 : 0.6) + Math.max(0, ail - 6) * 0.017) }; for (const [n, k, deg, dx, dy, dz] of movers) { const q = nodes[n], v = V[k]; turn(n, k === 'steer' ? -nose * deg : v * deg); if (dx || dy || dz) q.position.set(q.userData.home.x + dx * v, q.userData.home.y + dy * v, q.userData.home.z + dz * v); } }
    // the nose of the An-225 swings up, and then its ramp unfolds to the ground
    if (nodes.bow) { const b = c.bow || 0, S = (a, e) => { const t = clamp((b - a) / (e - a), 0, 1); return t * t * (3 - 2 * t); }; turn('bow', 90 * S(0, 0.5)); turn('ramA', 88 - 110 * S(0.5, 0.95)); turn('ramB', -172 * (1 - S(0.62, 1))); nodes.hold.visible = nodes.ramA.visible = b > 0.002; }
    const F = FOLD[P.id] || (P.fixedGear ? null : FOLD.airliner);
    if (F) {
      turn('gearN', steps(g, F.gearN)); turn('gearL', steps(g, F.gearL)); turn('gearR', steps(g, F.gearR || F.gearL));
      if (F.gearT) { turn('gearT', steps(g, F.gearT)); turn('ramN', steps(g, F.ramN)); if (nodes.gearT) nodes.gearT.visible = g > 0.03; }
      if (F.doorN) { const dn = steps(g, F.doorN), a = steps(g, F.doorA), b = steps(g, F.doorB); turn('doorNL', -dn); turn('doorNR', dn); turn('doorL1', -a); turn('doorR1', a); turn('doorL2', -b); turn('doorR2', b); }
      // doors marked O stay open with the wheels down; doors marked T open only to let the wheels past
      { const S = (a, b, x) => { const t = clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); }, op = S(0, 0.12, g), tr = op * (1 - S(0.9, 1, g)); for (const [n, o, sh, k] of doors) turn(n, sh + (o - sh) * (k === 'O' ? op : tr)); }
      if (nodes.ldL) { turn('ldL', steps(g, F.gearL)); turn('ldR', steps(g, F.gearR)); } if (nodes.bgL) for (const k of ['bgL', 'bgR', 'lbL', 'lbR']) turn(k, steps(g, F.bg));
      const tw = F.twist ? steps(g, F.gearL) / 88 * F.twist : 0; turn('lowL', tw); turn('lowR', -tw);
      for (const k of ['gearN', 'gearL', 'gearR', 'bgL', 'bgR']) if (nodes[k]) nodes[k].visible = g > (nodes.ldL ? 0.09 : 0.03); if (nodes.cover) nodes.cover.visible = g < 0.08;
    }
    // c.steer: degrees to the right, the very angle the tyre rolls at.
    { const k = 1 - Math.exp(-dt * 25); nose += ((c.steer || 0) - nose) * k; if (Math.abs(nose) < 0.02 && !c.steer) nose = 0; } turn('lowN', -nose + (F && F.steerFold ? (1 - g) * F.steerFold : 0)); lift(nodes.lowN ? 'lowN' : 'gearN', comp[0]); if (nodes.lowM) { turn('lowM', -nose); lift('lowM', comp[0]); }
    if (P.id === 'c172') { turn('gearL', -comp[1] / 0.66 * 57); turn('gearR', comp[2] / 0.66 * 57); } else { lift(nodes.lowL ? 'lowL' : 'gearL', comp[1]); lift(nodes.lowR ? 'lowR' : 'gearR', comp[2]); if (nodes.bgL && !nodes.bwL) { lift('bgL', comp[1]); lift('bgR', comp[2]); } }
    const spinTo = (name, R, i) => { const w = roll[name] || (roll[name] = { v: 0, a: 0 }), on = c.touch ? c.touch[i] : c.down; if (on) w.v += ((c.speed || 0) / R - w.v) * (1 - Math.exp(-dt * 14)); else w.v *= Math.exp(-dt * (g < 0.97 && !P.fixedGear ? 5 : 0.10)); w.a = (w.a - w.v * dt) % 6.28318; turn(name, w.a * 57.29578); };
    for (const [k, i] of [['wheelN', 0], ['wheelL', 1], ['wheelR', 2]]) if (nodes[k]) spinTo(k, WR[P.id] ? WR[P.id][i ? 1 : 0] : 0.35, i); for (const [k, R] of spins) spinTo(k, R, /N/.test(k) ? 0 : /L\d/.test(k) ? 1 : 2);
    if (nodes.lowL === undefined && nodes.bwL) { lift('bwL', comp[1]); lift('bwR', comp[2]); } else if (nodes.bwL) { lift('bwL', comp[1]); lift('bwR', comp[2]); }
    // engines: the fan follows the power, windmills when it is off, and needs time to run up and down
    if (fans.length) { const want = c.off ? Math.min(0.10, (c.speed || 0) / 900) : (0.21 + 0.79 * c.thr) * (c.run ?? 1); n1 += (want - n1) * (1 - Math.exp(-dt * (want > n1 ? 0.9 : 0.45))); for (const [k, R, front] of fans) { const rps = n1 * (front ? 43 : 95), slow = front ? 5.2 : 3.1, seen = Math.min(rps, slow + (rps - slow) * 0.03); nodes[k].rotation.z = (nodes[k].rotation.z + seen * 6.283 * dt * (front ? 0.62 : 1)) % 6.28318; const d = nodes[k + '!']; if (d) { d.material.opacity = clamp((rps - 4) / 14, 0, 0.86); d.visible = d.material.opacity > 0.01; } } api.n1 = n1; }
    // reversers: the covers need a second and a half to slide back, and as long to close
    if (sleeves.length) { slid = clamp(slid + (c.rev > 0.02 ? 1 : -1) * dt / 1.5, 0, 1); const e = slid * slid * (3 - 2 * slid); for (const [n, h, lid, far] of sleeves) { n.position.z = n.userData.home.z + far * e; h.visible = lid.visible = slid > 0.005; } api.slid = slid; }
    bend(c, dt); if (whl.any) whl.update(); if (rigs) { rigs.group.visible = g > 0.02; if (rigs.group.visible) rigs.update([g.toFixed(4), comp[0].toFixed(3), comp[1].toFixed(3), comp[2].toFixed(3), nose.toFixed(1)].join()); }
    if (nozz.length) { const open = Math.max(1 - clamp((c.thr - 0.1) / 0.65, 0, 1), clamp((c.burner || 0) * 1.1, 0, 1)); noz += (open - noz) * (1 - Math.exp(-dt * 2.6)); api.noz = noz; for (const o of nozz) if (o.morphTargetInfluences) { o.morphTargetInfluences[0] = 1 - noz; o.morphTargetInfluences[1] = P.id === 'f22' ? clamp((c.air || 0) * (c.el || 0), -1, 1) : 0; } }
    for (const [k, v] of [['doorL', -70], ['doorR', 70], ['winL', -38], ['winR', 38]]) if (nodes[k]) { const w = (c.open || {})[k] || 0; ajar[k] = (ajar[k] || 0) + (w - (ajar[k] || 0)) * (1 - Math.exp(-dt * 4)); turn(k, v * ajar[k]); }
    if (nodes.prop) { const rps = (10 + c.thr * 35) * (c.run ?? 1); propA += rps * 6.283 * dt; nodes.prop.rotation.z = -propA; const d = nodes.disc; d.material.opacity = 0.5 * clamp((rps - 8) / 10, 0, 1); }
  }
  return Object.defineProperty(Object.assign(api, { pose, ready, uFlat, node: n => nodes[n] }), 'real', { get: () => !!N });
}

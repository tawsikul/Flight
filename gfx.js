// The camera and the light. Everything here is about how the picture is made:
// a physically based sky, sun shadows in three rings, haze that takes its colour
// from the sky, and a film-style finish (bloom, tone curve, colour grade).
import { WATER } from './water.js';
import * as THREE from 'https://cdnjs.cloudflare.com/ajax/libs/three.js/0.160.0/three.module.min.js';
import { allow } from './pics.js';
import { SIZE, N, heights } from './world.js';
import { nearParts } from './cells.js';

// values every material can read
export const U = {
  uSunDir: { value: new THREE.Vector3(0.4, 0.7, 0.3).normalize() }, uSunCol: { value: new THREE.Color(1, 1, 1) },
  uSkyTex: { value: null }, uHaze: { value: new THREE.Vector4(7e-5, 1500, 0, 0) },      // haze: thickness at sea level, how fast it thins with height
  uAmbUp: { value: new THREE.Color() }, uAmbDn: { value: new THREE.Color() },      // light from the whole sky, and bounced off the ground
  uFog: { value: new THREE.Vector4(0, 2400, 0, 0) }, uFogC: { value: new THREE.Color(0.5, 0.5, 0.5) },      // weather: how thick the murk is, how high it reaches, its colour
  uCurve: { value: 0 },         // how the ground falls away with distance on the round Earth (0 on the flat island)
  uFill: { value: 2 },          // how strongly open sky fills the shadows
  uSunH: { value: null },       // for every spot, how high you must be to see the sun over the mountains
  uCast: { value: new THREE.Vector2(0.01, 0) },      // the first shadow ring: 1 / its width, and how deep it is, in metres
  uQ: { value: 2 },             // how much close-up detail to work out: 0 low, 1 medium, 2 high
  uNight: { value: 0 },         // 0 by day, 1 when the stars are out
  uSunK: { value: 1 }, uTime: { value: 0 }, uCloudTex: { value: null }, uCloudP: { value: new THREE.Vector4(0, 0, 1 / 14000, 0) },  // drift x, drift z, size, strength
};
THREE.Material.prototype.onBeforeCompile = function (sh) { if (sh.uniforms) Object.assign(sh.uniforms, U); };
// add extra shader edits to one material
// pictures that only the island needs: over the real Earth they leave the graphics chip, and come back by themselves
export const ISLAND = new Set();
export const TOUCH = typeof matchMedia !== 'undefined' && matchMedia('(pointer:coarse)').matches;
// a picture drawn by hand is not needed any more once it lies on the chip: give its sheet back
export const lend = t => { t.onUpdate = () => { t.onUpdate = null; setTimeout(() => { const c = t.image; if (c && c.getContext) { t.source.data = { width: c.width, height: c.height }; c.width = c.height = 1; } }, 2500); }; return t; };
export function mod(mat, key, fn) { mat.onBeforeCompile = sh => { Object.assign(sh.uniforms, U); fn(sh); }; mat.customProgramCacheKey = () => key; return mat; }

export const SKY_GLSL = `
uniform sampler2D uSkyTex; uniform vec3 uSunDir;
vec3 skyAt(vec3 d){ float v=d.y>=0.?.5+.5*sqrt(d.y):.5-.5*sqrt(-d.y); return texture2D(uSkyTex,vec2(atan(d.z,d.x)*.15915494+.5,clamp(v,.004,.996))).rgb; }`;
export const FOG_GLSL = `uniform vec4 uFog;uniform vec3 uFogC;
// how much light gets through fog that thins out with height
float fogT(vec3 rel,float camY){ if(uFog.x<=0.)return 1.; float a=max(camY,0.)/uFog.y,k=rel.y/uFog.y; float s=abs(k)<.001?exp(-a):(exp(-min(a,60.))-exp(-clamp(a+k,-20.,60.)))/k; return exp(-uFog.x*length(rel)*max(s,0.)); }`;
const HAZE = FOG_GLSL + `
uniform vec4 uHaze;
vec3 haze(vec3 c,vec3 rel){
  float dist=length(rel); vec3 d=rel/max(dist,.001); float k=rel.y/uHaze.y;
  float tau=uHaze.x*dist*exp(-max(cameraPosition.y,0.)/uHaze.y)*(abs(k)<.001?1.:(1.-exp(-k))/k)+dist*3.5e-6;
  vec3 through=exp(-tau*vec3(.82,1.,1.22)); vec3 h=skyAt(normalize(vec3(d.x,max(d.y,0.)*.6+.015+uHaze.z,d.z)));
  c=c*through+h*(1.-through); float ft=fogT(rel,cameraPosition.y); return c*ft+uFogC*(1.-ft);
}`;
const C = THREE.ShaderChunk;
C.fog_pars_vertex = `#ifdef USE_FOG
 varying vec3 vRel;uniform float uCurve;
#endif`;
C.project_vertex = C.project_vertex.replace('gl_Position = projectionMatrix * mvPosition;', '#ifdef USE_FOG\n { vec3 cR=mvPosition.xyz*mat3(viewMatrix); mvPosition.xyz-=viewMatrix[1].xyz*(uCurve*dot(cR.xz,cR.xz)); }\n#endif\ngl_Position = projectionMatrix * mvPosition;');
C.fog_vertex = `#ifdef USE_FOG
 vRel=mvPosition.xyz*mat3(viewMatrix);
#endif`;
// sun behind clouds or behind a mountain
export const SHADE_GLSL = `uniform sampler2D uCloudTex; uniform highp sampler2D uSunH; uniform vec4 uCloudP;
 float cloudShade(vec3 wp){ vec2 p=wp.xz+uSunDir.xz/max(uSunDir.y,.15)*(1700.-wp.y),q=wp.xz/${SIZE.toFixed(1)}; float r=max(abs(q.x),abs(q.y))<.499?smoothstep(-9.,16.,wp.y-texture2D(uSunH,q+.5).r):1.;
  return r*(1.-uCloudP.w*smoothstep(.22,.62,texture2D(uCloudTex,(p+uCloudP.xy)*uCloudP.z).r)*step(wp.y,1700.)); }`;
C.fog_pars_fragment = `#ifdef USE_FOG
 varying vec3 vRel;` + SKY_GLSL + HAZE + '\n ' + SHADE_GLSL + `
#endif`;
C.fog_fragment = `#ifdef USE_FOG
 gl_FragColor.rgb=haze(gl_FragColor.rgb,vRel);
#endif`;
// Light in the shade: a real clear sky fills shadows to about a quarter of full sun, and only slightly blue
export const FILL = 'uniform float uFill;vec3 skyFill(vec3 c){float l=dot(c,vec3(.2126,.7152,.0722));return mix(vec3(l),c,.4)*vec3(1.03,1.,.98)*uFill;}\n';
{ const k = 'return PI * envMapColor.rgb * envMapIntensity;', a = C.envmap_physical_pars_fragment; if (!a.includes(k)) console.error('sky fill not placed'); C.envmap_physical_pars_fragment = a.replace('#ifdef USE_ENVMAP', '#ifdef USE_ENVMAP\n' + FILL).replace(k, 'return PI * skyFill(envMapColor.rgb) * envMapIntensity;'); }
// one sun, three shadow maps: sharp close to the plane, softer and wider further out
C.shadowmap_pars_fragment += `
#if defined( USE_SHADOWMAP ) && NUM_DIR_LIGHT_SHADOWS == 3
 uniform float uQ;
 float shTap(sampler2D m,vec3 c,float r,int n0){ int n=uQ>1.5?n0+4:uQ>.5?n0:n0-2; float a=6.2831*fract(52.9829189*fract(dot(gl_FragCoord.xy,vec2(.06711056,.00583715)))),s=0.;
  // most of the picture is fully lit or fully shaded: five spread-out looks settle that, and only soft edges get them all
  for(int i=n-1;i>=0;i--){ float t=sqrt((float(i)+.5)/float(n)),b=a+float(i)*2.39996; s+=step(c.z,unpackRGBAToDepth(texture2D(m,c.xy+vec2(cos(b),sin(b))*t*r))); if(i==n-5&&(s<.5||s>4.5))return s*.2; } return s/float(n); }
 float shEdge(vec3 c){ return max(max(abs(c.x-.5),abs(c.y-.5))*2.,step(1.,c.z)*2.); }
 float wide(float ea,float s0,vec3 a){ float s1=1.,s2=1.;
  vec3 b=vDirectionalShadowCoord[1].xyz; b.z+=directionalLightShadows[1].shadowBias; float eb=shEdge(b);
  if(eb<1.){ s1=shTap(directionalShadowMap[1],b,1.6/directionalLightShadows[1].shadowMapSize.x,5); if(eb<.8) return mix(s0,s1,smoothstep(.85,1.,ea)); }
  vec3 c=vDirectionalShadowCoord[2].xyz; c.z+=directionalLightShadows[2].shadowBias; float ec=shEdge(c);
  if(ec<1.) s2=mix(shTap(directionalShadowMap[2],c,1.4/directionalLightShadows[2].shadowMapSize.x,4),1.,smoothstep(.8,1.,ec));
  return mix(s0,mix(s1,s2,smoothstep(.8,1.,eb)),smoothstep(.85,1.,ea)); }
 uniform vec2 uCast;
 // the plane's own shadow far below it: the plane is only in the first ring, so its shadow moves with every picture. The further down, the softer the edge, as with the real sun
 float under(vec3 a){ float d=(a.z-.5)*uCast.y*.0047,r=min(.24,max(1.9/directionalLightShadows[0].shadowMapSize.x,d*uCast.x)),an=6.2831*fract(52.9829189*fract(dot(gl_FragCoord.xy,vec2(.06711056,.00583715)))),s=0.;
  for(int i=0;i<16;i++){ float t=sqrt((float(i)+.5)/16.),b=an+float(i)*2.39996; s+=step(.9995,unpackRGBAToDepth(texture2D(directionalShadowMap[0],a.xy+vec2(cos(b),sin(b))*t*r))); if(i==4&&s>4.5&&r<.02)return 1.; } return s/16.; }
 // look in the sharpest ring first, and only read the next one where they blend
 float sunShade(){ vec3 a=vDirectionalShadowCoord[0].xyz; if(a.z>=1.&&max(abs(a.x-.5),abs(a.y-.5))<.5&&uCast.y>0.) return min(under(a),wide(2.,1.,a)); a.z+=directionalLightShadows[0].shadowBias; float ea=shEdge(a),s0=1.;
  if(ea<1.){ s0=shTap(directionalShadowMap[0],a,1.9/directionalLightShadows[0].shadowMapSize.x,8); if(ea<.85) return s0; }
  return wide(ea,s0,a); }
#endif`;
{
  const s = C.lights_fragment_begin, i = s.indexOf('#if ( NUM_DIR_LIGHTS > 0 )'), a = s.indexOf('#pragma unroll_loop_start', i), e = s.indexOf('#pragma unroll_loop_end', a);
  C.lights_fragment_begin = s.slice(0, a) + `
	directionalLight = directionalLights[ 0 ]; getDirectionalLightInfo( directionalLight, directLight );
	#if defined( USE_SHADOWMAP ) && NUM_DIR_LIGHT_SHADOWS == 3
	 directLight.color *= receiveShadow ? sunShade() : 1.0;
	#elif defined( USE_SHADOWMAP ) && NUM_DIR_LIGHT_SHADOWS == 1
	 directLight.color *= receiveShadow ? getShadow( directionalShadowMap[ 0 ], directionalLightShadows[ 0 ].shadowMapSize, directionalLightShadows[ 0 ].shadowBias, 1.4, vDirectionalShadowCoord[ 0 ] ) : 1.0;
	#endif
	#ifdef USE_FOG
	 directLight.color *= cloudShade(cameraPosition+vRel);
	#endif
	RE_Direct( directLight, geometryPosition, geometryNormal, geometryViewDir, geometryClearcoatNormal, material, reflectedLight );
` + s.slice(e + '#pragma unroll_loop_end'.length);
}

// ---------- sky ----------
const RE = 6371e3, RA = 6471e3, BR = [5.8e-6, 13.5e-6, 33.1e-6], BO = [0.65e-6, 1.88e-6, 0.085e-6];
const hit = (o, d, r) => { const b = o[0] * d[0] + o[1] * d[1] + o[2] * d[2], c = o[0] ** 2 + o[1] ** 2 + o[2] ** 2 - r * r, q = b * b - c; return q < 0 ? -1 : -b + Math.sqrt(q); };
function depth(o, d, n) {                      // how much air, dust and ozone a ray passes through
  const L = hit(o, d, RA), s = L / n; let r = 0, m = 0, z = 0;
  for (let i = 0; i < n; i++) { const t = (i + 0.5) * s, h = Math.hypot(o[0] + d[0] * t, o[1] + d[1] * t, o[2] + d[2] * t) - RE; if (h < 0) return null; r += Math.exp(-h / 8000); m += Math.exp(-h / 1200); z += Math.max(0, 1 - Math.abs(h - 25000) / 15000); }
  return [r * s, m * s, z * s];
}
export function sunLight(dir, dust) { const t = depth([0, RE + 200, 0], dir, 24) || [1e7, 1e7, 1e7]; return BR.map((b, i) => Math.exp(-(b * t[0] + dust * 1.1 * t[1] + BO[i] * t[2]))); }
let skyAvg = [0, 0, 0], skyTop = [0, 0, 0]; const clearSky = new Map();
// grey: how much of the sky is one even layer of cloud, and the light that layer lets down
function skyTexture(dir, dust, grey, down, dim = 1) {
  skyAvg = [0, 0, 0]; skyTop = [0, 0, 0]; const key = [...dir, dust].map(v => v.toFixed(7)).join(); let raw = clearSky.get(key); const make = !raw; if (make) clearSky.set(key, raw = new Float32Array(192 * 64 * 3)); if (clearSky.size > 6) clearSky.delete(clearSky.keys().next().value);
  const W = 192, H = 128, out = new Uint16Array(W * H * 4), f16 = THREE.DataUtils.toHalfFloat, g = 0.78, o = [0, RE + 200, 0], SUN = 21;
  for (let j = 0; j < H / 2; j++) {
    const y = Math.max(((j + 0.5) / (H / 2)) ** 2, 0.0008), cy = Math.sqrt(1 - y * y);
    for (let i = 0; i < W; i++) {
      const a = ((i + 0.5) / W - 0.5) * 2 * Math.PI, d = [Math.cos(a) * cy, y, Math.sin(a) * cy], mu = d[0] * dir[0] + d[1] * dir[1] + d[2] * dir[2];
      const pr = 0.0596831 * (1 + mu * mu), pm = 0.1193662 * ((1 - g * g) * (1 + mu * mu)) / ((2 + g * g) * (1 + g * g - 2 * g * mu) ** 1.5);
      const L = hit(o, d, RA), n = 14, c = [0, 0, 0], at = (j * W + i) * 3; let r = 0, m = 0, z = 0, t0 = 0;
      if (!make) for (let x = 0; x < 3; x++) c[x] = raw[at + x];
      for (let k = 0; make && k < n; k++) {
        const t1 = L * ((k + 1) / n) ** 2, t = (t0 + t1) / 2, s = t1 - t0; t0 = t1;
        const p = [o[0] + d[0] * t, o[1] + d[1] * t, o[2] + d[2] * t], h = Math.hypot(...p) - RE, er = Math.exp(-h / 8000) * s, em = Math.exp(-h / 1200) * s; r += er; m += em; z += Math.max(0, 1 - Math.abs(h - 25000) / 15000) * s;
        const q = depth(p, dir, 5);
        for (let x = 0; x < 3; x++) {
          const view = Math.exp(-(BR[x] * r + dust * 1.1 * m + BO[x] * z)), sun = q ? Math.exp(-(BR[x] * q[0] + dust * 1.1 * q[1] + BO[x] * q[2])) : 0;
          c[x] += view * (sun * (BR[x] * er * pr + dust * em * pm) + (BR[x] * er + dust * em) * 0.0265 * Math.max(0.03, dir[1] + 0.12) * Math.exp(-(BR[x] * 9000)));   // light that bounced more than once
        }
      }
      if (make) for (let x = 0; x < 3; x++) raw[at + x] = c[x]; if (dim !== 1) { c[0] *= dim * 0.62; c[1] *= dim * 0.74; c[2] *= dim * 0.92; } if (grey > 0) for (let x = 0; x < 3; x++) c[x] = c[x] * (1 - grey) + down[x] * (0.62 + 0.55 * y) / SUN * grey;
      const wt = 2 * y * (2 * (j + 0.5) / (H / 2) / (H / 2)) / W; for (let x = 0; x < 3; x++) { skyAvg[x] += c[x] * SUN * wt; if (j > H / 2 - 4) skyTop[x] += c[x] * SUN / W / 3; }
      const put = (row, k) => { const q = (row * W + i) * 4; for (let x = 0; x < 3; x++) out[q + x] = f16(Math.min(60, c[x] * SUN * k)); out[q + 3] = f16(1); };
      put(H / 2 + j, 1); if (j < 6) for (let e = 0; e < H / 2; e++) if (j === 5) put(H / 2 - 1 - e, 1 - 0.4 * (e / (H / 2)) ** 1.5);
    }
  }
  const t = new THREE.DataTexture(out, W, H, THREE.RGBAFormat, THREE.HalfFloatType); t.wrapS = THREE.RepeatWrapping; t.magFilter = t.minFilter = THREE.LinearFilter; t.needsUpdate = true; return t;
}
export const TIMES = {                        // sun height and direction (degrees), dust, haze, exposure
  morning: { name: 'Morning', el: 24, az: 118, dust: 6e-6, haze: 3.3e-5, exp: 0.95, mist: 8e-4 }, noon: { name: 'Midday', el: 56, az: 160, dust: 4e-6, haze: 2.3e-5, exp: 0.8, mist: 1.2e-4 },
  sunset: { name: 'Sunset', el: 5.5, az: 262, dust: 8e-6, haze: 4e-5, exp: 1.7, fill: 1.5, mist: 6e-4 }, dusk: { name: 'Dusk', el: -1.5, az: 268, dust: 6e-6, haze: 3.8e-5, exp: 5.5, fill: 1.1, mist: 9e-4 },
  // at night the light comes from the moon: the same sums as for the sun, with a tiny part of the light
  night: { name: 'Night', el: 40, az: 148, dust: 3e-6, haze: 2.6e-5, exp: 7, fill: 1.5, mist: 0, moon: 1 },
};
// ---- live time: where the sun stands right now at a place on Earth (degrees), good to about half a degree ----
export function sunAt(ms, lat, lon) {
  const R = Math.PI / 180, n = ms / 864e5 - 10957.5, L = (280.46 + 0.9856474 * n) % 360, g = (357.528 + 0.9856003 * n) * R, l = (L + 1.915 * Math.sin(g) + 0.02 * Math.sin(2 * g)) * R, ob = 23.439 * R, dec = Math.asin(Math.sin(ob) * Math.sin(l)), ra = Math.atan2(Math.cos(ob) * Math.sin(l), Math.cos(l)), st = (280.46062 + 360.98564737 * n + lon) * R, H = st - ra, f = lat * R;
  const el = Math.asin(Math.sin(f) * Math.sin(dec) + Math.cos(f) * Math.cos(dec) * Math.cos(H)), az = Math.atan2(-Math.sin(H), Math.tan(dec) * Math.cos(f) - Math.sin(f) * Math.cos(H)); return { el: el / R, az: (az / R + 360) % 360 };
}
const STEPS = [[-7, 6e-6, 3.6e-5, 15, 1.1, 3e-4], [-4, 6e-6, 3.8e-5, 10, 1.1, 6e-4], [-1.5, 6e-6, 3.8e-5, 5.5, 1.1, 9e-4], [2, 7e-6, 4e-5, 2.7, 1.3, 7e-4], [5.5, 8e-6, 4e-5, 1.7, 1.5, 6e-4], [12, 7e-6, 3.7e-5, 1.2, 1.9, 7e-4], [24, 6e-6, 3.3e-5, 0.95, 2.1, 5e-4], [56, 4e-6, 2.3e-5, 0.8, 2.1, 1.2e-4]];
function daylight(el, az) {
  if (el < -7) return { ...TIMES.night, az: (az + 150) % 360 }; const e = Math.min(56, el); let i = 1; while (STEPS[i][0] < e) i++; const a = STEPS[i - 1], b = STEPS[i], k = Math.max(0, (e - a[0]) / (b[0] - a[0])), m = j => a[j] + (b[j] - a[j]) * k; return { el, az, dust: m(1), haze: m(2), exp: Math.exp(Math.log(a[3]) + (Math.log(b[3]) - Math.log(a[3])) * k), fill: m(4), mist: m(5) };
}

// ---------- the renderer ----------
const TRI = new THREE.BufferGeometry(); TRI.setAttribute('position', new THREE.BufferAttribute(new Float32Array([-1, -1, 0, 3, -1, 0, -1, 3, 0]), 3));
const V = 'varying vec2 vUv;void main(){vUv=position.xy*.5+.5;gl_Position=vec4(position.xy,0.,1.);}';
const pass = (frag, uniforms) => new THREE.ShaderMaterial({ vertexShader: V, fragmentShader: 'varying vec2 vUv;' + frag, uniforms, depthTest: false, depthWrite: false, fog: false });
// Low and Medium are kept light for phones. High is for tablets and computers: it starts at the screen's own sharpness and
// climbs as far as the device can go without dropping frames, so a strong PC gets more than a small one.
// sharp: picture dots per screen point. px: most dots in all. start: dots to begin with. min: how far the picture may shrink when the device is too slow
const DESK = typeof matchMedia !== 'undefined' && matchMedia('(pointer:fine)').matches && !matchMedia('(pointer:coarse)').matches;
export const LEVELS = {
  high: { name: 'High', q: 2, sharp: DESK ? 1.4 : 2, px: DESK ? 8.4e6 : 5.2e6, start: 3.0e6, min: 0.7, msaa: 4, sh: [2048, 2048, 2048], bloom: 6, trees: 1, reflect: 1, aniso: 8, vol: [3, 7, 6], ao: 1 },
  medium: { name: 'Medium', q: 1, sharp: 2, px: 3.4e6, start: 2.6e6, min: 0.7, msaa: 4, sh: [2048, 1024, 1024], bloom: 5, trees: 0.6, reflect: 1, aniso: 4, vol: [4, 5, 5] },
  low: { name: 'Low', q: 0, sharp: 1.3, px: 1.3e6, start: 1.3e6, min: 0.8, msaa: 2, sh: [1024, 1024, 512], bloom: 4, trees: 0.3, reflect: 0, aniso: 2 },
};
// light for land, trees and grass: sun plus soft sky light, without the costly reflections
export const SOFT = sh => {
  sh.fragmentShader = 'uniform vec3 uAmbUp,uAmbDn;\n' + FILL + sh.fragmentShader.replace('#include <lights_fragment_maps>', 'irradiance+=skyFill(mix(uAmbDn,uAmbUp,clamp((geometryNormal*mat3(viewMatrix)).y*.5+.5,0.,1.)));');
};
const clampN = x => (x < 0 ? 0 : x > 1 ? 1 : x);
export function createView(canvas, context) {
  const renderer = new THREE.WebGLRenderer({ canvas, context, antialias: false, powerPreference: 'high-performance', depth: false, stencil: false }); allow(renderer);
  renderer.outputColorSpace = THREE.LinearSRGBColorSpace; renderer.toneMapping = THREE.NoToneMapping; renderer.autoClear = false;
  renderer.shadowMap.enabled = true; renderer.shadowMap.type = THREE.PCFShadowMap; renderer.info.autoReset = false;
  const scene = new THREE.Scene(); scene.fog = new THREE.Fog(0xffffff, 1, 2);
  const blank = new THREE.DataTexture(new Uint8Array([0, 0, 0, 255]), 1, 1); blank.needsUpdate = true; U.uCloudTex.value = blank;

  // three suns, one for each shadow ring; only the first one gives light
  const suns = [0, 1, 2].map(i => { const l = new THREE.DirectionalLight(0xffffff, i ? 0.0001 : 3); l.castShadow = true; l.shadow.autoUpdate = false; l.shadow.normalBias = [0.035, 0.18, 0.9][i]; l.shadow.bias = [-0.0007, -0.0009, -0.0012][i]; scene.add(l, l.target); return l; });
  const dome = new THREE.Mesh(new THREE.SphereGeometry(1, 48, 32), new THREE.ShaderMaterial({ side: THREE.BackSide, depthWrite: false, fog: false, uniforms: { ...U },
    vertexShader: 'varying vec3 d;void main(){d=position;vec4 p=projectionMatrix*vec4(mat3(viewMatrix)*position*100.,1.);gl_Position=p.xyww;}',
    fragmentShader: SKY_GLSL + FOG_GLSL + `uniform vec3 uSunCol;uniform float uSunK,uNight,uTime;varying vec3 d;
      float hs(vec3 p){p=fract(p*vec3(.1031,.1030,.0973));p+=dot(p,p.yxz+33.33);return fract((p.x+p.y)*p.z);}
      // one star in a few of the many small boxes round the sky: most are faint, a few are bright
      float star(vec3 n,float N,float few){vec3 p=n*N,i=floor(p);float h=hs(i);if(h>few)return 0.;vec3 o=vec3(hs(i+7.),hs(i+13.),hs(i+23.))*.6+.2;float r=length(p-i-o),b=pow(hs(i+31.),6.)*3.2+.16;return b*smoothstep(.34,.0,r);}
      void main(){vec3 n=normalize(d);vec3 c=skyAt(n);float m=dot(n,uSunDir);
      if(uNight>.02&&n.y>0.){float mw=pow(max(0.,1.-abs(dot(n,normalize(vec3(.52,.42,-.74))))),7.);float e=smoothstep(.0,.30,n.y)*uNight;c+=vec3(.86,.93,1.1)*e*.15*(star(n,150.,.050)+star(n.zxy,95.,.02)*1.5+star(n.yzx,260.,.05+.16*mw)*.35)*(1.-smoothstep(.985,.9995,m))+vec3(.5,.6,.85)*e*mw*.0032;}
      c+=uSunCol*uSunK*(smoothstep(.99996-uNight*.00003,.99999-uNight*.00003,m)*mix(90.,34.*(.72+.5*hs(floor(n*900.))*.4),uNight)+pow(max(m,0.),1800.)*1.4+pow(max(m,0.),90.)*.05)*smoothstep(-.02,.01,n.y);float ft=n.y<-.0005?0.:fogT(n*min(9e5,uFog.y*8./max(n.y,.001)),cameraPosition.y);if(uFog.x<=0.)ft=1.;gl_FragColor=vec4(mix(uFogC,c,ft),1.);}` }));
  dome.frustumCulled = false; dome.renderOrder = 7;      // after the land and sea, so only the sky you can see is worked out
  scene.add(dome);

  // mountain shadows: walk away from the sun row by row, carrying the shadow line down as it goes
  const V1 = N + 1, sunHalf = new Uint16Array(V1 * V1), sunTex = new THREE.DataTexture(sunHalf, V1, V1, THREE.RedFormat, THREE.HalfFloatType); sunTex.magFilter = sunTex.minFilter = THREE.LinearFilter; U.uSunH.value = sunTex;
  function sunline(d) {
    const X = Math.abs(d[0]) > Math.abs(d[2]), a = X ? d[0] : d[2], b = X ? d[2] : d[0], sl = b / Math.abs(a || 1e-6), run = SIZE / N * Math.hypot(1, sl), drop = run * Math.max(d[1], 0.02) / Math.hypot(d[0], d[2]), at = X ? (r, c) => c * V1 + r : (r, c) => r * V1 + c, r0 = a > 0 ? V1 - 1 : 0, dr = a > 0 ? -1 : 1;
    let pv = new Float32Array(V1).fill(-500), nx = new Float32Array(V1);
    for (let k = 0, r = r0; k < V1; k++, r += dr) { for (let c = 0; c < V1; c++) { const q = Math.min(Math.max(c + sl, 0), V1 - 1.001), i = q | 0, f = q - i, s = k ? pv[i] * (1 - f) + pv[i + 1] * f - drop : -500, o = at(r, c); sunHalf[o] = THREE.DataUtils.toHalfFloat(Math.max(-500, s)); nx[c] = Math.max(s, heights[o]); } const t = pv; pv = nx; nx = t; }
    sunTex.needsUpdate = true;
  }
  const fogC = new THREE.Color(0.5, 0.5, 0.5), drop = { value: 0 }, blow = { value: new THREE.Vector4(1, 0, 0, 0) };
  const pm = new THREE.PMREMGenerator(renderer); let mist = 0, sunK = 1, wx = { cover: 0, light: 1, fog: 0 }, envRT = null, exposure = 1, level = LEVELS.high, time = 'morning';
  // all the light that would land on flat ground on a clear day, sun and sky together
  function clearDown(d, dust, s, low, M) { skyTexture(d, dust, 0, [0, 0, 0], M).dispose(); return s.map((v, i) => v * 5.2 * low * Math.max(0, d[1]) + skyAvg[i] * Math.PI); }
  const setSky = o => { wx = o; };
  let envDome = null, envScene = null; let sun0 = { el: 24, az: 118 }; const setSun = o => { sun0 = o; if (time === 'live') setTime('live'); };
  function setTime(id) {
    const T = id === 'live' ? daylight(sun0.el, sun0.az) : TIMES[id] || TIMES.morning, M = T.moon ? 0.013 : 1, e = T.el * Math.PI / 180, a = T.az * Math.PI / 180; time = TIMES[id] || id === 'live' ? id : 'morning'; U.uNight.value = T.moon ? 1 : clampN((-2 - T.el) / 6);
    const d = [Math.sin(a) * Math.cos(e), Math.sin(e), -Math.cos(a) * Math.cos(e)]; U.uSunDir.value.set(...d);
    const s = sunLight(d, T.dust).map((v, i) => (T.moon ? v * M * [0.8, 0.93, 1.12][i] : v)), low = Math.max(0, Math.min(1, (T.el + 1.5) / 4)); U.uSunCol.value.setRGB(...s);
    // under cloud there is no sun to cast shadows, only an even grey light from the whole sky
    const open = (1 - wx.cover) ** 1.6 * (wx.fog ? 0.5 : 1), DN = clearDown(d, T.dust, s, low, M).map((v, i) => v * wx.light * [0.97, 1, 1.05][i] / Math.PI); U.uSunK.value = open;
    suns[0].color.setRGB(...s); suns[0].intensity = Math.max(0.0001, 5.2 * low * open);
    if (U.uSkyTex.value) U.uSkyTex.value.dispose(); U.uSkyTex.value = skyTexture(d, T.dust, wx.cover, DN, M); U.uHaze.value.x = T.haze; U.uHaze.value.z = T.el < 2 ? 0.22 : T.el < 10 ? 0.03 : 0; exposure = T.exp * (wx.cover ? wx.light ** -0.5 : 1); U.uFill.value = wx.cover > 0.5 ? 1.25 : T.fill || 2.1; sunline(d); mist = wx.cover > 0.5 ? 0 : T.mist; sunK = 5.2 * low * open; fogC.setRGB(...DN.map(v => v * (wx.fog ? 1.0 : 0.95))); U.uFogC.value.copy(fogC);
    U.uAmbUp.value.setRGB(...skyAvg.map(v => v * Math.PI)); { const k = 5.2 * low * open * Math.max(0, d[1]) / 3.14, al = [0.13, 0.15, 0.085]; U.uAmbDn.value.setRGB(...al.map((v, i) => v * (skyTop[i] * 1.6 + s[i] * k) * Math.PI)); }
    // light from the whole sky and the ground, for reflections and shade
    // (made once and kept: a new one for every light would have to be built by the graphics chip again, a skipped frame each time)
    if (!envDome) { envScene = new THREE.Scene(); envDome = new THREE.Mesh(dome.geometry, new THREE.ShaderMaterial({ side: THREE.BackSide, fog: false, depthWrite: false, uniforms: { ...U, sunB: { value: 0 } }, vertexShader: 'varying vec3 d;void main(){d=position;gl_Position=projectionMatrix*modelViewMatrix*vec4(position*50.,1.);}',
      fragmentShader: SKY_GLSL + `uniform vec3 uSunCol;uniform float sunB;varying vec3 d;void main(){vec3 n=normalize(d);vec3 c=skyAt(vec3(n.x,abs(n.y),n.z));vec3 g=(skyAt(vec3(0.,1.,0.))*1.6+uSunCol*sunB)*vec3(.13,.15,.085);gl_FragColor=vec4(mix(g,c,smoothstep(-.12,.02,n.y)),1.);}` })); envScene.add(envDome);
      const keepBg = new THREE.Mesh(new THREE.BoxGeometry(), new THREE.MeshBasicMaterial({ side: THREE.BackSide, depthWrite: false, depthTest: false })); keepBg.position.y = -1000; keepBg.frustumCulled = false; envScene.add(keepBg); }      // out of sight: it only keeps the library's own background shader from being thrown away
    envDome.material.uniforms.sunB.value = 5.2 * low * open * Math.max(0, d[1]) / 3.14; const old = envRT; envRT = pm.fromScene(envScene, 0.01, 0.1, 100); scene.environment = envRT.texture; if (old) old.dispose();
    for (const l of suns) l.shadow.needsUpdate = true;
  }

  // ---- film finish ----
  const quad = new THREE.Mesh(TRI), qs = new THREE.Scene(), qc = new THREE.Camera(); quad.frustumCulled = false; qs.add(quad);
  const blit = (m, to) => { quad.material = m; renderer.setRenderTarget(to); renderer.render(qs, qc); };
  const down = pass(`uniform sampler2D t,tV;uniform vec2 px;uniform float first,ex,fog;uniform vec3 sc,ac;
    float th=1.;vec3 hz=vec3(0.);vec3 s(vec2 o){vec3 c=texture2D(t,vUv+o*px).rgb;if(first>.5){c=c*th+hz;c=min(c*ex,vec3(40.));float l=max(c.r,max(c.g,c.b));c*=smoothstep(.95,2.2,l);c/=1.+l*.12;}return c;}
    void main(){if(fog>.5){vec4 q=texture2D(tV,vUv);if(q.a>.31){hz=sc*q.r+ac*q.g;th=q.b;}}vec3 c=s(vec2(0.))*.125;c+=(s(vec2(-1.,-1.))+s(vec2(1.,-1.))+s(vec2(-1.,1.))+s(vec2(1.,1.)))*.125;c+=(s(vec2(-2.,0.))+s(vec2(2.,0.))+s(vec2(0.,-2.))+s(vec2(0.,2.)))*.0625;c+=(s(vec2(-2.,-2.))+s(vec2(2.,-2.))+s(vec2(-2.,2.))+s(vec2(2.,2.)))*.03125;gl_FragColor=vec4(c,1.);}`, { t: { value: null }, px: { value: new THREE.Vector2() }, first: { value: 0 }, ex: { value: 1 }, fog: { value: 0 }, tV: { value: null }, sc: { value: new THREE.Color() }, ac: { value: new THREE.Color() } });
  const up = pass(`uniform sampler2D t;uniform vec2 px;uniform float k;void main(){vec3 c=texture2D(t,vUv).rgb*4.;c+=(texture2D(t,vUv+px*vec2(1.,0.)).rgb+texture2D(t,vUv-px*vec2(1.,0.)).rgb+texture2D(t,vUv+px*vec2(0.,1.)).rgb+texture2D(t,vUv-px*vec2(0.,1.)).rgb)*2.;c+=texture2D(t,vUv+px).rgb+texture2D(t,vUv-px).rgb+texture2D(t,vUv+px*vec2(1.,-1.)).rgb+texture2D(t,vUv-px*vec2(1.,-1.)).rgb;gl_FragColor=vec4(c/16.*k,1.);}`, { t: { value: null }, px: { value: new THREE.Vector2() }, k: { value: 0.85 } });
  up.blending = THREE.AdditiveBlending; up.transparent = true;
  // hot air behind up to four engines, seen from the camera. A: nozzle and its radius. D: which way it blows, and how strongly. L: length, where it starts, speed
  const gee = { value: new THREE.Vector4() };      // what the pilot's body does to the picture: [colours fade, the view narrows, red, -]
  const v4 = () => [0, 1, 2, 3].map(() => new THREE.Vector4()), heat = { A: v4(), D: v4(), L: v4(), on: { value: 0 }, tv: { value: new THREE.Vector2(1, 1) } };
  const vSeat = { value: new THREE.Matrix4() }, vNF = { value: new THREE.Vector2(1, 1000) }, vRay = { value: new THREE.Matrix4() }, tD = { value: null }, FOG = { ao: { value: 0 }, tA: { value: null }, sa: { value: new THREE.Vector2(1, 1) }, tV: { value: null }, sz: { value: new THREE.Vector2(1, 1) }, sc: { value: new THREE.Color() }, ac: { value: new THREE.Color() } };
  const makeFilm = fog => pass(`${fog ? '\n#define AIR' : ''}
uniform sampler2D t,b;uniform float ex,bl,time,wh,asp,heatOn;uniform vec4 gee;uniform vec4 hA[4],hD[4],hL[4];uniform vec2 nf,tv;
    #ifdef AIR
    uniform mat4 seat;${WATER}
    uniform highp sampler2D tD,tA,tV;uniform mat4 ray;uniform float ao;uniform vec2 sa,sz;uniform vec3 sc,ac;
    float far(vec2 u){float z=texture2D(tD,u).r;if(z<.02)return .3;z=(z-.02)/.98;return z>.999999?6e4:nf.x*nf.y/(nf.y-z*(nf.y-nf.x));}
    // lay the light in the air and the soft dark corners over the picture, without crossing any edges
    vec3 air(vec3 col){float zz=far(vUv);vec3 v=(ray*vec4(vUv*2.-1.,1.,1.)).xyz;float D=min(zz*length(v/v.z),6e4);vec2 p=vUv*sz-.5,f=fract(p);ivec2 i=ivec2(floor(p)),m=ivec2(sz)-1;vec4 c=vec4(0.);
     for(int k=0;k<4;k++){ivec2 o=ivec2(k&1,k>>1);vec4 q=texelFetch(tV,clamp(i+o,ivec2(0),m),0);float w=(o.x==1?f.x:1.-f.x)*(o.y==1?f.y:1.-f.y)+.002;w*=1./(.02+abs(q.a-D)/D);c+=vec4(q.rgb,1.)*w;}c/=c.a;
     if(ao>0.&&zz<420.&&zz>.31){vec2 g=vUv*sa-.5,h=fract(g);ivec2 e=ivec2(floor(g)),n=ivec2(sa)-1;float s=0.,w=0.;for(int k=0;k<4;k++){ivec2 o=ivec2(k&1,k>>1);vec4 q=texelFetch(tA,clamp(e+o,ivec2(0),n),0);float x=((o.x==1?h.x:1.-h.x)*(o.y==1?h.y:1.-h.y)+.002)/(.02+abs(q.a-zz)/zz);s+=q.r*x;w+=x;}c.b*=mix(1.,s/w,ao);}
     return zz<.31?col:col*c.b+sc*c.r+ac*c.g;}
    #endif

    float n2(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);vec4 h=fract(sin(vec4(dot(i,vec2(12.99,78.23)),dot(i+vec2(1.,0.),vec2(12.99,78.23)),dot(i+vec2(0.,1.),vec2(12.99,78.23)),dot(i+1.,vec2(12.99,78.23))))*43758.5);return mix(mix(h.x,h.y,f.x),mix(h.z,h.w,f.x),f.y);}
    vec3 curve(vec3 v){v=mat3(.59719,.076,.0284,.35458,.90834,.13383,.04823,.01566,.83777)*v;vec3 a=v*(v+.0245786)-.000090537,b=v*(.983729*v+.432951)+.238081;return clamp(mat3(1.60475,-.10208,-.00327,-.53108,1.10813,-.07276,-.07367,-.00605,1.07602)*(a/b),0.,1.);}
    void main(){vec2 uv=vUv;float hz1=0.;
      #ifdef AIR
      // Hot air behind an engine, worked out in space: how close does this line of sight pass to the middle of the jet, and is that spot
      // in front of what you see there? A wing or tail between you and the jet stays sharp.
      if(heatOn>.5){vec3 rd=normalize(vec3((vUv*2.-1.)*tv,-1.));float zD=far(vUv),tD1=zD/-rd.z;vec2 sh=vec2(0.);float tN=0.;
       for(int i=0;i<4;i++){float k=hD[i].w;if(k<=0.)continue;vec3 A=hA[i].xyz,u=hD[i].xyz;float r0=hA[i].w,L=hL[i].x,b=dot(rd,u),dd=-dot(rd,A),ee=-dot(u,A),dn=max(1.-b*b,1e-4);
        float s=clamp((ee-b*dd)/dn,0.,L),t=clamp(dot(rd,A+u*s),0.,tD1);s=clamp(dot(u,rd*t-A),0.,L);vec3 q=rd*t-A;float r=length(q-u*s),R=r0*(1.+.13*s/r0);if(r>R||t<.3)continue;
        float m=k*smoothstep(R,R*.2,r)*smoothstep(hL[i].y,hL[i].y+r0*1.6,s)*pow(max(0.,1.-s/L),1.3);vec3 n=(q-u*time*hL[i].z)/r0*1.7;sh+=(vec2(n2(n.xy+n.z*.73),n2(n.yz*1.1+n.x*.61+7.3))-.5)*m*r0*.5/max(t,2.);tN=max(tN,t);}
       if(tN>0.){sh/=2.*tv;sh=clamp(sh,-.02,.02);vec2 to=uv+sh;if(far(to)>tN-.4){uv=to;hz1=1.;}}}
      #endif
      float bead=1.;
      #ifdef AIR
      if(drop>.01&&far(vUv)>.31){vec2 w,e;water(normalize(mat3(seat)*(ray*vec4(vUv*2.-1.,1.,1.)).xyz),time,w,e);if(dot(e,e)>1e-5){vec2 to=uv-w*vec2(1./asp,1.);if(far(to)>.31)uv=to;bead=clamp(1.-e.y*.42-dot(e,e)*.14+.45*smoothstep(.26,.05,length(e-vec2(-.26,.36))),.5,1.5);}}      // each drop shows the view upside down: dark on top, bright below, and one small glint
      #endif
      vec3 c=texture2D(t,uv).rgb*bead;if(hz1>0.){vec3 c0=texture2D(t,vUv).rgb;float hot=max(max(c0.r,c0.g),max(c.r,c.g))*ex;c=mix(c,c0,smoothstep(1.2,2.6,hot));}      // the air shimmers, the flame itself does not
      #ifdef AIR
      c=air(c);
      #endif
      c=c*ex+texture2D(b,uv).rgb*bl;
      vec2 e=vUv-.5;c*=1.-dot(e,e)*.34;
      c=curve(c*1.55);
      float l=dot(c,vec3(.2126,.7152,.0722));c=mix(vec3(l),c,1.12);                                  // a little richer
      c=mix(c*vec3(.975,.995,1.035),c*vec3(1.03,1.004,.965),smoothstep(.15,.75,l));                     // cool shade, warm light
      c=mix(c,c*c*(3.-2.*c),.12);
      c=mix(12.92*c,1.055*pow(max(c,vec3(.0031308)),vec3(1./2.4))-.055,step(.0031308,c));
      // Heavy: blood leaves the eyes. First the colours go, then the edges, last a small round window is left. Pushed the other way, blood fills them and all goes red
      if(gee.x+gee.y+gee.z>.002){float lg=dot(c,vec3(.30,.59,.11)),re=length((vUv-.5)*vec2(min(asp,1.9),1.))*1.55+(n2(vUv*5.+time*.35)-.5)*.10*gee.y;c=mix(c,vec3(lg)*mix(1.,.86,gee.x),gee.x*.94);
        float in0=mix(1.75,.30,gee.y),in1=in0+mix(.70,.42,gee.y);c*=1.-smoothstep(in0,in1,re)*min(1.,gee.y*1.6)*.985;c=mix(c,vec3(lg*1.05+.10,lg*.20+.012,lg*.13+.008),gee.z*(.45+.45*min(1.,re)));}
      c+=(fract(52.9829189*fract(dot(gl_FragCoord.xy,vec2(.06711056,.00583715))))-.5)/255.;gl_FragColor=vec4(c,1.);}`,
    { gee, t: { value: null }, b: { value: null }, ex: { value: 1 }, bl: { value: 0.09 }, time: U.uTime, wh: { value: 1 }, asp: { value: 1 }, hA: { value: heat.A }, hD: { value: heat.D }, hL: { value: heat.L }, heatOn: heat.on, tv: heat.tv, tD, nf: vNF, ray: vRay, seat: vSeat, drop, blow, ...FOG }), film0 = makeFilm(false), film1 = makeFilm(true);

  // find edges by brightness and blend along them (after Timothy Lottes' FXAA idea)
  const edge = pass(`uniform sampler2D t;uniform vec2 px;uniform float k;float L(vec3 c){return dot(c,vec3(.299,.587,.114));}
    void main(){vec3 m=texture2D(t,vUv).rgb;float a=L(texture2D(t,vUv+px*vec2(-.5,-.5)).rgb),b=L(texture2D(t,vUv+px*vec2(.5,-.5)).rgb),c=L(texture2D(t,vUv+px*vec2(-.5,.5)).rgb),d=L(texture2D(t,vUv+px*vec2(.5,.5)).rgb),l=L(m);
      float lo=min(l,min(min(a,b),min(c,d))),hi=max(l,max(max(a,b),max(c,d)));if(hi-lo<max(.03,hi*.09)){if(k>0.){vec3 s=texture2D(t,vUv+px*vec2(-1.,0.)).rgb+texture2D(t,vUv+px*vec2(1.,0.)).rgb+texture2D(t,vUv+px*vec2(0.,-1.)).rgb+texture2D(t,vUv+px*vec2(0.,1.)).rgb;m+=clamp((m-s*.25)*k,-.04,.04);}gl_FragColor=vec4(m,1.);return;}
      vec2 g=vec2((c+d)-(a+b),(a+c)-(b+d));float r=1./(min(abs(g.x),abs(g.y))+max((a+b+c+d)*.03,.008));g=clamp(g*r,-6.,6.)*px;
      vec3 A=.5*(texture2D(t,vUv+g*(1./3.-.5)).rgb+texture2D(t,vUv+g*(2./3.-.5)).rgb),B=A*.5+.25*(texture2D(t,vUv-g*.5).rgb+texture2D(t,vUv+g*.5).rgb);float e=L(B);gl_FragColor=vec4(e<lo||e>hi?A:B,1.);}`, { t: { value: null }, px: { value: new THREE.Vector2() }, k: { value: 0 } });
  const grow = pass(`uniform sampler2D t;uniform vec2 sz;uniform float k;
    void main(){vec2 p=vUv*sz,c=floor(p-.5)+.5,f=p-c,w0=f*(-.5+f*(1.-.5*f)),w1=1.+f*f*(-2.5+1.5*f),w2=f*(.5+f*(2.-1.5*f)),w3=f*f*(-.5+.5*f),w12=w1+w2,u0=(c-1.)/sz,u3=(c+2.)/sz,u12=(c+w2/w12)/sz;
      vec3 n=texture2D(t,vec2(u12.x,u0.y)).rgb,s=texture2D(t,vec2(u12.x,u3.y)).rgb,w=texture2D(t,vec2(u0.x,u12.y)).rgb,e=texture2D(t,vec2(u3.x,u12.y)).rgb,m=texture2D(t,u12).rgb;
      float a=w12.x*w0.y,b=w12.x*w3.y,g=w0.x*w12.y,h=w3.x*w12.y,q=w12.x*w12.y;vec3 r=(n*a+s*b+w*g+e*h+m*q)/(a+b+g+h+q);
      vec3 lo=min(m,min(min(n,s),min(w,e))),hi=max(m,max(max(n,s),max(w,e)));r+=(r-(n+s+w+e)*.25)*k;gl_FragColor=vec4(clamp(r,lo,hi),1.);}`, { t: { value: null }, sz: { value: new THREE.Vector2() }, k: { value: 0.35 } });

  // ---- light you can see in the air: sunbeams between clouds, peaks and trees, and mist in the low places ----
  // worked out on a small picture, smoothed, then laid over the big one without crossing any edges
  const NOISE = { value: null }, HGT = { value: null }, vCam = { value: new THREE.Matrix4() }, vEye = { value: new THREE.Vector3() };
  const LIN = 'uniform highp sampler2D tD;uniform vec2 nf;float lin(vec2 u){float z=texture2D(tD,u).r;if(z<.02)return .3;z=(z-.02)/.98;return z>.999999?6e4:nf.x*nf.y/(nf.y-z*(nf.y-nf.x));}';
  const beamT = { value: 0 }; const beams = (n1, n2) => pass(`
    #include <packing>
    uniform float jt;uniform highp sampler2D uHgtF;uniform sampler2D tS1,tS2,uDetail;uniform mat4 mS1,mS2,ray,cw;uniform vec3 eye;uniform vec4 uHaze;uniform vec3 uSunDir,sunS;uniform float mist,uTime,ex;uniform sampler2D tC;` + LIN + SHADE_GLSL + `
    float lit(vec3 p){vec3 c=(mS1*vec4(p,1.)).xyz;if(max(abs(c.x-.5),abs(c.y-.5))<.49&&c.z<1.)return step(c.z-.0015,unpackRGBAToDepth(texture2D(tS1,c.xy)));c=(mS2*vec4(p,1.)).xyz;if(max(abs(c.x-.5),abs(c.y-.5))<.49&&c.z<1.)return step(c.z-.002,unpackRGBAToDepth(texture2D(tS2,c.xy)));return 1.;}
    float hg(float m,float g){float q=1.+g*g-2.*g*m;return (1.-g*g)/(q*sqrt(q));}
    void main(){vec3 v=(ray*vec4(vUv*2.-1.,1.,1.)).xyz;v/=-v.z;vec3 rel=mat3(cw)*v*lin(vUv);float D=length(rel);vec3 d=rel/D;float mu=dot(d,uSunDir);
      ivec2 b=ivec2(mod(gl_FragCoord.xy,4.));int k=b.x+b.y*4;float j=(float(k==0?0:k==1?8:k==2?2:k==3?10:k==4?12:k==5?4:k==6?14:k==7?6:k==8?3:k==9?11:k==10?1:k==11?9:k==12?15:k==13?7:k==14?13:5)+.5)/16.;j=fract(j+jt);
      float s=0.,am=0.,T=1.,L=min(D,16000.),t0=0.;
      for(int i=0;i<${n1};i++){float u=(float(i)+1.)/${n1}.,t1=L*u*u,t=mix(t0,t1,j);vec3 p=eye+d*t;s+=exp(-max(p.y,0.)/uHaze.y)*(t1-t0)*exp(-uHaze.x*t)*cloudShade(p)*lit(p);t0=t1;}
      s*=uHaze.x*.62*(hg(mu,.74)*.8+.25);
      float a=eye.y>420.?(d.y<-.001?(eye.y-420.)/-d.y:1e9):0.,e=min(D,9000.);if(d.y>.001)e=min(e,max(0.,(420.-eye.y)/d.y));
      if(mist>0.&&e>a){t0=a;float ph=hg(mu,.62)*.8+.28,sm=0.;for(int i=0;i<${n2};i++){float u=(float(i)+1.)/${n2}.,t1=mix(a,e,pow(u,1.5)),t=mix(t0,t1,j);vec3 p=eye+d*t;float gh=max(0.,texture2D(uHgtF,p.xz/${SIZE.toFixed(1)}+.5).r),up=p.y-gh;
        float pt=texture2D(uDetail,p.xz/5300.+uTime*.0004).r*.6+texture2D(uDetail,p.zx/1250.-uTime*.0011).g*.4,rho=mist*exp(-max(up,0.)/26.)*smoothstep(420.,40.,gh)*smoothstep(.455,.56,pt)*step(-60.,up),q=1.-exp(-rho*(t1-t0));
        if(q>.0004){sm+=T*q*cloudShade(p)*lit(p);am+=T*q;T*=1.-q;}t0=t1;}s+=sm*ph;}
      // rays that stream past anything standing in front of the sun
      if(sunS.z>0.){vec2 st=(sunS.xy-vUv)*.92/16.,q=vUv+st*j;float g=0.,w=1.;for(int i=0;i<16;i++){float z=texture2D(tD,q).r;if(z>.999999){vec3 c=texture2D(tC,q).rgb*ex;g+=w*clamp(max(c.g,c.b)-.85,0.,2.5);}w*=.94;q+=st;}vec2 a=(vUv-sunS.xy)*vec2(1.5,1.);s+=g/16.*sunS.z*exp(-dot(a,a)*1.5)/ex*(texture2D(tD,vUv).r>.999999?.5:1.7);}
      gl_FragColor=vec4(s,am,T,min(D,6e4));}`, { jt: beamT, tC: { value: null }, sunS: { value: new THREE.Vector3() }, ex: { value: 1 }, tD, nf: vNF, ray: vRay, cw: vCam, eye: vEye, uHgtF: HGT, uDetail: NOISE, tS1: { value: null }, tS2: { value: null }, mS1: { value: suns[1].shadow.matrix }, mS2: { value: suns[2].shadow.matrix }, mist: { value: 0 }, uHaze: U.uHaze, uSunDir: U.uSunDir, uTime: U.uTime, uCloudTex: U.uCloudTex, uCloudP: U.uCloudP, uSunH: U.uSunH });
  const soft = pass(`uniform highp sampler2D t;uniform vec2 px;void main(){vec4 c=texture2D(t,vUv);vec3 s=vec3(0.);float w=0.;for(int i=-1;i<3;i++)for(int j=-1;j<3;j++){vec4 q=texture2D(t,vUv+vec2(float(i),float(j))*px);float k=step(abs(q.a-c.a),c.a*.12+3.)+.0001;s+=q.rgb*k;w+=k;}gl_FragColor=vec4(s/w,c.a);}`, { t: { value: null }, px: { value: new THREE.Vector2() } });
  // (nine looks between the dots, weighed 3 2 3: the four-dot pattern of the pass before comes out as exactly nothing)
  // the light in the air changes slowly, so each frame does part of the work and leans on the ones before, moved to where they belong now
  const keep = pass(LIN + `uniform highp sampler2D t,tP;uniform vec2 px;uniform mat4 ray,cw,was;uniform vec3 eye;uniform float k;void main(){vec4 c=texture2D(t,vUv);vec3 s=vec3(0.),lo=vec3(1e9),hi=vec3(-1e9);float w=0.;for(int i=-1;i<2;i++)for(int j=-1;j<2;j++){vec4 q=texture2D(t,vUv+vec2(float(i),float(j))*1.33333*px);float g=step(abs(q.a-c.a),c.a*.12+3.)*(i==0?2.:3.)*(j==0?2.:3.)+.0001;s+=q.rgb*g;w+=g;lo=min(lo,q.rgb);hi=max(hi,q.rgb);}s/=w;
    vec3 v=(ray*vec4(vUv*2.-1.,1.,1.)).xyz;vec3 d=normalize(mat3(cw)*(v/-v.z));vec4 h=was*vec4(eye+d*c.a,1.);vec2 u=h.xy/h.w*.5+.5;float a=k;if(h.w<=0.||max(abs(u.x-.5),abs(u.y-.5))>.5)a=1.;else{vec4 o=texture2D(tP,u);if(abs(o.a-h.w*0.-c.a)>c.a*.25+6.)a=1.;else{vec3 e=(hi-lo)*.6+.02;s=mix(clamp(o.rgb,lo-e,hi+e),s,a);}}gl_FragColor=vec4(s,c.a);}`, { tD, nf: vNF, t: { value: null }, tP: { value: null }, px: { value: new THREE.Vector2() }, ray: vRay, cw: vCam, eye: vEye, was: { value: new THREE.Matrix4() }, k: { value: 0.16 } });
  // soft dark where things meet: under wheels, between leaves, along walls (after McGuire's Alchemy method)
  const nook = pass(LIN + `uniform mat4 ray;uniform vec2 px;uniform float asp;vec3 P(vec2 u){vec2 ds=vec2(textureSize(tD,0));u=(floor(u*ds)+.5)/ds;float z=lin(u);vec3 v=(ray*vec4(u*2.-1.,1.,1.)).xyz;return v/-v.z*z;}
    void main(){vec3 c=P(vUv);float z=-c.z;if(z>420.||z<.31){gl_FragColor=vec4(1.,1.,1.,min(z,6e4));return;}vec2 X=vec2(px.x,0.),Y=vec2(0.,px.y);vec3 l=c-P(vUv-X),r=P(vUv+X)-c,d=c-P(vUv-Y),u=P(vUv+Y)-c;vec3 n=normalize(cross(abs(l.z)<abs(r.z)?l:r,abs(d.z)<abs(u.z)?d:u));
      float R=.9+z*.016,sr=min(R*(.5/ray[1][1])/z,.10),s=0.;ivec2 b=ivec2(mod(gl_FragCoord.xy,4.));float an=float((b.x*5+b.y*9+b.x*b.y*3)%16)*.3927;
      for(int i=0;i<10;i++){float t=(float(i)+.6)/10.,a=an+float(i)*2.39996;vec3 v=P(vUv+vec2(cos(a),sin(a)*asp)*sr*t)-c;float vv=dot(v,v);s+=max(0.,dot(v,n)-.012*R-.0012*z)/(vv+.06*R*R)*max(0.,1.-vv/(R*R*2.2));}
      float ao=max(0.,1.-s*R*.17);gl_FragColor=vec4(vec3(mix(ao,1.,smoothstep(220.,420.,z))),min(z,6e4));}`, { tD, nf: vNF, ray: vRay, px: { value: new THREE.Vector2() }, asp: { value: 1 } });
  let beam = null, vols = [], nooks = [], turn = 0, seen = false; const sp = new THREE.Vector3(), sg = new THREE.Vector3(), nowM = new THREE.Matrix4();
  function air(cam) {
    if (!beam || !suns[2].shadow.map || !HGT.value || !NOISE.value) return false; vRay.value.copy(cam.projectionMatrixInverse); vCam.value.copy(cam.matrixWorld); vNF.value.set(cam.near, cam.far); vEye.value.copy(cam.position); tD.value = rt.depthTexture;
    const u = beam.uniforms; u.tS1.value = suns[1].shadow.map.texture; u.tS2.value = suns[2].shadow.map.texture; sp.copy(U.uSunDir.value).multiplyScalar(1e4).add(cam.position).project(cam); { const f = sg.set(0, 0, -1).applyQuaternion(cam.quaternion).dot(U.uSunDir.value), o = Math.max(Math.abs(sp.x), Math.abs(sp.y)); u.sunS.value.set(sp.x / 2 + 0.5, sp.y / 2 + 0.5, f > 0.1 ? Math.max(0, Math.min(1, (1.9 - o) / 0.8)) * Math.min(1, sunK / 2) : 0); } u.tC.value = rt.texture; u.ex.value = exposure; u.mist.value = mist * (1 + U.uCloudP.value.w * 0.3);
    turn = (turn + 1) % 1024; beamT.value = turn * 0.618034 % 1; blit(beam, vols[0]);
    const K = keep.uniforms, old = vols[1 + (turn & 1)], to = vols[2 - (turn & 1)]; K.t.value = vols[0].texture; K.tP.value = old.texture; K.px.value.set(1 / vols[0].width, 1 / vols[0].height); K.k.value = seen ? 0.16 : 1; blit(keep, to); seen = true; K.was.value.multiplyMatrices(cam.projectionMatrix, cam.matrixWorldInverse);
    FOG.ao.value = 0; if (nooks.length) { nook.uniforms.px.value.set(1 / nooks[0].width, 1 / nooks[0].height); nook.uniforms.asp.value = W / H; blit(nook, nooks[0]); soft.uniforms.t.value = nooks[0].texture; soft.uniforms.px.value.set(1 / nooks[0].width, 1 / nooks[0].height); blit(soft, nooks[1]); FOG.tA.value = nooks[1].texture; FOG.sa.value.set(nooks[1].width, nooks[1].height); FOG.ao.value = 0.72; }
    FOG.tV.value = to.texture; FOG.sz.value.set(to.width, to.height); FOG.sc.value.copy(U.uSunCol.value).multiplyScalar(sunK / 12.57); FOG.ac.value.copy(U.uAmbUp.value).multiplyScalar(0.3183); const d = down.uniforms; d.tV.value = to.texture; d.sc.value.copy(FOG.sc.value); d.ac.value.copy(FOG.ac.value); return true;
  }

  let rt = null, ldr = [], mips = [], W = 1, H = 1, scale = 1;
  const type = THREE.HalfFloatType;
  const most = () => Math.min(Math.max(Math.min(devicePixelRatio || 1, 2), level.q > 1 && DESK ? level.sharp : 0), Math.max(level.sharp, level.q > 1 ? Math.min(devicePixelRatio || 1, 2) : 0), Math.sqrt(level.px / (innerWidth * innerHeight)));       // the sharpest this level ever gets
  const first = () => Math.min(1, Math.min(devicePixelRatio || 1, 2) / most(), Math.sqrt(level.start / (innerWidth * innerHeight)) / most());
  let shape = [0, 0, 0];
  function size() {
    const w = innerWidth, h = innerHeight, full = Math.min(devicePixelRatio || 1, 2), r = most() * scale;
    if (full !== shape[0] || w !== shape[1] || h !== shape[2]) { shape = [full, w, h]; renderer.setPixelRatio(full); renderer.setSize(w, h, false); }      // only when it really changed: setting the size empties the canvas
    W = Math.max(2, Math.round(w * r)); H = Math.max(2, Math.round(h * r));
    if (rt) rt.dispose(); for (const m of [...mips, ...ldr, ...vols, ...nooks]) m.dispose();
    rt = new THREE.WebGLRenderTarget(W, H, { type, samples: W * H > (DESK ? 6e6 : 3.1e6) ? 2 : cfg.msaa, depthBuffer: true, stencilBuffer: false, generateMipmaps: false, minFilter: THREE.LinearFilter });
    vols = []; nooks = []; if (cfg.ao && cfg.vol) nooks = [0, 1].map(() => new THREE.WebGLRenderTarget(W >> 1, H >> 1, { type, depthBuffer: false, generateMipmaps: false, minFilter: THREE.NearestFilter, magFilter: THREE.NearestFilter }));
    if (cfg.vol) { const dt = new THREE.DepthTexture(W, H); dt.type = THREE.UnsignedIntType; dt.minFilter = dt.magFilter = THREE.NearestFilter; rt.depthTexture = dt; const k = cfg.vol[0]; vols = [0, 1, 2].map(i => new THREE.WebGLRenderTarget(Math.ceil(W / k), Math.ceil(H / k), { type, depthBuffer: false, generateMipmaps: false, minFilter: THREE.LinearFilter, magFilter: THREE.LinearFilter })); seen = false; }
    ldr = [0, 1].map(() => new THREE.WebGLRenderTarget(W, H, { depthBuffer: false, generateMipmaps: false }));
    mips = []; let a = W, b = H; for (let i = 0; i < level.bloom; i++) { a = Math.max(2, a >> 1); b = Math.max(2, b >> 1); mips.push(new THREE.WebGLRenderTarget(a, b, { type, depthBuffer: false, generateMipmaps: false })); }
  }
  // What a slow device gives up, the least visible things first. Each one is tried on the device itself and only kept if it really makes it faster.
  const GIVE = [{ rest: 2 }, { k: 0.9 }, { ao: 0 }, { vol: [4, 4, 4] }, { sh: [2048, 1024, 1024] }, { msaa: 2 }, { k: 0.8 }, { vol: null }, { sh: [1024, 1024, 512] }, { k: 0.66 }];
  let cfg = LEVELS.high, given = [], rest = 1;
  function apply() { cfg = Object.assign({ k: 1, rest: 1 }, level, ...given.map(i => GIVE[i])); rest = cfg.rest; suns.forEach((l, i) => { if (l.shadow.mapSize.x === cfg.sh[i] && l.shadow.map) return; l.shadow.mapSize.setScalar(cfg.sh[i]); if (l.shadow.map) { l.shadow.map.dispose(); l.shadow.map = null; } l.shadow.needsUpdate = true; for (const v of last) v.x = 1e9; }); if (beam) beam.dispose(); beam = cfg.vol ? beams(cfg.vol[1], cfg.vol[2]) : null; U.uQ.value = level.q; scale = first() * cfg.k; size(); }
  function setLevel(id, had) { level = LEVELS[id] || LEVELS.high; given = Array.isArray(had) ? had.filter(i => Number.isInteger(i) && GIVE[i]) : []; fresh(); apply(); }

  // place the shadow rings: around the plane, around the camera, and far around it
  const tmp = new THREE.Vector3(), lx = new THREE.Vector3(), ly = new THREE.Vector3(), radii = [30, 320, 2600]; let tick = 0; const slide = new THREE.Matrix4(), base0 = new THREE.Matrix4(), last = [0, 1, 2].map(() => new THREE.Vector3(1e9, 0, 0));
  function shadows(focus, focusR, cam, often) {
    const jump = camWas.distanceToSquared(cam) > 3600; camWas.copy(cam);      // another camera: the shadows far away have to follow at once
    tick++; radii[0] = focusR; U.uCast.value.set(0.5 / focusR, 260); const D = U.uSunDir.value; lx.set(D.z, 0, -D.x).normalize(); ly.crossVectors(D, lx);
    suns.forEach((l, i) => {
      const R = radii[i], c = i ? cam : focus; if (i) { cam.getWorldDirection; }
      tmp.copy(i ? cam : focus); if (i) tmp.addScaledVector(ahead, R * 0.55);
      if (!i && rest > 1 && tick % rest && l.shadow.map && last[0].distanceTo(focus) < 40) { slide.makeTranslation(last[0].x - focus.x, last[0].y - focus.y, last[0].z - focus.z); l.shadow.matrix.copy(base0).multiply(slide); return; }
      if (!jump && i === 1 && tick % (often ? 2 : 4) && last[1].distanceTo(tmp) < 24) return; if (!jump && i === 2 && tick % 12 !== 7 && last[2].distanceTo(tmp) < 500) return;      // never both in one frame
      last[i].copy(tmp);
      // move in whole shadow pixels, so edges do not crawl
      const px = 2 * R / l.shadow.mapSize.x, x = tmp.dot(lx), y = tmp.dot(ly); tmp.addScaledVector(lx, Math.round(x / px) * px - x).addScaledVector(ly, Math.round(y / px) * px - y);
      const far = [260, 1800, 6500][i]; l.target.position.copy(tmp); l.position.copy(tmp).addScaledVector(D, far * 0.5); l.target.updateMatrixWorld(); l.updateMatrixWorld();
      const s = l.shadow.camera; if (s.right !== R || s.far !== far) { s.left = s.bottom = -R; s.right = s.top = R; s.near = 1; s.far = far; s.updateProjectionMatrix(); } l.shadow.needsUpdate = true;
    });
  }
  const ahead = new THREE.Vector3(), camWas = new THREE.Vector3(1e9, 0, 0);
  // Tablets and phones draw into small fast tiles, and every time the target changes in mid-picture the whole thing is copied out
  // to slow memory and back. So: shadow maps first, then cockpit and world without a break, and one copy at the end.
  const pre = new THREE.Scene(), pin = new THREE.Mesh(TRI, new THREE.MeshBasicMaterial({ colorWrite: false, depthTest: false, depthWrite: false })), dot = new THREE.WebGLRenderTarget(1, 1, { depthBuffer: false }); let jobs = []; pin.frustumCulled = false; pin.onBeforeRender = () => { for (const [l, s, c, hide] of jobs) { const v = hide && hide.visible; if (v) hide.visible = false; renderer.shadowMap.render(l, s, c); if (v) hide.visible = true; } }; pre.add(pin);
  let skip = 0; const last_ = () => { const m = new THREE.Mesh(new THREE.BufferGeometry().setAttribute('position', new THREE.BufferAttribute(new Float32Array(9), 3)), new THREE.MeshBasicMaterial({ transparent: true, colorWrite: false, depthWrite: false, fog: false })); m.frustumCulled = false; m.renderOrder = 1e9; m.layers.enable(2); m.onAfterRender = () => { if (skip) rt.samples = 0; }; return m; };
  const part = (s, c, more) => { const n = rt.samples; skip = more ? 1 : 0; renderer.render(s, c); skip = 0; rt.samples = n; };      // more: the picture goes on, so do not copy it out yet
  scene.add(last_()); let seat = null, seatSuns = [], seatN = 0;
  function sortSeat(o) { seatSuns = []; seat = o; o.scene.traverse(q => { if (q.isLight) { q.layers.enable(2); if (q.castShadow) seatSuns.push(q); } else if (q.isMesh && q.material.transparent) q.layers.set(2); }); o.scene.add(last_()); }
  const off = {};      // the speed test leaves things out through here
  const sunA = suns.slice(0, 1), sunB = suns.slice(1);
  // The three shadow maps are drawn one after the other and each wipes its depth first: one sheet of depth is enough for all of them
  let depths = ''; const ownDepth = /[?&]ownd\b/.test(location.search); function oneDepth() {
    const L = suns.map(l => l.shadow.map).filter(Boolean), id = L.map(m => m.texture.id + '/' + m.width).join(); if (id === depths) return; const P = renderer.properties, gl = renderer.getContext(); if (L.some(m => !P.get(m).__webglFramebuffer)) return; depths = id;
    for (const m of L) { const a = L.find(q => q.width === m.width && q.height === m.height); if (a === m) continue; const p = P.get(m), q = P.get(a); if (!p.__webglDepthbuffer || !q.__webglDepthbuffer || p.__webglDepthbuffer === q.__webglDepthbuffer) continue; renderer.state.bindFramebuffer(gl.FRAMEBUFFER, p.__webglFramebuffer); gl.framebufferRenderbuffer(gl.FRAMEBUFFER, gl.DEPTH_ATTACHMENT, gl.RENDERBUFFER, q.__webglDepthbuffer); gl.deleteRenderbuffer(p.__webglDepthbuffer); p.__webglDepthbuffer = q.__webglDepthbuffer; }
    renderer.state.bindFramebuffer(gl.FRAMEBUFFER, null); renderer.setRenderTarget(null);
  }
  // own: my own plane. It is left out of the wide rings, because those are not drawn anew for every picture. often: something near is moving
  function render(cam, over, focus, focusR, own = null, often = false) {
    const gl = renderer.getContext(); renderer.info.reset(); ahead.set(0, 0, -1).applyQuaternion(cam.quaternion); ahead.y = 0; ahead.normalize();
    if (!off.shadows) shadows(focus, focusR, cam.position, often); if (over && (over !== seat || seatN++ % 120 === 0)) { if (over !== seat) sortSeat(over); else over.scene.traverse(q => { if (q.isMesh && q.material.transparent && q.renderOrder < 1e9) q.layers.set(2); }); }
    scene.updateMatrixWorld(); scene.matrixWorldAutoUpdate = false; nearParts(cam); jobs = [[sunA, scene, cam], [sunB, scene, cam, own]]; if (over) { over.scene.updateMatrixWorld(); jobs.push([seatSuns, over.scene, over.camera]); } gl.tag = 'Shadows'; renderer.setRenderTarget(dot); const newRing = suns[0].shadow.needsUpdate; renderer.render(pre, qc); if (!ownDepth) oneDepth(); if (newRing) base0.copy(suns[0].shadow.matrix);
    gl.tag = 'The scene'; renderer.setRenderTarget(rt); renderer.setClearColor(0, 1); renderer.clear();
    if (over) { gl.depthRange(0, 0.019); part(over.scene, over.camera, true); }      // the cockpit first, so nothing is worked out behind it
    gl.depthRange(0.02, 1); part(scene, cam, !!over);
    if (over) { gl.depthRange(0, 0.019); over.camera.layers.set(2); part(over.scene, over.camera, false); over.camera.layers.set(0); }
    gl.depthRange(0, 1); scene.matrixWorldAutoUpdate = true;
    { const f = renderer.properties.get(rt).__webglMultisampledFramebuffer; if (f) { renderer.state.bindFramebuffer(gl.READ_FRAMEBUFFER, f); gl.invalidateFramebuffer(gl.READ_FRAMEBUFFER, [gl.COLOR_ATTACHMENT0, gl.DEPTH_ATTACHMENT]); renderer.state.bindFramebuffer(gl.READ_FRAMEBUFFER, null); } }      // the rough copy is done with
    gl.tag = 'Haze, beams and glow'; if (over) vSeat.value.copy(over.camera.matrixWorld); const fog = !off.air && air(cam), film = fog ? film1 : film0; down.uniforms.fog.value = 0;
    down.uniforms.ex.value = exposure; film.uniforms.ex.value = exposure; film.uniforms.asp.value = W / H;
    let src = rt; mips.forEach((m, i) => { down.uniforms.t.value = src.texture; down.uniforms.first.value = i ? 0 : 1; down.uniforms.fog.value = !i && fog ? 1 : 0; down.uniforms.px.value.set(1 / src.width, 1 / src.height); blit(down, m); src = m; });
    for (let i = mips.length - 1; i > 0; i--) { up.uniforms.t.value = mips[i].texture; up.uniforms.px.value.set(1 / mips[i].width, 1 / mips[i].height); blit(up, mips[i - 1]); }
    gl.tag = 'Colour and sharpness'; film.uniforms.t.value = rt.texture; film.uniforms.b.value = mips[0].texture; blit(film, ldr[0]);
    edge.uniforms.t.value = ldr[0].texture; edge.uniforms.px.value.set(1 / W, 1 / H); { const same = W >= Math.round(innerWidth * Math.min(devicePixelRatio || 1, 2)) - 1; edge.uniforms.k.value = same ? 0.6 : 0; blit(edge, same ? null : ldr[1]); if (same) { if (gl.isGPU) gl.flush(); return; } }      // already full size: sharpen in the same go and skip a pass
    grow.uniforms.t.value = ldr[1].texture; grow.uniforms.sz.value.set(W, H); blit(grow, null); if (gl.isGPU) gl.flush();
  }
  // The speed watcher. If frames come slowly it gives something up from the list above, looks whether that helped, and takes it back if not.
  // When there is time to spare it tries to bring things back. What a device needs is remembered for next time.
  let every = 1, list = [], sum = 0, warm = 2, test = null, climb = null, tried = new Set(), good = 0, calm = 0, top = 1, frame = 1 / 60, screen = 1 / 60, onTune = null;
  const setScale = v => { scale = v; size(); }, fresh = () => { warm = 2; list = []; sum = 0; test = climb = null; tried = new Set(); good = calm = 0; top = 1; }, keep_ = () => { if (onTune) onTune([...given]); };
  function pace(dt) {
    if (dt > 0.4) { list = []; sum = 0; return; } list.push(dt); sum += dt; if (sum < 1.3 || list.length < 9) return;
    const mean = sum / list.length; list.sort((a, b) => a - b); const mid = list[list.length >> 1], f = frame = Math.max(mid, mean), quick = list[list.length * 0.2 | 0], slow = list[list.length * 0.85 | 0]; list = []; sum = 0;
    if (quick < screen * 0.93) screen = Math.max(1 / 144, quick);
    if (warm > 0) { warm--; return; }
    if (test) { const t = test; test = null; if (f > t.f * 0.95) { given = given.filter(i => i !== t.i); tried.add(t.i); apply(); warm = 1; } else keep_(); return; }
    if (climb) { const t = climb; climb = null; if (t.i !== undefined) { if (f > t.f * 1.07) { given.push(t.i); apply(); warm = 1; calm = -40; } else keep_(); return; } if (f > t.f * 1.1) { setScale(t.scale); top = t.scale; return; } }
    // a device that saves its battery shows exactly 30 frames a second: that is a lock, not a lack of speed. With the new engine a picture that comes a little too late also makes it exactly 30: then the chip is seen to be busy
    const lock = slow / quick < 1.08 && Math.abs(f - 1 / 30) < 0.0014 && !(context && context.gms > 13), goal = level.q > 1 && every < 2 ? Math.min(screen, 1 / 60) : 1 / 60;
    // A screen that shows 120 pictures a second needs every one of them in time, or the movement stutters. A device that cannot do that draws an even 60 instead, and stays cooler
    if (every < 2 && screen < 1 / 100 && f > 1 / 106) { every = 2; good = calm = 0; warm = 1; return; }
    if (f > (goal < 1 / 70 ? goal * 1.3 : 1 / 54) && !lock) { good = calm = 0; const i = GIVE.findIndex((g, k) => !tried.has(k) && !given.includes(k) && !(g.ao === 0 && !cfg.ao) && !(g.vol && !cfg.vol) && !(g.msaa && cfg.msaa <= g.msaa) && !(goal < 1 / 70 && f < 1 / 55 && k > 6)); if (i >= 0) { test = { i, f }; given.push(i); apply(); warm = Math.max(warm, 1); } return; }
    if (f < goal * 1.08 && !given.length && scale < top - 0.01) { if (++good > 3) { good = 0; climb = { f, scale }; setScale(Math.min(top, scale + 0.06)); } return; } good = 0;
    if (given.length && (f < goal * 1.08 || lock) && ++calm > 14) { calm = 0; const i = given[given.length - 1]; climb = { i, f }; given = given.slice(0, -1); apply(); warm = 1; }
  }
  return { get every() { return every; }, get tick() { return tick; }, renderer, scene, suns, NOISE, HGT, setTime, setSun, sunAt, setLevel, size, render, pace, heat, gee, get level() { return level; }, get time() { return time; }, get exposure() { return exposure; }, get scale() { return scale; }, get info() { return { w: W, h: H, fps: Math.round(1 / frame) }; }, setScale, fresh, off, LEVELS, get given() { return given; }, get rest() { return rest; }, set onTune(f) { onTune = f; }, setSky, fogC, drop, blow, get wetFilm() { return vols.length > 0; } };
}

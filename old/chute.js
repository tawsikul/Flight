// The brake parachute of the F-16: a small pilot chute pulls the main one out of its box under the fin, it streams, snaps open,
// flutters, and is dropped at walking pace. The pull itself is worked out in phys.js; this file only draws it.
import * as THREE from 'https://cdnjs.cloudflare.com/ajax/libs/three.js/0.160.0/three.module.min.js';
import { mod } from './gfx.js';
import { G } from './terrain.js';

const GORES = 24, ROWS = 12, clamp = (x, a, b) => (x < a ? a : x > b ? b : x);
function canopy() {                                 // u: round the rim, v: 0 at the top, 1 at the rim
  const pos = [], uv = [], ix = [], NU = GORES * 4; for (let j = 0; j <= ROWS; j++) for (let i = 0; i <= NU; i++) { pos.push(0, 0, 0); uv.push(i / NU, j / ROWS); }
  for (let j = 0; j < ROWS; j++) for (let i = 0; i < NU; i++) { const a = j * (NU + 1) + i, b = a + NU + 1; ix.push(a, b, a + 1, a + 1, b, b + 1); }
  const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3)); g.setAttribute('uv', new THREE.Float32BufferAttribute(uv, 2)); g.setAttribute('normal', new THREE.Float32BufferAttribute(pos, 3)); g.setIndex(ix); return g;
}
function cords() {                                  // from the point where they meet (v = 0) to the rim (v = 1)
  const uv = []; for (let i = 0; i < GORES; i++) for (let j = 0; j < 6; j++) uv.push(i / GORES, j / 6, i / GORES, (j + 1) / 6);
  const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(new Float32Array(uv.length / 2 * 3), 3)); g.setAttribute('uv', new THREE.Float32BufferAttribute(uv, 2)); return g;
}
let geoA = null, geoB = null;
// the shape, worked out on the graphics card. The chute hangs along +Z from the hook at 0
const SHAPE = `uniform float uK,uT,uL,uR,uSag,uFl;
  vec3 rim(float u,float k,float t){ float a=u*6.28318; float r=uR*(.10+.90*k)*(1.+.05*sin(a*3.+t*9.)*(1.-.5*k)+.02*sin(a*7.-t*17.)); return vec3(cos(a)*r,sin(a)*r,0.); }
  vec3 dropped(vec3 p){ float s=clamp(p.z/max(uL+uR,.1),0.,1.2); p.y-=uSag*s*s*uL*.5; p.x+=uFl*s*s*sin(uT*2.3)*.9; p.y+=uFl*s*s*sin(uT*3.1+1.)*.6; return p; }
  vec3 cloth(vec2 q){ float a=q.x*6.28318,k=uK; vec3 e=rim(q.x,k,uT); float d=q.y; float r=sin(d*1.45)/sin(1.45), puffy=abs(sin(q.x*${GORES}.*3.14159)); r*=1.+.055*(puffy-.6)*d*k; float h=uR*(.62*k+.9*(1.-k)*1.5)*cos(d*1.45);
    return dropped(vec3(e.xy*r,uL+h+uFl*.10*sin(a*5.+uT*21.)*d)); }`;
export function makeChute(scene, R = 3.35, L = 15) {
  geoA = geoA || canopy(); geoB = geoB || cords();
  const u = { uK: { value: 0 }, uT: { value: 0 }, uL: { value: L }, uR: { value: R }, uSag: { value: 0 }, uFl: { value: 1 } };
  const cloth = mod(new THREE.MeshStandardMaterial({ color: 0xd9d4c6, roughness: 0.92, side: THREE.DoubleSide }), 'chute', sh => {
    Object.assign(sh.uniforms, u, G); sh.vertexShader = sh.vertexShader.replace('#include <common>', '#include <common>\nvarying vec2 vq;' + SHAPE).replace('#include <beginnormal_vertex>', 'vec3 c0=cloth(uv),c1=cloth(uv+vec2(.004,0.)),c2=cloth(uv+vec2(0.,uv.y<.5?.02:-.02));vec3 objectNormal=normalize(cross(c1-c0,c2-c0)*(uv.y<.5?1.:-1.)+vec3(0.,0.,1e-5));vq=uv;').replace('#include <begin_vertex>', 'vec3 transformed=c0;');
    sh.fragmentShader = sh.fragmentShader.replace('#include <common>', '#include <common>\nvarying vec2 vq;').replace('#include <color_fragment>', `float d=vq.y*9.,rg=fract(d);if(vq.y<.07)discard;if(rg>.80&&d<8.6&&d>1.2)discard;   // rings of cloth with gaps between them let the air through
      float sm=abs(fract(vq.x*${GORES}.+.5)-.5)*2.;float seam=1.-smoothstep(.0,.10,1.-sm);diffuseColor.rgb*=1.-seam*.28;diffuseColor.rgb*=.93+.07*step(.5,fract(vq.x*${GORES / 2}.));`)
      .replace('#include <opaque_fragment>', 'outgoingLight+=diffuseColor.rgb*.10*max(0.,1.);\n#include <opaque_fragment>');
  });
  const main = new THREE.Mesh(geoA, cloth), line = new THREE.LineSegments(geoB, mod(new THREE.LineBasicMaterial({ color: 0x8d897d }), 'chutel', sh => { Object.assign(sh.uniforms, u); sh.vertexShader = sh.vertexShader.replace('#include <common>', '#include <common>\n' + SHAPE).replace('#include <begin_vertex>', 'vec3 e=rim(uv.x,uK,uT);float z0=uL*.42;vec3 transformed=dropped(vec3(e.xy*uv.y,mix(z0,uL,uv.y)));'); }));
  const riser = new THREE.Mesh(new THREE.CylinderGeometry(0.018, 0.018, 1, 6, 6, true).translate(0, 0.5, 0).rotateX(Math.PI / 2), mod(new THREE.MeshStandardMaterial({ color: 0x5d5a50, roughness: 0.9 }), 'chuter', sh => { Object.assign(sh.uniforms, u); sh.vertexShader = sh.vertexShader.replace('#include <common>', '#include <common>\n' + SHAPE).replace('#include <begin_vertex>', 'vec3 transformed=dropped(vec3(position.xy,position.z*uL*.42));'); }));
  const g = new THREE.Group(); for (const o of [main, line, riser]) { o.frustumCulled = false; g.add(o); } main.castShadow = false; g.visible = false; scene.add(g);
  const dir = new THREE.Vector3(0, 0, 1), want = new THREE.Vector3(), Z = new THREE.Vector3(0, 0, 1), q = new THREE.Quaternion(), rest = { on: false, t: 0, v: new THREE.Vector3() }; let t = 0, was = 0, vel = 0, k = 0, fresh = true;
  return {
    g, free() { scene.remove(g); cloth.dispose(); line.material.dispose(); riser.material.dispose(); },
    // hook: where it is tied on. air: the wind the chute feels. open: how far the physics says it is
    draw(hook, air, open, env, dt) {
      t += dt; u.uT.value = t % 600; const sp = air.length();
      if (open > 0.001) {
        if (was <= 0.001) { fresh = true; k = 0; vel = 0; rest.on = false; } was = open; want.copy(air); if (sp > 1) want.divideScalar(sp); else want.copy(dir); const hang = clamp(1 - sp / 16, 0, 1); want.y -= hang * 0.35; want.normalize(); if (fresh) { dir.copy(want); fresh = false; }
        dir.lerp(want, 1 - Math.exp(-dt * 2.2)).normalize(); for (let e = Math.min(dt, 0.5); e > 0; e -= 0.02) { const h = Math.min(e, 0.02), fill = clamp((open - 0.3) / 0.7, 0, 1); vel += ((fill - k) * 70 - vel * 9) * h; k = clamp(k + vel * h, 0, 1.12); } rest.v.copy(air).multiplyScalar(-1);
        g.position.copy(hook); g.quaternion.setFromUnitVectors(Z, dir); u.uK.value = k * clamp(sp / 9, 0.12, 1); u.uL.value = L * clamp(open * 3.2, 0.03, 1); u.uSag.value = hang * 0.5; u.uFl.value = clamp(sp / 30, 0.15, 1); g.visible = true;
        const y = g.position.y + dir.y * L; const gy = env.height(g.position.x + dir.x * L, g.position.z + dir.z * L) + R * u.uK.value * 0.9; if (y < gy) { dir.y += (gy - y) / L; dir.normalize(); g.quaternion.setFromUnitVectors(Z, dir); }
      } else if (was > 0.001) { was = 0; rest.on = true; rest.t = 0; }
      else if (rest.on) {                          // let go: it loses its air, drops and lies on the tarmac for a while
        rest.t += dt; g.position.addScaledVector(rest.v, dt * Math.exp(-rest.t * 2.5)); u.uK.value += (0.22 - u.uK.value) * Math.min(1, dt * 1.6); u.uFl.value *= Math.exp(-dt); const y0 = env.height(g.position.x, g.position.z) + 0.08; g.position.y += (y0 - g.position.y) * Math.min(1, dt * 3); want.set(dir.x, 0.035, dir.z).normalize(); dir.lerp(want, Math.min(1, dt * 2)).normalize(); g.quaternion.setFromUnitVectors(Z, dir); u.uSag.value *= Math.exp(-dt * 2);
        if (rest.t > 75) { rest.on = false; g.visible = false; }
      } else g.visible = false;
    },
    clear() { rest.on = false; was = 0; k = 0; g.visible = false; },
  };
}

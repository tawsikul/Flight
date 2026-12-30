// The windscreen itself. From the seat you look through real glass: dust and wiped smears that catch the sun, a faint mirror image of the
// panel below, and rain (only on the Low setting: with better graphics the drops bend the view itself, in gfx.js). It hangs outside the window frames, so it moves against the view when you move your head.
// Below the window sill it bulges out far under the floor, so nothing of it ever hangs in the cockpit itself.
import * as THREE from 'https://cdnjs.cloudflare.com/ajax/libs/three.js/0.160.0/three.module.min.js';
import { WATER } from './water.js';
import { G } from './terrain.js';
const SHAPE = { c172: [0.21, 0, 0.2, 1.35, 1.0, 1.7], f16: [0, 0.05, 0.1, 0.75, 0.75, 1.9], f22: [0, 0.05, 0.1, 0.85, 0.8, 2.1], f35: [0, 0.05, 0.1, 0.85, 0.8, 2.0], b77w: [0.57, 0, 0.5, 2.7, 1.9, 2.9], a388: [0.56, 0, 0.5, 2.9, 1.9, 3.0], sr71: [0, 0.05, 0.1, 0.80, 0.75, 2.0], mig29: [0, 0.05, 0.1, 0.80, 0.78, 1.9], su35: [0, 0.05, 0.1, 0.85, 0.80, 2.0], conc: [0.52, 0, 0.5, 2.3, 1.6, 3.0], a225: [0.52, 0, 0.5, 2.3, 1.6, 3.0], b789: [0.57, 0, 0.5, 2.7, 1.9, 2.9] };
export function makePane(id) {
  const S = SHAPE[id] || SHAPE.b77w, u = { sun: { value: new THREE.Vector3(0, 1, 0) }, sunC: { value: new THREE.Color() }, sky: { value: new THREE.Color() }, room: { value: new THREE.Color() }, drop: { value: 0 }, blow: { value: new THREE.Vector4(1, 0, 0, 0) }, t: { value: 0 }, eye: { value: new THREE.Vector3() }, uDetail: G.uDetail };
  const m = new THREE.ShaderMaterial({ transparent: true, depthWrite: false, side: THREE.BackSide, blending: THREE.CustomBlending, blendSrc: THREE.OneFactor, blendDst: THREE.OneMinusSrcAlphaFactor, uniforms: u,
    vertexShader: 'varying vec3 p,q;void main(){q=normal;vec4 w=modelMatrix*vec4(position*(1.+2.*smoothstep(.12,.75,-position.y)),1.);p=w.xyz;gl_Position=projectionMatrix*viewMatrix*w;}',
    fragmentShader: `uniform vec3 sun,sunC,sky,room,eye;uniform float t;uniform sampler2D uDetail;varying vec3 p,q;
      ${WATER}
      void main(){vec3 d=normalize(p-eye),n=normalize(q);if(d.z>.75)discard;vec2 uv=vec2(atan(p.x,-p.z)*1.6,p.y);
        float dust=texture2D(uDetail,uv*.9).r,fine=texture2D(uDetail,uv*4.7+.3).g,smear=texture2D(uDetail,vec2(uv.x*.35+uv.y*.8,uv.y*.12+.6)).r;
        float grime=.35+smoothstep(.45,.75,dust)*.6+smoothstep(.62,.80,fine)*1.3+smoothstep(.52,.72,smear)*.8;
        float m=max(0.,dot(d,sun)),lit=pow(m,5.)*.010+pow(m,40.)*.050+pow(m,500.)*.35;
        vec3 c=sunC*grime*lit*step(.0,sun.y+.05)+sky*grime*.0035;
        // the panel and your shirt, mirrored in the lower part of the glass
        float fr=pow(1.-abs(dot(d,n)),4.);c+=room*(.010+.10*fr)*smoothstep(.35,-.25,d.y);
        float a=.012+.05*fr;
        if(drop>.01){vec2 w,e;water(d,t,w,e);float k=min(1.,length(e)*2.2);c+=sky*k*(.10+.55*smoothstep(-.1,.6,-e.y)+.8*smoothstep(.26,.05,length(e-vec2(-.26,.36))));a+=k*.42;}
        gl_FragColor=vec4(c,min(a,.8));}` });
  const o = new THREE.Mesh(new THREE.SphereGeometry(1, 40, 24), m); o.scale.set(S[3], S[4], S[5]); o.position.set(S[0], S[1], S[2]); o.frustumCulled = false; o.renderOrder = 7; o.castShadow = o.receiveShadow = false; const v = new THREE.Vector3(), hq = new THREE.Quaternion(); let wet = 0;
  // everything measured in the cockpit's own axes
  return { mesh: o, update(cam, q, sunDir, sunCol, sunInt, sky, room, rain, blow, dt) { hq.copy(q).invert(); u.sun.value.copy(sunDir).applyQuaternion(hq); u.sunC.value.copy(sunCol).multiplyScalar(sunInt); u.sky.value.copy(sky); u.room.value.setScalar(room); wet += ((rain || 0) - wet) * Math.min(1, dt * 0.5); u.drop.value = wet; if (blow) u.blow.value.copy(blow); u.t.value = (u.t.value + dt) % 1000; u.eye.value.copy(v.setFromMatrixPosition(cam.matrixWorld)); }, dispose() { o.geometry.dispose(); m.dispose(); } };
}

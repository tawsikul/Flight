// The windscreen itself. From the seat you look through real glass: dust and wiped smears that catch the sun, a faint mirror image of the
// panel below, and rain that beads and is blown back. It hangs outside the window frames, so it moves against the view when you move your head.
import * as THREE from 'https://cdnjs.cloudflare.com/ajax/libs/three.js/0.160.0/three.module.min.js';
import { G } from './terrain.js';
const SHAPE = { c172: [0.21, 0, 0.2, 1.35, 1.0, 1.7], f16: [0, 0.05, 0.1, 0.75, 0.75, 1.9], f22: [0, 0.05, 0.1, 0.85, 0.8, 2.1], f35: [0, 0.05, 0.1, 0.85, 0.8, 2.0], b77w: [0.57, 0, 0.5, 2.7, 1.9, 2.9], a388: [0.56, 0, 0.5, 2.9, 1.9, 3.0] };
export function makePane(id) {
  const S = SHAPE[id] || SHAPE.b77w, u = { sun: { value: new THREE.Vector3(0, 1, 0) }, sunC: { value: new THREE.Color() }, sky: { value: new THREE.Color() }, room: { value: new THREE.Color() }, rain: { value: 0 }, wind: { value: 0 }, t: { value: 0 }, eye: { value: new THREE.Vector3() }, uDetail: G.uDetail };
  const m = new THREE.ShaderMaterial({ transparent: true, depthWrite: false, side: THREE.BackSide, blending: THREE.CustomBlending, blendSrc: THREE.OneFactor, blendDst: THREE.OneMinusSrcAlphaFactor, uniforms: u,
    vertexShader: 'varying vec3 p,q;void main(){q=normal;vec4 w=modelMatrix*vec4(position,1.);p=w.xyz;gl_Position=projectionMatrix*viewMatrix*w;}',
    fragmentShader: `uniform vec3 sun,sunC,sky,room,eye;uniform float rain,wind,t;uniform sampler2D uDetail;varying vec3 p,q;
      float h2(vec2 a){return fract(sin(dot(a,vec2(41.3,289.1)))*43758.5453);}
      // beads of water: x,y bend, z how much water
      vec3 bead(vec2 a,float s,float run){vec2 g=a*s;g.y+=run;vec2 i=floor(g),f=fract(g)-.5;float r=h2(i),on=step(1.-rain*.62,r);vec2 c=(vec2(h2(i+3.1),h2(i+7.7))-.5)*.5;f-=c;f.y*=1.-.35*min(1.,abs(run)*.02);float R=.10+.22*h2(i+1.7),d=length(f);float k=on*smoothstep(R,R*.75,d);return vec3(f/R*k,k);}
      void main(){vec3 d=normalize(p-eye),n=normalize(q);if(d.z>.75)discard;vec2 uv=vec2(atan(p.x,-p.z)*1.6,p.y);
        float dust=texture2D(uDetail,uv*.9).r,fine=texture2D(uDetail,uv*4.7+.3).g,smear=texture2D(uDetail,vec2(uv.x*.35+uv.y*.8,uv.y*.12+.6)).r;
        float grime=.35+smoothstep(.45,.75,dust)*.6+smoothstep(.62,.80,fine)*1.3+smoothstep(.52,.72,smear)*.8;
        float m=max(0.,dot(d,sun)),lit=pow(m,5.)*.010+pow(m,40.)*.050+pow(m,500.)*.35;
        vec3 c=sunC*grime*lit*step(.0,sun.y+.05)+sky*grime*.0035;
        // the panel and your shirt, mirrored in the lower part of the glass
        float fr=pow(1.-abs(dot(d,n)),4.);c+=room*(.010+.10*fr)*smoothstep(.35,-.25,d.y);
        float a=.012+.05*fr;
        if(rain>.01){float fast=min(1.,wind/55.);vec3 b=bead(uv,13.,t*fast*7.)+bead(uv+4.,24.,t*fast*11.)*vec3(1.,1.,.8)+bead(uv+9.,42.,t*fast*3.)*vec3(1.,1.,.6);float w=min(1.,b.z);c+=sky*w*(.10+.55*smoothstep(-.2,.9,-b.y)+.9*pow(max(0.,b.y*.6-b.x*.5),4.));a+=w*.42;
          vec2 g=vec2(uv.x*9.,uv.y*2.2+t*(.12+fast*2.4));float col=floor(g.x),sp=.6+h2(vec2(col,1.));float y=fract(uv.y*.7+t*(.05+fast)*sp+h2(vec2(col,5.)));float x=abs(fract(g.x)-.5+.18*sin(uv.y*14.+col));float s=step(1.-rain*.5,h2(vec2(col,9.)))*smoothstep(.055,.015,x)*smoothstep(.25,.9,y)*smoothstep(1.,.985,y);c+=sky*s*.13;a+=s*.13;}
        gl_FragColor=vec4(c,min(a,.8));}` });
  const o = new THREE.Mesh(new THREE.SphereGeometry(1, 40, 24), m); o.scale.set(S[3], S[4], S[5]); o.position.set(S[0], S[1], S[2]); o.frustumCulled = false; o.renderOrder = 7; o.castShadow = o.receiveShadow = false; const v = new THREE.Vector3(), hq = new THREE.Quaternion(); let wet = 0;
  // everything measured in the cockpit's own axes
  return { mesh: o, update(cam, q, sunDir, sunCol, sunInt, sky, room, rain, speed, dt) { hq.copy(q).invert(); u.sun.value.copy(sunDir).applyQuaternion(hq); u.sunC.value.copy(sunCol).multiplyScalar(sunInt); u.sky.value.copy(sky); u.room.value.setScalar(room); wet += ((rain || 0) - wet) * Math.min(1, dt * 0.5); u.rain.value = wet; u.wind.value = speed; u.t.value = (u.t.value + dt) % 1000; u.eye.value.copy(v.setFromMatrixPosition(cam.matrixWorld)); }, dispose() { o.geometry.dispose(); m.dispose(); } };
}

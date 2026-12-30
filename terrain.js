// The island, the sea and the clouds.
import * as THREE from 'https://cdnjs.cloudflare.com/ajax/libs/three.js/0.160.0/three.module.min.js';
import { U, mod, SOFT } from './gfx.js';
import { hem, HANGS, HEM_GLSL } from './cells.js';
import { SIZE, N, CELL, heights, rng, land as landAt } from './world.js';

const tl = new THREE.TextureLoader();
export const pic = (f, o = {}) => new Promise(done => tl.load(f, t => { t.colorSpace = o.srgb ? THREE.SRGBColorSpace : THREE.NoColorSpace; t.wrapS = t.wrapT = o.clamp ? THREE.ClampToEdgeWrapping : THREE.RepeatWrapping; t.anisotropy = o.aniso || 1; if (o.flip === false) t.flipY = false; done(t); }, undefined, () => done(null)));
export const G = { uHgt: { value: null }, uHgtF: { value: null }, uSlope: { value: null }, uCover: { value: null }, uDetail: { value: null }, uClip: { value: 0 }, uWet: { value: 0 }, uSnow: { value: 0 }, uSunE: { value: new THREE.Color() } };   // shared by everything on the ground
const S = SIZE.toFixed(1), HALF = (SIZE / 2).toFixed(1), V1 = N + 1;
export const HEIGHT_GLSL = `uniform highp sampler2D uHgt;
 float hAt(vec2 p){ vec2 g=clamp((p+${HALF})/${CELL.toFixed(4)},vec2(0.),vec2(${N - 1}.999)); ivec2 i=ivec2(g); vec2 f=g-vec2(i); float a=texelFetch(uHgt,i,0).r,b=texelFetch(uHgt,i+ivec2(1,0),0).r,c=texelFetch(uHgt,i+ivec2(0,1),0).r,d=texelFetch(uHgt,i+ivec2(1,1),0).r; return f.x+f.y<=1.?a+(b-a)*f.x+(c-a)*f.y:d+(c-d)*(1.-f.x)+(b-d)*(1.-f.y); }`;

// a pile of square pictures as one layered texture: colour from one file, height from another
async function layers(f, fh, n) {
  const get = src => new Promise(done => { const im = new Image(); im.onload = () => { const S = im.width, c = document.createElement('canvas'); c.width = S; c.height = S * n; const g = c.getContext('2d', { willReadFrequently: true }); g.drawImage(im, 0, 0); done([g.getImageData(0, 0, S, S * n).data, S]); }; im.onerror = () => done(null); im.src = src; });
  const [a, b] = await Promise.all([get(f), get(fh)]); const S = a ? a[1] : 1, d = a ? a[0] : new Uint8Array(4 * n).fill(128); if (a && b) for (let i = 0; i < S * S * n; i++) d[i * 4 + 3] = b[0][i * 4];
  const t = new THREE.DataArrayTexture(new Uint8Array(d.buffer), S, S, n); t.format = THREE.RGBAFormat; t.colorSpace = THREE.NoColorSpace; t.wrapS = t.wrapT = THREE.RepeatWrapping; t.minFilter = THREE.LinearMipmapLinearFilter; t.magFilter = THREE.LinearFilter; t.generateMipmaps = true; t.anisotropy = 2; t.needsUpdate = true; return t;
}
export async function makeTerrain(gfx) {
  const { scene } = gfx, an = gfx.level.aniso;
  const [slope, cover, field, wood, rock, detail, waves, cloud] = await Promise.all([pic('w/slope.webp', { clamp: 1, flip: false, aniso: 4 }), pic('w/cover.webp', { clamp: 1, flip: false }), pic('w/field.webp', { srgb: 1, aniso: an }), pic('w/wood.webp', { srgb: 1, aniso: an }), pic('w/rock.webp', { srgb: 1, aniso: an }), pic('w/detail.webp', { aniso: 2 }), pic('w/waves.webp', { aniso: an }), pic('w/cloud.webp', { srgb: 1 })]);
  const close = await layers('w/close.webp', 'w/closeh.webp', 4);
  const ht = new THREE.DataTexture(heights, V1, V1, THREE.RedFormat, THREE.FloatType); ht.needsUpdate = true; G.uHgt.value = ht;
  const hf = new Uint16Array(heights.length); for (let i = 0; i < hf.length; i++) hf[i] = THREE.DataUtils.toHalfFloat(heights[i]);
  const htf = new THREE.DataTexture(hf, V1, V1, THREE.RedFormat, THREE.HalfFloatType); htf.magFilter = htf.minFilter = THREE.LinearFilter; htf.needsUpdate = true; G.uHgtF.value = htf;
  gfx.HGT.value = htf; gfx.NOISE.value = detail; G.uSlope.value = slope; G.uCover.value = cover; G.uDetail.value = detail;

  // ---- land: one small square patch drawn many times, finer close to you ----
  const Q = 24, pos = [], idx = [];
  for (let j = -1; j <= Q + 1; j++) for (let i = -1; i <= Q + 1; i++) { const e = i < 0 || j < 0 || i > Q || j > Q; pos.push(Math.min(Math.max(i, 0), Q), e ? 1 : 0, Math.min(Math.max(j, 0), Q)); }
  const W = Q + 3; for (let j = 0; j < W - 1; j++) for (let i = 0; i < W - 1; i++) { const a = j * W + i, b = a + 1, c = a + W, d = c + 1; idx.push(a, c, b, b, c, d); }
  const hm = hem(W, pos, idx), geo = new THREE.InstancedBufferGeometry(); geo.setAttribute('position', new THREE.Float32BufferAttribute(hm.pos, 3)); geo.setAttribute('normal', new THREE.Float32BufferAttribute(hm.pos.map((v, i) => (i % 3 === 1 ? 1 : 0)), 3)); geo.setIndex(idx);
  const MAX = 700, inst = new THREE.InstancedBufferAttribute(new Float32Array(MAX * 3), 3); inst.setUsage(THREE.DynamicDrawUsage); geo.setAttribute('tile', inst); geo.instanceCount = 0;
  const geoM = new THREE.InstancedBufferGeometry(), instM = new THREE.InstancedBufferAttribute(new Float32Array(MAX * 3), 3); for (const k of ['position', 'normal']) geoM.setAttribute(k, geo.attributes[k]); geoM.setIndex(geo.index); instM.setUsage(THREE.DynamicDrawUsage); geoM.setAttribute('tile', instM); geoM.instanceCount = 0;      // the view in the water keeps its own list
  const uEyeL = { value: new THREE.Vector3() };
  const landMat = clip => mod(new THREE.MeshLambertMaterial(), 'land' + clip, sh => {
    SOFT(sh); sh.uniforms.uEyeL = uEyeL;
    Object.assign(sh.uniforms, G, { tField: { value: field }, tWood: { value: wood }, tRock: { value: rock }, tClose: { value: close } });
    sh.vertexShader = sh.vertexShader.replace('#include <common>', '#include <common>\nattribute vec3 tile;uniform vec3 uEyeL;' + HEIGHT_GLSL).replace('#include <begin_vertex>', `vec2 gp=position.xz, w0=tile.xy+gp*tile.z*${CELL.toFixed(4)}; float mk=tile.z>7.5?0.:smoothstep(2.25,2.92,length(vec3(w0-uEyeL.xy,uEyeL.z))/(tile.z*${(Q * CELL).toFixed(2)}));
      gp-=mod(gp,2.)*mk;      // slide into the coarser shape before the switch, so hills never jump
      vec2 wp2=tile.xy+gp*tile.z*${CELL.toFixed(4)}; vec3 transformed=vec3(wp2.x,hAt(wp2)-${HANGS}*tile.z*14.,wp2.y);`).replace('#include <logdepthbuf_vertex>', HEM_GLSL + '#include <logdepthbuf_vertex>');
    sh.fragmentShader = sh.fragmentShader.replace('#include <common>', `#include <common>
      uniform sampler2D uSlope,uCover,uDetail,tField,tWood,tRock; uniform highp sampler2DArray tClose; uniform float uWet,uSnow;
      vec3 texture2DLodEXT_(sampler2D s,vec2 u,float g){return textureGrad(s,u,vec2(g,0.),vec2(0.,g)).rgb;} vec3 gN; vec3 gW; float gRock; float gSnow;`)
      .replace('#include <map_fragment>', `
      vec3 wp=cameraPosition+vRel; gW=wp; ${clip ? 'if(wp.y<-.6)discard;' : ''} float dist=length(vRel);
      vec2 iuv=(wp.xz+${HALF})/${S}; vec3 sl=texture2D(uSlope,iuv).xyz; gN.xz=sl.xy*2.-1.; gN.y=sqrt(max(.04,1.-dot(gN.xz,gN.xz)));
      vec3 cov=texture2D(uCover,iuv).rgb;
      vec2 gx=dFdx(wp.xz),gy=dFdy(wp.xz);      // each picture is only read where it shows
      vec3 big=texture2D(uDetail,wp.xz/610.).rgb, mid=vec3(.5); if(dist<6000.) mid=textureGrad(uDetail,wp.xz/47.,gx/47.,gy/47.).rgb;
      // a slightly raised look for stones and tufts: slide the close-up picture by the viewing angle
      vec3 fine=vec3(.5); if(dist<220.){ fine=textureGrad(uDetail,wp.xz/3.7,gx/3.7,gy/3.7).rgb; }
      float nearK=1.-smoothstep(25.,220.,dist), midK=1.-smoothstep(300.,1800.,dist);
      float mixN=smoothstep(.42,.58,big.r*.6+mid.g*.4);
      float blk=smoothstep(.47,.53,texture2D(uDetail,wp.xz/9100.).r); vec3 fieldC=vec3(0.),woodC=vec3(0.);
      if(blk<.99) fieldC+=textureGrad(tField,wp.xz/2300.,gx/2300.,gy/2300.).rgb*(1.-blk); if(blk>.01) fieldC+=textureGrad(tField,wp.zx/2750.+.37,gx.yx/2750.,gy.yx/2750.).rgb*blk;
      if(cov.r>.02){ if(blk<.99) woodC+=textureGrad(tWood,wp.xz/1500.,gx/1500.,gy/1500.).rgb*(1.-blk); if(blk>.01) woodC+=textureGrad(tWood,wp.zx/1130.+.21,gx.yx/1130.,gy.yx/1130.).rgb*blk; woodC*=.85; }
      float lowK=1.-smoothstep(120.,900.,dist); woodC=mix(woodC,vec3(.060,.066,.030)*(.6+.8*mid.g)*(.8+.4*big.r),lowK*.85); fieldC=mix(fieldC,mix(vec3(.17,.17,.065),vec3(.23,.19,.10),mixN)*(.7+.6*mid.r),lowK*.45);
      vec3 grass=mix(vec3(.112,.150,.044),vec3(.190,.196,.075),mixN)*(.78+.44*big.g); grass=mix(grass,fieldC*1.05,.28);
      float dry=smoothstep(200.,900.,wp.y); grass=mix(grass,vec3(.205,.185,.095)*(.7+.6*big.b),dry*.75);
      vec2 ruv=abs(gN.x)>abs(gN.z)?wp.zy:wp.xy; vec3 rockC=vec3(.4); if(cov.b>.02||gN.y<.8) rockC=texture2DLodEXT_(tRock,mix(wp.xz/260.,ruv/260.,step(gN.y,.72)),max(length(gx),length(gy))*1.4/260.); { // layers of stone lying across the cliffs, worn bright on the ledges and dark in the cracks
        float tilt=(wp.x*.7+wp.z*.4)*.12; vec2 su=vec2((wp.y+tilt)/150.+(big.r-.5)*1.6,(wp.x-wp.z)/2600.); vec2 sx=vec2((dFdx(wp.y)+(gx.x*.7+gx.y*.4)*.12)/150.,(gx.x-gx.y)/2600.),sy=vec2((dFdy(wp.y)+(gy.x*.7+gy.y*.4)*.12)/150.,(gy.x-gy.y)/2600.);
        float st=.5; if(uQ>.5&&(cov.b>.02||gN.y<.8)) { vec3 q=textureGrad(uDetail,su,sx,sy).rgb; st=q.r*.6+q.g*.4; } float steep=smoothstep(.93,.62,gN.y);
        rockC*=vec3(.84,.79,.73)*(.86+.28*mid.g)*mix(1.08,.62+.80*smoothstep(.36,.64,st),.30+.70*steep); rockC=mix(rockC,rockC*vec3(1.07,.97,.84),smoothstep(.4,.6,big.r)*.8); }
      float edge=(mid.r-.5)*.5+(big.g-.5)*.4; float wK=smoothstep(.35,.62,cov.r+edge*.7), fK=smoothstep(.35,.6,cov.g+edge*.3); gRock=smoothstep(.32,.62,cov.b+edge);
      vec3 col=mix(grass,fieldC,fK); col=mix(col,woodC,wK); col=mix(col,rockC,gRock);
      gSnow=smoothstep(1360.,1620.,wp.y+edge*420.+gN.z*180.)*smoothstep(.52,.75,gN.y); gSnow=max(gSnow,smoothstep(.0,.9,uSnow*1.25-(1.-smoothstep(.35,.8,gN.y))*.9-abs(edge)*.5-(mid.b-.5)*.8*(1.-uSnow*.4))*step(.6,wp.y)*smoothstep(.0,.2,uSnow)); col=mix(col,vec3(.82,.86,.92)*(.90+.2*mid.g),gSnow);
      float beach=1.-smoothstep(1.2,5.5,wp.y+edge*3.); vec3 sand=vec3(.52,.44,.30)*(.85+.3*fine.b); sand=mix(sand*.45,sand,smoothstep(-.1,1.1,wp.y+edge)); col=mix(col,sand,beach*(1.-gRock*.6));
      float cK=(1.-smoothstep(35.,170.,dist))*(1.-gSnow)*(1.-beach); { float g1=mix(fine.r,fine.g,gRock); col*=mix(1.,.45+1.1*g1,nearK*(1.-gSnow*.7)*(1.-cK*.75)); }
      if(uQ<.5)cK=0.; if(cK>.004){      // up close: grass, soil, forest floor and stones, the higher one wins where they meet
        vec2 cu=wp.xz/3.2,cx=gx/3.2,cy=gy/3.2; float so=smoothstep(.50,.66,mid.b*.62+big.b*.38+(fine.b-.5)*.10)*(.75+.25*fK); vec4 w=vec4(1.,so,wK*1.15,gRock*1.2); vec4 A=textureGrad(tClose,vec3(cu,0.),cx,cy); float k2=smoothstep(.15,.5,cK)*.45; if(k2>0.)A=mix(A,textureGrad(tClose,vec3(cu.yx*.37+.31,0.),cx.yx*.37,cy.yx*.37),k2); vec4 B=vec4(0.),C=vec4(0.),D=vec4(0.);
        if(so>.01)B=textureGrad(tClose,vec3(cu*.8+.13,1.),cx*.8,cy*.8); if(wK>.01)C=textureGrad(tClose,vec3(cu.yx,2.),cx.yx,cy.yx); if(gRock>.01)D=textureGrad(tClose,vec3(cu*.6+.7,3.),cx*.6,cy*.6);
        vec4 h=vec4(A.a*.8+.25,B.a,C.a,D.a)*.8+w*1.5; h*=step(.01,w); float mh=max(max(h.x,h.y),max(h.z,h.w))-.22; h=max(h-mh,0.); h/=dot(h,vec4(1.));
        vec3 dt=(A.rgb*h.x+B.rgb*h.y+C.rgb*h.z+D.rgb*h.w)*2.38; col=mix(col,vec3(.185,.142,.092)*(.75+.5*big.r),h.y*.72*cK*(1.-wK)); col=mix(col,vec3(.105,.082,.050),h.z*.45*cK); col*=mix(vec3(1.),dt*dt*.35+dt*.65,cK*.9); } col*=mix(1.,.72+.56*mid.r,midK*(1.-gSnow)*.7);
      col*=mix(1.,.62,uWet*(1.-gSnow)); diffuseColor.rgb=col; float landAO=sl.z;`)
      .replace('#include <normal_fragment_maps>', `{ vec3 n=gN; n.xz+=(vec2(mid.r,mid.g)-.5)*.28*midK*(.4+gRock)+(vec2(fine.r,fine.g)-.5)*.55*nearK; normal=normalize((viewMatrix*vec4(normalize(n),0.)).xyz); }`)
      .replace('#include <aomap_fragment>', 'reflectedLight.indirectDiffuse*=landAO; reflectedLight.indirectDiffuse+=uAmbUp*landAO*(.002+.010*pow(1.-saturate(dot(geometryNormal,geometryViewDir)),4.));      // faint sky sheen');
  });
  const mat = landMat(0), matClip = landMat(1); for (const m of [mat, matClip]) { m.polygonOffset = true; m.polygonOffsetFactor = 6; m.polygonOffsetUnits = 60; } const land = new THREE.Mesh(geo, mat); land.frustumCulled = false; land.receiveShadow = true; land.renderOrder = 5; scene.add(land);
  // choose patches: split a square while you are close to it
  const fr = new THREE.Frustum(), pm = new THREE.Matrix4(), box = new THREE.Box3(), ROOT = SIZE / 4;
  function pick(cam, geo_ = geo, inst_ = inst) {
    uEyeL.value.set(cam.position.x, cam.position.z, Math.max(0, cam.position.y - 600));
    pm.multiplyMatrices(cam.projectionMatrix, cam.matrixWorldInverse); fr.setFromProjectionMatrix(pm); let n = 0; const p = cam.position, a = inst_.array;
    const go = (x, z, s) => {
      box.min.set(x, -90, z); box.max.set(x + s, 2300, z + s); if (!fr.intersectsBox(box)) return;
      const dx = Math.max(x - p.x, 0, p.x - x - s), dz = Math.max(z - p.z, 0, p.z - z - s), d = Math.hypot(dx, dz, Math.max(0, p.y - 600));
      if (s > Q * CELL * 1.01 && d < s * 1.5) { const h = s / 2; go(x, z, h); go(x + h, z, h); go(x, z + h, h); go(x + h, z + h, h); return; }
      if (n < MAX) { a[n * 3] = x; a[n * 3 + 1] = z; a[n * 3 + 2] = s / (Q * CELL); n++; }
    };
    for (let j = 0; j < 4; j++) for (let i = 0; i < 4; i++) go(-SIZE / 2 + i * ROOT, -SIZE / 2 + j * ROOT, ROOT);
    geo_.instanceCount = n; inst_.clearUpdateRanges(); inst_.addUpdateRange(0, n * 3); inst_.needsUpdate = true;
  }

  // ---- sea ----
  const RS = 512, refl = new THREE.WebGLRenderTarget(RS, RS, { type: THREE.HalfFloatType, samples: 0, generateMipmaps: false }), rm = new THREE.Matrix4(), uRefl = { value: refl.texture }, uReflM = { value: rm }, uReflK = { value: 0 };
  const sg = new THREE.RingGeometry(0.5, 240000, 72, 56); { const p = sg.attributes.position; for (let i = 0; i < p.count; i++) { const x = p.getX(i), y = p.getY(i), r = Math.hypot(x, y), k = r < 1 ? 0 : (r / 240000) ** 3; p.setXY(i, x * k, y * k); } } sg.rotateX(-Math.PI / 2);
  const sea = new THREE.Mesh(sg, mod(new THREE.MeshBasicMaterial({ color: 0xffffff, polygonOffset: true, polygonOffsetFactor: 5, polygonOffsetUnits: 56 }), 'sea', sh => {
    Object.assign(sh.uniforms, G, { tWave: { value: waves }, uRefl, uReflM, uReflK });
    sh.fragmentShader = sh.fragmentShader.replace('#include <common>', '#include <common>\nuniform sampler2D tWave,uRefl,uHgtF; uniform mat4 uReflM; uniform float uReflK,uTime; uniform vec3 uSunE;')
      .replace('#include <opaque_fragment>', `
      vec3 wp=cameraPosition+vRel; float dist=length(vRel); vec3 v=-vRel/dist; vec2 iuv=(wp.xz+${HALF}+${(CELL / 2).toFixed(3)})/${(SIZE + CELL).toFixed(3)};
      float inside=step(max(abs(iuv.x-.5),abs(iuv.y-.5)),.5); float land=mix(-60.,texture2D(uHgtF,iuv).r,inside); if(land>1.5)discard; float deep=max(0.,-land);
      vec3 a=texture2D(tWave,wp.xz/61.+vec2(.013,.008)*uTime).xyz,b=texture2D(tWave,wp.zx/23.+vec2(-.03,.021)*uTime).xyz,c=texture2D(tWave,wp.xz/340.+vec2(.004,-.003)*uTime).xyz,d=texture2D(tWave,wp.xz/1900.+.3).xyz;
      float f1=1.-smoothstep(150.,2500.,dist),f2=1.-smoothstep(40.,500.,dist),f3=1.-smoothstep(1500.,16000.,dist);
      vec2 s=(a.xy-.5)*.34*f1+(b.xy-.5)*.26*f2+(c.xy-.5)*.22*f3+(d.xy-.5)*.05; vec3 n=normalize(vec3(-s.x,1.,-s.y));
      float nv=max(dot(n,v),.02),fr=.02+.98*pow(1.-nv,5.); fr*=mix(.72,1.,f1);
      vec3 r=reflect(-v,n); r.y=abs(r.y)+.01; vec3 sky=skyAt(normalize(r));
      vec4 q=uReflM*vec4(wp.x,0.,wp.z,1.); vec2 ruv=q.xy/q.w+s*vec2(.16,.10); vec4 rf=texture2D(uRefl,clamp(ruv,.002,.998)); sky=mix(sky,rf.rgb,uReflK*step(0.,q.w));
      float sh=cloudShade(wp); vec3 light=uSunE*sh*max(uSunDir.y,0.)/3.14159+skyAt(vec3(0.,1.,0.))*.9;
      vec3 body=mix(vec3(.035,.12,.115),vec3(.006,.030,.050),1.-exp(-deep*.16)); vec3 bed=vec3(.34,.30,.21)*exp(-deep*vec3(.75,.30,.24)); vec3 col=(body+bed*.6)*light;
      float cr=pow(1.-max(dot(uSunDir,-v),0.),2.)*.0; vec3 h=normalize(uSunDir+v); float nh=max(dot(n,h),0.),rough=mix(.0016,.012,1.-f1); float D=rough/(3.14159*pow(nh*nh*(rough-1.)+1.,2.)); 
      col=mix(col,sky,fr)+uSunE*sh*min(D*.05*(.02+.98*pow(1.-max(dot(h,v),0.),5.)),6.)*step(0.,uSunDir.y);
      float swash=sin(uTime*.7+wp.x*.02+wp.z*.017)*.35; float foam=smoothstep(1.5,.1,deep+swash+(a.z-.5)*2.4)*smoothstep(.35,.62,b.z*.6+a.z*.55)*(1.-smoothstep(3000.,9000.,dist)); foam+=smoothstep(.70,.80,a.z*.5+c.z*.5)*.35*f1*step(6.,deep);
      col=mix(col,vec3(.8)*light,clamp(foam,0.,1.)*.85);
      gl_FragColor=vec4(col,1.);`);
  })); sea.frustumCulled = false; sea.renderOrder = 6; scene.add(sea);
  const vc = new THREE.PerspectiveCamera(), bias = new THREE.Matrix4().set(0.5, 0, 0, 0.5, 0, 0.5, 0, 0.5, 0, 0, 0.5, 0.5, 0, 0, 0, 1), f = new THREE.Vector3(), u = new THREE.Vector3(); let rt = 0, wet = true, fresh = true, shore = 0, was0 = false, atF = 0; const atP = new THREE.Vector3(), atQ = new THREE.Quaternion();
  function mirror(cam, hide, small) {
    const on = !gfx.off.mirror && gfx.level.reflect && cam.position.y < 700 && cam.position.y > 0.5; uReflK.value = on ? 1 - THREE.MathUtils.smoothstep(cam.position.y, 350, 700) : 0; if (!on) { was0 = false; return; }
    // another camera, or the first look at the water for a while: the old picture does not fit any more, so look and draw at once
    if (!was0 || cam.position.distanceToSquared(atP) > 3600 || Math.abs(cam.quaternion.dot(atQ)) < 0.985 || Math.abs(cam.fov - atF) > 4) { rt = 0; fresh = true; } was0 = true; atP.copy(cam.position); atQ.copy(cam.quaternion); atF = cam.fov;
    if (rt++ % 8 === 0) {                     // is there any sea to be seen in front of us, past the hills, and how far is it?
      f.set(0, 0, -1).applyQuaternion(cam.quaternion); const p = cam.position, a0 = Math.atan2(f.x, f.z), hw = Math.min(1.5, Math.atan(Math.tan(cam.fov * Math.PI / 360) * cam.aspect) + 0.15), had = wet; shore = 1e9;
      for (let i = -6; i <= 6; i++) { let top = -9; const sx = Math.sin(a0 + hw * i / 6), sz = Math.cos(a0 + hw * i / 6); for (let k = 30; k < 14000 && k < shore; k *= 1.22) { const h = landAt(p.x + sx * k, p.z + sz * k); if (h < 0) { if (-p.y / k > top) { shore = k; break; } } else top = Math.max(top, (h - p.y) / k); } }
      wet = shore < 1e9; if (wet && !had) fresh = true;
    }
    if (!wet || (gfx.tick & 1 && !fresh)) return; fresh = false;      // the water shows the last picture for one more frame, laid where it belongs, and the waves hide the rest
    if (shore > 700) hide = hide.concat(small);
    f.set(0, 0, -1).applyQuaternion(cam.quaternion); u.set(0, 1, 0).applyQuaternion(cam.quaternion); f.y = -f.y; u.y = -u.y;
    vc.fov = cam.fov; vc.aspect = cam.aspect; vc.near = 1; vc.far = cam.far; vc.updateProjectionMatrix(); vc.position.set(cam.position.x, -cam.position.y, cam.position.z); vc.up.copy(u); vc.lookAt(f.add(vc.position)); vc.updateMatrixWorld(); vc.matrixWorldInverse.copy(vc.matrixWorld).invert();
    rm.copy(bias).multiply(vc.projectionMatrix).multiply(vc.matrixWorldInverse);
    const was = hide.map(o => o.visible); hide.forEach(o => { o.visible = false; }); sea.visible = false; land.material = matClip; land.geometry = geoM; pick(vc, geoM, instM);
    const r = gfx.renderer; r.setRenderTarget(refl); r.setClearColor(0, 1); r.clear(); r.render(scene, vc); land.material = mat; land.geometry = geo; sea.visible = true; hide.forEach((o, i) => { o.visible = was[i]; });
  }

  // ---- clouds: heaps of soft puffs, lit by the sun from the side ----
  const r = rng(21), whose = [], puffs = [], shade = document.createElement('canvas'); shade.width = shade.height = 512; const sc = shade.getContext('2d'); sc.fillStyle = '#000'; sc.fillRect(0, 0, 512, 512); const WR = 40000;
  for (let i = 0; i < 74; i++) {
    const cx = (r() - 0.5) * WR, cz = (r() - 0.5) * WR, base = 1750 + r() * 260, R0 = 380 + r() * r() * 1100, tall = 0.32 + r() * 0.5, n = 12 + (R0 / 50 | 0);
    for (let k = 0; k < n; k++) { const a = r() * 6.283, d = Math.sqrt(r()) * R0, e = 1 - d / R0, h = r() * R0 * tall * (0.25 + e), s = R0 * (0.34 + r() * 0.3) * (0.62 + e * 0.5); whose.push(i); puffs.push([cx + Math.cos(a) * d, base + h + s * 0.22, cz + Math.sin(a) * d * 0.8, s, r() * 16 | 0, Math.min(1, (h + s * 0.35) / (R0 * tall)), r() * 6.28]);
      const gx = ((cx + Math.cos(a) * d) / WR + 0.5) * 512, gz = ((cz + Math.sin(a) * d * 0.8) / WR + 0.5) * 512, gr = s / WR * 512 * 0.95; for (const [ox, oz] of [[0, 0], [512, 0], [-512, 0], [0, 512], [0, -512]]) { const g = sc.createRadialGradient(gx + ox, gz + oz, 0, gx + ox, gz + oz, gr); g.addColorStop(0, 'rgba(255,255,255,.34)'); g.addColorStop(1, 'rgba(255,255,255,0)'); sc.fillStyle = g; sc.beginPath(); sc.arc(gx + ox, gz + oz, gr, 0, 7); sc.fill(); } }
  }
  const st = new THREE.CanvasTexture(shade); st.wrapS = st.wrapT = THREE.RepeatWrapping; st.flipY = false; U.uCloudTex.value = st; U.uCloudP.value.set(WR / 2, WR / 2, 1 / WR, 0.72);
  const cg = new THREE.InstancedBufferGeometry(); cg.setAttribute('position', new THREE.Float32BufferAttribute([-1, -1, 0, 1, -1, 0, 1, 1, 0, -1, 1, 0], 3)); cg.setIndex([0, 1, 2, 0, 2, 3]);
  const c1 = new THREE.InstancedBufferAttribute(new Float32Array(puffs.length * 4), 4), c2 = new THREE.InstancedBufferAttribute(new Float32Array(puffs.length * 3), 3); cg.setAttribute('at', c1); cg.setAttribute('kind', c2); cg.instanceCount = puffs.length;
  const clouds = new THREE.Mesh(cg, mod(new THREE.MeshBasicMaterial({ transparent: true, depthWrite: false, premultipliedAlpha: true }), 'cloud', sh => {
    Object.assign(sh.uniforms, G, { tC: { value: cloud } });
    sh.vertexShader = sh.vertexShader.replace('#include <common>', '#include <common>\nattribute vec4 at;attribute vec3 kind;varying vec2 q;varying vec3 qk;varying vec2 qp;').replace('#include <begin_vertex>', 'vec3 transformed=at.xyz;').replace('#include <project_vertex>', `vec4 mvPosition=viewMatrix*vec4(at.xyz,1.);float ca=cos(kind.z*.12),sa=sin(kind.z*.12);vec2 pp=position.xy;pp.y*=.8;mvPosition.xy+=mat2(ca,sa,-sa,ca)*pp*at.w;gl_Position=projectionMatrix*mvPosition;q=(vec2(mod(kind.x,4.),floor(kind.x/4.))+position.xy*.47+.5)*.25;qk=vec3(kind.y,length(mvPosition.xyz),at.w);qp=position.xy;`);
    sh.fragmentShader = sh.fragmentShader.replace('#include <common>', '#include <common>\nuniform sampler2D tC;uniform vec3 uSunE;varying vec2 q;varying vec3 qk;varying vec2 qp;').replace('#include <opaque_fragment>', `vec4 t=texture2D(tC,q); float al=t.a*.8*smoothstep(qk.z*.12,qk.z*.95,qk.y); if(al<.004)discard; vec3 d=normalize(vRel); float m=dot(d,uSunDir);
      float up=clamp(qk.x*.75+qp.y*.22+.12,0.,1.); float hg=.62+1.5*pow(max(m,0.),10.)*(1.-t.a*.75); vec3 c=uSunE*(.05+.36*up*up)*hg*mix(.75,1.,t.r)+mix(skyAt(vec3(0.,1.,0.))*1.35,skyAt(normalize(vec3(d.x,.25,d.z)))*.95,.45)*(.42+.5*up);
      gl_FragColor=vec4(c,al);`).replace('#include <fog_fragment>', 'gl_FragColor.rgb=haze(gl_FragColor.rgb,vRel*.55);').replace('#include <premultiplied_alpha_fragment>', 'gl_FragColor.rgb*=gl_FragColor.a;');
  })); clouds.frustumCulled = false; clouds.renderOrder = 8; scene.add(clouds);
  let order = puffs.map((_, i) => i), ct = 0; const dd = new Float32Array(puffs.length);
  function setPuffs(k) { order = puffs.map((_, i) => i).filter(i => whose[i] < 74 * k); cg.instanceCount = order.length; clouds.visible = order.length > 0; ct = 0; }
  function sortClouds(cam) {                 // far ones first, so near ones cover them
    if (ct++ % 15) return; const p = cam.position; for (let i = 0; i < puffs.length; i++) { const q = puffs[i]; dd[i] = (q[0] - p.x) ** 2 + (q[1] - p.y) ** 2 + (q[2] - p.z) ** 2; } order.sort((a, b) => dd[b] - dd[a]);
    order.forEach((k, i) => { const q = puffs[k]; c1.array.set([q[0], q[1], q[2], q[3]], i * 4); c2.array.set([q[4], q[5], q[6]], i * 3); }); c1.needsUpdate = c2.needsUpdate = true;
  }
  return {
    get shore() { return wet ? shore : null; }, land, sea, clouds, cover, setPuffs, field, wood, waves, close,
    update(cam, hide, small = []) { G.uSunE.value.copy(gfx.suns[0].color).multiplyScalar(gfx.suns[0].intensity > 0.01 ? gfx.suns[0].intensity : 0); sea.position.set(cam.position.x, 0, cam.position.z); sortClouds(cam); if (!land.visible && !gfx.off.land) return; mirror(cam, hide, small); pick(cam); },
  };
}

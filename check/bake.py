# Takes the buildings of the two airports out of the running browser game, corner for corner, so the Godot game shows the very same ones.
# Writes /home/claude/fg/bake/port.json (what each piece is made of), port.bin (the corners) and the pictures on them.
import subprocess, time, sys, json, base64, os
from playwright.sync_api import sync_playwright
OUT = '/home/claude/fg/bake'
web = subprocess.Popen(['python3', '-m', 'http.server', '8895'], cwd='/home/claude/flightsim', stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL); time.sleep(1)
def route(c): c.route('**/three.module.min.js', lambda r: r.fulfill(path='/home/claude/flightsim/three.js', content_type='text/javascript', headers={'access-control-allow-origin': '*'}))
JS = """(()=>{const S=__sim,T=S.THREE,L=[],tex=new Map(),pics=[],seen=new Map();window.__bake=L;window.__pics=pics;const v=new T.Vector3(),nm=new T.Matrix3(),M=new T.Matrix4(),IM=new T.Matrix4();
const b64=a=>{const u=new Uint8Array(a.buffer,a.byteOffset,a.byteLength);let s='';for(let i=0;i<u.length;i+=32768)s+=String.fromCharCode.apply(null,u.subarray(i,i+32768));return btoa(s)};
const pic=t=>{if(!t||!t.image)return -1;if(tex.has(t.uuid))return tex.get(t.uuid);let id=-1;try{const im=t.image,w=im.width||im.videoWidth,h=im.height;if(w&&h){const c=document.createElement('canvas');c.width=w;c.height=h;c.getContext('2d').drawImage(im,0,0);pics.push(c.toDataURL('image/png'));id=pics.length-1}}catch(e){}tex.set(t.uuid,id);return id};
const see=(root,tag)=>{root.updateMatrixWorld(true);root.traverse(o=>{if(!o.isMesh)return;for(let q=o;q;q=q.parent)if(!q.visible)return;const m=o.material,g=o.geometry;if(!(m.isMeshStandardMaterial||m.isMeshBasicMaterial)||o.renderOrder<0||!g.attributes.position||!g.index)return;
const p=g.attributes.position,dr=g.drawRange,rng=[dr.start,Math.min(dr.count,g.index.count-dr.start),(g.userData&&g.userData.far)||0];
const key=o.matrixWorld.elements.map(x=>x.toFixed(3)).join();if(!seen.has(p))seen.set(p,new Map());if(seen.get(p).has(key)&&!o.isInstancedMesh){L[seen.get(p).get(key)].ranges.push(rng);return}
const n=g.attributes.normal,u=g.attributes.uv,c=g.attributes.color,r=g.attributes.rm,kd=g.attributes.kd,K=o.isInstancedMesh?o.count:1,N0=p.count,N=N0*K,P=new Float32Array(N*3),Nn=new Float32Array(N*3),C=new Float32Array(N*4),U=u?new Float32Array(N*2):null,R=r?new Float32Array(N*2):null,I=new Uint32Array(g.index.count*K);
for(let k=0;k<K;k++){if(o.isInstancedMesh){o.getMatrixAt(k,IM);M.multiplyMatrices(o.matrixWorld,IM)}else M.copy(o.matrixWorld);nm.getNormalMatrix(M);const b=k*N0;let ic=null;if(o.instanceColor)ic=[o.instanceColor.getX(k),o.instanceColor.getY(k),o.instanceColor.getZ(k)];
for(let i=0;i<N0;i++){v.fromBufferAttribute(p,i).applyMatrix4(M).toArray(P,(b+i)*3);if(n)v.fromBufferAttribute(n,i).applyMatrix3(nm).normalize().toArray(Nn,(b+i)*3);const j=(b+i)*4;C[j]=(c?c.getX(i):1)*(ic?ic[0]:1);C[j+1]=(c?c.getY(i):1)*(ic?ic[1]:1);C[j+2]=(c?c.getZ(i):1)*(ic?ic[2]:1);C[j+3]=c&&c.itemSize>3?c.getW(i):1;if(u){U[(b+i)*2]=u.getX(i);U[(b+i)*2+1]=u.getY(i)}if(r){R[(b+i)*2]=r.getX(i);R[(b+i)*2+1]=r.getY(i)}}
for(let i=0;i<g.index.count;i++)I[k*g.index.count+i]=g.index.getX(i)+b}
if(!o.isInstancedMesh)seen.get(p).set(key,L.length);
L.push({tag,name:o.name,n:N,ranges:o.isInstancedMesh?[[0,I.length,0]]:[rng],P:b64(P),N:b64(Nn),C:b64(C),U:U?b64(U):'',R:R?b64(R):'',I:b64(I),mat:{basic:!!m.isMeshBasicMaterial,kd:!!kd,color:[m.color.r,m.color.g,m.color.b],rough:m.roughness===undefined?1:m.roughness,metal:m.metalness||0,map:pic(m.map),flipY:m.map?m.map.flipY:false,tr:m.transparent,op:m.opacity,cut:m.alphaTest,vc:!!m.vertexColors,side:m.side,emit:m.emissive?[m.emissive.r*m.emissiveIntensity,m.emissive.g*m.emissiveIntensity,m.emissive.b*m.emissiveIntensity]:[0,0,0],ud:Object.keys(m.userData||{}),cast:o.castShadow,add:m.blending===2}})})};
S.airports.groups.forEach((g,i)=>see(g,'ap'+i));S.gfx.scene.children.forEach(o=>{if(o.name==='port'||o.name==='lamp'||o.name==='port2')see(o,o.name)});return [L.length,pics.length]})()"""
try:
    with sync_playwright() as p:
        b = p.chromium.launch(args=['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'])
        c = b.new_context(viewport=dict(width=900, height=600)); route(c); c.add_init_script("try{localStorage.setItem('fs-gfx','high')}catch(e){}")
        g = c.new_page(); g.goto('http://localhost:8895/?now'); g.wait_for_function('window.__sim', timeout=180000); g.wait_for_timeout(2000)
        g.evaluate("__sim.port.wake()"); g.wait_for_timeout(6000)
        n, np_ = g.evaluate(JS); print(n, 'pieces', np_, 'pictures', flush=True)
        blob = bytearray(); meta = []
        for i in range(n):
            m = json.loads(g.evaluate(f"JSON.stringify(__bake[{i}])")); e = {'tag': m['tag'], 'name': m['name'], 'n': m['n'], 'mat': m['mat'], 'ranges': m['ranges']}
            for k in 'PNCURI':
                d = base64.b64decode(m[k]) if m[k] else b''; e[k] = [len(blob), len(d)]; blob += d
            meta.append(e)
        for f in os.listdir(OUT):
            if f.startswith('pic'): os.remove(OUT + '/' + f)
        for i in range(np_):
            d = g.evaluate(f"__pics[{i}]"); open(f'{OUT}/pic{i}.png', 'wb').write(base64.b64decode(d.split(',', 1)[1]))
        json.dump(meta, open(OUT + '/port.json', 'w')); open(OUT + '/port.bin', 'wb').write(blob); print(len(blob) // 1024, 'kB', flush=True)
        b.close()
finally: web.terminate()

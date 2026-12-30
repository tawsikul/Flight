# old and new forest side by side on a real Apple chip. Only for the test branch
import time,sys,base64,json
from selenium import webdriver
OUT=[];t0=time.time()
def log(*a):
    s=f'{time.time()-t0:7.1f} '+' '.join(str(x) for x in a);print(s,flush=True);OUT.append(s);open('out/log.txt','w').write('\n'.join(OUT))
d=webdriver.Safari();d.set_script_timeout(120);d.set_page_load_timeout(120);d.set_window_size(1200,860);B='http://localhost:8123/'
RUN="""const [h,pit,how,pic]=arguments,f=arguments[4];(async()=>{const S=__sim,G=S.gfx.renderer.getContext(),W=await import(location.pathname+'world.js'),q=G.q;S.manual=true;const t00=performance.now();while(S.waiting()&&performance.now()-t00<30000)await new Promise(r=>setTimeout(r,100));
if(!window.__at){S.start('far');S.tick(30);const T=S.trees(),v=new S.THREE.Vector3();S.draw(1/60);S.camera.getWorldDirection(v);let best=[-1];for(let x=-6000;x<=6000;x+=150)for(let z=-6000;z<=6000;z+=150){let n=0,k=0;for(let d=100;d<2300;d+=150)for(const w of [-.45,-.2,0,.2,.45]){n+=T.dense(x+(v.x-v.z*w)*d,z+(v.z+v.x*w)*d);k++}if(n/k>best[0])best=[n/k,x,z]}window.__at=best}
const rw=h<0,[_,x0,z0]=__at;S.start(rw?'runway':'far');S.tick(20);const x=rw?S.s.p[0]:x0,z=rw?S.s.p[2]:z0,y=rw?S.s.p[1]:W.land(x,z)+h;S.look.pitch=pit;S.look.p=pit;S.s.p=[x,y,z];S.draw(1/60);for(let i=0;i<170;i++)S.trees().update(S.camera);S.gfx.off.trees=how==='none';const hide=[];S.trees().group.traverse(o=>{if(!o.geometry)return;const far=o.geometry.isInstancedBufferGeometry&&!o.isInstancedMesh;if(how==='nofar'&&far||how==='nograss'&&0||how==='noclose'&&o.isInstancedMesh||how==='noshape'&&o.renderOrder<-4||how==='onlyshape'&&far&&o.renderOrder>-4)hide.push(o)});
if(how==='nograss'&&S.trees().grass)hide.push(S.trees().grass);const one=()=>{S.s.p=[x,y,z];S.draw(1/60);for(const o of hide)o.visible=false;G.flush();return q.onSubmittedWorkDone()};for(let i=0;i<12;i++)await one();const L=[];for(let i=0;i<40;i++){const t=performance.now();await one();L.push(performance.now()-t)}L.sort((a,b)=>a-b);const n=[];S.trees().group.traverse(o=>{if(o.geometry&&o.visible)n.push(o.isInstancedMesh?o.count:o.geometry.instanceCount)});let u='';
if(pic){S.s.p=[x,y,z];S.draw(1/60);G.flush();const w=G.canvas.width,H=G.canvas.height,row=Math.ceil(w*4/256)*256,b=G.dev.createBuffer({size:row*H,usage:9}),e=G.dev.createCommandEncoder();e.copyTextureToBuffer({texture:G.ctx.getCurrentTexture()},{buffer:b,bytesPerRow:row},[w,H]);q.submit([e.finish()]);await b.mapAsync(1);const P=new Uint8Array(b.getMappedRange()),sw=G.cfmt[0]==='b',o=new Uint8Array(w*H*3);for(let j=0;j<H;j++)for(let i=0;i<w;i++){const a=j*row+i*4,k=(j*w+i)*3;o[k]=P[a+(sw?2:0)];o[k+1]=P[a+1];o[k+2]=P[a+(sw?0:2)]}let s='';for(let i=0;i<o.length;i+=30000)s+=String.fromCharCode(...o.subarray(i,i+30000));u=w+','+H+','+btoa(s)}
for(const o of hide)o.visible=true;S.gfx.off.trees=false;f([+L[20].toFixed(1),+L[2].toFixed(1),+L[36].toFixed(1),n.slice(0,3),[G.canvas.width,G.canvas.height],G.errs.slice(0,2),u])})().catch(e=>f(['E '+e+' '+(e.stack||'').slice(0,300),0,0,0,0,0,'']))"""
try:
    for rnd in range(2):
        for tag,path in (('old','old/'),('new','')):
            d.get(B+'files.json');d.execute_script("localStorage.clear();sessionStorage.clear();localStorage.setItem('fs-engine','gpu');localStorage.setItem('fs-plane','c172');localStorage.setItem('fs-gfx','high')");d.get(B+path+'?nosw'+('&dpr2' if rnd==0 else ''))
            for i in range(90):
                time.sleep(2)
                if d.execute_script("return !!window.__sim"): break
            else: log(tag,'not up',d.execute_script("return (document.getElementById('load')||{}).textContent+' '+localStorage.getItem('fs-engine-why')"))
            log(tag,'up');time.sleep(6);d.execute_script("__sim.menu.hide();__sim.start('far')");time.sleep(8)
            for nm,h,pit in (('low',45,0),('mid',110,0),('high',300,-.32),('runway',-1,0)):
                for how in (('','none') if nm!='runway' else ('','none','nograss'))+(('onlyshape','noclose') if tag=='new' and nm=='low' else ()):
                    r=d.execute_async_script(RUN,h,pit,how,how=='' and rnd<1);log(tag,nm,how or 'all','ms',r[:6])
                    if r[6]:
                        w,H,b=r[6].split(',');open(f'out/{tag}-{nm}.ppm','wb').write(b'P6 %d %d 255\n'%(int(w),int(H))+base64.b64decode(b))
except Exception as e: log('STOP',str(e)[:600])
finally:
    try: d.quit()
    except Exception: pass

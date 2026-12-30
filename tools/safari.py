# Runs the game in a real Safari on a Mac and writes down what happens. Only for the test branch
import time,json,sys,traceback,subprocess,base64,os
from selenium import webdriver
OUT=[];t0=time.time()
def log(*a):
    s=f'{time.time()-t0:7.1f} '+' '.join(str(x) for x in a);print(s,flush=True);OUT.append(s);open('out/log.txt','w').write('\n'.join(OUT))
d=webdriver.Safari();d.set_script_timeout(170);d.set_page_load_timeout(120)
try: d.set_window_size(1200,860)
except Exception as e: log('size',e)
STATE="""const S=window.__sim,L=k=>localStorage.getItem('fs-'+k);let r={why:L('engine-why'),lost:L('engine-lost'),eng:L('engine'),load:(document.getElementById('load')||{}).textContent,say:(document.getElementById('say')||{}).textContent,fps:(document.getElementById('fps')||{}).textContent,wait:(document.getElementById('wait')||{}).className};if(S){const E=S.gfx.renderer.getContext();r.gpu=!!E.isGPU;if(E.isGPU)Object.assign(r,{ready:E.ready.size,late:E.late.length,cold:E.cold||0,coldWhy:E.coldWhy,errs:E.errs.slice(0,4),n:E.count,eye:[E.eye.n,E.eye.good,E.eye.bad],doubt:E.doubt,gms:+E.gms.toFixed(1),sent:E.sentN,done:E.doneN,mem:Math.round(E.mem/1048576),plost:E.lost,reh:E.rehearsed,slices:E.slices,chain:!!E.chain});r.p=S.s.p.map(v=>+v.toFixed(1));r.pl=S.plane().id}return JSON.stringify(r)"""
def state(n=''):
    try: log(n,d.execute_script(STATE))
    except Exception as e: log(n,'EXC',str(e)[:200])
def js(s,n=''):
    try: r=d.execute_script(s);log('ran',n or s[:80],'' if r is None else str(r)[:600])
    except Exception as e: log('EXC',n or s[:80],str(e)[:300])
def slow(n):
    try: log('SLOW',n,d.execute_script("const r=window.__rec?__rec.slow(700):null;return r&&r.of+' batches, last '+r.last+' now '+r.now+'\\n    '+r.list.map(x=>x.join(' | ')).join('\\n    ')"))
    except Exception as e: log('slow EXC',str(e)[:200])
def screen(n):      # the real screen of the Mac
    try: subprocess.run(['screencapture','-x','-t','jpg',f'out/{n}-screen.jpg'],timeout=20)
    except Exception as e: log('screen',str(e)[:120])
GRAB="""const f=arguments[0],S=window.__sim;if(!S)return f('no game');const g=S.gfx.renderer.getContext(),t0=performance.now();
const end=(p,w,h,sw)=>{const W=w>>1,H=h>>1,o=new Uint8Array(W*H*3);for(let y=0;y<H;y++)for(let x=0;x<W;x++){const i=p.at(x*2,y*2),k=(y*W+x)*3;o[k]=p.d[i+(sw?2:0)];o[k+1]=p.d[i+1];o[k+2]=p.d[i+(sw?0:2)]}let s='';for(let i=0;i<o.length;i+=30000)s+=String.fromCharCode(...o.subarray(i,i+30000));S.manual=false;f(W+','+H+','+btoa(s))};
const go=()=>{if(S.waiting()&&performance.now()-t0<60000)return setTimeout(go,100);S.manual=true;requestAnimationFrame(()=>{try{S.draw(1/60);const w=g.canvas.width,h=g.canvas.height;if(g.isGPU){g.flush();const row=Math.ceil(w*4/256)*256,b=g.dev.createBuffer({size:row*h,usage:9}),e=g.dev.createCommandEncoder();e.copyTextureToBuffer({texture:g.ctx.getCurrentTexture()},{buffer:b,bytesPerRow:row},[w,h]);g.q.submit([e.finish()]);b.mapAsync(1).then(()=>end({d:new Uint8Array(b.getMappedRange()),at:(x,y)=>y*row+x*4},w,h,g.cfmt[0]==='b'),x=>{S.manual=false;f('E '+x)})}else{const d=new Uint8Array(w*h*4);g.bindFramebuffer(g.FRAMEBUFFER,null);g.readPixels(0,0,w,h,g.RGBA,g.UNSIGNED_BYTE,d);end({d,at:(x,y)=>((h-1-y)*w+x)*4},w,h,false)}}catch(x){S.manual=false;f('E '+x)}})};go()"""
def grab(n):        # the picture read back from the graphics chip, number by number
    try:
        r=d.execute_async_script(GRAB);q=r.split(',')
        if len(q)==3:
            w,h=int(q[0]),int(q[1]);open(f'out/{n}.ppm','wb').write(b'P6 %d %d 255\n'%(w,h)+base64.b64decode(q[2]))
        else: log('grab',n,r[:200])
    except Exception as e: log('grab',n,str(e)[:200])
def shot(n): screen(n);grab(n)
def wait_game(n):
    up=False
    for i in range(80):
        time.sleep(2.5);state(n)
        try:
            if d.execute_script("return !!window.__sim"): up=True;break
        except Exception: pass
    log(n,'up',up);return up
def mem(n):
    try:
        d.execute_script("window.__m=0;import('./pics.js').then(m=>{const G=__sim.gfx.renderer.getContext();window.__m=[m.SMALL,(G.mem||0)>>20,(G.memTop||0)>>20,'fixed '+(G.fixed||0),'inside the chip '+(typeof GPUTextureUsage!=='undefined'&&GPUTextureUsage.TRANSIENT_ATTACHMENT),(G.errs||[]).slice(0,3),__sim.gfx.renderer.info.memory,G.isGPU?'new engine':'old engine']}).catch(e=>{window.__m=String(e)})");time.sleep(1);log('MEM',n,d.execute_script("return JSON.stringify(window.__m)"))
    except Exception as e: log('MEM',n,str(e)[:200])
B='http://localhost:8123/';WHAT=(sys.argv[1] if len(sys.argv)>1 else 'new,old').split(',')
try:
    d.get(B+'files.json');log(d.execute_script("return navigator.userAgent+' webgpu '+!!navigator.gpu+' '+screen.width+'x'+screen.height+' '+devicePixelRatio"))
    if 'plain' in WHAT:
        for i,u in enumerate(('?k=gl','?k=gpu','?k=gpu&u=1','?k=gpu&a=premultiplied&u=1','?k=gpu&f=rgba8unorm&u=1')):
            d.get(B+'tools/plain.html'+u);time.sleep(4);log('plain',i,u,d.execute_script("return JSON.stringify([window.__p,innerWidth,innerHeight,document.visibilityState,document.hasFocus()])"));screen(f'0-plain{i}')
    TRIP="(async()=>{try{const m=await import('./globe.js'),B=await m.openBook();window.__v=await __sim.visit(B.code('VGHS'),'stand')}catch(e){window.__v=String(e)}})()"
    if 'new' in WHAT:
        d.execute_script("localStorage.clear();sessionStorage.clear();localStorage.setItem('fs-engine','gpu');localStorage.setItem('fs-plane','b77w');localStorage.setItem('fs-gfx','high')")
        d.get(B+'?nosw&rec');wait_game('start');shot('1-menu');slow('1-menu');mem('menu')
        for i in range(4): time.sleep(3);state('menu')
        js("__sim.menu.hide();__sim.start('stand')",'stand')
        for i in range(4): time.sleep(3);state('stand')
        shot('2-stand');js("__sim.view('captain')");time.sleep(7);state('cockpit');shot('3-cockpit')
        js("__sim.start('far');__sim.view('chase')");time.sleep(8);state('air');shot('4-air');slow('air')
        js("(async()=>{try{const m=await import('./globe.js'),B=await m.openBook();window.__v=await __sim.visit(B.code('VGHS'),'stand')}catch(e){window.__v=String(e)}})()",'Dhaka')
        for i in range(10): time.sleep(5);state('Dhaka')
        shot('5-dhaka');slow('Dhaka');mem('Dhaka 777');js("document.getElementById('bPush').click()",'plan');time.sleep(3);screen('6-plan');js("[...document.querySelectorAll('#gmap button')].find(q=>/^Push back/.test(q.textContent)).click()",'push')
        for i in range(8): time.sleep(4);state('push')
        shot('7-push');slow('push')
        js("return JSON.stringify(__sim.gfx.renderer.getContext().late.slice(4).map(t=>JSON.parse(t).n))",'late ones')
        for pl in ('f22','sr71','a225','c172','a388'):
            d.execute_script("localStorage.setItem('fs-plane',arguments[0]);localStorage.setItem('fs-place','')",pl);d.get(B+'?nosw&rec');wait_game(pl)
            js("__sim.menu.hide();__sim.start('stand')",'stand');time.sleep(6);state(pl);grab('8-'+pl+'-stand');js("__sim.view('captain')");time.sleep(6);state(pl);js("__sim.start('far');__sim.view('chase')");time.sleep(8);state(pl);grab('8-'+pl+'-air');mem(pl)
            if pl=='a225':
                js(TRIP,'Dhaka')
                for i in range(9): time.sleep(5);state('Dhaka')
                grab('9-a225-dhaka');mem('Dhaka a225')
    if 'old' in WHAT:
        d.execute_script("localStorage.clear();sessionStorage.clear();localStorage.setItem('fs-plane','b77w');localStorage.setItem('fs-gfx','high')");d.get(B+'?nosw');wait_game('old');time.sleep(3)
        js("__sim.menu.hide();__sim.start('stand')",'stand');time.sleep(5);state('old');grab('0-old-stand');js("__sim.view('captain')");time.sleep(5);state('old');grab('0-old-cockpit');js("__sim.view('chase')");js(TRIP,'Dhaka')
        for i in range(8): time.sleep(5);state('old')
        grab('0-old-dhaka');mem('old engine Dhaka')
except Exception as e: log('STOP',traceback.format_exc()[-600:])
finally:
    try: d.quit()
    except Exception: pass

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
def grab(n):        # the picture read back from the graphics chip
    try:
        r=d.execute_async_script("const f=arguments[0],S=window.__sim;if(!S)return f('no game');const g=S.gfx.renderer.getContext();S.manual=true;const end=u=>{S.manual=false;f(u)};requestAnimationFrame(()=>{try{S.draw(0);(g.isGPU?g.grab('image/jpeg',.85):Promise.resolve(S.gfx.renderer.domElement.toDataURL('image/jpeg',.85))).then(end,e=>end('E '+e))}catch(e){end('E '+e)}});setTimeout(()=>end('no answer'),20000)")
        if r and r.startswith('data:image'): open(f'out/{n}.jpg','wb').write(base64.b64decode(r.split(',')[1]))
        else: log('grab',n,str(r)[:200],d.execute_script("const c=__sim.gfx.renderer.domElement;return JSON.stringify([c.width,c.height,c.clientWidth,c.clientHeight,innerWidth,innerHeight,devicePixelRatio,document.visibilityState,document.getElementById('home').className])"))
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
B='http://localhost:8123/';WHAT=(sys.argv[1] if len(sys.argv)>1 else 'plain,old,new').split(',')
try:
    d.get(B+'files.json');log(d.execute_script("return navigator.userAgent+' webgpu '+!!navigator.gpu+' '+screen.width+'x'+screen.height+' '+devicePixelRatio"))
    if 'plain' in WHAT:
        for i,u in enumerate(('?k=gl','?k=gpu','?k=gpu&u=1','?k=gpu&a=premultiplied&u=1','?k=gpu&f=rgba8unorm&u=1')):
            d.get(B+'tools/plain.html'+u);time.sleep(4);log('plain',i,u,d.execute_script("return JSON.stringify([window.__p,innerWidth,innerHeight,document.visibilityState,document.hasFocus()])"));screen(f'0-plain{i}')
    if 'old' in WHAT:
        d.execute_script("localStorage.clear();sessionStorage.clear();localStorage.setItem('fs-plane','c172');localStorage.setItem('fs-gfx','high')");d.get(B+'?nosw');wait_game('old');time.sleep(3);screen('0-old-menu')
        js("__sim.menu.hide();__sim.start('stand')",'stand');time.sleep(5);state('old');shot('0-old-stand')
    if 'new' in WHAT:
        d.execute_script("localStorage.clear();sessionStorage.clear();localStorage.setItem('fs-engine','gpu');localStorage.setItem('fs-plane','b77w');localStorage.setItem('fs-gfx','high')")
        d.get(B+'?nosw&rec');wait_game('start');shot('1-menu');slow('1-menu')
        for i in range(4): time.sleep(3);state('menu')
        js("__sim.menu.hide();__sim.start('stand')",'stand')
        for i in range(4): time.sleep(3);state('stand')
        shot('2-stand');js("__sim.view('captain')");time.sleep(7);state('cockpit');shot('3-cockpit')
        js("__sim.start('far');__sim.view('chase')");time.sleep(8);state('air');shot('4-air');slow('air')
        js("(async()=>{try{const m=await import('./globe.js'),B=await m.openBook();window.__v=await __sim.visit(B.code('VGHS'),'stand')}catch(e){window.__v=String(e)}})()",'Dhaka')
        for i in range(10): time.sleep(5);state('Dhaka')
        shot('5-dhaka');slow('Dhaka');js("document.getElementById('bPush').click()",'plan');time.sleep(3);screen('6-plan');js("[...document.querySelectorAll('#gmap button')].find(q=>/^Push back/.test(q.textContent)).click()",'push')
        for i in range(8): time.sleep(4);state('push')
        shot('7-push');slow('push')
except Exception as e: log('STOP',traceback.format_exc()[-600:])
finally:
    try: d.quit()
    except Exception: pass

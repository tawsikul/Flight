import time,json,sys,traceback,subprocess,base64
from selenium import webdriver
OUT=[];t0=time.time()
def log(*a):
    s=f'{time.time()-t0:7.1f} '+' '.join(str(x) for x in a);print(s,flush=True);OUT.append(s);open('out/log.txt','w').write('\n'.join(OUT))
d=webdriver.Safari();d.set_script_timeout(170);d.set_page_load_timeout(120)
try: d.set_window_size(1200,860)
except Exception as e: log('size',e)
STATE="""const S=window.__sim,L=k=>localStorage.getItem('fs-'+k);let r={why:L('engine-why'),lost:L('engine-lost'),eng:L('engine'),tr:L('engine-try'),load:(document.getElementById('load')||{}).textContent,say:(document.getElementById('say')||{}).textContent,fps:(document.getElementById('fps')||{}).textContent,wait:(document.getElementById('wait')||{}).className};if(S){const E=S.gfx.renderer.getContext();r.gpu=!!E.isGPU;if(E.isGPU)Object.assign(r,{built:E.builder.report(),ready:E.ready.size,late:E.late.length,cold:E.cold||0,coldWhy:E.coldWhy,errs:E.errs.slice(0,4),n:E.count,eye:[E.eye.n,E.eye.good,E.eye.bad,E.eye.said],doubt:E.doubt,gms:+E.gms.toFixed(1),sent:E.sentN,done:E.doneN,mem:Math.round(E.mem/1048576),plost:E.lost,info:[E.info.vendor,E.info.architecture]});r.p=S.s.p.map(v=>+v.toFixed(1));r.pl=S.plane().id;if(E.isGPU){r.reh=E.rehearsed;r.slices=E.slices;r.chain=!!E.chain}}return JSON.stringify(r)"""
def state(n=''):
    try: log(n,d.execute_script(STATE))
    except Exception as e: log(n,'EXC',str(e)[:200])
def slow(n):
    try: log('SLOW',n,d.execute_script("const r=window.__rec?__rec.slow(400):null;return r&&r.of+' batches, last '+r.last+' now '+r.now+'\\n    '+r.list.map(x=>x.join(' | ')).join('\\n    ')"))
    except Exception as e: log('slow EXC',str(e)[:200])
def js(s,n=''):
    try: r=d.execute_script(s);log('ran',n or s[:80],'' if r is None else str(r)[:600])
    except Exception as e: log('EXC',n or s[:80],str(e)[:300])
def shot(n):
    # the driver's own screenshot leaves the drawing out: the real screen, and the picture read back from the graphics chip
    try: subprocess.run(['screencapture','-x','-t','jpg',f'out/{n}-screen.jpg'],timeout=20)
    except Exception as e: log('screen',str(e)[:120])
    try:
        r=d.execute_async_script("const f=arguments[0],S=window.__sim;if(!S)return f('');const g=S.gfx.renderer.getContext();S.manual=true;requestAnimationFrame(()=>{try{S.draw(0);(g.isGPU?g.grab('image/jpeg',.85):Promise.resolve(S.gfx.renderer.domElement.toDataURL('image/jpeg',.85))).then(u=>{S.manual=false;f(u)},e=>{S.manual=false;f('E '+e)})}catch(e){S.manual=false;f('E '+e)}})")
        if r.startswith('data:'): open(f'out/{n}.jpg','wb').write(base64.b64decode(r.split(',')[1]))
        else: log('grab',n,r[:200])
    except Exception as e: log('grab',n,str(e)[:160])
try:
    B='http://localhost:8123/'
    d.get(B+'files.json');log(d.execute_script("return navigator.userAgent+' webgpu '+!!navigator.gpu+' '+screen.width+'x'+screen.height+' '+devicePixelRatio"))
    try: log('adapter',d.execute_async_script("const f=arguments[0];navigator.gpu.requestAdapter().then(a=>f(a?JSON.stringify([a.info&&a.info.vendor,a.info&&a.info.architecture,a.info&&a.info.description,[...a.features].join(' '),a.limits.maxTextureDimension2D,a.limits.maxBufferSize]):'null'),e=>f('E '+e))"))
    except Exception as e: log('adapter EXC',str(e)[:200])
    for u in ('https://tiles.versatiles.org/tiles/osm/tiles.json','https://tiles.maps.eox.at/','https://tiles.mapterhorn.com/tilejson.json'):
        try: log(u,d.execute_async_script("const f=arguments[1];fetch(arguments[0]).then(r=>f(r.status+' '+r.type),e=>f('E '+e))",u))
        except Exception as e: log(u,str(e)[:120])
    d.get(B+'tools/bench.html')
    for i in range(60):
        time.sleep(2)
        if d.execute_script("return !!(window.__b&&__b.done)"): break
    log('BENCH\n    '+d.execute_script("return __b.L.join('\\n    ')"))
    d.execute_script("localStorage.clear();sessionStorage.clear();localStorage.setItem('fs-engine','gpu');localStorage.setItem('fs-plane','b77w');localStorage.setItem('fs-gfx','high')")
    d.get(B+'?nosw&rec');up=False
    d.execute_script("window.__e=[];addEventListener('error',e=>__e.push(String(e.message)));addEventListener('unhandledrejection',e=>__e.push('rej '+String(e.reason)))")
    for i in range(80):
        time.sleep(2.5);state('start')
        try:
            if d.execute_script("return !!window.__sim"): up=True;break
        except Exception: pass
    log('up',up);shot('1-menu');slow('1-menu')
    for i in range(6): time.sleep(3);state('menu')
    slow('menu')
    js("__sim.menu.hide();__sim.start('stand')",'stand')
    for i in range(6): time.sleep(3);state('stand')
    shot('2-stand');slow('2-stand')
    js("__sim.view('captain')");time.sleep(6);state('cockpit');shot('3-cockpit');slow('3-cockpit')
    js("__sim.start('far');__sim.view('chase')");time.sleep(10);state('air');shot('4-air');slow('4-air')
    js("(async()=>{try{const m=await import('./globe.js'),B=await m.openBook();window.__v=await __sim.visit(B.code('VGHS'),'stand')}catch(e){window.__v=String(e)}})()",'Dhaka')
    for i in range(12): time.sleep(5);state('Dhaka')
    js("return String(window.__v)+' '+JSON.stringify(window.__e)");shot('5-dhaka');slow('5-dhaka')
    js("document.getElementById('bPush').click()",'plan');time.sleep(3);shot('6-plan');js("[...document.querySelectorAll('#gmap button')].find(q=>/^Push back/.test(q.textContent)).click()",'push')
    for i in range(10): time.sleep(4);state('push')
    shot('7-push');slow('7-push');js("return JSON.stringify(window.__e)")
except Exception as e: log('STOP',traceback.format_exc()[-600:])
finally:
    try: d.quit()
    except Exception: pass

import sys;src=open('tools/safari.py').read();exec(src[:src.index("B='http://localhost:8123/';WHAT")])
B='http://localhost:8123/';N=sys.argv[1] if len(sys.argv)>1 else '1'
LATE="const G=__sim.gfx.renderer.getContext();return G.isGPU?JSON.stringify(G.late.slice(4).map(t=>JSON.parse(t).n)):'old'"
def why(): return d.execute_script("return localStorage.getItem('fs-engine-why')")
Q='&practise' if N=='2' else ''
GAP="const G=__sim.gfx.renderer.getContext();if(!window.__gapOn&&G.isGPU){window.__gapOn=1;let n=G.sentN,t=performance.now();window.__gap=0;setInterval(()=>{const now=performance.now();if(G.sentN!==n){n=G.sentN;t=now}else window.__gap=Math.max(window.__gap,now-t)},40)}window.__gap=0"
RD="const G=__sim.gfx.renderer.getContext();return JSON.stringify({stood:Math.round(window.__gap||0),auto:G.autoN||0,autoMs:Math.round(G.autoMs||0),autoTop:Math.round(G.autoTop||0),reh:(G.rehearsed||[]).length,sent:G.sentN,slowest:Math.round(G.slowest||0),errs:G.errs.slice(0,2),wait:document.getElementById('wait').className})"
def once(k,plane,order):
    d.execute_script("localStorage.clear();sessionStorage.clear();localStorage.setItem('fs-engine','gpu');localStorage.setItem('fs-plane',arguments[0]);localStorage.setItem('fs-gfx','high')",plane)
    d.get(B+'?nosw&rec'+Q);n=f'{k} {plane}';up=wait_game('w');time.sleep(2);step='load'
    for step in order:
        if why(): break
        try: d.execute_script(GAP)
        except Exception as e: log('gap',str(e)[:100])
        if step=='stand': d.execute_script("__sim.menu.hide();__sim.start('stand')")
        if step=='far': d.execute_script("__sim.start('far');__sim.view('chase')")
        if step=='cockpit': d.execute_script("__sim.view('captain')")
        if step=='chase': d.execute_script("__sim.view('chase')")
        if step=='night': d.execute_script("__sim.gfx.setTime('night')")
        if step=='hall': d.execute_script("__sim.port.wake()")
        if step in('dhaka','moscow'): d.execute_script(TRIP.replace('VGHS','VGHS' if step=='dhaka' else 'UUEE'));time.sleep(22)
        time.sleep(7)
        try: log('STEP',Q,n,step,d.execute_script(RD))
        except Exception as e: log('STEP',n,step,'EXC',str(e)[:160])
        if step in('dhaka','hall','night') and k<2: grab(f'{k}-{plane}-{step}')
    mem(n);w=why();log('LOOP',Q,n,'->','STOPPED at '+step+': '+w if w else 'fine')
TRIP="(async()=>{try{const m=await import('./globe.js'),B=await m.openBook();window.__v=await __sim.visit(B.code('VGHS'),'stand')}catch(e){window.__v=String(e)}})()"
try:
    d.get(B+'files.json')
    PL=[('b77w',['stand','cockpit','chase','dhaka','cockpit','far','hall','night']),('a225',['stand','dhaka','cockpit','chase','far','moscow','cockpit']),('mig29',['stand','dhaka','far','cockpit','night']),('c172',['dhaka','cockpit','far','moscow'])]
    for k,(p,o) in enumerate(PL):
        try: once(k,p,o)
        except Exception as e: log('EXC',p,str(e)[:300])
except Exception as e: log('STOP',traceback.format_exc()[-600:])
finally:
    try: d.quit()
    except Exception: pass

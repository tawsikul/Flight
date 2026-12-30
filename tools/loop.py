import sys;src=open('tools/safari.py').read();exec(src[:src.index("B='http://localhost:8123/';WHAT")])
B='http://localhost:8123/';N=sys.argv[1] if len(sys.argv)>1 else '1'
LATE="const G=__sim.gfx.renderer.getContext();return G.isGPU?JSON.stringify(G.late.slice(4).map(t=>JSON.parse(t).n)):'old'"
def why(): return d.execute_script("return localStorage.getItem('fs-engine-why')")
def once(k,plane,order):
    d.execute_script("localStorage.clear();sessionStorage.clear();localStorage.setItem('fs-engine','gpu');localStorage.setItem('fs-plane',arguments[0]);localStorage.setItem('fs-gfx','high')",plane)
    d.get(B+'?nosw&rec');n=f'{k} {plane}';up=wait_game('w');state(n);mem(n)
    for step in order:
        if why(): break
        if step=='stand': js("__sim.menu.hide();__sim.start('stand')",'stand')
        if step=='wait': time.sleep(8)
        if step=='far': js("__sim.start('far');__sim.view('chase')",'far')
        if step=='cockpit': js("__sim.view('captain')",'cockpit')
        if step=='dhaka': js(TRIP,'Dhaka');time.sleep(25)
        if step=='hall': js("__sim.port.wake();return !!__sim.port.term",'hall');time.sleep(8)
        time.sleep(5);state(n+' '+step);slow(n+' '+step)
        if step in('dhaka','hall') and k<2: grab(f'{k}-{plane}-{step}')
        if why(): break
    js(LATE,'late');mem(n);w=why();log('LOOP',n,'->','STOPPED at '+step+': '+w if w else 'fine')
TRIP="(async()=>{try{const m=await import('./globe.js'),B=await m.openBook();window.__v=await __sim.visit(B.code('VGHS'),'stand')}catch(e){window.__v=String(e)}})()"
try:
    d.get(B+'files.json')
    if True:
        for u in ('m/b77w-hull.webp',):
            d.get(B+'tools/parts.html?w=squeeze&u='+u)
            for i in range(60):
                time.sleep(1);p=d.execute_script("return window.__p||[]")
                if p and p[-1].startswith('END'): break
            for l in p: log('PART',l)
    PL=[('b77w',['dhaka','hall','cockpit']),('a225',['stand','dhaka','hall','far']),('a225',['dhaka','hall','cockpit','far']),('mig29',['dhaka','hall']),('a225',['dhaka','cockpit','hall'])]
    for k,(p,o) in enumerate(PL):
        try: once(k,p,o)
        except Exception as e: log('EXC',p,str(e)[:300])
except Exception as e: log('STOP',traceback.format_exc()[-600:])
finally:
    try: d.quit()
    except Exception: pass

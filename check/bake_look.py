import subprocess, time, sys, json
from playwright.sync_api import sync_playwright
web = subprocess.Popen(['python3', '-m', 'http.server', '8895'], cwd='/home/claude/flightsim', stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL); time.sleep(1)
def route(c): c.route('**/three.module.min.js', lambda r: r.fulfill(path='/home/claude/flightsim/three.js', content_type='text/javascript', headers={'access-control-allow-origin': '*'}))
JS = """(()=>{const S=__sim,out=[];S.gfx.scene.children.forEach((o,i)=>{let v=0,n=0,mats=new Set();o.traverse(q=>{if(q.isMesh&&q.geometry.attributes.position){v+=q.geometry.attributes.position.count*(q.isInstancedMesh?q.count:1);n++;mats.add(q.material.type+(q.material.userData?':'+Object.keys(q.material.userData).join('.'):''))}});out.push([i,o.name,o.type,o.visible,n,v,[...mats].slice(0,4).join(' '),o.position.toArray().map(x=>Math.round(x))])});return JSON.stringify(out)})()"""
try:
    with sync_playwright() as p:
        b = p.chromium.launch(args=['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'])
        c = b.new_context(viewport=dict(width=900, height=600)); route(c); c.add_init_script("try{localStorage.setItem('fs-gfx','high')}catch(e){}")
        g = c.new_page(); g.goto('http://localhost:8895/?now'); g.wait_for_function('window.__sim', timeout=180000); g.wait_for_timeout(2000)
        print(g.evaluate("(()=>{try{__sim.port.wake();return Object.keys(__sim.port).join(' ')}catch(e){return 'x '+e.message}})()")); g.wait_for_timeout(4000)
        for x in json.loads(g.evaluate(JS)):
            if x[5] > 300: print(x)
        b.close()
finally: web.terminate()

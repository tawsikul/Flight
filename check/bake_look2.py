import subprocess, time, sys, json
from collections import Counter
from playwright.sync_api import sync_playwright
web = subprocess.Popen(['python3', '-m', 'http.server', '8895'], cwd='/home/claude/flightsim', stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL); time.sleep(1)
def route(c): c.route('**/three.module.min.js', lambda r: r.fulfill(path='/home/claude/flightsim/three.js', content_type='text/javascript', headers={'access-control-allow-origin': '*'}))
JS = """(()=>{const S=__sim,out=[];S.gfx.scene.children.forEach(o=>{if(o.name!=='port2'&&o.name!=='lamp')return;o.traverse(q=>{if(!q.isMesh||!q.geometry.attributes.position)return;const m=q.material,g=q.geometry;let vis=true;for(let p=q;p;p=p.parent)if(!p.visible)vis=false;out.push({top:o.name,name:q.name,par:q.parent?q.parent.name:'',inst:q.isInstancedMesh?q.count:0,v:g.attributes.position.count,mat:m.type,ud:Object.keys(m.userData||{}).join('.'),map:!!m.map,tr:m.transparent,attrs:Object.keys(g.attributes).join(','),vis,col:m.color?m.color.getHexString():'',ic:!!q.instanceColor,ro:q.renderOrder,bb:(g.computeBoundingBox(),[g.boundingBox.min.toArray().map(Math.round),g.boundingBox.max.toArray().map(Math.round)]),idx:g.index?g.index.count:0,groups:g.groups.length,cell:g.userData&&g.userData.cell?Object.keys(g.userData.cell).join('.')+':'+(g.userData.cell.length||''):''})})});return JSON.stringify(out)})()"""
try:
    with sync_playwright() as p:
        b = p.chromium.launch(args=['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'])
        c = b.new_context(viewport=dict(width=900, height=600)); route(c); c.add_init_script("try{localStorage.setItem('fs-gfx','high')}catch(e){}")
        g = c.new_page(); g.goto('http://localhost:8895/?now'); g.wait_for_function('window.__sim', timeout=180000); g.wait_for_timeout(2000)
        g.evaluate("__sim.port.wake()"); g.wait_for_timeout(5000)
        L = json.loads(g.evaluate(JS)); print(len(L), 'meshes')
        for x in sorted(L, key=lambda x: -x['v'] * max(1, x['inst']))[:26]: print(x['top'], x['name'], x['v'], x['inst'], x['mat'], x['ud'], x['attrs'], 'vis' if x['vis'] else 'hidden', x['bb'], x['idx'], x['groups'], x['cell'])
        C = Counter(); V = Counter()
        for x in L:
            k = (x['top'], x['mat'], x['ud'], 'map' if x['map'] else '', 'tr' if x['tr'] else '', 'inst' if x['inst'] else '', x['attrs'], 'vis' if x['vis'] else 'hidden'); C[k] += 1; V[k] += x['v'] * max(1, x['inst'])
        for k, n in C.most_common(40): print(n, V[k], k)
        print('names:', Counter((x['name'], x['par']) for x in L).most_common(25))
        b.close()
finally: web.terminate()

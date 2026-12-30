# The real browser game and the Godot game in the same sky, through the live relay: does each see the other?
import subprocess, time, sys, os, json
from playwright.sync_api import sync_playwright
code = 'T' + os.urandom(4).hex().upper()
web = subprocess.Popen(['python3', '-m', 'http.server', '8893'], cwd='/home/claude/flightsim', stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL); time.sleep(1)
def route(c): c.route('**/three.module.min.js', lambda r: r.fulfill(path='/home/claude/flightsim/three.js', content_type='text/javascript', headers={'access-control-allow-origin': '*'})); c.route('**/fonts.googleapis.com/**', lambda r: r.abort())
god = None
try:
    with sync_playwright() as p:
        b = p.chromium.launch(args=['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'])
        c = b.new_context(viewport=dict(width=1150, height=625), has_touch=True, is_mobile=True); route(c); c.add_init_script("try{localStorage.setItem('fs-gfx','low');localStorage.setItem('fs-name','Browser')}catch(e){}")
        g = c.new_page(); g.goto('http://localhost:8893/?now#fly=' + code); g.wait_for_function('window.__sim', timeout=180000)
        g.wait_for_function('__sim.net.online', timeout=30000); print('browser: in the sky', code, 'plane', g.evaluate('__sim.plane().id'), flush=True)
        god = subprocess.Popen(['/home/claude/godot-dl/godot', '--headless', '--path', '/home/claude/fg/game', '--', 'plane=b77w', 'auto=takeoff', 'code=' + code, 'name=Godot One', 'netlog=' + sys.argv[1] if len(sys.argv) > 1 else 'netlog=30', 'noupdate'], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        g.wait_for_function('__sim.net.peers.size > 0', timeout=40000); time.sleep(6)
        a = g.evaluate("(()=>{const [id,d]=[...__sim.net.peers][0],o=__sim.others.get(id);return {plane:d.plane,n:d.n,f:d.f.slice(0,6),thr:d.thr,gear:d.gear,gd:d.gd,far:!!d.far,drawn:o?[o.plane.group.position.x,o.plane.group.position.y,o.plane.group.position.z].map(v=>Math.round(v*10)/10):null,vis:o?o.plane.group.visible:null,name:o?o.name:null,delay:Math.round(__sim.net.tracks.get(id).delay)}})()")
        print('browser sees:', json.dumps(a), flush=True); time.sleep(5)
        a2 = g.evaluate("(()=>{const [id,d]=[...__sim.net.peers][0],o=__sim.others.get(id);return {f:d.f.slice(0,3),drawn:o?[o.plane.group.position.x,o.plane.group.position.y,o.plane.group.position.z].map(v=>Math.round(v*10)/10):null,c:d.c}})()")
        print('5 s later:   ', json.dumps(a2), flush=True)
        g.evaluate("__sim.view('chase')"); g.screenshot(path='/tmp/meet_browser.png')
        out = god.communicate(timeout=60)[0]; print('\n'.join(l for l in out.split('\n') if l.startswith(('friend', 'net:'))))
        b.close()
finally:
    web.terminate()
    if god and god.poll() is None: god.terminate()

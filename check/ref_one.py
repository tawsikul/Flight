# One picture of the browser game after tapping things. args: out.png  selector [selector ...]   (starts on the runway)
import subprocess, time, sys
from playwright.sync_api import sync_playwright
web = subprocess.Popen(['python3', '-m', 'http.server', '8897'], cwd='/home/claude/flightsim', stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL); time.sleep(1)
def route(c): c.route('**/three.module.min.js', lambda r: r.fulfill(path='/home/claude/flightsim/three.js', content_type='text/javascript', headers={'access-control-allow-origin': '*'}))
try:
    with sync_playwright() as p:
        b = p.chromium.launch(args=['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'])
        c = b.new_context(viewport=dict(width=1180, height=820), has_touch=True, is_mobile=True); route(c); c.add_init_script("try{localStorage.setItem('fs-gfx','low')}catch(e){}")
        g = c.new_page(); g.goto('http://localhost:8897/?now'); g.wait_for_function('window.__sim', timeout=180000); g.wait_for_timeout(2500)
        for s in sys.argv[2:]:
            if s.startswith('js:'): g.evaluate(s[3:])
            else: g.tap(s)
            g.wait_for_timeout(600)
        g.screenshot(path=sys.argv[1]); b.close()
finally: web.terminate()

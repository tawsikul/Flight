# The browser game on short final (over the sea at Home) at the times given, to compare the sea with: /tmp/ref_sea_<time>.png
import subprocess, time, sys
from playwright.sync_api import sync_playwright
web = subprocess.Popen(['python3', '-m', 'http.server', '8896'], cwd='/home/claude/flightsim', stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL); time.sleep(1)
try:
    with sync_playwright() as p:
        b = p.chromium.launch(args=['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'])
        c = b.new_context(viewport=dict(width=1180, height=820), has_touch=True, is_mobile=True)
        c.route('**/three.module.min.js', lambda r: r.fulfill(path='/home/claude/flightsim/three.js', content_type='text/javascript', headers={'access-control-allow-origin': '*'})); c.add_init_script("try{localStorage.setItem('fs-gfx','medium')}catch(e){}")
        g = c.new_page(); g.goto('http://localhost:8896/?now'); g.wait_for_function('window.__sim', timeout=180000); g.wait_for_timeout(2500)
        g.evaluate("__sim.start(true)"); g.wait_for_timeout(1500); print(g.evaluate("JSON.stringify([__sim.s.p, __sim.s.v])"))
        for t in sys.argv[1:]:
            g.evaluate(f"__sim.setTime('{t}')"); g.wait_for_timeout(3000); g.evaluate("__sim.start(true); __sim.manual = true"); g.wait_for_timeout(2500); g.screenshot(path=f'/tmp/ref_sea_{t}.png')
        b.close()
finally: web.terminate()

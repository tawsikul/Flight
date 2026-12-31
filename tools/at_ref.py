# The browser game frozen in the air at a spot: at_ref.py name x y z time [time...] -> /tmp/ref_<name>_<time>.png  (heading north)
import subprocess, time, sys
from playwright.sync_api import sync_playwright
web = subprocess.Popen(['python3', '-m', 'http.server', '8896'], cwd='/home/claude/flightsim', stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL); time.sleep(1)
name, x, y, z = sys.argv[1], float(sys.argv[2]), float(sys.argv[3]), float(sys.argv[4])
try:
    with sync_playwright() as p:
        b = p.chromium.launch(args=['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'])
        c = b.new_context(viewport=dict(width=1180, height=820), has_touch=True, is_mobile=True)
        c.route('**/three.module.min.js', lambda r: r.fulfill(path='/home/claude/flightsim/three.js', content_type='text/javascript', headers={'access-control-allow-origin': '*'})); c.add_init_script("try{localStorage.setItem('fs-gfx','medium')}catch(e){}")
        g = c.new_page(); g.goto('http://localhost:8896/?now'); g.wait_for_function('window.__sim', timeout=180000); g.wait_for_timeout(2500)
        for t in sys.argv[5:]:
            g.evaluate(f"__sim.manual = false; __sim.setTime('{t}')"); g.wait_for_timeout(2500); g.evaluate(f"__sim.start(true); __sim.manual = true; __sim.s.p[0]={x}; __sim.s.p[1]={y}; __sim.s.p[2]={z};"); g.wait_for_timeout(4000); g.screenshot(path=f'/tmp/ref_{name}_{t}.png')
        b.close()
finally: web.terminate()

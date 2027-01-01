# The browser game at sunset, dusk and night from the same spot, to compare the Godot game's light with
import subprocess, time, sys
from playwright.sync_api import sync_playwright
from PIL import Image
web = subprocess.Popen(['python3', '-m', 'http.server', '8896'], cwd='/home/claude/flightsim', stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL); time.sleep(1)
def route(c): c.route('**/three.module.min.js', lambda r: r.fulfill(path='/home/claude/flightsim/three.js', content_type='text/javascript', headers={'access-control-allow-origin': '*'}))
try:
    with sync_playwright() as p:
        b = p.chromium.launch(args=['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'])
        c = b.new_context(viewport=dict(width=1180, height=820), has_touch=True, is_mobile=True); route(c); c.add_init_script("try{localStorage.setItem('fs-gfx','medium')}catch(e){}")
        g = c.new_page(); g.goto('http://localhost:8896/?now'); g.wait_for_function('window.__sim', timeout=180000); g.wait_for_timeout(2500)
        im = Image.new('RGB', (1380, 320))
        for i, t in enumerate(sys.argv[1:4]):
            g.evaluate(f"__sim.setTime('{t}')"); g.wait_for_timeout(3500); g.screenshot(path=f'/tmp/ref_t_{t}.png'); im.paste(Image.open(f'/tmp/ref_t_{t}.png').resize((460, 320)), (i * 460, 0))
        im.save('/tmp/ref_times.png'); b.close()
finally: web.terminate()

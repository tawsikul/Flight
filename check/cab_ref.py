# The browser's cabin: cab_ref.py plane,x,y,z,yaw(deg left),up(deg)[,seat] ... -> /tmp/refc_<n>.png
import subprocess, time, sys, math
from playwright.sync_api import sync_playwright
web = subprocess.Popen(['python3', '-m', 'http.server', '8897'], cwd='/home/claude/flightsim', stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL); time.sleep(1)
try:
    with sync_playwright() as p:
        b = p.chromium.launch(args=['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'])
        for n, a in enumerate(sys.argv[1:]):
            q = a.split(','); id = q[0]; x, y, z, yaw, up = map(float, q[1:6]); seat = q[6] if len(q) > 6 else 'null'; c = b.new_context(viewport=dict(width=1180, height=820), has_touch=True, is_mobile=True)
            c.route('**/three.module.min.js', lambda r: r.fulfill(path='/home/claude/flightsim/three.js', content_type='text/javascript', headers={'access-control-allow-origin': '*'})); c.add_init_script(f"try{{localStorage.setItem('fs-gfx','medium');localStorage.setItem('fs-plane','{id}');localStorage.setItem('fs-seen','1')}}catch(e){{}}")
            g = c.new_page(); g.goto('http://localhost:8897/?now'); g.wait_for_function('window.__sim', timeout=180000); g.wait_for_timeout(1500)
            print(g.evaluate(f"""() => {{ const S = __sim, I = S.inside(); I.get(); S.crew.aftNow([{x},{y},{z}],{math.radians(yaw)}); S.look.pitch = {math.radians(up)}; if ({seat} !== null) {{ I.sit(I.cabin.seats[{seat}]); S.look.yaw = {math.radians(-yaw)}; S.look.pitch = {math.radians(up)}; }} return !!I.cabin; }}""")); g.wait_for_timeout(9000); g.screenshot(path=f'/tmp/refc_{n}.png'); c.close()
        b.close()
finally: web.terminate()

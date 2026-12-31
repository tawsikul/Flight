# A picture of the browser game at a real airport. args: out.png ICAO [air]   (tiles come through the local relay)
import subprocess, time, sys, urllib.request
from playwright.sync_api import sync_playwright
web = subprocess.Popen(['python3', '-m', 'http.server', '8897'], cwd='/home/claude/flightsim', stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL); time.sleep(1)
op = urllib.request.build_opener(urllib.request.ProxyHandler({}))
def relay(prefix, cut):
    def f(r):
        try:
            b = op.open('http://127.0.0.1:8123/' + prefix + '/' + r.request.url.split(cut, 1)[1], timeout=60).read(); r.fulfill(body=b, headers={'access-control-allow-origin': '*', 'content-type': 'image/webp' if prefix == 'vt' else 'image/jpeg'})
        except urllib.error.HTTPError as e: r.fulfill(status=404, body=b'', headers={'access-control-allow-origin': '*'})
        except Exception as e: r.abort()
    return f
try:
    with sync_playwright() as p:
        b = p.chromium.launch(args=['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'])
        c = b.new_context(viewport=dict(width=1180, height=820), has_touch=True, is_mobile=True)
        c.route('**/three.module.min.js', lambda r: r.fulfill(path='/home/claude/flightsim/three.js', content_type='text/javascript', headers={'access-control-allow-origin': '*'}))
        c.route('https://tiles.versatiles.org/tiles/**', relay('vt', '/tiles/')); c.route('https://tiles.maps.eox.at/**', relay('eox', '/default/g/')); c.add_init_script("try{localStorage.setItem('fs-gfx','low')}catch(e){}")
        g = c.new_page(); g.goto('http://localhost:8897/?now'); g.wait_for_function('window.__sim', timeout=180000); g.wait_for_timeout(2500)
        air = 'true' if len(sys.argv) > 3 else 'false'
        g.evaluate("async ([code, air]) => { const S = window.__sim, B = await (await import('./globe.js')).openBook(); S.setWeather('clear'); await S.visit(B.code(code), air); }", [sys.argv[2], len(sys.argv) > 3])
        g.wait_for_timeout(15000); print(g.evaluate("() => { const S = window.__sim; return JSON.stringify([S.globe.E.stats, S.s.p.map(v => +v.toFixed(1)), S.att()]) }"))
        g.screenshot(path=sys.argv[1]); b.close()
finally: web.terminate()

# Pictures of the browser game's screens, to copy from
import subprocess, time, sys
from playwright.sync_api import sync_playwright
web = subprocess.Popen(['python3', '-m', 'http.server', '8894'], cwd='/home/claude/flightsim', stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL); time.sleep(1)
def route(c): c.route('**/three.module.min.js', lambda r: r.fulfill(path='/home/claude/flightsim/three.js', content_type='text/javascript', headers={'access-control-allow-origin': '*'}))
W, H = 1180, 820
try:
    with sync_playwright() as p:
        b = p.chromium.launch(args=['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'])
        c = b.new_context(viewport=dict(width=W, height=H), has_touch=True, is_mobile=True); route(c); c.add_init_script("try{localStorage.setItem('fs-gfx','low')}catch(e){}")
        g = c.new_page(); g.goto('http://localhost:8894/'); g.wait_for_function('window.__sim', timeout=180000); g.wait_for_timeout(2500)
        g.screenshot(path='/tmp/ref_home.png')
        g.tap('#hPlane'); g.wait_for_timeout(400); g.screenshot(path='/tmp/ref_pick.png'); g.touchscreen.tap(700, 120); g.wait_for_timeout(300)
        g.tap('#hNet'); g.wait_for_timeout(400); g.screenshot(path='/tmp/ref_pals.png'); g.touchscreen.tap(60, 400); g.wait_for_timeout(300)
        g.tap('#hSet'); g.wait_for_timeout(400); g.screenshot(path='/tmp/ref_set.png'); g.touchscreen.tap(60, 400); g.wait_for_timeout(300)
        g.tap('#hStart'); g.wait_for_timeout(400); g.locator('#pick button', has_text='Runway').first.tap(); g.wait_for_timeout(300)
        g.tap('#hFly'); g.wait_for_function("!__sim.going()"); g.wait_for_timeout(2500); g.screenshot(path='/tmp/ref_fly.png')
        g.tap('#bMenu'); g.wait_for_timeout(500); g.screenshot(path='/tmp/ref_sheet.png'); g.tap('#bGo'); g.wait_for_timeout(300)
        g.tap('#bCam'); g.wait_for_timeout(400); g.screenshot(path='/tmp/ref_cam.png')
        print(g.evaluate("JSON.stringify([...document.querySelectorAll('#strip button')].map(b=>[b.id,b.innerText.replace(/\\n/g,' | '),Math.round(b.getBoundingClientRect().left),Math.round(b.getBoundingClientRect().width),Math.round(b.getBoundingClientRect().height)]))"))
        print(g.evaluate("JSON.stringify(['#colL','#colR','#bar','#stL','#stR','#pw','#under','#bPed','#mid','#bGear'].map(q=>{const r=document.querySelector(q).getBoundingClientRect();return [q,Math.round(r.left),Math.round(r.top),Math.round(r.width),Math.round(r.height)]}))"))
        print(g.evaluate("getComputedStyle(document.documentElement).getPropertyValue('--paper')+'|'+getComputedStyle(document.documentElement).getPropertyValue('--ink2')+'|'+getComputedStyle(document.documentElement).getPropertyValue('--rule')+'|'+getComputedStyle(document.body).fontFamily"))
        b.close()
finally: web.terminate()

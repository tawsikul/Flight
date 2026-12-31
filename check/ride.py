# The real browser game and the Godot game share a plane, through the live relay (tools/ride_check.gd is the other half)
import subprocess, time, os, json
from playwright.sync_api import sync_playwright
code = 'T' + os.urandom(4).hex().upper(); web = subprocess.Popen(['python3', '-m', 'http.server', '8893'], cwd='/home/claude/flightsim', stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL); time.sleep(1); god = None
try:
    with sync_playwright() as p:
        b = p.chromium.launch(args=['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist']); c = b.new_context(viewport=dict(width=360, height=240), has_touch=True, is_mobile=True)
        c.route('**/three.module.min.js', lambda r: r.fulfill(path='/home/claude/flightsim/three.js', content_type='text/javascript', headers={'access-control-allow-origin': '*'})); c.route('**/fonts.googleapis.com/**', lambda r: r.abort()); c.add_init_script("try{localStorage.setItem('fs-gfx','low');localStorage.setItem('fs-name','Browser');localStorage.setItem('fs-plane','c172')}catch(e){}")
        g = c.new_page(); g.on('pageerror', lambda e: print('B error:', str(e)[:200], flush=True)); g.goto('http://localhost:8893/?now#fly=' + code); g.wait_for_function('window.__sim', timeout=180000); g.wait_for_function('__sim.net.online', timeout=30000); g.evaluate("__sim.start(true)")
        g.evaluate("""() => { const S = __sim; window.__log = []; let board = 0, lastRide = 0; setInterval(() => { const e = [...S.net.peers][0]; if (!e) return; const [id, d] = e; if (d.ask && !S.gave()) { S.act.controls(); __log.push('gave the controls'); } if (d.u) __log.push('their stick ' + d.u.slice(0, 3).join(' ') + ' -> my roll input ' + S.inp.roll.toFixed(2)); if (d.ty && !board) { board = 1; __log.push('heard: ' + d.ty[1]); setTimeout(() => { S.board([...S.net.peers][0][0]); __log.push('boarding'); }, 6000); } const r = S.ride(); if (r && r.have) { S.inp.roll = -0.7; } if (r && !lastRide) { lastRide = 1; __log.push('in ' + r.name + ' ' + S.plane().id); } }, 200); }""")
        god = subprocess.Popen(['/home/claude/godot-dl/godot', '--headless', '--path', '/home/claude/fg/game', '-s', 'tools/ride_check.gd', '--', 'sky=' + code, 'noupdate', 'nofade'], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        t = time.time(); shot = False
        while god.poll() is None and time.time() - t < 150: time.sleep(0.7); (g.keyboard.down('ArrowLeft') if g.evaluate('!!(__sim.ride()&&__sim.ride().have)') else g.keyboard.up('ArrowLeft'))
        out = god.communicate(timeout=5)[0] if god.poll() is not None else ''; print('\n'.join(l[:300] for l in out.split('\n') if l.startswith('G:') or 'SCRIPT ERROR' in l or 'res://' in l)); L = g.evaluate('__log'); print('B:', len(L)); print('\n'.join(L[:3] + ['...'] + L[-6:])); b.close()
finally:
    web.terminate()
    if god and god.poll() is None: god.terminate()

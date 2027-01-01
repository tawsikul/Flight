# Opens the web version in real Safari on a Mac and in Safari on an iPad simulator, and writes down what the page says. Only for the test branch godot-safari
import http.server, base64, threading, json, subprocess, time, os, sys
os.makedirs('out', exist_ok=True); LOG = open('out/log.txt', 'w'); T0 = time.time(); last = {}
def log(*a): s = f'{time.time()-T0:7.1f} ' + ' '.join(str(x) for x in a); print(s[:400], flush=True); LOG.write(s + '\n'); LOG.flush()
SPY = '''<script>(()=>{const L=[];for(const k of ['log','warn','error']){const o=console[k];console[k]=(...a)=>{L.push(k+' '+a.map(String).join(' ').slice(0,300));o.apply(console,a)}}
addEventListener('error',e=>L.push('ERR '+e.message));addEventListener('unhandledrejection',e=>L.push('REJ '+e.reason));let n=0,mx=0,l=performance.now();(function f(){const t=performance.now();n++;mx=Math.max(mx,t-l);l=t;requestAnimationFrame(f)})();
let shot=null,last=0;const raf=window.requestAnimationFrame.bind(window);window.requestAnimationFrame=f=>raf(t=>{f(t);const c=document.getElementById('canvas');if(c&&c.width>9&&window.engineName&&performance.now()-last>12000){last=performance.now();try{const k=document.createElement('canvas');k.width=480;k.height=Math.round(480*c.height/c.width);const g=k.getContext('2d',{willReadFrequently:true});g.drawImage(c,0,0,k.width,k.height);const d=g.getImageData(0,0,k.width,k.height).data;let s=0;for(let i=0;i<d.length;i+=40)s+=d[i+1];if(s>0||!shot)shot=[k.toDataURL('image/jpeg',.7),[c.width,c.height,c.clientWidth,c.clientHeight,getComputedStyle(c).display,s/(d.length/40)|0]]}catch(e){L.push('SHOT '+e)}}});
const who=new URLSearchParams(location.search).get('who');setInterval(()=>{const b=JSON.stringify({who,t:performance.now()/1000|0,frames:n,longest:mx|0,engine:window.engineName||null,apart:window.crossOriginIsolated,plat:window.parts&&parts.plat,word:(document.getElementById('word')||{}).textContent,log:L.splice(0,40),shot});shot=null;n=0;mx=0;fetch('/log',{method:'POST',body:b}).catch(()=>{})},5000)})()</script>'''
class H(http.server.SimpleHTTPRequestHandler):
    def __init__(s, *a, **k): super().__init__(*a, directory='web', **k)
    def log_message(s, *a): pass
    def do_POST(s):
        j = json.loads(s.rfile.read(int(s.headers['content-length']))); last[j['who']] = time.time(); g = [x for x in j.pop('log') if 'AudioContext' not in x]; h = j.pop('shot', None);
        if h: open(f"out/{j['who']}-canvas-{j['t']:03d}.jpg", 'wb').write(base64.b64decode(h[0].split(',')[1])); j['canvas'] = h[1]
        log(json.dumps(j)); [log('   ', x) for x in g[:12]]; s.send_response(204); s.end_headers()
    def do_GET(s):
        if s.path.split('?')[0] in ('/', '/index.html'):
            b = open('web/index.html').read().replace('<head>', '<head>' + SPY, 1).encode(); s.send_response(200); s.send_header('content-type', 'text/html'); s.send_header('content-length', str(len(b))); s.end_headers(); s.wfile.write(b); return
        super().do_GET()
threading.Thread(target=http.server.ThreadingHTTPServer(('', 8123), H).serve_forever, daemon=True).start()
def sh(c, t=180):
    try: r = subprocess.run(c, shell=True, capture_output=True, text=True, timeout=t); return (r.stdout + r.stderr).strip()
    except Exception as e: return 'EXC ' + str(e)[:200]
def mem(n): log(n, 'MB:', sh("ps -axo rss,command | grep -i 'webkit\\|Safari' | grep -v grep | sort -rn | head -6 | awk '{printf \"%d %s; \", $1/1024, substr($NF,1,60)}'"))
def run(n, url, op, shot, times=6):
    log('=====', n, url); op(url)
    for i in range(1, times + 1):
        time.sleep(30); sh(shot.replace('NAME', f'out/{n}-{i}.jpg')); mem(n)
B = 'http://localhost:8123/index.html?'
WHAT = sys.argv[1:]
if 'mac' in WHAT:
    mac = lambda u: sh(f"open -a Safari '{u}'"); S = 'screencapture -x -t jpg NAME'
    run('mac-island', B + 'who=mac-island&noupdate&dots=1&shot=900000&plane=b77w&gfx=low&wx=clear', mac, S)
    run('mac-dhaka', B + 'who=mac-dhaka&noupdate&dots=1&shot=900000&plane=c172&gfx=low&wx=clear&webm&earth=VGHS,stand', mac, S); sh('pkill Safari')
if 'ipad' in WHAT:
    L = json.loads(sh('xcrun simctl list devices available -j')); D = [d for k, v in L['devices'].items() if 'iOS' in k for d in v if 'iPad' in d['name']]; log([d['name'] for d in D][:8]); d = D[-1]['udid']; log(D[-1]['name'], sh(f'xcrun simctl boot {d}; xcrun simctl bootstatus {d} -b | tail -1', 400))
    sim = lambda u: log(sh(f"xcrun simctl openurl {d} '{u}'")); S = f'xcrun simctl io {d} screenshot --type=jpeg NAME'
    time.sleep(60)
    run('ipad-plain', 'http://localhost:8123/files.txt', sim, S, 1)
    run('ipad-one', B + 'who=ipad-one&noupdate&dots=1&shot=900000&plane=c172&gfx=low&wx=clear&alone', sim, S, 14)
    run('ipad-many', B + 'who=ipad-many&noupdate&dots=1&shot=900000&plane=c172&gfx=low&wx=clear', sim, S, 14)
    log(sh("log show --last 20m --style compact --predicate 'eventMessage CONTAINS[c] \"jetsam\" OR eventMessage CONTAINS[c] \"memory limit\" OR eventMessage CONTAINS \"WebContent process crash\"' 2>/dev/null | tail -15 | cut -c1-300"))

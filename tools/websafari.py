# Opens the web version in real Safari on a Mac and in Safari on an iPad simulator, and writes down what the page says. Only for the test branch godot-safari
import http.server, base64, threading, json, subprocess, time, os, sys
os.makedirs('out', exist_ok=True); LOG = open('out/log.txt', 'w'); T0 = time.time(); last = {}
def log(*a): s = f'{time.time()-T0:7.1f} ' + ' '.join(str(x) for x in a); print(s[:300], flush=True); LOG.write(s + '\n'); LOG.flush()
SPY = '''<script>(()=>{const L=[];for(const k of ['log','warn','error']){const o=console[k];console[k]=(...a)=>{L.push(k+' '+a.map(String).join(' ').slice(0,900));o.apply(console,a)}}
addEventListener('error',e=>L.push('ERR '+e.message));addEventListener('unhandledrejection',e=>L.push('REJ '+e.reason));let n=0,mx=0,l=performance.now();(function f(){const t=performance.now();n++;mx=Math.max(mx,t-l);l=t;requestAnimationFrame(f)})();
let shot=null,last=0,G=null,err=0;const st={prog:0,progms:0,tex:0,texMB:0,bufMB:0,fb:0};
const gc=HTMLCanvasElement.prototype.getContext;HTMLCanvasElement.prototype.getContext=function(k,o){const g=gc.call(this,k,o);if(g&&/webgl/.test(k)&&this.id==='canvas'&&!G){G=g;L.push('GL '+JSON.stringify(g.getContextAttributes())+' '+g.getParameter(7937)+' maxtex '+g.getParameter(3379));
this.addEventListener('webglcontextlost',e=>{L.push('LOST at '+(performance.now()/1000|0)+' '+(e.statusMessage||'')+' '+JSON.stringify(st));e.stopImmediatePropagation()},true);
const P=Object.getPrototypeOf(g),w=(n,f)=>{const o=g[n].bind(g);g[n]=(...a)=>f(o,a)},tm=(n)=>w(n,(o,a)=>{const t=performance.now(),r=o(...a);st.progms+=performance.now()-t;if(n==='linkProgram')st.prog++;return r});
tm('linkProgram');tm('getProgramParameter');tm('compileShader');tm('getShaderParameter');
w('texStorage2D',(o,a)=>{st.tex++;const C=a[2],bpp=(C===0x8058||C===0x8C43||C===0x8C3A||C===0x8059)?32:C===0x881A?64:C===0x8814?128:(C>=0x9270||C===0x83F3||C===0x8E8C||C>0x93AF)?8:(C===0x83F1||C===0x83F0)?4:16;st.texMB+=a[3]*a[4]*bpp/8e6*1.33;return o(...a)});
w('texImage2D',(o,a)=>{st.tex++;if(a.length>=9)st.texMB+=a[3]*a[4]*4/1e6;return o(...a)});w('compressedTexImage2D',(o,a)=>{st.tex++;st.texMB+=a[3]*a[4]/1e6;return o(...a)});
w('bufferData',(o,a)=>{st.bufMB+=(typeof a[1]==='number'?a[1]:(a[4]||a[1]&&a[1].byteLength||0))/1e6;return o(...a)});
let on=0;const seen=new Map();window.__dbg=()=>{on=1;raf(()=>raf(()=>{on=0;L.push('DBG done '+seen.size)}))};
for(const n of ['drawElements','drawArrays','drawElementsInstanced','drawArraysInstanced'])w(n,(o,a)=>{if(!on)return o(...a);const e0=G.getError();o(...a);const e=G.getError();if(e){const p=G.getParameter(G.CURRENT_PROGRAM);if(seen.has(p))return;seen.set(p,1);if(seen.size>8)return;
const S=[],K=G.getProgramParameter(p,G.ACTIVE_UNIFORMS),T={};for(let i=0;i<K;i++){const u=G.getActiveUniform(p,i);const s={35678:'2D',35679:'3D',35680:'CUBE',35682:'2DS',36289:'2DA',36293:'CUBES',36292:'2DAS',36298:'i2D',36306:'u2D'}[u.type];if(s){const l=G.getUniformLocation(p,u.name),v=G.getUniform(p,l);S.push(u.name+':'+s+'@'+v);}}
const B=[],N=G.getProgramParameter(p,G.ACTIVE_UNIFORM_BLOCKS);for(let i=0;i<N;i++){const z=G.getActiveUniformBlockParameter(p,i,G.UNIFORM_BLOCK_DATA_SIZE),b=G.getActiveUniformBlockParameter(p,i,G.UNIFORM_BLOCK_BINDING),bf=G.getIndexedParameter(G.UNIFORM_BUFFER_BINDING,b),sz=G.getIndexedParameter(G.UNIFORM_BUFFER_SIZE,b),of=G.getIndexedParameter(G.UNIFORM_BUFFER_START,b);let full=-1;if(bf){const c=G.getParameter(G.UNIFORM_BUFFER_BINDING);G.bindBuffer(G.UNIFORM_BUFFER,bf);full=G.getBufferParameter(G.UNIFORM_BUFFER,G.BUFFER_SIZE);G.bindBuffer(G.UNIFORM_BUFFER,c)}B.push(G.getActiveUniformBlockName(p,i)+' need '+z+' bound '+b+' buf '+full+' range '+of+'+'+sz)}
G.validateProgram(p);const src=G.getAttachedShaders(p);L.push('BAD '+n+' '+a.join()+' err '+e0+'>'+e+' valid '+G.getProgramParameter(p,G.VALIDATE_STATUS)+' '+G.getProgramInfoLog(p));L.push('  samplers '+S.length+' '+S.join(' ').slice(0,900));L.push('  blocks '+B.join(' | '));L.push('  link '+G.getProgramParameter(p,G.LINK_STATUS)+' shaders '+(src||[]).length+' fbo '+G.checkFramebufferStatus(G.DRAW_FRAMEBUFFER).toString(16))}});
L.push('UNITS '+g.getParameter(34930)+' all '+g.getParameter(35661)+' ubo '+g.getParameter(35376)+' fragvec '+g.getParameter(36349)+' ub '+g.getParameter(35373)+' comps '+g.getParameter(35379)+' vary '+g.getParameter(36348));
const gerr=g.getError.bind(g);w('linkProgram2'in g?'linkProgram2':'validateProgram',(o,a)=>o(...a));
w('checkFramebufferStatus',(o,a)=>{const r=o(...a);if(r!==36053){st.fb++;if(st.fb<6)L.push('FB '+r.toString(16))}return r})}return g};
const raf=window.requestAnimationFrame.bind(window);window.requestAnimationFrame=f=>raf(t=>{f(t);if(G&&window.engineName&&performance.now()>45000&&!window.__did){window.__did=1;__dbg()}if(G&&window.engineName&&performance.now()-last>20000){last=performance.now();try{const e=G.getError();if(e){err++;if(err<5)L.push('GLERR '+e)}const W=G.drawingBufferWidth,H=G.drawingBufferHeight,rb=G.getParameter(G.READ_FRAMEBUFFER_BINDING),pb=G.getParameter(G.PIXEL_PACK_BUFFER_BINDING);G.bindFramebuffer(G.READ_FRAMEBUFFER,null);G.bindBuffer(G.PIXEL_PACK_BUFFER,null);const d=new Uint8Array(W*H*4);G.readPixels(0,0,W,H,G.RGBA,G.UNSIGNED_BYTE,d);G.bindFramebuffer(G.READ_FRAMEBUFFER,rb);G.bindBuffer(G.PIXEL_PACK_BUFFER,pb);
const w=W>>1,h=H>>1,k=document.createElement('canvas');k.width=w;k.height=h;const c=k.getContext('2d'),I=c.createImageData(w,h);let s=0,al=0;for(let y=0;y<h;y++)for(let x=0;x<w;x++){const i=((H-1-y*2)*W+x*2)*4,j=(y*w+x)*4;I.data[j]=d[i];I.data[j+1]=d[i+1];I.data[j+2]=d[i+2];I.data[j+3]=255;s+=d[i+1];al+=d[i+3]}c.putImageData(I,0,0);let b='';const q=I.data;for(let i=0;i<q.length;i+=4)b+=String.fromCharCode(q[i],q[i+1],q[i+2]);shot=[btoa(b),[w,h,W,H,'green',s/(w*h)|0,'alpha',al/(w*h)|0]]}catch(e){L.push('SHOT '+e)}}});
const who=new URLSearchParams(location.search).get('who');setInterval(()=>{const b=JSON.stringify({who,t:performance.now()/1000|0,frames:n,longest:mx|0,engine:window.engineName||null,apart:window.crossOriginIsolated,plat:window.parts&&parts.plat,word:(document.getElementById('word')||{}).textContent,log:L.splice(0,300),st:JSON.stringify(st),shade:JSON.stringify(window.shade||0),shot});shot=null;n=0;mx=0;fetch('/log',{method:'POST',body:b}).catch(()=>{})},5000)})()</script>'''
class H(http.server.SimpleHTTPRequestHandler):
    def __init__(s, *a, **k): super().__init__(*a, directory='web', **k)
    def log_message(s, *a): pass
    def do_POST(s):
        j = json.loads(s.rfile.read(int(s.headers['content-length']))); last[j['who']] = time.time(); g = [x for x in j.pop('log') if 'AudioContext' not in x]; h = j.pop('shot', None);
        if h: open(f"out/{j['who']}-canvas-{j['t']:03d}.ppm", 'wb').write(b'P6 %d %d 255\n' % (h[1][0], h[1][1]) + base64.b64decode(h[0])); j['canvas'] = h[1]
        log(json.dumps(j)); [log('   ', x) for x in g[:200]]; s.send_response(204); s.end_headers()
    def do_GET(s):
        if s.path == '/control':
            b = b'''<!DOCTYPE html><body style="margin:0;background:#33472f;color:#fff;font:20px sans-serif"><canvas id=a width=300 height=300></canvas> <canvas id=b width=300 height=300></canvas> <canvas id=c width=300 height=300></canvas><p>2d red, webgl green, webgl kept blue</p><script>const A=a.getContext('2d');A.fillStyle='red';A.fillRect(0,0,300,300);for(const [n,o,k] of [['b',{},[0,1,0,1]],['c',{preserveDrawingBuffer:true,alpha:false},[0,0,1,1]]]){const g=document.getElementById(n).getContext('webgl2',o);(function f(){g.clearColor(...k);g.clear(16384);requestAnimationFrame(f)})()}</script>'''; s.send_response(200); s.send_header('content-type', 'text/html'); s.send_header('content-length', str(len(b))); s.end_headers(); s.wfile.write(b); return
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
    log(sh('system_profiler SPDisplaysDataType | head -20'))
    for n, q in [('warm', 'noupdate&dots=1&plane=b77w&gfx=medium&wx=clear&shot=900000')] + [(x + str(k), 'noupdate&dots=1&shot=900000&plane=b77w&gfx=medium&wx=clear' + y) for k in (1, 2) for x, y in (('new', ''), ('old', '&norec'))]:
        run(n, B + 'who=' + n + '&' + q, mac, S, 5 if n == 'dhaka' else 3); sh('pkill Safari'); time.sleep(4)
if 'ipad' in WHAT:
    L = json.loads(sh('xcrun simctl list devices available -j')); D = [d for k, v in L['devices'].items() if 'iOS' in k for d in v if 'iPad' in d['name']]; log([d['name'] for d in D][:8]); d = D[-1]['udid']; log(D[-1]['name'], sh(f'xcrun simctl boot {d}; xcrun simctl bootstatus {d} -b | tail -1', 400))
    sim = lambda u: log(sh(f"xcrun simctl openurl {d} '{u}'")); S = f'xcrun simctl io {d} screenshot --type=jpeg NAME'
    time.sleep(60)
    run('ipad-plain', 'http://localhost:8123/files.txt', sim, S, 1)
    run('ipad-one', B + 'who=ipad-one&noupdate&dots=1&shot=900000&plane=c172&gfx=low&wx=clear&alone', sim, S, 14)
    run('ipad-many', B + 'who=ipad-many&noupdate&dots=1&shot=900000&plane=c172&gfx=low&wx=clear', sim, S, 14)
    log(sh("log show --last 20m --style compact --predicate 'eventMessage CONTAINS[c] \"jetsam\" OR eventMessage CONTAINS[c] \"memory limit\" OR eventMessage CONTAINS \"WebContent process crash\"' 2>/dev/null | tail -15 | cut -c1-300"))

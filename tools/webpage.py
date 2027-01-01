# webpage.py GAME OUT: puts the two engines' settings (many.html, one.html, made by the two Web exports) into the one page, index.html
import re, sys, os, json
G, W = sys.argv[1:3]; t = open(os.path.join(G, 'tools/shell.html')).read(); head = ''
for n in ('many', 'one'):
    h = open(os.path.join(W, n + '.html')).read(); c = re.search(r'/\*cfg\*/(\{.*?\})/\*end\*/', h, re.S).group(1); j = json.loads(c); j['ensureCrossOriginIsolationHeaders'] = False
    j['fileSizes'] = {('one.pck' if k.endswith('.pck') else k): v for k, v in j['fileSizes'].items()}; t = t.replace('/*%s*/null' % n, json.dumps(j)); m = re.search(r'/\*head\*/(.*?)/\*end\*/', h, re.S); head = m.group(1) if m else head
    os.remove(os.path.join(W, n + '.html'))
open(os.path.join(W, 'index.html'), 'w').write(t.replace('$GODOT_HEAD_INCLUDE', re.sub(r'many|one(?=\.)', 'one', head))); open(os.path.join(W, 'apart.js'), 'w').write(open(os.path.join(G, 'tools/apart.js')).read())
if os.path.exists(os.path.join(W, 'many.pck')): os.remove(os.path.join(W, 'many.pck'))
s = os.path.join(G, 'tools/shaders.gz')
if os.path.exists(s): open(os.path.join(W, 'shaders.gz'), 'wb').write(open(s, 'rb').read())
print('page ready')

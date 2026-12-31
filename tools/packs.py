#!/usr/bin/env python3
# Cuts the game into parts ("packs") so an installed app only has to fetch the parts that changed.
#   packs.py prepare <game dir>             writes build.json (what is inside an app built now) and adds one export preset per part and platform
#   packs.py list <game dir>                prints "<preset> <file name>" for every part and platform
#   packs.py manifest <game dir> <pack dir> writes <pack dir>/manifest.json from the packs that are there
import sys, os, json, hashlib, glob, re, time
PLATS = {'ios': 'iOS', 'android': 'Android', 'windows': 'Windows Desktop', 'linux': 'Linux'}
RAW = ('.bin', '.md', '.surf')                      # files Godot does not know as resources: named in the include filter
SHELL = 1; ENGINE = '4.8'

def groups(G):
    files = [os.path.relpath(os.path.join(d, f), G).replace('\\', '/') for d, _, fs in os.walk(G) for f in fs]
    files = [f for f in files if not f.startswith(('.godot/', 'build/', 'tools/')) and not f.endswith(('.import', '.uid')) and f not in ('build.json', 'boot.gd', 'boot.tscn', 'project.godot', 'export_presets.cfg', 'icon.png')]
    planes = sorted(os.path.basename(f)[:-4] for f in files if re.fullmatch(r'planes/[a-z0-9]+\.glb', f)); g = {}
    for f in sorted(files):
        if f.startswith('data/'): k = 'data'
        elif f.startswith(('src/', 'ui/', 'shaders/')) or f in ('main.tscn', 'CREDITS.md'): k = 'code'
        elif f.startswith('tex/'): k = 'tex'
        elif f.startswith('snd/'): k = 'snd'
        elif f.startswith('models/'): k = 'models'
        elif f.startswith('people/'): k = 'people'
        elif f.startswith('pits/'): k = 'pits'
        elif f.startswith('cabins/'): k = 'cabins'
        elif f.startswith('planes/'):
            b = os.path.basename(f); own = [p for p in planes if b.startswith(p + '.') or b.startswith(p + '-')]
            k = 'plane-' + max(own, key=len) if own else 'planes-common'
        else: k = 'code'
        g.setdefault(k, []).append(f)
    order = [k for k in ('tex', 'snd', 'models', 'people', 'pits', 'cabins', 'data', 'planes-common') if k in g] + sorted(k for k in g if k.startswith('plane-')) + ['code']
    seed = ENGINE + open(os.path.join(G, 'project.godot')).read().split('[importer_defaults]')[-1]
    H = {}
    for k in order:
        h = hashlib.sha1(seed.encode())
        for f in g[k]: h.update(f.encode()); h.update(hashlib.sha1(open(os.path.join(G, f), 'rb').read()).digest())
        H[k] = h.hexdigest()[:10]
    return g, order, H

def prepare(G):
    g, order, H = groups(G); json.dump({'groups': H, 'shell': SHELL}, open(os.path.join(G, 'build.json'), 'w'))
    p = os.path.join(G, 'export_presets.cfg'); s = open(p).read(); s = s.split('\n; ---- packs')[0].rstrip('\n') + '\n'; n = len(re.findall(r'(?m)^\[preset\.\d+\]$', s)); out = ['\n; ---- packs (made by tools/packs.py, do not edit)\n']
    for pl, name in PLATS.items():
        for k in order:
            res = [f for f in g[k] if not f.endswith(RAW)]; raw = [f for f in g[k] if f.endswith(RAW)]
            out.append(f'''
[preset.{n}]

name="pack-{pl}-{k}"
platform="{name}"
runnable=false
dedicated_server=false
custom_features=""
export_filter="resources"
export_files=PackedStringArray({", ".join('"res://' + f + '"' for f in res)})
include_filter="{",".join(raw)}"
exclude_filter=""
export_path=""
script_export_mode=2

[preset.{n}.options]

texture_format/s3tc_bptc={"true" if pl in ("windows", "linux") else "false"}
texture_format/etc2_astc={"false" if pl in ("windows", "linux") else "true"}
binary_format/architecture="{"x86_64" if pl in ("windows", "linux") else "arm64"}"
architectures/arm64=true
architectures/arm64-v8a=true
''')
            n += 1
    open(p, 'w').write(s + ''.join(out)); print(len(order), 'parts:', ' '.join(f'{k}={H[k]}' for k in order))

def listing(G, want=None):
    g, order, H = groups(G)
    for pl in PLATS:
        if want and pl not in want: continue
        for k in order: print(f'pack-{pl}-{k} {k}-{pl}-{H[k]}.pck')

def manifest(G, D):
    g, order, H = groups(G); M = {'shell': SHELL, 'engine': ENGINE, 'built': time.strftime('%Y-%m-%d %H:%M UTC', time.gmtime()), 'order': order, 'groups': {}}
    have = dict((l.split()[0], int(l.split()[1])) for l in open(os.path.join(D, 'have-sizes.txt'))) if os.path.exists(os.path.join(D, 'have-sizes.txt')) else {}
    for k in order:
        size = {}
        for pl in PLATS:
            n = f'{k}-{pl}-{H[k]}.pck'; f = os.path.join(D, n)
            if os.path.exists(f): size[pl] = os.path.getsize(f)
            elif n in have: size[pl] = have[n]
        M['groups'][k] = {'hash': H[k], 'size': size}
    json.dump(M, open(os.path.join(D, 'manifest.json'), 'w')); print('manifest:', sum(len(v['size']) for v in M['groups'].values()), 'packs')

if __name__ == '__main__':
    c = sys.argv[1]
    if c == 'prepare': prepare(sys.argv[2])
    elif c == 'list': listing(sys.argv[2], sys.argv[3:] or None)
    elif c == 'manifest': manifest(sys.argv[2], sys.argv[3])

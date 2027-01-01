# passengers, step 3: one picture for all, every part laid into its own corner of it, a near and a far shape -> game/people/pax.glb + tex/pax.webp
import json, base64, struct, subprocess, numpy as np, cv2; from PIL import Image
M = json.load(open('/tmp/pax/meta.json')); ids = sorted(M); S = 2048; AT = np.zeros((S, S, 4), np.uint8); AT[..., 3] = 255; G = '/home/claude/fg/game/people/'
CELL = dict(face=(0, 0, 320, 512), skin=(320, 0, 256, 256), hair=(320, 256, 256, 256), suit=(576, 0, 384, 512), shoe=(960, 0, 64, 128), eye=(960, 128, 64, 64), brow=(960, 192, 64, 64))
FACE = (.63, .17, .98, .88)      # where the face lies in the skin's picture
def body(m, n):      # only what is seen stays in the picture: face, neck, hands and bare arms. Everything under the clothes becomes one plain skin colour
    im = np.asarray(Image.open(m['skin']).convert('RGB').resize((2048, 2048), Image.LANCZOS)).copy(); use = np.zeros((2048, 2048), np.uint8)
    for q in json.load(open(f'/tmp/pax/b/{n}_0.json')):
        if q['mat'] == 'skin': U = (dec(q['uv'], np.float32).reshape(-1, 2) * 2048).astype(np.int32); [cv2.fillConvexPoly(use, U[t], 1) for t in dec(q['i'], np.int32).reshape(-1, 3)]
    use = cv2.dilate(use, np.ones((9, 9), np.uint8)); Y, X = np.mgrid[0:2048, 0:2048] / 2048; use[(X < .63) & (Y < .80)] = 0; plain = np.median(im[int(.25 * 2048):int(.35 * 2048), int(.66 * 2048):int(.72 * 2048)].reshape(-1, 3), 0); im[use == 0] = plain; return im
NEAR = dict(face=1500, skin=900, hair=1500, suit=1500, shoe=260, eye=90, brow=70); FAR = dict(face=170, skin=110, hair=200, suit=260, shoe=40)
dec = lambda s, t: np.frombuffer(base64.b64decode(s), t)
def cloth(path, kind):
    a = np.asarray(Image.open(path).convert('RGB').resize((1024, 1024), Image.LANCZOS)).astype(np.float32); h = cv2.cvtColor((a / 255).astype(np.float32), cv2.COLOR_RGB2HSV); tint = np.zeros((1024, 1024), np.float32); Y, X = np.mgrid[0:1024, 0:1024] / 1024
    zone = {'outfit_female_casualsuit01': (Y < .42) | (X > .72) & (Y < .87), 'outfit_male_casualsuit04': (Y < .40) | (X > .72) & (Y < .5), 'outfit_male_casualsuit02': (Y < .41) | (X > .78)}.get(kind)
    if zone is not None:      # a plain shirt: the sign on the chest and the coloured edges go, the folds stay
        blue = (h[..., 0] > 195) & (h[..., 0] < 232) & (h[..., 1] > .45); lum = a @ np.array([.3, .59, .11], np.float32); odd = (~blue & zone).astype(np.uint8); inside = cv2.morphologyEx((blue & zone).astype(np.uint8), cv2.MORPH_CLOSE, np.ones((61, 61), np.uint8)); hole = cv2.dilate(odd & inside, np.ones((7, 7), np.uint8)); g = cv2.inpaint(np.clip(lum, 0, 255).astype(np.uint8), hole, 7, cv2.INPAINT_TELEA).astype(np.float32)
        base = np.median(g[(inside > 0) & (hole == 0)]); base2 = cv2.GaussianBlur(g, (0, 0), 30); g = np.clip(g / base, .55, 1.15) * 205; z = zone & (cv2.dilate(inside, np.ones((9, 9), np.uint8)) > 0); a[z] = g[z][:, None]; a[zone & ~z] = 205; tint[zone] = 1
    elif kind in ('outfit_female_elegantsuit01', 'outfit_male_casualsuit03'):      # striped shirt: light cloth with quiet stripes
        st = (h[..., 1] > .35) & ((h[..., 0] > 320) | (h[..., 0] < 20)); near = cv2.dilate(st.astype(np.uint8), np.ones((25, 25), np.uint8)) > 0; jean = (h[..., 0] > 190) & (h[..., 0] < 230) & (h[..., 1] > .25); z = near & ~jean; g = 212 - cv2.GaussianBlur(st.astype(np.float32), (0, 0), 1.0) * 60; a[z] = g[z][:, None]; tint[z] = 1
    a = np.clip(a, 0, 255); return np.dstack([a, 255 - 127 * tint]).astype(np.uint8)
def put(x, y, w, h, im): AT[y:y + h, x:x + w] = cv2.resize(im, (w, h), interpolation=cv2.INTER_AREA)
OFF = {}
for n, i in enumerate(ids):
    ox, oy = (n % 2) * 1024, (n // 2) * 512; OFF[i] = (ox, oy); m = M[i]
    sk = body(m, i); sk = np.dstack([sk, np.full(sk.shape[:2], 255, np.uint8)])
    for k, (x, y, w, h) in CELL.items():
        if k == 'face': im = sk[int(FACE[1] * 2048):int(FACE[3] * 2048), int(FACE[0] * 2048):int(FACE[2] * 2048)]
        elif k == 'skin': im = sk
        elif k == 'suit': im = cloth(m['suit'], m['kind'])
        else:
            q = Image.open(m[k]).convert('RGBA'); im = np.asarray(q.resize((1024, 1024), Image.LANCZOS)).copy()
            if k == 'hair':
                al = im[..., 3].copy(); rgb = im[..., :3].astype(np.float32); w0 = (al > 128).astype(np.float32); b1 = cv2.GaussianBlur(rgb * w0[..., None], (0, 0), 12); b2 = cv2.GaussianBlur(w0, (0, 0), 12)[..., None] + 1e-3; rgb = np.where(al[..., None] > 128, rgb, b1 / b2); rgb = np.repeat(rgb.mean(-1, keepdims=True), 3, -1) * 1.6 if i == 'p5' else rgb; im = np.dstack([np.clip(rgb * np.array(m['tint']) * 1.7 + 6, 0, 255), al]).astype(np.uint8)
            elif k == 'brow': im = np.dstack([np.clip(im[..., :3] * .45, 0, 255), im[..., 3]]).astype(np.uint8)
            else: im[..., 3] = 255
        put(ox + x, oy + y, w, h, im)
Image.fromarray(AT).save(G + 'tex/pax.webp', quality=88, method=6, exact=True); Image.fromarray(AT[..., :3]).resize((1024, 1024)).save('/tmp/paxatlas.jpg')
def simp(P, N, U, I, want, err, far):
    if len(I) <= want: return P, N, U, I
    f = '/tmp/simp2.bin'; open(f, 'wb').write(struct.pack('ii', len(P), I.size) + np.concatenate([P, N, U], 1).astype(np.float32).tobytes() + I.astype(np.uint32).tobytes()); subprocess.check_call(['node', '/home/claude/models/node/simp2.mjs', f, str(want), str(err), '1' if far else '']); J = np.fromfile(f + '.out', np.uint32); u, inv = np.unique(J, return_inverse=True); return P[u], N[u], U[u], inv.reshape(-1, 3).astype(np.uint32)
buf = bytearray(); views = []; acc = []; meshes = []; nodes = []
def add(a, kind, ct, tg, mm=False, norm=False):
    while len(buf) % 4: buf.append(0)
    r = a.tobytes(); views.append(dict(buffer=0, byteOffset=len(buf), byteLength=len(r), target=tg)); buf.extend(r); e = dict(bufferView=len(views) - 1, componentType=ct, count=len(a), type=kind)
    if norm: e['normalized'] = True
    if mm: e['min'] = a.min(0).tolist(); e['max'] = a.max(0).tolist()
    acc.append(e); return len(acc) - 1
for i in ids:
    for v in (0, 1):
        D = json.load(open(f'/tmp/pax/b/{i}_{v}.json'))
        for lod, T in (('hi', NEAR), ('lo', FAR)):
            Ps, Ns, Us, Cs, Is = [], [], [], [], []; n = 0
            J = []
            for m in D:
                P = dec(m['p'], np.float32).reshape(-1, 3); N = dec(m['n'], np.float32).reshape(-1, 3); U = dec(m['uv'], np.float32).reshape(-1, 2); I = dec(m['i'], np.int32).reshape(-1, 3).astype(np.uint32)
                if m['mat'] != 'skin': J.append((m['mat'], P, N, U, I)); continue
                c = U[I].mean(1); f = (c[:, 0] > FACE[0]) & (c[:, 1] > FACE[1]) & (c[:, 1] < FACE[3]) & (P[I][..., 1].max(1) > -.32); mouth = ((c[:, 0] < .16) & (c[:, 1] > .34) & (c[:, 1] < .48)) | ((c[:, 0] > .70) & (c[:, 1] > .84)) | ((c[:, 0] > .24) & (c[:, 0] < .46) & (c[:, 1] > .62) & (c[:, 1] < .83) & (P[I][..., 1].mean(1) > -.25))
                for nm, s in (('face', f & ~mouth), ('skin', ~f & ~mouth)):
                    if not s.any(): continue
                    u, inv = np.unique(I[s], return_inverse=True); V = U[u]; V = (V - [FACE[0], FACE[1]]) / [FACE[2] - FACE[0], FACE[3] - FACE[1]] if nm == 'face' else V; J.append((nm, P[u], N[u], V, inv.reshape(-1, 3).astype(np.uint32)))
            for tag, P, N, U, I in J:
                if tag not in T: continue
                P, N, U, I = simp(P, N, U, I, T[tag], .02 if lod == 'hi' else .2, lod == 'lo' and tag != 'suit')
                x, y, w, h = CELL[tag]; ox, oy = OFF[i]; U = np.clip(U, 0, 1); U = np.stack([(ox + x + 1.5 + U[:, 0] * (w - 3)) / S, (oy + y + 1.5 + U[:, 1] * (h - 3)) / S], 1)
                Ps.append(P); Ns.append(N); Us.append(U); hb = np.clip((P[:, 1] + .45 * P[:, 2] - .045) / .02, 0, 1) * (tag == 'face'); Cs.append(np.tile(np.array([[255 * (tag == 'suit'), 255 * (tag in ('hair', 'brow')), 255 * (tag in ('skin', 'face')), 255]], np.uint8), (len(P), 1))); Cs[-1][:, 3] = np.round(255 * (1 - hb)); Is.append(I + n); n += len(P)
            P, N, U, C, I = (np.concatenate(z) for z in (Ps, Ns, Us, Cs, Is)); at = dict(POSITION=add(P.astype(np.float32), 'VEC3', 5126, 34962, True), NORMAL=add(N.astype(np.float32), 'VEC3', 5126, 34962), TEXCOORD_0=add(U.astype(np.float32), 'VEC2', 5126, 34962), COLOR_0=add(C, 'VEC4', 5121, 34962, False, True))
            nm = f'{i}_{v}_{lod}'; meshes.append(dict(name=nm, primitives=[dict(attributes=at, indices=add(I.astype(np.uint32).reshape(-1), 'SCALAR', 5125, 34963))])); nodes.append(dict(name=nm, mesh=len(meshes) - 1)); print(nm, len(P), 'corners', len(I), 'triangles')
g = dict(asset=dict(version='2.0'), scene=0, scenes=[dict(nodes=list(range(len(nodes))))], nodes=nodes, meshes=meshes, accessors=acc, bufferViews=views, buffers=[dict(byteLength=len(buf))]); js = json.dumps(g, separators=(',', ':')).encode(); js += b' ' * (-len(js) % 4); buf += b'\0' * (-len(buf) % 4)
open(G + 'pax.glb', 'wb').write(struct.pack('<III', 0x46546C67, 2, 28 + len(js) + len(buf)) + struct.pack('<II', len(js), 0x4E4F534A) + js + struct.pack('<II', len(buf), 0x004E4942) + buf)

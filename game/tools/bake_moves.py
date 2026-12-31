# Takes recorded movements (Quaternius' Universal Animation Library, CC0) and writes them for OUR pilots' skeleton:
#   python3 -I tools/bake_moves.py LIBRARY.glb  ->  data/moves.json + data/moves.bin
# For every picture of a movement and every bone: how the bone is turned (in the body's own space, our bones' rest = no turn), plus where the hips are.
# Our people face -z with their left at -x; the library faces +z: everything is turned half round. Arms: the library rests with arms straight out,
# ours rest with arms hanging at an angle, so each limb gets one fixed turn (A) that lays our rest direction on the library's.
import json, struct, sys, numpy as np
SRC = sys.argv[1]; FPS = 30
CLIPS = {'idle': 'Idle_Loop', 'walk': 'Walk_Loop', 'formal': 'Walk_Formal_Loop', 'jog': 'Jog_Fwd_Loop', 'sprint': 'Sprint_Loop'}
MAP = [('hips', 'DEF-hips', None), ('spine', 'DEF-spine.001', None), ('chest', 'DEF-spine.003', None), ('neck', 'DEF-neck', None), ('head', 'DEF-head', None)]
for s, S in (('L', '.L'), ('R', '.R')):
    MAP += [('clav' + s, 'DEF-shoulder' + S, 'arm' + s), ('arm' + s, 'DEF-upper_arm' + S, 'fore' + s), ('fore' + s, 'DEF-forearm' + S, 'hand' + s), ('hand' + s, 'DEF-hand' + S, '=fore' + s),
            ('leg' + s, 'DEF-thigh' + S, 'shin' + s), ('shin' + s, 'DEF-shin' + S, 'foot' + s), ('foot' + s, 'DEF-foot' + S, 'toe' + s), ('toe' + s, 'DEF-toe' + S, '=foot' + s)]
SRC_CHILD = {'DEF-shoulder': 'DEF-upper_arm', 'DEF-upper_arm': 'DEF-forearm', 'DEF-forearm': 'DEF-hand', 'DEF-thigh': 'DEF-shin', 'DEF-shin': 'DEF-foot', 'DEF-foot': 'DEF-toe'}
def qmul(a, b): ax, ay, az, aw = a; bx, by, bz, bw = b; return np.array([aw * bx + ax * bw + ay * bz - az * by, aw * by - ax * bz + ay * bw + az * bx, aw * bz + ax * by - ay * bx + az * bw, aw * bw - ax * bx - ay * by - az * bz])
def qinv(a): return np.array([-a[0], -a[1], -a[2], a[3]])
def qrot(q, v): u = q[:3]; return v + 2 * np.cross(u, np.cross(u, v) + q[3] * v)
def arc(a, b):      # the shortest turn that lays direction a on direction b
    a = a / np.linalg.norm(a); b = b / np.linalg.norm(b); c = np.cross(a, b); w = 1 + a @ b
    if w < 1e-6: return np.array([0, 0, 1.0, 0])
    q = np.array([c[0], c[1], c[2], w]); return q / np.linalg.norm(q)
d = open(SRC, 'rb').read(); jl = struct.unpack('<I', d[12:16])[0]; J = json.loads(d[20:20 + jl]); bin0 = 20 + jl + 8; N = J['nodes']; par = {}
for i, n in enumerate(N):
    for c in n.get('children', []): par[c] = i
by = {n.get('name'): i for i, n in enumerate(N)}
def acc(i):
    a = J['accessors'][i]; v = J['bufferViews'][a['bufferView']]; n = {'SCALAR': 1, 'VEC3': 3, 'VEC4': 4}[a['type']]; return np.frombuffer(d, '<f4', a['count'] * n, bin0 + v.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, n).astype(np.float64)
restT = [np.array(n.get('translation', [0, 0, 0]), float) for n in N]; restR = [np.array(n.get('rotation', [0, 0, 0, 1]), float) for n in N]; restS = [np.array(n.get('scale', [1, 1, 1]), float) for n in N]
order = []
def walk(i):
    order.append(i)
    for c in N[i].get('children', []): walk(c)
for i in range(len(N)):
    if i not in par: walk(i)
def world(T, R):      # where every node is and how it is turned, from the turns and shifts along the chain
    GP = [None] * len(N); GQ = [None] * len(N); GS = [None] * len(N)
    for i in order:
        if i in par: p = par[i]; GQ[i] = qmul(GQ[p], R[i]); GS[i] = GS[p] * restS[i]; GP[i] = GP[p] + qrot(GQ[p], T[i] * GS[p])
        else: GQ[i] = R[i]; GS[i] = restS[i]; GP[i] = T[i]
    return GP, GQ
flip = lambda v: np.array([-v[0], v[1], -v[2]]); qflip = lambda q: np.array([-q[0], q[1], -q[2], q[3]])
RP, RQ = world(restT, restR)
# The true rest of each bone is the pose the skin was bound in (the file's own bind matrices), not whatever pose the file happens to open in
def mquat(m):
    m = m / np.cbrt(abs(np.linalg.det(m))); tr = m[0, 0] + m[1, 1] + m[2, 2]
    if tr > 0: s = np.sqrt(tr + 1) * 2; q = [(m[2, 1] - m[1, 2]) / s, (m[0, 2] - m[2, 0]) / s, (m[1, 0] - m[0, 1]) / s, s / 4]
    elif m[0, 0] > m[1, 1] and m[0, 0] > m[2, 2]: s = np.sqrt(1 + m[0, 0] - m[1, 1] - m[2, 2]) * 2; q = [s / 4, (m[0, 1] + m[1, 0]) / s, (m[0, 2] + m[2, 0]) / s, (m[2, 1] - m[1, 2]) / s]
    elif m[1, 1] > m[2, 2]: s = np.sqrt(1 + m[1, 1] - m[0, 0] - m[2, 2]) * 2; q = [(m[0, 1] + m[1, 0]) / s, s / 4, (m[1, 2] + m[2, 1]) / s, (m[0, 2] - m[2, 0]) / s]
    else: s = np.sqrt(1 + m[2, 2] - m[0, 0] - m[1, 1]) * 2; q = [(m[0, 2] + m[2, 0]) / s, (m[1, 2] + m[2, 1]) / s, s / 4, (m[1, 0] - m[0, 1]) / s]
    q = np.array(q); return q / np.linalg.norm(q)
sk = J['skins'][0]; a = J['accessors'][sk['inverseBindMatrices']]; v = J['bufferViews'][a['bufferView']]; ibm = np.frombuffer(d, '<f4', a['count'] * 16, bin0 + v.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, 4, 4).astype(np.float64)
turned = 0.0
for k, jn in enumerate(sk['joints']):
    b = np.linalg.inv(ibm[k].T); q = mquat(b[:3, :3]); turned = max(turned, 2 * np.degrees(np.arccos(min(1.0, abs(q @ RQ[jn]))))); RQ[jn] = q; RP[jn] = b[:3, 3]
print('the file opens up to %.0f degrees away from its bound pose' % turned)
ours = {b['name']: np.array(b['p'], float) for b in json.load(open('people/man-ga.json'))['bones']}
A = {}
for o, s, child in MAP:
    if child is None or child.startswith('='): continue
    base = s.rsplit('.', 1)[0]; sc = SRC_CHILD[base] + '.' + s.rsplit('.', 1)[1]; flat = np.array([1.0, 0.0 if o.startswith('foot') else 1.0, 1.0]); A[o] = arc((ours[child] - ours[o]) * flat, flip(RP[by[sc]] - RP[by[s]]) * flat)      # a sole flat at rest stays flat: feet are only turned sideways
for o, s, child in MAP:
    if child is None: A[o] = np.array([0, 0, 0, 1.0])
    elif child.startswith('='): A[o] = A[child[1:]]
kh = ours['hips'][1] / RP[by['DEF-hips']][1]; out = bytearray(); head = {'fps': FPS, 'bones': [m[0] for m in MAP], 'clips': {}}
for key, name in CLIPS.items():
    an = [a for a in J['animations'] if a['name'] == name][0]; ch = []; dur = 0.0
    for c in an['channels']:
        s = an['samplers'][c['sampler']]; t = acc(s['input'])[:, 0]; v = acc(s['output']); dur = max(dur, t[-1]); ch.append((c['target']['node'], c['target']['path'], t, v))
    n = max(2, int(round(dur * FPS))); rows = []; feet = []
    for f in range(n):
        tt = f / n * dur; T = [x.copy() for x in restT]; R = [x.copy() for x in restR]
        for node, path, t, v in ch:
            i = int(np.clip(np.searchsorted(t, tt) - 1, 0, len(t) - 2)); k = 0.0 if t[i + 1] == t[i] else float(np.clip((tt - t[i]) / (t[i + 1] - t[i]), 0, 1))
            if path == 'rotation': a = v[i]; b = v[i + 1]; b = -b if a @ b < 0 else b; q = a + (b - a) * k; R[node] = q / np.linalg.norm(q)
            elif path == 'translation': T[node] = v[i] + (v[i + 1] - v[i]) * k
        GP, GQ = world(T, R); hp = flip(GP[by['DEF-hips']] - RP[by['DEF-hips']]) * kh; row = [hp[0], hp[1], hp[2]]
        for o, s, child in MAP: q = qmul(qflip(qmul(GQ[by[s]], qinv(RQ[by[s]]))), A[o]); row += list(q / np.linalg.norm(q))
        rows.append(row); feet.append([flip(GP[by['DEF-foot.L']]) * kh, flip(GP[by['DEF-foot.R']]) * kh])
    rows = np.array(rows, np.float32); rows[:, 0] -= rows[:, 0].mean(); rows[:, 2] -= rows[:, 2].mean(); feet = np.array(feet)
    # how fast this movement really walks: the foot on the ground slides back under the body at walking speed
    sp = []
    for side in (0, 1):
        ymin = feet[:, side, 1].min()
        for f in range(n):
            g = (f + 1) % n; vz = (feet[g, side, 2] - feet[f, side, 2]) * FPS
            if feet[f, side, 1] < ymin + 0.03 and feet[g, side, 1] < ymin + 0.03 and vz > 0.05: sp.append(vz)
    lowest = float(feet[:, :, 1].min()); firstL = int(np.argmin(feet[:, 0, 2]))
    head['clips'][key] = {'n': n, 'dur': round(float(dur), 4), 'speed': round(float(np.median(sp)) if sp else 0.0, 3), 'at': len(out) // 4, 'low': round(lowest, 4), 'front_l': round(firstL / n, 3)}; out += rows.tobytes(); print(key, name, head['clips'][key])
open('data/moves.bin', 'wb').write(out); json.dump(head, open('data/moves.json', 'w'), separators=(',', ':')); print('bones', len(MAP), 'bytes', len(out))

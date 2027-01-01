# Gives the pilots an athletic build: python3 tools/bulk.py SRC_DIR DST_DIR
# Every point of the clothes and the neck is pushed away from the bone it hangs on: upper arms, shoulders, chest and back, neck, thighs and calves
# grow; waist, wrists, ankles, hands, head and feet stay. The skeleton is not touched, so every movement works as before.
import json, struct, sys, numpy as np
SRC, DST = sys.argv[1], sys.argv[2]
def seg(p, a, b):      # closest point on the bone from a to b, and how far along it (0..1)
    ab = b - a; t = np.clip(((p - a) @ ab) / (ab @ ab), 0, 1); return a + t[:, None] * ab, t
for outfit in ('ga', 'jet', 'cap'):
    d = bytearray(open('%s/man-%s.glb' % (SRC, outfit), 'rb').read()); jl = struct.unpack('<I', d[12:16])[0]; J = json.loads(d[20:20 + jl]); bin0 = 20 + jl + 8
    B = {b['name']: np.array(b['p'], np.float64) for b in json.load(open('people/man-%s.json' % outfit))['bones']}
    names = [J['nodes'][n]['name'] for n in J['skins'][0]['joints']]
    def acc(i):
        a = J['accessors'][i]; v = J['bufferViews'][a['bufferView']]; o = bin0 + v.get('byteOffset', 0) + a.get('byteOffset', 0); n = {'VEC3': 3, 'VEC4': 4}[a['type']]; t = {5126: '<f4', 5121: 'u1', 5123: '<u2'}[a['componentType']]
        return a, o, np.frombuffer(d, t, a['count'] * n, o).reshape(-1, n).copy(), t
    for m in J['meshes']:
        part = m['name'].split('__')[0]
        if part not in ('suit', 'head'): continue
        for pr in m['primitives']:
            a, o, P, t = acc(pr['attributes']['POSITION']); _, _, JN, _ = acc(pr['attributes']['JOINTS_0']); _, _, W, _ = acc(pr['attributes']['WEIGHTS_0']); P = P.astype(np.float64); D = np.zeros_like(P)
            for side in 'LR':
                def w(n): return W[np.arange(len(P))[:, None], :][:, 0, :] * 0 if False else (W * (JN == names.index(n + side))).sum(1) if (n + side) in names else np.zeros(len(P))
                q, tt = seg(P, B['arm' + side], B['fore' + side]); D += w('arm')[:, None] * (0.44 * (0.6 + 0.4 * np.sin(np.pi * tt)))[:, None] * (P - q)
                c = B['arm' + side]; D += w('sho')[:, None] * (0.36 * (P - c) + np.array([(-1 if side == 'L' else 1) * 0.026 * np.sign(-B['armL'][0]), 0.006, 0]))
                q, tt = seg(P, B['fore' + side], B['hand' + side]); kf = 0.32 * (1 - tt) ** 1.2; D += (w('fore') + w('twi'))[:, None] * kf[:, None] * (P - q)
                q, tt = seg(P, B['leg' + side], B['shin' + side]); D += w('leg')[:, None] * (0.17 * 4 * tt * (1 - tt))[:, None] * (P - q)
                q, tt = seg(P, B['shin' + side], B['foot' + side]); D += w('shin')[:, None] * (0.20 * np.sin(np.pi * np.clip(tt * 1.6, 0, 1)))[:, None] * (P - q)
                cc = B['chest']; D += w('clav')[:, None] * (P - np.array([cc[0], 0, cc[2]])) * np.array([0.15, 0.0, 0.10]) + w('clav')[:, None] * np.array([0, 0.012, 0])
            def wc(n): return (W * (JN == names.index(n))).sum(1)
            cc = B['chest']; up = np.clip((P[:, 1] - B['chest'][1]) / (B['neck'][1] - B['chest'][1]), 0, 1); D += wc('chest')[:, None] * (P - np.array([cc[0], 0, cc[2]])) * np.array([0.17, 0.0, 0.15]) * (0.25 + 0.75 * up)[:, None]
            D += wc('spine')[:, None] * (P - np.array([cc[0], 0, cc[2]])) * np.array([-0.05, 0.0, -0.07]); D += wc('hips')[:, None] * (P - np.array([cc[0], 0, cc[2]])) * np.array([-0.02, 0.0, -0.05])
            q, tt = seg(P, B['neck'], B['head']); D += wc('neck')[:, None] * 0.24 * (P - q) * np.array([1, 0, 1])
            D[:, 1] *= 0.4 if part == 'suit' else 1.0      # the clothes grow outwards, not up and down
            P2 = (P + D).astype(np.float32); d[o:o + P2.nbytes] = P2.tobytes(); a['min'] = [float(x) for x in P2.min(0)]; a['max'] = [float(x) for x in P2.max(0)]
            print(outfit, m['name'], 'moved up to %.1f cm' % (np.abs(D).max() * 100))
    js = json.dumps(J, separators=(',', ':')).encode(); js += b' ' * ((4 - len(js) % 4) % 4); binl = struct.unpack('<I', d[20 + jl:24 + jl])[0]; body = bytes(d[20 + jl:20 + jl + 8 + binl])
    out = b'glTF' + struct.pack('<II', 2, 12 + 8 + len(js) + len(body)) + struct.pack('<I', len(js)) + b'JSON' + js + body; open('%s/man-%s.glb' % (DST, outfit), 'wb').write(out)

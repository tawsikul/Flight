# Passengers for the airliner cabins: men and women from the CC0 MakeHuman data (shapes, clothes, hair), step 1: body + clothes with a skeleton -> /tmp/pax/man-p<i>.json
import re, sys, numpy as np, json; from PIL import Image, ImageFilter; import cv2
SRC = open('/home/claude/fg/tools/person_strong.py').read(); a = SRC.index('SHAPE=['); b = SRC.index('for n,w in(SHAPE)'); c = SRC.index("if __name__=='__main__':")
MIXES = dict(asian=(.15, .75, .10), south=(.45, .35, .20), cauc=(.90, .05, .05), afr=(.08, .07, .85))
def shape(sex, age, mix, weight, height, extra=()):
    m = MIXES[mix]; g = 'female' if sex == 'f' else 'male'; S = []; w = min(1, abs(weight)); hv = 'maxweight' if weight > 0 else 'minweight'
    S += [('macrodetails/universal-%s-%s-averagemuscle-averageweight' % (g, age), 1 - w), ('macrodetails/universal-%s-%s-averagemuscle-%s' % (g, age, hv), w)] + [('macrodetails/%s-%s-%s' % (k, g, age), v) for k, v in zip(('caucasian', 'asian', 'african'), m)]
    S += [('macrodetails/height/%s-%s-averagemuscle-averageweight-%s' % (g, age, 'maxheight' if height > 0 else 'minheight'), abs(height)), ('macrodetails/proportions/%s-%s-averagemuscle-averageweight-idealproportions' % (g, age), .6)]
    if sex == 'f': S += [('breast/female-%s-averagemuscle-averageweight-averagecup-averagefirmness' % age, 1.0)]
    return S + list(extra)
P = [dict(id='p0', s=shape('f', 'young', 'south', .05, -.15), skin='young_asian_female', suit='outfit_female_casualsuit01', shoe='shoes_shoes06', hair='hair_bob01', tint=(.42, .36, .36)),
     dict(id='p1', s=shape('m', 'young', 'south', .05, -.2), skin='young_asian_male', suit='outfit_male_casualsuit04', shoe='shoes_shoes01', hair='hair_short04', tint=(.8, .75, .72)),
     dict(id='p2', s=shape('f', 'middleage' if False else 'old', 'cauc', .25, -.2) if False else shape('f', 'young', 'cauc', .15, -.2), skin='middleage_caucasian_female', suit='outfit_female_elegantsuit01', shoe='shoes_shoes06', hair='hair_ponytail01', tint=(.75, .65, .6)),
     dict(id='p3', s=shape('m', 'young', 'asian', .30, -.15), skin='middleage_asian_male', suit='outfit_male_casualsuit03', shoe='shoes_shoes01', hair='hair_short02', tint=(.5, .45, .42)),
     dict(id='p4', s=shape('m', 'old', 'cauc', .25, -.1), skin='old_caucasian_male', suit='outfit_male_elegantsuit01', shoe='shoes_shoes01', hair='hair_short01', tint=(1.9, 1.9, 1.9)),
     dict(id='p5', s=shape('f', 'young', 'afr', .1, -.3), skin='young_african_female', suit='outfit_female_casualsuit01', shoe='shoes_shoes06', hair='hair_elvs_reverse_french_braid_bun', tint=(.40, .34, .32)),
     dict(id='p6', s=shape('m', 'young', 'afr', .1, -.35), skin='young_african_male', suit='outfit_male_casualsuit02', shoe='shoes_shoes01', hair='hair_short03', tint=(.4, .36, .34))]
only = sys.argv[1:] or [p['id'] for p in P]; META = {}
for q in P:
    if q['id'] not in only: continue
    ns = {'__name__': 'pax', '__file__': '/home/claude/fg/tools/person_strong.py'}; ns['_S'] = q['s']; code = SRC[:a] + 'SHAPE=_S\n' + SRC[b:c]; exec(compile(code, 'person_strong', 'exec'), ns); ns['OUT'] = '/tmp/pax/'
    V, W, G, cloth, piece, tris, simp, BA = (ns[k] for k in ('V', 'W', 'G', 'cloth', 'piece', 'tris', 'simp', 'BA')); TX = ns['TX']
    suit, g1 = cloth('proxies/%s.pack' % q['suit'], 'suit', .30); shoe, g2 = cloth('proxies/%s.pack' % q['shoe'], 'shoe', .25); hair, _ = cloth('proxies/%s.pack' % q['hair'], 'hair', .5); eye, _ = cloth('proxies/eyes_low-poly.pack', 'eye'); brow, _ = cloth('proxies/eyebrows_eyebrow001.pack', 'brow'); gone = g1 | g2
    fv = BA['faceVerts'].reshape(-1, 4); fu = BA['faceUVs'].reshape(-1, 4); k = (fv.max(1) < 13380) & ~np.array([all(x in gone for x in f) for f in fv]); cy = G(V)[fv].mean(1); H = G(V[:13380]).max(0)[1]; L = []
    for nm, sel, r in (('head', cy[:, 1] > H * .80, .42), ('skin', cy[:, 1] <= H * .80, .30)):
        z = k & sel; I, U = tris([4] * int(z.sum()), fv[z].reshape(-1), fu[z].reshape(-1)); m = simp(piece('skin', V, W, I, U, BA['uvs'].reshape(-1, 2)), r); m['tag'] = nm; L.append(m)
    L += [eye, brow, hair, suit, shoe]; ns['write']('man-' + q['id'], L, {n: dict(rough=.7) for n in ('skin', 'eye', 'brow', 'hair', 'suit', 'shoe')}); print(q['id'], 'height %.2f' % H, {m['tag'] if 'tag' in m else m['mat']: len(m['I']) for m in L}, flush=True)
    import os
    f = lambda n: next(TX + n + e for e in ('.png', '.jpg') if os.path.exists(TX + n + e)); shoes = 'outfit_' + q['shoe'].split('_')[1]
    META[q['id']] = dict(skin=f('skin_' + q['skin'] + '_bare'), eye=f('eyes_darkbrown'), brow=f('eyebrows_eyebrow001'), hair=f(q['hair']), suit=f(q['suit']), shoe=f(shoes), tint=q['tint'], kind=q['suit'])
json.dump(META, open('/tmp/pax/meta.json', 'w'))

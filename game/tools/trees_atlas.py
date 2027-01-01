# Puts the pictures from tools/bake_trees.gd together into the two sheets the far trees are drawn from:
#   models/tex/tree-far.webp  (colours + where the tree is, 4096 x 2730)   models/tex/tree-farn.webp (surface directions)
# Per tree a column of 682: the view from the side (b) on top, the view from the front (a) under it, the view from above at the bottom.
import json, sys, numpy as np
from PIL import Image, ImageFilter
SRC = '/tmp/trees/'; OUT = sys.argv[1] if len(sys.argv) > 1 else '/home/claude/fg/game/models/tex/'
W, H, CW = 4096, 2730, 682
col = np.zeros((H, W, 4), np.float32); nrm = np.zeros((H, W, 3), np.float32); nrm[:] = (0.5, 0.5, 1.0)
def fill(rgb, a, n=28):      # carry the colours out over the empty part, so no dark edge shows when the picture is drawn small
    rgb = rgb.copy(); m = (a > 0.02).astype(np.float32)
    for _ in range(n):
        im = Image.fromarray((np.clip(rgb * m[..., None], 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.BoxBlur(2)); mm = Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.BoxBlur(2))
        b = np.asarray(im, np.float32) / 255; w = np.asarray(mm, np.float32) / 255; new = b / np.maximum(w[..., None], 1e-4); grow = (m < 0.5) & (w > 0.01); rgb[grow] = new[grow]; m[grow] = 1
    return rgb
for k in range(6):
    for view, y0, hh in (('b', 0, 1024), ('a', 1024, 1024), ('top', 2050, 680)):
        c = Image.open(SRC + 'k%d_%s_col.png' % (k, view)).convert('RGBA').resize((CW - 4, hh), Image.LANCZOS); n = Image.open(SRC + 'k%d_%s_nrm.png' % (k, view)).convert('RGB').resize((CW - 4, hh), Image.LANCZOS); d = Image.open(SRC + 'k%d_%s_dep.png' % (k, view)).convert('L').resize((CW - 4, hh), Image.LANCZOS)
        c = np.asarray(c, np.float32) / 255; a = c[..., 3]; rgb = c[..., :3] / np.maximum(a[..., None], 0.04) if False else c[..., :3]; n = np.asarray(n, np.float32) / 255
        # what lies deeper in the crown than its surroundings is darker: the shade inside a tree
        dd = np.asarray(d, np.float32) / 255; near = np.asarray(Image.fromarray((np.where(a > 0.3, dd, 1.0) * 255).astype(np.uint8)).filter(ImageFilter.MinFilter(9)).filter(ImageFilter.GaussianBlur(7)), np.float32) / 255
        ao = np.clip(1.0 - (dd - near) * 3.2, 0.42, 1.0); rgb = rgb * (0.80 + 0.28 * ao[..., None])
        # a fuller crown: the real models are winter-thin when every twig is cut out exactly, and from the air a wood must close
        if view != 'top' or True:
            soft = np.asarray(Image.fromarray((a * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(2.6)), np.float32) / 255; a = np.clip(np.maximum(a, soft * 2.1), 0, 1)
        # only the solid middle of each leaf keeps its own colour: towards its edge the picture darkens into the empty background, and that showed as
        # black rims round every tree. A touch greener too: these models are olive, the island's woods are fresh.
        a0 = np.asarray(c[..., 3]); rgb = fill(np.clip(rgb * np.array([0.80, 0.90, 0.84], np.float32), 0, 1), np.where(a0 > 0.6, 1.0, 0.0)); n = fill(n, np.where(a0 > 0.6, 1.0, 0.0))
        col[y0:y0 + hh, k * CW + 2:k * CW + CW - 2, :3] = rgb; col[y0:y0 + hh, k * CW + 2:k * CW + CW - 2, 3] = a; nrm[y0:y0 + hh, k * CW + 2:k * CW + CW - 2] = n
Image.fromarray((np.clip(col, 0, 1) * 255).astype(np.uint8), 'RGBA').save(OUT + 'tree-far.webp', quality=90, method=6)
Image.fromarray((np.clip(nrm, 0, 1) * 255).astype(np.uint8), 'RGB').save(OUT + 'tree-farn.webp', quality=88, method=6)
s = json.load(open(SRC + 'sheet.json')); print('KIND for treefar.gdshader: ' + ', '.join('vec3(%.1f, %.2f, %.2f)' % (s[str(k)]['height'], s[str(k)]['half'], s[str(k)]['top']) for k in range(6)))
print('KIND for forest.gd: ' + str([[s[str(k)]['height'], s[str(k)]['half']] for k in range(6)]))

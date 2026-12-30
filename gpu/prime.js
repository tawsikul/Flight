// Hands the pictures (textures) of a scene to the graphics chip in small portions and waits for each to be finished.
// Safari ends its graphics process when a batch of work is not finished 3 seconds after it was sent, so one huge first picture is dangerous
const KEYS = ['map', 'normalMap', 'roughnessMap', 'metalnessMap', 'aoMap', 'emissiveMap', 'alphaMap', 'bumpMap', 'lightMap', 'clearcoatNormalMap', 'transmissionMap'];
const size = t => { const i = Array.isArray(t.image) ? t.image[0] : t.image; if (!i || i.complete === false) return null; const w = i.width || i.videoWidth || 0, h = i.height || i.videoHeight || 0; return w && h ? [w, h, Array.isArray(t.image) ? 6 : i.depth || 1] : null; };
// what the next picture needs and the chip does not have yet
export function pending(renderer, root) {
  const P = renderer.properties, seen = new Set(), out = [], mats = new Set(); let mb = 0;
  const add = t => {
    if (!t || !t.isTexture || seen.has(t)) return; seen.add(t); if (t.isRenderTargetTexture || t.isVideoTexture || t.isFramebufferTexture || t.version < 1) return; const q = P.get(t); if (q.__version === t.version) return;
    const s = size(t); if (!s) return; const m = s[0] * s[1] * s[2] * (t.isCompressedTexture ? 1.34 : 4 * (t.generateMipmaps ? 1.34 : 1)) / 1048576; mb += m; out.push([t, m, t.generateMipmaps ? s[2] * (Math.floor(Math.log2(Math.max(s[0], s[1]))) + 1) : 1]);
  };
  root.traverseVisible(o => { const m = o.material; if (!m) return; for (const a of Array.isArray(m) ? m : [m]) if (!mats.has(a)) { mats.add(a); for (const k of KEYS) add(a[k]); const u = P.get(a).uniforms || a.uniforms; if (u) for (const k in u) { const v = u[k] && u[k].value; if (v) { if (v.isTexture) add(v); else if (Array.isArray(v) && v[0] && v[0].isTexture) v.forEach(add); } } } });
  return { list: out, mb };
}
export async function prime(renderer, engine, L, say) {
  let mb = 0, passes = 0, n = 0; const all = L.reduce((a, q) => a + q[1], 0) || 1; let did = 0;
  for (const [t, m, p] of L) {
    if (engine.lost) return; if (n && (mb + m > 24 || passes + p > 90)) { await engine.idle(); mb = passes = n = 0; if (say) say(did / all); }
    try { renderer.initTexture(t); } catch (e) { engine.note('a picture: ' + (e.message || e)); } mb += m; passes += p; did += m; n++;
  }
  await engine.idle();
}

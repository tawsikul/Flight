// Works beside the game: fetches a picture, unpacks it dot for dot (through a tiny WebGL sheet, because an ordinary canvas would spoil see-through dots) and squeezes it
import { squeeze } from './squeeze.js';
let gl = null, fb = null;
let why = '';
function sheet(im, way) {
  if (!gl || gl.isContextLost()) { gl = new OffscreenCanvas(4, 4).getContext('webgl2'); if (!gl) throw Error('no sheet'); fb = gl.createFramebuffer(); }
  const w = im.width, h = im.height, t = gl.createTexture(); while (gl.getError()) { /* old news */ } gl.bindTexture(gl.TEXTURE_2D, t); gl.pixelStorei(gl.UNPACK_COLORSPACE_CONVERSION_WEBGL, gl.NONE); gl.pixelStorei(gl.UNPACK_PREMULTIPLY_ALPHA_WEBGL, false); gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR); if (way) { gl.texStorage2D(gl.TEXTURE_2D, 1, gl.RGBA8, w, h); gl.texSubImage2D(gl.TEXTURE_2D, 0, 0, 0, gl.RGBA, gl.UNSIGNED_BYTE, im); } else gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, im);
  const a = gl.getError(); gl.bindFramebuffer(gl.FRAMEBUFFER, fb); gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, t, 0); const st = gl.checkFramebufferStatus(gl.FRAMEBUFFER), d = new Uint8Array(w * h * 4); if (st === gl.FRAMEBUFFER_COMPLETE) gl.readPixels(0, 0, w, h, gl.RGBA, gl.UNSIGNED_BYTE, d); const b = gl.getError(); gl.bindTexture(gl.TEXTURE_2D, null); gl.deleteTexture(t);
  if (a || b || st !== gl.FRAMEBUFFER_COMPLETE) { why += 'sheet ' + [way, a, b, st, gl.isContextLost(), w, h].join(' '); gl = null; return null; }
  let any = 0; for (let i = 0; i < d.length && !any; i += 4001) any = d[i]; if (!any) { why += 'sheet empty ' + way + ' ' + w + ' ' + h + ', '; return null; } return d;
}
// an ordinary canvas is only good for pictures with nothing see-through in them
function plain(im) { const g = new OffscreenCanvas(im.width, im.height).getContext('2d', { willReadFrequently: true }); if (!g) return null; g.drawImage(im, 0, 0); const d = g.getImageData(0, 0, im.width, im.height).data; let any = 0; for (let i = 0; i < d.length; i += 4) { if (d[i + 3] !== 255) return null; any |= d[i] | d[i + 1]; } return any ? new Uint8Array(d.buffer) : null; }
function dots(im) { let d = null; why = ''; try { d = sheet(im, 0) || sheet(im, 1); } catch (x) { why += String(x); } if (!d) { d = plain(im); if (!d) throw Error(why); } return d; }
self.onmessage = async e => {
  const { id, url, flip, srgb } = e.data; try {
    const r = await fetch(url); if (!r.ok) throw Error('answer ' + r.status); const im = await createImageBitmap(await r.blob(), { colorSpaceConversion: 'none', premultiplyAlpha: 'none' }), w = im.width, h = im.height; if (w % 4 || h % 4 || w * h < 200000) { im.close(); self.postMessage({ id }); return; }
    const d = dots(im); im.close(); if (flip) { const n = w * 4, a = new Uint8Array(n); for (let y = 0; y < h >> 1; y++) { const p = y * n, q = (h - 1 - y) * n; a.set(d.subarray(p, p + n)); d.copyWithin(p, q, q + n); d.set(a, q); } }
    const o = squeeze(d, w, h, srgb); self.postMessage({ id, data: o.data, sizes: o.sizes, why }, [o.data.buffer]); why = '';
  } catch (x) { self.postMessage({ id, bad: String(x && x.message || x) }); }
};

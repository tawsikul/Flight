// Works beside the game: fetches a picture, unpacks it dot for dot (through a tiny WebGL sheet, because an ordinary canvas would spoil see-through dots) and squeezes it
import { squeeze } from './squeeze.js';
let gl = null, fb = null;
function dots(im) { if (!gl) { gl = new OffscreenCanvas(4, 4).getContext('webgl2'); if (!gl) throw Error('no sheet'); fb = gl.createFramebuffer(); } const w = im.width, h = im.height, t = gl.createTexture(); gl.bindTexture(gl.TEXTURE_2D, t); gl.pixelStorei(gl.UNPACK_COLORSPACE_CONVERSION_WEBGL, gl.NONE); gl.pixelStorei(gl.UNPACK_PREMULTIPLY_ALPHA_WEBGL, false); gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR); gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, im); gl.bindFramebuffer(gl.FRAMEBUFFER, fb); gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, t, 0); const d = new Uint8Array(w * h * 4); gl.readPixels(0, 0, w, h, gl.RGBA, gl.UNSIGNED_BYTE, d); const bad = gl.getError(); gl.bindTexture(gl.TEXTURE_2D, null); gl.deleteTexture(t); if (bad) throw Error('sheet ' + bad); return d; }
self.onmessage = async e => {
  const { id, url, flip, srgb } = e.data; try {
    const r = await fetch(url); if (!r.ok) throw Error('answer ' + r.status); const im = await createImageBitmap(await r.blob(), { colorSpaceConversion: 'none', premultiplyAlpha: 'none' }), w = im.width, h = im.height; if (w % 4 || h % 4 || w * h < 200000) { im.close(); self.postMessage({ id }); return; }
    const d = dots(im); im.close(); if (flip) { const n = w * 4, a = new Uint8Array(n); for (let y = 0; y < h >> 1; y++) { const p = y * n, q = (h - 1 - y) * n; a.set(d.subarray(p, p + n)); d.copyWithin(p, q, q + n); d.set(a, q); } }
    const o = squeeze(d, w, h, srgb); self.postMessage({ id, data: o.data, sizes: o.sizes }, [o.data.buffer]);
  } catch (x) { self.postMessage({ id, bad: String(x && x.message || x) }); }
};

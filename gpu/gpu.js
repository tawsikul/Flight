// A graphics object that three.js takes for WebGL2, but every picture is drawn by WebGPU.
// The calls are written down first and sent off together at the end of the frame, so it is known in time what has to be kept in memory and what not.
import { convert } from './glsl.js';
import { cook, lay0, lay1, mod } from './cook.js';

const FMT = {      // sized format of WebGL -> [format of WebGPU, bytes a dot, may be smoothed]
  0x8058: ['rgba8unorm', 4, 1], 0x8C43: ['rgba8unorm-srgb', 4, 1], 0x8229: ['r8unorm', 1, 1], 0x822B: ['rg8unorm', 2, 1], 0x822D: ['r16float', 2, 1], 0x822F: ['rg16float', 4, 1], 0x881A: ['rgba16float', 8, 1],
  0x822E: ['r32float', 4, 0], 0x8230: ['rg32float', 8, 0], 0x8814: ['rgba32float', 16, 0], 0x8C3A: ['rg11b10ufloat', 4, 1], 0x8059: ['rgb10a2unorm', 4, 1], 0x8C3D: ['rgb9e5ufloat', 4, 1],
  0x93B0: ['astc-4x4-unorm', 1, 1], 0x93D0: ['astc-4x4-unorm-srgb', 1, 1],
  0x81A5: ['depth16unorm', 2, 0, 1], 0x81A6: ['depth24plus', 4, 0, 1], 0x8CAC: ['depth32float', 4, 0, 1], 0x88F0: ['depth24plus', 4, 0, 1], 0x8CAD: ['depth32float', 4, 0, 1] };
const LOOSE = { '6408,5121': 0x8058, '6408,5131': 0x881A, '6408,5126': 0x8814, '6403,5126': 0x822E, '6403,5131': 0x822D, '6403,5121': 0x8229, '6402,5125': 0x81A6, '6402,5123': 0x81A5, '6407,5121': 0x8058 };
const BF = { 0: 'zero', 1: 'one', 0x300: 'src', 0x301: 'one-minus-src', 0x302: 'src-alpha', 0x303: 'one-minus-src-alpha', 0x304: 'dst-alpha', 0x305: 'one-minus-dst-alpha', 0x306: 'dst', 0x307: 'one-minus-dst', 0x308: 'src-alpha-saturated', 0x8001: 'constant', 0x8002: 'one-minus-constant' };
const BE = { 0x8006: 'add', 0x8007: 'min', 0x8008: 'max', 0x800A: 'subtract', 0x800B: 'reverse-subtract' }, CF = { 0x200: 'never', 0x201: 'less', 0x202: 'equal', 0x203: 'less-equal', 0x204: 'greater', 0x205: 'not-equal', 0x206: 'greater-equal', 0x207: 'always' };
const TOPO = { 0: 'triangle-strip', 1: 'line-list', 3: 'line-strip', 4: 'triangle-list', 5: 'triangle-strip' }, WRAP = { 0x2901: 'repeat', 0x812F: 'clamp-to-edge', 0x8370: 'mirror-repeat' };
const T2D = 0x0DE1, TCUBE = 0x8513, TARR = 0x8C1A, T3D = 0x806F, U = { V: 1, F: 2 };
let ids = 1;

export async function openGPU(canvas, naga, opt = {}) {
  if (!navigator.gpu) throw Error('no WebGPU here');
  const ad = await navigator.gpu.requestAdapter({ powerPreference: 'high-performance' }); if (!ad) throw Error('no WebGPU adapter');
  const L = ad.limits, want = {}; for (const k of ['maxTextureDimension2D', 'maxTextureArrayLayers', 'maxVertexBuffers', 'maxVertexAttributes', 'maxBufferSize', 'maxUniformBufferBindingSize', 'maxSampledTexturesPerShaderStage', 'maxSamplersPerShaderStage', 'maxInterStageShaderVariables', 'maxColorAttachmentBytesPerSample']) if (L[k] !== undefined) want[k] = L[k];
  if (L.minUniformBufferOffsetAlignment) want.minUniformBufferOffsetAlignment = L.minUniformBufferOffsetAlignment;
  const feats = ['timestamp-query', 'rg11b10ufloat-renderable', 'texture-compression-astc'].filter(f => ad.features.has(f)); let dev;
  try { dev = await ad.requestDevice({ requiredFeatures: feats, requiredLimits: want }); } catch { dev = await ad.requestDevice(); }
  const ctx = canvas.getContext('webgpu'); if (!ctx) throw Error('the canvas gives no WebGPU');
  const cfmt = navigator.gpu.getPreferredCanvasFormat(); const conf = { device: dev, format: cfmt, alphaMode: 'opaque', usage: GPUTextureUsage.RENDER_ATTACHMENT | GPUTextureUsage.COPY_SRC }; ctx.configure(conf);
  const gl = new GL(canvas, dev, ctx, cfmt, naga, opt); gl.info = ad.info || {}; gl.apple = gl.info.vendor === 'apple' || /[?&]apple\b/.test(location.search); gl.asked = { feats, want }; gl.conf = conf; return gl;
}

class Program { constructor() { this.id = ids++; this.sh = []; this.ok = false; this.log = ''; this.pipes = new Map(); this.groups = new Map(); this.mods = new Map(); this.last = null; this.lastG = null; } }
class Loc { constructor(p, u) { this.p = p; this.u = u; this.off = u.off / 4; this.step = u.step / 4; } }
class Tex { constructor() { this.id = ids++; this.gpu = null; this.f = null; this.min = 0x2702; this.mag = 0x2601; this.ws = this.wt = this.wr = 0x2901; this.an = 1; this.smp = null; this.used = 0; this.views = new Map(); this.rv = new Map(); this.levels = 1; this.d = 1; this.target = 0; this.in = new Set(); } }
class Buf { constructor() { this.id = ids++; this.gpu = null; this.size = 0; this.used = 0; this.refs = 0; this.dead = false; } }
class Vao { constructor() { this.id = ids++; this.a = []; this.eb = null; this.ver = 0; this.lay = new Map(); } }
class Fbo { constructor() { this.id = ids++; this.c = []; this.d = null; this.key = null; } }

class GL {
  constructor(canvas, dev, ctx, cfmt, naga, opt) {
    const lim = dev.limits; Object.defineProperty(this, 'canvas', { value: canvas }); this.dev = dev; this.q = dev.queue; this.ctx = ctx; this.cfmt = cfmt; this.naga = naga; this.opt = opt; this.isGPU = true; this.lost = false; this.errs = []; this.count = 0; 
    dev.addEventListener('uncapturederror', e => this.note(e.error.message));
    dev.lost.then(i => { const why = 'lost, ' + i.reason + ' ' + i.message; if (i.reason === 'destroyed') { this.doubt = why; this.eye.at = 1e6; if (!this.alive()) this.gone(why); } else this.gone(why); });      // Safari says "destroyed" when its graphics process died, but also when nothing is wrong at all: the eye decides
    // how much graphics memory is in use, and an eye that sees whether pictures really come out: see look()
    { const BP = {}; for (const k in FMT) BP[FMT[k][0]] = FMT[k][1]; BP[cfmt] = 4; this.mem = 0; this.memTop = 0; const ct = dev.createTexture.bind(dev), cb = dev.createBuffer.bind(dev), keep = (x, z) => { this.mem += z; this.memTop = Math.max(this.memTop, this.mem); const f = x.destroy.bind(x); x.destroy = () => { this.mem -= z; z = 0; f(); }; return x; };
      dev.createTexture = d => { const q = d.size, w = q.width || q[0], h = q.height || q[1] || 1, l = q.depthOrArrayLayers || q[2] || 1; let z = 0; for (let i = 0; i < (d.mipLevelCount || 1); i++) z += Math.max(1, w >> i) * Math.max(1, h >> i); return keep(ct(d), d.usage & 0x20 ? 0 : z * l * (BP[d.format] || 4) * (d.sampleCount || 1)); }; dev.createBuffer = d => keep(cb(d), d.size); }
    this.eye = { n: 0, at: 0, out: 0, bad: 0, good: 0, wait: 0, asked: 0, many: 3, long: 12000 /* a slow or busy chip may take its time: that alone is no fault */, a: dev.createBuffer({ size: 4, usage: GPUBufferUsage.COPY_SRC | GPUBufferUsage.COPY_DST }), b: dev.createBuffer({ size: 4, usage: GPUBufferUsage.COPY_DST | GPUBufferUsage.MAP_READ }) }; this.born = performance.now();
    this.max2 = lim.maxTextureDimension2D; this.align = Math.max(32, lim.minUniformBufferOffsetAlignment || 256);
    // uniforms go into one long buffer, written once a frame
    this.RING = 1 << 22; this.ring = new Float32Array(this.RING / 4); this.ringAt = 0; this.ringG = dev.createBuffer({ size: this.RING, usage: GPUBufferUsage.UNIFORM | GPUBufferUsage.COPY_DST }); this.g0L = new Map(); this.g0 = new Map();
    this.zero = dev.createBuffer({ size: 64, usage: GPUBufferUsage.VERTEX | GPUBufferUsage.COPY_DST }); this.q.writeBuffer(this.zero, 0, new Float32Array([0, 0, 0, 1]));
    this.busy = 0; this.gms = 0; this.doneAt = 0; /* gms: how long the chip works on one picture, about */ this.sentN = 0; this.doneN = 0; this.sentAt = 0; this.batch = 1; this.pre = []; this.todo = []; this.pass = null; this.bin = []; this.recs = []; this.recN = 0; this.sched = false; this.samplers = new Map(); this.layouts = new Map(); this.interns = new Map(); this.stat = { flush: 0, mid: 0, pass: 0, draws: 0, pipes: 0, pipeMs: 0, wgslMs: 0, blocks: 0, bytes: 0 };
    this.units = Array.from({ length: 32 }, () => ({ [T2D]: null, [TCUBE]: null, [TARR]: null, [T3D]: null })); this.au = 0; this.vao0 = new Vao(); this.vao = this.vao0; this.ab = null; this.rb = null; this.fbD = null; this.fbR = null; this.fb0 = new Fbo(); this.prog = null;
    this.vp = [0, 0, canvas.width, canvas.height]; this.dr = [0, 1]; this.sc = [0, 0, canvas.width, canvas.height]; this.scOn = false; this.vpO = null; this.scO = null; this.cc = [0, 0, 0, 0]; this.cd = 1;
    this.S = { bl: false, er: 0x8006, ea: 0x8006, sr: 1, dr: 0, sa: 1, da: 0, dt: false, dm: true, df: 0x201, cu: false, cf: 0x405, ff: 0x901, cm: 15, po: false, pf: 0, pu: 0, a2c: false }; this.sId = 0; this.sObj = null; this.sDirty = true; this.sMap = new Map();
    this.flipY = false; this.premul = false; this.alignU = 4; this.black = {}; this.canvasPass = 0; this.mods = new Map(); this.g1L = new Map(); this.ready = new Map(); this.dead = new WeakSet(); this.late = []; this.newWords = new Set(); this.uses = globalThis.__gpuUses; this.V = new Float32Array(4);
    this.fullV = dev.createShaderModule({ code: `struct O { @builtin(position) p: vec4f, @location(0) u: vec2f }
@vertex fn v(@builtin(vertex_index) i: u32) -> O { var o: O; let q = vec2f(f32((i << 1u) & 2u), f32(i & 2u)); o.p = vec4f(q * 2.0 - 1.0, 0.0, 1.0); o.u = vec2f(q.x, 1.0 - q.y); return o; }
@group(0) @binding(0) var t: texture_2d<f32>; @group(0) @binding(1) var s: sampler;
@fragment fn mip(o: O) -> @location(0) vec4f { return textureSampleLevel(t, s, o.u, 0.0); }` });
    this.mipP = new Map(); this.lin = dev.createSampler({ minFilter: 'linear', magFilter: 'linear' }); this.clearP = new Map(); this.depP = new Map();
    this.pcsG = [];
  }
  // the graphics chip does not draw for us any more: the game hears it the same way as with the old engine, once
  gone(why) { if (this.lost) return; this.lost = true; this.lostWhy = `${why}. ${Math.round(this.mem / 1048576)} MB in use, at most ${Math.round(this.memTop / 1048576)}, after ${Math.round((performance.now() - this.born) / 1000)} s${(this.lately || []).length ? '. New just before: ' + this.lately.map(([n, t]) => n + ' ' + Math.round((performance.now() - t) / 100) / 10 + ' s').join(', ') : ''}. Waiting ${this.busy}${this.errs.length ? '. ' + this.errs[this.errs.length - 1].slice(0, 160) : ''}`; console.error('WebGPU ' + this.lostWhy); this.canvas.dispatchEvent(new Event('webglcontextlost', { cancelable: true })); }
  // A number travels along with the picture every now and then and is read back. If it does not come out at the other end, the picture did not either, whatever the browser says
  look(e) {
    const E = this.eye; if (E.out) { if (++E.wait > E.many && performance.now() - E.asked > E.long) { E.wait = 0; E.asked = performance.now(); this.missed('no answer'); } return null; /* still waiting: never ask twice at once */ } if (++E.at < (E.bad ? 3 : 50)) return null; E.at = 0; E.wait = 0; E.asked = performance.now(); const n = E.out = ++E.n; this.q.writeBuffer(E.a, 0, new Uint32Array([n])); e.copyBufferToBuffer(E.a, 0, E.b, 0, 4);
    return () => E.b.mapAsync(GPUMapMode.READ).then(() => { const v = new Uint32Array(E.b.getMappedRange())[0]; E.b.unmap(); E.said = v + ' for ' + n; return v === n; }, x => { E.said = String(x && x.message || x); return false; }).then(ok => { if (E.out !== n) return; E.out = 0; if (ok) { E.bad = 0; E.good++; this.doubt = ''; } else this.missed('the picture was refused (' + E.said.slice(0, 120) + ')'); });
  }
  // takes hold of the screen anew, right before a picture is drawn: after something covered the whole canvas a browser may go on showing the old picture
  again() { if (this.lost || this.pass || this.todo.length) return; try { this.ctx.configure(this.conf); this.fb0.T = null; this.held = (this.held || 0) + 1; } catch (e) { this.note('the screen: ' + (e.message || e)); } }
  // an eye that never saw anything on this device proves nothing: it only counts after it has seen well
  missed(why) { const E = this.eye; E.bad++; if (this.doubt || (E.bad > 2 && E.good > 2)) this.gone((this.doubt ? this.doubt + ', and ' : '') + why); }
  // ---- questions three.js asks at the start
  get drawingBufferWidth() { return this.canvas.width; } get drawingBufferHeight() { return this.canvas.height; } get drawingBufferColorSpace() { return 'srgb'; } set drawingBufferColorSpace(v) {} get unpackColorSpace() { return 'srgb'; } set unpackColorSpace(v) {}
  getContextAttributes() { return { alpha: true, depth: false, stencil: false, antialias: false, premultipliedAlpha: true, preserveDrawingBuffer: false }; }
  // is the graphics chip still working on the last two pictures? Then there is no point in handing it another one
  // Never more than two: Safari counts 3 seconds from the moment a picture is sent, waiting in line included, and then ends its graphics process
  full() {
    if (this.busy < 2) { this.waits = 0; return false; } this.waits = (this.waits || 0) + 1; const t = performance.now() - this.sentAt; if (!this.apple) return t < (this.busy > 3 ? 4000 : 400);
    if (t > 9000 && this.waits > 240) this.gone('a picture was never finished'); return true;
  }
  // everything handed over so far is finished
  idle() { this.flush(); return Promise.race([Promise.resolve(this.chain).then(() => this.q.onSubmittedWorkDone()).catch(() => {}), new Promise(r => setTimeout(r, 6000))]); }
  // asked once a second, also while the picture waits for something: has the graphics process ended?
  pulse() { if (!this.lost && (this.doubt || this.busy || this.chain) && !this.alive()) this.gone((this.doubt ? this.doubt + ', ' : '') + 'its process has ended'); }
  // Safari's calls start to throw when its graphics process has ended. The test: an empty order, which a living one never refuses
  alive() { try { this.dev.createCommandEncoder(); return true; } catch (e) { return false; } }
  fell(e) { if (this.lost) return true; const m = String(e && e.message || e); if (!/InvalidState|Unable to/.test((e && e.name || '') + m) || this.alive()) return false; this.gone((this.doubt ? this.doubt + ', ' : '') + m.slice(0, 120)); return true; }
  isContextLost() { return this.lost; } getError() { return 0; } getSupportedExtensions() { return []; }
  getExtension(n) { if (n === 'WEBGL_compressed_texture_astc') return this.dev.features.has('texture-compression-astc') ? { COMPRESSED_RGBA_ASTC_4x4_KHR: 0x93B0, COMPRESSED_SRGB8_ALPHA8_ASTC_4x4_KHR: 0x93D0 } : null; if (n === 'EXT_texture_filter_anisotropic') return { TEXTURE_MAX_ANISOTROPY_EXT: 0x84FE, MAX_TEXTURE_MAX_ANISOTROPY_EXT: 0x84FF }; if (n === 'EXT_color_buffer_float' || n === 'EXT_color_buffer_half_float' || n === 'OES_texture_float_linear') return {}; return null; }
  getShaderPrecisionFormat() { return { rangeMin: 127, rangeMax: 127, precision: 23 }; }
  getParameter(k) {
    switch (k) { case 0x1F02: return 'WebGL 2.0 (drawn by WebGPU)'; case 0x84FF: return 16; case 0x0D33: case 0x851C: return this.max2; case 0x8872: case 0x8B4C: return 16; case 0x8B4D: return 32; case 0x8869: return 16; case 0x8DFB: case 0x8DFD: return 1024; case 0x8DFC: return 16; case 0x8D57: return 4; case 0x8A2F: return 24; case 0x0BA2: return new Int32Array([0, 0, this.canvas.width, this.canvas.height]); case 0x0C10: return new Int32Array([0, 0, this.canvas.width, this.canvas.height]); case 0x8B9A: return 0x1401; case 0x8B9B: return 0x1908; case 0x8CA6: return this.fbD; case 0x8CAA: return this.fbR; } return 0;
  }
  // ---- buffers
  createBuffer() { return new Buf(); }
  // a buffer that a mesh still points at stays alive after it is deleted, as in WebGL: meshes may share it
  deleteBuffer(b) { if (b) { b.dead = true; this.free(b); } } free(b) { if (b && b.dead && b.refs <= 0 && b.gpu) { this.scrap(b.gpu, b.used); b.gpu = null; } }
  scrap(g, used) { if (used === this.batch || this.chain) this.bin.push(g); else g.destroy(); }      // what earlier frames still need of it stays until they are drawn
  swap(o, n) { if (o === n) return n; if (n) n.refs++; if (o) { o.refs--; this.free(o); } return n; }
  bindBuffer(t, b) { if (t === 0x8893) this.vao.eb = this.swap(this.vao.eb, b); else if (t === 0x8892) this.ab = b; else this.other = b; }
  buf(t) { return t === 0x8893 ? this.vao.eb : t === 0x8892 ? this.ab : this.other; }
  bufferData(t, d) {
    const b = this.buf(t), n = typeof d === 'number' ? d : d.byteLength, size = Math.max(4, (n + 3) & ~3); if (!b) return;
    if (b.gpu && (b.gpu.size !== size || b.used === this.batch)) { this.scrap(b.gpu, b.used); b.gpu = null; } b.size = n; b.ver = (b.ver || 0) + 1;
    if (!b.gpu) { b.id = ids++; b.gpu = this.dev.createBuffer({ size, usage: (t === 0x8893 ? GPUBufferUsage.INDEX : GPUBufferUsage.VERTEX) | GPUBufferUsage.COPY_DST | GPUBufferUsage.COPY_SRC }); b.used = 0; }
    if (typeof d !== 'number') this.put(b.gpu, 0, d, d.byteOffset, n);
  }
  bufferSubData(t, off, d, so = 0, len = 0) { const b = this.buf(t); if (!b || !b.gpu) return; if (b.used === this.batch) this.flush(true); const e = d.BYTES_PER_ELEMENT || 1; this.put(b.gpu, off, d, d.byteOffset + so * e, len ? len * e : d.byteLength - so * e); }
  put(g, off, d, from, n) {
    const src = d.buffer || d; if (!(n & 3) && !(off & 3)) { this.q.writeBuffer(g, off, src, from, n); return; }
    if (off & 3) throw Error('buffer write at an odd place'); const c = new Uint8Array((n + 3) & ~3); c.set(new Uint8Array(src, from, n)); this.q.writeBuffer(g, off, c);
  }
  // ---- how the numbers of a mesh lie in its buffers
  createVertexArray() { return new Vao(); } deleteVertexArray(v) { if (!v) return; if (this.vao === v) this.vao = this.vao0; for (const a of v.a) if (a) a.b = this.swap(a.b, null); v.eb = this.swap(v.eb, null); v.lay.clear(); } bindVertexArray(v) { this.vao = v || this.vao0; }
  at(i) { const a = this.vao.a; return a[i] || (a[i] = { on: false, b: null, n: 4, t: 0x1406, nm: false, st: 0, off: 0, div: 0 }); }
  enableVertexAttribArray(i) { this.at(i).on = true; this.vao.ver++; } disableVertexAttribArray(i) { this.at(i).on = false; this.vao.ver++; } vertexAttribDivisor(i, d) { this.at(i).div = d; this.vao.ver++; }
  vertexAttribPointer(i, n, t, nm, st, off) { const a = this.at(i); a.b = this.swap(a.b, this.ab); a.n = n; a.t = t; a.nm = nm; a.st = st; a.off = off; a.int = false; this.vao.ver++; } vertexAttribIPointer(i, n, t, st, off) { this.vertexAttribPointer(i, n, t, false, st, off); this.at(i).int = true; } vertexAttrib4f() {} vertexAttrib4fv() {} vertexAttrib3fv() {} vertexAttrib2fv() {} vertexAttrib1fv() {}
  layout(p) {
    const v = this.vao, h = v.lay.get(p.id); if (h && h.ver === v.ver) return h;
    const G = [], ints = {}; let key = '';
    for (const at of p.c.attrs) for (let k = 0; k < at.slots; k++) {
      const loc = at.loc + k, a = v.a[loc]; if (!a || !a.on || !a.b) { let g = G.find(q => !q.b); if (!g) G.push(g = { b: null, st: 0, div: 0, base: 0, at: [] }); g.at.push({ l: loc, f: 'float32x4', o: 0 }); continue; }
      const B = { 0x1406: 4, 0x1401: 1, 0x1400: 1, 0x1403: 2, 0x1402: 2, 0x1405: 4, 0x1404: 4, 0x140B: 2 }[a.t]; let n = a.n, off = a.off, st = a.st || n * B, f;
      if (a.t === 0x1406) f = 'float32' + (n > 1 ? 'x' + n : ''); else if (a.t === 0x140B) f = 'float16x' + (n > 2 ? 4 : 2);
      else if (B < 4) { let w = n > 2 ? 4 : B === 1 ? 4 : 2, sw = ''; const pad = off & 3; if (B === 2 && n === 1 && pad === 2) { off -= 2; sw = '.y'; } else if (n === 1) sw = '.x'; else if (n < w) sw = n === 3 ? '.xyz' : '.xy';
        const un = a.t === 0x1401 || a.t === 0x1403; f = (a.nm ? (un ? 'unorm' : 'snorm') : (un ? 'uint' : 'sint')) + B * 8 + 'x' + w; if (!a.nm) ints[at.name] = (un ? 'uvec' : 'ivec') + w + sw; else if (sw === '.y') throw Error('attribute ' + at.name); }
      else { f = (a.t === 0x1405 ? 'uint32' : 'sint32') + (n > 1 ? 'x' + n : ''); if (at.t[0] !== 'i' && at.t[0] !== 'u') ints[at.name] = a.t === 0x1405 ? (n > 1 ? 'uvec' + n : 'uint') : n > 1 ? 'ivec' + n : 'int'; }
      let g = G.find(q => q.b === a.b && q.st === st && q.div === a.div && off - q.base >= 0 && off - q.base + n * B <= st); if (!g) { G.push(g = { b: a.b, st, div: a.div, base: off - off % 4 - (off - off % 4) % st, at: [] }); if (off - g.base + n * B > st) g.base = off & ~3; }
      g.at.push({ l: loc, f, o: off - g.base });
    }
    const desc = G.map(g => ({ arrayStride: g.st, stepMode: g.div ? 'instance' : 'vertex', attributes: g.at.map(a => ({ shaderLocation: a.l, offset: a.o, format: a.f })) })); key = JSON.stringify(desc) + JSON.stringify(ints); let id = this.layouts.get(key); if (!id) this.layouts.set(key, id = ids++);
    const o = { ver: v.ver, id, desc, ints: Object.keys(ints).length ? ints : null, b: G.map(g => g.b), o: G.map(g => g.base) }; v.lay.set(p.id, o); return o;
  }
  // ---- textures
  createTexture() { return new Tex(); }
  deleteTexture(t) { if (!t) return; for (const u of this.units) for (const k of [T2D, TCUBE, TARR, T3D]) if (u[k] === t) u[k] = null; this.drop(t); }
  drop(t) { if (t.gpu) this.scrap(t.gpu, t.used); t.gpu = null; t.views.clear(); t.rv.clear(); for (const [m, k] of t.in) m.delete(k); t.in.clear(); t.id = ids++; }
  activeTexture(u) { this.au = u - 0x84C0; } bindTexture(t, x) { this.units[this.au][t] = x; if (x) x.target = t; }
  cur(t) { return this.units[this.au][t >= 0x8515 && t <= 0x851A ? TCUBE : t]; }
  texParameteri(t, k, v) { const x = this.cur(t); if (!x) return; switch (k) { case 0x2800: x.mag = v; break; case 0x2801: x.min = v; break; case 0x2802: x.ws = v; break; case 0x2803: x.wt = v; break; case 0x8072: x.wr = v; break; case 0x84FE: x.an = v; break; case 0x884C: x.cmp = v; break; } x.smp = null; } texParameterf(t, k, v) { this.texParameteri(t, k, v); }
  pixelStorei(k, v) { if (k === 0x9240) this.flipY = !!v; else if (k === 0x9241) this.premul = !!v; else if (k === 0x0CF5) this.alignU = v; }
  make(x, target, levels, ifmt, w, h, d) {
    if (FMT[ifmt] && FMT[ifmt][3]) ifmt = 0x822E;
    if (x.gpu) { if (x.gpu.width === w && x.gpu.height === h && x.gpu.depthOrArrayLayers === d && x.f === FMT[ifmt] && x.levels >= levels) return; this.drop(x); }
    const f = FMT[ifmt]; if (!f) throw Error('texture format 0x' + ifmt.toString(16)); x.f = f; x.w = w; x.h = h; x.d = d; x.levels = levels; x.target = target; const three = target === T3D;
    x.gpu = this.dev.createTexture({ size: [w, h, d], format: f[0], mipLevelCount: levels, dimension: three ? '3d' : '2d', usage: GPUTextureUsage.TEXTURE_BINDING | GPUTextureUsage.COPY_DST | GPUTextureUsage.COPY_SRC | (three || f[0] === 'rgb9e5ufloat' || f[0].startsWith('astc') ? 0 : GPUTextureUsage.RENDER_ATTACHMENT) }); x.used = 0; x.smp = null; x.gone = !!f[3];      // WebGL starts a fresh depth sheet at "far away", WebGPU at "touching the eye"
  }
  texStorage2D(t, n, f, w, h) { this.make(this.cur(t), t, n | 0, f, w, h, t === TCUBE ? 6 : 1); } texStorage3D(t, n, f, w, h, d) { this.make(this.cur(t), t, n | 0, f, w, h, d); }
  texImage2D(t, l, i, a, b, c, f, ty, d) {
    const x = this.cur(t), cube = t >= 0x8515 && t <= 0x851A, src = arguments.length < 8 ? c : null; let w = a, h = b; if (src) { ty = b; f = a; w = src.naturalWidth || src.videoWidth || src.width; h = src.naturalHeight || src.videoHeight || src.height; }
    const fm = FMT[i] ? i : LOOSE[f + ',' + ty]; if (l === 0) this.make(x, cube ? TCUBE : t, 1, fm, w, h, cube ? 6 : 1); else if (l >= x.levels) { return; }
    if (src) this.image(x, l, 0, 0, cube ? t - 0x8515 : 0, src); else if (d) this.data(x, l, 0, 0, cube ? t - 0x8515 : 0, w, h, 1, f, ty, d, 0);
  }
  texImage3D(t, l, i, w, h, d, bo, f, ty, data) { const x = this.cur(t); if (l) return; this.make(x, t, 1, FMT[i] ? i : LOOSE[f + ',' + ty], w, h, d); if (data) this.data(x, 0, 0, 0, 0, w, h, d, f, ty, data, 0); }
  texSubImage2D(t, l, x0, y0, a, b, c, ty, d, so) { const x = this.cur(t), cube = t >= 0x8515 && t <= 0x851A ? t - 0x8515 : 0; if (arguments.length < 8) this.image(x, l, x0, y0, cube, c); else if (d) this.data(x, l, x0, y0, cube, a, b, 1, c, ty, d, so || 0); }
  texSubImage3D(t, l, x0, y0, z0, w, h, d, f, ty, data, so) { this.data(this.cur(t), l, x0, y0, z0, w, h, d, f, ty, data, so || 0); }
  // squeezed pictures: blocks of 4 x 4 dots, 16 bytes each
  compressedTexSubImage2D(t, l, x0, y0, w, h, f, d) { const x = this.cur(t), a = Math.ceil(w / 4), b = Math.ceil(h / 4); if (!d) return; this.fresh(x); this.q.writeTexture({ texture: x.gpu, mipLevel: l, origin: [x0, y0, 0] }, d, { bytesPerRow: a * 16, rowsPerImage: b }, [a * 4, b * 4, 1]); }
  compressedTexImage2D(t, l, i, w, h, bo, d) { const x = this.cur(t); if (l === 0) this.make(x, t, Math.floor(Math.log2(Math.max(w, h))) + 1, i, w, h, 1); if (l < x.levels) this.compressedTexSubImage2D(t, l, 0, 0, w, h, i, d); }
  fresh(x) { if (x.used === this.batch) this.flush(true); }
  image(x, l, x0, y0, z, src) {
    this.fresh(x); const w = src.naturalWidth || src.videoWidth || src.width, h = src.naturalHeight || src.videoHeight || src.height; if (!w || !h) return;
    try { this.q.copyExternalImageToTexture({ source: src, flipY: this.flipY }, { texture: x.gpu, mipLevel: l, origin: [x0, y0, z], premultipliedAlpha: this.premul }, [w, h]); } catch (e) { this.errs.push('image ' + src.constructor.name + ' ' + w + 'x' + h + ' ' + (src.src || '').slice(0, 80) + ' ' + x.f[0] + ' ' + e.message); }
  }
  data(x, l, x0, y0, z, w, h, d, f, ty, a, so) {
    this.fresh(x); let bpp = x.f[1]; const n = w * h * d; let row = w * bpp;
    if (f === 0x1907) { const o = new Uint8Array(n * 4); for (let i = 0; i < n; i++) { o[i * 4] = a[i * 3]; o[i * 4 + 1] = a[i * 3 + 1]; o[i * 4 + 2] = a[i * 3 + 2]; o[i * 4 + 3] = 255; } a = o; so = 0; }
    else if (ty === 0x1406 && x.f[0].endsWith('16float')) { const m = n * bpp / 2, o = new Uint16Array(m); for (let i = 0; i < m; i++) o[i] = half(a[so + i]); a = o; so = 0; }
    else row = Math.ceil(row / this.alignU) * this.alignU;
    const src = a.buffer || a, e = a.BYTES_PER_ELEMENT || 1; let from = (a.byteOffset || 0) + so * e, bytes = src;
    if (this.flipY) { const o = new Uint8Array(row * h * d), i = new Uint8Array(src, from, row * h * d); for (let k = 0; k < d; k++) for (let y = 0; y < h; y++) o.set(i.subarray((k * h + y) * row, (k * h + y + 1) * row), (k * h + h - 1 - y) * row); bytes = o.buffer; from = 0; }
    this.q.writeTexture({ texture: x.gpu, mipLevel: l, origin: [x0, y0, z] }, bytes, { offset: from, bytesPerRow: row, rowsPerImage: h }, [w, h, d]);
  }
  generateMipmap(t) {
    const x = this.cur(t); if (!x || !x.gpu || !x.f[2]) return; const full = Math.floor(Math.log2(Math.max(x.w, x.h))) + 1;
    if (x.levels < full) { const old = x.gpu, used = x.used, f = x.f, k = Object.keys(FMT).find(q => FMT[q] === f); x.gpu = null; this.drop(x); this.make(x, x.target, full, +k, x.w, x.h, x.d); this.todo.push({ copy: old, to: x.gpu, s: [x.w, x.h, x.d] }); this.endPass(); this.bin.push(old); x.used = this.batch; this.todo.push({ mip: x }); this.soon(); return; }
    if (x.used === this.batch) { this.endPass(); this.todo.push({ mip: x }); } else { this.pre.push({ mip: x }); x.used = this.batch; } this.soon();
  }
  view(x, dim) { let v = x.views.get(dim); if (!v) { const o = { dimension: dim, baseMipLevel: 0, mipLevelCount: x.levels }; if (dim === '2d') { o.baseArrayLayer = 0; o.arrayLayerCount = 1; } if (x.f[3]) o.aspect = 'depth-only'; x.views.set(dim, v = x.gpu.createView(o)); } return v; }
  rview(x, l, z) { const k = l * 64 + z; let v = x.rv.get(k); if (!v) x.rv.set(k, v = x.gpu.createView({ dimension: '2d', baseMipLevel: l, mipLevelCount: 1, baseArrayLayer: z, arrayLayerCount: 1 })); return v; }
  sampler(x) {
    if (x.smp) return x.smp; const f = x.f[2], near = !f, mm = x.min >= 0x2700 && x.levels > 1, ml = mm && (x.min === 0x2702 || x.min === 0x2703), mn = x.min === 0x2601 || x.min === 0x2703 || x.min === 0x2701, mg = x.mag === 0x2601, an = !near && mn && mg && ml ? Math.min(16, Math.max(1, x.an)) : 1;
    const k = [near, mm, ml, mn, mg, an, x.ws, x.wt, x.wr].join(); let s = this.samplers.get(k); if (!s) { s = this.dev.createSampler({ minFilter: !near && mn ? 'linear' : 'nearest', magFilter: !near && mg ? 'linear' : 'nearest', mipmapFilter: !near && ml ? 'linear' : 'nearest', lodMinClamp: 0, lodMaxClamp: mm ? 32 : 0, addressModeU: WRAP[x.ws], addressModeV: WRAP[x.wt], addressModeW: WRAP[x.wr], maxAnisotropy: an }); s.key = ids++; this.samplers.set(k, s); } return x.smp = s;
  }
  // ---- programs
  createShader(t) { return { t, src: '' }; } shaderSource(s, x) { s.src = x; } compileShader() {} getShaderParameter() { return true; } getShaderInfoLog() { return ''; } getShaderSource(s) { return s.src; } deleteShader() {}
  createProgram() { return new Program(); } attachShader(p, s) { p.sh.push(s); } detachShader() {} bindAttribLocation() {} validateProgram() {} deleteProgram(p) { p.pipes.clear(); p.groups.clear(); p.mods.clear(); }
  linkProgram(p) {
    const vs = p.sh.find(s => s.t === 0x8B31).src, fs = p.sh.find(s => s.t === 0x8B30).src; p.sh = [];
    try { p.c = convert(vs, fs); p.ok = true; } catch (e) { p.log = String(e.message); p.ok = false; console.error('shader: ' + p.log, (/#define SHADER_NAME (.*)/.exec(fs) || [])[1]); p.c = { uniforms: [], attrs: [], tex: [], bytes: 16 }; }
    p.name = (/#define SHADER_NAME (.*)/.exec(fs) || [])[1] || (/#define SHADER_TYPE (.*)/.exec(fs) || [])[1] || ''; const c = p.c; p.F = new Float32Array(c.bytes / 4); p.I = new Int32Array(p.F.buffer); p.dirty = true; p.unit = new Int32Array(c.tex.length); p.locs = new Map(c.uniforms.map(u => [u.name, new Loc(p, u)])); p.span = Math.ceil(c.bytes / this.align) * this.align; p.uoff = 0; p.ub = 0; p.vp = null; p.gt = new Array(c.tex.length).fill(0); p.gs = new Array(c.tex.length).fill(0);
  }
  getProgramParameter(p, k) { return k === 0x8B86 ? p.c.uniforms.length : k === 0x8B89 ? p.c.attrs.length : p.ok; } getProgramInfoLog(p) { return p.log; }
  getActiveUniform(p, i) { return p.c.uniforms[i]; } getActiveAttrib(p, i) { return p.c.attrs[i]; } getUniformLocation(p, n) { return p.locs.get(n) || p.locs.get(n + '[0]') || null; } getAttribLocation(p, n) { const a = p.c.attrs.find(q => q.name === n); return a ? a.loc : -1; } getUniformBlockIndex() { return -1; }
  useProgram(p) { this.prog = p; }
  uniform1f(l, a) { if (l) { l.p.F[l.off] = a; l.p.dirty = true; } } uniform2f(l, a, b) { if (l) { const F = l.p.F, o = l.off; F[o] = a; F[o + 1] = b; l.p.dirty = true; } } uniform3f(l, a, b, c) { if (l) { const F = l.p.F, o = l.off; F[o] = a; F[o + 1] = b; F[o + 2] = c; l.p.dirty = true; } } uniform4f(l, a, b, c, d) { if (l) { const F = l.p.F, o = l.off; F[o] = a; F[o + 1] = b; F[o + 2] = c; F[o + 3] = d; l.p.dirty = true; } }
  uniform1i(l, a) { if (!l) return; if (l.u.tex) l.p.unit[l.u.tex[0]] = a; else { if (l.u.t === 'float') l.p.F[l.off] = a; else l.p.I[l.off] = a; l.p.dirty = true; } } uniform1ui(l, a) { this.uniform1i(l, a); } uniform2i(l, a, b) { if (l) { const I = l.p.I, o = l.off; I[o] = a; I[o + 1] = b; l.p.dirty = true; } } uniform3i(l, a, b, c) { if (l) { const I = l.p.I, o = l.off; I[o] = a; I[o + 1] = b; I[o + 2] = c; l.p.dirty = true; } }
  many(l, v, n, A) { if (!l) return; const o = l.off, s = l.step, c = Math.min(l.u.size, v.length / n | 0); if (c === 1) for (let k = 0; k < n; k++) A[o + k] = v[k]; else for (let i = 0; i < c; i++) for (let k = 0; k < n; k++) A[o + i * s + k] = v[i * n + k]; l.p.dirty = true; }
  uniform1fv(l, v) { if (l) this.many(l, v, 1, l.p.F); } uniform2fv(l, v) { if (l) this.many(l, v, 2, l.p.F); } uniform3fv(l, v) { if (l) this.many(l, v, 3, l.p.F); } uniform4fv(l, v) { if (l) this.many(l, v, 4, l.p.F); }
  uniform1iv(l, v) { if (!l) return; if (l.u.tex) l.u.tex.forEach((t, i) => { if (i < v.length) l.p.unit[t] = v[i]; }); else this.many(l, v, 1, l.p.I); } uniform2iv(l, v) { if (l) this.many(l, v, 2, l.p.I); } uniform3iv(l, v) { if (l) this.many(l, v, 3, l.p.I); } uniform4iv(l, v) { if (l) this.many(l, v, 4, l.p.I); }
  uniformMatrix4fv(l, tr, v) { if (!l) return; const F = l.p.F, o = l.off, n = Math.min(v.length, l.u.size * 16); if (n === 16) for (let i = 0; i < 16; i++) F[o + i] = v[i]; else for (let i = 0; i < n; i++) F[o + i] = v[i]; l.p.dirty = true; }
  uniformMatrix3fv(l, tr, v) { if (!l) return; const F = l.p.F, n = Math.min(v.length / 9 | 0, l.u.size); for (let m = 0; m < n; m++) for (let c = 0; c < 3; c++) { const o = l.off + m * 12 + c * 4, s = m * 9 + c * 3; F[o] = v[s]; F[o + 1] = v[s + 1]; F[o + 2] = v[s + 2]; } l.p.dirty = true; }
  uniformMatrix2fv(l, tr, v) { if (!l) return; const F = l.p.F, o = l.off; F[o] = v[0]; F[o + 1] = v[1]; F[o + 4] = v[2]; F[o + 5] = v[3]; l.p.dirty = true; }
  // a shader in the language of WebGPU: from the store, or translated now. Gives its key
  words(src, st, name) {
    const key = st[0] + hash(src), C = this.opt.cache; if (C.has(key)) return key; let w; try { w = this.naga(src, st); } catch (e) { const t = String(e.formatted || e.message || e); this.note(name + ' ' + st + ': ' + t); throw e; }
    // the same point must land on the same spot in every pass, or the edges of things flicker
    if (st === 'vertex') w = w.replace(/@builtin\(position\)/g, '@invariant @builtin(position)'); C.set(key, w); this.newWords.add(key); return key;
  }
  mod(key, name) { return mod(this, key, name); }
  module(p, ints, points) {
    const k = (ints ? JSON.stringify(ints) : '') + (points ? 'P' : ''); let m = p.mods.get(k); if (m) return m; const t = performance.now(), c = p.c;
    m = { v: this.words(c.vert({ ints, points }), 'vertex', p.name), f: this.words(c.frag({ points }), 'fragment', p.name) }; p.mods.set(k, m); this.stat.wgslMs += performance.now() - t; return m;
  }
  lay1(kinds) { return lay1(this, kinds); }
  // A recipe holds all a pipeline is made of, in plain words. It can be kept, sent along with the game and used again next time
  cook(R, later) { return cook(this, R, later); }
  // built on the spot: the browser says a moment later whether it was good. A bad one is never used again, so it cannot spoil a whole picture
  now(R, s) {
    const D = this.dev; D.pushErrorScope('internal'); D.pushErrorScope('validation'); const P = this.cook(R), bad = e => { if (e) { this.dead.add(P); this.note(R.n + ': ' + e.message); } }; D.popErrorScope().then(bad, () => {}); D.popErrorScope().then(bad, () => {}); this.ready.set(s, P); this.late.push(s); this.lately = [...(this.lately || []).slice(-3), [R.n.replace('Material', ''), performance.now()]]; if (this.builder) this.builder.last = performance.now(); return P;
  }
  note(m) { if (this.fell(m)) return; this.count = (this.count || 0) + 1; if (this.errs.length < 60) this.errs.push(m); if (this.errs.length < 8) console.error('WebGPU: ' + m); if (this.onNote) this.onNote(m); }
  // ---- where to draw
  createFramebuffer() { return new Fbo(); } deleteFramebuffer(f) { if (this.fbD === f) this.bindFramebuffer(0x8D40, null); } createRenderbuffer() { const t = new Tex(); t.rb = true; return t; } deleteRenderbuffer(t) { if (t) this.drop(t); } bindRenderbuffer(t, r) { this.rb = r; }
  bindFramebuffer(t, f) { if (t !== 0x8CA8 && this.fbD !== f) { this.fbD = f; this.endPass(); this.vpO = this.scO = null; } if (t !== 0x8CA9) this.fbR = f; }
  fbo(t) { return t === 0x8CA8 ? this.fbR : this.fbD; }
  renderbufferStorage(t, f, w, h) { this.renderbufferStorageMultisample(t, 0, f, w, h); }
  renderbufferStorageMultisample(t, s, f, w, h) { const x = this.rb, ms = s > 1 ? 4 : 1, F = FMT[f]; if (x.gpu && x.w === w && x.h === h && x.ms === ms && x.f === F) return; this.drop(x); x.f = F; x.w = w; x.h = h; x.d = 1; x.ms = ms; x.levels = 1; x.gone = !!F[3]; x.tr = ms > 1 && !F[3] && !this.noTr && /[?&]tr\b/.test(location.search) && !!GPUTextureUsage.TRANSIENT_ATTACHMENT; x.gpu = this.dev.createTexture({ size: [w, h], format: F[0], sampleCount: ms, usage: x.tr ? GPUTextureUsage.RENDER_ATTACHMENT | GPUTextureUsage.TRANSIENT_ATTACHMENT : GPUTextureUsage.RENDER_ATTACHMENT | GPUTextureUsage.TEXTURE_BINDING }); }
  // a picture had to be sent off in two halves, so the sheet for the soft edges must outlive a pass after all: make an ordinary one
  solid(x) { this.noTr = true; const o = x.gpu; x.tr = false; x.rv = new Map(); x.gpu = this.dev.createTexture({ size: [x.w, x.h], format: x.f[0], sampleCount: x.ms, usage: GPUTextureUsage.RENDER_ATTACHMENT | GPUTextureUsage.TEXTURE_BINDING }); this.bin.push(o); x.gone = true; this.fixed = (this.fixed || 0) + 1; }
  framebufferTexture2D(t, a, tt, x, l) { this.attach(t, a, x ? { x, l: l || 0, z: tt >= 0x8515 && tt <= 0x851A ? tt - 0x8515 : 0 } : null); } framebufferTextureLayer(t, a, x, l, z) { this.attach(t, a, x ? { x, l, z } : null); } framebufferRenderbuffer(t, a, tt, x) { this.attach(t, a, x ? { x, l: 0, z: 0 } : null); }
  attach(t, a, v) { const f = this.fbo(t); if (!f) return; if (f === this.fbD) this.endPass(); if (a >= 0x8CE0 && a < 0x8CF0) f.c[a - 0x8CE0] = v; else f.d = v; f.key = null; } checkFramebufferStatus() { return 0x8CD5; } drawBuffers() {} readBuffer() {}
  // what a pipeline has to know about the target
  target(f) {
    if (!f) { const w = this.canvas.width, h = this.canvas.height; if (!this.fb0.T || this.fb0.T.w !== w || this.fb0.T.h !== h) this.fb0.T = { c: [this.cfmt], d: null, ms: 1, w, h, id: this.intern('C' + this.cfmt) }; return this.fb0.T; }
    const c0 = f.c[0], x0 = c0 && c0.x || f.d && f.d.x, k = (c0 ? c0.x.id : 0) + ',' + (c0 ? c0.l : 0) + ',' + (f.d ? f.d.x.id : 0) + ',' + (x0 ? x0.w + 'x' + x0.h : ''); if (f.key === k) return f.T; f.key = k; const c = f.c.filter(Boolean).map(a => a.x.f[0]), d = f.d ? f.d.x.f[0] : null, ms = x0.ms || 1, l = c0 ? c0.l : 0; return f.T = { c, d, ms, w: Math.max(1, x0.w >> l), h: Math.max(1, x0.h >> l), id: this.intern('T' + c + '|' + d + '|' + ms) };
  }
  intern(k) { let v = this.interns.get(k); if (!v) this.interns.set(k, v = ids++); return v; }
  begin() { if (this.pass) return this.pass; const f = this.fbD, T = this.target(f), p = this.pass = { tag: this.tag, f, T, c: f ? f.c.filter(Boolean) : null, d: f ? f.d : null, from: this.recN, to: 0, clr: null, clrD: null, keepC: true, keepD: true, res: null, pass: 1 }; if (f) this.hold(p); this.vpO = this.scO = null; this.todo.push(p); this.soon(); return p; }
  hold(p) { p.cv = p.c.map(a => { a.x.used = this.batch; return this.rview(a.x, a.l, a.z); }); if (p.d) { p.d.x.used = this.batch; p.dv = this.rview(p.d.x, p.d.l, p.d.z); } }      // the sheet itself may be thrown away before the frame is sent off
  endPass() { const p = this.pass; if (p) { p.to = this.recN; this.pass = null; } }
  viewport(x, y, w, h) { this.vp = [x, y, w, h]; this.vpO = null; } depthRange(a, b) { this.dr = [a, b]; this.vpO = null; } scissor(x, y, w, h) { this.sc = [x, y, w, h]; this.scO = null; }
  clearColor(r, g, b, a) { this.cc = [r, g, b, a]; } clearDepth(d) { this.cd = d; } clearStencil() {}
  setVp(T, flip) { let [x, y, w, h] = this.vp; if (flip) y = T.h - y - h; const m = this.max2 * 2; if (x < -m || y < -m) { x = y = 0; } return this.vpO = [x, y, Math.max(1, w), Math.max(1, h), this.dr[0], this.dr[1]]; }
  setSc(T, flip) { if (!this.scOn) return this.scO = [0, 0, T.w, T.h]; let [x, y, w, h] = this.sc; if (flip) y = T.h - y - h; const x1 = Math.min(T.w, Math.max(0, x + w)), y1 = Math.min(T.h, Math.max(0, y + h)); x = Math.min(T.w, Math.max(0, x)); y = Math.min(T.h, Math.max(0, y)); return this.scO = [x, y, Math.max(0, x1 - x), Math.max(0, y1 - y)]; }
  clear(mask) {
    const p = this.begin(), T = p.T, S = this.S, col = (mask & 0x4000) && T.c.length && S.cm, dep = (mask & 0x100) && T.d && S.dm; if (!col && !dep) return; const [r, g, b, a] = this.cc;
    if (this.recN === p.from && !this.scOn && (!col || S.cm === 15)) { if (col) p.clr = { r, g, b, a }; if (dep) p.clrD = this.cd; return; }
    // part of a picture is wiped, or it is wiped halfway: draw a plain sheet over it
    const cm = col ? S.cm : 0, k = T.id + ',' + cm + ',' + !!dep; let P = this.clearP.get(k); if (!P) { const m = this.dev.createShaderModule({ code: `struct B { c: vec4f, d: vec4f } @group(0) @binding(0) var<uniform> b: B; @vertex fn v(@builtin(vertex_index) i: u32) -> @builtin(position) vec4f { return vec4f(vec2f(f32((i << 1u) & 2u), f32(i & 2u)) * 2.0 - 1.0, b.d.x, 1.0); } @fragment fn f() -> @location(0) vec4f { return b.c; }` }); P = this.dev.createRenderPipeline({ layout: this.dev.createPipelineLayout({ bindGroupLayouts: [this.lay0(32)] }), vertex: { module: m, entryPoint: 'v' }, fragment: { module: m, entryPoint: 'f', targets: T.c.map(f => ({ format: f, writeMask: cm })) }, primitive: { topology: 'triangle-list' }, depthStencil: T.d ? { format: T.d, depthWriteEnabled: !!dep, depthCompare: 'always' } : undefined, multisample: { count: T.ms } }); this.clearP.set(k, P); }
    const o = this.room(32), R = this.ring, i = o / 4; R[i] = r; R[i + 1] = g; R[i + 2] = b; R[i + 3] = a; R[i + 4] = this.cd; const q = this.rec(); q.P = P; q.uo = o; q.g0 = this.group0(32); q.g1 = null; q.nv = 0; q.ib = null; q.n = 3; q.inst = 1; q.first = 0; q.fi = 0; q.vp = [0, 0, T.w, T.h, 0, 1]; q.sc = this.scO || this.setSc(T, !p.f);
  }
  colorMask(r, g, b, a) { this.S.cm = r * 1 + g * 2 + b * 4 + a * 8; this.sDirty = true; } depthMask(v) { this.S.dm = !!v; this.sDirty = true; } depthFunc(v) { this.S.df = v; this.sDirty = true; } stencilMask() {} stencilFunc() {} stencilOp() {} blendColor() {} lineWidth() {} hint() {}
  frontFace(v) { this.S.ff = v; this.sDirty = true; } cullFace(v) { this.S.cf = v; this.sDirty = true; } polygonOffset(f, u) { this.S.pf = f; this.S.pu = u; this.sDirty = true; }
  blendEquation(v) { this.S.er = this.S.ea = v; this.sDirty = true; } blendEquationSeparate(a, b) { this.S.er = a; this.S.ea = b; this.sDirty = true; } blendFunc(a, b) { const S = this.S; S.sr = S.sa = a; S.dr = S.da = b; this.sDirty = true; } blendFuncSeparate(a, b, c, d) { const S = this.S; S.sr = a; S.dr = b; S.sa = c; S.da = d; this.sDirty = true; }
  enable(k) { this.sw(k, true); } disable(k) { this.sw(k, false); }
  sw(k, v) { const S = this.S; switch (k) { case 0x0BE2: S.bl = v; break; case 0x0B71: S.dt = v; break; case 0x0B44: S.cu = v; break; case 0x8037: S.po = v; break; case 0x809E: S.a2c = v; break; case 0x0C11: if (this.scOn !== v) { this.scOn = v; this.scO = null; } return; default: return; } this.sDirty = true; }
  state() { const S = this.S, k = (S.bl ? [S.er, S.ea, S.sr, S.dr, S.sa, S.da].join() : 'n') + '|' + (S.dt ? S.df + ',' + S.dm : 'n') + '|' + (S.cu ? S.cf + ',' + S.ff : 'n' + S.ff) + '|' + S.cm + '|' + (S.po ? S.pf + ',' + S.pu : 'n') + '|' + S.a2c; let s = this.sMap.get(k); if (!s) this.sMap.set(k, s = { id: ids++, ...S }); this.sObj = s; this.sId = s.id; this.sDirty = false; return s; }
  // ---- the draw calls
  lay0(n) { return lay0(this, n); }
  group0(n) { let g = this.g0.get(n); if (!g) this.g0.set(n, g = this.dev.createBindGroup({ layout: this.lay0(n), entries: [{ binding: 0, resource: { buffer: this.ringG, offset: 0, size: n } }] })); return g; }
  room(n) { const s = Math.ceil(n / this.align) * this.align; if (this.ringAt + s > this.RING) this.flush(true); const o = this.ringAt; this.ringAt += s; return o; }
  rec() { this.begin(); const i = this.recN++; return this.recs[i] || (this.recs[i] = { P: null, uo: 0, g0: null, g1: null, nv: 0, vb: new Array(12), vo: new Array(12), ib: null, ibf: '', io: 0, n: 0, inst: 1, first: 0, fi: 0, vp: null, sc: null }); }
  textures(p) {      // the pictures this program looks at: [the group, the key of their kinds]
    const c = p.c.tex, n = c.length, gt = p.gt, gs = p.gs; let same = p.lastG !== null;
    for (let i = 0; i < n; i++) { const t = c[i]; let x = this.units[p.unit[i]][t.dim === '2d' ? T2D : t.dim === 'cube' ? TCUBE : t.dim === '3d' ? T3D : TARR]; if (!x || !x.gpu) x = this.blank(t.dim); const s = x.smp || this.sampler(x); x.used = this.batch; if (gt[i] !== x.id) { gt[i] = x.id; same = false; } if (gs[i] !== s.key) { gs[i] = s.key; same = false; } }
    if (same) return p.lastG; const k = gt.join() + '|' + gs.join(); let g = p.groups.get(k); if (g) return p.lastG = g;
    const E = [], kinds = [], xs = []; c.forEach((t, i) => { const T = t.dim === '2d' ? T2D : t.dim === 'cube' ? TCUBE : t.dim === '3d' ? T3D : TARR; let x = this.units[p.unit[i]][T]; if (!x || !x.gpu) x = this.blank(t.dim); xs.push(x); const f = x.f[2] ? 'float' : 'unfilterable-float', vis = (t.v ? U.V : 0) | (t.f ? U.F : 0); kinds.push(f[0] + ':' + vis + ':' + t.dim); E.push({ binding: i * 2, resource: this.view(x, t.dim) }, { binding: i * 2 + 1, resource: this.sampler(x) }); });
    const kind = kinds.join(' '); p.lays = p.lays || new Map(); let lay = p.lays.get(kind); if (!lay) p.lays.set(kind, lay = { id: this.intern('K' + kind), kind, l: this.lay1(kind) }); g = { g: this.dev.createBindGroup({ layout: lay.l, entries: E }), lay }; p.groups.set(k, g); for (const x of xs) x.in.add([p.groups, k]); return p.lastG = g;
  }
  blank(dim) { let b = this.black[dim]; if (!b) { b = this.black[dim] = new Tex(); const d = dim === 'cube' ? 6 : 1; b.f = FMT[0x8058]; b.w = b.h = 1; b.d = d; b.gpu = this.dev.createTexture({ size: [1, 1, d], format: 'rgba8unorm', dimension: dim === '3d' ? '3d' : '2d', usage: GPUTextureUsage.TEXTURE_BINDING | GPUTextureUsage.COPY_DST }); this.q.writeTexture({ texture: b.gpu }, new Uint8Array(4 * d).fill(0).map((v, i) => i % 4 === 3 ? 255 : 0), { bytesPerRow: 4, rowsPerImage: 1 }, [1, 1, d]); } return b; }
  pipeline(p, lay, st, T, mode, tg) {
    const la = p.last; if (la && la.l === lay.id && la.s === st.id && la.T === T.id && la.m === mode && la.g === (tg ? tg.lay.id : 0)) return la.P;
    const k = lay.id + ',' + st.id + ',' + T.id + ',' + mode + ',' + (tg ? tg.lay.id : 0); let P = p.pipes.get(k);
    if (!P) {
      const t0 = performance.now(), points = mode === 0, m = this.module(p, lay.ints, points), line = mode === 1 || mode === 3, flip = !T.canvas, S = st; let vb = lay.desc; if (points) vb = vb.map(b => ({ ...b, stepMode: 'instance' })); const ccw = S.ff === 0x901;
      const blend = S.bl ? { color: { operation: BE[S.er], srcFactor: BF[S.sr], dstFactor: BF[S.dr] }, alpha: { operation: BE[S.ea], srcFactor: BF[S.sa] , dstFactor: BF[S.da] } } : undefined; if (blend) for (const b of [blend.color, blend.alpha]) if (b.operation === 'min' || b.operation === 'max') b.srcFactor = b.dstFactor = 'one';
      const off = T.c.length && T.c[0].startsWith('r32') || T.c.length && T.c[0].endsWith('32float'), can = T === this.fb0.T;
      const R = { n: p.name, v: m.v, f: m.f, u: p.c.bytes, k: tg ? tg.lay.kind : '', b: vb, c: T.c.map((f, i) => ({ format: can ? 'canvas' : f, writeMask: i < p.c.outs ? S.cm : 0, ...(off || !blend ? {} : { blend }) })),
        p: { topology: TOPO[mode], cullMode: S.cu && !points && !line ? (S.cf === 0x404 ? 'front' : 'back') : 'none', frontFace: !can === ccw ? 'cw' : 'ccw' },
        d: T.d ? { format: T.d, depthWriteEnabled: S.dt && S.dm, depthCompare: S.dt ? CF[S.df] : 'always', depthBias: S.po && !line && !points ? Math.round(S.pu) : 0, depthBiasSlopeScale: S.po && !line && !points ? S.pf : 0 } : 0,
        m: { count: T.ms, alphaToCoverageEnabled: S.a2c && T.ms > 1 } }, text = JSON.stringify(R);
      P = this.ready.get(text); if (P) this.stat.warm = (this.stat.warm || 0) + 1; else P = this.now(R, text); if (this.uses) this.uses(text, this.opt.cache);
      p.pipes.set(k, P); this.stat.pipes++; this.stat.pipeMs += performance.now() - t0;
    }
    p.last = { l: lay.id, s: st.id, T: T.id, m: mode, g: tg ? tg.lay.id : 0, P }; return P;
  }
  drawArrays(m, first, n) { this.draw(m, first, n, 0, 0, 1); } drawArraysInstanced(m, first, n, i) { this.draw(m, first, n, 0, 0, i); } drawElements(m, n, t, o) { this.draw(m, 0, n, t, o, 1); } drawElementsInstanced(m, n, t, o, i) { this.draw(m, 0, n, t, o, i); } drawRangeElements(m, a, b, n, t, o) { this.draw(m, 0, n, t, o, 1); }
  draw(mode, first, n, it, io, inst) {
    const p = this.prog; if (n <= 0 || inst <= 0 || !p || !p.ok || p.bad) return; let q = this.begin(); const T = q.T, cv = !q.f; let lay, tg, P;
    if (this.ringAt + p.span > this.RING) { this.flush(true); q = this.begin(); }
    try { lay = this.layout(p); tg = p.c.tex.length ? this.textures(p) : null; P = this.pipeline(p, lay, this.sDirty ? this.state() : this.sObj, T, mode, tg); } catch (e) { p.bad = true; this.note(p.name + ': ' + (e.message || e)); return; }
    // the first four numbers of the block: which way up, how high, and the size of a dot
    const F = p.F, fx = cv ? -1 : 1, vw = 1 / this.vp[2], vh = 1 / this.vp[3]; if (F[0] !== fx || F[1] !== T.h || Math.abs(F[2] - vw) > 1e-9 || Math.abs(F[3] - vh) > 1e-9) { F[0] = fx; F[1] = T.h; F[2] = vw; F[3] = vh; p.dirty = true; }
    if (p.dirty || p.ub !== this.batch) { const o = this.room(p.c.bytes); this.ring.set(F, o / 4); p.uoff = o; p.ub = this.batch; p.dirty = false; this.stat.blocks++; this.stat.bytes += p.c.bytes; }
    const r = this.rec(); r.P = P; r.uo = p.uoff; r.g0 = p.g0 || (p.g0 = this.group0(p.c.bytes)); r.g1 = tg ? tg.g : null; const nb = r.nv = lay.b.length; let miss = false; for (let i = 0; i < nb; i++) { const b = lay.b[i]; if (b && b.gpu) { b.used = this.batch; r.vb[i] = b.gpu; } else { r.vb[i] = this.zero; if (b) miss = true; } r.vo[i] = lay.o[i]; } if (miss) { this.recN--; return; }
    if (it) { const b = this.vao.eb; if (!b || !b.gpu) { this.recN--; return; } b.used = this.batch; r.ib = b.gpu; r.ibf = it === 0x1405 ? 'uint32' : 'uint16'; r.first = io / (it === 0x1405 ? 4 : 2); } else { r.ib = null; r.first = first; }
    if (mode === 0) { r.n = 4; r.inst = n; r.fi = first; r.first = 0; } else { r.n = n; r.inst = inst; r.fi = 0; } r.vp = this.vpO || this.setVp(T, cv); r.sc = this.scO || this.setSc(T, cv); this.stat.draws++;
  }
  // ---- copies
  blitFramebuffer(a, b, c, d, e, f, g, h, mask) {
    const R = this.fbR, D = this.fbD; this.endPass(); if (!R || !D) return;
    if (R.c[0] && (R.c[0].x.ms || 1) > 1) {
      let p = null; for (let i = this.todo.length - 1; i >= 0; i--) { const q = this.todo[i]; if (q.pass && q.f === R) { p = q; break; } if (q.pass && q.c && q.c.some(k => k.x === D.c[0].x)) break; }
      if (!p) { const T = this.target(R); p = { tag: this.tag, f: R, T, c: R.c.filter(Boolean), d: R.d, from: this.recN, to: this.recN, clr: null, clrD: null, keepC: true, keepD: true, res: null, pass: 1 }; this.hold(p); this.todo.push(p); }
      if (mask & 0x4000) { p.res = this.rview(D.c[0].x, D.c[0].l, D.c[0].z); D.c[0].x.used = this.batch; }
      if ((mask & 0x100) && D.d && !D.d.x.rb && R.d) { this.todo.push({ dep: R.d.x, from: R.d.x.gpu.createView({ aspect: 'depth-only' }), to: this.rview(D.d.x, 0, 0), f: D.d.x.f[0] }); D.d.x.used = this.batch; } this.soon(); return;
    }
    if (mask & 0x4000) { this.todo.push({ copy: R.c[0].x.gpu, to: D.c[0].x.gpu, s: [Math.min(c - a, g - e), Math.min(d - b, h - f), 1] }); R.c[0].x.used = D.c[0].x.used = this.batch; this.soon(); }
  }
  invalidateFramebuffer(t, l) { const f = this.fbo(t); if (!f) return; if (f === this.fbD) this.endPass(); for (let i = this.todo.length - 1; i >= 0; i--) { const q = this.todo[i]; if (!q.pass || q.f !== f) continue; if (l.includes(0x8CE0)) q.keepC = false; if (l.includes(0x8D00) || l.includes(0x821A)) q.keepD = false; break; } }
  readPixels(x, y, w, h, f, ty, dst) {
    const F = this.fbR, a = F && F.c[0]; if (!a || !a.x.gpu || !dst) return; this.flush(); const bpp = a.x.f[1], row = Math.ceil(w * bpp / 256) * 256, b = this.dev.createBuffer({ size: row * h, usage: GPUBufferUsage.COPY_DST | GPUBufferUsage.MAP_READ }), tx = a.x.gpu, at = { mipLevel: a.l, origin: [x, y, a.z] }, ask = () => { const e = this.dev.createCommandEncoder(); e.copyTextureToBuffer({ texture: tx, ...at }, { buffer: b, bytesPerRow: row }, [w, h]); this.q.submit([e.finish()]); return b.mapAsync(GPUMapMode.READ); };
    return this.reading = (this.chain ? this.chain.then(ask) : ask()).then(() => { const s = new Uint8Array(b.getMappedRange()), o = new Uint8Array(dst.buffer, dst.byteOffset, dst.byteLength); for (let j = 0; j < h; j++) o.set(s.subarray(j * row, j * row + w * bpp), j * w * bpp); b.unmap(); b.destroy(); });      // the numbers arrive a moment later
  }
  // a picture of what is on the canvas right now (for tests and screenshots)
  async grab(type = 'image/jpeg', q = 0.93) {
    const w = this.canvas.width, h = this.canvas.height, row = Math.ceil(w * 4 / 256) * 256, b = this.dev.createBuffer({ size: row * h, usage: GPUBufferUsage.COPY_DST | GPUBufferUsage.MAP_READ }), e = this.dev.createCommandEncoder(); e.copyTextureToBuffer({ texture: this.ctx.getCurrentTexture() }, { buffer: b, bytesPerRow: row }, [w, h]); this.q.submit([e.finish()]);
    await b.mapAsync(GPUMapMode.READ); const s = new Uint8Array(b.getMappedRange()), c = document.createElement('canvas'); c.width = w; c.height = h; const g = c.getContext('2d'), I = g.createImageData(w, h), sw = this.cfmt[0] === 'b'; for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) { const i = y * row + x * 4, o = (y * w + x) * 4; I.data[o] = s[i + (sw ? 2 : 0)]; I.data[o + 1] = s[i + 1]; I.data[o + 2] = s[i + (sw ? 0 : 2)]; I.data[o + 3] = 255; } b.unmap(); b.destroy(); g.putImageData(I, 0, 0); return c.toDataURL(type, q);
  }
  // ---- sending it all off
  soon() { if (!this.sched) { this.sched = true; queueMicrotask(() => { this.sched = false; this.flush(); }); } }
  finish() { this.flush(); }
  flush(mid) { if (this.lost) { this.pre = []; this.todo = []; this.recN = 0; this.ringAt = 0; return; } try { this.send(mid); } catch (e) { if (!this.fell(e)) throw e; } if (this.halves) { this.solid(this.halves); this.halves = null; } }
  send(mid) {
    this.endPass(); if (!this.pre.length && !this.todo.length) return; const st = this.stat, pre = this.pre, L = this.todo, used = this.ringAt, bin = this.bin, cmds = []; let seen = null; st.flush++; if (mid) st.mid++;
    // Safari: a picture that uses more than three pipelines for the very first time is not sent in one piece (see slowly). So nothing has to be practised ahead, and the picture only stands still when something really is new
    let auto = false; if (this.apple && !this.slow && !this.chain && !this.plainSend) { const aw = this.awake || (this.awake = new WeakSet()), fresh = []; for (let i = 0; i < this.recN; i++) { const P = this.recs[i].P; if (P && !aw.has(P) && !fresh.includes(P)) fresh.push(P); } if (fresh.length > 3) auto = true; else for (const P of fresh) aw.add(P); }
    if (this.slow || this.chain || auto) { this.slicing = true; const t = performance.now(); try { this.slowly(pre, L, used, mid); } finally { this.slicing = false; } if (auto) { this.autoN = (this.autoN || 0) + 1; Promise.resolve(this.chain).then(() => { const ms = performance.now() - t; this.autoMs = (this.autoMs || 0) + ms; this.autoTop = Math.max(this.autoTop || 0, ms); }); } return; }
    this.pre = []; this.todo = []; this.bin = []; this.recN = 0; this.ringAt = 0; this.batch++; if (used) this.q.writeBuffer(this.ringG, 0, this.ring, 0, used / 4);
    if (pre.length) { const e = this.dev.createCommandEncoder(); for (const j of pre) this.mips(e, j.mip); cmds.push(e.finish()); }
    if (L.length) { if (this.clock) this.clock.i = 0; const e = this.dev.createCommandEncoder(); for (let i = 0; i < L.length; i++) { const j = L[i]; if (j.pass) this.encode(e, j, L, i, mid); else if (j.mip) this.mips(e, j.mip); else if (j.copy) e.copyTextureToTexture({ texture: j.copy }, { texture: j.to }, j.s); else if (j.dep) this.depth(e, j); } if (!mid && this.canvasPass) seen = this.look(e); const c = this.clock, tm = c && c.i && !c.wait ? c : null; if (tm) { e.resolveQuerySet(c.set, 0, c.i * 2, c.a, 0); e.copyBufferToBuffer(c.a, 0, c.b, 0, c.i * 16); c.wait = true; } cmds.push(e.finish()); if (tm) queueMicrotask(() => this.readClock(c.i, c.tags.slice(0, c.i))); }
    this.q.submit(cmds); if (seen) seen(); for (const b of bin) b.destroy(); if (!mid) { if (this.canvasPass) { const n = ++this.sentN; this.busy = n - this.doneN; this.sentAt = performance.now(); const at = this.sentAt, done = () => { const t = performance.now(); this.gms += (Math.min(200, t - Math.max(at, this.doneAt)) - this.gms) * 0.08; this.doneAt = t; this.doneN = Math.max(this.doneN, n); this.busy = this.sentN - this.doneN; }; this.q.onSubmittedWorkDone().then(done, done); } this.canvasPass = 0; }
  }
  // a and z: which of its drawings (a slice of them, or all), first and last: is it the first and the last slice?
  // A rehearsal: the same drawings, but in thin slices, and each slice is only sent when the one before it is finished. Nothing of it reaches the screen.
  // Every pipeline costs a lot on its very first use (measured in Safari 27.2 on a Mac: 20 to 35 ms for a tiny one, hundreds of times less afterwards), so the first picture of a new place is many times heavier than the ones after it
  slowly(pre, L, used, mid) {
    const out = [], bin = this.bin, dev = this.dev, one = (f, w = 0) => { const e = dev.createCommandEncoder(); f(e); out.push([e.finish(), w]); }, awake = this.awake || (this.awake = new WeakSet());
    this.pre = []; this.todo = []; this.bin = []; this.batch++;
    if (used) { const b = dev.createBuffer({ size: used, usage: GPUBufferUsage.COPY_SRC, mappedAtCreation: true }); new Float32Array(b.getMappedRange()).set(this.ring.subarray(0, used / 4)); b.unmap(); bin.push(b); one(e => e.copyBufferToBuffer(b, 0, this.ringG, 0, used)); }
    for (const j of pre) one(e => this.mips(e, j.mip));
    for (let i = 0; i < L.length; i++) {
      const j = L[i]; if (j.mip) one(e => this.mips(e, j.mip)); else if (j.copy) one(e => e.copyTextureToTexture({ texture: j.copy }, { texture: j.to }, j.s)); else if (j.dep) one(e => this.depth(e, j));
      else if (j.pass && j.f) { let a = j.from; do { let z = a, n = 0, w = 0; while (z < j.to && z - a < 40 && (z === a || n < 240000)) { const c = this.recs[z]; if (!awake.has(c.P)) { if (w === 3) break; awake.add(c.P); w++; } z++; n += c.n * c.inst; } const from = a, to = z; one(e => this.encode(e, j, L, i, mid, from, to, from === j.from, to >= j.to), w); a = z; } while (a < j.to); }
    }
    this.recN = 0; this.ringAt = 0; const before = this.chain, run = async () => {
      let k = 1; for (let i = 0; i < out.length && !this.lost;) { let n = 1, w = out[i][1]; while (i + n < out.length && n < (k >= 8 && !w && !out[i + n][1] ? 32 : k) && w + out[i + n][1] <= 3) { w += out[i + n][1]; n++; }      /* slices with nothing new in them may go together once the chip has shown that it is quick */ const t = performance.now(); try { this.q.submit(out.slice(i, i + n).map(q => q[0])); } catch (e) { if (!this.fell(e)) this.note('rehearsal: ' + (e.message || e)); break; } i += n; await this.q.onSubmittedWorkDone().catch(() => {}); const ms = performance.now() - t; this.slowest = Math.max(this.slowest || 0, ms); k = ms < 25 ? Math.min(8, k * 2) : ms > 90 ? 1 : k; }
      for (const b of bin) b.destroy(); this.slices = (this.slices || 0) + out.length;
    }, me = this.chain = (before || Promise.resolve()).then(run).catch(e => { this.note('rehearsal: ' + (e && e.message || e)); }).then(() => { if (this.chain === me) this.chain = null; });
  }
  // draws one picture in slices and says when all of it is done
  async rehearse(draw) { if (this.lost) return; this.flush(); const t = performance.now(); this.slow = true; try { draw(); this.flush(); } finally { this.slow = false; } while (this.chain && !this.lost && performance.now() - t < 30000) await Promise.race([this.chain, new Promise(r => setTimeout(r, 1000))]); this.rehearsed = [...(this.rehearsed || []).slice(-7), [Math.round(performance.now() - t), Math.round(this.slowest || 0)]]; this.slowest = 0; }
  encode(e, p, L, i, mid, a = p.from, z = p.to, first = true, last = true) {
    const n = p.to - p.from; if (!n && !p.clr && p.clrD === null && !p.res) return; this.stat.pass++; let cv, depth, color;
    if (!p.f) { cv = this.ctx.getCurrentTexture().createView(); const first = !this.canvasPass++; color = [{ view: cv, loadOp: p.clr || first ? 'clear' : 'load', clearValue: p.clr || { r: 0, g: 0, b: 0, a: 1 }, storeOp: 'store' }]; }
    else {
      // is what was drawn needed again? A later pass on the same sheet that does not wipe it first needs it
      let keepD = p.keepD, seen = false; if (p.d && p.d.x.rb) { for (let k = i + 1; k < L.length; k++) { const q = L[k]; if (q.dep === p.d.x) { seen = keepD = true; break; } if (q.pass && q.d && q.d.x === p.d.x) { seen = true; if (q.clrD !== null) keepD = false; break; } } if (!seen && !mid) keepD = false; }
      color = p.c.map((a, k) => { const on = !first || (!p.clr && !a.x.gone); if (a.x.tr) { if (!this.slicing && (on || !last || p.keepC)) this.halves = a.x; return { view: p.cv[k], loadOp: 'clear', clearValue: p.clr || { r: 0, g: 0, b: 0, a: 0 }, storeOp: 'discard', resolveTarget: last && p.res && !k ? p.res : undefined }; } return { view: p.cv[k], loadOp: on ? 'load' : 'clear', clearValue: p.clr || { r: 0, g: 0, b: 0, a: 0 }, storeOp: !last || p.keepC || on ? 'store' : 'discard', resolveTarget: last && p.res && !k ? p.res : undefined }; }); if (last) for (const a of p.c) a.x.gone = !p.keepC;
      if (p.d) { const on = !first || (p.clrD === null && !p.d.x.gone); depth = { view: p.dv, depthLoadOp: on ? 'load' : 'clear', depthClearValue: p.clrD !== null ? p.clrD : 1, depthStoreOp: !last || keepD || on ? 'store' : 'discard' }; if (last) p.d.x.gone = !keepD; }
    }
    const r = e.beginRenderPass({ colorAttachments: color, depthStencilAttachment: depth, timestampWrites: this.clock ? this.stamp(p.tag) : undefined }); let P = null, g0 = null, uo = -1, g1 = null, ib = null, ibf = '', vp = null, sc = null; const vb = [], vo = [], off = this.off || (this.off = new Uint32Array(1));
    for (let k = a; k < z; k++) {
      const c = this.recs[k]; if (!c.sc[2] || !c.sc[3] || this.dead.has(c.P)) continue; if (c.P !== P) r.setPipeline(P = c.P); if (c.g0 !== g0 || c.uo !== uo) { off[0] = uo = c.uo; r.setBindGroup(0, g0 = c.g0, off, 0, 1); } if (c.g1 && c.g1 !== g1) r.setBindGroup(1, g1 = c.g1);
      for (let j = 0; j < c.nv; j++) if (vb[j] !== c.vb[j] || vo[j] !== c.vo[j]) r.setVertexBuffer(j, vb[j] = c.vb[j], vo[j] = c.vo[j]);
      if (c.vp !== vp) { vp = c.vp; r.setViewport(vp[0], vp[1], vp[2], vp[3], vp[4], vp[5]); } if (c.sc !== sc) { sc = c.sc; r.setScissorRect(sc[0], sc[1], sc[2], sc[3]); }
      if (c.ib) { if (c.ib !== ib || c.ibf !== ibf) r.setIndexBuffer(ib = c.ib, ibf = c.ibf); r.drawIndexed(c.n, c.inst, c.first, 0, c.fi); } else r.draw(c.n, c.inst, c.first, c.fi);
    }
    r.end();
  }
  // how long the graphics chip needs for each part of a frame, where the device can tell
  timing(on) { if (!on || !this.dev.features.has('timestamp-query')) { this.clock = null; return false; } const n = 96; this.clock = { n, i: 0, tags: [], wait: false, set: this.dev.createQuerySet({ type: 'timestamp', count: n * 2 }), a: this.dev.createBuffer({ size: n * 16, usage: GPUBufferUsage.QUERY_RESOLVE | GPUBufferUsage.COPY_SRC }), b: this.dev.createBuffer({ size: n * 16, usage: GPUBufferUsage.COPY_DST | GPUBufferUsage.MAP_READ }), sum: {}, all: 0, frames: 0 }; return true; }
  stamp(tag) { const c = this.clock; if (c.i >= c.n) return undefined; const i = c.i++; c.tags[i] = tag || 'Other'; return { querySet: c.set, beginningOfPassWriteIndex: i * 2, endOfPassWriteIndex: i * 2 + 1 }; }
  async readClock(n, tags) { const c = this.clock; if (!c) return; try { await c.b.mapAsync(GPUMapMode.READ, 0, n * 16); } catch { return; } const t = new BigUint64Array(c.b.getMappedRange(0, n * 16).slice(0)); c.b.unmap(); c.wait = false; let lo = null, hi = null; const S = {}; for (let i = 0; i < n; i++) { const a = t[i * 2], b = t[i * 2 + 1]; if (b < a || !a) continue; if (lo === null || a < lo) lo = a; if (hi === null || b > hi) hi = b; S[tags[i]] = (S[tags[i]] || 0) + Number(b - a) / 1e6; } if (lo === null) return; for (const k in S) c.sum[k] = (c.sum[k] || 0) + S[k]; c.all += Number(hi - lo) / 1e6; c.frames++; }
  mips(e, x) {
    if (!x.gpu) return; const f = x.f[0]; let P = this.mipP.get(f); if (!P) this.mipP.set(f, P = this.dev.createRenderPipeline({ layout: 'auto', vertex: { module: this.fullV, entryPoint: 'v' }, fragment: { module: this.fullV, entryPoint: 'mip', targets: [{ format: f }] } }));
    for (let z = 0; z < x.d; z++) for (let l = 1; l < x.levels; l++) { const g = this.dev.createBindGroup({ layout: P.getBindGroupLayout(0), entries: [{ binding: 0, resource: this.rview(x, l - 1, z) }, { binding: 1, resource: this.lin }] }), r = e.beginRenderPass({ colorAttachments: [{ view: this.rview(x, l, z), loadOp: 'clear', storeOp: 'store' }] }); r.setPipeline(P); r.setBindGroup(0, g); r.draw(3); r.end(); }
  }
  depth(e, j) {      // depth of a picture with several samples a dot: the first sample is taken
    const k = j.f; let P = this.depP.get(k); if (!P) { const m = this.dev.createShaderModule({ code: `@group(0) @binding(0) var t: texture_depth_multisampled_2d; @vertex fn v(@builtin(vertex_index) i: u32) -> @builtin(position) vec4f { return vec4f(vec2f(f32((i << 1u) & 2u), f32(i & 2u)) * 2.0 - 1.0, 0.0, 1.0); } @fragment fn f(@builtin(position) p: vec4f) -> @location(0) vec4f { return vec4f(textureLoad(t, vec2i(p.xy), 0), 0.0, 0.0, 1.0); }` }); this.depP.set(k, P = this.dev.createRenderPipeline({ layout: 'auto', vertex: { module: m, entryPoint: 'v' }, fragment: { module: m, entryPoint: 'f', targets: [{ format: k }] } })); }
    const g = this.dev.createBindGroup({ layout: P.getBindGroupLayout(0), entries: [{ binding: 0, resource: j.from }] }), r = e.beginRenderPass({ colorAttachments: [{ view: j.to, loadOp: 'clear', clearValue: { r: 1, g: 0, b: 0, a: 1 }, storeOp: 'store' }] }); r.setPipeline(P); r.setBindGroup(0, g); r.draw(3); r.end();
  }
}
const W = globalThis.WebGL2RenderingContext; if (W) Object.setPrototypeOf(GL.prototype, W.prototype); Object.defineProperty(GL, 'name', { value: 'WebGL2RenderingContext' });
function hash(s) { let a = 5381, b = 52711; for (let i = 0; i < s.length; i++) { const c = s.charCodeAt(i); a = Math.imul(a, 33) ^ c; b = Math.imul(b, 33) ^ c; } return (a >>> 0).toString(36) + (b >>> 0).toString(36) + s.length.toString(36); }
const hf = new Float32Array(1), hi = new Uint32Array(hf.buffer); function half(v) { hf[0] = v; const x = hi[0], s = x >>> 16 & 0x8000, e = (x >>> 23 & 255) - 112, m = x & 0x7fffff; if (e >= 31) return s | 0x7bff; if (e <= 0) return e < -10 ? s : s | (m | 0x800000) >> 14 - e; return s | e << 10 | m >> 13; }

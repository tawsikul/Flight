// Turns the shaders that three.js writes for WebGL2 (GLSL ES 3.00) into the plain desktop GLSL that the translator "naga" reads,
// and works out where every uniform, texture and attribute lives. Used by gpu.js.
const RX = /\s+|\/\/[^\n]*|\/\*[\s\S]*?\*\/|(0[xX][0-9a-fA-F]+[uU]?|(?:\d+\.\d*|\.\d+|\d+)(?:[eE][+-]?\d+)?[fFuU]?)|([A-Za-z_]\w*)|(\+\+|--|<<=|>>=|<<|>>|<=|>=|==|!=|&&|\|\||\^\^|\+=|-=|\*=|\/=|%=|&=|\|=|\^=|[^\s])/y;
function toks(s) { const o = []; RX.lastIndex = 0; let m; while (RX.lastIndex < s.length && (m = RX.exec(s))) { const t = m[1] || m[2] || m[3]; if (t !== undefined) o.push(t); } return o; }
const ID = /^[A-Za-z_]/, isId = t => t !== undefined && ID.test(t);

// ---- the preprocessor: #define, #if and friends
export function preprocess(src) {
  const mac = new Map(); mac.set('GL_ES', { b: ['1'] }); mac.set('__VERSION__', { b: ['300'] });
  const out = [], st = []; let on = true;
  const expand = (T, ban) => {
    const o = [];
    for (let i = 0; i < T.length; i++) {
      const t = T[i], m = isId(t) ? mac.get(t) : undefined; if (!m || (ban && ban.has(t))) { o.push(t); continue; }
      const nb = new Set(ban); nb.add(t);
      if (!m.p) { for (const q of expand(m.b, nb)) o.push(q); continue; }
      if (T[i + 1] !== '(') { o.push(t); continue; }
      const args = [[]]; let d = 1, j = i + 2; for (; j < T.length && d; j++) { const q = T[j]; if (q === '(') d++; else if (q === ')') { if (!--d) break; } if (q === ',' && d === 1) args.push([]); else args[args.length - 1].push(q); }
      if (d) return null;                                      // the brackets close on a later line
      const ex = args.map(a => expand(a, ban)), b = []; for (const q of m.b) { const k = m.p.indexOf(q); if (k >= 0) b.push(...(ex[k] || [])); else b.push(q); }
      for (const q of expand(b, nb)) o.push(q); i = j;
    } return o;
  };
  const cond = T => {
    const a = []; for (let i = 0; i < T.length; i++) { if (T[i] === 'defined') { const p = T[i + 1] === '('; a.push(mac.has(T[i + (p ? 2 : 1)]) ? '1' : '0'); i += p ? 3 : 1; } else a.push(T[i]); }
    const e = expand(a); let k = 0; const P = [['||'], ['&&'], ['|'], ['^'], ['&'], ['==', '!='], ['<', '>', '<=', '>='], ['<<', '>>'], ['+', '-'], ['*', '/', '%']];
    const un = () => { const t = e[k++]; if (t === '(') { const v = bin(0); k++; return v; } if (t === '!') return +!un(); if (t === '-') return -un(); if (t === '+') return un(); if (t === '~') return ~un(); return isId(t) ? 0 : parseInt(t) || 0; };
    const F = { '||': (a, b) => +(!!a || !!b), '&&': (a, b) => +(!!a && !!b), '|': (a, b) => a | b, '^': (a, b) => a ^ b, '&': (a, b) => a & b, '==': (a, b) => +(a === b), '!=': (a, b) => +(a !== b), '<': (a, b) => +(a < b), '>': (a, b) => +(a > b), '<=': (a, b) => +(a <= b), '>=': (a, b) => +(a >= b), '<<': (a, b) => a << b, '>>': (a, b) => a >> b, '+': (a, b) => a + b, '-': (a, b) => a - b, '*': (a, b) => a * b, '/': (a, b) => Math.trunc(a / b), '%': (a, b) => a % b };
    const bin = l => { if (l === P.length) return un(); let v = bin(l + 1); while (P[l].includes(e[k])) { const f = F[e[k++]]; v = f(v, bin(l + 1)); } return v; };
    return !!bin(0);
  };
  const lines = src.replace(/\/\*[\s\S]*?\*\//g, m => ' ' + '\n'.repeat(m.split('\n').length - 1)).replace(/\\\r?\n/g, ' ').split('\n'); let hold = null;
  for (const ln of lines) {
    const h = /^\s*#\s*(\w+)?(.*)$/.exec(ln);
    if (!h) { if (!on) continue; let T = toks(ln); if (hold) { T = hold.concat(T); hold = null; } const r = expand(T); if (r === null) hold = T; else for (const q of r) out.push(q); continue; }
    const k = h[1], r = h[2];
    if (k === 'ifdef' || k === 'ifndef') { const v = mac.has(toks(r)[0]) === (k === 'ifdef'); st.push([on, v]); on = on && v; }
    else if (k === 'if') { const v = on ? cond(toks(r)) : false; st.push([on, v]); on = on && v; }
    else if (k === 'elif') { const s = st[st.length - 1]; if (s[1]) on = false; else { const v = s[0] ? cond(toks(r)) : false; s[1] = v; on = s[0] && v; } }
    else if (k === 'else') { const s = st[st.length - 1]; on = s[0] && !s[1]; s[1] = true; }
    else if (k === 'endif') on = st.pop()[0];
    else if (!on) continue;
    else if (k === 'define') { const m = /^\s+(\w+)(\(([^)]*)\))?(.*)$/.exec(r); if (m) mac.set(m[1], { p: m[2] ? m[3].split(',').map(q => q.trim()).filter(Boolean) : null, b: toks(m[4]) }); }
    else if (k === 'undef') mac.delete(toks(r)[0]);
  }
  return out;
}

// ---- what a shader declares
const QUAL = new Set(['uniform', 'in', 'out', 'const', 'flat', 'smooth', 'centroid', 'highp', 'mediump', 'lowp', 'invariant', 'varying', 'attribute']), PREC = new Set(['highp', 'mediump', 'lowp']);
const close = (T, i, a, b) => { let d = 0; for (; i < T.length; i++) { if (T[i] === a) d++; else if (T[i] === b && !--d) return i; } throw Error('unclosed ' + a); };
const evalInt = T => { const s = T.join(''); if (!/^[\d+\-*/() ]+$/.test(s)) throw Error('array size ' + s); return Math.trunc(Function('return ' + s)()); };
function declare(T) {
  const S = { structs: new Map(), funcs: [], globals: [], uniforms: [], ins: [], outs: [], consts: new Map() }; T = T.filter(t => !PREC.has(t)); let i = 0;
  const size = a => a.length === 1 && S.consts.has(a[0]) ? S.consts.get(a[0]) : evalInt(a.map(t => S.consts.has(t) ? String(S.consts.get(t)) : t));
  while (i < T.length) {
    if (T[i] === ';') { i++; continue; }
    if (T[i] === 'precision') { while (T[i++] !== ';'); continue; }
    const q = new Set(); while (QUAL.has(T[i]) || T[i] === 'layout') { if (T[i] === 'layout') i = close(T, i, '(', ')') + 1; else q.add(T[i++]); }
    if (T[i] === ';') { i++; continue; }                         // "invariant gl_Position;" and the like
    let ty = T[i++];
    if (ty === 'struct') { const nm = T[i++], e = close(T, i, '{', '}'), mem = []; let k = i + 1; while (k < e) { const mt = T[k++]; for (;;) { const mn = T[k++]; let n = 0; if (T[k] === '[') { const c = close(T, k, '[', ']'); n = size(T.slice(k + 1, c)); k = c + 1; } mem.push({ t: mt, n: mn, a: n }); if (T[k++] !== ',') break; } } S.structs.set(nm, mem); i = e + 1; if (T[i] === ';') { i++; continue; } ty = nm; }
    let ta = 0; if (T[i] === '[') { const c = close(T, i, '[', ']'); ta = size(T.slice(i + 1, c)); i = c + 1; }
    if (isId(ty) && T[i + 1] === '(' && isId(T[i])) {
      const nm = T[i], pe = close(T, i + 1, '(', ')'), P = []; let cur = []; for (const t of T.slice(i + 2, pe)) if (t === ',') { P.push(cur); cur = []; } else cur.push(t); if (cur.length && !(cur.length === 1 && cur[0] === 'void')) P.push(cur);
      if (T[pe + 1] === ';') { i = pe + 2; continue; }         // only announced here, written further on
      const be = close(T, pe + 1, '{', '}');
      const ps = P.map(p => { const w = p.filter(t => !['in', 'const'].includes(t)); const io = ['out', 'inout'].includes(w[0]) ? w.shift() : ''; const t = w[0]; let k = 1, n = 0; if (w[k] === '[') { const c = close(w, k, '[', ']'); n = size(w.slice(k + 1, c)); k = c + 1; } const name = w[k++]; if (w[k] === '[') { const c = close(w, k, '[', ']'); n = size(w.slice(k + 1, c)); } return { io, t, n: name, a: n }; });
      S.funcs.push({ n: nm, t: ty, ta, p: ps, b: T.slice(pe + 2, be) }); i = be + 1; continue;
    }
    for (;;) {
      const nm = T[i++]; let n = ta; if (T[i] === '[') { const c = close(T, i, '[', ']'); n = c === i + 1 ? -1 : size(T.slice(i + 1, c)); i = c + 1; } let init = null;
      if (T[i] === '=') { let d = 0, k = i + 1; for (; k < T.length; k++) { const t = T[k]; if ('([{'.includes(t)) d++; else if (')]}'.includes(t)) d--; else if (!d && (t === ',' || t === ';')) break; } init = T.slice(i + 1, k); i = k; }
      const v = { t: ty, n: nm, a: n, init, flat: q.has('flat'), c: q.has('const') };
      if (q.has('uniform')) S.uniforms.push(v); else if (q.has('in') || q.has('attribute')) S.ins.push(v); else if (q.has('out') || q.has('varying')) S.outs.push(v); else { S.globals.push(v); if (v.c && ty === 'int' && init) { try { S.consts.set(nm, evalInt(init.map(t => S.consts.has(t) ? String(S.consts.get(t)) : t))); } catch { /* not a plain number */ } } }
      if (T[i++] !== ',') break;
    }
  }
  return S;
}
// only what main() really reaches is kept: three.js puts hundreds of helper functions into every shader
function reach(S) {
  const seen = new Set(), used = new Set(), todo = ['main'], F = new Map(), G = new Map(S.globals.map(g => [g.n, g])); for (const f of S.funcs) { if (!F.has(f.n)) F.set(f.n, []); F.get(f.n).push(f); }
  const eat = l => { for (const t of l) if (ID.test(t) && !seen.has(t)) { seen.add(t); used.add(t); todo.push(t); } };
  while (todo.length) { const n = todo.pop(); if (F.has(n)) for (const f of F.get(n)) { eat([f.t, ...f.p.map(p => p.t)]); eat(f.b); } if (G.has(n)) { const g = G.get(n); eat([g.t]); if (g.init) eat(g.init); } if (S.structs.has(n)) eat(S.structs.get(n).map(m => m.t)); }
  S.funcs = S.funcs.filter(f => f.n === 'main' || seen.has(f.n)); S.globals = S.globals.filter(g => seen.has(g.n)); for (const k of [...S.structs.keys()]) if (!seen.has(k)) S.structs.delete(k);
  S.uniforms = S.uniforms.filter(u => seen.has(u.n)); S.used = used; return S;
}

const SAMP = { sampler2D: ['texture2D', '2d', 0], sampler2DArray: ['texture2DArray', '2d-array', 0], samplerCube: ['textureCube', 'cube', 0], sampler3D: ['texture3D', '3d', 0], sampler2DShadow: ['texture2D', '2d', 1] };
const TEXFN = new Set(['texture', 'textureLod', 'textureGrad', 'textureOffset', 'textureLodOffset', 'textureProj', 'texelFetch', 'texelFetchOffset', 'textureSize']);
const GLT = { float: [0x1406, 1], vec2: [0x8B50, 2], vec3: [0x8B51, 3], vec4: [0x8B52, 4], int: [0x1404, 1], ivec2: [0x8B53, 2], ivec3: [0x8B54, 3], ivec4: [0x8B55, 4], uint: [0x1405, 1], uvec2: [0x8DC6, 2], uvec3: [0x8DC7, 3], uvec4: [0x8DC8, 4], bool: [0x8B56, 1], mat2: [0x8B5A, 4], mat3: [0x8B5B, 9], mat4: [0x8B5C, 16], sampler2D: [0x8B5E, 1], sampler2DArray: [0x8DC1, 1], samplerCube: [0x8B60, 1], sampler3D: [0x8B5F, 1], sampler2DShadow: [0x8B62, 1] };
const SLOTS = { mat2: 2, mat3: 3, mat4: 4 }, COL = { mat2: 'vec2', mat3: 'vec3', mat4: 'vec4' };

// Both halves of a program together: they share one block of uniforms.
// opt.ints: attribute names whose numbers arrive as whole numbers, e.g. {tint:'uvec4'}; opt.points: draw every point as a small square
export function convert(vs, fs) {
  const V = reach(declare(preprocess(vs))), F = reach(declare(preprocess(fs)));
  const structs = new Map([...V.structs, ...F.structs]), all = new Map(); for (const u of [...V.uniforms, ...F.uniforms]) { const h = all.get(u.n); if (h && (h.t !== u.t || h.a !== u.a)) throw Error('uniform ' + u.n + ' differs'); all.set(u.n, u); }
  // -- uniforms: a list for getActiveUniform, the layout of the block, and how names are rewritten
  const act = [], block = [], tex = [], rule = new Map(); let off = 16;
  const put = (t, n, gl, a) => {                               // one plain member of the block
    const cnt = Math.max(1, a), c = GLT[t][1]; let decl, sz, al, step;
    if (t === 'bool') { decl = 'int ' + n + '_B' + (a ? '' : ''); al = 4; sz = 4; if (a) throw Error('bool array'); rule.set(n, { k: 'bool' }); }
    else if (SLOTS[t]) { al = 16; step = SLOTS[t] * 16; sz = step * cnt; decl = t + ' ' + n + (a ? `[${a}]` : ''); }
    else if (a) { al = 16; step = 16; sz = 16 * a; if (c === 1 || c === 2) { const b = t === 'float' || t === 'vec2' ? 'vec4' : t[0] === 'u' ? 'uvec4' : 'ivec4'; decl = `${b} ${n}_A[${a}]`; rule.set(n, { k: 'arr', sw: c === 1 ? 'x' : 'xy' }); } else decl = `${t} ${n}[${a}]`; }
    else { al = c === 1 ? 4 : c === 2 ? 8 : 16; sz = c * 4; decl = t + ' ' + n; }
    off = Math.ceil(off / al) * al; block.push(decl); act.push({ name: gl + (a ? '[0]' : ''), type: GLT[t][0], size: cnt, t, off, step: step || sz }); off += sz;
  };
  const samp = (t, n, gl, a) => { if (a) { const at = []; for (let i = 0; i < a; i++) { at.push(tex.length); tex.push({ n: n + '_' + i, t }); } rule.set(n, { k: 'sarr', t }); act.push({ name: gl + '[0]', type: GLT[t][0], size: a, t, tex: at }); } else { rule.set(n, { k: 'samp', t }); act.push({ name: gl, type: GLT[t][0], size: 1, t, tex: [tex.length] }); tex.push({ n, t }); } };
  // big things first keeps the block tight; the order of act does not matter to three.js
  for (const u of all.values()) {
    if (SAMP[u.t]) { samp(u.t, u.n, u.n, u.a); continue; }
    if (structs.has(u.t)) { const m = structs.get(u.t); rule.set(u.n, { k: u.a ? 'structs' : 'struct', t: u.t, m }); for (let i = 0; i < Math.max(1, u.a); i++) for (const q of m) { const base = u.a ? `${u.n}_${i}_${q.n}` : `${u.n}_${q.n}`, gl = u.a ? `${u.n}[${i}].${q.n}` : `${u.n}.${q.n}`; if (SAMP[q.t]) samp(q.t, base, gl, q.a); else put(q.t, base, gl, q.a); } continue; }
    put(u.t, u.n, u.n, u.a);
  }
  const bytes = Math.ceil(off / 16) * 16;
  // -- attributes and what travels from one half to the other
  const attrs = []; let loc = 0; for (const a of V.ins) if (V.used.has(a.n)) { const s = SLOTS[a.t] || 1; attrs.push({ name: a.n, t: a.t, type: GLT[a.t][0], size: 1, loc, slots: s }); loc += s; }
  const vary = []; let vl = 0; for (const o of V.outs) { const i = F.ins.find(q => q.n === o.n); if (!i || !F.used.has(o.n)) continue; vary.push({ ...o, flat: o.flat || i.flat || /^[iu]/.test(o.t), loc: vl }); vl += (SLOTS[o.t] || 1) * Math.max(1, o.a); }
  // -- rewriting the code itself
  const NEST = new Set(['(', '[', '{']);
  let vertexSide = false;
  const rw = (T, own, params) => {
    const o = [], at = locals(T), sc = [params], shadow = t => { for (const s of sc) if (s.has(t)) return true; return false; }; const go = (i, e) => {
      for (; i < e; i++) {
        const t = T[i]; if (t === '{') sc.push(new Set()); else if (t === '}') sc.pop(); if (!ID.test(t) || T[i - 1] === '.') { o.push(t); continue; }
        if (at.has(i)) { sc[sc.length - 1].add(t); o.push(t); continue; }
        if (vertexSide && t === 'texture' && T[i + 1] === '(') { const c = close(T, i + 1, '(', ')'); o.push('textureLod', '('); go(i + 2, c); o.push(',', '0.0', ')'); i = c; continue; }      // away from the picture there is no "how far away am I"
        const p = own.get(t), sh = shadow(t); let r = p && !(sc.length > 1 && sc.slice(1).some(s => s.has(t))) ? p : sh ? null : rule.get(t);
        if (!r) { o.push(t === 'gl_VertexID' ? 'int(gl_VertexIndex)' : t === 'gl_InstanceID' ? 'int(gl_InstanceIndex)' : t === 'gl_FragCoord' ? 'gpuFC' : t === 'gl_PointCoord' ? 'gpuPC' : t === 'gl_PointSize' ? 'gpuPS' : t); continue; }
        if (r.k === 'bool') { o.push('(', t + '_B', '!=', '0', ')'); continue; }
        if (r.k === 'arr') { if (T[i + 1] !== '[') throw Error('whole array ' + t); const c = close(T, i + 1, '[', ']'); o.push(t + '_A', '['); go(i + 2, c); o.push(']', '.', r.sw); i = c; continue; }
        if (r.k === 'struct' || r.k === 'structs') {
          let b = t; if (r.k === 'structs') { const c = close(T, i + 1, '[', ']'); b += '_' + evalInt(T.slice(i + 2, c)); i = c; }
          if (T[i + 1] === '.') { const m = r.m.find(q => q.n === T[i + 2]), fake = b + '_' + m.n; i += 2; if (SAMP[m.t]) throw Error('texture in a struct'); if (m.t === 'bool') o.push('(', fake + '_B', '!=', '0', ')'); else if (rule.get(fake)) { const c = close(T, i + 1, '[', ']'); o.push(fake + '_A', '['); go(i + 2, c); o.push(']', '.', rule.get(fake).sw); i = c; } else o.push(fake); }
          else { o.push(r.t, '('); r.m.forEach((m, k) => { if (k) o.push(','); if (m.t === 'bool') o.push(`(${b}_${m.n}_B!=0)`); else o.push(b + '_' + m.n); }); o.push(')'); }
          continue;
        }
        let nm = t; if (r.k === 'sarr') { const c = close(T, i + 1, '[', ']'); nm += '_' + evalInt(T.slice(i + 2, c)); i = c; }
        const k = T.lastIndexOf(t, i), fn = T[k - 1] === '(' ? T[k - 2] : null;
        if (fn && TEXFN.has(fn)) o.push(r.t, '(', nm, ',', nm + '_S', ')'); else o.push(nm, ',', nm + '_S');
      }
    }; go(0, T.length); return o;
  };
  const text = T => { let s = ''; for (const t of T) { s += t; s += t === ';' || t === '{' || t === '}' ? '\n' : ' '; } return s; };
  const isT = t => t in GLT || structs.has(t), locals = b => { const s = new Set(); for (let i = 0; i + 1 < b.length; i++) if (isT(b[i]) && ID.test(b[i + 1]) && b[i - 1] !== '.') { let d = 0, name = true; for (let k = i + 1; k < b.length; k++) { const t = b[k]; if (name) { if (rule.has(t)) s.add(k); name = false; } if (t === '(' || t === '[' || t === '{') d++; else if (t === ')' || t === ']' || t === '}') { if (--d < 0) break; } else if (!d && t === ';') break; else if (!d && t === ',') name = true; } } return s; };
  const func = f => { const own = new Map(), sh = new Set(), ps = []; for (const p of f.p) { sh.add(p.n); if (SAMP[p.t]) { own.set(p.n, { k: 'samp', t: p.t }); ps.push(`${SAMP[p.t][0]} ${p.n}, sampler ${p.n}_S`); } else ps.push(`${p.io ? p.io + ' ' : ''}${p.t} ${p.n || 'gpu_u' + ps.length}${p.a ? `[${p.a}]` : ''}`); } return { head: `${f.t}${f.ta ? `[${f.ta}]` : ''} ${f.n === 'main' ? 'gpu_main' : f.n}(${ps.join(', ')})`, body: text(rw(f.b, own, sh)) }; };
  const body = S => {
    let s = ''; for (const [n, m] of S.structs) s += `struct ${n} {\n${m.map(q => `${q.t} ${q.n}${q.a ? `[${q.a}]` : ''};`).join('\n')}\n};\n`;
    const G = S.globals; for (const g of G) s += `${g.c ? 'const ' : ''}${g.t} ${g.n}${g.a ? `[${g.a > 0 ? g.a : ''}]` : ''}${g.init ? ' = ' + text(rw(g.init, new Map(), new Set())) : ''};\n`;
    const fs = S.funcs.map(func); for (const f of fs) s += `${f.head} {\n${f.body}}\n`; return s;
  };
  const uni = `layout(std140, set = 0, binding = 0) uniform GpuBlock {\nvec4 gpuV;\n${block.map(b => b + ';').join('\n')}\n};\n`;
  const texs = S => tex.map((t, i) => { const base = t.n.replace(/_\d+$/, ''); return S.used.has(t.n) || S.used.has(base) ? `layout(set = 1, binding = ${i * 2}) uniform ${SAMP[t.t][0]} ${t.n};\nlayout(set = 1, binding = ${i * 2 + 1}) uniform sampler ${t.n}_S;\n` : ''; }).join('');
  const io = (v, dir, l) => { if (SLOTS[v.t] || v.a) { const n = SLOTS[v.t] || 1; let s = ''; for (let k = 0; k < Math.max(1, v.a); k++) for (let c = 0; c < n; c++) s += `layout(location = ${l + k * n + c}) ${v.flat ? 'flat ' : ''}${dir} ${COL[v.t] || v.t} ${v.n}_${k}_${c};\n`; return s + `${v.t} ${v.n}${v.a ? `[${v.a}]` : ''};\n`; } return `layout(location = ${l}) ${v.flat ? 'flat ' : ''}${dir} ${v.t} ${v.n};\n`; };
  const mv = (v, put) => { if (!(SLOTS[v.t] || v.a)) return ''; const n = SLOTS[v.t] || 1; let s = ''; for (let k = 0; k < Math.max(1, v.a); k++) for (let c = 0; c < n; c++) { const a = v.n + (v.a ? `[${k}]` : '') + (SLOTS[v.t] ? `[${c}]` : ''), b = `${v.n}_${k}_${c}`; s += put ? `${b} = ${a};\n` : `${a} = ${b};\n`; } return s; };
  vertexSide = true; const vsBody = body(V); vertexSide = false; const fsBody = body(F), size = V.used.has('gl_PointSize'), pc = F.used.has('gl_PointCoord');
  const vert = opt => {
    const ints = (opt && opt.ints) || {}, pt = opt && opt.points; let s = '#version 450\n' + uni + texs(V), pre = '';
    for (const a of attrs) { if (SLOTS[a.t]) { for (let c = 0; c < a.slots; c++) s += `layout(location = ${a.loc + c}) in ${COL[a.t]} ${a.name}_${c};\n`; s += `${a.t} ${a.name};\n`; pre += `${a.name} = ${a.t}(${Array.from({ length: a.slots }, (_, c) => a.name + '_' + c).join(', ')});\n`; } else if (ints[a.name]) { const [w, sw] = ints[a.name].split('.'); s += `layout(location = ${a.loc}) in ${w} ${a.name}_I;\n${a.t} ${a.name};\n`; pre += `${a.name} = ${a.t}(${a.name}_I${sw ? '.' + sw : ''});\n`; } else s += `layout(location = ${a.loc}) in ${a.t} ${a.name};\n`; }
    for (const v of vary) s += io(v, 'out', v.loc); for (const o of V.outs) if (!vary.find(v => v.n === o.n) && V.used.has(o.n)) s += `${o.t} ${o.n}${o.a ? `[${o.a}]` : ''};\n`;
    if (size) s += 'float gpuPS;\n'; if (pt) s += `layout(location = ${vl}) out vec2 gpuP;\n`;
    s += (pt ? vsBody.replace(/\bgl_VertexIndex\b/g, 'gl_InstanceIndex') : vsBody) + `void main() {\n${pre}gpu_main();\n${vary.map(v => mv(v, true)).join('')}vec4 gpuO = gl_Position;\n`;
    if (pt) s += 'int gpuK = int(gl_VertexIndex);\nvec2 gpuQ = vec2(float(gpuK & 1), float((gpuK >> 1) & 1));\ngpuP = vec2(gpuQ.x, 1.0 - gpuQ.y);\ngpuO.xy += (gpuQ * 2.0 - 1.0) * gpuPS * gpuV.zw * gpuO.w;\n';
    return s + 'gl_Position = vec4(gpuO.x, - gpuO.y * gpuV.x, (gpuO.z + gpuO.w) * 0.5, gpuO.w);\n}\n';
  };
  const frag = opt => {
    const pt = opt && opt.points; let s = '#version 450\n' + uni + texs(F); for (const v of vary) s += io(v, 'in', v.loc); for (const i of F.ins) if (!vary.find(v => v.n === i.n) && F.used.has(i.n)) s += `${i.t} ${i.n}${i.a ? `[${i.a}]` : ''};\n`;
    F.outs.forEach((o, i) => { s += `layout(location = ${i}) out ${o.t} ${o.n};\n`; }); if (F.used.has('gl_FragCoord')) s += 'vec4 gpuFC;\n'; if (pc) s += pt ? `layout(location = ${vl}) in vec2 gpuP;\nvec2 gpuPC;\n` : 'vec2 gpuPC;\n';
    return s + fsBody + `void main() {\n${F.used.has('gl_FragCoord') ? 'gpuFC = vec4(gl_FragCoord.x, gpuV.x > 0.0 ? gl_FragCoord.y : gpuV.y - gl_FragCoord.y, gl_FragCoord.z, gl_FragCoord.w);\n' : ''}${pc && pt ? 'gpuPC = gpuP;\n' : ''}${vary.map(v => mv(v, false)).join('')}gpu_main();\n}\n`;
  };
  return { vert, frag, uniforms: act, attrs, tex: tex.map(t => ({ n: t.n, dim: SAMP[t.t][1], cmp: SAMP[t.t][2], v: V.used.has(t.n) || V.used.has(t.n.replace(/_\d+$/, '')), f: F.used.has(t.n) || F.used.has(t.n.replace(/_\d+$/, '')) })), bytes, outs: F.outs.length, varyings: vl, discard: F.used.has('discard') };
}

shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
#include "res://shaders/web.gdshaderinc"
#include "air.gdshaderinc"
// Water torn open, or earth ripped up, behind a low and fast plane (shock.js). VERTEX = across, up, which sheet; UV.x = which place of the trail
uniform highp sampler2D u_rows : filter_nearest, repeat_disable; uniform sampler2D u_detail : filter_linear_mipmap, repeat_enable; uniform float u_t; uniform int u_first; uniform int u_n;
varying vec4 tq; varying vec4 tk; varying vec3 v_w;
void vertex() {
	int i = min(int(UV.x + 0.5), max(u_n - 1, 0)); i = (u_first + i) % 96; vec4 pt = texelFetch(u_rows, ivec2(0, i), 0), ln = texelFetch(u_rows, ivec2(1, i), 0), sz = texelFetch(u_rows, ivec2(2, i), 0); vec3 cl = VERTEX;
	float a = max(0.0, u_t - pt.w), k = ln.z, kind = ln.w, wet = abs(kind - 1.0) > 0.5 && kind < 2.5 ? 1.0 : 0.0; vec2 l = ln.xy, d = vec2(l.y, -l.x); float w0 = sz.x, V = sz.y, run = sz.z, sup = sz.w, u = cl.x, v = cl.y; vec3 p = pt.xyz;
	float open = 0.10 + 0.34 * smoothstep(0.0, 0.16, a) + 0.95 * (1.0 - exp(-a * 1.4)), h = 0.0, in1 = step(1.1, cl.z);
	if (cl.z < 0.5) { p.xz += l * (u * w0 * open * 1.12); p.y += 0.12; }
	else if (cl.z < 1.5) { float up = wet > 0.5 ? (1.0 - exp(-a * 6.0)) * exp(-a * 0.42) : (1.0 - exp(-a * 2.8)) * (1.0 + 0.22 * a); h = k * (3.6 + w0 * 0.78) * (1.0 + 0.7 * sup) * up * mix(1.0, 1.45, in1); float wob = sin(run * 0.19 + v * 3.0 + a * 2.3) * 0.5 + sin(run * 0.47 - a * 3.1) * 0.3;
		p.xz += l * (u * (w0 * open * mix(0.94, 0.50, in1) + h * (0.12 * v + mix(0.46, 0.22, in1) * v * v) + wob * h * 0.13 * v)) + d * (min(V, 130.0) * 0.16 * (1.0 - exp(-a * 1.7)) * v + wob * h * 0.10 * v); p.y += h * v * (1.0 + 0.16 * wob); }
	else { float off = w0 * 0.6 + 330.0 * a; h = 1.2 + 1.6 * sup; p.xz += l * (u * (off + (v - 0.5) * 2.4)); p.y += 0.1 + v * h; }
	tq = vec4(cl.z < 1.5 ? u : u * (330.0 * a), v, run, a); tk = vec4(k, kind, cl.z, sup); v_w = p; VERTEX = p; vec2 q = p.xz - CAMERA_POSITION_WORLD.xz; VERTEX.y -= dot(q, q) / 12742000.0;
}
void fragment() {
	float a = tq.w, run = tq.z, v = tq.y, k = tk.x, kind = tk.y, wet = kind < 0.5 || (kind > 1.5 && kind < 2.5) ? 1.0 : 0.0, al = 0.0; vec3 dv = normalize(v_w - CAMERA_POSITION_WORLD); float glow = pow(max(dot(dv, g_sun_dir), 0.0), 6.0);
	vec3 day = g_sun_e * (0.185 + 0.30 * glow) + g_amb_up * 0.3183 * 1.05, base = wet > 0.5 ? vec3(0.95, 0.985, 1.0) : (kind > 2.5 ? vec3(0.97) : vec3(0.56, 0.45, 0.31));
	if (tk.z < 0.5) { float u = abs(tq.x), n = texture(u_detail, vec2(run * 0.011, tq.x * 0.75 + 0.2)).r * 0.55 + texture(u_detail, vec2(run * 0.034, tq.x * 2.3 - a * 0.04)).g * 0.60, u1 = u + (n - 0.55) * 0.55, rim = smoothstep(0.42, 0.86, u) * smoothstep(1.0, 0.80, u1) * smoothstep(1.0, 0.95, u);
		if (wet > 0.5) { float torn = smoothstep(0.50 - 0.22 * rim, 0.78 - 0.22 * rim, n + 0.10 * rim), fade = exp(-a * 0.40) * smoothstep(0.0, 0.14, a); al = k * fade * (torn * (0.42 + 0.55 * rim) + 0.16 * (1.0 - u)) * smoothstep(1.02, 0.86, u1); base = mix(vec3(0.10, 0.17, 0.19), base, clamp(torn * 1.5 + rim * 0.4, 0.0, 1.0)); }
		else al = k * exp(-a * 0.55) * smoothstep(0.0, 0.16, a) * smoothstep(0.36, 0.80, n) * (1.0 - u * u) * 0.70; }
	else if (tk.z < 1.5) { float in1 = step(1.1, tk.z), s = tq.x * 0.31 + in1 * 0.47, n1 = texture(u_detail, vec2(run * 0.024 + s, v * 0.26 - a * 0.20)).r, n2 = texture(u_detail, vec2(run * 0.085 + s, v * 0.50 - a * 0.42)).g, n3 = texture(u_detail, vec2(run * 0.29, v * 0.10 + s - a * 0.09)).b, n = n1 * 0.55 + n2 * 0.40 + n3 * 0.28;
		float e = wet > 0.5 ? mix(0.34, 0.84, v) + 0.05 * a : mix(0.27, 0.74, v) + 0.02 * a; al = smoothstep(e - 0.12, e + (wet > 0.5 ? 0.30 : 0.36) + in1 * 0.12, n + 0.10 * (1.0 - v)) * mix(1.0, 0.60, in1) * mix(1.0, 0.62, v) * smoothstep(0.0, 0.13, a) * (wet > 0.5 ? exp(-a * 0.62) : exp(-a * 0.34)) * min(1.0, k * 1.5) * (wet > 0.5 ? 0.92 : 0.84) * smoothstep(-0.02, 0.20, v + (n - 0.52) * 0.5); day *= 0.74 + 0.46 * n; }
	else al = tk.w * k * exp(-abs(tq.x) / 85.0) * (1.0 - v) * 0.40 * smoothstep(0.30, 0.74, texture(u_detail, vec2(run * 0.019 + v * 0.35, v * 0.9 - run * 0.013)).r * 0.6 + texture(u_detail, vec2(run * 0.052 + v * 0.8, v * 1.7 + run * 0.031)).g * 0.45);
	if (al < 0.005) discard; vec3 tt, aa; air(v_w - CAMERA_POSITION_WORLD, CAMERA_POSITION_WORLD.y, tt, aa); ALBEDO = base * day * tt + aa; ALPHA = min(al, 0.96);
	ALBEDO = web3(ALBEDO);
}

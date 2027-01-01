#include "res://shaders/web.gdshaderinc"
#include "air.gdshaderinc"
// Inside a terminal (the "room2-hall" material in solids.js): light from the rows of lamps in the ceiling, softer from below, a little of the day through the
// big window, and a polished floor that mirrors all of it. One material for everything; every corner says what it is made of.
uniform sampler2DArray u_sa : source_color, filter_linear_mipmap_anisotropic, repeat_enable; uniform sampler2DArray u_sr : filter_linear_mipmap, repeat_enable;
uniform sampler2DArray u_nx : filter_linear_mipmap, repeat_enable; uniform sampler2DArray u_ny : filter_linear_mipmap, repeat_enable; uniform vec2 u_sz[22];
uniform mat4 u_to = mat4(1.0);      // world -> the terminal's own axes
uniform float u_lit = 1.0; uniform float u_free = 0.0;      // u_free: a small room somewhere else, not the hall
varying vec3 k_o; varying vec3 k_m; varying vec3 k_v; varying vec3 k_hh; varying flat int kn;
float h3(vec3 i) { return fract(sin(dot(i, vec3(12.71, 31.17, 74.7))) * 43758.5); }
vec3 hall_see(vec3 p, vec3 r, float b) {
	float top = p.y < -0.2 ? -0.36 : 7.05, t = r.y > 1e-3 ? (top - p.y) / r.y : (r.y < -1e-3 ? ((p.y < -0.2 ? -4.4 : 0.0) - p.y) / r.y : 1e4); vec3 lit = vec3(1.0, 0.95, 0.87) * (u_lit * 0.62 + 0.02), q = p + r * t, o; float w = 0.14 + b * t * 0.35;
	if (r.y > 0.0) { float d = abs(fract((q.z + 5.0) / 7.5 + 0.5) - 0.5) * 7.5; o = lit * (0.42 + 2.4 * smoothstep(w * 2.0, 0.0, d) * 0.14 / w * step(-23.0, q.z)); } else o = lit * 0.32;
	if (r.z > 1e-3) { float u = -p.z / r.z, cl = smoothstep(1.10 + b * 2.0, 0.92 - b, u / t); if (cl > 0.0) { vec3 g = p + r * u; float m = abs(fract(g.x * 0.5) - 0.5) * 2.0, pw = 0.05 + b * u * 0.3; float open = p.y < -0.2 ? 0.10 : 1.0; o = mix(o, g_amb_up * (0.34 + 0.5 * smoothstep(-0.1, 0.7, r.y)) * open * (1.0 - 0.75 * smoothstep(pw, 0.0, m) * min(1.0, 0.05 / pw + 0.2)), cl); } }
	else if (r.z < -1e-3) { float u = (-22.5 - p.z) / r.z; if (u > 0.0 && u < t) { vec3 g = p + r * u; o = lit * (g.y > 0.0 && g.y < 3.1 ? 0.75 : 0.40); } }
	return o;
}
#ifdef TALL
// the great hall of Dhaka: the ceiling of stars, and the tall glass at both ends
uniform sampler2D u_vc : source_color, filter_linear_mipmap, repeat_disable;
vec3 tall_see(vec3 p, vec3 r, float b, float un) {
	vec3 lit = vec3(1.0, 0.965, 0.90) * (u_lit * 0.62 + 0.02), o; float top = un > 0.5 ? 5.3 : 17.6, t = r.y > 1e-3 ? (top - p.y) / r.y : (r.y < -1e-3 ? ((p.y > 5.9 ? 6.2 : 0.0) - p.y) / r.y : 1e4); if (r.y <= 0.0) return lit * 0.30; vec3 q = p + r * t; float v = -q.z;
	if (un > 0.5) o = lit * (0.45 + 1.6 * smoothstep(0.5 + b * t * 0.4, 0.0, abs(fract(q.z / 5.5) - 0.5) * 5.5 - 0.2));
	else { float a = v + 0.8 < 95.66 ? abs(fract((v + 0.8) / 27.75 + 0.5) - 0.5) * 2.0 : abs(fract((v + 0.8 - 83.25) / 24.82 + 0.5) - 0.5) * 2.0; o = raw4(textureLod(u_vc, vec2(abs(fract(q.x / 28.11) - 0.5) * 2.0, a), clamp(log2(max(1.0, 146.0 * (t * 0.0016 + b * t * 0.35))), 0.0, 9.0))).rgb * (lit * 0.92 + g_amb_up * 0.10); }
	float e = r.z > 1e-3 ? -p.z / r.z : (r.z < -1e-3 ? (-182.0 - p.z) / r.z : 1e4);
	if (e > 0.0 && e < t * 1.02) { vec3 g = p + r * e; float m = abs(fract(g.x / 4.685) - 0.5) * 2.0, w = 0.05 + b * e * 0.12; o = mix(o, g_amb_up / (1.0 + dot(g_amb_up, vec3(0.33)) / 0.95) * (0.45 + 0.5 * r.y) * vec3(0.78, 0.95, 0.95) * (1.0 - 0.6 * smoothstep(w, 0.0, m) * min(1.0, 0.05 / w + 0.2)), smoothstep(t * 1.02, t * 0.80, e)); }
	return o;
}
#endif
void vertex() { mat4 m = u_to * MODEL_MATRIX; k_o = VERTEX; k_m = NORMAL; kn = int(UV2.x + 0.5); k_hh = (m * vec4(VERTEX, 1.0)).xyz; k_v = k_hh - (u_to * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz; }
void fragment() {
	vec3 c = COLOR.rgb; vec3 k_h = mix(k_hh, vec3(0.0, 1.2, -5.0), u_free);
	if (kn == 6) { ALBEDO = c * (1.6 * u_lit + 0.06) + c * g_amb_up * 0.12; }
	else {
		vec3 p = k_o, n = normalize(k_m); float ly = 0.0, ro = 0.9, bk = 1.0, bend = 0.0;
		if (kn == 0) { ly = 5.0; bk = 0.5; ro = 0.95; } else if (kn == 1) { ly = 11.0; ro = 1.0; } else if (kn == 2) { ly = 20.0; ro = 1.0; }
		else if (kn == 3) { ly = 8.0; ro = 0.16; vec2 q = abs(fract(p.xz / 1.2) - 0.5) * 1.2, aq = fwidth(p.xz) + 0.0008; float fl = step(0.5, abs(n.y)); float e = 1.0 - min(smoothstep(0.6 - 0.0035 - aq.x, 0.6 - 0.0035, q.x) * fl + smoothstep(0.6 - 0.0035 - aq.y, 0.6 - 0.0035, q.y) * fl, 1.0); c *= mix(0.55, 1.0, mix(1.0, e, clamp(0.006 / max(aq.x, aq.y), 0.0, 1.0))) * (0.96 + 0.07 * h3(floor(p / 1.2) * fl)); ro = mix(0.6, ro, e); }
		else if (kn == 4) { ly = 10.0; bk = 0.8; ro = 0.42; } else if (kn == 5) { ly = 0.0; ro = 0.30; bk = 0.6; } else if (kn == 7) { ly = 4.0; ro = 0.30; }
		else if (kn == 8) { ly = 10.0; ro = 0.5; float sx = (abs(n.x) > 0.5 ? p.z : p.x) / 0.09, sf = abs(fract(sx) - 0.5), sa = fwidth(sx); float gp = smoothstep(0.33 - sa, 0.33 + sa, sf); gp = mix(gp, 0.34, smoothstep(0.35, 0.9, sa)); c *= 1.0 - 0.86 * gp; bend = (fract(sx) - 0.5) * 2.0 * (1.0 - gp) * 0.35 * (1.0 - smoothstep(0.3, 0.8, sa)); }
		else if (kn == 9) { ly = 1.0; ro = 0.7; } else if (kn == 10) { ly = 3.0; ro = 0.95; }
		vec3 a = abs(n); vec2 u; vec3 sx3; vec3 sy3;
		if (a.y > 0.5) { u = p.xz; sx3 = vec3(1.0, 0.0, 0.0); sy3 = vec3(0.0, 0.0, 1.0); } else if (a.x > a.z) { u = p.zy; sx3 = vec3(0.0, 0.0, 1.0); sy3 = vec3(0.0, 1.0, 0.0); } else { u = p.xy; sx3 = vec3(1.0, 0.0, 0.0); sy3 = vec3(0.0, 1.0, 0.0); }
		vec2 s = u_sz[int(ly + 0.5)]; vec3 at = vec3(u / s.x, ly); vec3 sfc = raw4(texture(u_sa, at)).rgb * 3.125; ro = clamp(ro * texture(u_sr, at).r / s.y, 0.04, 1.0); vec2 b = vec2(texture(u_nx, at).r, texture(u_ny, at).r) * 2.0 - 1.0;
#ifdef TALL
		if (kn == 3) { sfc = mix(sfc, vec3(1.0), 0.72); b *= 0.12; }
#endif
		c *= sfc;
		n = normalize(n + (sx3 * b.x + sy3 * b.y) * bk + (abs(k_m.x) > 0.5 ? vec3(0.0, 0.0, bend) : vec3(bend, 0.0, 0.0)));
		float dist = length(k_v); vec3 v = k_v / max(dist, 1e-3), r = reflect(v, n); float fr = pow(1.0 - clamp(-dot(v, n), 0.0, 1.0), 5.0), up = n.y, l = 0.62 + 0.30 * up + 0.10 * abs(n.x);
		vec3 lit = vec3(1.0, 0.985, 0.96) * (u_lit * 0.62 + 0.02), day = mix(vec3(dot(g_amb_up, vec3(0.3, 0.6, 0.1))), g_amb_up, 0.3), o;
#ifdef TALL
		float v1 = -k_h.z, hi = step(5.9, k_h.y), un = (1.0 - hi) * smoothstep(26.5, 29.5, v1); l *= 1.0 - 0.20 * exp(-(k_h.y - 6.2 * hi) * 3.0) * (1.0 - abs(n.y)) * step(0.0, k_h.y - 6.2 * hi); l *= mix(1.0, 0.80, un);
		float win = (0.42 * exp(-max(v1, 0.0) / 15.0) + 0.42 * exp(-max(182.0 - v1, 0.0) / 16.0) + 0.12) * mix(1.0, 0.25, un) * (0.55 + 0.45 * clamp(abs(n.z) * 0.8 + 0.4 * n.y, 0.0, 1.0)); o = c * (l * lit + day * win);
		float F = (0.045 + 0.955 * fr * (1.0 - ro * 0.8)) * (1.0 - smoothstep(0.45, 0.95, ro)); if (kn == 3) { F = 0.10 + 0.66 * fr; ro = 0.085; } if (F > 0.004) o = o * (1.0 - F * 0.6) + tall_see(k_h, r, ro * ro, un) * F;
#else
		float low = step(k_h.y, -0.2), in1 = clamp(-k_h.z, 0.0, 32.0); l *= mix(1.0, 0.86, low); l *= 1.0 - 0.22 * smoothstep(0.5, 0.0, low > 0.5 ? -0.36 - k_h.y : 7.6 - k_h.y) * (1.0 - abs(n.y)); l *= 1.0 - 0.26 * exp(-(low > 0.5 ? k_h.y + 4.4 : max(k_h.y, 0.0)) * 3.0) * (1.0 - abs(n.y));
		float win = mix(0.62 * exp(-in1 / 9.0) + 0.10, 0.07, low) * (0.45 + 0.55 * clamp(n.z * 0.9 + 0.35 + 0.35 * n.y, 0.0, 1.0)); o = c * (l * lit + day * win);
		float F = (0.045 + 0.955 * fr * (1.0 - ro * 0.8)) * (1.0 - smoothstep(0.45, 0.95, ro)); if (F > 0.004) o += hall_see(k_h, r, ro * ro) * F;
		if (u_free > 0.5) { float l2 = 0.62 + 0.30 * up + 0.10 * abs(n.x); o = c * l2 * lit + c * day * (0.11 + 0.08 * abs(n.x)) + (1.0 - smoothstep(0.3, 0.7, ro)) * smoothstep(0.55, 1.0, r.y) * 0.22 * (0.3 + 0.7 * fr) * lit; }      // a room of its own: no hall to mirror
#endif
		ALBEDO = o;
	}
	ALBEDO = web3(ALBEDO);
}

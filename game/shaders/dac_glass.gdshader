shader_type spatial;
render_mode cull_disabled, fog_disabled;
#include "res://shaders/web.gdshaderinc"
#include "air.gdshaderinc"
uniform sampler2D u_vc : source_color, filter_linear_mipmap_anisotropic, repeat_disable; uniform float u_lit = 1.0;
// The tall teal glass of Dhaka's Terminal 3 from outside (the "dacglass" material in dhaka.js): behind it the real ceiling of stars, the floors and the columns, followed for every line of sight.
varying vec3 g_p; varying vec3 g_v; varying vec3 g_n;
float gh(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
vec2 vault_uv(vec2 p) { float r = p.y + 0.8; float a = r < 95.66 ? abs(fract(r / 27.75 + 0.5) - 0.5) * 2.0 : abs(fract((r - 83.25) / 24.82 + 0.5) - 0.5) * 2.0; return vec2(abs(fract(p.x / 28.11) - 0.5) * 2.0, a); }
vec3 look_in(vec3 p, vec3 d, float px, vec3 n) {
	vec3 lit = vec3(1.0, 0.965, 0.90) * (u_lit * 0.62 + 0.02), c; float fl = p.y > 6.2 ? 6.2 : (p.y > 0.0 ? 0.0 : -4.4), t = d.y > 0.0 ? (17.6 - p.y) / max(d.y, 1e-3) : (fl - p.y) / min(d.y, -1e-3), tw = 70.0; if (p.y < 0.0 && d.y > 0.0) t = (-0.6 - p.y) / max(d.y, 1e-3);
	bool wall = t > tw; t = min(t, tw); vec3 q = p + d * t; float w = px * t;
	vec3 star = raw4(textureLod(u_vc, vault_uv(vec2(q.x, -q.z)), log2(max(w * 146.0, 1.0)))).rgb;
	if (wall) c = vec3(0.46, 0.45, 0.42) * (0.7 + 0.3 * gh(floor(q.xz / 6.0))); else if (d.y > 0.0 && p.y > 0.0) c = star * 0.95 + vec3(0.10) * exp(-w * 2.0); else if (d.y > 0.0) c = vec3(0.45); else c = vec3(0.50, 0.47, 0.42) * (1.0 - 0.25 * step(0.93, gh(floor(q.xz / 1.7))));
	c *= lit * exp(-t / 70.0); c += g_amb_up * 0.10 * exp(-t / 14.0) * vec3(0.5);
	if (abs(n.z) >= 0.5) for (int i = 0; i < 3; i++) {
		float z = -(float(i + 1) * 27.75 - 0.8), tt = (z - p.z) / d.z; if (tt <= 0.0 || tt >= t) continue;
		vec3 s = p + d * tt; float a = abs(fract(s.x / 28.11) - 0.5) * 28.11, hw = 1.15 + clamp((s.y - 10.9) * 0.25, 0.0, 0.5) + max(0.0, s.y - 12.8) * 0.9; float k = smoothstep(hw + px * tt, hw - px * tt, a) * step(s.y, 17.5); c = mix(c, vec3(0.55, 0.565, 0.56) * (lit * 0.8 + g_amb_up * 0.10 * exp(-tt / 14.0)), k);
	}
	return c;
}
void vertex() { vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; g_p = VERTEX; g_n = NORMAL; g_v = inverse(mat3(MODEL_MATRIX)) * (wp - CAMERA_POSITION_WORLD); vec2 d = wp.xz - CAMERA_POSITION_WORLD.xz; VERTEX.y -= dot(d, d) / 12742000.0; }
void fragment() {
	vec3 n = normalize(g_n); float gq = length(g_v); vec3 gd = g_v / max(gq, 0.001); bool side = abs(n.x) > 0.5; vec2 gc = floor(vec2((side ? g_p.z : g_p.x) / 2.343, g_p.y / 3.1));
	ALBEDO = vec3(0.0052, 0.0212, 0.0252); ROUGHNESS = 0.05; METALLIC = 0.35;
	vec2 w = (vec2(gh(gc), gh(gc + 5.7)) - 0.5) * 0.010; NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(side ? vec3(0.0, w.y, w.x) : vec3(w.x, w.y, 0.0), 0.0)).xyz * (1.0 - smoothstep(150.0, 900.0, gq)));
	float px = length(fwidth(g_p)), fr = 1.0 - abs(dot(gd, n)); EMISSION = look_in(g_p, gd, px / max(gq, 1.0), n) * mix(vec3(1.30, 1.36, 1.20), vec3(0.42, 0.72, 0.74), smoothstep(0.02, 0.35, dot(g_amb_up, vec3(0.33)))) * (1.0 - 0.8 * pow(fr, 4.0));
	AIR_ONLY
	WEB_LIT
}
WEB_LIGHT

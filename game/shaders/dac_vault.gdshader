shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, cull_disabled;
#include "res://shaders/web.gdshaderinc"
#include "air.gdshaderinc"
uniform sampler2D u_vc : source_color, filter_linear_mipmap_anisotropic, repeat_disable; uniform float u_lit = 1.0;
// The ceiling of stars in Dhaka's Terminal 3 and the columns that carry it (the "dacvault" material in dhaka.js). One quarter of a column with its share of the ceiling is drawn
// again and again, mirrored to all sides. INSTANCE_CUSTOM: where its column stands (along, in), how it is stretched inwards, and its side with 2 for a window in the roof.
uniform sampler2D u_vn : filter_linear_mipmap_anisotropic, repeat_disable; uniform float curve = 1.0;
varying vec3 k_v; varying vec3 n_v; varying vec3 p_v; varying vec2 s_v; varying float sky_v;
float bx(vec2 p, vec4 b) { vec2 q = min(p - b.xy, b.zw - p); return min(q.x, q.y); }
float roof_in(vec2 p) { p.x = abs(p.x); return max(max(bx(p, vec4(-400.0, -14.7, 365.5, 96.0)), bx(p, vec4(309.3, -70.2, 365.5, 60.0))), bx(p, vec4(-400.0, 60.0, 196.7, 220.0))); }
void vertex() {
	float su = sign(INSTANCE_CUSTOM.a), sv = sign(INSTANCE_CUSTOM.b); k_v = vec3(UV, UV2.x); sky_v = abs(INSTANCE_CUSTOM.a); s_v = vec2(su, sv); n_v = vec3(NORMAL.x * su, NORMAL.y, NORMAL.z * sv);
	p_v = vec3(INSTANCE_CUSTOM.r + VERTEX.x * su, VERTEX.y, -INSTANCE_CUSTOM.g + VERTEX.z * INSTANCE_CUSTOM.b);
	vec2 d = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz - CAMERA_POSITION_WORLD.xz; VERTEX.y -= curve * dot(d, d) / 12742000.0;
}
void fragment() {
	vec3 n = normalize(n_v), c, o; vec2 p = vec2(p_v.x, -p_v.z); float d = roof_in(p), day = 0.80 * exp(-max(d, 0.0) / 10.0) + 0.085, shut = 1.0, glow = 0.0;
	vec2 uv = k_v.xy; vec3 tc = raw4(texture(u_vc, uv)).rgb, t = texture(u_vn, uv).rgb; float a = k_v.x, w = fwidth(a), jw = fwidth(p_v.y);
	if (k_v.z < 0.5) {
		c = tc; vec2 s = (t.xy - 0.502) * 2.0; float k = clamp(-n.y, 0.12, 1.0); vec3 T = normalize(vec3(k * s_v.x, n.x, 0.0)), B = normalize(vec3(0.0, n.z, k * s_v.y)); n = normalize(n + (T * s.x + B * s.y) * 1.5);
		vec2 q = (1.0 - uv) * 8.0; glow = step(0.51, t.z) * (t.z - 0.5) * 2.0; float ww = max(q.x, q.y); shut = sky_v > 1.5 ? smoothstep(1.35, 1.75, ww) : 1.0; float ho = clamp(t.z * 2.04, 0.0, 1.0) * (1.0 - shut) * (1.0 - step(0.01, glow)); c = mix(c, c * 0.35, ho); o = g_amb_up * (2.6 * ho) + vec3(1.0, 0.93, 0.80) * glow * (1.4 * u_lit + 0.05);
	} else {
		float f = fract(a), e = min(f, 1.0 - f) * 0.2875; w *= 0.2875; float rib = 1.0 - smoothstep(0.030 - w, 0.030 + w, e), sd = (1.0 - smoothstep(0.03, 0.075 + w, e)) * (1.0 - rib); rib = mix(rib, 0.22, smoothstep(0.05, 0.2, w)); c = mix(vec3(0.60, 0.62, 0.615), vec3(0.72, 0.735, 0.73), rib) * (1.0 - 0.34 * sd);
		vec3 T = abs(n.z) > abs(n.x) ? vec3(s_v.x, 0.0, 0.0) : vec3(0.0, 0.0, s_v.y); n = normalize(n + T * sd * (f < 0.5 ? 1.0 : -1.0) * 0.5);
		float y = p_v.y, j = min(abs(y - 10.9), min(abs(y - 12.8), abs(y - 8.6))); c *= 1.0 - 0.6 * (1.0 - smoothstep(0.02, 0.03 + jw, j)); c *= mix(0.72, 1.0, smoothstep(0.0, 0.5, y > 6.0 ? y - 6.2 : (y > -0.1 ? y : y + 4.4))); if ((y > 6.2 && y < 6.45) || (y > 0.0 && y < 0.25)) c *= 0.55; o = vec3(0.0);
	}
	float up = 0.5 - 0.5 * n.y, side = abs(n.x) * 0.10 + max(n.z, 0.0) * 0.10; vec3 lit = vec3(1.0, 0.965, 0.90) * (u_lit * 0.62 + 0.02) * (0.52 + 0.40 * up + side);
	vec2 g = vec2(roof_in(p + vec2(1.5, 0.0)) - d, roof_in(p + vec2(0.0, 1.5)) - d) / 1.5; float to_out = max(0.0, dot(vec2(n.x, -n.z), -g));
	o += c * (lit * mix(0.55, 1.0, smoothstep(-2.0, 14.0, d)) + g_amb_up * (day * (0.55 + 0.55 * up + 0.9 * to_out)));
	vec3 wq = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, thr, add; air(wq - CAMERA_POSITION_WORLD, CAMERA_POSITION_WORLD.y, thr, add); ALBEDO = web3(o * thr + add);
}

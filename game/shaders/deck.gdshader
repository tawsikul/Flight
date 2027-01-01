shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
#include "res://shaders/web.gdshaderinc"
// The grey cloud layer (weather.js): dark and folded from below, a white floor from above. Right under it, or looking along it, you see grey wool and no pattern.
#include "air.gdshaderinc"
uniform sampler2D u_detail : repeat_enable, filter_linear_mipmap;
uniform float u_cov = 0.0; uniform float u_low = 0.0;
const float DECK = 1750.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 rel = wp - CAMERA_POSITION_WORLD; vec2 d1 = vec2(TIME * 0.00022, TIME * 0.0001);
	vec2 g = wp.xz + (vec2(textureLod(u_detail, wp.zx / 21000.0, 3.0).g, textureLod(u_detail, wp.xz / 17000.0, 3.0).b) - 0.5) * 1500.0;      // soft rolls and folds, large ones first
	float a = textureLod(u_detail, g / 38000.0 + d1 * 0.3, 3.5).r, b = textureLod(u_detail, g.yx / 14000.0 - d1, 3.5).g, c = textureLod(u_detail, g / 4700.0 + d1 * 2.0, 3.0).b, n = 0.5 + ((a - 0.5) * 1.0 + (b - 0.5) * 0.8 + (c - 0.5) * 0.30);
	float gap = abs(rel.y), near = smoothstep(140.0, 1100.0, gap) * smoothstep(0.05, 0.42, gap / max(1.0, length(rel))); n = mix(0.5 + (n - 0.5) * 0.10, n, near);
	if (near < 0.98) { float s = gap * 5.0 + 400.0, m1 = textureLod(u_detail, wp.xz / s / 3.1 + d1 * 4.0, 4.0).g, m2 = textureLod(u_detail, wp.zx / s / 1.3 - d1 * 6.0, 4.0).r; n += ((m1 - 0.5) * 0.16 + (m2 - 0.5) * 0.09) * (1.0 - near) * smoothstep(0.10, 0.5, gap / max(1.0, length(rel))); }
	float al = smoothstep(1.02 - u_cov - 0.10, 1.02 - u_cov + 0.16, n) * step(0.01, u_cov); float dist = length(rel);
	vec3 under = g_fog_c * (1.16 - 0.46 * smoothstep(0.38, 0.62, n)) * mix(1.0, 0.72, u_low), over = (g_sun_e * max(g_sun_dir.y, 0.02) * 0.30 + sky_at(vec3(0.0, 1.0, 0.0)) * 1.5) * (0.62 + 0.8 * smoothstep(0.36, 0.66, n));
	vec3 col = mix(under, over, step(DECK, CAMERA_POSITION_WORLD.y)); vec3 thr, add; air(rel, CAMERA_POSITION_WORLD.y, thr, add);
	ALBEDO = col * thr + add; ALPHA = al * smoothstep(0.0, 160.0, abs(rel.y) + dist * 0.02);
	ALBEDO = web3(ALBEDO);
}

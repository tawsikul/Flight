shader_type spatial;
render_mode unshaded, cull_back, fog_disabled, shadows_disabled;
#include "res://shaders/web.gdshaderinc"
// The sea round the island, as in the browser game (terrain.js): the sky mirrored in small waves, more of it the flatter you look, the land and planes mirrored
// when you fly low (u_refl), the sun's glitter, clear green shallows over the sandy bed, foam where the water meets the shore.
#include "air.gdshaderinc"
uniform sampler2D u_waves : repeat_enable, filter_linear_mipmap;
uniform sampler2D u_hgt : filter_linear, repeat_disable;
uniform sampler2D u_refl : filter_linear, repeat_disable;
uniform mat4 u_refl_m; uniform float u_refl_k = 0.0;
uniform float u_size = 36000.0; uniform float u_cell = 46.875;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 rel = wp - CAMERA_POSITION_WORLD; float dist = length(rel); vec3 v = -rel / dist; float t = TIME;
	vec2 iuv = (wp.xz + u_size * 0.5 + u_cell * 0.5) / (u_size + u_cell);
	float inside = step(max(abs(iuv.x - 0.5), abs(iuv.y - 0.5)), 0.5); float land = mix(-60.0, texture(u_hgt, iuv).r, inside); if (land > 1.5) discard; float deep = max(0.0, -land);
	vec3 a = texture(u_waves, wp.xz / 61.0 + vec2(0.013, 0.008) * t).xyz, b = texture(u_waves, wp.zx / 23.0 + vec2(-0.03, 0.021) * t).xyz, c = texture(u_waves, wp.xz / 340.0 + vec2(0.004, -0.003) * t).xyz, d = texture(u_waves, wp.xz / 1900.0 + 0.3).xyz;
	float f1 = 1.0 - smoothstep(150.0, 2500.0, dist), f2 = 1.0 - smoothstep(40.0, 500.0, dist), f3 = 1.0 - smoothstep(1500.0, 16000.0, dist);
	vec2 s = (a.xy - 0.5) * 0.34 * f1 + (b.xy - 0.5) * 0.26 * f2 + (c.xy - 0.5) * 0.22 * f3 + (d.xy - 0.5) * 0.05; vec3 n = normalize(vec3(-s.x, 1.0, -s.y));
	float nv = max(dot(n, v), 0.02), fr = 0.02 + 0.98 * pow(1.0 - nv, 5.0); fr *= mix(0.72, 1.0, f1);
	vec3 r = reflect(-v, n); r.y = abs(r.y) + 0.01; vec3 sky = sky_at(normalize(r));
	if (u_refl_k > 0.0) { vec4 q = u_refl_m * vec4(wp.x, 0.0, wp.z, 1.0); vec2 ruv = vec2(0.5 + 0.5 * q.x / q.w, 0.5 - 0.5 * q.y / q.w) + s * vec2(0.16, 0.10); vec3 rf = texture(u_refl, clamp(ruv, 0.002, 0.998)).rgb; sky = mix(sky, rf, u_refl_k * step(0.0, q.w)); }
	float sh = cloud_shade(wp); vec3 light = g_sun_e * sh * max(g_sun_dir.y, 0.0) / 3.14159 + sky_at(vec3(0.0, 1.0, 0.0)) * 0.9;
	vec3 body = mix(vec3(0.035, 0.12, 0.115), vec3(0.006, 0.030, 0.050), 1.0 - exp(-deep * 0.16)); vec3 bed = vec3(0.34, 0.30, 0.21) * exp(-deep * vec3(0.75, 0.30, 0.24)); vec3 col = (body + bed * 0.6) * light;
	vec3 h = normalize(g_sun_dir + v); float nh = max(dot(n, h), 0.0), rough = mix(0.0016, 0.012, 1.0 - f1); float D = rough / (3.14159 * pow(nh * nh * (rough - 1.0) + 1.0, 2.0));
	col = mix(col, sky, fr) + g_sun_e * sh * min(D * 0.05 * (0.02 + 0.98 * pow(1.0 - max(dot(h, v), 0.0), 5.0)), 6.0) * step(0.0, g_sun_dir.y);
	float swash = sin(t * 0.7 + wp.x * 0.02 + wp.z * 0.017) * 0.35; float foam = smoothstep(1.5, 0.1, deep + swash + (a.z - 0.5) * 2.4) * smoothstep(0.35, 0.62, b.z * 0.6 + a.z * 0.55) * (1.0 - smoothstep(3000.0, 9000.0, dist)); foam += smoothstep(0.70, 0.80, a.z * 0.5 + c.z * 0.5) * 0.35 * f1 * step(6.0, deep);
	col = mix(col, vec3(0.8) * light, clamp(foam, 0.0, 1.0) * 0.85);
	vec3 thr, add; air(rel, CAMERA_POSITION_WORLD.y, thr, add); ALBEDO = col * thr + add;
	ALBEDO = web3(ALBEDO);
}

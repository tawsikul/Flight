shader_type spatial;
render_mode cull_back, fog_disabled, ambient_light_disabled, specular_disabled;
#include "res://shaders/web.gdshaderinc"
#include "air.gdshaderinc"
// The island's ground. The shape comes from the height picture (same numbers the flight model lands on); the colours follow the browser game's rules:
// grass, fields, woods, rock and snow chosen by the cover and slope pictures.
uniform sampler2D u_hgt : filter_nearest, repeat_disable;
uniform sampler2D u_slope : repeat_disable;
uniform sampler2D u_cover : repeat_disable;
uniform sampler2D u_detail : repeat_enable;
uniform sampler2D t_gr : source_color, filter_linear_mipmap_anisotropic, repeat_enable; uniform sampler2D t_gr_n : filter_linear_mipmap, repeat_enable;      // a scan of real grass
uniform sampler2D t_rk : source_color, filter_linear_mipmap_anisotropic, repeat_enable; uniform sampler2D t_rk_n : filter_linear_mipmap, repeat_enable;      // and of real rock
uniform sampler2DArray t_far : source_color, repeat_enable;      // 0 fields, 1 woods, 2 rock. In one, because Safari and phones give a shader 16 picture slots, and the engine keeps four of them
uniform float u_size = 36000.0;
uniform float u_n = 768.0;
uniform float u_wet = 0.0;
uniform float u_snow = 0.0;
varying vec3 wp; varying float shade;

float h_at(vec2 xz) {
	vec2 g = clamp((xz + u_size * 0.5) / (u_size / u_n), vec2(0.0), vec2(u_n - 0.001));
	ivec2 i = ivec2(floor(g)); vec2 f = g - vec2(i);
	float a = texelFetch(u_hgt, i, 0).r, b = texelFetch(u_hgt, i + ivec2(1, 0), 0).r, c = texelFetch(u_hgt, i + ivec2(0, 1), 0).r, d = texelFetch(u_hgt, i + ivec2(1, 1), 0).r;
	return f.x + f.y <= 1.0 ? a + (b - a) * f.x + (c - a) * f.y : d + (c - d) * (1.0 - f.x) + (b - d) * (1.0 - f.y);      // the same two triangles the wheels stand on
}
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX.x, 0.0, VERTEX.z, 1.0)).xyz;
	float skirt = VERTEX.y;
	w.y = h_at(w.xz) - skirt * 14.0;
	wp = w;
	VERTEX.y = w.y;
}
void fragment() {
	if (CAMERA_POSITION_WORLD.y < 0.0 && wp.y < 0.0) discard;      // the picture for the mirror in the sea is taken from under the water: nothing below the surface belongs in it
	float dist = length(wp - CAMERA_POSITION_WORLD);
	vec2 iuv = (wp.xz + u_size * 0.5) / u_size;
	vec3 sl = texture(u_slope, iuv).xyz; vec3 gn; gn.xz = sl.xy * 2.0 - 1.0; gn.y = sqrt(max(0.04, 1.0 - dot(gn.xz, gn.xz)));
	vec3 cov = texture(u_cover, iuv).rgb;
	vec3 big = texture(u_detail, wp.xz / 610.0).rgb, mid = vec3(0.5);
	if (dist < 6000.0) mid = texture(u_detail, wp.xz / 47.0).rgb;
	vec3 fine = vec3(0.5); if (dist < 220.0) fine = texture(u_detail, wp.xz / 3.7).rgb;
	float near_k = 1.0 - smoothstep(25.0, 220.0, dist), mid_k = 1.0 - smoothstep(300.0, 1800.0, dist);
	float mix_n = smoothstep(0.42, 0.58, big.r * 0.6 + mid.g * 0.4);
	float blk = smoothstep(0.47, 0.53, texture(u_detail, wp.xz / 9100.0).r);
	vec3 field_c = mix(raw4(texture(t_far, vec3(wp.xz / 2300.0, 0.0))).rgb, raw4(texture(t_far, vec3(wp.zx / 2750.0 + 0.37, 0.0))).rgb, blk);
	vec3 wood_c = mix(raw4(texture(t_far, vec3(wp.xz / 1500.0, 1.0))).rgb, raw4(texture(t_far, vec3(wp.zx / 1130.0 + 0.21, 1.0))).rgb, blk) * 0.85;
	float low_k = 1.0 - smoothstep(120.0, 900.0, dist);
	wood_c = mix(wood_c, vec3(0.060, 0.066, 0.030) * (0.6 + 0.8 * mid.g) * (0.8 + 0.4 * big.r), low_k * 0.85);
	field_c = mix(field_c, mix(vec3(0.17, 0.17, 0.065), vec3(0.23, 0.19, 0.10), mix_n) * (0.7 + 0.6 * mid.r), low_k * 0.45);
	vec3 grass = mix(vec3(0.112, 0.150, 0.044), vec3(0.190, 0.196, 0.075), mix_n) * (0.78 + 0.44 * big.g); grass = mix(grass, field_c * 1.05, 0.28);
	float dry = smoothstep(200.0, 900.0, wp.y); grass = mix(grass, vec3(0.205, 0.185, 0.095) * (0.7 + 0.6 * big.b), dry * 0.75);
	vec2 ruv = abs(gn.x) > abs(gn.z) ? wp.zy : wp.xy;
	vec3 rock_c = raw4(texture(t_far, vec3(mix(wp.xz / 260.0, ruv / 260.0, step(gn.y, 0.72)), 2.0))).rgb;
	{	// layers of stone lying across the cliffs, worn bright on the ledges and dark in the cracks
		float tilt = (wp.x * 0.7 + wp.z * 0.4) * 0.12; vec2 su = vec2((wp.y + tilt) / 150.0 + (big.r - 0.5) * 1.6, (wp.x - wp.z) / 2600.0);
		vec3 q = texture(u_detail, su).rgb; float st = q.r * 0.6 + q.g * 0.4; float steep = smoothstep(0.93, 0.62, gn.y);
		rock_c *= vec3(0.84, 0.79, 0.73) * (0.86 + 0.28 * mid.g) * mix(1.08, 0.62 + 0.80 * smoothstep(0.36, 0.64, st), 0.30 + 0.70 * steep); rock_c = mix(rock_c, rock_c * vec3(1.07, 0.97, 0.84), smoothstep(0.4, 0.6, big.r) * 0.8);
	}
	float edge = (mid.r - 0.5) * 0.5 + (big.g - 0.5) * 0.4; float w_k = smoothstep(0.35, 0.62, cov.r + edge * 0.7), f_k = smoothstep(0.35, 0.6, cov.g + edge * 0.3); float g_rock = smoothstep(0.32, 0.62, cov.b + edge);
	vec3 col = mix(grass, field_c, f_k); col = mix(col, wood_c, w_k); col = mix(col, rock_c, g_rock);
	float g_snow = smoothstep(1360.0, 1620.0, wp.y + edge * 420.0 + gn.z * 180.0) * smoothstep(0.52, 0.75, gn.y);
	g_snow = max(g_snow, smoothstep(0.0, 0.9, u_snow * 1.25 - (1.0 - smoothstep(0.35, 0.8, gn.y)) * 0.9 - abs(edge) * 0.5 - (mid.b - 0.5) * 0.8 * (1.0 - u_snow * 0.4)) * step(0.6, wp.y) * smoothstep(0.0, 0.2, u_snow));
	col = mix(col, vec3(0.82, 0.86, 0.92) * (0.90 + 0.2 * mid.g), g_snow);
	float beach = 1.0 - smoothstep(1.2, 5.5, wp.y + edge * 3.0); vec3 sand = vec3(0.52, 0.44, 0.30) * (0.85 + 0.3 * fine.b); sand = mix(sand * 0.45, sand, smoothstep(-0.1, 1.1, wp.y + edge)); col = mix(col, sand, beach * (1.0 - g_rock * 0.6));
	vec2 sb = vec2(0.0); float ks = 1.0 - smoothstep(35.0, 150.0, dist), kr = (1.0 - smoothstep(250.0, 1500.0, dist)) * g_rock * (1.0 - g_snow);
	if (ks > 0.0) { float br = smoothstep(0.4, 0.6, mid.b), g2 = ks * (1.0 - g_rock) * (1.0 - g_snow) * (1.0 - beach); vec2 u1 = wp.xz / 2.0, u2 = wp.zx / 2.9 + 0.3; col *= mix(vec3(1.0), mix(raw4(texture(t_gr, u1)).rgb, raw4(texture(t_gr, u2)).rgb, br) * 5.0, g2); sb += mix(texture(t_gr_n, u1).xy * vec2(2.0, -2.0) - vec2(1.0, -1.0), texture(t_gr_n, u2).yx * vec2(-2.0, 2.0) - vec2(-1.0, 1.0), br) * g2 * 0.8; }
	if (kr > 0.01) { vec2 u1 = (abs(gn.y) > 0.72 ? wp.xz : ruv) / 11.0, u2 = u1.yx * 0.23 + 0.4; col *= mix(vec3(1.0), sqrt(raw4(texture(t_rk, u1)).rgb * 5.0 * raw4(texture(t_rk, u2)).rgb * 5.0), kr); sb += (texture(t_rk_n, u1).xy + texture(t_rk_n, u2).xy - 1.0) * vec2(1.0, -1.0) * kr * 1.2; }
	{ float g1 = mix(fine.r, fine.g, g_rock); col *= mix(1.0, 0.45 + 1.1 * g1, near_k * (1.0 - g_snow * 0.7) * (1.0 - max(ks, kr) * 0.7)); }
	col *= mix(1.0, 0.72 + 0.56 * mid.r, mid_k * (1.0 - g_snow) * 0.7);
	col *= mix(1.0, 0.62, u_wet * (1.0 - g_snow));
	vec3 n = gn; n.xz += (vec2(mid.r, mid.g) - 0.5) * 0.28 * mid_k * (0.4 + g_rock) + (vec2(fine.r, fine.g) - 0.5) * 0.55 * near_k * (1.0 - ks) + sb;
	n = normalize(n); NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	// the light and the air as the browser game works them out: sun (in light() below), soft sky light, then haze over the distance
	vec3 thr, add; air(wp - CAMERA_POSITION_WORLD, CAMERA_POSITION_WORLD.y, thr, add); shade = cloud_shade(wp);
	vec3 amb = soft_light(n) * sl.z + g_amb_up * 0.3183 * sl.z * (0.002 + 0.010 * pow(1.0 - clamp(dot(n, normalize(CAMERA_POSITION_WORLD - wp)), 0.0, 1.0), 4.0)) / max(col, vec3(0.02));
	ALBEDO = col * thr; EMISSION = col * thr * amb + add; ROUGHNESS = 1.0;
	WEB_LIT
}
void light() {
	if (LIGHT_IS_DIRECTIONAL) WEB_DIFFUSE(g_sun_e * (clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION * shade * 0.3183));
	else WEB_DIFFUSE(clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI);
}

shader_type spatial;
render_mode cull_back, fog_disabled, ambient_light_disabled, specular_disabled;
#include "res://shaders/web.gdshaderinc"
#include "air.gdshaderinc"
// The real Earth's ground (the shader in earth.js): the picture of each square, tamed where it is blown out, given a grain where it is
// stretched soft, water found by its colour and its flatness, snow and wet from the weather. The round Earth drops away with distance.
uniform sampler2D map : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 u_pic = vec3(1.0, 0.0, 0.0);
uniform sampler2D t_gr : source_color, filter_linear_mipmap_anisotropic, repeat_enable; uniform sampler2D t_gr_n : filter_linear_mipmap, repeat_enable;      // a scan of real grass
uniform sampler2D u_detail : repeat_enable;
uniform sampler2DArray t_wood : source_color, repeat_enable;      // layer 1 of land_far.webp
uniform sampler2D t_wave : repeat_enable;
uniform float u_wet = 0.0;
uniform float u_snow = 0.0;
uniform float gain = 1.0;
varying vec3 wp; varying float shade;
varying vec4 nw;
varying vec2 uve;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; vec2 d = w.xz - CAMERA_POSITION_WORLD.xz;
	VERTEX.y -= dot(d, d) / 12742000.0;
	wp = vec3(w.x, VERTEX.y, w.z); nw = vec4(COLOR.r * 2.0 - 1.0, COLOR.g, COLOR.b * 2.0 - 1.0, COLOR.a); uve = UV;
}
void fragment() {
	vec3 rel = wp - CAMERA_POSITION_WORLD; float dist = length(rel); vec3 gn = normalize(nw.xyz);
	vec2 pu = uve * u_pic.x + u_pic.yz, q = pu * 512.0; vec2 dx = dFdx(q), dy = dFdy(q);
	vec4 pic = raw4(texture(map, pu)); vec3 img = pic.rgb; img = img * 1.12 / (1.0 + img * 0.75);      // tame the blown-out sand and roofs
	float lum = dot(img, vec3(0.3, 0.59, 0.11)), soft = smoothstep(0.75, 0.18, sqrt(max(dot(dx, dx), dot(dy, dy))));      // soft: how far one dot of the picture is stretched
	float flat_k = smoothstep(0.9965, 0.9997, gn.y), bl = (img.b - img.r) / (img.r + img.b + 0.004);
	float water = clamp(nw.w + smoothstep(0.16, 0.42, bl) * smoothstep(0.105, 0.055, lum) * flat_k + smoothstep(0.97, 0.82, pic.a), 0.0, 1.0);
	vec3 big = texture(u_detail, wp.xz / 610.0).rgb, mid = vec3(0.5), fine = vec3(0.5);
	if (dist < 5000.0) mid = texture(u_detail, wp.xz / 47.0).rgb;
	if (dist < 260.0) fine = texture(u_detail, wp.xz / 3.7).rgb;
	float mid_k = 1.0 - smoothstep(700.0, 4200.0, dist), near_k = 1.0 - smoothstep(30.0, 240.0, dist), green = smoothstep(0.015, 0.16, (img.g - max(img.r, img.b) * 0.96) / (lum + 0.02)), dark = smoothstep(0.075, 0.03, lum) * green;
	vec3 col = img;
	if (soft > 0.01 && dist < 4200.0) {      // give the soft picture a grain: tree tops where it is dark green, tufts and furrows elsewhere
		float k = soft * mid_k * (1.0 - water); vec3 wd = raw4(texture(t_wood, vec3(wp.xz / 420.0, 1.0))).rgb; float wl = dot(wd, vec3(0.3, 0.6, 0.1)) / 0.055;
		col *= mix(1.0, clamp(wl, 0.35, 1.9), k * dark * 0.8); col *= mix(1.0, 0.55 + 0.9 * mix(mid.r, mid.g, 0.5), k * (1.0 - dark) * 0.75);
	}
	float ks = (1.0 - smoothstep(35.0, 150.0, dist)) * (1.0 - water) * (0.35 + 0.65 * smoothstep(0.0, 0.5, green)); vec2 sb = vec2(0.0); col *= mix(1.0, 0.62 + 0.76 * fine.r, near_k * (1.0 - water) * 0.8 * (1.0 - ks * 0.7));
	if (ks > 0.0) { float br = smoothstep(0.4, 0.6, mid.b); vec2 u1 = wp.xz / 2.0, u2 = wp.zx / 2.9 + 0.3; col *= mix(vec3(1.0), mix(raw4(texture(t_gr, u1)).rgb, raw4(texture(t_gr, u2)).rgb, br) * 5.0, ks); sb = mix(texture(t_gr_n, u1).xy * vec2(2.0, -2.0) - vec2(1.0, -1.0), texture(t_gr_n, u2).yx * vec2(-2.0, 2.0) - vec2(-1.0, 1.0), br) * ks * 0.8; }
	float edge = (mid.r - 0.5) * 0.5 + (big.g - 0.5) * 0.4;
	float sn = smoothstep(0.0, 0.9, u_snow * 1.25 - (1.0 - smoothstep(0.35, 0.8, gn.y)) * 0.9 - abs(edge) * 0.5 - (mid.b - 0.5) * 0.8 * (1.0 - u_snow * 0.4)) * smoothstep(0.0, 0.2, u_snow) * (1.0 - water);
	col = mix(col, vec3(0.80, 0.84, 0.90) * (0.9 + 0.2 * mid.g), sn); col *= mix(1.0, 0.66, u_wet * (1.0 - sn) * (1.0 - water));
	vec3 n = gn; n.xz *= 0.85; n.xz += (vec2(mid.r, mid.g) - 0.5) * 0.26 * mid_k * soft * (1.0 - water) + (vec2(fine.r, fine.g) - 0.5) * 0.5 * near_k * (1.0 - water) * (1.0 - ks) + sb;
	vec3 nn = normalize(n); NORMAL = normalize((VIEW_MATRIX * vec4(nn, 0.0)).xyz);
	// light and air as the browser game works them out (earth.js): sun in light() below, soft sky light, water that mirrors the sky, then the haze
	vec3 thr, add; air(rel, CAMERA_POSITION_WORLD.y, thr, add); shade = cloud_shade(wp); vec3 em = col * soft_light(nn) * (1.0 - water);
	if (water > 0.01) {      // water: sky in it, ripples and the sun's glitter
		vec3 v = -rel / dist; vec3 a = texture(t_wave, wp.xz / 61.0 + vec2(0.013, 0.008) * TIME).xyz, b = texture(t_wave, wp.zx / 23.0 + vec2(-0.03, 0.021) * TIME).xyz, c = texture(t_wave, wp.xz / 340.0 + vec2(0.004, -0.003) * TIME).xyz;
		float f1 = 1.0 - smoothstep(150.0, 2500.0, dist), f2 = 1.0 - smoothstep(40.0, 500.0, dist), f3 = 1.0 - smoothstep(1500.0, 16000.0, dist), calm = mix(0.34, 1.0, clamp(nw.w, 0.0, 1.0));
		vec2 s = ((a.xy - 0.5) * 0.30 * f1 + (b.xy - 0.5) * 0.22 * f2 + (c.xy - 0.5) * 0.18 * f3) * calm; vec3 wn = normalize(vec3(-s.x, 1.0, -s.y)); float nv = max(dot(wn, v), 0.02), fr = 0.02 + 0.98 * pow(1.0 - nv, 5.0); fr *= mix(0.72, 1.0, f1); vec3 r = reflect(-v, wn); r.y = abs(r.y) + 0.01;
		vec3 light = g_sun_e * shade * max(g_sun_dir.y, 0.0) / 3.14159 + sky_at(vec3(0.0, 1.0, 0.0)) * 0.9; vec3 body = min(img, vec3(0.16)) * 0.8 * light; vec3 h = normalize(g_sun_dir + v); float nh = max(dot(wn, h), 0.0), ro = mix(0.0016, 0.012, 1.0 - f1); float D = ro / (3.14159 * pow(nh * nh * (ro - 1.0) + 1.0, 2.0));
		em += (mix(body, sky_at(normalize(r)), fr) + g_sun_e * shade * min(D * 0.05 * (0.02 + 0.98 * pow(1.0 - max(dot(h, v), 0.0), 5.0)), 6.0) * step(0.0, g_sun_dir.y)) * water;
	}
	ALBEDO = col * thr * (1.0 - water); EMISSION = em * thr + add; ROUGHNESS = 1.0;
	WEB_LIT
}
void light() {
	if (LIGHT_IS_DIRECTIONAL) WEB_DIFFUSE(g_sun_e * (clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION * shade * 0.3183));
	else WEB_DIFFUSE(clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI);
}

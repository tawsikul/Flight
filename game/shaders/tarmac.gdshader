shader_type spatial;
render_mode cull_back, depth_draw_opaque, fog_disabled, ambient_light_disabled;
#include "res://shaders/web.gdshaderinc"
#include "air.gdshaderinc"
// Runways, taxiways and aprons: tar with stones in it, roller lanes, sealed cracks, oil drips, paint and tyre marks. After the browser game's tarmac().
uniform sampler2D u_detail : repeat_enable;
uniform sampler2D t_scan : source_color, filter_linear_mipmap_anisotropic, repeat_enable; uniform sampler2D t_scan_n : filter_linear_mipmap_anisotropic, repeat_enable;      // real asphalt or concrete, its bumps (xy) and roughness (z)
uniform sampler2D t_aer : source_color, filter_linear_mipmap_anisotropic, repeat_enable; uniform sampler2D t_aer_n : filter_linear_mipmap, repeat_enable;
uniform sampler2D u_map : filter_linear_mipmap_anisotropic, repeat_disable;        // red: paint, green: black tyre marks
uniform bool has_map = false;
uniform bool slabs = false;
uniform vec3 tint = vec3(0.100, 0.102, 0.106);
uniform float u_snow = 0.0;
uniform float u_wet = 0.0;
uniform float paint_k = 0.80;        // and the white paint on it
varying vec3 wp;
uniform float curve = 0.0;        // the round Earth drops away with distance (only over the real Earth)
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; vec2 cd = wp.xz - CAMERA_POSITION_WORLD.xz; VERTEX.y -= dot(cd, cd) * curve; wp.y = VERTEX.y; }
void fragment() {
	vec3 rel = wp - CAMERA_POSITION_WORLD; float dist = length(rel);
	vec3 f = texture(u_detail, wp.xz / 1.9).rgb, m = texture(u_detail, wp.xz / 23.0).rgb, l = texture(u_detail, wp.zx / 170.0).rgb;
	float k = 1.0 - smoothstep(12.0, 110.0, dist), k1 = 1.0 - smoothstep(2.0, 15.0, dist); vec3 c = tint * (0.80 + 0.40 * l.r) * (0.84 + 0.32 * m.g);
	// scans of the real thing: the grain of the asphalt (or concrete) from close by, and a thirty-metre piece of old apron with its cracks and tyre marks
	vec3 st = vec3(0.5); vec2 sn1 = vec2(0.0); float sro = 0.82; float ks = 1.0 - smoothstep(50.0, 190.0, dist), kf = 1.0 - smoothstep(500.0, 1900.0, dist); float sz = slabs ? 4.04 : 2.0;
	vec2 u1 = wp.xz / sz, u2 = mat2(vec2(0.819, 0.574), vec2(-0.574, 0.819)) * wp.xz / (sz * 1.37), u3 = wp.xz / 30.0;
	if (ks > 0.0) {
		float br = smoothstep(0.40, 0.60, m.r); vec3 a1 = raw4(texture(t_scan, u1)).rgb, a2 = raw4(texture(t_scan, u2)).rgb; vec4 n1 = texture(t_scan_n, u1), n2 = texture(t_scan_n, u2);
		c *= mix(vec3(1.0), mix(a1, a2, br) * 5.0, ks); vec2 e2 = n2.xy * 2.0 - 1.0; e2 = vec2(0.819 * e2.x + 0.574 * -e2.y, -0.574 * e2.x + 0.819 * -e2.y); sn1 = mix((n1.xy * 2.0 - 1.0) * vec2(1.0, -1.0), e2, br) * ks; sro = mix(sro, mix(n1.b, n2.b, br), ks);
	}
	if (kf > 0.0) { c *= mix(vec3(1.0), raw4(texture(t_aer, u3)).rgb * 5.0, kf * (slabs ? 0.55 : 0.80)); vec4 n3 = texture(t_aer_n, u3); sn1 += (n3.xy * 2.0 - 1.0) * vec2(1.0, -1.0) * 0.7 * kf * (1.0 - ks * 0.4); }
	float lane = texture(u_detail, vec2(wp.x / 9.3, wp.z / 900.0)).r; c *= mix(1.0, 0.90 + 0.20 * lane, 0.8 * (1.0 - smoothstep(150.0, 900.0, dist)));
	if (has_map) { vec2 pq = UV * vec2(2.4, 100.0), pi = floor(pq), pf = abs(fract(pq) - 0.5); float ph = fract(sin(dot(mod(pi, 331.0), vec2(12.9, 78.2))) * 43758.5); float patchy = step(0.93, ph) * step(max(pf.x / 0.34, pf.y / 0.27), 1.0); c *= mix(1.0, 0.74 + 0.3 * fract(ph * 57.0), patchy); }
	float cr = abs(texture(u_detail, wp.xz / 61.0).g - 0.5), near = 1.0 - smoothstep(22.0, 95.0, dist); float seal = (1.0 - smoothstep(0.0, 0.014, cr)) * smoothstep(0.46, 0.58, l.g); c *= mix(1.0, 0.60, seal * near);
	float oil = smoothstep(0.70, 0.78, texture(u_detail, wp.xz / 7.7 + 0.4).g) * smoothstep(0.5, 0.62, m.r); c *= mix(1.0, 0.60, oil * near * 0.7);
	if (slabs) { vec2 g = abs(fract(wp.xz / 7.5) - 0.5) * 7.5; float jn = smoothstep(3.70, 3.74, max(g.x, g.y)); c *= mix(1.0, 0.6, jn * (1.0 - smoothstep(80.0, 420.0, dist))); }
	float t_paint = 0.0;
	if (has_map) { vec3 t = texture(u_map, UV).rgb; c *= mix(1.0, 0.42, t.g * (0.6 + 0.5 * m.r)); t_paint = smoothstep(0.32, 0.62, t.r) * mix(1.0, smoothstep(0.12, 0.42, f.b * 0.6 + m.b * 0.5 + 0.1), 0.75); c = mix(c, vec3(0.74, 0.74, 0.71) * paint_k * (0.82 + 0.3 * m.r), t_paint); }
	c *= mix(1.0, 0.66, u_wet * (1.0 - t_paint * 0.6));
	// after rain: water only in the low spots, mirror-smooth; in snow: white patches that leave the worn tracks dark (scenery.js)
	float low_s = l.b * 0.5 + m.r * 0.35 + (1.0 - f.b) * 0.15; float t_pud = smoothstep(0.0, 0.16, u_wet * 0.52 - (1.0 - smoothstep(0.42, 0.70, low_s)));
	float g_sn = u_snow * smoothstep(0.34, 0.60, l.r * 0.5 + m.b * 0.38 + f.r * 0.12 + u_snow * 0.12 - (has_map ? 0.24 : 0.02)); c = mix(c, vec3(0.78, 0.82, 0.88) * (0.88 + 0.24 * f.g) , g_sn); t_pud *= 1.0 - g_sn;
	float ro = mix(sro, 0.62, t_paint * 0.6); ro = mix(ro, mix(0.58, 0.07, t_pud), max(u_wet, t_pud)); ro = mix(ro, 0.85, g_sn);
	ALBEDO = c; ROUGHNESS = ro; SPECULAR = mix(0.3, 0.5, t_pud);
	vec2 rn = vec2(0.0);
	if (u_wet > 0.6 && t_pud > 0.1 && dist < 45.0) {      // rings where the drops fall
		for (int i = 0; i < 2; i++) { vec2 q = wp.xz * (2.6 + float(i) * 1.9) + float(i) * 3.7, c0 = floor(q), e = fract(q) - 0.5; float h = fract(sin(dot(mod(c0, 499.0), vec2(12.9, 78.2))) * 43758.5), tt = fract(TIME * (1.1 + h * 0.5) + h); float d = length(e - (vec2(h, fract(h * 17.3)) - 0.5) * 0.4); rn += normalize(e + 1e-3) * sin((d - tt * 0.45) * 46.0) * smoothstep(0.09, 0.0, abs(d - tt * 0.45)) * (1.0 - tt); }
		rn *= 0.16 * (1.0 - dist / 45.0); }
	vec2 bn = sn1 * (1.0 - t_pud) * (1.0 - g_sn * 0.6) * (1.0 - t_paint * 0.4); NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(bn.x + (f.r - 0.5) * 0.12 * k * (1.0 - t_pud) + rn.x, 1.0, bn.y + (f.g - 0.5) * 0.12 * k * (1.0 - t_pud) + rn.y)), 0.0)).xyz);
	EMISSION = sky_light(ALBEDO, 0.0, ROUGHNESS, normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz), -rel / max(dist, 0.001));
	if (g_sun_dir.y > -0.02 && g_sun_dir.y < 0.36) {      // a low sun lies on the tar like on water: a long golden streak towards you
		vec3 vd = -rel / max(dist, 0.001), hv = normalize(vd + g_sun_dir); float a2 = mix(0.030, 0.004, max(u_wet, t_pud)), q = hv.y * hv.y * (a2 - 1.0) + 1.0, fr = 0.03 + 0.97 * pow(1.0 - clamp(dot(vd, hv), 0.0, 1.0), 4.0);
		EMISSION += min(g_sun_e * cloud_shade(wp) * (a2 / (3.1416 * q * q)) * fr * 0.50 * smoothstep(0.36, 0.14, g_sun_dir.y) * (0.75 + 0.5 * low_s) * (1.0 - g_sn), vec3(6.0)); }
	AIR_ONLY
	WEB_LIT
}
WEB_LIGHT

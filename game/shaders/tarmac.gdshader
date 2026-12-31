shader_type spatial;
render_mode cull_back, depth_draw_opaque, fog_disabled;
#include "air.gdshaderinc"
// Runways, taxiways and aprons: tar with stones in it, roller lanes, sealed cracks, oil drips, paint and tyre marks. After the browser game's tarmac().
uniform sampler2D u_detail : repeat_enable;
uniform sampler2D u_map : repeat_disable;        // red: paint, green: black tyre marks
uniform bool has_map = false;
uniform bool slabs = false;
uniform vec3 tint = vec3(0.100, 0.102, 0.106);
uniform float u_snow = 0.0;
uniform float u_wet = 0.0;
uniform float paint_k = 1.0;        // and the white paint on it
uniform float mk = 1.0;        // the renderer's own correction: the same ground comes out differently bright in each
uniform float gain = 3.0;        // flat ground looks up at the whole sky: it gets more of its light than a wall does
varying vec3 wp;
uniform float curve = 0.0;        // the round Earth drops away with distance (only over the real Earth)
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; vec2 cd = wp.xz - CAMERA_POSITION_WORLD.xz; VERTEX.y -= dot(cd, cd) * curve; wp.y = VERTEX.y; }
void fragment() {
	vec3 rel = wp - CAMERA_POSITION_WORLD; float dist = length(rel);
	vec3 f = texture(u_detail, wp.xz / 1.9).rgb, m = texture(u_detail, wp.xz / 23.0).rgb, l = texture(u_detail, wp.zx / 170.0).rgb;
	float k = 1.0 - smoothstep(12.0, 110.0, dist), k1 = 1.0 - smoothstep(2.0, 15.0, dist); vec3 c = tint * (0.80 + 0.40 * l.r) * (0.84 + 0.32 * m.g);
	vec3 st = vec3(0.5);
	if (k1 > 0.0) {	// the stones in the tar: light and dark chips, each its own shade
		vec2 q = wp.xz * 82.0, i = floor(q), fr = fract(q); float d1 = 9.0; vec2 w = vec2(0.0);
		for (int y = -1; y < 2; y++) for (int x = -1; x < 2; x++) { vec2 o = vec2(float(x), float(y)), h = fract(sin(vec2(dot(mod(i + o, 997.0), vec2(12.71, 31.17)), dot(mod(i + o, 997.0), vec2(26.95, 18.33)))) * 43758.5); float d = length(o + h * 0.8 + 0.1 - fr); if (d < d1) { d1 = d; w = h; } }
		float chip = smoothstep(0.62, 0.30, d1); st = vec3(mix(0.55, 1.75, w.x * w.x), w.y, chip); c *= mix(1.0, mix(0.55, st.x, chip), k1 * 0.62);
	}
	c *= mix(1.0, 0.70 + 0.60 * f.b, k * (1.0 - k1 * 0.55));
	float lane = texture(u_detail, vec2(wp.x / 9.3, wp.z / 900.0)).r; c *= mix(1.0, 0.90 + 0.20 * lane, 0.8 * (1.0 - smoothstep(150.0, 900.0, dist)));
	if (has_map) { vec2 pq = UV * vec2(2.4, 100.0), pi = floor(pq), pf = abs(fract(pq) - 0.5); float ph = fract(sin(dot(mod(pi, 331.0), vec2(12.9, 78.2))) * 43758.5); float patchy = step(0.93, ph) * step(max(pf.x / 0.34, pf.y / 0.27), 1.0); c *= mix(1.0, 0.74 + 0.3 * fract(ph * 57.0), patchy); }
	float cr = abs(texture(u_detail, wp.xz / 61.0).g - 0.5), near = 1.0 - smoothstep(22.0, 95.0, dist); float seal = (1.0 - smoothstep(0.0, 0.014, cr)) * smoothstep(0.46, 0.58, l.g); c *= mix(1.0, 0.45, seal * near);
	float hair = abs(texture(u_detail, wp.zx / 13.7).r - 0.5); c *= mix(1.0, 0.62, (1.0 - smoothstep(0.0, 0.010, hair)) * smoothstep(0.52, 0.64, m.b) * (1.0 - smoothstep(6.0, 26.0, dist)));
	float oil = smoothstep(0.70, 0.78, texture(u_detail, wp.xz / 7.7 + 0.4).g) * smoothstep(0.5, 0.62, m.r); c *= mix(1.0, 0.60, oil * near * 0.7);
	if (slabs) { vec2 g = abs(fract(wp.xz / 7.5) - 0.5) * 7.5; float jn = smoothstep(3.70, 3.74, max(g.x, g.y)); c *= mix(1.0, 0.6, jn * (1.0 - smoothstep(80.0, 420.0, dist))); }
	float t_paint = 0.0;
	if (has_map) { vec3 t = texture(u_map, UV).rgb; c *= mix(1.0, 0.42, t.g * (0.6 + 0.5 * m.r)); t_paint = smoothstep(0.32, 0.62, t.r) * mix(1.0, smoothstep(0.12, 0.42, f.b * 0.6 + m.b * 0.5 + 0.1), 0.75); c = mix(c, vec3(0.74, 0.74, 0.71) * paint_k * (0.82 + 0.3 * m.r), t_paint); }
	c *= mix(1.0, 0.66, u_wet * (1.0 - t_paint * 0.6));
	// after rain: water only in the low spots, mirror-smooth; in snow: white patches that leave the worn tracks dark (scenery.js)
	float low_s = l.b * 0.5 + m.r * 0.35 + (1.0 - f.b) * 0.15; float t_pud = smoothstep(0.0, 0.16, u_wet * 0.52 - (1.0 - smoothstep(0.42, 0.70, low_s)));
	float g_sn = u_snow * smoothstep(0.34, 0.60, l.r * 0.5 + m.b * 0.38 + f.r * 0.12 + u_snow * 0.12 - (has_map ? 0.24 : 0.02)); c = mix(c, vec3(0.78, 0.82, 0.88) * (0.88 + 0.24 * f.g) / max(gain * mk, 0.01), g_sn); t_pud *= 1.0 - g_sn;
	float ro = mix(0.92 - 0.12 * f.b, 0.62, t_paint * 0.6); ro = mix(ro, mix(0.58, 0.07, t_pud), max(u_wet, t_pud)); ro = mix(ro, 0.85, g_sn);
	ALBEDO = c * gain * mk; ROUGHNESS = ro; SPECULAR = mix(0.3, 0.5, t_pud);
	vec2 rn = vec2(0.0);
	if (u_wet > 0.6 && t_pud > 0.1 && dist < 45.0) {      // rings where the drops fall
		for (int i = 0; i < 2; i++) { vec2 q = wp.xz * (2.6 + float(i) * 1.9) + float(i) * 3.7, c0 = floor(q), e = fract(q) - 0.5; float h = fract(sin(dot(mod(c0, 499.0), vec2(12.9, 78.2))) * 43758.5), tt = fract(TIME * (1.1 + h * 0.5) + h); float d = length(e - (vec2(h, fract(h * 17.3)) - 0.5) * 0.4); rn += normalize(e + 1e-3) * sin((d - tt * 0.45) * 46.0) * smoothstep(0.09, 0.0, abs(d - tt * 0.45)) * (1.0 - tt); }
		rn *= 0.16 * (1.0 - dist / 45.0); }
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3((f.r - 0.5) * 0.5 * k * (1.0 - t_pud) + (st.y - 0.5) * 0.35 * k1 * (1.0 - t_pud) + rn.x, 1.0, (f.g - 0.5) * 0.5 * k * (1.0 - t_pud) + (st.x - 1.0) * 0.18 * k1 * (1.0 - t_pud) + rn.y)), 0.0)).xyz);
	AIR_ONLY
}

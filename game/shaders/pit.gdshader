shader_type spatial;
render_mode cull_disabled, fog_disabled, ambient_light_disabled;
#include "res://shaders/web.gdshaderinc"
#include "air.gdshaderinc"
// The inside of the cockpit. It is stored around the pilot's eyes and never leaves that small space: g_pit says how the eyes look at it, so nothing trembles
// however far from the middle of the world the plane is. The sun and its shadows come from the real place.
global uniform mat4 g_pit; global uniform float g_pit_z;           // cockpit -> eyes
uniform sampler2D u_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_hide : source_color, filter_linear_mipmap_anisotropic, repeat_enable; uniform sampler2D t_hide_n : filter_linear_mipmap, repeat_enable;      // a scan of real leather
uniform bool has_map = false; uniform bool letters = false; uniform bool glow = false; uniform bool one_side = false;      // one_side: clothes, seen only from outside
uniform vec4 u_col = vec4(1.0); uniform float u_rough = 0.6; uniform float u_metal = 0.0;
uniform bool has_sw = false; uniform sampler2D t_sw : filter_nearest;      // where every small switch is now: four columns a row
uniform float u_cut = 0.0;
uniform float u_fill = 1.1;          // light from all sides, so the shade is never black
uniform vec3 u_ink = vec3(0.0);      // lamps behind the lettering
uniform vec3 u_dome = vec3(0.0); uniform vec3 u_dome_at = vec3(0.0); uniform vec3 u_flood = vec3(0.0); uniform vec3 u_flood_a = vec3(0.0); uniform vec3 u_flood_b = vec3(0.0);
varying vec3 k_o; varying vec3 k_n; varying float k_s; varying vec3 w_n;
vec2 k22(vec2 p) { p = mod(p, 1021.0); return fract(sin(vec2(dot(p, vec2(12.71, 31.17)), dot(p, vec2(26.95, 18.33)))) * 43758.5); }
float kn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(k22(i).x, k22(i + vec2(1.0, 0.0)).x, f.x), mix(k22(i + vec2(0.0, 1.0)).x, k22(i + 1.0).x, f.x), f.y); }
vec2 kgr(vec2 p) { float e = 0.35, c = kn(p); return vec2(kn(p + vec2(e, 0.0)) - c, kn(p + vec2(0.0, e)) - c) / e; }
void vertex() {
	k_s = UV2.x;
	if (has_sw) { int r = int(UV2.x + 0.5); mat4 m = mat4(texelFetch(t_sw, ivec2(0, r), 0), texelFetch(t_sw, ivec2(1, r), 0), texelFetch(t_sw, ivec2(2, r), 0), texelFetch(t_sw, ivec2(3, r), 0)); VERTEX = (m * vec4(VERTEX, 1.0)).xyz; NORMAL = mat3(m) * NORMAL; k_s = 0.0; }
	k_o = VERTEX; k_n = NORMAL; w_n = mat3(MODEL_MATRIX) * NORMAL;
	if (letters) VERTEX += NORMAL * 0.0004;
	MODELVIEW_MATRIX = g_pit * MODEL_MATRIX; MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)); POSITION.z = mix(POSITION.z, (POSITION.z + POSITION.w) * 0.5, g_pit_z);      // always in front of the world, the plane's own outside included
}
vec3 lamp(vec3 at, vec3 c, float reach, vec3 p, vec3 n) { vec3 d = at - p; float r2 = dot(d, d), r = sqrt(r2); float f = clamp(1.0 - pow(r / reach, 4.0), 0.0, 1.0); return c * f * f / max(r2, 0.01) * max(dot(n, d / max(r, 0.001)), 0.0); }
void fragment() {
	if (one_side && !FRONT_FACING) discard;
	vec3 c = u_col.rgb * COLOR.rgb; float al = u_col.a; float ro = u_rough; vec3 ink = vec3(0.0);
	if (has_map) {
		vec4 t = raw4(texture(u_map, UV)); if (u_cut > 0.0 && t.a < u_cut) discard;
		if (letters) { al = smoothstep(0.06, 0.62, raw4(texture(u_map, UV, -0.7)).a); if (al < 0.015) discard; ink = t.rgb; }
		else if (u_ink.r > 0.0001) {      // lettering is what is finer and brighter than what lies round it: only that glows
			vec3 e0 = t.rgb, e1 = raw4(texture(u_map, UV, 3.5)).rgb, e2 = raw4(texture(u_map, UV, 5.0)).rgb; vec3 w = vec3(0.3, 0.6, 0.1); float l0 = dot(e0, w), l1 = dot(e1, w), l2 = dot(e2, w), k = smoothstep(0.035, 0.20, l0 - l1 * 1.15) * (1.0 - smoothstep(0.16, 0.34, l2));
			float hue = max(e0.r, max(e0.g, e0.b)) - min(e0.r, min(e0.g, e0.b)); ink = mix(vec3(1.0), e0 / max(l0, 0.02), smoothstep(0.15, 0.4, hue) * 0.8) * min(1.0, l0 * 1.6) * k + e1 * (1.0 - smoothstep(0.05, 0.22, l2)) * 0.10;
		}
		c *= t.rgb;
	}
	if (glow) ink = c;
	// close up nothing is flat: leather has pores, cloth has threads, sheepskin has wool, plastic a moulded grain
	vec3 an = abs(k_n); vec2 q = an.y > 0.6 ? k_o.xz : (an.x > an.z ? k_o.zy : k_o.xy); float px = max(fwidth(q.x), fwidth(q.y)); vec2 kg = vec2(0.0); float kd = 1.0, kr = 0.0; float s = floor(k_s + 0.5);
	if (s == 1.0) {
		vec2 u = q / 0.30; float h = dot(raw4(texture(t_hide, u)).rgb, vec3(0.333)) * 5.0; vec3 n3 = texture(t_hide_n, u).xyz; kd *= mix(1.0, h, 0.8); kg += (n3.xy * 2.0 - 1.0) * -1.1; kr += (n3.z - 0.5) * 0.5 - 0.05;
	} else if (s == 2.0) {
		float k = 1.0 - smoothstep(0.0003, 0.0011, px);
		if (k > 0.0) { vec2 p = q * 820.0, i = floor(p), f = fract(p) - 0.5; float up = mod(i.x + i.y, 2.0); vec2 t = up > 0.5 ? vec2(f.x * 2.2, f.y * 0.8) : vec2(f.x * 0.8, f.y * 2.2); kg += t * 0.62 * k; float e = smoothstep(0.30, 0.5, up > 0.5 ? abs(f.x) : abs(f.y)); kd *= (1.0 - e * 0.42 * k) * (0.94 + 0.12 * k22(i).x); }
		kg += kgr(q * 60.0) * 0.06; kr += 0.22;
	} else if (s == 3.0) { vec2 p = q + kgr(q * 160.0) * 0.0016; kg += (kgr(p * 420.0) * 0.5 + kgr(p * 150.0) * 0.38 + kgr(p * 45.0) * 0.16) * (1.0 - smoothstep(0.0008, 0.004, px) * 0.7); kd *= 0.74 + 0.46 * (kn(p * 300.0) * 0.5 + kn(p * 110.0) * 0.5); kr += 0.30; }
	else if (s == 4.0) {      // crinkled instrument paint: the grain of a scan, and the sheen of edges rubbed by gloves
		vec2 u = q / 0.16; float far1 = 1.0 - smoothstep(0.0006, 0.0030, px); float h = dot(raw4(texture(t_hide, u)).rgb, vec3(0.333)) * 2.1; vec3 n3 = texture(t_hide_n, u).xyz; vec3 n4 = texture(t_hide_n, q / 0.035 + 0.37).xyz;
		kd *= mix(1.0, h, 0.34) * (0.92 + 0.16 * kn(q * 7.0)); kg += (n3.xy * 2.0 - 1.0) * -0.30 * far1 + (n4.xy * 2.0 - 1.0) * -0.35 * far1; kr += 0.04 - 0.16 * smoothstep(0.62, 0.9, kn(q * 11.0 + 5.0));
	}
	else if (px < 0.0012) { float k = 1.0 - smoothstep(0.0003, 0.0012, px); kg += kgr(q * 620.0) * 0.055 * k; float sc = 1.0 - smoothstep(0.0, 0.012, abs(kn(vec2(q.x * 26.0 + q.y * 9.0, q.y * 310.0 - q.x * 70.0)) - 0.5)); kr += (kn(q * 34.0) - 0.5) * 0.14 - sc * 0.08 * k; }
	c *= kd; ro = clamp(ro + kr, 0.08, 1.0);
	vec3 d3 = an.y > 0.6 ? vec3(kg.x, 0.0, kg.y) : (an.x > an.z ? vec3(0.0, kg.y, kg.x) : vec3(kg.x, kg.y, 0.0)); vec3 vn = normalize(NORMAL - (g_pit * MODEL_MATRIX * vec4(d3, 0.0)).xyz); NORMAL = vn;
	ALBEDO = c; ROUGHNESS = ro; METALLIC = u_metal; SPECULAR = 0.5;
	vec3 nw = normalize((INV_VIEW_MATRIX * vec4(vn, 0.0)).xyz), v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz); vec3 e = sky_light(c, u_metal, ro, nw, v);
	vec3 pn = normalize(transpose(mat3(g_pit)) * vn), pp = k_o;      // in the cockpit's own axes, for its lamps
	e += c * 0.3183 * (u_fill * mix(vec3(0.267, 0.254, 0.231), vec3(0.624, 0.723, 0.871), pn.y * 0.5 + 0.5) + lamp(u_dome_at, u_dome, 6.0, pp, pn) + lamp(u_flood_a, u_flood, 2.6, pp, pn) + lamp(u_flood_b, u_flood, 2.6, pp, pn));
	EMISSION = e + ink * u_ink;
	WEB_LIT
}
WEB_LIGHT

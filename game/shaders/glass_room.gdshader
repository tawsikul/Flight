shader_type spatial;
render_mode cull_disabled, fog_disabled;
#include "res://shaders/web.gdshaderinc"
#include "air.gdshaderinc"
// The glass of a terminal (arch.js: GLASS). Behind it there are rooms, worked out for every spot of the pane: floor, ceiling lights, shops, seats, columns, people.
// They are not built; the look of each is found by following the line of sight into the building. y: from the floor of the hall.
uniform float curve = 0.0; uniform float u_lit = 1.0;
uniform mat4 u_to = mat4(1.0);      // from this mesh's own places to the terminal's (the island's terminal is stored in world places)
varying vec3 g_p; varying vec3 g_v; varying vec3 g_n;
float gh(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
vec3 room_see(vec3 p, vec3 d, float px) {
	bool up = p.y > -0.2; float y0 = up ? 0.0 : -4.4, y1 = up ? 7.1 : -0.5; vec3 lit = vec3(1.0, 0.95, 0.87) * (u_lit * 0.62 + 0.02); vec3 dayl = g_amb_up; float on = 1.0; vec2 cell = vec2(0.0);
	float zf; if (up) zf = p.z > -32.4 ? (d.z < 0.0 ? -22.5 : 0.0) : (d.z > 0.0 ? -32.5 : -999.0); else zf = p.z + sign(d.z) * 6.5;
	float ty = d.y > 0.0 ? (y1 - p.y) / max(d.y, 1e-4) : (y0 - p.y) / min(d.y, -1e-4), tz = abs(d.z) < 1e-4 ? 1e4 : (zf - p.z) / d.z, tx = 1e4;
	if (!up) { cell = vec2(floor((p.x + 7000.0) / 7.0), step(-5.0, p.z)); float xs = cell.x * 7.0 - 7000.0; tx = d.x > 0.0 ? (xs + 6.9 - p.x) / max(d.x, 1e-4) : (xs + 0.1 - p.x) / min(d.x, -1e-4); on = mix(0.10, 1.0, step(0.38, gh(cell + 3.1))); }
	float t = max(0.0, min(ty, min(tz, tx))); vec3 q = p + d * t, c; float w = px * t * 0.6;
	if (t == ty) {
		if (d.y > 0.0) { float s = abs(fract((q.z + 5.0) / 7.5 + 0.5) - 0.5) * 7.5, k = 0.12 / (0.12 + w); c = vec3(0.50) + vec3(3.2) * smoothstep(0.12 + w, 0.12 - w * 0.5, s) * k * (up ? 1.0 : 0.0); if (!up) { vec2 e = abs(fract(q.xz / 2.4) - 0.5) * 2.4; c += vec3(2.6) * step(max(e.x, e.y * 0.5), 0.30); } }
		else { vec2 e = abs(fract(q.xz / 1.2) - 0.5); c = vec3(0.40, 0.40, 0.385) * (1.0 - 0.35 * smoothstep(0.485, 0.5, max(e.x, e.y)) * (1.0 - smoothstep(0.02, 0.3, w))); float s = abs(fract((q.z + 5.0) / 7.5 + 0.5) - 0.5) * 7.5; c += vec3(0.30) * exp(-s * s * 1.3); }
	} else if (t == tz && up && zf == -22.5) {
		float b = (q.x + 9333.333) / 9.33333, id = floor(b), f = (b - id - 0.5) * 9.333; float r = gh(vec2(id, 7.0)); vec3 bg = 0.5 + 0.5 * cos(6.283 * (r + vec3(0.0, 0.33, 0.62))); bg = mix(vec3(0.5), bg, 0.62) * 0.42; c = vec3(0.62, 0.60, 0.56);
		if (q.y > 3.3 && q.y < 4.12 && abs(f) < 2.8) c = bg * 1.5 + step(0.45, gh(floor(vec2(f * 4.0, q.y * 5.0)))) * 0.5 * (1.0 - smoothstep(0.1, 0.4, w)) * step(abs(f), 2.1) * step(abs(q.y - 3.7), 0.2);
		else if (q.y < 3.1 && abs(f) < 4.45) { float sf = gh(floor(vec2(q.x * 2.6, q.y * 2.1))); c = mix(vec3(0.95, 0.80, 0.60), vec3(0.45, 0.42, 0.40) + 0.5 * bg, sf * 0.7) * (0.55 + 0.5 * sf) * 1.15; if (abs(f) < 0.06 || q.y < 0.12) c *= 0.3; }
	} else if (up) c = t == tz ? (zf == 0.0 ? dayl / max(lit, vec3(1e-3)) * 0.5 : vec3(0.52, 0.51, 0.48) * (q.y < 2.6 && abs(fract(q.x / 14.0) - 0.5) < 0.09 ? 0.5 : 1.0)) : vec3(0.5);
	else { float r = gh(cell + 9.0); c = mix(vec3(0.55, 0.52, 0.46), vec3(0.42, 0.47, 0.50), r) * (q.y < -3.3 && fract(q.x * 0.7 + r) < 0.6 ? 0.45 : 1.0); }
	c *= lit * on; float dep = abs(q.z - p.z); c += vec3(0.42) * dayl * 0.20 * exp(-dep / 8.0);
	if (up) for (int i = 0; i < 4; i++) {
		float zz = i == 0 ? -7.0 : i == 1 ? -10.6 : i == 2 ? -13.6 : -18.5; if (p.z <= -32.4) zz -= 32.5;
		float tt = (zz - p.z) / d.z; if (tt < 0.0 || tt >= t) continue;
		vec3 s = p + d * tt; float ww = px * tt * 0.6, k = 0.0; vec3 o = vec3(0.05, 0.055, 0.07);
		if (i == 0) { float a = fract(s.x / 3.6); k = step(s.y, 0.95) * step(a, 0.68); if (s.y < 0.36) k *= step(abs(a - 0.34), 0.03) + step(abs(a - 0.10), 0.03); }
		else if (i == 2) { float a = (fract(s.x / 14.0) - 0.5) * 14.0; k = smoothstep(0.46 + ww, 0.46 - ww, abs(a)); o = vec3(0.62, 0.61, 0.58) * (1.0 - 0.5 * abs(a) / 0.46); }
		else {
			float cx = floor(s.x / 1.9), r = gh(vec2(cx, float(i)));
			if (r > 0.52) {
				float a = s.x - (cx + 0.5) * 1.9 - (gh(vec2(cx, 3.0)) - 0.5) * 0.9, hh = 1.60 + 0.18 * gh(vec2(cx, 5.0)); float hd = length(vec2(a, (s.y - hh + 0.12) * 0.85)), bd = max(abs(a) - 0.21 + 0.05 * step(s.y, 0.85), max(s.y - hh + 0.27, -s.y));
				k = max(smoothstep(0.115 + ww, 0.10 - ww, hd), smoothstep(ww + 0.01, -ww - 0.01, bd)); o = (0.5 + 0.5 * cos(6.283 * (gh(vec2(cx, 8.0)) + vec3(0.0, 0.3, 0.6)))) * 0.30 + 0.03; if (s.y < 0.85) o = vec3(0.05, 0.055, 0.075); if (s.y > hh - 0.24) o = vec3(0.24, 0.16, 0.11);
			}
		}
		k *= 1.0 - smoothstep(0.25, 0.9, ww); c = mix(c, o * (lit * 0.9 + dayl * 0.12 * exp(-abs(s.z - p.z) / 9.0)), k);
	}
	return c;
}
void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; g_p = (u_to * vec4(VERTEX, 1.0)).xyz; g_n = mat3(u_to) * NORMAL; g_v = mat3(u_to) * (inverse(mat3(MODEL_MATRIX)) * (wp - CAMERA_POSITION_WORLD));
	vec2 d = wp.xz - CAMERA_POSITION_WORLD.xz; VERTEX.y -= curve * dot(d, d) / 12742000.0;
}
void fragment() {
	vec3 n = normalize(g_n); float gq = length(g_v); vec3 gd = g_v / max(gq, 0.001); bool side = abs(n.x) > 0.5; vec2 gc = floor(vec2((side ? g_p.z : g_p.x) / 2.0, g_p.y / 2.55));
	ALBEDO = vec3(0.0232, 0.0331, 0.0369); ROUGHNESS = 0.05; METALLIC = 0.22;
	// every pane hangs a little different, so the sky in them is broken up
	vec2 w = (vec2(gh(gc), gh(gc + 5.7)) - 0.5) * 0.014 + 0.006 * vec2(sin(g_p.x * 1.1 + gc.x * 2.0 + g_p.z), sin(g_p.y * 1.7 + gc.y * 3.0)); float far = 1.0 - smoothstep(120.0, 900.0, gq);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(side ? vec3(0.0, w.y, w.x) : vec3(w.x, w.y, 0.0), 0.0)).xyz * far);
	float px = length(fwidth(g_p)), fr = 1.0 - abs(dot(gd, n)); EMISSION = room_see(g_p, gd, px / max(gq, 1.0)) * vec3(0.70, 0.78, 0.77) * (1.0 - 0.75 * pow(fr, 4.0));
	AIR_ONLY
	WEB_LIT
}
WEB_LIGHT

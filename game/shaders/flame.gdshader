shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_front, shadows_disabled, fog_disabled;
#include "res://shaders/web.gdshaderinc"
// Afterburner (flameMat in fx.js): light marched through a tube of fire, with bright knots where the shock waves cross.
// Inside the tube: x, y across (1 = tube wall), z along (0 = nozzle, 1 = end).
uniform float on = 0.0;
uniform float t = 0.0;
uniform float bright = 1.0;
uniform float len = 12.0;
varying vec3 p;
varying vec3 eye;
float n3(vec3 x) { vec3 i = floor(x); vec3 f = fract(x); f = f * f * (3.0 - 2.0 * f); vec4 a = vec4(0.0, 57.0, 113.0, 170.0) + dot(i, vec3(1.0, 57.0, 113.0)); vec4 l = mix(fract(sin(a) * 43758.5), fract(sin(a + 1.0) * 43758.5), f.x); vec2 m = mix(l.xz, l.yw, f.y); return mix(m.x, m.y, f.z); }
void vertex() { p = VERTEX; eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz; }
void fragment() {
	vec3 d = p - eye; vec3 o = eye; float A = dot(d.xy, d.xy); float B = dot(o.xy, d.xy); float C = dot(o.xy, o.xy) - 1.0; float q = max(B * B - A * C, 0.0);
	float t0 = (-B - sqrt(q)) / max(A, 1e-6); float t1 = (-B + sqrt(q)) / max(A, 1e-6);
	float za = (0.0 - o.z) / d.z; float zb = (1.0 - o.z) / d.z; t0 = max(max(t0, min(za, zb)), 0.0); t1 = min(t1, max(za, zb));
	if (t1 <= t0) discard;
	vec3 s = vec3(0.0); float st = (t1 - t0) / 20.0; float dl = length(d * vec3(1.0, 1.0, len)) * st; float jit = fract(52.98 * fract(dot(FRAGCOORD.xy, vec2(0.0671, 0.00584))));
	// z in nozzle radii: a supersonic jet, straight and tight, that squeezes and swells in even steps
	for (int i = 0; i < 20; i++) {
		vec3 x = o + d * (t0 + (float(i) + jit) * st); float u = x.z; float z = u * len; float r = length(x.xy); float cell = z / 2.45; float c = fract(cell); float die = exp(-z * 0.075);
		float wall = mix(0.80, 0.36, pow(max(u, 0.0), 0.8)) * (1.0 - 0.10 * sin(c * 3.1416) * die); float streak = n3(vec3(x.xy * 7.0, z * 0.35 - t * 46.0));
		float body = smoothstep(wall, wall * 0.55, r) * (1.0 - smoothstep(0.62, 1.0, u)) * (0.72 + 0.5 * streak);
		// the diamonds: two cones back to back in every cell, hard edged and white-gold, each one a little paler than the last; violet fire round them, orange wisps behind
		float cone = abs(2.0 * c - 1.0); float fat = 0.56 * exp(-z * 0.028); float dia = smoothstep(0.0, 0.09, (1.0 - cone) * fat - r) * step(0.35, z);
		float core = smoothstep(0.0, 0.40, (1.0 - cone) * fat * 0.8 - r) * step(0.35, z); float tail = smoothstep(5.0, 17.0, z + 3.0 * (streak - 0.5));
		vec3 cool = mix(mix(vec3(0.36, 0.20, 1.0), vec3(0.95, 0.26, 0.62), smoothstep(1.5, 6.5, z)), vec3(1.0, 0.42, 0.12), tail);
		float edge = smoothstep(wall * 0.30, wall * 0.85, r);      // the fire is brightest in its skin
		s += (cool * body * (0.34 + 0.50 * edge) * (1.0 - 0.35 * tail * (1.0 - streak)) + mix(vec3(1.0, 0.70, 0.42), vec3(1.0, 0.48, 0.16), tail) * (dia * 1.6 + core * 2.6) * die * (1.0 - 0.75 * tail) + vec3(1.0, 0.50, 0.18) * exp(-z * 1.5) * smoothstep(0.80, 0.55, r) * 1.5) * dl * 0.62;
	}
	ALBEDO = s * on * bright * (0.96 + 0.04 * sin(t * 190.0)); ALPHA = 1.0;
	ALBEDO = web3(ALBEDO);
}

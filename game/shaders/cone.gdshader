shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
#include "res://shaders/web.gdshaderinc"
// The shock cloud near the speed of sound (coneMat in fx.js). Damp air is stretched thin as it speeds up round the plane, cools, and
// turns to mist. It thickens towards the back and ends in a clean edge, where the shock wave squeezes the air warm again. Light is
// marched through it. It is drawn in two halves, behind the middle of the plane and in front of it, so the plane really sits inside.
uniform bool back = true;
uniform float a = 0.0;
uniform float t = 0.0;
uniform float tight = 1.0;
uniform vec3 lit = vec3(1.0);
uniform vec3 amb = vec3(0.2);
uniform vec3 sun_w = vec3(0.0, 1.0, 0.0);
varying vec3 p;
varying vec3 eye;
varying vec3 sun;
float n3(vec3 x) { vec3 i = floor(x); vec3 f = fract(x); f = f * f * (3.0 - 2.0 * f); vec4 q = vec4(0.0, 57.0, 113.0, 170.0) + dot(i, vec3(1.0, 57.0, 113.0)); vec4 l = mix(fract(sin(q) * 43758.5), fract(sin(q + 1.0) * 43758.5), f.x); vec2 m = mix(l.xz, l.yw, f.y); return mix(m.x, m.y, f.z); }
void vertex() { p = VERTEX; mat4 inv = inverse(MODEL_MATRIX); eye = (inv * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz; sun = normalize(mat3(inv) * sun_w); }
void fragment() {
	if (back == FRONT_FACING) discard;      // the back half is drawn on the inside faces, the front half on the outside ones
	vec3 d = p - eye; vec3 o = eye; float A = max(dot(d.xy, d.xy), 1e-6); float B = dot(o.xy, d.xy); float C = dot(o.xy, o.xy) - 1.0; float q = B * B - A * C;
	if (q <= 0.0) discard;
	q = sqrt(q); float t0 = (-B - q) / A; float t1 = (-B + q) / A; float za = (0.0 - o.z) / d.z; float zb = (1.0 - o.z) / d.z; t0 = max(max(t0, min(za, zb)), 0.0); t1 = min(t1, max(za, zb));
	if (t1 <= t0) discard;
	float tm = clamp(-B / A, t0, t1);
	if (back) t0 = tm; else t1 = tm;
	if (t1 - t0 < 1e-4) discard;
	float st = (t1 - t0) / 16.0; float jit = fract(52.98 * fract(dot(FRAGCOORD.xy, vec2(0.0671, 0.00584)))); float dl = length(d * vec3(1.0, 1.0, 1.35)) * st; float T = 1.0; vec3 L = vec3(0.0);
	for (int i = 0; i < 16; i++) {
		vec3 x = o + d * (t0 + (float(i) + jit) * st); float z = x.z; float r = length(x.xy); vec2 n = x.xy / max(r, 0.001); float w = n3(vec3(n * 3.2, z * 1.6 - t * 2.4)); float w2 = n3(vec3(n * 9.0, z * 3.0 - t * 6.0));
		float end = 0.985 - 0.035 * w * tight; float R = 0.14 + 0.86 * pow(clamp(z / end, 0.0, 1.0), 0.60) * (0.94 + 0.08 * w);
		float s = smoothstep(R, R * 0.80, r) * mix(0.22, 1.0, smoothstep(R * 0.18, R * 0.86, r)) * smoothstep(0.02, 0.42, z) * mix(0.22, 1.0, smoothstep(0.45, 0.97, z)) * smoothstep(end, end - 0.018, z) * (0.55 + 0.55 * w + 0.35 * (w2 - 0.5));
		float k = s * dl * a * 3.3; if (k <= 0.0) continue;
		float e = exp(-k); vec3 c = lit * (0.82 + 0.40 * dot(n, sun.xy) * smoothstep(0.2, 0.9, r)) + amb; L += c * (1.0 - e) * T; T *= e;
	}
	float al = 1.0 - T; if (al < 0.004) discard;
	ALBEDO = L / al; ALPHA = al * 0.94;
	ALBEDO = web3(ALBEDO);
}

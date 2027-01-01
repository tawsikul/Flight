shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://shaders/web.gdshaderinc"
#include "air.gdshaderinc"
// Every lamp of the airports in one draw (lampSkin in scenery.js, the same sums): from far away a dot, at least 2.6 dots of the screen
// wide; from close by the lens itself is the bright part, with a faint shine round it.
// Each lamp carries: its colour and strength, the slope under which it turns red (the four lamps beside the runway that show
// whether you come in too low), and which way it shines.
uniform float curve = 0.0;       // the round Earth drops away with distance (only over the real Earth)
uniform float dark = 0.0;        // 0 by day .. 1 at night
// The soft glow round a bright lamp is the bloom of the browser game; the phone's picture holds nothing brighter than 2, so it is drawn here.
varying vec3 v_c; varying flat float v_k; varying flat vec3 v_halo; varying flat float v_size; varying flat float v_far;
void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz; vec2 cd = at.xz - CAMERA_POSITION_WORLD.xz; at.y -= dot(cd, cd) * curve; vec3 r = CAMERA_POSITION_WORLD - at; float z = max(-(VIEW_MATRIX * vec4(at, 1.0)).z, 1.0);
	vec4 cu = INSTANCE_CUSTOM; float st = cu.a; vec3 c = vec3(MODEL_MATRIX[0].x, MODEL_MATRIX[1].y, MODEL_MATRIX[2].z);      // the colour rides in the lamp's own size numbers
	float H = abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y * 0.5; float px = H * (0.32 + 0.05 * st) / z, nr = H * (0.052 + 0.006 * min(st, 3.0)) / z; v_k = smoothstep(3.0, 16.0, nr * 6.0);
	float size = mix(clamp(px * 2.4, 2.6, 40.0), clamp(nr * 9.0, 2.6, 120.0), v_k);
	float k = st * mix(0.45, 5.0, dark) * exp(-z / mix(9000.0, 17000.0, dark)) * min(1.0, pow(max(px * 2.4 / 2.6, 0.05), 0.45)); if (abs(cu.g) + abs(cu.b) > 0.1) k *= smoothstep(-0.02, 0.25, dot(normalize(r.xz), cu.gb));
	k *= pow(fog_t(at - CAMERA_POSITION_WORLD, CAMERA_POSITION_WORLD.y), 0.45);
	v_c = c * k; if (cu.r > 0.0) v_c = mix(vec3(1.0, 0.05, 0.03), vec3(1.0, 0.95, 0.88), smoothstep(cu.r - 0.0008, cu.r + 0.0008, atan(r.y, length(r.xz)))) * k;
	float s = VIEWPORT_SIZE.y / 820.0, e = min(k, 8.0) * (1.3 * size * size / (s * s) + 36.0) * 0.0055 * dark * (1.0 - 0.6 * v_k); v_halo = v_c / max(k, 0.0001) * e; v_size = size / s; v_far = clamp(sqrt(e / 0.002), v_size * 0.5, 90.0);
	vec3 wp = at + (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * (2.0 * v_far * s * z / H);
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(wp, 1.0));
	vec4 nearer = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(at + r / z * min(v_far * s * z / H + 0.3, z * 0.5), 1.0)); POSITION.z = nearer.z / nearer.w * POSITION.w;      // the ground must not cut the glow in half
}
void fragment() {
	float d = length(UV - 0.5) * 2.0, w = max(0.0, 1.0 - d); d *= v_far; float q = min(d * 2.0 / v_size, 1.0); float a = smoothstep(1.0, 0.0, q) * 0.35 + smoothstep(0.45, 0.1, q) * 2.0; float hot = smoothstep(0.17, 0.06, q);
	float b = hot * 2.6 + (exp(-q * q * 16.0) * 0.42 + exp(-q * 4.2) * 0.07) * smoothstep(1.0, 0.55, q);
	vec3 c = mix(v_c, vec3(max(v_c.r, max(v_c.g, v_c.b))), hot * v_k * 0.55) * mix(a, b, v_k);
	c += v_halo * w * w / (d * d + 9.0 + v_size * v_size * 0.1);
#ifdef WEB
	c *= mix(0.16, 1.0, dark);      // the web page lays light on a finished picture: by day it would be far too much
#endif
	ALBEDO = web3(c); ALPHA = 1.0;
}

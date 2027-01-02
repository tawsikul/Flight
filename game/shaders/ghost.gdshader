shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
#include "res://shaders/web.gdshaderinc"
// the skin made of blue light: you look through it, its edges glow
uniform float a = 1.0; uniform float t = 0.0;
varying vec3 w;
void vertex() { w = VERTEX; }
void fragment() {
	float e = 1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0); float scan = smoothstep(0.9, 1.0, sin(w.z * 1.1 - t * 1.6)) * 0.10;
	ALBEDO = vec3(0.16, 0.50, 1.0) * (0.045 + 0.95 * pow(e, 2.6) + scan) * a; ALPHA = 1.0;
	ALBEDO = web3(ALBEDO);
}

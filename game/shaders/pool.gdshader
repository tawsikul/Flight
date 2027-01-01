shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, fog_disabled, shadows_disabled;
#include "res://shaders/web.gdshaderinc"
// After dark the rooms light the ground in front of a terminal (arch.js: pool).
uniform vec3 tint = vec3(0.0);
void vertex() { if (tint.r < 0.001) VERTEX = vec3(0.0); }
void fragment() { float u = UV.x, v = UV.y, e = min(1.0, min(u / 0.16, (1.0 - u) / 0.16)); ALBEDO = tint * pow(1.0 - v, 1.7) * e * e * (3.0 - 2.0 * e) * (0.82 + 0.18 * cos(u * 44.0)) * min(1.0, v * 30.0);
	ALBEDO = web3(ALBEDO);
}

shader_type spatial;
#include "res://shaders/web.gdshaderinc"
// The green line that shows the way on the ground. Far ahead it would be thinner than a dot and come and go from picture to
// picture, so it never gets thinner than a dot and a half: it is drawn wider and that much fainter (as in the browser game).
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 col = vec3(0.62, 1.35, 0.8);
varying float thin;
void vertex() {
	vec3 sv = vec3(UV.x, 0.0, UV.y); vec3 dv = vec3(UV.y, 0.0, -UV.x) * 4.0; mat4 mvp = PROJECTION_MATRIX * MODELVIEW_MATRIX; vec2 px = VIEWPORT_SIZE * 0.5;
	vec4 c0 = mvp * vec4(VERTEX - sv, 1.0); vec4 c1 = mvp * vec4(VERTEX, 1.0); vec4 c2 = mvp * vec4(VERTEX - sv + dv, 1.0); float k = 1.0;
	if (c0.w > 1.0 && c1.w > 1.0 && c2.w > 1.0) { vec2 a = (c1.xy / c1.w - c0.xy / c0.w) * px; vec2 b = normalize((c2.xy / c2.w - c0.xy / c0.w) * px + vec2(1e-6)); k = clamp(0.75 / max(abs(a.x * b.y - a.y * b.x), 1e-4), 1.0, 120.0); }
	VERTEX += sv * (k - 1.0); thin = 1.0 / k;
}
void fragment() { ALBEDO = col; ALPHA = 0.85 * thin;
	ALBEDO = web3(ALBEDO);
}

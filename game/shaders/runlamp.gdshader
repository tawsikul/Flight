shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://shaders/web.gdshaderinc"
// Every lamp of the airports in one draw: at least a dot or two wide however far away (as in the browser game).
// Each lamp carries: its colour and strength, the slope under which it turns red (the four lamps beside the runway that show
// whether you come in too low), and which way it shines.
uniform float curve = 0.0;       // the round Earth drops away with distance (only over the real Earth)
uniform float dark = 0.0;        // 0 by day .. 1 at night
uniform float dots = 3.2;        // the smallest size on the screen
varying vec3 glow;
void vertex() {
	vec3 centre = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz; vec2 cd = centre.xz - CAMERA_POSITION_WORLD.xz; centre.y -= dot(cd, cd) * curve; vec3 to = CAMERA_POSITION_WORLD - centre; float d = length(to);
	vec4 cu = INSTANCE_CUSTOM; float strength = cu.a; float seen = 1.0; vec3 c = vec3(MODEL_MATRIX[0].x, MODEL_MATRIX[1].y, MODEL_MATRIX[2].z);      // the colour rides in the lamp's own size numbers
	if (abs(cu.g) + abs(cu.b) > 0.001) seen = smoothstep(-0.02, 0.12, dot(normalize(to.xz), vec2(cu.g, cu.b)));
	if (cu.r > 0.0) c = atan(to.y, length(to.xz)) < cu.r ? vec3(1.0, 0.08, 0.04) : vec3(1.0);
	float size = max(0.22 * sqrt(strength), dots * d * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y)) * (1.0 + 1.1 * dark);
	vec3 wp = centre + (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * size;
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(wp, 1.0));
	glow = c * min(strength, 2.5) * seen * mix(0.10, 1.5, dark) * (1.0 - smoothstep(9000.0, 26000.0, d));
}
void fragment() {
	float r = length(UV - 0.5) * 2.0; float a = 1.0 - smoothstep(0.1, 1.0, r);
	ALBEDO = glow * (a * a + 1.6 * pow(a, 6.0)); ALPHA = 1.0;
#ifdef WEB
	ALBEDO *= mix(0.16, 1.0, dark);      // the web page lays light on a finished picture: by day it would be far too much
#endif
	ALBEDO = web3(ALBEDO);
}

shader_type spatial;
render_mode cull_disabled, depth_draw_never, ambient_light_disabled, fog_disabled;
#include "res://shaders/web.gdshaderinc"
#include "air.gdshaderinc"
// paint on the ground of the practice range, and the burnt spots a hit leaves
uniform float u_burnt = 0.0;
varying vec3 v_w;
void vertex() { v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; vec2 q = v_w.xz - CAMERA_POSITION_WORLD.xz; VERTEX.y -= dot(q, q) / 12742000.0; }
void fragment() {
	float a = COLOR.a; vec3 c = COLOR.rgb;
	if (u_burnt > 0.5) { vec2 p = (UV - 0.5) * 2.0; float r = length(p), k = atan(p.y, p.x); r += 0.10 * sin(k * 7.0) + 0.07 * sin(k * 17.0 + 2.0) + 0.05 * sin(k * 31.0); a = 0.95 * (1.0 - smoothstep(0.25, 1.0, r)); }
	ALBEDO = c; ALPHA = a; ROUGHNESS = 0.95; SPECULAR = 0.1; EMISSION = sky_light(c, 0.0, 0.95, vec3(0.0, 1.0, 0.0), normalize(CAMERA_POSITION_WORLD - v_w)); AIR_ONLY
	WEB_LIT
}
WEB_LIGHT

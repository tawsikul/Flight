shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
#include "res://shaders/web.gdshaderinc"
#include "air.gdshaderinc"
// Letters that stand free: lit a little from inside, the rest is daylight. Their sides are darker than their faces.
uniform vec3 tint = vec3(0.905, 0.931, 0.939);
varying float v_f;
void vertex() { v_f = mix(0.42, 1.0, step(0.5, NORMAL.z)); vec2 d = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz - CAMERA_POSITION_WORLD.xz; VERTEX.y -= dot(d, d) / 12742000.0; }
void fragment() { vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz; vec3 t, a; air(w - CAMERA_POSITION_WORLD, CAMERA_POSITION_WORLD.y, t, a); ALBEDO = tint * v_f * (0.55 + 0.40 * g_amb_up) * t + a;
	ALBEDO = web3(ALBEDO);
}

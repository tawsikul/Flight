shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
#include "res://shaders/web.gdshaderinc"
#include "air.gdshaderinc"
// Signs and standing letters of Dhaka's Terminal 3: their colour is in the corners. own: how much they shine by themselves, day: how much daylight falls on them.
uniform float own = 0.42; uniform float day = 0.40; uniform float curve = 1.0;
varying float v_f;
void vertex() { v_f = mix(0.42, 1.0, step(0.5, abs(NORMAL.z))); if (abs(NORMAL.x) > 0.5 && own > 0.9) v_f = 1.0; vec2 d = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz - CAMERA_POSITION_WORLD.xz; VERTEX.y -= curve * dot(d, d) / 12742000.0; }
void fragment() { vec3 c = COLOR.rgb; c = mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c)); vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz; vec3 t, a; air(w - CAMERA_POSITION_WORLD, CAMERA_POSITION_WORLD.y, t, a); ALBEDO = c * v_f * (own + day * g_amb_up) * t + a;
	ALBEDO = web3(ALBEDO);
}

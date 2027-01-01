shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
#include "res://shaders/web.gdshaderinc"
#include "air.gdshaderinc"
// A lamp's own face: as bright as its colour, day and night.
void fragment() { ALBEDO = COLOR.rgb; vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz; vec3 t, a; air(w - CAMERA_POSITION_WORLD, CAMERA_POSITION_WORLD.y, t, a); ALBEDO = ALBEDO * t + a;
	ALBEDO = web3(ALBEDO);
}

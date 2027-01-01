shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
#include "res://shaders/web.gdshaderinc"
// A lit screen in the cockpit: the page drawn beside the game (src/screens.gd)
global uniform mat4 g_pit; global uniform float g_pit_z;
uniform sampler2D u_page : source_color, filter_linear_mipmap; uniform float u_k = 0.62;
void vertex() { MODELVIEW_MATRIX = g_pit * MODEL_MATRIX; POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)); POSITION.z = mix(POSITION.z, (POSITION.z + POSITION.w) * 0.5, g_pit_z); }
void fragment() { ALBEDO = raw4(texture(u_page, UV)).rgb * u_k;
	ALBEDO = web3(ALBEDO);
}

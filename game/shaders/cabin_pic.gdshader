shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, cull_back;
#include "res://shaders/web.gdshaderinc"
#include "air.gdshaderinc"
// pictures in the cabin: the seat screens glow, printed signs are lit by the room
global uniform mat4 g_cab; uniform sampler2D u_page : source_color, filter_linear_mipmap_anisotropic; uniform bool glow = false; uniform float u_lit = 1.0; uniform float u_dim = 1.0;
varying vec2 at;
void vertex() { at = glow ? UV * 0.5 + INSTANCE_CUSTOM.xy : UV; MODELVIEW_MATRIX = g_cab * MODEL_MATRIX; vec4 e = MODELVIEW_MATRIX * vec4(VERTEX, 1.0); if (!glow) e.xyz *= 0.9985; POSITION = PROJECTION_MATRIX * e; }
void fragment() { vec4 t = raw4(texture(u_page, at)); if (glow) ALBEDO = t.rgb * (0.85 * u_lit + 0.02); else { ALBEDO = t.rgb * (0.62 * u_lit * mix(0.5, 1.0, u_dim) + 0.10 * g_amb_up + 0.01); ALPHA = t.a; }
	ALBEDO = web3(ALBEDO);
}

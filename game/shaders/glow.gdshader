shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://shaders/web.gdshaderinc"
// the glow inside a jet's tailpipe: a plain round disc that adds its light
uniform vec3 col = vec3(0.0);
void fragment() { if (length(UV * 2.0 - 1.0) > 1.0) discard; ALBEDO = col; ALPHA = 1.0;
	ALBEDO = web3(ALBEDO);
}

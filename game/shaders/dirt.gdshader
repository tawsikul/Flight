shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;
#include "res://shaders/web.gdshaderinc"
// mud and dust on a plane that rolled over grass or through wet: patches, most of all on the belly. Laid over the paint only when there is some
uniform float u_dirt = 0.0; varying vec3 k_n;
float vh(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(vh(i), vh(i + vec2(1.0, 0.0)), f.x), mix(vh(i + vec2(0.0, 1.0)), vh(i + 1.0), f.x), f.y); }
void vertex() { k_n = mat3(MODEL_MATRIX) * NORMAL; }
void fragment() {
	float a = vn(UV * 7.0) * 0.5 + vn(UV * 17.0) * 0.3 + vn(UV * vec2(90.0, 31.0)) * 0.2, b = vn(UV * 150.0), belly = normalize(k_n).y;
	float muck = u_dirt * smoothstep(0.70 - 0.45 * u_dirt, 1.02 - 0.35 * u_dirt, a + 0.22 * b) * mix(1.0, 0.12, smoothstep(-0.35, 0.25, belly));
	if (muck < 0.004) discard; ALBEDO = vec3(0.23, 0.19, 0.135) * (0.75 + 0.5 * b); ROUGHNESS = 0.95; METALLIC = 0.0; SPECULAR = 0.2; ALPHA = muck * 0.55;
	WEB_LIT
}
WEB_LIGHT

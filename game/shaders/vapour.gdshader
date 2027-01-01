shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://shaders/web.gdshaderinc"
// Mist that forms on top of the wing in a hard turn (vapourMat in fx.js): thin, torn, never the same for two moments.
uniform sampler2D u_detail : repeat_enable;
uniform float a = 0.0;
uniform float t = 0.0;
uniform vec3 lit = vec3(1.0);
uniform vec3 amb = vec3(0.2);
varying vec3 p;
void vertex() { p = VERTEX; }
void fragment() {
	float f = abs(dot(normalize(NORMAL), VIEW)); vec2 q = UV;
	float w = texture(u_detail, p.xz * vec2(0.21, 0.055) + vec2(0.0, -t * 2.9)).r * 0.5 + texture(u_detail, p.xz * vec2(0.62, 0.13) + vec2(0.3, -t * 5.1)).b * 0.5; float puff = texture(u_detail, vec2(t * 0.37, p.x * 0.05)).g;
	// thickest behind the front edge near the body, torn to threads towards the back edge
	float k = smoothstep(0.0, 0.08, q.x) * smoothstep(1.0, 0.45, q.x) * smoothstep(0.02, 0.20, q.y) * smoothstep(1.0, 0.30, q.y); float tear = mix(0.30, 0.60, q.y);
	float al = a * k * smoothstep(0.04, 0.6, f) * smoothstep(tear, tear + 0.30, w + a * 0.16 + (puff - 0.5) * 0.25); if (al < 0.004) discard;
	ALBEDO = lit + amb; ALPHA = al * 0.46;
	ALBEDO = web3(ALBEDO);
}

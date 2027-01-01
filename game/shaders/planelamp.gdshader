shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://shaders/web.gdshaderinc"
// The lamps on a plane (fx.js): red left, green right, white tail, the turning red beacons, the white flashes.
// The shine is drawn round each lamp, small by day and larger in the dark.
uniform float night = 0.0;
varying vec3 v; varying float core;
void vertex() {
	vec4 cu = INSTANCE_CUSTOM;      // colour times strength, and how big the lamp is
	vec4 m = MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0); float D = max(length(m.xyz), 1.0); m.xyz *= 1.0 - 0.16 / D;
	float uH = VIEWPORT_SIZE.y * abs(PROJECTION_MATRIX[1][1]) / 2.0; float px = uH * cu.a / max(-m.z, 0.5); float s = px * mix(9.0, 17.0, night); float ps = clamp(s, 2.4, 170.0);
	core = clamp(px / max(ps, 1.0), 0.02, 1.0); v = cu.rgb * clamp(s / 2.4, 0.25, 1.0);
	m.xy += VERTEX.xy * ps * max(-m.z, 0.5) / uH;
	POSITION = PROJECTION_MATRIX * m;
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0; float r = length(q); float top = max(v.r, max(v.g, v.b));
	if (top < 0.002) discard;
	float hot = 1.0 - smoothstep(core * 0.5, core * 1.6, r); float h = exp(-r * r * 22.0) * 0.34 + exp(-r * 6.0) * 0.10 * (1.0 - smoothstep(0.5, 1.0, r));
	float a = atan(q.y, q.x); h += night * pow(abs(cos(a * 3.0 + 0.4)), 46.0) * exp(-r * 7.0) * 0.10 * (1.0 - smoothstep(0.4, 1.0, r));
	ALBEDO = mix(v, vec3(top), hot * 0.6) * (hot * 2.2 + h); ALPHA = 1.0;
	ALBEDO = web3(ALBEDO);
}

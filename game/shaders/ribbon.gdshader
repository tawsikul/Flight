shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://shaders/web.gdshaderinc"
#include "air.gdshaderinc"
// A ribbon of vapour or smoke behind a wing tip or an engine (the "ribbon" shaders in fx.js).
// kind 0: a plain soft band (the trails high up). 1: two threads wound round each other that melt into a loose tube (wing tips). 2: coloured smoke.
uniform sampler2D u_detail : repeat_enable;
uniform vec3 lit = vec3(1.0);
uniform int kind = 0;
uniform vec3 u_tint = vec3(1.0);
varying vec4 vl;
void vertex() { vl = vec4(UV.x, UV.y, UV2.x, UV2.y); }
void fragment() {
	float lump = 1.0; float y = vl.y; float e = 1.0 - abs(y); float u = vl.w; float z = vl.z; float soft = e * e * (3.0 - 2.0 * e);
	if (kind == 1) {
		float ph = z * 3.4; float s1 = sin(ph); float s2 = sin(ph + 3.14);
		float th = exp(-pow((y - s1 * 0.45) * 4.2, 2.0)) * (0.65 + 0.35 * cos(ph)) + exp(-pow((y - s2 * 0.45) * 4.2, 2.0)) * (0.65 - 0.35 * cos(ph));
		float n = texture(u_detail, vec2(z * 0.021, y * 0.05 + 0.3)).r * 0.6 + texture(u_detail, vec2(z * 0.09, 0.7 + y * 0.08)).g * 0.4;
		soft = mix(mix(soft, th, smoothstep(0.02, 0.18, u) * 0.4), soft * 0.75, smoothstep(0.25, 0.7, u)) * smoothstep(-0.05 + 0.62 * u, 0.30 + 0.55 * u, n + 0.12);
	} else if (kind == 2) {
		float bl = texture(u_detail, vec2(z * 0.045, 0.2 + y * 0.05)).g * 0.6 + texture(u_detail, vec2(z * 0.13, 0.7 + y * 0.16)).r * 0.4; float n = texture(u_detail, vec2(z * 0.028, y * 0.13 + 0.3)).r * 0.5 + texture(u_detail, vec2(z * 0.09, 0.6 + y * 0.3)).g * 0.5; float m = texture(u_detail, vec2(z * 0.012 + 0.4, 0.1)).g - 0.5;
		float yy = y + m * 1.2 * smoothstep(0.0, 0.12, u); float ee = max(0.0, 1.0 - yy * yy * (0.85 + 2.6 * max(0.0, bl - 0.28)));
		soft = smoothstep(0.0, 0.75, ee) * mix(0.95, smoothstep(0.12 + 0.45 * u, 0.62 + 0.35 * u, n + 0.24), smoothstep(0.0, 0.16, u)); lump = 0.62 + 0.62 * n - 0.16 * yy;
	}
	float a = vl.x * soft; if (a < 0.003) discard;
	vec3 thr, add; air((INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz, CAMERA_POSITION_WORLD.y, thr, add);
	ALBEDO = lit * (kind == 2 ? mix(u_tint, vec3(1.0), 0.12) * lump : vec3(1.0)) * thr + add; ALPHA = clamp(a, 0.0, 1.0);
	ALBEDO = web3(ALBEDO);
}

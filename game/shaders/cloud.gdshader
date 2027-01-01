shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://shaders/web.gdshaderinc"
#include "air.gdshaderinc"
// Clouds: heaps of soft puffs that always face you, lit by the sun from the side.
uniform sampler2D t_c : source_color, filter_linear_mipmap, repeat_disable;
varying vec2 q; varying vec3 qk; varying vec2 qp; varying vec3 dir; varying vec3 rel;
void vertex() {
	vec4 k = INSTANCE_CUSTOM;      // picture 0..15, how high in its heap 0..1, turn, size
	vec3 at = MODEL_MATRIX[3].xyz; vec4 mv = VIEW_MATRIX * vec4(at, 1.0);
	float ca = cos(k.z * 0.12), sa = sin(k.z * 0.12); vec2 pp = VERTEX.xy; pp.y *= 0.8;
	mv.xy += mat2(vec2(ca, sa), vec2(-sa, ca)) * pp * k.w;
	POSITION = PROJECTION_MATRIX * mv;
	vec2 uv = (vec2(mod(k.x, 4.0), floor(k.x / 4.0)) + VERTEX.xy * 0.47 + 0.5) * 0.25; q = vec2(uv.x, 1.0 - uv.y);
	qk = vec3(k.y, length(mv.xyz), k.w); qp = VERTEX.xy; rel = (INV_VIEW_MATRIX * vec4(mv.xyz, 0.0)).xyz; dir = normalize(rel);
}
void fragment() {
	vec4 t = raw4(texture(t_c, q)); float al = t.a * 0.8 * smoothstep(qk.z * 0.12, qk.z * 0.95, qk.y);
	if (al < 0.004) discard;
	vec3 d = normalize(dir); float m = dot(d, g_sun_dir);
	float up = clamp(qk.x * 0.75 + qp.y * 0.22 + 0.12, 0.0, 1.0); float hg = 0.62 + 1.5 * pow(max(m, 0.0), 10.0) * (1.0 - t.a * 0.75);
	vec3 c = g_sun_e * (0.05 + 0.36 * up * up) * hg * mix(0.75, 1.0, t.r) + mix(sky_at(vec3(0.0, 1.0, 0.0)) * 1.35, sky_at(normalize(vec3(d.x, 0.25, d.z))) * 0.95, 0.45) * (0.42 + 0.5 * up);
	vec3 thr, add; air(rel * 0.55, CAMERA_POSITION_WORLD.y, thr, add); c = c * thr + add;
	ALBEDO = c; ALPHA = al;
	ALBEDO = web3(ALBEDO);
}

shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://shaders/web.gdshaderinc"
#include "air.gdshaderinc"
// Clouds: heaps of soft puffs that always face you, lit by the sun from the side.
uniform sampler2D t_c : source_color, filter_linear_mipmap, repeat_disable;
varying vec2 q; varying vec3 qk; varying vec2 qp; varying vec3 dir; varying vec3 rel; varying vec2 sv;
void vertex() {
	vec4 k = INSTANCE_CUSTOM;      // picture 0..15, how high in its heap 0..1, turn, size
	vec3 at = MODEL_MATRIX[3].xyz; vec4 mv = VIEW_MATRIX * vec4(at, 1.0);
	float ca = cos(k.z * 0.12), sa = sin(k.z * 0.12); vec2 pp = VERTEX.xy; pp.y *= 0.8;
	mv.xy += mat2(vec2(ca, sa), vec2(-sa, ca)) * pp * k.w;
	POSITION = PROJECTION_MATRIX * mv;
	vec2 uv = (vec2(mod(k.x, 4.0), floor(k.x / 4.0)) + VERTEX.xy * 0.47 + 0.5) * 0.25; q = vec2(uv.x, 1.0 - uv.y);
	qk = vec3(k.y, length(mv.xyz), k.w); qp = VERTEX.xy; rel = (INV_VIEW_MATRIX * vec4(mv.xyz, 0.0)).xyz; dir = normalize(rel);
	vec2 s2 = (VIEW_MATRIX * vec4(g_sun_dir, 0.0)).xy; sv = vec2(ca * s2.x + sa * s2.y, (-sa * s2.x + ca * s2.y) / 0.8);      // where the sun is, in the puff's own picture
}
void fragment() {
	vec4 t = raw4(texture(t_c, q)); float al = t.a * 0.8 * smoothstep(qk.z * 0.12, qk.z * 0.95, qk.y);
	if (al < 0.004) discard;
	vec3 d = normalize(dir); float m = dot(d, g_sun_dir);
	// how much cloud lies between this spot and the sun: two looks into the same picture, a little nearer to the sun
	float s1 = raw4(textureLod(t_c, q + vec2(sv.x, -sv.y) * 0.022, 1.0)).a, s2 = raw4(textureLod(t_c, q + vec2(sv.x, -sv.y) * 0.055, 2.0)).a;
	float side = dot(qp, sv), thick = s1 * 0.9 + s2 * 1.1 + t.a * 0.7 - side * 0.55; float high = clamp(qk.x * 0.8 + qp.y * 0.2 + 0.1, 0.0, 1.0);
	float lowsun = clamp(1.0 - g_sun_dir.y * 2.2, 0.0, 1.0), body = mix(high, 0.62 + 0.38 * side, lowsun * 0.7);      // a high sun lights the tops, a low sun the side that looks at it
	float back = smoothstep(0.1, 0.9, m); thick += (1.0 - t.a) * 0.9 * (1.0 - back) + 0.25; body *= mix(1.0, 0.30, back * lowsun);
	float lit = (exp(-max(thick, 0.0) * 1.15) * 1.15 + 0.10) * (0.22 + 0.95 * body); float rim = pow(max(m, 0.0), 8.0) * 2.4 * (1.0 - t.a) * (1.0 - t.a);
	vec3 c = g_sun_c * (lit * (0.50 + 0.5 * pow(max(m, 0.0), 4.0)) + rim * 0.75) * mix(0.8, 1.0, t.r) + mix(sky_at(vec3(0.0, 1.0, 0.0)) * 1.15, sky_at(normalize(vec3(d.x, 0.25, d.z))) * 0.75, 0.35) * (0.26 + 0.60 * high) * mix(1.0, 0.72 + 0.28 * side, lowsun);
	vec3 thr, add; air(rel * 0.55, CAMERA_POSITION_WORLD.y, thr, add); c = c * thr + add;
	ALBEDO = c; ALPHA = al;
	ALBEDO = web3(ALBEDO);
}

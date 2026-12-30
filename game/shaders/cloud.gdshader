shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Clouds: heaps of soft puffs that always face you, lit by the sun from the side.
uniform sampler2D t_c : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 u_sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 u_sun_e = vec3(2.5, 2.38, 2.15);
uniform vec3 u_sky_up = vec3(0.26, 0.38, 0.62);
uniform vec3 u_sky_side = vec3(0.50, 0.62, 0.80);
varying vec2 q; varying vec3 qk; varying vec2 qp; varying vec3 dir;
void vertex() {
	vec4 k = INSTANCE_CUSTOM;      // picture 0..15, how high in its heap 0..1, turn, size
	vec3 at = MODEL_MATRIX[3].xyz; vec4 mv = VIEW_MATRIX * vec4(at, 1.0);
	float ca = cos(k.z * 0.12), sa = sin(k.z * 0.12); vec2 pp = VERTEX.xy; pp.y *= 0.8;
	mv.xy += mat2(vec2(ca, sa), vec2(-sa, ca)) * pp * k.w;
	POSITION = PROJECTION_MATRIX * mv;
	vec2 uv = (vec2(mod(k.x, 4.0), floor(k.x / 4.0)) + VERTEX.xy * 0.47 + 0.5) * 0.25; q = vec2(uv.x, 1.0 - uv.y);
	qk = vec3(k.y, length(mv.xyz), k.w); qp = VERTEX.xy; dir = normalize((INV_VIEW_MATRIX * vec4(mv.xyz, 0.0)).xyz);
}
void fragment() {
	vec4 t = texture(t_c, q); float al = t.a * 0.8 * smoothstep(qk.z * 0.12, qk.z * 0.95, qk.y);
	if (al < 0.004) discard;
	vec3 d = normalize(dir); float m = dot(d, u_sun_dir);
	float up = clamp(qk.x * 0.75 + qp.y * 0.22 + 0.12, 0.0, 1.0); float hg = 0.62 + 1.5 * pow(max(m, 0.0), 10.0) * (1.0 - t.a * 0.75);
	vec3 c = u_sun_e * (0.05 + 0.36 * up * up) * hg * mix(0.75, 1.0, t.r) + mix(u_sky_up * 1.35, u_sky_side * 0.95, 0.45) * (0.42 + 0.5 * up);
	ALBEDO = c; ALPHA = al;
}

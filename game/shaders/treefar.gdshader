shader_type spatial;
render_mode cull_disabled, specular_disabled, fog_disabled, ambient_light_disabled;
#include "res://shaders/web.gdshaderinc"
#include "air.gdshaderinc"
// Far trees: two crossed pictures from the side and one from above, each with its own surface directions, so light falls on them as on the real ones.
// Far away fewer stand, a little broader, and further still the two crossed pictures slowly become one that faces you.
uniform sampler2D t_far : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D t_farn : filter_linear_mipmap, repeat_disable;
uniform float u_near = 105.0;
uniform float u_r = 2370.0;
uniform float u_snow = 0.0;
const vec3 KIND[6] = vec3[6](vec3(15.5, 10.20, 0.59), vec3(15.0, 7.58, 0.59), vec3(13.0, 7.29, 0.60), vec3(16.0, 3.55, 0.65), vec3(22.0, 4.12, 0.63), vec3(9.0, 5.76, 0.76));      // height, half the width, how high the view from above lies (tools/trees_atlas.py prints them)
varying float shade; varying vec2 tq; varying float tv; varying float tf; varying vec2 tcs; varying vec3 tfl;
void vertex() {
	float kd = INSTANCE_CUSTOM.x; float an = INSTANCE_CUSTOM.y; float sc = INSTANCE_CUSTOM.w; int ki = int(kd); vec3 hw = KIND[ki];
	vec3 tr = MODEL_MATRIX[3].xyz; vec3 te = CAMERA_POSITION_WORLD - tr; float dE = length(te);
	tf = smoothstep(u_r, u_r * 0.82, dE); float kp = dE <= 850.0 ? 1.0 : pow(850.0 / dE, 1.2); float rk = fract(kd) * 1.0204; tf = min(tf, clamp((kp - rk) * 14.0 + 1.0, 0.0, 1.0));
	float gs = sc * step(u_near, dE) * step(dE, u_r) * step(0.001, tf);
	float top = step(VERTEX.y, -0.5); float one = 1.0; float an0 = an;
	float far1 = smoothstep(360.0, 640.0, dE) * (1.0 - smoothstep(0.12, 0.30, te.y / dE));
	if (far1 > 0.0) { float to = atan(te.x, te.z) - an; an += (to - PI * floor(to / PI + 0.5)) * far1; one = 1.0 - far1 * step(0.5, abs(VERTEX.z)) * (1.0 - top); }
	float ca = cos(an), sa = sin(an);
	vec3 lp = vec3(VERTEX.x * hw.y, mix(VERTEX.y * hw.x, hw.z * hw.x, top), VERTEX.z * hw.y) * gs * one; lp.xz *= 1.0 + 0.4 * (1.0 - kp); lp.y *= 1.0 + 0.04 * (1.0 - kp); lp *= mix(1.0, smoothstep(0.16, 0.42, te.y / dE), top);
	float hy = lp.y / hw.x; lp.xz += (vec2(fract(an0 * 3.7), fract(an0 * 5.3)) - 0.5) * 0.10 * lp.y + hy * hy * vec2(0.16, 0.07) * (1.0 + sin(TIME * 1.3 + tr.x * 0.05 + tr.z * 0.04) + 0.4 * sin(TIME * 2.9 + tr.x * 0.31));
	VERTEX = vec3(ca * lp.x + sa * lp.z, lp.y, -sa * lp.x + ca * lp.z);
	tq = vec2((float(ki) * 341.0 + 1.0 + UV.x * 339.0) / 2048.0, UV.y); tcs = vec2(ca, sa);
	vec3 pn = vec3(ca * NORMAL.x + sa * NORMAL.z, NORMAL.y, -sa * NORMAL.x + ca * NORMAL.z);
	tfl = vec3(1.0) - 2.0 * abs(NORMAL) * step(dot(pn, te), 0.0);      // seen from behind: the picture's own facing direction turns round
	tv = fract(an0 * 7.7);
	NORMAL = vec3(0.0, 1.0, 0.0);
}
void fragment() {
	vec4 t = raw4(texture(t_far, tq));
	float a = t.a;
	if (tf < 0.995) { float ig = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))); a *= clamp(tf * 1.25 - ig * 0.25, 0.0, 1.0); }
	float far_k = smoothstep(40.0, 500.0, length(VERTEX));      // thin twigs would vanish when the picture is drawn small: far away less is cut away
	ALPHA = a * mix(1.0, 1.9, far_k); ALPHA_SCISSOR_THRESHOLD = mix(0.4, 0.22, far_k); ALPHA_ANTIALIASING_EDGE = 0.4; ALPHA_TEXTURE_COORDINATE = tq * vec2(4096.0, 2730.0);
	vec3 col = t.rgb * mix(vec3(0.78, 0.86, 0.84), vec3(1.30, 1.13, 0.94), tv);
	col = mix(col, vec3(0.74, 0.79, 0.86), u_snow * smoothstep(0.30, 0.75, t.g * 2.2 + tv * 0.35) * 0.8);
	vec3 tn = (texture(t_farn, tq).xyz * 2.0 - 1.0) * tfl; tn = normalize(tn + vec3(0.0, 0.12, 0.0)); vec3 nw = vec3(tcs.x * tn.x + tcs.y * tn.z, tn.y, -tcs.y * tn.x + tcs.x * tn.z);
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	// the browser game's light for trees: sun, soft sky light, a glow when the sun stands behind the leaves (in light()), then the haze of the distance
	vec3 wpos = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz; vec3 thr, add; air(wpos - CAMERA_POSITION_WORLD, CAMERA_POSITION_WORLD.y, thr, add); shade = cloud_shade(wpos);
	ALBEDO = col * thr; EMISSION = col * thr * soft_light(nw) + add; ROUGHNESS = 1.0;
	WEB_LIT
}
void light() {
	if (LIGHT_IS_DIRECTIONAL) { float bk = pow(clamp(dot(VIEW, -LIGHT), 0.0, 1.0), 3.0), wr = clamp(0.5 - dot(NORMAL, LIGHT), 0.0, 1.0);
		WEB_DIFFUSE(g_sun_e * (ATTENUATION * shade * 0.3183) * (clamp(dot(NORMAL, LIGHT), 0.0, 1.0) + vec3(1.15, 1.2, 0.55) * (bk * 0.62 + wr * 0.20) * 2.0)); }
	else WEB_DIFFUSE(clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI);
}

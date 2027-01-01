shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://shaders/web.gdshaderinc"
// One puff of smoke, dust or spray (the "puff" shader in fx.js): a soft round card that always faces you, lit by the sun and the sky,
// and fading out where it would cut into the ground. A glowing one (fire) is not lit: it shines by itself.
#include "air.gdshaderinc"
uniform sampler2D u_noise : repeat_enable, filter_linear;
uniform sampler2D tC : source_color, repeat_disable;
uniform vec3 sun_e = vec3(1.0);
uniform vec3 sky_up = vec3(0.5);
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
varying float vz;
varying float vsz;
varying vec2 q;
varying vec2 pp;
varying vec4 cc;
varying float hot;
varying float gy; varying float age; varying vec3 sv; varying vec3 rel; varying vec2 nq;
void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz; float sz = INSTANCE_CUSTOM.z; float r = INSTANCE_CUSTOM.x; float ca = cos(r); float sa = sin(r);
	pp = VERTEX.xy; vec2 oo = mat2(vec2(ca, sa), vec2(-sa, ca)) * VERTEX.xy * sz;
	vec4 mv = VIEW_MATRIX * vec4(at, 1.0); mv.xy += oo;
	gy = (at.y + (INV_VIEW_MATRIX * vec4(oo, 0.0, 0.0)).y - INSTANCE_CUSTOM.w) / max(sz * 0.55, 0.05);
	POSITION = PROJECTION_MATRIX * mv; vz = -mv.z; vsz = sz;
	float k = floor(mod(INSTANCE_CUSTOM.y, 16.0)); q = (vec2(mod(k, 4.0), floor(k / 4.0)) + VERTEX.xy * 0.47 + 0.5) * 0.25; cc = COLOR; hot = floor(INSTANCE_CUSTOM.y / 16.0); age = fract(INSTANCE_CUSTOM.y); sv = mat3(VIEW_MATRIX) * g_sun_dir; rel = at - CAMERA_POSITION_WORLD; nq = vec2(fract(r * 3.17 + k * 0.37), fract(r * 5.71 + k * 0.61)) * 0.0 + vec2(k * 0.37, k * 0.61); sv = vec3(mat2(vec2(ca, -sa), vec2(sa, ca)) * sv.xy, sv.z);
}
void fragment() {
	// a ball of churning smoke, not a flat disc: two sizes of billows roll outwards as it ages, and eat into its edge
	float r2 = dot(pp, pp); if (r2 >= 1.0) discard;
	vec4 t = raw4(texture(tC, q)); vec2 w = pp * (0.21 - 0.05 * age) + nq; vec2 roll = vec2(0.0, -0.05 * age);
	vec2 wob = (texture(u_noise, w * 0.7 + 0.31).rg - 0.5) * 0.09; float n1 = texture(u_noise, w + wob + roll).r, n2 = texture(u_noise, w * 1.9 - wob * 2.0 + roll * 2.0).g; float n = n1 * 0.62 + n2 * 0.38;
	vec2 ls = normalize(sv.xy + 1e-4) * 0.035; float m1 = texture(u_noise, w + wob + roll + ls).r, m2 = texture(u_noise, w * 1.9 - wob * 2.0 + roll * 2.0 + ls * 2.0).g; float slope = clamp(((n1 - m1) * 0.62 + (n2 - m2) * 0.38) * 3.2, -1.0, 1.0);      // which side of a billow turns to the sun
	float body = 1.0 - r2; float dens = body * 1.35 + (n - 0.5) * 2.0 - 0.12 - 0.34 * age; float soft = smoothstep(0.0, 0.95, dens) * smoothstep(0.0, 0.22, body);
	float al = soft * mix(0.80, 1.0, t.a) * cc.a * smoothstep(0.0, 1.0, gy);
	// soft where it meets the ground, the plane or a wall: no hard line where the card cuts through them
	float dp = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 vw = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, dp * 2.0 - 1.0, 1.0);
#else
	vec4 vw = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, dp, 1.0);
#endif
	float scene_z = -vw.z / vw.w; al *= clamp((scene_z - vz) / max(vsz * 0.45, 0.05), 0.0, 1.0);
	if (al < 0.004) discard;
	vec3 nv = vec3(pp, sqrt(max(0.0, 1.0 - r2))); float wrap = clamp(dot(nv, sv) * 0.5 + 0.5 + slope * 0.45, 0.0, 1.0); float thin = 1.0 - soft;
	float back = pow(clamp(-sv.z, 0.0, 1.0), 4.0) * thin;      // the sun behind thin smoke makes its rim glow
	vec3 l = sun_e * (0.10 + 0.78 * wrap * wrap + 0.9 * back) + sky_up * (0.46 + 0.22 * nv.y + 0.16 * slope);
	if (hot > 0.5) {      // fire: white-yellow where it is thick, orange, then dark red at the ragged edge
		float h = clamp(soft * (1.15 - 0.75 * age) + (n - 0.5) * 0.9, 0.0, 1.0); vec3 f = cc.rgb * mix(vec3(0.16, 0.05, 0.02), vec3(1.0, 1.25, 1.7), h * h); ALBEDO = f * al; ALPHA = al * mix(0.75, 0.30, h);
	} else { vec3 thr, add; air(rel, CAMERA_POSITION_WORLD.y, thr, add); ALBEDO = (cc.rgb * l * thr + add) * al; ALPHA = al; }
#ifdef WEB
	float ak = max(ALPHA, 0.02); ALBEDO = web3(ALBEDO / ak) * ak;
#endif
}

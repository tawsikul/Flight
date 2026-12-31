shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// One puff of smoke, dust or spray (the "puff" shader in fx.js): a soft round card that always faces you, lit by the sun and the sky,
// and fading out where it would cut into the ground. A glowing one (fire) is not lit: it shines by itself.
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
varying float gy;
void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz; float sz = INSTANCE_CUSTOM.z; float r = INSTANCE_CUSTOM.x; float ca = cos(r); float sa = sin(r);
	pp = VERTEX.xy; vec2 oo = mat2(vec2(ca, sa), vec2(-sa, ca)) * VERTEX.xy * sz;
	vec4 mv = VIEW_MATRIX * vec4(at, 1.0); mv.xy += oo;
	gy = (at.y + (INV_VIEW_MATRIX * vec4(oo, 0.0, 0.0)).y - INSTANCE_CUSTOM.w) / max(sz * 0.55, 0.05);
	POSITION = PROJECTION_MATRIX * mv; vz = -mv.z; vsz = sz;
	float k = floor(mod(INSTANCE_CUSTOM.y, 16.0)); q = (vec2(mod(k, 4.0), floor(k / 4.0)) + VERTEX.xy * 0.47 + 0.5) * 0.25; cc = COLOR; hot = floor(INSTANCE_CUSTOM.y / 16.0);
}
void fragment() {
	vec4 t = texture(tC, q); float soft = smoothstep(1.0, 0.25, length(pp)); float al = mix(t.a, soft, 0.45) * soft * cc.a * smoothstep(0.0, 1.0, gy);
	// soft where it meets the ground, the plane or a wall: no hard line where the card cuts through them
	float dp = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 vw = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, dp * 2.0 - 1.0, 1.0);
#else
	vec4 vw = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, dp, 1.0);
#endif
	float scene_z = -vw.z / vw.w; al *= clamp((scene_z - vz) / max(vsz * 0.45, 0.05), 0.0, 1.0);
	if (al < 0.004) discard;
	vec3 l = sun_e * (0.5 + 0.35 * pp.y) + sky_up * 0.6;
	if (hot > 0.5) { ALBEDO = cc.rgb * al; ALPHA = al * 0.35; } else { ALBEDO = cc.rgb * l * (0.75 + 0.35 * t.r) * al; ALPHA = al; }
}

shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, fog_disabled;
#include "res://shaders/web.gdshaderinc"
#include "air.gdshaderinc"
// The plane that builds itself (src/xray.gd): hundreds of pieces in one mesh. CUSTOM0: the middle of the piece and when it starts (0..1);
// CUSTOM1: where it comes from, and how much it turns on the way.
uniform float t = 0.0;
uniform float span = 0.075;      // how long one piece is on its way
varying vec3 tint; varying vec2 kind;
void vertex() {
	float p = clamp((t - CUSTOM0.w) / span, 0.0, 1.0), s = 1.0 - p; s = s * s * s; vec3 c = CUSTOM0.xyz, v = VERTEX - c; float a = CUSTOM1.w * s; vec3 k = normalize(CUSTOM1.xyz + vec3(0.001, 0.3, 0.0)); mat3 R = mat3(1.0);
	float ca = cos(a), sa = sin(a), q = 1.0 - ca; R = mat3(vec3(ca + k.x * k.x * q, k.y * k.x * q + k.z * sa, k.z * k.x * q - k.y * sa), vec3(k.x * k.y * q - k.z * sa, ca + k.y * k.y * q, k.z * k.y * q + k.x * sa), vec3(k.x * k.z * q + k.y * sa, k.y * k.z * q - k.x * sa, ca + k.z * k.z * q));
	VERTEX = c + R * v * (p > 0.0 ? mix(0.55, 1.0, min(p * 2.0, 1.0)) : 0.0) + CUSTOM1.xyz * s; NORMAL = R * NORMAL; tint = COLOR.rgb; kind = UV2;
}
void fragment() {
	ALBEDO = tint; ROUGHNESS = kind.x; METALLIC = kind.y; SPECULAR = 0.5; if (!FRONT_FACING) NORMAL = -NORMAL;
	vec3 n = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz, v = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz; EMISSION = sky_light(ALBEDO, METALLIC, ROUGHNESS, n, v);
	WEB_LIT
}
#ifdef WEB
WEB_LIGHT
#endif

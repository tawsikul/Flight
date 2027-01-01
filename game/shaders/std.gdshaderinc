// The game's own copy of the engine's plain material (StandardMaterial3D), for what the planes, people, airports and trees are painted with. See web.gdshaderinc and src/webmat.gd.
uniform vec4 u_col = vec4(1.0); uniform sampler2D u_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable; uniform bool has_map = false; uniform float u_vc = 0.0; uniform float u_ao = 0.0;
uniform sampler2D u_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable; uniform float u_ns = 0.0; uniform float u_ro = 0.6; uniform float u_me = 0.0; uniform float u_sp = 0.5; uniform vec3 u_em = vec3(0.0); uniform vec3 u_back = vec3(0.0);
uniform float u_cut = 0.0; uniform vec2 u_fade = vec2(0.0);
void fragment() {
	vec4 c = u_col; if (has_map) c *= raw4(texture(u_map, UV)); c.rgb *= mix(vec3(1.0), COLOR.rgb, u_vc);
	if (u_cut > 0.0 && c.a < u_cut) discard;
	if (u_fade.y > 0.0 && length(VERTEX) < u_fade.y) { float d = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715)))); if (d > clamp((length(VERTEX) - u_fade.x) / max(u_fade.y - u_fade.x, 0.001), 0.0, 1.0)) discard; }
	vec3 n = NORMAL; if (u_ns > 0.0) { vec3 m = texture(u_nrm, UV).xyz * 2.0 - 1.0; m.xy *= u_ns; m.z = sqrt(max(0.0, 1.0 - dot(m.xy, m.xy))); n = normalize(TANGENT * m.x + BINORMAL * m.y + NORMAL * m.z); NORMAL = n; }
	ALBEDO = c.rgb; ROUGHNESS = u_ro; METALLIC = u_me; SPECULAR = u_sp;
	EMISSION = u_em + sky_light_ao(c.rgb, u_me, u_ro, normalize((INV_VIEW_MATRIX * vec4(n, 0.0)).xyz), normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz), mix(1.0, COLOR.a, u_ao)) + u_back * c.rgb * g_amb_up * 0.15;
#ifdef GLASS
	ALPHA = clamp(c.a + (1.0 - c.a) * pow(1.0 - clamp(abs(dot(n, VIEW)), 0.0, 1.0), 4.0) * 0.5, 0.0, 1.0);
#endif
	AIR_ONLY
	WEB_LIT
}
WEB_LIGHT

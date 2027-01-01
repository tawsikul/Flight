shader_type canvas_item;
// the eyelids after a bang, dust in the eyes, and what heavy g does to the sight: first the colours go, then the edges
uniform sampler2D u_scr : hint_screen_texture, repeat_disable, filter_linear; uniform float u_lid; uniform float u_grit; uniform vec3 u_body;
void fragment() {
	vec3 c = textureLod(u_scr, SCREEN_UV, 0.0).rgb; float l = dot(c, vec3(0.3, 0.6, 0.1)); vec2 q = (SCREEN_UV - 0.5) * vec2(1.0, 0.86); float r = length(q) * 1.41;
	c = mix(c, vec3(l) * (1.0 - 0.18 * u_body.x), u_body.x * 0.92); float wide = mix(1.5, 0.20, u_body.y); c *= 1.0 - smoothstep(wide * 0.55, wide + 0.12, r) * step(0.005, u_body.y) * min(1.0, u_body.y * 2.0);
	c = mix(c, vec3(l * 0.9 + 0.12, l * 0.22, l * 0.18), u_body.z); c = mix(c, vec3(0.42, 0.36, 0.27), u_grit);
	float open = 1.32 * pow(max(0.0, 1.0 - u_lid), 1.25) + 0.005; vec2 e = (SCREEN_UV - vec2(0.5, 0.47)) / vec2(0.9, open); float d = length(e); c = mix(c, vec3(0.05, 0.027, 0.02), u_lid > 0.985 ? 1.0 : (u_lid > 0.002 ? smoothstep(0.7, 1.0 - 0.12 * u_lid, d) : 0.0));
	COLOR = vec4(c, 1.0);
}

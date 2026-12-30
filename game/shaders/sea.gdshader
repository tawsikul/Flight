shader_type spatial;
render_mode cull_back;
// The sea round the island: deep blue far out, green and clear over the shallows, small waves that catch the sun.
uniform sampler2D u_waves : repeat_enable;
uniform sampler2D u_depth : filter_linear, repeat_disable;
uniform float u_size = 36000.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float dist = length(wp - CAMERA_POSITION_WORLD); float t = TIME;
	vec2 uv = (wp.xz + u_size * 0.5) / u_size; float depth = (uv.x > 0.0 && uv.x < 1.0 && uv.y > 0.0 && uv.y < 1.0) ? texture(u_depth, uv).r * 60.0 : 60.0;
	vec3 n1 = texture(u_waves, wp.xz / 37.0 + vec2(t * 0.021, t * 0.013)).rgb * 2.0 - 1.0, n2 = texture(u_waves, wp.zx / 131.0 - vec2(t * 0.011, t * 0.017)).rgb * 2.0 - 1.0, n3 = texture(u_waves, wp.xz / 9.0 + vec2(-t * 0.05, t * 0.03)).rgb * 2.0 - 1.0;
	float nk = 1.0 - smoothstep(60.0, 900.0, dist), fk = 1.0 - smoothstep(600.0, 9000.0, dist);
	vec2 nn = n1.xy * 0.5 * fk + n2.xy * 0.35 + n3.xy * 0.35 * nk;
	vec3 deep = vec3(0.012, 0.045, 0.085), shallow = vec3(0.03, 0.20, 0.19);
	vec3 col = mix(shallow, deep, smoothstep(0.0, 14.0, depth)); col = mix(vec3(0.30, 0.27, 0.19), col, smoothstep(0.0, 1.4, depth));
	ALBEDO = col; ROUGHNESS = 0.08 + 0.18 * (1.0 - fk); METALLIC = 0.0; SPECULAR = 0.6;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(nn.x * 0.55, 1.0, nn.y * 0.55)), 0.0)).xyz);
}

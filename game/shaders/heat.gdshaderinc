// The hot air behind a tailpipe, seen with a wing or the hull in front of it: only the difference that the wobble makes is laid over the
// picture, so clouds, smoke and trails that are drawn later than the copy of the screen stay where they are.
// Inside: x, y across (1 = the widest part), z along (0 = tailpipe, 1 = end).
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform float k = 0.0;          // how hot
uniform float t = 0.0;
uniform float r0n = 0.3;        // the tailpipe's radius, as a part of the widest
uniform float z0 = 0.0;         // behind an afterburner it starts where the flame ends
uniform float speed = 20.0;     // how fast the hot air streams back (m/s)
uniform vec2 size_m = vec2(1.0, 10.0);      // the widest radius and the length, in metres
uniform vec2 amp = vec2(0.004);             // how far the picture is pushed, in parts of the screen
uniform float ahead = 0.0;      // 1: the camera is in front of the tailpipe; from behind film.gdshader bends the finished picture instead
varying vec3 p;
varying vec3 eye;
float n2(vec2 q) { vec2 i = floor(q); vec2 f = fract(q); f = f * f * (3.0 - 2.0 * f); vec4 h = fract(sin(vec4(dot(i, vec2(12.99, 78.23)), dot(i + vec2(1.0, 0.0), vec2(12.99, 78.23)), dot(i + vec2(0.0, 1.0), vec2(12.99, 78.23)), dot(i + 1.0, vec2(12.99, 78.23)))) * 43758.5); return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y); }
void vertex() { p = VERTEX; eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz; }
void fragment() {
	vec3 d = p - eye; vec3 o = eye; float A = max(dot(d.xy, d.xy), 1e-6); float B = dot(o.xy, d.xy); float C = dot(o.xy, o.xy) - 1.0; float q = max(B * B - A * C, 0.0);
	float t0 = (-B - sqrt(q)) / A; float t1 = (-B + sqrt(q)) / A; float za = (0.0 - o.z) / d.z; float zb = (1.0 - o.z) / d.z; t0 = max(max(t0, min(za, zb)), 0.0); t1 = min(t1, max(za, zb));
	if (t1 <= t0) discard;
	vec3 x = o + d * clamp(-B / A, t0, t1); float z = x.z; float R = mix(r0n, 1.0, z); float rr = length(x.xy) / R;
	float m = k * smoothstep(1.0, 0.2, rr) * smoothstep(z0, z0 + 0.07, z) * pow(max(0.0, 1.0 - z), 1.3);
	if (m < 0.004) discard;
	vec3 n = vec3(x.xy * size_m.x, z * size_m.y - t * speed) / max(size_m.x * r0n, 0.05) * 0.8;
	vec2 sh = ((vec2(n2(n.xy + n.z * 0.73), n2(n.yz * 1.1 + n.x * 0.61 + 7.3)) - 0.5) + (vec2(n2(n.xy * 2.9 + n.z * 2.1 + 3.1), n2(n.yz * 2.7 + n.x * 1.9)) - 0.5) * 0.22) * m * amp; sh = clamp(sh, vec2(-0.02), vec2(0.02));
	ALBEDO = max(SIGN * (texture(screen, SCREEN_UV + sh).rgb - texture(screen, SCREEN_UV).rgb), vec3(0.0)) * clamp(m * 8.0, 0.0, 1.0) * ahead;
}

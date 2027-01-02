shader_type canvas_item;
// The last touches on the finished picture, as the browser game's film pass does after its film curve (makeFilm in gfx.js):
// darker corners, a little richer colour, cool shade and warm light, and a soft S.
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
// Hot air behind an engine, worked out in space (as in gfx.js): how close does this line of sight pass to the middle of the jet?
// The finished picture is bent, so clouds, trails and lights behind it shimmer like everything else.
uniform int jets = 0; uniform vec2 tv = vec2(1.0); uniform float time = 0.0;
uniform vec4 hA[4];      // the tailpipe as the camera sees it, and its radius
uniform vec4 hD[4];      // which way the air goes, and how hot
uniform vec4 hL[4];      // how long, where it starts (behind the flame), how fast, how strong
float n2(vec2 q) { vec2 i = floor(q); vec2 f = fract(q); f = f * f * (3.0 - 2.0 * f); vec4 h = fract(sin(vec4(dot(i, vec2(12.99, 78.23)), dot(i + vec2(1.0, 0.0), vec2(12.99, 78.23)), dot(i + vec2(0.0, 1.0), vec2(12.99, 78.23)), dot(i + 1.0, vec2(12.99, 78.23)))) * 43758.5); return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y); }
vec2 bend(vec2 uv) {
	vec3 rd = normalize(vec3((uv.x * 2.0 - 1.0) * tv.x, (1.0 - uv.y * 2.0) * tv.y, -1.0)); vec2 sh = vec2(0.0);
	for (int i = 0; i < jets; i++) {
		vec3 A = hA[i].xyz; vec3 u = hD[i].xyz; float r0 = hA[i].w; float L = hL[i].x; float b = dot(rd, u); float dd = -dot(rd, A); float ee = -dot(u, A); float dn = max(1.0 - b * b, 1e-4);
		float s = clamp((ee - b * dd) / dn, 0.0, L); float t = max(dot(rd, A + u * s), 0.0); s = clamp(dot(u, rd * t - A), 0.0, L); vec3 q = rd * t - A; float r = length(q - u * s); float R = r0 * (1.0 + 0.13 * s / r0);
		if (r > R || t < 0.3) continue;
		float m = hD[i].w * smoothstep(1.0, 0.2, r / R) * smoothstep(hL[i].y, hL[i].y + r0 * 1.6, s) * pow(max(0.0, 1.0 - s / L), 1.3); vec3 n = (q - u * time * hL[i].z) / r0 * 0.8;      // wide soft waves and a little fine shimmer: finer and stronger than this would tear the edges behind it to pieces
		sh += ((vec2(n2(n.xy + n.z * 0.73), n2(n.yz * 1.1 + n.x * 0.61 + 7.3)) - 0.5) + (vec2(n2(n.xy * 2.9 + n.z * 2.1 + 3.1), n2(n.yz * 2.7 + n.x * 1.9)) - 0.5) * 0.22) * m * r0 * 0.5 * hL[i].w / max(t, 2.0);
	}
	sh = clamp(sh / (2.0 * tv), vec2(-0.02), vec2(0.02)); return uv + vec2(sh.x, -sh.y);
}
// the camera swings round to follow a plane: everything but the plane streaks, as on film. turn: from this picture's axes to the last one's
uniform float blur = 0.0; uniform mat3 turn = mat3(1.0); uniform vec4 sharp = vec4(0.5, 0.5, 0.1, 1.0);      // where the plane is, how big, and the picture's shape
float keep(vec2 uv) { vec2 d = (uv - sharp.xy) * vec2(sharp.w, 1.0); return smoothstep(sharp.z * 1.25, sharp.z * 0.75, length(d)); }
vec3 swing(vec2 uv) {
	vec3 rd = vec3((uv.x * 2.0 - 1.0) * tv.x, (1.0 - uv.y * 2.0) * tv.y, -1.0), q = turn * rd; vec2 was = vec2(q.x / (-q.z * tv.x), -q.y / (-q.z * tv.y)) * 0.5 + 0.5; vec2 go = clamp((uv - was) * blur, vec2(-0.16), vec2(0.16));
	vec3 mid = texture(screen, uv).rgb; float k = (1.0 - keep(uv)) * smoothstep(0.0015, 0.008, length(go)); if (k < 0.01) return mid;
	float jit = fract(52.98 * fract(dot(uv * 1900.0, vec2(0.0671, 0.00584)))) - 0.5; vec3 sum = mid * 0.5; float w = 0.5;
	for (int i = 0; i < 10; i++) { vec2 at = uv + go * ((float(i) + jit) / 9.0 - 0.5); float e = 1.0 - keep(at); e = e * e + 0.001; sum += texture(screen, at).rgb * e; w += e; }
	return mix(mid, sum / w, k);
}
void fragment() {
	vec3 s = blur > 0.0 ? swing(SCREEN_UV) : texture(screen, jets > 0 ? bend(SCREEN_UV) : SCREEN_UV).rgb;
	vec3 c = mix(s / 12.92, pow((s + 0.055) / 1.055, vec3(2.4)), step(0.04045, s));
	vec2 e = SCREEN_UV - 0.5; c *= 1.0 - dot(e, e) * 0.34;
	float l = dot(c, vec3(0.2126, 0.7152, 0.0722)); c = mix(vec3(l), c, 1.12);                                   // a little richer
	c = mix(c * vec3(0.975, 0.995, 1.035), c * vec3(1.03, 1.004, 0.965), smoothstep(0.15, 0.75, l));               // cool shade, warm light
	c = clamp(c, 0.0, 1.0); c = mix(c, c * c * (3.0 - 2.0 * c), 0.12);
	c = mix(12.92 * c, 1.055 * pow(max(c, vec3(0.0031308)), vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c));
	COLOR = vec4(c, 1.0);
}

shader_type sky;
#define WEB_SKY
#include "res://shaders/web.gdshaderinc"
// The sky dome of the browser game (gfx.js): the baked sky picture, the sun's disc and glow, stars at night, and the weather's fog near the horizon.
#include "air.gdshaderinc"
uniform float tick = 0.0;      // changed whenever the light changes, so the engine takes a new picture of the sky for reflections
// the far cloud towers, lit for two sun heights and mixed: R sun, G sky light, B how far, A how thick (made by tools/bank.c, the sun in the middle)
uniform sampler2D t_b0 : filter_linear_mipmap, repeat_enable; uniform sampler2D t_b1 : filter_linear_mipmap, repeat_enable; uniform sampler2D t_ci : filter_linear_mipmap, repeat_enable; uniform float bank_k = 0.0; uniform vec2 bank = vec2(0.0);      // how much of them; only those farther than this
float hs(vec3 p) { p = fract(p * vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yxz + 33.33); return fract((p.x + p.y) * p.z); }
// one star in a few of the many small boxes round the sky: most are faint, a few are bright
float star(vec3 n, float N, float few) { vec3 p = n * N, i = floor(p); float h = hs(i); if (h > few) return 0.0; vec3 o = vec3(hs(i + 7.0), hs(i + 13.0), hs(i + 23.0)) * 0.6 + 0.2; float r = length(p - i - o), b = pow(hs(i + 31.0), 6.0) * 3.2 + 0.16; return b * smoothstep(0.34, 0.0, r); }
void sky() {
	vec3 n = normalize(EYEDIR); vec3 c = sky_at(n); float m = dot(n, g_sun_dir);
	if (!AT_CUBEMAP_PASS) {
		if (g_night > 0.02 && n.y > 0.0) { float mw = pow(max(0.0, 1.0 - abs(dot(n, normalize(vec3(0.52, 0.42, -0.74))))), 7.0); float e = smoothstep(0.0, 0.30, n.y) * g_night;
			c += (vec3(0.86, 0.93, 1.1) * e * 0.15 * (star(n, 150.0, 0.050) + star(n.zxy, 95.0, 0.02) * 1.5 + star(n.yzx, 260.0, 0.05 + 0.16 * mw) * 0.35) * (1.0 - smoothstep(0.985, 0.9995, m)) + vec3(0.5, 0.6, 0.85) * e * mw * 0.0032) * g_ex; }
		c += g_sun_col * g_sun_k * (smoothstep(0.99996 - g_night * 0.00003, 0.99999 - g_night * 0.00003, m) * mix(90.0, 34.0 * (0.72 + 0.5 * hs(floor(n * 900.0)) * 0.4), g_night) + pow(max(m, 0.0), 1800.0) * 1.4 + pow(max(m, 0.0), 90.0) * 0.05) * smoothstep(-0.02, 0.01, n.y);
	}
	if (bank.x > 0.01 && n.y > 0.05 && POSITION.y < 9000.0) { vec2 h = (n.xz * ((9600.0 - max(POSITION.y, 0.0)) / n.y) + POSITION.xz) / 34000.0; float ci = texture(t_ci, h).r * smoothstep(0.05, 0.22, n.y) * bank.x * 0.62;      // thin streaks high up
		c = mix(c, g_sun_c * (0.30 + 0.9 * pow(max(m, 0.0), 5.0)) + sky_at(n) * 0.55, ci); }
	if (bank.x > 0.01 && n.y < 0.56) { float el = asin(clamp(n.y, -1.0, 1.0)) * 57.2958 + max(POSITION.y, 0.0) * 0.00125, v = 1.0 - (el + 1.0) / 31.0;
		if (v > 0.002 && v < 0.998) { vec2 q = vec2(atan(n.z, n.x) * 0.15915494 + 0.75 - g_sky_turn, v); vec4 b = mix(textureLod(t_b0, q, 0.0), textureLod(t_b1, q, 0.0), bank_k); float al = b.a * bank.x * smoothstep(bank.y - 0.05, bank.y + 0.05, b.b);
			if (al > 0.004) { float h = el * 0.0174 * b.b * 100000.0 / 9000.0; vec3 hz = sky_at(normalize(vec3(n.x, 0.03, n.z)));
				vec3 k = g_sun_c * b.r * b.r * (0.34 + 1.2 * pow(max(m, 0.0), 6.0) + 3.0 * pow(max(m, 0.0), 60.0)) + (sky_at(vec3(0.0, 1.0, 0.0)) * 0.95 + hz * 0.22) * b.g * b.g * 0.8;
				float f = exp(-b.b * (0.38 + 1.25 * exp(-max(h, 0.0) * 5.0))); c = mix(c, mix(hz * 0.97, k, f), al); } } }
	float ft = n.y < -0.0005 ? 0.0 : fog_t(n * min(9e5, g_fog.y * 8.0 / max(n.y, 0.001)), POSITION.y); if (g_fog.x <= 0.0) ft = 1.0;
	COLOR = mix(g_fog_c, c, ft);
	COLOR = web3(COLOR);
}

shader_type sky;
#define WEB_SKY
#include "res://shaders/web.gdshaderinc"
// The sky dome of the browser game (gfx.js): the baked sky picture, the sun's disc and glow, stars at night, and the weather's fog near the horizon.
#include "air.gdshaderinc"
uniform float tick = 0.0;      // changed whenever the light changes, so the engine takes a new picture of the sky for reflections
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
	float ft = n.y < -0.0005 ? 0.0 : fog_t(n * min(9e5, g_fog.y * 8.0 / max(n.y, 0.001)), POSITION.y); if (g_fog.x <= 0.0) ft = 1.0;
	COLOR = mix(g_fog_c, c, ft);
	COLOR = web3(COLOR);
}

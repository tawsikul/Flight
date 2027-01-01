shader_type spatial;
render_mode cull_back, fog_disabled, ambient_light_disabled;
#include "res://shaders/web.gdshaderinc"
#include "air.gdshaderinc"
// Houses over the real Earth (the "blocks" shader in globe.js). Every house has a wall of its own, windows of its own size with frames,
// sills and curtains, now and then a balcony, and in some streets shops on the ground floor. Nothing of that is built: it is worked out
// from the metres along the wall and up it. Not here yet: the close-up plaster, brick and concrete surfaces.
uniform sampler2D u_detail : repeat_enable;
uniform float u_snow = 0.0;
uniform float night = 0.0;
varying vec3 wp;
varying vec2 vw;
varying vec3 n0;
varying vec4 vc;
float h1(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; vec2 d = w.xz - CAMERA_POSITION_WORLD.xz; VERTEX.y -= dot(d, d) / 12742000.0;
	wp = vec3(w.x, VERTEX.y, w.z); vw = UV; n0 = NORMAL; vc = COLOR;
}
void fragment() {
	float dist = length(wp - CAMERA_POSITION_WORLD), roof = step(0.5, vc.a); vec3 c = pow(vc.rgb, vec3(2.2)); float g_win = 0.0, g_gls = 0.0, g_shop = 0.0; vec2 g_id = vec2(0.0);
	vec3 dt = texture(u_detail, roof > 0.5 ? wp.xz / 9.0 : vec2(vw.x / 11.0, vw.y / 9.0)).rgb; c *= 0.80 + 0.40 * mix(0.5, dt.r, 1.0 - smoothstep(200.0, 900.0, dist));
	float hid = h1(floor(vc.rg * 251.0)), hi2 = h1(floor(vc.gb * 251.0) + 7.0), g_near = 1.0 - smoothstep(150.0, 330.0, dist);
	if (g_near > 0.01 && roof < 0.5 && hid > 0.46 && hid < 0.64) c = mix(c, c * vec3(1.16, 0.86, 0.72), g_near);
	if (roof < 0.5) {
		float wd = mix(2.5, 3.9, hi2); vec2 q = vw / vec2(wd, 3.2); g_id = floor(q); vec2 g = fract(q) - 0.5, f = abs(g), aa = fwidth(q) + 0.0008; float k = 1.0 - smoothstep(180.0, 900.0, dist), r = h1(g_id + hid * 31.0), r2 = h1(g_id * 1.7 + hid * 11.0);
		vec2 hs = vec2(mix(0.20, 0.36, h1(vec2(hid, 3.0))), mix(0.21, 0.30, h1(vec2(hid, 5.0))));
		bool shop = hi2 > 0.42 && vw.y < 3.15 && vw.y > 0.0; float on = step(0.14, r); if (shop) { hs = vec2(0.45, 0.40); on = 1.0; }
		float w = (1.0 - smoothstep(hs.x - aa.x * 0.5, hs.x + aa.x * 0.5, f.x)) * (1.0 - smoothstep(hs.y - aa.y * 0.5, hs.y + aa.y * 0.5, f.y)) * on; g_win = mix(0.24, w, k);
		float fw = min((hs.x - f.x) * wd, (hs.y - f.y) * 3.2); vec3 pane = vec3(0.035, 0.05, 0.062); float curt = step(0.45, r2) * smoothstep(-0.02, 0.02, (r2 - 0.45) * 1.1 - (0.5 + g.y / hs.y * -0.5) * 0.55); pane = mix(pane, vec3(0.30, 0.28, 0.25) * (0.6 + 0.5 * h1(g_id + 3.0)), curt * 0.55);
		if (shop) {
			float ky = vw.y; bool shut = r > 0.55; vec3 sc = r2 < 0.2 ? vec3(0.05, 0.17, 0.11) : r2 < 0.4 ? vec3(0.06, 0.13, 0.27) : r2 < 0.6 ? vec3(0.27, 0.28, 0.28) : r2 < 0.75 ? vec3(0.29, 0.06, 0.045) : r2 < 0.9 ? vec3(0.40, 0.25, 0.06) : vec3(0.08, 0.21, 0.23);
			if (ky > 2.45) { pane = mix(vec3(0.42), sc, 0.80) * 1.15; g_gls = 0.0; } else if (shut) { float s = fract(ky / 0.095); pane = mix(vec3(0.24, 0.255, 0.26), sc * 0.7, step(0.4, h1(g_id + 5.0)) * 0.75) * (0.70 + 0.45 * s); } else { g_gls = 1.0; g_shop = 1.0; pane = vec3(0.05, 0.055, 0.06); }
		} else g_gls = 1.0;
		float fr = (1.0 - smoothstep(0.055, 0.075, fw)) + (shop ? 0.0 : 1.0 - smoothstep(0.02, 0.03, abs(g.x) * wd)); vec3 fc = hid < 0.5 ? vec3(0.62) : hid < 0.8 ? vec3(0.20, 0.13, 0.08) : vec3(0.10, 0.11, 0.12);
		if (!shop || pane.r < 0.06) { pane = mix(pane, fc, clamp(fr, 0.0, 1.0) * g_near); g_gls *= 1.0 - clamp(fr, 0.0, 1.0) * g_near; }
		float sh = smoothstep(hs.y - 0.10, hs.y, g.y) * 0.6 * g_near; pane *= 1.0 - sh;      // the shade of the wall above, on the glass
		c = mix(c, pane, g_win * mix(0.82, 1.0, g_near)); g_gls *= g_win * mix(0.7, 1.0, g_near);
		if (!shop && g_near > 0.01) {
			float sl = step(f.x, hs.x + 0.03) * on; float d1 = (-g.y - hs.y) * 3.2; c = mix(c, vec3(0.50, 0.49, 0.46), g_near * sl * smoothstep(0.0, 0.01, d1) * (1.0 - smoothstep(0.07, 0.08, d1))); c *= 1.0 - g_near * sl * 0.35 * smoothstep(0.08, 0.09, d1) * (1.0 - smoothstep(0.09, 0.30, d1));
			if (hid > 0.30 && hid < 0.62 && vw.y > 3.2 && h1(vec2(g_id.x, hid * 9.0)) > 0.52) {
				float by = (g.y + 0.5) * 3.2; float sb = 1.0 - smoothstep(0.16, 0.17, by); c = mix(c, vec3(0.44, 0.43, 0.40), sb * g_near);
				if (by > 0.17 && by < 1.15 && f.x < 0.47) { float bar = max(1.0 - smoothstep(0.012, 0.022, abs(fract(vw.x / 0.13) - 0.5) * 0.13), 1.0 - smoothstep(0.02, 0.03, abs(by - 1.10))); c = mix(c * 0.80, hid < 0.45 ? vec3(0.05, 0.055, 0.06) : vec3(0.34, 0.35, 0.35), bar * g_near * 0.9); g_gls *= 1.0 - bar * g_near; }
			}
			float pipe = 1.0 - smoothstep(0.05, 0.07, abs(vw.x - floor(vw.x / 14.0 + 0.5) * 14.0 - 1.1)); c = mix(c, vec3(0.33, 0.34, 0.33), pipe * g_near * 0.7 * (1.0 - w));
		}
		float base = 1.0 - smoothstep(0.55, 0.60, vw.y); c = mix(c, c * vec3(0.55, 0.54, 0.52), base * g_near * (1.0 - w)); c *= mix(0.62, 1.0, smoothstep(0.0, 2.6, vw.y)); float drip = texture(u_detail, vec2(vw.x * 0.10, vw.y * 0.012)).g; c *= 1.0 - 0.13 * g_near * smoothstep(0.50, 0.85, drip) * (1.0 - w) * smoothstep(0.0, 6.0, vw.y);
		float rr = h1(g_id + floor(vc.r * 97.0) * 7.0);      // lit windows at night
		EMISSION = mix(vec3(1.0, 0.70, 0.38), vec3(1.0, 0.90, 0.72), step(0.5, h1(g_id + 9.0))) * night * g_win * step(0.55, mix(max(rr, g_shop * 0.9), 0.62, smoothstep(500.0, 900.0, dist))) * (0.24 - 0.08 * g_shop) * (0.55 + 0.45 * fract(rr * 7.3)) * mix(1.0, g_gls * (0.55 + 0.45 * smoothstep(-0.4, 0.3, fract(vw.y / 3.2) - 0.5)), g_near) * 6.0;
	} else c = mix(c, vec3(0.78, 0.82, 0.88), u_snow * 0.9);
	ALBEDO = c; ROUGHNESS = mix(0.92, 0.12, g_gls); SPECULAR = mix(0.15, 0.6, g_gls);
	EMISSION += sky_light(ALBEDO, 0.0, ROUGHNESS, normalize(n0), normalize(CAMERA_POSITION_WORLD - wp));
	AIR_ONLY
	WEB_LIT
}
WEB_LIGHT

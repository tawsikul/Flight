// The air between you and what you look at, and the light of the sky: the browser game's own sums (gfx.js SKY_GLSL, FOG_GLSL, HAZE, SHADE_GLSL, FILL).
// The values are shared by every shader and set by src/air.gd.
global uniform sampler2D g_sky : filter_linear, repeat_enable;
global uniform sampler2D g_cloud : filter_linear, repeat_enable;
global uniform highp sampler2D g_sun_h : filter_linear, repeat_disable;
global uniform float g_sky_turn; global uniform float g_ex; global uniform float g_fill; global uniform float g_night; global uniform float g_sun_k; global uniform float g_mist;
global uniform vec3 g_sun_dir; global uniform vec3 g_sun_e; global uniform vec3 g_sun_col; global uniform vec3 g_sun_c; global uniform vec3 g_fog_c; global uniform vec3 g_amb_up; global uniform vec3 g_amb_dn;
global uniform vec4 g_haze; global uniform vec4 g_fog; global uniform vec4 g_cloud_p; global uniform vec4 g_sun_hp; global uniform vec4 g_cam;      // g_cam.x: the height of the ground under the camera
// the colour of the sky in a direction
vec3 sky_at(vec3 d) { float v = d.y >= 0.0 ? 0.5 + 0.5 * sqrt(d.y) : 0.5 - 0.5 * sqrt(-d.y); return textureLod(g_sky, vec2(atan(d.z, d.x) * 0.15915494 + 0.5 - g_sky_turn, clamp(v, 0.004, 0.996)), 0.0).rgb * g_ex; }
// how much light gets through fog that thins out with height
float fog_t(vec3 rel, float cam_y) { if (g_fog.x <= 0.0) return 1.0; float a = max(cam_y, 0.0) / g_fog.y, k = rel.y / g_fog.y; float s = abs(k) < 0.001 ? exp(-a) : (exp(-min(a, 60.0)) - exp(-clamp(a + k, -20.0, 60.0))) / k; return exp(-g_fog.x * length(rel) * max(s, 0.0)); }
float hg_phase(float m, float g) { float q = 1.0 + g * g - 2.0 * g * m; return (1.0 - g * g) / (q * sqrt(q)); }
// haze, morning mist and fog on the way from the eye to a spot (rel = spot - eye): what is left of the spot's own light, and the light the air adds
void air(vec3 rel, float cam_y, out vec3 thr, out vec3 add) {
	float dist = length(rel); vec3 d = rel / max(dist, 0.001); float k = rel.y / g_haze.y;
	float tau = g_haze.x * dist * exp(-max(cam_y, 0.0) / g_haze.y) * (abs(k) < 0.001 ? 1.0 : (1.0 - exp(-k)) / k) + dist * 3.5e-6;
	vec3 through = exp(-tau * vec3(0.82, 1.0, 1.22)); vec3 h = sky_at(normalize(vec3(d.x, max(d.y, 0.0) * 0.6 + 0.015 + g_haze.z, d.z)));
	float mu = dot(d, g_sun_dir); vec3 sc = g_sun_e * 0.07955;
	// the sun's own light caught in the haze: a glow round the sun (the browser game's sunbeam pass, without its shadows)
	thr = through; add = h * (1.0 - through) + sc * (mix(0.34, 0.62, smoothstep(0.08, 0.30, g_sun_dir.y)) * (hg_phase(mu, 0.74) * 0.8 + 0.25) * (1.0 - exp(-g_haze.x * exp(-max(cam_y, 0.0) / g_haze.y) * min(dist, 16000.0))));
	// mist lying in the low places, some twenty metres deep (the browser game walks through it step by step; here it is one sum over flat ground)
	if (g_mist > 0.0) { float e_up = max(cam_y - g_cam.x, 0.0), p_up = max(e_up + rel.y, 0.0), km = (p_up - e_up) / 26.0; float f = abs(km) < 0.001 ? exp(-min(e_up / 26.0, 60.0)) : (exp(-min(e_up / 26.0, 60.0)) - exp(-min(p_up / 26.0, 60.0))) / km;
		float tm = exp(-g_mist * 0.40 * smoothstep(420.0, 40.0, g_cam.x) * min(dist, 9000.0) * max(f, 0.0)); thr *= tm; add = add * tm + (sc * (hg_phase(mu, 0.62) * 0.8 + 0.28) + g_amb_up * 0.3183) * (1.0 - tm); }
	float ft = fog_t(rel, cam_y); thr *= ft; add = add * ft + g_fog_c * (1.0 - ft);
}
// for shaders that keep the engine's own light: only the air in between. Put it last in fragment().
#define AIR_ONLY { vec3 a_wq = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz; vec3 a_thr, a_add; air(a_wq - CAMERA_POSITION_WORLD, CAMERA_POSITION_WORLD.y, a_thr, a_add); ALBEDO *= a_thr; EMISSION = EMISSION * a_thr + a_add; }
// the sun behind a cloud or behind a mountain: 1 in full sun
float cloud_shade(vec3 wp) {
	vec2 p = wp.xz + g_sun_dir.xz / max(g_sun_dir.y, 0.15) * (1700.0 - wp.y); float r = 1.0;
	if (g_sun_hp.x > 0.0) { vec2 q = wp.xz / g_sun_hp.x; if (max(abs(q.x), abs(q.y)) < 0.499) r = smoothstep(-9.0, 16.0, wp.y - texture(g_sun_h, q + 0.5).r); }
	return r * (1.0 - g_cloud_p.w * smoothstep(0.22, 0.62, texture(g_cloud, (p + g_cloud_p.xy) * g_cloud_p.z).r) * step(wp.y, 1700.0));
}
// light in the shade: a clear sky fills shadows to about a quarter of full sun, and only slightly blue
vec3 sky_fill(vec3 c) { float l = dot(c, vec3(0.2126, 0.7152, 0.0722)); return mix(vec3(l), c, 0.4) * vec3(1.03, 1.0, 0.98) * g_fill; }
// the soft light from sky and ground on a face that looks this way (world normal): what leaves a white face
vec3 soft_light(vec3 n) { return sky_fill(mix(g_amb_dn, g_amb_up, clamp(n.y * 0.5 + 0.5, 0.0, 1.0))) * 0.3183; }
// all the light that is not the sun itself, for a surface of any kind: the soft light of sky and ground, and the sky mirrored in it.
// alb: its colour, nw: the way it faces, v: the way to the eye (both in the world). For shaders with ambient_light_disabled; goes into EMISSION before AIR_ONLY
vec3 sky_light(vec3 alb, float metal, float ro, vec3 nw, vec3 v) {
	float nv = clamp(dot(nw, v), 0.0, 1.0); vec3 r = reflect(-v, nw); vec4 q = ro * vec4(-1.0, -0.0275, -0.572, 0.022) + vec4(1.0, 0.0425, 1.04, -0.04); float a4 = min(q.x * q.x, exp2(-9.28 * nv)) * q.x + q.y; vec2 ab = vec2(-1.04, 1.04) * a4 + q.zw;
	vec3 rad = mix(sky_at(r), mix(g_amb_dn, g_amb_up, clamp(r.y * 0.5 + 0.5, 0.0, 1.0)) * 0.3183, smoothstep(0.05, 0.45, ro));
	return alb * (1.0 - metal) * soft_light(nw) + rad * (mix(vec3(0.04), alb, metal) * ab.x + ab.y);
}
// the same, with the shade baked into the corners: 1 open to the sky, 0 deep in a crease
vec3 sky_light_ao(vec3 alb, float metal, float ro, vec3 nw, vec3 v, float ao) {
	if (ao > 0.995) return sky_light(alb, metal, ro, nw, v);
	float nv = clamp(dot(nw, v), 0.0, 1.0); vec3 full = sky_light(alb, metal, ro, nw, v), dif = alb * (1.0 - metal) * soft_light(nw);
	return dif * ao + (full - dif) * clamp(pow(nv + ao, exp2(-16.0 * ro - 1.0)) - 1.0 + ao, 0.0, 1.0);
}

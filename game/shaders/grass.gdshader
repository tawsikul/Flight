shader_type spatial;
render_mode cull_disabled, specular_disabled, fog_disabled, ambient_light_disabled;
#include "res://shaders/web.gdshaderinc"
// Real blades of grass round you when you are low (scenery.js): no pictures, so nothing to cut out. Tiles of 12 x 12 tufts, eight blades each; every tuft finds its
// own place, size and lean from where it stands, so the same grass is there when you come back. u_pat: [ground height, how much grass] every metre round you.
#include "air.gdshaderinc"
uniform sampler2D u_detail : repeat_enable, filter_linear_mipmap;
uniform sampler2D u_pat : filter_nearest, repeat_disable;
uniform float u_range = 26.4; uniform float u_snow = 0.0; uniform vec3 u_eye; uniform vec2 u_mid; uniform vec4 u_wash = vec4(0.0);      // u_wash: where a propeller or jet blows (x, z), how wide, how strong
const float GS = 0.4;
varying vec3 gc; varying float shade; varying vec3 nw; varying vec3 wpos;
vec2 pat(vec2 p) { vec2 f = fract(p); ivec2 i = ivec2(floor(p)); ivec2 a = i & ivec2(63), b = (i + ivec2(1)) & ivec2(63); return mix(mix(texelFetch(u_pat, a, 0).rg, texelFetch(u_pat, ivec2(b.x, a.y), 0).rg, f.x), mix(texelFetch(u_pat, ivec2(a.x, b.y), 0).rg, texelFetch(u_pat, b, 0).rg, f.x), f.y); }
void vertex() {
	vec2 c = floor(MODEL_MATRIX[3].xz / GS + 0.5) + UV2; vec2 cm = mod(c, 1021.0); vec4 h = fract(sin(vec4(dot(cm, vec2(12.71, 31.17)), dot(cm, vec2(26.95, 18.33)), dot(cm, vec2(41.92, 37.19)), dot(cm, vec2(7.77, 15.73)))) * 43758.5453); vec2 w = (c + h.xy) * GS;
	vec2 pt = pat(w); float gy = pt.x; vec2 ev = w - u_eye.xz; float dn = length(vec3(ev.x, u_eye.y - gy, ev.y));
	float s = (0.17 + 0.31 * h.z * h.z) * smoothstep(u_range, u_range * 0.38, length(w - u_mid)) * smoothstep(0.2, 0.75, pt.y) * (1.0 - smoothstep(6.0, 18.0, u_eye.y - gy));
	vec3 big = textureLod(u_detail, w / 610.0, 0.0).rgb, mid = textureLod(u_detail, w / 47.0, 0.0).rgb; float mix_n = smoothstep(0.42, 0.58, big.r * 0.6 + mid.g * 0.4);
	s *= mix(1.0, 0.55, smoothstep(0.50, 0.66, mid.b * 0.62 + big.b * 0.38)) * (1.0 - u_snow * 0.62);
	float an = h.w * 6.283; vec2 rt = vec2(cos(an) * VERTEX.x - sin(an) * VERTEX.z, sin(an) * VERTEX.x + cos(an) * VERTEX.z), ld = vec2(cos(an) * NORMAL.x - sin(an) * NORMAL.z, sin(an) * NORMAL.x + cos(an) * NORMAL.z); float t = VERTEX.y, H = s * UV.x;
	float gust = sin(TIME * 1.7 + w.x * 0.31 + w.y * 0.22) + 0.45 * sin(TIME * 3.9 + w.x * 0.9 - w.y * 0.7); vec2 vd = normalize(ev + 1e-4), sd = normalize(vec2(-ld.y, ld.x) * 0.55 + vec2(-vd.y, vd.x) * 0.85);
	vec2 blow = vec2(0.0); if (u_wash.w > 0.01) { vec2 e = w - u_wash.xy; float q = dot(e, e) / (u_wash.z * u_wash.z); blow = e / max(length(e), 0.5) * u_wash.w * exp(-q * 1.6) * (1.0 + 0.45 * sin(TIME * 23.0 + w.x * 3.1)); }
	vec2 xz = w + rt + (ld * (0.18 + 0.55 * UV.y) + vec2(0.10, 0.05) * (1.1 + gust) + blow * 1.5) * H * t * t + sd * NORMAL.y * 0.0080 * (1.0 + dn * 0.09) * step(0.001, s);
	wpos = vec3(xz.x, gy - 0.015 + H * t * (1.0 - 0.14 * t), xz.y);
	vec3 gr = mix(vec3(0.112, 0.150, 0.044), vec3(0.190, 0.196, 0.075), mix_n) * (0.78 + 0.44 * big.g); gr = mix(gr, mix(vec3(0.17, 0.17, 0.065), vec3(0.23, 0.19, 0.10), mix_n), 0.30) * 1.16; float dry = step(0.86, fract(UV.x * 7.3 + h.z * 3.1)); gr = mix(gr * vec3(0.92, 1.04, 0.9), vec3(0.30, 0.25, 0.12), dry * 0.75);
	gc = mix(gr * (0.72 + 0.6 * fract(UV.y * 5.1 + h.x)) * mix(0.38, 1.42, t), vec3(0.75, 0.8, 0.87), u_snow * (0.35 + 0.6 * t)); nw = normalize(vec3(ld.x * 0.45, 1.0, ld.y * 0.45));
	shade = cloud_shade(wpos); VERTEX = (inverse(MODEL_MATRIX) * vec4(wpos, 1.0)).xyz; NORMAL = nw;
}
void fragment() {
	vec3 n = normalize(nw); NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz); vec3 thr, add; air(wpos - CAMERA_POSITION_WORLD, CAMERA_POSITION_WORLD.y, thr, add);
	ALBEDO = gc * thr; EMISSION = gc * thr * soft_light(n) + add; ROUGHNESS = 1.0;
	WEB_LIT
}
void light() {
	if (LIGHT_IS_DIRECTIONAL) { float bk = pow(clamp(dot(VIEW, -LIGHT), 0.0, 1.0), 3.0), wr = clamp(0.5 - dot(NORMAL, LIGHT), 0.0, 1.0);
		WEB_DIFFUSE(g_sun_e * (ATTENUATION * shade * 0.3183) * (clamp(dot(NORMAL, LIGHT), 0.0, 1.0) + vec3(1.15, 1.2, 0.55) * (bk * 0.62 + wr * 0.20) * 2.0)); }
	else WEB_DIFFUSE(clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI);
}

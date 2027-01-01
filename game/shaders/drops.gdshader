shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
#include "res://shaders/web.gdshaderinc"
// What falls (weather.js): one box of drops that moves with you. Each drop is a short streak along the way it passes the camera (rain) or a soft
// dot that wanders (snow); never thinner than a dot and a half on the screen, fading out at the edge of the box and right in front of your eyes.
#include "air.gdshaderinc"
uniform vec3 u_off; uniform vec3 u_run; uniform float u_kind = 0.0; uniform float u_amt = 0.0; uniform float u_in = 0.3; uniform float u_pix = 0.0008;
const float BOX = 22.0;
varying float a; varying vec2 q;
void vertex() {
	vec4 sd = INSTANCE_CUSTOM; vec3 p = (fract(sd.xyz + u_off) - 0.5) * BOX;
	if (u_kind > 0.5) p += vec3(sin(TIME * 1.3 + sd.w * 40.0), 0.0, cos(TIME * 1.1 + sd.w * 63.0)) * 0.35;
	vec3 run = u_run; float L = length(run); float rad = u_kind > 0.5 ? 0.013 + 0.020 * sd.w : 0.0021; vec3 dir = L > 1e-4 ? run / L : vec3(0.0, -1.0, 0.0); vec3 al = dir * max(L, rad * 2.0);
	vec3 sd2 = cross(dir, normalize(p)); float sl = length(sd2); sd2 = sl > 1e-3 ? sd2 / sl : vec3(1.0, 0.0, 0.0); float d = length(p); float px = d * max(0.00085, u_pix), w = max(rad, px);
	vec3 c = p + al * (VERTEX.y - 0.5) + sd2 * VERTEX.x * w; q = vec2(VERTEX.x, VERTEX.y * 2.0 - 1.0);
	a = (u_kind > 0.5 ? 0.95 : 1.0) * pow(rad / w, u_kind > 0.5 ? 0.55 : 0.7) * smoothstep(BOX / 2.0, BOX / 2.0 - 5.0, d) * smoothstep(u_in, u_in + 1.2, d); a *= u_kind > 0.5 ? 1.0 : 1.0 / (1.0 + L * 0.6);
	POSITION = a <= 0.0 ? vec4(2.0, 2.0, 2.0, 1.0) : PROJECTION_MATRIX * vec4(mat3(VIEW_MATRIX) * c, 1.0);
}
void fragment() {
	float k = u_kind > 0.5 ? smoothstep(1.0, 0.35, length(q)) : (1.0 - q.x * q.x) * (1.0 - q.y * q.y);
	ALBEDO = g_fog_c * (u_kind > 0.5 ? 1.9 : 2.3); ALPHA = a * k * u_amt;
	ALBEDO = web3(ALBEDO);
}

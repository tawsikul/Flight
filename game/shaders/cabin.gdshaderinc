// The inside of an airliner's cabin (cabmat.js): every corner carries a number that says cloth, leather, wood and so on. The light comes from the strips in the
// ceiling, the lamps along the walls and through the windows; the sun really falls through each window, so its spots wander over the seats when the plane turns.
// The cabin stays at the middle of the world, where numbers are exact: g_cab says how the eyes look at it.
// PORT: seen from outside, only what lies behind the open front door is drawn, just in front of the hull. OUTER: the front door's own inner side, which also hangs outside.
#include "res://shaders/web.gdshaderinc"
global uniform mat4 g_cab;
uniform float u_lit = 1.0; uniform float u_split = 99.0; uniform float u_dim = 1.0; uniform float u_belt = 1.0; uniform float u_out = 0.0; uniform vec3 u_eye; uniform vec3 u_sun; uniform vec3 u_sunc; uniform vec3 u_mood = vec3(1.0, 0.96, 0.9); uniform vec3 u_wash = vec3(1.0, 0.9, 0.78); uniform vec3 u_rdir;
uniform vec4 u_a[2]; uniform vec4 u_b[2]; uniform vec4 u_z[2]; uniform vec4 u_len[2]; uniform vec4 u_read; uniform vec4 u_port; uniform vec4 u_porty;
uniform sampler2D u_gr : filter_linear, repeat_enable;      // a small picture of random dots
varying float k_k; varying vec3 k_o; varying vec3 k_p; varying vec3 k_q;
vec3 lin(vec3 c) { return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c)); }
float nz(vec3 p) { vec3 i = floor(p), f = p - i; f = f * f * (3.0 - 2.0 * f); vec2 u = (i.xy + f.xy + 0.5 + i.z * vec2(17.0, 37.0)) / 64.0; return mix(textureLod(u_gr, u, 0.0).r, textureLod(u_gr, u + vec2(17.0, 37.0) / 64.0, 0.0).r, f.z); }
// is there a window where this ray leaves through the wall? soft: how blurred its edge is
float pane2(vec3 q, vec4 B, vec4 Z, vec2 L, float wy, float soft) { if (q.z < L.x || q.z > L.y) return 0.0; vec4 dz = abs(vec4(q.z) - Z); if (min(min(dz.x, dz.y), min(dz.z, dz.w)) < 1.0) return 0.0; float a = (fract((q.z - B.z) / B.y + 0.5) - 0.5) * B.y, b = q.y - wy; float r = pow(pow(abs(a) / 0.135, 3.0) + pow(abs(b) / 0.195, 3.0), 0.3333); return 1.0 - smoothstep(1.0 - soft, 1.0 + soft, r); }
#ifdef MAN
// a passenger: clothes, skin and hair from one picture; INSTANCE_CUSTOM: the colour of the shirt, and where in the breath he or she is
uniform sampler2D u_pax : source_color, filter_linear_mipmap_anisotropic; varying vec3 k_tint; varying vec4 k_part;
#endif
void vertex() {
#ifdef MAN
	float ph = INSTANCE_CUSTOM.a * 40.0; VERTEX.yz += vec2(0.0022, -0.0018) * sin(TIME * (1.2 + 0.4 * INSTANCE_CUSTOM.a) + ph) * smoothstep(-0.62, -0.30, VERTEX.y);      // breathing
	{ float a = (0.16 * sin(TIME * 0.21 + ph) + 0.10 * sin(TIME * 0.37 + ph * 1.7)) * smoothstep(-0.24, -0.10, VERTEX.y), ca = cos(a), sa = sin(a); vec2 q = VERTEX.xz - vec2(0.0, 0.10); VERTEX.xz = vec2(ca * q.x + sa * q.y, ca * q.y - sa * q.x) + vec2(0.0, 0.10); NORMAL.xz = vec2(ca * NORMAL.x + sa * NORMAL.z, ca * NORMAL.z - sa * NORMAL.x); }
	k_tint = INSTANCE_CUSTOM.rgb; k_part = COLOR; COLOR.a = COLOR.b > 0.5 ? 0.03 : 0.1;
#endif
	k_k = COLOR.a * 15.9375; k_o = VERTEX; k_p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; k_q = mat3(MODEL_MATRIX) * NORMAL;
	MODELVIEW_MATRIX = g_cab * MODEL_MATRIX; MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
}
void fragment() {
	int k = int(k_k); vec3 p = k_p;
#ifdef PORT
	float pt = (u_port.x - u_eye.x) / (p.x - u_eye.x); vec3 pq = mix(u_eye, p, pt); if (u_eye.x > u_port.x || pt < 0.0 || pt > 1.0 || abs(pq.z - u_port.y) > u_port.z || pq.y < u_porty.x || pq.y > u_porty.y) discard;
	{ float dp = distance(p, u_eye), dq = dp * pt; vec4 e = g_cab * vec4(u_eye + (p - u_eye) / dp * max(0.06, dq - 0.45 + (dp - dq) * 0.004), 1.0); vec4 cq = PROJECTION_MATRIX * e; float dn = cq.z / cq.w;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		dn = dn * 0.5 + 0.5;
#endif
		DEPTH = dn; }
#endif
#ifdef MAN
	vec4 tx = raw4(texture(u_pax, UV)); if (k_part.g > 0.5 && tx.a < 0.28) discard; vec3 mc = tx.rgb * mix(vec3(1.0), k_tint * 1.3, k_part.r * clamp((0.99 - tx.a) * 2.1, 0.0, 1.0));
	mc *= mix(vec3(0.10, 0.08, 0.07), vec3(1.0), k_part.a);      // the head under the hair
	vec3 c = mc, n =
#else
	vec3 c = lin(COLOR.rgb), n =
#endif
		 normalize(k_q); if (!FRONT_FACING) n = -n; bool up = p.y > u_split && p.z > -24.09; vec4 A = up ? u_a[1] : u_a[0], B = up ? u_b[1] : u_b[0], Z = up ? u_z[1] : u_z[0]; vec2 LN = up ? u_len[1].xy : u_len[0].xy; vec3 o;
	if (k == 6) o = c * mix(vec3(1.0), u_mood, 0.7) * (1.7 * u_lit * u_dim * u_dim + 0.05) + c * g_amb_up * 0.1;
	else if (k == 12) o = c * (u_belt * 1.5 * u_lit + 0.05) + c * g_amb_up * 0.05;
	else if (k == 14) o = c * (1.4 * u_lit + 0.04);
	else {
		float h = p.y - A.x, dist = length(p - u_eye), fa = clamp(1.0 - dist / 4.5, 0.0, 1.0), nr = clamp(1.0 - dist / 1.6, 0.0, 1.0); vec3 v = (p - u_eye) / max(dist, 1e-4); float ro = 0.5, f0 = 0.04, sh = 0.0, gl = 0.35;
		if (k == 1) { float w = sin(k_o.x * 1150.0) * sin((k_o.y + k_o.z) * 1150.0); c *= 0.90 + 0.13 * nz(k_o * 70.0) + 0.10 * w * nr; c *= 0.95 + 0.08 * nz(k_o * 9.0); gl = 0.0; sh = 0.22; }
		else if (k == 2) { float g = nz(k_o * 210.0); c *= 0.93 + 0.10 * g * fa + 0.05 * nz(k_o * 14.0); n = normalize(n + (vec3(g, nz(k_o.zxy * 230.0), nz(k_o.yzx * 190.0)) - 0.5) * 0.16 * fa); ro = 0.42; gl = 0.55; }
		else if (k == 3) { float g = nz(p * 130.0), s = smoothstep(0.42, 0.5, abs(fract(p.x * 2.6 + 0.18 * sin(p.z * 5.2)) - 0.5)); vec2 m = fract(p.xz * vec2(5.2) + vec2(0.0, step(0.5, fract(p.x * 2.6)) * 0.5)) - 0.5; float dot1 = 1.0 - smoothstep(0.07, 0.10, length(m)); c *= 0.74 + 0.42 * g * (0.35 + 0.65 * fa) + 0.10 * nz(p * 6.0); c *= 1.0 + 0.45 * dot1 + 0.22 * s; gl = 0.0; }
		else if (k == 4) { vec3 q = k_o * vec3(1.7, 34.0, 34.0); float w = nz(k_o * vec3(0.9, 4.0, 4.0)), g = nz(q + 3.0 * w), g2 = nz(k_o * vec3(5.0, 190.0, 190.0)); c *= 0.80 + 0.20 * g + 0.12 * (g2 - 0.5) * (0.4 + 0.6 * fa) + 0.12 * (w - 0.5); c *= 1.0 - 0.16 * smoothstep(0.62, 0.78, nz(vec3(k_o.x * 3.0, k_o.y * 95.0, k_o.z * 95.0))) * fa; ro = 0.16; gl = 0.9; }
		else if (k == 5) { c *= 0.93 + 0.09 * nz(vec3(k_o.x * 30.0, k_o.y * 900.0, k_o.z * 30.0)) * fa + 0.03; ro = 0.30; f0 = 0.55; gl = 1.0; }
		else if (k == 7) { ro = 0.05; f0 = 0.05; gl = 1.2; } else if (k == 8) { ro = 0.18; gl = 0.8; }
		else if (k == 9) { c *= 0.86 + 0.16 * nz(k_o * vec3(60.0, 8.0, 60.0)); float w = sin(k_o.x * 900.0) * sin(k_o.y * 900.0); c *= 1.0 + 0.07 * w * nr; gl = 0.0; sh = 0.3; }
		else if (k == 10) { vec2 q = fract(p.xz / 0.30); float e = min(min(q.x, 1.0 - q.x), min(q.y, 1.0 - q.y)) * 0.30; c *= mix(0.80, 1.0, smoothstep(0.001, 0.003 + fwidth(e), e)) * (0.92 + 0.12 * nz(p * 90.0) + 0.05 * nz(p * 11.0)); ro = 0.35; gl = 0.5; }
		else if (k == 11) { ro = 0.02; f0 = 0.8; gl = 1.0; }
		else if (k == 13) { float g = nz(k_o * 7.0 + 3.0 * nz(k_o * 3.0)); c *= 0.84 + 0.22 * smoothstep(0.42, 0.5, g) - 0.16 * (1.0 - smoothstep(0.0, 0.05, abs(g - 0.5))); ro = 0.10; gl = 1.0; }
		else { c *= 0.965 + 0.05 * nz(k_o * 160.0) * fa + 0.02 * nz(k_o * 5.0); ro = 0.45; gl = 0.30; }
		// the strips in the ceiling over both aisles, the lamps under the lockers, and the ones that shine up at the ceiling
		float El = 0.0, Ew = 0.0, hi = smoothstep(1.45, 2.0, h);
		for (int i = 0; i < 2; i++) { float s = i == 0 ? -1.0 : 1.0; vec2 a = vec2(s * A.z, A.y - 0.03) - p.xy; float r = length(a) + 1e-3; El += max(0.0, dot(n.xy, a) / r * 0.82 + 0.18) / (0.62 + r);
			a = vec2(s * (B.x - 0.24), A.x + 1.70) - p.xy; r = length(a) + 1e-3; Ew += max(0.0, dot(n.xy, a) / r * 0.85 + 0.10) / (0.30 + r) * 0.34 * (1.0 - hi); a = vec2(s * (B.x - 0.42), A.x + 2.12) - p.xy; r = length(a) + 1e-3; Ew += max(0.0, dot(n.xy, a) / r * 0.8 + 0.2) / (0.34 + r) * 0.36 * hi; }
		float ao = k == 3 ? mix(0.80, 1.0, smoothstep(-0.02, 0.3, h)) : mix(0.36, 1.0, smoothstep(-0.02, 1.02, h)); ao *= 0.90 + 0.10 * n.y;
		vec3 l = (u_mood * (El * 0.74 + 0.15) * ao + u_wash * Ew * mix(0.6, 1.0, ao)) * u_dim * u_lit + vec3(0.012); if (h > 2.05 && n.y < -0.3) l += (u_mood * 0.22 + u_wash * 0.16 + u_mood * 0.05 * smoothstep(2.4, 2.6, h)) * u_dim * u_lit;
		if (u_read.w > 0.5) { vec3 a = u_read.xyz - p; float r = length(a); a /= r; float cone = smoothstep(0.86, 0.97, dot(-a, u_rdir)); l += vec3(1.0, 0.88, 0.70) * cone * max(0.0, dot(n, a)) * 0.85 / (0.25 + r * r) * u_lit; }
		// the day outside, through the windows: soft light from both sides, and the sun itself
		float lo = step(LN.x - 0.6, p.z) * step(p.z, LN.y + 0.6); vec3 day = vec3(0.0); for (int i = 0; i < 2; i++) { float s = i == 0 ? -1.0 : 1.0; vec2 a = vec2(s * (B.x - 0.02), A.w) - p.xy; float r = length(a) + 1e-3; day += g_amb_up * max(0.0, dot(n.xy, a) / r * 0.8 + 0.2) * 0.16 / (0.22 + r) * lo; }
		day *= mix(0.6, 1.0, ao); day += g_amb_up * 0.012; float sd = sign(u_sun.x), nl = dot(n, u_sun); if (nl > 0.0 && abs(u_sun.x) > 0.05) { float t = (sd * (B.x - 0.02) - p.x) / u_sun.x; if (t > 0.02 && t < 3.4) { float w = pane2(p + u_sun * t, B, Z, LN, A.w, 0.06 + 0.07 * t); day += u_sunc * nl * w * (1.0 - smoothstep(1.4, 3.4, t)) * 0.8; } }
#ifdef OUTER
		day += g_amb_up * (0.17 + 0.10 * n.y) * u_out + u_sunc * max(0.0, dot(n, u_sun)) * u_out * 0.8;
#endif
		o = c * (l + day); float nv = max(0.0, -dot(n, v)); o += c * sh * pow(1.0 - nv, 3.0) * (l + day);
		if (gl > 0.0) { vec3 r = reflect(v, n); float F = f0 + (1.0 - f0) * pow(1.0 - nv, 5.0); F *= k == 5 || k == 11 ? 1.0 : (1.0 - ro * 0.55); vec3 tint = k == 5 ? c * 1.6 : vec3(1.0), sp = vec3(0.0);
			if (r.y > 0.03) { float t = max(0.0, (A.y - p.y) / r.y), x = p.x + r.x * t, w = 0.055 + ro * min(t, 3.0) * 0.55; float g = exp(-pow(abs(x - A.z) / w, 2.0)) + exp(-pow(abs(x + A.z) / w, 2.0)); sp += (u_mood * g * 1.9 * (0.10 / (0.05 + w)) + u_mood * 0.30) * u_dim * u_lit; } else sp += u_mood * 0.10 * u_dim * u_lit;
			if (k == 11) { float m = 0.5 + 0.5 * r.y; sp = (u_mood * mix(0.30, 0.62, smoothstep(0.35, 0.75, m)) + u_mood * 0.5 * exp(-pow(abs(m - 0.93) / 0.05, 2.0))) * u_dim * u_lit + g_amb_up * 0.10; } else if (abs(r.x) > 0.05) { float s = sign(r.x), t = (s * B.x - p.x) / r.x; if (t > 0.0 && t < 9.0) sp += g_amb_up * 0.55 * pane2(p + r * t, B, Z, LN, A.w, 0.10 + ro * 1.4) * 0.8 * exp(-ro * 2.0); }
			o += sp * F * gl * tint * mix(0.35, 1.0, ao); }
	}
	ALBEDO = o;
	ALBEDO = web3(ALBEDO);
}

// The web page is drawn by another part of the engine ("compatibility"). It differs in four ways, and this file makes up for them, so the web looks like the apps:
// 1. it hands over pictures without undoing their gamma: every colour picture is read through raw4;
// 2. it undoes the gamma of ALBEDO, EMISSION and the sky's COLOR itself;
// 3. it adds the light of the sun (because the sun throws shadows) as a second picture on top of the FINISHED first one, after the film curve, which makes everything in
//    the sun far too bright: so the film curve is done here, and the sun adds exactly the difference it makes (w_add);
// 4. it has no spare picture of the screen without copying it: the last touches (film.gdshader) are done here too, only the dark corners are laid over by main.gd.
// On the apps (iPad, phone, PC) nothing here does anything.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define WEB
global uniform vec4 g_tone;      // exposure, 1 / white, 1 when the sun throws shadows
vec3 raw3(vec3 c) { return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c)); }
vec4 raw4(vec4 c) { return vec4(raw3(c.rgb), c.a); }
vec3 w_enc(vec3 c) { c = max(c, vec3(0.0)); return mix(c * 12.92, 1.055 * pow(c, vec3(0.4166667)) - 0.055, step(vec3(0.0031308), c)); }
vec3 w_film(vec3 c) {
	c *= g_tone.x * 1.8; c = vec3(dot(c, vec3(0.59719, 0.35458, 0.04823)), dot(c, vec3(0.07600, 0.90834, 0.01566)), dot(c, vec3(0.02840, 0.13383, 0.83777)));
	c = (c * (c + 0.0245786) - 0.000090537) / (c * (0.983729 * c + 0.432951) + 0.238081);
	c = clamp(vec3(dot(c, vec3(1.60475, -0.53108, -0.07367)), dot(c, vec3(-0.10208, 1.10813, -0.00605)), dot(c, vec3(-0.00327, -0.07276, 1.07602))) * g_tone.y, 0.0, 1.0);
	float l = dot(c, vec3(0.2126, 0.7152, 0.0722)); c = mix(vec3(l), c, 1.12); c *= mix(vec3(0.975, 0.995, 1.035), vec3(1.03, 1.004, 0.965), smoothstep(0.15, 0.75, l));
	c = clamp(c, 0.0, 1.0); return mix(c, c * c * (3.0 - 2.0 * c), 0.12);
}
vec3 web3(vec3 c) { return w_enc(w_film(c)); }      // the last colour on the screen
#ifndef WEB_SKY
varying vec3 w_base;
vec3 w_add(vec3 l, bool sun) {
	vec3 a = w_film(w_base), b = w_film(w_base + l); if (sun && g_tone.z > 0.5) return raw3(max(w_enc(b) - w_enc(a), vec3(0.0)));
	return max(b - a, vec3(0.0));
}
vec3 w_std(vec3 alb, float metal, float ro, float sp, vec3 n, vec3 v, vec3 l) {      // matt and shiny, like the engine's own light
	float nl = clamp(dot(n, l), 0.0, 1.0); if (nl <= 0.0) return vec3(0.0); vec3 h = normalize(l + v); float nv = max(abs(dot(n, v)), 1e-4), nh = clamp(dot(n, h), 0.0, 1.0), lh = clamp(dot(l, h), 0.0, 1.0);
	float a = max(ro * ro, 0.002), a2 = a * a, d = (nh * a2 - nh) * nh + 1.0, D = a2 / (PI * d * d), G = 0.5 / mix(2.0 * nl * nv, nl + nv, a), f5 = pow(1.0 - lh, 5.0);
	vec3 f0 = mix(vec3(0.16 * sp * sp), alb, metal); return nl * (alb * (1.0 - metal) / PI + D * G * (f0 + (clamp(50.0 * f0.g, metal, 1.0) - f0) * f5));
}
#define WEB_LIT { w_base = EMISSION; ALBEDO = w_enc(ALBEDO); EMISSION = web3(EMISSION); }
#define WEB_LIGHT void light() { SPECULAR_LIGHT += w_add(w_std(ALBEDO, METALLIC, ROUGHNESS, SPECULAR_AMOUNT * 0.5, NORMAL, VIEW, LIGHT) * LIGHT_COLOR * ATTENUATION, LIGHT_IS_DIRECTIONAL); }
#define WEB_DIFFUSE(x) SPECULAR_LIGHT += w_add(ALBEDO * (x), LIGHT_IS_DIRECTIONAL)
#endif
#else
vec4 raw4(vec4 c) { return c; }
vec3 web3(vec3 c) { return c; }
#define WEB_LIT
#define WEB_LIGHT
#define WEB_DIFFUSE(x) DIFFUSE_LIGHT += x
#endif

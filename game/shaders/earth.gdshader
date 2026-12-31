shader_type spatial;
render_mode cull_back;
// The real Earth's ground (the shader in earth.js): the picture of each square, tamed where it is blown out, given a grain where it is
// stretched soft, water found by its colour and its flatness, snow and wet from the weather. The round Earth drops away with distance.
uniform sampler2D map : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 u_pic = vec3(1.0, 0.0, 0.0);
uniform sampler2D u_detail : repeat_enable;
uniform sampler2D t_wood : source_color, repeat_enable;
uniform sampler2D t_wave : repeat_enable;
uniform float u_wet = 0.0;
uniform float u_snow = 0.0;
uniform float gain = 1.0;
varying vec3 wp;
varying vec4 nw;
varying vec2 uve;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; vec2 d = w.xz - CAMERA_POSITION_WORLD.xz;
	VERTEX.y -= dot(d, d) / 12742000.0;
	wp = vec3(w.x, VERTEX.y, w.z); nw = vec4(COLOR.r * 2.0 - 1.0, COLOR.g, COLOR.b * 2.0 - 1.0, COLOR.a); uve = UV;
}
void fragment() {
	vec3 rel = wp - CAMERA_POSITION_WORLD; float dist = length(rel); vec3 gn = normalize(nw.xyz);
	vec2 pu = uve * u_pic.x + u_pic.yz, q = pu * 512.0; vec2 dx = dFdx(q), dy = dFdy(q);
	vec4 pic = texture(map, pu); vec3 img = pic.rgb; img = img * 1.12 / (1.0 + img * 0.75);      // tame the blown-out sand and roofs
	float lum = dot(img, vec3(0.3, 0.59, 0.11)), soft = smoothstep(0.75, 0.18, sqrt(max(dot(dx, dx), dot(dy, dy))));      // soft: how far one dot of the picture is stretched
	float flat_k = smoothstep(0.9965, 0.9997, gn.y), bl = (img.b - img.r) / (img.r + img.b + 0.004);
	float water = clamp(nw.w + smoothstep(0.16, 0.42, bl) * smoothstep(0.105, 0.055, lum) * flat_k + smoothstep(0.97, 0.82, pic.a), 0.0, 1.0);
	vec3 big = texture(u_detail, wp.xz / 610.0).rgb, mid = vec3(0.5), fine = vec3(0.5);
	if (dist < 5000.0) mid = texture(u_detail, wp.xz / 47.0).rgb;
	if (dist < 260.0) fine = texture(u_detail, wp.xz / 3.7).rgb;
	float mid_k = 1.0 - smoothstep(700.0, 4200.0, dist), near_k = 1.0 - smoothstep(30.0, 240.0, dist), green = smoothstep(0.015, 0.16, (img.g - max(img.r, img.b) * 0.96) / (lum + 0.02)), dark = smoothstep(0.075, 0.03, lum) * green;
	vec3 col = img;
	if (soft > 0.01 && dist < 4200.0) {      // give the soft picture a grain: tree tops where it is dark green, tufts and furrows elsewhere
		float k = soft * mid_k * (1.0 - water); vec3 wd = texture(t_wood, wp.xz / 420.0).rgb; float wl = dot(wd, vec3(0.3, 0.6, 0.1)) / 0.055;
		col *= mix(1.0, clamp(wl, 0.35, 1.9), k * dark * 0.8); col *= mix(1.0, 0.55 + 0.9 * mix(mid.r, mid.g, 0.5), k * (1.0 - dark) * 0.75);
	}
	col *= mix(1.0, 0.62 + 0.76 * fine.r, near_k * (1.0 - water) * 0.8);
	float edge = (mid.r - 0.5) * 0.5 + (big.g - 0.5) * 0.4;
	float sn = smoothstep(0.0, 0.9, u_snow * 1.25 - (1.0 - smoothstep(0.35, 0.8, gn.y)) * 0.9 - abs(edge) * 0.5 - (mid.b - 0.5) * 0.8 * (1.0 - u_snow * 0.4)) * smoothstep(0.0, 0.2, u_snow) * (1.0 - water);
	col = mix(col, vec3(0.80, 0.84, 0.90) * (0.9 + 0.2 * mid.g), sn); col *= mix(1.0, 0.66, u_wet * (1.0 - sn) * (1.0 - water));
	vec3 n = gn; n.xz *= 0.85; n.xz += (vec2(mid.r, mid.g) - 0.5) * 0.26 * mid_k * soft * (1.0 - water) + (vec2(fine.r, fine.g) - 0.5) * 0.5 * near_k * (1.0 - water);
	if (water > 0.01) {      // water: sky in it, ripples and the sun's glitter
		vec3 a = texture(t_wave, wp.xz / 61.0 + vec2(0.013, 0.008) * TIME).xyz, b = texture(t_wave, wp.zx / 23.0 + vec2(-0.03, 0.021) * TIME).xyz, c = texture(t_wave, wp.xz / 340.0 + vec2(0.004, -0.003) * TIME).xyz;
		float f1 = 1.0 - smoothstep(150.0, 2500.0, dist), f2 = 1.0 - smoothstep(40.0, 500.0, dist), f3 = 1.0 - smoothstep(1500.0, 16000.0, dist), calm = mix(0.34, 1.0, clamp(nw.w, 0.0, 1.0));
		vec2 s = ((a.xy - 0.5) * 0.30 * f1 + (b.xy - 0.5) * 0.22 * f2 + (c.xy - 0.5) * 0.18 * f3) * calm;
		n = mix(n, vec3(-s.x, 1.0, -s.y), water); col = mix(col, min(img, vec3(0.16)) * 0.8, water);
	}
	ALBEDO = col * gain; ROUGHNESS = mix(1.0, 0.08, water); SPECULAR = mix(0.0, 0.5, water);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n), 0.0)).xyz);
}

shader_type spatial;
render_mode cull_disabled, fog_disabled, ambient_light_disabled;
#include "res://shaders/web.gdshaderinc"
#include "air.gdshaderinc"
// The things the game builds itself (hangars, the terminal, walls, roofs). Every corner carries its colour, how rough it is, how much
// metal, and which surface lies on it: concrete, brick, sheet metal, panels, roofing ... (surf.js in the browser game). Each surface is a
// scan of the real thing with its colour, its bumps and its roughness; they sit in layered pictures. No unwrapping: the picture is
// laid on from the side a face looks to, in real metres.
uniform sampler2DArray u_sa : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray u_sr : filter_linear_mipmap, repeat_enable;      // roughness
uniform sampler2DArray u_nx : filter_linear_mipmap, repeat_enable;      // the bump, sideways
uniform sampler2DArray u_ny : filter_linear_mipmap, repeat_enable;      // the bump, up and down
uniform vec2 u_sz[22];           // metres across, its own roughness
uniform bool u_plain = false;    // until the pictures are in
uniform float curve = 0.0;       // 1: stands on the round Earth
uniform vec3 u_wash = vec3(0.0); // the wall lamps of a terminal after dark
uniform mat4 u_to = mat4(1.0); uniform bool u_isle = false;      // the island's terminal is baked in world places: this leads to its own
varying vec3 v_so; varying vec3 v_sn;
void vertex() { v_so = VERTEX; v_sn = NORMAL; if (curve > 0.0) { vec2 d = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz - CAMERA_POSITION_WORLD.xz; VERTEX.y -= dot(d, d) / 12742000.0; } }
void fragment() {
	vec2 rm = UV2; float ly = floor(rm.y * 0.25 + 0.02); float e = rm.y - ly * 4.0; float tn = step(1.5, e); float metal = clamp(e - tn * 2.0, 0.0, 1.0);
	if (u_plain) { ALBEDO = COLOR.rgb; ROUGHNESS = clamp(rm.x, 0.05, 1.0); METALLIC = metal; }
	else {
		vec3 n = normalize(v_sn); vec3 a = abs(n); vec2 u; vec3 sx; vec3 sy;
		if (a.y > 0.5) { u = v_so.xz; sx = vec3(1.0, 0.0, 0.0); sy = vec3(0.0, 0.0, 1.0); }
		else if (a.x > a.z) { u = v_so.zy; sx = vec3(0.0, 0.0, 1.0); sy = vec3(0.0, 1.0, 0.0); }
		else { u = v_so.xy; sx = vec3(1.0, 0.0, 0.0); sy = vec3(0.0, 1.0, 0.0); }
		if (tn > 0.5) { u = u.yx; vec3 t = sx; sx = sy; sy = t; }
		vec2 s = u_sz[int(ly + 0.5)]; float k = 1.0 / s.x; vec3 at = vec3(u * k, ly); vec3 c = raw4(texture(u_sa, at)).rgb; float ro = texture(u_sr, at).r; vec2 b = vec2(texture(u_nx, at).r, texture(u_ny, at).r) * 2.0 - 1.0;
		float mc = raw4(textureLod(u_sa, vec3(v_so.xz * 0.017 + v_so.y * 0.043, 1.0), 3.0)).g * 3.125;      // a slow change over the whole wall, so it is not the same everywhere
		ALBEDO = COLOR.rgb * c * 3.125 * mix(1.0, mc, ly < 0.5 ? 0.10 : 0.22);
		ROUGHNESS = clamp(rm.x * ro / s.y, 0.05, 1.0); METALLIC = metal;
		vec3 wn = normalize(n + (sx * b.x + sy * b.y) * 0.9); if (!FRONT_FACING) wn = -wn;
		NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	}
	EMISSION = sky_light(ALBEDO, METALLIC, ROUGHNESS, normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz), normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz));
	if (u_wash.r > 0.0001) {
		vec3 ws = v_so, wsn = v_sn; if (u_isle) { ws = (u_to * vec4(v_so, 1.0)).xyz; wsn = mat3(u_to) * v_sn; }
		float o = ws.z > -1.0 ? ws.z : max(0.0, -ws.z - (ws.z < -63.0 ? 64.0 : 40.0)), w = 0.0;
		if (ws.y < 0.4) { float dx = abs(fract((ws.x + 0.42) / 14.0 + 0.5) - 0.5) * 14.0, dy = ws.y + 1.1, d2 = dx * dx + dy * dy + 0.30 + o * o * 0.8; w = 0.55 / (d2 + 0.55) + 0.035; if (wsn.y > 0.6 && o < 9.0) w += 0.16 * exp(-o * 0.16); }
		else if (wsn.y < -0.25) w = 0.42 * exp(-o * 0.13); else if (ws.y < 8.5) w = 0.10; else w = 0.012;
		EMISSION += ALBEDO * u_wash * w;
	}
	AIR_ONLY
	WEB_LIT
}
WEB_LIGHT

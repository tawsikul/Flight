shader_type spatial;
render_mode cull_disabled;
// The things the game builds itself (hangars, walls, roofs): every corner carries its colour, how rough it is and how much metal.
// (The browser game also lays fine surface pictures on them: sheet metal, concrete, brick. Those are not here yet.)
void fragment() {
	vec2 rm = UV2; float ly = floor(rm.y * 0.25 + 0.02); float e = rm.y - ly * 4.0; float tn = step(1.5, e);
	ALBEDO = COLOR.rgb; ROUGHNESS = clamp(rm.x, 0.05, 1.0); METALLIC = clamp(e - tn * 2.0, 0.0, 1.0);
}

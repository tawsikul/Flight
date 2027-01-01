extends RefCounted
## Gives every plain material of the engine (StandardMaterial3D) a twin that is lit like everything else: the browser game's own sky light and haze (shaders/std.gdshaderinc).
## The game goes on working with the plain ones; of() hands out the twin where a mesh gets its material, and sync(), once in every picture, carries changes over.
## Test argument "plain": without the twins.
static var on := false; static var twins := {}; static var codes := {}
static func start() -> void: on = not "plain" in OS.get_cmdline_user_args()
static func of(m: Material) -> Material:
	if not on or not m is StandardMaterial3D: return m
	var s := m as StandardMaterial3D
	if s.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED: return m
	if twins.has(m): return twins[m][0]
	var t := ShaderMaterial.new(); twins[m] = [t, []]; _fill(s, t); twins[m][1] = _state(s); return t
## the plain one behind a twin
static func plain(m: Material) -> Material:
	if on and m is ShaderMaterial and m.has_meta("plain"): return m.get_meta("plain")
	return m
static func _state(s: StandardMaterial3D) -> Array: return [s.cull_mode, s.distance_fade_mode, s.albedo_color, s.roughness]
static func sync() -> void:
	if not on: return
	for m in twins:
		var n := _state(m)
		if n != twins[m][1]: _fill(m, twins[m][0]); twins[m][1] = n
static func _fill(s: StandardMaterial3D, t: ShaderMaterial) -> void:
	t.set_meta("plain", s); var glass := s.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA; var key := "%d%s" % [s.cull_mode, glass]
	if not codes.has(key):
		var sh := Shader.new(); sh.code = "shader_type spatial;\nrender_mode %s, fog_disabled, ambient_light_disabled%s;\n%s#include \"res://shaders/web.gdshaderinc\"\n#include \"res://shaders/air.gdshaderinc\"\n#include \"res://shaders/std.gdshaderinc\"\n" % [["cull_back", "cull_front", "cull_disabled"][s.cull_mode], ", blend_mix, depth_draw_opaque" if glass else "", "#define GLASS\n" if glass else ""]; codes[key] = sh
	t.shader = codes[key]; t.render_priority = s.render_priority; var c := s.albedo_color.srgb_to_linear(); t.set_shader_parameter("u_col", Vector4(c.r, c.g, c.b, s.albedo_color.a))
	t.set_shader_parameter("has_map", s.albedo_texture != null); t.set_shader_parameter("u_map", s.albedo_texture); t.set_shader_parameter("u_vc", 1.0 if s.vertex_color_use_as_albedo else 0.0); t.set_shader_parameter("u_ao", 1.0 if s.vertex_color_use_as_albedo and not s.backlight_enabled else 0.0)
	if s.normal_enabled and s.normal_texture != null: t.set_shader_parameter("u_nrm", s.normal_texture); t.set_shader_parameter("u_ns", s.normal_scale)
	t.set_shader_parameter("u_ro", s.roughness); t.set_shader_parameter("u_me", s.metallic); t.set_shader_parameter("u_sp", s.metallic_specular)
	if s.emission_enabled: var e := s.emission.srgb_to_linear() * s.emission_energy_multiplier; t.set_shader_parameter("u_em", Vector3(e.r, e.g, e.b))
	if s.backlight_enabled: var b := s.backlight.srgb_to_linear(); t.set_shader_parameter("u_back", Vector3(b.r, b.g, b.b))
	t.set_shader_parameter("u_cut", s.alpha_scissor_threshold if s.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR else 0.0)
	t.set_shader_parameter("u_fade", Vector2(s.distance_fade_min_distance, s.distance_fade_max_distance) if s.distance_fade_mode != BaseMaterial3D.DISTANCE_FADE_DISABLED else Vector2.ZERO)

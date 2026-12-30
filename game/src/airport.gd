extends RefCounted
## What stands on the two airports (makeAirports in scenery.js): towers, radars, fire trucks, fuel tanks, masts, wind socks ...
## from the airport kit, each at the same place, turned the same way, as in the browser game.
## (The hangars are built by code in the browser game, arch.js; they are not here yet.)
static var kit: Node3D
static var sheet: Dictionary
static var mats := {}

static func _mat(name: String) -> Material:
	if mats.has(name): return mats[name]
	var m: Dictionary = sheet.mats.get(name, {}); var s := StandardMaterial3D.new(); s.cull_mode = BaseMaterial3D.CULL_DISABLED; s.vertex_color_use_as_albedo = true
	if m.has("map"): s.albedo_texture = load("res://models/tex/" + m.map)
	if m.has("nrm"): s.normal_enabled = true; s.normal_texture = load("res://models/tex/" + m.nrm)
	s.roughness = m.get("rough", 0.7); s.metallic = m.get("metal", 0.0)
	if m.has("color"): s.albedo_color = Color(m.color[0], m.color[1], m.color[2])
	if m.has("emit"): s.emission_enabled = true; s.emission = Color(m.emit[0], m.emit[1], m.emit[2]).clamp()
	if m.get("cut", 0): s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; s.alpha_scissor_threshold = m.cut
	mats[name] = s; return s

static func _glass() -> Material:
	if mats.has("#glass"): return mats["#glass"]
	var s := StandardMaterial3D.new(); s.albedo_color = Color(0.62, 0.71, 0.72, 0.3); s.roughness = 0.05; s.metallic_specular = 0.9; s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; s.cull_mode = BaseMaterial3D.CULL_DISABLED; mats["#glass"] = s; return s

static func _load() -> void:
	if kit: return
	sheet = JSON.parse_string(FileAccess.get_file_as_string("res://models/kit.json")); kit = (load("res://models/kit.glb") as PackedScene).instantiate()
	for m in sheet.meshes:
		var mi := kit.find_child(m.node, true, false) as MeshInstance3D
		if mi: mi.material_override = _glass() if m.get("glass", 0) else _mat(m.mat); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

## the list of things: [name, along the runway, across, turned (degrees), lifted, size]
static func things(ai: int) -> Array:
	var box: Array = []; var put := func(name: String, al: float, ac: float, rot := 0.0, y := 0.0, s := 1.0) -> void: box.append([name, al, ac, rot, y, s])
	if ai == 0:
		put.call("radar2", -330, 470); put.call("radar", -400, 455); put.call("fire", -210, 402, 200); put.call("crash", -224, 404, 200); put.call("fire", -238, 402, 190)
		put.call("tank", -760, 440); put.call("tank", -790, 440); put.call("tank", -760, 470); put.call("tank", -790, 470); put.call("fuel", -1090, 350, 90, 1); put.call("water", -1060, 420, 0, 0.4); put.call("tee", -1300, 422, 90, 3.2)
		for i in 6:
			var al := 0 + i * 110; put.call("gpu", al - 14, 362, 30 + i * 47); put.call("bags" if i % 2 else "bowser", al + 26, 356, 90 + i * 31, -1.6 if i % 2 else 0.0)
			if i % 3 == 0: put.call("tug", al - 26, 344, 80)
		put.call("car", -90, 236, 90); put.call("car", -1200, 238, 80); put.call("bowser", -1240, 300, 30)
		for i in 8: put.call("mast", -90 + i * 112, 418, 90)
		for al in [-1480, -1300, -1120, -700, -540]: put.call("mast", al, 338 if al < -1000 else 386, 90)
		put.call("sock", -1500, -90); put.call("sock", 1480, -90); put.call("loc", 2080, 0, 90); put.call("loc", -2080, 0, 90)
	else:
		put.call("tower2", -330, 104, 0); put.call("fuel", -236, 84, 90, 1); put.call("sock", -200, -40); put.call("tee", -120, 82, 90, 3.2); put.call("car", -250, 66, 40); put.call("bowser", -262, 74, 90); put.call("water", -200, 150, 0, 0.4)
	return box

## The buildings and everything else that stands on the airports, taken corner for corner out of the running browser game
## (check/bake.py, tools/bake2glb.py): hangars, towers, radars, tanks, fire trucks, masts. Places are world places already.
static func build_all(parent: Node3D) -> void:
	var side: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://models/port.json")); var g := (load("res://models/port.glb") as PackedScene).instantiate() as Node3D; parent.add_child(g)
	var solid := ShaderMaterial.new(); solid.shader = load("res://shaders/solid.gdshader"); var made := {}
	for q in side.pieces:
		var mi := g.find_child(q.node, true, false) as MeshInstance3D
		if mi == null: continue
		mi.visibility_range_end = q.far if q.far > 0 else 16000.0; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if q.cast else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var glass: bool = q.solid and q.color[0] < 0.2      # the dark window glass of the terminal
		if q.solid and not glass: mi.material_override = solid; continue
		var key := JSON.stringify([q.map, q.color, q.rough, q.metal, q.tr, q.op, q.cut, q.vc, q.two, q.basic, q.kd, glass])
		if not made.has(key):
			var m := StandardMaterial3D.new(); m.albedo_color = Color(q.color[0], q.color[1], q.color[2]).linear_to_srgb(); m.roughness = q.rough; m.metallic = q.metal; m.vertex_color_use_as_albedo = q.vc and not glass
			m.cull_mode = BaseMaterial3D.CULL_DISABLED if q.two or q.kd or glass else BaseMaterial3D.CULL_BACK
			if q.map != "": m.albedo_texture = load("res://models/tex/" + q.map)
			if q.basic and not q.kd: m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED      # signs and letters carry their own light
			if q.kd: m.roughness = 0.9
			if glass: m.roughness = 0.05; m.metallic = 0.22; m.metallic_specular = 0.9
			if q.cut > 0: m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; m.alpha_scissor_threshold = q.cut
			elif q.tr: m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.albedo_color.a = q.op
			made[key] = m
		mi.material_override = made[key]

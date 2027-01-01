extends RefCounted
## What stands on the two airports (makeAirports in scenery.js): towers, radars, fire trucks, fuel tanks, masts, wind socks ...
## from the airport kit, each at the same place, turned the same way, as in the browser game.
## (The hangars are built by code in the browser game, arch.js; they are not here yet.)
const WebMat := preload("res://src/webmat.gd")
const World := preload("res://src/world.gd")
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
		if mi: mi.material_override = WebMat.of(_glass() if m.get("glass", 0) else _mat(m.mat)); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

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

# name, metres across, its own roughness (surf.js)
const SURF := [["paint", 1.2, 0.42], ["conc", 2.7, 0.74], ["pave", 2.5, 0.78], ["brick", 1.4, 0.92], ["stone", 2.6, 0.51], ["plaster", 2.0, 0.92], ["corr", 2.0, 0.45], ["shutter", 2.0, 0.63], ["terrazzo", 2.4, 0.28], ["slab", 3.0, 0.84], ["oak", 1.8, 0.53], ["cloth", 0.4, 0.86], ["tiles", 2.5, 0.92], ["tar", 2.1, 0.66], ["hide", 0.5, 0.62], ["panel", 4.8, 0.38], ["seam", 2.0, 0.40], ["chequer", 0.5, 0.59], ["paver", 1.8, 0.86], ["roof", 4.0, 0.90], ["carpet", 1.2, 0.81], ["slate", 6.0, 0.86]]
## The surface pictures: each file holds colour (top left), the bump sideways (top right), the bump up and down (bottom left) and roughness
## (bottom right). They become two layered pictures, as in the browser game. N: dots across each layer
static func _surf(m: ShaderMaterial, N := 256) -> void:
	var A: Array[Image] = []; var R: Array[Image] = []; var X: Array[Image] = []; var Y: Array[Image] = []; var sz := PackedVector2Array(); var ok := 0
	for q in SURF:
		sz.append(Vector2(q[1], q[2])); var im := Image.new(); var raw := FileAccess.get_file_as_bytes("res://data/surf/%s.surf" % q[0]); var parts: Array = []
		if raw.size() > 0 and im.load_webp_from_buffer(raw) == OK:
			im.resize(N * 2, N * 2, Image.INTERPOLATE_BILINEAR); ok += 1
			for at in [Vector2i(0, 0), Vector2i(N, N), Vector2i(N, 0), Vector2i(0, N)]: parts.append(im.get_region(Rect2i(at, Vector2i(N, N))))
		else:
			for c in [Color(0.6, 0.6, 0.6), Color(0.5, 0.5, 0.5), Color(0.5, 0.5, 0.5), Color(0.5, 0.5, 0.5)]: var f := Image.create(N, N, false, Image.FORMAT_RGB8); f.fill(c); parts.append(f)
		(parts[0] as Image).convert(Image.FORMAT_RGB8)
		for k in [1, 2, 3]: (parts[k] as Image).convert(Image.FORMAT_L8)
		for k in 4: (parts[k] as Image).generate_mipmaps()
		A.append(parts[0]); R.append(parts[1]); X.append(parts[2]); Y.append(parts[3])
	var names := ["u_sa", "u_sr", "u_nx", "u_ny"]; var sets := [A, R, X, Y]
	for k in 4: var t := Texture2DArray.new(); t.create_from_images(sets[k]); m.set_shader_parameter(names[k], t)
	m.set_shader_parameter("u_sz", sz); m.set_shader_parameter("u_plain", ok == 0)

static var isle_glass: Array = []; static var isle_at := Transform3D.IDENTITY      # the island's terminal: its windows, and where it stands
static var _solid: ShaderMaterial; static var isle_skin: ShaderMaterial; static var isle_pool: ShaderMaterial
static func isle_to() -> Transform3D:
	var a: Dictionary = World.AIRPORTS[0]; var x: float = a.x + a.dx * 300 - a.dz * 441; var z: float = a.z + a.dz * 300 + a.dx * 441
	return Transform3D(Basis(Vector3.UP, -atan2(-a.dz, -a.dx)), Vector3(x, World.height(x, z) + 4.45, z)).affine_inverse()
static func isle_dark(k: float) -> void:      # the lamps on the island terminal's walls and the light on the paving before it
	if isle_skin != null: isle_skin.set_shader_parameter("u_wash", Vector3(2.5, 1.95, 1.25) * k)
	if isle_pool != null: isle_pool.set_shader_parameter("tint", Vector3(0.15, 0.125, 0.085) * k)
static func _isle_pools(parent: Node3D) -> void:
	isle_pool = ShaderMaterial.new(); isle_pool.shader = load("res://shaders/pool.gdshader")
	for q in [[30.0, 64.0, 0.0], [-56.0, 36.0, PI]]:
		var pm := PlaneMesh.new(); pm.size = Vector2(630, q[1]); var mi := MeshInstance3D.new(); mi.mesh = pm; mi.material_override = isle_pool; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visibility_range_end = 3000.0
		parent.add_child(mi); mi.global_transform = isle_to().affine_inverse() * Transform3D(Basis(Vector3.UP, q[2]), Vector3(0, -4.45 + 0.06, q[0]))
static func surface() -> ShaderMaterial:      # one set of surface pictures for everything built out of solids
	if _solid == null: _solid = ShaderMaterial.new(); _solid.shader = load("res://shaders/solid.gdshader"); _surf(_solid)
	return _solid
## The buildings and everything else that stands on the airports, taken corner for corner out of the running browser game
## (check/bake.py, tools/bake2glb.py): hangars, towers, radars, tanks, fire trucks, masts. Places are world places already.
static func build_all(parent: Node3D) -> void:
	var side: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://models/port.json")); var g := (load("res://models/port.glb") as PackedScene).instantiate() as Node3D; parent.add_child(g)
	var solid := surface(); var made := {}; var rooms: ShaderMaterial = null; _isle_pools(parent)
	for q in side.pieces:
		var mi := g.find_child(q.node, true, false) as MeshInstance3D
		if mi == null: continue
		mi.visibility_range_end = q.far if q.far > 0 else 16000.0; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if q.cast else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var glass: bool = q.solid and q.color[0] < 0.2      # the dark window glass of the terminal
		if q.solid and not glass:      # the terminal's own walls take the light of its lamps after dark
			var c := isle_to() * mi.global_transform * mi.mesh.get_aabb(); mi.material_override = solid
			if absf(c.get_center().x) < 300 and c.size.x < 700 and absf(c.get_center().z + 20) < 40:
				if isle_skin == null: isle_skin = solid.duplicate(); isle_skin.set_shader_parameter("u_to", isle_to()); isle_skin.set_shader_parameter("u_isle", true)
				mi.material_override = isle_skin
			continue
		if glass:      # rooms behind the glass, worked out from the terminal's own place (isleTerm in game.js)
			if rooms == null:
				rooms = ShaderMaterial.new(); rooms.shader = load("res://shaders/glass_room.gdshader"); rooms.set_shader_parameter("u_to", isle_to())
			mi.material_override = rooms; isle_glass.append(mi); isle_at = Transform3D(rooms.get_shader_parameter("u_to")).affine_inverse(); continue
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
		mi.material_override = WebMat.of(made[key])

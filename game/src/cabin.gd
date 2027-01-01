extends Node3D
## The inside of an airliner (cabin.js): every class with its own seats, galleys, lavatories, curtains and doors that open, in the A380 the stairs to the
## upper deck. The shapes come ready made out of the browser game (check/bake_cabin.py, tools/cabins.gd). Everything is measured from the plane's
## middle: x to the right, y up, z to the back. It stays at the middle of the world; the shader moves it to the eyes (global g_cab).
const WebMat := preload("res://src/webmat.gd")
const Air := preload("res://src/air.gd")
const BIG := AABB(Vector3(-1e6, -1e6, -1e6), Vector3(2e6, 2e6, 2e6))
const NEAR := {"eco": 3.4, "prem": 3.6, "biz": 4.0, "first": 4.2}
static var dots: ImageTexture

var id := ""; var H := {}; var floors: Array = []; var things: Array = []; var seats: Array = []; var blinds: Array = []; var decks: Array = []; var D := {}; var F := 0.0; var pit := {}; var pit_y := 0.0; var stairs: Array = []
var open := 0.0; var want := 0.0; var seen := false; var outside := false; var eye := Vector3.ZERO; var dir := Vector3(0, 0, -1)
var geo: Array = []; var still: Array = []; var inst: Array = []; var pics: Array = []; var mats := {}; var all: Array = []; var tray: MeshInstance3D; var door_in: MeshInstance3D; var door_out: Node3D; var bA: MultiMesh; var bB: MultiMesh; var page: SubViewport; var page_t := 0.0; var ported := false

static func has(plane: String) -> bool: return FileAccess.file_exists("res://cabins/%s.json" % plane) or ResourceLoader.exists("res://cabins/%s.scn" % plane)
## asks for the shapes beforehand, so that nothing waits when you get up
static func soon(plane: String) -> void:
	if has(plane): ResourceLoader.load_threaded_request("res://cabins/%s.scn" % plane)

func _mat(k: String, file: String) -> ShaderMaterial:
	var s := ShaderMaterial.new(); s.shader = load("res://shaders/%s.gdshader" % file); mats[k] = s; all.append(s); s.set_shader_parameter("u_gr", dots); return s
func _own(g: GeometryInstance3D, mat: String) -> void:
	g.custom_aabb = BIG; g.extra_cull_margin = 16000.0; g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; g.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; g.material_override = mats[mat]
	if mat == "main" or mat == "both": geo.append([g, mat])
static func _box(w: Vector3, c: Color, kd: int, at := Vector3.ZERO) -> ArrayMesh:
	var b := BoxMesh.new(); b.size = w; var a := b.get_mesh_arrays(); var C := PackedColorArray(); var P: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; C.resize(P.size()); C.fill(Color(c.r, c.g, c.b, (kd * 16 + 8) / 255.0))
	for i in P.size(): P[i] += at
	a[Mesh.ARRAY_VERTEX] = P; a[Mesh.ARRAY_COLOR] = C; a[Mesh.ARRAY_TANGENT] = null; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return m
static func _mm(mesh: Mesh, n: int, custom := false) -> MultiMesh:
	var q := MultiMesh.new(); q.transform_format = MultiMesh.TRANSFORM_3D; q.use_custom_data = custom; q.use_colors = custom; q.mesh = mesh; q.instance_count = n; return q
func _many(q: MultiMesh, mat: String) -> MultiMeshInstance3D:
	var g := MultiMeshInstance3D.new(); g.multimesh = q; add_child(g); _own(g, mat); return g

func setup(plane: String, model: Node3D) -> void:
	id = plane; name = "cabin"
	if dots == null:
		var d := PackedByteArray(); d.resize(4096); var q := 7
		for i in 4096: q = (q * 16807) % 2147483647; d[i] = q & 255
		dots = ImageTexture.create_from_image(Image.create_from_data(64, 64, false, Image.FORMAT_R8, d))
	H = JSON.parse_string(FileAccess.get_file_as_string("res://cabins/%s.json" % id)); var path := "res://cabins/%s.scn" % id
	var S := ((ResourceLoader.load_threaded_get(path) if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE else load(path)) as PackedScene).instantiate()
	floors = H.floors; seats = H.seats; blinds = H.blinds; decks = H.decks; D = H.D; F = H.F; pit = H.pit; pit_y = H.pitY; stairs = H.stairs
	for f in [["main", "cabin"], ["both", "cabin_both"], ["port", "cabin_port"], ["door", "cabin_door"], ["pic", "cabin_pic"], ["glow", "cabin_pic"], ["man", "cabin_man"]]: _mat(f[0], f[1])
	(mats.pic as ShaderMaterial).set_shader_parameter("u_page", load("res://cabins/%s.webp" % id)); (mats.pic as ShaderMaterial).render_priority = 1; (mats.glow as ShaderMaterial).set_shader_parameter("glow", true)
	var mesh := func(i: int) -> Mesh: return (S.get_node("m%d" % i) as MeshInstance3D).mesh
	for i in H.meshes.size():
		var m: Dictionary = H.meshes[i]
		if m.what == "still" or m.what == "prints":
			var g := MeshInstance3D.new(); g.mesh = mesh.call(i); add_child(g); _own(g, "main" if m.what == "still" else "pic")
			if m.what == "still": still.append({"g": g, "d": int(m.d), "z": m.z})
			else: pics.append(g)
	for t in H.things:
		var o: Dictionary = t; var g := Node3D.new(); g.position = Vector3(o.at[0], o.at[1], o.at[2]); add_child(g); var mi := MeshInstance3D.new(); mi.mesh = mesh.call(int(o.mesh)); g.add_child(mi); _own(mi, "both" if o.kind == "curtain" else "main"); o["g"] = g; o["e"] = 1.0 if o.open else 0.0; o["to"] = o.e; o["row"] = floors[int(o.floor)].solids[int(o.solid[1])]; things.append(o); _apply(o)
	for q in H.insts:
		var n: int = (q.at as Array).size(); var hi := _mm(mesh.call(int(q.hi)), n); var lo := _mm(mesh.call(int(q.lo)), n); inst.append({"L": q.at, "r": q.r, "hi": hi, "lo": lo, "gh": _many(hi, "main"), "gl": _many(lo, "main")})
	# the screens: four pages in one picture, each screen shows one of them
	var sc := _mm(QuadMesh.new(), (H.screens as Array).size(), true)
	for i in sc.instance_count: var m: Array = H.screens[i]; sc.set_instance_transform(i, Transform3D(Vector3(m[0], m[1], m[2]), Vector3(m[4], m[5], m[6]), Vector3(m[8], m[9], m[10]), Vector3(m[12], m[13], m[14]))); sc.set_instance_custom_data(i, Color(m[16], 0.5 - m[17], 0, 0))
	pics.append(_many(sc, "glow"))
	# the blinds and their handles
	bA = _mm(_box(Vector3(0.006, 1, 0.255), Color("d9d5cb"), 0), blinds.size()); bB = _mm(_box(Vector3(0.016, 0.026, 0.20), Color("b9b5aa"), 0), blinds.size()); _many(bA, "main"); _many(bB, "main")
	for b in blinds: b.append(null)
	for i in blinds.size(): set_blind(i)
	tray = MeshInstance3D.new(); tray.mesh = mesh.call(int(H.tray)); add_child(tray); _own(tray, "main"); tray.visible = false
	door_in = MeshInstance3D.new(); door_in.mesh = mesh.call(int(H.doorIn)); add_child(door_in); _own(door_in, "door"); S.free()
	# the same door from outside: white like the hull, with its little window and its handle
	door_out = Node3D.new(); model.add_child(door_out)
	for q in [[Vector3(0.05, D.h, D.w - 0.02), Vector3(-0.02, D.h / 2, 0), Color("f2f3f4"), 0.25, 0.0], [Vector3(0.012, 0.012, D.w - 0.06), Vector3(-0.042, D.h - 0.05, 0), Color("9aa0a5"), 0.4, 0.0], [Vector3(0.012, 0.012, D.w - 0.06), Vector3(-0.042, 0.05, 0), Color("9aa0a5"), 0.4, 0.0], [Vector3(0.012, 0.27, 0.17), Vector3(-0.043, 1.50, 0), Color("10161a"), 0.08, 0.0], [Vector3(0.010, 0.05, 0.26), Vector3(-0.045, 1.06, 0.05), Color("aeb4b8"), 0.3, 0.9]]:
		var b := BoxMesh.new(); b.size = q[0]; var s := StandardMaterial3D.new(); s.albedo_color = q[2]; s.roughness = q[3]; s.metallic = q[4]; b.material = WebMat.of(s); var g := MeshInstance3D.new(); g.mesh = b; g.position = q[1]; door_out.add_child(g)
	page = SubViewport.new(); page.size = Vector2i(1024, 640); page.disable_3d = true; page.render_target_update_mode = SubViewport.UPDATE_DISABLED; add_child(page); (mats.glow as ShaderMaterial).set_shader_parameter("u_page", page.get_texture())
	var a := []; var b2 := []; var z := []; var ln := []
	for i in 2:
		var d: Dictionary = decks[mini(i, decks.size() - 1)]; a.append(Vector4(d.F, d.F + d.ceil, d.A, d.F + d.win)); b2.append(Vector4(d.half, d.pitch, 0, 1)); var q := Vector4(999, 999, 999, 999); ln.append(Vector4(d.w0, d.w1, 0, 0))
		for j in 4: if absf(d.zones[j]) < 90: q[j] = d.zones[j]
		z.append(q)
	_all("u_a", a); _all("u_b", b2); _all("u_z", z); _all("u_len", ln); _all("u_split", decks[1].F - 0.35 if decks.size() > 1 else 99.0); _all("u_port", Vector4(D.x + 0.10, D.z, D.w / 2 + 0.02, 0)); visible = false; _doors(0.0)
func _exit_tree() -> void:
	if is_instance_valid(door_out) and door_out.get_parent() != null: door_out.queue_free()
func _all(k: String, v: Variant) -> void:
	for s: ShaderMaterial in all: s.set_shader_parameter(k, v)

func _apply(o: Dictionary) -> void:
	var e: float = o.e * o.e * (3 - 2 * o.e); var g: Node3D = o.g
	if o.kind == "curtain": g.scale.x = 1 - 0.80 * e
	else: g.rotation.y = float(o.amount) * e
	for i in 4: o.row[i] = o.block[i] if o.e < 0.7 else 9999.0
func set_blind(i: int) -> void:
	var b: Array = blinds[i]; var more := 0.035 if b[0] else 0.0; var h: float = (0.375 + more) * b[5]; var top := 0.1875 + more; var R := Basis(Vector3(0, 0, 1), b[6])
	bA.set_instance_transform(i, Transform3D(R * Basis.from_scale(Vector3(1, maxf(0.004, h), 1)), Vector3(b[2], b[3] + top - h / 2, b[4]))); bB.set_instance_transform(i, Transform3D(R, Vector3(b[2] - b[1] * 0.006, b[3] + top - h - 0.002, b[4])))
func spot_x() -> float: return (pit.x0 + pit.x1) / 2
func deck_of(y: float) -> int: return 1 if decks.size() > 1 and y > decks[1].F - 0.4 else 0

## the floor under a spot: [height, which floor] or null
func floor_at(x: float, z: float, y: float, step := 0.6):
	var best = null; var v := -z
	for f in floors:
		for p in f.plates:
			if x >= p[0] and x <= p[1] and v >= p[2] and v <= p[3]:
				var g: float = p[4] + (p[5] - p[4]) * (v - p[2]) / maxf(1e-6, p[3] - p[2])
				if g <= y + step and (best == null or g > best): best = g
	return best
func shut(x: float, z: float, y: float, r := 0.12) -> bool:
	var v := -z
	for f in floors:
		if (f.solids as Array).is_empty() or absf(float(f.sy) - y) >= 1.6: continue
		for p in f.solids:
			if x > p[0] - r and x < p[1] + r and v > p[2] - r and v < p[3] + r: return true
	var g = floor_at(x, z, y, 0.48); return g == null or g < y - 0.62

func _doors(_dt: float) -> void:
	# the door swings out a little and slides forward along the hull
	var a := clampf(open / 0.3, 0, 1); var b := clampf((open - 0.22) / 0.78, 0, 1); var e := b * b * (3 - 2 * b); var T := Transform3D(Basis(Vector3.UP, 0.07 * a + 0.05 * e), Vector3(D.x - 0.26 * a - 0.02, D.y + 0.03 * a, D.z - (D.w + 0.12) * e))
	door_in.transform = T; door_out.transform = T; door_in.visible = open > 0.002 or seen; door_out.visible = open > 0.002
# ---------------------------------------------------------------- passengers: seven people, each sitting in two ways, in shirts of many colours
const SHIRT := ["ffffff", "c9d6e6", "31425f", "8c2f33", "2f5d50", "d9b45a", "3a3a40", "b56b4a", "7f9a6a", "93a7c4", "e7d9c6", "5a4a78"]
var pax := []; var taken := {}
func seat_eye(o: Dictionary) -> Vector3:
	var e: Array = o.eye; var f: float = o.face; var ex: float = e[0] * (o.s if o.s else 1.0); return Vector3(o.x + ex * cos(f) + e[2] * sin(f), o.y + e[1], o.z - ex * sin(f) + e[2] * cos(f))
func people(full := 0.72) -> void:
	if not ResourceLoader.exists("res://people/pax.glb"): return
	var S := (load("res://people/pax.glb") as PackedScene).instantiate(); (mats.man as ShaderMaterial).set_shader_parameter("u_pax", load("res://people/tex/pax.webp")); var L := {}; var r := RandomNumberGenerator.new(); r.seed = hash(id) + 5; var last := -1
	for i in seats.size():
		var o: Dictionary = seats[i]
		if not o.t in ["eco", "prem", "biz", "first"] or int(o.row) == 0 or r.randf() > full: continue
		var k := r.randi() % 7
		if k == last: k = (k + 1 + r.randi() % 5) % 7
		last = k; var key := "p%d_%d" % [k, 0 if r.randf() < 0.55 else 1]; taken[i] = true
		if not L.has(key): L[key] = []
		var c := Color(SHIRT[r.randi() % SHIRT.size()]).srgb_to_linear(); L[key].append([Transform3D(Basis(Vector3.UP, o.face), seat_eye(o)), Color(c.r, c.g, c.b, r.randf()), int(o.d)])
	for key in L:
		var hi := _mm((S.get_node(key + "_hi") as MeshInstance3D).mesh, L[key].size(), true); var lo := _mm((S.get_node(key + "_lo") as MeshInstance3D).mesh, L[key].size(), true); 
		for q in [hi, lo]: for i in q.instance_count: q.set_instance_color(i, Color.WHITE)      # the web engine takes black when none is given
		pax.append({"L": L[key], "hi": hi, "lo": lo, "gh": _many(hi, "man"), "gl": _many(lo, "man")})
	S.free()
func _seat_people(deck: int, hole: bool) -> void:
	for k in pax:
		var a := 0; var b := 0
		for s in k.L:
			if s[2] != deck and not hole: continue
			var T: Transform3D = s[0]; var to := T.origin - Vector3(0, 0.4, 0) - eye; var l := to.length()
			if outside or l > 26.0 or (l > 1.3 and to.dot(dir) < l * 0.28): continue
			if l < 3.6: (k.hi as MultiMesh).set_instance_transform(a, T); (k.hi as MultiMesh).set_instance_custom_data(a, s[1]); a += 1
			else: (k.lo as MultiMesh).set_instance_transform(b, T); (k.lo as MultiMesh).set_instance_custom_data(b, s[1]); b += 1
		(k.hi as MultiMesh).visible_instance_count = a; (k.lo as MultiMesh).visible_instance_count = b; k.gh.visible = a > 0; k.gl.visible = b > 0
## which seats are close enough to need every detail. Nothing behind your back is drawn
func _sort() -> void:
	var deck := deck_of(eye.y - 1.2); var hole := false; var out := 8.0 if deck else 3.0
	for q in stairs: if eye.z > q.zt - out and eye.z < q.zb + out: hole = true
	for q in still:
		var g: Node3D = q.g; var on: bool = q.d == deck or hole
		if on and not (eye.z > q.z[0] - 1.0 and eye.z < q.z[1] + 1.0):
			on = false
			for z in q.z:
				for x in [-3.6, 3.6]:
					for y in [-1.5, 2.6]: if (Vector3(x, eye.y + y, z) - eye).dot(dir) > 0: on = true
		g.visible = on
	for k in inst:
		var a := 0; var b := 0
		for s in k.L:
			if int(s[3]) != deck and not hole: continue
			var to := Vector3(s[0] - eye.x, s[1] + 0.7 - eye.y, s[2] - eye.z); var l := to.length()
			if l > 1.6 and to.dot(dir) < l * 0.28: continue
			var T := Transform3D(Basis.IDENTITY, Vector3(s[0], s[1], s[2]))
			if l < k.r: (k.hi as MultiMesh).set_instance_transform(a, T); a += 1
			else: (k.lo as MultiMesh).set_instance_transform(b, T); b += 1
		(k.hi as MultiMesh).visible_instance_count = a; (k.lo as MultiMesh).visible_instance_count = b; k.gh.visible = a > 0; k.gl.visible = b > 0
	_seat_people(deck, hole)

var was_eye := Vector3(1e6, 0, 0); var was_dir := Vector3.ZERO
## cam: how the eyes stand in the plane. from_out: they look in through the open door
func update(dt: float, cam: Transform3D, see: bool, from_out: bool) -> void:
	open += clampf(want - open, -dt / 3.2, dt / 3.2); seen = see; visible = see or open > 0.002; _doors(dt)
	for o in things:
		if o.e != o.to: o.e = move_toward(o.e, o.to, dt / o.time); _apply(o)
	for i in blinds.size():
		var b: Array = blinds[i]
		if b[7] != null and b[7] != b[5]: b[5] = move_toward(b[5], b[7], dt * 2.2); set_blind(i)
	if not visible: return
	Air.put("g_cab", Projection(cam.affine_inverse())); eye = cam.origin; dir = -cam.basis.z; _all("u_eye", eye); _all("u_out", 1.0 if from_out or not see else 0.0); outside = from_out
	if from_out != ported or not see:
		ported = from_out
		for q in geo: (q[0] as GeometryInstance3D).material_override = mats["port" if from_out else q[1]]
	for g in pics: g.visible = see and not from_out
	if not see:
		for q in still: q.g.visible = false
		for k in inst + pax: k.gh.visible = false; k.gl.visible = false
		for o in things: o.g.visible = false
		_blinds(false); was_eye = Vector3(1e6, 0, 0); return
	for o in things: o.g.visible = true
	_blinds(true); _all("u_porty", Vector4(D.y - 0.03, D.y + D.h + 0.03, 0, 0))
	if was_eye.distance_to(eye) > 0.05 or was_dir.dot(dir) < 0.9995: was_eye = eye; was_dir = dir; _sort()
func _blinds(on: bool) -> void:
	for g in get_children():
		if g is MultiMeshInstance3D and (g.multimesh == bA or g.multimesh == bB): g.visible = on

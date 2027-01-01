extends Node3D
## The terminal you are walking near: its rooms are built beside the game when you come close on foot and taken away again when you leave.
const WebMat := preload("res://src/webmat.gd")
const Hall := preload("res://src/hall.gd")
const Airport := preload("res://src/airport.gd")
const Terminal := preload("res://src/terminal.gd"); const Dhaka := preload("res://src/dhaka.gd"); const Solid := preload("res://src/solid.gd")
var m; var hall; var at := Transform3D.IDENTITY; var inv := Transform3D.IDENTITY; var key := ""; var node: Node3D; var panes: Array = []; var task := -1; var made; var queue: Array = []; var ready_ := false; var tick := 0.0
var dac := false; var benches: Array = []; var front: Node3D; var leaves: Array = []; var D := 40.0; var L := 100.0; var far := false
static var mat: ShaderMaterial; static var sheet: SubViewport; static var pic_mat: ShaderMaterial
func _exit_tree() -> void: _clear()
## the terminals round here: [key, transform, L, D, well, gates, panes, both]
func _near(p: Vector3) -> Array:
	if m.globe.on:
		for b in m.globe.built.values():
			if b.get("term") == null or not b.has("hall"): continue
			var T: Dictionary = b.term; var g: Node3D = b.hall
			if Vector2(g.global_position.x - p.x, g.global_position.z - p.z).length() < T.L / 2 + 120: return [str(b.p.i), g.global_transform.orthonormalized(), T.L, T.D, T.well, T.gates, [g.get_meta("panes")] if g.has_meta("panes") else [], b.term.has("dac")]
	elif not Airport.isle_glass.is_empty():
		if Vector2(Airport.isle_at.origin.x - p.x, Airport.isle_at.origin.z - p.z).length() < 400: return ["isle", Airport.isle_at, 560.0, 40.0, 7.0, range(7).map(func(k: int) -> Array: return [319.0 - (-30 + k * 110 + 19), {"name": "Gate %d" % (k + 1)}]).filter(func(g: Array) -> bool: return absf(g[0] - 19.0) < 270), Airport.isle_glass]
	return []
func update(p: Vector3, dt: float) -> void:
	tick -= dt
	if tick <= 0:
		tick = 0.4; var N := _near(p) if m.crew.on or m.test_eye.size() == 6 else []; var close := false
		if not N.is_empty(): var q: Vector3 = (N[1] as Transform3D).affine_inverse() * p; close = absf(q.x) < N[2] / 2 + 45 and q.z < 45 and q.z > -N[3] - 45
		if close and key != N[0]: _clear(); _start(N)
		elif not close and key != "": _clear()
	if task >= 0 and WorkerThreadPool.is_task_completed(task): WorkerThreadPool.wait_for_task_completion(task); task = -1; _place()
	if not queue.is_empty(): (queue.pop_front() as Callable).call()      # one piece in every picture, so nothing stutters
	if ready_ and queue.is_empty():
		var q := inv * p; var near := q.z < 30 and q.z > -D - 30
		for g in panes:
			if is_instance_valid(g): (g as Node3D).visible = not near
func _start(N: Array) -> void:
	dac = N.size() > 7 and N[7]; key = N[0]; at = N[1]; inv = at.affine_inverse(); L = N[2]; D = N[3]; panes = N[6]; var G: Array = []
	for g in N[5]: var x: float = g[0] - 19 if g[0] - 19 > -L / 2 + 4 else g[0]; G.append([x, str(g[1].name).replace("Gate ", "")])
	if dac:      # the big hall of Dhaka is packed in a file
		var J := Dhaka.data(); var box := [null]; ready_ = false; task = WorkerThreadPool.add_task(func() -> void: var R := Dhaka.Room.new(J); R.scene = load("res://port/dhaka_in.scn"); box[0] = R); made = box; return
	var h := Hall.new(); made = h; var way := {"u": float(N[4]), "w": 6.4, "v0": 7.5, "v1": 16.5}; var l := L; var d := D; ready_ = false; task = WorkerThreadPool.add_task(func() -> void: h.build(l, G, way, d, true))
func _clear() -> void:
	if task >= 0: WorkerThreadPool.wait_for_task_completion(task); task = -1
	for g in panes:
		if is_instance_valid(g): (g as Node3D).visible = true
	queue.clear(); leaves = []; panes = []; benches = []; front = null; key = ""; hall = null; made = null; ready_ = false
	if node != null: node.queue_free(); node = null
static func _mats() -> void:
	if mat != null: return
	Terminal.skins(); mat = ShaderMaterial.new(); mat.shader = load("res://shaders/room.gdshader"); var s := Airport.surface()
	for k in ["u_sa", "u_sr", "u_nx", "u_ny", "u_sz"]: mat.set_shader_parameter(k, s.get_shader_parameter(k))
func _place() -> void:
	if dac: _place_dac(); return
	_mats(); hall = made; node = Node3D.new(); add_child(node); node.global_transform = at; mat.set_shader_parameter("u_to", inv)
	_page(); _rest()
func _page() -> void:
	if sheet == null: sheet = SubViewport.new(); sheet.size = Vector2i(1280, 872); sheet.disable_3d = true; sheet.render_target_update_mode = SubViewport.UPDATE_ONCE; m.add_child(sheet); var pg := Sheet.new(); pg.size = sheet.size; sheet.add_child(pg); pic_mat = ShaderMaterial.new(); pic_mat.shader = load("res://shaders/room_pic.gdshader"); pic_mat.set_shader_parameter("u_page", sheet.get_texture())
	else: sheet.render_target_update_mode = SubViewport.UPDATE_ONCE
func _rest() -> void:
	for S in hall.mods: queue.append(func() -> void: _put(S))
	queue.append(func() -> void: _many(hall.bench_s, hall.benches); _many(hall.stool_s, hall.stools))
	queue.append(_pictures)
	for g in hall.doors: queue.append(func() -> void: _leaf(g))
	for i in range(0, hall.signs.size(), 4): queue.append(func() -> void: _signs(i))
	queue.append(func() -> void: ready_ = true; hall.mods.clear())
	ready_ = true; gates()      # the walls and floors count at once
## Dhaka: all pieces are there already, they only have to be put up
func _place_dac() -> void:
	hall = made[0]; node = Node3D.new(); add_child(node); node.global_transform = at; Dhaka._mats(); var g: Node3D = hall.scene.instantiate(); Dhaka.dress(g, true); node.add_child(g); hall.scene = null
	(Dhaka.mats.hall as ShaderMaterial).set_shader_parameter("u_to", inv); _mats(); mat.set_shader_parameter("u_to", inv); _page(); benches = []
	for o in g.get_children():
		if o is MultiMeshInstance3D and o.get_meta("near", false): (o as MultiMeshInstance3D).multimesh = (o as MultiMeshInstance3D).multimesh.duplicate(); benches.append([o, (o as MultiMeshInstance3D).multimesh.buffer])
	for b in hall.D.in_boards: var t := Transform3D(Basis(Vector3(b[0], b[1], b[2]), Vector3(b[4], b[5], b[6]), Vector3(b[8], b[9], b[10])), Vector3(b[12], b[13], b[14])); _picture(["wide", Vector3.ZERO, 0.0, 6.0, 1.9], t)
	ready_ = true; gates()
## the glass on the apron side and what stands at the gate your plane is at
func _front() -> void:
	if front != null: front.queue_free()
	front = Node3D.new(); node.add_child(front); var P := PackedVector3Array(); var N := PackedVector3Array(); var I := PackedInt32Array(); var G: Array = hall.G
	var flat := func(a: Vector2, b: Vector2, y0: float, y1: float) -> void: var d := (b - a).normalized(); var n := Vector3(d.y, 0, d.x); var o := P.size(); P.append_array(PackedVector3Array([Vector3(a.x, y0, -a.y), Vector3(b.x, y0, -b.y), Vector3(b.x, y1, -b.y), Vector3(a.x, y1, -a.y)])); N.append_array(PackedVector3Array([n, n, n, n])); I.append_array(PackedInt32Array([o, o + 2, o + 1, o, o + 3, o + 2]))
	for i in G.size():
		var a := Vector2(G[i][0], G[i][1]); var b := Vector2(G[(i + 1) % G.size()][0], G[(i + 1) % G.size()][1])
		if a.y == 0 and b.y == 0:
			var xs: Array = hall.open.duplicate(); xs.sort()
			if a.x > b.x: xs.reverse()
			var s := signf(b.x - a.x); var was := a
			for x in xs:
				if (x - a.x) * s < 0 or (b.x - x) * s < 0: continue
				flat.call(was, Vector2(x - 1.15 * s, 0), -0.05, 19.6); flat.call(Vector2(x - 1.15 * s, 0), Vector2(x + 1.15 * s, 0), 2.5, 19.6); was = Vector2(x + 1.15 * s, 0)
			flat.call(was, b, -0.05, 19.6)
		else: flat.call(a, b, -0.05, 19.6)
	var A := []; A.resize(Mesh.ARRAY_MAX); A[Mesh.ARRAY_VERTEX] = P; A[Mesh.ARRAY_NORMAL] = N; A[Mesh.ARRAY_INDEX] = I; var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, A); _hang(front, am, Dhaka.mats.teal)
	for x in hall.open:
		var nm := ""
		for g in m.yard.bridges: nm = str(g.gate.name)
		var S := Solid.new(); S.hall = true; S.box("gloss", 0x262b30, 3.5, 1.1, 0.04, x, 3.35, -1.03)
		for e in [-1.2, 1.2]: S.box("gloss", 0x3b4248, 0.12, 2.5, 0.3, x + e, 1.25, -0.05)
		S.box("gloss", 0x3b4248, 2.5, 0.12, 0.3, x, 2.46, -0.05).box("carpet", 0x2f6468, 2.2, 0.012, 3.4, x, 0.006, -1.8).box("gloss", 0xb7703a, 2.4, 1.05, 0.6, x + 3.8, 0.525, -2.8).box("gloss", 0xe9ebea, 2.5, 0.04, 0.72, x + 3.8, 1.07, -2.8).box("gloss", 0x262b30, 0.5, 0.34, 0.03, x + 3.4, 1.3, -2.8).box("lamp", 0x2d7bb0, 0.46, 0.3, 0.032, x + 3.4, 1.3, -2.805)
		var M := S.meshes()
		for k in M: _hang(front, M[k], Dhaka.mats.hall)
		for q in [[nm.replace("Gate ", ""), 1.7, 0xf2b705, 0x16181a, -0.7, 0.82], ["Gate", 1.5, 0x16181a, 0xf2b705, 0.9, 0.6]]:
			for e in [0, 1]: var pl := plate(q[0], q[1], 1.0, q[2], q[5], q[3], 90.0); pl.position = Vector3(x + q[4], 3.35, -1.0 if e == 0 else -1.06); pl.rotation.y = PI * e; front.add_child(pl)
	for q in benches:      # no seats where people queue for the gate
		var mm: MultiMesh = (q[0] as MultiMeshInstance3D).multimesh; var B: PackedFloat32Array = q[1].duplicate(); var w := B.size() / maxi(1, mm.instance_count)
		for i in mm.instance_count:
			var o := i * w; var px: float = B[o + 3]; var py: float = B[o + 7]; var pz: float = B[o + 11]
			if absf(py) < 0.1 and pz > -11 and hall.open.any(func(x: float) -> bool: return absf(px - x) < 6): for j in [0, 1, 2, 4, 5, 6, 8, 9, 10]: B[o + j] = 0.0
		mm.buffer = B
func _hang(to: Node3D, mesh: Mesh, mt: Material) -> void: var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.material_override = mt; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; to.add_child(mi)
## a gate is open when a jet bridge ends at it, and shut otherwise
func gates() -> void:
	if m.globe.on:
		for b in m.globe.built.values():
			if b.get("term") == null or not b.term.has("dac") or not b.has("hall"): continue
			var T: Transform3D = (b.hall as Node3D).global_transform.orthonormalized().affine_inverse(); var L0: Array = []
			for g in m.yard.bridges: if g.gate.pier > 0: L0.append((T * Vector3(g.x, 0, g.z)).x)
			Dhaka.bridges(b.hall, L0)
	if hall == null: return
	hall.open = []
	for b in m.yard.bridges:
		if b.gate.pier <= 0: continue
		var L2: float = b.gate.pier + 1; var q := loc(b.x + sin(b.out + PI) * L2, 0, b.z - cos(b.out + PI) * L2)
		if absf(q.x) < L / 2 and absf(q.z) < 3: hall.open.append(q.x)
	if dac: _front(); return
	for g in leaves: (g[1] as Node3D).visible = not hall.open.any(func(u: float) -> bool: return absf(u - g[0]) < 1.5)
func _leaf(g: Array) -> void:
	var S := Hall.Solid.new(); S.hall = true; S.box("gloss", 0x59646c, 2.3, 2.42, 0.06, g[0], 1.21, 0.02).box("gloss", 0x262b30, 0.05, 2.42, 0.08, g[0], 1.21, 0.0)
	var mi := MeshInstance3D.new(); mi.mesh = S.meshes().hall; mi.material_override = mat; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; node.add_child(mi); leaves.append([g[0], mi]); gates()
func _put(S) -> void:
	var M: Dictionary = S.meshes()
	for k in M: var mi := MeshInstance3D.new(); mi.mesh = M[k]; mi.material_override = {"hall": mat, "pane": WebMat.of(Terminal.pane), "lamp": mat}.get(k, Terminal.skin if Terminal.skin != null else Airport.surface()); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; node.add_child(mi)
func _many(S, at_: Array) -> void:
	var M: Dictionary = S.meshes()
	if at_.is_empty() or not M.has("hall"): return
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = M.hall; mm.instance_count = at_.size()
	for i in at_.size(): mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, at_[i]))
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = mat; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; node.add_child(mi)
func _signs(from: int) -> void:
	for i in range(from, mini(from + 4, hall.signs.size())): var q: Array = hall.signs[i]; var g := plate(q[0], q[1], q[2], q[3], q[6], q[7], 90.0); g.position = q[4]; g.rotation.y = q[5]; node.add_child(g)
## words on a coloured board. lit: outdoors, where the light of the day falls on it
static func plate(text: String, w: float, h: float, bg: int, k0: float, fg: int, far_: float, lit := false) -> Node3D:
	var g := Node3D.new(); var B := MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = Vector2(w, h); B.mesh = qm; var lines: int = text.count("\n") + 1; var t := TextMesh.new(); t.font = Terminal.font; t.text = text; t.font_size = 48; t.pixel_size = h * k0 / lines / 40.0; t.depth = 0.0; t.curve_step = 4.0
	var bb := t.get_aabb(); var k := minf(1.0, w * 0.92 / maxf(bb.size.x, 0.01)); var W := MeshInstance3D.new(); W.mesh = t; W.position.z = 0.008; W.scale = Vector3(k, k, 1); W.visibility_range_end = far_ * 0.8; B.visibility_range_end = far_
	for q in [[B, bg, 0.92], [W, fg, 1.0]]:
		var c: Color = Color.hex((int(q[1]) << 8) | 255) * float(q[2]); var M: Material
		if lit: var l := c.srgb_to_linear(); M = Terminal.word.duplicate(); M.set_shader_parameter("tint", Vector3(l.r, l.g, l.b))
		else: M = StandardMaterial3D.new(); M.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; M.albedo_color = c
		(q[0] as MeshInstance3D).material_override = M; (q[0] as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; g.add_child(q[0])
	return g
const SPOT := {"wide": Rect2(0, 0, 1024, 312), "board": Rect2(0, 0, 1024, 512), "poster0": Rect2(0, 512, 256, 360), "poster1": Rect2(256, 512, 256, 360), "poster2": Rect2(512, 512, 256, 360), "poster3": Rect2(768, 512, 256, 360), "poster4": Rect2(1024, 512, 256, 360)}
func _pictures() -> void:
	for q in hall.pics: _picture(q, Transform3D.IDENTITY)
func _picture(q: Array, T: Transform3D) -> void:
	if true:
		var r: Rect2 = SPOT[q[0]]; var a := []; a.resize(Mesh.ARRAY_MAX); var w: float = q[3] / 2; var h: float = q[4] / 2; a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-w, h, 0), Vector3(w, h, 0), Vector3(w, -h, 0), Vector3(-w, -h, 0)]); var u0 := r.position.x / 1280; var u1 := r.end.x / 1280; var v0 := r.position.y / 872; var v1 := r.end.y / 872
		a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1)]); a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3]); var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); var mi := MeshInstance3D.new(); mi.mesh = am; mi.material_override = pic_mat; mi.position = q[1]; mi.rotation.y = q[2]; mi.transform = T * mi.transform; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visibility_range_end = 120.0; node.add_child(mi)
# ---------------------------------------------------------------- your feet
func loc(x: float, y: float, z: float) -> Vector3: return inv * Vector3(x, y, z)
## the floor under a place, in the world's own height, or null when there is none of ours
func floor_at(x: float, z: float, y: float):
	if not ready_ or hall == null: return null
	var q := loc(x, y, z); var f = hall.floor_at(q.x, -q.z, q.y); return null if f == null else at.origin.y + f
func inside(x: float, z: float, more := 0.3) -> bool:
	if not ready_ or hall == null: return false
	var q := loc(x, 0, z)
	if dac: return hall.poly(q.x, -q.z)
	return absf(q.x) < L / 2 + more and q.z < more and q.z > -D - more
func shut(x: float, z: float, y: float, r: float) -> bool:
	var q := loc(x, y, z); return hall.shut(q.x, -q.z, q.y, r)
func carry(x: float, z: float, y: float) -> Vector2:
	if not ready_ or hall == null: return Vector2.ZERO
	var q := loc(x, y, z); var c: Vector2 = hall.carry(q.x, -q.z, q.y)
	if c == Vector2.ZERO: return c
	var w := at.basis * Vector3(c.x, 0, -c.y); return Vector2(w.x, w.z)

# ---------------------------------------------------------------- the flights board and the pictures on the walls, painted once
class Sheet extends Control:
	const B := preload("res://ui/font/barlow-700.woff2"); const N := preload("res://ui/font/barlow-600.woff2")
	func say(f: Font, x: float, y: float, t: String, s: int, c: Color, al := 0) -> void:
		var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x; draw_string(f, Vector2(x - (w if al == 1 else (w / 2 if al == 2 else 0.0)), y + s * 0.35), t, HORIZONTAL_ALIGNMENT_LEFT, -1, s, c)
	func _draw() -> void:
		draw_rect(Rect2(0, 0, 1024, 512), Color("0a1218")); say(B, 28, 40, "Departures", 46, Color("f5b324")); var now := Time.get_time_dict_from_system(); say(B, 996, 40, "%02d:%02d" % [now.hour, now.minute], 46, Color("f5b324"), 1)
		var T := ["Dhaka", "Chattogram", "Cox's Bazar", "Sylhet", "Rajshahi", "Kathmandu", "Kolkata", "Bangkok", "Singapore", "Dubai", "Doha", "Istanbul", "London", "Riga", "Tokyo"]; var S := [["Boarding", "6ff08f"], ["On time", "dfe7ea"], ["On time", "dfe7ea"], ["Gate open", "6ff08f"], ["Delayed", "ff9b6a"], ["On time", "dfe7ea"], ["On time", "dfe7ea"]]; var t: int = now.hour * 60 + now.minute + 8
		for i in 7:
			var y := 106 + i * 58; draw_rect(Rect2(14, y - 27, 996, 54), Color("0f1b23") if i % 2 else Color("14232d")); var k: int = (now.hour + i * 4) % T.size(); t += 15 + (i * 7 + k * 5) % 25
			say(N, 34, y, "%02d:%02d" % [(t / 60) % 24, t % 60], 34, Color.WHITE); say(N, 170, y, T[k], 34, Color.WHITE); say(N, 500, y, "SK %d" % (120 + k * 37 + i), 34, Color("9fb4bf")); say(N, 680, y, str(1 + (k * 3 + i) % 12), 34, Color("f5b324")); say(N, 780, y, S[i][0], 34, Color(S[i][1]))
		var P := [["f7c88a", "e2715a", "4b2a4f", "Fly into", "the evening"], ["bfe3f5", "5aa7d6", "1d5a7a", "The sea is", "two hours away"], ["eaf3ee", "8fc3b0", "22594b", "See", "the hills"], ["fbe7b8", "e9a93f", "7a4a17", "Golden", "mornings"], ["c9d4f2", "5b6fb8", "1b2350", "Good night,", "good flight"]]
		for k in 5:
			var o := Vector2(k * 256, 512); draw_set_transform(o); var top := Color(P[k][1]); var lo := Color(P[k][0]); var dk := Color(P[k][2]); draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(256, 0), Vector2(256, 223), Vector2(0, 223)]), PackedColorArray([top, top, lo, lo])); draw_rect(Rect2(0, 223, 256, 137), lo); draw_circle(Vector2(178, 150), 16 if k == 4 else 26, Color(1, 1, 1, 0.85))
			for l in 3:
				var pts := PackedVector2Array([Vector2(0, 360)])
				for x in range(0, 257, 8): pts.append(Vector2(x, 236 + l * 26 + (3.0 if k == 1 else 20.0 - l * 4) * sin(x * (0.017 + l * 0.009) + l * 2 + k * 1.7) + (2 if k == 1 else 7) * sin(x * 0.06 + k + l)))
				pts.append(Vector2(256, 360)); draw_colored_polygon(pts, Color(dk, 0.45 + 0.27 * l))
			draw_set_transform(o + Vector2(92, 92), -0.32); draw_colored_polygon(PackedVector2Array([Vector2(-46, 0), Vector2(-30, -4), Vector2(30, -4.5), Vector2(44, 0), Vector2(30, 4.5), Vector2(-30, 4)]), Color.WHITE); draw_colored_polygon(PackedVector2Array([Vector2(6, 0), Vector2(-20, 26), Vector2(-28, 26), Vector2(-10, 0)]), Color.WHITE); draw_colored_polygon(PackedVector2Array([Vector2(-10, 0), Vector2(-22, -15), Vector2(-28, -15), Vector2(-20, 0)]), Color.WHITE); draw_colored_polygon(PackedVector2Array([Vector2(-34, 0), Vector2(-48, -14), Vector2(-42, -14), Vector2(-26, 0)]), Color.WHITE)
			draw_set_transform(o); say(B, 128, 304, P[k][3], 25, Color.WHITE, 2); say(B, 128, 332, P[k][4], 25, Color.WHITE, 2)

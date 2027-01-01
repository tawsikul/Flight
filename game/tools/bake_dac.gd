extends SceneTree
## builds Dhaka's Terminal 3 from the steps taken out of the browser version (check/bake_dac.py -> bake_dac/dac.json) and packs it: port/dhaka_out.scn, port/dhaka_in.scn, data/dhaka.json.
## Run once: godot --headless --path . -s tools/bake_dac.gd
const Solid := preload("res://src/solid.gd")
var D: Dictionary; var made := {}; var F: Font; var B: Font
func v3(a) -> Vector3: return Vector3(a[0], a[1], a[2])
func col(c, k := 1.0) -> Color:      # as the sheets of the browser game: 0xrrggbb or "#rrggbb"
	var q: Color = Color(str(c)) if c is String else Color.hex((int(c) << 8) | 255); return Color(q.r * k, q.g * k, q.b * k)
func solid(i: int) -> Dictionary:
	if made.has(i): return made[i]
	var r: Dictionary = D.rec[i]; var S := Solid.new(); S.hall = r.o.has("tall") or r.o.has("hall")
	for o in r.ops:
		var k: String = o[0]
		match k:
			"push": S.push(o[1] if o.size() > 1 else 0.0, o[2] if o.size() > 2 else 0.0, o[3] if o.size() > 3 else 0.0, o[4] if o.size() > 4 else null)
			"pop": S.pop()
			"box": S.box(o[1], int(o[2]), o[3], o[4], o[5], o[6], o[7], o[8], o[9] if o.size() > 9 else null)
			"soft": S.soft(o[1], int(o[2]), o[3], o[4], o[5], o[6], o[7], o[8], o[9] if o.size() > 9 else null, o[10] if o.size() > 10 else 0.03)
			"tube": S.tube(o[1], int(o[2]), o[3], o[4], o[5], o[6], o[7], o[8], o[9] if o.size() > 9 else null, int(o[10]) if o.size() > 10 else 14)
			"bar": S.bar(o[1], int(o[2]), v3(o[3]), v3(o[4]), o[5], o[6] if o.size() > 6 and o[6] != null else -1.0, int(o[7]) if o.size() > 7 else 8)
			"quad":
				S.quad(o[1], int(o[2]), v3(o[3]), v3(o[4]), v3(o[5]), v3(o[6]))
				if o.size() > 7 and o[7]: S.quad(o[1], int(o[2]), v3(o[6]), v3(o[5]), v3(o[4]), v3(o[3]))
	made[i] = {"m": S.meshes(), "B": S.B}; return made[i]
func xf(m: Array) -> Transform3D: return Transform3D(Basis(Vector3(m[0], m[1], m[2]), Vector3(m[4], m[5], m[6]), Vector3(m[8], m[9], m[10])), Vector3(m[12], m[13], m[14]))
func pack_(a: Array) -> ArrayMesh: var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES); return am
var n := 0
func put(root: Node3D, kind: String, mesh: Mesh, t := Transform3D.IDENTITY, end := 0.0) -> MeshInstance3D: var mi := MeshInstance3D.new(); mi.name = "%s_%d" % [kind, n]; n += 1; mi.mesh = mesh; mi.transform = t; mi.visibility_range_end = end; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; root.add_child(mi); mi.owner = root; return mi
## words as real shapes, all signs of one piece in one mesh with their colours in the corners
class Words:
	var P := PackedVector3Array(); var N := PackedVector3Array(); var C := PackedColorArray(); var I := PackedInt32Array()
	func add(a: Array, T: Transform3D, c: Color) -> void:
		var o := P.size(); var p: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var nn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var ix = a[Mesh.ARRAY_INDEX]
		for i in p.size(): P.append(T * p[i]); N.append((T.basis * nn[i]).normalized()); C.append(c)
		if ix == null or ix.is_empty(): for i in p.size(): I.append(o + i)
		else: for i in ix: I.append(o + i)
	func board(w: float, h: float, T: Transform3D, c: Color) -> void:
		var o := P.size()
		for q in [[-1, -1], [1, -1], [1, 1], [-1, 1]]: P.append(T * Vector3(q[0] * w / 2, q[1] * h / 2, 0)); N.append(T.basis.z.normalized()); C.append(c)
		I.append_array(PackedInt32Array([o, o + 2, o + 1, o, o + 3, o + 2]))
	func mesh() -> ArrayMesh: var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = P; a[Mesh.ARRAY_NORMAL] = N; a[Mesh.ARRAY_COLOR] = C; a[Mesh.ARRAY_INDEX] = I; var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return am
func font_for(t: String) -> Font:
	for i in t.length(): if t.unicode_at(i) > 0x0980 and t.unicode_at(i) < 0x09ff: return B
	return F
func sign_(W: Words, q: Array, T: Transform3D) -> void:
	var text: String = q[0]; var w: float = q[1]; var h: float = q[2]; var bg = q[3] if q.size() > 3 and q[3] != null else "#17191b"; var fg = q[4] if q.size() > 4 and q[4] != null else "#ffffff"; var k0: float = q[5] if q.size() > 5 and q[5] != null else 0.62
	W.board(w, h, T, col(bg, 0.92)); if text.strip_edges() == "": return
	var lines := text.split("\n"); var t := TextMesh.new(); t.font = font_for(text); t.text = text; t.font_size = 48; t.pixel_size = h * k0 / lines.size() / 40.0; t.depth = 0.0; t.curve_step = 3.0
	var bb := t.get_aabb(); var k := minf(1.0, w * 0.92 / maxf(bb.size.x, 0.01)); W.add(t.get_mesh_arrays(), T * Transform3D(Basis.from_scale(Vector3(k, k, 1)), Vector3(0, 0, 0.012)), col(fg))
func letters_(W: Words, q: Array, T: Transform3D) -> void:
	var t := TextMesh.new(); t.font = font_for(q[0]); t.text = q[0]; t.font_size = 64; t.pixel_size = float(q[1]) * 0.72 / 45.0 * 0.95; t.depth = minf(0.24, float(q[1]) * 0.12); t.curve_step = 3.0
	var bb := t.get_aabb(); var k := minf(1.0, float(q[4] if q[4] != null else q[3]) / maxf(bb.size.x, 0.01)); W.add(t.get_mesh_arrays(), T * Transform3D(Basis.from_scale(Vector3(k, k, 1)), Vector3.ZERO), col(q[2] if q[2] != null else "#f4f7f8"))
func quarter() -> ArrayMesh:
	var Q: Dictionary = D.quarter; var P := PackedVector3Array(); var N := PackedVector3Array(); var U := PackedVector2Array(); var X := PackedVector2Array(); var I := PackedInt32Array()
	for i in range(0, Q.p.size(), 3): P.append(Vector3(Q.p[i], Q.p[i + 1], Q.p[i + 2])); N.append(Vector3(Q.n[i], Q.n[i + 1], Q.n[i + 2]).normalized()); U.append(Vector2(Q.k[i], Q.k[i + 1])); X.append(Vector2(Q.k[i + 2], 0))
	for i in Q.i: I.append(int(i))
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = P; a[Mesh.ARRAY_NORMAL] = N; a[Mesh.ARRAY_TEX_UV] = U; a[Mesh.ARRAY_TEX_UV2] = X; a[Mesh.ARRAY_INDEX] = I; var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return am
## the glass: a closed line, from y0 to y1
func glass(y0: float, y1: float) -> ArrayMesh:
	var P := PackedVector3Array(); var N := PackedVector3Array(); var I := PackedInt32Array(); var G: Array = D.GLASS
	for i in G.size():
		var a := Vector2(G[i][0], G[i][1]); var b := Vector2(G[(i + 1) % G.size()][0], G[(i + 1) % G.size()][1]); var d := (b - a).normalized(); var nn := Vector3(d.y, 0, d.x); var o := P.size()
		P.append_array(PackedVector3Array([Vector3(a.x, y0, -a.y), Vector3(b.x, y0, -b.y), Vector3(b.x, y1, -b.y), Vector3(a.x, y1, -a.y)])); for k in 4: N.append(nn)
		I.append_array(PackedInt32Array([o, o + 2, o + 1, o, o + 3, o + 2]))
	var a2 := []; a2.resize(Mesh.ARRAY_MAX); a2[Mesh.ARRAY_VERTEX] = P; a2[Mesh.ARRAY_NORMAL] = N; a2[Mesh.ARRAY_INDEX] = I; var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a2); return am
func vaults(root: Node3D, L: Array, q: Mesh) -> void:
	var lo := Vector3(1e9, 0, 1e9); var hi := -lo; var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.use_colors = true; mm.mesh = q; mm.instance_count = L.size(); var i := 0
	for e in L:      # [su, sky, sv, u, z]
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(e[0], 1, e[2])), Vector3(e[3], 0, e[4]))); mm.set_instance_color(i, Color.WHITE); mm.set_instance_custom_data(i, Color(e[3], -e[4], e[2], e[0] * e[1])); i += 1
	var o := MultiMeshInstance3D.new(); o.name = "vault_%d" % n; n += 1; o.multimesh = mm; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; root.add_child(o); o.owner = root
func build(L: Array, shell: bool, q: Mesh) -> Node3D:
	var root := Node3D.new(); root.name = "out" if shell else "in"; var W := Words.new(); var Lt := Words.new(); var use := {}; var boards := []; var bridge := -1; var tris := 0
	for e in L: if e.has("rec"): use[e.rec] = use.get(e.rec, 0) + 1
	for k in use: if shell and use[k] > 5: bridge = k
	var gates := []
	for e in L:
		if e.has("rec") and int(e.rec) == bridge:
			var g := Node3D.new(); g.name = "gate_%d" % gates.size(); g.transform = xf(e.m); root.add_child(g); g.owner = root; gates.append([e.m[12], e.m[14]]); var M: Dictionary = solid(int(e.rec)).m
			for k in M: var mi := MeshInstance3D.new(); mi.name = "%s_%d" % [k, n]; n += 1; mi.mesh = M[k]; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON; g.add_child(mi); mi.owner = root
		elif e.has("at"):
			var M: Dictionary = solid(int(e.rec)).m
			for k in M:
				var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = M[k]; mm.instance_count = e.at.size(); var i := 0
				for a in e.at: mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, a[3]), Vector3(a[0], a[1], a[2]))); i += 1
				var o := MultiMeshInstance3D.new(); o.name = "%s_%d" % [k, n]; n += 1; o.multimesh = mm; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; o.visibility_range_end = float(e.far) + 60; root.add_child(o); o.owner = root; o.set_meta("near", D.rec[int(e.rec)].ops.size() > 10 and e.at.any(func(a) -> bool: return a[1] == 0.0 and a[2] > -10.0))
		elif e.has("rec"):
			var M: Dictionary = solid(int(e.rec)).m
			for k in M: put(root, k, M[k], xf(e.m), float(e.far) + 60 if e.get("far") != null else 0.0)
		elif e.has("sign"): sign_(W, e.sign, xf(e.m))
		elif e.has("letters"): letters_(Lt, e.letters, xf(e.m))
		elif e.has("board"): boards.append(e.m)
		elif e.has("vault"): vaults(root, e.vault, q)
	if not W.P.is_empty(): put(root, "signs", W.mesh())
	if not Lt.P.is_empty(): put(root, "letters", Lt.mesh())
	if shell: put(root, "dacglass", glass(-0.05, 19.4))
	D[("out" if shell else "in") + "_boards"] = boards
	if shell: D["bridges"] = gates
	for c in root.find_children("*", "MeshInstance3D", true, false): for s in (c as MeshInstance3D).mesh.get_surface_count(): tris += (c as MeshInstance3D).mesh.surface_get_array_index_len(s) / 3
	print(root.name, " pieces ", root.get_child_count(), " triangles ", tris); return root
func _init() -> void:
	D = JSON.parse_string(FileAccess.get_file_as_string("/home/claude/fg/bake_dac/dac.json")); F = load("res://ui/font/barlow-700.woff2"); var ff := FontFile.new(); ff.data = FileAccess.get_file_as_bytes("/home/claude/fg/font_bn2/package/files/hind-siliguri-bengali-600-normal.woff2"); ff.fallbacks = [F]; B = ff; var q := quarter()
	for k in [["shell", true, "out"], ["hall", false, "in"]]:
		var r := build(D[k[0]], k[1], q); var s := PackedScene.new(); s.pack(r); var p := "res://port/dhaka_%s.scn" % k[2]; print(p, " ", ResourceSaver.save(s, p, ResourceSaver.FLAG_COMPRESS), " ", FileAccess.get_file_as_bytes(p).size() / 1024, " kB")
	var J := {}
	for k in ["GLASS", "PLAN", "GATES", "plates", "solids", "upper", "esc", "spots", "low", "in_boards", "bridges"]: J[k] = D[k]
	var f := FileAccess.open("res://data/dhaka.json", FileAccess.WRITE); f.store_string(JSON.stringify(J)); f.close(); print("json ", FileAccess.get_file_as_bytes("res://data/dhaka.json").size() / 1024, " kB"); quit()

extends Node3D
## The SR-71 that builds itself: crew, frames, tanks, pipes, engines stage by stage, wheels, ribs and then the skin, piece by piece; and a see-through view.
## The frames and ribs are cut out of the plane's own shape, so they really fit inside it. Everything here is our own drawing.
const Solid := preload("res://src/solid.gd"); const Person := preload("res://src/person.gd"); const WebMat := preload("res://src/webmat.gd"); const Inside := preload("res://src/inside.gd"); const Phys := preload("res://src/phys.gd")
const TIME := 34.0
## what to read while it goes on: [from when, what]
const WORDS := [[0.0, "Two people fly it, in orange pressure suits like astronauts"], [0.09, "The frame: mostly titanium, because the skin gets hotter than a kitchen oven"], [0.24, "Six fuel tanks: about 36 tonnes. The fuel also cools the plane"], [0.36, "Two J58 engines. First the spike: it moves back 66 cm as the plane gets faster"],
	[0.43, "Fans squeeze the air, fire heats it, turbines drive the fans"], [0.50, "Six big pipes lead air round the engine straight into the afterburner"], [0.585, "Wing ribs and spars"], [0.655, "Wheels: there is aluminium powder in the rubber, against the heat"], [0.70, "Black skin: the colour throws the heat back out"], [0.955, "Mach 3.2, 25 km up. Nobody ever shot one down"]]
var m; var on := false; var t := 0.0; var play := true; var see := false; var mi: Array = []; var ghost: Array = []; var gm: ShaderMaterial; var pm: ShaderMaterial; var crew: Array = []; var ui: Control; var bar: HSlider; var word: Label; var made := false; var yaw := 0.7; var pitch := 0.24; var dist := 30.0; var touch := {}; var bPlay; var bSee; var sayd := -1; var real := false; var end_t := 0.0
var V := PackedVector3Array(); var N := PackedVector3Array(); var C := PackedColorArray(); var X := PackedVector2Array(); var A := PackedFloat32Array(); var B := PackedFloat32Array(); var n := 0
var rng := RandomNumberGenerator.new(); var tm: TriangleMesh; var skin: Array = []      # the skin's triangles: three places, three normals

# ---------------------------------------------------------------- pieces
func _piece(S, at: float, from: Vector3, spin := 1.5) -> void:
	for k in S.B:
		var b = S.B[k]
		if b.I.is_empty(): continue
		var box := AABB(b.P[b.I[0]], Vector3.ZERO)
		for i in b.I: box = box.expand(b.P[i])
		var c := box.get_center(); var turn := rng.randf_range(-spin, spin)
		for i in b.I: V.append(b.P[i]); N.append(b.N[i]); C.append(b.C[i]); X.append(Vector2(b.X[i].x, fmod(b.X[i].y, 2.0))); A.append_array(PackedFloat32Array([c.x, c.y, c.z, at])); B.append_array(PackedFloat32Array([from.x, from.y, from.z, turn]))
	n += 1
func _out(p: Vector3, far: float) -> Vector3: return (Vector3(p.x, p.y * 0.6 + 0.35, 0).normalized() * far + Vector3(rng.randf_range(-1, 1), rng.randf_range(0, 1), rng.randf_range(-1, 1)) * far * 0.35)
func _flush() -> void:
	if V.is_empty(): return
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = V; a[Mesh.ARRAY_NORMAL] = N; a[Mesh.ARRAY_COLOR] = C; a[Mesh.ARRAY_TEX_UV2] = X; a[Mesh.ARRAY_CUSTOM0] = A; a[Mesh.ARRAY_CUSTOM1] = B; var me := ArrayMesh.new()
	me.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)); var o := MeshInstance3D.new(); o.mesh = me; o.material_override = pm; o.custom_aabb = AABB(Vector3(-30, -12, -40), Vector3(60, 40, 80)); add_child(o); mi.append(o)
	V = PackedVector3Array(); N = V.duplicate(); C = PackedColorArray(); X = PackedVector2Array(); A = PackedFloat32Array(); B = PackedFloat32Array()

## how far the skin is from a middle line, in this direction
func _wall(c: Vector3, d: Vector3, most: float) -> float:
	var h: Dictionary = tm.intersect_segment(c, c + d * most); return most if h.is_empty() else c.distance_to(h.position)
func _ring(c: Vector3, most: float, sides := 36) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in sides: var a := TAU * i / sides; out.append(_wall(c, Vector3(cos(a), sin(a), 0), most))
	return out
func _hoop(S, col: int, c: Vector3, R: PackedFloat32Array, inn: float, deep: float, wide: float) -> void:
	var k := R.size(); var P := PackedVector3Array(); var Q := PackedVector3Array(); var I := PackedInt32Array()
	for i in k:
		var j := (i + 1) % k; var a := TAU * i / k; var b := TAU * j / k; var u := Vector3(cos(a), sin(a), 0); var w := Vector3(cos(b), sin(b), 0); var z := Vector3(0, 0, wide / 2)
		var r1: float = R[i] - inn; var r2: float = R[j] - inn; var o1 := c + u * r1; var o2 := c + w * r2; var i1 := c + u * maxf(0.04, r1 - deep); var i2 := c + w * maxf(0.04, r2 - deep)
		for q in [[o1 - z, o2 - z, i2 - z, i1 - z, Vector3(0, 0, -1)], [o1 + z, i1 + z, i2 + z, o2 + z, Vector3(0, 0, 1)], [i1 - z, i2 - z, i2 + z, i1 + z, -u]]: var o := P.size(); P.append_array(PackedVector3Array([q[0], q[1], q[2], q[3]])); Q.append_array(PackedVector3Array([q[4], q[4], q[4], q[4]])); I.append_array(PackedInt32Array([o, o + 1, o + 2, o, o + 2, o + 3]))
	S._add("steel", col, Transform3D.IDENTITY, P, Q, I)
func _mid(z: float) -> float:      # the height of the middle of the fuselage here
	var a: Dictionary = tm.intersect_segment(Vector3(0, 4, z), Vector3(0, -4, z)); var b: Dictionary = tm.intersect_segment(Vector3(0, -4, z), Vector3(0, 4, z)); return 0.0 if a.is_empty() or b.is_empty() else (a.position.y + b.position.y) / 2
func _add_skin(node: Node3D, root: Node3D, keep := true) -> void:
	for c in node.get_children():
		if c is Node3D: _add_skin(c, root, keep and not (str(c.name).begins_with("gear") or str(c.name).begins_with("wheel") or str(c.name).begins_with("low") or str(c.name) == "tub"))
	if node is MeshInstance3D and node.mesh != null and keep and node.visible:
		var x: Transform3D = root.global_transform.affine_inverse() * node.global_transform; var nb := x.basis.inverse().transposed()
		for s in node.mesh.get_surface_count():
			var a: Array = node.mesh.surface_get_arrays(s); var P: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var Q: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var I: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(P.size())); var glass: bool = str(node.name).contains("canopy")
			for i in range(0, I.size() - 2, 3): skin.append([x * P[I[i]], x * P[I[i + 1]], x * P[I[i + 2]], (nb * Q[I[i]]).normalized(), (nb * Q[I[i + 1]]).normalized(), (nb * Q[I[i + 2]]).normalized(), glass])

func build() -> void:
	made = true; rng.seed = 71; pm = ShaderMaterial.new(); pm.shader = load("res://shaders/piece.gdshader"); gm = ShaderMaterial.new(); gm.shader = load("res://shaders/ghost.gdshader"); var M: Node3D = m.model; _add_skin(M, M)
	var F := PackedVector3Array()
	for q in skin: F.append(q[0]); F.append(q[1]); F.append(q[2])
	tm = TriangleMesh.new(); tm.create_from_faces(F); var TI := 0xa39a86; var TI2 := 0x8d8571; var S
	# the two cockpits and the people
	for k in 2:
		var z := -14.36 + k * 1.95; S = Solid.new(); S.box("matt", 0x3a3f3a, 0.50, 0.10, 0.50, 0, -0.10, z + 0.05).box("matt", 0x3a3f3a, 0.50, 0.95, 0.12, 0, 0.36, z + 0.36, [0.22, 0, 0]).box("matt", 0x5c2b1c, 0.34, 0.24, 0.16, 0, 0.86, z + 0.42).box("steel", 0x80858a, 0.06, 1.2, 0.08, 0.24, 0.3, z + 0.46, [0.22, 0, 0]).box("steel", 0x80858a, 0.06, 1.2, 0.08, -0.24, 0.3, z + 0.46, [0.22, 0, 0]); _piece(S, 0.004 + k * 0.012, Vector3(0, 7, 0), 0.0)
		S = Solid.new(); S.box("matt", 0x22262a, 0.92, 0.42, 0.10, 0, 0.34, z - 0.74, [-0.2, 0, 0])
		for i in 9: S.tube("black", 0x0c0f12, 0.055, 0.055, 0.03, -0.32 + (i % 5) * 0.16, 0.44 - int(i / 5) * 0.15, z - 0.67, [PI / 2 - 0.2, 0, 0], 14)
		_piece(S, 0.03 + k * 0.012, Vector3(0, 4, -5))
		for sd in [-1, 1]:
			S = Solid.new(); S.box("matt", 0x2b3034, 0.20, 0.10, 0.95, sd * 0.42, 0.04, z - 0.15)
			for i in 8: S.box("steel", 0xb8bcbf, 0.03, 0.03, 0.05, sd * 0.42, 0.10, z - 0.52 + i * 0.1)
			_piece(S, 0.036 + k * 0.012, Vector3(sd * 6, 1, 0))
		S = Solid.new(); S.bar("matt", 0x15181b, Vector3(0, -0.05, z - 0.28), Vector3(0, 0.26, z - 0.33), 0.018).ball("matt", 0x15181b, 0.035, 0, 0.28, z - 0.33); _piece(S, 0.045 + k * 0.01, Vector3(0, 5, -2))
		var p := Person.new(); add_child(p); p.setup("jet", "o"); p.recorded = false; p.pose({"mode": "sit", "speed": 0.0, "seat": Inside.rest(), "look": [0.0, -0.05]}, 0.01); p.position = Vector3(0, 0.72, z) - p.sit_eye; p.set_meta("at", p.position); p.set_meta("t", 0.008 + k * 0.014); crew.append(p)
	# frames of the fuselage, from nose to tail
	var z := -20.2; var i := 0; var loft: Array = []
	while z < 10.9:
		var c := Vector3(0, _mid(z), z); var R := _ring(c, 1.45); var big := 0.0
		for r in R: big = maxf(big, r)
		if big > 0.09: S = Solid.new(); _hoop(S, TI if i % 3 else TI2, c, R, 0.035, clampf(big * 0.13, 0.03, 0.11), 0.05); _piece(S, 0.085 + 0.15 * (z + 20.2) / 31.0, _out(Vector3(0.4 if i % 2 else -0.4, 1, 0), 9.0), 2.5); loft.append([c, R])
		z += 0.56; i += 1
	# the long beams that join the frames
	for a in [20, 52, 90, 128, 160, 200, 235, 270, 305, 340]:
		for g in range(0, loft.size() - 1, 6):
			S = Solid.new(); var k := int(a / 10.0)
			for j in range(g, mini(g + 6, loft.size() - 1)): var u := Vector3(cos(deg_to_rad(a)), sin(deg_to_rad(a)), 0); var p0: Vector3 = loft[j][0] + u * (loft[j][1][k] - 0.06); var p1: Vector3 = loft[j + 1][0] + u * (loft[j + 1][1][k] - 0.06); S.bar("steel", TI, p0, p1, 0.022, -1.0, 5)
			_piece(S, 0.12 + 0.13 * g / loft.size(), _out(Vector3(cos(deg_to_rad(a)), sin(deg_to_rad(a)), 0), 8.0), 1.0)
	# six tanks
	var ends := [-9.6, -6.9, -4.1, -1.2, 2.0, 5.2, 8.4]
	for k in 6:
		S = Solid.new(); var z0: float = ends[k] + 0.07; var z1: float = ends[k + 1] - 0.07; var rows: Array = []
		for j in 7: var zz := lerpf(z0, z1, j / 6.0); var c := Vector3(0, _mid(zz), zz); rows.append([c, _ring(c, 1.30, 28)])
		var f := func(u: float, v: float) -> Vector3:
			var a := fposmod(u, 1.0) * 28; var b := clampf(v, 0, 1) * 6; var j := mini(5, int(b)); var q := int(a) % 28; var w := a - int(a); var fj := b - j; var r: float = lerpf(lerpf(rows[j][1][q], rows[j][1][(q + 1) % 28], w), lerpf(rows[j + 1][1][q], rows[j + 1][1][(q + 1) % 28], w), fj) * 0.80 * (1.0 if v > 0.02 and v < 0.98 else 0.86); var o: Vector3 = (rows[j][0] as Vector3).lerp(rows[j + 1][0], fj); return o + Vector3(cos(u * TAU) * r, sin(u * TAU) * r, 0)
		S.sheet("steel", 0xb9bdb9 if k % 2 else 0xaeb2ad, 28, 6, f, false, true)
		for e in [0, 6]:
			var P := PackedVector3Array([rows[e][0]]); var Q := PackedVector3Array([Vector3(0, 0, -1.0 if e == 0 else 1.0)]); var I := PackedInt32Array()
			for q in 29: P.append(f.call(q / 28.0, 0.0 if e == 0 else 1.0)); Q.append(Q[0]); if q < 28: I.append_array(PackedInt32Array([0, q + 2, q + 1] if e == 0 else [0, q + 1, q + 2]))
			S._add("steel", 0x9ea29e, Transform3D.IDENTITY, P, Q, I)
		for j in [1, 3, 5]:
			var c: Vector3 = rows[j][0]; var R2 := PackedFloat32Array()
			for r in rows[j][1]: R2.append(r * 0.815)
			_hoop(S, 0x7f847f, c, R2, 0.0, 0.03, 0.07)
		_piece(S, 0.235 + k * 0.014, Vector3(0, 9, 0), 0.4)
	# pipes and wires along the body
	var L := [[62, 0xc8ccd0, 0.030], [70, 0xb5502c, 0.018], [110, 0xc8ccd0, 0.030], [118, 0xd9a520, 0.016], [242, 0x3e6fa8, 0.022], [298, 0xb9bdb9, 0.034], [214, 0xb5502c, 0.018], [326, 0xd9a520, 0.016]]
	for q in L:
		for g in range(3, loft.size() - 2, 5):
			S = Solid.new(); var k := int(q[0] / 10.0)
			for j in range(g, mini(g + 5, loft.size() - 1)):
				var wob := 0.06 * sin(j * 1.9 + q[0]); var a0 := deg_to_rad(q[0] + wob * 60); var a1 := deg_to_rad(q[0] + 0.06 * sin((j + 1) * 1.9 + q[0]) * 60); var p0: Vector3 = loft[j][0] + Vector3(cos(a0), sin(a0), 0) * loft[j][1][k] * 0.87; var p1: Vector3 = loft[j + 1][0] + Vector3(cos(a1), sin(a1), 0) * loft[j + 1][1][k] * 0.87; S.bar("steel", q[1], p0, p1, q[2], -1.0, 6)
				if j % 3 == 0: S.tube("steel", 0x6c7176, q[2] * 1.7, q[2] * 1.7, 0.07, p0.x, p0.y, p0.z, [PI / 2, 0, 0], 8)
			_piece(S, 0.30 + 0.05 * rng.randf(), _out(Vector3(cos(deg_to_rad(q[0])), sin(deg_to_rad(q[0])), 0), 7.0), 2.0)
	# boxes of electronics in the nose and the long edges
	for k in 44:
		var zz := rng.randf_range(-18.6, -9.8); var c := Vector3(0, _mid(zz), zz); var sd := -1.0 if k % 2 else 1.0; var w := _wall(c, Vector3(sd, 0, 0), 1.45); var x := sd * rng.randf_range(0.45, 0.72) * w
		if w < 0.42: x = 0.0
		var hi := minf(0.20, (w - absf(x)) * 0.5); S = Solid.new(); var cc: int = [0x23282c, 0x8d9499, 0x4f5a4a, 0x1d3550, 0xb8a04a][k % 5]; var b := Vector3(clampf(hi * 1.2, 0.07, 0.22), hi, rng.randf_range(0.18, 0.42)); S.box("steel", cc, b.x, b.y, b.z, x, c.y, zz).box("black", 0x101214, b.x * 0.7, b.y * 0.5, 0.02, x, c.y, zz - b.z / 2 - 0.01); _piece(S, 0.27 + 0.08 * rng.randf(), _out(Vector3(sd, 0.4, 0), 6.0))
	# the engines: spike, fans, burners, turbines, the six pipes, the afterburner
	for sd in [-1, 1]:
		var ex: float = sd * 4.13; var ey := -0.05; var up := Vector3(0, 0, 0); var side := Vector3(sd * 8.0, 2.0, 0); var X90 := [PI / 2, 0, 0]; var at := func(a: float) -> float: return a + (0.006 if sd > 0 else 0.0)
		S = Solid.new(); S.tube("steel", 0x24272b, 0.46, 0.012, 2.2, ex, ey, -7.1 + 1.1, X90, 32); _piece(S, at.call(0.352), Vector3(0, 0, -11), 0.0)
		S = Solid.new(); S.tube("steel", 0x6f7377, 0.40, 0.47, 1.3, ex, ey, -4.3, X90, 28); _piece(S, at.call(0.362), Vector3(0, 0, -10), 0.0)
		for k in 9:      # nine rows of turning blades
			var zz := -3.45 + k * 0.17; var r1 := 0.64 - k * 0.012; S = Solid.new(); S.tube("steel", 0x777d82, 0.30 + k * 0.022, 0.30 + k * 0.022, 0.07, ex, ey, zz, X90, 24)
			for j in 26: var a := TAU * j / 26; S.box("steel", 0xc3c8cc, 0.052, r1 - 0.30 - k * 0.022, 0.012, ex - sin(a) * (r1 + 0.30 + k * 0.022) / 2, ey + cos(a) * (r1 + 0.30 + k * 0.022) / 2, zz, [0, 0, a])
			_piece(S, at.call(0.385 + k * 0.006), Vector3(0, 0, -9.0) if k % 2 else side, 6.0)
		for k in 2: S = Solid.new(); S.sheet("steel", 0xa7abae, 30, 2, func(u: float, v: float) -> Vector3: var a := PI * (u + k); return Vector3(ex + cos(a) * 0.68, ey + sin(a) * 0.68, lerpf(-3.55, -1.95, v)), false, true); if k == 1: _piece(S, at.call(0.455), Vector3(0, -6, 0), 0.0)
		for j in 8: var a := TAU * j / 8; S = Solid.new(); S.tube("steel", 0xb07b45, 0.115, 0.115, 0.85, ex + cos(a) * 0.40, ey + sin(a) * 0.40, -1.35, X90, 14).tube("steel", 0x6a4a30, 0.06, 0.115, 0.14, ex + cos(a) * 0.40, ey + sin(a) * 0.40, -0.86, X90, 14); _piece(S, at.call(0.450 + j * 0.003), Vector3(cos(a), sin(a), 0) * 6.0, 3.0)
		for k in 2:
			S = Solid.new(); var zz := -0.62 + k * 0.2; S.tube("steel", 0x7c6a58, 0.34, 0.34, 0.09, ex, ey, zz, X90, 24)
			for j in 34: var a := TAU * j / 34; S.box("steel", 0xa88e70, 0.045, 0.24, 0.014, ex - sin(a) * 0.46, ey + cos(a) * 0.46, zz, [0, 0.5, a])
			_piece(S, at.call(0.478 + k * 0.007), side, 6.0)
		for j in 6:      # the pipes that made this engine famous
			var a := TAU * (j + 0.5) / 6; var r := 0.76; S = Solid.new(); var u := Vector3(cos(a), sin(a), 0); var o := Vector3(ex, ey, 0); S.bar("steel", 0xc9b48a, o + u * 0.62 + Vector3(0, 0, -2.75), o + u * r + Vector3(0, 0, -2.45), 0.095, -1.0, 12).bar("steel", 0xc9b48a, o + u * r + Vector3(0, 0, -2.47), o + u * r + Vector3(0, 0, -0.1), 0.095, -1.0, 12).bar("steel", 0xc9b48a, o + u * r + Vector3(0, 0, -0.12), o + u * 0.62 + Vector3(0, 0, 0.3), 0.095, -1.0, 12); _piece(S, at.call(0.498 + j * 0.005), u * 7.0, 1.5)
		S = Solid.new(); S.tube("steel", 0x8b7d68, 0.03, 0.33, 0.9, ex, ey, 0.05, X90, 22); _piece(S, at.call(0.50), Vector3(0, 0, 9), 0.0)
		for k in 3:
			S = Solid.new(); _hoop(S, 0x55483b, Vector3(ex, ey, 1.0 + k * 0.10), _even(0.20 + k * 0.15), 0.0, 0.035, 0.07)
			for j in 6: var a := TAU * j / 6 + k * 0.5; S.bar("steel", 0x55483b, Vector3(ex + cos(a) * 0.08, ey + sin(a) * 0.08, 1.0 + k * 0.1), Vector3(ex + cos(a) * 0.60, ey + sin(a) * 0.60, 1.0 + k * 0.1), 0.012, -1.0, 5)
			_piece(S, at.call(0.525 + k * 0.004), Vector3(0, 0, 9), 3.0)
		for k in 4: S = Solid.new(); var z0 := 0.30 + k * 1.25; S.sheet("steel", [0x9a8a72, 0x86705a, 0x7a6a66, 0x6d6770][k], 34, 2, func(u: float, v: float) -> Vector3: var a := TAU * 0.80 * u + PI * 0.70; return Vector3(ex + cos(a) * 0.63, ey + sin(a) * 0.63, lerpf(z0, z0 + 1.22, v)), false, true); _hoop(S, 0x5f564c, Vector3(ex, ey, z0 + 0.04), _even(0.67), 0.0, 0.05, 0.06); _piece(S, at.call(0.532 + k * 0.008), Vector3(0, 0, 10), 1.0)
		for j in 12: var a := TAU * j / 12; S = Solid.new(); S.box("steel", 0x3b3a3c, 0.30, 0.025, 1.0, ex - sin(a) * 0.62, ey + cos(a) * 0.62, 5.9, [-0.07, 0, a]); _piece(S, at.call(0.560 + j * 0.0012), Vector3(-sin(a), cos(a), 0.8) * 6.0, 2.0)
		z = -5.0      # the frames round the engine
		while z < 6.6:
			var c := Vector3(ex, ey, z); var R := _ring(c, 1.12, 32); S = Solid.new(); _hoop(S, TI, c, R, 0.03, 0.075, 0.05); _piece(S, at.call(0.335 + 0.04 * (z + 5) / 11.6), _out(Vector3(sd, 0.6, 0), 8.0), 2.0); z += 0.72
	# ribs (front to back) and spars (across) of the wings
	for sd in [-1, 1]:
		for x in [1.75, 2.25, 2.75, 5.45, 5.95, 6.45, 6.95, 7.4]:
			S = Solid.new(); if _web(S, TI if int(x * 2) % 2 else TI2, Vector3(sd * x, 0, -6.0), Vector3(sd * x, 0, 9.4), 52): _piece(S, 0.580 + 0.045 * absf(x - 1.7) / 6.0, Vector3(sd * 5.0, 7, 0), 1.0)
		for zz in [-2.6, -1.2, 0.2, 1.6, 3.0, 4.4, 5.8, 7.2]:
			for q in [[1.45, 3.15], [5.15, 7.7]]: S = Solid.new(); if _web(S, TI2, Vector3(sd * q[0], 0, zz), Vector3(sd * q[1], 0, zz), 16): _piece(S, 0.600 + 0.04 * rng.randf(), Vector3(sd * 8.0, 3, 0), 1.0)
	# the wheels: the plane's own
	for k in ["gearN", "gearL", "gearR"]:
		if M.nodes.has(k): _own(M.nodes[k], M, 0.655 + (0.0 if k == "gearN" else 0.012), Vector3(0, -7, 0) if k == "gearN" else Vector3(-9 if k == "gearL" else 9, -2, 0))
	# the skin: cut into panels, nose first
	var cells := {}
	for q in skin:
		var c: Vector3 = (q[0] + q[1] + q[2]) / 3; var nn: Vector3 = ((q[1] - q[0]) as Vector3).cross(q[2] - q[0]); if nn.dot(q[3]) < 0: nn = -nn
		var key := Vector3i(roundi(c.x / 1.15), 0 if absf(nn.normalized().y) < 0.35 else (1 if nn.y > 0 else -1), roundi(c.z / 1.25)) if not q[6] else Vector3i(99, 0, 0)
		if not cells.has(key): cells[key] = []
		cells[key].append(q)
	var black := Solid._col(0x17191c); var glass := Solid._col(0x0a0d10)
	for key in cells:
		var box := AABB(cells[key][0][0], Vector3.ZERO)
		for q in cells[key]: box = box.expand(q[0]).expand(q[1]).expand(q[2])
		var c := box.get_center(); var at := 0.70 + 0.165 * clampf((c.z + 21.0) / 32.0, 0, 1) + 0.012 * rng.randf() + (0.012 if key.y < 0 else 0.0); var from := _out(Vector3(c.x * 0.5, 1.0 if key.y >= 0 else -0.5, 0), 8.0); if key.y < 0: from.y = -absf(from.y) * 0.35
		var turn := rng.randf_range(-2, 2); var shade := black * rng.randf_range(0.85, 1.25)
		for q in cells[key]:
			for j in 3: V.append(q[j]); N.append(q[3 + j]); C.append(glass if q[6] else shade); X.append(Vector2(0.08, 0.2) if q[6] else Vector2(0.48, 0.25)); A.append_array(PackedFloat32Array([c.x, c.y, c.z, at])); B.append_array(PackedFloat32Array([from.x, from.y, from.z, turn]))
		n += 1
		if V.size() > 180000: _flush()
	_flush()
	# the same skin made of light, for looking through it
	var a := []; a.resize(Mesh.ARRAY_MAX); var GP := PackedVector3Array(); var GN := PackedVector3Array()
	for q in skin:
		for j in 3: GP.append(q[j]); GN.append(q[3 + j])
	a[Mesh.ARRAY_VERTEX] = GP; a[Mesh.ARRAY_NORMAL] = GN; var me := ArrayMesh.new(); me.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); var g := MeshInstance3D.new(); g.mesh = me; g.material_override = gm; g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; g.visible = false; add_child(g); ghost.append(g); skin = []
static func _even(r: float) -> PackedFloat32Array:
	var o := PackedFloat32Array(); o.resize(30); o.fill(r); return o
## a wall inside the wing between two places: as high as the wing is there, with round holes to save weight
func _web(S, col: int, p: Vector3, q: Vector3, k: int) -> bool:
	var d := (q - p) / k; var ok := false; var w := (q - p).normalized().cross(Vector3.UP) * 0.02; var was := []
	for i in k + 1:
		var c := p + d * i; var a: Dictionary = tm.intersect_segment(c + Vector3(0, 2, 0), c - Vector3(0, 2, 0)); var b: Dictionary = tm.intersect_segment(c - Vector3(0, 2, 0), c + Vector3(0, 2, 0)); var h := [] if a.is_empty() or b.is_empty() or a.position.y - b.position.y < 0.05 else [Vector3(c.x, a.position.y - 0.02, c.z), Vector3(c.x, b.position.y + 0.02, c.z)]
		if not h.is_empty() and not was.is_empty():
			ok = true; var hole: bool = i % 4 in [1, 2] and h[0].y - h[1].y > 0.16; var e := 0.30
			if hole: S.quad("steel", col, was[0], h[0], h[0].lerp(h[1], e), was[0].lerp(was[1], e)); S.quad("steel", col, was[1], h[1], h[1].lerp(h[0], e), was[1].lerp(was[0], e))
			else: S.quad("steel", col, was[0], h[0], h[1], was[1])
			for j in 2: S.quad("steel", col, was[j] - w * 1.6, h[j] - w * 1.6, h[j] + w * 1.6, was[j] + w * 1.6)
		was = h
	return ok
## parts of the plane's own model that fly in as they are
func _own(node: Node3D, M: Node3D, at: float, from: Vector3) -> void:
	var todo: Array = [node]
	while not todo.is_empty():
		var q: Node3D = todo.pop_back()
		for c in q.get_children(): if c is Node3D: todo.append(c)
		if q is MeshInstance3D and q.mesh != null:
			var x: Transform3D = M.global_transform.affine_inverse() * q.global_transform; var box: AABB = x * q.mesh.get_aabb(); var c := box.get_center(); var wheel: bool = str(q.name).begins_with("wheel"); var col := Solid._col(0x2c2d2f if wheel else 0xbfc3c6)
			for s in q.mesh.get_surface_count():
				var a: Array = q.mesh.surface_get_arrays(s); var I: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(a[Mesh.ARRAY_VERTEX].size()))
				for i in I: V.append(x * a[Mesh.ARRAY_VERTEX][i]); N.append((x.basis * a[Mesh.ARRAY_NORMAL][i]).normalized()); C.append(col); X.append(Vector2(0.85 if wheel else 0.4, 0.0 if wheel else 0.6)); A.append_array(PackedFloat32Array([c.x, c.y, c.z, at + (0.01 if wheel else 0.0)])); B.append_array(PackedFloat32Array([from.x, from.y, from.z, 2.0 if wheel else 0.5]))
			n += 1

# ---------------------------------------------------------------- the page
func open() -> void:
	if not made:
		var was: Transform3D = m.model.global_transform; build(); m.model.global_transform = was; print("pieces: ", n)
	global_transform = m.model.global_transform; on = true; visible = true; t = 0.0; play = true; see = false; real = false; end_t = 0.0; sayd = -1; yaw = 2.45; pitch = 0.20; dist = 27.0; _page(); m.H.home.visible = false; m.model.visible = false; m.yard.visible = false
func close() -> void:
	on = false; visible = false; m.model.visible = true; m.H.home.visible = true; m.yard.visible = true
	if ui != null: ui.queue_free(); ui = null
func _page() -> void:
	var H = m.H; ui = Control.new(); ui.set_anchors_preset(Control.PRESET_FULL_RECT); ui.mouse_filter = Control.MOUSE_FILTER_STOP; H.add_child(ui); ui.gui_input.connect(_finger)
	word = H.shade(H.lab("", 20, 600)); word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; word.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; word.mouse_filter = Control.MOUSE_FILTER_IGNORE; ui.add_child(word); H.pin(word, 0.5, 0, 0.5, 0, -minf(330, H.size.x / 2 - 20), H.inset[1] + 40, minf(330, H.size.x / 2 - 20), H.inset[1] + 96)
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 10); ui.add_child(row); H.pin(row, 0, 1, 1, 1, H.inset[0] + 16, -64, -(H.inset[2] + 16), -16)
	bPlay = H.button("xPlay", "Stop", "", "", "feet"); row.add_child(bPlay); bPlay.tapped.connect(func() -> void:
		if t >= 1.0: t = 0.0; real = false; see = false; end_t = 0.0; play = true
		else: play = not play)
	bar = HSlider.new(); bar.max_value = 1.0; bar.step = 0.001; bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL; bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER; bar.custom_minimum_size.y = 44; row.add_child(bar); bar.value_changed.connect(func(v: float) -> void:
		if absf(v - t) > 0.002: t = v; play = false; real = false; end_t = 0.0)
	bSee = H.button("xSee", "See through", "", "", "feet"); row.add_child(bSee); bSee.tapped.connect(func() -> void: see = not see)
	var x = H.button("xClose", "Close", "", "", "feet"); row.add_child(x); x.tapped.connect(close)
func _finger(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed: touch[e.index] = e.position
		else: touch.erase(e.index)
	elif e is InputEventScreenDrag and touch.has(e.index):
		if touch.size() == 1: yaw -= e.relative.x * 0.006; pitch = clampf(pitch + e.relative.y * 0.005, -0.06, 1.35)
		else:
			var was: float = touch.values()[0].distance_to(touch.values()[1]); touch[e.index] = e.position; var now: float = touch.values()[0].distance_to(touch.values()[1]); dist = clampf(dist * was / maxf(now, 1), 6, 60)
		touch[e.index] = e.position
	elif e is InputEventMouseButton and e.pressed: dist = clampf(dist * (0.9 if e.button_index == MOUSE_BUTTON_WHEEL_UP else (1.1 if e.button_index == MOUSE_BUTTON_WHEEL_DOWN else 1.0)), 6, 60)
func draw(dt: float, cam: Camera3D) -> void:
	if not on: return
	if m.screen != "home" or m.P.id != "sr71": close(); return
	if play: t = minf(1.0, t + dt / TIME)
	if t >= 1.0: end_t += dt
	if touch.is_empty(): yaw += dt * 0.10
	bar.set_value_no_signal(t); var i := 0
	while i < WORDS.size() - 1 and t >= WORDS[i + 1][0]: i += 1
	if i != sayd: sayd = i; word.text = WORDS[i][1]
	m.H.txt("xPlay", "Again" if t >= 1.0 else ("Stop" if play else "Go on")); bSee.on = see
	var skin_t := minf(t, 0.694) if see else t; pm.set_shader_parameter("t", skin_t); real = t >= 1.0 and not see and end_t > 0.4; m.model.visible = real
	for o in mi: o.visible = not real
	for g in ghost: g.visible = see
	gm.set_shader_parameter("t", fmod(Time.get_ticks_msec() / 1000.0, 100.0))
	for p in crew: var k := 1.0 - clampf((t - float(p.get_meta("t"))) / 0.06, 0, 1); p.visible = not real and k < 1.0; p.position = (p.get_meta("at") as Vector3) + Vector3(0, 6.0 * k * k * k, 0)
	# the camera walks along with the work: nose first, then the engines, then the whole plane
	var go := func(a: float, b: float) -> float: var x := clampf((t - a) / (b - a), 0, 1); return x * x * (3 - 2 * x)
	var zz: float = lerpf(-13.4, -5.0, go.call(0.05, 0.2)); zz = lerpf(zz, 0.0, go.call(0.3, 0.4)); var near: float = lerpf(0.24, 0.9, go.call(0.05, 0.22)); near = lerpf(near, 0.52, go.call(0.34, 0.42)); near = lerpf(near, 1.0, go.call(0.56, 0.66)); var xx: float = 2.6 * (go.call(0.34, 0.42) - go.call(0.56, 0.66)) * signf(sin(yaw)); zz = lerpf(zz, -3.0, go.call(0.56, 0.66))
	var c: Vector3 = global_transform * Vector3(xx, 0.1, zz); var d := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * dist * near * (1.25 if cam.get_viewport().get_visible_rect().size.aspect() < 1.0 else 1.0); var at := c + global_transform.basis * d; var gr: float = m.World.height(at.x, at.z) + 0.5; at.y = maxf(at.y, gr); cam.look_at_from_position(at, c, Vector3.UP); cam.fov = 46; cam.near = 0.1

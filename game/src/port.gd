extends Node3D
## The control tower you can walk up in (or take the lift), with its screens and the job of tower controller, and the wash bay (port.js, buildTower, buildWash).
const WebMat := preload("res://src/webmat.gd")
const Solid := preload("res://src/solid.gd")
const Rooms := preload("res://src/rooms.gd")
const Terminal := preload("res://src/terminal.gd")
const Airport := preload("res://src/airport.gd")
const Yard := preload("res://src/yard.gd")
const World := preload("res://src/world.gd")
const Nav := preload("res://src/nav.gd")
const WHITE := 0xe6e8ea; const STEEL := 0xb4babe; const DARK := 0x262b30; const FLY := 1.9; const RUNS := 1.4; const STAIRS := 6; const W := 2.35; const H := FLY * 2 * STAIRS
static var dirt_mat: ShaderMaterial
static var parts := {}

var m; var T = null; var wash = null; var floors: Array = []; var inn: Node3D; var top: Node3D; var pics: Array = []; var pic_t := 0.0; var pic_i := 0
var work := false; var dirt := 0.0; var bath := false; var bath_t := 0.0; var dirty := false; var washing := 0.0; var key := ""

static func _ring(S, k: String, c: int, r0: float, r1: float, y0: float, y1: float, skip := -1) -> void:
	for i in 8:
		if i == skip: continue
		var a := i / 8.0 * TAU + PI / 8; var b := a + PI / 4; var p := func(r: float, t: float, y: float) -> Vector3: return Vector3(sin(t) * r, y, -cos(t) * r)
		var q := [p.call(r0, a, y0), p.call(r0, b, y0), p.call(r1, b, y1), p.call(r1, a, y1)]; S.quad(k, c, q[0], q[1], q[2], q[3]); S.quad(k, c, q[3], q[2], q[1], q[0])
static func _outside(O) -> void:
	# the shaft with a strip of windows, the wide top, the roof with its aerials
	_ring(O, "stone", 0xb9ad98, 4.0, 3.6, 0, 3.2, 3); _ring(O, "conc", 0xcdc9be, 3.6, 3.45, 3.2, H - 2.6); _ring(O, "panel", WHITE, 3.45, 5.5, H - 2.6, H - 0.4); _ring(O, "panel", 0x2b5b8c, 5.52, 5.52, H - 0.4, H + 0.12); _ring(O, "panel", WHITE, 5.5, 5.5, H + 0.1, H + 0.85); _ring(O, "panel", WHITE, 6.4, 6.4, H + 3.0, H + 3.4)
	O.tube("felt", 0x8d8f8c, 6.4, 6.4, 0.06, 0, H + 3.42, 0, [0, PI / 8, 0], 8).tube("panel", 0xb4babc, 6.3, 5.9, 0.08, 0, H + 2.99, 0, [0, PI / 8, 0], 8).tube("panel", WHITE, 2.2, 2.4, 1.1, 0, H + 3.95, 0, null, 16)
	for i in 8: var a := i / 8.0 * TAU + PI / 8; O.bar("conc", 0xc0bcb0, Vector3(sin(a) * 3.62, 3.0, -cos(a) * 3.62), Vector3(sin(a) * 3.47, H - 2.5, -cos(a) * 3.47), 0.22, 0.20, 8)
	var y := 6.6
	while y < H - 3: _ring(O, "conc", 0xb3afa4, 3.62, 3.62, y, y + 0.12); y += 3.44
	_ring(O, "chequer", 0x8d9294, 5.5, 6.55, H - 0.44, H - 0.42); _ring(O, "steel", 0x6d777c, 6.56, 6.56, H - 0.56, H - 0.40)
	for y2 in [H + 0.12, H + 0.62]:
		for i in 8: var a := i / 8.0 * TAU + PI / 8; var b := a + PI / 4; O.bar("steel", STEEL, Vector3(sin(a) * 6.5, y2, -cos(a) * 6.5), Vector3(sin(b) * 6.5, y2, -cos(b) * 6.5), 0.025, 0.025, 6)
	for i in 24: var a := PI / 8 + (i / 3) * PI / 4; var b := a + PI / 4; var t := (i % 3) / 3.0; var x := sin(a) * (1 - t) + sin(b) * t; var z := cos(a) * (1 - t) + cos(b) * t; O.bar("steel", STEEL, Vector3(x * 6.5, H - 0.42, -z * 6.5), Vector3(x * 6.5, H + 0.62, -z * 6.5), 0.022, 0.022, 6)
	for i in 6: O.tube("steel", STEEL, 0.03, 0.04, 2.4 + (i % 3), sin(i * 1.05) * 4.6, H + 4.4 + (i % 3) / 2.0, cos(i * 1.05) * 4.6, null, 8)
	O.tube("lamp", 0xff3020, 0.16, 0.16, 0.3, 0, H + 4.7, 0).ball("body", WHITE, 0.9, 0, H + 5.3, 0)
	for i in STAIRS * 2: O.box("black", 0x1a2429, 0.9, 1.2, 0.05, 0, 3.9 + i * 1.72, -3.24).box("panel", 0x8c959b, 1.06, 0.08, 0.16, 0, 3.26 + i * 1.72, -3.28).box("panel", 0x8c959b, 1.06, 0.08, 0.12, 0, 4.54 + i * 1.72, -3.26)
	for s in [-1, 1]: O.box("body", 0x4a5056, 0.14, 2.5, 0.3, s * 0.75, 1.25, 3.68)
	O.box("body", 0x2b5b8c, 1.8, 0.4, 0.2, 0, 2.72, 3.74)
	# eight tilted panes and the posts between them
	for i in 8:
		var a := i / 8.0 * TAU + PI / 8; var b := a + PI / 4; var p := func(r: float, t: float, y3: float) -> Vector3: return Vector3(sin(t) * r, y3, -cos(t) * r)
		O.quad("pane", 0xffffff, p.call(5.42, a, H + 0.85), p.call(5.42, b, H + 0.85), p.call(6.1, b, H + 3.0), p.call(6.1, a, H + 3.0)); var c: Vector3 = p.call(5.76, a, H + 1.92); O.box("body", 0x3a4046, 0.13, 2.28, 0.16, c.x, c.y, c.z, [0.306 * cos(a), -a, 0])
static func _flight(I, x: float, y0: float, d: float) -> void:
	var n := 11; var r := FLY / n; var t := RUNS * 2 / n
	for i in n: I.box("tile", 0x92979b, 1.05, 0.05, t + 0.04, x, y0 + (i + 1) * r - 0.025, d * (-RUNS + (i + 0.5) * t) * -1).box("wall", 0xa9adaf, 1.05, r, 0.02, x, y0 + (i + 0.5) * r, d * (-RUNS + i * t) * -1)
	var a := atan2(FLY, RUNS * 2) * d; var l := Vector2(FLY, RUNS * 2).length(); var e := 0.1 if x > 0 else -0.1; I.box("steel", STEEL, 0.05, 0.05, l, e, y0 + FLY / 2 + 0.95, 0, [a, 0, 0]).box("gloss", 0x6a7176, 0.04, 0.22, l, e, y0 + FLY / 2 - 0.02, 0, [a, 0, 0])
	for i in 6: I.box("steel", STEEL, 0.025, 0.95, 0.025, e, y0 + FLY * (i + 0.5) / 6 + 0.48, d * (-RUNS + RUNS * 2 * (i + 0.5) / 6) * -1)
static func _inside(I) -> void:      # walls, steps going round, landings
	for q in [[-W - 0.05, 0.0, 0.1, W * 2], [W + 0.05, 0.0, 0.1, W * 2], [0.0, -W - 0.05, W * 2, 0.1]]: I.box("wall", 0xc9cbc9, q[2], H, q[3], q[0], H / 2, q[1])
	I.box("wall", 0xc9cbc9, W - 0.75, 2.4, 0.1, -(W + 0.75) / 2, 1.2, W + 0.05).box("wall", 0xc9cbc9, W - 0.75, 2.4, 0.1, (W + 0.75) / 2, 1.2, W + 0.05).box("wall", 0xc9cbc9, W * 2, H - 2.4, 0.1, 0, (H + 2.4) / 2, W + 0.05).box("tile", 0x7d8286, W * 2 + 1.2, 0.3, W * 2 + 1.6, 0, 0.03, 0.3)
	for k in STAIRS:
		var y := k * FLY * 2; _flight(I, -1.2, y, 1); _flight(I, 1.2, y + FLY, -1); I.box("tile", 0x8a8f93, W * 2, 0.12, W - RUNS, 0, y + FLY - 0.06, -(W + RUNS) / 2)
		if k < STAIRS - 1: I.box("tile", 0x8a8f93, W * 2, 0.12, W - RUNS, 0, y + FLY * 2 - 0.06, (W + RUNS) / 2)
		I.box("lamp", 0xfff0da, 0.8, 0.05, 0.12, 0, y + FLY + 2.0 - (0.35 if k == STAIRS - 1 else 0.0), -W + 0.06).box("lamp", 0xfff0da, 0.8, 0.05, 0.12, 0, y + 2.5, W - 0.02)
static func _topmost(R) -> void:      # the room at the top: the hole of the last steps has a rail round it, desks under the windows on six sides
	var slab := func(x0: float, x1: float, z0: float, z1: float) -> void: if x1 - x0 > 0.01 and z1 - z0 > 0.01: R.box("carpet", 0x39434d, x1 - x0 + 0.03, 0.1, z1 - z0 + 0.03, (x0 + x1) / 2, H - 0.05, (z0 + z1) / 2)
	for q in [[-4.95, 4.95, -1.4, 1.4], [-4.95, 4.95, 1.4, 2.05], [-4.95, 4.95, -2.05, -1.4], [-3.5, 3.5, 2.05, 3.5], [-3.5, 3.5, -3.5, -2.05], [-2.05, 2.05, 3.5, 4.95], [-2.05, 2.05, -4.95, -3.5]]:
		if q[2] == -1.4: slab.call(q[0], 0.1, q[2], q[3]); slab.call(W, q[1], q[2], q[3])
		else: slab.call(q[0], q[1], q[2], q[3])
	for a in [-1, 1]:
		for b in [-1, 1]:
			for q in [[[4.95, 2.05], [3.5, 3.5], [3.5, 2.05]], [[3.5, 3.5], [2.05, 4.95], [2.05, 3.5]]]:
				var v: Array = q.map(func(e): return Vector3(a * e[0], H, b * e[1])); R.quad("carpet", 0x39434d, v[0], v[1], v[2], v[2]); R.quad("carpet", 0x39434d, v[2], v[1], v[0], v[0])
	_ring(R, "wall", 0xb9bdbf, 5.36, 5.36, H, H + 0.85); R.tube("wall", 0xdadcda, 5.95, 5.95, 0.04, 0, H + 2.94, 0, [0, PI / 8, 0], 8)
	for q in [[-2.4, 0.0], [2.4, 0.0], [0.0, -2.4], [0.0, 2.4]]: R.box("lamp", 0xfff0dc, 0.5, 0.03, 0.5, q[0], H + 2.91, q[1])
	for q in [[0.1, 0.1, -RUNS, RUNS], [W, W, -RUNS, RUNS], [0.1, W, RUNS, RUNS]]: for y in [1.0, 0.5]: R.box("steel", STEEL, maxf(0.04, q[1] - q[0]), 0.04, maxf(0.04, q[3] - q[2]), (q[0] + q[1]) / 2, H + y, -(q[2] + q[3]) / 2)
	for q in [[0.1, RUNS], [0.1, -RUNS], [W, RUNS], [W, -RUNS]]: R.box("steel", STEEL, 0.05, 1.0, 0.05, q[0], H + 0.5, -q[1])
	for i in 8:
		if i == 3 or i == 4: continue
		var a := (i + 1) / 8.0 * TAU; var r := 4.35; R.push(sin(a) * r, H, -cos(a) * r, [0, -a, 0]).box("gloss", 0xc9ccca, 3.0, 0.05, 0.9, 0, 0.78, 0).box("gloss", 0x4a5157, 2.9, 0.76, 0.5, 0, 0.38, -0.16).box("gloss", 0x33393e, 2.6, 0.12, 0.3, 0, 0.86, -0.28)
		for e in [-0.85, 0.0, 0.85]: R.box("gloss", DARK, 0.74, 0.46, 0.05, e, 1.1, -0.26, [-0.22, 0, 0]).box("gloss", DARK, 0.1, 0.2, 0.08, e, 0.9, -0.3)
		R.box("gloss", 0x22272b, 0.42, 0.02, 0.15, -0.4, 0.815, 0.2).box("gloss", 0x22272b, 0.42, 0.02, 0.15, 0.45, 0.815, 0.2).tube("gloss", DARK, 0.05, 0.06, 0.03, 1.2, 0.82, 0.12).tube("steel", STEEL, 0.008, 0.008, 0.3, 1.2, 0.96, 0.12, [0.2, 0, 0], 6).tube("black", 0x101214, 0.025, 0.02, 0.06, 1.2, 1.12, 0.15)
		R.soft("cloth", 0x2e3a46, 0.5, 0.09, 0.48, 0, 0.48, 0.85, null, 0.04).soft("cloth", 0x2e3a46, 0.46, 0.6, 0.08, 0, 0.86, 1.1, [0.12, 0, 0], 0.04).tube("steel", STEEL, 0.03, 0.03, 0.4, 0, 0.25, 0.86).tube("steel", STEEL, 0.28, 0.3, 0.04, 0, 0.05, 0.86); R.pop()
static func _bay(S) -> void:
	var R := 40.0
	for s in [-1, 1]:
		S.box("body", 0xdfe8ee, 0.4, 0.02, R * 2, s * R, 0.09, 0).box("body", 0xdfe8ee, R * 2, 0.02, 0.4, 0, 0.09, s * R)
		for e in [-1, 1]: S.tube("body", 0x2b6ea0, 0.28, 0.36, 9, s * R, 4.5, e * R * 0.62).box("steel", STEEL, 2.6, 0.2, 0.2, s * (R - 1.2), 9, e * R * 0.62).ball("steel", STEEL, 0.32, s * (R - 2.5), 9, e * R * 0.62).box("body", 0x2b6ea0, 1.6, 1.8, 1.6, s * (R + 1.4), 0.9, e * R * 0.62)
		for i in 11: S.box("steel", STEEL, 0.22, 0.14, 4.6, s * 30, 0.14, -30 + i * 6)
	S.box("matt", 0x3c4347, 1.0, 0.03, 60, 0, 0.09, 0)
func _piece(k: String, make: Callable, room: bool) -> Node3D:
	Rooms._mats(); Terminal.skins()
	if not parts.has("room"): var r: ShaderMaterial = Rooms.mat.duplicate(); r.set_shader_parameter("u_free", 1.0); parts["room"] = r
	if not parts.has(k): var S := Solid.new(); S.hall = room; S.mixed = not room; make.call(S); parts[k] = S.meshes()
	var g := Node3D.new(); var M: Dictionary = parts[k]
	for q in M: var mi := MeshInstance3D.new(); mi.mesh = M[q]; mi.material_override = {"hall": parts.room, "pane": WebMat.of(Terminal.pane)}.get(q, Airport.surface()); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if q == "shell" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visibility_range_end = 9000.0; g.add_child(mi)
	return g
func _sign(g: Node3D, text: String, w: float, h: float, bg: int, at: Vector3, turn: float, fg := 0xffffff) -> void: var q := Rooms.plate(text, w, h, bg, 0.7, fg, 900.0); q.position = at; q.rotation.y = turn; g.add_child(q)

func _tower(x: float, z: float, h: float) -> Dictionary:
	var g := Node3D.new(); add_child(g); g.add_child(_piece("out", _outside, false)); inn = _piece("in", _inside, true); top = _piece("top", _topmost, true); g.add_child(inn); g.add_child(top); _sign(g, "Control tower", 1.7, 0.34, 0x2b5b8c, Vector3(0, 2.72, 3.85), 0)
	for k in STAIRS: _sign(inn, str(k + 1), 0.4, 0.4, 0xc9cbc9, Vector3(-W + 0.02, k * FLY * 2 + 1.5, W - 0.5), PI / 2, 0x2b5b8c)
	pics.clear()
	for i in 3: var v := SubViewport.new(); v.size = Vector2i(512, 320); v.disable_3d = true; v.render_target_update_mode = SubViewport.UPDATE_DISABLED; g.add_child(v); var pg := Page.new(self, i); v.add_child(pg); pics.append(v)
	var n := 0; var ms := pics.map(func(v): var s := ShaderMaterial.new(); s.shader = load("res://shaders/room_pic.gdshader"); s.set_shader_parameter("u_page", v.get_texture()); return s)
	for i in 8:
		if i == 3 or i == 4: continue
		var a := (i + 1) / 8.0 * TAU; var d := Node3D.new(); d.position = Vector3(sin(a) * 4.35, H, -cos(a) * 4.35); d.rotation.y = -a; top.add_child(d)
		for e in [-0.85, 0.0, 0.85]: var mi := MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = Vector2(0.68, 0.4); mi.mesh = qm; mi.material_override = ms[n % 3]; mi.position = Vector3(e, 1.105, -0.233); mi.rotation.x = -0.22; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; d.add_child(mi); n += 1
	var y := World.height(x, z); g.position = Vector3(x, y, z); g.rotation.y = -h
	# the floors: the steps and landings of the shaft, and the room at the top, only as wide as what the desks leave free
	var P := [[-W, W, -W, W, 0.18, 0.18], [-0.75, 0.75, -4.1, -W, 0.18, 0.18]]
	for k in STAIRS:
		var b := k * FLY * 2; P.append([-W, -0.14, -RUNS, RUNS, b + (0.0 if k else 0.18), b + FLY]); P.append([0.14, W, -RUNS, RUNS, b + FLY * 2, b + FLY]); P.append([-W, W, RUNS, W, b + FLY, b + FLY])
		if k < STAIRS - 1: P.append([-W, W, -W, -RUNS, b + FLY * 2, b + FLY * 2])
	for f in [[-4.6, 4.6, -1.9, 1.9], [-1.9, 1.9, -4.6, 4.6], [-3.4, 3.4, -3.4, 3.4]]:
		for p in [[f[0], 0.1, f[2], f[3]], [W, f[1], f[2], f[3]], [0.1, minf(f[1], W), f[2], -RUNS], [0.1, minf(f[1], W), RUNS, f[3]]]:
			if p[1] - p[0] > 0.05 and p[3] - p[2] > 0.05: P.append([maxf(p[0], -3.5), minf(p[1], 3.5), maxf(p[2], -3.7), minf(p[3], 3.5), H, H])
	var mk := func(pl: Array, so: Array) -> Yard.Floor: var F := Yard.Floor.new(pl, so); F.x = x; F.z = z; F.y = y; F.h = h; return F
	floors = [[mk.call(P, [[-4.0, -W + 0.05, -4.0, 4.0], [W - 0.05, 4.0, -4.0, 4.0], [-4.0, 4.0, W - 0.05, 4.0], [-4.0, -0.72, -4.0, -W + 0.05], [0.72, 4.0, -4.0, -W + 0.05]]), 0.0], [mk.call([], [[0.05, 0.15, -RUNS - 0.02, RUNS + 0.02], [W - 0.05, W + 0.05, -RUNS - 0.02, RUNS + 0.02], [0.05, W + 0.05, RUNS - 0.02, RUNS + 0.02]]), H]]
	return {"g": g, "x": x, "y": y, "z": z, "h": h}
func _wash(x: float, z: float, h: float) -> Dictionary: var g := _piece("wash", _bay, false); add_child(g); g.position = Vector3(x, World.height(x, z), z); g.rotation.y = -h; _sign(g, "Wash bay", 6, 1.4, 0x2b6ea0, Vector3(-40, 7.2, 40 * 0.62 + 0.5), 0); _sign(g, "Wash bay", 6, 1.4, 0x2b6ea0, Vector3(-40, 7.2, 40 * 0.62 - 0.5), PI); return {"g": g, "x": x, "z": z, "h": h}
func clear() -> void:
	for o in [T, wash]: if o != null: o.g.queue_free()
	T = null; wash = null; floors = []; key = ""; work = false; bath = false
func move(by: Vector2) -> void:
	for o in [T, wash]: if o != null: o.x += by.x; o.z += by.y; o.g.position.x = o.x; o.g.position.z = o.z
	for f in floors: f[0].x += by.x; f[0].z += by.y

## where they stand: on the island beside the big airport, at a real airport on a free spot not far from your stand
func tick() -> void:
	var a: Dictionary = World.AIRPORTS[0]
	if not m.globe.on:
		if key == "isle": return
		clear(); key = "isle"; var h := atan2(-a.dz, -a.dx); var at := func(al: float, ac: float) -> Vector2: return Vector2(a.x + a.dx * al - a.dz * ac, a.z + a.dz * al + a.dx * ac)
		var t: Vector2 = at.call(-190, 452); var w: Vector2 = at.call(-620, 268); T = _tower(t.x, t.y, h); wash = _wash(w.x, w.y, h); return
	if key == "isle": clear()
	var s = m.s
	if s.wheels_down == 0 or s.crashed != "" or m.tug != null or m.ride.on or m.yard.drive != null or Vector3(s.v[0], s.v[1], s.v[2]).length() > 0.4 or (m.stand.is_empty() and not m.crew.on): return
	if T != null and Vector2(T.x - s.p[0], T.z - s.p[2]).length() < 480: return
	clear(); var g0 := World.height(s.p[0], s.p[2]); var near := func(x: float, z: float, r: float) -> bool:
		for q in [0.0, 0.5, 1.0]:
			for k in 8: if m.globe.wall_at(x + sin(k * PI / 4) * r * q, z + cos(k * PI / 4) * r * q): return true
		return false
	var r := 95.0
	while r < 420:
		for k in 14:
			var q := k / 14.0 * TAU + r; var x: float = s.p[0] + sin(q) * r; var z: float = s.p[2] - cos(q) * r; var bad := absf(World.height(x, z) - g0) > 2.5 or World.is_water(x, z)
			if not bad: for u in [[0, 0], [9, 0], [-9, 0], [0, 9], [0, -9]]: if World.paved(x + u[0], z + u[1]): bad = true
			if bad or near.call(x, z, 16.0): continue
			key = "real"; T = _tower(x, z, atan2(x - s.p[0], -(z - s.p[2]))); return
		r += 45
	key = "real"

func loc(o: Dictionary, x: float, z: float) -> Vector2: var c := cos(o.h); var n := sin(o.h); var dx: float = x - o.x; var dz: float = z - o.z; return Vector2(dx * c + dz * n, dx * n - dz * c)
func back(o: Dictionary, u: float, w: float) -> Vector2: var c := cos(o.h); var n := sin(o.h); return Vector2(o.x + u * c + w * n, o.z + u * n - w * c)
## 0: not in the tower, 1: on the stairs, 2: in the room at the top
func in_tower(x: float, y: float, z: float) -> int:
	if T == null: return 0
	var l := loc(T, x, z).length()
	if l > 5.6: return 0
	return 2 if y > T.y + H - 0.9 else (1 if l < 3.6 else 0)
func where() -> int: return in_tower(m.crew.x, m.crew.y + 0.3, m.crew.z) if m.crew.on and not m.crew.cab else 0
func floor_at(X: float, Z: float, Y: float):
	var best = null
	if T == null or absf(X - T.x) > 9 or absf(Z - T.z) > 9: return null
	var F = floors[0][0]; var q: Vector2 = F.loc(X, Z)
	for p in F.plates:
		if q.x >= p[0] and q.x <= p[1] and q.y >= p[2] and q.y <= p[3]:
			var g: float = F.y + p[4] + (p[5] - p[4]) * (q.y - p[2]) / maxf(1e-6, p[3] - p[2])
			if g <= Y + 0.5 and (best == null or g > best): best = g
	return best
func shut(X: float, Z: float, Y: float, r: float) -> bool:
	if T == null or absf(X - T.x) > 9 or absf(Z - T.z) > 9: return false
	for f in floors:
		var q: Vector2 = f[0].loc(X, Z)
		if absf(f[0].y + f[1] - Y) < 1.6: for p in f[0].solids: if q.x > p[0] - r and q.x < p[1] + r and q.y > p[2] - r and q.y < p[3] + r: return true
	var l := loc(T, X, Z); return Y > T.y + 1.0 and l.length() < 5.6 and floor_at(X, Z, Y) == null      # up there the edges hold you

func lift() -> void:
	if T == null: return
	var up := where() != 2; m._fade(func() -> void:
		var q := back(T, -1.0 if up else 0.0, 2.6 if up else -1.9); m.crew.put(Vector3(q.x, T.y + (H if up else 0.18), q.y), -T.h + PI if up else -T.h)
		if not up: set_work(false))
func set_work(v: bool) -> void:
	if work == v: return
	work = v; m.lines.on = m.lines.on or v; m.say("You are the tower now. Hold Talk and read the lines out loud" if v else "You left the tower. It answers by itself again", 4)
func work_menu() -> void:
	if not work: set_work(true); return
	m.H.open_menu("bWork", [["Hide the lines" if m.lines.on else "Show the lines", "What to say on the radio, friend by friend", false, func() -> void: m.lines.on = not m.lines.on], ["Stop working here", "The tower answers by itself again", false, func() -> void: set_work(false)]])
func buttons(b: Callable) -> void:
	var t := where()
	if work and t != 2: set_work(false)
	b.call("bLift", t == 2 or (t == 1 and m.crew.y < T.y + 1), "Lift down" if t == 2 else "Take the lift up"); b.call("bWork", t == 2, "Tower menu" if work else "Work as the tower")

## the wash bay: roll in, stop, and the jets come on. And the dirt that a plane picks up
func update(dt: float) -> void:
	var s = m.s
	if T != null:
		var p: Vector3 = m.cam.global_position; var d := Vector2(p.x - T.x, p.z - T.z).length(); var k := in_tower(p.x, p.y, p.z); inn.visible = d < 14; top.visible = d < 260
		pic_t -= dt
		if k == 2 and pic_t <= 0: pic_t = 0.17; pic_i = (pic_i + 1) % 3; var v: SubViewport = pics[pic_i]; (v.get_child(0) as Control).queue_redraw(); v.render_target_update_mode = SubViewport.UPDATE_ONCE
	var spd := Vector2(s.v[0], s.v[2]).length()
	if s.crashed == "" and dt > 0 and not m.ride.on:
		var wet: bool = m.weather.wet_now > 0.3; var hard := World.paved(s.p[0], s.p[2])
		if s.wheels_down > 0 and spd > 6:
			var most := (0.28 if wet else 0.0) if hard else 0.5; var k := 0.004 if hard else 0.009 * minf(1, spd / 25)
			if dirt < most: dirt = minf(most, dirt + dt * k)
		elif s.wheels_down == 0 and s.ias > 35 and dirt > 0.1: dirt = maxf(0.1, dirt - dt * 0.012)
		if wet and s.wheels_down == 0: dirt = maxf(0, dirt - dt * 0.01)
	if washing > 0: washing -= dt; dirt = maxf(0, dirt - dt * 0.4)
	_paint()
	if wash == null or dt <= 0: bath = false; return
	var here: bool = Vector2(s.p[0] - wash.x, s.p[2] - wash.z).length() < 26 and s.wheels_down > 0 and Vector3(s.v[0], s.v[1], s.v[2]).length() < 3
	if here and not bath and bath_t <= 0 and bath_t > -0.01: bath = true; bath_t = 14.0; m.say("Washing. Stay where you are")
	if not here:
		bath = false
		if bath_t > 0: bath_t = 0.0
		if bath_t < 0: bath_t = minf(0, bath_t + dt)
	if not bath: return
	bath_t -= dt; dirt = maxf(0, dirt - dt * 0.09); var P: Dictionary = m.P
	for i in 5:
		var q := back(wash, (37.5 if randf() < 0.5 else -37.5), -(25.0 if randf() < 0.5 else -25.0)); var tx: float = s.p[0] + (randf() - 0.5) * P.length * 0.6 - q.x; var tz: float = s.p[2] + (randf() - 0.5) * P.length * 0.6 - q.y; var l := maxf(1, Vector2(tx, tz).length()); m.fx.puff({"x": q.x, "y": World.height(q.x, q.y) + 9, "z": q.y, "vx": tx / l * 21, "vy": 5 + randf() * 3, "vz": tz / l * 21, "s": 0.5, "gr": 2.2, "life": 1.7, "c": [0.86, 0.9, 0.95], "a": 0.34, "drag": 0.25, "up": -8.0})
	for i in 4: var q := back(wash, 30.0 if randf() < 0.5 else -30.0, (randf() - 0.5) * 60); m.fx.puff({"x": q.x, "y": World.height(q.x, q.y) + 0.3, "z": q.y, "vx": (wash.x - q.x) * 0.18, "vy": 9 + randf() * 3, "vz": (wash.z - q.y) * 0.05, "s": 0.3, "gr": 1.4, "life": 1.5, "c": [0.86, 0.9, 0.95], "a": 0.3, "drag": 0.4, "up": -7.0})
	if bath_t <= 0: bath = false; bath_t = -8.0; dirt = 0.0; m.say("Clean as new. Ready to roll")
func _paint() -> void:
	var want := dirt > 0.02
	if dirt_mat == null: dirt_mat = ShaderMaterial.new(); dirt_mat.shader = load("res://shaders/dirt.gdshader")
	if want: dirt_mat.set_shader_parameter("u_dirt", dirt)
	if want == dirty and (not want or m.model.has_meta("dirt")): return
	dirty = want
	if want: m.model.set_meta("dirt", true)
	for g: Node in m.model.find_children("*", "MeshInstance3D", true, false):
		var mi := g as MeshInstance3D; var o := mi.material_override if mi.material_override != null else mi.get_active_material(0)
		o = WebMat.plain(o)
		if o is StandardMaterial3D and o.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and o.albedo_texture != null: mi.material_overlay = dirt_mat if want else null

## what the screens in the tower show: a radar picture, the airport from above, and who is here
class Page extends Control:
	const KT := 1.94384; const FT := 3.28084
	var o; var i := 0
	func _init(port, n: int) -> void: o = port; i = n; size = Vector2(512, 320)
	func _t(s: String, x: float, y: float, f: int, c: Color, right := false, w := 600) -> void: var F: Font = o.m.H.F[w]; var l := F.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, f).x; draw_string(F, Vector2(x - (l if right else 0.0), y + f * 0.34), s, HORIZONTAL_ALIGNMENT_LEFT, -1, f, c)
	func _draw() -> void:
		var m = o.m; var T = o.T; var w := 512.0; var h := 320.0; draw_rect(Rect2(0, 0, w, h), Color("04130d"))
		if T == null: return
		var A := [[m.s.p[0], m.s.p[1], m.s.p[2], Vector2(m.s.v[0], m.s.v[2]).length(), m.P.short]]
		for d in m.net.peers.values(): if not d.far and not d.rd and not d.mn: A.append([d.f[0], d.f[1], d.f[2], Vector2(d.f[3], d.f[5]).length(), d.n if d.n != "" else m.planes.get(d.plane, m.planes.c172).short])
		var c := Vector2(w / 2, h / 2)
		if i < 2:
			var k := h / 2 / 15000 if i == 0 else 0.16
			if i == 0: for r in [5, 10, 15]: draw_arc(c, r * 1000 * k, 0, TAU, 48, Color(0.24, 0.86, 0.5, 0.45), 1.5)
			for a in World.AIRPORTS.slice(0, 3):
				for q in Nav.ends_of(a): var p := c + Vector2(q.x - T.x, q.z - T.z) * k; draw_line(p, p + Vector2(q.dx, q.dz) * q.len * k, Color("8ef0b8") if i == 0 else Color("5a6a78"), 3.0 if i == 0 else 60 * k)
			if i == 0: var t := fmod(Time.get_ticks_msec() / 4000.0, 1.0) * TAU; draw_line(c, c + Vector2(sin(t), -cos(t)) * h, Color(0.35, 1, 0.63, 0.7), 2)
			for q in A:
				var p := c + Vector2(q[0] - T.x, q[2] - T.z) * k
				if p.x < 4 or p.y < 4 or p.x > w - 4 or p.y > h - 4: continue
				draw_rect(Rect2(p - Vector2(4, 4), Vector2(8, 8)), Color("eaffef")); _t(q[4], p.x + 9, p.y - 8, 17, Color("eaffef")); if i == 0: _t("%d %d" % [maxi(0, roundi((q[1] - T.y) * FT / 100)), roundi(q[3] * KT)], p.x + 9, p.y + 10, 17, Color("eaffef"))
			return
		draw_rect(Rect2(0, 0, w, h), Color("0b1420")); _t("In the sky", 18, 26, 26, Color("ffc13d"), false, 700); _t(Time.get_time_string_from_system().left(5), w - 18, 26, 26, Color("ffc13d"), true, 700); var wd = m.weather.W.wind; var deg := roundi(float(wd[2]) / 10) * 10; _t("Wind %03d\u00b0 %d kt" % [deg if deg else 360, roundi(float(wd[0]) * KT)], 18, 60, 21, Color("9fd0ff"))
		for k in mini(7, A.size()): var q: Array = A[k]; draw_rect(Rect2(10, 80 + k * 33, w - 20, 31), Color("101c2b") if k % 2 else Color("0d1725")); _t(q[4], 18, 96 + k * 33, 21, Color("eef4fa")); _t("ground" if q[1] - World.height(q[0], q[2]) < 12 else "%d ft" % (roundi((q[1] - T.y) * FT / 100) * 100), w - 18, 96 + k * 33, 21, Color("eef4fa"), true)

extends Node3D
## Things on wheels at the airport that you, or a friend, can drive (vehicles.js): the push-back tug, the passenger stairs and the jet bridge.
const WebMat := preload("res://src/webmat.gd")
const Solid := preload("res://src/solid.gd")
const World := preload("res://src/world.gd")
const Airport := preload("res://src/airport.gd")
const Terminal := preload("res://src/terminal.gd")
const Rooms := preload("res://src/rooms.gd")
const WHITE := 0xe6e8ea; const GREY := 0x8e959b; const DARK := 0x2a2f34; const YEL := 0xd9a010; const ORA := 0xc8601a
# where the front left door is, seen from the plane's middle: [side, height of the sill, along (minus = ahead)]
const DOORS := {"b77w": [-2.84, -0.2, -27.7], "a388": [-2.96, -1.04, -25.25], "a359": [-2.6, 0.4, -24.43], "b789": [-2.68, 0.43, -22.78], "conc": [-1.30, 0.593, -21.2]}
const RUN := 7.4; const STEPS := 24; const LA := 14.0; const LB := 14.0; const BMIN := 16.4; const BMAX := 28.0; const HB := 2.35
class Floor:
	var x := 0.0; var y := 0.0; var z := 0.0; var h := 0.0; var on := true; var plates: Array = []; var solids: Array = []
	func _init(p: Array, s := []) -> void: plates = p; solids = s
	func loc(X: float, Z: float) -> Vector2: var c := cos(h); var n := sin(h); var dx := X - x; var dz := Z - z; return Vector2(dx * c + dz * n, dx * n - dz * c)      # [to the right, ahead]
class V:
	var k := ""; var name := ""; var g: Node3D; var x := 0.0; var y := 0.0; var z := 0.0; var h := 0.0; var v := 0.0; var st := 0.0; var on := false; var up := 0.0; var floors: Array = []; var r := 3.0; var wb := 3.4; var most := 8.0; var home: Array = []
	var hook = null; var path := false; var back := 0.0; var lost := 0.0; var sv := 0.0; var s1 := 0.0      # the tug
	var ext := BMIN + 1; var a := 0.0; var out := 0.0; var y0 := 4.4; var yc := 4.4; var cy := 0.0; var docked := false; var turn := 0.0; var gate := {}; var by := ""; var own: V = null      # the bridge
	var first := true; var fresh := false; var part := {}; var with := 0
var m; var list: Array = []; var others := {}; var drive: V = null; var tug: V; var stairs: V; var bridges: Array = []; var bar: Node3D; var calm := 0.0; var merged: Node3D = null; var skip: V = null; var is_for := []; var tick := 0.0; var lk := Vector2.ZERO; var wc := 0.0; var fresh_eye := true
static var shapes := {}; static var room: ShaderMaterial
static func _wrap(a: float) -> float: return atan2(sin(a), cos(a))
static func _ground(x: float, z: float) -> float: return World.height(x, z)

# ---------------------------------------------------------------- how they are built
static func _new() -> Solid: var S := Solid.new(); S.mixed = true; return S
static func _wheel(S: Solid, r: float, w: float, x: float, z: float) -> void:
	S.tube("rubber", 0x17181a, r, r, w, x, r, z, [0, 0, PI / 2], 24).tube("steel", 0xb9bec2, r * 0.56, r * 0.56, w + 0.02, x, r, z, [0, 0, PI / 2], 16).tube("steel", 0x767c80, r * 0.2, r * 0.2, w + 0.06, x, r, z, [0, 0, PI / 2], 10)
static func _tug(S: Solid) -> void:
	S.box("body", WHITE, 2.7, 0.62, 5.6, 0, 0.78, 0).box("body", YEL, 2.72, 0.14, 5.62, 0, 0.55, 0).box("matt", DARK, 2.5, 0.3, 5.3, 0, 0.4, 0).box("body", WHITE, 2.7, 0.42, 1.7, 0, 1.25, 1.95).box("matt", DARK, 2.3, 0.04, 1.4, 0, 1.47, 1.95)
	for i in 5: S.box("matt", 0x3a4046, 2.1, 0.03, 0.1, 0, 1.5, 1.45 + i * 0.25)
	for q in [[-1.15, -1.7], [1.15, -1.7], [-1.15, 1.7], [1.15, 1.7]]: _wheel(S, 0.52, 0.46, q[0], q[1])
	S.box("matt", 0x1d2125, 0.62, 0.12, 0.6, -0.72, 1.14, -0.35).box("matt", 0x1d2125, 0.62, 0.62, 0.12, -0.72, 1.46, -0.02, [-0.14, 0, 0]).box("matt", DARK, 2.3, 0.34, 0.3, 0, 1.2, -1.35).tube("black", 0x111315, 0.19, 0.19, 0.03, -0.72, 1.42, -0.95, [1.05, 0, 0], 20).tube("steel", GREY, 0.02, 0.02, 0.34, -0.72, 1.3, -1.08, [1.05, 0, 0], 8)
	for x in [-1.25, 1.25]: S.box("steel", 0x30363b, 0.07, 1.0, 0.07, x, 1.9, -1.55, [-0.22, 0, 0]).box("steel", 0x30363b, 0.07, 1.0, 0.07, x, 1.9, 0.65)
	S.box("body", WHITE, 2.7, 0.08, 2.5, 0, 2.42, -0.45).box("pane", 0xffffff, 2.4, 0.86, 0.02, 0, 1.9, -1.6, [-0.22, 0, 0])
	for x in [-1.05, 1.05]: S.box("lamp", 0xfff2d0, 0.3, 0.14, 0.03, x, 0.86, -2.81).box("lamp", 0xff2010, 0.24, 0.1, 0.03, x, 0.9, 2.81)
	for i in 6: S.box("body", 0x16181a if i % 2 else YEL, 0.45, 0.16, 0.03, -1.12 + i * 0.45, 0.62, -2.81)
	S.tube("lamp", 0xff8a10, 0.09, 0.11, 0.16, 0.8, 2.54, 0.4, null, 12).box("steel", GREY, 0.5, 0.16, 0.5, 0, 0.45, -2.95)
static func _bar(S: Solid) -> void: S.box("steel", YEL, 0.13, 0.13, 3.1, 0, 0, 0).box("steel", DARK, 0.6, 0.1, 0.16, 0, 0, -1.5).tube("rubber", 0x17181a, 0.16, 0.16, 0.1, 0.18, -0.12, 0.1, [0, 0, PI / 2]).tube("rubber", 0x17181a, 0.16, 0.16, 0.1, -0.18, -0.12, 0.1, [0, 0, PI / 2])
static func _stair0(S: Solid) -> void:
	S.box("matt", DARK, 2.0, 0.28, 8.2, 0, 0.62, 0.2).box("body", WHITE, 2.2, 0.62, 1.5, 0, 0.95, -3.4).box("body", WHITE, 1.0, 0.9, 1.4, -0.62, 1.7, -3.35).box("black", 0x1a262c, 0.9, 0.55, 0.03, -0.62, 1.82, -4.06).box("body", ORA, 2.22, 0.12, 8.22, 0, 0.8, 0.2)
	for q in [[-0.95, -3.1], [0.95, -3.1], [-0.95, 2.6], [0.95, 2.6]]: _wheel(S, 0.42, 0.28, q[0], q[1])
	for x in [-0.8, 0.8]: S.box("lamp", 0xfff2d0, 0.26, 0.14, 0.03, x, 0.95, -4.17).box("lamp", 0xff2010, 0.2, 0.1, 0.03, x, 0.75, 4.32)
	for q in [[-1.25, -2.2], [1.25, -2.2], [-1.25, 3.6], [1.25, 3.6]]: S.box("steel", GREY, 0.1, 0.6, 0.1, q[0], 0.32, q[1]).box("steel", GREY, 0.3, 0.04, 0.3, q[0], 0.04, q[1])
static func _stair_top(S: Solid) -> void:
	S.box("matt", 0x596066, 1.9, 0.08, 1.7, 0, -0.04, 0).box("rubber", 0x17181a, 2.0, 0.22, 0.14, 0, -0.1, -0.9).box("body", ORA, 1.9, 0.3, 0.03, 0, -0.24, 0.84)
	for x in [-0.95, 0.95]:
		for q in [[1.05, 0.05], [0.55, 0.04]]: S.box("steel", 0xc9ced2, 0.05, q[1], 1.7, x, q[0], 0)
		for z in [-0.82, 0.82]: S.box("steel", 0xc9ced2, 0.05, 1.08, 0.05, x, 0.53, z)
static func _stair_legs(S: Solid) -> void: S.box("steel", GREY, 0.12, 1, 0.12, -0.8, 0.5, 0).box("steel", GREY, 0.12, 1, 0.12, 0.8, 0.5, 0)
static func _stair_side(S: Solid) -> void:
	for x in [-0.78, 0.78]: S.box("body", WHITE, 0.07, 0.34, 1, x, -0.05, 0).box("steel", 0xc9ced2, 0.05, 0.05, 1, x, 0.98, 0).box("steel", 0xc9ced2, 0.035, 0.035, 1, x, 0.52, 0)
static func _tread(S: Solid) -> void: S.box("matt", 0x596066, 1.5, 0.05, 0.32, 0, 0, 0).box("body", YEL, 1.5, 0.052, 0.035, 0, 0.002, 0.15)
## one tunnel piece from z = 0 to z = -len, floor at 0, open at both ends
static func _tunnel(S: Solid, w: float, h: float, len_: float) -> void:
	var t := 0.06; var x := w / 2; var low := 0.95; var up_ := 1.95; var N := maxi(2, roundi(len_ / 2.6)); var z := -len_ / 2
	S.box("body", WHITE, w + 0.16, 0.16, len_, 0, -0.12, z).box("carpet", 0x39454f, w - 0.02, 0.02, len_, 0, 0.0, z).box("body", WHITE, w + 0.16, 0.08, len_, 0, h + 0.1, z).box("wall", 0xd9dcdc, w, 0.03, len_, 0, h, z)
	for s in [-1, 1]:
		for q in [[-0.04, low], [up_, h + 0.06]]: S.box("body", WHITE, t, q[1] - q[0], len_, s * (x + 0.05), (q[0] + q[1]) / 2, z).box("wall", 0xc9ced0, t, q[1] - q[0], len_, s * x, (q[0] + q[1]) / 2, z)
		S.box("pane", 0xffffff, 0.02, up_ - low, len_, s * (x + 0.03), (low + up_) / 2, z).box("gloss", 0x9aa3a8, 0.05, 0.05, len_, s * (x - 0.08), low - 0.02, z)
		for i in N + 1: S.box("body", GREY, 0.16, h + 0.2, 0.12, s * (x + 0.06), h / 2, -i * len_ / N).box("wall", 0xb4babd, 0.04, up_ - low, 0.12, s * (x - 0.02), (low + up_) / 2, -i * len_ / N)
	for i in N: S.box("lamp", 0xfff6e6, 0.16, 0.02, len_ / N * 0.6, 0, h - 0.03, -(i + 0.5) * len_ / N)
static func _pier(S: Solid, len_: float) -> void:      # the fixed part between the building and the bridge, on its own columns
	S.push(0, 0, -1.9); _tunnel(S, 2.5, 2.43, len_ - 1.9); S.pop(); var z := 6.0
	while z < len_ - 3: S.tube("body", GREY, 0.26, 0.3, 4.3, 0, -2.3, -z, null, 14).box("body", GREY, 2.6, 0.3, 0.5, 0, -0.32, -z).box("matt", 0xb0a99e, 1.1, 0.3, 1.1, 0, -4.35, -z); z += 9
static func _rot(S: Solid) -> void:
	S.tube("body", WHITE, 2.1, 2.1, 0.2, 0, -0.14, 0, null, 24).tube("body", WHITE, 2.15, 2.15, 0.2, 0, HB + 0.16, 0, null, 24).tube("body", GREY, 0.55, 0.7, 4.2, 0, -2.3, 0, null, 18)
	for i in 24:
		var a := i / 24.0 * TAU
		if cos(a) > -0.86 and cos(a) < 0.7: S.box("body", WHITE if i % 2 else 0xd5d9dc, 0.52, HB + 0.1, 0.06, sin(a) * 2.05, HB / 2, -cos(a) * 2.05, [0, -a, 0])
	S.tube("carpet", 0x39454f, 1.95, 1.95, 0.02, 0, 0, 0, null, 24).tube("wall", 0xd9dcdc, 1.95, 1.95, 0.02, 0, HB, 0, null, 24).box("lamp", 0xfff6e6, 0.7, 0.03, 0.7, 0, HB - 0.03, 0)
static func _base(S: Solid) -> void:
	S.box("body", YEL, 3.0, 0.4, 0.9, 0, 0.75, 0).tube("lamp", 0xff8a10, 0.09, 0.11, 0.16, 1.4, 1.05, 0, null, 12)
	for x in [-1.3, 1.3]: _wheel(S, 0.55, 0.4, x - 0.3, 0); _wheel(S, 0.55, 0.4, x + 0.3, 0)
static func _post(S: Solid) -> void: S.box("steel", GREY, 0.3, 1, 0.3, -1.38, 0.5, 0).box("steel", GREY, 0.3, 1, 0.3, 1.38, 0.5, 0)
static func _beam(S: Solid) -> void: S.box("steel", GREY, 3.2, 0.35, 0.4, 0, -0.4, 0)
static func _cab(C: Solid) -> void:      # the cabin at its end. The mouth looks along -z
	C.box("body", WHITE, 3.4, 0.18, 3.4, 0, -0.13, 0.1).box("carpet", 0x39454f, 3.2, 0.02, 3.4, 0, 0, 0.1).box("body", WHITE, 3.4, 0.14, 3.4, 0, HB + 0.14, 0.1).box("wall", 0xd9dcdc, 3.2, 0.03, 3.3, 0, HB + 0.04, 0.1).box("rubber", 0x17181a, 3.4, 0.26, 0.24, 0, -0.12, -1.66).box("lamp", 0xfff6e6, 1.2, 0.03, 0.3, 0, HB, 0)
	for s in [-1, 1]:
		C.box("body", WHITE, 0.1, 1.0, 1.5, s * 1.65, 0.5, -0.85).box("wall", 0xc9ced0, 0.1, 1.0, 1.5, s * 1.58, 0.5, -0.85).box("pane", 0xffffff, 0.02, 1.1, 1.5, s * 1.62, 1.5, -0.85).box("body", WHITE, 0.1, 0.35, 1.5, s * 1.65, HB, -0.85)
		for i in 6: C.box("rubber", 0x24282c if i % 2 else 0x34393e, 0.24, HB + 0.3 - i * 0.03, 0.16, s * (1.62 - i * 0.015), HB / 2, -1.68 - i * 0.13)
	for i in 6: C.box("rubber", 0x24282c if i % 2 else 0x34393e, 3.4, 0.24, 0.16, 0, HB + 0.18 - i * 0.02, -1.68 - i * 0.13)
	C.box("matt", 0x2a3036, 0.75, 0.95, 0.35, -1.15, 0.48, -1.25).box("black", 0x0b1014, 0.62, 0.02, 0.26, -1.15, 0.97, -1.25, [0.25, 0, 0]).tube("steel", GREY, 0.012, 0.012, 0.14, -1.15, 1.04, -1.2, [0.2, 0, 0], 8).ball("gloss", 0xc02418, 0.03, -1.15, 1.12, -1.185)
	for i in 4: C.tube("lamp", [0x39ff6a, 0xffc830, 0xff3020, 0x58b8ff][i], 0.018, 0.018, 0.02, -1.38 + i * 0.09, 0.99, -1.34, [0.25, 0, 0], 10)
## one part as a node; the same shape is made only once
static func piece(key: String, make: Callable) -> Node3D:
	if room == null:
		Rooms._mats(); Terminal.skins(); room = Rooms.mat.duplicate(); room.set_shader_parameter("u_free", 1.0)
	if not shapes.has(key): var S := _new(); make.call(S); shapes[key] = S.meshes()
	var g := Node3D.new(); var M: Dictionary = shapes[key]
	for k in M: var mi := MeshInstance3D.new(); mi.mesh = M[k]; mi.material_override = {"hall": room, "pane": WebMat.of(Terminal.pane)}.get(k, Airport.surface()); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if k == "shell" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visibility_range_end = 5000.0; mi.set_meta("kind", k); g.add_child(mi)
	return g

# ---------------------------------------------------------------- the things themselves
func _base_v(k: String, name_: String, r: float) -> V: var v := V.new(); v.k = k; v.name = name_; v.r = r; v.g = Node3D.new(); v.g.visible = false; add_child(v.g); return v
func _mk(k: String, num := "") -> V:
	var v: V
	if k == "tug": v = _base_v(k, "tug", 3.1); v.g.add_child(piece("tug", _tug))
	elif k == "stairs":
		v = _base_v(k, "stairs", 4.6); v.wb = 5.7; v.most = 7.0; v.up = 2.6; v.floors = [Floor.new([])]; v.part = {"top": piece("st1", _stair_top), "legs": piece("st2", _stair_legs), "side": piece("st3", _stair_side)}; v.g.add_child(piece("st0", _stair0))
		for q in v.part.values(): v.g.add_child(q)
		piece("tread", _tread).free(); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = shapes.tread.shell; mm.instance_count = STEPS; var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = Airport.surface(); v.g.add_child(mi); v.part["treads"] = mm
	else:
		v = _base_v(k, "jet bridge", 2.4); v.floors = [Floor.new([[-1.7, 1.7, -2.2, 1.7, 0.0, 0.0]]), Floor.new([[-0.98, 0.98, 0.0, 1.0, 0.0, 0.0]]), Floor.new([[-1.4, 1.4, -1.7, 2.15, 0.0, 0.0]], [[-1.6, -0.75, 1.02, 1.45]])]
		var a := Node3D.new(); var ta := piece("ta", func(S: Solid) -> void: _tunnel(S, 2.5, HB + 0.08, LA)); var tb := piece("tb", func(S: Solid) -> void: _tunnel(S, 2.2, HB - 0.06, LB)); a.add_child(ta); a.add_child(tb); a.rotation_order = EULER_ORDER_YXZ
		for s in ([-1, 1] if num != "" else []): var q := Rooms.plate(num, 1.5, 0.75, 0x0f4c81, 0.7, 0xffffff, 420.0, true); q.position = Vector3(s * 1.36, 0.45, -LA / 2); q.rotation.y = s * PI / 2; q.set_meta("sign", true); ta.add_child(q)
		v.part = {"a": a, "ta": ta, "tb": tb, "base": piece("bb", _base), "P": piece("bp", _post), "beam": piece("bm", _beam), "cab": piece("bc", _cab)}; v.g.add_child(piece("rot", _rot))
		for q in ["a", "base", "P", "beam", "cab"]: v.g.add_child(v.part[q])
	return v
func setup(main) -> void:
	m = main; tug = _mk("tug"); stairs = _mk("stairs"); list = [tug, stairs]; bar = piece("bar", _bar); bar.visible = false; add_child(bar)
func _put(v: V, X: float, Z: float, h: float) -> void:
	v.x = X; v.z = Z; v.h = h; v.v = 0; v.st = 0; v.y = _ground(X, Z); v.on = true; v.home = [X, Z, h]; v.first = true
	if v == tug: v.hook = null; v.path = false; bar.visible = false
func none() -> void:
	drive = null; _loose(); bar.visible = false; tug.hook = null; tug.path = false
	for b: V in bridges: list.erase(b); b.g.queue_free()
	bridges = []
	for v: V in list: v.on = false; pose(v)
## put them round a stand: the tug ahead of the nose, the stairs off to the left. gates: [{x, z, out, ext, name, pier, y0}]
func at_stand(S: Dictionary, P: Dictionary, gates: Array) -> void:
	none(); var h := deg_to_rad(S.hdg); var f := Vector2(sin(h), -cos(h)); var r := Vector2(-f.y, f.x); var n: float = P.length * 0.5; var big: bool = P.kind == "airliner" and not P.get("mil", false); var inn: bool = S.get("in", false)
	var put := func(v: V, a: float, b: float, t: float) -> void: _put(v, S.x + f.x * a + r.x * b, S.z + f.y * a + r.y * b, h + t)
	put.call(tug, n + (1 if inn else 6), 13.0 if big else 7.0, PI * 0.62 if inn else PI); put.call(stairs, n - 18 if big else -2.0, -P.span / 2 - (7 if big else 9), 0.9 if inn else 1.2); stairs.up = 3.4 if big else 2.0
	for q in gates:
		var b := _mk("bridge", q.name); b.x = q.x; b.z = q.z; b.y = _ground(q.x, q.z); b.a = q.out; b.out = q.out; b.cy = q.out; b.ext = q.ext; b.on = true; b.gate = q; b.y0 = q.get("y0", 4.4 + b.y) - b.y
		if q.pier > 2.5:
			var len_: float = snappedf(q.pier, 0.25); var g := piece("pier%.2f" % len_, func(S2: Solid) -> void: _pier(S2, len_)); g.rotation.y = -(b.out + PI); b.g.add_child(g); var F := Floor.new([[-1.12, 1.12, 0.0, q.pier + 0.1, 0.0, 0.0]]); F.x = q.x; F.y = b.y + b.y0; F.z = q.z; F.h = b.out + PI; b.floors.append(F)
		bridges.append(b); list.append(b); pose(b); b.first = false
	pose(tug); pose(stairs)
# ---- the plane's front left door, in the world: where the sill is and which way is out
func door_of(P: Dictionary, g: Node3D):
	var D = DOORS.get(P.id)
	if D == null or g == null: return null
	var T := g.global_transform.orthonormalized(); var p := T * Vector3(D[0], D[1], D[2]); var n := T.basis * Vector3(-1, 0, 0); return {"x": p.x, "y": p.y, "z": p.z, "nx": n.x, "nz": n.z}
func _planes() -> Array: var L := [{"me": true, "P": m.P, "g": m.model, "ok": _still(), "r": 0}]; L.append_array(m.parked_friends()); return L
func _still() -> bool: var s = m.s; return s.wheels_down > 0 and Vector3(s.v[0], s.v[1], s.v[2]).length() < 1 and s.crashed == ""
func _door_near(X: float, Z: float, R: float):
	var b = null; var bd := R
	for o in _planes():
		var d = door_of(o.P, o.g)
		if d != null: var l := Vector2(d.x - X, d.z - Z).length(); if l < bd: bd = l; b = d
	return b
func mouth(b: V) -> Dictionary: var X := b.x + sin(b.a) * b.ext; var Z := b.z - cos(b.a) * b.ext; return {"X": X, "Z": Z, "mx": X + sin(b.cy) * 2.35, "mz": Z - cos(b.cy) * 2.35}

# ---------------------------------------------------------------- drawing
func pose(v: V) -> void:
	v.g.visible = v.on
	if not v.on: return
	v.g.position = Vector3(v.x, v.y, v.z); v.g.rotation = Vector3(0, -v.h, 0)
	if v.k == "stairs":
		var H := v.up; var z1 := -2.6; var bk := z1 + RUN; var mm: MultiMesh = v.part.treads
		for i in STEPS: var k := (i + 0.5) / STEPS; mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(0, 0.35 + (H - 0.35) * (1 - k) + (H - 0.35) / STEPS * 0.5 - 0.03, z1 + RUN * k)))
		v.part.top.position = Vector3(0, H, -3.45); v.part.legs.position = Vector3(0, 0.7, -3.4); v.part.legs.scale = Vector3(1, maxf(0.05, H - 0.75), 1); v.part.side.transform = Transform3D(Basis(Vector3.RIGHT, atan2(H - 0.35, RUN)) * Basis.from_scale(Vector3(1, 1, Vector2(H - 0.35, RUN).length())), Vector3(0, (H + 0.35) / 2, z1 + RUN / 2))
		var F: Floor = v.floors[0]; F.x = v.x; F.z = v.z; F.y = v.y; F.h = v.h; F.plates = [[-0.7, 0.7, -bk - 0.35, -z1, 0.2, H], [-0.85, 0.85, -z1, 4.42, H, H]]; F.on = absf(v.v) < 0.3
	elif v.k == "bridge":
		var u: Dictionary = v.part; var dy := v.yc - v.y0; v.g.rotation = Vector3.ZERO; v.g.position.y = v.y + v.y0; u.a.rotation = Vector3(atan2(dy, v.ext), -v.a, 0); u.ta.position.z = -1.2; u.tb.position.z = -(v.ext - 1.3 - LB); u.cab.position = Vector3(sin(v.a) * v.ext, dy, -cos(v.a) * v.ext); u.cab.rotation.y = -v.cy
		var d := v.ext * 0.78; var X := sin(v.a) * d; var Z := -cos(v.a) * d; var gy := _ground(v.x + X, v.z + Z) - v.y - v.y0; var fy := dy * 0.78; u.base.position = Vector3(X, gy, Z); u.base.rotation.y = -v.a + v.turn; u.P.position = Vector3(X, gy + 0.9, Z); u.P.rotation.y = -v.a; u.P.scale = Vector3(1, maxf(0.2, fy - gy - 1.2), 1); u.beam.position = Vector3(X, fy, Z); u.beam.rotation.y = -v.a
		var Y := v.y + v.y0; var r: Floor = v.floors[0]; var t: Floor = v.floors[1]; var c: Floor = v.floors[2]; r.x = v.x; t.x = v.x; r.z = v.z; t.z = v.z; r.y = Y; t.y = Y; r.h = v.out; t.h = v.a; t.plates[0] = [-0.98, 0.98, 0.0, v.ext, 0.0, dy]; c.x = v.x + u.cab.position.x; c.z = v.z + u.cab.position.z; c.y = Y + dy; c.h = v.cy
## as long as nobody moves a bridge, all of them are drawn as three meshes together
func _loose() -> void:
	calm = 0.0
	if merged == null: return
	merged.queue_free(); merged = null
	for b: V in bridges: _show(b.g, true)
func _show(g: Node, yes: bool) -> void:
	for c in g.get_children():
		if c.has_meta("sign"): continue
		if c is MeshInstance3D: c.visible = yes
		else: _show(c, yes)
func _gather(n: Node, T: Transform3D, B: Dictionary) -> void:
	for c in n.get_children():
		if c.has_meta("sign"): continue
		if c is MeshInstance3D:
			var k: String = c.get_meta("kind"); var A: Array = c.mesh.surface_get_arrays(0)
			if not B.has(k): B[k] = [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedVector2Array(), PackedInt32Array()]
			var q: Array = B[k]; var o: int = q[0].size(); q[0].append_array(T * (A[Mesh.ARRAY_VERTEX] as PackedVector3Array)); q[1].append_array(Transform3D(T.basis.orthonormalized(), Vector3.ZERO) * (A[Mesh.ARRAY_NORMAL] as PackedVector3Array)); q[2].append_array(A[Mesh.ARRAY_COLOR]); q[3].append_array(A[Mesh.ARRAY_TEX_UV2]); var I: PackedInt32Array = A[Mesh.ARRAY_INDEX]
			for i in I.size(): I[i] += o
			q[4].append_array(I)
		elif c is Node3D: _gather(c, T * c.transform, B)
func _merge() -> void:
	var B := {}; var O := Vector3(bridges[0].x, bridges[0].y, bridges[0].z); merged = Node3D.new(); merged.position = O; add_child(merged)
	for b: V in bridges: _gather(b.g, Transform3D(Basis.IDENTITY, -O) * b.g.transform, B)
	for k in B:
		var q: Array = B[k]; var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = q[0]; a[Mesh.ARRAY_NORMAL] = q[1]; a[Mesh.ARRAY_COLOR] = q[2]; a[Mesh.ARRAY_TEX_UV2] = q[3]; a[Mesh.ARRAY_INDEX] = q[4]; var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		var mi := MeshInstance3D.new(); mi.mesh = am; mi.material_override = {"hall": room, "pane": WebMat.of(Terminal.pane)}.get(k, Airport.surface()); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if k == "shell" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visibility_range_end = 5000.0; merged.add_child(mi)
	for b: V in bridges: _show(b.g, false)

# ---------------------------------------------------------------- driving
func _free(v: V, X: float, Z: float) -> bool:
	skip = v; var c := cos(v.h); var n := sin(v.h); var w := 1.2 if v == tug else 1.0; var a := 2.6 if v == tug else 3.9; var ok := true
	for q in [[-w, a], [w, a], [-w, 0.0], [w, 0.0], [-w, -a], [w, -a]]:
		if m.crew.blocked(X + c * q[0] + n * q[1], Z + n * q[0] - c * q[1]): ok = false; break
	skip = null; return ok
func _step(v: V, dt: float, sy: float, sx: float) -> void:
	var want := sy * (v.most * 0.45 if sy < 0 else v.most); var a := 3.2 if absf(sy) < 0.05 else (4.0 if signf(want) != signf(v.v) and absf(v.v) > 0.2 else 1.7); v.v += clampf(want - v.v, -a * dt, a * dt); v.st += clampf(sx * 0.62 / (1 + absf(v.v) * 0.14) - v.st, -1.4 * dt, 1.4 * dt)
	var h := v.h + v.v / v.wb * tan(v.st) * dt; var X := v.x + sin(h) * v.v * dt; var Z := v.z - cos(h) * v.v * dt
	if absf(v.v) < 0.002 or _free(v, X, Z) or not _free(v, v.x, v.z): v.h = h; v.x = X; v.z = Z
	else: v.v *= -0.15
	v.y = _ground(v.x, v.z)
func _swing(b: V, dt: float, sy: float, sx: float) -> void:
	var m0 := mouth(b); var D = _door_near(m0.X, m0.Z, 16); var was := [b.a, b.ext, b.cy]; b.ext = clampf(b.ext + sy * 1.1 * dt, BMIN, BMAX); b.a = clampf(_wrap(b.a + sx * 1.1 / b.ext * dt - b.out), -1.45, 1.45) + b.out; b.turn = PI / 2 if absf(sx) > 0.1 else 0.0
	# the cabin turns itself square to the door and the pillars find its height
	var want_c: float = atan2(-D.nx, D.nz) if D != null else b.a; var want_y: float = clampf(D.y - b.y, 1.9, 6) if D != null else 4.4; b.cy += clampf(_wrap(want_c - b.cy), -0.5 * dt, 0.5 * dt)
	if absf(_wrap(b.cy - b.a)) > 1.75: b.cy = b.a + 1.75 * signf(_wrap(b.cy - b.a))
	b.yc += clampf(want_y - b.yc, -0.22 * dt, 0.22 * dt)
	if D != null:
		var q := mouth(b); var gap: float = (q.mx - D.x) * D.nx + (q.mz - D.z) * D.nz; var off := absf(-(q.mx - D.x) * D.nz + (q.mz - D.z) * D.nx)
		if gap < 0.05 and off < 9: b.a = was[0]; b.ext = was[1]; b.cy = was[2]
		var ok := gap < 0.55 and off < 0.75 and absf(want_y - b.yc) < 0.08
		if ok and not b.docked: b.docked = true; m._play("lock", 0.7, 0.7); m.say("Docked. You can walk across")
		elif not ok: b.docked = false
	else: b.docked = false
## where the nose wheel of a plane is, and where a tug stands when it is hooked on
func nose_of(P: Dictionary, g: Node3D) -> Dictionary:
	var W: Dictionary = P.wheels[0]
	for w in P.wheels: if w.steer: W = w; break
	var T := g.global_transform.orthonormalized(); var p := T * Vector3(W.r[0], 0, W.r[2]); var f := T.basis * Vector3(0, 0, -1); return {"x": p.x, "z": p.z, "h": atan2(f.x, -f.z), "l": 6.3 if P.kind == "airliner" else (5.6 if P.kind == "fighter" else 5.0)}
func _hooked(v: V, P: Dictionary, g: Node3D, steer: float) -> void:
	var n := nose_of(P, g); var a: float = n.h + steer; v.h = _wrap(a + PI); v.x = n.x + sin(a) * n.l; v.z = n.z - cos(a) * n.l; v.y = _ground(v.x, v.z); bar.visible = true; bar.position = Vector3(n.x + sin(a) * 1.7, v.y + 0.42, n.z - cos(a) * 1.7); bar.rotation = Vector3(0, -a, 0)
func _go_home(v: V, dt: float) -> void:
	var dx: float = v.home[0] - v.x; var dz: float = v.home[1] - v.z; var d := Vector2(dx, dz).length()
	if v.back > 0: v.back -= dt; _step(v, dt, -0.5, 0.35); return
	v.lost += dt
	if d < 1.2 or v.lost > 45:
		if d > 6: v.x = v.home[0]; v.z = v.home[1]; v.h = v.home[2]; v.y = _ground(v.x, v.z); v.st = 0
		v.path = false; v.v = 0; v.lost = 0; return
	var a := _wrap(atan2(dx, -dz) - v.h); _step(v, dt, 0.22 if d < 8 else (0.4 if absf(a) > 0.9 else 0.9), clampf(a * 1.6, -1, 1))

# ---------------------------------------------------------------- for the rest of the game
func move(by: Vector2) -> void:      # the middle of the flat map moved
	_loose()
	for v: V in list:
		v.x += by.x; v.z += by.y
		if not v.home.is_empty(): v.home[0] += by.x; v.home[1] += by.y
		for F: Floor in v.floors: F.x += by.x; F.z += by.y
		v.first = true
## what stands within reach of someone on foot
func near(X: float, Z: float, Y: float) -> V:
	var b: V = null; var bd := 1.5
	for v: V in list:
		if not v.on or v.by != "" or (v == tug and (v.path or (v.hook != null and v.hook.get("auto", false)))): continue
		var d: float
		if v.k == "bridge": var q := mouth(v); d = Vector2(q.X - X, q.Z - Z).length() + (99 if absf(Y - v.y - v.yc) > 1.2 else 0) - 1.4; var p: Vector3 = v.part.base.position; d = minf(d, Vector2(v.x + p.x - X, v.z + p.z - Z).length() - 1.6 + (99 if absf(Y - v.y) > 1.5 else 0))
		else: d = Vector2(v.x - X, v.z - Z).length() - v.r + (99 if absf(Y - v.y) > 1.2 else 0)
		if d < bd: bd = d; b = v
	return b
func enter(v: V) -> void:
	drive = v; v.path = false; m.look = Vector2.ZERO; fresh_eye = true; m._play("click", 0.5, 0.8); _loose()
	if v == tug and v.hook == null: m.say("Left stick drives. Come nose to nose with a plane to hook on")
	if v == stairs: m.say("Left stick drives. The top finds the door by itself")
	if v.k == "bridge": m.say("Left stick: up is out, left and right swing. It lines up with the door by itself")
## gives where you stand when you step off
func leave() -> Vector3:
	var v := drive; drive = null; v.v = 0; m.look = Vector2.ZERO
	if v.hook != null and v.hook.get("me", false): unhook()
	if v.k == "bridge": var q := mouth(v); return Vector3(q.X - cos(v.cy) * 0.35, v.y + v.yc, q.Z - sin(v.cy) * 0.35)
	var w := 2.1 if v == tug else 1.9; var out := Vector3.ZERO
	for s in [-1, 1]:
		out = Vector3(v.x + cos(v.h) * w * s, 0, v.z + sin(v.h) * w * s); out.y = _ground(out.x, out.z)
		if not m.crew.blocked(out.x, out.z): break
	return out
## a plane whose nose the tug is close to and facing
func hookable():
	if drive == null or drive != tug or tug.hook != null: return null
	for o in _planes():
		if not o.ok: continue
		var n := nose_of(o.P, o.g); var d := Vector2(n.x - tug.x, n.z - tug.z).length(); var a := absf(_wrap(atan2(n.x - tug.x, -(n.z - tug.z)) - tug.h))
		if d < n.l + 2.5 and d > 2 and a < 1.0: return o
	return null
func hook(o: Dictionary) -> void: tug.hook = o; tug.v = 0; tug.sv = 0; tug.s1 = 0; m._play("lock", 0.7, 0.8); m.say("Hooked on to your plane" if o.get("me", false) else "Hooked on. Push gently")
func unhook(away := false) -> void:
	bar.visible = false; var h = tug.hook; tug.hook = null
	if h != null:
		m._play("lock", 0.6, 0.6)
		if away: tug.path = true; tug.back = 2.2; tug.lost = 0
func auto(yes: bool) -> void:      # the plan or the green line: the tug works by itself
	if yes:
		if not tug.on: _put(tug, m.s.p[0], m.s.p[2], 0.0)
		tug.path = false
		if drive == tug: drive = null
		tug.hook = {"me": true, "auto": true, "P": m.P, "g": m.model}
	elif tug.hook != null: unhook(true)
## what the tug driver asks of the plane it is hooked to: [speed of the plane, steering]
func pull(): return [-tug.sv, tug.s1] if tug.hook != null and not tug.hook.get("auto", false) else null
func update(dt: float, steer: float) -> void:
	var L: Vector2 = Vector2(m.crew.pad.lx, -m.crew.pad.ly) if drive != null and dt > 0 and m.crew.pad.has("lx") else Vector2.ZERO
	if absf(L.x) < 0.1: L.x = 0
	if absf(L.y) < 0.1: L.y = 0
	var moving: V = drive
	if tug.hook != null:
		var o: Dictionary = tug.hook; var mine: bool = o.get("me", false); var P: Dictionary = m.P if mine else o.P; var g = m.model if mine else o.g
		if not is_instance_valid(g): unhook(true)
		else:
			if drive == tug: tug.sv += clampf(L.y * (2.2 if L.y < 0 else 2.8) - tug.sv, -1.1 * dt, 1.1 * dt); tug.s1 += clampf(L.x * (-1 if tug.sv < -0.1 else 1) - tug.s1, -0.9 * dt, 0.9 * dt)
			elif not o.get("auto", false): tug.sv *= exp(-dt * 2)
			_hooked(tug, P, g, clampf((steer if mine else tug.s1) * deg_to_rad(P.steer), -0.9, 0.9)); pose(tug)
	elif tug.path and dt > 0: _go_home(tug, dt); pose(tug)
	if drive != null and dt > 0:
		if drive.k == "bridge": _swing(drive, dt, L.y, L.x)
		elif drive.hook == null:
			_step(drive, dt, L.y, L.x)
			if drive == stairs: var D = _door_near(stairs.x + sin(stairs.h) * 4.4, stairs.z - cos(stairs.h) * 4.4, 9); var w: float = clampf(D.y - stairs.y, 1.6, 6) if D != null else stairs.up; stairs.up += clampf(w - stairs.up, -0.5 * dt, 0.5 * dt)
		pose(drive)
	for v: V in list: if v.on and v.first: v.first = false; pose(v)
	var busy := moving != null and moving.k == "bridge"
	for b: V in bridges: if b.by != "": busy = true
	if busy: _loose()
	elif merged == null and not bridges.is_empty(): calm += dt; if calm > 0.8: _merge()
## the eyes of whoever drives
func eye(dt: float, cam: Camera3D) -> void:
	var v := drive; var p: Vector3; var h := v.h; var behind := 0.0
	if v.k == "bridge": var q := mouth(v); var c := cos(v.cy); var n := sin(v.cy); p = Vector3(q.X - c + n * 0.55, v.y + v.yc + 1.64, q.Z - n - c * 0.55); h = v.cy
	elif v == tug: p = v.g.global_transform * Vector3(-0.72, 1.98, -0.32)
	else: p = Vector3(v.x, v.y + 3.4, v.z); behind = 11.0
	var pad: Dictionary = m.crew.pad; m.look.x += pad.get("rx", 0.0) * dt * 2.2; m.look.y = clampf(m.look.y + pad.get("ry", 0.0) * dt * 1.6, -1.2, 1.2); wc = h if fresh_eye else wc + _wrap(h - wc) * (1 - exp(-dt * (4.0 if behind > 0 else 20.0))); fresh_eye = false
	if behind > 0 and absf(pad.get("rx", 0.0)) < 0.05 and Vector2(pad.get("lx", 0.0), pad.get("ly", 0.0)).length() > 0.4: m.look.x *= exp(-dt * 0.7)
	var a: float = wc + m.look.x; var pt: float = -m.look.y - (0.12 if behind > 0 else 0.0); var B := Basis.from_euler(Vector3(pt, -a, 0), EULER_ORDER_YXZ)
	if behind > 0: p += B * Vector3(0, 0, behind); p.y = maxf(p.y, _ground(p.x, p.z) + 0.6)
	cam.global_transform = Transform3D(B, p); m.crew.x = v.x if v.k != "bridge" else p.x; m.crew.z = v.z if v.k != "bridge" else p.z; m.crew.y = v.y if v.k != "bridge" else v.y + v.yc
# ---- your feet: the steps and the bridges are floors
func floor_at(X: float, Z: float, Y: float):
	var best = null
	for v: V in list:
		if not v.on or absf(v.x - X) > 80 or absf(v.z - Z) > 80: continue
		for F: Floor in v.floors:
			if not F.on: continue
			var q: Vector2 = F.loc(X, Z)
			for p in F.plates:
				if q.x >= p[0] and q.x <= p[1] and q.y >= p[2] and q.y <= p[3]:
					var g: float = F.y + p[4] + (p[5] - p[4]) * (q.y - p[2]) / maxf(1e-6, p[3] - p[2])
					if g <= Y + 0.5 and (best == null or g > best): best = g
	return best
func shut(X: float, Z: float, Y: float, r: float) -> bool:
	for v: V in list:
		if not v.on or v == skip or v == drive or absf(v.x - X) > 60 or absf(v.z - Z) > 60: continue
		if v.k == "bridge":
			if Y > v.y + 2.5:
				for F: Floor in v.floors:
					for p in F.solids:
						var q: Vector2 = F.loc(X, Z)
						if absf(Y - F.y) < 1.5 and q.x > p[0] - r and q.x < p[1] + r and q.y > p[2] - r and q.y < p[3] + r: return true
			else:
				if Vector2(X - v.x, Z - v.z).length() < 0.7 + r: return true
				var b: Vector3 = v.part.base.position; var c := cos(v.a); var n := sin(v.a); var dx := X - v.x - b.x; var dz := Z - v.z - b.z
				if absf(dx * c + dz * n) < 1.85 + r and absf(dx * n - dz * c) < 0.6 + r: return true
		else:
			var c := cos(v.h); var n := sin(v.h); var dx := X - v.x; var dz := Z - v.z; var u := dx * c + dz * n; var w := dx * n - dz * c      # w: ahead
			if v.k == "tug": if absf(u) < 1.35 + r and absf(w) < 2.85 + r and Y < v.y + 1.5: return true
			elif absf(u) < 1.1 + r and w > -3.4 - r and w < 4.2 + r and Y < v.y + minf(v.up, 0.2 + (v.up - 0.2) * clampf((w + 5.15) / 7.75, 0, 1)) - 0.7: return true
	return false
# ---- friends
func report():
	var v := drive
	if v == null: return null
	var r := func(q: float) -> float: return snappedf(q, 0.01)
	if v.k == "bridge": return [2, r.call(v.x), r.call(v.z), r.call(v.a), r.call(v.ext), r.call(v.cy), r.call(v.yc), bridges.find(v), r.call(v.out)]
	var mine: bool = v.hook != null and v.hook.get("me", false); return [0 if v == tug else 1, r.call(v.x), r.call(v.z), r.call(v.h), r.call(v.sv if v.hook != null else v.v), r.call(v.st), r.call(v.up), v.hook.r if v.hook != null and not mine else 0, r.call(tug.s1) if tug.hook != null and not tug.hook.get("me", false) else 0]
func friend(id: String, w, dt: float) -> void:
	var v: V = others.get(id)
	if w == null:
		if v != null:
			if v.own != null: v.own.by = ""
			v.g.queue_free(); others.erase(id)
		return
	if w[0] < 0 or w[0] > 2: return
	var k: String = ["tug", "stairs", "bridge"][int(w[0])]
	if v != null and v.k != k: friend(id, null, 0); v = null
	if v == null:
		v = _mk(k); v.on = true; v.x = w[1]; v.z = w[2]; v.fresh = true; others[id] = v
		if k == "bridge":
			for b: V in bridges: if Vector2(b.x - w[1], b.z - w[2]).length() < 2: v.own = b; b.by = id; break
	var e := 1.0 if v.fresh else 1 - exp(-dt * 9); v.fresh = false
	if k == "bridge":
		var b: V = v
		if v.own != null and is_instance_valid(v.own.g) and bridges.has(v.own): b = v.own; v.g.visible = false
		else: b.x = w[1]; b.z = w[2]; b.y = _ground(b.x, b.z)
		b.out = w[8]; b.a += _wrap(w[3] - b.a) * e; b.ext += (clampf(w[4], BMIN, BMAX) - b.ext) * e; b.cy += _wrap(w[5] - b.cy) * e; b.yc += (clampf(w[6], 1.5, 7) - b.yc) * e; pose(b); return
	if Vector2(w[1] - v.x, w[2] - v.z).length() > 20: v.x = w[1]; v.z = w[2]
	v.x += (w[1] - v.x) * e; v.z += (w[2] - v.z) * e; v.h += _wrap(w[3] - v.h) * e; v.y = _ground(v.x, v.z); v.v = w[4]; v.up += (clampf(w[6], 0.8, 7) - v.up) * e; v.with = int(w[7]); v.s1 = w[8]; pose(v)

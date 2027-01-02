extends Node3D
const WebMat := preload("res://src/webmat.gd"); const Fight := preload("res://src/fight.gd")
var fight = null; var from = null      # the fighting screen; where the missile that comes for me is now
## Missiles and things to aim at (arms.js): a practice range on the island and target drones in the sky. A game: you pick a target, the plane turns to it by itself, and you tap Shoot.
const World := preload("res://src/world.gd"); const Phys := preload("res://src/phys.gd"); const Wing := preload("res://src/wing.gd"); const Fx := preload("res://src/fx.gd"); const Solid := preload("res://src/solid.gd"); const Yard := preload("res://src/yard.gd"); const Airport := preload("res://src/airport.gd")
const KT := 1.94384; const G := 9.81; const DRAG := 0.00012
const LOAD := {"f16": 6, "f22": 8, "f35": 6, "mig29": 6, "su35": 8, "b2": 16}
## the B-2 carries bombs and does the whole run by itself: turn in, doors, drop, doors, and on to the next one
const BOMBER := "b2"
class Target:
	var name := ""; var i := -1; var p := Vector3.ZERO; var v := Vector3.ZERO; var u := Vector3.ZERO; var down := 0.0; var ground := false; var id := ""; var me := false; var g: Node3D = null; var w: Node3D = null; var burn := 0.0; var fl := 0; var air := false; var hit := false; var seen_fl := -1
	var r := 0.0; var h := 0.0; var om := 0.0; var a := 0.0; var top := 0.0; var look := 0.0; var psi := 0.0; var bank := 0.0; var fall := false; var fp := Vector3.ZERO; var fv := Vector3.ZERO; var ft := 0.0
var open := false; var drop = null; var rack = null; var ring: MeshInstance3D = null; var ring_t := 0.0; var fast_t := 0.0
class Shot:
	var k := 2; var p: Vector3; var v: Vector3; var q := Quaternion.IDENTITY; var t := 0.0; var tg: Target = null; var mine := false; var free := false; var id := 0; var from := ""; var last := 1e9; var fl0 := -1; var lost := false; var dead := false; var trail = null; var g: Node3D
var m; var left := 0; var T: Target = null; var run: Dictionary = {}; var shots: Array = []; var sent: Array = []; var n := randi() % 1000000; var loading := 0.0; var spare: Array = []; var cool := 0.0; var shake := 0.0; var seen := {}; var foes := {}; var flares := 0; var flare_t := -9999; var warn_t := 0.0; var coming: Array = []; var hit_t := -9999; var ME := Target.new(); var R = null; var D: Array = []; var hub := Vector2.ZERO; var later: Array = []; var scars: Array = []; var sparks: Array = []; var hands := Wing.Hands.new(); var spot := Wing.Spot.new(); var pw := 0.4; var way := 0.0; var see = null; var box: PanelContainer; var h1: Label; var h2: Label; var cue: Label; var alarm: Label; var frame: Control; var ui_t := 0.0; var scar_tex: ImageTexture
static func _rs() -> float: return randf() * 2 - 1
static func _wrap(a: float) -> float: return fposmod(a + PI, TAU) - PI
func setup(main) -> void:
	m = main; m.H.b.bBomb.down.connect(func(_p) -> void: bombs(true)); m.H.b.bBomb.up.connect(func() -> void: bombs(false)); ME.name = "you"; ME.i = -9; ME.me = true
	for i in 3: var d := Target.new(); d.name = "Drone %d" % (i + 1); d.i = 10 + i; d.r = 2600 + i * 900; d.h = [1500.0, 2300.0, 3200.0][i]; d.om = [0.062, -0.05, 0.043][i]; d.a = i * 2.1; D.append(d)
	var H = m.H; box = PanelContainer.new(); box.visible = false; box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; box.add_theme_stylebox_override("panel", H.box(Color(0.05, 0.09, 0.13, 0.62), Color.TRANSPARENT, 0, 10, 12, 7)); box.custom_minimum_size.x = 270; var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 0); box.add_child(v); var hd := HBoxContainer.new(); hd.add_theme_constant_override("separation", 16); v.add_child(hd); h1 = H.lab("", 15, 700); h1.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h2 = H.lab("", 14, 600); hd.add_child(h1); hd.add_child(h2); cue = H.lab("", 18, 700, Color("ffcf87")); v.add_child(cue); H.topc.add_child(box); H.topc.move_child(box, 3)
	alarm = H.lab("", 20, 700, Color("ff6a50")); alarm.visible = false; alarm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; H.topc.add_child(alarm); H.topc.move_child(alarm, 4); fight = Fight.new(); fight.setup(self)
func _say(k: String, always := false) -> void: if always or m.radio.now() > m.radio.end_at - 0.4: m.radio.play("com", k, "Weapons")
func _pos() -> Vector3: var s = m.s; return Vector3(s.p[0], s.p[1], s.p[2])
func _vel() -> Vector3: var s = m.s; return Vector3(s.v[0], s.v[1], s.v[2])
func _quat() -> Quaternion: var s = m.s; return Quaternion(s.q[0], s.q[1], s.q[2], s.q[3])
static func tag_of(r: int) -> int: return r % 900000 + 1000

# ---------------------------------------------------------------- the range: a flat place on the island, well away from the airports, found once
func range_():
	if R != null or m.globe.on: return R
	var best = null; var r := 7000.0
	while r <= 17000:
		for k in 40:
			var a := k / 40.0 * TAU; var X := sin(a) * r; var Z := -cos(a) * r
			if Vector2(X - 9500, Z + 9500).length() < 4200 or absf(X) < 1800: continue
			var lo := 1e9; var hi := -1e9; var wet := false
			for q in [[0, 0], [260, 0], [-260, 0], [0, 260], [0, -260], [180, 180], [-180, 180], [180, -180], [-180, -180], [430, 0], [-430, 0], [0, 430], [0, -430]]: var h := World.height(X + q[0], Z + q[1]); lo = minf(lo, h); hi = maxf(hi, h); wet = wet or h < 2 or World.is_water(X + q[0], Z + q[1])
			if wet: continue
			var wood := 0.0
			for q in [[0, 0], [210, -60], [-230, 70], [60, 235], [-90, -235], [150, 150], [-150, -150], [300, 0], [0, 300], [-300, 0], [0, -300]]: wood += m.forest.cov(X + q[0], Z + q[1], 0) / 11.0
			var c := (hi - lo) + r / 1500 + wood * 45
			if best == null or c < best[0]: best = [c, X, Z]
		r += 1250
	if best == null: return null
	R = {"x": best[1], "z": best[2], "y": World.height(best[1], best[2]), "g": Node3D.new(), "T": []}; add_child(R.g); R.g.position = Vector3(R.x, R.y, R.z); World.cleared.append([R.x, R.z, 390.0]); m.forest.replant([R.x - 390.0, R.z - 390.0, R.x + 390.0, R.z + 390.0]); _rings()
	_put("Containers", 0, 0, 0.4, func(S: Solid) -> void:
		var C := [0xb5482a, 0x2f6f9e, 0x3f7d4a, 0xc9a03a, 0x8b8f94, 0x7a3b52]; var A := [[0.0, 0.0, -3.2], [0.0, 0.0, 0.0], [0.0, 0.0, 3.2], [0.0, 2.6, -1.6], [0.0, 2.6, 1.6], [0.0, 5.2, 0.0]]
		for i in 6:
			S.box("body", C[i], 12, 2.55, 2.44, A[i][0], A[i][1] + 1.3, A[i][2]); var dk := Color.hex((C[i] << 8) | 255).darkened(0.28).to_rgba32() >> 8
			for k in range(-5, 6): for e in [-1.24, 1.24]: S.box("matt", dk, 0.12, 2.3, 0.05, A[i][0] + k * 1.08, A[i][1] + 1.3, A[i][2] + e), 11, 1.6, 26)
	_put("Trucks", 210, -60, 1.1, func(S: Solid) -> void:
		for i in 4:
			var z := i * 8.0 - 12; S.box("body", 0x5c6146, 2.4, 1.9, 4.6, 0, 2.0, z + 1.1).box("body", 0x5c6146, 2.2, 1.7, 1.6, 0, 1.75, z - 2.3).box("black", 0x11161b, 2.0, 0.6, 0.06, 0, 2.2, z - 3.12).box("matt", 0x2a2c26, 2.0, 0.35, 6.6, 0, 0.85, z)
			for a in [-1.05, 1.05]: for b in [-2.3, 0.9, 2.2]: S.tube("rubber", 0x141414, 0.5, 0.5, 0.35, a, 0.5, z + b, [0, 0, PI / 2]), 22, 1.0, 30)
	_put("Old hangar", -230, 70, -0.5, func(S: Solid) -> void:
		for i in 14: var a := (i + 0.5) / 14 * PI; S.box("steel", 0x8a8f8c if i % 2 else 0x9aa09c, 3.05, 0.16, 34, cos(a) * 13, sin(a) * 9.5, 0, [0, 0, a + PI / 2])
		S.box("body", 0x6d7472, 25, 6.5, 0.3, 0, 3.2, 16.8).box("matt", 0x33393a, 11, 6, 0.36, 0, 3, -16.8), 26, 2.4, 44)
	_put("Radar", 60, 235, 0.2, func(S: Solid) -> void:
		S.box("matt", 0x9b9d98, 7, 3.2, 7, 0, 1.6, 0).box("steel", 0x8c9296, 4.2, 0.3, 4.2, 0, 14.1, 0).box("body", 0xd9dbd8, 9.5, 3.4, 0.35, 0, 16.3, 0, [0.18, 0, 0]).tube("steel", 0x777c80, 0.3, 0.4, 2.2, 0, 15, 0.5)
		for q in [[-1.6, -1.6], [1.6, -1.6], [-1.6, 1.6], [1.6, 1.6]]: S.box("steel", 0xb9402c, 0.22, 11, 0.22, q[0], 8.5, q[1])
		for i in 5: for a in [-1.6, 1.6]: S.box("steel", 0xd8d8d2 if i % 2 else 0xb9402c, 0.14, 0.14, 3.2, a, 4.5 + i * 2.2, 0), 9, 1.4, 22)
	_put("Fuel tanks", -90, -235, 0, func(S: Solid) -> void:
		for q in [[-9.0, 0.0, 5.5, 8.0], [5.0, -5.0, 5.5, 8.0], [6.0, 9.0, 4.2, 6.5]]: S.tube("body", 0xdadcd8, q[2], q[2], q[3], q[0], q[3] / 2, q[1], null, 30).tube("body", 0xc4c7c3, 0.3, q[2], 1.1, q[0], q[3] + 0.55, q[1], null, 30).tube("steel", 0xb9402c, q[2] * 1.006, q[2] * 1.006, 0.5, q[0], q[3] * 0.72, q[1], null, 30), 20, 1.5, 36)
	return R
func _put(name_: String, u: float, v: float, h: float, build: Callable, a: float, b: float, k: int) -> void:
	var t := Target.new(); var X: float = R.x + u; var Z: float = R.z + v; var y := World.height(X, Z); t.name = name_; t.p = Vector3(X, y + 2, Z); t.ground = true; t.i = R.T.size(); t.g = Yard.piece("range " + name_, build)
	t.w = Yard.piece("wreck " + name_, func(S: Solid) -> void: for i in k: var c := int((0.03 + randf() * 0.05) * 255); S.box("matt", (c << 16) | (int(c * 0.95) << 8) | int(c * 0.9), 0.6 + randf() * a * 0.35, 0.3 + randf() * b, 0.6 + randf() * a * 0.3, _rs() * a * 0.5, 0.2 + randf() * b * 0.3, _rs() * a * 0.45, [_rs() * 0.5, randf() * 3, _rs() * 0.5]))
	for g in [t.g, t.w]: g.position = Vector3(u, y - R.y, v); g.rotation.y = h; R.g.add_child(g)
	t.w.visible = false; R.T.append(t)
func _rings() -> void:      # rings painted on the ground, laid over the land
	var P := PackedVector3Array(); var C := PackedColorArray(); var U := PackedVector2Array(); var N := PackedVector3Array(); var I := PackedInt32Array(); var nr := 40; var na := 72; var RR := 160.0; var red := Vector3(0.85, 0.16, 0.07); var wh := Vector3(0.86, 0.84, 0.78)
	for i in nr + 1:
		for k in na + 1:
			var r := i * RR / nr; var a := k * TAU / na; var X: float = R.x + cos(a) * r; var Z: float = R.z + sin(a) * r; var b := red if r <= 14 else (wh if r <= 38 else (red if r <= 70 else (wh if r <= 108 else red))); var wear := 0.86 + 0.09 * sin(X * 0.11 + sin(Z * 0.073) * 2.3) + 0.05 * _rs(); P.append(Vector3(X - R.x, World.height(X, Z) + 0.22 - R.y, Z - R.z)); C.append(Color(b.x * wear * 0.62, b.y * wear * 0.62, b.z * wear * 0.62, 0.86 * clampf((RR - r) / 10, 0, 1))); U.append(Vector2.ZERO); N.append(Vector3.UP)
	for i in nr: for k in na: var a := i * (na + 1) + k; var b := a + na + 1; I.append_array(PackedInt32Array([a, b, a + 1, a + 1, b, b + 1]))
	_paint(P, C, U, N, I, false)
static var paint_mat: Array = []
func _paint(P, C, U, N, I, burnt: bool) -> MeshInstance3D:
	if paint_mat.is_empty(): for i in 2: var pm := ShaderMaterial.new(); pm.shader = load("res://shaders/paint.gdshader"); pm.set_shader_parameter("u_burnt", float(i)); pm.render_priority = 1 + i; paint_mat.append(pm)
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = P; a[Mesh.ARRAY_COLOR] = C; a[Mesh.ARRAY_TEX_UV] = U; a[Mesh.ARRAY_NORMAL] = N; a[Mesh.ARRAY_INDEX] = I; var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); var mi := MeshInstance3D.new(); mi.mesh = am; mi.material_override = paint_mat[1 if burnt else 0]; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; (self if burnt else R.g).add_child(mi); return mi
func _scar(X: float, Z: float, r: float) -> void:
	var k := 10; var P := PackedVector3Array(); var C := PackedColorArray(); var U := PackedVector2Array(); var N := PackedVector3Array(); var I := PackedInt32Array()
	for i in k + 1: for j in k + 1: var a := (i / float(k) - 0.5) * 2 * r; var b := (j / float(k) - 0.5) * 2 * r; P.append(Vector3(a, World.height(X + a, Z + b) + 0.3, b)); C.append(Color(0.05, 0.04, 0.03, 0.95)); U.append(Vector2(i / float(k), j / float(k))); N.append(Vector3.UP)
	for i in k: for j in k: var a := i * (k + 1) + j; I.append_array(PackedInt32Array([a, a + k + 1, a + 1, a + 1, a + k + 1, a + k + 2]))
	var mi := _paint(P, C, U, N, I, true); mi.position = Vector3(X, 0, Z); scars.append(mi)
	if scars.size() > 26: scars.pop_front().queue_free()
## target drones: small orange planes that fly circles. Everybody in the sky sees them in the same place, because the clock decides where they are
func _drones(dt: float) -> void:
	var t := fmod(Time.get_unix_time_from_system(), 86400.0)
	if m.globe.on: var a: Dictionary = World.AIRPORTS[clampi(m.home_i, 0, World.AIRPORTS.size() - 1)]; hub = Vector2(a.x, a.z)
	else: hub = Vector2(R.x, R.z) if R != null else Vector2.ZERO
	for d in D:
		var a: float = d.a + t * d.om; var S: float = d.r * absf(d.om); d.look -= dt
		if d.look <= 0:
			d.look = 4; var x := 0.0
			for k in 8: x = maxf(x, World.height(hub.x + cos(k * 0.785) * d.r, hub.y + sin(k * 0.785) * d.r))
			d.top = x + 500
		var sg := signf(d.om); d.p = Vector3(hub.x + cos(a) * d.r, maxf(d.h, d.top) + 60 * sin(t * 0.11 + d.i), hub.y + sin(a) * d.r); d.v = Vector3(-sin(a) * S * sg, 60 * 0.11 * cos(t * 0.11 + d.i), cos(a) * S * sg); d.u = d.v; d.psi = atan2(d.v.x, -d.v.z); d.bank = atan(S * absf(d.om) / G) * sg
static func _drone(S: Solid) -> void:
	var O := 0xff5a12; var X := [PI / 2, 0, 0]; S.tube("body", O, 0.42, 0.42, 5.2, 0, 0, 0.2, X, 18).tube("body", O, 0.42, 0.06, 1.5, 0, 0, -3.15, X, 18).box("body", 0xf2f2ee, 5.6, 0.09, 1.0, 0, -0.1, 0.4).box("body", O, 2.2, 0.07, 0.7, 0, 0.1, 2.6).box("body", 0xf2f2ee, 0.07, 1.25, 0.9, 0, 0.75, 2.5).tube("black", 0x111111, 0.3, 0.3, 1.8, 0, 0.55, 1.5, X, 14)
	for a in [-2.55, 2.55]: S.box("body", O, 0.5, 0.1, 1.02, a, -0.1, 0.4)
static func _missile(S: Solid) -> void:
	var X := [PI / 2, 0, 0]; S.tube("body", 0xdfe1e0, 0.09, 0.09, 2.6, 0, 0, 0, X, 14).tube("matt", 0x777b80, 0.09, 0.01, 0.4, 0, 0, -1.5, X, 14).tube("body", 0xd8b12c, 0.093, 0.093, 0.06, 0, 0, -0.7, X, 14)
	for i in 2: S.box("steel", 0xb8bcbf, 0.56, 0.012, 0.34, 0, 0, 1.1, [0, 0, i * PI / 2]).box("steel", 0xb8bcbf, 0.38, 0.012, 0.2, 0, 0, -0.55, [0, 0, i * PI / 2])
static func _bomb(S: Solid) -> void:
	var X := [PI / 2, 0, 0]; S.tube("matt", 0x4d5340, 0.23, 0.23, 1.9, 0, 0, 0, X, 18).tube("matt", 0x4d5340, 0.23, 0.05, 0.75, 0, 0, -1.32, X, 18).tube("matt", 0x43483a, 0.12, 0.23, 0.75, 0, 0, 1.3, X, 18)

# ---------------------------------------------------------------- bang
func _bang(p: Vector3, big: bool, air: bool) -> void:
	var fx = m.fx; var wet := not air and World.is_water(p.x, p.z); var k := 1.0 if big else 0.5; var far: float = m.cam.global_position.distance_to(p)
	later.append([far / 340, func() -> void:
		m._play("splash" if wet else "boom", clampf(1.25 - far / 5200, 0.05, 1), 0.72 if big else 1.05)
		if not wet and far < 2600: m._play("crash", clampf(0.8 - far / 2600, 0, 0.8), 0.55)
		if far < 900: shake = maxf(shake, (1 - far / 900) * k)])
	if wet:
		for i in 46: fx.puff({"x": p.x + _rs() * 4 * k, "y": 0.5, "z": p.z + _rs() * 4 * k, "vx": _rs() * 7, "vy": 14 + randf() * 34 * k, "vz": _rs() * 7, "s": 1.2, "gr": 5 * k, "life": 2 + randf() * 2, "c": [0.93, 0.97, 1.0], "a": 0.7, "up": -11.0, "drag": 0.6})
		return
	fx.puff({"x": p.x, "y": p.y + 2, "z": p.z, "vx": 0.0, "vy": 0.0, "vz": 0.0, "s": 9 * k, "gr": 90 * k, "life": 0.16, "c": [9.0, 6.4, 3.6], "a": 0.95, "hot": 1})
	for i in 16: var a := randf() * TAU; var e := randf(); fx.puff({"x": p.x + _rs() * 3 * k, "y": p.y + 1 + randf() * 3, "z": p.z + _rs() * 3 * k, "vx": cos(a) * 17 * e * k, "vy": (_rs() * 14 if air else 6 + randf() * 20) * k, "vz": sin(a) * 17 * e * k, "s": 3.4 * k, "gr": 11 * k, "life": 0.55 + randf() * 0.75, "c": [7.5, 2.5 + randf() * 0.9, 0.5], "a": 0.85, "hot": 1, "drag": 2.4, "up": 5.0})
	for i in 20: var a := randf() * TAU; var d := 0.07 + randf() * 0.08; fx.puff({"x": p.x + _rs() * 5 * k, "y": p.y + 2 + randf() * 5, "z": p.z + _rs() * 5 * k, "vx": cos(a) * 9 * k, "vy": (_rs() * 6 if air else 5 + randf() * 13) * k, "vz": sin(a) * 9 * k, "s": 4.5 * k, "gr": 7.5 * k, "life": 7 + randf() * 7, "c": [d * 1.08, d, d * 0.94], "a": 0.75, "up": 0.9, "drag": 0.55})
	if not air:
		for i in 14: var a := randf() * TAU; fx.puff({"x": p.x, "y": p.y + 0.5, "z": p.z, "vx": cos(a) * 26 * k * randf(), "vy": 16 + randf() * 30 * k, "vz": sin(a) * 26 * k * randf(), "s": 0.8, "gr": 2.4 * k, "life": 2.2 + randf(), "c": [0.28, 0.21, 0.14], "a": 0.8, "up": -13.0, "drag": 0.5})
		_scar(p.x, p.z, 17 if big else 8)
func _strike(b: Shot, p: Vector3, air: bool) -> void:
	if m.globe.on and not air:      # over the real Earth only a puff of white smoke and nothing is hurt
		for i in 9: m.fx.puff({"x": p.x, "y": p.y + 1, "z": p.z, "vx": _rs() * 3, "vy": 3 + randf() * 5, "vz": _rs() * 3, "s": 1.2, "gr": 2.6, "life": 4 + randf() * 3, "c": [0.95, 0.96, 0.97], "a": 0.6, "up": 0.5, "drag": 0.8})
		if b.mine:
			m.say("Practice bomb: white smoke only" if b.k == 1 else "Practice round: white smoke only")
			if run.get("salvo", 0) > 0: run.scored = true
		return
	_bang(p, b.k == 1, air); var rad := 34.0 if b.k == 1 else 15.0; var hit: Target = null; var near := 1e9; var list: Array = (D + foes.values() + ([] if b.mine else [ME])) if air else (R.T if R != null else [])
	for q in list:
		if q.down > 0 or (q.id != "" and not m.net.peers.has(q.id)): continue
		var qp: Vector3 = _pos() if q.me else q.p; var d := Vector3(qp.x - p.x, qp.y - p.y if air else 0.0, qp.z - p.z).length(); near = minf(near, d)
		if d < (26.0 if q.id != "" or q.me else rad):
			hit = q
			if q.me: _struck(b)
			elif q.id == "": _ruin(q)
	var s = m.s; var d := _pos().distance_to(p); var r := 130.0 if b.k == 1 else 50.0      # too close to a plane: it feels it
	if d < r and s.crashed == "" and not (air and b.k == 2): var f := 1 - d / r; var o := (_pos() - p) / maxf(d, 1) * f * 9 * (1.0 if m.P.mass < 3e4 else 0.25); s.v[0] += o.x; s.v[1] += o.y; s.v[2] += o.z
	if not b.mine: return
	if b.free:
		if hit != null: m.say("Direct hit: " + hit.name.to_lower(), 4); _say("hit")
		return
	if run.get("salvo", 0) > 0 and b.k == 1:      # one stick of bombs is judged as a whole
		if hit != null: run.got[hit.i] = true
		run.near = minf(run.near, near); run.fell += 1
		if run.fell < run.salvo: return
		var hits: int = run.got.size(); m.say("Hit %d of %d targets" % [hits, run.aims.size()] if hits > 0 and not run.aims.is_empty() else ("Direct hit: " + str(run.name).to_lower() if hits > 0 else "Missed by %d m" % roundi(run.near)), 4); _say("hit" if hits > 0 else ("near" if run.near < 60 else "miss")); run.scored = true; return
	if hit != null and hit.id != "": hit.hit = true; m.say("You hit " + hit.name, 4); _say("hit"); return
	m.say(("Shot down: " if air else "Direct hit: ") + hit.name.to_lower() if hit != null else "Missed" + (" by %d m" % roundi(near) if near < 400 else ""), 4); _say(("splash" if air else "hit") if hit != null else ("near" if near < 60 else "mist"))
	if T != null and T.down > 0 and run.get("salvo", 0) == 0: unlock(true)
func _struck(b: Shot) -> void:      # a friend's missile hits me. Small planes stand one, sometimes two; a big one more
	var s = m.s
	if s.crashed != "" or s.wheels_down > 0 or Time.get_ticks_msec() - hit_t < 300: return
	hit_t = Time.get_ticks_msec(); var P: Dictionary = m.P; var big := 0.36 if P.mass > 5e4 else (1.0 if P.kind == "prop" else 0.62); var k := randi() % 3; s.dmg[k] = minf(1, s.dmg[k] + big); s.dmg[3] = minf(1, s.dmg[3] + big * 0.7); shake = 1.4
	for i in 3: s.w[i] += _rs() * (0.05 if P.mass > 5e4 else 0.5)
	var who = m.net.peers.get(b.from); var nm: String = who.n if who != null and who.n != "" else "A friend"
	if s.dmg[0] + s.dmg[1] + s.dmg[2] + s.dmg[3] > 1.75: s.crashed = "Shot down by " + nm; _bang(_pos(), true, true)
	else: m.say(nm + " hit your plane", 5)
func flare() -> void:      # hot lights that a missile may follow instead of the plane
	if Time.get_ticks_msec() - flare_t < 900: return
	flare_t = Time.get_ticks_msec(); flares += 1; m._play("ignite", 0.5, 2.2); _glow(_pos(), _vel(), _quat())
func _glow(p: Vector3, v: Vector3, q: Quaternion) -> void: for i in 6: var d := q * Vector3((i - 2.5) * 7, -9 - randf() * 6, 12 + randf() * 10); sparks.append([p, Vector3(v.x * 0.8 + d.x, v.y + d.y, v.z * 0.8 + d.z), 0.0])
static func _fooled(id: int, k: int) -> bool: return fposmod(absf(sin(id * 12.9898 + k * 78.233) * 43758.5453), 1.0) < 0.62      # both players work this out from the same numbers
func _ruin(q: Target) -> void:
	q.down = 75 if q.ground else 40
	if q.ground: q.g.visible = false; q.w.visible = true; q.burn = 40
	else: q.fall = true; q.fp = q.p; q.fv = q.v; q.ft = 0

# ---------------------------------------------------------------- letting go of one
func _add(b: Shot) -> void:
	b.g = Yard.piece("missile" if b.k == 2 else "bomb", _missile if b.k == 2 else _bomb); add_child(b.g)
	if b.k == 2: b.trail = Fx.Ribbon.new(m.fx, 13.0, 0.16, 1.5, 0.85, false, true); b.trail.mat.set_shader_parameter("u_tint", Vector3(0.95, 0.95, 0.95))
	shots.append(b)
## a friend's plane as a target: where it is right now, or null when it cannot be one
func foe(id: String) -> Target:
	var d = m.net.peers.get(id); var o = m.friends.others.get(id)
	if d == null or o == null or d.far or d.rd != 0 or d.down or d.mn: return null
	if not foes.has(id): var t := Target.new(); t.id = id; t.i = tag_of(d.r); foes[id] = t
	var q: Target = foes[id]; q.name = d.n if d.n != "" else "Your friend"; q.p = o.model.position; q.v = Vector3(d.f[3], d.f[4], d.f[5]); q.u = q.v; q.fl = d.fl; q.air = d.f[1] - World.height(d.f[0], d.f[2]) > 25; return q
func _by_index(i: int) -> Target:
	if i >= 1000:
		if i == tag_of(m.net.luck): return ME
		for id in m.net.peers: if tag_of(m.net.peers[id].r) == i: return foe(id)
		return null
	if i >= 10: return D[i - 10] if i - 10 < D.size() else null
	return R.T[i] if R != null and i >= 0 and i < R.T.size() else null
func _release(k: int, to: Target) -> void:
	var P: Dictionary = m.P; var b := Shot.new(); b.k = k; b.p = _pos() + _quat() * (_bay_spot() if k == 1 else Vector3((1 if left & 1 else -1) * P.span * 0.28, -0.35, 0.6)); b.v = _vel() + _quat() * Vector3(0, -2.4 if k == 1 else -3.0, 0); b.q = _quat(); b.tg = to; b.free = to == null; b.mine = true; n = (n + 1) % 1000000; b.id = n; _add(b)
	sent.append([[b.id, k, to.i if to != null else -1, b.p.x, b.p.y, b.p.z, b.v.x, b.v.y, b.v.z], Time.get_ticks_msec()])
	if sent.size() > 2: sent.pop_front()
	left -= 1
	if k == 1: m._play("lock", 0.8, 0.7); m.s.v[1] += 0.07
	else: m._play("ignite", 0.9, 1.5); m._play("lock", 0.6, 1.2)

# ---------------------------------------------------------------- flying things, every step
func _fly(dt: float) -> void:
	for b in shots:
		if b.k == 2 and b.tg != null and (b.tg.id != "" or b.tg.me):
			if b.tg.id != "": foe(b.tg.id)
			var k: int = flares if b.tg.me else b.tg.fl; var tp: Vector3 = _pos() if b.tg.me else b.tg.p; var d: float = tp.distance_to(b.p)
			if b.fl0 < 0: b.fl0 = k
			if k > b.fl0: b.fl0 = k; if d > 250 and d < 3500 and _fooled(b.id, k): b.tg = null; b.lost = true
			if b.tg != null and b.tg.me and d < 9000: coming = [d, Time.get_ticks_msec()]; from = b.p
		b.t += dt; var q: Target = b.tg if b.tg != null and b.tg.down <= 0 else null; var V: float = b.v.length()
		if b.k == 1:      # a bomb falls; its fins steer it the last bit to the target
			b.v *= 1 - DRAG * V * dt; b.v.y -= G * dt
			if q != null and b.t > 1.2:
				var hh := maxf(1, b.p.y - q.p.y); var T1: float = (b.v.y + sqrt(maxf(0, b.v.y * b.v.y + 2 * G * hh))) / G; var k2 := 2 / maxf(1, T1 * T1)
				b.v.x += clampf((q.p.x - (b.p.x + b.v.x * T1)) * k2, -4.5, 4.5) * dt * 1.6; b.v.z += clampf((q.p.z - (b.p.z + b.v.z * T1)) * k2, -4.5, 4.5) * dt * 1.6
		elif b.t < 0.35: b.v.y -= G * dt
		else:      # a short drop, then the motor, always turning towards where the target will be
			var sp := minf(V + 210 * dt if b.t < 5 else V - 26 * dt, 940); var d: Vector3 = b.v / V
			if q != null:
				var r: Vector3 = (_pos() if q.me else q.p) - b.p; var L := r.length(); var w := r + (_vel() if q.me else q.u) * (L / maxf(200, sp)); var n1 := w.normalized(); var a := acos(clampf(d.dot(n1), -1, 1)); d = (d + (n1 - d) * minf(1, 1.15 * dt / maxf(a, 1e-4))).normalized()
				if L < 11 or (L < 60 and L > b.last and L < 26): b.dead = true; _strike(b, b.p, not q.ground); continue
				b.last = L
			b.v = d * sp
		b.p += b.v * dt; var g := maxf(World.height(b.p.x, b.p.z), 0)
		if b.p.y < g: b.dead = true; _strike(b, Vector3(b.p.x, g, b.p.z), false)
		elif b.t > (24 if b.k == 2 else 95): b.dead = true; if b.mine and b.k == 2: m.say("A flare fooled your missile" if b.lost else "The missile ran out of fuel"); _say("mist")
		if b.v.length() > 1: b.q = Quaternion(Basis.looking_at(b.v.normalized(), Vector3.UP if absf(b.v.normalized().y) < 0.99 else Vector3.RIGHT))
	for b in shots.filter(func(x) -> bool: return x.dead): b.g.queue_free(); if b.trail != null: spare.append(b.trail)
	shots = shots.filter(func(x) -> bool: return not x.dead)
	if R != null: for q in R.T: if q.down > 0: q.down -= dt; if q.down <= 0: q.g.visible = true; q.w.visible = false
	for d in D:
		if d.down > 0: d.down -= dt
		if d.fall:
			d.ft += dt; d.fv.y -= G * dt; d.fp += d.fv * dt; var g := maxf(0, World.height(d.fp.x, d.fp.z))
			if d.fp.y < g or d.ft > 40: d.fall = false; if d.ft < 40: _bang(Vector3(d.fp.x, g, d.fp.z), false, false)
	for q in later: q[0] -= dt
	for q in later.filter(func(x) -> bool: return x[0] <= 0): q[1].call()
	later = later.filter(func(x) -> bool: return x[0] > 0)

# ---------------------------------------------------------------- the plane turns to the target by itself: a steady hand that only cares about direction, height and speed
func take() -> void: hands.reset(m.s.thr); pw = m.s.thr; way = 0.0
func _steer(dt: float, lag: float, hdg: float, alt: float, kias: float, rush := false) -> void:
	var s = m.s; var P: Dictionary = m.P; var inp: Dictionary = m.inp; var V := kias / KT * sqrt(1.225 / (1.225 * exp(-s.p[1] / 9300))); var here := atan2(s.v[0], -s.v[2]); var d0 := _wrap(hdg - here); var d := absf(d0) * way if absf(d0) > 2.4 and way != 0 else d0; var go := here + clampf(d, -0.9, 0.9); var gd := -99.0
	for t in [2.0, 4.0, 7.0, 10.0, 14.0, 19.0, 25.0]: gd = maxf(gd, (maxf(World.height(s.p[0] + s.v[0] * t, s.p[2] + s.v[2] * t), World.height(s.p[0] + sin(go) * V * t, s.p[2] - cos(go) * V * t)) + 280 - s.p[1]) / maxf(1, t - 1))
	var slow: bool = P.kind != "fighter"; var vy := clampf(maxf((alt - s.p[1]) * (0.2 if rush else 0.12), gd), -(18.0 if rush else 12.0) if slow else (-75.0 if rush else -30.0), 14.0 if slow else 95.0); spot.p = _pos() + _vel() * lag; spot.v = Vector3(sin(go) * V, vy, -cos(go) * V); spot.a = Vector3.ZERO; var w: PackedFloat64Array = m.weather.wind(s.p, s.t); hands.fly(s, P, spot, dt, Vector3(w[0], w[1], w[2]), inp.trim, lag, 1.0, {"fighter": "attack", "airliner": "bomber"}.get(P.kind, "prop")); way = signf(d); inp.pitch = hands.pitch; inp.roll = clampf(hands.roll, -0.8, 0.8); inp.yaw = 0.0
	var e := V - _vel().length(); var raw := pw + e * 0.05; var top := 0.85 if not slow and not (rush and e > 25) else 1.0
	if (raw < top or e < 0) and (raw > 0 or e > 0): pw = clampf(pw + clampf(e, -8, 8) * 0.012 * dt, 0, top)
	inp.throttle = clampf(raw, 0, top)
func lock(q: Target, all: Array = []) -> void:
	if not LOAD.has(m.P.id): return
	if m.s.wheels_down > 0: m.say("Take off first. Then lock a target"); return
	var big: bool = m.P.id == BOMBER
	T = q; run = _plan("everything" if not all.is_empty() else q.name, maxf(m.s.p[1], 2600 if big else 900), all); hands.reset(m.s.thr); pw = m.s.thr
	if m.sys.ap.on: m.sys.engage(false, m.s, m._heading())
	if m.flock.J != null: m.flock.stop(true)
	m.inp.gear = 0; m.radio.load_voices(["com"]); m._play("chime", 0.7, 1.4); _say("turn" if big else "lock", true); m.say("Locked: " + q.name + (". The plane does the rest" if big else ". The plane turns to it by itself"))
func _plan(nm: String, alt: float, all: Array) -> Dictionary:
	return {"name": nm, "all": all, "st": "go", "alt": alt, "mine": 0.0, "out": 0.0, "stuck": 0.0, "ready": false, "why": "", "dist": 0.0, "eta": 0.0, "told": {}, "salvo": 0, "togo": 0, "next": 0.0, "fell": 0, "got": {}, "near": 1e9, "aims": [], "scored": false, "wait": 0.0, "hdg": 0.0, "lk": 0.0}
func unlock(quiet := false) -> void:
	if T == null: return
	T = null; run = {}
	if open: _doors(false)
	if not quiet: m.say("Target let go. You fly")
func _doors(v: bool, still := false) -> void:
	if open == v: return
	open = v; m._play("uplock", 0.8, 0.8)
	if not still: _say("bo" if v else "bc")
## where a bomb let go now would come down: [x, z, seconds]
static func fall(p: Vector3, v: Vector3) -> Vector3:
	var t := 0.0; var h := 0.1
	while t < 90:
		v *= 1 - DRAG * v.length() * h; v.y -= G * h; p += v * h; t += h
		if v.y < 0 and p.y < World.height(p.x, p.z): break
	return Vector3(p.x, p.z, t)
func _bay_spot() -> Vector3: var i := left - 1; return Vector3((1 if i & 1 else -1) * 1.1, -1.4, -1.5 + (i % 4) * 0.5)
## out if it is too close, turn in, doors, drop, doors, and on to the next one
func _bomber(dt: float, lag: float, dist: float, brg: float, off: float, free: bool) -> void:
	var s = m.s; var here := atan2(s.v[0], -s.v[2]); var V := Vector2(s.v[0], s.v[2]).length(); var aims: Array = run.all.filter(func(q) -> bool: return q.down <= 0); var one0: int = maxi(aims.size(), mini(left, aims.size() * 2)) if not run.all.is_empty() else 4
	if left <= 0 and run.salvo == 0: _say("out"); unlock(true); m.say("All bombs gone. Land and load new ones", 4); return
	var f := fall(_pos() + Vector3(0, -1.5, 0), _vel()); var need := V * f.z; var ax := T.p.x - f.x; var az := T.p.z - f.y; var along := ax * sin(here) - az * cos(here); var side := ax * cos(here) + az * sin(here); var eta := along / maxf(V, 1); run.eta = eta; var to := brg
	# how much straight flight would be left after turning in from here
	var R0 := V * V / 7.6; var sg := signf(off) if off != 0 else 1.0; var cx: float = s.p[0] + cos(here) * R0 * sg - T.p.x; var cz: float = s.p[2] + sin(here) * R0 * sg - T.p.z; var d2 := cx * cx + cz * cz; var straight := sqrt(d2 - R0 * R0) if d2 > R0 * R0 else 0.0
	if run.st == "go":
		if absf(off) < 0.12 and dist > need + V * 4: run.st = "run"
		elif (absf(off) < 0.35 and dist > need + V * 9) or straight > need + V * 9: run.st = "turn"
		else:
			run.st = "out"; run.hdg = here
			if not run.told.has("w"): run.told.w = 1; _say("wide")
		run.why = "Turning to the target"
	if run.st == "turn":
		run.why = "Turning to the target"
		if absf(off) < 0.12: run.st = "run" if dist > need + V * 4 else "out"; run.hdg = here
	if run.st == "out":
		to = run.hdg; run.why = "Flying out first, then it turns in"
		if straight > need + V * 14: run.st = "turn"
	if run.st == "run":
		to = brg + (clampf(side / maxf(1500, dist) * 1.5, -0.2, 0.2) if absf(off) < 1 else 0.0)
		if absf(off) > 0.8 and run.salvo == 0: run.st = "go"
		run.why = "Doors open. Drop in %d s" % roundi(maxf(0, eta)) if open else "On the way: " + ("%d km" % roundi(dist / 1000) if eta > 60 else "%d s" % roundi(eta))
		if eta < 14 and eta > 0 and not open: _doors(true)
		if eta < 10.4 and eta > 6 and not run.told.has("t"): run.told.t = 1; _say("ten")
		if eta < 4.6 and not run.told.has("f"): run.told.f = 1; _say("five")
		var lead := (one0 - 1) * 0.17
		if eta < lead and eta > -3 and absf(side) < 320 and run.salvo == 0: run.salvo = mini(one0, left); run.aims = aims; run.togo = run.salvo; run.next = 0.0; _say("away", true)
		elif eta <= -3 and run.salvo == 0: run.st = "out"; run.hdg = here; run.told = {}; _doors(false)
		if run.togo > 0:
			run.next -= dt
			if run.next <= 0:
				run.next = 0.34; run.togo -= 1; _release(1, run.aims[(run.salvo - 1 - run.togo) % run.aims.size()] if not run.aims.is_empty() else T)
				if run.togo == 0: run.st = "home"; run.hdg = here; run.wait = 1.6
	if run.st == "home":
		to = run.hdg; run.why = "Bombs away"; run.wait -= dt
		if run.wait < 0 and open: _doors(false)
		if run.scored:
			if not run.all.is_empty(): _next_one()
			else: unlock(true)
			return
		if run.wait < -75: unlock(true); return
	if not free: _steer(dt, lag, to, run.alt, 300.0)
func _next_one() -> void:
	see = null; var L: Array = run.all.filter(func(q) -> bool: return q.down <= 0)
	if L.is_empty() or left <= 0: _say("out" if left <= 0 else "done"); m.say("All bombs gone" if left <= 0 else "Everything on the range is hit", 4); unlock(true); return
	var here := _pos(); L.sort_custom(func(a, b) -> bool: return a.p.distance_to(here) < b.p.distance_to(here)); T = L[0]; run = _plan("everything", run.alt, run.all); _say("next")
## bombs anywhere, without a target. Tap: one bomb. Keep it pressed: one after the other. The doors open first and close by themselves
func bombs(on: bool) -> void:
	if not on:
		if drop != null: drop.held = false
		return
	if m.P.id != BOMBER or m.s.wheels_down > 0 or m.s.crashed != "": return
	if left <= 0: _say("out", true); m.say("No bombs left. Land and load new ones", 4); return
	if T != null: m.say("It is on its way to a target. Let the target go first"); return
	m.radio.load_voices(["com"]); drop = {"held": true, "want": 1, "t": 0.05 if open else 0.9, "close": 0.0}; _doors(true, true)
func _freely(dt: float) -> void:
	if drop == null: return
	if m.s.wheels_down > 0 or m.s.crashed != "" or T != null:
		drop = null
		if T == null: _doors(false, true)
		return
	drop.t -= dt
	if drop.t > 0: return
	if left > 0 and (drop.want > 0 or drop.held):
		if drop.want > 0: _say("away")
		drop.want = 0; _release(1, null); drop.t = 0.38; drop.close = 0.0
		if left <= 0: m.say("That was the last bomb", 3)
	else:
		drop.close += dt
		if drop.close > 3.5: drop = null; _doors(false, true)
## a ring on the ground: where a bomb would come down if you let it go now
func _aim(dt: float, cam: Camera3D) -> void:
	var on: bool = m.P.id == BOMBER and open and T == null and m.s.wheels_down == 0 and m.s.crashed == "" and m.screen == "fly"
	if not on:
		if ring != null: ring.visible = false
		return
	if ring == null:
		var S := SurfaceTool.new(); S.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 48:
			var a := i * TAU / 48; var b := (i + 1) * TAU / 48; var A := Vector3(cos(a), 0, sin(a)); var B := Vector3(cos(b), 0, sin(b))
			for v in [A, B, B * 0.86, A, B * 0.86, A * 0.86, A * 0.14, B * 0.14, Vector3.ZERO]: S.add_vertex(v)
		ring = MeshInstance3D.new(); ring.mesh = S.commit(); var mt := StandardMaterial3D.new(); mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mt.albedo_color = Color(1, 0.66, 0.16, 0.85); mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mt.no_depth_test = true; mt.cull_mode = BaseMaterial3D.CULL_DISABLED; mt.disable_fog = true; mt.render_priority = 9
		ring.material_override = WebMat.of(mt); ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(ring)
	ring_t -= dt
	if ring_t > 0 and ring.visible: return
	ring_t = 0.05; var f := fall(_pos() + _quat() * _bay_spot(), _vel() + _quat() * Vector3(0, -2.4, 0)); ring.position = Vector3(f.x, maxf(0, World.height(f.x, f.y)) + 1, f.y); ring.scale = Vector3.ONE * maxf(18, cam.global_position.distance_to(ring.position) * 0.022); ring.visible = true
## the bombs that hang in the bays
func _racks() -> void:
	if m.P.id != BOMBER or not m.model.nodes.has("roomL"): return
	if rack == null or not is_instance_valid(rack[0]) or rack[0] != m.model:
		rack = [m.model, []]
		for q in [[-1, "roomL"], [1, "roomR"]]:
			for k in 8: var o := Yard.piece("bomb", _bomb); o.position = Vector3(q[0] * (0.62 if k & 1 else 1.52), 0.12 - (0.62 if k & 2 else 0.0), (1.65 if k & 4 else -1.65) + (7.6 + 14.2) / 2 - 12.55); m.model.nodes[q[1]].add_child(o); rack[1].append(o)
	for i in 16: rack[1][i].visible = (i % 8) * 2 + (1 if i >= 8 else 0) < left
func _attack(dt: float, lag: float) -> void:
	var s = m.s; var inp: Dictionary = m.inp
	if T.down > 0 and run.salvo == 0:
		if not run.all.is_empty(): _next_one()
		else: unlock(true)
		return
	var r := T.p - _pos(); var dist := Vector2(r.x, r.z).length(); var brg := atan2(r.x, -r.z); var here := atan2(s.v[0], -s.v[2]); var off := _wrap(brg - here); run.dist = dist
	# your own stick always wins: move it and you fly, let go and it goes on
	if Vector2(inp.roll, inp.pitch).length() > 0.12: run.mine = 1.2; run.alt = maxf(300, s.p[1]); hands.reset(s.thr)
	if run.mine > 0: run.mine -= dt
	var free: bool = run.mine > 0
	if m.P.id == BOMBER: _bomber(dt, lag, dist, brg, off, free); return
	var going := shots.any(func(b) -> bool: return b.mine and b.tg == T)
	if left <= 0 and not shots.any(func(b) -> bool: return b.mine): _say("out", true); m.say("No missiles left. Land and load new ones", 4); unlock(true); return
	if not T.ground: run.alt += (T.p.y - run.alt) * dt * 0.2
	var cone := absf(off) < (0.5 if T.ground else 1.0); var ready: bool = cone and dist < 9000 and dist > (700 if T.ground else 350) and left > 0
	if not T.ground and not cone and dist < 5000: run.stuck += dt; if run.stuck > 14: run.stuck = 0.0; run.out = 11.0
	if T.ground or cone or dist >= 5000: run.stuck = 0.0
	if dist < 1500 and T.ground and absf(off) > 0.8: run.out = 5.0
	if run.out > 0: run.out -= dt
	var near: bool = not T.ground and T.p.distance_to(_pos()) < 2600 and run.out <= 0 and _safe()
	if near and not free: _chase(dt)
	if near and run.out <= 0: run.alt = s.p[1]
	if not free and not near: var ld := atan2(r.x + T.v.x * dist / 330, -(r.z + T.v.z * dist / 330)) if T.id != "" else brg; _steer(dt, lag, here if run.out > 0 else ld, run.alt, clampf(T.v.length() * KT * sqrt(exp(-s.p[1] / 9300)) + 70, 300, 620) if T.id != "" else 380.0)
	run.lk = clampf(run.get("lk", 0.0) + (dt / 1.1 if ready else -dt / 0.8), 0, 1)
	if ready and run.lk < 1:      # the seeker closes on it, quicker and quicker beeps
		ready = false; beep -= dt
		if beep <= 0: beep = lerpf(0.26, 0.09, run.lk); m._play("click", 0.45, 2.1)
	run.why = "No missiles left" if left <= 0 else ("Flying out, then back in" if run.out > 0 else ("Turning to the target" if not cone else ("Too far: get closer" if dist >= 9000 else ("Too close" if dist <= 700 and T.ground else ("In range: shoot" if ready else "Locking")))))
	if going: ready = false; run.why = "Missile on its way"
	if ready and not run.ready: _say("rdy", true); m._play("chime", 0.6, 1.7)
	run.ready = ready
## room under me to pull the nose about
func _safe() -> bool:
	var s = m.s
	for q in [0.0, 2.5, 5.0]: if s.p[1] + minf(0, s.v[1]) * q < World.height(s.p[0] + s.v[0] * q, s.p[2] + s.v[2] * q) + 420: return false
	return s.ias > 75
## close in: the nose goes onto the spot where the gun would hit, the lift turned towards it, as a fighter pilot pulls
func _chase(dt: float) -> void:
	var s = m.s; var inp: Dictionary = m.inp; var c := _pos(); var aim: Vector3 = fight.lead(T) if T.p.distance_to(c) < 1900 else T.p + T.v * minf(3.0, T.p.distance_to(c) / 900.0); var d := (_quat().inverse() * (aim - c)).normalized(); var ex := atan2(d.x, -d.z); var ey := atan2(d.y, -d.z); var err := Vector3(0, 0, -1).angle_to(d)
	var up := _quat().inverse() * Vector3.UP; var bank := atan2(-up.x, up.y)      # the way I lean: right is plus
	var roll_to := atan2(d.x, d.y + 0.02); var far := smoothstep(0.05, 0.16, err)
	var q := _quat(); var dq := cq.inverse() * q; cq = q; if dq.w < 0: dq = -dq
	rr = lerpf(rr, clampf(-2.0 * dq.z / maxf(dt, 0.001), -6, 6), 1 - exp(-dt * 20)); var pr := clampf(2.0 * dq.x / maxf(dt, 0.001), -2, 2)      # how fast I roll and pitch already
	var want_r := clampf(roll_to * 0.55 - rr * 0.30, -1, 1) * far + clampf(ex * 4.5 - bank * 0.12 - rr * 0.30, -0.6, 0.6) * (1 - far); var want_p := clampf(err * 2.6 * maxf(0.0, cos(roll_to)), 0, 1) * far + clampf(ey * 6.0 + ei - pr * 0.25, -0.5, 1.0) * (1 - far)
	ei = clampf(ei + ey * dt * 3.0, -0.2, 0.9) if far < 0.5 else ei * exp(-dt)
	if absf(roll_to) > 2.2 and err < 0.5: want_r = clampf(ex * 2.0, -0.4, 0.4); want_p = clampf(ey * 2.0, -0.45, 0)      # a little below me: push, do not roll upside down
	var e := 1 - exp(-dt * 14); ch.x += (want_r - ch.x) * e; ch.y += (want_p - ch.y) * e; inp.roll = ch.x; inp.pitch = ch.y; inp.yaw = clampf(ex * 2.2, -0.4, 0.4) * (1 - far)
	var gap := T.p.distance_to(c); var close := (T.v - _vel()).dot((T.p - c) / maxf(gap, 1)); if gap < 190 and close < -40: run.out = 2.5      # do not fly into him
	var go := clampf(0.72 + ((gap - 450.0) * 0.055 + close) * 0.02, 0.15, 1.0); pw = move_toward(pw, go, dt * 0.6); inp.throttle = pw; hands.reset(s.thr)
var ch := Vector2.ZERO; var cq := Quaternion.IDENTITY; var rr := 0.0; var ei := 0.0
func shoot() -> void:
	if T == null or cool > 0 or m.P.id == BOMBER: return
	if not m.knobs.armed(): m.say("The weapons are safe: switch the master arm on"); return
	if left <= 0: m.say("Nothing left. Land and load again"); return
	if not run.ready: m.say(run.why); return
	_release(2, T); _say("gone", true); cool = 0.8
var beep := 0.0
func steering() -> bool: return T != null and run.get("mine", 0.0) <= 0

func step(dt: float, lag: float) -> void:
	if dt <= 0: return
	var s = m.s; var has: bool = LOAD.has(m.P.id); cool = maxf(0, cool - dt)
	if has and not m.globe.on and s.wheels_down == 0: range_()
	if has or R != null or not m.net.peers.is_empty(): _drones(dt)
	_fly(dt)
	for id in m.net.peers:
		var d = m.net.peers[id]; var q := foe(id)
		if q != null and d.fl != q.seen_fl: if q.seen_fl >= 0: _glow(q.p, q.v, Quaternion.IDENTITY)
		if q != null: q.seen_fl = d.fl
		if d.down and foes.has(id) and foes[id].hit: foes[id].hit = false; m.say("You shot down " + foes[id].name, 5); _say("splash", true)
		if d.bb == null or d.far: continue
		if not seen.has(id): seen[id] = []
		for i in range(0, d.bb.size() - 9, 10):
			var b: Array = d.bb.slice(i, i + 10)
			if seen[id].has(b[0]): continue
			seen[id].append(b[0]); if seen[id].size() > 60: seen[id].pop_front()
			if b[9] > 3: continue
			range_(); var o := Shot.new(); o.k = 2 if int(b[1]) == 2 else 1; o.p = Vector3(b[3], b[4], b[5]); o.v = Vector3(b[6], b[7], b[8]); o.tg = _by_index(int(b[2])); o.id = int(b[0]); o.from = id; _add(o)
	if loading > 0:
		if s.wheels_down == 0 or _vel().length() > 1: loading = 0
		else: loading -= dt; if loading <= 0: left = LOAD.get(m.P.id, 0); _say("load", true); m.say("New bombs loaded" if m.P.id == BOMBER else "New missiles loaded")
	if not has or s.crashed != "": unlock(true); open = false; drop = null; fight.step(dt); return
	if T != null and s.wheels_down > 0: unlock(true)
	if T != null and T.id != "" and foe(T.id) == null: var nm := T.name; unlock(true); m.say(nm + " is out of reach")
	_freely(dt); fast_t -= dt; fight.step(dt)
	if T != null: _attack(dt, dt + lag)
	if open and s.ias * KT > 480 and fast_t <= 0: fast_t = 6.0; _say("fast")

func draw(dt: float, cam: Camera3D) -> void:
	var fx = m.fx; _eye(dt, cam); _aim(dt, cam); _racks()
	if shake > 0.005: shake *= exp(-dt * 3.2); cam.position += Vector3(_rs(), _rs(), _rs()) * shake * 0.35
	for b in shots:
		b.g.position = b.p - (b.v / 120.0 if b.mine else Vector3.ZERO); b.g.quaternion = b.q
		if b.trail != null:
			var on: bool = b.t > 0.35 and b.t < 6; b.trail.push(b.p.x, b.p.y, b.p.z, 1.0 if on else 0.0, dt); b.trail.draw(cam.global_position, dt)
			if on and dt > 0: fx.puff({"x": b.p.x, "y": b.p.y, "z": b.p.z, "vx": b.v.x, "vy": b.v.y, "vz": b.v.z, "s": 0.45, "gr": -0.5, "life": 0.045, "c": [9.0, 5.5, 2.4], "a": 0.9, "hot": 1, "drag": 0.0})
	for r in spare: r.push(0, 0, 0, 0, dt); r.draw(cam.global_position, dt)
	for r in spare.filter(func(x) -> bool: return x.pts.is_empty()): r.o.queue_free()
	spare = spare.filter(func(x) -> bool: return not x.pts.is_empty()); var c := cam.global_position
	if R != null:
		var near := Vector2(c.x - R.x, c.z - R.z).length(); R.g.visible = near < 26000 and not m.globe.on
		for q in scars: q.visible = not m.globe.on
		for q in R.T:
			if q.burn > 0 and q.down > 0 and dt > 0:
				q.burn -= dt
				if near < 14000 and randf() < dt * 5: var d := 0.05 + randf() * 0.05; fx.puff({"x": q.p.x + _rs() * 4, "y": q.p.y + 1, "z": q.p.z + _rs() * 4, "vx": 1.5 + _rs(), "vy": 6 + randf() * 4, "vz": _rs(), "s": 2.2, "gr": 3.4, "life": 7.0, "c": [d, d, d], "a": 0.6, "up": 0.8, "drag": 0.3})
	var live: bool = LOAD.has(m.P.id) or shots.any(func(b) -> bool: return b.tg != null and not b.tg.ground)
	for d in D:
		if d.g == null: if live and m.screen != "home": d.g = Yard.piece("drone", _drone); d.g.rotation_order = EULER_ORDER_YXZ; add_child(d.g)
		if d.g == null: continue
		d.g.visible = d.fall or (live and d.down <= 0 and m.screen != "home"); d.g.position = d.fp if d.fall else d.p
		if d.fall:
			d.g.rotation = Vector3(d.ft * 1.7, -d.psi, d.ft * 4)
			if randf() < dt * 30: fx.puff({"x": d.fp.x, "y": d.fp.y, "z": d.fp.z, "vx": 0.0, "vy": 1.0, "vz": 0.0, "s": 1.0, "gr": 2.2, "life": 3.0, "c": [6.0, 2.0, 0.4] if randf() < 0.3 else [0.06, 0.06, 0.06], "a": 0.7, "drag": 1.0})
		else: d.g.rotation = Vector3(0, -d.psi, -d.bank)
	for f in sparks:
		f[2] += dt; f[1].y -= 6 * dt; f[1] *= Vector3(exp(-dt * 0.9), exp(-dt * 0.3), exp(-dt * 0.9)); f[0] += f[1] * dt; fx.puff({"x": f[0].x, "y": f[0].y, "z": f[0].z, "vx": f[1].x, "vy": f[1].y, "vz": f[1].z, "s": 0.9, "gr": -0.8, "life": 0.07, "c": [14.0, 10.0, 6.0], "a": 0.95, "hot": 1, "drag": 0.0})
		if randf() < dt * 26: fx.puff({"x": f[0].x, "y": f[0].y, "z": f[0].z, "vx": 0.0, "vy": 0.4, "vz": 0.0, "s": 0.5, "gr": 1.5, "life": 2.4, "c": [0.9, 0.9, 0.92], "a": 0.45, "drag": 0.8})
	sparks = sparks.filter(func(x) -> bool: return x[2] < 3.6)
	var on: bool = not coming.is_empty() and Time.get_ticks_msec() - coming[1] < 250 and m.s.crashed == ""; warn_t -= dt
	if on and warn_t <= 0: warn_t = clampf(coming[0] / 6000, 0.12, 0.8); m._play("click", 0.9, 2.6)
	alarm.visible = on and m.screen == "fly"
	if on: alarm.text = "Missile coming: %.1f km. Flares, and turn hard" % (coming[0] / 1000)
	if fight != null: fight.draw_now(dt, cam)
	ui_t -= dt
	if ui_t <= 0:
		ui_t = 0.1; box.visible = T != null and (m.P.id == BOMBER or T.ground) and m.s.crashed == "" and m.screen == "fly"
		if box.visible: h1.text = "Target: " + (run.name if not run.all.is_empty() else T.name); h2.text = ("%d bombs" if m.P.id == BOMBER else "%d missiles") % left; cue.text = "You are flying. Let go and it goes on" if run.mine > 0 else run.why; cue.add_theme_color_override("font_color", Color("9af5b0") if run.ready else Color("ffcf87"))
## a camera at the target: you see the missile come in
func look_there(v: bool) -> void:
	if not v or T == null or not T.ground: see = null; return
	m.cams.pick("chase"); var all: bool = not run.all.is_empty(); see = {"p": Vector3(R.x, R.y, R.z) if all else T.p, "r": 330.0 if all else 120.0, "h": 105.0 if all else 34.0, "q": T, "a": atan2(m.s.p[2] - T.p.z, m.s.p[0] - T.p.x) + PI + 0.35, "end": 0.0}; m.look = Vector2.ZERO
func _eye(dt: float, cam: Camera3D) -> void:
	if see == null: return
	var mine := shots.any(func(b) -> bool: return b.mine)
	if m.cams.cur != "chase" or m.s.crashed != "": see = null; return
	if see.q.down > 0 and not mine: see.end += dt; if see.end > 7: see = null; return
	if see.q.down <= 0 and T != see.q and not mine: see = null; return
	see.a += dt * 0.02; var a: float = see.a - m.look.x; var X: float = see.p.x + cos(a) * see.r; var Z: float = see.p.z + sin(a) * see.r; cam.position = Vector3(X, maxf(World.height(X, Z) + 4, see.p.y + see.h * exp(-m.look.y * 0.9)), Z); cam.look_at(see.p + Vector3(0, 15, 0)); cam.fov = 55
# ---------------------------------------------------------------- buttons and menus
func menu() -> Array:
	var L: Array = []
	for id in m.net.peers: var q := foe(id); if q != null and q.air: L.append(q)
	if range_() != null and not m.globe.on: L.append_array(R.T)
	var big: bool = m.P.id == BOMBER
	if big: L = L.filter(func(q) -> bool: return q.ground)
	else: L.append_array(D)
	L = L.filter(func(q) -> bool: return q.down <= 0); var I: Array = L.map(func(q) -> Array: return [q.name, "%.1f km away%s" % [q.p.distance_to(_pos()) / 1000, ", your friend" if q.id != "" else ("" if q.ground else ", flying")], T == q, lock.bind(q)])
	if big and L.size() > 1: I.push_front(["Everything on the range", "All of them in one pass", T != null and not run.all.is_empty(), func() -> void: lock(_nearest(L), L)])
	if T != null: I.append(["Let the target go", "You fly by yourself again", false, unlock])
	return I
func _nearest(L: Array) -> Target:
	var c := _pos(); var q: Target = L[0]
	for x in L:
		if x.p.distance_to(c) < q.p.distance_to(c): q = x
	return q
func buttons(b: Callable) -> void:
	var s = m.s; var has: bool = LOAD.has(m.P.id); var up: bool = s.wheels_down == 0 and s.crashed == ""; b.call("bFlare", up and (not has or m.P.id == BOMBER) and not coming.is_empty() and Time.get_ticks_msec() - coming[1] < 1500, ""); b.call("bLock", has and up and m.P.id == BOMBER and (T != null or m.flock.J == null), "Targets" if T != null else "Lock a target"); b.call("bShoot", false, ""); b.call("bBomb", up and m.P.id == BOMBER and T == null, "Drop a bomb" if left > 0 else "No bombs left"); m.H.b.bShoot.on = run.get("ready", false); b.call("bSee", has and up and (see != null or (T != null and T.ground)), "Back to the plane" if see != null else "See the target"); b.call("bLoad", has and s.wheels_down > 0 and not m.crew.on and _vel().length() < 0.5 and left < LOAD.get(m.P.id, 0) and loading <= 0, "Load weapons")
func press(k: String) -> void:
	match k:
		"bFlare": flare()
		"bLock": m.H.open_menu("bLock", menu())
		"bShoot": shoot()
		"bSee": look_there(see == null)
		"bLoad": loading = 7; m.say("The ground crew brings new ones. Stay here")
## enough rounds of the gun in a friend's plane: his game hears of it as it hears of a missile, so it works with everybody's game, old or new
func shell(q: Target) -> void:
	var w := (q.p - _pos()).normalized(); var b := Shot.new(); b.k = 2; b.p = q.p - w * 60.0; b.v = q.v + w * 420.0; b.q = Quaternion(Basis.looking_at(w, Vector3.UP if absf(w.y) < 0.99 else Vector3.RIGHT)); b.tg = q; b.mine = true; n = (n + 1) % 1000000; b.id = n; _add(b); b.g.visible = false
	sent.append([[b.id, 2, q.i, b.p.x, b.p.y, b.p.z, b.v.x, b.v.y, b.v.z], Time.get_ticks_msec()])
	if sent.size() > 2: sent.pop_front()
## straight into it: up in the air, on the way to the range
func where() -> Dictionary:
	range_(); for q in R.T + D: if q.down > 0: q.down = 0; q.fall = false; if q.ground: q.g.visible = true; q.w.visible = false
	var big: bool = m.P.id == BOMBER; var a := 0.6; var far := 21000.0 if big else 14000.0; var X: float = R.x - sin(a) * far; var Z: float = R.z + cos(a) * far; var top := 0.0
	for i in 15: top = maxf(top, World.height(lerpf(X, R.x, i / 14.0), lerpf(Z, R.z, i / 14.0)))
	var y := maxf(3600 if big else 1900, top + 500); return {"x": X, "y": y, "z": Z, "hdg": rad_to_deg(a), "V": (300 if big else 380) / KT * sqrt(exp(y / 9300)), "thr": 0.35}
func reset() -> void:
	left = LOAD.get(m.P.id, 0); T = null; run = {}; loading = 0; see = null; sent = []; open = false; drop = null
	for b in shots: b.g.queue_free(); if b.trail != null: spare.append(b.trail)
	shots = []; coming = []
	if LOAD.has(m.P.id): m.radio.load_voices(["com"])
func move(by: Vector2) -> void: for b in shots: b.p += Vector3(by.x, 0, by.y)
func report() -> Dictionary:
	var o := {}; if flares: o["fl"] = flares
	var now := Time.get_ticks_msec(); var bb: Array = []
	for q in sent:
		if now - q[1] >= 1500: continue
		for i in 9: bb.append(q[0][i] if i < 3 else snappedf(q[0][i], 0.1))
		bb.append(snappedf((now - q[1]) / 1000.0, 0.01))
	if not bb.is_empty(): o["bb"] = bb
	return o

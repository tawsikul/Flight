extends Node3D
## The cockpit (cockpit.js): the real inside of each aircraft, around the pilot's eyes at 0, 0, 0, looking along -z. The stick, levers and needles follow the flight.
## It stays at the middle of the world, where numbers are exact; the shader moves it to the eyes (global g_pit).
const WebMat := preload("res://src/webmat.gd")
const Air := preload("res://src/air.gd")
const Screens := preload("res://src/screens.gd")
const Cdu := preload("res://src/cdu.gd")
const INSIDE := {"a359": "a388"}      # the A350 borrows the A380's flight deck
const DEG := PI / 180.0
const FILL := {"f16": 2.4, "a388": 4.2, "a359": 4.2, "c172": 1.8, "b77w": 1.6, "b789": 2.6}
const NEAR := {"b77w": 0.10, "a388": 0.17}
# where the lamps are, and the colour of the lit lettering: [dome, flood a, flood b, how soft, flood colour, ink]
const NIGHT := {
	"c172": [[0.2, 0.42, 0.35], [0.05, -0.08, -0.42], [0.42, -0.08, -0.42], 1.0, 0xff7a50, [1, 0.62, 0.42]], "f16": [[0, 0.2, 0.55], [-0.22, -0.18, -0.45], [0.22, -0.18, -0.45], 0.4, 0xc8ffc8, [0.55, 1, 0.6]], "f22": [[0, 0.2, 0.6], [-0.25, -0.18, -0.45], [0.25, -0.18, -0.45], 0.4, 0xa8ffb0, [0.55, 1, 0.62]], "f35": [[0, 0.2, 0.6], [-0.25, -0.2, -0.45], [0.25, -0.2, -0.45], 0.4, 0xb8ffc0, [0.6, 1, 0.66]],
	"b789": [[0.57, 0.62, 0.55], [0.10, -0.26, -0.42], [1.04, -0.26, -0.42], 1.0, 0xffd2a0, [1, 0.94, 0.82]], "b77w": [[0.57, 0.62, 0.55], [0.10, -0.26, -0.42], [1.04, -0.26, -0.42], 1.0, 0xffd2a0, [1, 0.94, 0.82]], "a225": [[0.52, 0.30, 0.6], [0.05, -0.32, -0.55], [0.99, -0.32, -0.55], 1.0, 0xff8f68, [1, 0.66, 0.46]], "conc": [[0.52, 0.30, 0.6], [0.05, -0.32, -0.55], [0.99, -0.32, -0.55], 1.0, 0xffb080, [1, 0.86, 0.66]],
	"sr71": [[0, 0.16, 0.25], [-0.22, -0.26, -0.50], [0.22, -0.26, -0.50], 0.5, 0xff8a60, [1, 0.55, 0.36]], "su35": [[0, 0.2, 0.45], [-0.22, -0.26, -0.50], [0.22, -0.26, -0.50], 0.5, 0xff7a5a, [1, 0.50, 0.34]], "mig29": [[0, 0.2, 0.45], [-0.22, -0.26, -0.50], [0.22, -0.26, -0.50], 0.5, 0xff7a5a, [1, 0.50, 0.34]],
	"b2": [[0.66, 0.38, 0.1], [0, -0.30, -0.62], [1.32, -0.30, -0.62], 1.0, 0xbfe8c8, [0.72, 1, 0.80]], "a388": [[0.56, 0.62, 0.55], [0.10, -0.32, -0.40], [1.02, -0.32, -0.40], 1.0, 0xffdcb0, [1, 0.93, 0.80]]}
var id := ""; var ok := false; var parts: Array = []; var mats: Array = []; var inks: Array = []; var H := {}; var file := ""; var lit := 1.0
var val := {}; var movers: Array = []; var sw: Array = []; var tab: PackedFloat32Array; var table: ImageTexture; var screens: Array = []

static func has(plane: String) -> bool: return FileAccess.file_exists("res://pits/%s.json" % INSIDE.get(plane, plane))
static func amount(r: Dictionary, x: float) -> float:
	var y := 0.0
	if r.has("tab"):
		var t: Array = r.tab; y = t[t.size() - 1][1]
		if x <= t[0][0]: y = t[0][1]
		else:
			for i in range(1, t.size()):
				if x <= t[i][0]: var a: float = t[i - 1][0]; var u: float = t[i - 1][1]; y = u + (t[i][1] - u) * (x - a) / (t[i][0] - a if t[i][0] != a else 1.0); break
	else: y = r.o + r.f * x
	if r.has("mn"): y = maxf(y, r.mn)
	if r.has("mx"): y = minf(y, r.mx)
	return y
## where a part sits for given figures: every rule in turn, the first one outermost
static func place(an: Array, v: Dictionary) -> Transform3D:
	var out := Transform3D.IDENTITY
	for r in an:
		var y := amount(r, float(v.get(r.ch, 0.0))); var a := Vector3(r.a[0], r.a[1], r.a[2])
		if r.k == "r":
			var c := Vector3(r.c[0], r.c[1], r.c[2]); var b := Basis(a.normalized(), y * DEG) if a.length_squared() > 1e-9 else Basis.IDENTITY; out = out * Transform3D(b, c - b * c)
		else: out = out * Transform3D(Basis.IDENTITY, a * y)
	return out

# ---------------------------------------------------------------- your own body in the seat, hands on the controls (seated() in crew.js)
const Person := preload("res://src/person.gd")
const DRESS := {"prop": "ga", "fighter": "jet", "airliner": "cap"}
const LAP := [10, -6, 8, 10, 14, 20, 10, 17, 24, 12, 20, 28, 14, 23, 32, 16, 0, 0, 0, 0]
static var grips := {}; var leaf: Node3D = null; var bend := Vector2.ZERO; var me: Person; var mem := {}
func _dress(kind: String) -> void:
	if grips.is_empty(): grips = JSON.parse_string(FileAccess.get_file_as_string("res://data/seats.json"))
	me = Person.new(); add_child(me); me.setup(DRESS.get(kind, "ga")); me.recorded = false; _paint(me, false)
## a body in the cockpit wears the cockpit's own material. whole: with a head
func _paint(who: Person, whole: bool) -> void:
	for mi: MeshInstance3D in who.body:
		var tag := str(mi.name).get_slice("__", 0); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if not whole and not tag in ["suit", "shoe", "hand"]: mi.visible = false; continue      # you do not see your own head
		var o := WebMat.plain(mi.get_surface_override_material(0)) as StandardMaterial3D; var s := ShaderMaterial.new(); s.shader = load("res://shaders/pit.gdshader"); s.set_shader_parameter("u_map", o.albedo_texture); s.set_shader_parameter("has_map", o.albedo_texture != null); s.set_shader_parameter("one_side", tag == "suit"); s.set_shader_parameter("u_cut", o.alpha_scissor_threshold if o.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED else 0.0)
		s.set_shader_parameter("u_col", Vector4(o.albedo_color.srgb_to_linear().r, o.albedo_color.srgb_to_linear().g, o.albedo_color.srgb_to_linear().b, 1.0)); s.set_shader_parameter("u_rough", o.roughness); mi.set_surface_override_material(0, s); mats.append(s); mi.custom_aabb = AABB(Vector3(-1e6, -1e6, -1e6), Vector3(2e6, 2e6, 2e6)); mi.extra_cull_margin = 16000.0
	for q in ["u_dome_at", "u_flood_a", "u_flood_b"]:
		for mi: MeshInstance3D in who.body:
			var s := mi.get_surface_override_material(0) as ShaderMaterial
			if s != null: s.set_shader_parameter(q, (mats[0] as ShaderMaterial).get_shader_parameter(q))
func _part(n: String) -> Transform3D:
	for p in parts:
		if p.name == n: return (p.g as Node3D).transform
	return Transform3D.IDENTITY
static func _v(a: Array) -> Vector3: return Vector3(a[0], a[1], a[2])
static func _a(v: Vector3) -> Array: return [v.x, v.y, v.z]
## seat: which chair; flies: hands on the controls; look: turned and tilted head; pedal: how hard the brakes are pressed
func sit(kind: String, seat: int, at: Vector3, flies: bool, look: Vector2, pedal: float, dt: float) -> void:
	if me == null: _dress(kind)
	_seat(me, mem, seat, at, flies, look, pedal, dt, bend)
## friends who share the plane: L: key -> {seat, skin, flies, rm: where they walk}
var pals := {}
func mates(L: Dictionary, kind: String, dt: float) -> void:
	for k in pals.keys(): if not L.has(k): (pals[k].p as Node).queue_free(); pals.erase(k)
	for k in L:
		var q: Dictionary = L[k]
		if not pals.has(k): var n := Person.new(); add_child(n); n.setup(DRESS.get(kind, kind), q.skin); n.recorded = false; _paint(n, true); pals[k] = {"p": n, "mem": {}, "walk": false}
		var o: Dictionary = pals[k]; var p: Person = o.p
		if q.rm != null and file in ["a388", "b77w", "b789", "conc", "a225"]:
			var e := 1 - exp(-dt * 8) if o.walk else 1.0; o.walk = true; p.position = Vector3(lerpf(p.position.x, q.rm[0], e), -1.18, lerpf(p.position.z, q.rm[1], e)); p.rotation = Vector3(0, lerp_angle(p.rotation.y, q.rm[2], e), 0); p.pose({"mode": "walk", "speed": 0.0 if absf(q.rm[3]) < 0.05 else q.rm[3], "low": q.rm[4]}, dt); continue
		o.walk = false; var S: Array = grips.SEATS.get(id, grips.SEATS.c172); var c: Dictionary = S[mini(int(q.seat), S.size() - 1)]; var t: float = c.get("turn", 0.0); p.rotation = Vector3(0, t, 0); _seat(p, o.mem, int(q.seat), _v(c.get("body", c.at)), q.flies, Vector2(sin(Time.get_ticks_msec() * 0.0005 + float(hash(k) % 7)) * -0.7, -0.05), 0.0, dt, Vector2.ZERO)
		p.position = _v(c.get("body", c.at)) - (p.sit_eye as Vector3).rotated(Vector3.UP, t)
func _seat(who: Person, mem2: Dictionary, seat: int, at: Vector3, flies: bool, look: Vector2, pedal: float, dt: float, lean2: Vector2) -> void:
	if not who.ok: return
	var all: Array = grips.HOLDS.get(id, grips.HOLDS.c172); var H = all[seat] if seat < all.size() else null; var B: Dictionary = H if H != null else grips.REST; var S := {"lean": B.get("lean", 0.1), "short": B.get("short", 0.0), "feet": {}, "hands": {}}
	if B.has("elbow"): S["elbow"] = B.elbow
	for f in ["L", "R"]:
		var t: Array = B.feet[f]; var p := _v(t)
		if H != null: p = (_part(t[4]) * p if t.size() > 4 and t[4] != null else p) - at
		S.feet[f] = [p.x, p.y + 0.022 * pedal, p.z - 0.012 * pedal, float(t[3]) - 0.30 * pedal]
		var on: bool = H != null and flies; var h: Dictionary = (H if on else grips.REST).hands[f]; var q := {"c": h.get("c", 1.05)}; var fd := _v(h.f); var n := _v(h.n)
		if on: var T := _part(h.on) if h.get("on") != null else Transform3D.IDENTITY; q["w"] = T * _v(h.w) - at; fd = T.basis * fd; n = T.basis * n; q["g"] = h.g
		else: fd = fd.normalized(); n = n.normalized(); q["w"] = _v(h.p) - fd * 0.092 - n * 0.022; q["g"] = LAP
		var m: Dictionary = mem2.get(f, {}); var key := "hold%d" % seat if on else "lap"      # a hand moves from one place to the next, it does not jump
		if m.is_empty(): m = {"key": key, "t": 9.0, "from": null, "last": null}; mem2[f] = m
		if m.key != key: m.key = key; m.t = 0.0; m.from = m.last
		m.t += dt; var w: Vector3 = q.w; var g: Array = q.g
		if m.from != null and m.t < 0.7:
			var x: float = m.t / 0.7; var k := x * x * (3 - 2 * x); w = (m.from[0] as Vector3).lerp(w, k) + Vector3(0, sin(PI * k) * 0.05, 0); fd = (m.from[1] as Vector3).lerp(fd, k); n = (m.from[2] as Vector3).lerp(n, k); var g2: Array = []
			for j in 20: g2.append(lerpf(m.from[3][j], g[j], minf(1, k * 1.4)))
			g = g2
		m.last = [w, fd, n, g]; S.hands[f] = {"w": _a(w), "f": _a(fd), "n": _a(n), "g": g, "c": q.c}
	who.pose({"mode": "sit", "speed": 0.0, "seat": S, "bend": [lean2.x, lean2.y, 0.0], "tuck": 0.2 * smoothstep(0.25, 1.0, -look.y), "look": [clampf(-look.x * 0.3, -0.25, 0.25), 0.0]}, dt); who.position = at - who.sit_eye

# ---------------------------------------------------------------- fingers on switches and levers
const LEVERS := {"thr": 0.0, "spoil": 0.0, "flaps": 0.0, "brake": 0.0, "trim": -1.0, "gear": 0.0}      # what a lever drives, and its lowest value
const PANES := {"c172": [["Open/Close Left Window", [-0.31, -0.13, 0.06], 0.2], ["Open/Close Right Window", [0.73, -0.13, 0.06], 0.2]]}
## the F-35's side panels are one printed piece: what its switches are and where they sit
const SPOTS := {"f35": [["Flood light", "flood", [-0.392, -0.459, -0.459], 0.03], ["Oxygen", "oxy", [-0.3975, -0.582, -0.4565], 0.016], ["Panel light", "panell", [-0.3324, -0.4665, -0.504], 0.022], ["Ice protection", "ice", [-0.321, -0.558, -0.474], 0.016], ["Power bus", "elec", [-0.3195, -0.604, -0.459], 0.016], ["Test", "test", [-0.3165, -0.3216, -0.552], 0.022],
	["Ejection seat", "eject", [0.333, -0.426, -0.490], 0.026], ["Weapons", "master", [0.409, -0.481, -0.484], 0.022], ["Flares", "flare", [0.409, -0.534, -0.4676], 0.02], ["Radio", "radio", [-0.289, -0.625, -0.386], 0.022], ["Ident", "ident", [-0.283, -0.625, -0.331], 0.02], ["Warnings cleared", "caution", [0.350, -0.603, -0.305], 0.02]]}
var comp = null      # the flight computer (src/cdu.gd), when this plane has one
var glass: Array = []; var levers := {}; var hudb := 1.0; var eyes := Transform3D.IDENTITY; var press: Array = []
func _fingers(Sys) -> void:
	for q in PANES.get(file, []): sw.append({"label": q[0], "c": q[1], "r": q[2], "k": "m", "prop": "", "now": 0.0, "to": 0.0, "mv": [], "pane": true})
	for q in SPOTS.get(file, []): sw.append({"label": q[0], "c": q[2], "r": q[3], "k": "t" if q[1] != "test" and q[1] != "flare" and q[1] != "ident" and q[1] != "caution" else "m", "prop": "", "now": 0.0, "to": 0.0, "mv": [], "job": [q[1], q[0]]})
	if comp != null:      # Airbus and 787: a tap on a line of the screen is the key beside it
		for s in H.screens:
			if s.page != "fms": continue
			for sd in [-1, 1]:
				for i in 6: var q: Vector3 = _v(s.c) + _v(s.r) * (sd * s.w * 0.36) + _v(s.u) * ((0.5 - (3 + i * 2) / 14.4) * s.h); sw.append({"label": "Btn side %s %d" % ["l" if sd < 0 else "r", i + 1], "c": [q.x, q.y, q.z], "r": 0.012, "k": "m", "prop": "", "now": 0.0, "to": 0.0, "mv": [], "pane": true})
	for w in sw: w["cdu"] = Cdu.key_of(str(w.label)) if comp != null else ""
	for w in sw: w["role"] = "" if w.cdu != "" or w.has("job") else Sys.role(w, file == "a388"); w["at"] = Vector3(w.c[0], w.c[1], w.c[2]); w["n"] = 0
	for q in glass:      # a finger on a screen: its next page
		if q.sc.hud or str(q.sc.page) in ["cdu", "fms", "ded", "tdi", "teb"] or str(q.sc.page).begins_with("num") or str(q.sc.page).begins_with("com"): continue
		for h in ([-0.5, 0.5] if str(q.sc.page).begins_with("wide") else [0.0]): sw.append({"label": "MFD", "c": [q.at.x + q.across.x * h, q.at.y + q.across.y * h, q.at.z + q.across.z * h], "r": q.r * (0.5 if h else 0.62), "k": "m", "prop": "", "now": 0.0, "to": 0.0, "mv": [], "pane": true, "cdu": "", "role": "", "at": q.at + q.across * h, "n": 0})
	for id2 in LEVERS:      # each lever's grip: the point that travels furthest from its hinge
		var best := 0.004
		for p in parts:
			var ri := -1
			for i in p.an.size():
				if p.an[i].ch == id2: ri = i; break
			if ri < 0: continue
			var r: Dictionary = p.an[ri]; var far := Vector3.ZERO; var fd := -1.0; var mid := Vector3.ZERO; var n := 0; var c := Vector3(r.c[0], r.c[1], r.c[2]); var ax := Vector3(r.a[0], r.a[1], r.a[2])
			for mi in (p.g as Node3D).get_children():
				if not mi is MeshInstance3D: continue
				var V: PackedVector3Array = (mi as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
				for j in range(0, V.size(), 3):
					mid += V[j]; n += 1; var d := (V[j] - c).cross(ax).length() if r.k == "r" else 0.0
					if d > fd: fd = d; far = V[j]
			if n == 0: continue
			var grip := far if r.k == "r" else mid / n; var v0 := {id2: LEVERS[id2]}; var v1 := {id2: 1.0}; var L := (place(p.an, v0) * grip).distance_to(place(p.an, v1) * grip)
			if L > best: best = L; levers[id2] = {"p": p, "grip": grip}
## where a point of the cockpit is on the glass, and how deep. vp: the size of the picture, fov: up and down
func _spot(p: Vector3, vp: Vector2, fov: float) -> Vector3:
	var q := eyes.affine_inverse() * p; var k := vp.y / (2 * tan(deg_to_rad(fov) / 2)); return Vector3(vp.x / 2 + q.x / maxf(-q.z, 1e-4) * k, vp.y / 2 - q.y / maxf(-q.z, 1e-4) * k, -q.z)
func _near(L: Dictionary, id2: String, at: Vector2, vp: Vector2, fov: float) -> Vector2:      # how far the finger is from the lever's path, and where on it (0..1)
	var b := Vector2(1e9, 0)
	for i in 25:
		var v := val.duplicate(); v[id2] = lerpf(LEVERS[id2], 1.0, i / 24.0); var s := _spot(place(L.p.an, v) * L.grip, vp, fov)
		if s.z > 0.03:
			var d := Vector2(s.x, s.y).distance_to(at)
			if d < b.x: b = Vector2(d, i / 24.0)
	return b
func lever_at(at: Vector2, vp: Vector2, fov: float) -> String:
	var best := ""; var bd := maxf(40.0, vp.y * 0.055)
	for id2 in levers:
		var L: Dictionary = levers[id2]; var s := _spot(place(L.p.an, val) * L.grip, vp, fov)
		if s.z > 0.03 and Vector2(s.x, s.y).distance_to(at) < bd: bd = Vector2(s.x, s.y).distance_to(at); best = id2
	return best
func along(id2: String, at: Vector2, vp: Vector2, fov: float) -> float: return _near(levers[id2], id2, at, vp, fov).y
func switch_at(at: Vector2, vp: Vector2, fov: float):
	var k := vp.y / (2 * tan(deg_to_rad(fov) / 2)); var d := (eyes.basis * Vector3((at.x - vp.x / 2) / k, -(at.y - vp.y / 2) / k, -1)).normalized(); var best = null; var bs := 1.35
	for w in sw:
		var p: Vector3 = w.at - eyes.origin; var t := p.dot(d)
		if t < 0.08: continue
		var sc: float = sqrt(maxf(0, p.length_squared() - t * t)) / (float(w.r) + t * 0.013) + t * 0.12 + (0.3 if w.has("pane") else 0.0)
		if sc < bs: bs = sc; best = w
	return best
## a tap flips, steps or presses; dragging (turn: steps) turns a knob. Gives back [new value, which way]
func flip(w: Dictionary, turn := 0) -> Array:
	var v: float = w.to; var dir := 1.0; var list: Array = w.v if w.get("v") is Array else [0, 1]
	match str(w.k):
		"t": v = 0.0 if v > 0.5 else 1.0
		"c": w.n = int(w.n) + 1; v = float(list[int(w.n) % list.size()])
		"a":
			var lo: float = w.lo; var hi: float = w.hi; var step: float = w.step; dir = float(turn) if turn != 0 else 1.0; v += maxf(step, (hi - lo) / 60) * turn if turn != 0 else (step if hi - lo <= 6 and step >= 0.5 else (hi - lo) / 5)
			if v > hi + 1e-6: v = hi if turn != 0 and not w.get("wrap", 0) else lo
			if v < lo - 1e-6: v = hi if w.get("wrap", 0) else lo
		_: press.append([w, 0.22]); w.to = 1.0; return [1.0, dir]
	w.to = v
	for q in sw:
		if not is_same(q, w) and w.role != "" and q.role == w.role and q.k == w.k and q.k != "m": q.to = v
	return [v, dir]
static func says(w: Dictionary) -> String:
	var t := str(w.label)
	if w.k == "t": return t + (": on" if w.to > 0.5 else ": off")
	if w.k == "a": return t + ": " + (str(roundi(w.to)) if w.hi - w.lo > 6 else "%d%%" % roundi((w.to - w.lo) / maxf(1e-3, w.hi - w.lo) * 100))
	return t
## put the switches where the systems are
func agree(sys, inp: Dictionary) -> void:
	for w in sw:
		if w.role == "" or w.k == "m": continue
		var v = sys.reads(w.role, inp)
		if v == null: continue
		if w.k == "t": w.to = 1.0 if v > 0.5 else 0.0
		elif w.role in ["mags", "mixture", "cutL", "cutR"]: w.to = float(v)
		elif w.role in ["dome", "panel"] and w.k == "a": w.to = lerpf(w.lo, w.hi, v)
func _exit_tree() -> void: Screens.quit()
func setup(plane: String) -> void:
	id = plane; file = INSIDE.get(plane, plane)
	if not has(plane): return
	H = JSON.parse_string(FileAccess.get_file_as_string("res://pits/%s.json" % file)); var S := (load("res://pits/%s.scn" % file) as PackedScene).instantiate(); var node := {"body": self}; var near: float = NEAR.get(file, 0.0)
	for p in H.parts:
		for r in p.get("an", []):
			if near > 0 and r.ch == "rud" and r.k == "t": r.o += near * signf(r.a[2])
		var g := Node3D.new(); g.name = p.name; add_child(g); node[p.name] = g; parts.append({"g": g, "an": p.get("an", []), "key": "", "name": p.name})
	if H.has("leaf"): leaf = Node3D.new(); leaf.position = _v(H.leaf); add_child(leaf); node["leaf"] = leaf
	movers = H.movers; sw = H.switches; tab = PackedFloat32Array(); tab.resize((movers.size() + 1) * 16)
	for r in movers.size() + 1:
		for d in 4: tab[r * 16 + d * 5] = 1.0
	for w in sw: w["now"] = float(w.get("i", 0)); w["to"] = w.now; w["mv"] = []
	for i in movers.size():
		(sw[movers[i].s].mv as Array).append(i)
	for w in sw: _throw(w)
	table = ImageTexture.create_from_image(_tab_image()); var M := {}
	for k in H.mats:
		for s2 in [false, true]: M[k + str(s2)] = _mat(k, H.mats[k], s2)
	for m in H.meshes:
		var mi := S.find_child(m.node, true, false) as MeshInstance3D; S.remove_child(mi); mi.owner = null; (node.get(m.part, self) as Node3D).add_child(mi); mi.material_override = M[m.mat + str(m.sw)]; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.custom_aabb = AABB(Vector3(-1e6, -1e6, -1e6), Vector3(2e6, 2e6, 2e6))
		if m.part == "leaf": mi.position = -leaf.position
	S.free()
	if file == "conc" or file == "a225":      # the droop-nose planes' door: a plain plate with a kick plate and two handles
		leaf = Node3D.new(); leaf.position = Vector3(0.177, 0, 3.30); add_child(leaf)
		for q in [[Vector3(0.626, 1.52, 0.035), Vector3(0.313, -0.42, 0), Color("9aa09a"), 0.7, 0.0], [Vector3(0.40, 0.50, 0.006), Vector3(0.313, -0.88, -0.019), Color("8a9092"), 0.35, 0.9], [Vector3(0.12, 0.018, 0.018), Vector3(0.53, -0.42, -0.045), Color("8a9092"), 0.35, 0.9], [Vector3(0.12, 0.018, 0.018), Vector3(0.53, -0.42, 0.045), Color("8a9092"), 0.35, 0.9]]:
			var b := BoxMesh.new(); b.size = q[0]; var mi := MeshInstance3D.new(); mi.mesh = b; mi.position = q[1]; var s := ShaderMaterial.new(); s.shader = load("res://shaders/pit.gdshader"); var c2: Color = (q[2] as Color).srgb_to_linear(); s.set_shader_parameter("u_col", Vector4(c2.r, c2.g, c2.b, 1)); s.set_shader_parameter("u_rough", q[3]); s.set_shader_parameter("u_metal", q[4]); mi.material_override = s; mats.append(s); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.custom_aabb = AABB(Vector3(-1e6, -1e6, -1e6), Vector3(2e6, 2e6, 2e6)); leaf.add_child(mi)
	_screens(); ok = true
const EVERY := {"hud": 0.032, "pfd": 0.055, "ded": 0.2, "nd": 0.19, "eng": 0.24, "map": 0.4, "wideL": 0.09, "wideR": 0.16, "tdi": 0.11, "teb": 0.5, "num0": 0.3, "num1": 0.3, "num2": 0.3, "num3": 0.3, "num4": 0.3, "cdu": 0.26, "com1": 2.0, "com2": 2.0}
## one picture for each kind of page; two screens that show the same page share it
func _screens() -> void:
	var made := {}
	var all: Array = H.screens.duplicate()
	if comp != null and file == "b77w":      # the two small screens between the seats
		for x in [0.386, 0.7555]: var n := Vector3(0, 0.8397, 0.543) * 0.0016; all.append({"page": "fms", "c": [x, -0.6165 + n.y, -0.7795 + n.z], "r": [1, 0, 0], "u": [0, 0.543, -0.8397], "w": 0.110, "h": 0.0795})
	for s in all:
		var pg: String = "cdu" if s.page == "fms" and comp != null else str(s.page); var hud := pg == "hud"
		if made.has(pg) and hud: continue
		if not made.has(pg):
			var wd := 1024 if pg.begins_with("wide") else (640 if hud else 512); var vp := SubViewport.new(); vp.size = Vector2i(wd, maxi(64, roundi(wd * s.h / s.w))); vp.disable_3d = true; vp.render_target_update_mode = SubViewport.UPDATE_DISABLED; vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS; add_child(vp)
			var c := Screens.Page.new(); c.page = pg; c.comp = comp; c.S = vp.size.x; c.H = vp.size.y; c.size = vp.size; c.q = {"w": float(s.w), "h": float(s.h), "dist": absf(s.c[2]), "x": float(s.c[0]), "y": float(s.c[1])}; vp.add_child(c)
			var mt := ShaderMaterial.new(); mt.shader = load("res://shaders/pit_hud.gdshader" if hud else "res://shaders/pit_screen.gdshader"); mt.set_shader_parameter("u_page", vp.get_texture())
			if hud: mt.render_priority = 9
			made[pg] = mt; screens.append({"page": pg, "vp": vp, "c": c, "mat": mt, "hud": hud, "last": -9.0, "every": EVERY.get(pg, 0.45)})
		for sc in screens: if sc.page == pg: glass.append({"sc": sc, "at": _v(s.c), "r": minf(s.w, s.h) * 0.5, "across": _v(s.r).normalized() * float(s.w) * 0.5})
		var r := Vector3(s.r[0], s.r[1], s.r[2]); var u := Vector3(s.u[0], s.u[1], s.u[2]); var mi := MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = Vector2(s.w, s.h); mi.mesh = qm; mi.material_override = made[pg]; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.transform = Transform3D(Basis(r, u, r.cross(u)), Vector3(s.c[0], s.c[1], s.c[2])); mi.custom_aabb = AABB(Vector3(-1e6, -1e6, -1e6), Vector3(2e6, 2e6, 2e6)); add_child(mi)
## the screens take turns, one in every picture; coming in from outside they are all old and all are drawn at once
func page(d: Dictionary, now: float) -> void:
	var late: Array = []
	for s in screens:
		var k: float = (now - s.last) / s.every
		if k >= 1: late.append([k, s])
	if late.is_empty(): return
	late.sort_custom(func(a, b) -> bool: return a[0] > b[0])
	var old := late.filter(func(q) -> bool: return now - q[1].last > maxf(2.5, q[1].every * 2))
	for q in (old if old.size() > 1 else [late[0]]): var s: Dictionary = q[1]; s.last = now; s.c.d = d; (s.c as Control).queue_redraw(); (s.vp as SubViewport).render_target_update_mode = SubViewport.UPDATE_ONCE
func _mat(k: String, m: Dictionary, is_sw: bool) -> ShaderMaterial:
	var s := ShaderMaterial.new(); s.shader = load("res://shaders/pit.gdshader" if not (m.tr and k != "decal") and k != "decal" else "res://shaders/pit_soft.gdshader"); var n: Array = NIGHT.get(file, NIGHT.b77w)
	if m.map >= 0: s.set_shader_parameter("u_map", load("res://pits/%s_%d.webp" % [file, m.map])); s.set_shader_parameter("has_map", true)
	if k == "decal": s.set_shader_parameter("letters", true); s.render_priority = 2
	s.set_shader_parameter("u_col", Vector4(m.color[0], m.color[1], m.color[2], m.op)); s.set_shader_parameter("u_rough", m.rough); s.set_shader_parameter("u_metal", m.metal); s.set_shader_parameter("glow", k == "glow" and m.map < 0)
	var scan := "conc" if H.get("kit", 0) and k == "matt" else "hide"      # crinkled paint takes its grain from another scan
	s.set_shader_parameter("t_hide", load("res://tex/s_%s_c.webp" % scan)); s.set_shader_parameter("t_hide_n", load("res://tex/s_%s_n.webp" % scan))
	if is_sw: s.set_shader_parameter("has_sw", true); s.set_shader_parameter("t_sw", table)
	s.set_shader_parameter("u_dome_at", Vector3(n[0][0], n[0][1], n[0][2])); s.set_shader_parameter("u_flood_a", Vector3(n[1][0], n[1][1], n[1][2])); s.set_shader_parameter("u_flood_b", Vector3(n[2][0], n[2][1], n[2][2])); mats.append(s)
	if k in ["sheet", "decal", "glow"]: inks.append(s)
	return s
func _tab_image() -> Image: return Image.create_from_data(4, movers.size() + 1, false, Image.FORMAT_RGBAF, tab.to_byte_array())
func _throw(w: Dictionary) -> void:
	for i in w.mv:
		var v := val.duplicate(); v["v"] = w.now; var t := place(movers[i].an, v); var o: int = (i + 1) * 16; var b := t.basis
		for q in [[0, b.x], [4, b.y], [8, b.z], [12, t.origin]]: tab[o + q[0]] = q[1].x; tab[o + q[0] + 1] = q[1].y; tab[o + q[0] + 2] = q[1].z
## how the eyes sit: turned and shifted, in the cockpit's own axes
func look(e: Transform3D) -> void: eyes = e; Air.put("g_pit", Projection(e.affine_inverse()))
## v: live figures by channel name
func sync(v: Dictionary, dt: float) -> void:
	val.merge(v, true); var air: float = val.get("winL", 0.0) + val.get("winR", 0.0) * 3 + val.get("doorL", 0.0) * 7 + val.get("doorR", 0.0) * 11; var moved := absf(air - float(val.get("_air", -1))) > 1e-4; val["_air"] = air
	for p in parts:
		var k := ""
		for r in p.an: k += str(roundi(float(val.get(r.ch, 0.0)) * (20 if r.ch in ["hdg", "roll", "pitch"] else 400))) + ","
		if k != p.key: p.key = k; (p.g as Node3D).transform = place(p.an, val)
	for q in press:
		q[1] -= dt
		if q[1] <= 0: q[0].to = 0.0
	press = press.filter(func(q) -> bool: return q[1] > 0)
	var ch := false; var e := 1 - exp(-dt * 22)
	for w in sw:
		if w.now == w.to and not (moved and w.mv.any(func(i) -> bool: return movers[i].an.any(func(r) -> bool: return r.ch.begins_with("win") or r.ch.begins_with("door")))): continue
		w.now = w.now + (w.to - w.now) * e if absf(w.to - w.now) > 1e-3 else w.to; _throw(w); ch = true
	if ch: table.update(_tab_image())
## the lamps inside. ex: how bright the picture is made (1 / light outside); S: {panel, dome, flood} 0..1; power: is there current
func light(ex: float, S: Dictionary, power: bool, dt: float) -> void:
	lit += ((1.0 if power else 0.0) - lit) * minf(1.0, dt * 7); var n: Array = NIGHT.get(file, NIGHT.b77w); var day := minf(1.0, 1.2 / ex); var D: float = S.get("dome", 0.0) * lit; var F: float = S.get("flood", 0.35) * lit; var e := lit * (0.05 * day + (0.12 + 1.15 * float(S.get("panel", 0.6))) * (1 - day))
	var fill: float = 0.9 * float(FILL.get(id, 1.1)) * minf(1.0, 1.6 / ex + 0.04) + D * 0.30 + (1 - day) * 0.004; var fc := Color.hex((int(n[4]) << 8) | 255).srgb_to_linear(); var fk: float = n[3] * (F * 0.62 * (1 - day * 0.92) + D * 0.1)
	for s in mats: s.set_shader_parameter("u_fill", fill); s.set_shader_parameter("u_dome", Vector3(1, 0.815, 0.604) * D * 4.6); s.set_shader_parameter("u_flood", Vector3(fc.r, fc.g, fc.b) * fk)
	for s in screens: (s.mat as ShaderMaterial).set_shader_parameter("u_k", (3.2 * hudb if s.hud else 0.62) * lit)
	for s in inks: s.set_shader_parameter("u_ink", Vector3(n[5][0], n[5][1], n[5][2]) * e)

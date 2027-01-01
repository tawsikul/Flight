extends Node3D
const WebMat := preload("res://src/webmat.gd")
const Phys = preload("res://src/phys.gd")
## The drawn aircraft: every moving part is its own node, and pose() puts them where the flight model says.
## Ported from models.js of the browser game (makePlane / pose).

const DEG := PI / 180.0
## how the wheels and their doors fold away: [how far down, angle]
const FOLD := {
	"f35": {"gearN": [[0, 100], [0.3, 100], [1, 0]], "gearL": [[0, 88], [0.1, 88], [0.9, 0], [1, 0]], "doorN": [[0, 0], [0.3, 75], [1, 75]], "doorA": [[0, 0], [0.1, 80], [0.9, 80], [1, 0]], "doorB": [[0, 0], [0.1, 0], [0.7, 90], [1, 90]], "twist": 88},
	"f16": {"gearN": [[0, -112], [1, 0]], "gearL": [[0, 95], [1, 0]], "steerFold": 90},
	"f22": {"gearN": [[0, 100], [0.2, 100], [1, 0]], "gearL": [[0, -86], [1, 0]], "gearR": [[0, 86], [1, 0]]},
	"conc": {"gearN": [[0, 97], [0.17, 97], [0.83, 0], [1, 0]], "gearL": [[0, 87], [0.17, 87], [0.83, 0], [1, 0]], "gearR": [[0, -87], [0.17, -87], [0.83, 0], [1, 0]], "gearT": [[0, -50], [0.17, -50], [0.83, 0], [1, 0]], "ramN": [[0, -28], [0.17, -28], [0.83, 0], [1, 0]]},
	"su35": {"gearN": [[0, 95], [0.15, 95], [1, 0]], "gearL": [[0, 92], [0.15, 92], [1, 0]], "twist": 88},
	"mig29": {"gearN": [[0, -80], [0.15, -80], [1, 0]], "gearL": [[0, 115], [0.15, 115], [1, 0]], "gearR": [[0, -115], [0.15, -115], [1, 0]]},
	"sr71": {"gearN": [[0, 90], [0.2, 90], [0.75, 70], [1, 0]], "gearL": [[0, 90], [0.2, 90], [0.8, 0], [1, 0]], "gearR": [[0, -90], [0.2, -90], [0.8, 0], [1, 0]]},
	"b2": {"gearN": [[0, -98], [0.12, -98], [0.9, 0], [1, 0]], "gearL": [[0, 84], [0.12, 84], [0.9, 0], [1, 0]], "gearR": [[0, -84], [0.12, -84], [0.9, 0], [1, 0]]},
	"a225": {"gearN": [[0, 105], [0.12, 105], [0.9, 0], [1, 0]], "gearL": [[0, -110], [0.12, -110], [0.9, 0], [1, 0]], "gearR": [[0, 110], [0.12, 110], [0.9, 0], [1, 0]]},
	"airliner": {"gearN": [[0, 105], [0.12, 105], [0.9, 0], [1, 0]], "gearL": [[0, 82], [0.12, 82], [0.9, 0], [1, 0]], "gearR": [[0, -82], [0.12, -82], [0.9, 0], [1, 0]], "bg": [[0, -92], [0.12, -92], [0.9, 0], [1, 0]]},
}
const WR := {"c172": [0.179, 0.179], "f35": [0.254, 0.375], "f16": [0.23, 0.303], "f22": [0.289, 0.417], "sr71": [0.335, 0.398], "conc": [0.41, 0.61], "mig29": [0.317, 0.439], "su35": [0.321, 0.528]}      # tyre sizes, nose and main
const FLAP := {"a225": 30, "c172": 30, "f35": 24, "f16": 20, "f22": 28, "mig29": 25, "su35": 26, "a388": 32, "a359": 34, "b77w": 30}
const SLAT := {"mig29": 20, "f35": 16, "f16": 20, "a388": 16, "a359": 18, "b77w": 18}

var P: Dictionary
var sheet: Dictionary
var nodes := {}            # part name -> Node3D
var home := {}             # part name -> Vector3
var axis := {}             # part name -> Vector3
var movers: Array = []; var doors: Array = []; var spins: Array = []; var fans: Array = []
var wheel_sets: Array = [] # [MultiMeshInstance3D, mn, W]
var stand := [0.0, 0.0, 0.0]
var roll := {}
var nose := 0.0; var n1 := 0.21; var prop_a := 0.0; var shut_d := 1.0; var gear_k := 1.0
var ajar := {}
var body: Node3D; var bay := 0.0      # the B-2's bomb doors, 0 shut .. 1 open
var eye := Vector3.ZERO
var lamp_mm: MultiMesh; var lamp_mat: ShaderMaterial; var lamp_at := {}      # where the lamps sit: tip, tail, fin, low
static var lamp_cache := {}
static var mat_cache := {}

static func steps(x: float, t: Array) -> float:
	for i in range(1, t.size()):
		if x <= t[i][0]:
			var a: float = t[i - 1][0]; var u: float = t[i - 1][1]; var b: float = t[i][0]; var v: float = t[i][1]
			return u + (v - u) * (x - a) / (b - a if b - a != 0 else 1.0)
	return t[t.size() - 1][1]

static func make_material(id: String, m: Dictionary) -> Material:
	var key := id + "|" + JSON.stringify(m)
	if mat_cache.has(key): return mat_cache[key]
	var s := StandardMaterial3D.new()
	s.cull_mode = BaseMaterial3D.CULL_DISABLED
	if m.get("glass", 0):
		var dk := id == "conc"; var g2: bool = int(m.glass) == 2
		var col := Color("0c1216") if dk else (Color("6b4a1c") if g2 else Color("9fb4b8"))
		col.a = 0.86 if dk else (0.34 if g2 else 0.13)
		s.albedo_color = col; s.roughness = 0.04; s.metallic = 0.55 if g2 else 0.0; s.metallic_specular = 0.9
		s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; s.render_priority = 5
		mat_cache[key] = s; return s
	var who: String = m.get("map", "")
	if who != "": s.albedo_texture = load("res://planes/tex/" + who)
	if m.has("nrm"): s.normal_enabled = true; s.normal_texture = load("res://planes/tex/" + m.nrm)
	s.roughness = m.get("rough", 0.6); s.metallic = m.get("metal", 0.0)
	s.vertex_color_use_as_albedo = true      # the shade stored in every corner: darker in creases and under the wing
	if m.has("color"): s.albedo_color = Color(m.color[0], m.color[1], m.color[2])
	if m.has("emit"): s.emission_enabled = true; s.emission = Color(m.emit[0], m.emit[1], m.emit[2]).clamp(); s.emission_energy_multiplier = maxf(1.0, maxf(m.emit[0], maxf(m.emit[1], m.emit[2])))
	if m.get("cut", 0): s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; s.alpha_scissor_threshold = m.cut
	# factory-fresh paint: airliners and the Cessna are polished, fighters have an even satin coat
	var re := RegEx.new()
	re.compile("^(a388|a359|b77w|c172|conc|a225|b789)-(hull|tail|extra|fus|eng)")
	if re.search(who): s.roughness = 0.17
	else:
		re.compile("^(a388|a359|b77w|c172|conc|a225)-wing")
		if re.search(who): s.roughness = 0.27
		else:
			re.compile("^f(16|22|35)-(?!noz|eng|vectorin|bays|gearbay|pilot|seat)")
			if re.search(who): s.roughness = lerpf(s.roughness, 0.36, 0.8)
	mat_cache[key] = s; return s

func setup(plane: Dictionary) -> void:
	P = plane; var id: String = P.id
	sheet = JSON.parse_string(FileAccess.get_file_as_string("res://planes/%s.json" % id))
	body = (load("res://planes/%s.glb" % id) as PackedScene).instantiate(); add_child(body)
	eye = Vector3(P.eye[0], P.eye[1], P.eye[2])
	var at := {"body": Vector3.ZERO}; var kin := {}
	for p in sheet.parts:
		var n: Node3D = body.find_child(p.name, true, false)
		if n == null: continue
		nodes[p.name] = n; home[p.name] = n.position; at[p.name] = Vector3(p.p[0], p.p[1], p.p[2]); kin[p.name] = p.get("parent", "")
		var a = p.get("a", [1, 0, 0]); axis[p.name] = Vector3(a[0], a[1], a[2]).normalized()
		if p.has("mv"): movers.append([p.name] + p.mv)
		if p.has("open"): doors.append([p.name, p.open, p.get("shut", 0), p.get("kind", "")])
		if p.has("spin"): spins.append([p.name, p.spin])
		if p.has("fan") or p.has("turb"): fans.append([p.name, p.get("fan", p.get("turb", 0)), p.has("fan")])
	var mats := {}
	for k in sheet.mats: mats[k] = make_material(id, sheet.mats[k])
	var wheel_mesh := {}
	for m in sheet.meshes:
		var mi := body.find_child(m.node, true, false) as MeshInstance3D
		if mi == null: continue
		if str(m.part).begins_with("whl"):
			mi.visible = false
			if not wheel_mesh.has(m.part): wheel_mesh[m.part] = []
			wheel_mesh[m.part].append([mi.mesh, mats[m.mat], Vector3(m.mn[0], m.mn[1], m.mn[2])])
			continue
		if m.mat == "pilot": mi.visible = false; continue
		mi.set_surface_override_material(0, WebMat.of(mats[m.mat]))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if m.glass else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	# all wheels of one size are one shape, drawn once for every place it is needed
	for W in sheet.wheels:
		for q in wheel_mesh.get(W.part, []):
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = q[0]; mm.instance_count = W.at.size()
			var o := MultiMeshInstance3D.new(); o.multimesh = mm; o.material_override = q[1]; o.custom_aabb = AABB(Vector3(-60, -20, -60), Vector3(120, 40, 120)); body.add_child(o)
			wheel_sets.append([o, q[2], W])
	# stand each leg exactly on its tyre: how far the drawn wheel is from the point the ground pushes on
	var groups := [["gearN", "lowN"], ["gearL"], ["gearR"]]
	for i in 3:
		var y := 1e9
		for m in sheet.meshes:
			if groups[i].has(_root(kin, m.part)): y = minf(y, m.mn[1])
		for W in sheet.wheels:
			for a in W.at:
				if groups[i].has(_root(kin, a[0])) and at.has(a[0]): y = minf(y, at[a[0]].y + a[2] - W.R)
		var d: float = P.wheels[i].r[1] + P.wheels[i].rest - y if i < P.wheels.size() else 0.0
		stand[i] = d if absf(d) < 0.25 else 0.0

static func _root(kin: Dictionary, k: String) -> String:
	while kin.get(k, "") != "": k = kin[k]
	return k

## Where the lamps sit, found on the model itself as the browser game does: the wing tip (the rearmost corner at the very end of the wing),
## the end of the tail, the top of the fin and the lowest spot under the middle.
func _find_lamps() -> void:
	var id: String = P.id
	if lamp_cache.has(id): lamp_at = lamp_cache[id]; return
	var inv := global_transform.affine_inverse(); var top := 0.0; var all: Array = []; var more: Array = []
	for m in sheet.meshes:
		var part := str(m.part); var mi := body.find_child(m.node, true, false) as MeshInstance3D
		if mi == null or m.get("glass", 0) or mi.mesh == null: continue
		if part == "body": all.append(mi)
		elif part.begins_with("rud") or part.begins_with("elev"): more.append(mi)
	var pts: Array = []
	for mi in all + more:
		var xf: Transform3D = inv * (mi as MeshInstance3D).global_transform
		for si in (mi as MeshInstance3D).mesh.get_surface_count(): pts.append([xf, (mi as MeshInstance3D).mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX] as PackedVector3Array, all.has(mi)])
	for q in pts:
		if q[2]:
			for v in (q[1] as PackedVector3Array): top = maxf(top, ((q[0] as Transform3D) * v).x)
	var T := Vector3(0, 0, -99); var tail := Vector3(0, 0, -99); var fin := Vector3(0, -99, 0); var low := Vector3(0, 99, 0); var span: float = P.span; var length: float = P.length
	for q in pts:
		var xf: Transform3D = q[0]
		for v in (q[1] as PackedVector3Array):
			var w := xf * v
			if q[2] and w.x > top * 0.985 and w.z > T.z: T = w
			if absf(w.x) < span * 0.06 and w.z > tail.z: tail = w
			if w.y > fin.y: fin = w
			if absf(w.x) < 0.4 and absf(w.z) < length * 0.1 and w.y < low.y: low = w
	lamp_at = {"tip": T, "tail": tail, "fin": fin, "low": low}; lamp_cache[id] = lamp_at

func _build_lamps() -> void:
	_find_lamps(); lamp_mm = MultiMesh.new(); lamp_mm.transform_format = MultiMesh.TRANSFORM_3D; lamp_mm.use_custom_data = true; var q := QuadMesh.new(); q.size = Vector2(1, 1); lamp_mm.mesh = q; lamp_mm.instance_count = 7
	var T: Vector3 = lamp_at.tip; var w := Vector3(5.65, 0.8, -0.1) if P.id == "c172" else Vector3(T.x, T.y, T.z - 0.4); var v := Vector3(5.65, 0.8, 0.02) if P.id == "c172" else T; var F: Vector3 = lamp_at.fin
	var at := [Vector3(-w.x, w.y, w.z), w, lamp_at.tail, Vector3(F.x, F.y + 0.05, F.z), lamp_at.low, Vector3(-v.x, v.y, v.z), v]
	for i in 7: lamp_mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, at[i])); lamp_mm.set_instance_custom_data(i, Color(0, 0, 0, 0.05))
	var mi := MultiMeshInstance3D.new(); mi.multimesh = lamp_mm; lamp_mat = ShaderMaterial.new(); lamp_mat.shader = load("res://shaders/planelamp.gdshader"); mi.material_override = lamp_mat; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-60, -20, -60), Vector3(120, 40, 120)); add_child(mi)

## tt: the clock in seconds. night 0..1. L: which lamps are switched on {nav, beacon, strobe}; on: has the plane power
func lights(tt: float, night: float, L: Dictionary, on := true) -> void:
	if lamp_mm == null:
		if body == null or not is_inside_tree(): return
		_build_lamps()
	var id: String = P.id; var small := 0.8 if id == "c172" else (0.9 if P.kind == "fighter" else (0.8 if id == "sr71" else (1.3 if id == "conc" else 2.0)))
	var ph := fmod(tt * 0.9, 1.0); var flash := 1.0 if (ph < 0.05 or (ph > 0.12 and ph < 0.16)) else 0.0; var turn := pow(maxf(0.0, cos(tt * 5.2)), 10.0); var e := (0.5 + night) * (1.0 if on else 0.0)
	var set := [[Color(1, 0.06, 0.03), 3.0 * L.nav, 0.7], [Color(0.05, 1, 0.35), 2.4 * L.nav, 0.7], [Color(1, 0.95, 0.9), 2.0 * L.nav, 0.6], [Color(1, 0.05, 0.03), 9.0 * turn * L.beacon, 1.0], [Color(1, 0.05, 0.03), 9.0 * turn * L.beacon, 1.0], [Color(1, 1, 1), 26.0 * flash * L.strobe, 1.1], [Color(1, 1, 1), 26.0 * flash * L.strobe, 1.1]]
	for i in 7:
		var c: Color = set[i][0]; var a: float = set[i][1] * e; lamp_mm.set_instance_custom_data(i, Color(c.r * a, c.g * a, c.b * a, set[i][2] * 0.055 * small))
	lamp_mat.set_shader_parameter("night", night)

## seen from inside: the outer shape stays (nose, wings, propeller, its shadow in the cockpit); only its window glass goes
func _exit_tree() -> void: from_inside(false); from_cabin(false)
var inside := false; var was_cast := {}
## from the cabin the hull is not in the way: only its outer side is drawn
var cabin := false
func from_cabin(on: bool) -> void:
	if on == cabin: return
	cabin = on
	for k in sheet.mats:
		var mt := make_material(P.id, sheet.mats[k])
		if mt is StandardMaterial3D and not sheet.mats[k].get("glass", 0): mt.cull_mode = BaseMaterial3D.CULL_BACK if on else BaseMaterial3D.CULL_DISABLED
func from_inside(on: bool) -> void:
	if on == inside: return
	inside = on
	for mi: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		if on:
			was_cast[mi] = [mi.cast_shadow, mi.visible]
			if mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON and mi is MeshInstance3D: mi.visible = false
		elif was_cast.has(mi): mi.cast_shadow = was_cast[mi][0]; mi.visible = was_cast[mi][1]
		if on and P.id == "b2" and str(mi.name).begins_with("body__"): mi.visible = false      # its windows are painted on the shell: the cockpit has its own frames
	if not on: was_cast.clear()
	# the big planes' own window frames and walls are left out near the eyes: the cockpit has its own
	if P.id in ["a388", "a359", "b77w", "b789", "conc", "a225"]:
		for k in sheet.mats:
			var mt := make_material(P.id, sheet.mats[k])
			if mt is StandardMaterial3D: mt.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER if on else BaseMaterial3D.DISTANCE_FADE_DISABLED; mt.distance_fade_min_distance = 3.6; mt.distance_fade_max_distance = 3.7
func turn(part: String, deg: float) -> void:
	var n: Node3D = nodes.get(part)
	if n: n.quaternion = Quaternion(axis[part], deg * DEG)

func lift(part: String, y: float) -> void:
	var n: Node3D = nodes.get(part)
	if n: n.position.y = home[part].y + y

func _slide(part: String, dz: float, dy: float) -> void:
	var n: Node3D = nodes.get(part)
	if n: n.position.z = home[part].z + dz; n.position.y = home[part].y + dy

func _show(part: String, on: bool) -> void:
	var n: Node3D = nodes.get(part)
	if n: n.visible = on

## c: what the plane is doing. comp = how far each leg is pressed in beyond its resting place (metres)
func pose(c: Dictionary, dt: float) -> void:
	var id: String = P.id
	var ail: float = c.get("ail", 0.0) * 20; var el: float = -c.get("el", 0.0) * 22; var rud: float = c.get("rud", 0.0) * 22; var cf: float = c.get("flap", 0.0); var fl: float = cf * FLAP.get(id, 30); var sp: float = c.get("spoil", 0.0)
	var comp := [0.0, 0.0, 0.0]
	var cc = c.get("comp", [0.0, 0.0, 0.0]); var cs = c.get("sq", [0.0, 0.0, 0.0])
	for i in 3: comp[i] = cc[i] + stand[i] - cs[i]
	var g := clampf(c.gear, 0, 1); gear_k = 1.0 if P.fixedGear else g
	var down: bool = c.get("down", false); var speed: float = c.get("speed", 0.0); var run: float = c.get("run", 1.0)
	if id == "c172":
		turn("ailL", ail); turn("ailR", -ail); turn("flap", fl); _slide("flap", cf * 0.08, -cf * 0.06); turn("elev", el); turn("rud", rud)
	elif id == "b2":      # no tail: edges at the back do everything. Both halves of an outer edge open like a book to brake that side, and that turns the nose
		var A: float = c.get("ail", 0.0) * 22; var E: float = -c.get("el", 0.0) * 20; var R: float = c.get("rud", 0.0); var base: float = cf * 24 + sp * (62 if down else 38); var l := clampf(base + maxf(0, -R) * 34, 0, 66); var r := clampf(base + maxf(0, R) * 34, 0, 66)
		turn("elAL", E * 0.8 + A * 0.25); turn("elAR", E * 0.8 - A * 0.25); turn("elBL", E + A * 0.7); turn("elBR", E - A * 0.7); turn("elCL", E * 0.7 + A); turn("elCR", E * 0.7 - A); turn("tail", E * 0.4 - clampf(c.get("alpha", 0.0) * 57 - 4, 0, 10) * 0.6)
		turn("rudLu", -l * 0.72); turn("rudLd", l * 0.72); turn("rudRu", -r * 0.72); turn("rudRd", r * 0.72)
		bay += ((1.0 if c.get("bay", false) else 0.0) - bay) * (1 - exp(-dt * 2.2))
		for k in ["bayL1", "bayL2", "bayR1", "bayR2"]: turn(k, -84 * bay)
		for k in ["roomL", "roomR"]: _show(k, bay > 0.01)
	elif P.delta:      # no tailplane: the edges at the back of the wing are elevator and aileron in one
		for kq in [["L", 1.0], ["R", -1.0]]:
			turn("elO" + kq[0], el + ail * kq[1]); turn("elM" + kq[0], el + ail * kq[1]); turn("elI" + kq[0], el * 0.9 + ail * 0.5 * kq[1])
		turn("rudL", rud); turn("rudR", rud); turn("rud", rud)
		if nodes.has("nose"):
			turn("nose", -12.5 * c.get("nose", 0.0)); var u: float = c.get("visor", 0.0)
			if nodes.has("visor"): turn("visor", 17 * u); _slide("visor", -0.12 * u, -0.10 * u)
		if nodes.has("bT1"):
			var b: float = 21 * clampf(1 - speed / 260, 0, 1) * (1 - c.get("rev", 0.0)) + 73 * c.get("rev", 0.0)
			for i in range(1, 5): turn("bT%d" % i, -b * 0.42); turn("bB%d" % i, b * 0.42)
	else:
		var ft: bool = P.kind == "fighter"; var br := sp * 25 if ft else 0.0; var own := nodes.has("ailL"); var mix := ail * 0.8 if (ft and not own) else 0.0
		turn("flapL", fl + mix - br); turn("flapR", fl - mix - br); turn("ailL", ail + (0.0 if ft else fl * 0.25)); turn("ailR", -ail + (0.0 if ft else fl * 0.25))
		var sl: float = -cf * SLAT.get(id, 0) - (clampf(c.get("alpha", 0.0) * 57 - 4, 0, 18) * 0.8 if ft else 0.0); turn("slatL", sl); turn("slatR", sl)
		var em := ail * 0.35 if ft else 0.0; turn("elevL", el * 0.9 + em); turn("elevR", el * 0.9 - em)
		if nodes.has("brkU"): turn("brkU", -56 * sp); turn("brkB", 60 * sp)
		if nodes.has("scrL"):      # the MiG shuts the doors in front of its engines while its weight is on the wheels
			shut_d += ((1.0 if (down and run > 0.02) else 0.0) - shut_d) * (1 - exp(-dt * 3.2))
			for q in ["L", "R"]:
				turn("scr" + q, -47 * (1 - shut_d))
				for i in range(1, 6): turn("lv%s%d" % [q, i], (60.0 if q == "L" else -60.0) * shut_d)
		turn("rudL", rud - br); turn("rudR", rud + br); turn("rud", rud); turn("elev", el)
		if nodes.has("flOL"):                                        # the 777: outer flap, the small one between them, fairings, spoilers
			for q in ["L", "R"]:
				turn("flO" + q, fl * 0.85); turn("flpr" + q, fl * 0.5); turn("faO" + q, fl * 0.42); turn("faI" + q, fl * 0.42); turn("spl" + q, -sp * 52 - maxf(0, (-ail if q == "L" else ail) - 6) * 0.9)
				_slide("flO" + q, cf * 0.62, -cf * 0.17); _slide("flpr" + q, cf * 0.42, -cf * 0.10)
		if not ft:
			for k in ["flapL", "flapR", "slatL", "slatR"]:
				var s := 1.0 if k[0] == "f" else -0.55
				_slide(k, cf * 0.95 * s, -cf * (0.30 if s > 0 else 0.18))
	# parts that carry their own rule: what drives them, how many degrees, how far they slide [right, up, back]
	if movers.size():
		var sg := sp * (1.0 if down else 0.6)
		var V := {"dropL": cf + ail * 0.013, "dropR": cf - ail * 0.013, "flap": cf, "rud": c.get("rud", 0.0), "spoil": sg, "spoilL": minf(1, sg + maxf(0, -ail - 6) * 0.017), "spoilR": minf(1, sg + maxf(0, ail - 6) * 0.017)}
		for mv in movers:
			var nm: String = mv[0]; var k: String = mv[1]; var deg: float = mv[2]; var v: float = V.get(k, 0.0)
			turn(nm, -nose * deg if k == "steer" else v * deg)
			var dx: float = mv[3] if mv.size() > 3 and mv[3] != null else 0.0; var dy: float = mv[4] if mv.size() > 4 and mv[4] != null else 0.0; var dz: float = mv[5] if mv.size() > 5 and mv[5] != null else 0.0
			if dx or dy or dz: nodes[nm].position = home[nm] + Vector3(dx, dy, dz) * v
	# the nose of the An-225 swings up, and then its ramp unfolds to the ground
	if nodes.has("bow"):
		var b2: float = c.get("bow", 0.0)
		turn("bow", 90 * Phys.smooth(0, 0.5, b2)); turn("ramA", 88 - 110 * Phys.smooth(0.5, 0.95, b2)); turn("ramB", -172 * (1 - Phys.smooth(0.62, 1, b2))); _show("hold", b2 > 0.002); _show("ramA", b2 > 0.002)
	var F = FOLD.get(id, null if P.fixedGear else FOLD.airliner)
	if F != null:
		turn("gearN", steps(g, F.gearN)); turn("gearL", steps(g, F.gearL)); turn("gearR", steps(g, F.get("gearR", F.gearL)))
		if F.has("gearT"): turn("gearT", steps(g, F.gearT)); turn("ramN", steps(g, F.ramN)); _show("gearT", g > 0.03)
		if F.has("doorN"):
			var dn := steps(g, F.doorN); var da := steps(g, F.doorA); var db := steps(g, F.doorB)
			turn("doorNL", -dn); turn("doorNR", dn); turn("doorL1", -da); turn("doorR1", da); turn("doorL2", -db); turn("doorR2", db)
		# doors marked O stay open with the wheels down; doors marked T open only to let the wheels past
		var op := Phys.smooth(0, 0.12, g); var tr := op * (1 - Phys.smooth(0.9, 1, g))
		for d in doors: turn(d[0], d[2] + (d[1] - d[2]) * (op if d[3] == "O" else tr))
		if nodes.has("ldL"): turn("ldL", steps(g, F.gearL)); turn("ldR", steps(g, F.get("gearR", F.gearL)))
		if nodes.has("bgL") and F.has("bg"):
			for k in ["bgL", "bgR", "lbL", "lbR"]: turn(k, steps(g, F.bg))
		var tw: float = steps(g, F.gearL) / 88.0 * F.twist if F.has("twist") else 0.0; turn("lowL", tw); turn("lowR", -tw)
		for k in ["gearN", "gearL", "gearR", "bgL", "bgR"]: _show(k, g > (0.09 if nodes.has("ldL") else 0.03))
		_show("cover", g < 0.08)
	# c.steer: degrees to the right, the very angle the tyre rolls at
	var st: float = c.get("steer", 0.0)
	nose += (st - nose) * (1 - exp(-dt * 25))
	if absf(nose) < 0.02 and st == 0: nose = 0
	turn("lowN", -nose + ((1 - g) * F.steerFold if (F != null and F.has("steerFold")) else 0.0)); lift("lowN" if nodes.has("lowN") else "gearN", comp[0])
	if nodes.has("lowM"): turn("lowM", -nose); lift("lowM", comp[0])
	if id == "c172": turn("gearL", -comp[1] / 0.66 * 57); turn("gearR", comp[2] / 0.66 * 57)
	else:
		lift("lowL" if nodes.has("lowL") else "gearL", comp[1]); lift("lowR" if nodes.has("lowR") else "gearR", comp[2])
		if nodes.has("bgL") and not nodes.has("bwL"): lift("bgL", comp[1]); lift("bgR", comp[2])
	var wi := 0
	for k in ["wheelN", "wheelL", "wheelR"]:
		if nodes.has(k): _spin_to(k, WR[id][1 if wi else 0] if WR.has(id) else 0.35, wi, c, g, dt)
		wi += 1
	for sq in spins:
		var nm2: String = sq[0]
		_spin_to(nm2, sq[1], 0 if nm2.contains("N") else (1 if _has_l_digit(nm2) else 2), c, g, dt)
	if nodes.has("bwL"): lift("bwL", comp[1]); lift("bwR", comp[2])
	# engines: the fan follows the power, windmills when it is off, and needs time to run up and down
	if fans.size():
		var want: float = minf(0.10, speed / 900) if c.get("off", false) else (0.21 + 0.79 * c.thr) * run
		n1 += (want - n1) * (1 - exp(-dt * (0.9 if want > n1 else 0.45)))
		for f in fans:
			var front: bool = f[2]; var rps := n1 * (43.0 if front else 95.0); var slow := 5.2 if front else 3.1; var seen := minf(rps, slow + (rps - slow) * 0.03)
			var n: Node3D = nodes[f[0]]; n.rotation.z = fmod(n.rotation.z + seen * TAU * dt * (0.62 if front else 1.0), TAU)
	if nodes.has("prop"):
		var rps2: float = (10 + c.thr * 35) * run; prop_a += rps2 * TAU * dt; nodes.prop.rotation.z = -fmod(prop_a, TAU)
	for kv in [["doorL", -70.0], ["doorR", 70.0], ["winL", -38.0], ["winR", 38.0]]:
		if nodes.has(kv[0]) and doors.is_empty():
			var w: float = c.get("open", {}).get(kv[0], 0.0); ajar[kv[0]] = ajar.get(kv[0], 0.0) + (w - ajar.get(kv[0], 0.0)) * (1 - exp(-dt * 4)); turn(kv[0], kv[1] * ajar[kv[0]])
	_wheels()

static func _has_l_digit(k: String) -> bool:
	for i in k.length() - 1:
		if k[i] == "L" and k[i + 1].is_valid_int(): return true
	return false

func _spin_to(part: String, R: float, i: int, c: Dictionary, g: float, dt: float) -> void:
	var w: Array = roll.get(part, [0.0, 0.0])
	var on: bool = c.touch[i] > 0 if c.has("touch") else c.get("down", false)
	if on: w[0] += (c.get("speed", 0.0) / R - w[0]) * (1 - exp(-dt * 14))
	else: w[0] *= exp(-dt * (5.0 if (g < 0.97 and not P.fixedGear) else 0.10))
	w[1] = fmod(w[1] - w[0] * dt, TAU); roll[part] = w; turn(part, w[1] * 57.29578)

func _wheels() -> void:
	if wheel_sets.is_empty(): return
	var inv := body.global_transform.affine_inverse()
	for ws in wheel_sets:
		var o: MultiMeshInstance3D = ws[0]; var mn: Vector3 = ws[1]; var W: Dictionary = ws[2]; var any := false
		for i in W.at.size():
			var a: Array = W.at[i]; var n: Node3D = nodes.get(a[0])
			if n == null or not n.is_visible_in_tree(): o.multimesh.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO)); continue      # wheels that are folded away are not drawn at all
			any = true
			var own := Transform3D(Basis(Vector3.UP, 0.0 if a[4] > 0 else PI), Vector3(a[1], a[2], a[3]))
			o.multimesh.set_instance_transform(i, inv * n.global_transform * own * Transform3D(Basis(), mn))
		o.visible = any

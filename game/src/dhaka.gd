extends RefCounted
## Dhaka, Hazrat Shahjalal International Airport, Terminal 3 (dhaka.js): built after photos of the real one, which opened on 16 December 2026. The plan is the real outline on the
## map, the columns stand on its real grid of 28 metres, the ceiling is its pattern of stars. Shops are made up. The pieces are packed by tools/bake_dac.gd.
## u: along the building, v: how far in from the glass on the apron side, y: from the floor of the lounges, 4.45 m above the ground. Departures are 6.2 m higher.
const WebMat := preload("res://src/webmat.gd"); const Terminal := preload("res://src/terminal.gd"); const Airport := preload("res://src/airport.gd")
const LEN := 731.0; const DEPTH := 235.0; const APRON := 455.0; const PU := 28.11; const L3 := 6.2; const STAND := 66.0
const OX := 0.751105 + 1350.01 / 36654791.8093095; const OY := 0.431769831914721 + 40.966 / 36654791.8093095; const UX := 0.5871393; const UZ := 0.8094859
static var J: Dictionary = {}; static var mats: Dictionary = {}
static func data() -> Dictionary:
	if J.is_empty(): J = JSON.parse_string(FileAccess.get_file_as_string("res://data/dhaka.json"))
	return J
static func at(T: Dictionary, a: float, b: float) -> Vector2: return Vector2(T.x + T.ux * a - T.nx * b, T.z + T.uz * a - T.nz * b)
## where it stands on the airport (X0, Y0, k: the airport's place on the world map and metres per world), the lanes of its apron and its gates
static func site(X0: float, Y0: float, k: float) -> Dictionary:
	var T := {"x": (OX - X0) * k, "z": (OY - Y0) * k, "ux": UX, "uz": UZ, "nx": -UZ, "nz": UX, "L": LEN, "D": DEPTH, "apron": APRON, "dac": true, "well": -PU, "piers": [], "gates": [], "wide": true}; T["h"] = atan2(-T.nx, T.nz); var lane := -151.0
	var line := func(L: Array) -> PackedFloat32Array:
		var o := PackedFloat32Array()
		for q in L: var p := at(T, q[0], q[1]); o.append(p.x); o.append(p.y)
		return o
	var main: Array = [[-333, -517], [-333, -400], [-333, -198], [-329, -178], [-318, -160], [-300, lane]]; var S: Array = []
	for m in range(-3, 4):
		var u := m * 3 * PU + 19; main.append([u, lane]); var p := at(T, u, -STAND); var q := at(T, u, lane); var dx: float = -T.nx; var dz: float = -T.nz
		S.append({"x": p.x, "z": p.y, "hdg": fposmod(rad_to_deg(atan2(dx, -dz)), 360), "dx": dx, "dz": dz, "name": "Gate B0%d" % (m + 4), "real": true, "w": 66.0, "l": 78.0, "near": 99.0, "in": true, "lead": [q.x, q.y, p.x, p.y], "u": u})
	main.append_array([[470, lane], [498, -156], [513, -170], [518.7, -192], [518.7, -330], [518.7, -464]]); T["lanes"] = [line.call(main)]; T["stands"] = S; T["pads"] = [[-520.0, -LEN / 2 - 9, -APRON, 60.0], [LEN / 2 + 9, 560.0, -APRON, 60.0]]; return T
static func join(T: Dictionary, web, stands: Array) -> void:
	for q in T.stands: web.line(q.lead); q["k"] = web.nearest(q.x, q.z, 6.0); stands.append(q); T.gates.append([q.u, q, STAND])
	web.knit(30.0)

static func _mats() -> void:
	if not mats.is_empty(): return
	Terminal.skins()
	if Terminal.skin == null: Terminal.skin = Airport.surface().duplicate(); Terminal.skin.set_shader_parameter("curve", 1.0)
	var c: Texture2D = load("res://port/dac_c.webp"); var v := ShaderMaterial.new(); v.shader = load("res://shaders/dac_vault.gdshader"); v.set_shader_parameter("u_vc", c); v.set_shader_parameter("u_vn", load("res://port/dac_n.webp")); var v2: ShaderMaterial = v.duplicate(); v2.set_shader_parameter("curve", 0.0)
	var g := ShaderMaterial.new(); g.shader = load("res://shaders/dac_glass.gdshader"); g.set_shader_parameter("u_vc", c); var r := ShaderMaterial.new(); r.shader = load("res://shaders/room_tall.gdshader"); r.set_shader_parameter("u_vc", c); var s := Airport.surface()
	for k in ["u_sa", "u_sr", "u_nx", "u_ny", "u_sz"]: r.set_shader_parameter(k, s.get_shader_parameter(k))
	var w := ShaderMaterial.new(); w.shader = load("res://shaders/dac_sign.gdshader"); var w2: ShaderMaterial = w.duplicate(); w2.set_shader_parameter("own", 1.0); w2.set_shader_parameter("day", 0.0); w2.set_shader_parameter("curve", 0.0)
	var t := StandardMaterial3D.new(); t.albedo_color = Color(0.09, 0.22, 0.24, 0.30); t.roughness = 0.04; t.metallic_specular = 0.6; t.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; t.cull_mode = BaseMaterial3D.CULL_DISABLED
	mats = {"vault": v, "vault_in": v2, "dacglass": g, "hall": r, "signs": w, "letters": w, "signs_in": w2, "letters_in": w2, "teal": WebMat.of(t), "pane": WebMat.of(Terminal.pane), "lamp": Terminal.lamp, "shell": Terminal.skin}
static func dress(root: Node3D, inn: bool) -> void:
	_mats()
	for o in root.find_children("*", "GeometryInstance3D", true, false):
		var k := str(o.name).split("_")[0]; (o as GeometryInstance3D).material_override = mats.get(k + "_in") if inn and mats.has(k + "_in") else (mats.hall if inn and k == "lamp" else mats.get(k, Terminal.skin))
## the building from outside, in a group of its own
static func make(scene: PackedScene) -> Node3D:
	var g: Node3D = scene.instantiate(); dress(g, false); var more: Array = []
	for o in g.get_children():
		var k := str(o.name).split("_")[0]
		if k == "dacglass": g.set_meta("panes", o)
		elif k == "shell": var b := MeshInstance3D.new(); b.mesh = o.mesh; b.transform = o.transform; b.material_override = Terminal.back; b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; b.visibility_range_end = 1500.0; more.append(b)
		if o is GeometryInstance3D: (o as GeometryInstance3D).visibility_range_end = 9000.0 if k in ["shell", "dacglass"] else 4500.0
		elif k == "gate":
			for c in o.get_children(): (c as GeometryInstance3D).visibility_range_end = 2500.0
	for b in more: g.add_child(b)
	var pm := PlaneMesh.new(); pm.size = Vector2(LEN + 70, 64); var mi := MeshInstance3D.new(); mi.mesh = pm; mi.material_override = Terminal.pool; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visibility_range_end = 3000.0; mi.position = Vector3(0, -4.34, 30); g.add_child(mi); return g
## our own bridge comes to the plane that stands here: the one that is always there makes room for it. open: where along the building ours ends
static func bridges(g: Node3D, open: Array) -> void:
	for o in g.get_children():
		if str(o.name).begins_with("gate"): (o as Node3D).visible = absf((o as Node3D).position.z) > 1.0 or not open.any(func(u: float) -> bool: return absf(u - o.position.x) < 5)

# ---------------------------------------------------------------- the rooms: where your feet are
class Room:
	var G: Array; var D: Dictionary; var open: Array = []; var scene: PackedScene; var P: PackedVector2Array; var V4: float; var bays := {}
	func _init(d: Dictionary) -> void:
		D = d; G = D.GLASS; V4 = D.PLAN.V4
		for q in G: P.append(Vector2(q[0], q[1]))
		_sort("a", D.solids); var i := 0
		for U in D.upper: _sort("u%d" % i, U.solids); i += 1
		_sort("low", D.low.solids)
	func _sort(k: String, L: Array) -> void:      # a thousand walls, in strips of ten metres along the building
		var o := {}
		for p in L:
			for c in range(floori((p[0] - 0.5) / 10), floori((p[1] + 0.5) / 10) + 1):
				if not o.has(c): o[c] = []
				o[c].append(p)
		bays[k] = o
	func poly(u: float, v: float) -> bool: return Geometry2D.is_point_in_polygon(Vector2(u, v), P)
	func edge(u: float, v: float) -> float:
		var m := 1e9; var p := Vector2(u, v)
		for i in P.size(): m = minf(m, p.distance_to(Geometry2D.get_closest_point_to_segment(p, P[i], P[(i + 1) % P.size()])))
		return m
	func floor_at(u: float, v: float, y: float, step := 0.5):
		var best = null
		if v < 0.3 and v > -2.2 and y > -1.0 and y < 3: for g in open: if absf(u - g) < 1.1: return 0.0
		var L: Array = [D.plates, D.low.plates]
		for U in D.upper: L.append(U.plates)
		for set_ in L:
			for p in set_:
				if u >= p[0] and u <= p[1] and v >= p[2] and v <= p[3]:
					var g: float = p[4] + (p[5] - p[4]) * (v - p[2]) / maxf(1e-6, p[3] - p[2])
					if g <= y + step and (best == null or g > best): best = g
		return best
	func _hit(k: String, u: float, v: float, r: float) -> bool:
		for p in bays[k].get(floori(u / 10), []): if u > p[0] - r and u < p[1] + r and v > p[2] - r and v < p[3] + r: return true
		return false
	func shut(u: float, v: float, y: float, r: float) -> bool:
		if v > -45 and v < V4 + 4 and absf(u) < 370 and edge(u, v) < r + 0.12:      # the glass, with its ways through: the gate with a bridge, the doors to the road, the door on the apron
			var way := false
			if y > L3 - 1: way = v > V4 - 5 and [-5, -3, -1, 1, 3, 5].any(func(k: int) -> bool: return absf(u - k * PU) < 2.9 - r)
			elif y > -1: way = v < 3 and open.any(func(g: float) -> bool: return absf(u - g) < 1.15 - r)
			else: way = v < 4 and u > -30.0 + r * 0.3 and u < -26.2 - r * 0.3
			if not way: return true
		if y < -1.0: return _hit("low", u, v, r)
		if y < 1.2:
			for g in open: if absf(u - g) < 6 and v < 11: return false
			if _hit("a", u, v, r): return true
		if y > L3 - 1 and _hit("u0", u, v, r): return true
		var i := 0
		for U in D.upper: if i > 0 and absf(y - float(U.sy)) < 0.95 and _hit("u%d" % i, u, v, r): return true; i += 1
		return false
	func carry(u: float, v: float, y: float) -> Vector2:
		if y > -0.3:
			if y < L3 - 0.05: for p in D.esc: if u > p[0] and u < p[1] and v > p[2] and v < p[3]: return Vector2(0, p[4])
			return Vector2.ZERO
		for p in D.low.belts: if u > p[0] and u < p[1] and v > p[2] and v < p[3]: return Vector2(0, p[4])
		return Vector2.ZERO

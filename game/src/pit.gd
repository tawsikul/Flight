extends Node3D
## The cockpit (cockpit.js): the real inside of each aircraft, around the pilot's eyes at 0, 0, 0, looking along -z. The stick, levers and needles follow the flight.
## It stays at the middle of the world, where numbers are exact; the shader moves it to the eyes (global g_pit).
const Air := preload("res://src/air.gd")
const Screens := preload("res://src/screens.gd")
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

func _exit_tree() -> void: Screens.quit()
func setup(plane: String) -> void:
	id = plane; file = INSIDE.get(plane, plane)
	if not has(plane): return
	H = JSON.parse_string(FileAccess.get_file_as_string("res://pits/%s.json" % file)); var S := (load("res://pits/%s.scn" % file) as PackedScene).instantiate(); var node := {"body": self}; var near: float = NEAR.get(file, 0.0)
	for p in H.parts:
		for r in p.get("an", []):
			if near > 0 and r.ch == "rud" and r.k == "t": r.o += near * signf(r.a[2])
		var g := Node3D.new(); g.name = p.name; add_child(g); node[p.name] = g; parts.append({"g": g, "an": p.get("an", []), "key": "", "name": p.name})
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
	S.free(); _screens(); ok = true
const EVERY := {"hud": 0.032, "pfd": 0.055, "ded": 0.2, "nd": 0.19, "eng": 0.24, "map": 0.4, "wideL": 0.09, "wideR": 0.16, "tdi": 0.11, "teb": 0.5, "num0": 0.3, "num1": 0.3, "num2": 0.3, "num3": 0.3, "num4": 0.3, "com1": 2.0, "com2": 2.0}
## one picture for each kind of page; two screens that show the same page share it
func _screens() -> void:
	var made := {}
	for s in H.screens:
		var pg: String = s.page; var hud := pg == "hud"
		if made.has(pg) and hud: continue
		if not made.has(pg):
			var wd := 1024 if pg.begins_with("wide") else (640 if hud else 512); var vp := SubViewport.new(); vp.size = Vector2i(wd, maxi(64, roundi(wd * s.h / s.w))); vp.disable_3d = true; vp.render_target_update_mode = SubViewport.UPDATE_DISABLED; vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS; add_child(vp)
			var c := Screens.Page.new(); c.page = pg; c.S = vp.size.x; c.H = vp.size.y; c.size = vp.size; c.q = {"w": float(s.w), "h": float(s.h), "dist": absf(s.c[2]), "x": float(s.c[0]), "y": float(s.c[1])}; vp.add_child(c)
			var mt := ShaderMaterial.new(); mt.shader = load("res://shaders/pit_hud.gdshader" if hud else "res://shaders/pit_screen.gdshader"); mt.set_shader_parameter("u_page", vp.get_texture())
			if hud: mt.render_priority = 9
			made[pg] = mt; screens.append({"page": pg, "vp": vp, "c": c, "mat": mt, "hud": hud, "last": -9.0, "every": EVERY.get(pg, 0.45)})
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
	s.set_shader_parameter("t_hide", load("res://tex/s_hide_c.webp")); s.set_shader_parameter("t_hide_n", load("res://tex/s_hide_n.webp"))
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
func look(eyes: Transform3D) -> void: Air.put("g_pit", Projection(eyes.affine_inverse()))
## v: live figures by channel name
func sync(v: Dictionary, dt: float) -> void:
	val.merge(v, true); var air: float = val.get("winL", 0.0) + val.get("winR", 0.0) * 3 + val.get("doorL", 0.0) * 7 + val.get("doorR", 0.0) * 11; var moved := absf(air - float(val.get("_air", -1))) > 1e-4; val["_air"] = air
	for p in parts:
		var k := ""
		for r in p.an: k += str(roundi(float(val.get(r.ch, 0.0)) * (20 if r.ch in ["hdg", "roll", "pitch"] else 400))) + ","
		if k != p.key: p.key = k; (p.g as Node3D).transform = place(p.an, val)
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
	for s in screens: (s.mat as ShaderMaterial).set_shader_parameter("u_k", (3.2 if s.hud else 0.62) * lit)
	for s in inks: s.set_shader_parameter("u_ink", Vector3(n[5][0], n[5][1], n[5][2]) * e)

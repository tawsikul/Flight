extends Node3D
## Flames, smoke, dust, spray and vapour (fx.js of the browser game).
## Here so far: the puffs (tyre smoke, dust on grass, spray on a wet runway, grey exhaust, jet blast picking up the ground, the cough of a
## cold engine, fire and black smoke of a crash) and the ribbons (wing tips, the ropes over a fighter's back, the white trails high up).
## Not here yet: the afterburner flame, the shock cloud near the speed of sound, the mist on top of the wing, heat shimmer, formation smoke, the wash.
const World = preload("res://src/world.gd")
# where each engine blows out: right, up, back, radius (metres from the plane's centre)
const JETS := {
	"b2": [[-5.35, 0.75, 4.6, 0.8], [5.35, 0.75, 4.6, 0.8]], "b789": [[-9.42, -1.76, -1.0, 0.9], [9.42, -1.76, -1.0, 0.9]],
	"a225": [[-9.46, -0.2, -6.9, 0.8], [9.46, -0.2, -6.9, 0.8], [-17.28, -0.56, -2.2, 0.8], [17.28, -0.56, -2.2, 0.8], [-24.88, -0.84, 2.3, 0.8], [24.88, -0.84, 2.3, 0.8]],
	"conc": [[-6.1, -0.60, 12.2, 0.50], [-4.79, -0.55, 12.2, 0.50], [4.77, -0.55, 12.2, 0.50], [6.09, -0.60, 12.2, 0.50]], "sr71": [[-4.13, -0.05, 7.3, 0.6], [4.13, -0.05, 7.3, 0.6]],
	"f35": [[0, 0.19, 3.95, 0.62]], "f16": [[0, 0.19, 5.3, 0.42]], "f22": [[-0.64, 0.03, 5.6, 0.36], [0.64, 0.03, 5.6, 0.36]], "mig29": [[-0.957, -0.105, 5.0, 0.38], [0.957, -0.105, 5.0, 0.38]], "su35": [[-1.266, -0.02, 6.15, 0.46], [1.266, -0.02, 6.15, 0.46]],
	"b77w": [[-9.89, -2.57, 0, 1.0], [9.89, -2.57, 0, 1.0]], "a359": [[-10.37, -2.2, -1.1, 0.95], [10.37, -2.2, -1.1, 0.95]], "a388": [[-14.87, -2.95, -1.1, 0.95], [14.87, -2.95, -1.1, 0.95], [-25.43, -1.97, 6.2, 0.95], [25.43, -1.97, 6.2, 0.95]]}
# how much smoke each one coughs when it lights up cold
const SMOKY := {"b77w": 1.0, "a388": 0.85, "a359": 0.35, "c172": 0.8, "f16": 1.0, "f22": 0.45, "f35": 0.55, "mig29": 1.25, "su35": 0.8, "b2": 0.7, "sr71": 0.5, "conc": 1.0, "a225": 1.3, "b789": 0.35}
const STRAKES := {"f16": [0.95, 0.42, -2.6], "f22": [1.35, 0.55, -4.2], "f35": [1.35, 0.62, -3.6], "mig29": [1.05, 0.48, -4.0], "su35": [1.35, 0.65, -5.4]}
const TIP := {"c172": [5.584, 0.637, 0.841], "b2": [25.803, 0.0, 4.735]}      # the tips of the two planes whose wings are worked out (me.tip in models.js)
const RN := 90

var MAX := 640
var P: Array = []; var seed := 1
var mm: MultiMesh; var mmi: MultiMeshInstance3D; var pmat: ShaderMaterial; var buf := PackedFloat32Array()
var tips: Array = []; var strakes: Array = []; var trails: Array = []
var R := {"jets": [], "blast": 0.0, "breath": 0.0, "vap": 0.0, "con": 0.0, "high": 0.0}
var acc := 0.0; var boom := false; var burn := 0.0; var lit := Color(1, 1, 1)

func rnd() -> float: seed = (seed * 16807) % 2147483647; return seed / 2147483647.0
func rs() -> float: return rnd() * 2 - 1
static func smooth(a: float, b: float, x: float) -> float:
	var t := clampf((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

class Ribbon:
	var life: float; var w0: float; var w1: float; var mul: float; var rope: bool; var tint: bool; var run := 0.0; var last := 0.0
	var pts: Array = []; var im := ImmediateMesh.new(); var o := MeshInstance3D.new(); var mat := ShaderMaterial.new(); var fx
	func _init(f, life_: float, w0_: float, w1_: float, mul_: float, rope_ := false, tint_ := false) -> void:
		fx = f; life = life_; w0 = w0_; w1 = w1_; mul = mul_; rope = rope_; tint = tint_
		mat.shader = load("res://shaders/ribbon.gdshader"); mat.set_shader_parameter("u_detail", load("res://tex/detail.webp")); mat.set_shader_parameter("kind", 1 if rope else (2 if tint else 0)); mat.render_priority = 9
		o.mesh = im; o.material_override = mat; o.visible = false; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; o.custom_aabb = AABB(Vector3.ONE * -1e7, Vector3.ONE * 2e7); f.add_child(o)
	func push(x: float, y: float, z: float, k: float, dt: float) -> void:
		last += dt
		if last < life / RN:
			if pts.size() > 0: var e: Dictionary = pts[pts.size() - 1]; e.x = x; e.y = y; e.z = z
			return
		last = 0.0
		if k <= 0.01 and (pts.is_empty() or pts[pts.size() - 1].k <= 0.01):
			if pts.is_empty(): return
			k = 0.0
		if pts.size() > 0:
			var q: Dictionary = pts[pts.size() - 1]; run += minf(60.0, Vector3(x - q.x, y - q.y, z - q.z).length())
			if run > 4000: run -= 4000
		pts.append({"x": x, "y": y, "z": z, "k": k, "t": 0.0, "s": run, "a": fx.rnd() * 6.28})
		if pts.size() > RN: pts.pop_front()
	func clear() -> void: pts.clear(); o.visible = false
	func move(by: Vector3) -> void:
		for p in pts: p.x += by.x; p.y += by.y; p.z += by.z
	func draw(cam: Vector3, dt: float) -> void:
		for p in pts: p.t += dt
		while pts.size() > 0 and pts[0].t > life: pts.pop_front()
		var n := pts.size(); var any := false
		for p in pts: any = any or p.k > 0.01
		o.visible = n > 2 and any
		if not o.visible: return
		im.clear_surfaces(); im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in n:
			var p: Dictionary = pts[i]; var a: Dictionary = pts[maxi(0, i - 1)]; var b: Dictionary = pts[mini(n - 1, i + 1)]; var u: float = p.t / life; var w := w0 + (w1 - w0) * sqrt(u)
			var d := Vector3(b.x - a.x, b.y - a.y, b.z - a.z); var c := Vector3(p.x, p.y, p.z)
			if rope: var g := u * u * 0.55; c.x += sin(p.s * 0.11 + p.t * 2) * g; c.y += cos(p.s * 0.13 + p.t * 2.3) * g - u * 0.5; c.z += sin(p.s * 0.09 + 2) * g
			var e := (cam - c).cross(d); e = e.normalized() * w if e.length_squared() > 1e-12 else Vector3(0, w, 0)
			var k: float = p.k * mul * (1 - u) * (1.0 if tint else Fx_smooth(0, 0.02, u))
			im.surface_set_uv(Vector2(k, 1)); im.surface_set_uv2(Vector2(p.s, u)); im.surface_add_vertex(c + e)
			im.surface_set_uv(Vector2(k, -1)); im.surface_set_uv2(Vector2(p.s, u)); im.surface_add_vertex(c - e)
		im.surface_end()
	static func Fx_smooth(a: float, b: float, x: float) -> float:
		var t := clampf((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

# ---------- what rides on a plane: afterburner flames, the glow in the tailpipes, mist on the wing, the shock cloud (rig() in fx.js) ----------
# the real outline of each wing: [out from the middle, front edge, back edge, height of the top skin]
const WINGS := {
	"f16": [[1.05, -2.2, 2.0, 0.42], [1.42, -1.75, 2.02, 0.42], [1.88, -1.34, 2.05, 0.41], [2.81, -0.62, 2.02, 0.35], [3.73, 0.04, 2.03, 0.29], [4.4, 0.45, 2.0, 0.26]],
	"f22": [[1.9, -2.6, 4.7, 0.24], [2.54, -2.1, 4.7, 0.23], [3.16, -1.6, 4.45, 0.22], [4.41, -0.45, 3.86, 0.14], [5.65, 0.7, 3.44, 0.07], [6.2, 1.2, 3.12, 0.02]],
	"conc": [[1.5, -14.3, 12.6, 0.22], [2.5, -12.0, 12.6, 0.16], [4, -6.5, 12.4, 0.08], [6.5, -0.3, 12.1, -0.02], [9, 3.1, 12.0, -0.14], [12, 8.2, 11.6, -0.42]],
	"sr71": [[1.2, -12.0, 8.0, 0.10], [2.2, -3.0, 8.0, 0.06], [5.6, 2.6, 8.0, 0.0], [6.6, 4.9, 8.4, -0.04], [8.1, 7.5, 8.4, -0.06]],
	"su35": [[1.3, -6.0, 2.6, 0.66], [2.2, -2.4, 2.6, 0.62], [3.4, -1.5, 2.98, 0.60], [4.5, -0.5, 3.2, 0.58], [5.6, 0.44, 3.5, 0.57], [7.1, 1.8, 3.9, 0.56]],
	"mig29": [[1.0, -4.6, 2.4, 0.46], [1.75, -1.9, 2.45, 0.41], [2.8, -0.86, 2.59, 0.37], [3.9, 0.1, 2.79, 0.32], [5.0, 1.08, 3.0, 0.27], [5.6, 1.71, 3.08, 0.23]],
	"f35": [[1.75, -2.1, 3.0, 0.4], [2.11, -1.75, 2.9, 0.39], [2.63, -1.4, 2.75, 0.37], [3.66, -0.7, 2.63, 0.37], [4.7, 0.0, 2.2, 0.36], [5.15, 0.3, 2.05, 0.35]]}
const THIN := {"conc": 0.42, "sr71": 0.5}
class Rig:
	static var HOT: Array = []      # the jets of this moment, for the last pass over the picture
	## once the camera stands where it stays: the four nearest jets as the camera sees them
	static func bend(mat: ShaderMaterial, cam: Camera3D, size: Vector2, time: float) -> void:
		var L: Array = HOT; HOT = []; L = L.filter(func(q) -> bool: return is_instance_valid(q.n)); L.sort_custom(func(a, b) -> bool: return a.d < b.d); L = L.slice(0, 4); mat.set_shader_parameter("jets", L.size())
		if L.is_empty(): return
		var A := PackedVector4Array(); var D := PackedVector4Array(); var Z := PackedVector4Array(); var inv := cam.global_transform.orthonormalized().affine_inverse(); var f := tan(deg_to_rad(cam.fov) / 2)
		for i in 4:
			if i >= L.size(): A.append(Vector4.ZERO); D.append(Vector4.ZERO); Z.append(Vector4.ZERO); continue
			var q: Dictionary = L[i]; var p: Vector3 = inv * q.n.global_position; var u: Vector3 = (inv.basis * q.n.global_basis.z).normalized(); A.append(Vector4(p.x, p.y, p.z, q.r)); D.append(Vector4(u.x, u.y, u.z, q.k)); Z.append(Vector4(q.L, q.z0, q.v, HEATX))
		mat.set_shader_parameter("hA", A); mat.set_shader_parameter("hD", D); mat.set_shader_parameter("hL", Z); mat.set_shader_parameter("tv", Vector2(f * size.x / maxf(size.y, 1), f)); mat.set_shader_parameter("time", fmod(time, 200.0))
	static var HEATX := 1.5      # how strong the shimmer is next to the browser game's (1): he wanted it easier to see. A test picture may raise it
	static var tubes := {}
	## a tube of radius 1 from z = 0 to z = 1, closed at both ends
	static func _tube(n: int) -> ArrayMesh:
		if tubes.has(n): return tubes[n]
		var c := CylinderMesh.new(); c.top_radius = 1; c.bottom_radius = 1; c.height = 1; c.radial_segments = n; c.rings = 1; var A := c.get_mesh_arrays(); var V: PackedVector3Array = A[Mesh.ARRAY_VERTEX]; var Nn: PackedVector3Array = A[Mesh.ARRAY_NORMAL]
		for i in V.size(): var v := V[i]; V[i] = Vector3(v.x, -v.z, v.y + 0.5); var q := Nn[i]; Nn[i] = Vector3(q.x, -q.z, q.y)
		var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = V; arr[Mesh.ARRAY_NORMAL] = Nn; arr[Mesh.ARRAY_INDEX] = A[Mesh.ARRAY_INDEX]; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); tubes[n] = m; return m
	static func _wing_sheet(T: Array, hi: float) -> ArrayMesh:
		var NX := 16; var NZ := 9; var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var o := 0
		for sd in [-1.0, 1.0]:
			for layer in 3:
				for i in NX + 1:
					var u := float(i) / NX; var k := u * (T.size() - 1); var ii := mini(T.size() - 2, int(k)); var f := k - ii; var x: float = lerpf(T[ii][0], T[ii + 1][0], f); var a: float = lerpf(T[ii][1], T[ii + 1][1], f); var b: float = lerpf(T[ii][2], T[ii + 1][2], f); var y: float = lerpf(T[ii][3], T[ii + 1][3], f); var c := b - a
					for j in NZ + 1:
						var w := float(j) / NZ; st.set_uv(Vector2(u, w)); st.add_vertex(Vector3(sd * x, y + 0.02 + (0.025 + 0.05 * layer) * hi * c * pow(sin(PI * minf(1, pow(w * 0.8, 0.6))), 1.2), a + c * (0.05 + w * 1.25)))
				for i in NX:
					for j in NZ: var a := o + i * (NZ + 1) + j; var b := a + NZ + 1; st.add_index(a); st.add_index(b); st.add_index(a + 1); st.add_index(a + 1); st.add_index(b); st.add_index(b + 1)
				o += (NX + 1) * (NZ + 1)
		st.generate_normals(); return st.commit()
	var grp := Node3D.new(); var fl: Array = []; var wing: MeshInstance3D; var cone: Array = []; var t := 0.0; var heat: Array = []; var lamp: OmniLight3D = null; var lamp_k := 0.0
	func _init(plane: Node3D, id: String, span: float, length: float, kind := "airliner") -> void:
		plane.add_child(grp); var fighter := id.begins_with("f") or id == "mig29" or id == "su35"; var fire := fighter or id == "sr71" or id == "conc"
		if kind != "prop" and not OS.has_feature("web"):      # hot air behind every jet engine (the first four, as in the browser game)
			for j in JETS.get(id, []).slice(0, 4):
				var hq: Array = []
				for path in ["res://shaders/heat.gdshader", "res://shaders/heat_less.gdshader"]:
					var hm := MeshInstance3D.new(); hm.mesh = _tube(16); var hs := ShaderMaterial.new(); hs.shader = load(path); hs.render_priority = 5; hm.material_override = hs; hm.position = Vector3(j[0], j[1], j[2]); hm.visible = false; hm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; hm.extra_cull_margin = 60.0; grp.add_child(hm); hq.append(hm)
				heat.append({"m": hq, "j": j})
		if not fire: return
		for j in JETS.get(id, []):
			var f := MeshInstance3D.new(); f.mesh = _tube(20); var fm := ShaderMaterial.new(); fm.shader = load("res://shaders/flame.gdshader"); fm.render_priority = 11; f.material_override = fm; f.position = Vector3(j[0], j[1], j[2] - 0.35); f.scale = Vector3(j[3], j[3], 6); f.visible = false; f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; f.extra_cull_margin = 40.0; grp.add_child(f)
			var glow := MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = Vector2.ONE * j[3] * 0.92 * 2; glow.mesh = qm; var gm := ShaderMaterial.new(); gm.shader = load("res://shaders/glow.gdshader"); gm.render_priority = 10; glow.material_override = gm; glow.position = Vector3(j[0], j[1], j[2] - 0.75); glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; grp.add_child(glow)
			fl.append({"f": f, "glow": glow, "j": j})
		# the flames light the tail of the plane itself
		var J: Array = JETS.get(id, []); var mid := Vector3.ZERO; var wide := 0.0
		for j in J: mid += Vector3(j[0], j[1], j[2]) / J.size(); wide = maxf(wide, absf(j[0]))
		lamp_k = J[0][3] if not J.is_empty() else 0.0; lamp = OmniLight3D.new(); lamp.position = mid + Vector3(0, lamp_k * 1.5, lamp_k * 2.4); lamp.omni_range = lamp_k * 14 + wide * 1.5; lamp.omni_attenuation = 1.3; lamp.light_color = Color(1.0, 0.56, 0.36); lamp.light_specular = 0.6; lamp.shadow_enabled = false; lamp.visible = false; grp.add_child(lamp)
		wing = MeshInstance3D.new(); wing.mesh = _wing_sheet(WINGS.get(id, WINGS.f16), THIN.get(id, 1.0)); var wm := ShaderMaterial.new(); wm.shader = load("res://shaders/vapour.gdshader"); wm.set_shader_parameter("u_detail", load("res://tex/detail.webp")); wm.render_priority = 7; wing.material_override = wm; wing.visible = false; wing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; grp.add_child(wing)
		for back in [true, false]:
			var o := MeshInstance3D.new(); o.mesh = _tube(28); var cm := ShaderMaterial.new(); cm.shader = load("res://shaders/cone.gdshader"); cm.set_shader_parameter("back", back); cm.render_priority = 6 if back else 12; o.material_override = cm; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if fighter: o.scale = Vector3(span * 0.60, span * 0.52, length * 0.44); o.position = Vector3(0, 0.1, -length * 0.17)
			else: o.scale = Vector3(span * 0.62, span * 0.50, length * 0.30); o.position = Vector3(0, 0.1, -8.0 if id == "conc" else -3.0)
			o.visible = false; grp.add_child(o); cone.append(o)
	## c: {burner, noz, thr, vapour, cone}. dark: 0 by day, 1 at night. lit: the colour white mist has in this light. sun: where the sun is
	func pose(c: Dictionary, dt: float, dark: float, lit: Color, sun: Vector3) -> void:
		t += dt; var b: float = c.get("burner", 0.0); var bright := lerpf(1.0, 2.2, dark)
		# heat: no engine, no heat. At idle a short weak shimmer, at full power a long strong one
		var cam: Camera3D = grp.get_viewport().get_camera_3d() if grp.is_inside_tree() else null; var thr: float = c.get("thr", 0.0)
		var hot: float = Ribbon.Fx_smooth(0.12, 0.85, c.get("run", 1.0)) if (c.get("seen", true) and cam != null) else 0.0; var hk: float = hot * (0.22 + 0.78 * pow(maxf(thr, c.get("rev", 0.0) * 0.5), 1.2))
		for e in heat:
			var h0: MeshInstance3D = e.m[0]; var j: Array = e.j; var dist: float = cam.global_position.distance_to(h0.global_position) if cam != null else 1e9; var on := hk > 0.01 and dist < 420
			# seen from behind or from the side the finished picture is bent (film.gdshader). From in front the hull may hide the jet: there the volume does it, which knows what stands before it
			var front := Ribbon.Fx_smooth(0.05, 0.35, -(h0.global_basis.orthonormalized().inverse() * (cam.global_position - h0.global_position) / maxf(dist, 1)).z) if on else 0.0
			for hm in e.m: hm.visible = on and front > 0.01
			if not on: continue
			var r0: float = j[3] * 1.05; var L: float = j[3] * (7 + 30 * thr + 26 * b); var rmax := r0 + 0.13 * L; var z0: float = b * j[3] * 13; var go := 12 + 46 * thr
			if front < 0.99: HOT.append({"n": h0, "r": r0, "L": L, "z0": z0, "v": go, "k": hk * (1 - front), "d": dist})
			if front <= 0.01: continue
			var tf := tan(deg_to_rad(cam.fov) / 2); var vs: Vector2 = grp.get_viewport().get_visible_rect().size; var a := r0 * 0.25 / (maxf(dist, 2.0) * tf) * HEATX
			for hm in e.m:
				hm.scale = Vector3(rmax, rmax, L); var hs: ShaderMaterial = hm.material_override
				hs.set_shader_parameter("k", hk); hs.set_shader_parameter("t", fmod(t, 200.0)); hs.set_shader_parameter("r0n", r0 / rmax); hs.set_shader_parameter("z0", z0 / L); hs.set_shader_parameter("speed", go); hs.set_shader_parameter("size_m", Vector2(rmax, L))
				hs.set_shader_parameter("amp", Vector2(a * vs.y / maxf(vs.x, 1.0), a)); hs.set_shader_parameter("ahead", front)
		for e in fl:
			var f: MeshInstance3D = e.f; var j: Array = e.j; f.visible = b > 0.02; var wide: float = j[3] * (0.82 + 0.18 * c.get("noz", 1.0)); var ln := 6 + 11 * b; f.scale = Vector3(wide, wide, ln * wide)
			var fm: ShaderMaterial = f.material_override; fm.set_shader_parameter("len", ln); fm.set_shader_parameter("on", Ribbon.Fx_smooth(0, 0.25, b)); fm.set_shader_parameter("t", fmod(t, 50.0)); fm.set_shader_parameter("bright", bright)
			var h: float = (Ribbon.Fx_smooth(0.4, 1, c.get("thr", 0.0)) * 0.25 + b * 2.2) * bright; (e.glow.material_override as ShaderMaterial).set_shader_parameter("col", Vector3(h, h * 0.36, h * 0.1))
		if lamp != null: lamp.visible = b > 0.03 and cam != null and cam.global_position.distance_to(lamp.global_position) < 260; lamp.light_energy = Ribbon.Fx_smooth(0.0, 0.4, b) * lerpf(2.6, 5.0, dark) * (0.94 + 0.06 * sin(t * 61.0) * sin(t * 37.0))
		if wing == null: return
		var v: float = c.get("vapour", 0.0); var k: float = c.get("cone", 0.0); var day := lerpf(0.22, 0.03, dark); var lv := Vector3(lit.r, lit.g, lit.b); wing.visible = v > 0.02
		if wing.visible: var wm: ShaderMaterial = wing.material_override; wm.set_shader_parameter("a", v); wm.set_shader_parameter("t", fmod(t, 100.0)); wm.set_shader_parameter("lit", lv * 0.85); wm.set_shader_parameter("amb", Vector3(day * 0.8, day * 0.95, day * 1.2))
		for o in cone:
			o.visible = k > 0.015
			if not o.visible: continue
			var cm: ShaderMaterial = o.material_override; cm.set_shader_parameter("a", k); cm.set_shader_parameter("t", fmod(t, 50.0)); cm.set_shader_parameter("lit", lv * 0.85); cm.set_shader_parameter("amb", Vector3(day * 1.25, day * 1.5, day * 1.9)); cm.set_shader_parameter("sun_w", sun)
## flames and mist for one plane's model
func make_rig(plane: Node3D, PL: Dictionary) -> Rig: return Rig.new(plane, PL.id, PL.span, PL.length, PL.kind)

func _ready() -> void:
	if OS.has_feature("mobile"): MAX = 320
	var q := QuadMesh.new(); q.size = Vector2(2, 2); mm = MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true; mm.mesh = q; mm.instance_count = MAX; mm.visible_instance_count = 0
	pmat = ShaderMaterial.new(); pmat.shader = load("res://shaders/puff.gdshader"); pmat.set_shader_parameter("tC", load("res://tex/cloud.webp")); pmat.set_shader_parameter("u_noise", load("res://tex/puffn.png")); pmat.render_priority = 10
	mmi = MultiMeshInstance3D.new(); mmi.multimesh = mm; mmi.material_override = pmat; mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mmi.custom_aabb = AABB(Vector3.ONE * -1e7, Vector3.ONE * 2e7); add_child(mmi); buf.resize(MAX * 20)
	tips = [Ribbon.new(self, 1.4, 0.022, 0.24, 0.55, true), Ribbon.new(self, 1.4, 0.022, 0.24, 0.55, true)]; strakes = [Ribbon.new(self, 0.15, 0.03, 0.34, 0.26, true), Ribbon.new(self, 0.15, 0.03, 0.34, 0.26, true)]; trails = [Ribbon.new(self, 16, 0.6, 5, 0.6), Ribbon.new(self, 16, 0.6, 5, 0.6)]

## the light of this hour and weather: the sun's colour times its strength, and the light of the sky
func set_light(sun: Color, sky: Color) -> void:
	pmat.set_shader_parameter("sun_e", Vector3(sun.r, sun.g, sun.b)); pmat.set_shader_parameter("sky_up", Vector3(sky.r, sky.g, sky.b)); lit = sun * 0.5 + sky * 0.6
	for r in tips + strakes + trails: (r as Ribbon).mat.set_shader_parameter("lit", Vector3(lit.r, lit.g, lit.b))
## a new plane, or a new start
func rig(id: String) -> void: R = {"id": id, "jets": JETS.get(id, []).duplicate(), "blast": 0.0, "breath": 0.0, "vap": 0.0, "con": 0.0, "high": 0.0}
func clear() -> void:
	P.clear(); mm.visible_instance_count = 0
	for r in tips + strakes + trails: (r as Ribbon).clear()
	boom = false; burn = 0.0
## the middle of the flat map of the real Earth moved: what hangs in the air moves with it
func move(by: Vector3) -> void:
	for p in P: p.x += by.x; p.z += by.z
	for r in tips + strakes + trails: (r as Ribbon).move(by)

## one puff: position, speed, size, growth per second, life, colour, strength, how much it rises, drag, glowing or not
func puff(o: Dictionary) -> void:
	if P.size() >= MAX: P.pop_front()
	var p := {"age": 0.0, "rot": rnd() * 6.28, "k": int(rnd() * 16), "spin": rs() * 0.5, "up": 0.0, "drag": 1.5, "hot": 0, "a": 0.5, "d": 0.0}; p.merge(o, true); p["gh"] = maxf(World.height(p.x, p.z), 0.0); P.append(p)

## s: the flight, PL: the plane's numbers, xf: where the plane's model is, E: the engines (systems.gd), run: how much they run
func update(dt: float, s, PL: Dictionary, xf: Transform3D, E: Array, run: float, cam: Camera3D, wet: float, seen: bool) -> void:
	if R.get("id", "") != PL.id: rig(PL.id)
	var p := xf.origin; var sp := Vector3(s.v[0], s.v[1], s.v[2]).length(); var gs := Vector2(s.v[0], s.v[2]).length(); var kind: String = PL.kind
	# tyres: smoke where rubber meets the runway, dust on grass, spray when it is wet
	for i in PL.wheels.size():
		var wh: Dictionary = PL.wheels[i]; var c := xf * Vector3(wh.r[0], wh.r[1] + (s.comp[i] if i < s.comp.size() else 0.0), wh.r[2]); var dn: bool = i < s.on.size() and s.on[i] > 0; var y := World.height(c.x, c.z) + 0.05
		if not dn: continue
		var big := 2.6 if kind == "airliner" else (1.0 if kind == "fighter" else 0.55); var hard := World.paved(c.x, c.z); var sk: float = s.skid[i] if i < s.skid.size() else 0.0
		if sk > 0.12 and hard:
			var m := int(minf(5, 1 + sk * 4))
			for k in m: puff({"x": c.x + rs() * 0.2 * big - s.v[0] * dt * (k + rnd()) / m, "y": y + (0.12 + rnd() * 0.3) * big, "z": c.z + rs() * 0.2 * big - s.v[2] * dt * (k + rnd()) / m, "vx": s.v[0] * (0.12 + rnd() * 0.25) + rs(), "vy": 0.5 + rnd() * 1.1, "vz": s.v[2] * (0.12 + rnd() * 0.25) + rs(), "s": (0.22 + rnd() * 0.22) * big, "gr": (1.5 + rnd() * 1.6) * big, "life": 0.9 + rnd() * 1.9, "c": [0.9, 0.95, 1.0] if wet > 0.5 else [0.80, 0.82, 0.86], "a": (0.16 + rnd() * 0.16) * minf(1, sk + 0.3), "up": 0.35})
		if not hard and gs > 6 and rnd() < gs / 40: puff({"x": c.x, "y": y, "z": c.z, "vx": s.v[0] * 0.25 + rs(), "vy": 0.8 + rnd(), "vz": s.v[2] * 0.25 + rs(), "s": 0.25 * big, "gr": 1.5 * big, "life": 1.6, "c": [0.46, 0.38, 0.26], "a": 0.32})
		if hard and wet > 0.3 and gs > 9:
			for k in 3: var f := smooth(9, 60, gs); puff({"x": c.x + rs() * 0.12 * big, "y": y + 0.2 * big, "z": c.z + rs() * 0.12 * big, "vx": s.v[0] * (0.35 + rnd() * 0.3) + rs() * (0.6 + f * 2), "vy": (0.5 + rnd() * 1.7) * f * 1.3, "vz": s.v[2] * (0.35 + rnd() * 0.3) + rs() * (0.6 + f * 2), "s": 0.16 * big, "gr": (1.0 + f * 1.6) * big, "life": 0.35 + rnd() * 0.5, "c": [0.95, 0.98, 1.02], "a": 0.20 + 0.22 * f, "up": -5.0, "drag": 2.6})
	var back := xf.basis * Vector3(0, 0, 1); var wx := back.x; var wy := back.y; var wz := back.z; var jets: Array = R.jets; var prop := kind == "prop"
	# grey exhaust at high power
	acc += dt
	if acc > 0.05:
		acc = 0.0
		if not prop and s.thr > 0.75 and run > 0.8 and s.burner < 0.1 and sp < 140:
			for j in jets: var a := xf * Vector3(j[0], j[1], j[2] + 2); puff({"x": a.x, "y": a.y, "z": a.z, "vx": s.v[0] + wx * 60, "vy": s.v[1] + wy * 60, "vz": s.v[2] + wz * 60, "s": j[3] * 0.8, "gr": 4.0, "life": 0.9, "c": [0.35, 0.34, 0.34], "a": 0.05, "drag": 2.2})
	# jet blast: near the ground a hard-working engine picks up whatever lies behind it. Dry concrete gives dust, grass gives earth and straw, wet ground gives spray
	var pw: float = 0.0 if prop else clampf((s.thr - 0.42) / 0.58, 0, 1) * run + s.burner * 0.7 * run; var h0 := p.y - World.height(p.x, p.z); var low := 1 - smooth(9.0 if kind == "airliner" else 5.0, 24.0 if kind == "airliner" else 15.0, h0)
	R.blast += dt * (14 + 62 * pw) * low if pw * low > 0.03 else 0.0; var bigb := 1.7 if kind == "airliner" else 1.0
	while R.blast > 1:
		R.blast -= 1; var j: Array = jets[int(rnd() * jets.size())] if jets.size() > 0 else [0, 0, 5, 0.5]; var a := xf * Vector3(j[0], j[1], j[2]); var hj := maxf(0.4, a.y - World.height(a.x, a.z))
		var out := maxf(5, hj * 4.5) + rnd() * (12 + 52 * pw) * bigb; var x := a.x + wx * out + rs() * (0.8 + out * 0.10); var z := a.z + wz * out + rs() * (0.8 + out * 0.10); var y := World.height(x, z)
		if a.y + wy * out - y > 9 * bigb: continue
		if World.is_water(x, z): puff({"x": x, "y": 0.3, "z": z, "vx": wx * 14, "vy": 2 + rnd() * 3, "vz": wz * 14, "s": 0.7, "gr": 3.5, "life": 1.2, "c": [0.95, 0.98, 1.0], "a": 0.22, "up": -2.0, "drag": 1.4}); continue
		var hard := World.paved(x, z); var v0 := (12 + 26 * pw) * exp(-out / 60); var col: Array = [0.88, 0.92, 0.97] if wet > 0.35 else ([0.70, 0.65, 0.57] if hard else [0.50, 0.39, 0.25]); var amt := 0.24 if wet > 0.35 else (0.30 if hard else 0.40)
		puff({"x": x, "y": y + 0.25, "z": z, "vx": wx * v0 + s.v[0] * 0.05 + rs() * 3, "vy": 0.4 + rnd() * (0.9 + 2.6 * pw), "vz": wz * v0 + s.v[2] * 0.05 + rs() * 3, "s": (0.5 + rnd() * 0.6) * bigb, "gr": (3.2 + rnd() * 3.4) * bigb, "life": 1.6 + rnd() * 2.2, "c": col, "a": amt * (0.55 + 0.45 * pw), "up": 0.5, "drag": 0.85})
		if not hard and wet < 0.3 and rnd() < 0.35 * pw: puff({"x": x, "y": y + 0.1, "z": z, "vx": wx * v0 * 1.2 + rs() * 5, "vy": 3 + rnd() * 6, "vz": wz * v0 * 1.2 + rs() * 5, "s": 0.045 + rnd() * 0.05, "gr": 0.01, "life": 0.9 + rnd() * 0.7, "c": [0.16, 0.12, 0.07] if rnd() < 0.5 else [0.24, 0.24, 0.09], "a": 0.95, "up": -9.0, "drag": 0.5})
	# starting up: a grey breath out of the tailpipe as the fuel lights. Fuel that is sprayed in before it burns comes out as a pale mist,
	# then a short grey cough, then it runs clean. Some engines smoke more than others, a warm one hardly at all
	if seen:
		for i in E.size():
			var e: Dictionary = E[i]
			if e.on == 0 or e.cold <= 0 or e.r >= 0.62 or e.r < 0.17: continue
			var r: float = (e.r - 0.17) / 0.45; var mk: float = SMOKY.get(PL.id, 0.6); var k: float = mk * (0.25 + 0.75 * e.cold) * (r * 10 if r < 0.10 else pow(1 - r, 1.6)); var pale := r < 0.22
			if prop:
				if i > 0 or rnd() > dt * 60 * k: continue
				var a := xf * Vector3(0.36, -0.62, -PL.length * 0.29); puff({"x": a.x, "y": a.y, "z": a.z, "vx": wx * 5 + rs() * 0.6, "vy": -0.2 + rnd() * 0.5, "vz": wz * 5 + rs() * 0.6, "s": 0.14, "gr": 1.1, "life": 1.3 + rnd(), "c": [0.58, 0.60, 0.66], "a": 0.42 * k + 0.08, "up": 0.35, "drag": 1.5}); continue
			for j in jets:
				if jets.size() >= 2 and not ((j[0] > 0) if i > 0 else (j[0] < 0)): continue
				if rnd() > dt * (9 + 17 * k): continue
				var a := xf * Vector3(j[0] + rs() * j[3] * 0.4, j[1] + rs() * j[3] * 0.4, j[2] + 0.4); var v := 8 + 22 * r + 5 * rnd(); var g := 0.86 if pale else 0.50 + 0.12 * rnd()
				puff({"x": a.x, "y": a.y, "z": a.z, "vx": wx * v + rs() * 0.7, "vy": wy * v + 0.3 + rnd() * 0.5, "vz": wz * v + rs() * 0.7, "s": j[3] * (0.45 + 0.5 * rnd()), "gr": (1.0 + 1.3 * rnd()) * bigb, "life": 1.8 + rnd() * 2.6, "c": [g, g * 1.01, g * 1.04], "a": 0.05 + 0.17 * k, "up": 0.42, "drag": 0.55 + 0.4 * rnd()})
	# vapour: damp air turns to cloud where the wing pulls hard, and near the speed of sound
	var air := exp(-maxf(0, p.y) / 5200) * (1.35 if wet > 0.5 else 1.0); var qn := clampf(sp / 140, 0, 1.2); var lift := clampf((s.g - 3.4) / 4.2, 0, 1) * qn * air; var ma: float = s.mach; var damp := smooth(0.46, 0.80, air); var near := smooth(0.945, 0.985, ma) * (1 - smooth(1.015, 1.07, ma)); R.breath += dt
	if PL.get("delta", false) and kind == "airliner" and s.wheels_down == 0:
		var up := xf.basis * Vector3(0, 1, 0); var u: float = -(up.x * s.v[0] + up.y * s.v[1] + up.z * s.v[2]); var al := rad_to_deg(asin(clampf(u / maxf(20, sp), -1, 1))); R.high = smooth(8.5, 14, al) * smooth(48, 68, sp) * damp * 0.62
	else: R.high = 0.0
	var cone := near * damp * (0.62 + 0.38 * sin(R.breath * 1.9) * sin(R.breath * 0.73 + 1) + 0.15 * sin(R.breath * 7.1))
	R.vap += (maxf(maxf(lift * 0.85, cone * 0.35), maxf(R.high, (0.95 * minf(1, maxf(0, s.alpha - 0.3) * 1.6) * smooth(45, 85, sp)) if s.cobra > 0 else 0.0)) - R.vap) * minf(1, dt * 7); R.con += (maxf(0, cone) - R.con) * minf(1, dt * 9)
	var tip_k := clampf((s.g - (2.6 if kind == "fighter" else 1.5)) / 2.2, 0, 1) * smooth(45, 95, sp) * air * (0.0 if prop else 1.0); var tx: float = PL.get("tipY", 0.0); var tz: float = (0.16 if kind == "fighter" else 0.13) * PL.length * (0.75 if PL.id == "f35" else 1.0)
	# the sharp edges in front of a fighter's wing roll the air up into two thick ropes over the back
	var F = STRAKES.get(PL.id); var ks: float = clampf((s.g - 4.2) / 3, 0, 1) * smooth(60, 110, sp) * air if F != null else 0.0
	for i in 2:
		var sd := -1.0 if i == 0 else 1.0; var a := (xf * Vector3(sd * F[0], F[1], F[2])) if F != null else p; (strakes[i] as Ribbon).push(a.x, a.y, a.z, ks * 0.8 if seen else 0.0, dt)
		var tp = TIP.get(PL.id); var b := xf * (Vector3(sd * tp[0], tp[1], tp[2]) if tp != null else Vector3(sd * PL.span / 2, tx, tz)); (tips[i] as Ribbon).push(b.x, b.y, b.z, tip_k if seen else 0.0, dt)
		var lj: Array = jets[jets.size() - 1] if jets.size() > 0 else []; var c := xf * (Vector3(sd * (absf(lj[0]) if absf(lj[0]) > 0 else 0.15), lj[1], lj[2] + (9.0 if kind == "airliner" else 4.0)) if jets.size() > 0 else Vector3(0, 0, PL.length * 0.5))
		(trails[i] as Ribbon).push(c.x, c.y, c.z, smooth(7400, 8600, p.y) * clampf(s.thr * 2, 0, 1) if not prop else 0.0, dt)
	# crash: fire and black smoke
	if s.again: boom = false
	var crashed: bool = str(s.crashed) != ""
	if crashed and not boom:
		boom = true; burn = 9.0
		if World.is_water(p.x, p.z):
			burn = 0.0
			for k in 90: puff({"x": p.x + rs() * 4, "y": 0.5, "z": p.z + rs() * 4, "vx": rs() * 9 + s.v[0] * 0.15, "vy": 6 + rnd() * 22, "vz": rs() * 9 + s.v[2] * 0.15, "s": 0.8, "gr": 3.5, "life": 1.6 + rnd() * 1.4, "c": [0.95, 0.98, 1.0], "a": 0.6, "up": -9.0, "drag": 0.7})
		else:
			for k in 46: puff({"x": p.x + rs() * 3, "y": p.y + rnd() * 2, "z": p.z + rs() * 3, "vx": rs() * 13, "vy": 3 + rnd() * 13, "vz": rs() * 13, "s": 1.6, "gr": 6.0, "life": 0.7 + rnd() * 0.8, "c": [7.0, 2.1, 0.42], "a": 0.8, "hot": 1, "drag": 2.2})
	if not crashed: boom = false; burn = 0.0
	if burn > 0:
		burn -= dt
		if rnd() < 0.8: puff({"x": p.x + rs() * 2.5, "y": p.y + 1, "z": p.z + rs() * 2.5, "vx": 1.5 + rs() * 1.5, "vy": 6 + rnd() * 5, "vz": rs() * 1.5, "s": 1.6, "gr": 3.2, "life": 4.5, "c": [0.05, 0.048, 0.046], "a": 0.75, "up": 1.2, "drag": 0.35})
		if rnd() < 0.7: puff({"x": p.x + rs() * 2, "y": p.y + 0.4, "z": p.z + rs() * 2, "vx": rs(), "vy": 4 + rnd() * 3, "vz": rs(), "s": 1.1, "gr": 1.4, "life": 0.6, "c": [6.0, 1.8, 0.35], "a": 0.7, "hot": 1})

func draw(dt: float, cam: Camera3D) -> void:
	var c := cam.global_position; var keep: Array = []
	for p in P:
		p.age += dt
		if p.age > p.life: continue
		var k: float = exp(-p.drag * dt); p.vx *= k; p.vz *= k; p.vy = p.vy * k + p.up * dt; p.x += p.vx * dt; p.y += p.vy * dt; p.z += p.vz * dt; p.s += p.gr * dt; p.gr *= exp(-1.1 * dt); p.rot += p.spin * dt
		p.d = (p.x - c.x) ** 2 + (p.y - c.y) ** 2 + (p.z - c.z) ** 2; keep.append(p)
	P = keep
	var n := P.size(); mmi.visible = n > 0
	if n > 0:
		var L := P.duplicate(); L.sort_custom(func(a, b) -> bool: return a.d > b.d)
		for i in n:
			var p: Dictionary = L[i]; var u: float = p.age / p.life; var a: float = p.a * (1 - u) * (1 - u * 0.4) * smooth(0, 0.06, u) * smooth(p.s * 0.4, p.s * 1.6, sqrt(p.d)); var o := i * 20
			buf[o] = 1; buf[o + 1] = 0; buf[o + 2] = 0; buf[o + 3] = p.x; buf[o + 4] = 0; buf[o + 5] = 1; buf[o + 6] = 0; buf[o + 7] = p.y; buf[o + 8] = 0; buf[o + 9] = 0; buf[o + 10] = 1; buf[o + 11] = p.z
			buf[o + 12] = p.c[0]; buf[o + 13] = p.c[1]; buf[o + 14] = p.c[2]; buf[o + 15] = a; buf[o + 16] = p.rot; buf[o + 17] = p.k + (16 if p.hot > 0 else 0) + minf(u, 0.98); buf[o + 18] = p.s; buf[o + 19] = p.gh
		mm.buffer = buf; mm.visible_instance_count = n
	for r in tips + strakes + trails: (r as Ribbon).draw(c, dt)

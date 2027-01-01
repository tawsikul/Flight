extends RefCounted
## The terminal of a real airport (terminal.js): where it stands and what it looks like from outside.
## The map knows the outline of every building. The biggest one that looks at the parked planes is the terminal; ours takes its place, its direction and its size.
const WebMat := preload("res://src/webmat.gd")
const Arch := preload("res://src/arch.gd")
const Airport := preload("res://src/airport.gd")
const MOD := 28.0; const DEEP := 32.0; const UP := 4.4

# ---------------------------------------------------------------- where it goes
class Lay:
	var all: Array = []; var lines: Array = []; var stands: Array; var rw: Array; var tw: float; var size: int      # lines: [ax, az, bx, bz]
	func near_to(x0: float, z0: float, x1: float, z1: float) -> void:
		var m := 230.0; lines = []
		for s: PackedFloat32Array in all:
			if maxf(s[0], s[2]) > x0 - m and minf(s[0], s[2]) < x1 + m and maxf(s[1], s[3]) > z0 - m and minf(s[1], s[3]) < z1 + m: lines.append(s)
	func to_stand(x: float, z: float) -> float:
		var m := 1e9
		for q in stands: m = minf(m, Vector2(q.x - x, q.z - z).length() - q.l / 2)
		return m
	func to_way(x: float, z: float, enough := -1.0) -> float:      # enough: closer than this is all we need to know
		var m := 1e9; var p := Vector2(x, z)
		for s: PackedFloat32Array in lines:
			m = minf(m, Geometry2D.get_closest_point_to_segment(p, Vector2(s[0], s[1]), Vector2(s[2], s[3])).distance_squared_to(p))
			if m < enough * enough and enough > 0: break
		return sqrt(m)
	func to_rw(x: float, z: float) -> float:
		var m := 1e9
		for r in rw: var px: float = x - r.x; var pz: float = z - r.z; m = minf(m, Vector2(maxf(0, absf(px * r.dx + pz * r.dz) - r.len / 2), maxf(0, absf(pz * r.dx - px * r.dz) - r.wid / 2)).length())
		return m
	## is this piece of ground free? T.x, T.z: middle of the front, u: along it, n: out over the apron
	func is_free(T: Dictionary, L: float, D: float) -> bool:
		var st := L / maxf(2, ceilf(L / 14)); var a := -L / 2
		while a <= L / 2 + 0.1:
			for b in [-6.0, 6.0, D / 2, D]:
				var x: float = T.x + T.ux * a - T.nx * b; var z: float = T.z + T.uz * a - T.nz * b
				if to_rw(x, z) < (70 if size > 0 else 30) or to_way(x, z, tw / 2 + 7) < tw / 2 + 7: return false
				for q in stands:
					var px: float = x - q.x; var pz: float = z - q.z
					if absf(px * q.dx + pz * q.dz) < q.l / 2 + 4 and absf(pz * q.dx - px * q.dz) < q.w / 2 + 3: return false
			a += st
		return true
	## room for a plane to park in front of it?
	func room(T: Dictionary, L: float, need: float) -> bool:
		for a in [-0.4, -0.2, 0.0, 0.2, 0.4]:
			var b := 12.0
			while b < need:
				if to_way(T.x + T.ux * L * a + T.nx * b, T.z + T.uz * L * a + T.nz * b, tw / 2) < tw / 2: return false
				b += 8
		return true

## a: along the front, b: how far in behind it
static func at(T: Dictionary, a: float, b: float) -> Vector2: return Vector2(T.x + T.ux * a - T.nx * b, T.z + T.uz * a - T.nz * b)
## houses: outlines [x, z, x, z ..]; stands, taxi, rw as in globe.gd. Gives {} when there is no place for one
static func find(houses: Array, stands: Array, taxi: Array, rw: Array, tw: float, size: int) -> Dictionary:
	var Y := Lay.new(); Y.stands = stands; Y.rw = rw; Y.tw = tw; Y.size = size
	var cut := func(t) -> void:
		for i in range(2, t.size(), 2): Y.all.append(PackedFloat32Array([t[i - 2], t[i - 1], t[i], t[i + 1]]))
	for t in taxi: cut.call(t)
	for q in stands:
		if q.lead != null: cut.call(q.lead)
	Y.lines = Y.all
	var LEN: Array = [4, 10] if size == 2 else ([2, 6] if size == 1 else [1, 2]); var best: Array = []; var cand: Array = []
	for h in houses:
		var n: int = h.size()
		if n < 8: continue
		var a := 0.0
		for i in range(0, n, 2): var j := (i + 2) % n; a += h[i] * h[j + 1] - h[j] * h[i + 1]
		a = absf(a / 2)
		if a < (1500 if size == 2 else (500 if size == 1 else 150)): continue
		var d := 1e9
		for i in range(0, n, 2): d = minf(d, Y.to_stand(h[i], h[i + 1]))
		if d <= 380: cand.append([pow(minf(a, 60000), 0.8) * exp(-maxf(0, d - 15) / 90), h])
	cand.sort_custom(func(a, b) -> bool: return a[0] > b[0])
	for cq in cand.slice(0, 6):
		var h = cq[1]; var n: int = h.size(); var bx := []; var bA := 1e18; var x0 := 1e9; var x1 := -1e9; var z0 := 1e9; var z1 := -1e9      # the tightest box round it
		for i in range(0, n, 2):
			x0 = minf(x0, h[i]); x1 = maxf(x1, h[i]); z0 = minf(z0, h[i + 1]); z1 = maxf(z1, h[i + 1])
			var j := (i + 2) % n; var ex: float = h[j] - h[i]; var ez: float = h[j + 1] - h[i + 1]; var l := Vector2(ex, ez).length()
			if l < 6: continue
			var c := ex / l; var s := ez / l; var a0 := 1e9; var a1 := -1e9; var b0 := 1e9; var b1 := -1e9
			for k in range(0, n, 2): var a: float = h[k] * c + h[k + 1] * s; var b: float = h[k + 1] * c - h[k] * s; a0 = minf(a0, a); a1 = maxf(a1, a); b0 = minf(b0, b); b1 = maxf(b1, b)
			var A := (a1 - a0) * (b1 - b0)
			if A < bA: bA = A; bx = [c, s, a0, a1, b0, b1]
		if bx.is_empty(): continue
		Y.near_to(x0, z0, x1, z1); var c: float = bx[0]; var s: float = bx[1]; var a0: float = bx[2]; var a1: float = bx[3]; var b0: float = bx[4]; var b1: float = bx[5]; var sides: Array = []
		# which of its four sides looks at the planes
		for q in [[(a0 + a1) / 2, b0, 0.0, -1.0, a1 - a0, b1 - b0], [(a0 + a1) / 2, b1, 0.0, 1.0, a1 - a0, b1 - b0], [a0, (b0 + b1) / 2, -1.0, 0.0, b1 - b0, a1 - a0], [a1, (b0 + b1) / 2, 1.0, 0.0, b1 - b0, a1 - a0]]:
			var x: float = q[0] * c - q[1] * s; var z: float = q[0] * s + q[1] * c; var nx: float = q[2] * c - q[3] * s; var nz: float = q[2] * s + q[3] * c; var L: float = q[4]; var m := 0.0
			for e in [-0.35, 0.0, 0.35]: var X: float = x - nz * L * e + nx * 25; var Z: float = z + nx * L * e + nz * 25; m += minf(Y.to_stand(X, Z), Y.to_way(X, Z))
			sides.append({"x": x, "z": z, "nx": nx, "nz": nz, "ux": nz, "uz": -nx, "L": L, "D": q[5], "m": m / 3 + ((50 - L) * 1.5 if L < 50 else 0.0) - minf(L, 250) * 0.12})
		sides.sort_custom(func(a, b) -> bool: return a.m < b.m)
		for T in sides.slice(0, 2):
			var k := clampi(roundi(T.L / MOD), LEN[0], LEN[1])
			while k >= LEN[0]:
				var hit = null; var wide := false; var need := 108.0 if size == 2 else (84.0 if size == 1 else 40.0)
				for back in range(0, 91, 6):
					var q: Dictionary = T.duplicate(); q.x = T.x - T.nx * back; q.z = T.z - T.nz * back
					if not Y.is_free(q, k * MOD, DEEP + 16): continue
					if hit == null: hit = q
					if Y.room(q, k * MOD, need): hit = q; wide = true; break
				if hit != null: hit["wide"] = wide; hit.L = k * MOD; hit.D = clampf(T.D, 40, 64); hit["score"] = cq[0] * sqrt(k) * (1.0 if wide else 0.3); best.append(hit)
				if wide: break
				k -= 1
		if best.filter(func(b) -> bool: return b.wide).size() > 1: break
	if best.is_empty():      # no outline to go by: behind the parked planes, looking at them
		Y.lines = Y.all; var L: Array = stands.filter(func(q) -> bool: return q["in"]); L.append_array(stands.filter(func(q) -> bool: return not q["in"]))
		for q in L:
			var k := roundi((LEN[0] + LEN[1]) / 2.0)
			while k >= LEN[0] and best.is_empty():
				for off in [0.0, 40.0, -40.0, 80.0, -80.0]:
					for s in [1.0, -1.0]:
						if not best.is_empty(): continue
						var nx: float = -q.dx * s; var nz: float = -q.dz * s; var T := {"nx": nx, "nz": nz, "ux": nz, "uz": -nx, "x": q.x - nx * (q.l / 2 + 34) - nz * off, "z": q.z - nz * (q.l / 2 + 34) + nx * off}
						if Y.is_free(T, k * MOD, DEEP + 16): T["L"] = k * MOD; T["D"] = 44.0; T["score"] = 1.0; best.append(T)
				k -= 1
			if not best.is_empty(): break
	if best.is_empty(): return {}
	var T: Dictionary = best[0]
	for b in best:
		if b.score > T.score: T = b
	Y.near_to(T.x - 200, T.z - 200, T.x + 200, T.z + 200)
	# how far the paving has to reach to meet the planes
	var far := 26.0
	for a in [-0.4, -0.2, 0.0, 0.2, 0.4]:
		var b := 10.0
		while b < 170:
			var x: float = T.x + T.ux * T.L * a + T.nx * b; var z: float = T.z + T.uz * T.L * a + T.nz * b
			if Y.to_way(x, z, tw / 2) < tw / 2 or Y.to_stand(x, z) < -8: far = maxf(far, b); break
			b += 5
	T["apron"] = far; T["h"] = atan2(-T.nx, T.nz); var hl: float = T.L / 2; var u := roundf(T.L / MOD / 2 - 0.01) * MOD - hl + 7      # h: the way in, as a heading. well: where the entrance is
	if u > hl - 14: u -= MOD
	T["well"] = u; T["piers"] = []; var a := -hl + 21
	while a < hl - 12:
		var ok := absf(a - u) > 13
		for b in [6.0, 14.0, 21.0]:
			var x: float = T.x + T.ux * a + T.nx * b; var z: float = T.z + T.uz * a + T.nz * b
			if Y.to_way(x, z, tw / 2 + 4) < tw / 2 + 4 or Y.to_stand(x, z) < -6: ok = false
		if ok: T.piers.append(a)
		a += 42
	T["gates"] = []      # the stands whose noses point at it: [along, stand, out]
	for q in stands:
		var g := _loc(T, q.x, q.z)
		if q["in"] and q.dx * -T.nx + q.dz * -T.nz > 0.93 and g.y > 0 and g.y < 130 and absf(g.x) < hl - 10: T.gates.append([g.x, q, g.y])
	return T
static func _loc(T: Dictionary, x: float, z: float) -> Vector2: return Vector2((x - T.x) * T.ux + (z - T.z) * T.uz, (x - T.x) * T.nx + (z - T.z) * T.nz)
static func _hdg(dx: float, dz: float) -> float: return fposmod(rad_to_deg(atan2(dx, -dz)), 360)
static func _clear(stands: Array, ok: Callable) -> void:
	for i in range(stands.size() - 1, -1, -1):
		if ok.call(stands[i]): stands.remove_at(i)
## The yellow lines that end in front of the terminal lead to its gates: a plane can park at the end of each. web: the net of all lines
static func gates(T: Dictionary, web, stands: Array, size: int) -> int:
	var l := 80.0 if size == 2 else 62.0; var w := 64.0 if size == 2 else 48.0; var L: Array = []; var hl: float = T.L / 2
	for k in web.P.size():
		var p: Dictionary = web.P[k]
		if p.e.size() != 1: continue
		var q: Dictionary = web.P[p.e[0][0]]; var g := _loc(T, p.x, p.z); var b := g.y
		if b < 3 or b > 115 or absf(g.x) > hl - 14: continue
		var d := Vector2(p.x - q.x, p.z - q.z).length(); d = d if d > 0 else 1.0; var dx: float = (p.x - q.x) / d; var dz: float = (p.z - q.z) / d; var f: float = dx * -T.nx + dz * -T.nz
		if f < 0.94: continue
		var c := l / 2 + 7 if b > 34 else maxf(b + 24, l / 2 + 7); var t := (c - b) / maxf(0.5, f); L.append([g.x, p.x - dx * t, p.z - dz * t, dx, dz, k, [p.x, p.z] if b > c else null])      # a line that stops far out is carried on up to the building
	L.sort_custom(func(p, q) -> bool: return p[0] < q[0]); var last := -1e9; var n := 0
	for e in L:
		if e[0] - last < w * 0.8: continue
		last = e[0]; n += 1; var x: float = e[1]; var z: float = e[2]; _clear(stands, func(s) -> bool: return Vector2(s.x - x, s.z - z).length() < w * 0.75)
		var q := {"x": x, "z": z, "hdg": _hdg(e[3], e[4]), "dx": e[3], "dz": e[4], "name": "Gate %d" % n, "real": true, "w": w, "l": l, "near": 99.0, "in": true, "k": e[5], "lead": null}
		if e[6] != null: q.k = web.point(x, z); web.join(e[5], q.k); q.lead = [e[6][0], e[6][1], x, z]
		stands.append(q); T.gates.append([e[0], q, l / 2 + 7])
	T.gates = T.gates.filter(func(g) -> bool: return g[2] < l / 2 + 34 and stands.any(func(s) -> bool: return is_same(s, g[1])))
	# no lines and nobody parked there: our own row of gates, when there is room between the building and the taxiway
	if T.gates.is_empty() and size > 0 and T.apron >= l + 22:
		var c := l / 2 + 7; var m := maxi(1, floori((T.L - 40) / (w + 6)))
		_clear(stands, func(s) -> bool: var g := _loc(T, s.x, s.z); return absf(g.x) < hl + 10 and g.y > -10 and g.y < T.apron + 6)
		for i in m:
			var a := (i - (m - 1) / 2.0) * (w + 6); var P := at(T, a, -c); var t := at(T, a, -T.apron); var k: int = web.nearest(t.x, t.y, 90.0)
			if k < 0: continue
			var e: Dictionary = web.P[k]
			if _loc(T, e.x, e.z).y < c + l / 2: continue
			_clear(stands, func(s) -> bool: return Vector2(s.x - P.x, s.z - P.y).length() < w * 0.9); n += 1
			var o: int = web.point(P.x, P.y); var b := at(T, a, -(c + l / 2)); var was := o
			for q in [b, t]: var j: int = web.point(q.x, q.y); web.join(was, j); was = j
			web.join(was, k); var s := {"x": P.x, "z": P.y, "hdg": _hdg(-T.nx, -T.nz), "dx": -T.nx, "dz": -T.nz, "name": "Gate %d" % n, "real": true, "w": w, "l": l, "near": 99.0, "in": true, "k": o, "lead": [e.x, e.z, t.x, t.y, b.x, b.y, P.x, P.y]}
			stands.append(s); T.gates.append([a, s, c])
	# the entrance keeps clear of the bridges, which come down on the left of every nose
	var best := -1e9; var m0 := -hl
	while m0 < hl - 1:
		for o in [7.0, 21.0]:
			var u: float = m0 + o; var d := 99.0
			for g in T.gates: d = minf(d, minf(absf(g[0] - 19 - u), absf(g[0] - u) + 2))
			var s := minf(d, 13) * 6 - absf(u) * 0.35
			if s > best: best = s; T.well = u
		m0 += MOD
	T.piers = T.piers.filter(func(a) -> bool: return absf(a - T.well) > 9 and not T.gates.any(func(g) -> bool: return absf(g[0] - 19 - a) < 11 or absf(g[0] - a) < 7)); return n

# ---------------------------------------------------------------- what it looks like
static var skin: ShaderMaterial; static var glass: ShaderMaterial; static var word: ShaderMaterial; static var green: ShaderMaterial; static var pane: StandardMaterial3D; static var lamp: ShaderMaterial; static var pool: ShaderMaterial
static var back: StandardMaterial3D; static var font: Font
static func skins() -> void:
	if glass != null: return
	font = load("res://ui/font/barlow-700.woff2"); glass = ShaderMaterial.new(); glass.shader = load("res://shaders/glass_room.gdshader"); word = ShaderMaterial.new(); word.shader = load("res://shaders/letters.gdshader"); green = word.duplicate()
	green.set_shader_parameter("tint", Vector3(1, 1, 1)); lamp = ShaderMaterial.new(); lamp.shader = load("res://shaders/lamp.gdshader"); pool = ShaderMaterial.new(); pool.shader = load("res://shaders/pool.gdshader")
	back = StandardMaterial3D.new(); back.cull_mode = BaseMaterial3D.CULL_FRONT      # shadows are thrown by the far side of every wall, so no wall shades itself
	pane = StandardMaterial3D.new(); pane.albedo_color = Color(0.36, 0.44, 0.47, 0.16); pane.roughness = 0.04; pane.metallic_specular = 0.9; pane.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; pane.cull_mode = BaseMaterial3D.CULL_DISABLED
## how dark it is: 0 by day, 1 at night
static func set_dark(k: float) -> void:
	if glass == null: return
	if skin != null: skin.set_shader_parameter("u_wash", Vector3(2.5, 1.95, 1.25) * k)
	pool.set_shader_parameter("tint", Vector3(0.15, 0.125, 0.085) * k)

static func _word(t: String, h: float, wide: float, mat: Material) -> Array:      # [mesh, how wide, how high]: letters a hand thick, middle at 0
	var m := TextMesh.new(); m.font = font; m.text = t; m.font_size = 64; m.pixel_size = h * 0.72 / 45.0 * 0.95; m.depth = minf(0.24, h * 0.12); m.curve_step = 3.0; var b := m.get_aabb(); var k := minf(1.0, wide / maxf(b.size.x, 0.01)); var mi := MeshInstance3D.new(); mi.mesh = m; mi.material_override = mat; mi.scale = Vector3(k, k, 1); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return [mi, b.size.x * k, h * k]
## the lists of corners (on a helper thread). gives what make() needs
static func plan(T: Dictionary, name: String, code: String, key: String) -> Dictionary: return Arch.shell(T.L, T.D, name, code, T.well, T.piers, key)
## the real things, in a group of their own: x along the front, z out over the apron, y from the floor of the hall
static func make(o: Dictionary, T: Dictionary) -> Node3D:
	skins()
	if skin == null: skin = Airport.surface().duplicate(); skin.set_shader_parameter("curve", 1.0)
	var g := Node3D.new(); var A = o.A; var add := func(mesh: Mesh, mat: Material, cast: bool, end := 9000.0) -> void: var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.material_override = mat; mi.visibility_range_end = end; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; g.add_child(mi)
	for q in o.signs:      # the name, standing free on the edge of the roof on both sides, and the words over the doors
		var hh: float = q.h; var s: float = q.s; var w := _word(q.text, hh, q.wide, word if q.roof else green); var mi: MeshInstance3D = w[0]; var hk: float = w[2]
		if q.roof:
			var y: float = q.edge + 0.35 + hk * 0.62 + q.more; mi.position = Vector3(0, y, q.z); var y0: float = y - hk * 0.5; var ww: float = w[1]; var z: float = q.z
			for e in [0.1, 0.72]: A.box("steel", 0x5b6468, ww + 0.4, 0.09, 0.09, 0, y0 + hk * e, z - s * 0.34)
			var n := maxi(2, roundi(ww / 3.5))
			for i in n + 1: var x := -ww / 2 + ww * i / n; A.bar("steel", 0x5b6468, Vector3(x, q.edge - 0.1, z - s * 0.36), Vector3(x, y0 + hk * 0.8, z - s * 0.36), 0.05, 0.05, 6); A.bar("steel", 0x5b6468, Vector3(x, q.edge - 0.1, z - s * 1.9), Vector3(x, y0 + hk * 0.6, z - s * 0.36), 0.035, 0.035, 6)
		else: mi.position = q.at; mi.visibility_range_end = 700.0
		mi.rotation.y = 0.0 if s > 0 else PI; g.add_child(mi)
	var L: Dictionary = A.meshes(); glass.set_shader_parameter("curve", 1.0)
	for k in L: add.call(L[k], {"shell": skin, "pane": WebMat.of(pane), "lamp": lamp}.get(k, skin), false, 9000.0 if k == "shell" else 1500.0)
	if L.has("shell"): add.call(L.shell, back, true, 1500.0); (g.get_child(g.get_child_count() - 1) as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	for m in o.W.meshes().values(): add.call(m, glass, false); g.set_meta("panes", g.get_child(g.get_child_count() - 1))
	for m in o.W0.meshes().values(): add.call(m, glass, false)
	# light on the paving in front of it and behind it after dark
	for q in [[30.0, 64.0, 0.0], [-T.D - 16, 36.0, PI]]: var pm := PlaneMesh.new(); pm.size = Vector2(T.L + 70, q[1]); add.call(pm, pool, false, 3000.0); var mi: MeshInstance3D = g.get_child(g.get_child_count() - 1); mi.position = Vector3(0, -UP + 0.06, q[0]); mi.rotation.y = q[2]
	return g

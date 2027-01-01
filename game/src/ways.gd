extends Node3D
## The taxi lines of an airport as a web you can find a way through, and the green line that shows the way (stands.js).
const World := preload("res://src/world.gd")
var webs := {}                    # airport number -> its web
var path: Array = []              # the green line now: Vector2 points in the world (x, z); empty = none
var mesh: MeshInstance3D; var mat: ShaderMaterial

# ---------------------------------------------------------------- the web
class Web:
	var P: Array = []             # every point: {x, z, e: [[other point, length], ...]}
	var grid := {}                # squares of 24 m -> the points in them, so a big airport's web is quick to search
	const S := 24.0
	func _around(x: float, z: float, r: float) -> Array:      # [[point, distance], ...] within r
		var out: Array = []; var n := ceili(r / S); var i0 := floori(x / S); var j0 := floori(z / S)
		for i in range(i0 - n, i0 + n + 1):
			for j in range(j0 - n, j0 + n + 1):
				for k in grid.get(i * 1000003 + j, []):
					var d := Vector2(P[k].x - x, P[k].z - z).length()
					if d <= r: out.append([k, d])
		return out
	func point(x: float, z: float, snap := 2.5) -> int:
		var b := -1; var bd := snap
		for q in _around(x, z, snap):
			if q[1] < bd: bd = q[1]; b = q[0]
		if b >= 0: return b
		P.append({"x": x, "z": z, "e": []}); var c := floori(x / S) * 1000003 + floori(z / S)
		if not grid.has(c): grid[c] = []
		grid[c].append(P.size() - 1); return P.size() - 1
	func join(a: int, b: int, w := 1.0) -> void:
		if a == b: return
		for e in P[a].e:
			if e[0] == b: return
		var l := Vector2(P[a].x - P[b].x, P[a].z - P[b].z).length() * w; P[a].e.append([b, l]); P[b].e.append([a, l])
	## a line through these points [x, z, x, z ...], cut into pieces of about 40 m
	func line(t, w := 1.0) -> int:
		var was := -1; var i := 0
		while i < t.size():
			if was < 0: was = point(t[i], t[i + 1]); i += 2; continue
			var ax: float = t[i - 2]; var az: float = t[i - 1]; var l := Vector2(t[i] - ax, t[i + 1] - az).length(); var n := maxi(1, roundi(l / 40.0))
			for k in range(1, n + 1):
				var j := point(ax + (t[i] - ax) * k / n, az + (t[i + 1] - az) * k / n); join(was, j, w); was = j
			i += 2
		return was
	func nearest(x: float, z: float, r := 400.0, ok := Callable()) -> int:
		var b := -1; var bd := 1e9; var q := 40.0
		while b < 0:
			for e in _around(x, z, minf(q, r)):
				if e[1] < bd and (not ok.is_valid() or ok.call(P[e[0]])): bd = e[1]; b = e[0]
			if q >= r: break
			q *= 2
		return b
	## a line that stops just beside another one belongs to it
	func knit(r := 30.0) -> void:
		for k in P.size():
			if P[k].e.size() > 1: continue
			var mine := {k: true}
			for e in P[k].e:
				mine[e[0]] = true
				for f in P[e[0]].e: mine[f[0]] = true
			var b := -1; var bd := r
			for e in _around(P[k].x, P[k].z, r):
				if not mine.has(e[0]) and e[1] < bd: bd = e[1]; b = e[0]
			if b >= 0: join(k, b, 1.0)
	## the shortest way from one point to another: [Vector2 ...], or empty
	func way(from: int, to: int) -> Array:
		var n := P.size(); var D := PackedFloat64Array(); D.resize(n); D.fill(1e18); var W := PackedInt32Array(); W.resize(n); W.fill(-1); var H: Array = [[0.0, from]]; D[from] = 0.0
		while not H.is_empty():
			var top: Array = H[0]; var last: Array = H.pop_back()
			if not H.is_empty():
				H[0] = last; var i := 0
				while true:
					var c := i * 2 + 1
					if c >= H.size(): break
					if c + 1 < H.size() and H[c + 1][0] < H[c][0]: c += 1
					if H[i][0] <= H[c][0]: break
					var sw = H[c]; H[c] = H[i]; H[i] = sw; i = c
			var d: float = top[0]; var a: int = top[1]
			if a == to: break
			if d > D[a]: continue
			for e in P[a].e:
				if d + e[1] < D[e[0]]:
					D[e[0]] = d + e[1]; W[e[0]] = a; H.append([d + e[1], e[0]]); var i := H.size() - 1
					while i > 0:
						var pr := (i - 1) >> 1
						if H[pr][0] <= H[i][0]: break
						var sw = H[pr]; H[pr] = H[i]; H[i] = sw; i = pr
		if D[to] > 1e17: return []
		var out := []; var k := to
		while k >= 0: out.append(Vector2(P[k].x, P[k].z)); k = W[k]
		out.reverse(); return out

func web_of(i: int) -> Web:
	if webs.has(i): return webs[i]
	var a: Dictionary = World.AIRPORTS[i]; var w := Web.new()
	var line := func(q: Array, wt := 1.0) -> void:
		var t := []; var k := 0
		while k < q.size(): t.append(a.x + a.dx * q[k] - a.dz * q[k + 1]); t.append(a.z + a.dz * q[k] + a.dx * q[k + 1]); k += 2
		w.line(t, wt)
	if i == 0:
		line.call([-1775.0, 200.0, 1775.0, 200.0])
		for al in [-1750.0, -900.0, 0.0, 900.0, 1750.0]: line.call([al, 200.0, al, 0.0])
		line.call([-100.0, 262.0, 700.0, 262.0])
		for al in [-100.0, 80.0, 300.0, 520.0, 700.0]: line.call([al, 262.0, al, 200.0])
		for q in World.PAVED:
			if q[0] == 0 and q[2] > 270 and q[3] < 500:
				var al: float = q[1]; var ac: float = q[2]; var l: float = q[3]; var d: float = q[4]
				line.call([al - l / 2 + 10, ac - d / 2 + 16, al + l / 2 - 10, ac - d / 2 + 16]); line.call([al, ac - d / 2 + 16, al, 200.0]); line.call([al - l / 2 + 40, ac - d / 2 + 16, al - l / 2 + 40, 200.0])
	else: line.call([-300.0, 46.0, 130.0, 46.0]); line.call([120.0, 46.0, 120.0, 0.0])
	line.call([-a.len / 2, 0.0, a.len / 2, 0.0], 1.8)      # runways belong to the web too, but rolling along one costs more
	w.knit(24.0); webs[i] = w; return w

## the way from here to the start of a runway end, or to a stand: [Vector2 ...], or empty
func way(i: int, x: float, z: float, to: Vector2) -> Array:
	var a: Dictionary = World.AIRPORTS[i]
	if a.has("real"):      # a real airport: its web is in its own metres
		var R: Dictionary = a.real
		if not R.has("web") or R.web == null: return []
		var wr: Web = R.web; var x0: float = (x - R.ox) / R.sc; var z0: float = (z - R.oz) / R.sc; var x1: float = (to.x - R.ox) / R.sc; var z1: float = (to.y - R.oz) / R.sc; var f0 := wr.nearest(x0, z0, 700.0); var t0 := wr.nearest(x1, z1, 900.0)
		if f0 < 0 or t0 < 0: return []
		var L0 := wr.way(f0, t0)
		if L0.is_empty(): return []
		L0.append(Vector2(x1, z1)); return L0.map(func(q) -> Vector2: return Vector2(R.ox + q.x * R.sc, R.oz + q.y * R.sc))
	var w := web_of(i); var f := w.nearest(x, z, 700.0); var t := w.nearest(to.x, to.y, 900.0)
	if f < 0 or t < 0: return []
	var L := w.way(f, t)
	if L.is_empty(): return []
	L.append(to); return L
## take the corners off a path
static func round_off(L: Array, times := 3) -> Array:
	for _t in times:
		var o := [L[0]]
		for i in L.size() - 1:
			var a: Vector2 = L[i]; var b: Vector2 = L[i + 1]; var q := minf(0.25, 26.0 / maxf(1.0, a.distance_to(b)))
			if i > 0: o.append(a + (b - a) * q)
			if i < L.size() - 2: o.append(b - (b - a) * q)
		o.append(L[L.size() - 1]); L = o
	return L

# ---------------------------------------------------------------- the green line
func _ready() -> void:
	mat = ShaderMaterial.new(); mat.shader = preload("res://shaders/greenline.gdshader"); mat.render_priority = 2
	mesh = MeshInstance3D.new(); mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mesh.extra_cull_margin = 16000.0; add_child(mesh)
func hide_line() -> void: mesh.mesh = null; path = []
func see(v: bool) -> void: mesh.visible = v
func show_line(L: Array, w := 0.5) -> void:
	hide_line()
	if L.size() < 2: return
	path = round_off(L); var pts := [path[0]]; const STEP := 12.0
	for i in range(1, path.size()):
		var a: Vector2 = path[i - 1]; var b: Vector2 = path[i]; var n := maxi(1, ceili(a.distance_to(b) / STEP))
		for k in range(1, n + 1): pts.append(a + (b - a) * k / n)
	var o: Vector2 = pts[0]; var V := PackedVector3Array(); var U := PackedVector2Array(); var I := PackedInt32Array()
	for i in pts.size():
		var a: Vector2 = pts[maxi(0, i - 1)]; var b: Vector2 = pts[mini(pts.size() - 1, i + 1)]; var d := b - a; var l := d.length(); d = d / l if l > 0 else Vector2(1, 0)
		for sg in [-1.0, 1.0]:
			var x: float = pts[i].x - d.y * sg * w / 2; var z: float = pts[i].y + d.x * sg * w / 2; V.append(Vector3(x - o.x, World.height(x, z) + 0.09, z - o.y)); U.append(Vector2(-d.y * sg * w / 2, d.x * sg * w / 2))
		if i > 0: var n := i * 2; I.append_array([n - 2, n - 1, n, n - 1, n + 1, n])
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = V; arr[Mesh.ARRAY_TEX_UV] = U; arr[Mesh.ARRAY_INDEX] = I
	var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); am.surface_set_material(0, mat); mesh.mesh = am; mesh.position = Vector3(o.x, 0, o.y)
## how far a spot is from the line, how much of the line is left from there, and which way it goes there (ahead: metres further on)
func along(x: float, z: float, ahead := 0.0) -> Dictionary:
	if path.is_empty(): return {}
	var bd := 1e9; var bi := 1; var bt := 0.0; var me := Vector2(x, z)
	for i in range(1, path.size()):
		var a: Vector2 = path[i - 1]; var e: Vector2 = path[i] - a; var l2 := e.length_squared(); if l2 == 0: l2 = 1.0
		var t := clampf((me - a).dot(e) / l2, 0, 1); var d := (a + e * t).distance_to(me)
		if d < bd: bd = d; bi = i; bt = t
	var left := 0.0
	for i in range(bi, path.size()):
		var l := (path[i] as Vector2).distance_to(path[i - 1]); left += l * (1 - bt) if i == bi else l
	var i := bi; var t := bt; var go := ahead
	while true:
		var l := (path[i] as Vector2).distance_to(path[i - 1]); var r := l * (1 - t)
		if go <= r or i == path.size() - 1: t = minf(1.0, t + go / (l if l > 0 else 1.0)); break
		go -= r; i += 1; t = 0.0
	var a: Vector2 = path[i - 1]; var b: Vector2 = path[i]; var p := a + (b - a) * t
	return {"d": bd, "left": left, "x": p.x, "z": p.y, "hdg": fposmod(rad_to_deg(atan2(b.x - a.x, -(b.y - a.y))) + 360.0, 360.0)}

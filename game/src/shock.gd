extends Node3D
## What a fast plane does to the world, and to whoever stands in it (shock.js).
## 1. Sound takes its time: every plane leaves a trail of moments; a moment is heard when its sound has reached your ears. A plane that outruns its own sound is silent until its cone sweeps over you.
## 2. The bang itself: the eyes snap shut, the head goes down, the ears go dull, dust and grass fly past.
## 3. Low over water the surface is torn open, low over dry land the earth is ripped up, in two walls behind the plane.
const World := preload("res://src/world.gd")
const Phys := preload("res://src/phys.gd")
const SPEED := 338.0; const BELLY := {"airliner": 3.4, "fighter": 0.9, "prop": 0.7}; const N := 96
class Tear:      # the torn water and the walls of dust: one fixed net, bent by a small table of the places the plane was
	var o: MeshInstance3D; var img: Image; var tex: ImageTexture; var mat: ShaderMaterial; var first := 0; var n := 0; var run := randf() * 500; var last = null; var live := 0.0; var dirty := false; var all: Array = []; static var net: ArrayMesh
	static func mesh() -> ArrayMesh:
		if net != null: return net
		var C: Array = []
		for u in [-1.0, -0.8, -0.5, 0.0, 0.5, 0.8, 1.0]: C.append(Vector3(u, 0, 0))
		for k in [1.0, 1.25]: for s in [-1.0, 1.0]: for v in [0.0, 0.18, 0.4, 0.68, 1.0]: C.append(Vector3(s, v, k))
		for s in [-1.0, 1.0]: C.append(Vector3(s, 0, 2)); C.append(Vector3(s, 1, 2))
		var M := C.size(); var V := PackedVector3Array(); var U := PackedVector2Array(); var I := PackedInt32Array()
		for i in N: for c in C: V.append(c); U.append(Vector2(i, 0))
		for i in N - 1:
			for j in M - 1:
				if C[j].z == C[j + 1].z and (C[j].z == 0 or C[j].x == C[j + 1].x): var a := i * M + j; var b := a + M; I.append_array(PackedInt32Array([a, b, a + 1, a + 1, b, b + 1]))
		var A := []; A.resize(Mesh.ARRAY_MAX); A[Mesh.ARRAY_VERTEX] = V; A[Mesh.ARRAY_TEX_UV] = U; A[Mesh.ARRAY_INDEX] = I; net = ArrayMesh.new(); net.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, A); return net
	func _init(at: Node3D) -> void:
		img = Image.create_empty(3, N, false, Image.FORMAT_RGBAF); tex = ImageTexture.create_from_image(img); mat = ShaderMaterial.new(); mat.shader = load("res://shaders/torn.gdshader"); mat.set_shader_parameter("u_rows", tex); mat.set_shader_parameter("u_detail", load("res://tex/detail.webp")); mat.render_priority = 8
		o = MeshInstance3D.new(); o.mesh = mesh(); o.material_override = mat; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; o.custom_aabb = AABB(Vector3(-1e6, -1e5, -1e6), Vector3(2e6, 2e5, 2e6)); o.visible = false; at.add_child(o); all.resize(N)
	func _put(i: int, p: Array) -> void: all[i] = p; img.set_pixel(0, i, Color(p[0], p[1], p[2], p[3])); img.set_pixel(1, i, Color(p[4], p[5], p[6], p[7])); img.set_pixel(2, i, Color(p[8], p[9], p[10], p[11])); dirty = true
	func _more(p: Array) -> void:
		if n == N: first = (first + 1) % N; n -= 1
		_put((first + n) % N, p); n += 1
	## one more place under the plane. The newest one moves with it until the next is due
	func lay(p: Vector3, l: Vector2, k: float, kind: float, w0: float, V: float, sup: float, t: float) -> void:
		if k < 0.03 and live < 0.03: last = null; return
		if last != null and Vector2(p.x - last.x, p.z - last.z).length() > 160: last = null
		var row := func(k2: float, r: float, s2: float) -> Array: return [p.x, p.y, p.z, t, l.x, l.y, k2, kind, w0, V, r, s2]
		if last == null:
			if n > 0: _more(row.call(0.0, run, 0.0))
			last = p; _more(row.call(0.0, run, sup)); _more(row.call(k, run, sup)); live = k; return
		var d := Vector2(p.x - last.x, p.z - last.z).length(); _put((first + n - 1) % N, row.call(k, run + d, sup))
		if d > maxf(3.5, V * 0.055):
			run += d
			if run > 4000: run -= 4000
			last = p; _more(row.call(k, run, sup))
		live = k
	func end() -> void: live = 0; last = null
	func draw(t: float) -> void:
		while n > 0 and t - all[first][3] > 9: first = (first + 1) % N; n -= 1
		o.visible = n >= 2
		if n < 2:
			if last == null: n = 0
			return
		if dirty: tex.update(img); dirty = false
		mat.set_shader_parameter("u_t", t); mat.set_shader_parameter("u_first", first); mat.set_shader_parameter("u_n", n)
	func shift(by: Vector2) -> void:
		for i in n: var q := (first + i) % N; all[q][0] += by.x; all[q][2] += by.y; _put(q, all[q])
		if last != null: last.x += by.x; last.z += by.y
class Trail:
	var L: Array = []; var ep := 0; var sup := false; var hit := {}; var next := 0.0; var tear: Tear = null; var seen := 0.0; var P: Dictionary; var V := 0.0; var mach := 0.0; var pf := 0.0; var k := 0.0
var m; var trails := {}; var t := 0.0; var hush := 0.0; var kick := 0.0; var kt := 9.0; var dir := Vector3.ZERO; var lid := 0.0; var lid_t := 9.0; var grit := 0.0; var rumble := 0.0; var log: Array = []; var low1 := 0.0; var red := 0.0; var strain := 0.0; var bt := 0.0; var body := [0.0, 0.0, 0.0]; var last_bang := -9.0; var ear := Vector3.ZERO; var old := Vector3(1e9, 0, 0); var cam_id := ""; var eyes: ColorRect; var em: ShaderMaterial
static func _sm(a: float, b: float, x: float) -> float: var q := clampf((x - a) / (b - a), 0, 1); return q * q * (3 - 2 * q)
static func _rs() -> float: return randf() * 2 - 1
func setup(main, under: CanvasLayer) -> void:
	m = main; eyes = ColorRect.new(); eyes.set_anchors_preset(Control.PRESET_FULL_RECT); eyes.mouse_filter = Control.MOUSE_FILTER_IGNORE; em = ShaderMaterial.new(); em.shader = load("res://shaders/eyes.gdshader"); eyes.material = em; eyes.visible = false; under.add_child(eyes); under.move_child(eyes, 0)
func clear() -> void:
	for T in trails.values(): T.L.clear(); T.hit.clear(); T.sup = false; if T.tear != null: T.tear.end(); T.tear.n = 0
	kick = 0; lid = 0; low1 = 0; red = 0; strain = 0; body = [0.0, 0.0, 0.0]
func move(by: Vector2) -> void:      # the middle of the flat map moved
	old.x += by.x; old.z += by.y
	for T in trails.values():
		for q in T.L: q[1] += by.x; q[3] += by.y
		if T.tear != null: T.tear.shift(by)
func _trail(k: String) -> Trail:
	if not trails.has(k): trails[k] = Trail.new()
	return trails[k]
func _mark(T: Trail, P: Dictionary, p: Vector3, vel: Vector3, thr: float, burn: float, dt: float) -> void:
	var V := vel.length(); var mach := V / Phys.air(p.y)[2]; var sup: bool = mach >= 1 and P.kind != "prop"; T.P = P; T.V = V; T.mach = mach
	if sup and not T.sup:
		T.ep += 1; T.next = 0
		if T.L.is_empty(): T.hit[T.ep] = 2      # first seen when it was already that fast (started up there): its bang is long past
	T.sup = sup; T.next -= dt; var L := T.L
	if not L.is_empty() and Vector3(p.x - L[-1][1], p.y - L[-1][2], p.z - L[-1][3]).length() > 400 + V * 0.6:
		L.clear(); T.hit.clear()
		if sup: T.hit[T.ep] = 2
		if T.tear != null: T.tear.end()
	if T.next <= 0 or L.is_empty():
		T.next = 0.05 if V > 180 else 0.12; L.append([t, p.x, p.y, p.z, thr, burn, T.ep if sup else 0, V])
		if L.size() > 900: T.L = L.slice(100)
		while not T.L.is_empty() and t - T.L[0][0] > 60: T.L.pop_front()
## what of it reaches these ears right now: [the moment, how far, the next one] or []
func _listen(T: Trail, me: bool) -> Dictionary:
	var L := T.L; var now: Array = []; var best := {}; var open := false; var i := L.size() - 1
	while i >= 0:
		var q: Array = L[i]; var d := Vector3(q[1] - ear.x, q[2] - ear.y, q[3] - ear.z).length(); var a: float = q[0] + d / SPEED - t
		if a <= 0 and now.is_empty(): now = [q, d, L[i + 1] if i + 1 < L.size() else null]
		if q[6] > 0 and (not best.has(q[6]) or a < best[q[6]][0]): best[q[6]] = [a, q, d]
		if not now.is_empty() and L[0][6] == 0 and best.is_empty() and not T.sup: break
		i -= 1
	if T.sup and not L.is_empty(): var q: Array = L[-1]; open = Vector3(q[1] - ear.x, q[2] - ear.y, q[3] - ear.z).length() > 6 and not (best.has(T.ep) and best[T.ep][0] <= 0)
	for k in best:
		var b: Array = best[k]
		if b[0] > 0:      # the edge of the cone trembles over a camera that flies along: that is one bang, not a hundred. A friend's cone may sweep over you again when it has really been away
			if not (me and not m.crew.on) and (b[0] > 1.5 or not T.hit.has(k)) and T.hit.get(k, 0) != 2: T.hit[k] = 0
		elif T.hit.get(k, 0) == 0:
			T.hit[k] = 1
			if b[0] > -0.18 and not (me and m.cams.inside()): bang(T.P, b[1], b[2], me)
	for k in T.hit.keys(): if not best.has(k) and k != T.ep: T.hit.erase(k)
	return {"now": now, "quiet": open}
## the pilot under g: grey, then a tunnel; a fighter pilot strains against it and pants, but does not pass out
func _heavy(dt: float) -> void:
	var s = m.s; var g: float = 1.0 if s.wheels_down > 0 or s.crashed != "" else s.g; var ft: bool = m.P.kind == "fighter"; var a := 5.2 if ft else 3.4; var b := 9.4 if ft else 6.2; var want := clampf((g - a) / (b - a), 0, 1.1); var w2 := clampf((-0.9 - g) / 2.4, 0, 1); bt += dt * (0.32 + 0.22 * strain); low1 += (want - low1) * (1 - exp(-dt / (1.9 if want > low1 else 1.5))); red += (w2 - red) * (1 - exp(-dt / (1.1 if w2 > red else 1.8)))
	var work := clampf((g - 3) / 4, 0, 1); strain += (maxf(work, low1) - strain) * (1 - exp(-dt / (0.7 if work > strain else 5.0))); var puff := 0.05 * low1 * sin(bt * TAU); var on := 1.0 if m.view == "pilot" else 0.0; body[0] = on * _sm(0.05, 0.62, low1 + puff); body[1] = on * minf(0.88, _sm(0.30, 1.1, low1 + puff * 1.6) * 1.05); body[2] = on * _sm(0.05, 0.95, red) * 0.85
	if on > 0 and low1 > 0.45: m.sound.ring = maxf(m.sound.ring, (low1 - 0.45) * 0.55)
func bang(P: Dictionary, q: Array, d: float, me: bool) -> void:
	if t - last_bang < 0.8: return
	last_bang = t; var k := minf(1.3, (1.2 if P.kind == "airliner" else 0.95) * pow(110 / maxf(d, 60), 0.62)); var foot: bool = m.crew.on; var follow := me and not foot; var f := Vector3(q[1] - ear.x, q[2] - ear.y, q[3] - ear.z).normalized(); var B: Basis = m.cam.global_transform.basis; var pan := clampf(f.dot(B.x), -1, 1); var face := f.dot(-B.z); var hood := 0.3 if m.cams.inside() and not foot else 1.0; var K := k * hood
	m.sound.blast(clampf(1.15 * pow(k, 0.55), 0, 1.2) * (0.55 if hood < 1 else 1.0) * (0.8 if follow else 1.0), pan * 0.8, 16000 * exp(-d / 1900) + 170, 0.035 + P.length / q[7] + 0.03 * pow(d / 300, 0.4))
	if K > 0.4: m.sound.ring = maxf(m.sound.ring, _sm(0.4, 1, K) * (0.4 if follow else 1.0))
	log.append({"t": t, "k": k, "d": d, "pan": pan})
	if log.size() > 20: log.pop_front()
	if K < 0.05: return
	kick = maxf(kick, K * (0.45 if follow else 1.0)); kt = 0; dir = Vector3(-f.x, -minf(0.2, f.y), -f.z)
	if foot and K > 0.2:
		lid = clampf(0.75 + 0.6 * K if face > 0.15 else 0.35 + 0.65 * K, 0, 1); lid_t = 0
		if K > 0.5 and m.weather.wet_now < 0.35: grit = 0.5 * K
	if foot and K > 0.3: Input.vibrate_handheld(int(80 + 160 * K))
	# the wind of it: dust and straw fly past, away from where it came
	var low := ear.y - maxf(0, World.height(ear.x, ear.z))
	if low > 14 or K < 0.14: return
	var l := maxf(1e-4, Vector2(f.x, f.z).length()); var wx := -f.x / l; var wz := -f.z / l; m.sound.gust(K); var water := World.is_water(ear.x, ear.z); var hard: bool = World.paved(ear.x, ear.z); var c := [0.93, 0.97, 1.0] if water or m.weather.wet_now > 0.35 else ([0.70, 0.65, 0.57] if hard else [0.50, 0.40, 0.27])
	for i in int(26 + 50 * K): var a := randf() * TAU; var R := 2 + randf() * 30; var x := ear.x + cos(a) * R - wx * 16; var z := ear.z + sin(a) * R - wz * 16; var u := (12 + 26 * randf()) * K; m.fx.puff({"x": x, "y": maxf(0, World.height(x, z)) + 0.15 + randf() * 0.4, "z": z, "vx": wx * u + _rs() * 2, "vy": 0.6 + randf() * 1.8, "vz": wz * u + _rs() * 2, "s": 0.3 + randf() * 0.6, "gr": 2.8 + randf() * 3, "life": 1.2 + randf() * 2, "c": c, "a": (0.44 if hard else 0.56) * minf(1, K + 0.25), "up": 0.3, "drag": 1.2})
	if not hard and not water:
		for i in int(30 * K): var x := ear.x + _rs() * 9 - wx * 5; var z := ear.z + _rs() * 9 - wz * 5; var u := 8 + 14 * randf(); m.fx.puff({"x": x, "y": maxf(0, World.height(x, z)) + 0.2 + randf(), "z": z, "vx": wx * u, "vy": 1.5 + randf() * 3, "vz": wz * u, "s": 0.02 + randf() * 0.03, "gr": 0.01, "life": 1 + randf(), "c": [0.20, 0.17, 0.08] if randf() < 0.5 else [0.28, 0.27, 0.10], "a": 0.95, "up": -5.0, "drag": 0.7})
## how hard the air under a plane hits the ground, 0 to about 1.3. h: metres under the belly
static func press(P: Dictionary, V: float, h: float, mach: float) -> float: var R: float = P.span * 0.15; var load_ := minf(1.15, pow(P.mass * 9.81 / P.S / 4500.0, 0.7)); return _sm(3.2, 20, 1.25 * V * pow(R / (maxf(h, 0.2) + R), 2) * load_) * (1 + 0.35 * _sm(0.96, 1.03, mach))
func _tear(T: Trail, P: Dictionary, p: Vector3, vel: Vector3, wheels: bool, dt: float) -> float:
	var h: float = p.y - World.height(p.x, p.z) - (P.gearH if wheels else BELLY.get(P.kind, 1.0)); var V := Vector2(vel.x, vel.z).length(); var k := 0.0 if V < 22 or h > P.span * 1.6 + 20 else press(P, V, h, T.mach)
	if k > 0.02:
		var water := World.is_water(p.x, p.z); var hard: bool = not water and World.paved(p.x, p.z); var wet: bool = m.weather.wet_now > 0.35; var snow: bool = m.weather.snow_now > 0.4; var kind := 0.0 if water else (3.0 if snow and not hard else (2.0 if wet else 1.0)); k *= 1.0 if water else (((0.5 if wheels else 0.7) if wet else 0.10) if hard else (0.35 if wet else (0.6 if wheels else 1.0))); k *= 0.92 + 0.16 * randf()
		if k > 0.03:
			if T.tear == null: T.tear = Tear.new(self)
			var l := maxf(V, 1); var bk: float = P.length * 0.12; var x := p.x - vel.x / l * bk; var z := p.z - vel.z / l * bk; T.tear.lay(Vector3(x, maxf(0, World.height(x, z)), z), Vector2(-vel.z / l, vel.x / l), minf(1.35, k), kind, P.span * 0.30 + 1.8, V, _sm(0.97, 1.04, T.mach), t)
			T.pf += dt * (6 + 26 * k); var big: float = minf(2.6, 0.6 + P.span * 0.035)
			while T.pf > 1:      # loose mist over the walls, and drops that fly ahead of them
				T.pf -= 1; var u := 1.0 if randf() > 0.5 else -1.0; var b: float = P.length * (0.4 + randf() * 1.6); var w: float = (P.span * 0.24 + 1.5) * (0.7 + randf() * 0.6); var X := p.x - vel.x / l * b - vel.z / l * u * w; var Z := p.z - vel.z / l * b + vel.x / l * u * w; var Y := maxf(0, World.height(X, Z))
				if kind != 1 and randf() < 0.45: m.fx.puff({"x": X, "y": Y + 0.3, "z": Z, "vx": vel.x * 0.18 - vel.z / l * u * 6 + _rs() * 3, "vy": 5 + randf() * 9 * k, "vz": vel.z * 0.18 + vel.x / l * u * 6 + _rs() * 3, "s": 0.05 + randf() * 0.10 * big, "gr": 0.05, "life": 1.1 + randf() * 0.6, "c": [1.1, 1.14, 1.18], "a": 0.7, "up": -9.5, "drag": 0.5})
				else: m.fx.puff({"x": X, "y": Y + 0.5, "z": Z, "vx": vel.x * 0.10 - vel.z / l * u * 3 + _rs(), "vy": 1.4 + randf() * 3.4 * k, "vz": vel.z * 0.10 + vel.x / l * u * 3 + _rs(), "s": (0.7 + randf() * 0.7) * big, "gr": (2 + randf() * 2) * big, "life": 1.3 + randf() * 1.6, "c": [0.52, 0.42, 0.28] if kind == 1 else [0.95, 0.98, 1.02], "a": (0.24 if kind == 1 else 0.17) * minf(1, k + 0.3), "up": 0.5 if kind == 1 else -0.4, "drag": 1.0})
			return k
	if T.tear != null: T.tear.end()
	return 0.0
func step(dt: float) -> void:
	if dt <= 0: return
	t += dt; var s = m.s; ear = m.cam.global_position
	if m.cams.cur != cam_id or ear.distance_to(old) > 60 + s.ias * 0.4:
		cam_id = m.cams.cur
		for T in trails.values(): for q in T.L: if q[6] > 0: T.hit[q[6]] = 1
	old = ear; var T0 := _trail("me"); T0.seen = t; var p := Vector3(s.p[0], s.p[1], s.p[2]); var v := Vector3(s.v[0], s.v[1], s.v[2])
	if s.crashed == "": _mark(T0, m.P, p, v, s.thr * m.sys.run, s.burner, dt); rumble = _tear(T0, m.P, p, v, s.wheels_down > 0, dt)
	elif T0.tear != null: T0.tear.end()
	_heavy(dt); var M0 := _listen(T0, true); hush += ((1.0 if M0.quiet and not m.cams.inside() and (m.crew.on or ear.distance_to(Vector3(m.s.p[0], m.s.p[1], m.s.p[2])) > 150) else 0.0) - hush) * (1 - exp(-dt * 12)); var heard: Array = []; var right: Vector3 = m.cam.global_transform.basis.x
	for id in m.net.peers:
		var d = m.net.peers[id]
		if not m.friends.others.has(id) or d.far or d.rd != 0 or d.down: continue
		var o: Dictionary = m.friends.others[id]; var Q := _trail(id); var ve := Vector3(d.f[3], d.f[4], d.f[5]); var pp: Vector3 = o.model.position; Q.seen = t; _mark(Q, o.P, pp, ve, d.thr, d.c[5], dt); _tear(Q, o.P, pp, ve, pp.y - World.height(pp.x, pp.z) < o.P.gearH + 0.5, dt); var R := _listen(Q, false)
		if not R.now.is_empty():
			var q: Array = R.now[0]; var D: float = R.now[1]; var n = R.now[2]; var rate := 1.0; var f := Vector3(q[1] - ear.x, q[2] - ear.y, q[3] - ear.z).normalized()
			if n != null: var D2 := Vector3(n[1] - ear.x, n[2] - ear.y, n[3] - ear.z).length(); rate = clampf((n[0] - q[0]) / maxf((n[0] - q[0]) + (D2 - D) / SPEED, 0.004), 0.55, 1.9)
			heard.append({"id": id, "P": o.P, "d": D, "rate": rate, "pan": clampf(f.dot(right), -1, 1) * 0.8, "thr": q[4], "burn": q[5]})
	m.sound.others(heard, 0.14 if m.cams.inside() else 1.0, dt)
	for k in trails.keys():
		var Q: Trail = trails[k]
		if t - Q.seen > 3:
			if Q.tear != null: Q.tear.o.queue_free()
			trails.erase(k)
		elif Q.tear != null: Q.tear.draw(t)
## the head and the eyes, after every camera has found its place
func eye(dt: float, cam: Camera3D) -> void:
	kt += dt; lid_t += dt; grit *= exp(-dt * 1.1); var foot: bool = m.crew.on; var e := Vector3.ZERO
	if kick > 0.004:
		var E := kick * exp(-kt * 2.6); var E1 := kick * exp(-kt * 7); var w := kt * 61; var hit := minf(1, kt / 0.03) * exp(-kt * 5) * kick; cam.position.x += dir.x * hit * 0.38; cam.position.z += dir.z * hit * 0.38
		if foot: cam.position.y -= 0.20 * _sm(0, 0.12, kt) * exp(-kt * 1.9) * minf(1, kick * 1.3)
		var n := func(i: int) -> float: return sin(w * (1 + i * 0.23) + i * 2.1) * 0.6 + sin(w * (2.3 + i * 0.31) + i * 5.7) * 0.4
		e = Vector3(E * 0.050 * n.call(0) + E1 * 0.070 * n.call(3) + (hit * 0.13 - 0.16 * _sm(0.03, 0.2, kt) * exp(-kt * 2) * minf(1, kick) if foot else 0.0), E * 0.040 * n.call(1), E * 0.060 * n.call(2) + E1 * 0.055 * n.call(4))
		if kt > 2.4: kick = 0
	if rumble > 0.35 and dt > 0: var a := (rumble - 0.35) * (0.0016 if m.cams.inside() else 0.0030); e += Vector3(_rs() * a, _rs() * a * 0.6, _rs() * a)
	if body[0] > 0.02 and dt > 0: var a: float = 0.0011 * body[0] + 0.0016 * body[1]; e += Vector3(-0.022 * body[1] + _rs() * a, _rs() * a, _rs() * a)
	if e != Vector3.ZERO: cam.quaternion = cam.quaternion * Quaternion.from_euler(e)
	# shut in a twentieth of a second, held, then opened again with a flutter
	var c := 0.0
	if lid > 0:
		var u := lid_t; var hold := 0.10 + 0.16 * lid; c = u / 0.055 if u < 0.055 else (1.0 if u < hold else (1 - 0.72 * _sm(0, 0.26, u - hold) if u < hold + 0.26 else (0.28 + 0.45 * _sm(0, 0.1, u - hold - 0.26) if u < hold + 0.36 else (0.73 * (1 - _sm(0, 0.74, u - hold - 0.36)) if u < hold + 1.1 else 0.0)))); c *= lid
		if u > hold + 1.1: lid = 0
	var on: bool = c > 0.002 or grit > 0.01 or body[0] > 0.01 or body[2] > 0.01; eyes.visible = on
	if on: em.set_shader_parameter("u_lid", c); em.set_shader_parameter("u_grit", grit * 0.55); em.set_shader_parameter("u_body", Vector3(body[0], body[1], body[2]))

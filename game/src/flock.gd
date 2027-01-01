extends Node3D
## Flying together (flock.js): formation with a leader or a friend, wingmen, coloured smoke, and taking fuel in the air behind a tanker with a boom. The sums are in wing.gd.
const Parts := preload("res://src/parts.gd"); const Wing := preload("res://src/wing.gd"); const World := preload("res://src/world.gd"); const Phys := preload("res://src/phys.gd"); const Solid := preload("res://src/solid.gd"); const Airport := preload("res://src/airport.gd"); const PlaneModel := preload("res://src/plane.gd"); const Systems := preload("res://src/systems.gd"); const Fx := preload("res://src/fx.gd"); const Rooms := preload("res://src/rooms.gd"); const Yard := preload("res://src/yard.gd")
const KT := 1.94384; const DEG := PI / 180.0
# where the boom hangs under the tanker's tail, how long the pipe is, and how far the inner pipe comes out when all is right (12 feet)
const PIVOT := Vector3(0, -1.75, 27.4); const PIPE := 9.6; const OUT := 3.66; const DOWN := 30.0 * DEG; const FLOW := 44.6
const EL := [20.0 * DEG, 40.0 * DEG]; const AZ := 15.0 * DEG; const EXT := [1.8, 5.6]; const WAIT := Vector3(0, -1.6, 16)
# where the fuel goes in: on the back, behind the cockpit
const MOUTH := {"f16": Vector3(0, 0.88, 0.1), "f22": Vector3(0, 0.86, -1.5), "f35": Vector3(0, 1.15, -2.6), "mig29": Vector3(0, 1.05, -2.2), "su35": Vector3(0, 1.35, -4.2), "sr71": Vector3(0, 1.02, -9.75)}
const SMOKES := [["Off", null], ["White", Color(1, 1, 1)], ["Red", Color(1, 0.10, 0.07)], ["Green", Color(0.05, 0.62, 0.22)], ["Blue", Color(0.10, 0.32, 1)], ["Orange", Color(1, 0.42, 0.04)]]
const NAMES := {"right": "Right wing", "left": "Left wing", "trail": "Behind the leader"}
const SPEED := {"form": {"prop": 95.0, "airliner": 270.0, "fighter": 320.0}, "fuel": {"fighter": 300.0, "airliner": 285.0}}; const HIGH := {"form": {"prop": 900.0, "airliner": 4600.0, "fighter": 3000.0}, "fuel": {"fighter": 5500.0, "airliner": 6500.0}}
static func _dir(el: float, az: float, L: float) -> Vector3: return Vector3(sin(az) * cos(el) * L, -sin(el) * L, cos(az) * cos(el) * L)
static func _reach(v: Vector3) -> Dictionary: var d := maxf(v.length(), 1e-6); return {"d": d, "el": asin(clampf(-v.y / d, -1, 1)), "az": atan2(v.x, v.z), "ext": d - PIPE}
static func _within(r: Dictionary, k := 0.0) -> bool: return r.el > EL[0] - k and r.el < EL[1] + k and absf(r.az) < AZ + k and r.ext > EXT[0] - k * 4 and r.ext < EXT[1] + k * 4
static func boom_spot() -> Vector3: return PIVOT + _dir(DOWN, 0, PIPE + OUT)

# ---------------------------------------------------------------- the boom
class Boom extends Node3D:
	const COL := [Color(1, 0.08, 0.04), Color(1, 0.62, 0.05), Color(0.1, 1, 0.28), Color(1, 0.62, 0.05), Color(1, 0.08, 0.04)]
	var arm := Node3D.new(); var inner := Node3D.new(); var fins: Array = []; var rows: Array = []; var el := -11 * PI / 180; var az := 0.0; var ext := 0.4; var vel := 0.0; var vaz := 0.0; var k := 0.0; var t := 0.0; var was := false
	static func _lamp(c: Color) -> StandardMaterial3D: var q := StandardMaterial3D.new(); q.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; q.albedo_color = c; return q
	func _init() -> void:
		var W := 0xd9dcdf; add_child(arm); arm.position = PIVOT; arm.rotation_order = EULER_ORDER_YXZ; var X := [PI / 2, 0, 0]
		add_child(Yard.piece("boom0", func(S: Solid) -> void: S.tube("body", W, 0.34, 0.34, 1.0, 0, -1.62, 27.2, X, 18).box("body", W, 0.95, 0.55, 2.6, 0, -1.5, 26.5, [0.2, 0, 0]).ball("steel", 0x8d9399, 0.3, PIVOT.x, PIVOT.y, PIVOT.z).box("black", 0x101418, 0.7, 0.3, 0.5, 0, -1.92, 25.35, [0.2, 0, 0])))
		arm.add_child(Yard.piece("boom1", func(S: Solid) -> void:
			S.tube("body", W, 0.17, 0.24, PIPE - 1.6, 0, 0, (PIPE - 1.6) / 2, X, 16).tube("body", W, 0.15, 0.17, 1.6, 0, 0, PIPE - 0.8, X, 16).tube("steel", 0x9aa0a6, 0.165, 0.165, 0.12, 0, 0, PIPE - 0.06, X, 16).box("body", 0x2a2d31, 0.36, 0.05, 0.9, 0, 0.22, 7.1)
			for sd in [-1, 1]: S.box("steel", 0x7d8389, 0.05, 0.05, PIPE - 2.4, sd * 0.2, 0.1, PIPE / 2 - 0.4)))
		for sd in [-1, 1]:      # two small wings near the end: the operator flies the pipe with them
			var f := Yard.piece("fin%d" % sd, func(S: Solid) -> void: S.box("body", W, 1.5, 0.07, 0.95, sd * 0.83, 0, 0).box("body", 0xc8392f, 0.3, 0.075, 0.96, sd * 1.44, 0, 0)); f.position = Vector3(sd * 0.12, 0.14, 7.2); f.rotation_order = EULER_ORDER_ZXY; f.rotation.z = sd * 0.72; arm.add_child(f); fins.append(f)
		# the inner pipe has coloured rings: green at the mouth of the big pipe means the distance is right
		inner.add_child(Yard.piece("boom2", func(S: Solid) -> void:
			S.tube("steel", 0xb9bdc1, 0.1, 0.1, 7.4, 0, 0, -3.7, X, 14).tube("black", 0x15181b, 0.12, 0.09, 0.34, 0, 0, -0.05, [-PI / 2, 0, 0], 14).ball("steel", 0x9aa0a6, 0.1, 0, 0, 0.1)
			for q in [[1.2, 1.8, 0xc3281e], [1.8, 2.9, 0xe0a51a], [2.9, 4.4, 0x2c9a4b], [4.4, 5.3, 0xe0a51a], [5.3, 5.9, 0xc3281e]]: S.tube("body", q[2], 0.105, 0.105, q[1] - q[0], 0, 0, -(q[0] + q[1]) / 2, X, 14))); arm.add_child(inner)
		var lm := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 0.05; sm.height = 0.1; lm.mesh = sm; lm.material_override = _lamp(Color(1, 0.98, 0.9)); lm.position = Vector3(0, 0.13, -0.3); inner.add_child(lm)
		# the two rows of lamps under the belly: left row = down or up, right row = forward or back
		for i in 2:
			var h := Node3D.new(); h.position = Vector3([-0.95, 0.95][i], -3.16, 15.4); h.rotation.x = -0.1; add_child(h); h.add_child(Yard.piece("boom3", func(S: Solid) -> void: S.box("matt", 0x1b1e22, 0.66, 0.1, 6.9, 0, 0, 0).box("body", W, 0.72, 0.62, 7.1, 0, 0.33, 0))); var segs: Array = []
			for j in 5: var q := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(0.5 if j == 2 else 0.42, 0.05, 0.95 if j == 2 else 0.85); q.mesh = b; q.material_override = _lamp(Color(0.02, 0.02, 0.02)); q.position = Vector3(0, -0.08, (j - 2) * 1.12); q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; h.add_child(q); segs.append(q.material_override)
			for e in 2: var p := Rooms.plate([["D", "U"], ["F", "A"]][i][e], 0.5, 0.5, 0x1b1e22, 0.9, 0xffffff, 120.0); p.position = Vector3(0, -0.085, 3.12 if e else -3.12); p.rotation.x = PI / 2; h.add_child(p)
			rows.append(segs)
		fly("stow", 0, 0.016)
	func _ease(x: float, to: float, v: float, dt: float) -> Array: var w := clampf((to - x) * 1.6, -7 * PI / 180, 7 * PI / 180); var nv := v + (w - v) * (1 - exp(-dt * 3.2)); return [x + nv * dt, nv]
	## want: "stow", "ready", or where the mouth is, seen from the pivot, with touch 0..1
	func fly(want, touch: float, dt: float) -> void:
		t += dt; var e := -11 * PI / 180; var a := 0.0; var x := 0.4
		if want is Dictionary: e = clampf(want.el, 14 * PI / 180, 46 * PI / 180); a = clampf(want.az, -0.42, 0.42); x = clampf(want.ext - 0.75 + 0.75 * touch, 0.6, 6)
		elif want == "ready": e = 28 * PI / 180 + sin(t * 0.7) * 0.006; a = sin(t * 0.43) * 0.008; x = 1.7
		k += ((1.0 if touch >= 1 else 0.0) - k) * (1 - exp(-dt * 9)); var e0 := el; var a0 := az; var q := _ease(el, e, vel, dt); var r := _ease(az, a, vaz, dt); vel = q[1]; vaz = r[1]; var kk := 1.0 if k > 0.98 else k; el = q[0] + (e - q[0]) * kk; az = r[0] + (a - r[0]) * kk; var x1 := ext + clampf(x - ext, -1.6 * dt, 1.6 * dt); ext = x1 + (x - x1) * kk
		arm.rotation = Vector3(el, az, 0); inner.position.z = PIPE + ext; var up := clampf((el - e0) / maxf(dt, 1e-3) * 5, -0.4, 0.4); var sd := clampf((az - a0) / maxf(dt, 1e-3) * 5, -0.4, 0.4); fins[0].rotation.x += (-0.06 + up - sd - fins[0].rotation.x) * minf(1, dt * 6); fins[1].rotation.x += (-0.06 + up + sd - fins[1].rotation.x) * minf(1, dt * 6)
	## up: -1 go down .. 1 go up. fore: -1 come back .. 1 come forward. null = lamps off
	func lamps(up, fore, flash := false) -> void:
		var V := [up, null if fore == null else -fore]
		for i in 2:
			var at_ := -1 if V[i] == null else 2 + clampi(roundi(V[i] * 2), -2, 2)
			for j in 5: var on := (1.0 if j == 0 or j == 4 else 0.0) if flash else (1.0 if j == at_ else 0.035); (rows[i][j] as StandardMaterial3D).albedo_color = Color(COL[j].r * on * 1.4 + 0.01, COL[j].g * on * 1.4 + 0.01, COL[j].b * on * 1.4 + 0.01)

var m; var J = null; var smoke := 0; var wings = null; var boom_down := false; var view := false; var last := ["form", "right"]; var fill := 0; var birds := {}; var booms := {}; var smokes := {}; var pals := {}; var hands := Wing.Hands.new(); var mark: Node3D; var mark_m: StandardMaterial3D; var sticks: Array = []; var panel: Panel_; var ui_t := 0.0; var hello_t := -1.0; var tick := 0.0
class Job:
	var kind := ""; var lead: Dictionary; var S := Wing.Spot.new(); var t := 0.0; var help := true; var want := "slot"; var stage := "join"; var go := false; var held := 0.0; var sum := 0.0; var alone := 0.0; var got := 0.0; var tries := 0; var calm := 0.0; var hold := 0.0; var pause := 0.0; var flash := 0.0; var call_t := 6.0; var thr = null; var err = null; var E := 1e3; var tol := 3.0
	var slot := "right"; var L: Wing.Leader = null; var id := ""; var via := false; var name := ""; var H: Dictionary; var psi = null; var phi := 0.0; var al = null; var slot_now = null; var at := Vector3.ZERO; var o = null; var auto := false; var slow := false; var rel := Vector3.ZERO; var shut := 0.0; var turning := false; var inn := false; var run := 0.0; var praised := false; var lag := 0.0; var contact := false; var flow := 0.0; var told := 0; var k0 := 0.0; var leave := false; var done := false; var byed := false; var brk_t := 0.0; var vf = null; var M = null
func setup(main) -> void:
	m = main; mark = Node3D.new(); add_child(mark); mark.visible = false; mark_m = StandardMaterial3D.new(); mark_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mark_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mark_m.albedo_color = Color(1, 0.62, 0.1, 0.85)
	for i in 3: var b := MeshInstance3D.new(); b.mesh = BoxMesh.new(); b.material_override = mark_m; b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mark.add_child(b); sticks.append(b)
	panel = Panel_.new(); panel.f = self; panel.visible = false; panel.custom_minimum_size = Vector2(390, 128); panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; panel.mouse_filter = Control.MOUSE_FILTER_IGNORE; m.H.topc.add_child(panel); m.H.topc.move_child(panel, 2)
func _say(voice: String, keys: String, always := false) -> void:
	if always or m.radio.now() > m.radio.end_at - 0.3: m.radio.play(voice, keys, "Tanker" if voice == "bom" else "Leader")
func _full() -> float: return Systems.full(m.P)
func _agl() -> float: return m.s.p[1] - World.height(m.s.p[0], m.s.p[2])
func _wind(p: Vector3): return m.weather.wind(PackedFloat64Array([p.x, p.y, p.z]), m.s.t)
static func _named(d) -> String: return d.n if d.n != "" else "your friend"
static func _psi(q: Quaternion): var f := q * Vector3(0, 0, -1); return null if absf(f.y) > 0.9 else atan2(f.x, -f.z)
static func _bank(q: Quaternion) -> float: return atan2(-(q * Vector3.RIGHT).y, (q * Vector3.UP).y)
func _pos() -> Vector3: var s = m.s; return Vector3(s.p[0], s.p[1], s.p[2])
func _vel() -> Vector3: var s = m.s; return Vector3(s.v[0], s.v[1], s.v[2])
func _q() -> Quaternion: var s = m.s; return Quaternion(s.q[0], s.q[1], s.q[2], s.q[3])
func helps() -> bool: return J != null and J.help and m.s.crashed == ""

## the plane I follow, at this moment: {p, frame, q, v, owner}
func _ahead(dt: float):
	if J.L != null: J.L.step(dt, World.height, _wind(J.L.p)); return {"p": J.L.p, "frame": J.L.frame, "q": J.L.q, "owner": m.net.luck, "v": J.L.v, "exact": true}
	var d = m.net.peers.get(J.id); var T = m.net.tracks.get(J.id)
	if d == null or T == null or T.last == null or d.far or d.rd != 0 or d.down: stop((J.name if J.name != "" else "Your friend") + " is gone"); return null
	if J.kind == "form" and absf(d.f[4]) < 1 and Vector2(d.f[3], d.f[5]).length() < 25: stop(J.name + " has landed. Formation over"); return null
	T.at(m.Net.now()); var q: Quaternion = T.q; var p: Vector3 = T.p; var e0 := 1 - exp(-dt / 0.2); var f := Vector3(d.f[3], d.f[4], d.f[5]); J.vf = f if J.vf == null else J.vf + (f - J.vf) * e0
	if J.via:
		if d.al == null: stop("The " + ("tanker" if J.kind == "fuel" else "leader") + " has left"); return null
		if J.M == null: J.M = d.al.slice(1)
		var e1 := 1 - exp(-dt / 0.25)
		for i in 6: J.M[i] += ((Wing.smooth_wrap(J.M[3], d.al[4]) if i == 3 else d.al[i + 1]) - J.M[i]) * e1
		p += Vector3(J.M[0], J.M[1], J.M[2]); q = Wing.turn_of(J.M[3], J.M[5], J.M[4])
	var e := 1 - exp(-dt / 0.35); var ps = _psi(q)
	if J.psi == null: J.psi = ps if ps != null else 0.0; J.phi = 0
	if ps != null: J.psi += (Wing.smooth_wrap(J.psi, ps) - J.psi) * e
	J.phi += (clampf(_bank(q), -1.1, 1.1) - J.phi) * e; return {"p": p, "q": q, "frame": Wing.turn_of(J.psi, 0, 0.0 if J.lead.kind == "airliner" and J.kind != "fuel" else J.phi), "owner": d.r, "v": J.vf, "exact": false}
## the place to be in, in the leader's own directions: right, up, back
func _place(H: Dictionary, dt: float) -> Vector3:
	if J.kind == "form": return Wing.slot_of(J.slot, J.lead, m.P)
	J.al = m.s.alpha if J.al == null else J.al + (m.s.alpha - J.al) * (1 - exp(-dt)); return H.frame.inverse() * (H.q * boom_spot()) - Wing.turn_of(0, J.al, 0) * MOUTH[m.P.id]

## every moment of the flight. left: how far the picture's clock is ahead of the plane's
func step(dt: float, left: float) -> void:
	var s = m.s; var P: Dictionary = m.P; var inp: Dictionary = m.inp
	if fill:
		if s.wheels_down == 0 or _vel().length() > 1: fill = 0; m.say("Filling stopped")
		else: m.sys.tank.kg = minf(_full(), m.sys.tank.kg + _full() * dt / 9); if m.sys.tank.kg >= _full(): fill = 0; m.say("The tanks are full")
	if P.id == "b77w" and boom_down and m.sys.tank.real: for id in m.net.peers: if m.net.peers[id].bm == m.net.luck: m.sys.tank.kg = maxf(0, m.sys.tank.kg - FLOW * dt)
	if dt <= 0: return
	if hello_t > 0: hello_t -= dt; if hello_t <= 0 and J != null: _say("bom" if J.kind == "fuel" else "lea", "hi" if J.kind == "fuel" else "join " + {"right": "rightw", "left": "leftw", "trail": "trailw"}[J.slot], true)
	_follow(dt, left)
	if J == null or s.crashed != "": return
	if s.wheels_down > 0 and J.t > 3: stop("On the ground. Formation over"); return
	J.t += dt; var H = _ahead(dt)
	if H == null: return
	J.H = H; var slot := _place(H, dt); J.slot_now = slot if J.slot_now == null else J.slot_now + (slot - J.slot_now) * (1 - exp(-dt * 2)); var goal: Vector3 = J.slot_now + (WAIT if J.kind == "fuel" and J.want == "wait" else Vector3.ZERO); var lag := dt + left; J.lag = lag; var mine := _pos() + _vel() * lag; J.at = H.frame.inverse() * (mine - H.p); J.err = goal - J.at; J.E = J.err.length()
	if J.o == null: J.o = J.at
	var dp: float = 0.0 if J.thr == null else inp.throttle - J.thr
	if J.help:
		# your stick moves your place, not the plane: hands off and it stays there. The closer you are, the finer it moves
		if m.sys.ap.on: m.sys.engage(false, s, m._heading())
		var D := maxf(0.5, J.E); var r := clampf(0.8 + D * 0.12, 1.1, 11); var st := Vector2(inp.roll, inp.pitch); var push := clampf(dp, -0.2, 0.2)
		if st.length() > 0.06 or absf(push) > 0.002:
			if J.go and not J.auto: J.go = false
			J.o += Vector3(st.x * r * dt, st.y * r * dt * 0.8, -push * clampf(6 + D * 0.9, 9, 45))
		if J.go:
			var d: Vector3 = goal - J.o; var L := d.length(); var v := clampf(L * 0.4, 0.35, 1.3 if J.kind == "fuel" and J.want == "slot" else (maxf(16, sqrt(L * {"prop": 1.0, "airliner": 1.0, "fighter": 6.0}[P.kind]) * 0.8) if J.auto else 16.0))
			if L < v * dt * 1.5: J.o = goal; J.go = J.kind == "fuel" and J.go
			else: J.o += d / L * v * dt
		if J.kind == "fuel": J.o.z = maxf(J.o.z, J.slot_now.z - 2.2); J.o.y = minf(J.o.y, J.slot_now.y + 1.8 + maxf(0, J.o.z - J.slot_now.z) * 0.25)
		var S: Wing.Spot = J.S.move(H.p, H.frame, J.o, dt, 0.12 if H.exact else 0.35, H.v, H.exact); var w: PackedFloat64Array = _wind(_pos()); hands.fly(s, P, S, dt, Vector3(w[0], w[1], w[2]), inp.trim, lag, 0.45 if J.kind == "fuel" else 1.0); inp.pitch = hands.pitch; inp.roll = hands.roll; inp.yaw = hands.yaw; inp.throttle = hands.thr
		if P.spoilers and hands.slow != J.slow: J.slow = hands.slow; inp.spoilers = 1 if hands.slow else 0
		J.thr = inp.throttle; J.rel = _vel() - S.v
	else: var S: Wing.Spot = J.S.move(H.p, H.frame, goal, dt, 0.35, H.v, H.exact); J.rel = _vel() - S.v; J.o = null; J.thr = null; J.go = false
	J.shut = -(H.frame.inverse() * J.rel).z      # how fast I come closer, metres a second
	if J.L != null and J.L.said != "": var t: String = J.L.said; J.L.said = ""; J.turning = true; _say("bom" if J.kind == "fuel" else "lea", "tl" if t == "left" else "tr", true)
	elif J.L != null and J.turning and J.L.rem <= 0: J.turning = false; _say("bom" if J.kind == "fuel" else "lea", "out")
	if J.kind == "form": _formation(dt)
	else: _refuel(dt, H)
func _formation(dt: float) -> void:
	var P: Dictionary = m.P; var tol := 9.0 if P.span > 40 else (4.0 if P.kind == "prop" else 2.5); J.tol = tol; J.inn = J.E < tol
	if J.inn:
		J.held += dt; J.sum += J.E * dt; J.run += dt
		if not J.help: J.alone += dt
		if J.run > 6 and not J.praised: J.praised = true; _say("lea", "good")
	else: J.run = 0
	if J.t > J.call_t and not J.inn and J.held > 3:
		if J.slot != "trail" and absf(J.at.x) < (J.lead.span + P.span) / 2 and absf(J.err.z) < J.lead.length * 0.8: J.call_t = J.t + 9; _say("lea", "close")
		elif J.err.z < -(tol * 5): J.call_t = J.t + 14; _say("lea", "far")
static func _numb(x: float) -> String:
	var b := 1
	for n in [1, 2, 3, 4, 5, 10, 20, 30, 40, 50]: if absf(n - x) < absf(b - x): b = n
	return "n%d" % b
func _off(word: String) -> void: J.contact = false; J.told = 0; _say("bom", word, true); m._play("lock", 0.5, 1.15)
func _refuel(dt: float, H: Dictionary) -> void:
	var P: Dictionary = m.P; var F := _full(); var tank: Dictionary = m.sys.tank; var mouth: Vector3 = _pos() + _vel() * J.lag + _q() * MOUTH[P.id]; var R := _reach(H.q.inverse() * (mouth - H.p) - PIVOT); var speed: float = J.rel.length(); J.tol = 3.0 if J.want == "wait" else 1.5; J.inn = J.E < J.tol
	if J.contact:
		J.got += minf(F - tank.kg, FLOW * dt) if tank.real else 0.0; tank.kg = minf(F, tank.kg + FLOW * dt); m.sys.dry = 0; J.flow += dt
		if J.flow > 1.2 and not J.told: J.told = 1; _say("bom", "flow")
		var k: float = tank.kg / F
		if k > 0.5 and J.k0 < 0.42 and J.told == 1 and J.flow > 5: J.told = 2; _say("bom", "half")
		if k >= 1 or J.leave: _off("disc" if J.leave else "full"); J.done = not J.leave or k > 0.97; J.want = "wait"; J.go = J.help; J.stage = "done" if J.done else "wait"; J.leave = false; J.calm = 0; return
		if not _within(R, 0.02): _off("disc"); J.want = "wait" if J.help else "slot"; J.go = J.help; J.stage = "wait" if J.help else "in"; J.pause = 4; J.calm = 0; m.say("You fell back: the boom let go" if R.ext > EXT[1] else ("Too far forward: the boom let go" if R.ext < EXT[0] else "You drifted off: the boom let go"))
		return
	if J.pause > 0: J.pause -= dt
	var gap: float = R.d - PIPE - OUT
	if J.stage == "join" and J.E < 14: J.stage = "wait"; _say("bom", "pre", true); J.call_t = J.t + 4
	if J.stage == "wait":
		J.calm = J.calm + dt if J.inn and speed < 1.2 else maxf(0, J.calm - dt)
		if J.calm > 2.5: J.stage = "in"; J.want = "slot"; J.go = false; if J.o != null: J.o = J.at
		if J.stage == "in": _say("bom", "clr", true); J.call_t = J.t + 4.5
	if J.stage == "done":
		if J.inn and not J.byed: J.byed = true; _say("bom", "bye")
		return
	# rushing in, or the pipe squeezed short: everybody leaves at once
	if gap < 9 and gap > -6 and absf(R.az) < 0.6 and R.el > 0 and (J.shut > 3.2 or R.ext < 0.9) and J.t > J.brk_t: J.brk_t = J.t + 12; _say("bom", "brk", true); J.flash = 5; J.want = "wait"; J.go = J.help; J.stage = "wait"; J.calm = -2; m.say("Breakaway! Power back and go down", 4); return
	# the operator plugs in when you sit still inside the reach of the boom
	var ok: bool = J.stage == "in" and _within(R) and speed < 0.9 and J.pause <= 0; J.hold = J.hold + dt if ok else maxf(0, J.hold - dt * 2)
	if J.hold > 2.1:
		J.contact = true; J.flow = 0; J.told = 0; J.k0 = tank.kg / F; J.hold = 0; J.tries += 1; _say("bom", "contact", true); m._play("lock", 0.7, 0.9)
		if J.o != null: J.o = J.at; J.go = true
		return
	if J.t > J.call_t and J.stage != "join" and m.radio.now() > m.radio.end_at - 0.1:
		var e: Vector3 = J.err; var a := [[absf(e.z), "fwd" if e.z < 0 else "back"], [absf(e.y) * 1.3, "up" if e.y > 0 else "down"], [absf(e.x) * 1.2, "right" if e.x > 0 else "left"]]; a.sort_custom(func(x, y) -> bool: return x[0] > y[0]); J.call_t = J.t + 3.6
		if J.shut > 2 and gap < 14: _say("bom", "slow")
		elif a[0][0] > 1: _say("bom", a[0][1] + " " + _numb(a[0][0]))
		elif J.stage == "in": _say("bom", "steady"); J.call_t += 3

# ---------------------------------------------------------------- wingmen that follow a plane
func _follow(dt: float, left: float) -> void:
	var s = m.s
	if wings != null: _escort(wings, dt, s.wheels_down == 0 and s.crashed == "" and _agl() > 60, _pos() + _vel() * left, _q(), _vel(), m.P)
	for id in m.net.peers:
		var d = m.net.peers[id]; var T = m.net.tracks.get(id); var o = m.friends.others.get(id)
		if not d.wg or d.far or d.rd != 0: if pals.has(id): _drop(pals[id]); pals.erase(id)
		if not d.wg or d.far or d.rd != 0 or T == null or T.last == null or o == null: continue
		if not pals.has(id): pals[id] = {"key": id, "list": null}
		T.at(m.Net.now()); _escort(pals[id], dt, not d.down and d.f[1] - World.height(d.f[0], d.f[2]) > 60, T.p, T.q, Vector3(d.f[3], d.f[4], d.f[5]), o.P)
	for id in pals.keys(): if not m.net.peers.has(id): _drop(pals[id]); pals.erase(id)
func _drop(W: Dictionary) -> void:
	if W.list != null: for i in W.list.size(): _gone(W.key + str(i))
	W.list = null
func _escort(W: Dictionary, dt: float, on: bool, p: Vector3, q: Quaternion, v: Vector3, P: Dictionary) -> void:
	if not on:
		if W.list != null:
			W["away"] = W.get("away", 0.0) + dt
			for w in W.list: w.v.y += (18 - w.v.y) * (1 - exp(-dt / 2)); w.p += w.v * dt; w.phi *= exp(-dt); w.q = Wing.turn_of(w.psi, 0.14, w.phi)
			if W.away > 9: _drop(W)
		return
	W["away"] = 0.0; var e := 1 - exp(-dt / 0.3); var ps = _psi(q)
	if W.list == null or not W.has("psi"): W["psi"] = ps if ps != null else 0.0; W["phi"] = 0.0
	if ps != null: W.psi += (Wing.smooth_wrap(W.psi, ps) - W.psi) * e
	W.phi += (clampf(_bank(q), -1.2, 1.2) - W.phi) * e; var frame := Wing.turn_of(W.psi, 0, 0.0 if P.kind == "airliner" else W.phi)
	if W.list == null or W.get("type") != P.id:
		_drop(W); W["type"] = P.id; W.list = []
		for n in ["right", "left"]: var o := Wing.slot_of(n, P, P); W.list.append({"P": P, "o": o, "S": Wing.Spot.new(), "p": p + frame * Vector3(o.x * 1.6, o.y - 8, o.z + (40 if P.kind == "prop" else 130)), "v": v, "q": q, "psi": W.psi, "phi": 0.0, "th": 0.0})
	for w in W.list:
		var S: Wing.Spot = w.S.move(p, frame, w.o, dt, 0.25, v); var d: Vector3 = S.p - w.p; var D := d.length(); var vm := minf(60, sqrt(8 * D) + 0.3); var k := minf(0.7, vm / maxf(D, 0.01)); var a := Vector3.ZERO
		for i in 3: a[i] = clampf(S.a[i] + 1.8 * (S.v[i] + d[i] * k - w.v[i]), -45, 45)
		if D > 900: w.p = S.p; w.v = S.v
		w.v += a * dt; w.p += w.v * dt; var V := maxf(20, w.v.length()); var side := a.x * cos(w.psi) + a.z * sin(w.psi); var phi := atan2(side, maxf(2, 9.81 + a.y)); var n := Vector2(side, 9.81 + a.y).length() / 9.81; w.phi += (phi - w.phi) * (1 - exp(-dt / 0.35)); w.psi = atan2(w.v.x, -w.v.z); w.th += (clampf(Wing.alpha_for(P, V, Phys.air(w.p.y)[0], n), -0.1, 0.3) + asin(clampf(w.v.y / V, -1, 1)) - w.th) * (1 - exp(-dt / 0.2)); w.q = Wing.turn_of(w.psi, w.th, w.phi)

# ---------------------------------------------------------------- planes that the computer flies: what you see
func _bird(key: String, P: Dictionary, boom := false, name := "") -> Dictionary:
	if birds.has(key) and (birds[key]["for"] != P.id or (birds[key].P.id != P.id and Parts.have(P.id))): _gone(key)
	if not birds.has(key):
		var real: String = P.id
		if not Parts.have(real): Parts.fetch(real); P = m.P      # the web page is still fetching that plane: yours stands in for it
		var g := PlaneModel.new(); add_child(g); g.setup(P); var b := {"for": real, "P": P, "g": g, "rig": m.fx.make_rig(g, P), "boom": null, "name": name}
		if boom: b.boom = Boom.new(); g.add_child(b.boom)
		birds[key] = b
	birds[key]["used"] = true; return birds[key]
func _gone(key: String) -> void:
	if birds.has(key): birds[key].g.queue_free(); birds.erase(key)
	if smokes.has(key): smokes[key].k = 0
func _show(b: Dictionary, p: Vector3, q: Quaternion, v: Vector3, dt: float, thr := 0.45) -> void:
	var g: PlaneModel = b.g; g.position = p; g.quaternion = q.normalized(); g.pose({"rev": 0.0, "thr": thr, "gear": 1.0 if b.P.fixedGear else 0.0, "burner": 0.0, "ail": 0.0, "el": 0.0, "rud": 0.0, "flap": 0.0, "spoil": 0.0, "speed": Vector2(v.x, v.z).length(), "steer": 0.0, "down": false, "comp": [0.0, 0.0, 0.0], "sq": [0.0, 0.0, 0.0], "run": 1.0}, dt); g.lights(Time.get_ticks_msec() / 1000.0, m.world.dark_k, {"nav": 1.0, "beacon": 1.0, "strobe": 1.0}, true)
	if b.rig != null: b.rig.pose({"thr": thr, "burner": 0.0}, dt, m.world.dark_k, m.fx.lit, m.world.sun.global_transform.basis.z)
## the boom of one tanker: reaches for whoever sits behind it
func _tend(B: Boom, owner: int, g: Node3D, dt: float, down: bool) -> void:
	var who = null; var touch := 0.0; var I := g.global_transform.affine_inverse(); var mine: bool = J != null and J.kind == "fuel" and J.get("H") != null and not J.H.is_empty() and J.H.owner == owner; var list: Array = []
	if down:
		for id in m.net.peers: var d = m.net.peers[id]; var o = m.friends.others.get(id); if o != null and not d.down and d.rd == 0 and MOUTH.has(o.P.id): list.append([o.P.id, o.model, d.bm == owner])
		if mine and m.s.crashed == "": list.append([m.P.id, m.model, J.contact])
	for q in list:
		var R := _reach(I * ((q[1] as Node3D).global_transform * MOUTH[q[0]]) - PIVOT)
		if q[2] or (touch == 0 and R.d < 21 and R.el > 0.2 and R.el < 0.95 and absf(R.az) < 0.5 and (who == null or R.d < who.d)): who = R; touch = 1.0 if q[2] else 0.0
	if mine and who != null and not J.contact and J.hold > 1.3: touch = clampf((J.hold - 1.3) / 0.8, 0, 0.98)
	B.fly("stow" if not down else (who if who != null else "ready"), touch, dt)
	if not down: B.lamps(null, null)
	elif mine and J.flash > 0: J.flash -= dt; B.lamps(0, 0, fmod(Time.get_ticks_msec() / 250.0, 1) < 0.5)
	elif who == null or (mine and J.stage == "done"): B.lamps(null, null)
	else: B.lamps(clampf((who.el - DOWN) / (8 * DEG), -1, 1), clampf((who.ext - OUT) / (1.9 if touch >= 1 else 6.0), -1, 1))
	if who != null and touch >= 1 and not B.was: B.was = true
	elif B.was and touch < 1:
		B.was = false; var t := g.global_transform * (PIVOT + _dir(B.el, B.az, PIPE + B.ext)); var v := _vel()
		for i in 14: m.fx.puff({"x": t.x, "y": t.y, "z": t.z, "vx": v.x * 0.92 + (randf() - 0.5) * 5, "vy": v.y + (randf() - 0.5) * 4, "vz": v.z * 0.92 + (randf() - 0.5) * 5, "s": 0.08, "gr": 1.7, "life": 0.55, "c": [0.9, 0.92, 0.95], "a": 0.4, "drag": 0.6})
func _puffs(key: String, k: int, g: Node3D, P: Dictionary, dt: float) -> void:
	if not smokes.has(key):
		if k == 0: return
		var big: bool = P.kind == "airliner"; var a: Array = []
		for i in (2 if big else 1): a.append(Fx.Ribbon.new(m.fx, 13.0, 1.5 if big else 0.45, 9.0 if big else 4.2, 0.85, false, true))
		smokes[key] = {"a": a, "k": 0}
	var r: Dictionary = smokes[key]; r.k = k; r["seen"] = true; var jets: Array = Fx.JETS.get(P.id, [[0.0, 0.0, 6.0]])
	for i in r.a.size():
		var q: Fx.Ribbon = r.a[i]
		if k > 0: q.mat.set_shader_parameter("u_tint", Vector3(SMOKES[k][1].r, SMOKES[k][1].g, SMOKES[k][1].b))
		var at := Vector3((1 if i else -1) * absf(jets[0][0]), jets[0][1], jets[0][2] + 11) if P.kind == "airliner" else (Vector3(0.2, -0.75, 0.6) if P.kind == "prop" else Vector3(0, jets[0][1], jets[0][2] + 3.4)); var p := g.global_transform * at; q.push(p.x, p.y, p.z, 1.0 if g.visible and k > 0 else 0.0, dt)
func draw(dt: float) -> void:
	for b in birds.values(): b.used = false
	for r in smokes.values(): r["seen"] = false
	var PL: Dictionary = m.planes; var s = m.s; var back: float = m.owed - 1.0 / 120
	if J != null and J.L != null:
		var L: Wing.Leader = J.L; var b := _bird("lead", L.P, J.kind == "fuel", "Tanker" if J.kind == "fuel" else "Leader"); _show(b, L.p - L.v / 120.0, L.q, L.v, dt)
		if b.boom != null: _tend(b.boom, m.net.luck, b.g, dt, s.crashed == "")
		if J.kind == "form": _puffs("lead", smoke, b.g, L.P, dt)
	for id in m.net.peers:
		var d = m.net.peers[id]; var o = m.friends.others.get(id); var T = m.net.tracks.get(id)
		if o == null or d.far or T == null or T.last == null: continue
		_puffs(id, d.sm, o.model, o.P, dt)
		if d.al != null:
			var f: bool = d.al[0] == 2; var b := _bird("al" + id, PL.b77w if f else PL.get(d.plane, PL.c172), f, "Tanker" if f else "Leader"); var M: Array = b.get("M", d.al.slice(1)); b["M"] = M; var e := 1 - exp(-dt / 0.25)
			for i in 6: M[i] = J.M[i] if J != null and J.id == id and J.via and J.M != null else M[i] + ((Wing.smooth_wrap(M[3], d.al[4]) if i == 3 else d.al[i + 1]) - M[i]) * e
			_show(b, o.model.position + Vector3(M[0], M[1], M[2]), Wing.turn_of(M[3], M[5], M[4]), Vector3(d.f[3], d.f[4], d.f[5]), dt)
			if b.boom != null: _tend(b.boom, d.r, b.g, dt, true)
			if not f: _puffs("al" + id, d.sm, b.g, b.P, dt)
	if wings != null: _flight(wings, smoke, dt, -1.0 / 120)
	for id in pals: _flight(pals[id], m.net.peers[id].sm if m.net.peers.has(id) else 0, dt, 0.0)
	_puffs("me", 0 if s.wheels_down > 0 or s.crashed != "" else smoke, m.model, m.P, dt)
	var hung := {}      # a 777 that a player flies as the tanker: mine or a friend's
	if m.P.id == "b77w": _hang("me", m.model, m.net.luck, boom_down and s.wheels_down == 0, hung, dt)
	for id in m.net.peers: var o = m.friends.others.get(id); if o != null and o.type == "b77w": _hang(id, o.model, m.net.peers[id].r, m.net.peers[id].bd, hung, dt)
	for k in booms.keys(): if not hung.has(k): if is_instance_valid(booms[k]): booms[k].queue_free()
	for k in booms.keys(): if not hung.has(k): booms.erase(k)
	for k in birds.keys(): if not birds[k].used: _gone(k)
	for k in smokes.keys():
		var r: Dictionary = smokes[k]; var live := false
		for q in r.a:
			if not r.seen: q.push(0, 0, 0, 0, dt)
			q.draw(m.cam.global_position, dt); live = live or q.pts.size() > 0
		if not live and r.k == 0 and not r.seen: for q in r.a: q.o.queue_free()
		if not live and r.k == 0 and not r.seen: smokes.erase(k)
	# where your place is, drawn in the air
	mark.visible = false
	if J != null and not J.H.is_empty() and J.slot_now != null and s.crashed == "" and not J.contact and J.stage != "done" and J.E > J.tol * 0.8 and not (m.view == "pilot" and J.E < 22):
		var goal: Vector3 = J.slot_now + (WAIT if J.kind == "fuel" and J.want == "wait" else Vector3.ZERO); var H: Dictionary = J.H; var P: Dictionary = m.P; var t := 0.35 if P.span > 40 else 0.09; mark.visible = true; mark.position = H.p + H.frame * goal - (J.L.v / 120.0 if J.L != null else Vector3.ZERO); mark.quaternion = H.frame.normalized(); sticks[0].scale = Vector3(P.span, t, t); sticks[1].scale = Vector3(t, t, P.length); sticks[2].scale = Vector3(t, P.length * 0.16, t); sticks[2].position = Vector3(0, P.length * 0.08, P.length * 0.46); mark_m.albedo_color = Color(0.2, 1, 0.4, 0.85) if J.E < J.tol * 2 else Color(1, 0.62, 0.1, 0.85)
	ui_t -= dt
	if ui_t <= 0: ui_t = 0.1; panel.visible = J != null and J.err != null and s.crashed == "" and m.screen == "fly"; if panel.visible: panel.queue_redraw()
func _flight(W: Dictionary, sm: int, dt: float, back: float) -> void:
	if W.list == null: return
	for i in W.list.size(): var w: Dictionary = W.list[i]; var b := _bird(W.key + str(i), w.P, false, "Wingman"); _show(b, w.p + w.v * back, w.q, w.v, dt, 0.6); _puffs(W.key + str(i), sm if W.get("away", 0.0) == 0 else 0, b.g, w.P, dt)
func _hang(key: String, g: Node3D, owner: int, down: bool, hung: Dictionary, dt: float) -> void:
	var B = booms.get(key)
	if B != null and (not is_instance_valid(B) or B.get_parent() != g): booms.erase(key); B = null
	if B == null:
		if not down: return
		B = Boom.new(); g.add_child(B); booms[key] = B
	if not down and B.el < -10.5 * DEG: return
	hung[key] = true; _tend(B, owner, g, dt, down)
func tags() -> Array: return birds.values().filter(func(b) -> bool: return b.g.visible and b.name != "Wingman").map(func(b) -> Array: return [b.g.position + Vector3(0, b.P.length * 0.12 + 3, 0), b.name])
## the boom operator's window: looking down and back from under the tanker's tail
func eye(cam: Camera3D) -> void:
	if not view: return
	var g: Node3D = null
	if J != null and J.kind == "fuel": g = birds.lead.g if J.L != null and birds.has("lead") else (birds["al" + J.id].g if J.via and birds.has("al" + J.id) else (m.friends.others[J.id].model if m.friends.others.has(J.id) else null))
	elif boom_down: g = m.model
	if g == null or m.cams.cur != "chase": view = false; return
	cam.global_transform = g.global_transform.orthonormalized() * Transform3D(Basis.from_euler(Vector3(-0.44 + m.look.y * 0.6, PI + m.look.x * 0.6, 0), EULER_ORDER_YXZ), Vector3(0.75, -2.45, 25.2)); cam.fov = 58

# ---------------------------------------------------------------- the small panel: what to do now
class Panel_ extends Control:
	const B := preload("res://ui/font/barlow-700.woff2"); const N := preload("res://ui/font/barlow-600.woff2"); var f; var zoom := 20.0
	static func m1(v: float) -> String: return (("%.1f" % v) if v < 3 else ("%d" % roundi(v)) if v < 9.5 else "%d" % (roundi(v / 5) * 5)) + " m"
	static func clock(t: float) -> String: return "%d:%02d" % [int(t / 60), int(fmod(t, 60))]
	func _shape(o: Vector2, S: Dictionary, k: float, c: Color, w: float) -> void:
		var a: float = maxf(4.5, S.span * k / 2); var l: float = maxf(5, S.length * k / 2); draw_line(o + Vector2(0, -l), o + Vector2(0, l), c, w, true); draw_polyline(PackedVector2Array([o + Vector2(-a, a * 0.35), o + Vector2(0, -l * 0.15), o + Vector2(a, a * 0.35)]), c, w, true); draw_line(o + Vector2(-a * 0.35, l), o + Vector2(a * 0.35, l), c, w, true)
	func _draw() -> void:
		var J = f.J
		if J == null or J.err == null or J.slot_now == null: return
		var P: Dictionary = f.m.P; var e: Vector3 = J.err; var fu: bool = J.kind == "fuel"; var L: Array = []
		for q in [[absf(e.z), "Forward " if e.z < 0 else "Back "], [absf(e.y), "Up " if e.y > 0 else "Down "], [absf(e.x), "Right " if e.x > 0 else "Left "]]: if q[0] > J.tol * 0.45: L.append(q)
		L.sort_custom(func(a, b) -> bool: return a[0] > b[0]); L = L.slice(0, 2); var st := StyleBoxFlat.new(); st.bg_color = Color(0.05, 0.09, 0.13, 0.62); st.set_corner_radius_all(10); draw_style_box(st, Rect2(Vector2.ZERO, size))
		var say := func(ft: Font, x: float, y: float, t: String, s: int, c: Color, w := -1.0) -> void: draw_string(ft, Vector2(x, y), t, HORIZONTAL_ALIGNMENT_LEFT, w, s, c)
		say.call(B, 12, 21, "Fuel in the air" if fu else "Formation: " + {"right": "right wing", "left": "left wing", "trail": "behind"}[J.slot], 15, Color(1, 1, 1, 0.9)); var tx: String = "Tanks %d%%" % roundi(f.m.sys.tank.kg / f._full() * 100) if fu else "In place " + clock(J.held); say.call(N, size.x - 12 - N.get_string_size(tx, 0, -1, 14).x, 21, tx, 14, Color.WHITE)
		var good: bool = J.contact or (J.inn and (J.stage != "in" or J.hold > 0 if fu else true)); var ok := Color("7ef29a") if good else Color("ffb84d"); var big: String = "Taking fuel. Hold still" if J.contact else ("Full. You can leave" if fu and J.stage == "done" else ((("Hold still, the boom\ncomes to you" if J.stage == "in" else "Good. Wait here") if fu else "In place. Stay here") if J.inn or L.is_empty() else "\n".join(L.map(func(q) -> String: return q[1] + m1(q[0]))))); var y := 58.0
		for t in big.split("\n"): say.call(B, 214, y, t, 19, Color("9af5b0") if good else Color("ffcf87"), size.x - 222); y += 23
		var foot: String = {"join": "Come up behind the tanker", "wait": "Stop behind the boom until you hear “cleared to contact”", "in": "Lamps under the tanker: green is right" if J.contact else ("Move in slowly with the left stick, or tap Move in" if J.help else "Move in slowly: slower than walking"), "done": "Tap Leave, or stay a while"}[J.stage] if fu else ("Help on: the sticks move your place. Let go and it stays" if J.help else (("Coming closer " if J.shut > 0 else "Falling back ") + "%d m/s" % roundi(absf(J.shut)) if absf(J.shut) > 1.5 and J.E > J.tol else "You fly it yourself. Small moves")); say.call(N, 12, size.y - 9, foot, 13, Color(1, 1, 1, 0.88), size.x - 20)
		# the picture: the ring is your place, the plane is you, seen from above. On the right the height
		var c := Vector2(82, 30 + 75 * (0.6 if J.slot_now.z > 1 else 0.5)); zoom += (clampf(maxf(J.E * 1.35, 0.0 if fu else (J.slot_now.z + J.lead.length * 0.4) * 0.8), P.span * 0.75 + 3, 400) - zoom) * 0.2; var k := 33 / zoom; var o: Vector3 = J.slot_now + (WAIT if fu and J.want == "wait" else Vector3.ZERO); var lp := c - Vector2(o.x, o.z) * k
		if Rect2(14, 32, 136, 71).grow(-6).has_point(lp): _shape(lp, J.lead, k, Color(1, 1, 1, 0.75), 2.5)
		draw_arc(c, maxf(4.5, J.tol * k), 0, TAU, 32, ok, 2, true); _shape(Vector2(clampf(c.x - e.x * k, 20, 144), clampf(c.y - e.z * k, 38, 98)), P, k, Color.WHITE, 3); draw_line(Vector2(177, 34), Vector2(177, 101), Color(1, 1, 1, 0.35), 1); draw_line(Vector2(165, c.y), Vector2(189, c.y), ok, 2); var hy := clampf(c.y + e.y * k, 37, 98)
		for s in [-1, 1]: draw_colored_polygon(PackedVector2Array([Vector2(177, hy), Vector2(177 + s * 11, hy - 4.5), Vector2(177 + s * 11, hy + 4.5)]), Color.WHITE)

# ---------------------------------------------------------------- starting and ending
func _hills(cx: float, cz: float, r := 24000.0) -> float:
	var h := 0.0
	for i in range(-6, 7): for k in range(-6, 7): h = maxf(h, World.height(cx + i * r / 6, cz + k * r / 6))
	return h
func _fresh(kind: String) -> Job: var j := Job.new(); j.kind = kind; j.lead = m.planes.b77w if kind == "fuel" else m.P; j.want = "wait" if kind == "fuel" else "slot"; j.help = m.saved("wing-help", true); return j
func _lead(kind: String, slot: String, p: Vector3, hdg: float, y: float) -> Wing.Leader: var P: Dictionary = m.P; var F := kind == "fuel"; var L := Wing.Leader.new(m.planes.b77w if F else P, Vector3(p.x, y, p.z), hdg, SPEED[kind][P.kind] / KT, 18.0 if F else (25.0 if P.kind == "fighter" else (18.0 if P.kind == "prop" else 16.0)), 95.0 if F else 60.0, -1.0 if slot == "right" else 1.0); L.boom = F; L.step(1e-6, World.height); return L
## slot: right, left or trail. Up already: the leader comes to you. On the ground: you start up there beside it
func begin(kind: String, slot := "right") -> void:
	var P: Dictionary = m.P; var s = m.s
	if kind == "fuel" and not MOUTH.has(P.id): m.say("Only the fighters take fuel in the air"); return
	m.radio.load_voices(["bom", "lea"]); last = [kind, slot]; m.screen = m.screen
	if s.wheels_down > 0 or s.crashed != "" or m.screen == "home" or _agl() < 300 or s.ias * KT < SPEED[kind][P.kind] * 0.55: m.start("join"); m._show("fly"); return
	var hdg: float = Phys.attitude(s).x; var y := maxf(s.p[1] + (9 if kind == "fuel" else 1), _hills(s.p[0], s.p[2], 9000) + 500); J = _fresh(kind); J.slot = slot; var psi := deg_to_rad(hdg); var o := Vector3(0, 0, 39) if kind == "fuel" else Wing.slot_of(slot, J.lead, P); var gap: float = {"prop": 110.0, "airliner": 480.0, "fighter": 280.0}[P.kind]; J.L = _lead(kind, slot, _pos() + Wing.turn_of(psi, 0, 0) * Vector3(-o.x, 0, -o.z - gap), hdg, y); J.go = J.help; _arm(); hello_t = 0.7
## where my plane starts in the air beside a leader: {x, y, z, hdg, V, thr}
func where(ap: Dictionary) -> Dictionary:
	var kind: String = last[0]; var slot: String = last[1]; var P: Dictionary = m.P; m.radio.load_voices(["bom", "lea"]); var y := maxf(HIGH[kind][P.kind], _hills(ap.x, ap.z) + 700); J = _fresh(kind); J.slot = slot; var h := deg_to_rad(ap.hdg); J.L = _lead(kind, slot, Vector3(ap.x - sin(h) * 6000, y, ap.z + cos(h) * 6000), ap.hdg, y)
	var o: Vector3 = boom_spot() + WAIT + Vector3(0, -4, 22) if kind == "fuel" else Wing.slot_of(slot, J.lead, P) + Vector3(0.0 if slot == "trail" else (P.span * 0.6 if slot == "right" else -P.span * 0.6), -P.length * 0.25, P.length * 1.6); var p: Vector3 = J.L.p + J.L.frame * o; return {"x": p.x, "y": p.y, "z": p.z, "hdg": ap.hdg, "V": J.L.v.length(), "thr": {"prop": 0.6, "airliner": 0.4, "fighter": 0.25}[P.kind]}
func placed() -> void:
	if J == null: return
	if J.kind == "fuel": m.sys.tank.kg = _full() * 0.24
	J.go = false; _arm(); hello_t = 0.7
func _arm() -> void:
	hands.reset(m.s.thr); J.thr = null; J.slow = false; view = false; var inp: Dictionary = m.inp
	if m.sys.ap.on: m.sys.engage(false, m.s, m._heading())
	if not m.P.fixedGear: inp.gear = 0
	inp.flaps = 0; inp.spoilers = 0; inp.brake = 0; m.parked = false
func join(kind: String, id: String, slot := "right", via := false, soon := false) -> void:
	var d = m.net.peers.get(id)
	if d == null: return
	if m.s.wheels_down > 0 or m.s.crashed != "": m.say("Take off first, then join " + _named(d)); return
	m.radio.load_voices(["bom", "lea"]); J = _fresh(kind); J.id = id; J.via = via; J.name = _named(d); J.slot = slot; J.lead = m.planes.b77w if kind == "fuel" else m.planes.get(d.plane, m.P); J.go = J.help; _arm()
	if soon: J.go = true; J.help = true; J.auto = true; return      # the meeting (meet.gd) brought you here: straight in, with help
	m.say("Behind " + J.name + ("'s tanker" if via else "") if kind == "fuel" else "On " + J.name + "'s wing")
func stop(text = null) -> void:
	if J == null: return
	var j: Job = J; J = null; view = false; mark.visible = false; panel.visible = false
	if m.P.spoilers and j.slow: m.inp.spoilers = 0
	if text is bool: return
	if text != null: m.say(text, 5); return
	if j.kind == "form" and j.held > 5: m.say("In place for %s, on average %.1f m off%s" % [Panel_.clock(j.held), j.sum / j.held, ". All by yourself: well done" if j.alone > j.held * 0.6 else ""], 5)
	elif j.kind == "fuel" and j.got > 50: m.say("You took %d kg of fuel" % roundi(j.got), 5)
	else: m.say("You are on your own again")
	if j.L != null and m.s.crashed == "" and m.s.g < 3: _say("lea" if j.kind == "form" else "bom", "bye")
func reset(joining: bool) -> void:
	if not joining: stop(true)
	fill = 0
	if wings != null: _drop(wings)
	for r in smokes.values(): for q in r.a: q.clear()
	if m.P.id != "b77w": boom_down = false
func move(by: Vector2) -> void:
	var v := Vector3(by.x, 0, by.y)
	if J != null:
		if J.L != null: J.L.p += v
		J.S.reset()
	for W in [wings] + pals.values(): if W != null and W.list != null: for w in W.list: w.p += v; w.S.reset()
	for r in smokes.values(): for q in r.a: q.clear()
func report() -> Dictionary:
	var o := {}; var up: bool = m.s.wheels_down == 0
	if smoke and up: o["sm"] = smoke
	if boom_down and m.P.id == "b77w" and up: o["bd"] = 1
	if wings != null: o["wg"] = 1
	if J != null and J.contact and not J.H.is_empty(): o["bm"] = J.H.owner
	if J != null and J.L != null: var L: Wing.Leader = J.L; var d: Vector3 = L.p - _pos() - _vel() * m.owed; o["al"] = [2 if J.kind == "fuel" else 1, snappedf(d.x, 0.01), snappedf(d.y, 0.01), snappedf(d.z, 0.01), snappedf(fmod(L.psi, TAU), 1e-4), snappedf(L.phi, 1e-4), snappedf(L.th, 1e-4)]
	return o

# ---------------------------------------------------------------- menus and buttons: [label, note, marked, what it does]
func _flying() -> Array: return m.net.peers.keys().filter(func(id) -> bool: var d = m.net.peers[id]; return not d.far and d.rd == 0 and not d.down and d.f[1] - World.height(d.f[0], d.f[2]) > 40)
func form_menu(done: Callable) -> Array:
	var go := func(f: Callable) -> Callable: return func() -> void: done.call(); f.call()
	var L: Array = m.meet.menu(go)
	for k in NAMES: L.append([NAMES[k], "One behind the other" if k == "trail" else "A computer pilot leads", J != null and J.kind == "form" and J.L != null and J.slot == k, go.call(begin.bind("form", k))])
	L.append(["Send my wingmen away" if wings != null else "I lead: two wingmen", "They fly off" if wings != null else "They follow you once you are flying", wings != null, go.call(_wingmen)])
	for id in _flying(): for k in ["right", "left"]: L.append([_named(m.net.peers[id]) + ": " + str(NAMES[k]).to_lower(), "Fly beside your friend", J != null and J.id == id and J.slot == k, go.call(join.bind("form", id, k))])
	return L
func _wingmen() -> void:
	if wings != null: _drop(wings); wings = null; m.say("Your wingmen fly home"); return
	wings = {"key": "wing", "list": null}
	if J != null and J.kind == "form": stop(true)
	m.say("They join you after take-off" if m.s.wheels_down > 0 else "Two wingmen are joining you")
func fuel_menu(done: Callable) -> Array:
	var go := func(f: Callable) -> Callable: return func() -> void: done.call(); f.call()
	var L: Array = []; var P: Dictionary = m.P
	if MOUTH.has(P.id):
		L.append(["Behind a tanker", "With " + P.short, false, go.call(begin.bind("fuel"))])
		for id in m.net.peers:
			var d = m.net.peers[id]
			if d.far or d.down: continue
			if d.al != null and d.al[0] == 2: L.append([_named(d) + "'s tanker", "Share the same one", false, go.call(join.bind("fuel", id, "right", true))])
			if d.bd: L.append([_named(d) + "'s 777", "Your friend is the tanker", false, go.call(join.bind("fuel", id))])
	else:
		if P.id == "b77w": L.append(["Pull the boom in" if boom_down else "Be the tanker", "No more fuel for friends" if boom_down else "The boom comes down once you fly. Friends in fighters can take your fuel", boom_down, go.call(toggle_boom)])
		for id in MOUTH: L.append(["In the " + m.planes[id].short, "Only fighters take fuel in the air", false, go.call(func() -> void: m.with_plane(id, func() -> void: m._set_plane(id); begin("fuel")))])
	return L
func toggle_boom() -> void:
	boom_down = not boom_down
	if not boom_down: view = false
	m.say(("The boom comes down when you are flying" if m.s.wheels_down > 0 else "Boom down. Friends in fighters can come and take fuel") if boom_down else "Boom going up")
func buttons(b: Callable) -> void:
	var s = m.s; var up: bool = s.wheels_down == 0 and s.crashed == ""; var ok: bool = s.crashed == ""; b.call("bSmoke", up and ((J != null and J.kind == "form") or wings != null or smoke > 0 or not _flying().is_empty()), ""); m.H.txt("tSmoke", str(SMOKES[smoke][0]).to_lower()); b.call("bHelp", J != null and ok, "")
	if J != null: m.H.txt("tHelp", "on" if J.help else "off")
	b.call("bGoIn", J != null and J.help and not J.contact and not J.go and (J.E > J.tol if J.kind == "form" else (J.stage == "in" or (J.stage != "done" and J.E > 3))), "Move in" if J != null and J.kind == "fuel" and J.stage == "in" else "Take me there"); b.call("bLetGo", J != null and J.contact, "Let go"); b.call("bBoomV", ok and ((J != null and J.kind == "fuel") or (boom_down and up and m.P.id == "b77w")), "My view" if view else "Boom view"); b.call("bBoom", up and m.P.id == "b77w" and J == null and (boom_down or not m.net.peers.is_empty()), "Boom up" if boom_down else "Boom down"); b.call("bLeave", J != null and ok, "Leave")
	b.call("bFill", s.wheels_down > 0 and m.sys.tank.real and not m.crew.on and _vel().length() < 0.5 and m.sys.tank.kg < _full() * 0.97 and fill == 0, "Fill the tanks")
	if view and m.cams.cur != "chase": view = false
func press(k: String) -> void:
	match k:
		"bSmoke":
			var L: Array = []
			for i in SMOKES.size(): L.append([SMOKES[i][0], "", smoke == i, func() -> void:
				if J != null and J.L != null and J.kind == "form" and (i > 0) != (smoke > 0): _say("lea", "smon" if i else "smoff")
				smoke = i])
			m.H.open_menu("bSmoke", L)
		"bHelp":
			if J == null: return
			J.help = not J.help; m._save("wing-help", J.help); hands.reset(m.s.thr); J.S.reset(); J.o = null; J.go = false
			if J.slow: J.slow = false; m.inp.spoilers = 0
			m.say("Help on: the sticks move your place, the plane stays there" if J.help else "Help off: you fly the plane yourself")
		"bGoIn": if J != null: J.go = true
		"bLetGo": if J != null and J.contact: J.leave = true
		"bBoomV": view = not view; m.cams.pick("chase" if view else "captain"); m.look = Vector2.ZERO
		"bBoom": toggle_boom()
		"bLeave": stop()
		"bFill": fill = 1; m.say("The fuel truck is here. Stay where you are")

## the leader, the tanker and my wingmen, as things one can bump into: [key, plane, place, way it is turned, speed, name]
func solid() -> Array:
	var L := []
	if J != null and J.L != null and str(J.get("id") if J.get("id") != null else "") == "": L.append(["ai-lead", J.L.P.id, J.L.p, J.L.q, J.L.v, "the tanker" if J.kind == "fuel" else "the leader"])
	if wings != null and wings.list != null: for i in wings.list.size(): var w = wings.list[i]; L.append(["ai-w%d" % i, w.P.id, w.p, w.q, w.v, "your wingman"])
	return L

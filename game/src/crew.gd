extends RefCounted
## On foot (crew.js): out of the plane, walking and running round it, and back in. What stands in the way comes from the
## real shapes: a plan of each plane and one of the airport's buildings, worked out beforehand (tools/plans.py).
## Inside a cabin (cab) everything is measured on the plane (c); x, y and z then say where that is in the world.
const World = preload("res://src/world.gd")
const Person = preload("res://src/person.gd")
const DOOR := {"c172": [-1.9, 0.5], "f16": [-2.6, -3.4], "f22": [-3.2, -6.2], "f35": [-2.9, -5.4], "a359": [-7.5, -25], "b77w": [-7.5, -26], "a388": [-8.5, -24], "b2": [-3.4, -5.5], "sr71": [-2.9, -13.6], "mig29": [-2.7, -4.6], "su35": [-3.0, -7.2], "conc": [-4.5, -21.2], "a225": [-7.5, -22], "b789": [-7.2, -22]}
const DRESS := {"prop": "ga", "fighter": "jet", "airliner": "cap"}

class Plan:
	var x0 := 0.0; var z0 := 0.0; var nx := 0; var nz := 0; var cell := 0.25; var bits: PackedByteArray
	static func open(path: String) -> Plan:
		if not FileAccess.file_exists(path): return null
		var raw := FileAccess.get_file_as_bytes(path); var b := raw.slice(4).decompress(raw.decode_u32(0), FileAccess.COMPRESSION_DEFLATE)
		if b.size() < 20: return null
		var p := Plan.new(); p.x0 = b.decode_float(0); p.z0 = b.decode_float(4); p.nx = b.decode_u32(8); p.nz = b.decode_u32(12); p.cell = b.decode_float(16); p.bits = b.slice(20); return p
	func at(x: float, z: float) -> bool:
		var i := floori((x - x0) / cell); var k := floori((z - z0) / cell)
		if i < 0 or k < 0 or i >= nx or k >= nz: return false
		var c := k * nx + i; return (bits[c >> 3] >> (c & 7)) & 1 == 1
	func has(x: float, z: float) -> bool: return x >= x0 and z >= z0 and x < x0 + nx * cell and z < z0 + nz * cell

var m                                   # the game
var on := false; var x := 0.0; var y := 0.0; var z := 0.0; var yaw := 0.0; var cam_yaw := 0.0; var speed := 0.0; var vx := 0.0; var vz := 0.0; var step := 0
var mine: Person = null; var dress := ""; var hull: Plan = null; var hull_id := ""; var hull_prop := false; var town: Array = []; var back := "captain"; var door := 0.0
var hq := Quaternion.IDENTITY; var ho := Vector3.ZERO      # where the plane stood when its plan was laid out
var bob := Vector3.ZERO; var fresh := true; var pad := {"lx": 0.0, "ly": 0.0, "rx": 0.0, "ry": 0.0}
var cab := false; var c := Vector3.ZERO
var others := {}                        # the pilots of friends who are on foot

func setup(game) -> void:
	m = game
	for i in 2:
		var p := Plan.open("res://data/town-%d.bin" % i)
		if p != null: town.append(p)

static func _wrap(a: float) -> float: return atan2(sin(a), cos(a))
func _q() -> Quaternion: return Quaternion(m.s.q[0], m.s.q[1], m.s.q[2], m.s.q[3])
func _world(px: float, pz: float) -> Vector3: return _q() * Vector3(px, 0, pz) + Vector3(m.s.p[0], m.s.p[1], m.s.p[2])
func _survey() -> void:
	if hull_id != m.P.id: hull_id = m.P.id; hull = Plan.open("res://data/plan-%s.bin" % hull_id)
	hull_prop = m.P.kind == "prop"; hq = _q().inverse(); ho = Vector3(m.s.p[0], 0, m.s.p[2])

## how high the floor is: the ground, or a floor inside the terminal
func level(px: float, pz: float) -> float:
	if m.test_float > -1e8: return m.test_float
	if cab: var q = m.inside.C.floor_at(px, pz, y); return q if q != null else -1e6
	var g := World.height(px, pz)
	for f in [m.rooms.floor_at(px, pz, y), m.yard.floor_at(px, pz, y), m.port.floor_at(px, pz, y), m.nose.floor_at(px, pz, y)]: if f != null: g = maxf(g, f)
	return g
func blocked(px: float, pz: float) -> bool:
	if cab: return m.inside.C.shut(px, pz, y)
	if World.is_water(px, pz): return true
	var inn = m.nose.shut(px, pz, y, 0.2)      # the hold of the An-225
	if inn != null: return inn
	if m.yard.shut(px, pz, y, 0.27) or m.port.shut(px, pz, y, 0.2): return true
	var R = m.rooms
	if R.ready_ and R.hall != null:
		if R.shut(px, pz, y, 0.27): return true
		if R.inside(px, pz) and R.floor_at(px, pz, y) == null and m.yard.floor_at(px, pz, y) == null: return true
	elif m.globe.on and m.globe.wall_at(px, pz): return true
	for f in [m.yard.floor_at(px, pz, y), R.floor_at(px, pz, y), m.port.floor_at(px, pz, y)]: if f != null and f > World.height(px, pz) + 0.1 and f > y - 0.62: return false      # up on a floor only its own walls count
	var r := 0.27
	if hull != null:
		var q := hq; var o := ho
		if Vector2(m.s.p[0] - ho.x, m.s.p[2] - ho.z).length() > 0.5: _survey(); q = hq; o = ho      # the plane was moved: lay the plan out again
		for i in 8:
			var l: Vector3 = q * (Vector3(px + cos(i * 0.785) * r, 0, pz + sin(i * 0.785) * r) - o)
			if hull.at(l.x, l.z): return true
		var c: Vector3 = q * (Vector3(px, 0, pz) - o)
		if hull.at(c.x, c.z): return true
		if hull_prop and m.sys.run > 0.05 and absf(c.x) < 1.25 and c.z < -1.7 and c.z > -2.7: return true      # the propeller is turning: keep out of it
	if R.ready_ and R.inside(px, pz, 1.0): return false      # here the walls of the hall itself count, not the whole building
	for t in town:
		if not (t as Plan).has(px, pz): continue
		for i in 6:
			if (t as Plan).at(px + cos(i * 1.047) * r, pz + sin(i * 1.047) * r): return true
	return false

func why() -> String:
	var s = m.s
	if s.crashed != "": return "The plane is wrecked"
	if s.wheels_down == 0: return "You can only get out on the ground"
	if Vector3(s.v[0], s.v[1], s.v[2]).length() > 1: return "Stop the plane first"
	return ""

## out of the seat and down beside the door
func out() -> bool:
	var no := why()
	if no != "": m.say(no); return false
	if on: return true
	m.inside.on = false; cab = false
	var D: Array = DOOR.get(m.P.id, DOOR.c172); back = m.cams.id; m.parked = true; m.inp.throttle = 0.0
	if m.P.kind == "prop": door = 1.5
	_survey(); on = true; var ok := false
	for k in 40:
		var w := _world(D[0] - k * 0.25, D[1]); x = w.x; z = w.z; ok = not blocked(x, z)
		if ok: break
	y = World.height(x, z); var t := _world(0, D[1] * 0.35); yaw = atan2(-(t.x - x), -(t.z - z)); cam_yaw = yaw; speed = 0.0; vx = 0.0; vz = 0.0
	m.look = Vector2(0, -0.02); m.cams.use("walk"); m.cams.id = "walk"; m.cams.zoom = 1.0; fresh = true; m.say("Left stick: walk. Push it all the way to run"); return true

func near() -> bool:
	if not on or cab or m.yard.drive != null: return false
	var P: Dictionary = m.P; var d := Vector2(x - m.s.p[0], z - m.s.p[2]).length()
	if d > maxf(P.span, P.length) / 2 + 4: return false
	if P.kind != "airliner":
		var D: Array = DOOR.get(P.id, DOOR.c172); var w := _world(D[0], D[1]); return Vector2(x - w.x, z - w.z).length() < 4.5 or d < 4.5
	return true

func inn() -> void:
	if not on: return
	on = false; leave_cab()
	if m.yard.drive != null: m.yard.leave()
	if m.P.kind == "prop": door = 1.2
	m.cams.pick("captain"); m.look = Vector2.ZERO
func put(p: Vector3, face = null) -> void:
	x = p.x; y = p.y; z = p.z; vx = 0.0; vz = 0.0; fresh = true
	if face != null: yaw = face; cam_yaw = face; m.look = Vector2.ZERO
## up from the cockpit and through its door into the cabin
func enter_cab(at: Vector3, face: float, sp: Vector2, was: String) -> void:
	back = was; on = true; cab = true; c = at; cam_yaw = face; yaw = face; speed = 0.0; vx = sp.x; vz = sp.y; m.look.x = 0.0; fresh = true; m.model.from_inside(false); m.model.from_cabin(true); m.cams.use("walk"); m.cams.id = "walk"; m.view = "walk"
func leave_cab() -> void: on = false; cab = false; m.inside.seat = null; m.model.from_cabin(false)
func reset() -> void:
	m.yard.drive = null; m.inside.reset()
	if on: on = false; m.cams.pick("captain" if back == "walk" else back)
	door = 0.0

## the camera is your own eyes. gives how close things may be drawn
func foot(dt: float, cam: Camera3D) -> float:
	if m.yard.drive != null: m.yard.eye(dt, cam); vx = 0.0; vz = 0.0; return 0.09
	if cab:
		if m.inside.seat != null: return _seated(dt, cam)
		x = c.x; y = c.y; z = c.z
	var look: Vector2 = m.look; look.x += pad.rx * dt * 2.4; look.y = clampf(look.y + pad.ry * dt * 1.7, -1.3, 1.35); m.look = look; var pitch := -look.y; var cy := cam_yaw - look.x
	var mm := minf(1.0, Vector2(pad.lx, pad.ly).length()); var go := 0.0 if mm < 0.12 else (0.5 + 1.15 * (mm - 0.12) / 0.74 if mm < 0.86 else 1.65 + 2.75 * (mm - 0.86) / 0.14)
	var a := atan2(-pad.lx, -pad.ly); var rear := absf(a) > 1.95; var sp := go * (0.6 if rear else 1.0); var k := 1 - exp(-dt * (6.0 if go > 0 else 9.0))
	var dx := -sin(cy + a) * (sp if go > 0 else 0.0); var dz := -cos(cy + a) * (sp if go > 0 else 0.0); vx += (dx - vx) * k; vz += (dz - vz) * k
	if dt > 0:
		var n := maxi(1, ceili(Vector2(vx, vz).length() * dt / 0.1)); var h := dt / n; var stuck := blocked(x, z)
		var no := func(px: float, pz: float) -> bool: return not stuck and (blocked(px, pz) or level(px, pz) - y > 0.45 + Vector2(px - x, pz - z).length() * 1.4 or level(px, pz) < y - 0.8)
		for i in n:
			var nx := x + vx * h; var nz := z + vz * h
			if not no.call(nx, nz): x = nx; z = nz
			elif not no.call(nx, z): x = nx; vz *= 0.2
			elif not no.call(x, nz): z = nz; vx *= 0.2
			else: vx = 0.0; vz = 0.0
	if dt > 0:
		var cy2: Vector2 = m.rooms.carry(x, z, y) if not cab else Vector2.ZERO      # an escalator or a moving walkway
		if cy2 != Vector2.ZERO and not blocked(x + cy2.x * dt, z + cy2.y * dt): x += cy2.x * dt; z += cy2.y * dt
	var g := level(x, z); y += (g - y) * (1 - exp(-dt * 16))
	if absf(g - y) > 1.5: y = g
	var real := Vector2(vx, vz).length(); speed = -real if rear else real
	# the body turns to where it walks; standing still it follows your eyes only when you look far round
	var aim := cy + clampf(_wrap(a - PI) if rear else a, -1.1, 1.1) if go > 0 else cy; var off := _wrap(aim - yaw); var d := _wrap(cy - yaw)
	if go > 0: yaw += off * (1 - exp(-dt * 8))
	elif absf(d) > 0.85: yaw += (d - signf(d) * 0.85) * (1 - exp(-dt * 10))
	var eye := Vector3(0, 1.66, -0.12)
	if mine != null and mine.ok:
		mine.visible = true; mine.position = Vector3(x, y, z); mine.rotation = Vector3(0, yaw, 0); mine.pose({"mode": "walk", "speed": speed, "look": [_wrap(cy - yaw), pitch]}, dt); eye = mine.eye()
		if mine.steps != step:
			if step != 0 and real > 0.4:
				var hard: bool = cab or m.port.where() > 0 or World.paved(x, z) or m.rooms.inside(x, z); m._play(("step" if hard else "step-grass") + str(randi() % (4 if hard else 2)), clampf(0.22 + real * 0.11, 0, 0.6), 0.92 + randf() * 0.16)
			step = mine.steps
	# a head keeps itself steadier than the body under it
	if fresh: bob = eye; fresh = false
	else: bob.x += (eye.x * 0.6 - bob.x) * (1 - exp(-dt * 18)); bob.y += (eye.y - bob.y) * (1 - exp(-dt * 16)); bob.z += (eye.z - bob.z) * (1 - exp(-dt * 18))
	cam.global_transform = Transform3D(Basis.from_euler(Vector3(pitch, cy, 0), EULER_ORDER_YXZ), bob.rotated(Vector3.UP, yaw) + Vector3(x, y, z))
	head = cam.global_transform if cab else null
	if cab: _on_plane(cam)
	m.inside.step(dt); return 0.05 if cab or m.inside.C != null else 0.09
var head = null                         # in the cabin: how the eyes stand in the plane
## in the cabin everything is measured on the plane, so it banks and climbs with you in it
func _on_plane(cam: Camera3D) -> void:
	var G: Transform3D = m.model.global_transform; c = Vector3(x, y, z); var w := G * c; x = w.x; y = w.y; z = w.z; cam.global_transform = G * (head as Transform3D)
	if mine != null and mine.ok: mine.transform = G * mine.transform
## in a seat of the cabin: only the eyes move
func _seated(dt: float, cam: Camera3D) -> float:
	var S: Dictionary = m.inside.seat; var look: Vector2 = m.look; look.x = clampf(look.x + pad.rx * dt * 2.2, -2.6, 2.6); look.y = clampf(look.y + pad.ry * dt * 1.6, -1.2, 1.35); m.look = look; var f: float = S.face; cam_yaw = f; yaw = f; speed = 0.0; vx = 0.0; vz = 0.0; var at: Vector3 = S.at
	if mine != null and mine.ok:
		mine.visible = true; mine.pose({"mode": "sit", "speed": 0.0, "seat": m.inside.rest(), "bend": [0.0, 0.0, 0.0], "look": [clampf(look.x * -0.3, -0.25, 0.25), 0.0]}, dt); mine.rotation = Vector3(0, f, 0); mine.position = at - (mine.sit_eye as Vector3).rotated(Vector3.UP, f)
	# looking to the side turns the head on its neck, so you come a little closer to the window
	var n := sin(clampf(look.x, -1.5, 1.5)) * 0.10; head = Transform3D(Basis.from_euler(Vector3(-look.y, f - look.x, 0), EULER_ORDER_YXZ), at + Vector3(cos(f) * n, 0, -sin(f) * n)); x = at.x; y = at.y - 1.2; z = at.z; _on_plane(cam); c = Vector3(at.x, S.y, at.z); return 0.04

## every picture: the right clothes for this plane, and the body in the world only while you walk
func update(dt: float) -> void:
	var P: Dictionary = m.P; var want: String = DRESS.get("fighter" if P.get("mil", false) else P.kind, "ga")
	if door > 0: door -= dt
	if want != dress:
		dress = want
		if mine != null: mine.queue_free()
		mine = Person.new(); m.add_child(mine); mine.setup(want); mine.visible = false
	if mine == null or not mine.ok: return
	mine.first(on); mine.visible = on and m.yard.drive == null

## what the others are told: where I walk
func report():
	return [snappedf(x, 0.01), snappedf(y, 0.01), snappedf(z, 0.01), snappedf(yaw, 0.001), snappedf(speed, 0.001)] if on and m.yard.drive == null else null

## a friend on foot. id: who, d: what they last said, kind: their plane
func other(id: String, d: Dictionary, P: Dictionary, dt: float, cam_at: Vector3) -> void:
	var w = d.get("w"); var o = others.get(id)
	if w == null or d.down or Vector3(w[0] - cam_at.x, w[1] - cam_at.y, w[2] - cam_at.z).length() > 450:
		if o != null: o.p.visible = false; o.wk = false
		return
	var kind: String = DRESS.get("fighter" if P.get("mil", false) else P.kind, "ga")
	if o != null and o.kind != kind: o.p.queue_free(); o = null
	if o == null:
		var p := Person.new(); m.add_child(p); p.setup(kind, ["a", "b", "c"][absi(hash(id)) % 3]); o = {"p": p, "kind": kind, "wk": false, "vs": 0.0}; others[id] = o
	var g: Person = o.p; g.visible = true; var age := clampf((Time.get_ticks_msec() - d.at) / 1000.0, 0, 0.6); var tx: float = w[0] - sin(w[3]) * w[4] * age; var tz: float = w[2] - cos(w[3]) * w[4] * age
	if not o.wk or Vector2(g.position.x - tx, g.position.z - tz).length() > 12: g.position = Vector3(tx, w[1], tz); g.rotation = Vector3(0, w[3], 0); o.wk = true
	var k := 1 - exp(-dt * 8); g.position.x += (tx - g.position.x) * k; g.position.z += (tz - g.position.z) * k; g.position.y = w[1] if absf(w[1] - World.height(g.position.x, g.position.z)) > 0.6 else World.height(g.position.x, g.position.z); g.rotation.y += _wrap(w[3] - g.rotation.y) * k
	o.vs += (w[4] - o.vs) * k; g.pose({"mode": "walk", "speed": 0.0 if absf(o.vs) < 0.05 else o.vs}, dt)
func gone(ids: Array) -> void:
	for id in others.keys():
		if not id in ids: others[id].p.queue_free(); others.erase(id)

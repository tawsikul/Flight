extends RefCounted
## Being inside (inside.js, and the cockpit part of crew.js): up from your seat in the cockpit, through its door into the cabin, along the aisles, up the
## stairs of the A380 and into any seat you like. Everything here is measured on the plane, so it goes on in the air as well.
const Cabin := preload("res://src/cabin.gd")
const Pit := preload("res://src/pit.gd")
const World := preload("res://src/world.gd")
const Phys := preload("res://src/phys.gd")
const Air := preload("res://src/air.gd")
const LEAN := {"airliner": [0.85, 0.14, 0.78], "prop": [0.62, 0.12, 0.56], "fighter": [0.22, 0.06, 0.22]}      # forward, back, to the side
const FLOOR := -1.18                    # the cockpit's floor under the captain's eyes, in every big plane
const CLASS := {"eco": "economy", "prem": "premium economy", "biz": "business class", "first": "first class", "stool": "at the bar", "sofa": "in the lounge", "crew": "the crew's seat"}

var m; var W                             # the game, and who walks
var C: Cabin = null; var of := ""; var seat = null; var lamp := false; var table := false; var near = null; var spot = null; var no_step := 0.0; var night := 0.0; var belt := 0.0; var bump_t := 0.0; var up_t := 0.0; var in_plane := Transform3D.IDENTITY
# up and about in the cockpit
var on := false; var stand := false; var x := 0.0; var z := 0.0; var yaw := 0.0; var vx := 0.0; var vz := 0.0; var speed := 0.0; var low := 0.0; var lx := 0.0; var ly := 0.0; var step_n := 0; var bob = null; var bend := Vector2.ZERO
var my_seat := 0; var grid: PackedByteArray; var grid_of := ""

func setup(game) -> void: m = game; W = game.crew
func big() -> bool: return m.P.kind == "airliner" and not m.P.get("mil", false)
func cur() -> Cabin: return C if C != null and of == m.P.id else null
func G() -> Transform3D: return m.model.global_transform
static func _wrap(a: float) -> float: return atan2(sin(a), cos(a))
func fetch() -> Cabin:
	if C != null and (of != m.P.id or not is_instance_valid(C.door_out) or C.door_out.get_parent() != m.model): drop()
	if C == null and Cabin.has(m.P.id): C = Cabin.new(); m.add_child(C); C.setup(m.P.id, m.model); C.people(); of = m.P.id; C.page.add_child(Page.new(self))
	return C
func drop() -> void:
	if C != null:
		if is_instance_valid(C.door_out): C.door_out.queue_free()
		C.queue_free()
	C = null; of = ""; seat = null; near = null; spot = null
func reset() -> void:
	on = false; seat = null; W.cab = false; drop()
	if m.model != null: m.model.from_cabin(false)

# ---------------------------------------------------------------- the cockpit's floor
func _grid() -> void:
	var f: String = Pit.INSIDE.get(m.P.id, m.P.id)
	if grid_of != f: grid_of = f; grid = FileAccess.get_file_as_bytes("res://data/deck-%s.bin" % f)
func _cell(px: float, pz: float) -> int: var i := floori((px + 1.5) / 0.05); var k := floori((pz + 1.7) / 0.05); return -1 if i < 0 or k < 0 or i >= 84 or k >= 96 else (k * 84 + i) * 2
func _hit(px: float, pz: float) -> bool: var c := _cell(px, pz); return c < 0 or grid[c] & 2 != 0
func blocked(px: float, pz: float) -> bool:
	if grid.is_empty(): return true
	var floor_ := false
	for a in range(-2, 3):
		for b in range(-2, 3): var c := _cell(px + a * 0.05, pz + b * 0.05); if c >= 0 and grid[c] & 1: floor_ = true
	if not floor_ or _hit(px, pz): return true
	for i in 10: if _hit(px + cos(i * 0.628) * 0.15, pz + sin(i * 0.628) * 0.15): return true
	return false
func room(px: float, pz: float) -> float:
	var r := 9.0
	for a in range(-3, 4):
		for b in range(-4, 3): var c := _cell(px + a * 0.05, pz + b * 0.05); if c >= 0 and grid[c + 1] < 255: r = minf(r, grid[c + 1] * 0.02)
	return r
func free_spot(px: float, pz: float):
	var best = null; var bd := 1e9
	for i in 84:
		for k in 96:
			var X := -1.5 + (i + 0.5) * 0.05; var Z := -1.7 + (k + 0.5) * 0.05; var d := Vector2(X - px, Z - pz).length()
			if d < bd and X > -0.95 and X < 2.1 and not blocked(X, Z): bd = d; best = Vector2(X, Z)
	return best
func _at(i: int) -> Vector3: var q: Array = m.cams.seats()[i]; return Vector3(q[1], q[2], q[3])

func rise() -> bool:
	if on or m.view != "pilot" or m.pit == null or not m.pit.ok: return false
	my_seat = int(m.cams.CAMS[m.cams.cur].get("seat", 0)); stand = m.P.kind == "airliner"; vx = 0.0; vz = 0.0; speed = 0.0; low = 0.0; lx = 0.0; ly = 0.0; bob = null; bend = Vector2.ZERO
	if stand:
		_grid(); var S := _at(my_seat); var q = free_spot(S.x + (0.42 if S.x < 0.5 else (-0.42 if S.x > 0.6 else 0.0)), S.z + 0.5)
		if q == null: return false
		x = q.x; z = q.y; m.look.x = clampf(_wrap(m.look.x), -1.2, 1.2); yaw = -m.look.x
		if big(): fetch()
	on = true; m.cams.id = m.cams.SEAT_CAMS[my_seat]; m.cams.cur = m.cams.id; m.sticks_reset(); return true
func seat_near() -> int:
	if not on: return -1
	if not stand: return my_seat
	var b := -1; var bd := 1.05
	for i in m.cams.seats().size(): var q := _at(i); var d := Vector2(q.x - x, q.z + 0.25 - z).length(); if d < bd and not m.taken_seat(i): bd = d; b = i
	return b
func down(i: int) -> void: on = false; m.pit.bend = Vector2.ZERO; my_seat = i; m.cams.pick(m.cams.SEAT_CAMS[i]); m.sticks_reset()

func pit_door():
	var c := cur()
	if c != null: for o in c.things: if o.cockpit: return o
	return null
func gate(X: float, Z: float) -> bool:
	var o = pit_door()
	if o == null or o.e < 0.8: return false
	var p: Dictionary = C.pit; var e: Vector3 = m.model.eye; var a := X + e.x; var q := Z + e.z; return a > p.x0 + 0.09 and a < p.x1 - 0.09 and q > p.wall - 0.55 and q < p.wall + 0.5

## one step of walking or leaning in the cockpit: gives how the eyes stand, measured from the captain's
func roam(dt: float) -> Transform3D:
	var P: Dictionary = W.pad; var look: Vector2 = m.look; look.x += P.rx * dt * 2.4; look.y = clampf(look.y + P.ry * dt * 1.7, -1.3, 1.35); m.look = look; var cy := -look.x; var pitch := -look.y; var B := Basis.from_euler(Vector3(pitch, cy, 0), EULER_ORDER_YXZ); 
	if m.pit.me == null: m.pit._dress(m.P.kind)
	var me = m.pit.me
	if not stand:
		var e2 := 1 - exp(-dt * 5); var M: Array = LEAN["fighter" if m.P.get("mil", false) else m.P.kind]; lx += (P.lx - lx) * e2; ly += (P.ly - ly) * e2; bend = Vector2(-ly * M[0] if ly < 0 else -ly * M[1], lx * M[2]); var S := _at(my_seat); var g := 0.52; m.pit.bend = bend
		return Transform3D(B, S + Vector3(sin(bend.y) * g, -g * (2 - cos(bend.x) - cos(bend.y)), -sin(bend.x) * g))
	var mm := minf(1.0, Vector2(P.lx, P.ly).length()); var go := 0.0 if mm < 0.12 else 0.35 + 0.95 * (mm - 0.12) / 0.88; var a := atan2(-P.lx, -P.ly); var rear := absf(a) > 1.95; var k := 1 - exp(-dt * (7.0 if go > 0 else 10.0)); vx += (-sin(cy + a) * go - vx) * k; vz += (-cos(cy + a) * go - vz) * k
	if dt > 0:
		var n := maxi(1, ceili(Vector2(vx, vz).length() * dt / 0.03)); var h := dt / n; var no := func(X: float, Z: float) -> bool: return blocked(X, Z) and not gate(X, Z)
		for i in n:
			var X := x + vx * h; var Z := z + vz * h
			if not no.call(X, Z): x = X; z = Z
			elif not no.call(X, z): x = X; vz *= 0.3
			elif not no.call(x, Z): z = Z; vx *= 0.3
			else: vx = 0.0; vz = 0.0
		if _through(): return Transform3D(B, Vector3(x, FLOOR + 1.68, z))
	var real := Vector2(vx, vz).length(); speed = -real if rear else real; low += (clampf(1.84 - (1.84 if gate(x, z) else room(x, z)), 0, 0.5) - low) * (1 - exp(-dt * 6))
	var aim := cy + clampf(_wrap(a - PI) if rear else a, -1.1, 1.1) if go > 0 else cy; var d := _wrap(aim - yaw)
	if go > 0: yaw += d * (1 - exp(-dt * 8))
	elif absf(d) > 0.7: yaw += (d - signf(d) * 0.7) * (1 - exp(-dt * 9))
	var eye := Vector3(0, 1.66 - low, -0.12)
	if me != null and me.ok:
		me.visible = true; me.rotation = Vector3(0, yaw, 0); me.pose({"mode": "walk", "speed": speed, "look": [_wrap(cy - yaw), pitch], "low": low}, dt); eye = me.eye(); me.position = Vector3(x, FLOOR, z)
		if me.steps != step_n:
			if step_n != 0 and real > 0.3: m._play("step" + str(randi() % 4), 0.2, 0.8 + randf() * 0.12)
			step_n = me.steps
	if bob == null: bob = eye
	else: bob.x += (eye.x * 0.7 - bob.x) * (1 - exp(-dt * 18)); bob.y += (eye.y - bob.y) * (1 - exp(-dt * 14)); bob.z += (eye.z - bob.z) * (1 - exp(-dt * 18))
	return Transform3D(B, Vector3(x, FLOOR, z) + (bob as Vector3).rotated(Vector3.UP, yaw))

## on through the cockpit's door. Nothing blinks: it is the same spot, only measured from somewhere else
func _through() -> bool:
	var o = pit_door()
	if o == null or o.e < 0.8: return false
	var e: Vector3 = m.model.eye; var Z := z + e.z
	if Z <= C.pit.wall + 0.05: return false
	on = false; W.enter_cab(Vector3(x + e.x, C.pit_y, Z), -m.look.x, Vector2(vx, vz), m.cams.SEAT_CAMS[my_seat]); return true
func to_pit() -> bool:
	var c := cur(); var p: Vector3 = W.c
	if c == null or p.y > c.F + 2.4 or p.z > c.pit.wall - 0.03 or seat != null: return false
	var e: Vector3 = m.model.eye; on = true; stand = true; _grid(); x = p.x - e.x; z = p.z - e.z; vx = W.vx; vz = W.vz; speed = 0.0; low = 0.0; bob = null; yaw = _wrap(W.cam_yaw - m.look.x); m.look.x = -yaw; W.leave_cab(); m.cams.id = m.cams.SEAT_CAMS[my_seat]; m.cams.cur = m.cams.id; m.cams.zoom = 1.0; m.view = "pilot"; return true

# ---------------------------------------------------------------- out on to the steps or the bridge, and back in
func _wish(cy: float) -> Vector2:
	var p: Dictionary = W.pad; var q := Vector2(p.lx, p.ly).length()
	if q < 0.15: return Vector2.ZERO
	var a := cy + atan2(-p.lx, -p.ly); return Vector2(-sin(a), -cos(a))
func _outer(p: Vector3):      # a floor outside: steps, a jet bridge
	var b = m.yard.floor_at(p.x, p.z, p.y + 0.2); var r = m.rooms.floor_at(p.x, p.z, p.y + 0.2); return b if b != null else r
func step(dt: float) -> void:
	no_step -= dt; var c := cur()
	if c == null: return
	var D: Dictionary = c.D; var T := G(); var h := T.basis.get_euler(EULER_ORDER_YXZ).y
	if W.cab:
		var p: Vector3 = W.c
		if to_pit(): return
		if c.open < 0.95 or p.y > c.F + 1 or absf(p.z - D.z) > D.w / 2 or p.x > D.x + 0.36 or _wish(W.cam_yaw - m.look.x).x > -0.4: return
		var v := T * Vector3(D.x - 0.5, D.y, p.z); var f = _outer(v)
		if f != null and absf(f - v.y) < 0.6: W.cab = false; W.x = v.x; W.z = v.z; W.y = f; W.cam_yaw += h; W.yaw += h; W.vx = 0.0; W.vz = 0.0; W._survey(); m.model.from_cabin(false)
		elif no_step < 0: no_step = 6; m.say("No steps at this door. Drive the stairs or the jet bridge here first")
	elif W.on and m.yard.drive == null:
		var v := T.affine_inverse() * Vector3(W.x, W.y, W.z)
		if v.x < D.x - 0.62 or v.x > D.x + 0.5 or absf(v.z - D.z) > D.w / 2 or absf(v.y - D.y) > 0.65: return
		var q := _wish(W.cam_yaw - m.look.x); var to: Vector3 = T.basis.x
		if q.x * to.x + q.y * to.z < 0.4: return
		if c.open > 0.95: W.cab = true; W.c = Vector3(D.x + 0.42, D.y, D.z); W.cam_yaw -= h; W.yaw -= h; W.vx = 0.0; W.vz = 0.0; m.model.from_cabin(true)
		elif no_step < 0: no_step = 5; m.say("The door is still opening" if c.want else "Open the door first")
## near the front left door, from either side
func at_door() -> bool:
	if not W.on or not Cabin.has(m.P.id) or m.yard.drive != null: return false
	var D = m.yard.DOORS.get(m.P.id)
	if D == null: return false
	var v: Vector3 = W.c if W.cab else G().affine_inverse() * Vector3(W.x, W.y, W.z)
	if W.cab: return seat == null and absf(v.y - D[1]) < 0.6 and Vector2(v.x - D[0], v.z - D[2]).length() < 1.5
	return absf(v.y - D[1]) < 0.9 and Vector2(v.x - D[0], v.z - D[2]).length() < 2.6
func outside() -> void:
	var c := fetch()
	if c == null: return
	if c.want == 0 and (m.s.wheels_down == 0 or Vector3(m.s.v[0], m.s.v[1], m.s.v[2]).length() > 0.8): m.say("The door stays shut while the plane moves"); return
	c.want = 0.0 if c.want else 1.0; m._play("door-open" if c.want else "door-shut", 0.8, 0.7)

# ---------------------------------------------------------------- what am I looking at?
func gaze() -> void:
	near = null; spot = null; var c := cur()
	if c == null: return
	if on and stand:
		var o = pit_door(); var p: Dictionary = c.pit; var e: Vector3 = m.model.eye
		if o != null and Vector2(x + e.x - (p.x0 + p.x1) / 2, z + e.z - p.wall).length() < 1.25: near = o
		return
	if not W.cab or not W.on or seat != null or not c.seen: return
	var e := c.eye; var d := c.dir; var b := 1.0; var y: float = W.c.y
	for o in c.things:
		if absf(o.y - 1.1 - y) > 1.0 and not (o.cockpit and absf(o.y - e.y) < 1.8): continue
		var X: float = o.x - e.x; var Z: float = o.z - e.z; var l := Vector2(X, Z).length()
		if l > 1.7: continue
		var f := 0.7 if l < 0.45 else (X * d.x + Z * d.z) / l / maxf(0.3, Vector2(d.x, d.z).length()); var k := (1 - f) * 0.9 + l * 0.28
		if (f > 0.35 or l < 0.6) and k < b: b = k; near = o
	b = 1.1
	for i in c.seats.size():
		var o: Dictionary = c.seats[i]
		if absf(o.y - y) > 0.5 or c.taken.has(i): continue
		var X: float = o.x - e.x; var Z: float = o.z + 0.05 - e.z; var Y: float = o.y + 0.75 - e.y; var l := Vector2(X, Z).length()
		if l > 2.3 or absf(Z) > 1.5: continue
		var f := (X * d.x + Y * d.y + Z * d.z) / Vector3(X, Y, Z).length(); var k := (1 - f) * 1.8 + l * 0.16
		if f > 0.55 and k < b: b = k; spot = o
static func name_of(o: Dictionary) -> String: return str(int(o.row)) + str(o.let) if int(o.row) else ""
func use(o) -> void:
	if o == null: return
	if o.cockpit and o.to == 0 and m.s.wheels_down == 0 and not m.sys.ap.on and on: m.say("Switch the autopilot on first, then you can leave the cockpit"); return
	o.to = 0.0 if o.to else 1.0
	if o.sound == "cloth": m._play("step-grass" + ("0" if o.to else "1"), 0.35, 1.5)
	else: m._play("door-open" if o.to else "door-shut", 0.45, 1.0 if o.cockpit else 1.35)

# ---------------------------------------------------------------- sitting
## how you sit with nothing to hold: feet on the floor, hands on your legs
static var rest_ := {}
static func rest() -> Dictionary:
	if rest_.is_empty():
		if Pit.grips.is_empty(): Pit.grips = JSON.parse_string(FileAccess.get_file_as_string("res://data/seats.json"))
		var B: Dictionary = Pit.grips.REST; rest_ = {"lean": B.lean, "short": 0.0, "feet": {}, "hands": {}}
		for f in ["L", "R"]: var t: Array = B.feet[f]; rest_.feet[f] = [t[0], t[1], t[2], t[3]]; var h: Dictionary = B.hands[f]; var fd := Pit._v(h.f).normalized(); var n := Pit._v(h.n).normalized(); rest_.hands[f] = {"w": Pit._a(Pit._v(h.p) - fd * 0.092 - n * 0.022), "f": Pit._a(fd), "n": Pit._a(n), "g": Pit.LAP, "c": h.c}
	return rest_
func sit(o) -> void:
	if o == null: return
	seat = o; lamp = false; table = false; var e: Array = o.eye; var f: float = o.face; var c := cos(f); var n := sin(f); var ex: float = e[0] * (o.s if o.s else 1.0); o["at"] = Vector3(o.x + ex * c + e[2] * n, o.y + e[1], o.z - ex * n + e[2] * c)
	W.vx = 0.0; W.vz = 0.0; m.look = Vector2(0, 0.08); W.cam_yaw = f; W.yaw = f; m._play("step-grass1", 0.25, 0.8); m.say("Seat " + name_of(o) + ", " + CLASS[o.t] if int(o.row) else ("The crew's seat" if o.t == "crew" else "Seated " + CLASS[o.t]))
func get_up() -> void:
	var c := cur(); var o = seat
	if o == null or c == null: return
	seat = null; lamp = false; table = false; var d: Dictionary = c.decks[int(o.d)]; var A := 1.3
	for k in d.sec: if o.z > k.z0 - 0.2 and o.z < k.z1 + 0.4: A = k.A; break
	var side := 1.0 if absf(o.x) < 0.01 else signf(o.x); var f0: float = o.face; var tx: float = side * A if o.t in ["eco", "prem", "biz"] else (o.x + o.s * 0.30 if o.t == "first" else o.x - sin(f0) * 0.55); var tz: float = o.z - 0.10 if o.t == "first" else (o.z - 0.15 if int(o.row) else o.z - cos(f0) * 0.55); var best = null; var bd := 1e9
	for r in 14:
		for i in (16 if r else 1):
			var X := tx + cos(i * 0.3927) * r * 0.09; var Z := tz + sin(i * 0.3927) * r * 0.09; var l := Vector2(X - tx, Z - tz).length()
			if l < bd and not c.shut(X, Z, o.y): bd = l; best = Vector2(X, Z)
		if best != null: break
	if best == null: best = Vector2(side * A, o.z)
	var g = c.floor_at(best.x, best.y, o.y); W.c = Vector3(best.x, g if g != null else o.y, best.y); W.yaw = W.cam_yaw - m.look.x; W.cam_yaw = W.yaw; m.look.x = 0.0; W.vx = 0.0; W.vz = 0.0; W.fresh = true
func blind() -> int:
	var c := cur(); var b := -1; var bd := 0.62
	if c == null or seat == null: return -1
	for i in c.blinds.size():
		var q: Array = c.blinds[i]
		if int(q[0]) != int(seat.d) or signf(q[1]) != signf(seat.x) or absf(q[2] - seat.x) > 1.35: continue
		var l := absf(q[4] - (seat.z + (0.2 if seat.t == "first" else -0.12)))
		if l < bd: bd = l; b = i
	return b
func ahead():
	if seat != null and seat.t in ["eco", "prem"]:
		for o in cur().seats: if o.t == seat.t and o.d == seat.d and absf(o.x - seat.x) < 0.2 and absf(seat.z - o.z - seat.pit) < 0.1: return o
	return null
func act(k: String) -> void:
	match k:
		"bSitC":
			if seat != null: get_up()
			else: sit(spot)
		"bDoor":
			if at_door(): outside()
			else: use(near)
		"bBlind":
			var i := blind()
			if i >= 0: var b: Array = C.blinds[i]; var n: float = b[5] if b[7] == null else b[7]; b[7] = 0.04 if n > 0.7 else (1.0 if n > 0.3 else 0.5); m._play("step-grass0", 0.2, 1.9)
		"bLamp": lamp = not lamp; m._play("click", 0.5, 1.2)
		"bTable": table = not table; m._play("click", 0.5, 0.8)
		"bUp":
			if not on:
				if rise(): m.say("Left stick walks, right stick looks" if stand else "Left stick leans, right stick looks")
			else:
				var i := seat_near()
				if i >= 0: down(i); m.say(m.cams.seats()[i][0])
## b(id, shown, words)
func buttons(b: Callable) -> void:
	var nr := seat_near() if on else -1; var up: bool = m.view == "pilot" and not W.on and not m.cams.CAMS[m.cams.cur].has("part") and m.tug == null and (not on or nr >= 0)
	b.call("bUp", up, ("Get up" if m.P.kind == "airliner" else "Lean") if not on else (("Sit down: " + str(m.cams.seats()[nr][0]).to_lower() if stand else "Sit back") if nr >= 0 else ""))
	if not big():
		for i in ["bDoor", "bSitC", "bBlind", "bTable", "bLamp"]: b.call(i, false, "")
		return
	gaze(); var c := cur(); var d := at_door(); var i := blind() if seat != null else -1; var o = near; var sh := 0.0
	if i >= 0: sh = c.blinds[i][5] if c.blinds[i][7] == null else c.blinds[i][7]
	b.call("bDoor", d or o != null, ("Close the door" if c != null and c.want else "Open the door") if d else ((("Close the " if o.to else "Open the ") + ("curtain" if o.kind == "curtain" else "door")) if o != null else ""))
	b.call("bSitC", seat != null or spot != null, "Get up" if seat != null else (("Sit in " + name_of(spot) if int(spot.row) else ("Sit in the crew's seat" if spot.t == "crew" else "Sit down")) if spot != null else ""))
	b.call("bBlind", i >= 0, "Blind up" if sh > 0.7 else "Blind down"); b.call("bTable", ahead() != null, "Table up" if table else "Table down"); b.call("bLamp", seat != null and int(seat.row) != 0, "Light off" if lamp else "Reading light")

# ---------------------------------------------------------------- every picture
## cam: the camera, already in place. head: how the eyes stand in the plane, exactly (or null: they are outside)
func draw(dt: float, cam: Camera3D, head) -> void:
	up_t = up_t + dt if m.s.wheels_down == 0 else 0.0
	if C != null and cur() == null: drop()
	var c := cur()
	if c == null:
		# nobody waits at the door: ask for the shapes when you walk towards the plane
		if W.on and not W.cab and big() and Cabin.has(m.P.id) and Vector2(W.x - m.s.p[0], W.z - m.s.p[2]).length() < 60: fetch()
		return
	var inn: bool = W.cab and W.on; var pd = pit_door(); var look2: bool = on and stand and pd != null and pd.e > 0.01 and m.view == "pilot"
	if not inn: seat = null
	if c.want and m.s.wheels_down == 0: c.want = 0.0
	var E: Transform3D = head if head != null else G().affine_inverse() * cam.global_transform; var out: bool = not (inn or look2); var see: bool = not out or (c.open > 0.02 and m.view != "pilot" and E.origin.length() < 90)
	in_plane = E
	if see: _light(dt, c, not out)
	var a = ahead() if table and inn else null; c.tray.visible = a != null
	if a != null: c.tray.position = Vector3(seat.x, seat.y + (0.735 if seat.t == "prem" else 0.705), a.z + (0.565 if seat.t == "prem" else 0.515))
	c.update(dt, E, see, out)
	if inn: c.page_t -= dt; if c.page_t <= 0: c.page_t = 1.0; c.page.render_target_update_mode = SubViewport.UPDATE_ONCE; (c.page.get_child(0) as Control).queue_redraw()
	if inn and pd != null and pd.e > 0.01: m.need_pit()
	if m.pit != null and m.pit.leaf != null: m.pit.leaf.rotation.y = -1.75 * (pd.e * pd.e * (3 - 2 * pd.e)) if pd != null else 0.0
	# from the cabin you look back into the cockpit through its open door
	if m.pit != null and inn:
		var show_: bool = pd != null and pd.e > 0.01 and E.origin.z < c.pit.wall + 14.0; m.pit.visible = show_
		if show_: Air.put("g_pit_z", 0.0); m.pit.look(Transform3D(E.basis, E.origin - m.model.eye)); if m.pit.me != null: m.pit.me.visible = false
func _light(dt: float, c: Cabin, inn: bool) -> void:
	var sd: Vector3 = m.world.sun.global_transform.basis.z; var L: Dictionary = m.world.lit; c._all("u_sun", (G().basis.inverse() * sd).normalized()); c._all("u_sunc", L.sun * L.sun_i * L.ex * 0.3183 if L.has("sun") else Vector3.ONE)
	# in the evening the lamps turn soft and warm, at night dim and blue
	var n := maxf(clampf((0.16 - (0.0 if m.world.is_night() else sd.y)) / 0.2, 0, 1), 1.0 if m.world.is_night() else 0.0); night = night + (n - night) * (1 - exp(-dt * 0.8)) if dt > 0 else n
	c._all("u_mood", Vector3(lerpf(1, 0.62, night), lerpf(0.955, 0.66, night), lerpf(0.89, 0.95, night))); c._all("u_wash", Vector3(lerpf(1, 1.15, night), lerpf(0.90, 0.62, night), lerpf(0.78, 0.42, night))); c._all("u_dim", lerpf(1, 0.52, night)); c._all("u_lit", (1.0 if m.sys.power() else 0.16) if inn else 1.0)
	if absf((1.0 if m.s.wheels_down > 0 else m.s.g) - 1) > 0.35: bump_t = 12
	bump_t -= dt; var on_: bool = m.sys.run > 0.05 if m.s.wheels_down > 0 else (m.s.p[1] - World.height(m.s.p[0], m.s.p[2]) < 3000 or bump_t > 0)
	if (belt > 0) != on_:
		belt = 1.0 if on_ else 0.0
		if W.cab and W.on and dt > 0: m._play("chime", 0.35, 1.0)
	c._all("u_belt", belt)
	if seat != null and lamp: var e: Vector3 = seat.at; c._all("u_read", Vector4(e.x, e.y + 0.62, e.z - 0.05, 1)); c._all("u_rdir", Vector3(0, -1, -0.30).normalized())
	else: c._all("u_read", Vector4.ZERO)

## the pages on the seat screens: where we are, the numbers, a film of our own, and a welcome
class Page extends Control:
	const FT := 3.28084
	var i; var film := 0
	func _init(o) -> void: i = o; size = Vector2(1024, 640)
	func _t(s: String, x: float, y: float, f: int, c: String, a := 0, w := 600) -> void:
		var F: Font = i.m.H.F[w]; var l := F.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, f).x; draw_string(F, Vector2(x - (l if a == 2 else (l / 2 if a == 1 else 0.0)), y + f * 0.34), s, HORIZONTAL_ALIGNMENT_LEFT, -1, f, Color(c))
	func _draw() -> void:
		var m = i.m; var s = m.s; var w := 512.0; var h := 320.0; var to: String = m.nav.short_name(); var far: float = m.nav.far() if to != "" else 0.0; var v := Vector2(s.v[0], s.v[2]).length(); var hdg: float = Phys.attitude(s).x; var down: bool = s.wheels_down > 0
		# where we are
		draw_rect(Rect2(0, 0, w, h), Color("0a2338")); var pic: Texture2D = Pit.Screens.island() if not m.globe.on else null; var k := 0.10 if down else 0.014
		if pic != null: var S := World.SIZE * k; draw_texture_rect(pic, Rect2(w / 2 - s.p[0] * k - S / 2, h / 2 - s.p[2] * k - S / 2, S, S), false)
		if not m.globe.on:
			for a in World.AIRPORTS: var o: Vector2 = Vector2(w / 2 + (a.x - s.p[0]) * k, h / 2 + (a.z - s.p[2]) * k); var e: Vector2 = Vector2(a.dx, a.dz) * (a.get("len", 2400.0) / 2 * k); if o.distance_to(Vector2(w / 2, h / 2)) < 900: draw_line(o - e, o + e, Color("5a6a78"), maxf(2.0, 60 * k))
		var pl := PackedVector2Array(); for q in [[0, -20], [3, -8], [20, 4], [20, 8], [3, 3], [2, 14], [8, 19], [8, 22], [0, 19], [-8, 22], [-8, 19], [-2, 14], [-3, 3], [-20, 8], [-20, 4], [-3, -8]]: pl.append(Vector2(w / 2, h / 2) + Vector2(q[0], q[1]).rotated(deg_to_rad(hdg)))
		draw_colored_polygon(pl, Color("ff9a32"))
		draw_rect(Rect2(0, h, 1024, h), Color("40304a")); draw_rect(Rect2(w, 0, w, h), Color("0d1b2b")); draw_rect(Rect2(0, h - 58, w, 58), Color(0.03, 0.06, 0.10, 0.82)); _t("To " + to if to != "" else "Over the island", 16, h - 38, 24, "ffc27a", 0, 700); _t("%d km to go" % roundi(far / 1000) if to != "" else ("On the ground" if down else "In the air"), 16, h - 15, 19, "cfd9e2"); _t("%d ft" % (roundi(s.p[1] * FT / 10) * 10), w - 16, h - 38, 24, "ffffff", 2, 700); _t("%d km/h" % roundi(v * 3.6), w - 16, h - 15, 19, "cfd9e2", 2)
		# the numbers
		draw_rect(Rect2(w, 0, w, 54), Color("15283d")); _t("Your flight", w + 20, 28, 27, "ffc27a", 0, 700); _t(m.P.name, 2 * w - 20, 28, 20, "cfd9e2", 2); var mins := far / maxf(v, 1) / 60; var n := 0
		for q in [["Height", "%d m" % roundi(s.p[1])], ["Speed over ground", "%d km/h" % roundi(v * 3.6)], ["Outside", "%d \u00b0C" % roundi(15 - s.p[1] * 0.0065)], ["Heading", "%03d\u00b0" % (roundi(hdg) % 360)], ["Time in the air", "%d min" % floori(i.up_t / 60) if i.up_t > 0 else "-"], ["Arrival at " + to if to != "" else "Destination", "in %d min" % maxi(1, roundi(mins)) if to != "" and v > 20 else "-"]]:
			var Y := 82.0 + n * 41; n += 1; _t(q[0], w + 20, Y, 22, "93a7ba"); _t(q[1], 2 * w - 20, Y, 25, "ffffff", 2, 700); draw_rect(Rect2(w + 20, Y + 20, w - 40, 1), Color("1d334a"))
		# a film of our own: hills and a slow sun
		film = (film + 60) % 5400; var f := film / 5400.0; var stops := [[0.0, "2a3a6a"], [0.55, "e08a5a"], [0.75, "f6c37a"], [1.0, "40304a"]]
		for q in 3: draw_polygon(PackedVector2Array([Vector2(0, h + h * stops[q][0]), Vector2(w, h + h * stops[q][0]), Vector2(w, h + h * stops[q + 1][0]), Vector2(0, h + h * stops[q + 1][0])]), PackedColorArray([Color(stops[q][1]), Color(stops[q][1]), Color(stops[q + 1][1]), Color(stops[q + 1][1])]))
		draw_circle(Vector2(w * (0.3 + f * 0.4), h + h * (0.36 + f * 0.3)), 24, Color("ffe9b8"))
		for j in 4:
			var R := PackedVector2Array([Vector2(0, 2 * h)])
			for X in range(0, 513, 16): R.append(Vector2(X, h + h * (0.56 + j * 0.10) - sin(X * 0.011 * (j + 1) + film * 0.01 * (j + 1) + j * 2) * (26 - j * 4) - sin(X * 0.031 + j) * 8))
			R.append(Vector2(w, 2 * h)); draw_colored_polygon(R, Color(["8a5a6a", "5e4460", "3c3150", "1e1c34"][j]))
		draw_rect(Rect2(20, 2 * h - 20, w - 40, 4), Color(1, 1, 1, 0.28)); draw_rect(Rect2(20, 2 * h - 20, (w - 40) * f, 4), Color.WHITE); _t("Hills at dusk", 20, 2 * h - 40, 20, "ffffff")
		draw_rect(Rect2(w, h, w, h), Color("f2efe8")); draw_rect(Rect2(w, h + h * 0.66, w, 4), Color("c8a76a")); _t("Welcome on board", w * 1.5, h * 1.36, 46, "22313f", 1, 700); _t(m.P.name, w * 1.5, h * 1.54, 25, "5d6a75", 1); _t("Please fasten your seat belt" if down else "Films, music and the map: touch the screen", w * 1.5, h * 1.80, 21, "5d6a75", 1)

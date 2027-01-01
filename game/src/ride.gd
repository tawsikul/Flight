extends RefCounted
## Sharing a plane (game.js, crew.js): sit with a friend, look out of their windows, ask for the controls and hand them back; the pilots you see
## through the glass; and typed messages that everybody on the radio hears read out loud.
const Parts := preload("res://src/parts.gd")
const Net := preload("res://src/net.gd")
const Phys := preload("res://src/phys.gd")
const World := preload("res://src/world.gd")
const Person := preload("res://src/person.gd")
const Pit := preload("res://src/pit.gd")
const Inside := preload("res://src/inside.gd")
const DRESS := {"prop": "ga", "fighter": "jet", "airliner": "cap"}
const SK := ["a", "b", "c"]

var m
var on := false; var id := ""; var r := 0; var own := ""; var named := ""; var have := false; var ask_t := 0.0; var back_t := 0.0; var down := false      # I sit in a friend's plane
var gave := 0; var last_u = null; var hp := Vector3.ZERO; var asked_at := -1e9; var busy := false      # gave: I let a friend in my plane fly it

func setup(game) -> void: m = game
static func called(d: Dictionary) -> String: return d.n if d.n != "" else "Your friend"
func by_luck(k: int): for d in m.net.peers.values(): if d.r == k: return d; return null
func id_of(k: int) -> String:
	for i in m.net.peers: if m.net.peers[i].r == k: return i
	return ""
func company() -> Array:
	var L := []
	for d in m.net.peers.values(): if (d.r == r or d.rd == r) if on else (d.rd == m.net.luck and not d.down): L.append(d)
	return L
func sitter(i: int): for d in company(): if d.st == i: return d; return null
func seat() -> int: return m.inside.my_seat if m.inside.on else int(m.cams.CAMS[m.cams.cur].get("seat", m.inside.my_seat)) if m.view == "pilot" else m.inside.my_seat
static func seats_of(plane: String) -> Array:
	if Pit.grips.is_empty(): Pit.grips = JSON.parse_string(FileAccess.get_file_as_string("res://data/seats.json"))
	return Pit.grips.SEATS.get(plane, Pit.grips.SEATS.c172)

## what the others are told about it
func report() -> Dictionary:
	var o := {}; var i = m.inp; var now := Net.now()
	if on: o["rd"] = r
	if seat() > 0: o["st"] = seat()
	if gave: o["gv"] = gave
	if m.cams.crowd and not on: o["k"] = [snappedf(i.throttle, 0.01), i.flaps, i.gear, i.spoilers, 1.0 if m.parked else 0.0, snappedf(i.trim, 0.001)]
	if on and have and now > back_t: o["u"] = [snappedf(i.pitch, 0.001), snappedf(i.roll, 0.001), snappedf(i.yaw, 0.001), snappedf(i.throttle, 0.001), i.flaps, i.gear, i.spoilers, 1.0 if m.parked else 0.0, snappedf(i.trim, 0.001)]
	if on and ask_t > now: o["ask"] = 1
	if not on: for x in m.s.dmg: if x > 0: o["dm"] = Array(m.s.dmg).map(func(v): return snappedf(v, 0.01)); break
	if m.inside.on and m.inside.stand: o["rm"] = [snappedf(m.inside.x, 0.01), snappedf(m.inside.z, 0.01), snappedf(m.inside.yaw, 0.01), snappedf(m.inside.speed, 0.01), snappedf(m.inside.low, 0.01)]
	if mine_ty != null and now - mine_ty[3] < 6000: o["ty"] = mine_ty.slice(0, 3)
	return o

# ---------------------------------------------------------------- getting in and out
func beside() -> String:      # the friend's plane I stand next to, if it stands still
	if not m.crew.on or m.crew.cab: return ""
	for k in m.net.peers:
		var d: Dictionary = m.net.peers[k]; var o = m.friends.others.get(k)
		if o == null or d.rd or d.down or d.far or Vector2(d.f[3], d.f[5]).length() >= 1.5: continue
		var g: Transform3D = o.model.transform; var P: Dictionary = o.P; var D: Array = m.crew.DOOR.get(P.id, m.crew.DOOR.c172); var l := Vector2(m.crew.x - g.origin.x, m.crew.z - g.origin.z).length()
		if P.kind == "airliner":
			if l < maxf(P.span, P.length) / 2 + 4: return k
			continue
		var w: Vector3 = g * Vector3(D[0], 0, D[1])
		if Vector2(m.crew.x - w.x, m.crew.z - w.z).length() < 4.5 or l < 4.5: return k
	return ""
func board(k: String) -> void:
	var d = m.net.peers.get(k)
	if d == null or d.rd or d.down or d.far or not m.planes.has(d.plane): return
	var taken := [d.st]; for e in m.net.peers.values(): if e.rd and e.rd == d.r: taken.append(e.st)
	var n := seats_of(d.plane).size(); var sit := -1
	for i in range(1, n + 1): if sit < 0 and not (i % n) in taken: sit = i % n
	if sit < 0: m.say("No free seat in that plane"); return
	if not Parts.have(d.plane): m.with_plane(d.plane, board.bind(k)); return
	m._fade(func() -> void:
		var mine: String = own if on else m.P.id
		if m.screen != "fly": m._show("fly")
		m.crew.reset(); gave = 0; on = true; id = k; r = d.r; own = mine; named = called(d); have = false; ask_t = 0.0; back_t = 0.0; down = false; m.inside.my_seat = sit; settle_in(d, sit); m.say("You are in " + named + "'s plane: " + str(seats_of(m.P.id)[sit].name).to_lower()))
func settle_in(d: Dictionary, sit: int) -> void:
	m.cams.crowd = true
	if m.P.id != d.plane: m.fit(d.plane)
	m.stand = {}; m.pushed = false; m.tug = null; m.yard.drive = null; m.s = Phys.spawn(m.P, d.f[0], d.f[2], 0.0, World); var s = m.s; _place(d); s.crashed = ""; m.sys.fresh(false); m.fx.clear(); m.H.over.visible = false; m.owed = 0.0; m.cam_fresh = true; m.look = Vector2.ZERO; m.inside.my_seat = sit; m.cams.pick(m.cams.SEAT_CAMS[sit])
func _place(d: Dictionary) -> void:
	var s = m.s
	for i in 3: s.p[i] = d.f[i]; s.v[i] = d.f[3 + i]
	for i in 4: s.q[i] = d.f[6 + i]
## back to my own plane on the runway
func leave(why := "") -> void:
	if not on: return
	_out(); m.start(false)
	if why != "": m.say(why)
func _out() -> void:
	on = false; m.cams.crowd = false; m.inside.on = false; m.inside.my_seat = 0
	if m.P.id != own: m.fit(own)
	m.cams.pick("captain")
## out through the door, on foot beside my friend's plane; my own plane waits on the runway
func step_out() -> void:
	m._fade(func() -> void:
		if not on or not m.crew.out(): return
		var c = m.crew; var at := Vector3(c.x, c.y, c.z); var y: float = c.yaw; _out(); m.start(false); c.on = true; c.back = "captain"; c.put(at, y); c.hull = null; c.hull_id = ""; m.cams.use("walk"); m.cams.id = "walk"; m.say("Your own plane is on the runway"))
func controls() -> void:      # the button: ask, hand back, give, take
	var now := Net.now()
	if on:
		if have: back_t = now + 1500
		else: ask_t = now + 4000; m.say("You asked for the controls")
	elif gave: take_back()
	else:
		var L := company()
		if not L.is_empty(): gave = L[0].r; last_u = null; hp = Vector3.ZERO; m.say(called(L[0]) + " has the controls")
func take_back() -> void: gave = 0; last_u = null; m.say("You have the controls")

## one picture as a passenger: my copy of the plane does what theirs does
func step(dt: float) -> void:
	var d = m.net.peers.get(id); var T = m.net.tracks.get(id); var s = m.s; var inp = m.inp; var P: Dictionary = m.P
	if busy: return
	if d == null or d.rd: leave(named + " is gone"); return
	if d.far or Vector2(d.f[0], d.f[2]).length() > 200000: _follow(d); return
	if T == null or T.last == null: return
	if d.plane != P.id and m.planes.has(d.plane): var sn: int = m.inside.my_seat; settle_in(d, sn if sn < seats_of(d.plane).size() and sn != d.st else 1); s = m.s; P = m.P
	if d.down and not down: m.say(named + " crashed. Wait for the restart")
	down = d.down
	if seat() == d.st and m.view == "pilot" and not m.inside.on:
		for j in seats_of(P.id).size(): if sitter(j) == null: m.inside.my_seat = j; m.cams.pick(m.cams.SEAT_CAMS[j]); break
	var h: bool = d.gv == m.net.luck
	if h != have: have = h; ask_t = 0.0; m.say("You have the controls" if h else named + " has the controls")
	if not have:
		if d.k != null: inp.throttle = d.k[0]; inp.flaps = clampi(roundi(d.k[1]), 0, P.flaps.size() - 1); inp.gear = 1 if d.k[2] > 0.5 else 0; inp.spoilers = clampi(roundi(d.k[3]), 0, 2); m.parked = d.k[4] > 0.5; inp.trim = d.k[5]
		inp.roll = d.c[0]; inp.pitch = d.c[1]; inp.yaw = d.c[2]
	m.sys.tick(dt, P, s, inp); m.sys.say = null
	if T.at(Net.now()): s.p[0] = T.p.x; s.p[1] = T.p.y; s.p[2] = T.p.z; s.q[0] = T.q.x; s.q[1] = T.q.y; s.q[2] = T.q.z; s.q[3] = T.q.w
	var e := 1 - exp(-dt * 9); var Q := Quaternion(s.q[0], s.q[1], s.q[2], s.q[3]); var up := Q * Vector3.UP; var was := Vector3(s.v[0], s.v[1], s.v[2])
	for i in 3: s.v[i] += (d.f[3 + i] - s.v[i]) * e
	var v := Vector3(s.v[0], s.v[1], s.v[2])
	if dt > 0:
		var a := (v - was) / dt; s.g += (clampf(up.y + a.dot(up) / 9.81, -4, 10) - s.g) * minf(1, dt * 5); var b := Q.inverse() * (a + Vector3(0, 9.81, 0)); var k := minf(1, dt * 14)
		for i in 3: s.feel[i] += (clampf(b[i], -40, 90) - s.feel[i]) * k
	s.thr += (d.thr - s.thr) * e; s.gear = d.gear; s.ail = d.c[0]; s.el = d.c[1]; s.rud = d.c[2]; s.flap = d.c[3]; s.spoil = d.c[4]; s.burner = d.c[5]; s.rev = move_toward(s.rev, 1.0 if d.rv else 0.0, dt)
	var A := Phys.air(s.p[1]); var l := Q.inverse() * v; var low: bool = s.p[1] - World.height(s.p[0], s.p[2]) < P.gearH + 0.3 and d.gear > 0.5; s.ias = v.length() * sqrt(A[0] / 1.225); s.mach = v.length() / A[2]; s.alpha = atan2(-l.y, -l.z) if v.length() > 15 else 0.0; s.wheels_down = 3 if low else 0; s.air_t = 0.0 if low else 1.0; s.stall = 0.0; s.crashed = ""
	for i in s.on.size(): s.on[i] = 1 if low else 0
	for i in 4: s.dmg[i] = d.dm[i] if d.dm != null else 0.0
	m.owed = 0.0
func _follow(d: Dictionary) -> void:
	busy = true; var real: bool = d.o[0] != 0 or d.o[1] != 0; var ok: bool = await m.follow_to(d if real else null, called(d)); busy = false; var e = m.net.peers.get(id)
	if not ok or e == null: leave("Could not follow " + named); return
	m.net.tracks.clear(); _place(e)
## a friend in my plane is flying it: their stick moves mine. Moving my own stick firmly takes it back
func hand_over(dt: float) -> void:
	var d = by_luck(gave); var st: Vector2 = m.stick_r
	if d == null or d.rd != m.net.luck or absf(st.x) > 0.45 or absf(st.y) > 0.45 or Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_RIGHT): take_back(); return
	var u = d.u; var inp = m.inp
	if u == null:
		if last_u != null: take_back()
		return
	hp = hp.lerp(Vector3(clampf(u[0], -1, 1), clampf(u[1], -1, 1), clampf(u[2], -1, 1)), 1 - exp(-dt * 16)); inp.pitch = hp.x; inp.roll = hp.y; inp.yaw = hp.z
	if last_u != null:
		var ch := func(i: int) -> bool: return absf(u[i] - last_u[i]) > 0.003
		if ch.call(3): inp.throttle = clampf(u[3], 0, 1)
		if ch.call(4): inp.flaps = clampi(roundi(u[4]), 0, m.P.flaps.size() - 1)
		if ch.call(5) and not m.P.fixedGear and m.s.wheels_down == 0: inp.gear = 1 if u[5] > 0.5 else 0
		if ch.call(6): inp.spoilers = clampi(roundi(u[6]), 0, 2)
		if ch.call(7): m.parked = u[7] > 0.5
		if ch.call(8): inp.trim = clampf(u[8], -1, 1)
	last_u = u
## every moment on the glass
func look_after() -> void:
	m.cams.crowd = on or not company().is_empty()
	if gave and not m.cams.crowd: take_back()
	if not on and not gave and Net.now() - asked_at > 5000: for d in company(): if d.ask: asked_at = Net.now(); m.say(called(d) + " asks for the controls"); break
	if not m.cams.fits(m.cams.id): m.inside.my_seat = 0; m.cams.pick("captain")

# ---------------------------------------------------------------- the people you see
var out_ := {}                          # key -> {p, node, kind, mem}
func _kind(P: Dictionary) -> String: return DRESS.get("fighter" if P.get("mil", false) else P.kind, "ga")
## somebody in a seat, seen from outside, as part of that plane
func _show_at(key: String, node: Node3D, P: Dictionary, sit: int, skin: String, dt: float, seen: Dictionary) -> void:
	var o = out_.get(key); var kind := _kind(P)
	if o != null and (not is_instance_valid(o.p) or o.node != node or o.kind != kind):
		if is_instance_valid(o.p): o.p.queue_free()
		o = null
	if o == null: var p := Person.new(); node.add_child(p); p.setup(kind, skin); p.recorded = false; o = {"p": p, "node": node, "kind": kind}; out_[key] = o
	seen[key] = true; var L := seats_of(P.id); var S: Dictionary = L[mini(sit, L.size() - 1)]; var q: Person = o.p; q.visible = true; var t: float = S.get("turn", 0.0); var at := Pit._v(S.get("body", S.at))
	q.pose({"mode": "sit", "speed": 0.0, "seat": Inside.rest(), "look": [sin(Time.get_ticks_msec() * 0.0005 + hash(key) % 7) * 0.22, -0.05]}, dt); q.rotation = Vector3(0, t, 0); q.position = Pit._v(P.eye) + at - (q.sit_eye as Vector3).rotated(Vector3.UP, t)
func people(dt: float) -> void:
	var seen := {}; var cam: Vector3 = m.cam.global_position; var near := func(g: Node3D, P: Dictionary) -> bool: var l: float = (g.global_transform * Pit._v(P.eye)).distance_to(cam); return l < (160.0 if P.kind == "airliner" else 450.0)
	if m.screen != "home" and m.view != "pilot" and m.s.crashed == "" and near.call(m.model, m.P):
		if not m.crew.on: _show_at("me", m.model, m.P, mini(m.inside.my_seat, seats_of(m.P.id).size() - 1), "a", dt, seen)
		for d in company(): if d.rm == null or m.P.kind != "airliner": _show_at("in%d" % d.r, m.model, m.P, d.st, SK[absi(hash(d.r)) % 3], dt, seen)
	for k in m.net.peers:
		var d: Dictionary = m.net.peers[k]; var o = m.friends.others.get(k)
		if o == null or not o.model.visible or d.down or d.rd or not near.call(o.model, o.P): continue
		if d.w == null: _show_at("p" + k, o.model, o.P, d.st, SK[absi(hash(k)) % 3], dt, seen)
		for e in m.net.peers.values(): if e.rd == d.r and e.rd != 0: _show_at("in%d" % e.r, o.model, o.P, e.st, SK[absi(hash(e.r)) % 3], dt, seen)
	for k in out_.keys():
		if seen.has(k): continue
		if is_instance_valid(out_[k].p): out_[k].p.queue_free()
		out_.erase(k)
	# and those beside me in the cockpit
	if m.pit != null and m.pit.ok:
		var L := {}
		if m.view == "pilot":
			for d in company(): L[d.r] = {"seat": d.st, "skin": SK[absi(hash(d.r)) % 3], "flies": gave == d.r if not on else (d.r == r and d.gv == 0) or (d.rd == r and (by_luck(r) if by_luck(r) != null else {"gv": 0}).gv == d.r), "rm": d.rm}
		m.pit.mates(L, _kind(m.P), dt)

# ---------------------------------------------------------------- typed messages
var mine_ty = null; var voice := -1; var heard := {}
func voice_name() -> String: return "Man %d" % (voice + 1) if voice < 7 else "Woman %d" % (voice - 6)
func pick_voice(next := false) -> void:
	if voice < 0 or voice > 11: var c := ConfigFile.new(); c.load("user://flight.cfg"); voice = int(c.get_value("game", "say-voice", randi() % 7)); m._save("say-voice", voice)
	if next: voice = (voice + 1) % 12; m._save("say-voice", voice); m.radio.speak("Radio check", voice, voice_name(), m)
func send(t: String) -> bool:
	var q := ""; for ch in t: q += " " if ch.unicode_at(0) < 32 or ch.unicode_at(0) == 127 else ch
	while "  " in q: q = q.replace("  ", " ")
	q = q.strip_edges().left(140)
	if q == "": return false
	pick_voice(); mine_ty = [int(Time.get_unix_time_from_system() * 1000) % 1000000000, q, voice, Net.now()]; m.radio.speak(q, voice, "You", m); return true
func hear(d: Dictionary) -> void:
	var t = d.ty
	if heard.get(d.r) == t[0]: return
	heard[d.r] = t[0]; m.radio.speak(t[1], int(t[2]), (d.n if d.n != "" else "A friend") + (", tower" if d.tw else ""), m)

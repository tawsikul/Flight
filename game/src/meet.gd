extends RefCounted
## Asking a friend to fly in formation, and getting there fast (meet.js). One asks, the other says yes, and then both planes turn towards each other by
## themselves. The leader turns on to a steady course just in time, the other one comes up from behind and slides on to the wing.
const World := preload("res://src/world.gd"); const Ride := preload("res://src/ride.gd")
const KT := 1.94384
const SIDE := {"prop": 84.0, "airliner": 238.0, "fighter": 285.0}; const HURRY := {"prop": 118.0, "airliner": 325.0, "fighter": 560.0}      # knots: side by side, and hurrying to each other
const SLOW := {"prop": 0.7, "airliner": 0.8, "fighter": 3.2}; const TURN := {"prop": 7.0, "airliner": 8.5, "fighter": 21.0}      # how hard they brake and turn, m/s2
const FAR := {"prop": 1300.0, "airliner": 3000.0, "fighter": 14000.0}      # further away than this (metres) the one who joins is brought up close at once
var m; var out = null; var ans = null; var ask = null; var M = null; var pal := ""; var seq := randi() % 1000000; var heard := {}; var box: PanelContainer; var word: Label

func setup(game) -> void:
	m = game; var H = m.H; box = PanelContainer.new(); box.visible = false; box.add_theme_stylebox_override("panel", H.box(H.GLASS, Color.TRANSPARENT, 0, 12, 14, 11)); box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 9); box.add_child(v); word = Label.new(); word.add_theme_font_override("font", H.F[600]); word.add_theme_font_size_override("font_size", 18); word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(word)
	var r := HBoxContainer.new(); r.add_theme_constant_override("separation", 10); v.add_child(r)
	for yes in [true, false]:
		var b := Button.new(); b.text = "Accept" if yes else "No"; b.focus_mode = Control.FOCUS_NONE; b.custom_minimum_size = Vector2(120, 46); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.add_theme_font_override("font", H.F[600]); b.add_theme_font_size_override("font_size", 17); b.add_theme_color_override("font_color", H.DARK if yes else Color.WHITE)
		for q in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(q, H.box(H.WARM if yes else Color(1, 1, 1, 0.12), Color.TRANSPARENT if yes else H.LINE, 0 if yes else 1, 7))
		b.pressed.connect(answer.bind(yes)); r.add_child(b)
	H.topc.add_child(box); H.topc.move_child(box, 2)
func _peer(id: String): return m.net.peers.get(id)
static func _wrap(a: float) -> float: return atan2(sin(a), cos(a))
func _chime(v: float, r: float) -> void: m._play("chime", v, r)
func _tell(t: String, s := 4.0) -> void: m.say(t, s)
static func _up(d: Dictionary) -> bool: return d.f[1] - World.height(d.f[0], d.f[2]) > 60 and Vector2(d.f[3], d.f[5]).length() > 25
func _i_fly() -> bool: return m.s.wheels_down == 0 and m.s.crashed == "" and m.s.p[1] - World.height(m.s.p[0], m.s.p[2]) > 60

# ---------------------------------------------------------------- asking and answering. role 1: you lead, I come to you. role 2: I lead, you come to me
func request(id: String, role: int) -> void:
	var d = _peer(id)
	if d == null: return
	var Q: Dictionary = m.planes.get(d.plane, m.P)
	if (Q.kind == "prop") != (m.P.kind == "prop"): _tell("A %s and a %s cannot fly side by side: one is far too slow for the other" % [m.P.short, Q.short], 5); return
	seq += 1; out = {"to": d.r, "id": id, "role": role, "n": seq, "t": _now(), "name": Ride.called(d)}; stop(true); _tell(("Asked %s to lead" if role == 1 else "Offered to lead %s") % out.name + ". Waiting for the answer"); _chime(0.6, 1.2)
func answer(yes: bool) -> void:
	if ask == null: return
	var q: Dictionary = ask; ask = null; _show(); ans = {"to": q.r, "n": q.n, "yes": 1 if yes else 0, "t": _now()}; _chime(0.6, 1.6 if yes else 0.8)
	if yes: begin(q.id, "lead" if q.role == 1 else "follow")
func _show() -> void:
	box.visible = ask != null
	if ask != null: word.text = ask.name + (" wants you to lead a formation" if ask.role == 1 else " wants to lead you in formation")
static func _now() -> float: return Time.get_ticks_msec()

# ---------------------------------------------------------------- flying to each other
func begin(id: String, role: String) -> void:
	var d = _peer(id)
	if d == null: return
	M = {"id": id, "role": role, "t": 0.0, "st": "go", "name": Ride.called(d), "near": 0.0, "mine": 0.0, "wait": false, "gone": 0.0, "jump": false, "sure": false, "hdg": 0.0, "alt": 0.0, "was": null, "w": 0.0, "sd": 0.0, "sw": 0.0, "br": false, "D": 0.0, "moved": false}
	pal = ""; m.arms.unlock(true); m.arms.take()
	if m.flock.J != null: m.flock.stop(true)
	_tell("You lead. Both planes fly to each other" if role == "lead" else M.name + " leads. Both planes fly to each other")
func stop(quiet := false) -> void:
	if M == null: return
	M = null
	if m.P.spoilers: m.inp.spoilers = 0
	if not quiet: _tell("Meeting called off", 3)
func steering() -> bool: return M != null and not M.wait and M.st != "mine" and not (M.role == "follow" and M.jump and not _i_fly())
func step(dt: float, left: float) -> void:
	var t := _now(); var net = m.net; var s = m.s; var inp: Dictionary = m.inp
	if out != null and t - out.t > 45000: _tell(out.name + " did not answer", 3); out = null
	if ans != null and t - ans.t > 7000: ans = null
	if ask != null and (t - ask.t > 2500 or _peer(ask.id) == null): ask = null; _show()
	for id in net.peers:
		var d: Dictionary = net.peers[id]; var rq = d.get("rq"); var ra = d.get("ra")
		if rq != null and int(rq[0]) == net.luck and not (ans != null and ans.n == int(rq[2])) and heard.get(id) != int(rq[2]):
			if ask == null: ask = {"id": id, "r": d.r, "role": int(rq[1]), "n": int(rq[2]), "t": t, "name": Ride.called(d)}; _show(); _chime(0.9, 1.4)
			elif ask.id == id: ask.t = t
		if rq != null and ans != null and ans.n == int(rq[2]): heard[id] = int(rq[2])
		if out != null and ra != null and int(ra[0]) == net.luck and int(ra[1]) == out.n:
			var o: Dictionary = out; out = null
			if int(ra[2]) == 1: _chime(0.9, 1.6); begin(id, "follow" if o.role == 1 else "lead")
			else: _tell(o.name + " said no")
	if M == null or dt <= 0: return
	var d = _peer(M.id)
	if d == null or d.rd != 0 or d.down or s.crashed != "": stop(true); _tell("The meeting is off", 3); return
	M.t += dt; var mt = d.get("mt")
	if M.t > 12 and not (mt != null and int(mt[0]) == net.luck) and not (M.role == "follow" and M.st == "join"):
		M.gone += dt
		if M.gone > 4: var n: String = M.name; stop(true); _tell(n + " called it off", 3); return
	else: M.gone = 0.0
	# somebody still stands on the ground: wait for them. A follower on the ground, or far away, is brought up close at once
	var P: Dictionary = m.P; var me := _i_fly(); var he := _up(d); var o = m.friends.others.get(M.id)
	if not he or (d.far and M.role == "lead") or (not me and M.role == "lead"):
		if not M.wait: M.wait = true; _tell("Take off. " + M.name + " joins you in the air" if not me else "Waiting for " + M.name + ("" if d.far else " to take off"), 5)
		return
	M.wait = false
	if d.far or o == null: return
	var g: Vector3 = o.model.position; var V := Vector3(d.f[3], d.f[4], d.f[5]); var r := g - Vector3(s.p[0], s.p[1], s.p[2]); var D := Vector2(r.x, r.z).length(); var Q: Dictionary = m.planes.get(d.plane, P); var gap: float = (P.span + Q.span) / 2
	var here := atan2(s.v[0], -s.v[2]); var kind: String = Q.kind; var side: float = minf(SIDE[P.kind], SIDE[kind]); M.D = sqrt(D * D + r.y * r.y)
	if M.role == "follow" and (not me or D > FAR[P.kind]):
		if not M.jump and (not me or M.t > 1.5):
			M.jump = true; m._fade(func() -> void:
				if M != null and _peer(M.id) != null:
					m.start("meet")
					if m.crew.on or m.view != "chase": m.cams.pick("chase"))
		return
	# your own stick wins
	if Vector2(m.stick_r.x, m.stick_r.y).length() > 0.25: M.mine += dt
	else: M.mine = 0.0
	if M.mine > 0.5:
		if M.role == "lead" and M.st != "mine": M.st = "mine"; _tell("You fly. " + M.name + " still joins you")
		elif M.role == "follow": stop(); return
	if m.sys.ap.on: m.sys.engage(false, s, m._heading())
	if P.kind != "prop": side = maxf(side, SIDE[P.kind] * 0.8)      # never so slow for a small friend that I fall out of the sky
	var lag := dt + left; var rho := sqrt(exp(-s.p[1] / 9300.0)); var tas := func(k: float) -> float: return k / KT / rho
	if M.role == "lead":
		if M.D < gap + 70:
			M.near += dt
			if M.near > 4: var n: String = M.name; M = null; _tell(n + " is on your wing. You have the controls", 5); _chime(0.8, 1.8); inp.throttle = s.thr; return
		else: M.near = 0.0
		if M.st == "mine": return
		# either towards him first and then round on to his course, or, if he is already close behind, straight on to his course at once
		var vl := Vector2(s.v[0], s.v[2]).length(); var hv := Vector2(V.x, V.z).length(); var vf: float = maxf(hv, tas.call(HURRY[kind]) * 0.92); var w: float = TURN[P.kind] / maxf(40, vl); var away := atan2(-r.x, r.z); var his := atan2(V.x, -V.z); var to := atan2(r.x, -r.z); var full := 3 + PI / w
		if not M.sure:
			M.sure = true; var near := D / maxf(12, vf - tas.call(side)) + absf(_wrap(away - here)) / w * 0.5; var meets := 3 + absf(_wrap(to - here)) / w + full + maxf(0, D - full * vf) / (vf + vl)
			if near < meets: M.st = "turn"; M.hdg = away
		if M.st == "go":
			var c := his if absf(_wrap(his - to)) > 2.2 else away
			if D < (3 + absf(_wrap(c - here)) / w) * vf + 500: M.st = "turn"; M.hdg = c
		if M.st == "turn" and absf(_wrap(M.hdg - here)) < 0.12: M.st = "hold"
		if M.alt == 0.0: M.alt = maxf(s.p[1], 700.0 if P.kind == "prop" else 1500.0)
		m.arms._steer(dt, lag, to if M.st == "go" else M.hdg, M.alt, minf(HURRY[P.kind], side * 1.25) if M.st == "go" else side); return
	# ---- the one who joins. The leader says which course he will fly, so I can already now fly to the place where he will be ----
	var vl := maxf(20, Vector2(V.x, V.z).length()); var was := atan2(V.x, -V.z); var plan = mt[3] / 1000.0 if mt != null and int(mt[0]) == net.luck and mt[2] > 0 and mt[2] < 3 else null; var psi: float = was if plan == null else plan; var a := _wrap(psi - was); var f := Vector2(sin(psi), -cos(psi)); var rt := Vector2(cos(psi), sin(psi)); var p := Vector2(r.x, r.z)
	if M.was != null: var w1: float = absf(_wrap(was - M.was)) / dt; M.w += (w1 - M.w) * minf(1, dt)
	M.was = was
	if absf(a) > 0.08:
		var w := maxf(M.w, 0.7 * TURN[kind] / vl); var R := vl / w; var t1 := absf(a) / w + (0.0 if M.w > 0.03 else 1.5); var fw := R * sin(absf(a)); var sd := signf(a) * R * (1 - cos(a)); var f0 := Vector2(sin(was), -cos(was)); var r0 := Vector2(cos(was), sin(was)); p += f0 * fw + r0 * sd - f * (vl * t1)
	var meeting: bool = plan == null and mt != null and int(mt[2]) == 0 and D > 2500; var back: float = {"prop": 90.0, "airliner": 420.0, "fighter": 200.0}[P.kind]; var q := -p.dot(rt)
	if M.sd == 0.0 or absf(q) > 900: M.sd = 1.0 if q >= 0 else -1.0
	var ev: Vector2 = p - f * back + rt * (M.sd * (gap + 25)); var e := maxf(1e-3, ev.length()); var u := ev / e; var ahead := u.dot(f) < 0; var most: float = tas.call(HURRY[P.kind]); var least: float = tas.call(SIDE[P.kind]) * 0.78; var vv := f * vl
	# come closer only as fast as I can still stop: the last stretch slows down by itself
	var cl: float = sqrt(2 * SLOW[P.kind] * 0.7 * e) * clampf(e / 60, 0.2, 1); var b := vv.dot(u); cl = minf(cl, -b + sqrt(maxf(0, b * b - (vl * vl - most * most)))); var wv := vv + u * cl; var go := atan2(wv.x, -wv.y); var sp := wv.length()
	if meeting: go = atan2(r.x, -r.z); sp = most
	elif e > 300 and (sp < least or (absf(_wrap(go - psi)) > 1.5 and ahead and e < 5000)):      # too far forward: swing from side to side until he has come past
		var s1 := ev.dot(rt)
		if M.sw == 0.0 or s1 * M.sw < -500: M.sw = 1.0 if s1 >= 0 else -1.0
		go = psi + M.sw * acos(clampf(wv.dot(f) / least, 0.15, 1)); sp = least
	var want := sp * KT * rho; var v3 := Vector3(s.v[0], s.v[1], s.v[2]).length()
	if P.spoilers:
		var br := v3 * KT * rho > want + 18
		if br != M.br: M.br = br; inp.spoilers = 1 if br else 0
	var rel := Vector2(s.v[0] - V.x, s.v[2] - V.z).length(); m.arms._steer(dt, lag, go, maxf(g.y + V.y * 3 - 4, 200), want, true)
	# (only once I know what the leader is going to do: right after the yes he may still be about to turn away)
	if mt != null and int(mt[2]) > 0 and M.D < gap + {"prop": 260, "airliner": 900, "fighter": 620}[P.kind] and absf(r.y) < 220 and absf(a) < 0.35 and absf(_wrap(was - here)) < 0.5 and rel < {"prop": 14, "airliner": 28, "fighter": 30}[P.kind]:
		pal = M.id; var right := -r.x * rt.x - r.z * rt.y; var n: String = M.name
		if P.spoilers: inp.spoilers = 0
		M = null; m.flock.join("form", pal, "right" if right >= 0 else "left", false, true); _tell("Sliding on to " + n + "'s wing")
## where to put my plane when it starts in the air behind the leader
func where() -> Dictionary:
	var d: Dictionary = _peer(M.id); var o = m.friends.others.get(M.id); var g: Vector3 = o.model.position if o != null else Vector3(d.f[0], d.f[1], d.f[2]); var psi := atan2(d.f[3], -d.f[5]); var P: Dictionary = m.P; var k: float = {"prop": 380.0, "fighter": 1300.0}.get(P.kind, 1200.0)
	var X := g.x - sin(psi) * k + cos(psi) * 160; var Z := g.z + cos(psi) * k + sin(psi) * 160; var y := maxf(g.y, World.height(X, Z) + 300); M.jump = true
	return {"x": X, "y": y, "z": Z, "hdg": rad_to_deg(psi), "V": maxf(Vector2(d.f[3], d.f[5]).length() + 25, SIDE[P.kind] / KT * sqrt(exp(y / 9300)) * 0.9), "thr": 0.45}
func menu(go: Callable) -> Array:
	var L := []
	if M != null: L.append(["Call off the meeting", "With " + M.name, false, go.call(stop)])
	for id in m.net.peers:
		var d: Dictionary = m.net.peers[id]
		if d.rd != 0: continue
		var n := Ride.called(d); L.append(["Ask " + n + " to lead", "You both fly to each other, fast", false, go.call(request.bind(id, 1))]); L.append(["Lead " + n, "He joins your wing", false, go.call(request.bind(id, 2))])
	return L
func report() -> Dictionary:
	var o := {}
	if out != null: o["rq"] = [out.to, out.role, out.n]
	if ans != null: o["ra"] = [ans.to, ans.n, ans.yes]
	if M != null:
		var d = _peer(M.id)
		if d != null: o["mt"] = [d.r, 1 if M.role == "lead" else 2, {"go": 0, "turn": 1, "hold": 2, "mine": 3}.get(M.st, 0) if M.role == "lead" and not M.wait else 0, roundi(M.hdg * 1000)]
	elif pal != "":
		var d = _peer(pal)
		if m.flock.J != null and m.flock.J.id == pal and d != null: o["mt"] = [d.r, 2, 0, 0]
		else: pal = ""
	return o

extends PanelContainer
## The radio in your own voice, for whoever works in the tower (lines.js): real words to say, made up for the plane you talk to and for what it is doing right now.
## Numbers are written the way controllers speak them, so you only have to read.
const Radio := preload("res://src/radio.gd"); const Nav := preload("res://src/nav.gd"); const World := preload("res://src/world.gd")
const ONE := ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "niner"]
const ASKED := [["rpush", "push", "push back"], ["rtaxi", "taxi", "taxi"], ["rwash", "wash", "the wash bay"], ["ready", "to", "take-off"], ["inb", "cont", "landing"], ["final", "land", "landing, on final"], ["rlow", "low", "a low pass"], ["rwind", "wind", "the wind"], ["radio", "read", "a radio check"], ["mayday", "may", "help: mayday"], ["goa", "gack", "going around"], ["vac", "vac", "the way to the stand"]]
## which ready-made clip says the same thing
const CLIP := {"push": "push", "taxi": "taxi", "lineup": "lineup", "to": "to", "hold": "hold", "cont": "cont", "land": "land", "around": "gor", "gear": "chk", "vac": "vac", "abort": "stop", "low": "low", "read": "read", "bye": "bye"}
var m; var who := 0; var key := ""; var on := true; var said := {}; var before := {}; var body: VBoxContainer; var scroll: ScrollContainer
static func spell(n: float, w := 1) -> String: return " ".join(Array(str(roundi(n)).pad_zeros(w).split("")).map(func(c): return ONE[int(c)]))
static func say_runway(n: String) -> String:
	var q := n.trim_suffix("L").trim_suffix("R").trim_suffix("C"); if not q.is_valid_int(): return "the runway"
	return "runway " + spell(int(q), 2) + {"L": " left", "R": " right", "C": " centre"}.get(n.right(1), "")
static func say_wind(w: Array) -> String: return "wind calm" if w[0] * 1.944 < 3 else "wind %s degrees, %s knots" % [spell((roundi(w[2] / 10.0) * 10 + 359) % 360 + 1, 3), spell(w[0] * 1.944)]
static func sign_of(plane: String) -> String:
	var t: String = Radio.SIGNS.get(plane, "Traffic"); return " ".join(Array(t.split(" ")).map(func(q): return spell(int(q)) if q.is_valid_int() else q))
static func asked_for(keys) -> Dictionary:
	var k := " " + str(keys) + " "
	for a in ASKED: if k.contains(" " + a[0] + " "): return {"key": a[1], "what": a[2]}
	return {}
static func _up(t: String) -> String: return t.left(1).to_upper() + t.substr(1)
static func lines_for(d: Dictionary, st: String, x: Dictionary) -> Array:
	var c := sign_of(d.plane); var W := say_wind(x.wind); var O := say_runway(x.out); var I := say_runway(x["in"]); var hour := "good morning" if x.hour < 12 else ("good afternoon" if x.hour < 18 else "good evening")
	var L := {"push": "%s, %s. Push back and start approved. Advise when ready to taxi." % [c, hour], "taxi": "%s, taxi to holding point %s. Follow the green line." % [c, O], "hold": c + ", hold position.", "lineup": "%s, %s, line up and wait." % [c, O], "to": "%s, %s. %s, cleared for take-off." % [c, W, _up(O)],
		"abort": c + ", stop immediately. I say again, stop immediately.", "bye": c + ", airborne. Contact departure. Have a good flight.", "radar": c + ", radar contact. Climb as you like. Report when you come back.", "cont": "%s, continue approach, %s. %s. Report on final." % [c, I, _up(W)], "gear": c + ", check wheels down.", "land": "%s, %s. %s, cleared to land." % [c, W, _up(I)], "around": c + ", go around. I say again, go around. Traffic on the runway.", "low": "%s, low pass approved, %s. %s. Not below two hundred feet." % [c, I, _up(W)],
		"vac": c + ", welcome. Leave the runway at the next exit and taxi to your stand.", "wash": c + ", roger. Taxi to the wash bay, behind the hangars.", "wind": "%s, %s." % [c, W], "read": c + ", reading you five by five.", "may": c + ", roger your mayday. The runway is yours. Fire trucks are standing by.", "gack": c + ", roger. Climb straight ahead, and report on final again.", "again": c + ", say again.", "wait": c + ", stand by.", "orbit": c + ", make one orbit to the left. Number two for landing.", "slow": c + ", reduce speed."}
	var fit: Array = {"stand": ["push", "taxi", "wash", "wind"], "wait": ["hold", "lineup", "to", "taxi"] if x.busy else ["to", "lineup", "taxi", "hold"], "taxi": ["hold", "lineup", "to", "wind"], "runway": ["hold", "to", "abort"] if x.busy else ["to", "hold", "abort"], "roll": ["vac", "abort"] if x.landed else ["abort", "bye"], "climb": ["bye", "radar", "low"], "near": ["cont", "low", "orbit", "slow"], "final": ["around", "cont", "gear"] if x.busy else ["land", "gear", "cont", "around"], "away": ["radar", "read", "wind"]}.get(st, ["read"])
	var keys := []
	for k in ([x.asked.key] if not x.asked.is_empty() else []) + fit + ["again", "wait"]: if not keys.has(k): keys.append(k)
	return keys.slice(0, 6).map(func(k): return [k, L[k]])

## what a friend's plane is doing, seen from the tower: it decides which lines are offered
func _seen(d: Dictionary) -> Array:
	var x: float = d.f[0]; var z: float = d.f[2]; var v := Vector3(d.f[3], d.f[4], d.f[5]); var low: bool = d.f[1] - World.height(x, z) < 12; var A: Dictionary = World.AIRPORTS[m.home_i]; var far := Vector2(z - A.z, x - A.x).length(); var out: String = m.atc_rw_out(); var busy := false
	var here = null; var coming = null; var ends := Nav.ends_of(A)
	for q in ends:
		var dx: float = x - q.x; var dz: float = z - q.z; var al: float = dx * q.dx + dz * q.dz; var off := absf(dz * q.dx - dx * q.dz)
		if al > -60 and al < q.len + 60 and off < q.wid / 2 + 6: here = q
		if al < 300 and off < 260 - al * 0.12 and v.length() > 5 and (v.x * q.dx + v.z * q.dz) / v.length() > 0.8: coming = q
		for o in m.net.peers.values() + [{"r": m.net.luck, "far": false, "rd": 0, "f": [m.s.p[0], m.s.p[1], m.s.p[2]]}]:      # somebody else on a runway
			if o.r == d.r or o.far or o.rd != 0 or o.f[1] - World.height(o.f[0], o.f[2]) > 12: continue
			var ex: float = o.f[0] - q.x; var ez: float = o.f[2] - q.z; var l: float = ex * q.dx + ez * q.dz; if l > -60 and l < q.len + 60 and absf(ez * q.dx - ex * q.dz) < q.wid / 2 + 6: busy = true
	if not low: before[d.r] = true
	elif v.length() < 1.5 and here == null: before.erase(d.r)
	var I := {"out": out, "in": coming.name if coming != null else out, "wind": m.weather.W.wind, "hour": Time.get_time_dict_from_system().hour, "busy": busy, "landed": before.has(d.r), "now": ""}; var sp := v.length()
	if low:
		if here != null: I.now = "rolling on the runway" if sp > 25 else ("landed, on the runway" if I.landed else "on the runway"); return ["roll" if sp > 25 or I.landed else "runway", I]
		if sp < 1 and m.at_stand(x, z): I.now = "parked"; return ["stand", I]
		I.now = "waiting" if sp < 1.5 else "taxiing"; return ["wait" if sp < 1.5 else "taxi", I]
	var km := "%.1f" % (far / 1000) if far < 9500 else str(roundi(far / 1000))
	if v.y > 2 and far < 15000 and coming == null: I.now = "climbing out"; return ["climb", I]
	if coming != null and far < 14000 and v.y < 1.5: I.now = "on final, " + km + " km out" + (". The runway is not free" if busy else ""); return ["final", I]
	I.now = km + " km away"; return ["near" if far < 26000 else "away", I]

func setup(game) -> void:
	m = game; var H = m.H; visible = false; add_theme_stylebox_override("panel", H.box(Color(12 / 255.0, 18 / 255.0, 26 / 255.0, 0.88), H.LINE, 1, 9, 12, 10)); mouse_filter = Control.MOUSE_FILTER_STOP
	scroll = ScrollContainer.new(); scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; add_child(scroll); body = VBoxContainer.new(); body.size_flags_horizontal = Control.SIZE_EXPAND_FILL; body.add_theme_constant_override("separation", 3); scroll.add_child(body)
func _lab(t: String, size_: int, w: int, c := Color.WHITE) -> Label: var l := Label.new(); l.text = t; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.add_theme_font_override("font", m.H.F[w]); l.add_theme_font_size_override("font_size", size_); l.add_theme_color_override("font_color", c); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; return l
func _tap(c: Control, go: Callable) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_PASS; var p := [Vector2.INF]
	c.gui_input.connect(func(e: InputEvent) -> void:
		if not e is InputEventMouseButton or e.button_index != MOUSE_BUTTON_LEFT: return
		if e.pressed: p[0] = e.global_position
		elif (p[0] as Vector2).distance_to(e.global_position) < 14: go.call())
func tick() -> void:
	var v: bool = m.port.work and on and m.screen == "fly"; visible = v
	if not v: return
	var wide := minf(430, m.H.size.x * 0.58); var L: Array = m.net.peers.values().filter(func(q) -> bool: return not q.far and not q.mn and q.rd == 0)
	if L.is_empty():
		if key != "none": key = "none"; _clear(); body.add_child(_lab("Tower", 17, 700)); body.add_child(_lab("Nobody is on the radio yet. Send a friend your link from the Friends button.", 16, 500)); _fit(wide)
		return
	var d = null; var call_ = null
	for q in L:
		if q.r == who: d = q
		if call_ == null and q.tx != null and not asked_for(q.tx[2]).is_empty() and q.tx[0] != said.get(q.r, {}).get("heard", -1): call_ = q
	if call_ != null and call_ != d and not (d != null and _seen(d)[0] == "final"): d = call_
	if d == null: d = L[0]
	who = d.r; var S: Dictionary = said.get(who, {"L": {}, "st": "", "heard": -1, "asked": {}}); said[who] = S
	if d.tx != null and d.tx[0] != S.heard:
		S.heard = d.tx[0]; var a := asked_for(d.tx[2]); if not a.is_empty(): S.asked = a; S.L = {}
	var sn := _seen(d); var st: String = sn[0]
	if st != S.st:
		if S.st != "": S.asked = {}
		S.st = st; S.L = {}
	var info: Dictionary = sn[1]; info.asked = S.asked; var rows := lines_for(d, st, info); var now := str([L.size(), who, info.now, S.asked, rows, S.L.keys(), wide])
	if now == key: return
	key = now; _clear(); var head := HBoxContainer.new(); head.add_theme_constant_override("separation", 10); body.add_child(head); var nm := _lab(m.ride.called(d) + ("  \u25be" if L.size() > 1 else ""), 18, 700); nm.autowrap_mode = TextServer.AUTOWRAP_OFF; nm.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; head.add_child(nm); head.add_child(_lab(info.now, 14, 500, Color(1, 1, 1, 0.8)))
	_tap(nm, func() -> void:
		var i := 0; for j in L.size(): if L[j].r == who: i = j
		who = L[(i + 1) % L.size()].r; key = "")
	if not S.asked.is_empty() and not S.L.has(S.asked.key): body.add_child(_lab("Asked for " + S.asked.what, 16, 600, Color("ffd98a")))
	var next := true
	for q in rows:
		var ln := HSeparator.new(); ln.add_theme_constant_override("separation", 4); body.add_child(ln); var done: bool = S.L.has(q[0]); var r := HBoxContainer.new(); r.add_theme_constant_override("separation", 10); body.add_child(r); var t := _lab(q[1], 18 if not done and next else 16, 700 if not done and next else 500, Color(1, 1, 1, 0.45 if done else 1.0)); t.custom_minimum_size.y = 40; t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; r.add_child(t)
		if not done: next = false
		_tap(t, func() -> void:
			if S.L.has(q[0]): S.L.erase(q[0])
			else: S.L[q[0]] = true
			key = "")
		if CLIP.has(q[0]):
			var b := Button.new(); b.text = "Say it"; b.focus_mode = Control.FOCUS_NONE; b.custom_minimum_size = Vector2(64, 36); b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; b.add_theme_font_override("font", m.H.F[600]); b.add_theme_font_size_override("font_size", 14); b.pressed.connect(func() -> void: m.atc.give(d, CLIP[q[0]]); S.L[q[0]] = true; key = ""); r.add_child(b)
	body.add_child(_lab("Hold Talk and read a line out loud. Tap it when you have said it.", 13, 500, Color(1, 1, 1, 0.75))); _fit(wide)
func _clear() -> void: for c in body.get_children(): body.remove_child(c); c.queue_free()
func _fit(w: float) -> void:
	position = Vector2(10, 10); body.custom_minimum_size.x = w - 24; scroll.custom_minimum_size = Vector2(w - 24, 60); await get_tree().process_frame
	scroll.custom_minimum_size.y = minf(body.get_combined_minimum_size().y, m.H.size.y - 140); reset_size()

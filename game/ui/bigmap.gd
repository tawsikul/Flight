extends Control
## The airport seen from above, big: a map you can move and zoom, and the plan for the push back (the big one in groundmap.js).
const MiniMap := preload("res://ui/minimap.gd")
const Tap := preload("res://ui/tap.gd")
const World := preload("res://src/world.gd")
signal world
signal push(L: Array)          # the tug shall push the plane along this way
signal quick                   # straight back
signal say(t: String)
signal small(on: bool)         # the small map in the corner was switched
var hud; var cv: MiniMap; var title: Label; var note: Label; var foot: Control; var b_mini: Label; var b_world: Tap; var b_go: Tap
var open := ""; var V := {"x": 0.0, "z": 0.0, "k": 1.0}; var G := {}; var me := {}; var pals: Array = []; var mini_on := true
var F := {}; var grab := ""; var two := {}; var guess := Callable()      # the game's first idea for the plan: [x, z, heading]

func _btn(word: String, big := false) -> Tap:
	var k := Tap.new(); k.custom_minimum_size = Vector2(48, 44)
	if big: k.looks(hud.box(hud.WARM, Color.TRANSPARENT, 0, 7, 26, 4), hud.box(Color("ffa75c"), Color.TRANSPARENT, 0, 7, 26, 4))
	else: k.looks(hud.box(Color(12 / 255.0, 18 / 255.0, 26 / 255.0, 0.84), hud.LINE, 1, 7, 16, 4), hud.box(Color(60 / 255.0, 70 / 255.0, 80 / 255.0, 0.9), hud.LINE, 1, 7, 16, 4))
	var l: Label = hud.lab(word, hud.BASE, 700 if big else 600, hud.DARK if big else Color.WHITE); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; k.add_child(l); k.set_meta("lab", l); return k

func setup(h) -> void:
	hud = h; visible = false; mouse_filter = Control.MOUSE_FILTER_STOP; set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cv = MiniMap.new(); cv.font = hud.F[700]; cv.fs = 14.0; add_child(cv); cv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bar := HBoxContainer.new(); bar.add_theme_constant_override("separation", 8); bar.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(bar); hud.pin(bar, 0, 0, 1, 0, 10, 10, -10, 54)
	title = hud.lab("", 20, 700); title.size_flags_horizontal = Control.SIZE_EXPAND_FILL; title.add_theme_color_override("font_shadow_color", Color.BLACK); title.add_theme_constant_override("shadow_offset_y", 1); bar.add_child(title)
	var bm := _btn(""); b_mini = bm.get_meta("lab"); bm.tapped.connect(func() -> void: mini_on = not mini_on; small.emit(mini_on); _names()); bar.add_child(bm)
	var bme := _btn("Where am I"); bme.tapped.connect(func() -> void: V.x = me.x; V.z = me.z; V.k = 0.5); bar.add_child(bme)
	b_world = _btn("World map"); bar.add_child(b_world); b_world.tapped.connect(func() -> void: close(); world.emit())
	var bx := _btn("Close"); bx.tapped.connect(close); bar.add_child(bx)
	foot = VBoxContainer.new(); foot.mouse_filter = Control.MOUSE_FILTER_IGNORE; (foot as VBoxContainer).add_theme_constant_override("separation", 8); add_child(foot); hud.pin(foot, 0, 1, 1, 1, 10, -96, -10, -12); (foot as VBoxContainer).alignment = BoxContainer.ALIGNMENT_END
	note = hud.lab("", 16, 600); note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; note.add_theme_color_override("font_shadow_color", Color.BLACK); note.add_theme_constant_override("shadow_offset_y", 1); foot.add_child(note)
	var row := HBoxContainer.new(); row.alignment = BoxContainer.ALIGNMENT_CENTER; row.add_theme_constant_override("separation", 8); row.mouse_filter = Control.MOUSE_FILTER_IGNORE; foot.add_child(row)
	var bl := _btn("\u21ba"); bl.tapped.connect(func() -> void: _spin(-15)); row.add_child(bl); var br := _btn("\u21bb"); br.tapped.connect(func() -> void: _spin(15)); row.add_child(br)
	var bq := _btn("Straight back"); bq.tapped.connect(func() -> void: close(); quick.emit()); row.add_child(bq)
	b_go = _btn("Push back", true); b_go.tapped.connect(_send); row.add_child(b_go)
func _names() -> void: b_mini.text = "Small map: on" if mini_on else "Small map: off"
func _spin(d: float) -> void:
	if not G.is_empty(): G.h += deg_to_rad(d)

## the way the tail goes: out along the way the plane stands now, into the spot along the way it shall stand there
func curve() -> Dictionary:
	var m := me; var d := Vector2(G.x - m.x, G.z - m.z).length(); var k := clampf(d * 0.46, 6, 90); var a := Vector2(m.x, m.z); var b := Vector2(m.x - sin(m.h) * k, m.z + cos(m.h) * k); var c := Vector2(G.x + sin(G.h) * k, G.z - cos(G.h) * k); var e := Vector2(G.x, G.z)
	var L := []; var ok := d > 8; var why := ""
	for i in 27:
		var t := i / 26.0; var u := 1 - t; L.append(a * (u * u * u) + b * (3 * u * u * t) + c * (3 * u * t * t) + e * (t * t * t))
	var r := 1e9
	for i in range(1, 26):
		var p: Vector2 = L[i - 1]; var q: Vector2 = L[i]; var s: Vector2 = L[i + 1]; var a1 := atan2(q.y - p.y, q.x - p.x); var a2 := atan2(s.y - q.y, s.x - q.x); var da := absf(atan2(sin(a2 - a1), cos(a2 - a1))); var l := s.distance_to(q)
		if da > 1e-3: r = minf(r, l / da)
	var wb: float = m.P.get("wheelbase", 6.0); if wb == 0: wb = 6.0
	var st: float = m.P.get("steer", 45.0); if st == 0: st = 45.0
	var need := wb / tan(deg_to_rad(minf(52.0, st * 0.94)))
	if d <= 8: why = "Drag the outline to where the plane should stand"
	elif r < need: ok = false; why = "Too tight a turn for the nose wheel"
	else:
		for q in L:
			if not World.paved(q.x, q.y): ok = false; why = "That leads over the grass"; break
	if ok:
		for o in pals:
			if Vector2(o.x - G.x, o.z - G.z).length() < (o.P.span + m.P.span) * 0.45: ok = false; why = "Somebody stands there"
	return {"L": L, "ok": ok, "why": why}
## the first idea does not always fit (a corner too tight, grass behind the stand): look for the nearest one that does
func _better() -> void:
	var m := me; var first := G; var len: float = m.P.length; var wb: float = m.P.get("wheelbase", 6.0); var R := maxf(12.0, (wb if wb != 0 else 6.0) * 1.6); var bx := -sin(m.h); var bz := cos(m.h)
	for h in [first.h, first.h + PI, m.h, m.h + PI / 2, m.h - PI / 2]:
		for k in [1.6, 1.3, 2.0, 1.0, 2.5, 0.75, 0.5]:
			for o in [1.0, 1.5, 2.1, 0.6, 0.0]:
				G = {"x": m.x + bx * len * k - sin(h) * R * o, "z": m.z + bz * len * k + cos(h) * R * o, "h": h}
				if curve().ok: return
	G = first
func _send() -> void:
	var c := curve()
	if not c.ok: say.emit(c.why); return
	close(); push.emit(c.L)

## every picture while it is open: where everybody is now
func feed(m: Dictionary, friends: Array, route: Array) -> void:
	me = m; pals = friends
	if open == "": return
	cv.me = m; cv.pals = friends; cv.route = route; cv.view = V
	if cv.shapes.is_empty():
		for i in World.AIRPORTS.size(): cv.shapes.append(MiniMap.shapes_of(World.AIRPORTS[i], i))
	if open == "push":
		var c := curve(); cv.plan = {"L": c.L, "ok": c.ok, "G": G}; note.text = "Drag the outline, turn it with the white dot. The tug does the rest" if c.ok else c.why; b_go.modulate.a = 1.0 if c.ok else 0.5
	else: cv.plan = {}
	cv.queue_redraw()
func show_map(mode: String, m: Dictionary, friends: Array, small_on: bool) -> void:
	me = m; pals = friends; mini_on = small_on; open = mode; visible = true; V = {"x": m.x, "z": m.z, "k": 0.5}; _names(); foot.visible = mode == "push"; b_world.visible = mode != "push"; title.text = "Push back plan" if mode == "push" else "Airport map"; F = {}; grab = ""; two = {}
	if mode == "push":      # the first idea: a length and a half straight back, nose as it is now
		var d: float = m.P.length * 1.5; G = {"x": m.x - sin(m.h) * d, "z": m.z + cos(m.h) * d, "h": m.h}
		if guess.is_valid(): var w: Array = guess.call(); G = {"x": w[0], "z": w[1], "h": w[2]}
		if not curve().ok: _better()
		V.x = (m.x + G.x) / 2; V.z = (m.z + G.z) / 2; var S := minf(size.x, size.y - 120); if S <= 0: S = 500.0
		V.k = clampf(S / (Vector2(G.x - m.x, G.z - m.z).length() + m.P.length * 2.2), 0.4, 6)
	else:
		G = {}
		if m.air: V.k = 0.05
	feed(m, friends, [])
func close() -> void: open = ""; visible = false

# fingers: one moves the map or the outline, two zoom, and turn the outline in the plan
func _world(p: Vector2) -> Vector2: return Vector2(V.x + (p.x - size.x / 2) / V.k, V.z + (p.y - size.y / 2) / V.k)
func _pair() -> Dictionary:
	var k := F.keys(); var a: Vector2 = F[k[0]]; var b: Vector2 = F[k[1]]; return {"d": maxf(20.0, a.distance_to(b)), "a": atan2(b.y - a.y, b.x - a.x), "x": (a.x + b.x) / 2, "y": (a.y + b.y) / 2}
func _gui_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed:
			F[e.index] = e.position
			if F.size() == 2: two = _pair(); two.k = V.k; two.h = G.h if not G.is_empty() else 0.0; two.on = grab == "plane"; grab = ""; return
			if F.size() > 2: return
			var w := _world(e.position); grab = "map"
			if open == "push":
				var P: Dictionary = me.P; var r: float = P.length * 0.62 + 16 / V.k; var hx: float = G.x + sin(G.h) * r; var hz: float = G.z - cos(G.h) * r
				if w.distance_to(Vector2(hx, hz)) < 34 / V.k: grab = "turn"
				elif w.distance_to(Vector2(G.x, G.z)) < maxf(P.length * 0.55, 34 / V.k): grab = "plane"
		else:
			if not F.erase(e.index): return
			if F.size() < 2: two = {}
			grab = "" if F.is_empty() else "map"
		accept_event()
	elif e is InputEventScreenDrag and F.has(e.index):
		var d: Vector2 = e.position - F[e.index]; F[e.index] = e.position
		if not two.is_empty() and F.size() >= 2:
			var p := _pair()
			if two.on: G.h = two.h + p.a - two.a
			else:
				var a := _world(Vector2(p.x, p.y)); V.k = clampf(two.k * p.d / two.d, 0.004, 14); var c := _world(Vector2(p.x, p.y)); V.x += a.x - c.x; V.z += a.y - c.y; V.x -= (p.x - two.x) / V.k; V.z -= (p.y - two.y) / V.k; two.x = p.x; two.y = p.y
			return
		if grab == "plane": G.x += d.x / V.k; G.z += d.y / V.k
		elif grab == "turn": var w := _world(e.position); G.h = atan2(w.x - G.x, -(w.y - G.z))
		elif grab != "": V.x -= d.x / V.k; V.z -= d.y / V.k
		accept_event()
	elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var a := _world(e.position); V.k = clampf(V.k * exp(0.16 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -0.16), 0.004, 14); var c := _world(e.position); V.x += a.x - c.x; V.z += a.y - c.y; accept_event()

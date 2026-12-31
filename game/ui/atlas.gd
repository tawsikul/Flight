extends Control
## The map you pick an airport on (atlas.js): drag it, zoom it, search, tap an airport.
const Globe = preload("res://src/globe.gd")
const Earth = preload("res://src/earth.gd")
const QUICK := ["VGRJ", "VGHS", "VGEG", "VGCB", "VGSY", "LOWI", "EVRA", "LFPG", "EHAM", "EGLL", "KJFK", "KSFO", "OMDB", "VNKT", "RJTT", "YSSY"]
const GLASS := Color(12 / 255.0, 18 / 255.0, 26 / 255.0, 0.84)
const LINE := Color(1, 1, 1, 0.5)
const WARM := Color(1, 138 / 255.0, 42 / 255.0)
signal go(p, how)            # p: an airport, or null for the island. how: "stand", false (runway) or true (in the air)
signal fly(p)

var H                         # the HUD: letters and looks
var globe: Globe
var where := Callable()       # () -> [lat, lon, heading] or null
var pals := Callable()        # () -> [{name, at: [lat, lon]}]
var on_earth := Callable()
var mode = null               # set while the map is open to pick an airport for the menu or the autopilot: {label, done, earth}
var is_open := false; var cx := 0.75; var cy := 0.44; var z := 3.0; var pick = null; var words := ""
var tiles := {}; var order: Array = []; var seen: Array = []; var fingers := {}; var moved := 0.0; var pinch := 0.0
var cv: Control; var find: LineEdit; var list_box: VBoxContainer; var card: PanelContainer; var card_box: VBoxContainer; var scroll: ScrollContainer; var t_tick := 0.0

func setup(hud, g: Globe) -> void:
	H = hud; globe = g; visible = false; set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new(); bg.color = Color("0b1a26"); bg.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(bg); bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cv = Control.new(); add_child(cv); cv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); cv.draw.connect(_paint); cv.gui_input.connect(_fingers); cv.mouse_filter = Control.MOUSE_FILTER_STOP
	var L: float = maxf(10, H.inset[0]); var T: float = maxf(10, H.inset[1]); var R: float = maxf(10, H.inset[2]); var wl := minf(270, get_viewport_rect().size.x * 0.58)
	find = LineEdit.new(); find.placeholder_text = "Search city, airport or code"; _look(find); find.add_theme_font_size_override("font_size", 16); add_child(find); H.pin(find, 0, 0, 0, 0, L, T, L + wl, T + 40)
	find.text_changed.connect(func(t: String) -> void: words = t.strip_edges(); _lists(); scroll.scroll_vertical = 0)
	find.text_submitted.connect(func(_t: String) -> void:
		if words != "" and list_box.get_child_count() > 0 and list_box.get_child(0) is Button: (list_box.get_child(0) as Button).pressed.emit())
	var shut := _button("Close"); add_child(shut); H.pin(shut, 1, 0, 1, 0, -(R + 84), T, -R, T + 40); shut.pressed.connect(hide_map)
	scroll = ScrollContainer.new(); scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; add_child(scroll); H.pin(scroll, 0, 0, 0, 1, L, T + 48, L + wl, -162)
	list_box = VBoxContainer.new(); list_box.add_theme_constant_override("separation", 4); list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL; scroll.add_child(list_box)
	card = PanelContainer.new(); card.add_theme_stylebox_override("panel", H.box(Color(12 / 255.0, 18 / 255.0, 26 / 255.0, 0.92), LINE, 1, 10, 14, 12)); card.visible = false; add_child(card); card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var cw := minf(360, get_viewport_rect().size.x - 20); H.pin(card, 1, 1, 1, 1, -(R + cw), -30, -R, -30)
	card_box = VBoxContainer.new(); card_box.add_theme_constant_override("separation", 6); card.add_child(card_box)
	var src: Label = H.shade(H.lab("Sentinel-2 cloudless, s2maps.eu by EOX IT Services GmbH (contains modified Copernicus Sentinel data 2024). USGS. VersaTiles. Mapterhorn. OurAirports. © OpenStreetMap contributors", 11.5, 500)); src.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; src.mouse_filter = Control.MOUSE_FILTER_IGNORE; src.clip_text = true; add_child(src); H.pin(src, 0, 1, 1, 1, 10, -24, -10, -6)

func _look(c: Control) -> void:
	for st in ["normal", "focus", "hover", "pressed", "read_only"]: c.add_theme_stylebox_override(st, H.box(GLASS, LINE, 1, 7, 14, 4))
	c.add_theme_font_override("font", H.F[600]); c.add_theme_color_override("font_color", Color.WHITE); c.add_theme_color_override("font_placeholder_color", Color(1, 1, 1, 0.7))
func _button(text: String, big := false) -> Button:
	var b := Button.new(); b.text = text; b.custom_minimum_size = Vector2(0, 40); b.add_theme_font_override("font", H.F[700 if big else 600]); b.add_theme_font_size_override("font_size", 16)
	for st in ["normal", "focus", "hover", "pressed"]: b.add_theme_stylebox_override(st, H.box(WARM if big else GLASS, Color.TRANSPARENT if big else LINE, 0 if big else 1, 7, 11, 4))
	for st in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(st, Color("1a1206") if big else Color.WHITE)
	return b

# ---------------------------------------------------------------- the picture
func _size() -> float: return pow(2.0, z) * 512.0
func _sx(X: float) -> float:
	var d := X - cx; d -= roundf(d); return cv.size.x / 2 + d * _size()
func _sy(Y: float) -> float: return cv.size.y / 2 + (Y - cy) * _size()
func _tile(tz: int, x: int, y: int):
	var k := "%d/%d/%d" % [tz, x, y]
	if not tiles.has(k):
		tiles[k] = null; order.append(k)
		while order.size() > 160: tiles.erase(order.pop_front())
		_fetch(k)
	return tiles[k]
func _fetch(k: String) -> void:
	var im = await globe.E._picture(Earth.VT + "satellite-raster/" + k, 500, Callable())
	if im is Image and tiles.has(k): tiles[k] = ImageTexture.create_from_image(im); cv.queue_redraw()
func _paint() -> void:
	var W := cv.size.x; var Hh := cv.size.y; cy = clampf(cy, 0.02, 0.98); var font: Font = H.F[600]
	var tz := clampi(roundi(z), 0, 12); var n := 1 << tz; var s := _size() / n; var x0 := floori((cx - W / 2 / _size()) * n); var x1 := floori((cx + W / 2 / _size()) * n); var y0 := maxi(0, floori((cy - Hh / 2 / _size()) * n)); var y1 := mini(n - 1, floori((cy + Hh / 2 / _size()) * n))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var px := W / 2 + (float(x) / n - cx) * _size(); var py := _sy(float(y) / n); var wx := posmod(x, n); var t = _tile(tz, wx, y)
			if t != null: cv.draw_texture_rect(t, Rect2(px, py, s + 0.6, s + 0.6), false); continue
			for u in range(1, mini(5, tz) + 1):
				var im = tiles.get("%d/%d/%d" % [tz - u, wx >> u, y >> u])
				if im != null:
					var mm := 1 << u; var q := 512.0 / mm; cv.draw_texture_rect_region(im, Rect2(px, py, s + 0.6, s + 0.6), Rect2((wx % mm) * q, (y % mm) * q, q, q)); break
	var B: Dictionary = Globe.open_book(); var least := 2 if z < 6 else (1 if z < 7.6 else 0); var used: Array = []; seen.clear(); var min_len := 3300.0 if z < 3.4 else (2900.0 if z < 4.6 else 0.0)
	for p in B.list:
		if p.size < least or (p.size == 2 and p.len < min_len): continue
		if not p.has("X"): p["X"] = Earth.X_(p.lon); p["Y"] = Earth.Y_(p.lat)
		var x := _sx(p.X); var y := _sy(p.Y)
		if x < -20 or y < -20 or x > W + 20 or y > Hh + 20: continue
		seen.append([x, y, p])
	for q in seen:
		var R := 4.0 if q[2].size == 2 else (3.0 if q[2].size > 0 else 2.2); cv.draw_circle(Vector2(q[0], q[1]), R + 0.75, Color(0, 0, 0, 0.55)); cv.draw_circle(Vector2(q[0], q[1]), R, Color.WHITE)
	var label := func(x: float, y: float, text: String, col: Color) -> void:
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x; var a := Rect2(x + 8, y - 8, w + 4, 16)
		for b in used:
			if a.intersects(b): return
		used.append(a); cv.draw_string_outline(font, Vector2(x + 9, y + 4.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0, 0, 0, 0.75)); cv.draw_string(font, Vector2(x + 9, y + 4.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, col)
	var me = where.call() if where.is_valid() else null
	if me != null:
		var x := _sx(Earth.X_(me[1])); var y := _sy(Earth.Y_(me[0])); cv.draw_set_transform(Vector2(x, y), deg_to_rad(me[2]), Vector2.ONE); var sh := PackedVector2Array([Vector2(0, -11), Vector2(7, 9), Vector2(0, 5), Vector2(-7, 9)])
		cv.draw_colored_polygon(sh, WARM); cv.draw_polyline(PackedVector2Array([sh[0], sh[1], sh[2], sh[3], sh[0]]), Color.BLACK, 1.5, true); cv.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE); used.append(Rect2(x - 9, y - 11, 18, 22))
	if pals.is_valid():
		for f in pals.call():
			var x := _sx(Earth.X_(f.at[1])); var y := _sy(Earth.Y_(f.at[0])); cv.draw_circle(Vector2(x, y), 6.75, Color.BLACK); cv.draw_circle(Vector2(x, y), 6, Color("4da3ff")); label.call(x, y, f.name, Color("bfe0ff"))
	if pick != null:
		var x := _sx(Earth.X_(pick.lon)); var y := _sy(Earth.Y_(pick.lat)); cv.draw_arc(Vector2(x, y), 9, 0, TAU, 32, WARM, 3.0, true); label.call(x + 2, y, Globe.name_of(pick), Color("ffd2a8"))
	var S: Array = seen.duplicate(); S.sort_custom(func(a, b) -> bool: return a[2].size > b[2].size or (a[2].size == b[2].size and a[2].len > b[2].len))
	for q in S.slice(0, 90): label.call(q[0], q[1], Globe.town(q[2]) if z < 5 else Globe.name_of(q[2]), Color.WHITE)

# ---------------------------------------------------------------- choosing
func choose(p, fly_there := false) -> void:
	pick = p
	if p != null and fly_there: cx = Earth.X_(p.lon); cy = Earth.Y_(p.lat); z = maxf(z, 8.5)
	_cards(); _lists(); cv.queue_redraw()
static func _thousands(n: int) -> String:
	var t := str(absi(n)); var out := ""
	while t.length() > 3: out = "," + t.right(3) + out; t = t.left(t.length() - 3)
	return ("-" if n < 0 else "") + t + out
func _cards() -> void:
	for c in card_box.get_children(): c.queue_free()
	card.visible = pick != null
	if pick == null: return
	var p: Dictionary = pick; var cd: String = p.iata if str(p.iata) != "" else p.icao; var h: Label = H.lab(Globe.name_of(p) + ((" (" + cd + ")") if cd != "" else ""), 19, 700); h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; card_box.add_child(h)
	var place := ", ".join([Globe.town(p), p.land].filter(func(v) -> bool: return str(v) != ""))
	var t: Label = H.lab(place + ". Longest runway " + ("not known" if p.len < 60 else _thousands(roundi(p.len / 10) * 10) + " m") + ", height " + _thousands(roundi(p.elev * 3.28084)) + " ft.", 15, 500); t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; card_box.add_child(t)
	var r := HFlowContainer.new(); r.add_theme_constant_override("h_separation", 8); r.add_theme_constant_override("v_separation", 8); card_box.add_child(r)
	var but := func(text: String, fn: Callable, big := false) -> void:
		var b := _button(text, big)
		if big: b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void: hide_map(); fn.call()); r.add_child(b)
	if mode != null:
		var md: Dictionary = mode; but.call(md.label, func() -> void: md.done.call(p), true); return
	var earth: bool = on_earth.is_valid() and on_earth.call()
	if earth: but.call("Fly there", func() -> void: fly.emit(p), true)
	but.call("Start at a stand", func() -> void: go.emit(p, "stand"), not earth); but.call("On the runway", func() -> void: go.emit(p, false)); but.call("In the air", func() -> void: go.emit(p, true))
func _lists() -> void:
	for c in list_box.get_children(): list_box.remove_child(c); c.queue_free()
	var row := func(t: String, sub: String, fn: Callable, cur := false) -> void:
		var b := Button.new(); b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.text = t + ("\n" + sub if sub != "" else ""); b.add_theme_font_override("font", H.F[600]); b.add_theme_font_size_override("font_size", 15); b.clip_text = true
		for st in ["normal", "focus", "hover", "pressed"]: b.add_theme_stylebox_override(st, H.box(GLASS, WARM if cur else LINE, 2 if cur else 1, 7, 12, 6))
		b.pressed.connect(fn); list_box.add_child(b)
	var earth: bool = on_earth.is_valid() and on_earth.call()
	if words == "" and (mode == null or not mode.get("earth", false)):
		row.call("The island", "The first world, works offline", func() -> void:
			var md = mode; hide_map()
			if md != null: md.done.call(null)
			else: go.emit(null, "stand"), not earth)
	var L: Array = Globe.find(words, 24) if words != "" else QUICK.map(func(c) -> Variant: return Globe.code(c)).filter(func(p) -> bool: return p != null)
	if L.is_empty(): var no: Label = H.lab("No airport with that name", 15, 500); list_box.add_child(no)
	for p in L:
		var cd: String = p.iata if str(p.iata) != "" else p.icao
		row.call(Globe.name_of(p) if words != "" else Globe.town(p), ", ".join([cd, Globe.town(p) if words != "" else "", p.land].filter(func(v) -> bool: return str(v) != "")), func() -> void: find.release_focus(); choose(p, true), is_same(pick, p))

# ---------------------------------------------------------------- fingers and mouse
func _zoom_at(k: float, x: float, y: float) -> void:
	var X := cx + (x - cv.size.x / 2) / _size(); var Y := cy + (y - cv.size.y / 2) / _size(); z = clampf(z + k, 1.2, 12.5); cx = X - (x - cv.size.x / 2) / _size(); cy = Y - (y - cv.size.y / 2) / _size(); cv.queue_redraw()
func _fingers(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed:
			find.release_focus(); fingers[e.index] = e.position; moved = 0.0 if fingers.size() == 1 else 99.0
			if fingers.size() == 2: var v: Array = fingers.values(); pinch = (v[0] as Vector2).distance_to(v[1])
		elif fingers.has(e.index):
			fingers.erase(e.index)
			if moved < 9:
				var b = null; var bd := 26.0
				for q in seen:
					var d: float = Vector2(q[0], q[1]).distance_to(e.position) - q[2].size * 2
					if d < bd: bd = d; b = q[2]
				if b != null: choose(b, false)
				elif pick != null: choose(null)
	elif e is InputEventScreenDrag and fingers.has(e.index):
		var f: Vector2 = fingers[e.index]
		if fingers.size() == 1: moved += f.distance_to(e.position); cx -= (e.position.x - f.x) / _size(); cy -= (e.position.y - f.y) / _size()
		fingers[e.index] = e.position
		if fingers.size() == 2:
			var v: Array = fingers.values(); var d: float = (v[0] as Vector2).distance_to(v[1])
			if pinch > 10 and d > 10: _zoom_at(log(d / pinch) / log(2.0), (v[0].x + v[1].x) / 2, (v[0].y + v[1].y) / 2)
			pinch = d
		cx -= floorf(cx); cv.queue_redraw()
	elif e is InputEventMouseButton and e.pressed and (e.button_index == MOUSE_BUTTON_WHEEL_UP or e.button_index == MOUSE_BUTTON_WHEEL_DOWN): _zoom_at(0.35 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -0.35, e.position.x, e.position.y)

func show_map() -> void:
	if is_open: return
	is_open = true; visible = true; fingers.clear(); var me = where.call() if where.is_valid() else null
	if me != null: cx = Earth.X_(me[1]); cy = Earth.Y_(me[0]); z = 8.0
	_lists(); _cards(); cv.queue_redraw()
func hide_map() -> void: is_open = false; mode = null; visible = false; find.release_focus()
func ask(label: String, done: Callable, earth := false) -> void: mode = {"label": label, "done": done, "earth": earth}; pick = null; show_map()
func _process(dt: float) -> void:
	if not is_open: return
	t_tick += dt
	if t_tick > 0.5: t_tick = 0.0; cv.queue_redraw()

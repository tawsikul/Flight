extends PanelContainer
## The big copy of the flight computer on your own glass (cdubox.js): same pages, same keys as the one between the seats.
const KEYS := ["A", "B", "C", "D", "E", "F", "G", "1", "2", "H", "I", "J", "K", "L", "M", "N", "3", "4", "O", "P", "Q", "R", "S", "T", "U", "5", "6", "V", "W", "X", "Y", "Z", "/", " ", "7", "8", ".", "-", "DEL", "CLR", "EXEC", "9", "0"]
const PGS := [["INIT", "INIT"], ["RTE", "RTE"], ["DEP", "DEP ARR"], ["LEGS", "LEGS"], ["PROG", "PROG"], ["VNAV", "VNAV"], ["RAD", "NAV RAD"], ["ALTN", "ALTN"], ["MENU", "MENU"], ["PREV", "PREV"], ["NEXT", "NEXT"], ["HIDE", "CLOSE"]]
var m; var cdu; var cv: Control; var ex: Button; var t := 0.0; var seen := -1
func _style(bg: String, line: String, r: int) -> StyleBoxFlat: var s := StyleBoxFlat.new(); s.bg_color = Color(bg); s.border_color = Color(line); s.set_border_width_all(1); s.set_corner_radius_all(r); return s
func _key(word: String, k: String, size_: int, w: float, h: float) -> Button:
	var b := Button.new(); b.text = word; b.focus_mode = Control.FOCUS_NONE; b.custom_minimum_size = Vector2(w, h); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	b.add_theme_font_override("font", m.H.F[600]); b.add_theme_font_size_override("font_size", size_); b.add_theme_color_override("font_color", Color("f4f1ea"))
	for q in ["normal", "hover"]: b.add_theme_stylebox_override(q, _style("26241f", "14120f", 5))
	b.add_theme_stylebox_override("pressed", _style("6b665c", "14120f", 5)); b.pressed.connect(func() -> void: tap(k)); return b
func tap(k: String) -> void:
	m._play("click", 0.45, 1.25)
	if k == "HIDE": visible = false
	else: cdu.key(k)
	cv.queue_redraw()
func setup(game, computer) -> void:
	m = game; cdu = computer; visible = false; var st := _style("4b4741", "6d675e", 12); st.set_content_margin_all(9); add_theme_stylebox_override("panel", st); mouse_filter = Control.MOUSE_FILTER_STOP
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 8); add_child(v); var sc := HBoxContainer.new(); sc.add_theme_constant_override("separation", 7); v.add_child(sc)
	cv = Control.new(); cv.custom_minimum_size = Vector2(326, 238); cv.draw.connect(func() -> void: cdu.draw(cv, cv.size.x, cv.size.y, m.H.F[600])); cv.gui_input.connect(_on_screen)
	for sd in ["L", "R"]:
		var col := VBoxContainer.new(); col.add_theme_constant_override("separation", 4); var top := Control.new(); top.custom_minimum_size.y = 28; col.add_child(top)
		for i in 6: col.add_child(_key("-", "%s%d" % [sd, i + 1], 15, 34, 29))
		if sd == "L": sc.add_child(col); sc.add_child(cv)
		else: sc.add_child(col)
	var pgs := GridContainer.new(); pgs.columns = 6; var ky := GridContainer.new(); ky.columns = 9
	for g in [pgs, ky]: g.add_theme_constant_override("h_separation", 5); g.add_theme_constant_override("v_separation", 5); v.add_child(g)
	for q in PGS: pgs.add_child(_key(q[1], q[0], 12, 62, 31))
	for k in KEYS: var b := _key("SP" if k == " " else k, "+-" if k == "-" else k, 12 if k.length() > 1 else 17, 40, 33); ky.add_child(b); if k == "EXEC": ex = b; b.add_theme_color_override("font_color", Color("8dffae"))
## a tap on a line of the picture works like the key beside it
func _on_screen(e: InputEvent) -> void:
	if (e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed and not ProjectSettings.get_setting("input_devices/pointing/emulate_mouse_from_touch", true)):
		var i := roundi((e.position.y / cv.size.y * 14.4 - 2.2) / 2 + 0.5)
		if i >= 1 and i <= 6: tap(("L" if e.position.x < cv.size.x / 2 else "R") + str(i))
func toggle(v := not visible) -> void:
	visible = v
	if v: reset_size(); position = Vector2(roundf((m.H.size.x - size.x) / 2), 10); var k := minf(1.0, (m.H.size.y - 20) / maxf(1, size.y)); scale = Vector2(k, k); position.x = roundf((m.H.size.x - size.x * k) / 2); cv.queue_redraw()
func _process(dt: float) -> void:
	if not visible: return
	t -= dt
	if t <= 0 or seen != cdu.version: t = 0.5; seen = cdu.version; cv.queue_redraw(); ex.add_theme_stylebox_override("normal", _style("1f7a3d" if cdu.plan != null else "26241f", "14120f", 5))
func _unhandled_key_input(e: InputEvent) -> void:
	if not visible or not e is InputEventKey or not e.pressed: return
	var k := ""; match e.keycode:
		KEY_BACKSPACE: k = "CLR"
		KEY_ENTER, KEY_KP_ENTER: k = "EXEC"
		KEY_DELETE: k = "DEL"
		KEY_ESCAPE: k = "HIDE"
		KEY_MINUS: k = "+-"
		_: var c := char(e.unicode).to_upper() if e.unicode else ""; if c != "" and c in "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789./ ": k = c
	if k != "": tap(k); get_viewport().set_input_as_handled()

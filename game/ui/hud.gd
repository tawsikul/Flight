extends Control
## Everything on the glass, copied from the browser game (index.html, menu.js, game.js): the same buttons in the same places,
## the same words, the same sizes and colours. Ids are the browser game's ids (bGear, tGear, vSpd ...).
const Tap = preload("res://ui/tap.gd")
const ThumbStick = preload("res://ui/stick.gd")
const MiniMap = preload("res://ui/minimap.gd")
const BigMap = preload("res://ui/bigmap.gd")
const GLASS := Color(12 / 255.0, 18 / 255.0, 26 / 255.0, 0.46); const LINE := Color(1, 1, 1, 0.5); const WARM := Color("ff8a2a"); const BAD := Color("ff5448")
const PAPER := Color("dbe8f0"); const INK2 := Color("14212c"); const RULE := Color("8ba3b3"); const GREY := Color("3c5363"); const DARK := Color("1a1206")
var BAR := 40.0; var BTN := 40.0; var COL := 96.0; var STICK := 138.0; var BASE := 15.0      # smaller on a low screen (a phone on its side), as in the browser game

signal tap(id: String)
var F := {}                       # the game's letters: Barlow Semi Condensed in three weights
var b := {}; var t := {}          # buttons and texts by id
var colL: VBoxContainer; var colR: VBoxContainer; var bar: PanelContainer; var bar_row: HBoxContainer; var stL: ThumbStick; var stR: ThumbStick; var pw: Panel; var pw_fill: ColorRect
var mini_hide := false; var veil: ColorRect; var trip: ColorRect; var trip_bar: ProgressBar; var under: HBoxContainer; var feet: HBoxContainer; var topc: VBoxContainer; var say_box: PanelContainer; var say_t := 0.0; var fly_ui: Array = []
var home: Control; var strip: HBoxContainer; var strip_box: PanelContainer; var pick: PanelContainer; var pick_list: VBoxContainer; var pick_open := ""; var cells := {}
var sheet: Control; var over: Control; var menu: PanelContainer; var menu_for := ""; var pals: PanelContainer; var pals_box: VBoxContainer
var inset := [8.0, 8.0, 8.0, 0.0]   # left, top, right, bottom: clear of a notch or a round corner
var tags: Control; var mini_box: Panel; var mini: MiniMap; var big: BigMap; var mini_on := true

static func box(bg: Color, border := Color.TRANSPARENT, bw := 0.0, r := 7.0, ph := 6.0, pv := 2.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = bg; s.border_color = border; s.set_border_width_all(int(bw)); s.set_corner_radius_all(int(r)); s.content_margin_left = ph; s.content_margin_right = ph; s.content_margin_top = pv; s.content_margin_bottom = pv; s.anti_aliasing = true; return s

func lab(text: String, size: float, w := 600, col := Color.WHITE, alpha := 1.0) -> Label:
	var l := Label.new(); l.text = text; l.add_theme_font_override("font", F[w]); l.add_theme_font_size_override("font_size", int(round(size))); l.add_theme_color_override("font_color", Color(col, alpha)); l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_constant_override("line_spacing", -2); return l

func shade(l: Label, a := 0.7) -> Label:
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, a)); l.add_theme_constant_override("shadow_offset_x", 0); l.add_theme_constant_override("shadow_offset_y", 1); l.add_theme_constant_override("shadow_outline_size", 4); return l

## a button with a word and, under it, a small word that says how things stand
func button(id: String, word: String, small_id := "", small := "", kind := "col") -> Tap:
	var k := Tap.new(); var v := VBoxContainer.new(); v.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_theme_constant_override("separation", -4); v.mouse_filter = Control.MOUSE_FILTER_IGNORE; k.add_child(v)
	var m := lab(word, BASE, 600); m.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(m); t[id] = m
	if small_id != "" or small != "":
		var s := lab(small, 12 if kind == "col" else 12.5, 500, Color.WHITE, 0.85); s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(s)
		if small_id != "": t[small_id] = s
	match kind:
		"col": k.custom_minimum_size = Vector2(COL, BTN); k.looks(box(GLASS, LINE, 1), box(Color(1, 1, 1, 0.28), LINE, 1), box(GLASS, WARM, 2))
		"sheet": k.custom_minimum_size = Vector2(128, 46); k.looks(box(Color(1, 1, 1, 0.1), LINE, 1, 7, 10, 4), box(Color(1, 1, 1, 0.28), LINE, 1, 7, 10, 4))
		"big": k.custom_minimum_size = Vector2(0, 46); k.looks(box(WARM, Color.TRANSPARENT, 0, 7, 20, 4), box(Color("ffa75c"), Color.TRANSPARENT, 0, 7, 20, 4)); m.add_theme_color_override("font_color", DARK); m.add_theme_font_override("font", F[700]); m.add_theme_font_size_override("font_size", 17)
		"cor": k.custom_minimum_size = Vector2(0, 44); k.looks(box(Color(12 / 255.0, 24 / 255.0, 34 / 255.0, 0.55), LINE, 1, 7, 16, 4), box(Color(1, 1, 1, 0.28), LINE, 1, 7, 16, 4))
		"pal": k.custom_minimum_size = Vector2(0, 40); k.looks(box(GLASS, LINE, 1, 7, 14, 4), box(Color(1, 1, 1, 0.28), LINE, 1, 7, 14, 4))
		"feet": k.custom_minimum_size = Vector2(0, BTN); k.looks(box(GLASS, LINE, 1, 7, 16, 4), box(Color(1, 1, 1, 0.28), LINE, 1, 7, 16, 4))
		"under": k.custom_minimum_size = Vector2(0, BTN); k.looks(box(GLASS, LINE, 1, 7, 4, 0), box(Color(1, 138 / 255.0, 42 / 255.0, 0.32), WARM, 2, 7, 4, 0), box(Color(1, 138 / 255.0, 42 / 255.0, 0.32), WARM, 2, 7, 4, 0))
	k.tapped.connect(func() -> void: tap.emit(id)); b[id] = k; return k

func txt(id: String, s: String) -> void:
	var l: Label = t.get(id)
	if l and l.text != s: l.text = s

static func pin(c: Control, al: float, at: float, ar: float, ab: float, ol: float, ot: float, o_r: float, ob: float) -> void:
	c.anchor_left = al; c.anchor_top = at; c.anchor_right = ar; c.anchor_bottom = ab; c.offset_left = ol; c.offset_top = ot; c.offset_right = o_r; c.offset_bottom = ob

func _init() -> void:
	for w in [500, 600, 700]: F[w] = load("res://ui/font/barlow-%d.woff2" % w)
	set_anchors_preset(Control.PRESET_FULL_RECT); mouse_filter = Control.MOUSE_FILTER_IGNORE

func build() -> void:
	var vp := get_viewport_rect().size
	if vp.y <= 480: BAR = 34; BTN = 34; COL = 84; STICK = 104; BASE = 14
	var L: float = inset[0]; var R: float = inset[2]; var T: float = inset[1]
	tags = Control.new(); tags.set_anchors_preset(Control.PRESET_FULL_RECT); tags.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(tags)
	# ---- the small map, top right beside the buttons
	var ms := clampf(minf(vp.x, vp.y) * 0.21, 104, 178); mini_box = Panel.new(); var mst := box(Color("22332b"), LINE, 1, 10, 0, 0); mini_box.add_theme_stylebox_override("panel", mst); mini_box.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW; mini_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(mini_box); pin(mini_box, 1, 0, 1, 0, -(R + COL + 10 + ms), T, -(R + COL + 10), T + ms); mini = MiniMap.new(); mini.font = F[700]; mini_box.add_child(mini); mini.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var rim := Panel.new(); rim.add_theme_stylebox_override("panel", box(Color.TRANSPARENT, LINE, 1, 10, 0, 0)); rim.mouse_filter = Control.MOUSE_FILTER_IGNORE; mini_box.add_child(rim); rim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# ---- the two columns of buttons
	colL = VBoxContainer.new(); colL.add_theme_constant_override("separation", 5); add_child(colL); pin(colL, 0, 1, 0, 1, L, -(BAR + 8), L + COL, -(BAR + 8)); colL.grow_vertical = Control.GROW_DIRECTION_BEGIN; colL.alignment = BoxContainer.ALIGNMENT_END
	for q in [["bMap", "Map", "tMap", "the island"], ["bNet", "Friends", "tNet", "solo"], ["bEng", "Engines", "tEng", "on"], ["bGear", "Gear", "tGear", "down"], ["bSpoil", "Spoilers", "tSpoil", "off"], ["bTrim", "Trim", "tTrim", "0%"], ["bFlap", "Flaps", "tFlap", "up"], ["bPark", "Park brake", "tPark", "on"]]:
		colL.add_child(button(q[0], q[1], q[2], q[3]))
	colR = VBoxContainer.new(); colR.add_theme_constant_override("separation", 5); add_child(colR); pin(colR, 1, 1, 1, 1, -(R + COL), -(BAR + 8), -R, -(BAR + 8)); colR.grow_vertical = Control.GROW_DIRECTION_BEGIN; colR.alignment = BoxContainer.ALIGNMENT_END
	for q in [["bAtc", "Radio", "tAtc", "tower"], ["bMenu", "Menu", "tMenu", "pause"], ["bAP", "Autopilot", "tAP", "off"], ["bCam", "Camera", "tCam", "Chase"], ["bNext", "Next view", "tNext", ""]]:
		colR.add_child(button(q[0], q[1], q[2], q[3]))
	# ---- the thumb sticks, the power bar beside the left one, the brake under it
	var sb := -(BAR + 20 + BTN)
	stL = ThumbStick.new(); stL.box = true; add_child(stL); pin(stL, 0, 1, 0, 1, L + COL + 26, sb - STICK, L + COL + 26 + STICK, sb)
	stR = ThumbStick.new(); stR.side = 1; stR.blocked = over_ui; stL.blocked = over_ui; add_child(stR); pin(stR, 1, 1, 1, 1, -(R + COL + 26 + STICK), sb - STICK, -(R + COL + 26), sb)
	for q in [["capL", stL, "Power 0%\u2002 Rudder 0%"], ["capR", stR, "Roll 0%\u2002 Pitch 0%"]]:
		var c := shade(lab(q[2], 13, 600, Color.WHITE, 0.9)); c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; (q[1] as Control).add_child(c); pin(c, 0.5, 0, 0.5, 0, -120, -22, 120, -4); t[q[0]] = c
	pw = Panel.new(); pw.add_theme_stylebox_override("panel", box(GLASS, LINE, 1, 4, 0, 0)); pw.clip_contents = true; pw.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(pw); pin(pw, 0, 1, 0, 1, L + COL + 10, sb - STICK, L + COL + 18, sb)
	pw_fill = ColorRect.new(); pw_fill.color = WARM; pw_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE; pw.add_child(pw_fill)
	under = HBoxContainer.new(); under.add_theme_constant_override("separation", 6); add_child(under); pin(under, 0, 1, 0, 1, L + COL + 10, -(BAR + 9 + BTN), L + COL + 10 + STICK + 30, -(BAR + 9))
	var rv := button("bRev", "Reverse", "", "", "under"); rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL; rv.visible = false; under.add_child(rv)
	var pd := button("bPed", "Brake", "tPed", "slide up for more", "under"); pd.size_flags_horizontal = Control.SIZE_EXPAND_FILL; under.add_child(pd); (t.tPed as Label).add_theme_font_size_override("font_size", 11)
	feet = HBoxContainer.new(); feet.add_theme_constant_override("separation", 8); feet.alignment = BoxContainer.ALIGNMENT_CENTER; feet.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(feet); pin(feet, 0.5, 1, 0.5, 1, -200, -(BAR + 12 + BTN), 200, -(BAR + 12))
	var bo := button("bOut", "Get out", "", "", "feet"); bo.visible = false; feet.add_child(bo)
	var bm := button("bMusic", "Music", "tMusic", "pick a song", "feet"); bm.visible = false; feet.add_child(bm)
	for q in [["bNose", "Nose", "tNose", ""], ["bTalk", "Talk", "tTalk", "hold"], ["bText", "Text", "tText", "read out loud"], ["bSmoke", "Smoke", "tSmoke", "off"], ["bHelp", "Help", "tHelp", "on"], ["bGoIn", "Take me there", "", ""], ["bLetGo", "Let go", "", ""], ["bBoomV", "Boom view", "", ""], ["bBoom", "Boom down", "", ""], ["bLeave", "Leave", "", ""], ["bFill", "Fill the tanks", "", ""], ["bEye", "Lock camera", "tEye", "on a friend"], ["bFlare", "Flares", "", ""], ["bShoot", "Shoot", "", ""], ["bBomb", "Drop a bomb", "", ""], ["bLock", "Lock a target", "", ""], ["bSee", "See the target", "", ""], ["bLoad", "Load weapons", "", ""]]: var bf := button(q[0], q[1], q[2], q[3], "feet"); bf.visible = false; feet.add_child(bf)
	for q in [["bVeh", "Drive the tug"], ["bHook", "Hook on"], ["bDown", "Go down"], ["bBus", "Ride to the terminal"], ["bLift", "Take the lift up"], ["bWork", "Work as the tower"], ["bCtl", ""], ["bUp", "Get up"], ["bDoor", "Open the door"], ["bSitC", "Sit down"], ["bBlind", "Blind down"], ["bTable", "Table down"], ["bLamp", "Reading light"]]: var bq := button(q[0], q[1], "", "", "feet"); bq.visible = false; feet.add_child(bq)
	var bs2 := button("bSeat", "Change seat", "", "", "feet"); bs2.visible = false; feet.add_child(bs2); var bl2 := button("bLit", "Lights", "tLit", "panel", "feet"); bl2.visible = false; feet.add_child(bl2); var bcd := button("bCdu", "MCDU", "", "", "feet"); bcd.visible = false; feet.add_child(bcd)
	var ph := button("bPush", "Push back", "", "", "feet"); ph.visible = false; feet.add_child(ph)
	# ---- the numbers along the bottom
	bar = PanelContainer.new(); var bs := box(Color(12 / 255.0, 18 / 255.0, 26 / 255.0, 0.72), Color(1, 1, 1, 0.18), 0, 0, 8, 0); bs.border_width_top = 1; bar.add_theme_stylebox_override("panel", bs); bar.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(bar); pin(bar, 0, 1, 1, 1, 0, -BAR, 0, 0)
	bar_row = HBoxContainer.new(); bar_row.alignment = BoxContainer.ALIGNMENT_CENTER; bar_row.mouse_filter = Control.MOUSE_FILTER_IGNORE; bar.add_child(bar_row)
	for q in [["vSpd", "0 kt", "Airspeed", ""], ["vTas", "0 kt", "True speed", ""], ["vAlt", "0 ft", "Altitude", ""], ["vHdg", "000°", "Heading", ""], ["vVs", "0", "Climb ft/min", ""], ["vPwr", "0%", "Power", ""], ["vFuel", "100%", "Fuel", "w"], ["vG", "1.0", "G", "w"], ["vRwy", "", "To runway", "w"]]:
		var v := VBoxContainer.new(); v.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_theme_constant_override("separation", -5); v.mouse_filter = Control.MOUSE_FILTER_IGNORE; bar_row.add_child(v); v.set_meta("wide", q[3] == "w")
		var n := lab(q[1], 16, 700); n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(n); t[q[0]] = n
		var s := lab(q[2], 11.5, 500, Color.WHITE, 0.75); s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(s)
		if q[0] == "vRwy": t["nRwy"] = s
	# ---- top middle: what the game tells you
	topc = VBoxContainer.new(); topc.add_theme_constant_override("separation", 6); topc.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(topc); pin(topc, 0.5, 0, 0.5, 0, -280, T, 280, T + 10)
	var fps := PanelContainer.new(); fps.add_theme_stylebox_override("panel", box(Color(10 / 255.0, 16 / 255.0, 22 / 255.0, 0.55), Color.TRANSPARENT, 0, 6, 9, 2)); fps.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; fps.mouse_filter = Control.MOUSE_FILTER_IGNORE; fps.visible = false; topc.add_child(fps); b["fps"] = fps
	t["fps"] = lab("", 14, 600); fps.add_child(t.fps)
	for q in [["nav", 15, 600, Color.WHITE, 0.9], ["warn", 22, 700, BAD, 1.0], ["hint", 16, 600, Color.WHITE, 1.0]]:
		var l := shade(lab("", q[1], q[2], q[3], q[4])); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.visible = false; topc.add_child(l); t[q[0]] = l
	say_box = PanelContainer.new(); say_box.add_theme_stylebox_override("panel", box(Color(10 / 255.0, 16 / 255.0, 22 / 255.0, 0.78), Color.TRANSPARENT, 0, 7, 14, 7)); say_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; say_box.mouse_filter = Control.MOUSE_FILTER_IGNORE; say_box.modulate.a = 0; topc.add_child(say_box)
	t["say"] = lab("", 16, 600); (t.say as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; say_box.add_child(t.say)
	fly_ui = [colL, colR, stL, stR, pw, under, feet, bar, tags, mini_box]
	_build_guide(); _build_ap(); _build_over(); _build_home(); _build_sheet(); _build_menu(); _build_pals()
	big = BigMap.new(); add_child(big); big.setup(self)
	# whose pictures and maps the real Earth is made of: always on show while you are over it
	t["src"] = shade(lab("Sentinel-2 cloudless by EOX, USGS, © OpenStreetMap contributors, VersaTiles, Mapterhorn", 10.5, 500, Color.WHITE, 0.8)); (t.src as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; (t.src as Label).visible = false; (t.src as Label).mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(t.src); pin(t.src, 0, 0, 0, 0, maxf(8, inset[0]), maxf(6, inset[1]), maxf(8, inset[0]) + maxf(128, get_viewport_rect().size.x / 2 - 300), maxf(6, inset[1]) + 40)
	# on the way to another place: its name and how far along the loading is
	trip = ColorRect.new(); trip.color = Color("10202e"); trip.visible = false; trip.mouse_filter = Control.MOUSE_FILTER_STOP; add_child(trip); trip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var tb := VBoxContainer.new(); tb.alignment = BoxContainer.ALIGNMENT_CENTER; tb.add_theme_constant_override("separation", 12); trip.add_child(tb); tb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	t["tripT"] = lab("", 22, 600); (t.tripT as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; tb.add_child(t.tripT)
	trip_bar = ProgressBar.new(); trip_bar.show_percentage = false; trip_bar.max_value = 1.0; trip_bar.custom_minimum_size = Vector2(260, 4); trip_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	trip_bar.add_theme_stylebox_override("background", box(Color(1, 1, 1, 0.22), Color.TRANSPARENT, 0, 2, 0, 0)); trip_bar.add_theme_stylebox_override("fill", box(WARM, Color.TRANSPARENT, 0, 2, 0, 0)); tb.add_child(trip_bar)
	var ts := lab("Loading the ground and the airport", 14, 500, Color.WHITE, 0.85); ts.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; tb.add_child(ts)
	veil = ColorRect.new(); veil.color = Color.BLACK; veil.modulate.a = 0.0; veil.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(veil); veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(_fit); _fit()

## is a button or a panel under this spot? Then a finger there is for it, never for a stick or the camera
func over_ui(p: Vector2) -> bool:
	for id in b:
		var c = b[id]
		if c is Control and id != "fps" and (c as Control).is_visible_in_tree() and (c as Control).get_global_rect().has_point(p): return true
	for c in [mini_box, ap_box, menu, pals, guide_box]:
		if c != null and (c as Control).is_visible_in_tree() and (c as Control).get_global_rect().has_point(p): return true
	return big != null and big.open != ""

func trip_show(text: String) -> void: txt("tripT", text); trip_bar.value = 0.0; trip.visible = true
func trip_step(v: float) -> void: trip_bar.value = maxf(trip_bar.value, v)
func trip_hide() -> void: trip.visible = false

func _fit() -> void:
	var w := size.x; var gap := clampf(w * 0.032, 10, 44); bar_row.add_theme_constant_override("separation", int(gap))
	for v in bar_row.get_children(): v.visible = not v.get_meta("wide") or w > 700
	if strip:
		(b.hFly as Control).custom_minimum_size.x = clampf(w * 0.14, 108, 170)
		for id in cells:
			var st: StyleBoxFlat = (cells[id][0] as Tap).st.normal; var tight := w <= 900
			for q in (cells[id][0] as Tap).st.values(): (q as StyleBoxFlat).content_margin_left = 9 if tight else 12; (q as StyleBoxFlat).content_margin_right = 9 if tight else 12
			(cells[id][1] as Label).add_theme_font_size_override("font_size", 16 if tight else 19)

## the little name tags in the picture: a ring (filled orange for a friend) and under it the name and how far away
var tag_pool: Array = []
func set_tags(list: Array) -> void:      # [[screen place, text, is a player], ...]
	while tag_pool.size() < list.size():
		var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 2); v.mouse_filter = Control.MOUSE_FILTER_IGNORE; tags.add_child(v)
		var dot := Panel.new(); dot.custom_minimum_size = Vector2(8, 8); dot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; dot.mouse_filter = Control.MOUSE_FILTER_IGNORE; v.add_child(dot)
		var l := shade(lab("", 14, 600), 0.8); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(l); tag_pool.append([v, dot, l])
	for i in tag_pool.size():
		var q: Array = tag_pool[i]; (q[0] as Control).visible = i < list.size()
		if i >= list.size(): continue
		(q[2] as Label).text = list[i][1]; (q[1] as Panel).add_theme_stylebox_override("panel", box(WARM if list[i][2] else Color.TRANSPARENT, WARM if list[i][2] else Color.WHITE, 2, 4, 0, 0))
		(q[0] as Control).reset_size(); (q[0] as Control).position = (list[i][0] as Vector2 - Vector2((q[0] as Control).size.x / 2, 6)).round()

func say(s: String, secs := 3.0) -> void:
	(t.say as Label).text = s; say_t = secs if s != "" else 0.0

func tick(dt: float) -> void:
	if say_t > 0: say_t -= dt
	say_box.modulate.a = move_toward(say_box.modulate.a, 1.0 if say_t > 0 else 0.0, dt / 0.16)
	if pals.visible: pals.position = ((size - pals.size) / 2).round()
	if here_t > 0:
		here_t -= dt; here.visible = here_t > 0 and is_instance_valid(here_at) and here_at.is_visible_in_tree()
		if here.visible: var g := 3.0 + 2.0 + 2.5 * sin((3.2 - here_t) * TAU); var r := Rect2(here_at.global_position - global_position, here_at.size).grow(g + 4); here.position = r.position; here.size = r.size
	if cur == "fly": mini_box.visible = mini_on and not ap_box.visible and not mini_hide; stL.visible = big.open == ""; stR.visible = big.open == ""      # the panel takes the mini map's attention (as in the browser game)
	if ap_box.visible:
		ap_place()
		if not ap_rep.is_empty():      # a held + or - goes faster and faster
			ap_rep.t -= dt
			if ap_rep.t <= 0: ap_rep.n += 1; var n: int = ap_rep.n; tap.emit("ap:turn:%s:%d" % [ap_rep.k, ap_rep.s * (10 if n > 26 else (5 if n > 9 else 1))]); ap_rep.t = 0.38 if n == 1 else 0.09

func power(k: float, rev: bool) -> void:
	var h := pw.size.y * clampf(k, 0, 1); pw_fill.color = Color.WHITE if rev else WARM; pw_fill.position = Vector2(0, 0 if rev else pw.size.y - h); pw_fill.size = Vector2(pw.size.x, h)

## what is shown: "home" (main menu), "fly", "sheet" (pause menu)
func mode(m: String) -> void:
	for c in fly_ui: (c as Control).visible = m == "fly" or (m == "sheet" and (c == bar or c == tags or c == mini_box))
	cur = m
	topc.visible = m != "sheet"; home.visible = m == "home"; sheet.visible = m == "sheet"
	for id in ["nav", "warn", "hint"]: (t[id] as Control).visible = m == "fly" and (t[id] as Label).text != ""
	say_box.visible = m == "fly"
	if m != "fly": shut_menu(); ap_box.visible = false; big.close()
	guide_box.visible = m == "fly" and guide_key != ""; if m != "fly": here_t = 0.0; here.visible = false
	if m != "home": shut_pick()

# ---------------------------------------------------------------- after a crash
func _build_over() -> void:
	over = ColorRect.new(); (over as ColorRect).color = Color(10 / 255.0, 14 / 255.0, 20 / 255.0, 0.45); over.set_anchors_preset(Control.PRESET_FULL_RECT); over.visible = false; add_child(over)
	var v := VBoxContainer.new(); v.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_theme_constant_override("separation", 14); v.set_anchors_preset(Control.PRESET_FULL_RECT); over.add_child(v)
	t["overT"] = lab("", 36, 700); (t.overT as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(t.overT)
	var a := button("overB", "Restart on the runway", "", "", "big"); a.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; a.looks(box(WARM, Color.TRANSPARENT, 0, 8, 22, 12), box(Color("ffa75c"), Color.TRANSPARENT, 0, 8, 22, 12)); (t.overB as Label).add_theme_font_size_override("font_size", 20); v.add_child(a)
	var h := button("overH", "Main menu", "", "", "pal"); h.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; h.looks(box(Color(12 / 255.0, 18 / 255.0, 26 / 255.0, 0.7), LINE, 1, 8, 18, 9), box(Color(1, 1, 1, 0.28), LINE, 1, 8, 18, 9)); (t.overH as Label).add_theme_font_size_override("font_size", 16); v.add_child(h)

# ---------------------------------------------------------------- the main menu (menu.js)
func _build_home() -> void:
	var L: float = maxf(22, inset[0]); var T: float = maxf(14, inset[1])
	home = Control.new(); home.set_anchors_preset(Control.PRESET_FULL_RECT); home.mouse_filter = Control.MOUSE_FILTER_PASS; home.visible = false; add_child(home)
	home.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventScreenTouch and e.pressed and pick_open != "": shut_pick())
	var hs := clampf(get_viewport_rect().size.y * 0.08, 38, 64); var h1 := lab("Flight", hs, 700); h1.add_theme_color_override("font_shadow_color", Color(0, 20 / 255.0, 40 / 255.0, 0.45)); h1.add_theme_color_override("font_shadow_color", Color(0, 20 / 255.0, 40 / 255.0, 0.22)); h1.add_theme_constant_override("shadow_offset_y", 2); h1.add_theme_constant_override("shadow_outline_size", 10); home.add_child(h1); h1.position = Vector2(L, T - hs * 0.16); t["h1"] = h1
	var fact := Tap.new(); fact.looks(box(Color(12 / 255.0, 24 / 255.0, 34 / 255.0, 0.55), LINE, 1, 7, 14, 6), box(Color(1, 1, 1, 0.28), LINE, 1, 7, 14, 6)); fact.custom_minimum_size = Vector2(0, 44); home.add_child(fact); fact.position = Vector2(L, T + clampf(get_viewport_rect().size.y * 0.09, 44, 74)); b["hFact"] = fact; fact.visible = false
	var lk := button("hLook", "Look inside", "", "", "cor"); home.add_child(lk); lk.visible = false
	var fv := VBoxContainer.new(); fv.add_theme_constant_override("separation", -3); fv.mouse_filter = Control.MOUSE_FILTER_IGNORE; fact.add_child(fv); t["hFact"] = lab("", 17, 600); fv.add_child(t.hFact); fv.add_child(lab("More about this plane", 13, 500, Color.WHITE, 0.9)); fact.tapped.connect(func() -> void: tap.emit("hFact"))
	var cor := HBoxContainer.new(); cor.add_theme_constant_override("separation", 8); home.add_child(cor); pin(cor, 1, 0, 1, 0, -300, maxf(16, inset[1]), -maxf(16, inset[2]), maxf(16, inset[1]) + 44); cor.alignment = BoxContainer.ALIGNMENT_END
	cor.add_child(button("hNet", "Friends", "hNetT", "solo", "cor")); cor.add_child(button("hSet", "Settings", "", "", "cor")); (t.hNetT as Label).add_theme_color_override("font_color", Color(1, 1, 1, 0.9))
	strip_box = PanelContainer.new(); var ss := box(PAPER, Color.TRANSPARENT, 0, 5, 0, 0); ss.shadow_color = Color(0, 20 / 255.0, 36 / 255.0, 0.4); ss.shadow_size = 17; ss.shadow_offset = Vector2(0, 10); strip_box.add_theme_stylebox_override("panel", ss); strip_box.clip_children = CanvasItem.CLIP_CHILDREN_DISABLED
	home.add_child(strip_box); pin(strip_box, 0, 1, 1, 1, maxf(14, inset[0]), -(maxf(24, inset[3] + 12) + 71), -maxf(14, inset[2]), -maxf(24, inset[3] + 12)); strip_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	strip = HBoxContainer.new(); strip.add_theme_constant_override("separation", 0); strip_box.add_child(strip)
	for q in [["Plane", "Aircraft"], ["From", "From"], ["To", "To"], ["Start", "Start at"], ["Time", "Time"], ["Wx", "Weather"]]:
		var k := Tap.new(); var n := box(Color.TRANSPARENT, RULE, 0, 0, 12, 9); n.border_width_right = 1; n.content_margin_bottom = 10; var w := n.duplicate(); w.bg_color = Color.WHITE
		if q[0] == "Plane": n.corner_radius_top_left = 5; n.corner_radius_bottom_left = 5; w.corner_radius_top_left = 5; w.corner_radius_bottom_left = 5
		k.looks(n, w, w); k.custom_minimum_size = Vector2(0, 66); k.size_flags_horizontal = Control.SIZE_EXPAND_FILL; k.clip_contents = true; strip.add_child(k)
		var v := VBoxContainer.new(); v.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_theme_constant_override("separation", -2); v.mouse_filter = Control.MOUSE_FILTER_IGNORE; k.add_child(v)
		v.add_child(lab(q[1], 13, 500, GREY)); var val := lab("", 19, 700, INK2); val.clip_text = true; val.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; v.add_child(val); var sub := lab("", 12.5, 500, GREY); sub.clip_text = true; sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; v.add_child(sub)
		cells[q[0]] = [k, val, sub]; b["h" + q[0]] = k; var id: String = q[0]; k.tapped.connect(func() -> void: tap.emit("h" + id))
	var fly := Tap.new(); var fs := box(WARM, Color.TRANSPARENT, 0, 0, 0, 0); fs.corner_radius_top_right = 5; fs.corner_radius_bottom_right = 5; var fd := fs.duplicate(); fd.bg_color = Color("ffa75c"); fly.looks(fs, fd); fly.custom_minimum_size = Vector2(165, 66); strip.add_child(fly); b["hFly"] = fly
	var fl := lab("Fly", 28, 700, DARK); fl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; fl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; fly.add_child(fl); fly.tapped.connect(func() -> void: tap.emit("hFly"))
	pick = PanelContainer.new(); var ps := box(PAPER, Color.TRANSPARENT, 0, 5, 6, 6); ps.shadow_color = Color(0, 20 / 255.0, 36 / 255.0, 0.4); ps.shadow_size = 17; ps.shadow_offset = Vector2(0, 10); pick.add_theme_stylebox_override("panel", ps); pick.visible = false; home.add_child(pick)
	var sc := ScrollContainer.new(); sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; sc.name = "S"; pick.add_child(sc); pick_list = VBoxContainer.new(); pick_list.add_theme_constant_override("separation", 0); pick_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sc.add_child(pick_list)

func cell(id: String, val: String, sub := "") -> void:
	(cells[id][1] as Label).text = val; (cells[id][2] as Label).text = sub; (cells[id][2] as Label).visible = sub != ""; (cells[id][0] as Tap).on = pick_open == id

func shut_pick() -> void:
	if pick_open != "": (cells[pick_open][0] as Tap).on = false
	pick_open = ""; pick.visible = false

## a list that opens over the cell you tapped. items: a heading (String) or [text, note, is it chosen, what to do, keep open]
func list(id: String, items: Array) -> void:
	shut_pick(); pick_open = id; (cells[id][0] as Tap).on = true
	for c in pick_list.get_children(): c.queue_free()
	var n := 0; var cur_y := -1.0; var y := 0.0
	for q in items:
		n += 1
		if q is String:
			var h := lab(q, 13, 600, GREY); var m := MarginContainer.new(); m.add_theme_constant_override("margin_left", 10); m.add_theme_constant_override("margin_top", 8); m.add_theme_constant_override("margin_bottom", 4); m.add_child(h); pick_list.add_child(m); y += 30; continue
		var k := Tap.new(); var st := box(Color.TRANSPARENT, RULE, 0, 0, 10, 9); st.border_width_bottom = 1 if n < items.size() else 0; var w := st.duplicate(); w.bg_color = Color.WHITE; var c := w.duplicate(); c.border_color = WARM; c.border_width_left = 4; c.border_width_bottom = 0
		k.looks(c if q[2] else st, w); k.custom_minimum_size = Vector2(218, 44); pick_list.add_child(k)
		var v := VBoxContainer.new(); v.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_theme_constant_override("separation", -1); v.mouse_filter = Control.MOUSE_FILTER_IGNORE; k.add_child(v); v.add_child(lab(q[0], 17, 600, INK2))
		if q[1] != "": var s := lab(q[1], 13, 500, GREY); s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; s.custom_minimum_size.x = 290; v.add_child(s)
		if q[2]: cur_y = y
		y += 62 if q[1] != "" else 44
		var go: Callable = q[3]; var stay: bool = q.size() > 4 and q[4]
		k.tapped.connect(func() -> void:
			go.call()
			if not stay: shut_pick())
	pick.visible = true; var at: Control = cells[id][0]; var sc: ScrollContainer = pick.get_node("S")
	var maxh := size.y - 190; sc.custom_minimum_size = Vector2(230, minf(y, maxh)); pick.reset_size()
	await get_tree().process_frame
	if pick_open != id: return
	var wd := pick.size.x; pick.position = Vector2(clampf(at.global_position.x - global_position.x, 14, size.x - wd - 14), strip_box.position.y - 8 - pick.size.y)
	sc.scroll_vertical = int(maxf(0, cur_y - 60)) if cur_y >= 0 and id != "From" and id != "To" else 0

# ---------------------------------------------------------------- the pause menu
func _build_sheet() -> void:
	sheet = ColorRect.new(); (sheet as ColorRect).color = Color(9 / 255.0, 16 / 255.0, 23 / 255.0, 0.8); sheet.set_anchors_preset(Control.PRESET_FULL_RECT); sheet.visible = false; add_child(sheet)
	var sc := ScrollContainer.new(); sc.set_anchors_preset(Control.PRESET_FULL_RECT); sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; sheet.add_child(sc)
	var m := MarginContainer.new(); m.size_flags_horizontal = Control.SIZE_EXPAND_FILL; for s in [["margin_top", maxf(16, inset[1])], ["margin_left", maxf(16, inset[0])], ["margin_right", maxf(16, inset[2])], ["margin_bottom", 20.0]]: m.add_theme_constant_override(s[0], int(s[1]))
	sc.add_child(m); var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 12); v.custom_minimum_size.x = 0; v.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; m.add_child(v); v.name = "in"
	var top := HBoxContainer.new(); top.add_theme_constant_override("separation", 10); v.add_child(top); t["shT"] = lab("Paused", 28, 700); (t.shT as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL; top.add_child(t.shT)
	var hm := button("bHome", "Main menu", "", "", "sheet"); hm.custom_minimum_size.x = 0; top.add_child(hm); top.add_child(button("bGo", "Back to the flight", "", "", "big"))
	for sec in [["Start again", [["bStand", "Parking stand", "engines off"], ["bRun", "Runway", "ready to go"], ["bFar", "Approach", "autopilot on"], ["bAir", "Short final", "about to land"]]],
			["Fly together", [["bForm", "Formation", "beside a leader or a friend"], ["bAirFuel", "Fuel in the air", "behind a tanker"], ["bTank", "Fuel", "real", "tTank"]]],
			["Targets", [["bRange", "Practice range", "fighters with missiles"]]],
			["Change", [["bPlane", "Aircraft", "", "tPlane"], ["bAbout", "About this plane", "true stories"], ["bWx", "Weather", "", "tWx"], ["bTime", "Time", "", "tTime"]]],
			["Settings", [["bGfx", "Graphics", "", "tGfx"], ["bSound", "Sound", "on", "tSound"], ["bSong", "Music on the plane", "your own song"], ["bGuide", "Co-pilot's steps", "on", "tGuide"]]]]:
		var h := lab(sec[0], 15, 600, Color.WHITE, 0.85); v.add_child(h); var g := GridContainer.new(); g.columns = 5; g.add_theme_constant_override("h_separation", 7); g.add_theme_constant_override("v_separation", 7); v.add_child(g); g.set_meta("grid", true)
		for q in sec[1]:
			var k := button(q[0], q[1], q[3] if q.size() > 3 else "", q[2], "sheet"); g.add_child(k)
	var fit := func() -> void:
		var w := minf(720, sheet.size.x - 32); v.custom_minimum_size.x = w; var cols := maxi(1, int(floor((w + 7) / 135.0))); var cw := floorf((w - 7 * (cols - 1)) / cols)
		for c in v.get_children():
			if c.has_meta("grid"):
				(c as GridContainer).columns = cols
				for k in c.get_children():
					(k as Control).custom_minimum_size.x = cw; var vb := k.get_child(0)
					if vb.get_child_count() > 1: var sm: Label = vb.get_child(1); sm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; sm.custom_minimum_size.x = cw - 22
	sheet.resized.connect(fit); sheet.visibility_changed.connect(fit)

# ---------------------------------------------------------------- small pop-up lists beside the buttons
func _build_menu() -> void:
	menu = PanelContainer.new(); menu.add_theme_stylebox_override("panel", box(Color(12 / 255.0, 18 / 255.0, 26 / 255.0, 0.9), LINE, 1, 10, 8, 8)); menu.visible = false; add_child(menu)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 5); v.name = "V"; menu.add_child(v)

func shut_menu() -> void:
	menu.visible = false; menu_for = ""

## Buttons you can slide on, as in Infinite Flight: put the thumb on it, the choices open beside it, slide up or down to one and let go.
## A short tap still opens the list and leaves it open.
signal slid(id: String, way: float)      # one that has no list: how far the finger has moved up since the last time
var _sl := {}
func slides(id: String, free := false) -> void:
	var k: Tap = b[id]; k.slide = true
	k.down.connect(func(at: Vector2) -> void:
		var was: bool = menu.visible and menu_for == id; _sl = {"id": id, "y": at.y, "y0": at.y, "go": false, "pick": -1, "was": was, "free": free}
		if not was and not free: tap.emit(id))
	k.moved.connect(func(at: Vector2) -> void:
		if _sl.get("id", "") != id: return
		if not _sl.go and absf(at.y - _sl.y0) < 9 and absf(at.x - k.size.x / 2) < k.size.x: return
		if free: _sl.go = true; slid.emit(id, _sl.y - at.y); _sl.y = at.y; return
		if not (menu.visible and menu_for == id): return
		var L: Array = menu.get_node("V").get_children(); var cur := 0
		for i in L.size(): if L[i].get_meta("cur", false): cur = i
		_sl.go = true; var p: Vector2 = k.get_global_transform() * at; var n := clampi(cur + roundi((at.y - _sl.y0) / 34.0), 0, L.size() - 1)
		if menu.get_global_rect().grow(6).has_point(p):      # the finger is on the list itself: what lies under it
			for i in L.size(): if p.y < (L[i] as Control).get_global_rect().end.y + 2: n = i; break
		if n != _sl.pick:
			_sl.pick = n
			for i in L.size(): (L[i] as Tap).add_theme_stylebox_override("panel", box(Color(1, 138 / 255.0, 42 / 255.0, 0.55), WARM, 2, 7, 12, 6) if i == n else (L[i] as Tap).st.normal))
	k.up.connect(func() -> void:
		if _sl.get("id", "") != id: return
		var q := _sl; _sl = {}
		if q.go and q.pick >= 0 and menu.visible and menu_for == id:
			var L: Array = menu.get_node("V").get_children()
			if q.pick < L.size(): (L[q.pick].get_meta("go") as Callable).call()
			shut_menu()
		elif not q.go and free: tap.emit(id)
		elif q.was and not q.go: shut_menu())

## items: [label, note, is it chosen, what to do, keep open]
func open_menu(anchor_id: String, items: Array) -> void:
	if menu_for == anchor_id and menu.visible:
		var keep := false
		for q in items: keep = keep or (q.size() > 4 and q[4])
		if not keep or items.is_empty(): shut_menu(); return
	var v: VBoxContainer = menu.get_node("V")
	for c in v.get_children(): v.remove_child(c); c.queue_free()
	for q in items:
		var k := Tap.new(); k.looks(box(GLASS, LINE, 1, 7, 12, 6), box(Color(1, 1, 1, 0.28), LINE, 1, 7, 12, 6)); if q[2]: k.looks(box(GLASS, WARM, 2, 7, 12, 6), box(Color(1, 1, 1, 0.28), LINE, 1, 7, 12, 6))
		k.custom_minimum_size = Vector2(120, BTN); v.add_child(k); var c := VBoxContainer.new(); c.alignment = BoxContainer.ALIGNMENT_CENTER; c.add_theme_constant_override("separation", -3); c.mouse_filter = Control.MOUSE_FILTER_IGNORE; k.add_child(c); c.add_child(lab(q[0], 15, 600))
		if q[1] != "": var s := lab(q[1], 12.5, 500, Color.WHITE, 0.85); s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; s.custom_minimum_size.x = minf(250, q[1].length() * 6.2); c.add_child(s)
		var go: Callable = q[3]; var stay: bool = q.size() > 4 and q[4]; k.set_meta("cur", bool(q[2])); k.set_meta("go", go)
		k.tapped.connect(func() -> void:
			go.call()
			if not stay: shut_menu())
	menu_for = anchor_id; menu.visible = true; menu.reset_size()
	await get_tree().process_frame
	if menu_for != anchor_id: return
	var a: Control = b[anchor_id]; var r := Rect2(a.global_position - global_position, a.size); var left := r.position.x < size.x / 2
	var x := r.end.x + 8 if left else r.position.x - 8 - menu.size.x; var bottom := maxf(46, size.y - r.end.y); var y := size.y - bottom - menu.size.y
	menu.position = Vector2(x, maxf(6, y))

## the camera picker (#menu.cams): two columns side by side
func open_cams(anchor_id: String, left: Array, right: Array) -> void:
	var v: VBoxContainer = menu.get_node("V")
	for c in v.get_children(): v.remove_child(c); c.queue_free()
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 8); v.add_child(row)
	for side in 2:
		var col := VBoxContainer.new(); col.add_theme_constant_override("separation", 4); row.add_child(col)
		for q in (left if side == 0 else right):
			var k := Tap.new(); var st: StyleBox
			if side == 0: st = box(Color(1, 1, 1, 0.16) if q[1] else Color.TRANSPARENT, Color.TRANSPARENT, 1, 7, 10, 4)
			else: st = box(GLASS, WARM if q[1] else LINE, 2 if q[1] else 1, 7, 10, 4)
			k.looks(st, box(Color(1, 1, 1, 0.28), LINE, 1, 7, 10, 4)); k.custom_minimum_size = Vector2(104, 36); col.add_child(k)
			var l := lab(q[0], BASE, 600); l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; k.add_child(l); var go: Callable = q[2]; k.tapped.connect(func() -> void: go.call())
	menu_for = anchor_id; menu.visible = true; menu.reset_size()
	await get_tree().process_frame
	if menu_for != anchor_id: return
	var a: Control = b[anchor_id]; var r := Rect2(a.global_position - global_position, a.size); menu.reset_size()
	menu.position = Vector2(r.position.x - 8 - menu.size.x, maxf(6, size.y - maxf(46, size.y - r.end.y) - menu.size.y))

# ---------------------------------------------------------------- the autopilot panel (panel.js)
# four targets on top (tap one to hold it, drag it or use the buttons to change it), the modes underneath
var ap_box: PanelContainer; var ap_dial := {}; var ap_mode := {}; var ap_rep := {}; var ap_ils: Control
const AP_DIALS := [["tSpd", "Speed", "apSpd"], ["tHdg", "Heading", "apHdg"], ["tAlt", "Altitude", "apAlt"], ["tVs", "Climb", "apVs"]]
const AP_MODES := [["ap", "AP"], ["nav", "NAV"], ["vnav", "VNAV"], ["loc", "LOC"], ["app", "APP"]]
func _ap_looks(k: Tap) -> void:
	k.looks(box(Color(1, 1, 1, 0.09), Color(1, 1, 1, 0.34), 1, 6, 4, 1), box(Color(1, 1, 1, 0.28), Color(1, 1, 1, 0.34), 1, 6, 4, 1), box(Color(1, 138 / 255.0, 42 / 255.0, 0.24), WARM, 2, 6, 4, 1))
func _ap_two(word: String, small: String, big := false) -> Array:
	var k := Tap.new(); _ap_looks(k); k.custom_minimum_size = Vector2(0, 34 if BTN > 34 else 30); var v := VBoxContainer.new(); v.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_theme_constant_override("separation", -4); v.mouse_filter = Control.MOUSE_FILTER_IGNORE; k.add_child(v)
	var m := lab(word, (18.0 if BTN > 34 else 15.5) if big else BASE, 700 if big else 600); m.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; m.clip_text = true; v.add_child(m); var sm := lab(small, 11.5, 500, Color.WHITE, 0.85); sm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(sm); return [k, m, sm]
func _build_ap() -> void:
	ap_box = PanelContainer.new(); ap_box.add_theme_stylebox_override("panel", box(Color(12 / 255.0, 18 / 255.0, 26 / 255.0, 0.72), LINE, 1, 10, 7, 7)); ap_box.visible = false; add_child(ap_box)
	var col := VBoxContainer.new(); col.add_theme_constant_override("separation", 6); ap_box.add_child(col); var top := HBoxContainer.new(); top.add_theme_constant_override("separation", 6); col.add_child(top)
	var r1 := HBoxContainer.new(); r1.add_theme_constant_override("separation", 5); r1.size_flags_horizontal = Control.SIZE_EXPAND_FILL; top.add_child(r1)
	for q in AP_DIALS:
		var d := VBoxContainer.new(); d.add_theme_constant_override("separation", 3); d.size_flags_horizontal = Control.SIZE_EXPAND_FILL; r1.add_child(d); var key: String = q[0]; var hold: String = q[2]
		var two := _ap_two("", q[1], true); var v: Tap = two[0]; d.add_child(v); ap_dial[key] = {"v": v, "b": two[1]}
		var st := {"x0": 0.0, "was": 0}
		v.down.connect(func(at: Vector2) -> void: st.x0 = at.x; st.was = 0)
		v.moved.connect(func(at: Vector2) -> void:
			var n := int((at.x - st.x0) / 9.0)
			if n != st.was: tap.emit("ap:turn:%s:%d" % [key, n - st.was]); st.was = n)
		v.up.connect(func() -> void:
			if st.was == 0: tap.emit("ap:hold:%s:%s" % [key, hold]))
		var pm := HBoxContainer.new(); pm.add_theme_constant_override("separation", 3); d.add_child(pm)
		for sg in [-1, 1]:
			var b2 := Tap.new(); _ap_looks(b2); b2.custom_minimum_size = Vector2(0, 30 if BTN > 34 else 27); b2.size_flags_horizontal = Control.SIZE_EXPAND_FILL; var l := lab("\u2212" if sg < 0 else "+", 19, 700); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; b2.add_child(l); pm.add_child(b2)
			b2.down.connect(func(_at: Vector2) -> void: ap_rep = {"k": key, "s": sg, "n": 0, "t": 0.0})
			b2.up.connect(func() -> void: ap_rep = {})
	if BTN > 34:      # the small picture of the runway's beams (empty until the autopilot can follow them)
		ap_ils = Control.new(); ap_ils.custom_minimum_size = Vector2(76, 76); ap_ils.size_flags_vertical = Control.SIZE_SHRINK_CENTER; ap_ils.mouse_filter = Control.MOUSE_FILTER_IGNORE; top.add_child(ap_ils)
		ap_ils.draw.connect(_beams)
	var r2 := HBoxContainer.new(); r2.add_theme_constant_override("separation", 5); col.add_child(r2)
	for q in AP_MODES:
		var two := _ap_two(q[1], "off"); var k: Tap = two[0]; k.size_flags_horizontal = Control.SIZE_EXPAND_FILL; r2.add_child(k); ap_mode[q[0]] = {"b": k, "s": two[2]}; var key: String = q[0]; k.tapped.connect(func() -> void: tap.emit("ap:mode:" + key))
	var to := _ap_two("To", "pick one"); (to[0] as Tap).size_flags_horizontal = Control.SIZE_EXPAND_FILL; (to[0] as Tap).size_flags_stretch_ratio = 1.5; r2.add_child(to[0]); ap_to = {"b": to[0], "t": to[1], "s": to[2]}; b["apTo"] = to[0]; (to[0] as Tap).tapped.connect(func() -> void: tap.emit("ap:to"))
	var rw := _ap_two("", "runway"); (rw[0] as Tap).size_flags_horizontal = Control.SIZE_EXPAND_FILL; r2.add_child(rw[0]); ap_rw = {"b": rw[0], "t": rw[1]}; b["apRw"] = rw[0]; (rw[0] as Tap).visible = false; (rw[0] as Tap).tapped.connect(func() -> void: tap.emit("ap:rw"))

## draws the panel from the autopilot's switches (draw() in panel.js)
var ap_to := {}; var ap_rw := {}; var ap_nav = null; var cur := ""
static func _lit(k: Tap, st: String) -> void: k.on = st == "on"; k.arm = st == "arm"
func ap_draw(ap: Dictionary, nav) -> void:
	ap_nav = nav
	if not ap_box.visible: return
	var gs: bool = ap.gs == "on"; var v: bool = ap.vnav; var lat := "loc" if ap.loc == "on" else ("nav" if ap.nav else "hdg")
	(ap_dial.tSpd.b as Label).text = "%d kt" % roundi(ap.tSpd); (ap_dial.tHdg.b as Label).text = "%03d\u00b0" % (roundi(ap.tHdg) % 360); (ap_dial.tAlt.b as Label).text = _th(int(ap.tAlt)) + " ft"; (ap_dial.tVs.b as Label).text = ("+" if ap.tVs > 0 else "") + _th(int(ap.tVs))
	_lit(ap_dial.tSpd.v, ("arm" if (v or gs) else "on") if (ap.on and ap.spd) else ""); _lit(ap_dial.tHdg.v, "on" if (ap.on and ap.hdg and lat == "hdg") else ""); _lit(ap_dial.tAlt.v, ("arm" if (v or ap.vs) else "on") if (ap.on and ap.alt and not gs) else ""); _lit(ap_dial.tVs.v, "on" if (ap.on and ap.vs and not gs) else "")
	var st := {"ap": "on" if ap.on else "", "nav": "on" if ap.nav else "", "vnav": "on" if v else "", "loc": ap.loc, "app": "on" if gs else ("arm" if ap.app else "")}
	for k in st: _lit(ap_mode[k].b, st[k]); (ap_mode[k].s as Label).text = "on" if st[k] == "on" else ("waiting" if st[k] == "arm" else "off")
	var far: float = nav.far(); var q = nav.end(); (ap_to.t as Label).text = "To " + nav.long_name() if not nav.dest.is_empty() else "To"
	(ap_to.s as Label).text = ("%d m" % (roundi(far / 10.0) * 10) if far < 950 else ("%.1f km" % (far / 1000.0) if far < 1e5 else _th(roundi(far / 1000.0)) + " km")) if (not nav.dest.is_empty() and far >= 0) else "pick one"
	(ap_rw.b as Tap).visible = q != null
	if q != null: (ap_rw.t as Label).text = q.name
	if ap_ils: ap_ils.queue_redraw()
## the beams: the diamond below shows left and right, the one beside it high and low
func _beams() -> void:
	var S := 76.0; var a := S * 0.42; var u := S * 0.32; var y := S * 0.88; var x := S * 0.88; ap_ils.draw_style_box(box(Color(0, 0, 0, 0.42), Color.TRANSPARENT, 0, 6, 0, 0), Rect2(0, 0, S, S))
	var d = ap_nav.dev() if ap_nav != null else null; var ok: bool = d != null and d.t > -d.q.len * 0.6 and d.t < 46000 and absf(d.loc) < 30 and absf(d.facing) < 100; var c := Color(1, 1, 1, 0.9 if ok else 0.35)
	for i in [-1.0, -0.5, 0.5, 1.0]: ap_ils.draw_arc(Vector2(a + u * i, y), 2.4, 0, TAU, 16, c, 1.5, true); ap_ils.draw_arc(Vector2(x, a + u * i), 2.4, 0, TAU, 16, c, 1.5, true)
	ap_ils.draw_line(Vector2(a, y - 6), Vector2(a, y + 6), c, 1.5); ap_ils.draw_line(Vector2(x - 6, a), Vector2(x + 6, a), c, 1.5)
	# your plane and the runway, seen from above: how the nose lies to the middle line
	ap_ils.draw_line(Vector2(a, a - 9), Vector2(a, a + 9), c, 1.5); ap_ils.draw_line(Vector2(a - 9, a), Vector2(a + 9, a), c, 1.5); ap_ils.draw_line(Vector2(a - 4, a + 8), Vector2(a + 4, a + 8), c, 1.5)
	if not ok: return
	var lx := clampf(-d.loc / 2.5, -1, 1); var gy := clampf(d.gs / 0.7, -1, 1)
	var dm := func(cx: float, cy: float, full: bool) -> void:
		var pts := PackedVector2Array([Vector2(cx, cy - 6), Vector2(cx + 5, cy), Vector2(cx, cy + 6), Vector2(cx - 5, cy)])
		if full: ap_ils.draw_colored_polygon(pts, WARM)
		pts.append(pts[0]); ap_ils.draw_polyline(pts, WARM, 1.8, true)
	dm.call(a + u * lx, y, absf(d.loc) < 2.5)
	if d.t > 0: dm.call(x, a + u * gy, absf(d.gs) < 0.7)
	# the runway's middle line, turned the way it lies to your nose; kept inside the picture's own square
	var o := Vector2(a + u * lx, a); var ang := deg_to_rad(-d.facing); var dir := Vector2(sin(ang), -cos(ang)); var lim := S * 0.8; var t0 := -S; var t1 := S
	for ax in 2:      # clip the line to 0..lim on both axes
		var p0: float = o[ax]; var dd: float = dir[ax]
		if absf(dd) < 1e-6:
			if p0 < 0 or p0 > lim: return
		else:
			var ta := (0 - p0) / dd; var tb := (lim - p0) / dd; t0 = maxf(t0, minf(ta, tb)); t1 = minf(t1, maxf(ta, tb))
	if t1 > t0: ap_ils.draw_line(o + dir * t0, o + dir * t1, WARM, 2.0, true)
static func _th(n: int) -> String:
	var t := str(absi(n)); var out := ""
	while t.length() > 3: out = "," + t.right(3) + out; t = t.left(t.length() - 3)
	return ("-" if n < 0 else "") + t + out
func ap_place() -> void:
	var w := minf(560, size.x - 2 * (COL + STICK + 46)); ap_box.custom_minimum_size.x = w; ap_box.reset_size()
	if ap_ils: ap_ils.visible = size.x > 930
	ap_box.position = Vector2(((size.x - ap_box.size.x) / 2), size.y - (BAR + 18 + BTN) - ap_box.size.y).round()

# ---------------------------------------------------------------- the co-pilot's card (the card in guide.js)
var guide_box: PanelContainer; var guide_key := ""; var here: Panel; var here_at: Control; var here_t := 0.0
func _build_guide() -> void:
	guide_box = PanelContainer.new(); guide_box.visible = false; guide_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; topc.add_child(guide_box); topc.move_child(guide_box, 1)
	here = Panel.new(); here.add_theme_stylebox_override("panel", box(Color.TRANSPARENT, WARM, 4, 9, 0, 0)); here.mouse_filter = Control.MOUSE_FILTER_IGNORE; here.visible = false; add_child(here)
func guide_paint(v: Dictionary) -> void:
	var now := JSON.stringify(v) if not v.is_empty() else ""
	if now == guide_key: return
	guide_key = now
	for c in guide_box.get_children(): guide_box.remove_child(c); c.queue_free()
	guide_box.visible = not v.is_empty()
	if v.is_empty(): return
	var bad: bool = v.bad; var small := BTN <= 34
	guide_box.add_theme_stylebox_override("panel", box(Color(74 / 255.0, 16 / 255.0, 12 / 255.0, 0.9), BAD, 1, 10, 10, 7) if bad else box(GLASS, Color.TRANSPARENT, 0, 10, 10, 7)); guide_box.custom_minimum_size.x = minf(470.0 if bad else 430.0, size.x - 2 * COL - 48)
	var col := VBoxContainer.new(); col.add_theme_constant_override("separation", 1); guide_box.add_child(col)
	var head := HBoxContainer.new(); head.add_theme_constant_override("separation", 8); col.add_child(head)
	var h := lab(v.title, (16.0 if small else 19.0) if bad else 15.0, 700, Color.WHITE, 1.0 if bad else 0.9); h.size_flags_horizontal = Control.SIZE_EXPAND_FILL; head.add_child(h)
	if v.count != "": head.add_child(lab(v.count, 13, 500, Color.WHITE, 0.8))
	if bad or v.more:
		var x := Tap.new(); x.looks(box(Color.TRANSPARENT, Color.TRANSPARENT, 0, 4, 4, 0)); var xl := lab("Close" if bad else ("Less" if v.open else "All steps"), 13, 500, Color.WHITE, 0.85); x.add_child(xl); head.add_child(x)
		var ul := ColorRect.new(); ul.color = Color(1, 1, 1, 0.85); ul.mouse_filter = Control.MOUSE_FILTER_IGNORE; ul.custom_minimum_size = Vector2(0, 1); ul.size_flags_vertical = Control.SIZE_SHRINK_END; x.add_child(ul)
		var id: String = v.id; x.tapped.connect(func() -> void: tap.emit("guide:x:" + ("bad:" + id if bad else "more")))
	if v.why != "" and not (bad and small): var p := lab(v.why, 14, 500); p.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; col.add_child(p)
	for i in (v.steps as Array).size():
		var st: Array = v.steps[i]; var ok: bool = st[1]; var cur: bool = not ok and i == int(v.next)
		if bad and small and not cur: continue
		var row := Tap.new(); row.looks(box(Color.TRANSPARENT, Color.TRANSPARENT, 0, 6, 6, 3), box(Color(1, 1, 1, 0.18), Color.TRANSPARENT, 0, 6, 6, 3)); col.add_child(row)
		var hb := HBoxContainer.new(); hb.add_theme_constant_override("separation", 6); hb.mouse_filter = Control.MOUSE_FILTER_IGNORE; row.add_child(hb)
		var dot := Control.new(); dot.custom_minimum_size = Vector2(16, 18); dot.mouse_filter = Control.MOUSE_FILTER_IGNORE; hb.add_child(dot)
		dot.draw.connect(func() -> void:
			if ok: dot.draw_polyline(PackedVector2Array([Vector2(2, 9), Vector2(6, 14), Vector2(13, 3)]), Color("6fe08a"), 2.5, true)
			elif cur: dot.draw_circle(Vector2(7, 9), 7, WARM)
			else: dot.draw_arc(Vector2(7, 9), 6, 0, TAU, 24, Color.WHITE, 2.0, true))
		var l := lab(st[0], 14.5 if small else 15.5, 700 if cur else 500, Color.WHITE, 0.6 if ok else (1.0 if cur else 0.75)); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; hb.add_child(l)
		var what: String = st[2]
		if what == "" or ok: row.off = true; row.modulate.a = 1.0
		else: row.tapped.connect(func() -> void: tap.emit("guide:pt:" + what))
## show where a button is: a warm frame round it that beats for three seconds. false when it is not on the screen
func point_at(id: String) -> bool:
	var c: Control = stL if id == "stL" else (stR if id == "stR" else b.get(id))
	if c == null or not c.is_visible_in_tree(): return false
	here_at = c; here_t = 3.2; return true

# ---------------------------------------------------------------- about this plane (facts.js)
var facts: Control
## spec: [[word, value], ...]; stories: [[heading, text], ...]
func show_facts(title: String, spec: Array, stories: Array) -> void:
	if facts: facts.queue_free()
	facts = ColorRect.new(); (facts as ColorRect).color = Color(9 / 255.0, 16 / 255.0, 23 / 255.0, 0.88); facts.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(facts)
	var sc := ScrollContainer.new(); sc.set_anchors_preset(Control.PRESET_FULL_RECT); sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; facts.add_child(sc)
	var m := MarginContainer.new(); m.size_flags_horizontal = Control.SIZE_EXPAND_FILL; m.add_theme_constant_override("margin_top", int(maxf(16, inset[1]))); m.add_theme_constant_override("margin_left", int(maxf(16, inset[0]))); m.add_theme_constant_override("margin_right", int(maxf(16, inset[2]))); m.add_theme_constant_override("margin_bottom", 28); sc.add_child(m)
	var w := minf(640, size.x - 32); var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 0); v.custom_minimum_size.x = w; v.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; m.add_child(v)
	var top := HBoxContainer.new(); top.add_theme_constant_override("separation", 10); v.add_child(top); var h := lab(title, 28, 700); h.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; top.add_child(h)
	var x := button("factsX", "Close", "", "", "big"); x.looks(box(WARM, Color.TRANSPARENT, 0, 7, 22, 4), box(Color("ffa75c"), Color.TRANSPARENT, 0, 7, 22, 4)); top.add_child(x)
	var dl := HFlowContainer.new(); dl.add_theme_constant_override("h_separation", 26); dl.add_theme_constant_override("v_separation", 6); var dm := MarginContainer.new(); dm.add_theme_constant_override("margin_top", 14); dm.add_theme_constant_override("margin_bottom", 6); dm.add_child(dl); v.add_child(dm)
	for q in spec:
		var c := VBoxContainer.new(); c.add_theme_constant_override("separation", -3); c.add_child(lab(q[0], 13.5, 500, Color.WHITE, 0.8)); c.add_child(lab(q[1], 19, 600)); dl.add_child(c)
	for q in stories:
		var hm := MarginContainer.new(); hm.add_theme_constant_override("margin_top", 20); hm.add_theme_constant_override("margin_bottom", 3); var hh := lab(q[0], 19, 700); hh.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; hh.custom_minimum_size.x = w; hm.add_child(hh); v.add_child(hm)
		var t2 := lab(q[1], 17, 500, Color.WHITE, 0.95); t2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; t2.custom_minimum_size.x = w; t2.add_theme_constant_override("line_spacing", 3); v.add_child(t2)

func hide_facts() -> void:
	if facts: facts.queue_free(); facts = null

# ---------------------------------------------------------------- fly with friends
func _build_pals() -> void:
	pals = PanelContainer.new(); pals.add_theme_stylebox_override("panel", box(Color(12 / 255.0, 18 / 255.0, 26 / 255.0, 0.92), LINE, 1, 12, 16, 14)); pals.visible = false; add_child(pals)
	pals_box = VBoxContainer.new(); pals_box.add_theme_constant_override("separation", 9); pals_box.custom_minimum_size.x = 306; pals.add_child(pals_box)

func field(hint: String, value: String, caps := false) -> LineEdit:
	var i := LineEdit.new(); i.placeholder_text = hint; i.text = value; i.add_theme_font_override("font", F[600]); i.add_theme_font_size_override("font_size", 16); i.add_theme_color_override("font_placeholder_color", Color(1, 1, 1, 0.65)); i.custom_minimum_size = Vector2(0, 40); i.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for s in ["normal", "focus", "read_only"]: i.add_theme_stylebox_override(s, box(Color(1, 1, 1, 0.1), WARM if s == "focus" else LINE, 1, 7, 12, 4))
	if caps: i.text_changed.connect(func(x: String) -> void:
		var u := x.to_upper()
		if u != x: var c := i.caret_column; i.text = u; i.caret_column = c)
	return i

## g: {code, name, status}. What the buttons do comes back as tap("pals:start"), ("pals:alone"), ("pals:link"), ("pals:join:CODE"), ("pals:name:NAME")
func show_pals(g: Dictionary) -> void:
	for c in pals_box.get_children(): pals_box.remove_child(c); c.queue_free()
	var head := HBoxContainer.new(); head.add_theme_constant_override("separation", 8); var h := lab("Fly with friends", 19, 700); h.size_flags_horizontal = Control.SIZE_EXPAND_FILL; head.add_child(h); var x := button("palsX", "Close", "", "", "pal"); head.add_child(x); pals_box.add_child(head)
	if g.code == "":
		pals_box.add_child(lab("Start a sky, then send your friend the link.", 15, 500, Color.WHITE, 0.9)); var s := button("pals:start", "Start a sky", "", "", "big"); s.custom_minimum_size.y = 40; (t["pals:start"] as Label).add_theme_font_size_override("font_size", 15); pals_box.add_child(s)
	else:
		pals_box.add_child(lab("Your code", 15, 500, Color.WHITE, 0.9)); var c := lab(g.code, 34, 700); var fv := (F[700] as Font).duplicate(); c.add_theme_font_override("font", fv); pals_box.add_child(c)
		var sp := FontVariation.new(); sp.base_font = F[700]; sp.spacing_glyph = 5; c.add_theme_font_override("font", sp)
		var r := HBoxContainer.new(); r.add_theme_constant_override("separation", 8); var sh := button("pals:link", "Send the link", "", "", "big"); sh.custom_minimum_size.y = 40; sh.size_flags_horizontal = Control.SIZE_EXPAND_FILL; (t["pals:link"] as Label).add_theme_font_size_override("font_size", 15); r.add_child(sh); r.add_child(button("pals:alone", "Fly alone", "", "", "pal")); pals_box.add_child(r)
	var f := HBoxContainer.new(); f.add_theme_constant_override("separation", 8); var i := field("Friend's code", "", true); i.max_length = 12; f.add_child(i); var j := button("palsJ", "Join", "", "", "pal"); f.add_child(j); pals_box.add_child(f)
	var join := func() -> void: tap.emit("pals:join:" + i.text)
	j.tapped.connect(join); i.text_submitted.connect(func(_x: String) -> void: join.call())
	var nm := field("Your name", g.name); nm.max_length = 14; pals_box.add_child(nm); var named := func() -> void: tap.emit("pals:name:" + nm.text)
	nm.text_submitted.connect(func(_x: String) -> void: named.call(); nm.release_focus()); nm.focus_exited.connect(named)
	t["palsSt"] = lab(g.get("status", ""), 15, 500, Color.WHITE, 0.9); (t.palsSt as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; (t.palsSt as Control).custom_minimum_size = Vector2(300, 18); pals_box.add_child(t.palsSt)
	var who := VBoxContainer.new(); who.add_theme_constant_override("separation", 6); who.name = "who"; pals_box.add_child(who)
	for q in g.get("who", []):
		var row := VBoxContainer.new(); row.add_theme_constant_override("separation", -2); row.add_child(lab(q[0], 15, 600)); row.add_child(lab(q[1], 13, 500, Color.WHITE, 0.85))
		var line := HBoxContainer.new(); row.size_flags_horizontal = Control.SIZE_EXPAND_FILL; line.add_child(row); who.add_child(line)
		if q.size() > 3: line.add_child(button(q[3], q[2], "", "", "pal"))
	pals.visible = true; pals.reset_size()

## a line to type in: everybody on the radio hears it read out loud
var typ: PanelContainer = null
func type_box(ride) -> void:
	if typ != null: _type_off(); return
	ride.pick_voice(); typ = PanelContainer.new(); typ.add_theme_stylebox_override("panel", box(Color(12 / 255.0, 18 / 255.0, 26 / 255.0, 0.94), LINE, 1, 10, 9, 9)); add_child(typ); var r := HBoxContainer.new(); r.add_theme_constant_override("separation", 8); typ.add_child(r)
	var i := field("Say something to everybody", ""); i.max_length = 140; i.custom_minimum_size = Vector2(minf(340, size.x - 230), 44); r.add_child(i); var v := button("typV", ride.voice_name(), "", "", "pal"); r.add_child(v); var ok := button("typS", "Send", "", "", "pal"); r.add_child(ok)
	var go := func(_t = "") -> void:
		if ride.send(i.text): _type_off()
	i.text_submitted.connect(go); ok.tapped.connect(func() -> void: go.call()); v.tapped.connect(func() -> void: ride.pick_voice(true); txt("typV", ride.voice_name()))
	typ.reset_size(); typ.position = Vector2(((size.x - typ.size.x) / 2), 12).round(); i.grab_focus()
func _type_off() -> void:
	var f := get_viewport().gui_get_focus_owner()
	if f: f.release_focus()
	typ.queue_free(); typ = null
func hide_pals() -> void:
	pals.visible = false
	var f := get_viewport().gui_get_focus_owner()
	if f: f.release_focus()

extends Node3D
const World = preload("res://src/world.gd")
const Phys = preload("res://src/phys.gd")
const PlaneModel = preload("res://src/plane.gd")
const IslandScene = preload("res://src/scene.gd")
const Forest = preload("res://src/forest.gd")
const Clouds = preload("res://src/clouds.gd")
const ThumbStick = preload("res://ui/stick.gd")
## The game: one plane over the island. Flight model at 120 steps a second, the picture as fast as the device draws.

const DT := 1.0 / 120.0
const KT := 1.943844
const FT := 3.28084
var planes: Dictionary
var P: Dictionary
var s: Phys.State
var model: PlaneModel
var world: IslandScene
var forest: Forest
var clouds: Clouds
var cam: Camera3D
var inp := {"pitch": 0.0, "roll": 0.0, "yaw": 0.0, "throttle": 0.0, "brake": 1.0, "flaps": 0, "gear": 1, "spoilers": 0, "trim": 0.0, "rev": 0.0, "chute": 0, "pedal": 0.0, "cobra": 0}
var owed := 0.0
var stick_r := Vector2.ZERO; var rud_touch := 0.0; var hand := Vector3.ZERO; var kb := Vector3.ZERO
var foot := 0.0; var parked := true
var cam_dir := Vector3(0, 0, -1); var look := Vector2.ZERO; var view := "chase"; var cam_fresh := true; var look_touch := -1
var hud: Dictionary = {}
var ui: CanvasLayer
var msg: Label; var msg_t := 0.0
var over: Control
var menu: Control
var snd := {}
var fps_t := 0.0
var shot_at := -1; var shot_n := 0; var auto := ""; var test_look := Vector2.ZERO; var test_zoom := 1.0; var ahead := 0.0; var auto_t := 0.0      # for tests: save a picture after so many frames
const ORDER := ["c172", "b77w", "a388", "a359", "b789", "a225", "conc", "f16", "f22", "f35", "mig29", "su35", "sr71"]

func _ready() -> void:
	World.setup()
	planes = JSON.parse_string(FileAccess.get_file_as_string("res://data/planes.json"))
	for k in planes: Phys.prepare(planes[k])
	world = IslandScene.new(); add_child(world)
	forest = Forest.new(); add_child(forest)
	clouds = Clouds.new(); add_child(clouds); clouds.set_sun(world.sun.global_transform.basis.z)
	cam = Camera3D.new(); cam.fov = 62; cam.near = 0.6; cam.far = 120000; add_child(cam); cam.make_current()
	_build_ui(); _build_sound()
	var cfg := ConfigFile.new(); cfg.load("user://flight.cfg")
	var id: String = cfg.get_value("game", "plane", "c172")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("plane="): id = a.substr(6)
		if a.begins_with("shot="): shot_at = int(a.substr(5))
		if a.begins_with("view="): view = a.substr(5)
		if a.begins_with("auto="): auto = a.substr(5)
		if a.begins_with("look="): test_look = Vector2(float(a.substr(5).split(",")[0]), float(a.substr(5).split(",")[1])); test_zoom = float(a.substr(5).split(",")[2])
		if a.begins_with("ahead="): ahead = float(a.substr(6))
	get_tree().create_timer(3.0).timeout.connect(func() -> void:
		var b := ConfigFile.new(); b.load("user://boot.cfg"); b.set_value("boot", "tries", 0); b.save("user://boot.cfg"))
	set_plane(id if planes.has(id) and ORDER.has(id) else "c172", "air=1" in OS.get_cmdline_user_args())
	if ahead > 0:
		for i in int(ahead * 120): _auto(DT); Phys.step(s, inp, DT, World)
		cam_fresh = true; print("after ", ahead, " s: ", s.p, " ias ", s.ias * KT, " kt  ", s.crashed)

func set_plane(id: String, in_air := false) -> void:
	P = planes[id]
	if model: model.queue_free()
	model = PlaneModel.new(); add_child(model); model.setup(P)
	var cfg := ConfigFile.new(); cfg.load("user://flight.cfg"); cfg.set_value("game", "plane", id); cfg.save("user://flight.cfg")
	start(in_air)

func start(in_air := false) -> void:
	var a: Dictionary = World.AIRPORTS[0]; var st := World.start_point(a, in_air)
	if in_air: s = Phys.spawn(P, st.x, st.z, st.hdg, World, 320.0, P.vApp * 1.25, 0.55, 0.0)
	else: s = Phys.spawn(P, st.x, st.z, st.hdg, World)
	inp.throttle = 0.55 if in_air else 0.0; inp.gear = 1; inp.flaps = 0 if in_air else int(P.get("takeoffFlap", 0)); inp.spoilers = 0; inp.rev = 0.0; inp.chute = 0; parked = not in_air; foot = 0.0
	cam_fresh = true; look = Vector2.ZERO; over.visible = false; owed = 0.0
	say("%s. Push the left stick up for power, let go of the brake" % P.name if not in_air else P.name, 5)
	_sync_buttons()

func say(t: String, secs := 3.0) -> void:
	msg.text = t; msg_t = secs; msg.visible = true

# ---------------------------------------------------------------- controls
func _curve(x: float) -> float: return signf(x) * pow(absf(x), 1.35)      # small stick moves give fine control
func _ease(v: float, to: float, dt: float) -> float: return v + (to - v) * (1 - exp(-dt * 9))

func _controls(dt: float) -> void:
	var k := func(a: Key, b: Key) -> float: return (1.0 if Input.is_key_pressed(a) else 0.0) - (1.0 if Input.is_key_pressed(b) else 0.0)
	kb.x = _ease(kb.x, k.call(KEY_RIGHT, KEY_LEFT), dt); kb.y = _ease(kb.y, k.call(KEY_DOWN, KEY_UP), dt); kb.z = _ease(kb.z, k.call(KEY_D, KEY_A), dt)
	var th: float = k.call(KEY_W, KEY_S)
	if th != 0: inp.throttle = clampf(inp.throttle + th * dt * 0.6, 0, 1); if th > 0: inp.rev = 0.0
	var e := 1 - exp(-dt * 24); hand.y += (_curve(stick_r.y) - hand.y) * e; hand.x += (_curve(stick_r.x) - hand.x) * e; hand.z += (rud_touch - hand.z) * e      # a hand, not a switch
	inp.pitch = clampf(hand.y * (0.72 + 0.28 * absf(hand.y)) + kb.y, -1, 1); inp.roll = clampf(hand.x + kb.x, -1, 1); inp.yaw = clampf(hand.z + kb.z, -1, 1)
	inp.pedal += (maxf(foot, 1.0 if Input.is_key_pressed(KEY_SPACE) else 0.0) - inp.pedal) * (1 - exp(-dt * 9))
	if inp.pedal < 0.01: inp.pedal = 0.0
	inp.brake = 1.0 if parked else 0.0
	if inp.rev > 0 and (s.wheels_down == 0 or Vector2(s.v[0], s.v[2]).length() < Phys.REV_OFF + 1.5): inp.rev = 0.0

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_G: _gear()
			KEY_F: _flaps(1)
			KEY_V: _flaps(-1)
			KEY_B: _park()
			KEY_C: _view()
			KEY_R: start()
			KEY_X: _spoil()
			KEY_ESCAPE: menu.visible = not menu.visible
	# a finger on the open picture swings the camera round the plane
	if e is InputEventScreenTouch:
		if e.pressed and look_touch < 0: look_touch = e.index
		elif not e.pressed and e.index == look_touch: look_touch = -1
	elif e is InputEventScreenDrag and e.index == look_touch:
		look.x = wrapf(look.x + e.relative.x * 0.006, -PI, PI); look.y = clampf(look.y + e.relative.y * 0.005, -1.2, 1.2)

func _gear() -> void:
	if P.fixedGear: say("This plane's wheels do not fold"); return
	if s.wheels_down > 0: say("Not on the ground"); return
	inp.gear = 0 if inp.gear else 1; say("Wheels " + ("down" if inp.gear else "up")); _sync_buttons()
func _flaps(d: int) -> void:
	if P.autoFlap: say("The computer moves the flaps on this plane"); return
	inp.flaps = clampi(int(inp.flaps) + d, 0, P.flaps.size() - 1); say("Flaps " + str(P.flaps[inp.flaps][0])); _sync_buttons()
func _park() -> void:
	parked = not parked; say("Parking brake " + ("on" if parked else "off")); _sync_buttons()
func _spoil() -> void:
	if not P.spoilers: say("No spoilers on this plane"); return
	inp.spoilers = (int(inp.spoilers) + 1) % 3; say(["Spoilers in", "Spoilers out", "Spoilers armed for landing"][inp.spoilers]); _sync_buttons()
func _reverse() -> void:
	if P.reverse <= 0: say("No reverse thrust on this plane"); return
	if s.wheels_down == 0: say("Reverse works on the ground only"); return
	inp.throttle = 0.0; inp.rev = 0.0 if inp.rev > 0 else 1.0; say("Reverse thrust " + ("on" if inp.rev > 0 else "off"))
func _view() -> void:
	view = "pilot" if view == "chase" else "chase"; cam_fresh = true; look = Vector2.ZERO; say("Pilot's seat" if view == "pilot" else "Chase view")

func _auto(dt: float) -> void:
	auto_t += dt; var t := auto_t; parked = false; inp.brake = 0.0
	if auto == "takeoff":
		inp.throttle = 1.0 if t > 1 else 0.0; inp.pitch = (0.5 if s.air_t < 1 else 0.12) if s.ias > P.vRotate else 0.0
		if s.air_t >= 1: inp.gear = 0; inp.roll = 0.25 * sin(t * 0.5)
	elif auto == "turn": inp.throttle = 0.7; inp.gear = 0; inp.roll = 0.5 * sin(t * 0.4); inp.pitch = 0.2
	elif auto == "land": inp.flaps = P.flaps.size() - 1; inp.throttle = 0.3; inp.pitch = 0.05

# ---------------------------------------------------------------- every picture
func _process(dt: float) -> void:
	dt = minf(dt, 0.1)
	if not menu.visible:
		_controls(dt)
		if auto != "": _auto(dt)
		owed += dt
		while owed >= DT:
			Phys.step(s, inp, DT, World); owed -= DT
			if s.crashed != "" and not over.visible: _crashed()
	_place(dt); _camera(dt); forest.update(cam.global_position); clouds.update(cam.global_position); _hud(dt); _sound(dt)
	if msg_t > 0:
		msg_t -= dt
		if msg_t <= 0: msg.visible = false
	if shot_at >= 0:
		shot_n += 1
		if shot_n == shot_at:
			get_viewport().get_texture().get_image().save_png("/tmp/g_shot.png"); print("saved picture; fps ", Engine.get_frames_per_second(), " ", RenderingServer.get_video_adapter_name()); get_tree().quit()

func _crashed() -> void:
	over.visible = true; (over.get_node("T") as Label).text = s.crashed; _play("crash", 1.0)

func _place(dt: float) -> void:
	var k := owed      # the flight model is a little behind the picture: carry it forward so the picture is smooth
	model.position = Vector3(s.p[0] + s.v[0] * k, s.p[1] + s.v[1] * k, s.p[2] + s.v[2] * k)
	model.quaternion = Quaternion(s.q[0], s.q[1], s.q[2], s.q[3])
	model.visible = view != "pilot"
	model.pose({"rev": s.rev, "thr": s.thr, "gear": s.gear, "burner": s.burner, "ail": s.ail, "el": s.el, "rud": s.rud, "flap": s.flap, "spoil": s.spoil, "alpha": 0.0 if s.wheels_down else s.alpha, "steer": s.nose if s.wheels_down else 0.0,
		"speed": Vector2(s.v[0], s.v[2]).length(), "touch": s.on, "down": s.wheels_down > 0, "comp": s.comp, "sq": s.sq, "run": 1.0}, dt)

func _camera(dt: float) -> void:
	var p := model.position; var q := model.quaternion
	if view == "pilot":
		cam.near = 0.3; cam.fov = 68
		cam.global_transform = Transform3D(Basis(q) * Basis.from_euler(Vector3(-look.y * 0.9, -look.x, 0), EULER_ORDER_YXZ), p + q * model.eye)
		return
	cam.near = 0.6; cam.fov = 62
	var f := q * Vector3(0, 0, -1); var v := Vector3(s.v[0], s.v[1], s.v[2]); var sp := v.length(); var D: float = (0.75 * (P.span + P.length) + 2) / test_zoom
	if test_zoom != 1.0: look = test_look
	# follow where the plane is going; the horizon stays level so you can read the bank
	var dir := (v / sp).lerp(f, 0.35) if sp > 18 else f
	dir.y = clampf(dir.y, -0.8, 0.8); dir = dir.normalized()
	cam_dir = dir if cam_fresh else cam_dir.lerp(dir, 1 - exp(-dt * 3.5)).normalized(); cam_fresh = false
	var E := D * (1 + 0.16 * clampf((sp - 60) / 240, 0, 1))
	var d2 := cam_dir.rotated(Vector3.UP, -look.x); var h := clampf(0.32 + look.y * 0.9, -0.2, 1.4)      # dragging swings the camera around the plane
	var want := Vector3(-d2.x * E, -d2.y * E + E * h, -d2.z * E); var aim := p + d2 * D * 1.3 + Vector3(0, D * 0.19, 0)
	var m := clampf(look.length() / 0.6, 0, 1); aim = aim.lerp(p, m * m * (3 - 2 * m))
	var pos := p + want; var floor_y := World.height(pos.x, pos.z) + 1.5
	if pos.y < floor_y: pos.y = floor_y
	cam.global_position = pos; cam.look_at(aim, Vector3.UP)

# ---------------------------------------------------------------- what is on the glass
func _btn(t: String, cb: Callable, parent: Control, hold := false) -> Button:
	var b := Button.new(); b.text = t; b.custom_minimum_size = Vector2(104, 46); b.focus_mode = Control.FOCUS_NONE; b.add_theme_font_size_override("font_size", 16)
	var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.05, 0.08, 0.11, 0.55); sb.border_color = Color(1, 1, 1, 0.30); sb.set_border_width_all(1); sb.set_corner_radius_all(7); sb.content_margin_left = 8; sb.content_margin_right = 8
	var on := sb.duplicate(); on.bg_color = Color(1, 1, 1, 0.28)
	b.add_theme_stylebox_override("normal", sb); b.add_theme_stylebox_override("hover", sb); b.add_theme_stylebox_override("pressed", on); b.add_theme_stylebox_override("focus", sb)
	if not hold: b.pressed.connect(cb)
	parent.add_child(b); return b

static func _pin(c: Control, al: float, at: float, ar: float, ab: float, ol: float, ot: float, o_r: float, ob: float) -> void:
	c.anchor_left = al; c.anchor_top = at; c.anchor_right = ar; c.anchor_bottom = ab; c.offset_left = ol; c.offset_top = ot; c.offset_right = o_r; c.offset_bottom = ob

func _build_ui() -> void:
	ui = CanvasLayer.new(); add_child(ui)
	var root := Control.new(); root.set_anchors_preset(Control.PRESET_FULL_RECT); root.mouse_filter = Control.MOUSE_FILTER_IGNORE; ui.add_child(root)
	# the two thumb sticks
	var sl := ThumbStick.new(); sl.box = true; sl.label = "Power / rudder"; root.add_child(sl); _pin(sl, 0, 1, 0, 1, 170, -214, 294, -90)
	sl.moved.connect(func(x: float, _y: float, dy: float) -> void:
		rud_touch = signf(x) * maxf(0, absf(x) - 0.12) / 0.88
		var d := dy / (sl.size.x * 1.35)
		if d != 0: inp.throttle = clampf(inp.throttle + d, 0, 1); if d > 0: inp.rev = 0.0)
	sl.released.connect(func() -> void: rud_touch = 0.0)
	var sr := ThumbStick.new(); sr.label = "Stick"; root.add_child(sr)
	_pin(sr, 1, 1, 1, 1, -294, -214, -170, -90)
	sr.moved.connect(func(x: float, y: float, _dy: float) -> void: stick_r = Vector2(x, y))
	sr.released.connect(func() -> void: stick_r = Vector2.ZERO)
	# buttons down both sides
	var cl := VBoxContainer.new(); cl.add_theme_constant_override("separation", 5); root.add_child(cl); _pin(cl, 0, 1, 0, 1, 10, -64, 114, -64); cl.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hud["park"] = _btn("Parking brake", _park, cl); hud["rev"] = _btn("Reverse", _reverse, cl)
	var bk := _btn("Brakes (hold)", Callable(), cl, true); bk.button_down.connect(func() -> void: foot = 1.0); bk.button_up.connect(func() -> void: foot = 0.0)
	hud["spoil"] = _btn("Spoilers", _spoil, cl)
	var cr := VBoxContainer.new(); cr.add_theme_constant_override("separation", 5); root.add_child(cr); _pin(cr, 1, 1, 1, 1, -114, -64, -10, -64); cr.grow_vertical = Control.GROW_DIRECTION_BEGIN; cr.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	hud["gear"] = _btn("Wheels", _gear, cr); hud["fup"] = _btn("Flaps -", func() -> void: _flaps(-1), cr); hud["fdn"] = _btn("Flaps +", func() -> void: _flaps(1), cr); _btn("View", _view, cr); _btn("Menu", func() -> void: menu.visible = true, cr)
	# the numbers along the bottom
	var bar := HBoxContainer.new(); bar.alignment = BoxContainer.ALIGNMENT_CENTER; bar.add_theme_constant_override("separation", 26); root.add_child(bar)
	_pin(bar, 0, 1, 1, 1, 0, -56, 0, -6); bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var back := ColorRect.new(); back.color = Color(0.04, 0.06, 0.09, 0.55); back.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(back); root.move_child(back, 0)
	_pin(back, 0, 1, 1, 1, 0, -58, 0, 0)
	for q in [["spd", "Airspeed"], ["alt", "Altitude"], ["hdg", "Heading"], ["vs", "Climb ft/min"], ["pwr", "Power"], ["flap", "Flaps"], ["g", "G"], ["fps", "Pictures a second"]]:
		var v := VBoxContainer.new(); v.add_theme_constant_override("separation", -2); v.mouse_filter = Control.MOUSE_FILTER_IGNORE; bar.add_child(v)
		var b := Label.new(); b.add_theme_font_size_override("font_size", 22); b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(b); hud[q[0]] = b
		var l := Label.new(); l.text = q[1]; l.add_theme_font_size_override("font_size", 12); l.modulate = Color(1, 1, 1, 0.75); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(l)
	msg = Label.new(); msg.add_theme_font_size_override("font_size", 18); msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; root.add_child(msg)
	_pin(msg, 0, 0, 1, 0, 130, 14, -130, 40); msg.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8)); msg.add_theme_constant_override("shadow_offset_y", 1)
	hud["warn"] = Label.new(); hud.warn.add_theme_font_size_override("font_size", 24); hud.warn.add_theme_color_override("font_color", Color(1, 0.35, 0.25)); hud.warn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; root.add_child(hud.warn)
	_pin(hud.warn, 0, 0, 1, 0, 130, 44, -130, 76)
	# after a crash
	over = PanelContainer.new(); over.visible = false; root.add_child(over); over.set_anchors_and_offsets_preset(Control.PRESET_CENTER); over.grow_horizontal = Control.GROW_DIRECTION_BOTH; over.grow_vertical = Control.GROW_DIRECTION_BOTH
	var ov := VBoxContainer.new(); ov.add_theme_constant_override("separation", 10); over.add_child(ov); var t := Label.new(); t.name = "T"; t.add_theme_font_size_override("font_size", 26); t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; ov.add_child(t)
	_btn("Start again on the runway", func() -> void: start(), ov); _btn("Start in the air", func() -> void: start(true), ov)
	# the menu: choose a plane
	menu = PanelContainer.new(); menu.visible = false; root.add_child(menu); menu.set_anchors_and_offsets_preset(Control.PRESET_CENTER); menu.grow_horizontal = Control.GROW_DIRECTION_BOTH; menu.grow_vertical = Control.GROW_DIRECTION_BOTH
	var mv := VBoxContainer.new(); mv.add_theme_constant_override("separation", 8); menu.add_child(mv)
	var mt := Label.new(); mt.text = "Choose your plane"; mt.add_theme_font_size_override("font_size", 24); mt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; mv.add_child(mt)
	var gr := GridContainer.new(); gr.columns = 3; gr.add_theme_constant_override("h_separation", 6); gr.add_theme_constant_override("v_separation", 6); mv.add_child(gr)
	for id in ORDER:
		var b := _btn(planes[id].name, func() -> void: menu.visible = false; set_plane(id), gr); b.custom_minimum_size = Vector2(230, 46)
	var row := HBoxContainer.new(); row.alignment = BoxContainer.ALIGNMENT_CENTER; row.add_theme_constant_override("separation", 6); mv.add_child(row)
	_btn("Runway start", func() -> void: menu.visible = false; start(), row); _btn("Start in the air", func() -> void: menu.visible = false; start(true), row); _btn("Back to the flight", func() -> void: menu.visible = false, row)
	var cred := Label.new(); cred.text = "Aircraft models: the FlightGear project (GPL 2). Full list in CREDITS.md"; cred.add_theme_font_size_override("font_size", 12); cred.modulate = Color(1, 1, 1, 0.7); cred.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; mv.add_child(cred)

func _sync_buttons() -> void:
	(hud.park as Button).text = "Parking brake: " + ("ON" if parked else "off")
	(hud.gear as Button).text = "Wheels: " + ("down" if inp.gear else "up"); (hud.gear as Button).disabled = P.fixedGear
	(hud.spoil as Button).text = ["Spoilers", "Spoilers: out", "Spoilers: armed"][inp.spoilers]

func _hud(dt: float) -> void:
	var a := Phys.attitude(s)
	(hud.spd as Label).text = "%d kt" % roundi(s.ias * KT); (hud.alt as Label).text = "%d ft" % (roundi(s.p[1] * FT / 10.0) * 10); (hud.hdg as Label).text = "%03d°" % (roundi(a.x) % 360)
	(hud.vs as Label).text = "%d" % (roundi(s.v[1] * 196.85 / 50.0) * 50); (hud.pwr as Label).text = ("REV" if s.rev > 0.05 else "%d%%" % roundi(s.thr * 100)); (hud.g as Label).text = "%.1f" % (s.feel[1] / 9.81)
	(hud.flap as Label).text = "auto" if P.autoFlap else str(P.flaps[inp.flaps][0])
	fps_t -= dt
	if fps_t <= 0: fps_t = 0.5; (hud.fps as Label).text = str(roundi(Engine.get_frames_per_second()))
	var w := ""
	if s.crashed == "":
		if s.stall > 0.3: w = "STALL: push the nose down"
		elif s.wheels_down == 0 and s.gear < 0.5 and s.p[1] - World.height(s.p[0], s.p[2]) < 150 and s.v[1] < -1 and s.thr < 0.5: w = "WHEELS UP"
	(hud.warn as Label).text = w

# ---------------------------------------------------------------- sound
func _loop(name: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new(); var st: AudioStreamMP3 = load("res://snd/%s.mp3" % name); st.loop = true; p.stream = st; p.volume_db = -60; add_child(p); p.play(); snd[name] = p; return p
func _play(name: String, vol: float) -> void:
	var p := AudioStreamPlayer.new(); p.stream = load("res://snd/%s.mp3" % name); p.volume_db = linear_to_db(vol); add_child(p); p.play(); p.finished.connect(p.queue_free)
func _build_sound() -> void:
	for n in ["prop", "prop-idle", "jet-idle", "jet-roar", "burner", "wind", "roll"]: _loop(n)
func _vol(name: String, v: float, pitch := 1.0) -> void:
	var p: AudioStreamPlayer = snd[name]; p.volume_db = linear_to_db(clampf(v, 0.0001, 1.5)); p.pitch_scale = clampf(pitch, 0.3, 3.0)
func _sound(_dt: float) -> void:
	var prop: bool = P.kind == "prop"; var t := s.thr; var inside := 0.55 if view == "pilot" else 1.0; var live := 0.0 if (s.crashed != "" or menu.visible) else 1.0
	_vol("prop", (t * 0.8 if prop else 0.0) * inside * live, 0.75 + 0.5 * t); _vol("prop-idle", ((1 - t) * 0.5 if prop else 0.0) * inside * live, 0.9 + 0.3 * t)
	_vol("jet-idle", (0.0 if prop else 0.35 * (1 - 0.6 * t)) * inside * live, 0.8 + 0.5 * t); _vol("jet-roar", (0.0 if prop else 0.9 * t * t) * inside * live, 0.8 + 0.3 * t); _vol("burner", s.burner * 0.9 * inside * live)
	_vol("wind", clampf(s.ias / 140.0, 0, 1) * 0.55 * live, 0.7 + s.ias / 300.0); _vol("roll", (clampf(Vector2(s.v[0], s.v[2]).length() / 60.0, 0, 1) * 0.6 if s.wheels_down > 0 else 0.0) * live, 0.7 + Vector2(s.v[0], s.v[2]).length() / 120.0)

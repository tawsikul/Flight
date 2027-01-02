extends Node3D
const World = preload("res://src/world.gd")
const Phys = preload("res://src/phys.gd")
const PlaneModel = preload("res://src/plane.gd")
const IslandScene = preload("res://src/scene.gd")
const Forest = preload("res://src/forest.gd")
const Grass = preload("res://src/grass.gd")
const Clouds = preload("res://src/clouds.gd")
const Air = preload("res://src/air.gd")
const Hud = preload("res://ui/hud.gd")
const Net = preload("res://src/net.gd")
const Friends = preload("res://src/friends.gd")
const Stands = preload("res://src/stands.gd")
const Systems = preload("res://src/systems.gd")
const Nav = preload("res://src/nav.gd")
const Ways = preload("res://src/ways.gd")
const Guide = preload("res://src/guide.gd")
const Radio = preload("res://src/radio.gd")
const Atc = preload("res://src/atc.gd")
const Cameras = preload("res://src/cameras.gd")
const Crew = preload("res://src/crew.gd")
const Globe = preload("res://src/globe.gd")
const Atlas = preload("res://ui/atlas.gd")
const Spray = preload("res://src/spray.gd")
const Fx = preload("res://src/fx.gd")
const Parts := preload("res://src/parts.gd")
const WebMat := preload("res://src/webmat.gd")
const Airport := preload("res://src/airport.gd")
const Arms := preload("res://src/arms.gd")
const Flock := preload("res://src/flock.gd")
const Music := preload("res://src/music.gd")
const Sound := preload("res://src/sound.gd")
const Shock := preload("res://src/shock.gd")
const Calls := preload("res://src/calls.gd")
const Yard := preload("res://src/yard.gd")
const Inside := preload("res://src/inside.gd")
var film_mat: ShaderMaterial
var inside := Inside.new()
const Cdu := preload("res://src/cdu.gd")
const CduBox := preload("res://ui/cdubox.gd")
var cdu: Cdu
var cdubox: CduBox
const Talk := preload("res://src/talk.gd"); const Lines := preload("res://src/lines.gd")
var talk := Talk.new(); var lines := Lines.new()
const Nose := preload("res://src/nose.gd")
var nose := Nose.new()
const Meet := preload("res://src/meet.gd")
var meet := Meet.new()
const Ride := preload("res://src/ride.gd")
var ride := Ride.new()
const Port := preload("res://src/port.gd")
var port: Port
const Bump := preload("res://src/bump.gd")
var bump := Bump.new()
const Rooms := preload("res://src/rooms.gd")
const Pit := preload("res://src/pit.gd")
const Knobs := preload("res://src/knobs.gd"); var knobs := Knobs.new()
const Weather = preload("res://src/weather.gd")
## The game: one plane over the island. Flight model at 120 steps a second, the picture as fast as the device draws.

const DT := 1.0 / 120.0
const KT := 1.943844
const FT := 3.28084
var planes: Dictionary
var P: Dictionary
var s: Phys.State
var model: PlaneModel
var fx: Fx; var rig = null
var world: IslandScene
var forest: Forest
const Xray := preload("res://src/xray.gd"); var xray: Xray
var clouds: Clouds
var cam: Camera3D
var inp := {"pitch": 0.0, "roll": 0.0, "yaw": 0.0, "throttle": 0.0, "brake": 1.0, "flaps": 0, "gear": 1, "spoilers": 0, "trim": 0.0, "rev": 0.0, "chute": 0, "pedal": 0.0, "cobra": 0}
var owed := 0.0
var stick_r := Vector2.ZERO; var rud_touch := 0.0; var hand := Vector3.ZERO; var kb := Vector3.ZERO
var foot := 0.0; var parked := true
var cam_dir := Vector3(0, 0, -1); var look := Vector2.ZERO; var view := "chase"; var cam_fresh := true; var look_touch := -1
var H: Hud; var screen := "home"; var paused := false; var began = false; var hud_t := 0.0; var ped_at := Vector2.ZERO; var home_i := 0; var start_at := "runway"; var cam_t := 0.0; var muted := false
var ui: CanvasLayer
var fps_t := 0.0; var fps_worst := 0.0
var weather: Weather; var ap_h = null; var rolling := false; var nav := Nav.new(); var ways: Ways; var bound := {}; var guide := Guide.new(); var radio: Radio; var atc := Atc.new(); var trip_to := -1; var want_rw := ""; var up_t := 0.0; var went_up := false; var after := false; var flown0 := false; var flap_t := 0.0; var g_flap_was := 0; var oops := {}; var still_t := 0.0; var rolled := false; var down1 := 0.0; var off_line := 0.0; var flap_was := 0.0; var touch_was := 0.0; var facts := {}; var spray: Spray; var wet_say := 0.0; var cams := Cameras.new(); var sys := Systems.new(); var stand := {}; var pushed := false; var tug = null
var net: Net; var friends: Friends; var sim_t := 0.0; var pilot := ""; var net_log := 0.0
var trip_p = null      # the real airport the world map said to fly to (trip2 in game.js)
var from_p = null; var to_p = null; var lately: Array = []      # the trip on the home screen when it starts at a real airport (plan1 in game.js), and the airports you went to lately
var globe: Globe; var atlas: Atlas; var going := false; var isle_i := 0; var earth_at := ""
var crew := Crew.new(); var pad_l := Vector2.ZERO; var veil_on := false
var test_at := PackedFloat64Array(); var test_cab := PackedFloat64Array(); var test_cdu := ""; var test_float := -1e9; var cloud_shade: ImageTexture; var grass: Grass; var rooms: Rooms; var yard: Yard; var sound: Sound; var music: Music; var flock: Flock; var arms: Arms; var shock: Shock; var calls := Calls.new(); var yard_for = null; var yard_t := 0.0; var pit: Pit = null; var eng := {"n1": 20.0, "egt": 20.0}; var rev_now := 0.0; var test_eye := PackedFloat64Array(); var test_hold := false; var test_thr := -1.0; var out_at := -1; var shot_at := -1; var shot_n := 0; var auto := ""; var test_look := Vector2.ZERO; var test_zoom := 1.0; var ahead := 0.0; var auto_t := 0.0      # for tests: save a picture after so many frames
const ORDER := ["c172", "b77w", "a388", "a359", "b789", "a225", "conc", "f16", "f22", "f35", "mig29", "su35", "sr71", "b2"]

func _ready() -> void:
	nav.m = self; crew.setup(self); inside.setup(self); ride.setup(self); bump.m = self; nose.m = self
	guide.noticed = func(_n) -> void: _play("chime", 0.7, 1.0)
	guide.settled = func(_id) -> void: oops = {}; say("Good. All sorted")
	World.setup()
	planes = JSON.parse_string(FileAccess.get_file_as_string("res://data/planes.json"))
	for k in planes: Phys.prepare(planes[k])
	WebMat.start(); world = IslandScene.new(); add_child(world)
	forest = Forest.new(); add_child(forest); grass = Grass.new(); grass.forest = forest; forest.on_replant = grass.reset; add_child(grass)
	ways = Ways.new(); add_child(ways)
	globe = Globe.new(); add_child(globe); globe.setup(self)
	rooms = Rooms.new(); rooms.m = self; add_child(rooms); yard = Yard.new(); add_child(yard); yard.setup(self); port = Port.new(); port.m = self; add_child(port)
	radio = Radio.new(); add_child(radio); radio.show.connect(func(t: String, secs: float) -> void: say(t, secs)); atc.radio = radio; atc.m = self
	clouds = Clouds.new(); add_child(clouds); _light_clouds(); cloud_shade = clouds.shade_picture(); Air.put("g_cloud", cloud_shade)
	cam = Camera3D.new(); cam.fov = 62; cam.near = 0.6; cam.far = 120000; add_child(cam); cam.make_current()
	weather = Weather.new(); add_child(weather)
	_build_ui(); sound = Sound.new(); add_child(sound); shock = Shock.new(); add_child(shock); shock.setup(self, ui); calls.m = self
	flock = Flock.new(); add_child(flock); flock.setup(self); arms = Arms.new(); add_child(arms); arms.setup(self)
	music = Music.new(); add_child(music); music.setup.call_deferred(self)
	var cfg := ConfigFile.new(); cfg.load("user://flight.cfg")
	var id: String = cfg.get_value("game", "plane", "c172")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("plane="): id = a.substr(6)
		if a.begins_with("shot="): shot_at = int(a.substr(5))
		if a.begins_with("out="): out_at = int(a.substr(4))
		if a.begins_with("lk="):
			for kv in a.substr(3).split(","): IslandScene.TUNE[kv.get_slice(":", 0)] = float(kv.get_slice(":", 1))
		if a.begins_with("heatx="): Fx.Rig.HEATX = float(a.substr(6))
		if a == "hold": test_hold = true      # for a test picture: the plane stays where it starts
		if a.begins_with("thr="): test_thr = float(a.substr(4))      # for a test picture: this much power with the brakes on
		if a.begins_with("earth="): earth_at = a.substr(6)      # for tests: straight to a real airport, e.g. earth=VGHS,air
		if a.begins_with("view="): cams.pick("captain" if a.substr(5) == "pilot" else a.substr(5))
		if a.begins_with("auto="): auto = a.substr(5)
		if a.begins_with("look="): test_look = Vector2(float(a.substr(5).split(",")[0]), float(a.substr(5).split(",")[1])); test_zoom = float(a.substr(5).split(",")[2])
		if a.begins_with("eye="): test_eye = a.substr(4).split_floats(",")      # for a test picture: the camera at the terminal: along, out, height, then the same for what it looks at
		if a.begins_with("cdu="): test_cdu = a.substr(4)      # for a test picture: this page of the flight computer, "RTE,big" with the big copy
		if a.begins_with("tower="): test_at = a.substr(6).split_floats(",")
		if a.begins_with("cab="): test_cab = a.substr(4).split_floats(",")      # for a test picture: in the cabin at x, y, z, looking that way (degrees left, up), and a seat number
		if a.begins_with("ahead="): ahead = float(a.substr(6))
	spray = Spray.new(); add_child(spray); fx = Fx.new(); add_child(fx)
	# the last touches on the finished picture, under the buttons (film.gdshader)
	var film_layer := CanvasLayer.new(); film_layer.layer = -1; add_child(film_layer); var film := ColorRect.new(); film.set_anchors_preset(Control.PRESET_FULL_RECT); film.mouse_filter = Control.MOUSE_FILTER_IGNORE
	knobs.m = self; film_mat = ShaderMaterial.new(); film_mat.shader = load("res://shaders/corners.gdshader" if world.compat else "res://shaders/film.gdshader"); film.material = film_mat; film_layer.add_child(film)
	facts = JSON.parse_string(FileAccess.get_file_as_string("res://data/facts.json"))
	net = Net.new(); net.voice.connect(talk.on_sound); net.globe = globe; net.ground = World.height; friends = Friends.new(); friends.net = net; friends.planes = planes; add_child(friends)
	net.came.connect(func(_id: String, d: Dictionary) -> void: say((d.n if d.n != "" else "A friend") + " joined"); _apart(d))
	pilot = cfg.get_value("game", "name", ""); var sky: String = Net.tidy(cfg.get_value("game", "sky", ""))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("code="): sky = Net.tidy(a.substr(5))
		if a.begins_with("name="): pilot = Net.clean_name(a.substr(5))
		if a.begins_with("netlog="): net_log = float(a.substr(7))
	if sky.length() >= 4: net.join(sky)
	get_tree().create_timer(3.0).timeout.connect(func() -> void:
		var b := ConfigFile.new(); b.load("user://boot.cfg"); b.set_value("boot", "tries", 0); b.save("user://boot.cfg"))
	world.set_time(cfg.get_value("game", "time", "morning")); _light_clouds()
	if world.time_id == "live": _sun_now.call_deferred()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("time="): world.set_time(a.substr(5)); _light_clouds()
	wx_saved = str(cfg.get_value("game", "wx", "fair")); if wx_saved == "live": wx_saved = "fair"
	weather.choose(wx_saved); wxe = str(cfg.get_value("game", "wxe", "live"))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("wx="): weather.choose(a.substr(3)); wxe = ""
		if a.begins_with("tiles="): WX = a.substr(6) + "/wx"; OM = a.substr(6) + "/om"
	home_i = clampi(int(cfg.get_value("game", "from", 0)), 0, World.AIRPORTS.size() - 1); start_at = cfg.get_value("game", "start", "stand"); muted = cfg.get_value("game", "muted", false); trip_to = clampi(int(cfg.get_value("game", "to", -1)), -1, World.AIRPORTS.size() - 1); want_rw = str(cfg.get_value("game", "rw", "")); guide.on = cfg.get_value("game", "steps", "off") == "on"; sys.tank.real = cfg.get_value("game", "fuel", "real") == "real"; _set_gfx(cfg.get_value("game", "gfx", "high"), false); H.mini_on = cfg.get_value("game", "mini", true); AudioServer.set_bus_mute(0, muted)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("gfx="): _set_gfx(a.substr(4), false)
	if not planes.has(id) or not ORDER.has(id) or not Parts.have(id): id = ORDER.filter(Parts.have)[0]
	set_plane(id, "air=1" in OS.get_cmdline_user_args())
	for a in OS.get_cmdline_user_args():
		if a.begins_with("at="): var q := a.substr(3).split(","); s = Phys.spawn(P, float(q[0]), float(q[1]), float(q[2]), World); cam_fresh = true      # for tests: stand anywhere
		if a.begins_with("job="):      # for tests: job=form,right  job=fuel  job=range  job=lock (the first target)
			var jq := a.substr(4).split(",")
			if jq[0] == "range" or jq[0] == "lock": start("range")
			else: flock.last = [jq[0], jq[1] if jq.size() > 1 else "right"]; start("join"); flock.smoke = 2 if jq[0] == "form" else 0; flock.J.go = true
			if jq[0] == "lock": arms.lock(arms.R.T[0])
			_show("fly")
		if a.begins_with("fly="): var q2 := a.substr(4).split(","); s = Phys.spawn(P, float(q2[0]), float(q2[1]), float(q2[2]), World, float(q2[3]), float(q2[4]) if q2.size() > 4 else 60.0, 0.5); cam_fresh = true      # for tests: in the air anywhere (x, z, heading, height above the ground)
	var args := OS.get_cmdline_user_args(); _show("fly" if ("now" in args or shot_at >= 0 and not "home" in args or auto != "" or net_log > 0) else "home")
	if screen == "home": start("stand")
	for a in args:
		if a.begins_with("tap="):
			for tid in a.substr(4).split(","): _tap(tid)
	if ahead > 0:
		for i in int(ahead * 120): _auto(DT); Phys.step(s, inp, DT, World)
		cam_fresh = true; print("after ", ahead, " s: ", s.p, " ias ", s.ias * KT, " kt  ", s.crashed)

func set_plane(id: String, in_air = false) -> void: with_plane(id, func() -> void: _set_plane(id, in_air))
## do this once the plane is here. On the web page a plane is fetched the first time somebody flies it; the apps have them all
func with_plane(id: String, what: Callable) -> void:
	if Parts.have(id): what.call(); return
	var n: String = planes[id].short; H.trip_show("Getting the " + n); var mine := Parts.want + 1; Parts.want = mine; var box := [0]
	Parts.fetch(id, func(ok: bool) -> void: box[0] = 1 if ok else 2)
	while box[0] == 0: H.trip_bar.value = Parts.step(id) * H.trip_bar.max_value; await get_tree().process_frame
	if Parts.want != mine: return      # another plane was picked meanwhile
	H.trip_hide()
	if box[0] == 1: what.call()
	else: say("The %s could not be fetched. Check the internet" % n, 5)
func _set_plane(id: String, in_air = false) -> void:
	ride.on = false; cams.crowd = false; fit(id); _save("plane", id); start(in_air)
func fit(id: String) -> void:
	inside.reset()
	P = planes[id]
	if model: model.queue_free()
	model = PlaneModel.new(); add_child(model); model.setup(P)
	if fx: fx.rig(id); fx.clear(); rig = fx.make_rig(model, P)
	if pit != null: pit.queue_free(); pit = null
	cams.plane = id
	if not cams.fits(cams.id): cams.pick("captain")

## Where a flight begins (start() in game.js): "stand" = parked, engines off; false = on the runway; true = short final;
## "far" = further out, on the autopilot; "high" = at cruising height and speed
## the list of airports changed (over the real Earth it follows you)
func on_ports() -> void:
	nav.forget()
	if H: H.mini.shapes = []; H.big.cv.shapes = []      # the maps draw the new airports
	if H: H.txt("tMap", (str(World.AIRPORTS[0].get("code", "")) if World.AIRPORTS[0].get("code", "") != "" else "the world") if (globe.on and not World.AIRPORTS.is_empty()) else "the island")
## the middle of the flat map moved: everything that remembers a place moves with it
func on_move(move: Callable) -> void:
	var q: Vector2 = move.call(s.p[0], s.p[2]); var by2 := Vector2(q.x - s.p[0], q.y - s.p[2]); fx.move(Vector3(q.x - s.p[0], 0, q.y - s.p[2])); s.p[0] = q.x; s.p[2] = q.y; nav.forget(); net.tracks.clear(); cam_fresh = true; shock.move(by2); yard.move(by2); port.move(by2); flock.move(by2); arms.move(by2)
	if yard_for is Array: yard_for[0] += by2.x; yard_for[1] += by2.y
	if crew.on: var w: Vector2 = move.call(crew.x, crew.z); crew.x = w.x; crew.z = w.y
## go to a real airport (or back to the island with null) and start there
func visit(p, air) -> void:
	if going: return
	going = true; H.trip_show(("To " + Globe.town(p)) if p != null else "To the island"); await get_tree().process_frame; await get_tree().process_frame
	if p == null:
		globe.go_home(); home_i = isle_i; _save("place", "")
		if weather.id == "live": _set_weather(wx_saved)
		start(air)
	else:
		if not globe.on: isle_i = home_i
		var port = await globe.go(p, H.trip_step)
		if port == null:
			globe.go_home(); home_i = isle_i; _save("place", "")
			if weather.id == "live": _set_weather(wx_saved)
			start(false); going = false; H.trip_hide(); say("Could not load the map. Check the internet", 5); return
		home_i = 0; trip_to = -1; _save("place", p.icao); start(air)
		if wxe == "live":      # the real weather there, waited for a moment only
			if weather.id != "live": _set_weather("live")
			wx_at = null; _live_now(2); var w0 := Time.get_ticks_msec()
			while wx_busy and Time.get_ticks_msec() - w0 < 5000: await get_tree().process_frame
		_camera(0.0); await globe.settle(H.trip_step)
	if world.time_id == "live": _sun_now()
	going = false; H.trip_hide()

## the friend I sit with has left for another part of the world: go along
func follow_to(d, name: String) -> bool:
	if going: return false
	going = true; H.trip_show("Flying with " + name); await get_tree().process_frame; await get_tree().process_frame; var ok := true
	if d == null: globe.go_home()
	else:
		var at: Array = Globe.place_of(d.o, d.w0); var L: Array = Globe.near(at[0], at[1], 400000.0); var port = await globe.go(L[0][1], H.trip_step) if not L.is_empty() else null; ok = port != null
		if ok: _camera(0.0); await globe.settle(H.trip_step, 12000.0)
	going = false; H.trip_hide(); return ok
## go to where a friend is flying, on a stand of an airport near them
func visit_pal(d: Dictionary) -> void:
	want_rw = ""; trip_p = null
	if d.o[0] == 0 and d.o[1] == 0: visit(null, "stand"); return
	var at: Array = Globe.place_of(d.o, d.w0); var best = null
	for q in Globe.near(at[0], at[1], 400000.0):
		if q[1].len > 1200 and (best == null or (best.size == 0 and q[1].size > 0)): best = q[1]
	if best == null: var L: Array = Globe.near(at[0], at[1], 2e6); best = L[0][1] if not L.is_empty() else null
	if best != null: visit(best, "stand")
func start(where = false) -> void:
	if globe.on and where is String and where == "stand" and (World.AIRPORTS[home_i].get("real", {}).get("stands", []) as Array).is_empty(): where = false      # nowhere to park here
	var a: Dictionary = World.AIRPORTS[home_i]; var L := Nav.ends_of(a); var E: Dictionary = nav.best(L, 0, 0, false)
	for e in L:
		if e.name == want_rw: E = e      # the runway end you chose on the home screen
	stand = {}; pushed = false; tug = null; yard_for = null; yard_t = 0.0; yard.drive = null; rolling = false; ap_h = null; crew.reset(); flock.reset(where is String and where == "join"); arms.reset()
	if not (where is String and where == "meet"): meet.stop(true)
	nose.reset(); shock.clear(); calls.reset(); bump.rest(); head0 = null
	if where is String and where == "stand" and net != null:
		stand = Stands.pick(a, home_i, P, func(x: float, z: float) -> bool: return not _taken(x, z, P.span / 2 + 35))
		if stand.is_empty(): where = false
	began = where; var kind: String = P.kind; var up: bool = where is String or where; var gear_up := 0 if not P.fixedGear else 1
	sys.fresh(not stand.is_empty()); knobs.fresh(); nav.forget(); nav.go({}); sys.fuel_fresh(P); ways.hide_line(); bound = {}
	if trip_p != null and globe.on and (not stand.is_empty() or (where is bool and not where)): nav.go({"p": trip_p})
	elif trip_to >= 0 and not globe.on and (not stand.is_empty() or (where is bool and not where)): nav.go({"i": trip_to})      # the trip you planned: the autopilot knows where to
	atc.reset()
	rolled = false; went_up = false; after = false; flown0 = false; up_t = 0.0; flap_t = 0.0; still_t = 0.0; g_flap_was = 0; oops = {}; down1 = 0.0; off_line = 0.0; guide.reset()
	inp.rev = 0.0; inp.chute = 0; inp.pedal = 0.0; inp.spoilers = 0; inp.trim = 0.0; inp.gear = 1; inp.flaps = 0; inp.brake = 0.0; foot = 0.0
	if not stand.is_empty():
		s = Phys.spawn(P, stand.x, stand.z, stand.hdg, World); s.up = 0.0; s.fire = 0.0; inp.throttle = 0.0; up = false
		_taxi_to(E)
	elif where is String and (where == "range" or where == "meet"):      # on the way to the practice range
		var jr: Dictionary = meet.where() if where == "meet" else arms.where(); s = Phys.spawn(P, jr.x, jr.z, jr.hdg, World, jr.y - World.height(jr.x, jr.z), jr.V, jr.thr, 0.0); inp.throttle = s.thr; inp.gear = 0; s.gear = 0.0; parked = false
	elif where is String and where == "join":      # up in the air beside a leader, or behind a tanker
		var jj: Dictionary = flock.where({"x": a.x, "z": a.z, "hdg": E.hdg}); s = Phys.spawn(P, jj.x, jj.z, jj.hdg, World, jj.y - World.height(jj.x, jj.z), jj.V, jj.thr, 0.0); inp.throttle = s.thr; inp.gear = gear_up
		if not P.fixedGear: s.gear = 0.0
		flock.placed()
	elif where is String and where == "high":      # at cruising height and speed, the autopilot flying: [metres, Mach]
		var hm: Array = {"sr71": [24000.0, 3.18], "conc": [17000.0, 2.0], "c172": [2400.0, 0.17], "b2": [12000.0, 0.78], "a225": [10000.0, 0.72]}.get(P.id, [11300.0, 0.84] if kind == "airliner" else [11000.0, 0.88])
		var A := Phys.air(hm[0]); var V: float = hm[1] * A[2]; var x: float = E.x - E.dx * 6000; var z: float = E.z - E.dz * 6000; var hot := 0.97 if P.id == "sr71" else (0.88 if P.id == "conc" else 0.7)
		s = Phys.spawn(P, x, z, E.hdg, World, hm[0] - World.height(x, z), V, hot, 0.0); inp.throttle = s.thr; inp.gear = gear_up
		if not P.fixedGear: s.gear = 0.0
		sys.engage(true, s, E.hdg); sys.ap.tHdg = float(roundi(E.hdg) % 360); sys.ap.tAlt = roundf(hm[0] * FT / 100.0) * 100; sys.ap.tSpd = float(roundi(V * sqrt(A[1]) * KT))
	elif where is String and where == "far":      # off to one side of the line, level, wheels up, with the autopilot flying
		var q: Array = {"prop": [7200.0, 1500.0, 100.0, 0], "airliner": [23000.0, 5200.0, 215.0, 2], "fighter": [19000.0, 5000.0, 270.0, 0]}[kind]; var i: int = 0 if P.autoFlap else q[3]
		var x: float = E.x - E.dx * q[0] - E.dz * q[1]; var z: float = E.z - E.dz * q[0] + E.dx * q[1]; var D: float = {"prop": 4600.0, "airliner": 15000.0, "fighter": 13000.0}[kind]; var top := 0.0
		for k in 13: top = maxf(top, World.height(x + (E.x - x) * k / 14.0, z + (E.z - z) * k / 14.0))
		var alt := maxf(E.elev[E.e] + D * 0.0524 * 0.9, top + (200.0 if kind == "prop" else 320.0)); var hdg := fposmod(E.hdg - 32 + 360, 360.0)
		s = Phys.spawn(P, x, z, hdg, World, alt - World.height(x, z), q[2] / KT, {"prop": 0.5, "airliner": 0.3, "fighter": 0.12}[kind], 0.0 if P.autoFlap else float(P.flaps[i][1]))
		inp.throttle = s.thr; inp.flaps = i; inp.gear = gear_up; inp.trim = 0.0 if P.fbw else -0.1
		if not P.fixedGear: s.gear = 0.0
		nav.go({"i": home_i}, E.name); sys.engage(true, s, hdg); sys.ap.tHdg = float(roundi(hdg) % 360); sys.ap.tAlt = roundf(alt * FT / 100.0) * 100; sys.ap.tSpd = roundf(q[2] / 5.0) * 5
	elif up:
		var out := maxf(2600.0, P.vApp * 70); var x: float = E.x - E.dx * out; var z: float = E.z - E.dz * out
		s = Phys.spawn(P, x, z, E.hdg, World, maxf(140.0, out * 0.0524), P.vApp * 1.03, {"prop": 0.45, "airliner": 0.27, "fighter": 0.14}[kind], 1.0); nav.go({"i": home_i}, E.name)
		inp.throttle = s.thr; inp.flaps = P.flaps.size() - 1; inp.spoilers = 2 if kind == "airliner" else 0; inp.trim = 0.0 if P.fbw else -0.25
	else:
		var r0 := maxf(115.0, P.length + 45); var at := func(room: float) -> Vector2: return Vector2(E.x + E.dx * room, E.z + E.dz * room)
		var st: Vector2 = at.call(r0)
		if net != null:      # somebody already stands there: line up further along
			for k in range(1, 6):
				if not _taken(st.x, st.y, P.length / 2 + 45): break
				st = at.call(r0 + k * (P.length + 55))
		s = Phys.spawn(P, st.x, st.y, E.hdg, World); inp.throttle = 0.0; inp.flaps = int(P.takeoffFlap); s.flap = float(P.flaps[inp.flaps][1])
	parked = not up; cam_fresh = true; look = Vector2.ZERO; owed = 0.0
	if H: H.over.visible = false; H.ap_draw(sys.ap, nav)

func _curve(x: float) -> float: return x * (0.55 + 0.45 * x * x)      # small stick moves give fine control, the edge of the ring is full stick
func _ease(v: float, to: float, dt: float) -> float: return v + (to - v) * (1 - exp(-dt * 9))

func _controls(dt: float) -> void:
	var k := func(a: Key, b: Key) -> float: return (1.0 if Input.is_key_pressed(a) else 0.0) - (1.0 if Input.is_key_pressed(b) else 0.0)
	if crew.on or inside.on:      # on foot the sticks walk and look; the plane stands with its brake set
		var kw := 1.0 if Input.is_key_pressed(KEY_SHIFT) else 0.85; var p: Dictionary = crew.pad
		p.lx = clampf(pad_l.x + k.call(KEY_D, KEY_A) * kw, -1, 1); p.ly = clampf(pad_l.y + k.call(KEY_S, KEY_W) * kw, -1, 1); p.rx = clampf(_curve(stick_r.x) + k.call(KEY_RIGHT, KEY_LEFT), -1, 1); p.ry = clampf(_curve(stick_r.y) + k.call(KEY_DOWN, KEY_UP), -1, 1)
		kb = Vector3.ZERO; hand = Vector3.ZERO; inp.pitch = 0.0; inp.roll = 0.0; inp.yaw = 0.0; inp.brake = 0.0 if tug != null else (1.0 if parked or (crew.on and not crew.cab) else 0.0); return
	kb.x = _ease(kb.x, k.call(KEY_RIGHT, KEY_LEFT), dt); kb.y = _ease(kb.y, k.call(KEY_DOWN, KEY_UP), dt); kb.z = _ease(kb.z, k.call(KEY_D, KEY_A), dt)
	var th: float = k.call(KEY_W, KEY_S)
	if th != 0: inp.throttle = clampf(inp.throttle + th * dt * 0.6, 0, 1); if th > 0: inp.rev = 0.0
	var e := 1 - exp(-dt * 24); hand.y += (_curve(stick_r.y) - hand.y) * e; hand.x += (_curve(stick_r.x) - hand.x) * e; hand.z += (rud_touch - hand.z) * e      # a hand, not a switch
	if test_thr >= 0: inp.throttle = test_thr; inp.brake = 1.0
	inp.pitch = clampf(hand.y + kb.y, -1, 1); inp.roll = clampf(hand.x + kb.x, -1, 1); inp.yaw = clampf(hand.z + kb.z, -1, 1)
	if arms.fight.on and not OS.has_feature("mobile"): arms.fight.key_gun(Input.is_key_pressed(KEY_SPACE) and screen == "fly")
	inp.pedal += (maxf(foot, 1.0 if Input.is_key_pressed(KEY_SPACE) else 0.0) - inp.pedal) * (1 - exp(-dt * 9))
	if inp.pedal < 0.01: inp.pedal = 0.0
	inp.brake = 1.0 if parked else 0.0
	if inp.rev > 0 and (s.wheels_down == 0 or Vector2(s.v[0], s.v[2]).length() < Phys.REV_OFF + 1.5): inp.rev = 0.0

func _auto(dt: float) -> void:
	auto_t += dt; var t := auto_t; parked = false; inp.brake = 0.0
	if auto == "takeoff":
		inp.throttle = 1.0 if t > 1 else 0.0; inp.pitch = (0.5 if s.air_t < 1 else 0.12) if s.ias > P.vRotate else 0.0
		if s.air_t >= 1: inp.gear = 0; inp.roll = 0.25 * sin(t * 0.5)
	elif auto == "turn": inp.throttle = 0.7; inp.gear = 0; inp.roll = 0.5 * sin(t * 0.4); inp.pitch = 0.2
	elif auto == "land": inp.flaps = P.flaps.size() - 1; inp.throttle = 0.3; inp.pitch = 0.05

# ---------------------------------------------------------------- every picture
func _process(dt: float) -> void:
	fps_worst = maxf(fps_worst, dt); dt = minf(dt, 0.1)
	if (screen == "fly" or (screen == "sheet" and not paused)) and not going and not test_hold:      # the flight waits while the map of a new place loads
		_controls(dt)
		if gave_away(): ride.hand_over(dt)
		if tug != null: _towing(dt)
		if ride.on: ride.step(dt); meet.step(0.0, 0.0)
		else: _autopilot(dt); arms.step(dt, owed); meet.step(dt, owed); flock.step(dt, owed); sys.tick(dt, P, s, inp); knobs.step(dt)
		if sys.say != null: say(sys.say, 4); sys.say = null
		var fm = sys.fuel_step(dt, P, s) if not ride.on else null
		if fm != null: say(fm[0], fm[1])
		if auto != "": _auto(dt)
		owed += dt if not ride.on else 0.0
		while owed >= DT:
			Phys.step(s, inp, DT, World, weather.wind); owed -= DT
			if s.crashed != "" and not H.over.visible: _crashed()
	if screen == "fly" and not going and dt > 0 and not ride.on and not test_hold: bump.step(dt)
	if dt > 0: bump.leaks(dt)
	sim_t += dt * 1000.0; net.poll(); net.tick(sim_t, _net_state); friends.night = world.look()[7]; friends.fx = fx; friends.ride = ride; friends.nose = nose; friends.sun_dir = world.sun.global_transform.basis.z; friends.update(dt)
	atc.update(dt)
	for id in net.peers:      # what friends say on the radio
		var d: Dictionary = net.peers[id]
		if not d.far and d.get("tx") != null: atc.hear(d)
		if not d.far and d.get("ty") != null: ride.hear(d)
	if net_log > 0:
		net_log -= dt
		if net_log <= 0:
			for id in net.peers: print("friend ", id, " ", net.peers[id].plane, " '", net.peers[id].n, "' at ", friends.others[id].model.position.snapped(Vector3.ONE * 0.1), " delay ", snappedf(net.tracks[id].delay(Net.now()), 1))
			print("net: up ", net.up, " friends ", net.friends.size(), " planes ", net.peers.size(), " me at ", Vector3(s.p[0], s.p[1], s.p[2]).snapped(Vector3.ONE * 0.1)); get_tree().quit()
	weather.sun_up = maxf(0.0, world.sun.global_transform.basis.z.y); weather.night = 1.0 if world.is_night() else 0.0; weather.fov = cam.fov; weather.glassy = view == "pilot" and not crew.on; weather.seat = Basis(Quaternion(s.q[0], s.q[1], s.q[2], s.q[3]).inverse()) * cam.global_basis; weather.inside = view == "pilot" or crew.cab or (crew.on and rooms.inside(crew.x, crew.z)); weather.near = 1.6 if view == "pilot" and not crew.on else (9.0 if crew.cab or weather.inside or port.where() > 0 else 0.3); weather.drop_n = 9000 if gfx == "high" else (5000 if gfx == "medium" else 2400); weather.update(dt, cam.global_position, s.p)
	world.set_weather(weather.W.get("cover", 0.0), weather.W.get("light", 1.0), weather.murk, weather.wet_now, weather.snow_now, weather.flash, weather.W.get("low", 2400.0)); clouds.puffs = weather.W.get("puffs", 1.0); Air.put("g_cloud_p", Vector4(Clouds.WR / 2, Clouds.WR / 2, 1.0 / Clouds.WR, 0.0 if weather.W.get("cover", 0.0) > 0.9 else (0.36 if weather.id == "cloudy" else 0.72)))
	# a wing tip ripping through the water: spray there, the rush of it, and a word about it
	if "wetshow" in OS.get_cmdline_user_args(): s.wet = 1; s.wet_v = 70.0; s.wet_at = PackedFloat64Array([s.p[0] - 9, s.p[1] - 1.0, s.p[2] - 6]); s.v[2] = -0.001      # for a test picture
	spray.feed(s.wet > 0 and s.crashed == "", Vector3(s.wet_at[0], s.wet_at[1], s.wet_at[2]), s.wet_v, Vector3(s.v[0], 0, s.v[2]).normalized()); wet_say -= dt
	if s.wet > 0 and wet_say <= 0 and screen == "fly": wet_say = 5.0; say("%s wing is cutting through the water" % ("Left" if s.wet == 1 else "Right"), 3)
	wx_tick += dt; sun_tick += dt
	if wx_tick > 15: wx_tick = 0.0; _live_now()
	if sun_tick > 20:
		sun_tick = 0.0
		if world.time_id == "live" and Time.get_ticks_msec() / 1000.0 - sun_t > 240: _sun_now()
	globe.step(dt if screen != "sheet" or not paused else 0.0); _place(dt); var fdt := 0.0 if (going or (screen == "sheet" and paused)) else dt
	if fdt > 0 and model: fx.update(fdt, s, P, model.global_transform, sys.E, sys.run, cam, weather.wet_now, view != "pilot")
	if rig == null and model and fx: rig = fx.make_rig(model, P)
	if shot_at >= 0 and "mist" in OS.get_cmdline_user_args(): fx.R.vap = 0.8; fx.R.con = 0.8      # for a test picture of the mist on the wing and the shock cloud
	if rig != null: rig.pose({"noz": 1.0, "thr": s.thr, "burner": s.burner, "vapour": fx.R.vap, "cone": fx.R.con, "rev": s.rev, "run": sys.run, "seen": view != "pilot"}, fdt, world.dark_k, fx.lit, world.sun.global_transform.basis.z)
	_camera(dt)
	if test_eye.size() == 6: _eye()
	elif screen == "fly" and shock != null: flock.eye(cam); shock.eye(dt, cam)
	flock.draw(fdt); arms.draw(fdt, cam)
	if xray != null: xray.draw(fdt, cam)
	if not world.compat: Fx.Rig.bend(film_mat, cam, get_viewport().get_visible_rect().size, Time.get_ticks_msec() / 1000.0); _swing(dt)
	fx.set_light(world.sun.light_color * world.sun.light_energy, world.env.ambient_light_color * world.env.ambient_light_energy); fx.draw(fdt, cam); globe.draw(); world.mirror(cam, gfx != "low" and not world.compat); WebMat.sync(); Air.put("g_cam", Vector4(World.height(cam.global_position.x, cam.global_position.z), 0, 0, 0))
	if globe.on:
		globe.E.set_weather(weather.wet_now, weather.snow_now); globe.set_dark(world.dark_k)
		if s.wheels_down > 0:      # how rough the ground under the wheels is (deckNow in game.js)
			var dk = globe.deck(s.p[0], s.p[2]); World.deck_k += ((dk.k if dk != null else 1.0) - World.deck_k) * minf(1.0, dt * 3)
	forest.update(cam.global_position); rooms.update(cam.global_position, dt); _yard_tick(dt); port.update(dt if screen == "fly" and not going else 0.0)
	var eng_w: float = sys.run * (0.22 + 0.78 * s.thr) * (1.0 if P.kind == "prop" else 0.9) if s.crashed == "" and s.on.count(0) < s.on.size() else 0.0; var tail: Vector3 = model.global_transform.basis.z * (3.0 if P.kind == "prop" else 14.0)
	grass.update(cam, weather.snow_now, Vector4(model.position.x + tail.x, model.position.z + tail.z, 5.5 if P.kind == "prop" else 13.0, eng_w))
	H.t.src.visible = globe.on and screen != "sheet"; clouds.update(cam.global_position); _hud(dt); _tags(); _sound(dt)
	if shot_at >= 0:
		if shot_n == 2 and "atlas" in OS.get_cmdline_user_args(): atlas.show_map(); atlas.choose(Globe.code("VGHS"), true)      # for a test picture of the world map
		if earth_at != "" and globe.E.jobs and shot_n % 120 == 119: print("JOBS ", globe.E.took)
		if earth_at != "":
			if shot_n == 0 and not going: var eq := earth_at.split(","); visit(Globe.code(eq[0]), (true if eq[1] == "air" else eq[1]) if eq.size() > 1 else false)
			if going and shot_n > 0: return
		shot_n += 1
		if shot_n == shot_at - 40 and "out" in OS.get_cmdline_user_args(): _tap("bOut")      # for a test picture of the pilot standing beside the plane
		if shot_n == shot_at - (110 if "late" in OS.get_cmdline_user_args() else 12) and "boom" in OS.get_cmdline_user_args(): s.crashed = "A test crash"      # for a test picture of fire and smoke
		if shot_n == out_at: s.v = PackedFloat64Array([0, 0, 0]); print("out: ", crew.out(), " ", crew.why())      # for a test picture: on foot
		if "bare" in OS.get_cmdline_user_args(): H.visible = false      # for a test picture without buttons
		if shot_n == 4:
			for ta in OS.get_cmdline_user_args():
				if ta.begins_with("press=") and pit != null:      # for a test picture: press the first switch with that job
					for jn in ta.substr(6).split(","):
						for w in pit.sw: if w.has("job") and (w.job[0] == jn or w.role == jn): _switch(w, 0); break
		if "noseopen" in OS.get_cmdline_user_args(): nose.bow_up = true; nose.bow = 1.0      # for a picture: the An-225 with its nose open
		if "towerwork" in OS.get_cmdline_user_args() and shot_n == 30: port.set_work(true)      # for a picture: working in the tower
		if test_cdu != "" and shot_n == 45 and screen == "fly": var q9 := test_cdu.split(","); nav.go({"i": 1}); cdu.go(q9[0]); cdu.pad = "KLAX"; test_cdu = ""; cdubox.toggle(q9.size() > 1); print("cdu ", cdubox.position, cdubox.size, H.size, airliner())
		if test_at.size() == 5 and shot_n >= 30 and shot_n < shot_at:      # for a test picture: on foot, measured from the tower: right, in, up, then degrees left and up
			if shot_n == 30: port.tick(); crew.out()
			if port.T != null: var tq: Vector2 = port.back(port.T, test_at[0], test_at[1]); crew.x = tq.x; crew.z = tq.y; crew.y = port.T.y + test_at[2]; test_float = crew.y; crew.cam_yaw = -port.T.h + deg_to_rad(test_at[3]); look = Vector2(0, deg_to_rad(-test_at[4]))
		if test_cab.size() >= 5 and shot_n >= 40 and shot_n < shot_at:
			if shot_n == 40: need_pit(); inside.fetch(); crew.enter_cab(Vector3(test_cab[0], test_cab[1], test_cab[2]), deg_to_rad(test_cab[3]), Vector2.ZERO, "captain"); if test_cab.size() > 5 and test_cab[5] >= 0: inside.sit(inside.C.seats[int(test_cab[5])])
			look = Vector2(0, deg_to_rad(-test_cab[4])) if test_cab.size() < 6 or test_cab[5] < 0 else Vector2(deg_to_rad(-test_cab[3]), deg_to_rad(-test_cab[4]))
			if test_cab.size() == 7:
				for o in inside.C.things: if o.cockpit or test_cab[6] > 1: o.to = 1.0
			if test_cab.size() == 7 and test_cab[6] > 2:      # seen from the steps outside, or standing in the cockpit and looking back
				if test_cab[6] == 3.0: inside.C.want = 1.0; inside.C.open = 1.0; var w: Vector3 = model.global_transform * Vector3(test_cab[0], test_cab[1], test_cab[2]); crew.cab = false; model.from_cabin(false); crew.x = w.x; crew.y = w.y; crew.z = w.z; test_float = w.y
				elif crew.cab: crew.c = Vector3(inside.C.spot_x(), test_cab[1], inside.C.pit.wall - 0.1); inside.to_pit(); inside.x = test_cab[0] - model.eye.x; inside.z = test_cab[2] - model.eye.z; look = Vector2(deg_to_rad(-test_cab[3]), deg_to_rad(-test_cab[4]))
		if shot_n == shot_at:
			get_viewport().get_texture().get_image().save_png("/tmp/g_shot.png"); print("G: eye ", Airport.isle_at.affine_inverse() * cam.global_position, " to ", Airport.isle_at.affine_inverse() * (cam.global_position - cam.global_transform.basis.z * 100), " fov ", cam.fov); print("saved picture; fps ", Engine.get_frames_per_second(), " ", RenderingServer.get_video_adapter_name()); get_tree().quit()

## is this spot a stand for planes
func at_stand(x: float, z: float) -> bool:
	var a: Dictionary = World.AIRPORTS[home_i]
	if a.get("real") != null: return (a.real.get("stands", []) as Array).any(func(q) -> bool: return Vector2(a.real.ox + q.x * a.real.sc - x, a.real.oz + q.z * a.real.sc - z).length() < 22)
	for q in Stands.isle(home_i): var al: float = q.al; var ac: float = q.get("ac", float(q.get("nose", 0)) - 32); if Vector2(a.x + a.dx * al - a.dz * ac - x, a.z + a.dz * al + a.dx * ac - z).length() < 22: return true
	return false
func _taken(x: float, z: float, room: float) -> bool:
	for d in net.peers.values():
		if not d.far and d.rd == 0 and Vector2(d.f[0] - x, d.f[2] - z).length() < room: return true
	return false

## a friend appeared on the very spot where this plane stands: the one with the higher lucky number moves
func _apart(d: Dictionary) -> void:
	if screen == "home" or d.far or d.rd != 0 or s.wheels_down == 0 or s.air_t > 0.5 or Vector2(s.v[0], s.v[2]).length() > 3: return
	if Vector2(d.f[0] - s.p[0], d.f[2] - s.p[2]).length() < P.length / 2 + 25 and net.luck > d.r: start(began)

func _net_state() -> Dictionary:
	return {"s": s, "gd": (s.p[1] - World.height(s.p[0], s.p[2])) if s.wheels_down > 0 else null, "plane": P.id, "name": pilot, "mn": screen == "home", "tx": atc.sent(), "walk": crew.report(), "vh": yard.report(), "extra": ({"tw": 1} if port.work else {}).merged(flock.report()).merged(arms.report()).merged(meet.report()).merged(talk.report()).merged(ride.report()).merged(bump.report()), "at": globe.at}

func _place(dt: float) -> void:
	var k := owed      # the flight model is a little behind the picture: carry it forward so the picture is smooth
	model.position = Vector3(s.p[0] + s.v[0] * k, s.p[1] + s.v[1] * k, s.p[2] + s.v[2] * k)
	model.quaternion = Quaternion(s.q[0], s.q[1], s.q[2], s.q[3])
	model.visible = true; model.from_inside(view == "pilot" and pit != null and pit.ok)
	if view == "pilot" and not (pit != null and pit.ok): model.visible = false
	var cold: bool = sys.want_run(P) < 0.4 and sys.run < 0.05      # parked with the engines off: only the steady lamps
	model.lights(sim_t / 1000.0, world.look()[7], {"nav": float(sys.L.nav), "beacon": 0.0 if cold else float(sys.L.beacon), "strobe": 0.0 if cold else float(sys.L.strobe)})
	model.pose({"rev": s.rev, "thr": s.thr, "gear": s.gear, "burner": s.burner, "ail": s.ail, "el": s.el, "rud": s.rud, "flap": s.flap, "spoil": s.spoil, "alpha": 0.0 if s.wheels_down else s.alpha, "steer": s.nose if s.wheels_down else 0.0,
		"speed": Vector2(s.v[0], s.v[2]).length(), "touch": s.on, "down": s.wheels_down > 0, "comp": s.comp, "sq": s.sq, "run": sys.run, "bay": arms.open}.merged(nose.step(dt)), dt)

var swing := {"winL": 0.0, "winR": 0.0, "doorL": 0.0, "doorR": 0.0}; var agree_t := 0.0
# a finger in the cockpit: on a lever (grab) or a switch (knob)
var grab := ""; var knob = null; var grab_i := -1; var grab_at := Vector2.ZERO; var grab_n := 0; var grab_far := false
func _pit_down(e: InputEventScreenTouch) -> void:
	var vp := get_viewport().get_visible_rect().size; grab_i = e.index; grab_at = e.position; grab_n = 0; grab_far = false; grab = pit.lever_at(e.position, vp, cam.fov); knob = null if grab != "" else pit.switch_at(e.position, vp, cam.fov)
	if grab != "" and not grab in ["brake", "gear"]: _lever(grab, pit.along(grab, e.position, vp, cam.fov))
func _pit_drag(e: InputEventScreenDrag) -> bool:      # true: the finger moves something, so the head stays still
	var d: Vector2 = e.position - grab_at
	if d.length() > 10: grab_far = true
	if grab != "":
		if not grab in ["brake", "gear"] or grab_far: _lever(grab, pit.along(grab, e.position, get_viewport().get_visible_rect().size, cam.fov))
		return true
	if knob != null and knob.k == "a":
		var n := int((d.x - d.y) / 9.0)
		if n != grab_n: _switch(knob, n - grab_n); grab_n = n
		return true
	return false
func _pit_up() -> void:
	if grab in ["brake", "gear"] and not grab_far: _lever(grab, 0.0 if (inp.brake if grab == "brake" else inp.gear) > 0.5 else 1.0)
	if knob != null and not grab_far: _switch(knob, 0)
	grab = ""; knob = null; grab_i = -1
func _lever(k: String, v: float) -> void:
	match k:
		"thr": inp.throttle = v; if v > 0: inp.rev = 0.0
		"spoil": if P.spoilers: inp.spoilers = roundi(v * 2)
		"flaps": if not P.get("autoFlap", false): inp.flaps = roundi(v * (P.flaps.size() - 1))
		"trim": if not P.fbw: inp.trim = v * 2 - 1
		"brake": if (inp.brake > 0.5) != (v > 0.5): _tap("bPark")
		"gear": if (inp.gear > 0.5) != (v > 0.5): _tap("bGear")
func _switch(w: Dictionary, turn: int) -> void:
	if w.get("cdu", "") != "": pit.press.append([w, 0.22]); w.to = 1.0; _play("click", 0.45, 1.25); cdu.key(w.cdu); return      # a key of the flight computer
	var r: Array = pit.flip(w, turn); _play("click", 0.5, 1.5 if turn != 0 else 1.1); var t = null; var k: String = w.role
	if k in ["apNav", "apVnav", "apLoc", "apApp"]: var pm: String = nav.press({"apNav": "nav", "apVnav": "vnav", "apLoc": "loc", "apApp": "app"}[k]); say(pm if pm != "" else Pit.says(w)); pit.agree(sys, inp); return
	if k == "park": _tap("bPark"); return
	if k in ["apHdgOff", "apAltOff"]: sys.ap["hdg" if k == "apHdgOff" else "alt"] = false; t = ("Heading" if k == "apHdgOff" else "Altitude") + " hold off"
	elif k in ["ap", "apOff", "apHdg", "apAlt", "apSpd", "apVs", "tHdg", "tAlt", "tSpd", "tVs"]: t = sys.write(k, r[1], false, s, Phys.attitude(s).x, P)
	elif k != "": t = sys.moved(k, r[0], w, P, inp)
	elif w.has("job"):
		var jb: String = w.job[0]
		if jb in ["apNav", "apVnav", "apLoc", "apApp"]: var pm2: String = nav.press({"apNav": "nav", "apVnav": "vnav", "apLoc": "loc", "apApp": "app"}[jb]); t = pm2
		elif jb in ["ap", "apOff", "apHdg", "apAlt", "apSpd", "apVs"]: t = sys.write(jb, r[1], false, s, Phys.attitude(s).x, P)
		elif jb == "spdon": t = sys.write("apSpd", r[1], false, s, Phys.attitude(s).x, P)
		else: t = knobs.press(w, r[0], r[1])
	say(t if t != null and str(t) != "" else Pit.says(w)); pit.agree(sys, inp)
func airliner() -> bool: return P.kind == "airliner" and not P.get("mil", false)
func need_pit() -> void:
	if pit == null and Pit.has(P.id): pit = Pit.new(); pit.comp = cdu if airliner() else null; add_child(pit); pit.setup(P.id); pit._fingers(sys); knobs.adopt(pit.sw); pit.agree(sys, inp)
func sticks_reset() -> void: stick_r = Vector2.ZERO; pad_l = Vector2.ZERO; rud_touch = 0.0; hand = Vector3.ZERO
func taken_seat(i: int) -> bool: return ride.sitter(i) != null
func gave_away() -> bool: return ride.gave != 0 and not ride.on
## the cockpit round you (inCockpit in game.js): built the first time you look, fed with what the plane does now
func _pit(dt: float) -> void:
	var on := view == "pilot"
	if on and pit == null and Pit.has(P.id): need_pit(); model.from_inside(true)
	var prop: bool = P.kind == "prop"; var run: float = sys.run; var k := 1 - exp(-dt * 1.2); var n1: float = 0.0 if prop else (20 + 78 * maxf(s.thr, s.rev * 0.72)) * run
	eng.n1 += (((700 + 1950 * s.thr) / 27 * run if prop else n1) - eng.n1) * minf(1.0, k * (2 if run < 1 else 1)); var hot := minf(1.0, run * 1.4); eng.egt += (((560 + 180 * s.thr) if prop else (390 + 380 * s.thr + 120 * s.burner)) * hot + 25 * (1 - hot) - eng.egt) * k * 0.6; rev_now += (inp.rev - rev_now) * (1 - exp(-dt * 7))
	if pit == null: return
	pit.visible = on
	if not on: return
	var a := Phys.attitude(s); var gr := Vector2(s.v[0], s.v[2]).length(); var go := gr > 12; var vl := (Quaternion(s.q[0], s.q[1], s.q[2], s.q[3]).inverse() * Vector3(s.v[0], s.v[1], s.v[2])); var vs: float = s.v[1] * FT * 60; var rate: float = 9.81 * tan(deg_to_rad(clampf(a.z, -75, 75))) / maxf(gr, 30) * 57.3 if go else 0.0
	var v := {"rev": rev_now, "ias": s.ias * KT, "mach": s.mach, "alt": s.p[1] * FT, "vs": vs, "vsf": vs / 60, "roll": a.z, "pitch": a.y, "hdg": a.x, "turn": clampf(rate / 3, -2, 2), "slip": clampf(-vl.x / gr * 8, -1, 1) if go else 0.0, "elev": -inp.pitch, "ail": inp.roll, "rud": inp.yaw, "rpm": (700 + 1950 * s.thr) * run, "n1": eng.n1, "n2": 60 * run + 0.4 * eng.n1,
		"thr": inp.throttle, "spoil": inp.spoilers / 2.0, "flaps": s.flap if P.get("autoFlap", false) else inp.flaps / maxf(1.0, P.flaps.size() - 1), "brake": inp.brake, "trim": inp.trim, "gear": inp.gear}
	for k2 in swing: swing[k2] += (sys.open[k2] - swing[k2]) * (1 - exp(-dt * 4))
	v.merge(swing)
	if pit.file == "a388" and v.rev > 0: v.thr = -0.24 * v.rev
	if P.get("dials", false): v.merge(_dials(a, run))
	Air.put("g_pit_z", 1.0); pit.look(cams.head); pit.sync(v, dt); var se := int(Cameras.CAMS[cams.cur].get("seat", 0))
	if not (inside.on and inside.stand): pit.sit("fighter" if P.get("mil", false) else P.kind, se, cams.head.origin, not sys.ap.on, Vector2(look.x, -look.y - 0.1), inp.get("pedal", 0.0), dt)
	pit.light(world.lit.get("ex", 1.0), {"dome": sys.dome, "flood": sys.flood, "panel": sys.panel}, sys.power() and not knobs.cut("screens"), dt); pit.hudb = knobs.hudb; weather.wipe = [1.0, 0.45, 0.28, 0.16][knobs.wipe]; agree_t -= dt
	if agree_t < 0: agree_t = 0.4; pit.agree(sys, inp)
	var q = nav.end() if not nav.dest.is_empty() else null; var hm: Dictionary = q if q != null else World.AIRPORTS[clampi(home_i, 0, World.AIRPORTS.size() - 1)]; var hx: float = hm.x - s.p[0]; var hz: float = hm.z - s.p[2]; var dv = nav.dev() if q != null and s.wheels_down == 0 else null; var ils = null
	if dv != null and dv.t > -q.len * 0.5 and dv.t < 46000 and absf(dv.loc) < 32: ils = {"loc": dv.loc, "gs": dv.gs, "gs_on": dv.t > 0, "name": "ILS %s  %.1f km" % [str(q.get("name", "")), dv.dist / 1000]}
	var agl: float = s.p[1] - World.height(s.p[0], s.p[2]); var gt := "DOWN" if P.get("fixedGear", false) or s.gear > 0.98 else ("UP" if s.gear < 0.02 else "MOVING"); var fuel: float = sys.tank.kg
	var show_d := {"speed": s.ias * KT, "mach": s.mach, "alt": s.p[1] * FT, "agl": agl * FT, "ground": s.wheels_down > 0, "vs": vs, "heading": a.x, "pitch": a.y, "bank": a.z, "g": 1.0 if s.wheels_down > 0 else s.g, "gs": gr * KT, "stall": s.stall > 0.35, "x": s.p[0], "z": s.p[2], "range": [8.0, 15.0, 30.0, 60.0][sys.reach] if sys.reach else (15.0 if gr > 90 else 8.0), "ap": sys.ap_text() if sys.ap.on else "", "ils": ils, "route": nav.drawn() if q != null else [], "to": nav.short_name() if q != null else "", "home": "%.1f km" % (Vector2(hx, hz).length() / 1000), "home_hdg": atan2(hx, -hz) * 57.3,
		"vapp": roundi(P.vApp * KT / 5) * 5, "vr": roundi(P.vRotate * KT / 5) * 5, "slip": atan2(vl.x, -vl.z) if go else 0.0, "path": atan2(vl.y, -vl.z) if go else 0.0, "engines": int(P.get("engines", 1)), "prop": prop, "n1": eng.n1, "rpm": eng.n1 * 27, "egt": eng.egt, "burner": s.burner, "power": s.thr, "gear": 1.0 if P.get("fixedGear", false) else s.gear, "teb": P.get("teb", [16, 16]), "flow": _flow(dt), "fuel": fuel, "low": fuel < 0.2 * float(P.get("fuel", fuel)), "pic": Pit.Screens.island() if not globe.on else null,
		"lines": [["GEAR", gt, gt == "MOVING"], ["FLAPS", "%d%%" % roundi(s.flap * 100) if s.flap > 0.01 else "UP"], ["SPEED BRAKE", "OUT" if s.spoil > 0.05 else "OFF", s.spoil > 0.05], ["BRAKES", "PARK" if inp.brake > 0.5 else "OFF", inp.brake > 0.5], ["TRIM", "%+d%%" % roundi(inp.trim * 100)], ["G", "%.1f" % (1.0 if s.wheels_down > 0 else s.g), absf(s.g) > 7]]}
	show_d.merge(knobs.seen(show_d), true); pit.page(show_d, Time.get_ticks_msec() / 1000.0)
var fuel_was := -1.0; var flow_now := 0.0
func _flow(dt: float) -> float:      # kilos an hour, read off the tank itself
	var kg: float = sys.tank.kg
	if fuel_was >= 0 and dt > 0 and kg <= fuel_was: flow_now += ((fuel_was - kg) / dt * 3600 - flow_now) * (1 - exp(-dt * 0.8))
	fuel_was = kg; return flow_now
## what the round dials of the older planes show (dialsNow in game.js)
func _dials(a: Vector3, run: float) -> Dictionary:
	var o := {}; var M: float = s.mach; var A := 15 - minf(s.p[1], 11000) * 0.0065; var sp := clampf((M - 1.6) / 1.6, 0, 1) * 26; var flow: float = flow_now * 2.2046 / 1000 / maxf(1, P.get("engines", 1))
	o.aoa = 0.0 if s.wheels_down > 1 else clampf(s.alpha * 57.3, -6, 24); o.brg = 0.0; o.cg = 53 + 6 * clampf((M - 0.9) / 1.1, 0, 1) if P.id == "conc" else 18 + 7 * clampf((M - 0.9) / 2, 0, 1); o.vis = 0.0; o.nosel = 0.0; o.cit = A + (A + 273) * 0.19 * M * M; o.skin = o.cit; o.fuel = sys.tank.kg * 2.2046 / 1000
	for q in [[0, "L"], [1, "R"]]:
		var e: Dictionary = sys.E[q[0]] if q[0] < sys.E.size() else sys.E[0]; var w: float = e.r * (0.996 if q[0] == 1 else 1.0); o["n1" + q[1]] = eng.n1 * w; o["egt" + q[1]] = eng.egt * (0.3 + 0.7 * w); o["noz" + q[1]] = clampf(45 + 50 * s.burner if s.burner > 0.02 else 88 - 80 * s.thr, 4, 96); o["ff" + q[1]] = flow; o["fk" + q[1]] = flow / 2.2046
	o.spike = sp; o.spike2 = sp * 0.985; o.byp = clampf(60 - 42 * (M - 1.4), 4, 60) if M > 1.4 else 100.0; o.byp2 = o.byp * 0.97; return o
func _eye() -> void:
	if not globe.on: var T := Airport.isle_at; cam.global_position = T * Vector3(test_eye[0], test_eye[2], test_eye[1]); cam.look_at(T * Vector3(test_eye[3], test_eye[5], test_eye[4])); cam.fov = 62; return
	for b in globe.built.values():
		if b.get("term") == null or globe.here == null or b.p.i != globe.here.i: continue
		var P2: Array = []
		for i in [0, 3]: var v := Globe.Terminal.at(b.term, test_eye[i], -test_eye[i + 1]); P2.append(Vector3(b.ox + v.x * b.sc, b.term.y + test_eye[i + 2], b.oz + v.y * b.sc))
		cam.global_position = P2[0]; cam.look_at(P2[1]); cam.fov = 62
## the camera lock: which friend the camera stays on
var watch := ""; var film_q := Quaternion.IDENTITY; var film_cam := ""
func _can_watch() -> Array:
	return friends.others.keys().filter(func(id) -> bool: return friends.others[id].model.visible and net.peers.has(id))
func _watched() -> Dictionary:
	if watch == "" or not _can_watch().has(watch): return {}
	var o: Dictionary = friends.others[watch]; var d: Dictionary = net.peers[watch]; var q: Quaternion = o.model.quaternion; return {"p": o.model.position, "P": o.P, "name": d.n if d.n != "" else "your friend", "s": {"q": [q.x, q.y, q.z, q.w], "v": [d.f[3], d.f[4], d.f[5]], "gear": d.gear}}
## one tap: the next friend; after the last one, off
func watch_next() -> void:
	var L := _can_watch(); var i := L.find(watch) + 1
	if L.is_empty(): say("No friend is in the sky with you yet"); return
	if i >= L.size(): watch_off(); return
	watch = L[i]; look = Vector2.ZERO; cams.zoom = 1.0; cams.fresh = true; cams.watching = true; var w := _watched(); _play("click", 0.6, 1.5)
	if not crew.on and not Cameras.CAMS[cams.cur].has("watch"): watch_from = cams.id; cams.pick("w_both")
	say("Camera locked on " + str(w.name))
var watch_from := "chase"
func watch_off() -> void:
	watch = ""; cams.watching = false; look = Vector2.ZERO; cams.zoom = 1.0
	if not crew.on and Cameras.CAMS[cams.cur].has("watch"): cams.pick(watch_from if cams.fits(watch_from) else "chase")
	say("Camera back to you")
## streaks behind a plane that the camera follows from one place (film.gdshader)
func _swing(dt: float) -> void:
	var c: Dictionary = Cameras.CAMS[cams.cur]; var W := _watched(); var on: bool = dt > 0 and (c.has("world") or c.get("watch", "") is String and c.get("watch", "") == "zoom" or (view == "walk" and not W.is_empty())); var q := cam.global_transform.basis.orthonormalized().get_rotation_quaternion(); var key: String = cams.cur + watch
	if not on or key != film_cam or q.angle_to(film_q) > 0.5: film_mat.set_shader_parameter("blur", 0.0)
	else:
		var at: Vector3 = W.p if not W.is_empty() and (c.has("watch") or view == "walk") else model.position; var PP: Dictionary = W.P if not W.is_empty() and (c.has("watch") or view == "walk") else P; var z := get_viewport().get_visible_rect().size; var sc := cam.unproject_position(at) / z if not cam.is_position_behind(at) else Vector2(-9, -9); var f := tan(deg_to_rad(cam.fov) / 2)
		film_mat.set_shader_parameter("turn", Basis(film_q.inverse() * q)); film_mat.set_shader_parameter("tv", Vector2(f * z.x / maxf(z.y, 1), f)); film_mat.set_shader_parameter("sharp", Vector4(sc.x, sc.y, maxf(PP.span, PP.length) * 0.5 / maxf(cam.global_position.distance_to(at), 1) / (2 * f), z.x / maxf(z.y, 1))); film_mat.set_shader_parameter("blur", clampf(0.022 / maxf(dt, 0.004), 0.2, 1.6))
	film_q = q; film_cam = key
func _camera(dt: float) -> void:
	if test_zoom != 1.0: look = test_look; cams.dist_k = test_zoom
	if cam_fresh: cams.fresh = true; cam_fresh = false
	if crew.on and cams.cur != "walk": crew.leave_cab(); say("Back in the plane")      # another camera was picked
	crew.update(dt)
	for id in net.peers:
		if friends.others.has(id): crew.other(id, net.peers[id], friends.others[id].P, dt, cam.global_position)
	crew.gone(net.peers.keys())
	ride.people(dt)
	for id in net.peers: yard.friend(id, null if net.peers[id].far else net.peers[id].vh, dt)
	for id in yard.others.keys(): if not net.peers.has(id): yard.friend(id, null, dt)
	if crew.on and pit != null: pit.visible = false
	var W := _watched(); cams.watching = not W.is_empty()
	if W.is_empty():
		if watch != "": watch = ""; say("The friend is gone")
		if Cameras.CAMS[cams.cur].has("watch"): cams.pick("chase")
	if crew.on:
		cam.near = crew.foot(dt if screen == "fly" else 0.0, cam); cam.fov = Cameras._zoomed(66, cams.zoom); view = "walk"
		if not W.is_empty() and not crew.cab and not rooms.inside(crew.x, crew.z): cams.aim_at(dt, cam, cam.global_position, W.p, maxf(W.P.span, W.P.length), 0.0, 0.0); cams.fresh = false
		inside.draw(dt, cam, crew.head if crew.cab else null); return
	cams.look = look; cams.mine = model.position; cams.mine_size = maxf(P.span, P.length)
	if not W.is_empty() and Cameras.CAMS[cams.cur].has("watch"): cams.update(dt, cam, W.s, W.P, W.p, Vector3.ZERO)
	else: cams.update(dt, cam, s, P, model.position, model.eye)
	view = "pilot" if cams.inside() else cams.cur
	if inside.on and cams.cur != Cameras.SEAT_CAMS[inside.my_seat]: inside.on = false      # another camera was picked
	if inside.on and pit != null:
		var hd: Transform3D = inside.roam(dt if screen == "fly" else 0.0)
		if crew.on: cam.near = crew.foot(0.0, cam); pit.visible = false; inside.draw(dt, cam, crew.head); return
		cams.head = hd; cam.global_transform = Transform3D(model.global_transform.basis, model.global_transform * (model.eye + hd.origin)) * Transform3D(hd.basis, Vector3.ZERO); cam.near = 0.05
	_pit(dt); inside.draw(dt, cam, Transform3D(cams.head.basis, model.eye + cams.head.origin) if view == "pilot" else null)

# ---------------------------------------------------------------- what is on the glass
# ---------------------------------------------------------------- sound
func _play(name: String, vol: float, pitch := 1.0) -> void:
	if sound != null: sound.shot(name, vol, pitch)
func _sound(dt: float) -> void:
	var live := 0.0 if (screen == "home" or paused or going) else 1.0; sound.muted = muted; sound.ducked = radio.now() < radio.end_at or talk.quiet()
	if live == 0: sound.hush_all(dt); return
	var d := cam.global_position - model.position; var dist := d.length(); var side := d.dot(model.global_transform.basis.z) / dist if dist > 0.1 else 0.0; var inside: bool = view == "pilot" or crew.cab; var hall: bool = crew.on and rooms.inside(crew.x, crew.z); var dk = globe.deck(s.p[0], s.p[2]) if globe.on and s.wheels_down > 0 else null
	music.update(dt); shock.step(dt); sound.rain(weather.fall_now, inside or hall or port.where() > 0)
	sound.update(s, P, inside, side, dist, dt, {"live": 1.0, "place": 3 if hall else (1 if inside else 0), "vents": 0.12 if (knobs.dead("pack") or knobs.dead("bleed")) else 1.0, "hush": shock.hush, "pant": shock.strain, "run": sys.run, "power": sys.power(), "sys": sys, "flaps": inp.flaps, "ap": sys.ap.on, "want": inp.throttle, "rain": 0.7 if weather.wet_now > 0.3 else 0.0, "brake": maxf(inp.brake, inp.pedal), "paved": World.paved(s.p[0], s.p[2]), "deck": World.deck_k, "joint": dk.joint if dk != null else 1.0, "agl": s.p[1] - World.height(s.p[0], s.p[2])})
	call_t -= dt
	if call_t <= 0: _speak_up(0.1 - call_t); call_t = 0.1
var call_t := 0.0; var head0 = null; var shear_t := 0.0; var cross_t := 0.0; var ahead_t := 0.0; var rough_t := 0.0
## the voice in the cockpit: heights, speeds and warnings
func saved(key: String, other): var cfg := ConfigFile.new(); cfg.load("user://flight.cfg"); return cfg.get_value("game", key, other)
func _fly_menu(k: String) -> void:
	var done := func() -> void: if screen == "sheet": _show("fly")
	H.open_menu(k, flock.form_menu(done) if k == "bForm" else flock.fuel_menu(done))
func _range_menu() -> void:
	if globe.on: H.open_menu("bRange", [["Only on the island", "Choose the island on the main menu, then the range", false, func() -> void: pass]]); return
	H.open_menu("bRange", Arms.LOAD.keys().map(func(id: String) -> Array: return [planes[id].short, "16 bombs, does it all by itself" if id == Arms.BOMBER else "%d missiles" % Arms.LOAD[id], id == P.id, _to_range.bind(id)]))
func _to_range(id: String) -> void:
	with_plane(id, func() -> void: _fade(func() -> void:
		if P.id != id: _set_plane(id)
		start("range"); _show("fly")))
func _song_menu(at := "bSong") -> void: music.scan(); H.open_menu(at, music.menu(func() -> void: _song_menu.call_deferred(at)))
func _speak_up(dt: float) -> void:
	var a: Vector3 = Phys.attitude(s); var kt: float = s.ias * KT; var vs: float = s.v[1] * FT * 60; var agl: float = (s.p[1] - World.height(s.p[0], s.p[2])) * FT; var closing := false; var ground: bool = s.wheels_down > 0
	if not ground and agl < 1500 and s.ias > 40:
		var g0 := World.height(s.p[0], s.p[2])
		for T in [4.0, 7.0, 10.0]: var g := World.height(s.p[0] + s.v[0] * T, s.p[2] + s.v[2] * T); if g > s.p[1] + s.v[1] * T - 20 and g > g0 + 70: closing = true
	var nd = nav.dev() if not ground and s.gear > 0.9 and agl < 320 and agl > 25 and nav.end() != null else null; var low1: bool = nd != null and nd.dist < 9000 and nd.t > 600 and absf(nd.loc) < 4 and absf(nd.facing) < 40 and nd.gs < -0.9; var low: float = P.wheels[1].r[1] if P.wheels.size() > 1 else 0.0
	calls.update({"kind": "fighter" if P.get("mil", false) else P.kind, "airbus": P.id.begins_with("a3"), "agl": maxf(0, agl + low * FT), "vs": vs, "kt": kt, "ground": ground, "thr": inp.throttle, "gear": s.gear, "bank": a.z, "stall": s.stall > 0.35, "crashed": s.crashed != "", "vr": P.vRotate * KT, "v1": P.vRotate * KT - 5, "vapp": P.vApp * KT, "flapsOk": P.get("autoFlap", false) or inp.flaps >= P.flaps.size() - 2, "min": 200, "closing": closing, "low": low1, "over": s.belly}, dt)
	# wind: warnings that come from what the air really does right now
	shear_t -= dt; cross_t -= dt; ahead_t -= dt; rough_t -= dt
	if s.crashed != "": head0 = null; return
	var w: PackedFloat64Array = weather.wind(s.p, s.t); var h := deg_to_rad(a.x); var head := -(w[0] * sin(h) - w[2] * cos(h)) * KT; var up := w[1] * KT
	if head0 == null: head0 = head
	head0 += (head - head0) * 0.025; var loss: float = head0 - head; var C: Dictionary = weather.cell
	if agl < 1500 and kt > 45 and not ground and (loss > 15 or (loss > 9 and up < -7)) and shear_t <= 0: shear_t = 9; calls.human("Wind shear! Wind shear! Wind shear!"); say("Wind shear: full power, nose up 15°, leave the wheels and flaps alone")
	elif C.on and kt > 45 and agl < 2300 and ahead_t <= 0 and shear_t <= 0:
		var dx: float = C.x - s.p[0]; var dz: float = C.z - s.p[2]; var far := Vector2(dx, dz).length()
		if far < 4600 and far > 900 and (dx * sin(h) - dz * cos(h)) / far > 0.9: ahead_t = 45; calls.human("Wind shear ahead"); say("Wind shear ahead: go around, or be ready with full power")
	var on = _on_runway(a.x) if ground and kt < 30 else null; var q = nav.end() if not ground else (on.q if on != null else null); var d2 = nav.dev() if q != null and not ground else null
	if cross_t <= 0 and q != null and (inp.throttle > 0.3 if ground else (d2 != null and d2.t > 1500 and d2.dist < 11000 and absf(d2.loc) < 8 and agl < 3500)):
		var W: Array = weather.W.wind; var x: float = (W[0] + W[1] * 0.6) * KT * sin(deg_to_rad(W[2] - q.hdg)); var n := roundi(absf(x)); cross_t = 150
		if n >= 10:
			var sd := "right" if x > 0 else "left"; var most: float = P.get("xwind", 25.0); calls.human("Crosswind %d knots from the %s" % [n, sd])
			say(("Crosswind %d kt from the %s: more than this plane is made for (%d kt)" % [n, sd, roundi(most)]) if n > most else ("Crosswind %d kt from the %s: point the nose into it, straighten just before you touch" % [n, sd]))
	if not ground and weather.rough > 3.4 and agl > 300 and rough_t <= 0: rough_t = 240; say("Rough air: fly a little slower and let it bounce")

# ---------------------------------------------------------------- what is on the glass (see ui/hud.gd): the browser game's screens
const STARTS := [["stand", "Stand", "Parked, engines off. Start up, taxi out, take off"], ["runway", "Runway", "Lined up, engines running"], ["far", "Approach", "Out to one side, on the autopilot"], ["high", "Up high", "Already at cruising height and speed. The Blackbird: Mach 3.2, 79,000 ft"], ["final", "Short final", "A few kilometres out, about to land"]]
const NOT_YET := []      # in the browser game, not in this one yet: shown, but dimmed

func _save(key: String, v) -> void:
	var cfg := ConfigFile.new(); cfg.load("user://flight.cfg"); cfg.set_value("game", key, v); cfg.save("user://flight.cfg")

func say(t: String, secs := 3.0) -> void: H.say(t, secs)

func _insets() -> Array:
	var w := get_window(); var k := w.content_scale_factor if w.content_scale_factor > 0 else 1.0; var safe := DisplayServer.get_display_safe_area(); var full := DisplayServer.window_get_size()
	if not (OS.has_feature("ios") or OS.has_feature("android")) or safe.size.x <= 0: return [8.0, 8.0, 8.0, 0.0]
	return [maxf(8, safe.position.x / k), maxf(8, safe.position.y / k), maxf(8, (full.x - safe.end.x) / k), maxf(0, (full.y - safe.end.y) / k)]

## one screen point is one point of the browser game (a CSS pixel), whatever the screen's own dots are
func _scale() -> void:
	var w := get_window(); var k := 1.0
	if OS.has_feature("ios") or OS.has_feature("android"): k = maxf(1.0, DisplayServer.screen_get_scale())
	else: k = maxf(1.0, roundf(DisplayServer.screen_get_dpi() / 96.0 * 4) / 4)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("dots="): k = float(a.substr(5))
	w.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED; w.content_scale_factor = k

func _build_ui() -> void:
	_scale(); ui = CanvasLayer.new(); add_child(ui)
	H = Hud.new(); ui.add_child(H); H.inset = _insets(); H.build(); H.tap.connect(_tap)
	atlas = Atlas.new(); H.add_child(atlas); atlas.setup(H, globe); H.move_child(atlas, H.veil.get_index()); atlas.on_earth = func() -> bool: return globe.on
	meet.setup(self); add_child(talk); talk.setup(self); H.add_child(lines); lines.setup(self); H.move_child(lines, H.veil.get_index()); cdu = Cdu.new(); cdu.m = self; cdubox = CduBox.new(); H.add_child(cdubox); cdubox.setup(self, cdu); H.move_child(cdubox, H.veil.get_index())
	atlas.pals = func() -> Array:
		var L := []
		for d in net.peers.values(): if (d.o[0] != 0 or d.o[1] != 0) and not d.rd: L.append({"name": d.n if d.n != "" else planes.get(d.plane, planes.c172).short, "at": Globe.place_of(d.o, d.w0)})
		return L
	atlas.where = func():
		var e = globe.spot(); return [e[0], e[1], Phys.attitude(s).x] if e != null else null
	H.big.world.connect(func() -> void: atlas.show_map())
	if DisplayServer.get_name() != "headless": _last_trip.call_deferred()
	atlas.go.connect(func(p, how) -> void: want_rw = ""; trip_p = null; await visit(p, how); if screen == "home": _home())
	atlas.fly.connect(func(p) -> void:
		nav.go({"p": p}); trip_p = p; say("Next stop: " + Globe.town(p) + ". Tap Autopilot, then NAV", 5)
		if screen == "fly" and not H.ap_box.visible: H.ap_box.visible = true
		H.ap_draw(sys.ap, nav))
	H.big.push.connect(func(way: Array) -> void: _push_back(way)); H.big.guess = _push_guess; H.big.quick.connect(func() -> void: _push_back()); H.big.say.connect(func(t: String) -> void: say(t))
	H.big.small.connect(func(on: bool) -> void: H.mini_on = on; _save("mini", on))
	H.mini_box.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventScreenTouch and not e.pressed and screen == "fly": _tap("bMap"))
	for id in NOT_YET: H.b[id].off = true
	H.txt("tWx", str(weather.W.name).replace("Thunderstorm", "Storm")); H.txt("tTime", _time_name().to_lower()); H.txt("tGfx", str(GFX[gfx].name).to_lower()); H.txt("tTank", _tank_text())
	# The left thumb is the power and the rudder on one stick. Which of the two you mean is taken from how you start, so that pushing the power
	# does not kick the rudder and the rudder does not creep the power; the other one joins in when you clearly ask for it.
	H.stL.pressed.connect(func() -> void: lever = {"way": 0, "x": 0.0, "y": 0.0, "idle": inp.throttle <= 0, "pull": 0.72 if inp.rev > 0 else 0.0})
	H.stL.moved.connect(func(x: float, y2: float, dy: float) -> void:
		pad_l = Vector2(x, y2)
		if crew.on or inside.on: rud_touch = 0.0; return
		lever.y += dy
		if lever.way == 0:
			if absf(x) * 69 > 9 and absf(x) * 69 > absf(lever.y) * 1.2: lever.way = 1; lever.y = 0.0
			elif absf(lever.y) > 6: lever.way = 2; dy = lever.y
			else: return
		if lever.way == 1:
			if absf(lever.y) > 30: lever.way = 3; dy = 0.0
			else: dy = 0.0
		elif lever.way == 2 and absf(x) > 0.45: lever.way = 3
		rud_touch = 0.0 if lever.way == 2 else signf(x) * maxf(0, absf(x) - 0.14) / 0.86
		_power_by(dy / H.stL.size.x))
	H.stL.released.connect(func() -> void: rud_touch = 0.0; pad_l = Vector2.ZERO)
	H.stR.moved.connect(func(x: float, y: float, _dy: float) -> void: stick_r = Vector2(x, y))
	H.stR.released.connect(func() -> void: stick_r = Vector2.ZERO)
	for q in ["bSpoil", "bFlap"]: H.slides(q)
	H.slides("bTrim", true); H.slid.connect(func(_id: String, way: float) -> void: inp.trim = clampf(inp.trim + way * 0.004, -1, 1); hud_t = 0.0)
	# the brake under the left stick: a press is a gentle brake, sliding up (or out) is more
	var ped: Hud.Tap = H.b.bPed; var put := func(v: float) -> void: foot = v; H.txt("tPed", "%d%%" % roundi(v * 100) if v > 0 else "slide up for more")
	ped.down.connect(func(at: Vector2) -> void: ped_at = at; put.call(0.4))
	ped.moved.connect(func(at: Vector2) -> void: put.call(clampf(0.4 + ((ped_at.y - at.y) + (at.x - ped_at.x) * 0.5) / 90.0, 0.08, 1)))
	ped.up.connect(func() -> void: put.call(0.0))

## the power lever moved by d (0..1 is its whole way). Idle is a stop: let go there and pull down once more, and it goes on into reverse
var lever := {"way": 0, "x": 0.0, "y": 0.0, "idle": false, "pull": 0.0}
func _power_by(d: float) -> void:
	if d == 0: return
	if inp.rev > 0 or (lever.idle and d < 0 and inp.throttle <= 0):
		lever.pull = maxf(0, lever.pull - d)
		if lever.pull > 0.12 and s.wheels_down > 0 and P.get("reverse", 0): inp.rev = clampf((lever.pull - 0.12) / 0.6, 0.02, 1); inp.throttle = 0.0
		elif lever.pull <= 0.12: inp.rev = 0.0
		if inp.rev > 0 or lever.pull > 0: return
	inp.throttle = clampf(inp.throttle + d, 0, 1)

func _show(m: String) -> void:
	screen = m; paused = m == "sheet" and net.peers.is_empty(); H.mode(m)
	if m == "sheet": H.txt("shT", "Paused" if paused else "Menu")
	if m == "home": _home()
	ways.see(m != "home")
	hud_t = 0.0

func _home() -> void:
	var fl: Array = facts.facts.get(P.id, []); H.txt("hFact", fl[0][0] if fl.size() else ""); H.b.hFact.visible = fl.size() > 0; H.b.hFact.reset_size(); H.b.hLook.visible = P.id == "sr71"; H.b.hLook.position = H.b.hFact.position + Vector2(0, 62)
	H.cell("Plane", P.short); var isles := _isles()
	H.cell("From", Globe.town(from_p) if from_p != null else str(isles[_plan_i()].name), _code(from_p) if from_p != null else "The island")
	H.cell("To", Globe.town(to_p) if to_p != null else (str(isles[trip_to].name) if (trip_to >= 0 and from_p == null) else "Anywhere"), _gap2(from_p, to_p) if to_p != null else (_gap(_plan_i(), trip_to) if (trip_to >= 0 and from_p == null) else "Just fly around"))
	for q in STARTS:
		if q[0] == start_at: H.cell("Start", q[1], "Runway " + want_rw if want_rw != "" else "")
	H.cell("Time", _time_name()); H.cell("Wx", "Real weather" if _sky_plan() == "live" else str(weather.table(_sky_plan()).name))

func _go_home() -> void:
	cams.pick("chase"); H.hide_pals(); start("stand"); _show("home")

func _fly() -> void:
	var where = {"stand": "stand", "runway": false, "far": "far", "high": "high", "final": true}[start_at]; _remember(to_p); _remember(from_p); trip_p = to_p if from_p != null else null; look = Vector2.ZERO
	if from_p != null:
		if globe.on and globe.here != null and globe.here.i == from_p.i: await _again(where)
		else: await visit(from_p, where)
	elif globe.on: await visit(null, where)
	else: start(where)
	_show("fly"); say((stand.name + ", " if not stand.is_empty() else "") + (str(World.AIRPORTS[home_i].name) if home_i < World.AIRPORTS.size() else "") + (" to " + nav.long_name() if (not nav.dest.is_empty() and (trip_p != null or trip_to >= 0)) else ""))
## the same place once more. After a long flight away from it the ground there has to load again (again() in game.js)
func _again(where) -> void:
	var a: Dictionary = World.AIRPORTS[0]; var far: bool = globe.on and Vector2(a.x - s.p[0], a.z - s.p[2]).length() > (14000.0 if (where is String or where == true) else 6000.0)
	start(where)
	if not far or going: return
	going = true; H.trip_show("To " + str(a.name)); H.trip_step.call(0.4); _camera(0.0); await globe.settle(H.trip_step); going = false; H.trip_hide()
func _isles() -> Array: return globe.home.ports if globe.on else World.AIRPORTS
func _plan_i() -> int: return clampi(isle_i if globe.on else home_i, 0, _isles().size() - 1)
func _set_isle(i: int) -> void:
	if globe.on: isle_i = i
	else: home_i = i
	_save("from", i)
static func _code(p) -> String: return ", ".join([str(p.iata) if str(p.iata) != "" else str(p.icao), str(p.land)].filter(func(v) -> bool: return v != ""))
static func _gap2(a, b) -> String:
	if a == null or b == null: return ""
	var mm: float = Globe.Earth.metres(a.lat, a.lon, b.lat, b.lon); return "Round and back" if mm < 900 else Nav.thousands(roundi(mm / 1000.0)) + " km"
func _remember(p) -> void:
	if p == null: return
	lately = ([p] + lately.filter(func(q) -> bool: return q.i != p.i)).slice(0, 6); _save("recent", " ".join(lately.map(func(q) -> String: return q.icao)))
func _plan_save() -> void: _save("from_c", str(from_p.icao) if from_p != null else ""); _save("to_c", str(to_p.icao) if to_p != null else "")
## the trip you made last time, and the airports you went to lately (lastTrip() in game.js)
func _last_trip() -> void:
	var cfg := ConfigFile.new(); cfg.load("user://flight.cfg"); var fc := str(cfg.get_value("game", "from_c", cfg.get_value("game", "place", ""))); var seen := {}
	for c in Array(str(cfg.get_value("game", "recent", "")).split(" ", false)) + Atlas.QUICK:
		if seen.has(c) or lately.size() >= 6: continue
		seen[c] = true; var q = Globe.code(c)
		if q != null: lately.append(q)
	if fc != "" and Globe.code(fc) != null:
		from_p = Globe.code(fc); var tc := str(cfg.get_value("game", "to_c", "")); to_p = Globe.code(tc) if tc != "" else null
	if want_rw != "" and from_p != null and not nav.names({"p": from_p}).has(want_rw): want_rw = ""
	if screen == "home": _home()

func _light_clouds() -> void:
	var k: Array = world.look(); clouds.set_sun(world.sun.global_transform.basis.z)
	clouds.set_light((k[2] as Color) * (k[3] * 2.4), (k[0] as Color).lerp(k[1], 0.3) * 1.15, (k[1] as Color) * 0.85)

# ---------- the real weather and the real time of day over the real Earth (liveNow, sunNow, clockAt in game.js; livewx.js) ----------
static var WX := "https://flight-relay.tawsikul.workers.dev"; static var OM := "https://api.open-meteo.com"
var wx_busy := false; var wx_t := -1e9; var wx_at = null; var wx_tick := 0.0; var sun_t := -1e9; var sun_tick := 0.0; var wxe := "live"; var wx_saved := "fair"
func _get_json(url: String):
	var h := HTTPRequest.new(); h.timeout = 9.0; add_child(h)
	if h.request(url, ["Origin: https://tawsikul.github.io"]) != OK: h.queue_free(); return null
	var r: Array = await h.request_completed; h.queue_free()
	if r[0] != HTTPRequest.RESULT_SUCCESS or r[1] != 200: return null
	return JSON.parse_string((r[3] as PackedByteArray).get_string_from_utf8())
## first the nearest airport's own report, otherwise what the weather model says for the spot
func _live_weather(lat: float, lon: float) -> bool:
	var spare = null; var L = await _get_json("%s/wx?at=%.1f,%.1f" % [WX, lat, lon])
	if L is Array:
		var now := Time.get_unix_time_from_system(); var best = null; var bd := 170.0
		for mm in L:
			if not (mm is Dictionary) or now - float(mm.get("t", 0)) >= 3 * 3600: continue
			var d := Vector2((float(mm.lon) - lon) * cos(deg_to_rad((lat + float(mm.lat)) / 2)), float(mm.lat) - lat).length() * 111.2
			if d < bd: bd = d; best = mm
		if best != null:
			if bd < 60: weather.live_set(Weather.read_report(best)); return true
			spare = best
	var j = await _get_json("%s/v1/forecast?latitude=%.2f&longitude=%.2f&current=temperature_2m,weather_code,cloud_cover,wind_speed_10m,wind_direction_10m,wind_gusts_10m,visibility&wind_speed_unit=ms" % [OM, lat, lon])
	if j is Dictionary and j.get("current") is Dictionary: weather.live_set(Weather.read_model(j.current)); return true
	if spare != null: weather.live_set(Weather.read_report(spare)); return true
	return false
func _live_now(force := 0) -> void:
	var at = globe.spot() if globe.on else null
	if at == null or weather.id != "live" or wx_busy: return
	var n := Time.get_ticks_msec() / 1000.0
	if force == 0 and wx_at != null and n - wx_t < 600 and Globe.Earth.metres(at[0], at[1], wx_at[0], wx_at[1]) < 60000: return
	wx_busy = true; wx_t = n; wx_at = at
	if await _live_weather(at[0], at[1]):
		if weather.id == "live" and globe.on: weather.choose("live", force == 2); H.txt("tWx", "Live")
	else: wx_t = n - 540
	wx_busy = false
func _place_now(p = null) -> Array:
	if p != null: return [p.lat, p.lon]
	var e = globe.spot() if globe.on else null
	return [e[0], e[1]] if e != null else [24.4, Time.get_time_zone_from_system().bias / 4.0]
func _clock_at(p = null) -> String:
	if p != null or (globe.on and globe.spot() != null):
		var d := Time.get_time_dict_from_unix_time(int(Time.get_unix_time_from_system()) + roundi(_place_now(p)[1] / 15.0) * 3600); return "%02d:%02d sun time" % [d.hour, d.minute]
	var l := Time.get_time_dict_from_system(); return "%02d:%02d" % [l.hour, l.minute]
func _sun_now() -> void:
	sun_t = Time.get_ticks_msec() / 1000.0; var q := _place_now(); world.set_sun(IslandScene.sun_at(Time.get_unix_time_from_system(), q[0], q[1])); _light_clouds()
func _time_name() -> String: return "Live" if world.time_id == "live" else str(IslandScene.TIMES[world.time_id].name)
## the weather the home screen's trip will have
func _sky_plan() -> String: return "live" if (from_p != null and wxe == "live") else ("fair" if weather.id == "live" else weather.id)

func _set_weather(wid: String) -> void:
	weather.choose(wid); H.txt("tWx", str(weather.W.name).replace("Thunderstorm", "Storm"))
	if wid != "live": wx_saved = wid; _save("wx", wid)
	if screen == "home": _home()

func _set_time(tid: String) -> void:
	_save("time", tid); world.set_time(tid)
	if tid == "live": _sun_now()
	_light_clouds(); H.txt("tTime", _time_name().to_lower())
	if screen == "home": _home()

## the true stories about this plane, and a few numbers in words
func _about() -> void:
	var n := func(v: float) -> String: return str(roundi(v)) if v >= 100 else str(snappedf(v, 0.1)).trim_suffix(".0")
	var best: Array = facts.best.get(P.id, ["", ""]); var spec := []
	for q in [["Fastest", best[0]], ["Highest", best[1]], ["Wing span", n.call(P.span) + " m"], ["Length", n.call(P.length) + " m"], ["Weight here", (n.call(P.mass / 1000.0) + " t") if P.mass > 9999 else "%d kg" % roundi(P.mass)], ["Engines", str(int(P.get("engines", 1)))]]:
		if q[1] != "": spec.append(q)
	H.show_facts(P.name, spec, facts.facts.get(P.id, []))

func _plane_items(after: Callable) -> Array:
	var out := []
	for id in ORDER:
		var Q: Dictionary = planes[id]; out.append([Q.name, Q.get("note", ""), id == P.id, func() -> void: with_plane(id, func() -> void: _set_plane(id, began if screen != "home" else "stand"); after.call()), true])
	if screen != "home" and not ride.on:
		var hurt := false; for v in s.dmg: if v > 0: hurt = true
		if hurt and s.crashed == "" and s.wheels_down > 0 and Vector3(s.v[0], s.v[1], s.v[2]).length() < 2: out.append(["Repair this plane", "Make it whole again", false, func() -> void:
			for i in 4: s.dmg[i] = 0.0
			say("Repaired"); after.call()])
		out.append(["Wash this plane", "Rinse off the dirt", false, func() -> void: port.washing = 3.0; after.call()])
	return out

func _tap(id: String) -> void:
	if id.begins_with("pals"): _pals_tap(id); return
	if id.begins_with("ap:"): _ap_tap(id); return
	if id.begins_with("guide:x:"): guide.tap_x(id.begins_with("guide:x:bad:"), id.substr(12)); H.guide_key = "?"; hud_t = 0.0; return
	if id.begins_with("guide:pt:"):      # show where that button is
		var what := id.substr(9)
		if what == "bAP" and not H.ap_box.visible: H.ap_box.visible = true; H.ap_draw(sys.ap, nav)
		if not H.point_at(what): say("Look for it in the cockpit")
		return
	match id:
		"bGear":
			if P.fixedGear: say("These wheels are fixed")
			else:
				if s.wheels_down > 0 and inp.gear: say("On the ground a lock holds the gear lever")
				else: inp.gear = 0 if inp.gear else 1
		"bPark": parked = not parked
		"bFlap":
			var L := []
			for i in P.flaps.size(): L.append(["Flaps " + str(P.flaps[i][0]).to_lower(), "", i == int(inp.flaps), func() -> void: inp.flaps = i])
			H.open_menu("bFlap", L)
		"bSpoil":
			var L := []; var N := [["Off", "Tucked away"], ["Flight", "Slows you down in the air"], ["Armed", "Pop up by themselves on landing"]]
			for i in 3: L.append([N[i][0], N[i][1], i == int(inp.spoilers), func() -> void: inp.spoilers = i])
			H.open_menu("bSpoil", L)
		"bTrim":
			var L := []
			for q in [["Nose up", 0.05], ["Centre", 0.0], ["Nose down", -0.05]]: L.append([q[0], "", false, func() -> void: inp.trim = clampf(inp.trim + q[1], -1, 1) if q[1] != 0 else 0.0, true])
			H.open_menu("bTrim", L)
		"bRev":
			if s.wheels_down == 0: say("Reverse works on the ground only")
			else: inp.throttle = 0.0; inp.rev = 0.0 if inp.rev > 0 else 1.0; say("Reverse thrust" if inp.rev > 0 else "Reverse off")
		"bCam":
			if H.menu_for == "bCam" and H.menu.visible: H.shut_menu()
			else: _open_cams()
		"bOut":
			if ride.on:
				if crew.why() != "": ride.leave()
				else: ride.step_out()
			elif crew.on and not crew.near() and ride.beside() != "": ride.board(ride.beside())
			elif crew.on:
				if crew.near(): _fade(func() -> void: crew.inn())
				else: say("Walk back to the plane first")
			elif crew.why() != "": say(crew.why())
			else: _fade(func() -> void: crew.out())
		"bLift": port.lift(); hud_t = 0.0
		"bWork": port.work_menu(); hud_t = 0.0
		"bCtl": ride.controls(); hud_t = 0.0
		"bText": H.type_box(ride)
		"bNose": nose.tap()
		"bUp", "bDoor", "bSitC", "bBlind", "bTable", "bLamp": inside.act(id); hud_t = 0.0
		"bVeh":
			if yard.drive != null: var to: Vector3 = yard.leave(); crew.put(to)
			else:
				var v = yard.near(crew.x, crew.z, crew.y)
				if v != null: yard.enter(v)
		"bHook":
			if yard.drive != null and yard.drive == yard.tug and yard.tug.hook != null:
				var mine: bool = yard.tug.hook.get("me", false); yard.unhook()
				if mine and tug != null: _untug("Unhooked. Parking brake on")
			else:
				var o = yard.hookable()
				if o != null: yard.hook(o)
		"bDown":
			var q2 := _bridge_step()
			if not q2.is_empty(): _fade(_bridge_go.bind(q2))
		"bBus":
			var to2 := _shuttle()
			if to2 != "": _fade(_ride_go.bind(to2))
		"bSeat":
			var ks := ["captain", "first", "third", "fourth"].filter(cams.fits); cams.pick(ks[(maxi(0, ks.find(cams.id)) + 1) % ks.size()]); look = Vector2.ZERO; say(cams.name_of(cams.id))
		"bCdu":
			cdubox.toggle(); hud_t = 0.0
			if cdubox.visible: H.ap_box.visible = false
		"bLit":
			var q: Array = [["Panel light", 0.0, 0.4, 0.65], ["Lights off", 0.0, 0.0, 0.5], ["All on", 0.85, 0.7, 0.75]][0 if sys.dome > 0.15 else (1 if sys.flood > 0.05 else 2)]; sys.dome = q[1]; sys.flood = q[2]; sys.panel = q[3]; say(q[0])
			if pit != null: pit.agree(sys, inp)
		"bNext":
			cams.step(1); look = Vector2.ZERO
			if H.menu_for == "bCam" and H.menu.visible: _open_cams()
		"bMenu": _show("sheet")
		"bGo": _show("fly")
		"bHome", "overH": _go_home()
		"bRun": start(false); _show("fly")
		"bStand": start("stand"); _show("fly")
		"bFar": start("far"); _show("fly")
		"bEng":
			var running := sys.want_run(P) > 0.4
			if not running and s.wheels_down > 0 and Vector2(s.v[0], s.v[2]).length() < 2: inp.throttle = 0.0; parked = true
			var m := sys.engines(not running, P)
			if m != "": say(m)
		"bPush":
			if tug != null: _push_back()
			else: H.big.show_map("push", _me_now(), _pals_now(), H.mini_on)
		"bMap": H.shut_menu(); H.big.show_map("map", _me_now(), _pals_now(), H.mini_on)
		"bAP": H.ap_box.visible = not H.ap_box.visible; H.ap_draw(sys.ap, nav)
		"bAir": start(true); _show("fly")
		"overB": start(began)
		"bPlane": H.open_menu("bPlane", _plane_items(func() -> void: H.shut_menu()))
		"bForm", "bAirFuel": _fly_menu(id)
		"bSmoke", "bHelp", "bGoIn", "bLetGo", "bBoomV", "bBoom", "bLeave", "bFill": flock.press(id); hud_t = 0.0
		"bEye": watch_next(); hud_t = 0.0
		"bFlare", "bLock", "bShoot", "bSee", "bLoad": arms.press(id); hud_t = 0.0
		"bRange": _range_menu()
		"bSong": _song_menu.call_deferred()
		"bMusic":
			music.scan()
			if music.has(): _song_menu("bMusic")
			else: music.choose()
		"bSound": muted = not muted; AudioServer.set_bus_mute(0, muted); _save("muted", muted)
		"bNet", "hNet": H.shut_pick(); _pals()
		"hSet": H.open_menu("hSet", [["Graphics", GFX[gfx].name, false, func() -> void: _gfx_menu.call_deferred("hSet"), true], ["Sound", "on" if not muted else "off", false, func() -> void: _tap("bSound")], ["Co-pilot's steps", "On: it tells you what comes next" if guide.on else "Off: it only speaks up when something is wrong", false, func() -> void: _tap("bGuide")]])
		"bGfx": _gfx_menu("bGfx")
		"bAtc":
			radio.load_voices(); var L := []
			if port.work:
				for d in net.peers.values(): if not d.far and not d.mn and not d.rd: L.append([ride.called(d), planes.get(d.plane, planes.c172).name, false, func() -> void: H.open_menu.call_deferred("bAtc", atc.desk(d))])
				if L.is_empty(): say("Nobody is on the radio yet. Friends in your sky show up here")
				elif L.size() == 1: (L[0][3] as Callable).call()
				else: H.open_menu("bAtc", L)
				return
			for q in atc.menu(): L.append([q[0], q[1], false, func() -> void: atc.pick(q[2])])
			L.append(["Type a message", "A voice reads it out on the radio", false, func() -> void: H.type_box(ride)]); H.open_menu("bAtc", L)
		"bGuide": guide.on = not guide.on; _save("steps", "on" if guide.on else "off"); H.guide_key = "?"; hud_t = 0.0
		"bTank": H.open_menu("bTank", [["Real", "It burns, and empty tanks stop the engines", sys.tank.real, func() -> void:
			sys.tank.real = true; _save("fuel", "real")
			if sys.tank.kg < Systems.full(P) * 0.1: sys.tank.kg = Systems.full(P)
			hud_t = 0.0], ["Never runs out", "Fly as long as you like", not sys.tank.real, func() -> void: sys.tank.real = false; _save("fuel", "free"); hud_t = 0.0]])
		"hPlane": H.list("Plane", _plane_items(func() -> void: _home(); _tap("hPlane")))
		"hFrom":
			var L: Array = []; var isles := _isles()
			L.append(["Choose on the map", "Any airport in the world", false, func() -> void: H.shut_pick(); atlas.ask("Fly from here", func(p) -> void:
				from_p = p; trip_to = -1; _save("to", -1); want_rw = ""; _save("rw", ""); _plan_save(); _home())])
			for p in lately: L.append([Globe.town(p), _code(p), from_p != null and from_p.i == p.i, func() -> void: from_p = p; trip_to = -1; _save("to", -1); want_rw = ""; _save("rw", ""); _plan_save(); _home()])
			L.append("The island, works offline")
			for i in isles.size(): L.append([isles[i].name, "Short runway in the hills" if i else "Long runway by the sea", from_p == null and i == _plan_i(), func() -> void:
				from_p = null; to_p = null; _set_isle(i); want_rw = ""; _save("rw", ""); _plan_save()
				if not globe.on: start("stand")
				_home()])
			H.list("From", L)
		"hTo":
			var L: Array = [["Anywhere", "Just fly around", to_p == null and (trip_to < 0 or from_p != null), func() -> void: to_p = null; trip_to = -1; _save("to", -1); _plan_save(); _home()]]
			if from_p != null:
				L.append(["Choose on the map", "The autopilot can fly you there", false, func() -> void: H.shut_pick(); atlas.ask("Fly to here", func(p) -> void: to_p = p; _plan_save(); _home(), true)])
				for p in lately:
					if p.i != from_p.i: L.append([Globe.town(p), _gap2(from_p, p), to_p != null and to_p.i == p.i, func() -> void: to_p = p; _plan_save(); _home()])
			else:
				var isles := _isles()
				for i in isles.size(): L.append([isles[i].name, _gap(_plan_i(), i), trip_to == i, func() -> void: trip_to = i; _save("to", i); _home()])
			H.list("To", L)
		"hStart":
			var L := []
			for q in STARTS: L.append([q[1], q[2], q[0] == start_at, func() -> void: start_at = q[0]; _save("start", start_at); _home()])
			L.append("Runway"); L.append(["Best for the wind", "", want_rw == "", func() -> void: want_rw = ""; _save("rw", ""); _home()])
			for rn in (nav.names({"p": from_p}) if from_p != null else Nav.ends_of(_isles()[_plan_i()]).map(func(e) -> String: return e.name)): L.append(["Runway " + rn, "", want_rw == rn, func() -> void: want_rw = rn; _save("rw", want_rw); _home()])
			H.list("Start", L)
		"hTime", "bTime":
			var L := []
			L.append(["Live", ("The real time " + ("there" if from_p != null else "where you are") + ": " + _clock_at(from_p)) if id == "hTime" else "The real time here: " + _clock_at(), world.time_id == "live", func() -> void: _set_time("live")])
			for tid in IslandScene.TIMES: L.append([IslandScene.TIMES[tid].name, "", tid == world.time_id, func() -> void: _set_time(tid)])
			if id == "hTime": H.list("Time", L)
			else: H.open_menu("bTime", L)
		"hWx", "bWx":
			var L := []
			if id == "hWx":      # the weather of the trip you are planning
				if from_p != null: L.append(["Real weather", weather.live.note, _sky_plan() == "live", func() -> void: wxe = "live"; _save("wxe", "live"); _home()])
				for wid in Weather.WEATHER: L.append([Weather.WEATHER[wid].name, Weather.WEATHER[wid].note, wid == _sky_plan(), func() -> void:
					if from_p != null: wxe = ""; _save("wxe", "")
					_set_weather(wid)])
			else:
				if globe.on: L.append(["Live", weather.live.note, weather.id == "live", func() -> void: _set_weather("live"); wxe = "live"; _save("wxe", "live"); _live_now(1); say("Live" + (": wind %d knots" % roundi(weather.live.wind[0] * KT) if weather.live.wind[0] > 6 else ""))])
				for wid in Weather.WEATHER: L.append([Weather.WEATHER[wid].name, Weather.WEATHER[wid].note, wid == weather.id, func() -> void:
					_set_weather(wid); say(str(weather.W.name) + (": wind %d knots" % roundi(weather.W.wind[0] * KT) if weather.W.wind[0] > 6 else ""))
					if globe.on: wxe = ""; _save("wxe", "")])
			if id == "hWx": H.list("Wx", L)
			else: H.open_menu("bWx", L)
		"hFly": _fly()
		"palsX": H.hide_pals()
		"hFact", "bAbout": H.shut_pick(); _about()
		"factsX": H.hide_facts()
		"hLook":
			if xray == null: xray = Xray.new(); xray.m = self; add_child(xray)
			xray.open()

# ---- the autopilot (autopilot, holdLevel in game.js; steer in nav.gd): it flies until you take the stick
## a blink of black while you change places
func _fade(go: Callable) -> void:
	if shot_at >= 0 or "nofade" in OS.get_cmdline_user_args(): go.call(); return
	if veil_on: return
	veil_on = true; var tw := create_tween(); tw.tween_property(H.veil, "modulate:a", 1.0, 0.24); tw.tween_interval(0.02)
	tw.tween_callback(func() -> void: go.call()); tw.tween_interval(0.09); tw.tween_property(H.veil, "modulate:a", 0.0, 0.24); tw.tween_callback(func() -> void: veil_on = false)

func _heading() -> float: return Phys.attitude(s).x
func _ap_tap(id: String) -> void:
	var q := id.split(":"); var msg := ""
	if q[1] == "mode": msg = nav.press(q[2])
	elif q[1] == "to":
		var L := []
		if globe.on:      # over the real Earth: the map, or one of the bigger airports within reach
			var e = globe.spot(); var nr: Array = Globe.near(e[0], e[1], 420000).filter(func(nq) -> bool: return nq[1].size > 0 or nq[0] < 40000).slice(0, 40)
			nr.sort_custom(func(a, b) -> bool: return a[1].size > b[1].size if a[1].size != b[1].size else a[0] < b[0])
			L.append(["Choose on the map", "Any airport in the world", false, func() -> void: atlas.ask("Fly to here", func(p) -> void:
				if p != null: nav.go({"p": p}); trip_p = p; say("Next stop: " + Globe.town(p) + ". Tap NAV"); H.ap_draw(sys.ap, nav), true)])
			for nq in nr.slice(0, 6):
				var p: Dictionary = nq[1]; L.append([Globe.town(p), ", ".join([str(p.iata) if str(p.iata) != "" else str(p.icao), "here" if nq[0] < 1000 else "%d km" % roundi(nq[0] / 1000.0)]), nav.dest.has("p") and nav.dest.p.i == p.i, func() -> void: nav.go({"p": p}); say("Next stop: " + Globe.town(p) + ". Tap NAV"); H.ap_draw(sys.ap, nav)])
			H.open_menu("apTo", L); return
		for i in World.AIRPORTS.size():
			var a: Dictionary = World.AIRPORTS[i]; L.append([a.name, Nav.thousands(roundi(a.len)) + " m of runway", nav.dest.get("i", -1) == i, func() -> void: nav.go({"i": i}); say("Next stop: " + a.name + ". Tap NAV"); H.ap_draw(sys.ap, nav)])
		H.open_menu("apTo", L); return
	elif q[1] == "rw":
		var L := []
		for e in nav.list(nav.dest): L.append(["Runway " + e.name, "%d m" % (roundi(e.len / 10.0) * 10), nav.end().name == e.name, func() -> void: nav.runway(e.name); say("Landing on runway " + e.name); H.ap_draw(sys.ap, nav)])
		H.open_menu("apRw", L); return
	elif q[1] == "hold": msg = sys.write(q[3], 0, sys.ap.mine.get(q[2], false), s, _heading(), P); sys.ap.mine[q[2]] = false
	elif q[1] == "turn":
		var n := int(q[3]); var step := 2.5 if q[2] == "tSpd" else 1.0
		for i in absi(n): sys.write(q[2], signf(n) * step, false, s, _heading(), P)
		sys.ap.mine[q[2]] = true
		if q[2] == "tVs": sys.ap.vs = true
	if msg != "": say(msg)
	if not sys.ap.on: ap_h = null
	H.ap_draw(sys.ap, nav)
func _autopilot(dt: float) -> void:
	var A: Dictionary = sys.ap
	if not A.on: ap_h = null; rolling = false; return
	if absf(inp.pitch) > 0.28 or absf(inp.roll) > 0.28 or s.crashed != "": sys.engage(false, s, _heading()); ap_h = null; say("Autopilot off: you have control"); return
	var a := Phys.attitude(s)
	if s.wheels_down > 0 and A.gs == "on": rolling = true
	if rolling:      # it has landed: down the middle of the runway, braking
		var r = nav.rollout(a)
		if r == null or r.done or (inp.throttle > 0.5 and s.wheels_down > 1 and ap_h == null):
			sys.engage(false, s, _heading()); ap_h = null; say("Autopilot off. Leave the runway at the next taxiway" if (r != null and r.done) else "Autopilot off: you have control"); return
		ap_h = null
		if inp.rev <= 0: inp.throttle = maxf(0.0, inp.throttle - dt * 0.6)
		inp.pitch = 0.0 if s.wheels_down > 2 else -0.06; inp.roll = clampf(-a.z * 0.03, -0.3, 0.3); inp.yaw = r.yaw
		if s.wheels_down > 1 and s.air_t < 0.2: inp.pedal = maxf(inp.pedal, r.brake)
		return
	if s.wheels_down > 0: sys.engage(false, s, _heading()); return
	var o := nav.steer(a)
	if o.climb and s.ias < P.vApp * 1.3: o.vs = 9.0
	if not A.on: ap_h = null; return
	_hold_level(dt, o, a)
	if o.idle: _throttle(inp.throttle - dt * 0.55 - maxf(0.0, dt * 0.4))
func _throttle(v: float) -> void:
	inp.throttle = clampf(v, 0, 1)
	if inp.throttle > 0.02: inp.rev = 0.0
## steady hands: pitch and power each get a quick part (now) and a slow part (what it settles on)
func _hold_level(dt: float, sel: Dictionary, a: Vector3) -> void:
	if ap_h == null: ap_h = {"alt": s.p[1], "v": maxf(s.ias, P.vApp * 1.12), "tp": a.y, "p": a.y, "b": a.z, "lag": 0.0, "hot": false, "acc": 0.0, "v0": s.ias, "th": -1.0}
	var h: Dictionary = ap_h; inp.yaw = 0.0; var d := maxf(dt, 1e-3); var rb := (fposmod(a.z - h.b + 540, 360.0) - 180) / d; var rp: float = (a.y - h.p) / d; h.b = a.z; h.p = a.y
	if s.wheels_down > 0: inp.pitch = 0.0; inp.roll = 0.0; h.alt = s.p[1]; h.v = P.vApp * 1.15; return
	h.alt = sel.alt
	if sel.v > 0: h.v = sel.v
	# a jet with a burner lights it when it cannot get to its speed without, and then climbs as steeply as the speed allows
	var fast: bool = P.kind == "fighter"; var prop: bool = P.kind == "prop"; var lag: float = sel.v - s.ias if sel.v > 0 else 0.0
	if fast and P.get("thrustAB", 0):
		h.lag = h.lag + d if (lag > 5 and inp.throttle > 0.83) else (0.0 if lag < 1.5 else h.lag); h.hot = h.lag > 2.5 or (h.hot and inp.throttle > 0.86 and lag > -2)
	var rise := (70.0 if h.hot else 40.0) if fast else (20.0 if (P.get("reheat", 0) and s.p[1] > 8000) else 14.0)
	var vs: float = sel.vs if sel.vs != null else clampf((h.alt - s.p[1]) * 0.12, -4.0 if prop else -9.0, 4.0 if prop else rise)
	var up1: float = vs * clampf((s.ias - h.v + 13) / 11.0, -0.05 if h.hot else 0.2, 1) if (h.v > 0 and vs > 1 and inp.throttle > 0.93) else vs
	var ev := clampf(up1 - s.v[1], -8, 8); var k := 60.0 / maxf(40.0, s.ias); var acc: float = (s.ias - h.v0) / d; h.v0 = s.ias; h.acc += (acc - h.acc) * minf(1, dt * 2)
	var fl: bool = sel.flare; h.tp = clampf(h.tp + ev * dt * (0.75 if fl else 0.22) * k, -10, 17.0 if fast else 13.0)
	if h.th < 0: h.th = maxf(inp.throttle, 0.3 if fast else 0.4)
	var want := clampf(h.tp + ev * (1.9 if fl else 0.9) * k, -12, 19.0 if fast else 14.0); var slow: float = h.v - s.ias; var top := 0.85 if (fast and not h.hot) else 1.0; h.th = clampf(h.th + slow * dt * 0.006, 0.02, top)
	inp.roll = clampf((sel.bank - a.z) * 0.022 - rb * 0.014, -0.7, 0.7); inp.pitch = clampf((want - a.y) * (0.15 if fl else 0.09) - rp * (0.05 if fl else 0.035), -0.6, 0.6)
	if sel.v > 0: _throttle(inp.throttle + clampf(clampf(h.th + slow * 0.035 - h.acc * 0.12 + ev * 0.02, 0, top) - inp.throttle, -dt * 0.4, dt * 0.4))

# ---- the tug (pushBack and towing in game.js): it pushes the plane straight back out of its stand
func _at_stand() -> bool:
	return not stand.is_empty() and Vector2(s.p[0] - stand.x, s.p[2] - stand.z).length() < 12 and Vector2(s.v[0], s.v[2]).length() < 1
func _untug(t: String, brake := true) -> void:
	var was = tug; tug = null
	if was != null and not was.has("by"): yard.auto(false)
	if brake: parked = true
	if t != "": say(t)
## the green line from here to the start of a runway end (it has dx and len), or to a stand (taxiTo in game.js)
func _taxi_to(to: Dictionary) -> bool:
	bound = to
	if to.is_empty(): ways.hide_line(); return false
	var rw: bool = to.has("dx") and to.has("len"); var L := ways.way(int(to.get("ai", home_i)), s.p[0], s.p[2], Vector2(to.x + to.dx * 60, to.z + to.dz * 60) if rw else Vector2(to.x, to.z))
	if L.is_empty(): ways.hide_line(); return false
	if rw: L.append(Vector2(to.x + to.dx * 130, to.z + to.dz * 130))
	ways.show_line([Vector2(s.p[0], s.p[2])] + L); return true
## the line the tail follows by itself: back along the green line, then past the corner, so the nose points the way you will taxi
func _push_line() -> Array:
	var q: Array = ways.path; var h := deg_to_rad(Phys.attitude(s).x); var f := Vector2(sin(h), -cos(h)); var L := [Vector2(s.p[0], s.p[2])]; var len: float = P.length
	if q.size() > 2 and not stand.is_empty() and stand.get("in", false):
		var i := 1; var gone := 0.0
		while i < q.size() - 1:
			var a: Vector2 = q[i - 1]; var b: Vector2 = q[i]; var l := a.distance_to(b); if l == 0: l = 1.0
			if (b - a).dot(f) / l > -0.5 and gone > len * 0.4: break
			gone += l
			if l > 0.5: L.append(b)
			i += 1
		var c: Vector2 = L[L.size() - 1]; var n := ways.along(c.x, c.y, len * 0.9)
		# where the line bends again soon after the corner (Gate 1), the far look would point the tail back at the terminal: look closer then
		var n0 := ways.along(c.x, c.y, 14.0)
		if not n.is_empty() and not n0.is_empty() and absf(wrapf(n.hdg - n0.hdg, -180.0, 180.0)) > 40: n = n0
		if not n.is_empty():
			var g := Vector2(sin(deg_to_rad(n.hdg)), -cos(deg_to_rad(n.hdg)))
			if World.paved(c.x - g.x * len * 0.6, c.y - g.y * len * 0.6): L.append(c - g * len * 1.15)
			else: L.append(c - f * len * 0.35)
	else: L.append(L[0] - f * len * 1.6)
	return L
## the first idea for the push back plan: on the taxi line behind the plane, nose the way the green line goes, a little past the corner
func _push_guess() -> Array:
	var h := deg_to_rad(Phys.attitude(s).x); var b := Vector2(-sin(h), cos(h)); var len: float = P.length; var wb: float = P.get("wheelbase", 6.0); var R := maxf(12.0, (wb if wb != 0 else 6.0) * 1.6); var me := Vector2(s.p[0], s.p[2])
	if not ways.path.is_empty():
		for go in [len * 1.6, len * 2.2, len * 1.1]:
			var n := ways.along(me.x + b.x * len, me.y + b.y * len, go)
			if n.is_empty(): continue
			var t := deg_to_rad(n.hdg); var g := Vector2(sin(t), -cos(t)); var c := b.x * g.y - b.y * g.x
			if absf(c) < 0.6: continue
			var k: float = ((n.x - me.x) * g.y - (n.z - me.y) * g.x) / c
			if k < len * 0.5 or k > len * 3.2: continue
			for m in [1.0, 0.7, 1.4]:
				var p: Vector2 = me + b * k - g * R * m
				if World.paved(p.x, p.y) and World.paved(p.x - g.x * len * 0.3, p.y - g.y * len * 0.3): return [p.x, p.y, t]
	var d := len * 1.5; return [me.x + b.x * d, me.y + b.y * d, h]
var no_tow := 0
## is anybody else moving my plane? a friend in a tug, hooked on to my nose wheel, or I myself from the tug
func _towed_by() -> void:
	var d = null
	for id in net.peers:
		var q = net.peers[id]
		if q.vh != null and q.vh[0] == 0 and int(q.vh[7]) == net.luck and not q.far: d = q
	if d != null and tug == null and Time.get_ticks_msec() > no_tow and s.wheels_down > 0 and Vector3(s.v[0], s.v[1], s.v[2]).length() < 1.5:
		tug = {"by": d.r, "v": 0.0, "pull": [0.0, 0.0]}; parked = false; inp.throttle = 0.0; _play("lock", 0.6, 0.8); say((d.n if d.n != "" else "A friend") + " has hooked a tug on to your plane")
	if tug != null and tug.has("by") and not tug.by is String: tug.pull = [-clampf(d.vh[4], -2.4, 3), clampf(d.vh[8], -1, 1)] if d != null else null
	if yard.pull() != null and yard.tug.hook.get("me", false) and tug == null: tug = {"by": "me", "v": 0.0}; parked = false; inp.throttle = 0.0
## friends whose planes stand still: a tug can hook on to them, a bridge can dock
func parked_friends() -> Array:
	var L := []
	for id in net.peers:
		var d = net.peers[id]
		if not d.far and d.rd == 0 and not d.down and Vector2(d.f[3], d.f[5]).length() < 3 and friends.others.has(id): L.append({"id": id, "r": d.r, "P": friends.others[id].P, "g": friends.others[id].model, "ok": true})
	return L
## the jet bridges: one at every gate of the island, and one at your own stand on a real airport
func _gates_of(S: Dictionary) -> Array:
	if not globe.on:
		var a: Dictionary = World.AIRPORTS[0]; var L := []; var h := atan2(a.dz, a.dx); var y0: float = _hall_at().origin.y
		if home_i != 0: return []
		for k in 7: var al := -30.0 + k * 110 + 19; L.append({"x": a.x + a.dx * al - a.dz * 394, "z": a.z + a.dz * al + a.dx * 394, "out": h, "ext": 16.6, "name": str(k + 1), "pier": 46.0 if absf(al - 300) < 270 else 0.0, "y0": y0})
		return L
	if not S.get("in", false) or P.kind != "airliner" or P.get("mil", false): return []
	var T = _hall_at()
	if T == null: return []
	# the bridge leads into the terminal when the plane's nose points at it. Otherwise there are steps, and a ride to the entrance
	var h2 := deg_to_rad(S.hdg); var f := Vector2(sin(h2), -cos(h2)); var n: float = P.length * 0.47 + 9; var x: float = S.x + f.x * n + f.y * 19; var z: float = S.z + f.y * n - f.x * 19; var I: Transform3D = T.affine_inverse(); var q := I * Vector3(x, T.origin.y, z); var d := I.basis * Vector3(f.x, 0, f.y); var t := q.z / maxf(0.2, -d.z); var u := q.x + d.x * t
	if -d.z < 0.93 or t < 1.5 or t > 95 or absf(u) > hall_T.L / 2 - 5 or absf(u - hall_T.well) < 5: return []
	return [{"x": x, "z": z, "out": atan2(-f.x, f.y), "ext": 16.6, "name": RegEx.create_from_string("^(Stand|Gate) ").sub(S.name, ""), "pier": t - 1, "y0": T.origin.y}]
var hall_T := {}      # the terminal here: its own numbers
func _hall_at():      # where the hall of this airport stands (its floor), or null
	if not globe.on: hall_T = {"L": 560.0, "D": 40.0, "well": 7.0}; return Airport.isle_at
	var best = null; var bd := 6000.0
	for b in globe.built.values():
		if b.get("term") == null or not b.has("hall"): continue
		var T: Transform3D = (b.hall as Node3D).global_transform.orthonormalized(); var d := Vector2(T.origin.x - s.p[0], T.origin.z - s.p[2]).length()
		if d < bd: bd = d; best = T; hall_T = b.term
	return best
## the steps, the bridge and the tug for where you parked
func _yard_tick(dt: float) -> void:
	yard.update(dt if screen == "fly" and not going else 0.0, inp.yaw); _towed_by(); yard_t -= dt
	if yard_t > 0 or going: return
	port.tick(); yard_t = 0.8; var still: bool = s.wheels_down > 0 and s.crashed == "" and Vector3(s.v[0], s.v[1], s.v[2]).length() < 0.4 and tug == null and yard.drive == null
	if not globe.on:
		var key := "isle%d %s" % [home_i, P.id]
		if yard_for is String and yard_for == key: return
		var S: Dictionary = stand if not stand.is_empty() else Stands.pick(World.AIRPORTS[home_i], home_i, P, func(_x: float, _z: float) -> bool: return true, 0.4)
		if S.is_empty(): yard.none()
		else: yard.at_stand(S, P, _gates_of(S))
		yard_for = key; rooms.gates(); return
	if yard_for is String: yard.none(); yard_for = null
	if not still or (yard_for is Array and Vector2(yard_for[0] - s.p[0], yard_for[1] - s.p[2]).length() < 14 and yard_for[2] == P.id): return
	for a in World.AIRPORTS:      # the terminal is still being built: wait for it
		if a.has("real") and a.real.get("term") != null and Vector2(a.x - s.p[0], a.z - s.p[2]).length() < 6000 and _hall_at() == null: return
	var h: float = Phys.attitude(s).x; var on := {}
	for a in World.AIRPORTS:
		if not a.has("real"): continue
		for t in a.real.get("stands", []): if Vector2(a.real.ox + t.x * a.real.sc - s.p[0], a.real.oz + t.z * a.real.sc - s.p[2]).length() < 34: on = t
	if on.is_empty() and not crew.on: return
	yard_for = [s.p[0], s.p[2], P.id]; var S2 := {"x": s.p[0], "z": s.p[2], "hdg": h, "name": str(on.name) if not on.is_empty() else "the apron", "in": not on.is_empty() and on.get("in", false) and absf(fposmod(h - on.hdg + 540, 360) - 180) < 26}
	yard.at_stand(S2, P, _gates_of(S2)); rooms.gates()
## a ride between the plane and the entrance, when they are far apart
func _shuttle() -> String:
	if not crew.on or crew.cab or yard.drive != null: return ""
	var T = _hall_at()
	if T == null: return ""
	var d := 1e9
	for v in [-5.0, hall_T.D + 5.0]: var q: Vector3 = T * Vector3(hall_T.well, 0, -v); d = minf(d, Vector2(q.x - crew.x, q.z - crew.z).length())
	var e := Vector2(crew.x - s.p[0], crew.z - s.p[2]).length()
	return "plane" if s.wheels_down > 0 and d < 26 and e > 110 and crew.y < T.origin.y - 2 else ("door" if d > 70 and d < 4000 and crew.y < T.origin.y - 2 else "")
func _bridge_step() -> Array:      # [the bridge, up?] whose foot or mouth you stand at
	if not crew.on or crew.cab or yard.drive != null: return []
	for b in yard.bridges:
		var g: Vector3 = b.part.base.position; var hi: bool = crew.y - World.height(crew.x, crew.z) > 2
		if not hi and Vector2(b.x + g.x - crew.x, b.z + g.z - crew.z).length() < 3.4: return [b, true]
		var q: Dictionary = yard.mouth(b)
		if hi and Vector2(q.X - crew.x, q.Z - crew.z).length() < 2.6: return [b, false]
	return []
func _bridge_go(q: Array) -> void:
	var b = q[0]; var o: Dictionary = yard.mouth(b); var c := cos(b.cy); var n := sin(b.cy)
	if q[1]: crew.put(Vector3(o.X - c * 0.3, b.y + b.yc, o.Z - n * 0.3))
	else: var X: float = o.X + c * 2.6; var Z: float = o.Z + n * 2.6; crew.put(Vector3(X, World.height(X, Z), Z))
func _ride_go(to: String) -> void:
	if to == "door":
		var T: Transform3D = _hall_at(); var p := T * Vector3(hall_T.well, 0, 8); crew.put(Vector3(p.x, World.height(p.x, p.z), p.z), T.basis.get_euler().y); return
	var h := deg_to_rad(Phys.attitude(s).x); var k: float = P.span / 2 + 6; crew.put(Vector3(s.p[0] - cos(h) * k, World.height(s.p[0], s.p[2]), s.p[2] - sin(h) * k), -h - PI / 2)
func _yard_buttons() -> void:
	var v = yard.near(crew.x, crew.z, crew.y) if crew.on and not crew.cab and yard.drive == null else null; var H1: Dictionary = H.b; var d = yard.drive; var hk = yard.hookable()
	H1.bVeh.visible = d != null or v != null
	if H1.bVeh.visible: H.txt("bVeh", "Step off" if d != null else "Drive the " + v.name)
	H1.bHook.visible = hk != null or (d != null and d == yard.tug and d.hook != null)
	if H1.bHook.visible: H.txt("bHook", "Hook on" if hk != null else "Unhook")
	var q := _bridge_step(); H1.bDown.visible = not q.is_empty()
	if not q.is_empty(): H.txt("bDown", "Go up to the bridge" if q[1] else "Go down")
	var k := _shuttle(); H1.bBus.visible = k != ""
	if k != "": H.txt("bBus", "Ride to the terminal" if k == "door" else "Ride to my plane")
	if d != null: H.txt("capL", "Drive")
func _push_back(way: Array = []) -> void:
	if tug != null: _untug("Tug away. Parking brake on"); return
	if s.wheels_down == 0 or Vector3(s.v[0], s.v[1], s.v[2]).length() > 1.2: say("Stop first"); return
	tug = {"L": way if way.size() > 1 else _push_line(), "i": 1, "v": 0.0, "lag": 0.0, "t": 0.0}; var far := 0.0
	for i in range(1, tug.L.size()): far += (tug.L[i] as Vector2).distance_to(tug.L[i - 1])
	tug.most = far / 0.45 + 30.0; pushed = true; parked = false; inp.brake = 0.0; inp.throttle = 0.0; yard.auto(true); _play("lock", 0.6, 0.8); say("Pushing back")
func _towing(dt: float) -> void:
	var a := deg_to_rad(Phys.attitude(s).x); var f := Vector2(sin(a), -cos(a)); var V: float = s.v[0] * f.x + s.v[2] * f.y; var me := Vector2(s.p[0], s.p[2])
	if inp.throttle > 0.12 or parked:
		var by = tug.get("by")
		if by == "me": yard.unhook()
		_untug("You let go of the tug" if by != null and by != "me" else "Tug away", false); no_tow = Time.get_ticks_msec() + 6000; return
	if tug.has("by"):      # somebody at the wheel of the tug: me, or a friend
		var w = yard.pull() if tug.by == "me" else tug.pull
		if w == null: _untug("Unhooked. Parking brake on"); return
		tug.v += clampf(w[0] - tug.v, -0.55 * dt, 0.7 * dt); var pu := clampf((tug.v - V) * 2.5, -1.2, 1.2) * dt; s.v[0] += f.x * pu; s.v[2] += f.y * pu; inp.yaw = w[1]; inp.pedal = 0.0; return
	# look a little ahead along the way back, and turn the nose wheel so that the tail goes there
	var L: Array = tug.L; var bd := 1e9; var bi: int = tug.i; var bt := 0.0
	for i in range(tug.i, mini(L.size(), tug.i + 4)):
		var p: Vector2 = L[i - 1]; var e: Vector2 = L[i] - p; var t := clampf((me - p).dot(e) / maxf(1e-9, e.length_squared()), 0, 1); var d := (p + e * t).distance_to(me)
		if d < bd - 1e-6: bd = d; bi = i; bt = t
	tug.i = bi; var left: float = -bt * (L[bi] as Vector2).distance_to(L[bi - 1])
	for i in range(bi, L.size()): left += (L[i] as Vector2).distance_to(L[i - 1])
	if left < 2.5 and absf(V) < 0.15 and tug.v < -0.2: tug.lag += dt
	tug.t = float(tug.get("t", 0.0)) + dt      # a tug that cannot get there does not push for ever
	if left < 0.5 or tug.lag > 4 or tug.t > float(tug.get("most", 240.0)):
		_untug("Push back done. Parking brake is on")
		if not bound.is_empty(): _taxi_to(bound)      # the green line again, from where the plane stands now
		return
	var wb: float = P.get("wheelbase", 6.0); var go := maxf(6.0, wb * 0.62); var i := bi; var t2 := bt; var g := Vector2.ZERO
	while true:
		var p: Vector2 = L[i - 1]; var q: Vector2 = L[i]; var l := maxf(1e-6, p.distance_to(q)); var r := l * (1 - t2)
		if go <= r or i == L.size() - 1: g = p + (q - p) * (t2 + go / l); break
		go -= r; i += 1; t2 = 0.0
	g -= me; var d2 := atan2(-f.x * g.y + f.y * g.x, -f.x * g.x - f.y * g.y)
	var steer := clampf(-atan(2 * wb * sin(d2) / maxf(1e-6, g.length())) / deg_to_rad(Phys.nose_angle(P, absf(V))), -1, 1); var want := -minf(2.9, sqrt(0.7 * maxf(0.0, left - 0.4)) + 0.25)
	tug.v += clampf(want - tug.v, -0.55 * dt, 0.7 * dt); var push := clampf((tug.v - V) * 2.5, -1.2, 1.2) * dt; s.v[0] += f.x * push; s.v[2] += f.y * push; inp.yaw = steer; inp.pedal = 0.0

## the camera picker: kinds of camera on the left, the cameras of that kind on the right. It stays open so you can try them.
func _open_cams() -> void:
	var mine := 0; var L := []; var R := []
	for i in Cameras.GROUPS.size():
		if (Cameras.GROUPS[i][1] as Array).has(cams.id): mine = i
	for i in Cameras.GROUPS.size():
		var g: Array = Cameras.GROUPS[i]; L.append([g[0], i == mine, func() -> void: cams.pick(g[1][0]); look = Vector2.ZERO; _open_cams()])
	for k in (Cameras.GROUPS[mine][1] as Array).filter(cams.fits): R.append([cams.name_of(k), k == cams.id, func() -> void: cams.pick(k); look = Vector2.ZERO; _open_cams()])
	H.open_cams("bCam", L, R)

# ---- fly with friends
const LINK := "https://tawsikul.github.io/Flight/#fly="
func _pals_status() -> String:
	var w: Array = []
	for d in net.peers.values(): w.append(d.n if d.n != "" else planes.get(d.plane, planes.c172).short)
	return ("With you: " + ", ".join(w) + ". Through a relay") if w.size() else ("Connected. Waiting for a friend" if net.online else ("Connecting" if net.code != "" else ""))
func _pals() -> void:
	var who := []
	for id in net.peers:
		var d: Dictionary = net.peers[id]; var h = ride.by_luck(d.rd) if d.rd else null; var o: Array = [ride.called(d), "in the main menu" if d.mn else ((("in your plane" if d.rd == net.luck else "in " + (h.n if h != null and h.n != "" else "another") + "'s plane")) if d.rd else planes.get(d.plane, planes.c172).name)]
		if d.mn: pass
		elif ride.on and d.r == ride.r: o.append_array(["Leave", "pals:leave"])
		elif d.rd == net.luck: o.append_array(["Take the controls" if ride.gave == d.r else "Give the controls", "pals:ctl"])
		elif not d.rd and (d.far or Vector2(d.f[0] - s.p[0], d.f[2] - s.p[2]).length() > 30000): o.append_array(["Go to them", "pals:go:" + id])
		elif not d.rd and not d.down: o.append_array(["Sit with them", "pals:sit:" + id])
		who.append(o)
	H.show_pals({"code": net.code, "name": pilot, "status": _pals_status(), "who": who})
func _sky(code: String) -> void:
	_save("sky", code)
	if code != "": net.join(code)
	else: net.leave()
	if H.pals.visible: _pals()
func _pals_tap(id: String) -> void:
	if id == "pals:start": _sky(Net.fresh())
	elif id == "pals:alone": _sky("")
	elif id == "pals:link": DisplayServer.clipboard_set(LINK + net.code); H.txt("pals:link", "Link copied")
	elif id == "pals:leave": H.hide_pals(); ride.leave()
	elif id == "pals:ctl": H.hide_pals(); ride.controls()
	elif id.begins_with("pals:sit:"): H.hide_pals(); ride.board(id.substr(9))
	elif id.begins_with("pals:go:"):
		H.hide_pals()
		if ride.on: ride.leave()
		if net.peers.has(id.substr(8)): visit_pal(net.peers[id.substr(8)])
	elif id.begins_with("pals:join:"):
		var c := Net.tidy(id.substr(10))
		if c.length() >= 4: _sky(c)
	elif id.begins_with("pals:name:"): pilot = Net.clean_name(id.substr(10)); _save("name", pilot)

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_G: _tap("bGear")
			KEY_T: if arms.fight.on: arms.fight.lock_next()
			KEY_E: if arms.fight.on: arms.shoot()
			KEY_Q: if arms.fight.on: arms.flare()
			KEY_L: watch_next()
			KEY_F: inp.flaps = clampi(int(inp.flaps) + 1, 0, P.flaps.size() - 1)
			KEY_V: inp.flaps = clampi(int(inp.flaps) - 1, 0, P.flaps.size() - 1)
			KEY_B: _tap("bPark")
			KEY_C: _tap("bNext")
			KEY_R: start()
			KEY_X: _tap("bRev")
			KEY_M, KEY_ESCAPE: _show("fly" if screen == "sheet" else "sheet") if screen != "home" else null
	if e is InputEventScreenTouch:
		if e.pressed and (H.menu.visible or H.pals.visible) and screen != "home" and not (H.menu_for != "" and H.b.has(H.menu_for) and H.b[H.menu_for] is Control and H.b[H.menu_for].get_global_rect().has_point(e.position)): H.shut_menu(); if H.pals.visible and not H.pals.get_global_rect().has_point(e.position): H.hide_pals()
		# a finger on the open picture swings the camera round the plane
		if e.pressed and look_touch < 0 and not H.over_ui(e.position):
			look_touch = e.index
			if view == "pilot" and pit != null and pit.ok and screen == "fly": _pit_down(e)
		elif not e.pressed and e.index == look_touch:
			look_touch = -1
			if grab_i == e.index and pit != null: _pit_up()
	elif e is InputEventScreenDrag and e.index == look_touch and screen == "fly":
		if grab_i == e.index and pit != null and _pit_drag(e): return
		look.x = wrapf(look.x + e.relative.x * 0.006, -PI, PI); look.y = clampf(look.y + e.relative.y * 0.005, -1.2, 1.2)

## name tags (place() in game.js): friends, and the two airports
func _tags() -> void:
	var out := []; var vp := H.size
	var one := func(p: Vector3, text: String, min_d: float, player: bool) -> void:
		var d := p.distance_to(cam.global_position)
		if d < min_d or cam.is_position_behind(p): return
		var sp := cam.unproject_position(p)      # already in the screen points of the buttons: dividing by the screen's scale again put the names up in the sky on an iPad
		if sp.x < -0.025 * vp.x or sp.x > 1.025 * vp.x or sp.y < -0.025 * vp.y or sp.y > 1.025 * vp.y: return
		out.append([sp, text + " " + _km(d), player])
	if screen != "home":
		for id in friends.others:
			var o: Dictionary = friends.others[id]
			if o.model.visible and not (arms.fight.on and arms.fight.visible) and id != watch: one.call(o.model.position + Vector3(0, 6, 0), o.name, 60.0, true)
		if arms.R != null and Arms.LOAD.has(P.id) and not globe.on and arms.T == null: one.call(Vector3(arms.R.x, arms.R.y + 40, arms.R.z), "Range", 2500.0, false)
		for q in flock.tags(): one.call(q[0], q[1], 60.0, true)
		for a in World.AIRPORTS: one.call(Vector3(a.x, a.elev + 30, a.z), a.name, 2500.0, false)
	H.set_tags(out)

func _crashed() -> void:
	H.over.visible = true; H.txt("overT", s.crashed); _play("crash", 1.0)

static func _share(v: float, a: String, b: String) -> String:
	var n := roundi(absf(v) * 100); return "%d%% %s" % [n, a if v > 0 else b] if n else "0%"
static func _km(d: float) -> String: return "%d m" % (roundi(d / 10) * 10) if d < 950 else "%.1f km" % (d / 1000.0)
static func _thousands(n: int) -> String:
	var t := str(absi(n)); var out := ""
	while t.length() > 3: out = "," + t.right(3) + out; t = t.left(t.length() - 3)
	return ("-" if n < 0 else "") + t + out

# ---- how much the picture costs (LEVELS in gfx.js). Low and Medium are kept light for phones. Every level starts at its own
# sharpness and gives some of it up when the device cannot keep its frames, then takes it back when it can.
const GFX := {"high": {"name": "High", "note": "Best picture, for iPad and PC", "top": 1.0, "min": 0.7, "msaa": Viewport.MSAA_4X, "shadow": 4, "trees": 1.0},
	"medium": {"name": "Medium", "note": "Lighter, for phones", "top": 0.85, "min": 0.6, "msaa": Viewport.MSAA_2X, "shadow": 2, "trees": 0.6},
	"low": {"name": "Low", "note": "Lightest, for older phones", "top": 0.66, "min": 0.5, "msaa": Viewport.MSAA_DISABLED, "shadow": 0, "trees": 0.3}}
var gfx := "high"; var gfx_scale := 1.0; var gfx_t := 0.0; var gfx_n := 0; var gfx_ok := 0
func _set_gfx(id: String, keep := true) -> void:
	gfx = id if GFX.has(id) else "high"; var L: Dictionary = GFX[gfx]; var vp := get_viewport(); gfx_scale = L.top; vp.scaling_3d_scale = gfx_scale; vp.msaa_3d = L.msaa; gfx_t = Time.get_ticks_msec() / 1000.0 + 4.0; gfx_ok = 0
	world.shadows = L.shadow > 0; world.sun.shadow_enabled = world.shadows
	# a little glow round what is brighter than white: flames, lamps at night, the sun on metal (the "b" picture of the browser game's film pass)
	var en: Environment = world.env; en.glow_enabled = not world.compat and gfx != "low"; en.glow_intensity = 0.55; en.glow_strength = 1.0; en.glow_bloom = 0.0; en.glow_hdr_threshold = 1.0; en.glow_hdr_scale = 2.0; en.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	if L.shadow > 0: world.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if L.shadow == 4 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	forest.set_density(L.trees)
	if grass: grass.build(gfx)
	if keep: _save("gfx", gfx)
	if H: H.txt("tGfx", str(L.name).to_lower())
func _gfx_menu(at: String) -> void:
	var L := []; var vs := get_viewport().get_visible_rect().size * get_window().content_scale_factor * gfx_scale
	for id in GFX:
		var q: Dictionary = GFX[id]; L.append([q.name, ("Now %d x %d, %d frames a second" % [roundi(vs.x), roundi(vs.y), roundi(Engine.get_frames_per_second())]) if id == gfx else q.note, id == gfx, func() -> void: _set_gfx(id)])
	H.open_menu(at, L)
## too slow: a little less sharp. Fast again for a while: a little sharper
func _gfx_pace() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - gfx_t < 2.0: return
	var fps := Engine.get_frames_per_second(); gfx_t = now; var want := minf(60.0, DisplayServer.screen_get_refresh_rate() if DisplayServer.screen_get_refresh_rate() > 1 else 60.0); var L: Dictionary = GFX[gfx]
	if fps < want * 0.82 and gfx_scale > L.min: gfx_scale = maxf(L.min, gfx_scale - 0.08); gfx_ok = 0; get_viewport().scaling_3d_scale = gfx_scale
	elif fps > want * 0.95:
		gfx_ok += 1
		if gfx_ok >= 5 and gfx_scale < L.top: gfx_scale = minf(L.top, gfx_scale + 0.04); gfx_ok = 2; get_viewport().scaling_3d_scale = gfx_scale
	else: gfx_ok = 0

static func _gap(a: int, b: int) -> String: return "Round and back" if a == b else "13 km"      # the two airports of the island (gap in game.js)
# ---- what the radio needs to know about the flight (the x of makeAtc in game.js)
func _start_end() -> Dictionary:
	var L := Nav.ends_of(World.AIRPORTS[home_i]); var E: Dictionary = nav.best(L, 0, 0, false)
	for e in L:
		if e.name == want_rw: E = e
	return E
func atc_phase() -> String:
	var a := Phys.attitude(s)
	if s.wheels_down > 0:
		var rw = _on_runway(a.x)
		if after: return "landed"
		if rw != null and absf(rw.off) < 40: return "line"
		if not stand.is_empty() and not rolled and not pushed: return "gate" if stand.get("in", false) else "stand"
		return "taxi"
	var d = nav.dev() if nav.end() != null else null
	return "climb" if went_up else ("final" if (d != null and d.dist < 14000 and absf(d.facing) < 60) else "fly")
func atc_rw_out() -> String:
	var r = _on_runway(Phys.attitude(s).x) if s.wheels_down > 0 else null
	return str(r.q.name) if r != null else str(_start_end().get("name", "36"))
func atc_rw_in() -> String:
	var q = nav.end(); return str(q.name) if q != null else str(_start_end().get("name", "36"))
## somebody else stands or rolls on a runway
func atc_busy_runway() -> bool:
	for id in net.peers:
		var d: Dictionary = net.peers[id]
		if d.far or d.rd != 0 or d.f[1] - World.height(d.f[0], d.f[2]) > 12: continue
		for ai in mini(3, World.AIRPORTS.size()):
			for q in Nav.ends_of(World.AIRPORTS[ai]):
				var x: float = d.f[0] - q.x; var z: float = d.f[2] - q.z; var al: float = x * q.dx + z * q.dz
				if al > 0 and al < q.len and absf(z * q.dx - x * q.dz) < q.wid / 2 + 3: return true
	return false
## the friend who works in the tower, or null
func atc_tower_man():
	for id in net.peers:
		if net.peers[id].get("tw", false) and not net.peers[id].far: return net.peers[id]
	return null
func atc_has_wash() -> bool: return port.wash != null
func atc_did(k: String) -> void:
	if k == "push" and not stand.is_empty() and s.wheels_down > 0 and Vector2(s.p[0] - stand.x, s.p[2] - stand.z).length() < 30 and tug == null: H.big.show_map("push", _me_now(), _pals_now(), H.mini_on)
	if k == "taxi" and not after: _taxi_to(_start_end())
	if k == "wash" and port.wash != null: _taxi_to({"x": port.wash.x, "z": port.wash.z, "a": World.AIRPORTS[0], "name": "the wash bay"})
func _tank_text() -> String: return "%d%%, real" % ceili(sys.low(P) * 100) if sys.tank.real else "never runs out"
# ---- what the plane is doing right now, for the co-pilot (onRunway, look2 in game.js). Ten times a second
func _on_runway(h: float):
	var b = null; var bd := 1e9; var bi := 0
	for ai in mini(3, World.AIRPORTS.size()):
		for q in Nav.ends_of(World.AIRPORTS[ai]):
			var x: float = s.p[0] - q.x; var z: float = s.p[2] - q.z; var al: float = x * q.dx + z * q.dz; var ac: float = absf(z * q.dx - x * q.dz); var off := absf(fposmod(h - q.hdg + 540, 360.0) - 180)
			if al > -40 and al < q.len + 40 and ac < q.wid / 2 + 4 and off < bd: bd = off; b = q; bi = ai
	return null if b == null else {"q": b, "off": fposmod(h - b.hdg + 540, 360.0) - 180, "ai": bi}
func _look2(a: Vector3, kt: int, vs: int, agl: float) -> void:
	if screen != "fly" or s == null: return
	if flock.J != null or arms.T != null: H.guide_paint({}); return      # the leader or the tanker tells you what to do
	const dt := 0.1
	var low: float = float(P.wheels[1].r[1]) if P.wheels.size() > 1 else 0.0; var ft := maxf(0.0, (agl + low) * FT); var ground: bool = s.wheels_down > 0; var gk := Vector2(s.v[0], s.v[2]).length() * KT; var i: int = inp.flaps
	if not ground:
		up_t += dt
		if not went_up and up_t > 0.3 and up_t < 6 and ft < 400 and vs > 150: went_up = true
		if ft > 2600 or (vs < -350 and ft > 500 and up_t > 25): went_up = false
		if up_t > 3:
			after = true
			if not bound.is_empty(): bound = {}; ways.hide_line()
			if ft > 200: stand = {}
		flown0 = true
	else:
		if up_t > 3: went_up = false
		up_t = 0.0; flown0 = false
	if i < g_flap_was: flap_t = 14.0; oops["flaps"] = maxi(int(oops.get("flaps", 0)), g_flap_was)
	elif flap_t > 0 and guide.card == null:
		flap_t -= dt
		if flap_t <= 0: oops["flaps"] = 0
	if i >= int(oops.get("flaps", 0)) and guide.card == null: oops["flaps"] = 0
	g_flap_was = i
	var bad := {"cutL": sys.cutL > 0, "cutR": sys.cutR > 0, "mags": sys.mags < 1, "mix": sys.mixture < 0.12}
	for k in bad: oops[k] = (oops.get(k, false) or bad[k]) if guide.card != null else bad[k]
	var rw = _on_runway(a.x) if ground else null; var d = nav.dev() if nav.end() != null else null; var run: bool = sys.want_run(P) > 0.99 and sys.run > 0.9; var big: bool = P.kind == "airliner"; var near: float = {"airliner": 32000.0, "prop": 9500.0, "fighter": 26000.0}[P.kind]
	var final: bool = d != null and not ground and d.t > -d.q.len and d.dist < 13000 and absf(d.facing) < 45 and absf(d.loc) < 6 and not went_up
	# landed and slow: the green line to a free stand
	if ground and s.air_t < 0.1 and after and rw != null and gk < 45 and bound.is_empty() and tug == null:
		var st := Stands.pick(World.AIRPORTS[rw.ai], rw.ai, P, func(x: float, z: float) -> bool: return not _taken(x, z, P.span / 2 + 35), 0.0)
		if not st.is_empty(): st["ai"] = rw.ai; _taxi_to(st); stand = st; pushed = false
	if not bound.is_empty() and ground and not ways.path.is_empty() and tug == null:      # far off the line: draw it again from here
		var w := ways.along(s.p[0], s.p[2]); off_line = off_line + dt if (not w.is_empty() and w.d > 70 and gk > 3) else 0.0
		if off_line > 3: off_line = 0.0; _taxi_to(bound)
	still_t = still_t + dt if (ground and gk < 1) else 0.0; var at_stand: bool = after and not stand.is_empty() and Vector2(s.p[0] - stand.x, s.p[2] - stand.z).length() < 30
	if tug != null: pushed = true
	elif ground and gk > 6: rolled = true
	# parked with the engines off for a while: ready for the next flight
	if at_stand and gk < 1 and sys.run < 0.05:
		down1 += dt
		if down1 > 9:
			var off := absf(fposmod(a.x - stand.hdg + 540, 360.0) - 180); stand["in"] = off < 90 if stand.get("in", false) else off > 90; after = false; pushed = false; rolled = false; down1 = 0.0
			var E: Dictionary = nav.best(Nav.ends_of(World.AIRPORTS[home_i]), 0, 0, false); _taxi_to(E)
	else: down1 = 0.0
	var phase := ""
	if ground:
		if after: phase = "landed" if gk > 35 else ("stop" if ((at_stand and gk < 6) or (still_t > 6 and rw == null)) else "taxi")
		elif rw != null and absf(rw.off) < 40: phase = "roll" if gk > 30 else "line"
		else: phase = "park" if ((not stand.is_empty() and not rolled) or tug != null) else "taxi"
	elif went_up: phase = "climb"
	elif final and ft < 130: phase = "flare"
	elif d != null and d.dist < near and (s.p[1] - d.q.elev[d.q.e]) < near * 0.075 + 250 and ((nav.to_go(d.t, d.v) < near * 0.38) if sys.ap.nav else (d.t > -300 and absf(d.facing) < 100)): phase = "approach"
	else: phase = "cruise"
	if phase == "roll" and not ways.path.is_empty(): ways.hide_line()
	var f: float = s.flap if P.autoFlap else float(P.flaps[i][1]); var tf: int = P.takeoffFlap; var V := func(x: float) -> float: return nav.slowest(x) * KT
	var view := guide.update({"P": P, "kind": "fighter" if P.get("mil", false) else P.kind, "sys": sys, "ap": sys.ap, "was": oops, "ground": ground or up_t < 0.35, "kt": kt, "vs": vs, "agl": ft, "paved": World.paved(s.p[0], s.p[2]), "wreck": s.crashed != "" or s.belly,
		"run": sys.run, "runs": run, "alt": s.p[1] * FT, "thr": inp.throttle, "rev": inp.rev, "chute": s.chute, "brake": parked, "flaps": i, "wasFlaps": int(oops.get("flaps", 0)), "flapsOkTo": P.autoFlap or absi(i - tf) <= (1 if tf else 0), "spoilers": inp.spoilers,
		"gearDown": inp.gear != 0 or P.fixedGear, "gear": s.gear, "trim": inp.trim, "mach": s.mach, "stall": s.stall > 0.35, "bank": a.z, "gk": gk, "vr": P.vRotate * KT, "vapp": P.vApp * KT, "vmin": V.call(f), "vclean": V.call(0.0) * (1.24 if big else 1.3),
		"vfe": 268 - 86 * f if big else ((110.0 if f < 0.5 else 85.0) if P.kind == "prop" else 400.0), "vlo": 270.0 if big else 300.0, "climbing": went_up or (vs > 300 and inp.throttle > 0.6), "final": final, "phase": phase, "nosein": stand.get("in", false), "pushed": pushed, "tug": tug != null,
		"rw": str(bound.name) if (bound.has("name") and bound.has("len")) else (str(rw.q.name) if rw != null else ""), "off": float(rw.off) if rw != null else 0.0, "after": after, "toStand": after and not ways.path.is_empty(), "dest": nav.long_name(), "land": str(d.q.name) if d != null else "",
		"km": roundi(maxf(nav.far(), 0.0) / 1000.0), "left": float(d.dist) if d != null else 0.0, "gs": float(d.gs) if (d != null and d.t > 800) else 0.0}, dt)
	H.guide_paint(view)
func _me_now() -> Dictionary: return {"x": s.p[0], "z": s.p[2], "h": deg_to_rad(Phys.attitude(s).x), "P": P, "air": s.wheels_down == 0, "agl": maxf(1.0, s.p[1] - World.height(s.p[0], s.p[2])), "v": Vector2(s.v[0], s.v[2]).length()}
func _pals_now() -> Array:
	var pl: Array = []
	if net == null: return pl
	for id in friends.others:
		var o: Dictionary = friends.others[id]; var d: Dictionary = net.peers.get(id, {})
		if o.model.visible and not d.is_empty(): var q: Array = d.f; pl.append({"x": o.model.position.x, "z": o.model.position.z, "h": atan2(-2 * (q[6] * q[8] + q[9] * q[7]), -(1 - 2 * (q[6] * q[6] + q[7] * q[7]))), "P": o.P, "name": d.n})
	return pl
func _hud(dt: float) -> void:
	H.tick(dt); H.power(maxf(inp.throttle, inp.rev), inp.rev > 0)
	if H.mini_box.visible or H.big.open != "":
		var pl := _pals_now(); var me := _me_now(); var rt: Array = nav.drawn() if (not nav.dest.is_empty() and s.wheels_down == 0) else []
		if H.mini_box.visible: H.mini.route = rt; H.mini.way = ways.path; H.mini.feed(me, pl, dt)
		H.big.cv.way = ways.path if H.big.open != "push" else []; H.big.feed(me, pl, rt)
	if screen == "home":      # the camera walks slowly round the parked plane
		cam_t += dt; look.x = wrapf(0.9 + cam_t * 0.05, -PI, PI); look.y = 0.05
	hud_t -= dt
	if hud_t > 0: return
	hud_t = 0.1
	var a := Phys.attitude(s); var kt := roundi(s.ias * KT); var alt := roundi(s.p[1] * FT / 10.0) * 10; var vs := roundi(s.v[1] * FT * 60 / 50.0) * 50; var agl: float = s.p[1] - World.height(s.p[0], s.p[2])
	var fighter: bool = P.get("kind", "") == "fighter" or P.get("reheat", false)
	H.txt("vSpd", "%d kt" % kt); H.txt("vTas", _thousands(roundi(s.mach * Phys.air(s.p[1])[2] * KT)) + " kt" + ("  M%.2f" % s.mach if s.mach > 0.5 else "")); H.txt("vAlt", _thousands(alt) + " ft"); H.txt("vHdg", "%03d°" % (roundi(a.x) % 360)); H.txt("vVs", ("+" if vs > 0 else "") + str(vs))
	H.txt("vPwr", "REV %d%%" % roundi(s.rev * 100) if s.rev > 0.02 else "%d%%" % roundi(s.thr * 100) + ((" reheat" if P.get("reheat", false) else " AB") if s.burner > 0.05 and fighter else ""))
	H.txt("vFuel", "%d%%" % ceili(sys.low(P) * 100) if sys.tank.real else "free"); H.txt("tTank", _tank_text()); H.txt("vG", "%.1f" % (1.0 if s.wheels_down > 0 else s.g)); var port: Dictionary = World.AIRPORTS[home_i]; var nq = nav.end() if not nav.dest.is_empty() else null; H.txt("vRwy", _km(nav.far() if nq != null else Vector2(s.p[0] - port.x, s.p[2] - port.z).length())); H.txt("nRwy", "To " + nav.long_name() if nq != null else "To runway")
	H.txt("tGear", "fixed" if P.fixedGear else ("down" if s.gear > 0.95 else ("up" if s.gear < 0.05 else "moving"))); H.b.bGear.off = P.fixedGear
	H.txt("tFlap", "auto" if P.get("autoFlap", false) else str(P.flaps[inp.flaps][0]).to_lower()); H.b.bFlap.off = P.get("autoFlap", false)
	H.txt("tSpoil", "none" if not P.spoilers else ["off", "flight", "armed"][inp.spoilers]); H.b.bSpoil.off = not P.spoilers
	H.txt("tTrim", "auto" if P.fbw else ("+" if inp.trim > 0 else "") + "%d%%" % roundi(inp.trim * 100)); H.b.bTrim.off = P.fbw
	H.txt("tPark", "on" if parked else "off"); H.b.bPark.on = parked; H.txt("tPlane", P.short); H.txt("tCam", cams.name_of(cams.id)); H.txt("tNext", cams.peek(1)); H.txt("tSound", "off" if muted else "on")
	var afoot: bool = crew.on; var can_out: bool = crew.why() == ""; H.stL.set_power(-1.0 if afoot or inside.on else inp.throttle)
	for id in ["bEng", "bGear", "bSpoil", "bTrim", "bFlap", "bPark", "bAP"]: H.b[id].visible = not afoot
	H.pw.visible = not afoot and screen == "fly"; H.b.bOut.visible = crew.near() if afoot else can_out and not inside.on; H.txt("bOut", "Get in" if afoot else "Get out"); H.b.bSeat.visible = view == "pilot" and not afoot and not inside.on and cams.seats().size() > 1; H.b.bLit.visible = view == "pilot" and not afoot; H.txt("tLit", "all on" if sys.dome > 0.15 else ("panel" if sys.flood > 0.05 else "off"))
	ride.look_after(); var by: String = ride.beside() if afoot and not crew.near() else ""; var L3: Array = ride.company() if not ride.on else []
	if by != "": H.b.bOut.visible = true; H.txt("bOut", "Get in with " + ride.called(net.peers[by]))
	if ride.on: H.b.bOut.visible = not inside.on; H.txt("bOut", "Leave the plane" if crew.why() != "" else "Get out")
	H.b.bCdu.visible = H.b.bLit.visible and airliner()
	if H.b.bCdu.visible: H.b.bCdu.on = cdubox.visible
	if cdubox.visible and (screen != "fly" or not airliner()): cdubox.toggle(false)
	H.b.bCtl.visible = screen == "fly" and not afoot and (ride.on or not L3.is_empty())
	if H.b.bCtl.visible: H.txt("bCtl", ("Hand the controls back" if ride.have else "Ask for the controls") if ride.on else ("Take the controls" if ride.gave else "Give " + ride.called(L3[0]) + " the controls"))
	H.b.bText.visible = net.peers.size() > 0 and screen == "fly"; H.b.bTalk.visible = H.b.bText.visible; lines.tick(); nose.hud()
	inside.buttons(func(id: String, on: bool, text: String) -> void:
		H.b[id].visible = on and screen == "fly"
		if on and text != "": H.txt(id, text))
	self.port.buttons(func(id: String, on: bool, text: String) -> void:
		H.b[id].visible = on and screen == "fly"
		if on and text != "": H.txt(id, text))
	if afoot or inside.on: H.txt("capL", "Walk / run" if afoot or inside.stand else "Lean"); H.txt("capR", "Look")
	else: H.txt("capL", ("Reverse %d%%" % roundi(inp.rev * 100) if inp.rev > 0 else "Power %d%%" % roundi(inp.throttle * 100)) + "\u2002 Rudder " + _share(inp.yaw, "R", "L")); H.txt("capR", "Roll " + _share(inp.roll, "R", "L") + "\u2002 Pitch " + _share(inp.pitch, "up", "down"))
	_yard_buttons()
	for w in [flock, arms]: w.buttons(func(id: String, on: bool, text: String) -> void:
		H.b[id].visible = on and (not afoot or id == "bFill" or id == "bLoad")
		if on and text != "": H.txt(id, text))
	var eyes := _can_watch(); H.b.bEye.visible = screen == "fly" and not eyes.is_empty() and not inside.on; H.b.bEye.on = watch != ""; H.txt("tEye", ("on " + str(_watched().get("name", "a friend"))) if watch != "" else "on a friend")
	H.b.bMusic.visible = screen == "fly" and not afoot and not (arms.fight.on and H.size.x < 1000); H.b.bMusic.on = music.on; H.txt("tMusic", ("on, slowed" if music.slowed else "on") if music.on else ("off" if music.has() else "pick a song"))
	H.b.bRev.visible = P.get("reverse", 0) > 0 and not afoot; H.b.bPed.visible = not afoot; H.b.bRev.on = inp.rev > 0
	H.txt("tAP", sys.ap_text()); H.b.bAP.on = sys.ap.on; H.ap_draw(sys.ap, nav)
	H.txt("tEng", sys.text(P)); H.b.bEng.on = sys.want_run(P) < 0.99
	H.txt("tGuide", "on" if guide.on else "off"); _look2(a, kt, vs, agl)
	H.b.bPush.visible = s.wheels_down > 0 and (tug != null or (_at_stand() and not pushed)); H.txt("bPush", "Stop the tug" if tug != null else "Push back")
	var n := net.peers.size(); H.txt("tNet", ("%d friends" % n if n > 1 else "1 friend") if n else ("waiting" if net.online else ("joining" if net.code != "" else "solo")))
	H.txt("hNetT", ("%d friends here" % n if n > 1 else "1 friend here") if n else ("waiting" if net.code != "" else "solo")); H.txt("nav", "%d players in the sky" % (n + 1) if n else "")
	var low: bool = not P.fixedGear and not inp.gear and agl < 250 and s.v[1] < -1 and s.wheels_down == 0
	H.txt("warn", "Stall: push the nose down" if s.stall > 0.35 and not s.cobra > 0 else ("Wheels are up" if low else ("Wheels are up: sliding on the belly" if s.belly and s.scrape > 1 and s.crashed == "" else "")))
	for id in ["nav", "warn"]: H.t[id].visible = screen == "fly" and H.t[id].text != ""
	if H.pals.visible: H.txt("palsSt", _pals_status())
	if screen == "fly" and shot_at < 0: _gfx_pace()
	var now_s := Time.get_ticks_msec() / 1000.0      # the frame counter at the top: pictures in the last second, and the slowest single one
	if now_s - fps_t >= 0.5: fps_t = now_s; H.b.fps.visible = true; H.txt("fps", "%d FPS  low %d" % [roundi(Engine.get_frames_per_second()), roundi(1.0 / maxf(fps_worst, 0.001))]); fps_worst = 0.0

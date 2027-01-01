extends Control
## The first thing that runs. It looks for a newer version of the game on the internet, fetches only the parts that changed,
## and then starts the game. Nothing of the game itself is used here, so all of it can be replaced by an update.

const SHELL := 1                 # what this installed app can load; a manifest that asks for more needs a newly installed app
const BASE := "https://github.com/tawsikul/Flight/releases/download/godot-latest/"
var base := BASE
var say: Label
var sub: Label
var built := {}
var plat := ""

func _ready() -> void:
	# one screen point is one point of the browser game, whatever the screen's own dots are (the game does the same)
	var w := get_window(); var k := 1.0
	if OS.has_feature("web"): k = maxf(1.0, DisplayServer.screen_get_scale())
	elif OS.has_feature("ios") or OS.has_feature("android"): k = maxf(1.0, DisplayServer.screen_get_scale())
	else: k = maxf(1.0, roundf(DisplayServer.screen_get_dpi() / 96.0 * 4) / 4)
	w.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED; w.content_scale_factor = k
	_screen()
	plat = "ios" if OS.has_feature("ios") else ("android" if OS.has_feature("android") else ("windows" if OS.has_feature("windows") else ("linux" if OS.has_feature("linux") and OS.has_feature("template") else "")))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("base="): base = a.substr(5)
	if FileAccess.file_exists("res://build.json"): built = JSON.parse_string(FileAccess.get_file_as_string("res://build.json"))
	if OS.has_feature("web") and not built.has("whole"):
		if not await _web(): return
	await _update()
	await get_tree().process_frame
	if Engine.has_meta("parts"): get_tree().current_scene = null; visible = false      # the web page: this one stays, it fetches more parts later
	get_tree().change_scene_to_file("res://main.tscn")

func _screen() -> void:
	# the same waiting screen as the browser game: sky above, land below
	var g := Gradient.new(); g.offsets = PackedFloat32Array([0.0, 0.62, 0.622, 1.0]); g.colors = PackedColorArray([Color("5d8fc0"), Color("bcd6ea"), Color("4d6a45"), Color("33472f")])
	var gt := GradientTexture2D.new(); gt.gradient = g; gt.fill_from = Vector2(0, 0); gt.fill_to = Vector2(0, 1); gt.width = 8; gt.height = 512
	var bg := TextureRect.new(); bg.texture = gt; bg.stretch_mode = TextureRect.STRETCH_SCALE; bg.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(bg)
	var v := VBoxContainer.new(); v.set_anchors_preset(Control.PRESET_FULL_RECT); v.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_theme_constant_override("separation", 10); add_child(v)
	var b := Label.new(); b.text = "Getting ready to fly"; b.add_theme_font_size_override("font_size", 34); b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(b)
	say = Label.new(); say.text = "Loading"; say.add_theme_font_size_override("font_size", 18); say.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(say)
	sub = Label.new(); sub.text = "Aircraft and airport models: the FlightGear project (GPL 2). Trees: EZ-Tree (MIT). Full list in CREDITS.md"; sub.add_theme_font_size_override("font_size", 13); sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.anchor_left = 0; sub.anchor_right = 1; sub.anchor_top = 1; sub.anchor_bottom = 1; sub.offset_top = -34; sub.offset_bottom = -14; add_child(sub)
	if ResourceLoader.exists("res://ui/font/barlow-700.woff2"):
		b.add_theme_font_override("font", load("res://ui/font/barlow-700.woff2")); say.add_theme_font_override("font", load("res://ui/font/barlow-600.woff2")); sub.add_theme_font_override("font", load("res://ui/font/barlow-500.woff2"))
	for l in [b, say, sub]: l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.45)); l.add_theme_constant_override("shadow_offset_y", 1)

func _fetch(url: String, to_file := "", timeout := 10.0) -> Array:
	var h := HTTPRequest.new(); h.timeout = timeout; h.use_threads = true; h.max_redirects = 8; add_child(h)
	if to_file != "": h.download_file = to_file
	if h.request(url) != OK: h.queue_free(); return [false, PackedByteArray()]
	var name0 := say.text
	while h.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED or h.get_downloaded_bytes() == 0:
		if to_file != "" and h.get_body_size() > 0: say.text = "%s, %d%%" % [name0, int(100.0 * h.get_downloaded_bytes() / h.get_body_size())]
		var done = await _first([h.request_completed, get_tree().create_timer(0.25).timeout])
		if done is Array and done.size() == 4:
			h.queue_free(); return [done[0] == HTTPRequest.RESULT_SUCCESS and done[1] == 200, done[3]]
	h.queue_free(); return [false, PackedByteArray()]

## waits for whichever comes first; gives the arguments of request_completed, or null for the timer
func _first(sigs: Array) -> Variant:
	var box := [null, false]
	var a := func(r = null, c = null, hd = null, body = null) -> void:
		if not box[1]: box[1] = true; box[0] = [r, c, hd, body] if c != null else null
	(sigs[0] as Signal).connect(a, CONNECT_ONE_SHOT); (sigs[1] as Signal).connect(a, CONNECT_ONE_SHOT)
	while not box[1]: await get_tree().process_frame
	return box[0]

func _parts(man: Dictionary) -> Array:
	var mine: Dictionary = built.get("groups", {}); var out: Array = []
	for g in man.get("order", []):
		var e: Dictionary = man.groups.get(g, {}); var h: String = e.get("hash", "")
		if h == "" or mine.get(g, "") == h: continue                 # this part is already inside the installed app
		out.append([g, "%s-%s-%s.pck" % [g, plat, h], int(e.get("size", {}).get(plat, 0))])
	return out

func _size(path: String) -> int:
	var f := FileAccess.open(path, FileAccess.READ)
	return f.get_length() if f else -1

func _get_parts(man: Dictionary, fetch: bool) -> bool:
	var todo := _parts(man); var n := 0; var need := 0
	for t in todo:
		if not FileAccess.file_exists("user://packs/" + t[1]): need += 1
	for t in todo:
		var path: String = "user://packs/" + t[1]
		if FileAccess.file_exists(path): continue
		if not fetch: return false
		n += 1; say.text = "Getting the update, part %d of %d" % [n, need]
		var r2 := await _fetch(base + t[1], path + ".part", 900.0)
		if not r2[0] or (t[2] > 0 and _size(path + ".part") != t[2]):
			DirAccess.remove_absolute(path + ".part"); sub.text = "The update could not be fetched now. Flying the version that is here."; return false
		DirAccess.rename_absolute(path + ".part", path)
	return true

func _clean(man: Dictionary) -> void:
	var keep := {}
	for t in _parts(man): keep[t[1]] = true
	var d := DirAccess.open("user://packs")
	if d:
		for f in d.get_files():
			if not keep.has(f): d.remove(f)

func _update() -> void:
	if plat == "" or OS.has_feature("web") or OS.get_cmdline_user_args().has("noupdate"): return
	DirAccess.make_dir_recursive_absolute("user://packs")
	var cfg := ConfigFile.new(); cfg.load("user://boot.cfg")
	# an update that made the game stop at the start is left out the next time
	var tries: int = cfg.get_value("boot", "tries", 0); var skip := tries >= 2
	cfg.set_value("boot", "tries", tries + 1); cfg.save("user://boot.cfg")
	var old: Dictionary = cfg.get_value("boot", "manifest", {}); var man := {}
	if not skip:
		say.text = "Looking for updates"
		var r := await _fetch(base + "manifest.json?t=%d" % int(Time.get_unix_time_from_system()), "", 8.0)
		if r[0]:
			var j = JSON.parse_string((r[1] as PackedByteArray).get_string_from_utf8())
			if j is Dictionary and j.has("groups") and j.has("order"): man = j
	else:
		sub.text = "The last update did not start, so this is the version that was installed. It will be tried again next time."
		cfg.set_value("boot", "tries", 0); cfg.save("user://boot.cfg"); return
	if not man.is_empty() and int(man.get("shell", 1)) > SHELL:
		sub.text = "A newer app is out. This one still runs, but please install the new one to get everything."; man = {}
	# the newest list first; if a part of it cannot be fetched now, the last update that did arrive whole is used
	if not man.is_empty() and await _get_parts(man, true):
		cfg.set_value("boot", "manifest", man); cfg.save("user://boot.cfg"); _clean(man)
	elif not old.is_empty() and await _get_parts(old, false): man = old
	else: return
	for t in _parts(man):
		if not ProjectSettings.load_resource_pack("user://packs/" + t[1], true): sub.text = "A part of the update could not be read."; return
	say.text = "Starting"

# ---------------------------------------------------------------- the web page: nothing but this screen is in the page itself; the game comes in parts
## web/shell.html fetches the parts (window.parts): they are packed small, and the browser keeps them
var man := {}; var got := {}; const INSIDE := {"a359": "a388"}
func groups_of(id: String) -> Array: return ["plane-" + id, "pit-" + str(INSIDE.get(id, id)), "cabin-" + id].filter(func(g: String) -> bool: return man.groups.has(g))
func has_all(L: Array) -> bool: return L.all(func(g: String) -> bool: return got.has(g))
func _js(code: String) -> Variant: return JavaScriptBridge.eval(code, true)
## fetch these parts and hang them in; false when one cannot be fetched
func bring(L: Array) -> bool:
	var todo := L.filter(func(g: String) -> bool: return not got.has(g))
	for g in todo: var e: Dictionary = man.groups[g]; _js("window.parts.get(%s, %d)" % [JSON.stringify("%s-%s-%s.pck" % [g, plat, e.hash]), int(e.size[plat])])
	for g in todo:
		var n := "%s-%s-%s.pck" % [g, plat, man.groups[g].hash]; var st := 0
		while st == 0: await get_tree().process_frame; st = int(_js("window.parts.state(%s)" % JSON.stringify(n)))
		if st < 0: return false
		if got.has(g): continue
		if not ProjectSettings.load_resource_pack("/parts/" + n, true): return false
		got[g] = true
	return true
func step(L: Array) -> float:
	var a := 0.0; var b := 0.0
	for g in L: var e: Dictionary = man.groups[g]; var z := float(e.size[plat]); b += z; a += z if got.has(g) else z * float(_js("window.parts.part(%s)" % JSON.stringify("%s-%s-%s.pck" % [g, plat, e.hash])))
	return a / maxf(b, 1.0)
func _web() -> bool:
	Engine.set_meta("parts", self); plat = str(_js("window.parts.plat")); say.text = "Loading"; var st := 0; _js("window.parts.list()")
	while st == 0: await get_tree().process_frame; st = int(_js("window.parts.state('manifest.json')"))
	var j = JSON.parse_string(str(_js("window.parts.manifest"))) if st > 0 else null
	if not j is Dictionary or not j.has("groups"): say.text = "The game could not be fetched. Check the internet and open the page again"; return false
	man = j; var id := "c172"; var cfg := ConfigFile.new(); cfg.load("user://flight.cfg"); id = str(cfg.get_value("game", "plane", id))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("plane="): id = a.substr(6)
	if groups_of(id).is_empty(): id = "c172"
	var L: Array = man.order.filter(func(g: String) -> bool: return not (g.begins_with("plane-") or g.begins_with("pit-") or g.begins_with("cabin-"))) + groups_of(id)
	var box := [0]; (func() -> void: box[0] = 1 if await bring(L) else 2).call()
	while box[0] == 0: say.text = "Loading, %d%%" % roundi(step(L) * 100); await get_tree().process_frame
	if box[0] == 2: say.text = "A part of the game could not be fetched. Check the internet and open the page again"; return false
	var sh := float(_js("window.shade ? window.shade.left() : 1"))      # the page makes the shaders meanwhile (shell.html)
	while sh < 1.0: say.text = "Getting the picture ready, %d%%" % roundi(sh * 100); await get_tree().create_timer(0.1).timeout; sh = float(_js("window.shade.left()"))
	say.text = "Starting"; await get_tree().process_frame; await get_tree().process_frame
	return true

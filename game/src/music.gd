extends Node
## Music on the plane (music.js). You pick a song file from your own device; it stays on your device. The loudspeakers are on the plane: people near it hear it, live, softer and duller the further away they are.
const RATE := 22050; const LEN := 4410; const LAP := 44; const REACH := 900.0; const LV := [["soft", 0.45], ["normal", 1.0], ["loud", 1.7]]
const ST := [7, 8, 9, 10, 11, 12, 13, 14, 16, 17, 19, 21, 23, 25, 28, 31, 34, 37, 41, 45, 50, 55, 60, 66, 73, 80, 88, 97, 107, 118, 130, 143, 157, 173, 190, 209, 230, 253, 279, 307, 337, 371, 408, 449, 494, 544, 598, 658, 724, 796, 876, 963, 1060, 1166, 1282, 1411, 1552, 1707, 1878, 2066, 2272, 2499, 2749, 3024, 3327, 3660, 4026, 4428, 4871, 5358, 5894, 6484, 7132, 7845, 8630, 9493, 10442, 11487, 12635, 13899, 15289, 16818, 18500, 20350, 22385, 24623, 27086, 29794, 32767]
const IX := [-1, -1, -1, -1, 2, 4, 6, 8]
var m; var dir := "user://songs"; var songs: Array = []; var on := false; var craft := ""; var cur := {}; var slowed := true; var vol := 1.0; var hear := true; var was_on := {}; var el: AudioStreamPlayer; var cap: AudioEffectCapture; var lp: AudioEffectLowPassFilter; var pan: AudioEffectPanner; var rev: AudioEffectReverb; var bus := 0; var loud_ := 0.0
var from := {}; var seq := 0; var got := 0; var code := [0, 0]; var box := PackedFloat32Array(); var at := 0.0; var task := -1; var out := ""; var js_cb = null; var picks := {}; var again_ := "all"; var past: Array = []; var order := {}; var page := 0; var ask := 0.0; var bad := 0      # again_: "all" in order, "mix", "one"
static func loud(d: float) -> float: return pow(1 - clampf(d / REACH, 0, 1), 2) / (1 + d / 130)
static func dull(d: float) -> float: return 1100 + 16000 * exp(-d / 210)

# ---------------------------------------------------------------- small enough to go through the relay: four bits a sample (IMA ADPCM). Every packet can be read on its own
static func squeeze(f: PackedFloat32Array, S: Array) -> String:
	var n := f.size() & ~1; var o := PackedByteArray(); o.resize(3 + n / 2); var p: int = S[0]; var i: int = S[1]; o[0] = p & 255; o[1] = (p >> 8) & 255; o[2] = i
	for k in n:
		var st: int = ST[i]; var d := roundi(clampf(f[k], -1, 1) * 32767) - p; var c := 0; var e := st >> 3
		if d < 0: c = 8; d = -d
		if d >= st: c |= 4; d -= st; e += st
		if d >= st >> 1: c |= 2; d -= st >> 1; e += st >> 1
		if d >= st >> 2: c |= 1; e += st >> 2
		p = clampi(p - e if c & 8 else p + e, -32768, 32767); i = clampi(i + IX[c & 7], 0, 88)
		if k & 1: o[3 + (k >> 1)] = o[3 + (k >> 1)] | (c << 4)
		else: o[3 + (k >> 1)] = c
	S[0] = p; S[1] = i; return Marshalls.raw_to_base64(o)
static func open(text: String) -> PackedFloat32Array:
	if text.length() > 3400 or text.length() < 8: return PackedFloat32Array()
	var b := Marshalls.base64_to_raw(text); var o := PackedFloat32Array()
	if b.size() < 6: return o
	var p := b[0] | (b[1] << 8); if p > 32767: p -= 65536
	var i := mini(b[2], 88); o.resize((b.size() - 3) * 2)
	for k in o.size():
		var c := (b[3 + (k >> 1)] >> 4) if k & 1 else (b[3 + (k >> 1)] & 15); var st: int = ST[i]; var e := st >> 3
		if c & 4: e += st
		if c & 2: e += st >> 1
		if c & 1: e += st >> 2
		p = clampi(p - e if c & 8 else p + e, -32768, 32767); i = clampi(i + IX[c & 7], 0, 88); o[k] = p / 32768.0
	return o

static func _bus(name: String) -> int:
	var i := AudioServer.get_bus_index(name)
	if i < 0: i = AudioServer.bus_count; AudioServer.add_bus(i); AudioServer.set_bus_name(i, name); AudioServer.set_bus_send(i, "Master")
	return i
func setup(main) -> void:
	m = main; craft = m.P.id; DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir)); bus = _bus("Song"); rev = AudioEffectReverb.new(); rev.room_size = 0.82; rev.damping = 0.55; rev.dry = 0.86; rev.wet = 0.30; cap = AudioEffectCapture.new(); cap.buffer_length = 0.6; lp = AudioEffectLowPassFilter.new(); lp.cutoff_hz = 18000; pan = AudioEffectPanner.new()
	while AudioServer.get_bus_effect_count(bus) > 0: AudioServer.remove_bus_effect(bus, 0)
	for e in [rev, cap, lp, pan]: AudioServer.add_bus_effect(bus, e)
	el = AudioStreamPlayer.new(); el.bus = "Song"; add_child(el); el.finished.connect(func() -> void: if on: next(1, true))
	var cfg := ConfigFile.new(); cfg.load("user://flight.cfg"); slowed = cfg.get_value("song", "slowed", true); vol = cfg.get_value("song", "vol", 1.0); hear = cfg.get_value("song", "hear", true); picks = cfg.get_value("song", "picks", {}); again_ = cfg.get_value("song", "again", "all"); order = cfg.get_value("song", "order", {}); scan(); m.get_window().files_dropped.connect(func(L: PackedStringArray) -> void: add_all(Array(L).map(func(p: String) -> Array: return [FileAccess.get_file_as_bytes(p), p.get_file()]))); m.net.music.connect(on_music)
func _keep() -> void: var cfg := ConfigFile.new(); cfg.load("user://flight.cfg"); cfg.set_value("song", "slowed", slowed); cfg.set_value("song", "vol", vol); cfg.set_value("song", "hear", hear); cfg.set_value("song", "picks", picks); cfg.set_value("song", "again", again_); cfg.set_value("song", "order", order); cfg.save("user://flight.cfg")
## The songs on this device, one list for every aircraft. They stay until you take them out: each is a file of its own in the game's folder "songs".
## (A name like "b77w~Song.mp3" is from the time when a song belonged to one aircraft.)
func scan() -> void:
	songs = []; var seen := {}
	for d in [dir, "user://"]:
		for f in DirAccess.get_files_at(d):
			if not f.get_extension().to_lower() in ["mp3", "ogg", "wav"]: continue
			var q := f.get_basename().split("~", true, 1); var nm := (q[1] if q.size() > 1 else q[0]).strip_edges(); var key := nm.to_lower()
			if seen.has(key): continue
			seen[key] = 1; songs.append({"path": d.path_join(f), "name": nm, "t": order.get(f, 0.0)})
	songs.sort_custom(func(x, y) -> bool: return x.t < y.t if x.t != y.t else x.name.naturalnocasecmp_to(y.name) < 0)
func chosen() -> Dictionary:
	for k in [cur.get("path", ""), picks.get(craft, ""), picks.get("last", "")]:
		for q in songs: if q.path == k: return q
	return songs[0] if not songs.is_empty() else {}
func has() -> bool: return not songs.is_empty()
## the song after this one (or before it): in order, or any other one when they are mixed
func next(way := 1, by_itself := false) -> void:
	scan()
	if songs.is_empty(): return
	var i := -1
	for k in songs.size(): if songs[k].path == cur.get("path", ""): i = k
	if by_itself and again_ == "one" and i >= 0: el.play(); return
	if again_ == "mix" and songs.size() > 1:
		if way > 0:
			var left: Array = range(songs.size()).filter(func(k: int) -> bool: return k != i and not past.has(songs[k].path))
			if left.is_empty(): past = []; left = range(songs.size()).filter(func(k: int) -> bool: return k != i)
			i = left[randi() % left.size()]
		elif past.size() > 1:
			past.pop_back(); var back: String = past.pop_back()
			for k in songs.size(): if songs[k].path == back: i = k
	else: i = posmod(i + way, songs.size())
	play(true, songs[i], by_itself)
func _stream(path: String) -> AudioStream:
	var b := FileAccess.get_file_as_bytes(path)
	if b.size() < 200: return null
	match path.get_extension().to_lower():
		"mp3": return AudioStreamMP3.load_from_buffer(b)
		"ogg": return AudioStreamOggVorbis.load_from_buffer(b)
		"wav": return AudioStreamWAV.load_from_buffer(b)
	return null
func _tone() -> void: el.pitch_scale = 0.8 if slowed else 1.0; AudioServer.set_bus_effect_enabled(bus, 0, slowed)
func play(yes: bool, S := {}, quietly := false) -> void:
	if not yes: on = false; was_on.erase(craft); el.stream_paused = true; m.hud_t = 0.0; return
	if S.is_empty(): S = chosen()
	if S.is_empty(): choose(); return
	if cur.is_empty() or cur.path != S.path or el.stream == null:
		var st := _stream(S.path)
		if st == null:
			bad += 1
			if quietly and bad < songs.size(): cur = S; next.call_deferred(1, true); return      # a broken file in the middle of the list is passed over
			m.say("This file does not play: " + S.name); return
		bad = 0
		el.stream = st; cur = S; el.stream_paused = false; el.play()
	el.stream_paused = false
	if not el.playing: el.play()
	picks[craft] = S.path; picks["last"] = S.path; past.append(S.path)
	if past.size() > 200: past.pop_front()
	_keep(); _tone(); on = true; was_on[craft] = true; m.say(("Now: " if quietly else "Music on: ") + S.name); m.hud_t = 0.0
func flip() -> void: play(not on)
func _board(id: String) -> void: craft = id; was_on = {id: true} if on else {}      # the music goes with you into the next aircraft
# ---- picking a file
func choose() -> void:
	if OS.has_feature("web"): _choose_web(); return
	if DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		DisplayServer.file_dialog_show("Pick songs", "", "", false, DisplayServer.FILE_DIALOG_MODE_OPEN_FILES, PackedStringArray(["*.mp3,*.ogg,*.wav;Songs;audio/mpeg,audio/ogg,audio/wav,audio/x-wav"]), func(ok: bool, paths: PackedStringArray, _i: int) -> void: if ok: add_all(Array(paths).map(func(p: String) -> Array: return [FileAccess.get_file_as_bytes(p), p.uri_decode().get_file()])))
		return
	if OS.has_feature("ios"):      # the iPad app has a small picker of its own (ios/SongPicker.m): this file asks for it, it answers by putting the songs into the folder
		var f := FileAccess.open(dir.path_join(".pick"), FileAccess.WRITE)
		if f != null: f.store_string("1"); f.close(); ask = Time.get_ticks_msec() / 1000.0; return
	_by_hand()
func _by_hand() -> void:
	m.say("Open the Files app, go to On My iPad, Flight, songs, and put your songs there. They show up here by themselves" if OS.has_feature("ios") else "Put your songs into the folder " + ProjectSettings.globalize_path(dir), 9)
func _asked() -> void:      # has the iPad's picker answered?
	if ask <= 0 or Engine.get_process_frames() % 20 != 0: return
	if FileAccess.file_exists(dir.path_join(".pick")):
		if Time.get_ticks_msec() / 1000.0 - ask > 3.0: ask = 0.0; DirAccess.remove_absolute(dir.path_join(".pick")); _by_hand()      # an older app without the picker
		return
	if FileAccess.file_exists(dir.path_join(".got")):
		ask = 0.0; var n := int(FileAccess.get_file_as_string(dir.path_join(".got"))); DirAccess.remove_absolute(dir.path_join(".got")); var was := songs.map(func(q) -> String: return q.path); scan(); _fresh(songs.filter(func(q) -> bool: return not was.has(q.path)), n)
func _choose_web() -> void:
	js_cb = JavaScriptBridge.create_callback(func(a: Array) -> void: add_all([[Marshalls.base64_to_raw(str(a[1])), str(a[0])]])); JavaScriptBridge.get_interface("window").flightSong = js_cb
	JavaScriptBridge.eval("(()=>{const p=document.createElement('input');p.type='file';p.multiple=true;p.accept='audio/*,.mp3,.wav,.ogg';p.onchange=async()=>{for(const f of p.files){if(f.size>4e7)continue;await new Promise(k=>{const r=new FileReader();r.onload=()=>{window.flightSong(f.name,r.result.split(',')[1]);k()};r.onerror=k;r.readAsDataURL(f)})}};p.click()})()", true)
## what kind of file is this really? A phone often gives no name and no ending
static func kind(b: PackedByteArray) -> String:
	if b.size() < 200: return ""
	var h := b.slice(0, 4).get_string_from_ascii()
	if h.begins_with("OggS"): return "ogg"
	if h == "RIFF": return "wav"
	if h.begins_with("ID3") or (b[0] == 0xff and (b[1] & 0xe0) == 0xe0): return "mp3"
	return ""
## the title and the artist written inside an MP3
static func title_in(b: PackedByteArray) -> String:
	if b.size() < 20 or b[0] != 0x49 or b[1] != 0x44 or b[2] != 0x33 or b[3] < 3: return ""
	var o := 10; var end := mini(b.size() - 11, 10 + ((b[6] << 21) | (b[7] << 14) | (b[8] << 7) | b[9])); var T := {}
	while o < end:
		var id := b.slice(o, o + 4).get_string_from_ascii(); var n := ((b[o + 4] << 21) | (b[o + 5] << 14) | (b[o + 6] << 7) | b[o + 7]) if b[3] == 4 else ((b[o + 4] << 24) | (b[o + 5] << 16) | (b[o + 6] << 8) | b[o + 7])
		if id.length() < 4 or n <= 0 or o + 10 + n > b.size(): break
		if id == "TIT2" or id == "TPE1": var d := b.slice(o + 11, o + 10 + n); T[id] = (d.get_string_from_utf16() if b[o + 10] in [1, 2] else (d.get_string_from_utf8() if b[o + 10] == 3 else d.get_string_from_ascii())).strip_edges()
		o += 10 + n
	if T.get("TIT2", "") == "": return ""
	return (T.TPE1 + " - " if T.get("TPE1", "") != "" else "") + T.TIT2
## L: [[the file's bytes, its name], ...]
func add_all(L: Array) -> void:
	var new: Array = []; var why := ""
	for q in L:
		var b: PackedByteArray = q[0]; var ext := kind(b)
		if b.size() > 60000000: why = "over 60 MB"; continue
		if ext == "": why = "not an MP3, OGG or WAV"; continue
		var nm: String = str(q[1]).get_basename(); if nm.contains(":"): nm = nm.get_slice(":", nm.get_slice_count(":") - 1)
		if nm.length() < 2 or nm.is_valid_int(): nm = title_in(b); if nm == "": nm = "Song %d" % (songs.size() + new.size() + 1)
		var file := nm.validate_filename().replace("~", "-").strip_edges().left(70) + "." + ext; var f := FileAccess.open(dir.path_join(file), FileAccess.WRITE)
		if f == null: why = "no room to save it"; continue
		f.store_buffer(b); f.close(); order[file] = Time.get_unix_time_from_system() + new.size() * 0.001; new.append(dir.path_join(file))
	scan(); _fresh(songs.filter(func(q) -> bool: return new.has(q.path)), L.size(), why)
	if OS.has_feature("web"): JavaScriptBridge.force_fs_sync()
func _fresh(new: Array, asked: int, why := "") -> void:
	for q in new:
		var f: String = q.path.get_file()
		if not order.has(f): order[f] = Time.get_unix_time_from_system()
	_keep(); scan()
	if new.is_empty():
		if asked > 0: m.say("That did not work" + (": " + why if why != "" else ""))
	else:
		if not on: play(true, new[0])
		m.say(("Saved: " + new[0].name if new.size() == 1 else "Saved %d songs" % new.size()) + ". You have %d in the game" % songs.size() + (" (%d left out: %s)" % [asked - new.size(), why] if asked > new.size() and why != "" else ""))
func drop(S: Dictionary) -> void:
	if cur.get("path", "") == S.path: play(false); el.stop(); el.stream = null; cur = {}
	DirAccess.remove_absolute(S.path); order.erase(S.path.get_file()); scan(); _keep()
	if OS.has_feature("web"): JavaScriptBridge.force_fs_sync()
const PAGE := 7
func _take_out(S: Dictionary, back: Callable) -> void:
	drop(S)
	if songs.is_empty(): back.call()
	else: _show_list(back, true)
func _pages(L: Array, back: Callable) -> void:
	var n := ceili(songs.size() / float(PAGE)); page = clampi(page, 0, maxi(0, n - 1))
	if n > 1: L.append(["More songs", "%d to %d of %d. Tap for the next ones" % [page * PAGE + 1, mini(songs.size(), (page + 1) * PAGE), songs.size()], false, func() -> void: page = (page + 1) % n; back.call(), true])
## every song, to play or to take out
func _show_list(back: Callable, out_: bool) -> void: m.H.open_menu.call_deferred("bSong" if m.screen != "fly" else "bMusic", list(back, out_))
func list(back: Callable, out_ := false) -> Array:
	var L: Array = []; var me := _show_list.bind(back, out_); _pages(L, me)
	for S in songs.slice(page * PAGE, (page + 1) * PAGE):
		if out_: L.append(["Take out: " + S.name.left(34), "Deletes it from the game", false, _take_out.bind(S, back), true])
		else: L.append([S.name.left(40), "Playing" if on and cur.get("path", "") == S.path else "", cur.get("path", "") == S.path, play.bind(true, S), false])
	L.append(["Back", "", false, back, true]); return L
## the list behind the Song button: [label, note, marked, what it does, stays open?]
func menu(again: Callable) -> Array:
	var L: Array = []; var c := chosen(); scan(); var at_ := "bSong" if m.screen != "fly" else "bMusic"
	if not c.is_empty():
		L.append(["Turn the music off" if on else "Turn the music on", c.name.left(40), on, flip, false])
		if songs.size() > 1:
			L.append(["Next song", "", false, next, false]); L.append(["Song before", "", false, next.bind(-1), false])
			L.append(["Your songs (%d)" % songs.size(), "Pick one to play", false, func() -> void: page = 0; m.H.open_menu.call_deferred(at_, list(again)), true])
			L.append(["Play: " + {"all": "one after the other", "mix": "mixed", "one": "this one again and again"}[again_], "Tap to change", false, func() -> void: again_ = {"all": "mix", "mix": "one", "one": "all"}[again_]; _keep(); again.call(), true])
	L.append(["Add songs" if not songs.is_empty() else "Pick songs", "As many as you like. They stay in the game", false, choose, false])
	if not c.is_empty():
		var k := 1
		for i in 3: if LV[i][1] == vol: k = i
		L.append(["Slowed: " + ("on" if slowed else "off"), "Slow, deep, with a soft echo" if slowed else "As it was recorded", false, func() -> void: slowed = not slowed; _keep(); _tone(); again.call(), true])
		L.append(["Loudness: " + LV[k][0], "For your ears", false, func() -> void: vol = LV[(k + 1) % 3][1]; _keep(); again.call(), true])
		L.append(["Take songs out", "", false, func() -> void: page = 0; m.H.open_menu.call_deferred(at_, list(again, true)), true])
	L.append(["Friends' music: " + ("on" if hear else "off"), "What you hear from their planes", false, func() -> void: hear = not hear; _keep(); again.call(), true]); return L

# ---------------------------------------------------------------- a loudspeaker: tone, loudness and side
func _where(g: Node3D, length: float, inside: bool) -> Array:      # [how far, inside?, side]
	if inside: return [0.0, true, 0.0]
	var v: Vector3 = g.global_position - m.cam.global_position; var r := v.length(); return [maxf(0, r - length * 0.5), false, v.dot(m.cam.global_transform.basis.x) / maxf(1, r)]
func update(dt: float) -> void:
	if m.P.id != craft: _board(m.P.id)
	_asked()
	var quiet: float = 0.4 if m.radio.now() < m.radio.end_at else 1.0; var k := 1 - exp(-dt / 0.15)
	var w := _where(m.model, m.P.length, m.view == "pilot"); var aim: float = (0.62 if w[1] else loud(w[0]) * 0.95) * vol * quiet if on and not m.paused else 0.0; loud_ += (aim - loud_) * k; AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(loud_, 0.0001))); lp.cutoff_hz = 18000.0 if w[1] else dull(w[0]); pan.pan = clampf(w[2] * minf(1, w[0] / 40), -0.8, 0.8); if on: el.stream_paused = m.paused
	_send()
	for id in from.keys():
		var F: Dictionary = from[id]
		if Time.get_ticks_msec() - F.at > 8000 or not m.friends.others.has(id): F.p.queue_free(); from.erase(id); continue
		var q := _where(m.friends.others[id].model, m.friends.others[id].P.length, false); var v: float = loud(q[0]) * 0.95 * vol * quiet * (0.45 if m.view == "pilot" else 1.0) if hear else 0.0; F.v += (v - F.v) * k; F.p.volume_db = linear_to_db(maxf(F.v, 0.0001)); var b := AudioServer.get_bus_index(F.bus); AudioServer.get_bus_effect(b, 0).cutoff_hz = minf(dull(q[0]), 1500.0 if m.view == "pilot" else 18000.0); AudioServer.get_bus_effect(b, 1).pan = clampf(q[2] * minf(1, q[0] / 40), -0.8, 0.8)
		if not F.told and F.v > 0.06: F.told = true; var d = m.net.peers.get(id, {}); m.say((d.n if d.get("n", "") != "" else "A friend") + " plays music on the plane")
		_feed(F)
## mine, sent to the friends who are near: small packets, five a second
func _near() -> bool:
	for id in m.net.peers: var d = m.net.peers[id]; if not d.far and Vector3(d.f[0] - m.s.p[0], d.f[1] - m.s.p[1], d.f[2] - m.s.p[2]).length() < 2600: return true
	return false
func _send() -> void:
	if task >= 0 and WorkerThreadPool.is_task_completed(task): WorkerThreadPool.wait_for_task_completion(task); task = -1; seq += 1; m.net.send_music(out, seq)
	var n := cap.get_frames_available()
	if n == 0: return
	var f := cap.get_buffer(n)
	if not on or not m.net.up or not _near(): box.clear(); at = 0; return
	var step := AudioServer.get_mix_rate() / RATE
	while at < f.size(): var i := int(at); var v := f[i]; var j := mini(i + 1, f.size() - 1); var u := f[j]; var e := at - i; box.append(clampf(((v.x + v.y) * (1 - e) + (u.x + u.y) * e) * 0.46, -1, 1)); at += step
	at -= f.size()
	if box.size() >= LEN + LAP and task < 0:
		var part := box.slice(0, LEN + LAP); box = box.slice(LEN); task = WorkerThreadPool.add_task(func() -> void: out = squeeze(part, code))
	if box.size() > RATE: box = box.slice(box.size() - LEN)
## a friend's, played at their plane
func on_music(id: String, a, q, _o) -> void:
	if not hear or not a is String or not (q is float or q is int): return
	var F = from.get(id)
	if F == null:
		if from.size() > 7: return
		var name := "Song%d" % from.size(); var b := _bus(name)
		if AudioServer.get_bus_effect_count(b) == 0: AudioServer.add_bus_effect(b, AudioEffectLowPassFilter.new()); AudioServer.add_bus_effect(b, AudioEffectPanner.new())
		var g := AudioStreamGenerator.new(); g.mix_rate = RATE; g.buffer_length = 2.0; var p := AudioStreamPlayer.new(); p.stream = g; p.bus = name; p.volume_db = -80; add_child(p); p.play(); F = {"p": p, "bus": name, "q": 0.0, "told": false, "at": 0, "v": 0.0, "tail": PackedFloat32Array(), "wait": PackedVector2Array(), "ready": false}; from[id] = F
	if q <= F.q and q > F.q - 200: return
	F.q = float(q); F.at = Time.get_ticks_msec(); var f := open(a)
	if f.size() <= LAP * 2: return
	got += 1; var w := PackedVector2Array()
	for i in f.size() - LAP:
		var v := f[i]
		if i < LAP: var e := (i + 0.5) / LAP; v = v * e + (F.tail[i] * (1 - e) if F.tail.size() == LAP else 0.0)
		w.append(Vector2(v, v))
	F.tail = f.slice(f.size() - LAP); F.wait.append_array(w)
	if F.wait.size() > RATE * 2: F.wait = F.wait.slice(F.wait.size() - RATE)
func _feed(F: Dictionary) -> void:      # half a second is kept in hand, so a late packet is not heard as a hole
	if not F.ready: if F.wait.size() < RATE / 2: return
	F.ready = true; var pb: AudioStreamGeneratorPlayback = F.p.get_stream_playback(); var n := mini(pb.get_frames_available(), F.wait.size())
	if n > 0: pb.push_buffer(F.wait.slice(0, n)); F.wait = F.wait.slice(n)
	elif F.wait.is_empty() and pb.get_frames_available() > RATE * 1.9: F.ready = false

extends Node
## Music on the plane (music.js). You pick a song file from your own device; it stays on your device. The loudspeakers are on the plane: people near it hear it, live, softer and duller the further away they are.
const RATE := 22050; const LEN := 4410; const LAP := 44; const REACH := 900.0; const LV := [["soft", 0.45], ["normal", 1.0], ["loud", 1.7]]
const ST := [7, 8, 9, 10, 11, 12, 13, 14, 16, 17, 19, 21, 23, 25, 28, 31, 34, 37, 41, 45, 50, 55, 60, 66, 73, 80, 88, 97, 107, 118, 130, 143, 157, 173, 190, 209, 230, 253, 279, 307, 337, 371, 408, 449, 494, 544, 598, 658, 724, 796, 876, 963, 1060, 1166, 1282, 1411, 1552, 1707, 1878, 2066, 2272, 2499, 2749, 3024, 3327, 3660, 4026, 4428, 4871, 5358, 5894, 6484, 7132, 7845, 8630, 9493, 10442, 11487, 12635, 13899, 15289, 16818, 18500, 20350, 22385, 24623, 27086, 29794, 32767]
const IX := [-1, -1, -1, -1, 2, 4, 6, 8]
var m; var dir := "user://songs"; var songs: Array = []; var on := false; var craft := ""; var cur := {}; var slowed := true; var vol := 1.0; var hear := true; var was_on := {}; var el: AudioStreamPlayer; var cap: AudioEffectCapture; var lp: AudioEffectLowPassFilter; var pan: AudioEffectPanner; var rev: AudioEffectReverb; var bus := 0; var loud_ := 0.0
var from := {}; var seq := 0; var got := 0; var code := [0, 0]; var box := PackedFloat32Array(); var at := 0.0; var task := -1; var out := ""; var js_cb = null; var picks := {}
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
	el = AudioStreamPlayer.new(); el.bus = "Song"; add_child(el); el.finished.connect(func() -> void: if on: el.play())
	var cfg := ConfigFile.new(); cfg.load("user://flight.cfg"); slowed = cfg.get_value("song", "slowed", true); vol = cfg.get_value("song", "vol", 1.0); hear = cfg.get_value("song", "hear", true); picks = cfg.get_value("song", "picks", {}); scan(); m.net.music.connect(on_music)
func _keep() -> void: var cfg := ConfigFile.new(); cfg.load("user://flight.cfg"); cfg.set_value("song", "slowed", slowed); cfg.set_value("song", "vol", vol); cfg.set_value("song", "hear", hear); cfg.set_value("song", "picks", picks); cfg.save("user://flight.cfg")
## the songs on this device: the ones you picked, and any song file put into the game's own folder. A name like "b77w~Song.mp3" belongs to that aircraft
func scan() -> void:
	songs = []
	for d in ["user://", dir]:
		for f in DirAccess.get_files_at(d):
			if not f.get_extension().to_lower() in ["mp3", "ogg", "wav"]: continue
			var q := f.get_basename().split("~", true, 1); songs.append({"path": d.path_join(f), "name": q[1] if q.size() > 1 else q[0], "plane": q[0] if q.size() > 1 else ""})
func own() -> Array: return songs.filter(func(q) -> bool: return q.plane == craft)
func mine() -> Array: var L := own(); return L if not L.is_empty() else songs
func chosen() -> Dictionary:
	var L := mine()
	for q in L: if q.path == picks.get(craft, ""): return q
	return L[-1] if not L.is_empty() else {}
func has() -> bool: return not mine().is_empty()
func _stream(path: String) -> AudioStream:
	var b := FileAccess.get_file_as_bytes(path)
	if b.size() < 200: return null
	match path.get_extension().to_lower():
		"mp3": return AudioStreamMP3.load_from_buffer(b)
		"ogg": return AudioStreamOggVorbis.load_from_buffer(b)
		"wav": return AudioStreamWAV.load_from_buffer(b)
	return null
func _tone() -> void: el.pitch_scale = 0.8 if slowed else 1.0; AudioServer.set_bus_effect_enabled(bus, 0, slowed)
func play(yes: bool, S := {}) -> void:
	if not yes: on = false; was_on.erase(craft); el.stream_paused = true; m.hud_t = 0.0; return
	if S.is_empty(): S = chosen()
	if S.is_empty(): choose(); return
	if cur.is_empty() or cur.path != S.path or el.stream == null:
		var st := _stream(S.path)
		if st == null: m.say("This file does not play. Try an MP3"); return
		el.stream = st; cur = S; el.stream_paused = false; el.play()
	el.stream_paused = false
	if not el.playing: el.play()
	picks[craft] = S.path; _keep(); _tone(); on = true; was_on[craft] = true; m.say("Music on: " + S.name)
func flip() -> void: play(not on)
func _board(id: String) -> void:      # in another aircraft its own song waits. It plays on if it was playing when I left it
	on = false; el.stream_paused = true; craft = id
	if was_on.has(id) and has(): play(true)
# ---- picking a file
func choose() -> void:
	if OS.has_feature("web"): _choose_web(); return
	if DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		DisplayServer.file_dialog_show("Pick a song", "", "", false, DisplayServer.FILE_DIALOG_MODE_OPEN_FILE, PackedStringArray(["*.mp3,*.ogg,*.wav;Songs;audio/mpeg,audio/ogg,audio/wav"]), func(ok: bool, paths: PackedStringArray, _i: int) -> void: if ok and paths.size() > 0: add(FileAccess.get_file_as_bytes(paths[0]), paths[0].get_file()))
		return
	scan()
	if has(): play(true); return
	m.say("Open the Files app, go to On My iPad, Flight, and put an MP3 there. Then tap Music again" if OS.has_feature("ios") else "Put an MP3 into the folder " + ProjectSettings.globalize_path(dir) + " and tap Music again", 9)
func _choose_web() -> void:
	js_cb = JavaScriptBridge.create_callback(func(a: Array) -> void: add(Marshalls.base64_to_raw(str(a[1])), str(a[0]))); JavaScriptBridge.get_interface("window").flightSong = js_cb
	JavaScriptBridge.eval("(()=>{const p=document.createElement('input');p.type='file';p.accept='audio/*,.mp3,.wav,.ogg';p.onchange=()=>{const f=p.files[0];if(!f||f.size>4e7)return;const r=new FileReader();r.onload=()=>window.flightSong(f.name,r.result.split(',')[1]);r.readAsDataURL(f)};p.click()})()", true)
func add(b: PackedByteArray, title: String) -> void:
	if b.size() > 40000000: m.say("That file is too big (over 40 MB)"); return
	var ext := title.get_extension().to_lower()
	if not ext in ["mp3", "ogg", "wav"]: m.say("This file does not play. Try an MP3"); return
	var name := title.get_basename().validate_filename().replace("~", "-").left(60); var path := dir.path_join(craft + "~" + name + "." + ext); var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null: m.say("This song could not be saved"); return
	f.store_buffer(b); f.close(); var L := own()
	while L.size() > 4: DirAccess.remove_absolute(L[0].path); L.remove_at(0)
	scan()
	for q in songs: if q.path == path: play(true, q); if on: m.say("Saved in the " + m.P.short + ": " + q.name)
	if OS.has_feature("web"): JavaScriptBridge.force_fs_sync()
func drop(S: Dictionary) -> void:
	if cur.get("path", "") == S.path: play(false); el.stop(); el.stream = null; cur = {}
	DirAccess.remove_absolute(S.path); scan()
## the list behind the Song button: [label, note, marked, what it does, stays open?]
func menu(again: Callable) -> Array:
	var L: Array = []; var c := chosen(); var all := mine()
	if not c.is_empty():
		L.append(["Turn the music off" if on else "Turn the music on", c.name, false, flip, false]); L.append(["Slowed: " + ("on" if slowed else "off"), "Slow, deep, with a soft echo" if slowed else "As it was recorded", false, func() -> void: slowed = not slowed; _keep(); _tone(); again.call(), true])
		var k := 1
		for i in 3: if LV[i][1] == vol: k = i
		L.append(["Loudness: " + LV[k][0], "For your ears", false, func() -> void: vol = LV[(k + 1) % 3][1]; _keep(); again.call(), true])
	L.append(["Add another song" if not all.is_empty() else "Pick a song", "It stays saved in the " + m.P.short, false, choose, false])
	if all.size() > 1: for S in all.slice(-10): L.append([S.name, "Playing" if on and cur == S else "Tap to play", cur == S, play.bind(true, S), false])
	for S in own().slice(-5): L.append(["Take out: " + S.name, "Removes it from this aircraft", false, func() -> void: drop(S); again.call(), true])
	L.append(["Friends' music: " + ("on" if hear else "off"), "What you hear from their planes", false, func() -> void: hear = not hear; _keep(); again.call(), true]); return L

# ---------------------------------------------------------------- a loudspeaker: tone, loudness and side
func _where(g: Node3D, length: float, inside: bool) -> Array:      # [how far, inside?, side]
	if inside: return [0.0, true, 0.0]
	var v: Vector3 = g.global_position - m.cam.global_position; var r := v.length(); return [maxf(0, r - length * 0.5), false, v.dot(m.cam.global_transform.basis.x) / maxf(1, r)]
func update(dt: float) -> void:
	if m.P.id != craft: _board(m.P.id)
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

extends Node
## My own voice to my friends, and theirs to me (radio.js, squeeze.js). Hold Talk while you speak, or tap it to stay on the air until you tap again.
## 8,000 samples a second, a packet every 120 thousandths of a second, through the relay, like everything else friends send each other.
const Music := preload("res://src/music.gd"); const RATE := 8000.0; const LEN := 960
var m; var mic := false; var held := false; var on_air := false; var t0 := 0; var stay := -1; var code := [0, 0]; var box := PackedFloat32Array(); var seq := 0; var at := 0.0; var was := 0.0; var lp := [0.0, 0.0, 0.0, 0.0]; var hp := [0.0, 0.0]
var speakers := {}; var sent := 0; var got := 0; var from := {}; var label: PanelContainer; var word: Label; var asked := false
func setup(game) -> void:
	m = game; var H = m.H; label = PanelContainer.new(); label.visible = false; label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; word = Label.new(); word.add_theme_font_override("font", H.F[600]); word.add_theme_font_size_override("font_size", 15); label.add_child(word); H.topc.add_child(label)
	var b = H.b.bTalk; b.down.connect(func(_p) -> void: _down()); b.up.connect(_up)
func _process(_dt: float) -> void:
	if m == null: return
	if on_air and stay >= 0 and Time.get_ticks_msec() > stay: off()
	if on_air and m.net.peers.is_empty(): off()
	if mic: _take()
	for id in m.net.peers:
		var d: Dictionary = m.net.peers[id]; var v: bool = d.mc and not d.mn
		if v and not speakers.has(id): speakers[id] = true; m.radio.squelch(0.05, 0.12)
		elif not v and speakers.has(id): speakers.erase(id); m.radio.squelch(0.12, 0.16)
	for id in speakers.keys(): if not m.net.peers.has(id): speakers.erase(id)
	for id in from: _feed(from[id])
	var n := speakers.keys().map(func(id) -> String: return m.ride.called(m.net.peers[id])); var t := "You are on the air" if on_air else ((" and ".join(n) + (" are talking" if n.size() > 1 else " is talking")) if not n.is_empty() else "")
	label.visible = t != ""
	if t != "" and (word.text != t): word.text = t; label.add_theme_stylebox_override("panel", m.H.box(Color(84 / 255.0, 26 / 255.0, 12 / 255.0, 0.88) if on_air else Color(16 / 255.0, 40 / 255.0, 26 / 255.0, 0.86), Color.TRANSPARENT, 0, 7, 14, 5))
	m.H.b.bTalk.on = on_air

func _down() -> void:
	if on_air: off(); return
	held = true; t0 = Time.get_ticks_msec()
	if not _open(): held = false; return
	on_air = true; stay = -1; code = [0, 0]; box.clear(); at = 0.0; m.radio.squelch(0.05, 0.12); m.hud_t = 0.0
func _up() -> void:
	if not held: return
	held = false
	if on_air and Time.get_ticks_msec() - t0 < 330: stay = Time.get_ticks_msec() + 90000; return
	off()
func off() -> void:
	held = false; stay = -1
	if on_air: on_air = false; m.radio.squelch(0.12, 0.16); m.hud_t = 0.0
## the microphone: asked for the first time you press Talk, never before
func _open() -> bool:
	if mic: return true
	if not ProjectSettings.get_setting("audio/driver/enable_input", false): m.say("Talking needs the newest app. Download and install it again once", 5); return false
	if OS.has_feature("android") and not "android.permission.RECORD_AUDIO" in OS.get_granted_permissions(): OS.request_permission("RECORD_AUDIO"); m.say("Allow the microphone, then press Talk again", 4); return false
	if AudioServer.set_input_device_active(true) != OK: m.say("The microphone is not allowed. Switch it on for the game in the settings of your device", 5); return false
	mic = true
	if not asked and (OS.has_feature("ios") or OS.has_feature("web")): asked = true; m.say("The microphone is ready. Hold Talk and speak", 4)
	return true
func _take() -> void:
	var n := AudioServer.get_input_frames_available()
	if n > 0: eat(AudioServer.get_input_frames(n), AudioServer.get_input_mix_rate())
## cut down to what a radio carries: 200 to 3,100 swings a second
func eat(f: PackedVector2Array, rate: float) -> void:
	if not on_air: return
	var a := 1.0 - exp(-TAU * 3100.0 / rate); var h := exp(-TAU * 200.0 / rate); var k := rate / RATE
	for i in f.size():
		var x := (f[i].x + f[i].y) * 0.5; hp[1] = h * (hp[1] + x - hp[0]); hp[0] = x; lp[0] += a * (hp[1] - lp[0]); lp[1] += a * (lp[0] - lp[1]); var y: float = lp[1]
		while at <= i: box.append(clampf((was + (y - was) * clampf(at - i + 1, 0, 1)) * 1.6, -1, 1)); at += k
		was = y
		if box.size() >= LEN: seq += 1; sent += 1; m.net.send_voice(Music.squeeze(box.slice(0, LEN), code), seq); box = box.slice(LEN)
	at -= f.size()
## a packet from a friend: played a moment later, so small delays on the way are not heard
func on_sound(id: String, a) -> void:
	if not a is String or m.muted: return
	var f := Music.open(a)
	if f.is_empty(): return
	var F = from.get(id)
	if F == null:
		if from.size() > 7: return
		m.radio.say_bus(); var g := AudioStreamGenerator.new(); g.mix_rate = RATE; g.buffer_length = 1.2; var p := AudioStreamPlayer.new(); p.stream = g; p.bus = "Say"; p.volume_db = linear_to_db(1.5); add_child(p); p.play(); F = {"p": p, "wait": PackedVector2Array(), "run": false, "at": 0}; from[id] = F
	got += 1; F.at = Time.get_ticks_msec()
	if F.wait.size() > RATE * 0.9: return
	for v in f: F.wait.append(Vector2(v, v))
func _feed(F: Dictionary) -> void:
	var b = F.p.get_stream_playback()
	if b == null: return
	var late := Time.get_ticks_msec() - int(F.at) > 400
	if not F.run and F.wait.size() >= RATE * 0.22: F.run = true
	if F.wait.is_empty():
		if late: F.run = false
		return
	if F.run or late: var n: int = mini(b.get_frames_available(), F.wait.size()); if n > 0: b.push_buffer(F.wait.slice(0, n)); F.wait = F.wait.slice(n)
func quiet() -> bool: return on_air or not speakers.is_empty()
func report() -> Dictionary: return {"mc": 1} if on_air else {}

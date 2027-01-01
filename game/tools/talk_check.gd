extends SceneTree
## voice chat and the tower's lines, with the real browser game in the same sky (check/talk_web.py)
var m; var bad := 0
func no(what: String, ok: bool) -> void: print("G: ", "" if ok else "** NOT ", what); if not ok: bad += 1
func until(f: Callable, most: float) -> bool:
	var t := Time.get_ticks_msec(); while not f.call() and Time.get_ticks_msec() - t < most * 1000: await create_timer(0.1).timeout
	return f.call()
func _init() -> void:
	var code := ""; for a in OS.get_cmdline_user_args(): if a.begins_with("sky="): code = a.substr(4)
	m = load("res://main.tscn").instantiate(); root.add_child(m); await create_timer(0.5).timeout; m.weather.choose("clear"); m.pilot = "Godot One"; m._set_plane("c172", "stand"); m._show("fly"); m.net.join(code)
	no("a friend is there", await until(func(): return m.net.peers.size() > 0, 40)); await create_timer(1.0).timeout; m.hud_t = 0.0; await create_timer(0.3).timeout; no("Talk button", m.H.b.bTalk.visible)
	m.talk.mic = true; m.talk._down(); no("on the air", m.talk.on_air)      # the headless game has no microphone: a tone stands in for the voice
	var ph := 0.0
	for i in 40:
		var f := PackedVector2Array(); for k in 4800: ph += TAU * 600 / 48000; f.append(Vector2.ONE * sin(ph) * 0.5)
		m.talk.eat(f, 48000.0); await create_timer(0.1).timeout
	no("packets sent: %d" % m.talk.sent, m.talk.sent > 28); print("G: label '%s'" % m.talk.word.text); m.talk._up(); m.talk.off(); no("off again", not m.talk.on_air)
	no("their voice came: %d packets" % m.talk.got, await until(func(): return m.talk.got > 10, 40)); print("G: label '%s'" % m.talk.word.text); no("name shown", m.talk.word.text.ends_with("is talking"))
	var loud := 0.0; for F in m.talk.from.values(): for v in F.wait: loud = maxf(loud, absf(v.x))
	print("G: loudest %.2f" % loud); m.port.work = true; m.lines.tick(); var T: Array = []
	for c in m.lines.body.find_children("*", "Label", true, false): T.append(c.text)
	print("G: lines: ", "\n   ".join(T)); no("lines for them", T.size() > 6)
	for st in ["stand", "wait", "taxi", "runway", "roll", "climb", "near", "final", "away"]: var q: Array = m.lines.lines_for(m.net.peers.values()[0], st, {"out": "36L", "in": "18", "wind": [5.0, 0, 274.0], "hour": 9, "busy": false, "landed": true, "asked": {}}); print("G:   ", st, ": ", q[0][1])
	m.atc.mine = null; m.atc.give(m.net.peers.values()[0], "land"); no("'Say it' speaks: %s" % [m.atc.mine.k if m.atc.mine != null else ""], m.atc.mine != null); await create_timer(2.0).timeout; print("G: wrong: ", bad); quit()

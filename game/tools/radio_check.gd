extends SceneTree
# The radio: the words must be the browser game's words; a message must come out as sound in the headset's narrow band;
# and at the gate a call for push back must be answered and read back.
func _init() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m)
	await create_timer(0.5).timeout
	var R = m.radio; var bad := 0; R.load_voices(); var out := []
	var K := ["ground cs-b77w rpush", "cs-b77w gm push face", "xpush ce-b77w", "cs-c172 taxi rw d3 e6 green wind d2 d4 d0 deg d1 e2 knots", "xtaxi rw d3 e6 xgreen ce-c172", "tower cs-f22 ready rw d1 e8", "cs-f22 calm rw d1 e8 to", "xto rw d1 e8 ce-f22", "cs-a388 holdr", "cs-sr71 up gate2", "thanks", "approach cs-conc inb", "cs-conc ga in rw d0 d6 left wind d3 d6 d0 deg d0 e8 knots cont", "rw d0 d6 left xcont ce-conc", "tower cs-a225 final rw d2 e4", "cs-a225 wind d0 d9 d0 deg d2 e5 knots rw d2 e4 land", "xland rw d2 e4 ce-a225", "cs-mig29 gor", "xgo ce-mig29", "cs-su35 gack", "cs-b789 vac green", "cs-f35 low calm", "cs-f16 read", "mayday cs-b2 emerg", "cs-b2 may rw d3 e6 fire", "cs-a359 lineup rw d1 d8 centre", "cs-c172 air", "cs-c172 vac", "cs-b77w stop", "cs-b77w chk", "cs-c172 wash", "cs-b77w ge push face"]
	for v in ["twr", "gnd", "pil", "pal"]:
		for k in K: out.append(v + " | " + k + " | " + R.words(k, v))
	for n in ["36", "18", "06", "24", "09L", "27R", "14C", "", "5"]: out.append("rw " + n + " | " + m.Radio.runway(n) + " | " + m.Radio.runway(n, false))
	for w in [[0, 0, 0], [1.2, 0, 90], [3, 0, 4], [6.4, 0, 247], [12, 0, 355], [8, 0, 360], [20.6, 0, 123]]: out.append("wind " + ",".join(w.map(func(x): return str(x))) + " | " + m.Radio.wind_of(w))
	var f := FileAccess.open("/tmp/radio_godot.txt", FileAccess.WRITE); f.store_string("\n".join(out) + "\n"); f.close()
	# every clip a call can use must be in the table of its voice
	var miss := []
	for v in ["twr", "gnd", "pil", "pal"]:
		for k in " ".join(K).split(" ", false):
			if k.begins_with("cs-") or k.begins_with("ce-"):
				if not (R.T[v].has(k) or R.T[v + "2"].has(k)) and not miss.has(v + ":" + k): miss.append(v + ":" + k)
	print("call signs missing from a voice: ", miss)
	# the sound of one message
	var d: float = R.play("twr", "cs-b77w wind d2 d4 d0 deg d1 e2 knots rw d3 e6 to", "Tower"); print("message lasts ", snappedf(d, 0.01), " s; shown: ", m.H.t.say.text)
	await create_timer(d * 0.5).timeout
	var st: AudioStreamWAV = null
	for c in R.get_children():
		if c is AudioStreamPlayer: st = c.stream
	if st == null: print("no sound was made"); bad += 1
	else: var w := FileAccess.open("/tmp/radio_msg.raw", FileAccess.WRITE); w.store_buffer(st.data); w.close(); print("sound: ", st.data.size() / 2, " samples = ", snappedf(st.data.size() / 2.0 / 11025.0, 0.01), " s")
	# at the gate: ask for push back
	m.weather.choose("clear"); m.set_plane("b77w", "stand"); m._show("fly"); await create_timer(1.0).timeout
	var L: Array = m.atc.menu(); print("at the gate the radio offers: ", L.map(func(q): return q[0]), " (phase ", m.atc_phase(), ")")
	if L[0][2] != "push": bad += 1
	m._tap("bAtc"); print("  menu open: ", m.H.menu.visible); m.H.shut_menu(); m.atc.pick("push"); var t := 0.0; var lines := [m.H.t.say.text]
	while t < 25 and m.H.big.open == "":
		await create_timer(0.25).timeout; t += 0.25
		if m.H.t.say.text != lines[-1]: lines.append(m.H.t.say.text)
	for i in 60:
		await create_timer(0.25).timeout
		if m.H.t.say.text != lines[-1]: lines.append(m.H.t.say.text)
	for l in lines: print("    ", l)
	print("  push back plan open: ", m.H.big.open, " after ", t, " s; given: ", m.atc.given, "; sent to friends: ", m.atc.sent())
	if m.H.big.open != "push" or lines.size() < 3: bad += 1
	m.H.big.close(); L = m.atc.menu(); print("  now it offers: ", L.map(func(q): return q[0]))
	# on the runway
	m.set_plane("c172", false); m._show("fly"); await create_timer(1.0).timeout; print("on the runway: ", m.atc.menu().map(func(q): return q[0]), " phase ", m.atc_phase(), " runway out ", m.atc_rw_out())
	m.atc.pick("ready"); await create_timer(14.0).timeout; print("    ", m.H.t.say.text, "  given ", m.atc.given)
	if not m.atc.given.has("to"): bad += 1
	m.set_plane("c172", "far"); m._show("fly"); await create_timer(1.0).timeout; print("on the approach: ", m.atc.menu().map(func(q): return q[0]), " phase ", m.atc_phase(), " runway in ", m.atc_rw_in())
	print("wrong: ", bad); quit(1 if bad else 0)

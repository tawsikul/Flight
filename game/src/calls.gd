extends RefCounted
## What the cockpit says out loud (calls.js): recordings where they exist; "rotate", "positive climb" and the like use the voice that is built into the device.
const COUNT := {"a": [2500, 2000, 1000, 500, 400, 300, 200, 100, 50, 40, 30, 20, 10, 5], "b": [1000, 500, 400, 300, 200, 100, 50, 40, 30, 20, 10], "c": [500]}
var m; var was := {}; var quiet := {}; var t := 0.0; var log: Array = []; var tongue := ""; var asked := false
func _once(k: String, gap := 1e9) -> bool:
	if quiet.has(k) and t - quiet[k] < gap: return false
	quiet[k] = t; return true
func _put(k: String) -> void:
	log.append(k)
	if log.size() > 40: log.pop_front()
func human(text: String) -> void:
	m.say(text)
	if m.muted or not DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH): return
	if not asked:
		asked = true; var V := DisplayServer.tts_get_voices_for_language("en")
		if not V.is_empty(): tongue = V[0]
	if tongue != "": DisplayServer.tts_speak(text, tongue, 90, 1.0, 1.12)
func speak(n: String, text := "") -> void:
	_put(n); m.sound.voice(n)
	if text != "": m.say(text)
func reset() -> void: was = {}; quiet = {}
## k: speeds in knots, heights in feet, rates in feet a minute
func update(k: Dictionary, dt: float) -> void:
	t += dt
	if k.crashed: reset(); return
	var air: bool = k.kind == "airliner"; var fam := ("a" if k.airbus else "b") if air else ("c" if k.kind == "prop" else ""); var w := was; var up: bool = not k.ground
	if w.has("agl"):
		# ---- the take-off roll
		if k.ground and k.thr > 0.55:
			var at := func(v: float) -> bool: return w.kt < v and k.kt >= v
			if air:
				var v0 := 100.0 if fam == "a" else 80.0
				if at.call(v0): _put("speed"); human("One hundred" if v0 == 100 else "Eighty knots")
				if at.call(k.v1): speak("av1", "V1: you are going flying")
			if at.call(k.vr) and k.kind != "fighter": _put("rotate"); human("Rotate")
		if up and k.vs > 250 and k.agl > 35 and k.agl < 900 and (air or (k.kind == "fighter" and k.gear > 0.5)) and w.get("rolled", false) and _once("climb"): _put("climb"); human("Positive climb. Gear up" if k.gear > 0.5 else "Positive climb")
		if k.ground and k.kt > 60: w["rolled"] = true
		if k.ground and k.kt < 30 and w.get("rolled", false): reset(); return
		# ---- coming down
		if up and fam != "" and k.vs < -60:
			for h in COUNT[fam]:
				if w.agl > h and k.agl <= h and (h > 60 or k.gear > 0.9) and _once("h%d" % h, 40):
					if h == int(k.min) and air: continue
					speak(("a" if fam == "a" else "b") + str(h)); break
			if air:
				if fam == "a" and w.agl > k.min + 100 and k.agl <= k.min + 100 and k.min + 100 != 300 and _once("above", 60): speak("aabove", "Hundred above")
				if w.agl > k.min and k.agl <= k.min and _once("min", 60): speak(fam + "min", "Minimums: land if you see the runway")
			if fam == "a" and k.agl < 22 and k.thr > 0.06 and k.gear > 0.9 and _once("retard", 1.6): speak("aretard", "Pull the power to idle")
		# ---- warnings: at most one at a time, the most urgent first
		if up and k.kind != "prop" and k.agl > 25 and not k.over:
			var fall: float = -k.vs; var W: Array = []; var cl: bool = w.get("climbing", false)
			if k.agl < 2450 and fall > 1482 + k.agl * 1.9: W = ["pull", "Pull up", 1.9]
			elif k.closing: W = ["terrain", "Terrain ahead: pull up", 2.6]
			elif k.agl < 2450 and fall > 964 + k.agl * 1.35: W = ["sink", "You are sinking too fast", 3.0]
			elif k.stall: W = ["astall", "", 1.6] if fam == "a" else []
			elif air and absf(k.bank) > 37 and k.agl > 130: W = ["bank", "Too much bank", 3.4]
			elif k.agl < 500 and k.gear < 0.5 and k.kt < k.vapp * 1.35 and k.vs < -100 and not cl: W = ["lowgear", "Wheels are up. Tap Gear", 4.0]
			elif air and k.agl < 245 and k.agl > 60 and k.gear > 0.5 and not k.flapsOk and k.kt < k.vapp * 1.25 and k.vs < -100 and not cl: W = ["lowflaps", "Flaps are not set for landing", 4.0]
			elif air and cl and k.agl < 700 and k.vs < -250 and _once("ds"): W = ["dontsink", "Do not sink: keep climbing", 4.0]
			elif k.low: W = ["glide", "You are below the glide path", 4.0]
			if not W.is_empty() and t - w.get("warnT", -9.0) > W[2]: w["warnT"] = t; speak(W[0], W[1])
		if up and k.vs > 300 and w.get("rolled", false): w["climbing"] = true
		if k.agl > 1500 or (w.get("climbing", false) and k.agl < 60 and k.vs < -200): w["climbing"] = false; w["rolled"] = false
	w["agl"] = k.agl; w["kt"] = k.kt

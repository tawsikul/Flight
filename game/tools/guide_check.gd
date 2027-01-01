extends SceneTree
# The co-pilot: what it says at the stand and on the runway, and whether it notices a wrong switch and ticks the steps off.
func card(m) -> String:
	var key: String = m.H.guide_key
	if key == "" or key == "?": return "(no card)"
	var v: Dictionary = JSON.parse_string(key)
	if v.is_empty(): return "(no card)"
	var t: String = ("! " if v.bad else "") + v.title + (" [" + v.count + "]" if v.count != "" else "") + (": " + v.why if v.why != "" else "")
	for q in v.steps: t += "\n        " + ("[x] " if q[1] else "[ ] ") + q[0] + ("  -> " + q[2] if q[2] != "" else "")
	return t
func _init() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m)
	await create_timer(0.5).timeout
	var bad := 0; m.weather.choose("clear"); m.guide.on = true; m.guide.open = true
	m.set_plane("b77w", "stand"); m._show("fly"); await create_timer(1.5).timeout
	print("777 at the stand, steps on:\n    ", card(m)); if not card(m).contains("Ready to go") or not card(m).contains("Push back"): bad += 1
	m.set_plane("b77w", false); m._show("fly"); await create_timer(1.5).timeout
	print("777 on the runway:\n    ", card(m)); if not card(m).contains("Runway 36"): bad += 1
	# full power with the parking brake on
	m.guide.on = false; await create_timer(0.5).timeout; print("steps off: ", card(m)); if card(m) != "(no card)": bad += 1
	m.inp.throttle = 1.0; await create_timer(2.5).timeout
	print("full power, brake on:\n    ", card(m), "\n    brake: ", m.parked); if not card(m).contains("parking brake is still on"): bad += 1
	m._tap("guide:pt:bPark"); await create_timer(0.3).timeout; print("    pointing at Park brake: frame shown ", m.H.here.visible); if not m.H.here.visible: bad += 1
	m._tap("bPark"); await create_timer(1.0).timeout; print("brake let go:\n    ", card(m)); if not card(m).contains("Fixed"): bad += 1
	await create_timer(2.0).timeout; print("a moment later: ", card(m), "   said: ", m.H.t.say.text); if card(m) != "(no card)": bad += 1
	# in the air: speed brake out against power
	m.set_plane("b77w", "far"); m._show("fly"); await create_timer(1.0).timeout; m.sys.engage(false, m.s, 0.0); m.inp.spoilers = 1; m.inp.throttle = 0.8; await create_timer(4.0).timeout
	print("speed brake out and power up:\n    ", card(m)); if not card(m).contains("Speed brake out"): bad += 1
	m.inp.spoilers = 0; await create_timer(3.0).timeout; print("put away: ", card(m)); if card(m) != "(no card)": bad += 1
	# the approach, steps on
	m.guide.on = true; m.set_plane("b77w", "far"); m._show("fly"); await create_timer(1.5).timeout; print("on the approach start:\n    ", card(m)); if not card(m).contains("Approach, runway"): bad += 1
	print("wrong: ", bad); quit(1 if bad else 0)

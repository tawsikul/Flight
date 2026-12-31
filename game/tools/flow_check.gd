extends SceneTree
# Parked at a gate with the engines off -> start the engines -> push back: does it go as in the browser game?
func _init() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m)
	await create_timer(0.5).timeout
	var bad := 0; Engine.time_scale = 8.0
	for id in ["b77w", "c172", "f22"]:
		m.set_plane(id, "stand"); m._show("fly"); var st: Dictionary = m.stand
		print(id, ": ", st.get("name", "NO STAND"), " at ", Vector2(st.x, st.z).snapped(Vector2.ONE), " heading ", st.hdg, "  engines: ", m.sys.text(m.P), " push ", m.s.up)
		if st.is_empty() or m.sys.run != 0: bad += 1
		m.inp.throttle = 1.0; await create_timer(4.0).timeout
		var moved := Vector2(m.s.p[0] - st.x, m.s.p[2] - st.z).length(); print("  full lever, engines off, parking brake on: moved ", snappedf(moved, 0.01), " m, power ", snappedf(m.s.thr, 0.01))
		if moved > 0.5 or m.s.thr > 0.01: bad += 1
		m.inp.throttle = 0.0; m._tap("bEng"); var t0 := 0.0
		while m.sys.run < 1 and t0 < 60: await create_timer(1.0).timeout; t0 += 1
		print("  engines up after about ", t0, " s: ", m.sys.text(m.P), "  said: ", m.H.t.say.text)
		if m.sys.run < 1: bad += 1
		m.hud_t = 0; m._hud(0.0); print("  push back button shown: ", m.H.b.bPush.visible)
		m._tap("bPush"); m.H.big.close(); m.H.big.quick.emit(); await create_timer(130.0).timeout
		var back := Vector2(m.s.p[0] - st.x, m.s.p[2] - st.z); var h := deg_to_rad(st.hdg); var f := Vector2(sin(h), -cos(h))
		print("  after the push: ", snappedf(back.length(), 0.1), " m from the stand, ", snappedf(-back.dot(f), 0.1), " m straight back (wanted ", snappedf(m.P.length * 1.6, 0.1), "), tug gone: ", m.tug == null, ", brake on: ", m.parked, "  said: ", m.H.t.say.text)
		# from a gate the tail follows the green line and swings round the corner; anywhere else it goes straight back
		var nose_in: bool = st.get("in", false); var turned := absf(wrapf(m.Phys.attitude(m.s).x - st.hdg, -180, 180))
		if nose_in: print("    from a gate: nose turned ", roundi(turned), " deg, on hard ground: ", m.World.paved(m.s.p[0], m.s.p[2]), ", green line left: ", roundi(m.ways.along(m.s.p[0], m.s.p[2]).get("left", -1)), " m, ", snappedf(m.ways.along(m.s.p[0], m.s.p[2]).get("d", -1), 0.1), " m beside it")
		if m.tug != null or (not nose_in and absf(-back.dot(f) - m.P.length * 1.6) > 3) or (nose_in and (turned < 50 or not m.World.paved(m.s.p[0], m.s.p[2]) or back.length() < m.P.length * 0.8)): bad += 1
	print("wrong: ", bad); Engine.time_scale = 1.0; quit(1 if bad else 0)

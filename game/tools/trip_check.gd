extends SceneTree
# The trip planned on the home screen: from Home to Ridge, starting on the runway end you chose; the autopilot must know the way and get there.
func _init() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m)
	await create_timer(0.5).timeout
	var bad := 0; m.weather.choose("clear"); m.home_i = 0; m.trip_to = 1; m.want_rw = "18"; m.start_at = "runway"; m.set_plane("c172", false); m._home()
	print("home screen says: To ", m.H.cells.To[1].text, " (", m.H.cells.To[2].text, "), start: ", m.H.cells.Start[1].text, " (", m.H.cells.Start[2].text, ")")
	m._fly(); await create_timer(0.5).timeout
	var hd: float = m.Phys.attitude(m.s).x; print("on the runway heading ", roundi(hd), ", going to: ", m.nav.long_name(), "; said: ", m.H.t.say.text, "; bar: ", m.H.t.nRwy.text)
	if absf(wrapf(hd - 180, -180, 180)) > 2 or m.nav.long_name() != "Ridge": bad += 1
	# take off by hand, then let the autopilot fly the trip and land (a Cessna gives the stick back at 50 ft)
	Engine.time_scale = 8.0; m.parked = false; m.inp.throttle = 1.0; var t := 0.0
	while t < 60 and m.s.p[1] < 14 + 120: await create_timer(0.25).timeout; t += 0.25; m.stick_r = Vector2(0, 0.35 if m.s.ias > m.P.vRotate else 0.0)
	m.stick_r = Vector2.ZERO; print("  up after ", t, " s at ", roundi(m.s.p[1] * 3.28084), " ft"); m._tap("ap:mode:vnav"); m._tap("ap:mode:app"); var A: Dictionary = m.sys.ap; print("  autopilot: ", m.sys.ap_text(), " nav ", A.nav, " vnav ", A.vnav, " app ", A.app, "  climbs to ", A.tAlt, " ft")
	t = 0.0; var said := {}
	while t < 1500 and A.on and m.s.crashed == "":
		await create_timer(0.5).timeout; t += 0.5; var key: String = m.sys.ap_text() + ("+gs" if A.gs == "on" else "")
		if not said.has(key): said[key] = true; var d = m.nav.dev(); print("   ", t, " s: ", key, "  ", roundi(d.dist), " m to runway ", d.q.name, " of ", m.nav.long_name(), ", ", roundi(m.s.p[1] * 3.28084), " ft")
		if A.gs == "on": m.inp.flaps = m.P.flaps.size() - 1
	var d = m.nav.dev(); print("  ended after ", t, " s: autopilot ", m.sys.ap_text(), ", ", roundi(d.h), " m above the runway, ", roundi(d.t), " m before it, ", snappedf(d.v, 0.1), " m off its line  ", m.s.crashed)
	if m.s.crashed != "" or d.q.name != "24" or d.h > 60 or absf(d.v) > 25 or d.t > 1500: bad += 1
	print("wrong: ", bad); Engine.time_scale = 1.0; quit(1 if bad else 0)

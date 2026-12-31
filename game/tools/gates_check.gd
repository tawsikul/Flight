extends SceneTree
func _init() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m)
	await create_timer(0.5).timeout
	Engine.time_scale = 8.0; m.weather.choose("clear"); m.set_plane("b77w", "stand"); m._show("fly"); await create_timer(0.5).timeout
	var a: Dictionary = m.World.AIRPORTS[0]; var E: Dictionary = m.nav.best(m.Nav.ends_of(a), 0, 0, false)
	for g in 7:
		var st: Dictionary = m.Stands.pick(a, 0, m.P, func(_x, _z): return true, (g + 0.5) / 7.0)
		m.start("stand"); m.stand = st; m.s = m.Phys.spawn(m.P, st.x, st.z, st.hdg, m.World); m.s.up = 0.0; m.s.fire = 0.0; m._taxi_to(E); await create_timer(1.0).timeout
		var L: Array = m._push_line(); m._push_back(); var t := 0.0
		while m.tug != null and t < 240: await create_timer(0.5).timeout; t += 0.5
		var turned := absf(wrapf(m.Phys.attitude(m.s).x - st.hdg, -180, 180)); var back := Vector2(m.s.p[0] - st.x, m.s.p[2] - st.z).length()
		print(st.name, ": line of ", L.size(), " points; after ", t, " s: tug gone ", m.tug == null, ", ", snappedf(back, 0.1), " m from the stand, nose turned ", roundi(turned), " deg, on hard ground ", m.World.paved(m.s.p[0], m.s.p[2]), "  said: ", m.H.t.say.text)
	quit(0)

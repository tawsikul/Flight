extends SceneTree
## how often the bang is heard by someone flying along: starting at Mach 3.2, then going through the speed of sound once
func _init() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await create_timer(0.5).timeout; m.weather.choose("clear"); var bad := 0
	for id in ["sr71", "conc"]:
		m.set_plane(id, false); m._show("fly"); m.start("high"); m.shock.log.clear(); m.cams.pick("chase")
		for i in 24: await create_timer(0.5).timeout; m.look = Vector2(sin(i * 0.7) * 2.5, 0.3 * sin(i * 0.4))
		print(id, " started fast: bangs ", m.shock.log.size(), "  ", m.H.t.vSpd.text, " / ", m.H.t.vTas.text, " hush ", m.shock.hush); if m.shock.log.size() > 0 or m.shock.hush > 0.1: bad += 1
	m.set_plane("f16", false); m.start("high"); m.sys.engage(false, m.s, 0.0); for i in 3: m.s.v[i] *= 1.08
	m.shock.log.clear(); m.inp.throttle = 1.0
	for i in 30: await create_timer(0.5).timeout
	print("through Mach 1: mach %.2f bangs %d" % [m.s.mach, m.shock.log.size()]); if m.shock.log.size() > 1: bad += 1
	print("wrong: ", bad); quit()

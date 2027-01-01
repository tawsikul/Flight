extends SceneTree
# The "Up high" start: already at cruising height and speed with the autopilot flying. Does it stay there?
func _init() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m)
	await create_timer(0.5).timeout
	var bad := 0; Engine.time_scale = 8.0
	for id in ["sr71", "b77w", "c172", "conc", "f22"]:
		m.weather.choose("clear"); m.set_plane(id, "high"); m._show("fly"); await create_timer(0.3).timeout
		var A: Dictionary = m.sys.ap; var a0: float = m.s.p[1]; var m0: float = m.s.mach; var lo := a0; var hi := a0
		for i in 120:
			await create_timer(0.5).timeout; lo = minf(lo, m.s.p[1]); hi = maxf(hi, m.s.p[1])
		print(id, ": began at ", roundi(a0 * 3.28084), " ft, Mach ", snappedf(m0, 0.01), "; a minute later ", roundi(m.s.p[1] * 3.28084), " ft (went between ", roundi(lo * 3.28084), " and ", roundi(hi * 3.28084), "), Mach ", snappedf(m.s.mach, 0.01), ", autopilot ", m.sys.ap_text(), " ", m.s.crashed)
		if not A.on or m.s.crashed != "" or hi - lo > 250 or absf(m.s.mach - m0) > 0.08 * maxf(1.0, m0): bad += 1
	print("wrong: ", bad); Engine.time_scale = 1.0; quit(1 if bad else 0)

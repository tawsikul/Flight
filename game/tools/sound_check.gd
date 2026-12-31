extends SceneTree
## every plane: what you hear parked, at full power, inside and outside; a landing with its callouts; the bang of a plane faster than sound; air torn water
func _init() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await create_timer(0.5).timeout; m.weather.choose("rain"); var bad := 0; var S = m.sound
	var hears := func() -> String:
		var L := []
		for n in S.L: if S.L[n][1] > 0.02: L.append("%s %.2f" % [n, S.L[n][1]])
		return ", ".join(L)
	for id in m.ORDER:
		m.set_plane(id, false); m._show("fly"); m.start(false); m.parked = true
		for v in ["captain", "chase"]:
			m.cams.pick(v); m.test_thr = 0.95; await create_timer(1.6).timeout; var L: String = hears.call(); print(id, " ", v, ": ", L, "; growl %.3f" % S.saw_v)
			if L == "": bad += 1
		m.test_thr = -1.0; m.inp.throttle = 0.0
	# coming down: the heights are called
	m.weather.choose("clear"); m.set_plane("a388", true); m._show("fly"); m.start(true); m.cams.pick("captain"); m.calls.log.clear(); S.log.clear(); m.test_hold = true; m.s.wheels_down = 0; m.s.gear = 1.0
	for i in 160: m.s.p[1] = m.World.height(m.s.p[0], m.s.p[2]) + 340 - i * 2.1; m.s.v[1] = -3.5; await create_timer(0.05).timeout
	print("a388 comes down: ", m.calls.log)
	if m.calls.log.size() < 6: bad += 1
	# the bang: a plane at Mach 1.4 passes 300 m over somebody who stands still
	m.test_hold = true; var K = m.shock; K.set_process(false); var T = K.Trail.new(); var P: Dictionary = m.planes.sr71; var t0: float = K.t; K.log.clear(); S.log.clear(); var heard_at := -1.0; var e: Vector3 = m.cam.global_position; K.trails["x"] = T
	for i in 900:
		K.t += 0.016; T.seen = K.t; K.ear = e; var x: float = -4000 + (K.t - t0) * 470; K._mark(T, P, e + Vector3(x, 300, 0), Vector3(470, 0, 0), 1.0, 1.0, 0.016); K._listen(T, false)
		if not K.log.is_empty() and heard_at < 0: heard_at = x; await process_frame
	await create_timer(0.5).timeout; print("bang when the plane was %.0f m past (cone says about %.0f), sounds %s, ears ringing %.2f, eyes shut %.2f" % [heard_at, 300 * sqrt(1.39 * 1.39 - 1), S.log, S.ring, K.lid])
	if heard_at < 150 or heard_at > 500: bad += 1
	print("wrong: ", bad); quit()

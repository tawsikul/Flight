extends SceneTree
## formation on every wing, a tanker to a full tank, wingmen, smoke, and what friends are told
func _init() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await create_timer(0.5).timeout; m.weather.choose("clear"); var bad := 0; var F = m.flock; Engine.time_scale = 2.0
	for q in [["c172", "right"], ["a388", "left"], ["f22", "trail"], ["conc", "right"]]:
		m.set_plane(q[0], "stand"); m._show("fly"); m.start("stand"); F.begin("form", q[1]); await create_timer(1.0).timeout; m._tap("bGoIn"); await create_timer(75.0).timeout
		if F.J == null: print(q, " lost the leader: ", m.s.crashed); bad += 1; continue
		m._tap("bSmoke"); F.smoke = 2; await create_timer(4.0).timeout; print("%s %s: %.1f m from the place (allowed %.1f), in place %.0f s, near %s, smoke lines %d, buttons help %s leave %s, panel %s, told %s" % [q[0], q[1], F.J.E, F.J.tol, F.J.held, F.J.inn, F.smokes.size(), m.H.b.bHelp.visible, m.H.b.bLeave.visible, F.panel.visible, F.report().get("al", [])])
		if F.J.E > maxf(F.J.tol, 20 if q[0] == "conc" else 0): bad += 1
		F.smoke = 0; m._tap("bLeave"); await create_timer(0.3).timeout
		if F.J != null: bad += 1
	for id in ["f16", "su35", "sr71"]:
		m.set_plane(id, "stand"); m._show("fly"); m.start("stand"); F.begin("fuel"); var k0: float = m.sys.low(m.P); var t := 0.0; await create_timer(1.0).timeout; m._tap("bGoIn"); var saw := ""; var con := -1.0; var full := -1.0
		while F.J != null and t < 1000 and full < 0:
			await create_timer(1.0).timeout; t += 1
			if F.J == null: break
			if F.J.stage != saw: saw = F.J.stage; if saw == "in": m._tap("bGoIn")
			if F.J.stage == "wait" and not F.J.go and F.J.E > 3: m._tap("bGoIn")
			if F.J.contact and con < 0: con = t
			if F.J.stage == "done": full = t
		print("%s behind the tanker: joined at %.0f%%, plugged in after %.0f s, full after %.0f s, tank %.0f%%, tries %d, crashed '%s'" % [id, k0 * 100, con, full, m.sys.low(m.P) * 100, F.J.tries if F.J != null else -1, m.s.crashed])
		if full < 0: bad += 1
		if F.J != null: F.stop()
	m.set_plane("f16", "high"); m._show("fly"); m.start("high"); F._wingmen(); await create_timer(40.0).timeout; var W: Array = F.wings.list if F.wings.list != null else []; print("wingmen: ", W.map(func(w) -> String: return "%.1f m off" % (w.S.p - w.p).length()), ", birds ", F.birds.keys(), ", told ", F.report()); if W.size() != 2: bad += 1
	F._wingmen(); m.start(false); m.sys.tank.kg *= 0.3; m.s.v = PackedFloat64Array([0, 0, 0]); m.parked = true; await create_timer(1.0).timeout; m._tap("bFill"); await create_timer(12.0).timeout; print("filled on the ground: %.0f%%" % (m.sys.low(m.P) * 100)); if m.sys.low(m.P) < 0.98: bad += 1
	print("wrong: ", bad); quit()

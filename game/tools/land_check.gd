extends SceneTree
# A far start at a real airport: the airliner lands itself. Watched closely near the ground.
func _init() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m)
	await create_timer(0.5).timeout
	var G = m.Globe; m.weather.choose("clear"); m.set_plane("b77w", false); m._show("fly"); var code := "EGKK"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("where="): code = a.substr(6)
	if code == "isle": m.start("far")
	else: await m.visit(G.code(code), "far")
	if not m.sys.ap.app: print("  APP: ", m.nav.press("app"))
	Engine.time_scale = 4.0; var t := 0
	while t < 520:
		await create_timer(20.0).timeout; t += 20; var e = m.nav.end(); var d = m.nav.dev(); var agl: float = m.s.p[1] - m.World.height(m.s.p[0], m.s.p[2])
		if agl < 700 and m.inp.gear == 0: m.inp.gear = 1; m.inp.flaps = m.P.flaps.size() - 1; m.inp.spoilers = 2; print("  gear down, flaps full, spoilers armed")
		if agl < 400 or t % 100 == 0: print("  ", t, " s: along ", int(d.t) if d != null else 0, " across ", int(d.v) if d != null else 0, " agl ", snappedf(agl, 0.1), " kt ", int(Vector3(m.s.v[0], m.s.v[1], m.s.v[2]).length() * 1.944), " vs ", int(m.s.v[1] * 196.85), " rw ", e.name if e != null else "?", " elev ", snappedf(e.elev[e.e], 0.1) if e != null else 0, " wheels ", m.s.wheels_down, " thr ", snappedf(m.s.thr, 0.01), " brake ", snappedf(m.inp.brake, 0.01), " ap ", m.sys.ap.on, " loc ", m.sys.ap.loc, " gs ", m.sys.ap.gs, " crashed '", m.s.crashed, "' gear ", snappedf(m.s.gear, 0.01), " flap ", snappedf(m.s.flap, 0.01), " inp.gear ", m.inp.gear, " comp ", m.s.comp)
		if m.s.crashed != "" or (agl < 5 and Vector3(m.s.v[0], 0, m.s.v[2]).length() < 2): break
	Engine.time_scale = 1.0; quit()

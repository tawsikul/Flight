extends SceneTree
# "Fly there": from the air near one real airport, the autopilot flies to another one that is only a line in the list, which gets built on the way.
func _init() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m)
	await create_timer(0.5).timeout
	var bad := 0; var G = m.Globe; m.weather.choose("clear"); m.set_plane("b77w", false); m._show("fly")
	var A = G.code("EGLL"); var B = G.code("EGKK")
	print("names far: Heathrow ", m.nav.names({"p": A}), " Gatwick ", m.nav.names({"p": B}), " Sheremetyevo ", m.nav.names({"p": G.code("UUEE")}))
	await m.visit(A, "far"); var L: Array = m.Nav.ends_of(m.World.AIRPORTS[0]); print("Heathrow built: ends ", L.map(func(q): return q.name + " " + str(snappedf(q.len, 1)) + " m elev " + str(snappedf(q.elev[q.e], 0.1))))
	if L.size() < 4: bad += 1
	m.atlas.fly.emit(B); var e = m.nav.end(); print("to ", m.nav.long_name(), " (", m.nav.short_name(), "), runway ", e.name if e != null else "?", ", ", snappedf(m.nav.far() / 1000.0, 0.1), " km, built ", m.nav.built(m.nav.dest) != null)
	if e == null: bad += 1
	if not m.sys.ap.nav: print("  NAV: ", m.nav.press("nav"))
	if not m.sys.ap.app: print("  APP: ", m.nav.press("app"))
	Engine.time_scale = 4.0
	for k in 9:
		await create_timer(100.0).timeout; e = m.nav.end()
		print("  ", (k + 1) * 100, " s: ", snappedf(m.nav.far() / 1000.0, 0.1), " km to go, ", int(m.s.p[1]), " m up, ", int(Vector3(m.s.v[0], m.s.v[1], m.s.v[2]).length() * 1.944), " kt, runway ", e.name if e != null else "?", ", built ", m.nav.built(m.nav.dest) != null, ", wheels ", m.s.wheels_down, ", nav ", m.sys.ap.nav, " loc ", m.sys.ap.loc, " gs ", m.sys.ap.gs, ", crashed '", m.s.crashed, "'")
		if m.s.crashed != "": bad += 1; break
		if m.s.wheels_down > 0 and Vector3(m.s.v[0], 0, m.s.v[2]).length() < 3: break
	Engine.time_scale = 1.0
	if m.nav.built(m.nav.dest) == null or m.s.wheels_down == 0: bad += 1
	print("wrong: ", bad); quit()

extends SceneTree
# The real Earth: go to Dhaka, stand on the runway, roll, come back to the island; then in the air with the autopilot.
func _init() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m)
	await create_timer(0.5).timeout
	var bad := 0; var G = m.Globe; m.weather.choose("clear"); m.set_plane("b77w", false); m._show("fly"); var h_isle: float = m.World.height(0, 0)
	var B: Dictionary = G.open_book(); print("airports in the list: ", B.list.size(), "; search 'dhaka': ", G.find("dhaka").map(func(p): return p.icao), "; near Dhaka 40 km: ", G.near(23.84, 90.4, 40000).map(func(e): return e[1].icao))
	var t0 := Time.get_ticks_msec(); await m.visit(G.code("VGHS"), false); var took := (Time.get_ticks_msec() - t0) / 1000.0
	var a: Dictionary = m.World.AIRPORTS[0]; var g: float = m.World.height(m.s.p[0], m.s.p[2])
	print("at Dhaka after ", took, " s: on ", m.globe.on, ", first airport '", a.name, "' code ", a.code, ", runway ", snappedf(a.len, 1), " m heading ", snappedf(a.hdg, 0.1), ", ground under the plane ", snappedf(g, 0.01), " m, paved ", m.World.paved(m.s.p[0], m.s.p[2]), ", water ", m.World.is_water(m.s.p[0], m.s.p[2]), ", wheels down ", m.s.wheels_down, ", squares ", m.globe.E.stats)
	if not m.globe.on or a.code != "DAC" or g < 2 or g > 20 or not m.World.paved(m.s.p[0], m.s.p[2]) or m.s.crashed != "": bad += 1
	var ends: Array = m.Nav.ends_of(a); print("  runway ends: ", ends.map(func(e): return e.name), "; signs painted ", a.real.rw[0].sign.ids)
	# the ground is level across the runway and smooth along it
	var worst := 0.0; var prev := 0.0
	for i in 81:
		var al: float = (i / 80.0 - 0.5) * a.len; var hc: float = m.World.height(a.x + a.dx * al, a.z + a.dz * al); var hs: float = m.World.height(a.x + a.dx * al - a.dz * 15, a.z + a.dz * al + a.dx * 15)
		worst = maxf(worst, absf(hc - hs)); if i > 0: worst = maxf(worst, absf(hc - prev) - 1.5)
		prev = hc
	print("  runway: side to side and step to step, worst ", snappedf(worst, 0.001), " m"); if worst > 0.05: bad += 1
	# stands and the way from one to the runway
	var R: Dictionary = a.real; print("  stands: ", R.stands.size(), " (", R.stands.filter(func(q): return q.real).size(), " written down), web points ", R.web.P.size(), ", first few: ", R.stands.slice(0, 4).map(func(q): return q.name))
	m.start("stand"); await create_timer(0.5).timeout
	var way: Array = m.ways.path; print("  start at a stand: '", m.stand.get("name", ""), "', ", snappedf(Vector2(m.s.p[0] - a.x, m.s.p[2] - a.z).length(), 1), " m from the runway's middle, paved there ", m.World.paved(m.s.p[0], m.s.p[2]), ", green line of ", way.size(), " points")
	if m.stand.is_empty() or not m.World.paved(m.s.p[0], m.s.p[2]) or way.size() < 3: bad += 1
	m.start(false); await create_timer(0.3).timeout
	# roll along it
	m.parked = false; m.inp.throttle = 0.5; Engine.time_scale = 4.0; await create_timer(40.0).timeout; Engine.time_scale = 1.0
	print("  rolled: ", snappedf(Vector2(m.s.v[0], m.s.v[2]).length(), 0.1), " m/s, crashed '", m.s.crashed, "', height over the ground ", snappedf(m.s.p[1] - m.World.height(m.s.p[0], m.s.p[2]), 0.01), ", still on the runway ", m.World.paved(m.s.p[0], m.s.p[2]) or m.s.wheels_down == 0)
	if m.s.crashed != "": bad += 1
	# in the air, the autopilot catches the runway
	await m.visit(G.code("VGHS"), "far"); print("  far start: ", snappedf(m.s.p[1], 1), " m up, autopilot ", m.sys.ap.on, ", next stop '", m.nav.long_name() if not m.nav.dest.is_empty() else "", "', runway ", m.nav.end().name if not m.nav.dest.is_empty() else "?")
	Engine.time_scale = 4.0; await create_timer(60.0).timeout; Engine.time_scale = 1.0; print("  after a minute: crashed '", m.s.crashed, "', ", snappedf(m.s.p[1], 1), " m up, ", snappedf(m.nav.far() / 1000.0, 0.1), " km out, squares ", m.globe.E.stats)
	if m.s.crashed != "": bad += 1
	# and home again
	await m.visit(null, false); print("back on the island: on ", m.globe.on, ", airports ", m.World.AIRPORTS.map(func(q): return q.name), ", paved pieces ", m.World.PAVED.size(), ", ground at the middle ", snappedf(m.World.height(0, 0), 0.01), " (was ", snappedf(h_isle, 0.01), "), crashed '", m.s.crashed, "'")
	if m.globe.on or m.World.AIRPORTS.size() != 2 or absf(m.World.height(0, 0) - h_isle) > 0.001 or m.World.PAVED.is_empty(): bad += 1
	print("wrong: ", bad); quit(0)

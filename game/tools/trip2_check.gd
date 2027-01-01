extends SceneTree
# The home screen's trip when it starts at a real airport: Fly loads the place, the autopilot knows where to; then back to the island.
func _init() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m)
	await create_timer(0.5).timeout
	var bad := 0; var G = m.Globe; m.weather.choose("clear"); m.set_plane("b77w", false); m._last_trip(); print("lately: ", m.lately.map(func(p): return p.icao))
	m.from_p = G.code("VGHS"); m.to_p = G.code("VGEG"); m.start_at = "runway"; m.want_rw = ""; m._home()
	for id in ["hFrom", "hTo", "hStart"]: m._tap(id); await create_timer(0.1).timeout; m.H.shut_pick()
	print("cells: From '", m.H.cells.From[1].text if m.H.cells.From.size() > 1 else "?", "'")
	await m._fly(); await create_timer(0.6).timeout; var e = m.nav.end()
	print("flying from ", m.World.AIRPORTS[0].name, ": on ", m.globe.on, ", screen ", m.screen, ", to '", m.nav.long_name(), "' ", m.nav.short_name(), " runway ", e.name if e != null else "?", ", ", snappedf(m.nav.far() / 1000.0, 1), " km, wheels ", m.s.wheels_down, ", lately ", m.lately.map(func(p): return p.icao))
	if not m.globe.on or e == null or m.nav.far() < 150000 or m.nav.far() > 300000 or m.s.wheels_down == 0: bad += 1
	m._go_home(); await m._fly(); print("again at the same place: on ", m.globe.on, " wheels ", m.s.wheels_down, " dest ", m.nav.short_name()); if m.nav.dest.is_empty(): bad += 1
	m._go_home(); m._tap("hFrom"); await create_timer(0.1).timeout; m.H.shut_pick(); m.from_p = null; m.to_p = null; m.trip_to = 1; m._home(); await m._fly()
	print("island: on ", m.globe.on, ", from ", m.World.AIRPORTS[m.home_i].name, ", to '", m.nav.long_name(), "', wheels ", m.s.wheels_down); if m.globe.on or m.nav.dest.is_empty(): bad += 1
	print("wrong: ", bad); quit()

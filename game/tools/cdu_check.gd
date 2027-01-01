extends SceneTree
## the flight computer: type a code, pick a runway, EXEC, NAV on, heights and speeds, ALTN, erase; the keys in the cockpit; every page on every airliner
var m; var c; var bad := 0
func no(what: String, ok: bool) -> void: print("" if ok else "** NOT ", what); if not ok: bad += 1
func typ(t: String) -> void: for x in t: c.key(x)
func row(i: int) -> String: var r: Array = c.page().rows[i]; return " | ".join([str(r[0]), str(r[1]), str(r[3]), str(r[4])]) if r.size() > 3 else str(r)
func _init() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await create_timer(0.5).timeout; m.weather.choose("clear"); m.set_plane("b77w", "stand"); m._show("fly"); m.start(true); await create_timer(0.6).timeout; c = m.cdu; var ap: Dictionary = m.sys.ap
	c.go("RTE"); var nm: String = m.World.AIRPORTS[1].name.to_upper(); typ("ZZZ"); c.key("R1"); no("wrong code: " + c.msg, c.msg == "NOT IN DATABASE" and c.plan == null); for k in 4: c.key("CLR")
	no("scratchpad empty", c.pad == ""); typ(nm.left(4)); c.key("R1"); no("waiting for EXEC: " + row(0), c.plan != null)
	c.key("L5"); no("erased", c.plan == null); typ(nm.left(4)); c.key("R1"); c.key("DEP"); print(c.page().rows); c.key("L1"); var want: String = c.plan.rw; c.key("EXEC"); no("route %s runway %s %s" % [m.nav.dest, want, m.nav.end().name], m.nav.dest.get("i", -1) == 1 and m.nav.end().name == want and c.plan == null)
	c.key("RTE"); m.sys.engage(true, m.s, m.Phys.attitude(m.s).x); c.key("R6"); no("NAV on: " + row(5), ap.nav); c.key("LEGS"); for i in 6: print("  ", row(i))
	c.key("VNAV"); typ("FL200"); c.key("L1"); no("height %s" % ap.tAlt, ap.tAlt == 20000.0); typ("99999"); c.key("L1"); no("too high refused: " + c.msg, c.msg == "INVALID ENTRY" and ap.tAlt == 20000.0); c.key("CLR"); c.pad = ""; typ("245"); c.key("L2"); no("speed %s" % ap.tSpd, ap.tSpd == 245.0); typ("090"); c.key("L3"); no("heading", ap.tHdg == 90.0)
	var v0: bool = ap.vnav; c.key("R6"); no("VNAV %s: %s" % [ap.vnav, row(5)], ap.vnav != v0)
	c.key("RTE"); typ("BG147"); c.key("R2"); c.key("PROG"); no(c.page().t, c.page().t.begins_with("BG147")); for i in 5: print("  ", row(i))
	c.key("RAD"); c.key("R2"); no("approach: " + row(1), ap.app or ap.gs is String and ap.gs != ""); c.key("ALTN"); no("near: " + row(0), c.alt.size() > 0); c.key("L2"); no("alternate waiting", c.plan != null); c.key("L6"); c.key("DEL"); c.key("RTE"); c.del = true; c.key("R1"); c.key("EXEC"); no("DEL takes the route out", m.nav.dest.is_empty())
	c.key("FIX"); no("fix: " + c.msg, c.msg == "PAGE NOT FITTED")
	for id in ["b77w", "a388", "a359", "b789", "conc", "b744", "c172", "f16"]:
		if not m.planes.has(id): continue
		m.set_plane(id, "air"); m._view("pilot") if m.has_method("_view") else null; m.need_pit(); await create_timer(0.4).timeout
		var keys: Array = m.pit.sw.filter(func(w) -> bool: return w.cdu != "") if m.pit != null else []; var scr: Array = m.pit.screens.filter(func(q) -> bool: return q.page == "cdu") if m.pit != null else []
		print(id, " airliner ", m.airliner(), " keys ", keys.size(), " screens ", scr.size())
		if id in ["b77w", "a388", "a359", "b789"]: no("computer in " + id, keys.size() > 0 and scr.size() == 1); m._switch(keys[0], 0)
		if id == "c172": no("none in the Cessna", keys.is_empty() and scr.is_empty())
		for p in c.PAGES: c.go(p); c.page()
	m.set_plane("b77w", "air"); m.cdubox.toggle(true); await create_timer(0.2).timeout; no("big copy open %s at %s scale %s in %s, seen %s" % [m.cdubox.size, m.cdubox.position, m.cdubox.scale, m.H.size, m.cdubox.is_visible_in_tree()], m.cdubox.visible); m.cdubox.tap("A"); no("its key types", c.pad.ends_with("A")); m.set_plane("c172", "air"); m.hud_t = 0.0; await create_timer(0.4).timeout; no("closed in the Cessna", not m.cdubox.visible)
	print("wrong: ", bad); quit()

extends SceneTree
## every switch of every cockpit is pressed in the running game: each must say something; then what some of them do to the plane
func _init() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await create_timer(0.5).timeout; m.weather.choose("clear"); var bad := 0; var K = m.knobs
	for id in m.ORDER:
		m.set_plane(id, false); m._show("fly"); m.start("runway"); await create_timer(0.1).timeout; m.need_pit(); var n := 0; var mute := 0; var said := {}
		for w in m.pit.sw:
			n += 1; var t := ""
			if w.role == "" and w.cdu == "": t = str(w.job[0]) if str(w.job[0]).begins_with("ap") or w.job[0] == "spdon" else K.press(w, m.pit.flip(w, 0)[0], 1.0); said[t] = 1
			else: m._switch(w, 0); t = "x"
			if t == "": mute += 1; print("   says nothing: ", w.prop, " | ", w.label, " ", w.get("job"))
		m.pit.page(K.seen({"alt": 1000.0, "heading": 0.0, "bank": 0.0, "vs": 0.0, "low": false, "flow": 100.0, "n1": 50.0, "egt": 400.0, "gs": 10.0}), 1e6)
		for p in K.SD: K.sd = p; K.rows({"alt": 1000.0, "low": true, "flow": 100.0, "n1": 50.0, "egt": 400.0, "gs": 10.0})
		print(id, ": ", n, " switches pressed, silent ", mute, ", different answers ", said.size()); bad += mute
	# the 777 in the air
	m.set_plane("b77w", false); m._show("fly"); m.start("far"); m.need_pit(); await create_timer(0.3).timeout
	var all := func(g: String) -> void:
		for w in m.pit.sw: if w.has("job") and w.role == "" and w.job[0] == g: K.press(w, m.pit.flip(w, 0)[0], 1.0)
	K.fresh(); print("fresh: pumps ", K._all("pump"), " hyd ", K._all("hyd"), " packs ", K._all("pack")); if K.dead("pump") or K.dead("hyd"): bad += 1
	var g0: float = m.inp.gear
	for i in 12:
		for w in m.pit.sw:
			if w.has("job") and w.role == "" and w.job[0] == "hyd" and K.on[K.key(w)]: K.press(w, m.pit.flip(w, 0)[0], 1.0)
	print("hyd dead ", K.dead("hyd"))
	await create_timer(0.1).timeout; m.inp.gear = 1.0 - g0; await create_timer(0.2).timeout; print("gear asked ", 1.0 - g0, " is ", m.inp.gear); if K.dead("hyd") and m.inp.gear != g0: bad += 1
	K.fresh(); var kg: float = m.sys.tank.kg; all.call("dumparm"); all.call("dump"); await create_timer(1.0).timeout; print("dumped ", kg - m.sys.tank.kg, " kg in a second"); if kg - m.sys.tank.kg < 30: bad += 1
	K.fresh(); all.call("pump"); m.s.p[1] = 8000.0; await create_timer(0.5).timeout; print("pumps off at 26,000 ft: starved ", m.sys.starve, " dry ", m.sys.dry); if not m.sys.starve: bad += 1
	K.fresh(); m.s.p[1] = 8000.0; await create_timer(0.2).timeout; print("on again: dry ", m.sys.dry); if m.sys.dry: bad += 1
	print("wrong: ", bad); quit()

extends SceneTree
# Tap everything once, in the air and on the ground, with every plane: nothing may throw an error.
func _init() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m)
	await create_timer(0.5).timeout
	var n := 0; m.weather.choose("clear")
	for where in ["stand", false, "far", true, "high"]:
		for id in m.ORDER:
			m.set_plane(id, where); m._show("fly"); await create_timer(0.15).timeout; n += 1
	print("starts: ", n, " without stopping")
	for where in ["stand", false, "far"]:
		m.set_plane("b77w", where); m._show("fly"); await create_timer(0.3).timeout
		var ids: Array = m.H.b.keys(); ids.sort()
		for id in ids:
			if id in ["fps", "bHome", "overH", "hFly", "bSound"] or str(id).begins_with("pals"): continue
			m._tap(id); await process_frame; await process_frame
			# pick the first thing of a list that opened, then shut it
			var v = m.H.menu.get_node_or_null("V")
			if m.H.menu.visible and v != null and v.get_child_count() > 0:
				var c = v.get_child(0)
				if c.has_signal("tapped"): c.tapped.emit()
				await process_frame
			m.H.shut_menu(); m.H.big.close()
			if m.screen != "fly": m._show("fly")
			n += 1
		for q in ["ap:mode:ap", "ap:mode:nav", "ap:mode:vnav", "ap:mode:loc", "ap:mode:app", "ap:to", "ap:rw", "ap:hold:tSpd:apSpd", "ap:turn:tAlt:5", "ap:turn:tVs:3", "ap:hold:tVs:apVs", "ap:hold:tHdg:apHdg", "guide:x:more", "guide:pt:bAP", "guide:pt:stL", "guide:pt:nothing"]:
			m._tap(q); await process_frame; m.H.shut_menu(); n += 1
		for t in ["sunset", "night", "noon", "morning"]: m._set_time(t); await process_frame
		for w in m.weather.WEATHER.keys(): m._set_weather(w); await process_frame; await process_frame
		for g in ["low", "medium", "high"]: m._set_gfx(g, false); await process_frame
		await create_timer(1.0).timeout
	m._tap("bHome"); await create_timer(0.3).timeout
	for id in ["hSet", "hFact", "hNet"]: m._tap(id); await process_frame; m.H.shut_menu(); m.H.hide_pals()
	for c in ["Plane", "From", "To", "Start", "Time", "Wx"]: m._tap("cell:" + c); await process_frame; m.H.shut_menu()
	m._tap("hFly"); await create_timer(0.5).timeout
	print("taps: ", n, "  screen: ", m.screen); quit(0)

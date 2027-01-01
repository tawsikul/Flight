extends SceneTree
## a person walks in from the apron, up the stairs, through the hall, down again and out to the road: on the island, then at Dhaka
func _init() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await create_timer(0.5).timeout; m.weather.choose("clear"); var bad := 0
	for real in [false, true]:
		if real: await m.visit(m.Globe.code("VGHS") if "Globe" in m and m.Globe.has_method("code") else load("res://src/globe.gd").code("VGHS"), false)
		else: m.set_plane("c172", "stand"); m._show("fly")
		m.start("stand"); await create_timer(0.8).timeout; var c = m.crew; m._tap("bOut"); await create_timer(0.3).timeout; var R = m.rooms
		var N: Array = []
		for k in 40:
			if real:
				for b in m.globe.built.values(): if b.get("term") != null and b.has("hall"): N = [b.hall.global_transform.orthonormalized(), b.term.well]
			else: N = [m.Airport.isle_at if "Airport" in m else load("res://src/airport.gd").isle_at, 7.0]
			if not N.is_empty(): break
			await create_timer(0.5).timeout
		if N.is_empty(): print("no terminal"); bad += 1; continue
		var T: Transform3D = N[0]; var well: float = N[1]; var put := func(u: float, v: float, y: float) -> void: var p := T * Vector3(u, y, -v); c.x = p.x; c.z = p.z; c.y = p.y; c.vx = 0; c.vz = 0
		var here := func() -> Vector3: var q: Vector3 = T.affine_inverse() * Vector3(c.x, c.y, c.z); return Vector3(q.x, q.y, -q.z)
		put.call(well, -9.0, -4.4); await create_timer(0.6).timeout; var t0 := Time.get_ticks_msec()
		while not (R.ready_ and R.queue.is_empty()) and Time.get_ticks_msec() - t0 < 15000: await process_frame
		put.call(well, -9.0, -4.4); print("%s: hall there after %d ms, key '%s', start %s blocked %s" % ["Dhaka" if real else "Island", Time.get_ticks_msec() - t0, R.key, here.call(), c.blocked(c.x, c.z)])
		for W in [["in and up the stairs", well, 19.0, 0.0], ["along the hall", well + 9.0, 19.0, 0.0], ["back to the stairs", well, 18.4, 0.0], ["down and out to the apron", well, -9.0, -4.4]]:
			var best := 1e9; m.pad_l = Vector2(0, -0.8)
			for k in 400:
				var q: Vector3 = here.call(); var d := Vector2(W[1] - q.x, W[2] - q.z); best = d.length()
				if best < 0.6: break
				var w := T.basis * Vector3(d.x, 0, -d.y); c.cam_yaw = atan2(-w.x, -w.z); m.look = Vector2.ZERO; await create_timer(0.05).timeout
			m.pad_l = Vector2.ZERO; await create_timer(0.4).timeout; var q2: Vector3 = here.call(); var ok := best < 0.7 and absf(q2.y - W[3]) < 0.6; print("  %s: %s, at %s, panes hidden %s" % [W[0], "ok" if ok else "WRONG", q2.snapped(Vector3.ONE * 0.1), R.panes.any(func(g) -> bool: return is_instance_valid(g) and not g.visible)])
			if not ok: bad += 1
		put.call(well, -400.0, -4.4); await create_timer(1.2).timeout; print("  far away: key '%s', panes back %s" % [R.key, R.panes.is_empty()]); 
		if R.key != "": bad += 1
	print("wrong: ", bad); quit()

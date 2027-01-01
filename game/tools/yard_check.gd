extends SceneTree
## the tug pushes back and goes home, the bridge docks on every airliner and can be walked, the stairs come to the door, the tug hooks on by hand
func _init() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await create_timer(0.5).timeout; m.weather.choose("clear"); var bad := 0
	for id in (["b77w", "a388", "a359", "b789", "conc", "c172"] if not OS.get_cmdline_user_args().has("one") else ["conc"]):
		m.set_plane(id, "stand"); m._show("fly"); m.start("stand"); await create_timer(1.2).timeout; var Y = m.yard; var line: String = id + ": at " + str(m.stand.get("name", "?")) + ", bridges %d, tug %s" % [Y.bridges.size(), Y.tug.on]
		m._tap("bOut"); await create_timer(0.3).timeout; var c = m.crew
		var D = Y.door_of(m.P, m.model)
		if D != null:
			var b = null
			for q in Y.bridges: if b == null or Vector2(q.x - D.x, q.z - D.z).length() < Vector2(b.x - D.x, b.z - D.z).length(): b = q
			var o: Dictionary = Y.mouth(b); c.put(Vector3(o.X, b.y + b.yc, o.Z)); m.hud_t = 0.0 if "hud_t" in m else 0; await create_timer(0.4).timeout; var v = Y.near(c.x, c.z, c.y); line += "; at the mouth, near '%s', on a floor %s" % [v.name if v != null else "-", absf(c.y - b.y - b.yc) < 0.1]
			if v != b: bad += 1
			else:
				Y.enter(b); Engine.time_scale = 3.0; var t := 0.0
				while not b.docked and t < 40.0:      # drive the mouth to the door
					o = Y.mouth(b); var gx: float = D.x + D.nx * 0.3 - o.mx; var gz: float = D.z + D.nz * 0.3 - o.mz; var ax := sin(b.a); var az := -cos(b.a); var ahead := gx * ax + gz * az; var side := gx * -az + gz * ax; m.pad_l = Vector2(clampf(side * 1.5, -1, 1), -clampf(ahead * 1.5, -1, 1)); await create_timer(0.05).timeout; t += 0.05
				Engine.time_scale = 1.0; m.pad_l = Vector2.ZERO; line += "; docked %s after %.0f s (gate %s)" % [b.docked, t, b.gate.name]
				if not b.docked: bad += 1
				m._tap("bVeh"); await create_timer(0.3).timeout; line += ", floor under me %s" % (absf(c.y - b.y - b.yc) < 0.15)
				# walk back through the tunnel to the hall
				var goal := Vector2(b.x - sin(b.out) * (b.gate.pier + 3.0), b.z + cos(b.out) * (b.gate.pier + 3.0)); var way := [Vector2(o.X, o.Z), Vector2(b.x, b.z), goal]; var ok := true; t = 0.0; var i := 0
				while i < 3 and t < 45.0:
					var d: Vector2 = way[i] - Vector2(c.x, c.z)
					if d.length() < 0.5: i += 1; continue
					c.cam_yaw = atan2(-d.x, -d.y); m.look = Vector2.ZERO; m.pad_l = Vector2(0, -1.0); await create_timer(0.05).timeout; t += 0.05
				m.pad_l = Vector2.ZERO; ok = i == 3; line += "; walked to the hall %s, in it %s, height %.2f, %.0f s" % [ok, m.rooms.inside(c.x, c.z), c.y - b.y - b.y0, t]
				if not ok and b.gate.pier > 0: bad += 1; line += " stuck at leg %d: at %.1f, %.1f, goal %.1f, %.1f, gate %s" % [i, c.x, c.z, way[mini(i, 2)].x, way[mini(i, 2)].y, b.gate]
		# the stairs, by hand to the door
		if D != null and id != "conc":
			var s2 = Y.stairs; c.put(Vector3(s2.x + 3.0, s2.y, s2.z)); Y.enter(s2); s2.x = D.x + D.nx * 6.4; s2.z = D.z + D.nz * 6.4; s2.h = atan2(-D.nx, D.nz); await create_timer(5.0).timeout; line += "; stairs top %.2f, door %.2f" % [s2.y + s2.up, D.y]
			if absf(s2.y + s2.up - D.y) > 0.15: bad += 1
			var out: Vector3 = Y.leave(); c.put(out)
		m.crew.inn(); await create_timer(0.3).timeout
		m._push_back(); await create_timer(1.0).timeout; var hooked: bool = Y.tug.hook != null and Y.bar.visible; Engine.time_scale = 6.0; var t2 := 0.0
		while m.tug != null and t2 < 200: await create_timer(0.5).timeout; t2 += 0.5
		line += "; pushed back: hooked %s, done %s after %.0f s, tug drives home %s" % [hooked, m.tug == null, t2, Y.tug.path]; await create_timer(50.0).timeout; Engine.time_scale = 1.0; line += ", home %s" % (not Y.tug.path)
		if not hooked or m.tug != null or Y.tug.path: bad += 1
		# hook on by hand and pull
		if id == "c172":
			m._tap("bOut"); await create_timer(0.3).timeout; var T = Y.tug; Y.enter(T); var n: Dictionary = Y.nose_of(m.P, m.model); T.x = n.x + sin(n.h) * (n.l + 1); T.z = n.z - cos(n.h) * (n.l + 1); T.h = n.h + PI; var o2 = Y.hookable(); line += "; by hand: can hook %s" % (o2 != null)
			if o2 != null: m._tap("bHook"); var p0 := Vector2(m.s.p[0], m.s.p[2]); await create_timer(0.3).timeout; m.pad_l = Vector2(0, -1); await create_timer(6.0).timeout; m.pad_l = Vector2.ZERO; line += ", pushed it %.1f m, vh %s" % [Vector2(m.s.p[0], m.s.p[2]).distance_to(p0), Y.report()]; m._tap("bHook"); await create_timer(0.3).timeout; line += ", unhooked %s" % (T.hook == null)
			else: bad += 1
			m._tap("bVeh"); await create_timer(0.2).timeout
		print(line)
	print("wrong: ", bad); quit()

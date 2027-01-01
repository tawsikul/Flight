extends SceneTree
## can you walk from every jet bridge's round room into the hall, whichever gate your plane stands at?
func _init() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await create_timer(0.5).timeout; m.weather.choose("clear"); m.set_plane("conc", "stand"); m._show("fly"); m.start("stand"); await create_timer(1.0).timeout; m._tap("bOut"); await create_timer(0.3).timeout; var c = m.crew; var Y = m.yard; var bad := 0
	for b in Y.bridges:
		if b.gate.pier <= 0: print("gate ", b.gate.name, " no pier"); continue
		c.put(Vector3(b.x, b.y + b.y0, b.z)); await create_timer(1.5).timeout; var goal := Vector2(b.x - sin(b.out) * (b.gate.pier + 3.0), b.z + cos(b.out) * (b.gate.pier + 3.0)); var t := 0.0
		while t < 12.0:
			var d: Vector2 = goal - Vector2(c.x, c.z)
			if d.length() < 0.5: break
			c.cam_yaw = atan2(-d.x, -d.y); m.look = Vector2.ZERO; m.pad_l = Vector2(0, -1.0); await create_timer(0.05).timeout; t += 0.05
		m.pad_l = Vector2.ZERO; var R = m.rooms; var ok: bool = Vector2(c.x, c.z).distance_to(goal) < 0.6; var q: Vector3 = R.loc(c.x, 0, c.z) if R.hall != null else Vector3.ZERO; if not ok: bad += 1
		print("gate ", b.gate.name, " ", ok, " at ", q.snapped(Vector3.ONE * 0.01), " hall ", R.hall != null, " open ", R.hall.open if R.hall != null else [], " floor yard ", Y.floor_at(c.x, c.z, c.y), " hall floor ", R.floor_at(c.x, c.z, c.y), " y ", c.y, " yard shut ", Y.shut(c.x, c.z, c.y, 0.27), " rooms shut ", R.shut(c.x, c.z, c.y, 0.27))
	print("wrong: ", bad); quit()

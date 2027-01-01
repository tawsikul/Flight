extends SceneTree
# Fuel: how much burns in a few states (to compare with the browser game's burn()), and what happens when the tanks run empty.
func _init() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m)
	await create_timer(0.5).timeout
	var out := []
	for id in ["c172", "b77w", "f22", "conc", "sr71", "a225"]:
		m.set_plane(id, "high"); var P: Dictionary = m.P
		for q in [[0.0, 0.0, 0.3], [3000.0, 0.5, 0.7], [11000.0, 0.85, 0.9], [15000.0, 1.6, 1.0]]:
			m.s.p[1] = q[0]; m.s.mach = q[1]; m.s.thr = q[2]; m.sys.run = 1.0; out.append("%s %d %.2f %.2f %.5f" % [id, q[0], q[1], q[2], m.sys.burn(P, m.s)])
	var f := FileAccess.open("/tmp/fuel_godot.txt", FileAccess.WRITE); f.store_string("\n".join(out) + "\n"); f.close()
	# empty tanks
	var bad := 0; Engine.time_scale = 8.0; m.weather.choose("clear"); m.set_plane("f22", "far"); m._show("fly"); await create_timer(1.0).timeout
	print("f22 starts with ", roundi(m.sys.tank.kg), " kg, bar says ", m.H.t.vFuel.text); m.sys.tank.kg = 3.0; await create_timer(20.0).timeout
	print("  after it ran out: kg ", snappedf(m.sys.tank.kg, 0.1), ", dry ", m.sys.dry, ", engines want ", m.sys.want_run(m.P), ", running ", snappedf(m.sys.run, 0.01), ", bar says ", m.H.t.vFuel.text)
	if m.sys.dry != 1 or m.sys.run > 0.3: bad += 1
	m._tap("bTank"); m.sys.tank.real = false; await create_timer(2.0).timeout; print("  never runs out: dry ", m.sys.dry, ", bar says ", m.H.t.vFuel.text)
	if m.sys.dry != 0: bad += 1
	m.sys.tank.real = true; m.start("far"); await create_timer(1.0).timeout; print("  new flight: ", roundi(m.sys.tank.kg), " kg, dry ", m.sys.dry)
	if m.sys.dry != 0 or m.sys.tank.kg < 8000: bad += 1
	print("wrong: ", bad); Engine.time_scale = 1.0; quit(1 if bad else 0)

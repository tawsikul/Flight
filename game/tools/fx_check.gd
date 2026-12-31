extends SceneTree
# Smoke, dust, spray and vapour: do they appear when they should, and stay away when they should not?
func _init() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m)
	await create_timer(0.5).timeout
	var bad := 0; m.weather.choose("clear"); var fx = m.fx
	# 1. parked with engines running at idle: nothing
	m.set_plane("b77w", false); m._show("fly"); await create_timer(1.0).timeout; print("777 on the runway at idle: puffs ", fx.P.size()); if fx.P.size() > 0: bad += 1
	# 2. full power, brakes on: jet blast picks up dust behind, grey exhaust
	m.inp.throttle = 1.0; m.inp.brake = 1.0; await create_timer(3.0).timeout; var n: int = fx.P.size(); var behind := 0
	for p in fx.P:
		if Vector2(p.x - m.s.p[0], p.z - m.s.p[2]).length() > 20: behind += 1
	print("777 full power on the brakes: puffs ", n, ", of them further than 20 m ", behind, ", jets ", fx.R.jets.size()); if n < 10 or behind < 8: bad += 1
	m.inp.throttle = 0.0; await create_timer(6.0).timeout; print("  6 s after idle: puffs ", fx.P.size())
	# 3. landing roll, wheels locked: tyre smoke
	m.set_plane("f22", false); m._show("fly"); m.s.v[0] = 0.0; m.s.v[2] = -70.0; m.inp.brake = 1.0; m.inp.throttle = 0.0; await create_timer(0.7).timeout; print("F-22 braking hard at 136 kt: puffs ", fx.P.size(), ", skid ", m.s.skid); if fx.P.size() < 3: bad += 1
	# 4. cold start at a stand
	m.set_plane("c172", false); m.start("stand"); m._show("fly"); await create_timer(0.3).timeout; var before: int = fx.P.size(); print("  ", m.sys.engines(true, m.P)); var most := 0
	for k in 40: await create_timer(0.25).timeout; most = maxi(most, fx.P.size())
	print("Cessna cold start: puffs before ", before, ", most during the start ", most, ", engine r ", m.sys.E[0].r, " run ", m.sys.run); if most < 2: bad += 1
	# 5. pulling hard in a fighter: ribbons at the tips; high up: white trails
	m.set_plane("f22", true); m._show("fly"); m.s.p[1] = 3000.0; m.s.v[2] = -220.0; m.inp.throttle = 1.0; m.kb.y = 1.0; await create_timer(1.2).timeout
	print("F-22 pulling ", snappedf(m.s.g, 0.1), " g: tip ribbon points ", fx.tips[0].pts.size(), " shown ", fx.tips[0].o.visible, ", strake shown ", fx.strakes[0].o.visible, ", vapour ", snappedf(fx.R.vap, 0.01)); if not fx.tips[0].o.visible: bad += 1
	m.kb.y = 0.0; m.s.p[1] = 10000.0; m.s.v[1] = 0.0; await create_timer(2.5).timeout; print("at 10 km: trail shown ", fx.trails[0].o.visible, " points ", fx.trails[0].pts.size()); if not fx.trails[0].o.visible: bad += 1
	# 6. a crash on land: fire, then black smoke
	m.s.p[1] = m.World.height(m.s.p[0], m.s.p[2]) + 30.0; m.s.v[1] = -90.0; await create_timer(1.5).timeout; var hot := 0
	for p in fx.P: hot += 1 if p.hot > 0 else 0
	print("crashed '", m.s.crashed, "': puffs ", fx.P.size(), ", glowing ", hot); if str(m.s.crashed) != "" and fx.P.size() < 20: bad += 1
	print("wrong: ", bad); quit()

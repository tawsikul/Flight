extends SceneTree
## the range is found and built, every fighter hits a target on the ground and a drone, a friend's missile can be fooled, and new ones are loaded
func _init() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await create_timer(0.5).timeout; m.weather.choose("clear"); var bad := 0; var A = m.arms; Engine.time_scale = 2.0
	for id in ["f16", "f22", "f35", "mig29", "su35"]:
		m.set_plane(id, false); m._show("fly"); m.start("range"); await create_timer(0.5).timeout; var line: String = id + ": "
		for w in [0, 1]:
			var L: Array = A.R.T if w == 0 else A.D; var q = L[0]
			for x in L: if x.down <= 0 and x.p.distance_to(A._pos()) < q.p.distance_to(A._pos()): q = x
			A.lock(q); var t := 0.0; var shot := 0
			while A.T != null and t < 240 and m.s.crashed == "":
				await create_timer(0.5).timeout; t += 0.5
				if A.T != null and A.run.get("ready", false): m._tap("bShoot"); shot += 1
			line += "%s %s after %.0f s, %d fired; " % [q.name, "hit" if q.down > 0 else "NOT hit", t, shot]
			if q.down <= 0 or m.s.crashed != "": bad += 1; line += " crashed '%s' " % m.s.crashed
			await create_timer(2.0).timeout
		print(line, "scars ", A.scars.size(), ", left ", A.left)
	# a missile that comes for me, with and without flares
	var got := 0
	for i in 6:
		m.set_plane("f16", "high"); m._show("fly"); m.start("high"); await create_timer(0.3).timeout; var b = A.Shot.new(); b.k = 2; b.p = A._pos() + Vector3(0, 300, 3800); b.v = Vector3(0, 0, -600); b.tg = A.ME; b.id = 1000 + i; b.from = "x"; A._add(b); var warned := false; var t := 0.0
		while A.shots.has(b) and t < 30: await create_timer(0.25).timeout; t += 0.25; warned = warned or A.alarm.visible; if i > 2 and int(t * 4) % 8 == 0: A.flare()
		var hurt: float = m.s.dmg[0] + m.s.dmg[1] + m.s.dmg[2] + m.s.dmg[3]; print("missile at me %s flares: warned %s, damage %.1f, fooled %s" % ["with" if i > 2 else "without", warned, hurt, b.lost]); if i <= 2 and hurt > 0: got += 1
		if not warned: bad += 1
	if got < 2: bad += 1
	m.start(false); m.parked = true; A.left = 0; await create_timer(1.0).timeout; m._tap("bLoad"); await create_timer(8.5).timeout; print("loaded: ", A.left); if A.left != 6: bad += 1
	print("wrong: ", bad); quit()

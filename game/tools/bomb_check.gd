extends SceneTree
## the B-2: every target in one pass, then bombs by hand
func _init() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await create_timer(0.5).timeout; m.weather.choose("clear"); var bad := 0; var A = m.arms; Engine.time_scale = 3.0
	m.set_plane("b2", false); m._show("fly"); m.start("range"); await create_timer(0.5).timeout
	A.lock(A.R.T[0]); var t := 0.0; var was := ""; var wide := 0.0
	while A.T != null and t < 400 and m.s.crashed == "":
		await create_timer(0.25).timeout; t += 0.25; wide = maxf(wide, m.model.bay)
		if A.T != null and A.run.st != was: was = A.run.st; print("%.0f s %s  %s left %d" % [t, was, A.run.why, A.left])
	print("one target: ", "hit" if A.R.T[0].down > 0 else "NOT hit", " doors ", wide, " crash '", m.s.crashed, "'"); if A.R.T[0].down <= 0 or wide < 0.8 or m.s.crashed != "": bad += 1
	m.start("range"); await create_timer(0.5).timeout; var L: Array = A.R.T; A.lock(L[0], L); t = 0.0
	while A.T != null and t < 700 and m.s.crashed == "": await create_timer(0.25).timeout; t += 0.25
	var k: int = L.filter(func(q) -> bool: return q.down > 0).size(); print("all: ", k, " of ", L.size(), " hit in ", t, " s, left ", A.left, " crash '", m.s.crashed, "'"); if k < 3: bad += 1
	m.start("range"); await create_timer(0.5).timeout; m.sys.engage(true, m.s, m._heading()); A.bombs(true); await create_timer(2.6).timeout; A.bombs(false); print("by hand: left ", A.left, " ring ", A.ring != null and A.ring.visible); if A.left > 14 or A.left < 10: bad += 1
	await create_timer(6.0).timeout; if A.open: bad += 1; print("doors still open")
	print("wrong: ", bad); quit()

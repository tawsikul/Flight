extends SceneTree
## with the real browser game in the same sky (check/meet_web.py): I ask them to lead; then they ask me; both must end side by side
var m; var bad := 0
func no(what: String, ok: bool) -> void: print("G: ", "" if ok else "** NOT ", what); if not ok: bad += 1
func until(f: Callable, most: float) -> bool:
	var t := Time.get_ticks_msec(); while not f.call() and Time.get_ticks_msec() - t < most * 1000: await create_timer(0.1).timeout
	return f.call()
func _init() -> void:
	var code := ""; var role := 1; var plane := "b77w"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("sky="): code = a.substr(4)
		if a.begins_with("role="): role = int(a.substr(5))
		if a.begins_with("as="): plane = a.substr(3)
	m = load("res://main.tscn").instantiate(); root.add_child(m); await create_timer(0.5).timeout; m.weather.choose("clear"); m.pilot = "Godot One"; m._set_plane(plane, "stand"); m._show("fly"); m.start("high" if "high" in OS.get_cmdline_user_args() else "far"); m.net.join(code)
	no("a friend is there", await until(func(): return m.net.peers.size() > 0 and m.friends.others.size() > 0, 40)); var k: String = m.net.peers.keys()[0]; await create_timer(2.0).timeout
	if role < 3:
		var go := func(f: Callable) -> Callable: return f
		var L: Array = m.meet.menu(go); print("G: ", L.map(func(x): return x[0])); L[role - 1][3].call(); no("said yes", await until(func(): return m.meet.M != null, 15))
	else: no("they asked: " + m.meet.word.text, await until(func(): return m.meet.ask != null and m.meet.box.visible, 30)); m.meet.answer(true); no("begun", m.meet.M != null)
	var t := 0.0; var was := ""
	while t < 170:
		await create_timer(1.0).timeout; t += 1; var J: Dictionary = m.meet.M if m.meet.M != null else {}; var d = m.net.peers.get(k); var o = m.friends.others.get(k)
		var st := "%s %s" % [J.get("role", "-"), J.get("st", "flock " + m.flock.J.stage if m.flock.J != null else "done")]
		if st != was or int(t) % 15 == 0: print("G: %3d s %s, %d m apart, %d kt, roll %d, height %d" % [t, st, (o.model.position - Vector3(m.s.p[0], m.s.p[1], m.s.p[2])).length() if o != null else -1, m.s.ias * 1.94384, rad_to_deg(m.Phys.attitude(m.s).z), m.s.p[1]]); was = st
		if m.s.crashed != "": no("crashed " + m.s.crashed, false); break
		if J.is_empty() and m.flock.J != null and m.flock.J.held > 8: no("on the wing, off by %.1f m" % m.flock.J.E, true); break
		if J.is_empty() and m.flock.J == null: no("they are on my wing", (o.model.position - Vector3(m.s.p[0], m.s.p[1], m.s.p[2])).length() < 180); break
	no("in time", t < 169); print("G: wrong: ", bad); quit()

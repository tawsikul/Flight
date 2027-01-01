extends SceneTree
## every cockpit: which levers were found, how many switches do something, and does a finger on a switch find that switch?
const Pit := preload("res://src/pit.gd"); const Sys := preload("res://src/systems.gd")
func _init() -> void:
	await process_frame
	var wrong := 0; var vp := Vector2(1180, 820)
	for id in ["c172", "f16", "f22", "f35", "a388", "a359", "b77w", "b789", "sr71", "conc", "mig29", "su35", "a225"]:
		var t := Time.get_ticks_msec(); var p := Pit.new(); root.add_child(p); p.setup(id); var y := Sys.new(); p._fingers(y); var inp := {"brake": 1.0}; p.agree(y, inp); var ms := Time.get_ticks_msec() - t; var hit := 0; var n := 0; var roles := {}
		for w in p.sw:
			if w.role != "": roles[w.role] = 1
			var d: Vector3 = w.at
			if d.length() < 0.15: continue
			p.eyes = Transform3D(Basis.looking_at(d.normalized(), Vector3.UP if absf(d.normalized().y) < 0.95 else Vector3.BACK), Vector3.ZERO); var s: Vector3 = p._spot(w.at, vp, 40.0); n += 1; var f = p.switch_at(Vector2(s.x, s.y), vp, 40.0)
			if f != null and (is_same(f, w) or (f.at as Vector3).distance_to(w.at) < 0.03): hit += 1
			var was: float = w.to; p.flip(w, 0); var P := {"engines": 2, "kind": "airliner", "id": id}
			if w.role != "" and not str(w.role).begins_with("ap") and not str(w.role).begins_with("t"): y.moved(w.role, w.to, w, P, inp)
		p.sync({"rev": 0.0, "thr": 0.5, "gear": 1.0, "elev": 0.3, "ail": 0.2, "rud": 0.1}, 0.016)
		for l in p.levers:
			p.eyes = Transform3D(Basis.looking_at((Pit.place(p.levers[l].p.an, p.val) * p.levers[l].grip).normalized()), Vector3.ZERO); var a: float = p.along(l, vp / 2, vp, 40.0)
			if l == "thr" and absf(a - 0.5) > 0.13: print("  power lever reads ", a, " instead of 0.5"); wrong += 1
		if n > 0 and hit < n * 0.9: wrong += 1
		print("%s: %d ms, levers %s, %d of %d switches found under the finger, jobs: %d" % [id, ms, p.levers.keys(), hit, n, roles.size()]); p.free()
	print("wrong: ", wrong); quit()

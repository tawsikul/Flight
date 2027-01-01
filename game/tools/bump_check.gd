extends SceneTree
## the same overlaps as the browser game, and two planes that really hit each other
const Bump := preload("res://src/bump.gd")
func _init() -> void:
	var bad := 0; var worst := 0.0; var t0 := Time.get_ticks_usec(); var R: Array = JSON.parse_string(FileAccess.get_file_as_string("/tmp/meet_ref.json")) if FileAccess.file_exists("/tmp/meet_ref.json") else []
	for o in R:
		var c = Bump.meet(o.a, Quaternion(o.qa[0], o.qa[1], o.qa[2], o.qa[3]), o.b, Quaternion(o.qb[0], o.qb[1], o.qb[2], o.qb[3]), Vector3(o.d[0], o.d[1], o.d[2]))
		if (c == null) != (o.m == null): bad += 1; continue
		if c != null: worst = maxf(worst, maxf((c[0] - Vector3(o.m.n[0], o.m.n[1], o.m.n[2])).length(), maxf((c[1] - Vector3(o.m.c[0], o.m.c[1], o.m.c[2])).length(), absf(c[2] - o.m.pen))))
	print(R.size(), " overlaps, different: ", bad, ", furthest off ", snappedf(worst, 0.0001), ", ", snappedf((Time.get_ticks_usec() - t0) / 1000.0 / maxi(1, R.size()), 0.01), " ms each"); if worst > 0.02: bad += 1
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await create_timer(0.5).timeout; m.weather.choose("clear"); m.set_plane("f16"); m._show("fly")
	for q in [[3.0, "a tap"], [40.0, "a hard hit"]]:
		m.start(true); await create_timer(0.2).timeout; m.bump.seen.clear(); m.bump.quiet = 0.0; var s = m.s; var v0 := Vector3(s.v[0], s.v[1], s.v[2]); var side := Vector3(s.v[2], 0, -s.v[0]).normalized(); var at := Vector3(s.p[0], s.p[1], s.p[2]) + side * 30; var Q := Quaternion(s.q[0], s.q[1], s.q[2], s.q[3]); var now: float = Bump.Net.now(); var t := 0.0; var hit := false
		while t < 30.0 / q[0] + 3 and not hit:
			at -= side * q[0] * 0.0167; now += 16.7; t += 0.0167; if t > 0.02 and t < 0.04: now += 3000
			m.bump.check("x", {"plane": "f16", "v": Vector3(s.v[0], s.v[1], s.v[2]) - side * q[0], "ht": null, "r": 9, "down": false}, "Test", at, Q, now, 0.0167); hit = m.bump.out_ != null and m.bump.out_.m[0] != 0 and (s.v[0] != v0.x or s.v[2] != v0.z)
		print(q[1], " at ", q[0], " m/s: hit ", hit, ", damage ", Array(s.dmg).map(func(x): return snappedf(x, 0.01)), ", crashed '", s.crashed, "', tells ", m.bump.out_.m if m.bump.out_ != null else null); if not hit: bad += 1
		m.bump.out_ = null
	print("wrong: ", bad); quit()

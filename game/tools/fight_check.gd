extends SceneTree
## the fighting screen: one tap locks, the seeker closes, the gun brings a drone down, a friend can always be locked and hears of a hit, the camera lock stays on him
var m; var off := Vector3(0, 0, -600); var nt := 1
var P0 := Vector3.ZERO; var V0 := Vector3.ZERO; var t_was := 0
func _pal() -> void:      # flies straight on by himself
	var s = m.s; var now := Time.get_ticks_msec(); var vv := Vector3(s.v[0], s.v[1], s.v[2]); var q := Quaternion(s.q[0], s.q[1], s.q[2], s.q[3])
	if t_was == 0 or now - t_was > 700: P0 = Vector3(s.p[0], s.p[1], s.p[2]) + vv.normalized() * 600; V0 = vv * Vector3(1, 0, 1)
	else: P0 += V0 * (now - t_was) / 1000.0
	t_was = now; var p := P0
	m.net._put("pal", {"n": "Rafi", "plane": "f22", "t": Time.get_ticks_msec(), "r": 4242, "f": [p.x, p.y, p.z, V0.x, V0.y, V0.z, q.x, q.y, q.z, q.w], "c": [0, 0, 0, 0, 0, 1], "thr": 1.0, "gear": 0.0, "down": 0, "gd": null, "nt": nt})
func _for(t: float, pal: bool) -> void:
	var e := Time.get_ticks_msec() + int(t * 1000)
	while Time.get_ticks_msec() < e:
		if pal: _pal()
		await process_frame
func _init() -> void: _go.call_deferred()
func _go() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await create_timer(0.5).timeout; m.weather.choose("clear"); var bad := 0; var A = m.arms; var F = A.fight
	m.set_plane("f16", "high"); m._show("fly"); m.start("high"); await _for(0.6, false)
	# the gun on a drone that flies just ahead
	var d = A.D[0]; F.lock_next(); print("one tap locks: ", A.T.name if A.T else "nothing"); if A.T == null: bad += 1
	for k in (1 if 'one' in OS.get_cmdline_user_args() else 3):
		m.start("high"); await _for(0.3, false); d = A.D[k]; d.down = 0; d.fall = false; A.lock(d); var tb := Time.get_ticks_msec(); var best := 1e9; F.hp = {}; var on_it := 0.0; var was := tb; m.s.p = PackedFloat64Array([d.p.x - 1500, d.p.y + 100, d.p.z + 1200])
		while d.down <= 0 and Time.get_ticks_msec() - tb < 75000 and m.s.crashed == "":
			var g: float = A._pos().distance_to(d.p); best = minf(best, g); var off_ := rad_to_deg((A._quat() * Vector3(0, 0, -1)).angle_to(F.lead(d) - A._pos())); F.gun = g < 1300 and off_ < 4 and F.heat < 0.95; var nw := Time.get_ticks_msec()
			if off_ < 4: on_it += (nw - was) / 1000.0
			if k == 0 and int(nw / 1500) != int(was / 1500): var D1: Vector3 = (A._quat().inverse() * (F.lead(d) - A._pos())).normalized(); print('    gap ', int(g), ' off ', int(off_), ' body ', D1.snappedf(0.01), ' stick ', snappedf(m.inp.roll, 0.01), ',', snappedf(m.inp.pitch, 0.01), ' thr ', snappedf(m.inp.throttle, 0.01), ' kt ', int(m.s.ias * 1.94), ' g ', snappedf(m.s.g, 0.1), ' mine ', A.run.get('mine'), ' out ', A.run.get('out'), ' safe ', A._safe(), ' h ', int(m.s.p[1]), ' his ', int(d.p.y))
			was = nw; await process_frame
		print("gun on drone %d: down %s after %.0f s, nearest %d m, nose on it %.0f s, hits %s %s" % [k, d.down > 0, (Time.get_ticks_msec() - tb) / 1000.0, best, on_it, F.hp, m.s.crashed]); if d.down <= 0: bad += 1
	F.gun = false; A.unlock(true)
	# a friend who had said "friends cannot lock me"
	await _for(1.0, true); F.lock_next(); print("locked ", A.T.name if A.T else "nobody", ", his wish not to be locked: ", m.net.peers.pal.nt); if A.T == null or A.T.id != "pal": bad += 1
	var t0 := Time.get_ticks_msec(); while A.T != null and not A.run.ready and Time.get_ticks_msec() - t0 < 9000: _pal(); await process_frame
	print("seeker closed after %.1f s, ready %s" % [(Time.get_ticks_msec() - t0) / 1000.0, A.run.get("ready", false)]); if not A.run.get("ready", false): bad += 1
	F.hp = {}; for i in 8: F.gun = true; await _for(0.5, true); print('   gun ', F.gun, ' rounds ', F.fly.size(), ' heat ', F.heat, ' hits ', F.hp, ' at ', (F.fly[0][0] - A._pos()).length() if F.fly.size() else -1, ' age ', F.fly[0][2] if F.fly.size() else -1, ' span ', A.T.p.distance_to(A._pos()) if A.T else -1, ' beside ', F.fly.map(func(b): var l: Vector3 = A._quat().inverse() * (b[0] - A.T.p); return l.round()) if A.T else 0, ' nose off ', rad_to_deg((A._quat() * Vector3(0,0,-1)).angle_to(F.lead(A.T) - A._pos())) if A.T else 0)
	F.gun = false; var told: Dictionary = A.report(); print("his game hears of it: ", told.has("bb"), " says: ", m.H.t.say.text); if not told.has("bb"): bad += 1
	# the camera lock
	m.watch_next(); await _for(0.5, true); var w: float = m.cam.global_position.distance_to(m.friends.others.pal.model.position); print("watching ", m.watch, " with ", m.cams.cur, ", ", roundi(w), " m from him"); if m.watch != "pal" or m.cams.cur != "w_both": bad += 1
	for c in ["w_zoom", "w_spot", "w_fly", "w_side", "w_chase"]:
		m.cams.pick(c); await _for(0.5, true); var p: Vector3 = m.friends.others.pal.model.position; var v: Vector3 = m.cam.global_transform.affine_inverse() * p; var aim := rad_to_deg(Vector3(0, 0, -1).angle_to(v)); print("  ", c, ": he is ", snappedf(aim, 0.1), " degrees from the middle, lens ", snappedf(m.cam.fov, 0.1)); if aim > m.cam.fov * 0.5: bad += 1
	m.watch_next(); await _for(0.2, true); print("off again: ", m.watch == "", " ", m.cams.cur); if m.watch != "": bad += 1
	m.watch_next(); await _for(0.2, true); m.net.peers.erase("pal"); m.friends.others.pal.model.visible = false; await _for(0.3, false); print("he left: camera ", m.cams.cur); if m.cams.cur.begins_with("w_"): bad += 1
	print("wrong: ", bad); quit()

extends SceneTree
## many pictures in one run: my plane in the air with the flames lit, a pretend friend near it, seen by each of these cameras.
## args after --: plane=f16 pal=f22 time=sunset wx=fair at=x,y,z (the friend: right, up, back of me, metres) cams=back,w_both,... thr=1 (0.5: no flames) lock (fighting screen)
var m; var O := {"plane": "f16", "pal": "f22", "time": "sunset", "wx": "fair", "at": "14,5,45", "cams": "back,w_both,w_zoom,w_side", "thr": "1", "v": "260", "hdg": "150", "h": "1600"}
func _init() -> void: _go.call_deferred()
func _pal() -> void:
	var s = m.s; var q := Quaternion(s.q[0], s.q[1], s.q[2], s.q[3]); var a: PackedFloat64Array = (O.at as String).split_floats(","); var p := Vector3(s.p[0], s.p[1], s.p[2]) + q * Vector3(a[0], a[1], a[2]); var q2 := q * Quaternion(Vector3(0, 0, 1), 0.35)
	m.net._put("pal", {"n": "Rafi", "plane": O.pal, "t": Time.get_ticks_msec(), "r": 4242, "f": [p.x, p.y, p.z, s.v[0], s.v[1], s.v[2], q2.x, q2.y, q2.z, q2.w], "c": [0, 0, 0, 0, 0, float(O.thr)], "thr": 1.0, "gear": 0.0, "down": 0, "gd": null})
func _go() -> void:
	for a in OS.get_cmdline_user_args(): if a.contains("="): O[a.get_slice("=", 0)] = a.get_slice("=", 1)
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame
	m.set_plane(O.plane, false); m._show("fly"); m.start(false); m.weather.choose(O.wx); m.set_hour(O.time) if m.has_method("set_hour") else m.world.set_time(O.time)
	var h := deg_to_rad(float(O.hdg)); var s = m.s; var V := float(O.v); var q := Quaternion(Vector3.UP, -h); s.p = PackedFloat64Array([0.0, float(O.h), 0.0]); s.q = PackedFloat64Array([q.x, q.y, q.z, q.w]); s.v = PackedFloat64Array([sin(h) * V, 0.0, -cos(h) * V]); s.wheels_down = 0; s.gear = 0.0; m.inp.gear = 0; s.thr = float(O.thr); s.burner = 1.0 if float(O.thr) > 0.9 else 0.0; m.inp.throttle = float(O.thr); m.parked = false; m.inp.brake = 0.0
	if "lock" in OS.get_cmdline_user_args():
		for i in 4: _pal(); await process_frame
		m.arms.lock(m.arms.foe("pal"))
		if O.has("lk"): m.arms.run.lk = float(O.lk)
	for c in O.cams.split(","):
		for i in (9 if c != "w_fly" else 12):
			_pal(); await process_frame
			if i == 1:
				if c.begins_with("w_"): m.watch = "pal"; m.cams.watching = true
				m.cams.pick(c)
			if not "buttons" in OS.get_cmdline_user_args(): m.H.visible = false
		root.get_texture().get_image().save_png("/tmp/v_%s.png" % c); print("saved ", c, " ", m.cams.cur, " ", m.cam.fov)
	quit()

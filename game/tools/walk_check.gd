extends SceneTree
# Getting out, walking round the plane and getting back in: the walker never ends up inside the plane or a building,
# the buttons say the right thing, and the camera is at eye height.
func _init() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m)
	await create_timer(0.5).timeout
	var bad := 0
	for id in ["c172", "b77w", "f22", "a388", "conc"]:
		m.weather.choose("clear"); m.set_plane(id, "stand"); m._show("fly"); m.start("stand"); await create_timer(0.6).timeout
		var c = m.crew; m._tap("bOut"); await create_timer(0.3).timeout
		var d0 := Vector2(c.x - m.s.p[0], c.z - m.s.p[2]).length(); var eye: float = m.cam.global_position.y - c.y
		var line := "%s: out %s, %.1f m from the plane, blocked there %s, eyes at %.2f m, camera '%s', button '%s' shown %s" % [id, c.on, d0, c.blocked(c.x, c.z), eye, m.cams.cur, m.H.b.bOut.t.text if "t" in m.H.b.bOut else "?", m.H.b.bOut.visible]
		if not c.on or c.blocked(c.x, c.z) or eye < 1.4 or eye > 1.9: bad += 1
		# walk straight at the plane for 12 seconds: the body must stop at it
		var to := Vector2(m.s.p[0] - c.x, m.s.p[2] - c.z).normalized(); c.cam_yaw = atan2(-to.x, -to.y); c.yaw = c.cam_yaw; m.look = Vector2.ZERO; m.pad_l = Vector2(0, -0.6); var steps0: int = c.step
		await create_timer(12.0).timeout
		var d1 := Vector2(c.x - m.s.p[0], c.z - m.s.p[2]).length(); var inside: bool = c.blocked(c.x, c.z)
		line += "; walked at it: now %.1f m away, inside something %s, steps %d" % [d1, inside, c.step - steps0]
		if inside or c.step == steps0: bad += 1
		# run away for 8 seconds, then back
		m.pad_l = Vector2(0, 1.0); await create_timer(0.2).timeout; c.cam_yaw += PI; m.pad_l = Vector2(0, -1.0); await create_timer(8.0).timeout
		var d2 := Vector2(c.x - m.s.p[0], c.z - m.s.p[2]).length(); line += "; ran off to %.1f m at %.1f m/s, near %s" % [d2, absf(c.speed), c.near()]
		m._tap("bOut"); await create_timer(0.2).timeout; var still: bool = c.on
		c.cam_yaw += PI; await create_timer(9.5).timeout; m.pad_l = Vector2.ZERO; await create_timer(0.5).timeout
		line += "; far away 'Get in' kept me out %s; back at %.1f m, near %s" % [still, Vector2(c.x - m.s.p[0], c.z - m.s.p[2]).length(), c.near()]
		if c.near(): m._tap("bOut"); await create_timer(0.3).timeout
		line += "; in again %s, camera '%s'" % [not c.on, m.cams.cur]
		if c.on or not still: bad += 1
		print(line)
	# a friend's message with a walker in it goes through the net code unharmed
	var d = m.Net.read({"f": [0, 0, 0, 0, 0, 0, 0, 0, 0, 1], "t": 5, "r": 3, "plane": "c172", "w": [1.5, 14.0, 2.5, 0.3, 9.0]})
	print("net read w: ", d.w, "; report now: ", m.crew.report())
	print("wrong: ", bad); quit(0)

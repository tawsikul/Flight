extends SceneTree
# The push back plan: the first idea must be a way the tug can go, and the tug must bring the plane to the outline.
func _init() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m)
	await create_timer(0.5).timeout
	var bad := 0; Engine.time_scale = 8.0
	for id in ["b77w", "c172", "f22"]:
		m.set_plane(id, "stand"); m._show("fly"); await create_timer(2.0).timeout
		m._tap("bPush"); var B = m.H.big; var c: Dictionary = B.curve(); var G: Dictionary = B.G.duplicate(); var me: Dictionary = m._me_now()
		print(id, ": at ", m.stand.get("name", "?"), "; plan open: ", B.open, ", first idea ", "fits" if c.ok else "does NOT fit (" + c.why + ")", ": ", snappedf(Vector2(G.x - me.x, G.z - me.z).length(), 0.1), " m away, turned ", roundi(rad_to_deg(wrapf(G.h - me.h, -PI, PI))), " deg; sticks hidden: ", not m.H.stL.visible)
		# turn the outline a quarter and move it: still a way?
		B._spin(15); B._spin(15); var c2: Dictionary = B.curve(); G = B.G.duplicate()
		print("   turned 30 deg: ", "fits" if c2.ok else c2.why)
		if not c2.ok: B._spin(-15); B._spin(-15); G = B.G.duplicate()
		B._send(); var t := 0.0
		while m.tug != null and t < 200: await create_timer(0.5).timeout; t += 0.5
		me = m._me_now(); var off := Vector2(G.x - me.x, G.z - me.z).length(); var dh := rad_to_deg(wrapf(G.h - me.h, -PI, PI))
		print("   after ", t, " s: ", snappedf(off, 0.1), " m from the outline, nose ", snappedf(dh, 0.1), " deg off, plan closed: ", B.open == "", ", brake on: ", m.parked, ", on hard ground: ", m.World.paved(me.x, me.z))
		if not c.ok or B.open != "" or off > maxf(3.0, m.P.length * 0.12) or absf(dh) > 12 or m.tug != null: bad += 1
	# the map itself
	m._tap("bMap"); print("map open: ", m.H.big.open, "  title: ", m.H.big.title.text); m.H.big.close()
	print("wrong: ", bad); Engine.time_scale = 1.0; quit(1 if bad else 0)

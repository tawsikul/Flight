extends SceneTree
# pictures of the SR-71 that builds itself: args at=0.1,0.3,... (1.5 = finished and see-through at 1)
func _init() -> void: _go.call_deferred()
func _go() -> void:
	var at := "0.06,0.2,0.33,0.46,0.56,0.66,0.78,0.9"
	for a in OS.get_cmdline_user_args(): if a.begins_with("at="): at = a.substr(3)
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_plane("sr71", false); m.start("stand"); m._show("home"); m._set_time("morning"); m.weather.choose("fair"); for i in 3: await process_frame
	var t0 := Time.get_ticks_msec(); m._tap("hLook"); print("built in ", Time.get_ticks_msec() - t0, " ms, pieces ", m.xray.n)
	for q in at.split(","):
		var v := float(q); m.xray.play = false; m.xray.see = v > 1.0; m.xray.t = minf(v, 1.0) if v <= 1.0 else v - 1.0; m.xray.end_t = 9.0; m.xray.yaw = 0.75; m.xray.pitch = 0.25
		for i in 3: await process_frame
		root.get_texture().get_image().save_png("/tmp/x_%s.png" % q); print("saved ", q)
	quit()

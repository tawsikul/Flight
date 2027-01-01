extends SceneTree
# The painted ground: paint the Dhaka airport square at three levels, time it, and save the pictures to look at.
func _init() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await create_timer(0.5).timeout
	var E = m.globe.E
	for q in [[14, 12306, 7074], [15, 24613, 14149], [16, 49226, 28298], [16, 49227, 28299]]:
		var t0 := Time.get_ticks_msec(); var im = await E._painted(q[0], q[1], q[2], 100.0, Callable())
		if im is Image: im.save_png("/tmp/paint_%d.png" % q[0] if q[1] != 49227 else "/tmp/paint_16b.png"); print("level ", q[0], ": ", Time.get_ticks_msec() - t0, " ms, ", im.get_width(), "x", im.get_height(), " format ", im.get_format())
		else: print("level ", q[0], ": no picture (", im, ")")
	quit(0)

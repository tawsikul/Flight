extends SceneTree
## the packets are the same as the browser's, bit for bit; a picked song plays, slowed or not, and a friend's packets come out of a loudspeaker
func _init() -> void:
	var bad := 0; var M = load("res://src/music.gd")
	if FileAccess.file_exists("/tmp/ad.json"):
		var J = JSON.parse_string(FileAccess.get_file_as_string("/tmp/ad.json")); var S := [0, 0]
		for k in 3:
			var f := PackedFloat32Array(); f.resize(4454)
			for i in 4454: f[i] = 0.7 * sin((k * 4410 + i) * 0.13) * sin(i * 0.0011)
			var t := Time.get_ticks_usec(); var a: String = M.squeeze(f, S); print("packet ", k, " same as the browser: ", a == J.out[k], ", ", (Time.get_ticks_usec() - t) / 1000.0, " ms"); if a != J.out[k]: bad += 1
		var o: PackedFloat32Array = M.open(J.out[2]); var off := 0.0; var n := 0
		for i in range(0, o.size(), 97): off = maxf(off, absf(o[i] - J.o[n])); n += 1
		print("unpacked: largest difference ", off); if off > 1e-4: bad += 1
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await create_timer(0.6).timeout; m._show("fly"); m.start(false); var U = m.music
	U.add(FileAccess.get_file_as_bytes("/tmp/tone.mp3"), "Test tone.mp3"); await create_timer(1.0).timeout; print("on ", U.on, ", song ", U.cur.get("name"), ", place ", snappedf(U.el.get_playback_position(), 0.1), ", loud ", snappedf(U.loud_, 0.01), ", menu ", U.menu(func() -> void: pass).map(func(q) -> String: return q[0])); if not U.on or U.loud_ < 0.1: bad += 1
	m._tap("bSong"); await create_timer(0.2).timeout; print("menu open ", m.H.menu.visible)
	if FileAccess.file_exists("/tmp/ad.json"):
		var J = JSON.parse_string(FileAccess.get_file_as_string("/tmp/ad.json")); for k in 8: U.on_music("x", J.out[k % 3], 100 + k, 0)
		var F = U.from.x; U._feed(F); print("friend: waiting ", F.wait.size(), ", playing ", F.ready); if not F.ready: bad += 1
	U.drop(U.cur); print("taken out, songs left ", U.songs.size()); print("wrong: ", bad); quit()

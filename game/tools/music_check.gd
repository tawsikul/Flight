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
	for q in U.songs.duplicate(): U.drop(q)
	var B := FileAccess.get_file_as_bytes("/tmp/tone.mp3"); U.add_all([[B, "First tone.mp3"], [B, "content://media/document/audio:Second tone.mp3"], [B, "1234"], [PackedByteArray([1, 2, 3]), "broken.mp3"]]); await create_timer(0.6).timeout
	print("songs ", U.songs.map(func(q) -> String: return q.name), ", on ", U.on, " ", U.cur.get("name")); if U.songs.size() != 3 or not U.on: bad += 1
	U.next(); print("next: ", U.cur.name); if U.cur.name != "Second tone": bad += 1
	U.el.finished.emit(); await create_timer(0.1).timeout; print("at the end of it: ", U.cur.name); if U.cur.path != U.songs[2].path: bad += 1
	U.next(); if U.cur.path != U.songs[0].path: bad += 1
	U.next(-1); if U.cur.path != U.songs[2].path: bad += 1
	U.again_ = "mix"; var heard := {}
	for i in 3: U.next(); heard[U.cur.path] = 1
	print("mixed: ", heard.size(), " different ones of 3"); U.again_ = "all"
	m.set_plane("f16", false); await create_timer(0.3).timeout; print("in another aircraft: on ", U.on, ", songs ", U.songs.size()); if not U.on or U.songs.size() != 3: bad += 1
	var V = load("res://src/music.gd").new(); V.m = m; V.craft = "c172"; var cfg := ConfigFile.new(); cfg.load("user://flight.cfg"); V.order = cfg.get_value("song", "order", {}); V.scan(); print("after starting again: ", V.songs.map(func(q) -> String: return q.name)); if V.songs.size() != 3 or V.songs[0].name != "First tone": bad += 1
	m._tap("bSong"); await create_timer(0.2).timeout; print("menu open ", m.H.menu.visible)
	if FileAccess.file_exists("/tmp/ad.json"):
		var J = JSON.parse_string(FileAccess.get_file_as_string("/tmp/ad.json")); for k in 8: U.on_music("x", J.out[k % 3], 100 + k, 0)
		var F = U.from.x; U._feed(F); print("friend: waiting ", F.wait.size(), ", playing ", F.ready); if not F.ready: bad += 1
	m._tap("bMusic"); await create_timer(0.2).timeout; print("menu in flight ", m.H.menu.visible, " lines ", m.H.menu.get_node("V").get_child_count()); m.H.open_menu("bMusic", U.list(Callable(), true)); for q in U.songs.duplicate(): U.drop(q)
	print("taken out, songs left ", U.songs.size()); if U.songs.size() != 0: bad += 1
	print("wrong: ", bad); quit()

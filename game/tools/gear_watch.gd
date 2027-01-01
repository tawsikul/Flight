extends SceneTree
# Standing still and rolling slowly: do the legs, wheels and wheel doors stay where they should from one picture to the next?
func _init() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m)
	await create_timer(0.5).timeout
	var ids: Array = ["c172", "b77w", "f22", "a388", "f16", "su35"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("ids="): ids = Array(a.substr(4).split(","))
	for id in ids:
		m.weather.choose("clear"); m.set_plane(id, false); m._show("fly"); m.start(false); await create_timer(4.0).timeout
		for phase in ["still", "roll"]:
			if phase == "roll": m.parked = false; m.inp.throttle = 0.35; await create_timer(6.0).timeout
			var lo := {}; var hi := {}; var names: Array = []
			for k in m.model.nodes:
				if str(k).begins_with("gear") or str(k).begins_with("low") or str(k).begins_with("door") or str(k).begins_with("bg") or str(k).begins_with("bw") or str(k).begins_with("ld"): names.append(k)
			var c0 := [1e9, 1e9, 1e9]; var c1 := [-1e9, -1e9, -1e9]; var q0 := [1e9, 1e9, 1e9]; var q1 := [-1e9, -1e9, -1e9]; var by0 := 1e9; var by1 := -1e9; var wy0 := 1e9; var wy1 := -1e9
			for f in 90:
				await process_frame
				for i in 3: c0[i] = minf(c0[i], m.s.comp[i]); c1[i] = maxf(c1[i], m.s.comp[i]); q0[i] = minf(q0[i], m.s.sq[i]); q1[i] = maxf(q1[i], m.s.sq[i])
				for k in names:
					var y: float = m.model.nodes[k].position.y - m.model.home[k].y
					lo[k] = minf(lo.get(k, 1e9), y); hi[k] = maxf(hi.get(k, -1e9), y)
				var g: float = m.World.height(m.model.position.x, m.model.position.z); by0 = minf(by0, m.model.position.y - g); by1 = maxf(by1, m.model.position.y - g)
				if not m.model.wheel_sets.is_empty():
					var ws = m.model.wheel_sets[0]; var t: Transform3D = (ws[0] as MultiMeshInstance3D).global_transform * (ws[0] as MultiMeshInstance3D).multimesh.get_instance_transform(0); wy0 = minf(wy0, t.origin.y - g); wy1 = maxf(wy1, t.origin.y - g)
			var moved := []
			for k in names:
				if hi[k] - lo[k] > 0.0005 or absf(hi[k]) > 0.0005: moved.append("%s %.3f..%.3f" % [k, lo[k], hi[k]])
			print(id, " ", phase, " ", snappedf(Vector2(m.s.v[0], m.s.v[2]).length(), 0.1), " m/s: comp ", [snappedf(c0[0], 0.001), snappedf(c1[0], 0.001), snappedf(c0[1], 0.001), snappedf(c1[1], 0.001)], " sq ", [snappedf(q0[1], 0.001), snappedf(q1[1], 0.001)], " body height ", snappedf(by0, 0.001), "..", snappedf(by1, 0.001), " first wheel ", snappedf(wy0, 0.001), "..", snappedf(wy1, 0.001), "  parts lifted: ", moved, " stand ", m.model.stand)
	quit(0)

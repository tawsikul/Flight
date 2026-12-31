extends SceneTree
## packs the cockpits taken out of the browser game (check/bake_in.py) into one scene file each: pits/<id>.scn. Run once: godot --headless --path . -s tools/pits.gd
func _init() -> void:
	for f in DirAccess.get_files_at("/home/claude/fg/pits_cut"):
		if not f.ends_with(".json"): continue
		var id := f.get_basename(); var H: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("/home/claude/fg/pits_cut/" + f)); var B := FileAccess.get_file_as_bytes("/home/claude/fg/pits_cut/%s.bin" % id); var root := Node3D.new(); root.name = "pit"; var i := 0
		for m in H.meshes:
			var g: Array = []
			for q in m.at: g.append(B.slice(q[0], q[0] + q[1]))
			var P := (g[0] as PackedByteArray).to_vector3_array(); var N := (g[1] as PackedByteArray).to_vector3_array(); var U := (g[2] as PackedByteArray).to_vector2_array(); var C := PackedColorArray(); C.resize(P.size()); var c: PackedByteArray = g[3]
			for k in P.size(): C[k] = Color8(c[k * 4], c[k * 4 + 1], c[k * 4 + 2], c[k * 4 + 3]); N[k] = N[k].normalized()
			for k in U.size(): U[k].y = 1.0 - U[k].y
			var S := (g[4] as PackedByteArray).to_float32_array(); var X := PackedVector2Array(); X.resize(P.size())
			for k in S.size(): X[k] = Vector2(S[k], 0)
			var I := (g[5] as PackedByteArray).to_int32_array()
			for k in range(0, I.size(), 3): var t := I[k + 1]; I[k + 1] = I[k + 2]; I[k + 2] = t      # this engine wants them the other way round
			var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = P; a[Mesh.ARRAY_NORMAL] = N; a[Mesh.ARRAY_COLOR] = C; a[Mesh.ARRAY_TEX_UV] = U; a[Mesh.ARRAY_TEX_UV2] = X; a[Mesh.ARRAY_INDEX] = I
			var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, 0 if m.sw else Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)      # the switches' numbers must stay exact
			var mi := MeshInstance3D.new(); mi.name = "p%d" % i; mi.mesh = am; root.add_child(mi); mi.owner = root; i += 1
		var s := PackedScene.new(); s.pack(root); print(id, " ", ResourceSaver.save(s, "res://pits/%s.scn" % id, ResourceSaver.FLAG_COMPRESS), " ", FileAccess.get_file_as_bytes("res://pits/%s.scn" % id).size() / 1024, " kB")
	quit()

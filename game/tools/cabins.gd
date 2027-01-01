extends SceneTree
## packs the cabins taken out of the browser game (check/bake_cabin.py) into one scene file each: cabins/<id>.scn. Run once: godot --headless --path . -s tools/cabins.gd
const DIR := "/home/claude/fg/cabins/"
func _init() -> void:
	for f in DirAccess.get_files_at(DIR):
		if not f.ends_with(".json"): continue
		var id := f.get_basename(); var H: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + f)); var B := FileAccess.get_file_as_bytes(DIR + id + ".bin"); var root := Node3D.new(); root.name = "cabin"; var i := 0
		for m in H.meshes:
			var g: Array = []
			for q in m.at: g.append(B.slice(q[0], q[0] + q[1]))
			var P := (g[0] as PackedByteArray).to_vector3_array(); var N := (g[1] as PackedByteArray).to_vector3_array(); var C := PackedColorArray(); C.resize(P.size()); var c: PackedByteArray = g[2]; var K: PackedByteArray = g[3]
			for k in P.size(): C[k] = Color8(c[k * 4], c[k * 4 + 1], c[k * 4 + 2], K[k] * 16 + 8); N[k] = N[k].normalized() if N[k].length() > 0.01 else Vector3.UP
			var I := (g[5] as PackedByteArray).to_int32_array()
			for k in range(0, I.size(), 3): var t := I[k + 1]; I[k + 1] = I[k + 2]; I[k + 2] = t
			var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = P; a[Mesh.ARRAY_NORMAL] = N; a[Mesh.ARRAY_INDEX] = I
			if m.what == "prints":
				var U := (g[4] as PackedByteArray).to_vector2_array()
				for k in U.size(): U[k].y = 1.0 - U[k].y
				a[Mesh.ARRAY_TEX_UV] = U
			else: a[Mesh.ARRAY_COLOR] = C
			var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, 0 if m.what == "prints" else Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES); m.erase("at"); var bb := am.get_aabb(); m.z = [snappedf(bb.position.z, 0.01), snappedf(bb.end.z, 0.01)]
			var mi := MeshInstance3D.new(); mi.name = "m%d" % i; mi.mesh = am; root.add_child(mi); mi.owner = root; i += 1
		var s := PackedScene.new(); s.pack(root); var pic := Image.load_from_file(DIR + id + ".png"); pic.save_webp("res://cabins/%s.webp" % id, true, 0.9)
		var o := FileAccess.open("res://cabins/%s.json" % id, FileAccess.WRITE); o.store_string(JSON.stringify(H)); o.close(); print(id, " ", ResourceSaver.save(s, "res://cabins/%s.scn" % id, ResourceSaver.FLAG_COMPRESS), " ", FileAccess.get_file_as_bytes("res://cabins/%s.scn" % id).size() / 1024, " kB")
	quit()

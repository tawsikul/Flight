extends SceneTree
# passengers, step 2: sits each one down (the same pose as you in a cabin seat) and writes the still shape, measured from the eyes. -- OUT id...
const Person := preload("res://src/person.gd"); const Inside := preload("res://src/inside.gd")
func _init() -> void:
	var A := OS.get_cmdline_user_args(); var out := A[0]
	# everyone sits with the hips where yours are; how much lower the eyes of a shorter person come, the feet and hands come up
	var me := Person.new(); root.add_child(me); me.setup("ga"); for i in 9: me.pose({"mode": "sit", "speed": 0.0, "seat": Inside.rest(), "look": [0.0, 0.0]}, 0.05)
	var D0: float = me.sit_eye.y - me.R.hips.y; var Z0: float = me.sit_eye.z - me.R.hips.z
	for id in A.slice(1):
		for v in 2:
			var p := Person.new(); root.add_child(p); p.setup(id); var S: Dictionary = Inside.rest().duplicate(true); S.lean = [-0.02, -0.12][v]
			for i in 5: p.pose({"mode": "sit", "speed": 0.0, "seat": S, "look": [0.0, 0.0]}, 0.05)
			var d: float = D0 - (p.sit_eye.y - p.R.hips.y); var dz: float = Z0 - (p.sit_eye.z - p.R.hips.z); print("G: lower by ", d, " back ", dz)
			for f in ["L", "R"]: S.feet[f][1] += d; S.feet[f][2] += dz + 0.04 + d * 0.5; S.hands[f].w[1] += d; S.hands[f].w[2] += dz + d * 0.4
			for i in 60: p.pose({"mode": "sit", "speed": 0.0, "seat": S, "look": [[0.0, 0.28][v], [-0.06, -0.34][v]]}, 0.05)
			var M := []; var sk: Skeleton3D = p.sk
			for mi: MeshInstance3D in p.body:
				var a := mi.mesh.surface_get_arrays(0); var P: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var N: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var B = a[Mesh.ARRAY_BONES]; var W = a[Mesh.ARRAY_WEIGHTS]; var n := P.size(); var k: int = B.size() / n; var T := []; var skin := mi.skin
				for i in skin.get_bind_count(): var b := skin.get_bind_bone(i); b = b if b >= 0 else sk.find_bone(skin.get_bind_name(i)); T.append(sk.get_bone_global_pose(b) * skin.get_bind_pose(i))
				var X := PackedFloat32Array(); var Y := PackedFloat32Array()
				for i in n:
					var q := Vector3.ZERO; var m := Vector3.ZERO
					for j in k:
						var w: float = W[i * k + j]
						if w > 0: q += (T[B[i * k + j]] as Transform3D) * P[i] * w; m += (T[B[i * k + j]] as Transform3D).basis * N[i] * w
					q -= p.sit_eye + Vector3(0, d, dz); m = m.normalized(); X.append_array([q.x, q.y, q.z]); Y.append_array([m.x, m.y, m.z])
				var U: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]; var V := PackedFloat32Array(); for u in U: V.append_array([u.x, u.y])
				M.append({"mat": str(mi.name).get_slice("__", 1), "tag": str(mi.name).get_slice("__", 0), "p": Marshalls.raw_to_base64(X.to_byte_array()), "n": Marshalls.raw_to_base64(Y.to_byte_array()), "uv": Marshalls.raw_to_base64(V.to_byte_array()), "i": Marshalls.raw_to_base64((a[Mesh.ARRAY_INDEX] as PackedInt32Array).to_byte_array())})
			var f := FileAccess.open("%s/%s_%d.json" % [out, id, v], FileAccess.WRITE); f.store_string(JSON.stringify(M)); f.close(); print("G: ", id, " ", v, " eye ", p.sit_eye); p.free()
	quit()

extends SceneTree
# the top of each plane's body towards the tail, to put a camera there: for some places across and along, how high the skin is
const Fx := preload("res://src/fx.gd"); const Phys := preload("res://src/phys.gd")
func _init() -> void: _go.call_deferred()
func _all(n: Node, L: Array) -> void:
	if n is MeshInstance3D and n.mesh != null: L.append(n)
	for c in n.get_children(): _all(c, L)
func _go() -> void:
	var planes = JSON.parse_string(FileAccess.get_file_as_string("res://data/planes.json")); load("res://src/air.gd").declare()
	for id in planes:
		Phys.prepare(planes[id]); var m = load("res://src/plane.gd").new(); root.add_child(m); m.setup(planes[id]); var L: Array = []; _all(m, L); var T: Array = []; var box := AABB()
		for q in L:
			var tm: TriangleMesh = q.mesh.generate_triangle_mesh(); var x: Transform3D = m.global_transform.affine_inverse() * q.global_transform
			if tm != null: T.append([tm, x.affine_inverse()]); box = box.merge(x * q.mesh.get_aabb())
		print(id, " ends ", snappedf(box.end.z, 0.1), " top ", snappedf(box.end.y, 0.1)); var W: float = 0.4 if box.end.z < 12 else 1.2
		for z in range(0, 9):
			var zz: float = box.end.z * (1.0 - z * 0.075); var s := "  z %.1f:" % zz
			for i in 5:
				var best := -99.0
				for t in T:
					var h: Dictionary = t[0].intersect_ray(t[1] * Vector3(i * W, 60, zz), (t[1].basis * Vector3(0, -1, 0)).normalized())
					if h: best = maxf(best, (t[1].affine_inverse() * h.position).y)
				s += " %.2f" % best
			print(s)
		m.queue_free()
	quit()

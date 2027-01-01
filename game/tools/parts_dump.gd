extends SceneTree
const Pit := preload("res://src/pit.gd")
func _init() -> void:
	await process_frame
	var id: String = OS.get_cmdline_user_args()[0]; var p := Pit.new(); root.add_child(p); p.setup(id)
	for q in p.parts:
		for mi in (q.g as Node3D).get_children():
			if mi is MeshInstance3D: var b := (mi as MeshInstance3D).mesh.get_aabb(); print(q.name, " ", q.an.map(func(r): return r.ch), " ", b.position, " to ", b.end, " vis ", mi.visible, " n ", (mi as MeshInstance3D).mesh.surface_get_array_len(0), " ", mi.name)
	quit()

extends SceneTree
func _init() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await create_timer(1.0).timeout; print("loaded ok: ", m.globe != null and m.globe.E != null); quit(0)

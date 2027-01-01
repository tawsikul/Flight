extends SceneTree
func _init() -> void:
	for f in ["res://src/canvas.gd", "res://src/mask.gd", "res://src/mvt.gd", "res://src/earth.gd", "res://src/globe.gd", "res://ui/minimap.gd", "res://ui/atlas.gd", "res://src/main.gd"]: print(f, " ", load(f) != null)
	quit(0)

extends SceneTree
func _init() -> void:
	var W = load("res://src/world.gd"); W.setup(); var N: int = W.N; var V1 := N + 1
	for j in range(0, 25):
		var l := ""
		for i in range(0, 49):
			var h: float = W.heights[int(j * N / 24.0) * V1 + int(i * N / 48.0)]; l += ("~" if h < 0 else ("." if h < 60 else ("o" if h < 600 else "^")))
		print(l, "  z=", -18000 + j * 1500)
	quit()

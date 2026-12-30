extends SceneTree
const Rng = preload("res://src/rng.gd")
func _init() -> void:
	for s in [5, 7919*3+104729*-2+5, -123456789, 77]:
		var r := Rng.new(s); print(s, " ", r.next(), " ", r.next(), " ", r.next(), " ", r.next())
	quit()

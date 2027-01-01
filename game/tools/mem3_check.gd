extends SceneTree
# Does memory grow while nothing happens? On the island, then standing at Dhaka.
func mb() -> int: return OS.get_static_memory_usage() / 1048576
func _init() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m)
	await create_timer(1.5).timeout
	var G = m.Globe; m.weather.choose("clear"); m.set_plane("b77w", false); m._show("fly"); var line := "island: "
	for k in 5: line += str(mb()) + " "; await create_timer(4.0).timeout
	print(line); await m.visit(G.code("VGHS"), false); line = "Dhaka standing: "
	for k in 8: line += str(mb()) + " "; await create_timer(4.0).timeout
	print(line, " squares ", m.globe.E.nodes.size(), " stats ", m.globe.E.stats); quit()

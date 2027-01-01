extends SceneTree
# How much memory the game holds: on the island, after going to Dhaka, after flying there for a while, and back on the island.
func mb() -> String: return "%d MB (peak %d)" % [OS.get_static_memory_usage() / 1048576, OS.get_static_memory_peak_usage() / 1048576]
func _init() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m)
	await create_timer(1.5).timeout
	var G = m.Globe; m.weather.choose("clear"); m.set_plane("b77w", false); m._show("fly"); print("island: ", mb())
	await m.visit(G.code("VGHS"), "far"); var E = m.globe.E; print("Dhaka loaded: ", mb(), " squares ", E.stats)
	Engine.time_scale = 4.0
	for k in 4:
		await create_timer(60.0).timeout; print("  after ", (k + 1), " min of flying: ", mb(), " squares ", E.nodes.size(), " own ", E.own, " drawings ", E._draw.size(), " houses ", m.globe.houses.size(), " plants ", m.globe.plants.size(), " puffs ", m.fx.P.size())
	Engine.time_scale = 1.0
	await m.visit(null, false); await create_timer(2.0).timeout; print("back on the island: ", mb())
	quit()

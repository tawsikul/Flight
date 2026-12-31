extends SceneTree
# Which part of the real Earth holds the memory: fly over Dhaka for two minutes, then empty one store after the other.
func mb() -> int: return OS.get_static_memory_usage() / 1048576
func _init() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m)
	await create_timer(1.5).timeout
	var G = m.Globe; m.weather.choose("clear"); m.set_plane("b77w", false); m._show("fly"); print("island: ", mb())
	await m.visit(G.code("VGHS"), "far"); var E = m.globe.E; print("Dhaka loaded: ", mb())
	await create_timer(3.0).timeout; m.going = true; m.globe.on = false; var a := mb(); var A := [a]; print("right after loading: ", a, " squares ", E.nodes.size(), " dem ", E.dem.size(), " drawings ", E._draw.size(), " wet ", E._wet.size(), " soft ", E._soft.size(), " houses ", m.globe.houses.size(), " plants ", m.globe.plants.size(), " built ", m.globe.built.size(), " queue ", E._queue.size(), " fresh ", E.fresh.size())
	var step := func(name: String) -> void: await create_timer(0.8).timeout; var b := mb(); print("  ", name, ": ", A[0] - b, " MB"); A[0] = b
	E._draw.clear(); E._draw_n.clear(); await step.call("map drawings")
	E._soft.clear(); E._soft_n.clear(); E._tones.clear(); await step.call("soft pictures")
	E._wet.clear(); E._wet_n.clear(); await step.call("water maps")
	m.globe.plants.clear(); m.globe.plants_n.clear(); await step.call("tree cover maps")
	for t in m.globe.houses.values(): m.globe._drop(t)
	await step.call("houses")
	E.fresh.clear(); E._queue.clear(); await step.call("waiting pictures and requests")
	for n in E.nodes.values(): E._forget(n)
	await step.call("ground squares (meshes and pictures)")
	E.dem.clear(); await step.call("height tiles")
	for b in m.globe.built.values().duplicate(): m.globe._remove(b)
	await step.call("airports")
	m.forest.replant(); m.fx.clear(); await step.call("trees and smoke")
	print("left: ", A[0], " MB"); quit()

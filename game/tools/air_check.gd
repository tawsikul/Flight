extends SceneTree
# In the air near a real airport: does a hand-flown start hold up for the first seconds, hands off?
func _init() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m)
	await create_timer(0.5).timeout
	var G = m.Globe; m.weather.choose("clear")
	for id in ["c172", "b77w", "f22"]:
		m.set_plane(id, false); m._show("fly"); await m.visit(G.code("VGHS"), true)
		var line: String = str(id) + ": "
		for k in 6:
			line += "%d m %d kt vs %d | " % [int(m.s.p[1] - m.World.height(m.s.p[0], m.s.p[2])), int(Vector3(m.s.v[0], m.s.v[1], m.s.v[2]).length() * 1.944), int(m.s.v[1] * 196.85)]
			await create_timer(2.0).timeout
		print(line, " crashed '", m.s.crashed, "'")
	quit()

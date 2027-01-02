extends SceneTree
# ground effect: the same plane at the same speed and nose angle, near the ground and far above it
const World = preload("res://src/world.gd"); const Phys = preload("res://src/phys.gd")
func _init() -> void:
	World.setup(); var PL: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/planes.json"))
	for id in ["c172", "b77w", "f16"]:
		var P: Dictionary = Phys.prepare(PL[id]); var out := []; var A: Dictionary = World.AIRPORTS[0]; var gr: float = World.height(A.x, A.z)
		for up in [P.span * 3, P.span, P.span * 0.5, P.span * 0.1 + P.gearH]:
			var s = Phys.spawn(P, A.x, A.z, A.hdg, World, up, P.vApp, 0.3, 0); var v0: float = s.v[1]; var V0 := Vector3(s.v[0], s.v[1], s.v[2]).length()
			var inp := {"pitch": 0.0, "roll": 0.0, "yaw": 0.0, "throttle": 0.0, "brake": 0.0, "flaps": 0, "gear": 1, "spoilers": 0, "trim": 0.0, "rev": 0.0, "chute": 0, "pedal": 0.0, "cobra": 0}
			for i in 6: Phys.step(s, inp, 1.0 / 120, World)
			out.append("%.0f m: cushion %d%%, climb change %+.2f m/s2, slowing %.2f m/s2" % [up, roundi(s.cushion * 100), (s.v[1] - v0) / 0.05, (V0 - Vector3(s.v[0], s.v[1], s.v[2]).length()) / 0.05])
		print(id, " span ", P.span, "\n   ", "\n   ".join(out))
	quit()

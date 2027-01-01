extends SceneTree
# Wish 97: fly low over the sea, banked, and let one wing tip into the water. The flight must go on, the plane must swing towards that wing,
# and going in too deep must still end it.
const World = preload("res://src/world.gd")
const Phys = preload("res://src/phys.gd")
func _init() -> void:
	World.setup(); var planes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/planes.json")); var bad := 0
	# a place over open sea
	var sea := Vector2.ZERO
	for r in range(3000, 30000, 250):
		for a in 24:
			var p := Vector2(cos(a * TAU / 24), sin(a * TAU / 24)) * r
			if sea == Vector2.ZERO and World.is_water(p.x, p.y) and World.is_water(p.x + 1500, p.y - 2000) and World.is_water(p.x - 1500, p.y - 2000) and World.is_water(p.x, p.y - 6000) and World.is_water(p.x, p.y - 4000) and World.is_water(p.x, p.y - 2000) and World.is_water(p.x - 1500, p.y - 5000): sea = p
	print("open sea at ", sea, "  map: ", World.N, " cells of ", World.CELL, " m")
	for id in ["c172", "f22", "b77w"]:
		var P: Dictionary = planes[id]; Phys.prepare(P)
		for deep in [false, true]:
			var bank_want := 32.0 if P.kind == "airliner" else (42.0 if P.kind == "prop" else 20.0); var s = Phys.spawn(P, sea.x, sea.y, 0.0, World, 14.0 + P.span * 0.2, P.vApp * 1.5, 0.7, 0.0); var inp := {"pitch": 0.0, "roll": 0.0, "yaw": 0.0, "throttle": 0.7, "brake": 0.0, "flaps": 0, "gear": 0, "spoilers": 0, "trim": 0.0, "rev": 0.0, "chute": 0, "pedal": 0.0}
			var wet_t := 0.0; var h0 := 0.0; var t := 0.0; var first := -1.0; var yaw0 := 0.0; var yaw1 := 0.0
			while t < 40 and s.crashed == "":
				var att := Phys.attitude(s); var bank: float = att.z; var tipv := Phys.rot(s.q, Phys.v3(P.hull[2])); var tip_h: float = s.p[1] + tipv[1] - World.height(s.p[0] + tipv[0], s.p[2] + tipv[2])
				# hold a left bank and come down gently until the left tip is just in the water (or well under it)
				inp.roll = clampf((-bank_want - bank) * 0.04, -1, 1); var want := -0.25 if not deep else -2.5; var vy_want := clampf((want - tip_h) * 0.5, -2.0, 2.0) if not deep else -4.0; inp.pitch = clampf((vy_want - s.v[1]) * 0.08, -0.5, 0.5)
				Phys.step(s, inp, 1.0 / 120, World); t += 1.0 / 120
				if s.wet > 0:
					if first < 0: first = t; yaw0 = att.x
					wet_t += 1.0 / 120; yaw1 = att.x
			var turned := wrapf(yaw1 - yaw0, -180, 180)
			print(id, " deep " if deep else " skim ", "tip in the water for ", snappedf(wet_t, 0.01), " s, first at ", snappedf(first, 0.1), " s; heading changed ", snappedf(turned, 0.1), " deg; ended: ", s.crashed if s.crashed != "" else "still flying", " after ", snappedf(t, 0.1), " s; left wing damage ", snappedf(s.dmg[0], 0.01), " right ", snappedf(s.dmg[1], 0.01), " wet side ", s.wet)
			if not deep and wet_t < 0.05 and id != "b77w": bad += 1
			if deep and s.crashed == "": bad += 1
	print("wrong: ", bad); quit(1 if bad else 0)

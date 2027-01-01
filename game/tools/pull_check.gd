extends SceneTree
# full pull at once, level flight: how many g, how soon, how fast the nose comes up, and how long a full circle would take
const World = preload("res://src/world.gd"); const Phys = preload("res://src/phys.gd")
func _init() -> void:
	World.setup(); var PL: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/planes.json")); var dt := 1.0 / 120
	for q in [["c172", 110], ["b77w", 280], ["a388", 280], ["a359", 280], ["b789", 280], ["a225", 280], ["conc", 350], ["f16", 300], ["f16", 450], ["f22", 300], ["f22", 450], ["f35", 300], ["f35", 450], ["mig29", 450], ["su35", 300], ["su35", 450], ["sr71", 400], ["b2", 300]]:
		var P: Dictionary = Phys.prepare(PL[q[0]]); var h := 1500.0; var s = Phys.spawn(P, 3000, 4000, 77, World, h, q[1] / 1.94384 / sqrt(Phys.air(h + World.height(3000, 4000))[1]), 0.6, 0)
		if not P.fixedGear: s.gear = 0.0
		var inp := {"pitch": 0.0, "roll": 0.0, "yaw": 0.0, "throttle": 0.6, "brake": 0.0, "flaps": 0, "gear": 1 if P.fixedGear else 0, "spoilers": 0, "trim": 0.0, "rev": 0.0, "chute": 0, "pedal": 0.0, "cobra": 0}
		for i in 360: Phys.step(s, inp, dt, World)
		inp.pitch = 1.0; inp.throttle = 1.0; var gm := 0.0; var t90 := -1.0; var wm := 0.0; var hist := []
		for i in 720: Phys.step(s, inp, dt, World); gm = maxf(gm, s.g); wm = maxf(wm, absf(s.w[0])); hist.append(s.g)
		for i in hist.size(): if hist[i] > gm * 0.9: t90 = i * dt; break
		print("%s %d kt: most %.1f g (limit %.1f), 90%% after %.2f s, nose %.0f deg/s at most, angle %.0f deg, speed after 6 s %d kt" % [q[0], q[1], gm, P.gmax, t90, rad_to_deg(wm), rad_to_deg(s.alpha), s.ias * 1.94384])
	quit()

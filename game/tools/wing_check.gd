extends SceneTree
## every plane is flown by the steady hands to a place beside a leader, and each fighter behind the tanker: how close does it stay, also in the turns?
const Wing := preload("res://src/wing.gd"); const Phys := preload("res://src/phys.gd"); const World := preload("res://src/world.gd")
func _init() -> void:
	World.setup(); var PL: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/planes.json")); var bad := 0
	for k in PL: Phys.prepare(PL[k])
	for id in ["c172", "b77w", "a388", "a359", "b789", "a225", "conc", "f16", "f22", "f35", "mig29", "su35", "sr71"]:
		var P: Dictionary = PL[id]; var ias: float = {"prop": 95.0, "airliner": 270.0, "fighter": 320.0}[P.kind] / 1.943844; var y: float = {"prop": 900.0, "airliner": 4600.0, "fighter": 3000.0}[P.kind]; var L := Wing.Leader.new(P, Vector3(-60000, y, 0), 0, ias, 20, 30, -1); L.step(1e-6, World.height); var o := Wing.slot_of("right", P, P); var at := L.p + L.frame * (o + Vector3(20, -5, P.length * 1.6)); var V := L.v.length()
		var s = Phys.spawn(P, at.x, at.z, 0.0, World, at.y, V, 0.4); s.p[1] = at.y; s.wheels_down = 0; s.gear = 0.0 if not P.fixedGear else 1.0; var inp := {"pitch": 0.0, "roll": 0.0, "yaw": 0.0, "throttle": 0.0, "brake": 1.0, "flaps": 0, "gear": 1, "spoilers": 0, "trim": 0.0, "rev": 0.0, "chute": 0, "pedal": 0.0, "cobra": 0}; inp.brake = 0.0
		inp.gear = 0 if not P.fixedGear else 1; var H := Wing.Hands.new(); H.reset(s.thr); var S := Wing.Spot.new(); var dt := 1.0 / 120; var worst := 0.0; var sum := 0.0; var n := 0
		for i in 120 * 170:
			L.step(dt, World.height); S.move(L.p, L.frame, o, dt, 0.12, L.v, true); H.fly(s, P, S, dt, Vector3.ZERO, inp.trim, dt); inp.pitch = H.pitch; inp.roll = H.roll; inp.yaw = H.yaw; inp.throttle = H.thr
			Phys.step(s, inp, dt, World)
			if i > 120 * 50: var e := (S.p - Vector3(s.p[0], s.p[1], s.p[2])).length(); worst = maxf(worst, e); sum += e; n += 1
		print("%s: on average %.2f m off, at worst %.1f m, crashed '%s'" % [id, sum / n, worst, s.crashed])
		if sum / n > (12.0 if id in ["a388", "a225"] else 18.0 if id == "conc" else 2.5) or s.crashed != "": bad += 1
	print("wrong: ", bad); quit()

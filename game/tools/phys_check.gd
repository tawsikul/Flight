extends SceneTree
const World = preload("res://src/world.gd")
const Phys = preload("res://src/phys.gd")
# the same flights as check/scen.mjs, in the Godot port; prints the largest difference
func inputs(P: Dictionary, s: Phys.State, t: float, kind: String) -> Dictionary:
	var inp := {"pitch": 0.0, "roll": 0.0, "yaw": 0.0, "throttle": 0.0, "brake": 0.0, "flaps": 0, "gear": 1, "spoilers": 0, "trim": 0.0, "rev": 0.0, "chute": 0, "pedal": 0.0, "cobra": 0}
	if kind == "takeoff":
		inp.flaps = int(P.get("takeoffFlap", 0))
		if t < 1: inp.brake = 1.0; return inp
		inp.throttle = 1.0
		if s.ias > P.vRotate: inp.pitch = 0.55 if t < 40 else 0.12
		if s.air_t >= 1:
			inp.gear = 0; inp.roll = 0.35 * sin(t * 0.6); inp.yaw = 0.2 * sin(t * 0.37)
			if t > 55: inp.throttle = 0.6; inp.pitch = -0.15; inp.spoilers = 1
	elif kind == "land":
		inp.flaps = P.flaps.size() - 1; inp.throttle = 0.32 if t < 20 else 0.05; inp.pitch = 0.05 if t < 20 else 0.22; inp.spoilers = 2
		if s.wheels_down > 0: inp.brake = 0.8; inp.rev = 1.0; inp.throttle = 0.0; inp.chute = 1; inp.pitch = 0.0; inp.yaw = 0.15 * sin(t)
	elif kind == "taxi":
		inp.throttle = 0.45 if t < 12 else 0.1; inp.yaw = sin(t * 0.5) if t > 6 else 0.0; inp.brake = 1.0 if t > 25 else 0.0
	elif kind == "wild":
		inp.throttle = 1.0; inp.gear = 0; inp.pitch = sin(t * 0.9); inp.roll = cos(t * 0.53); inp.yaw = sin(t * 0.31) * 0.5
		if t > 6 and t < 6.02: inp.cobra = 1
	return inp

func _init() -> void:
	var W = World; World.setup(); Phys.full_pull = false
	var PL: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/planes.json"))
	var ref: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/phys_ref.json"))
	var dt := 1.0 / 120.0; var worst := 0.0; var bad := 0; var t0 := Time.get_ticks_msec(); var steps := 0
	for id in PL:
		var P: Dictionary = Phys.prepare(PL[id])
		for kind in ["takeoff", "land", "taxi", "wild"]:
			var a: Dictionary = W.AIRPORTS[0]; var s: Phys.State
			if kind == "land": var st: Dictionary = W.start_point(a, true); s = Phys.spawn(P, st.x, st.z, st.hdg, W, 140, P.vApp, 0.3, 1)
			elif kind == "wild": s = Phys.spawn(P, 3000, 4000, 77, W, 1500, P.vApp * 1.8, 1, 0)
			else: var st2: Dictionary = W.start_point(a, false); s = Phys.spawn(P, st2.x, st2.z, st2.hdg, W)
			var T := 80 if kind == "takeoff" else (70 if kind == "land" else (32 if kind == "taxi" else 30))
			var rows: Array = ref[id + " " + kind].rows; var r := 0; var mx := 0.0; var at := -1
			for n in T * 120:
				var t := n * dt; Phys.step(s, inputs(P, s, t, kind), dt, W); steps += 1
				if n % 60 == 59:
					var e: Array = rows[r]; r += 1
					var mine := [s.p[0], s.p[1], s.p[2], s.v[0], s.v[1], s.v[2], s.q[0], s.q[1], s.q[2], s.q[3], s.w[0], s.w[1], s.w[2], s.thr, s.flap, s.gear, s.ias, s.alpha, s.burner, s.rev, s.wheels_down, s.g, 1 if s.crashed != "" else 0]
					for i in mine.size():
						var d := absf(float(mine[i]) - float(e[i])) / maxf(1.0, absf(float(e[i])))
						if d > mx: mx = d; at = r * 100 + i
			var end_ok: bool = s.crashed == ref[id + " " + kind].end
			if mx > 1e-6 or not end_ok: bad += 1; print("DIFF ", id, " ", kind, " ", mx, " at row/col ", at, " end: '", s.crashed, "' vs '", ref[id + " " + kind].end, "'")
			worst = maxf(worst, mx)
	print("flights ", PL.size() * 4, "  differing ", bad, "  largest difference ", worst, "  ", steps, " steps in ", Time.get_ticks_msec() - t0, " ms")
	quit()

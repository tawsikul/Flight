extends SceneTree
## Dhaka's Terminal 3 on foot: from the door on the apron up to the lounge, by the moving stairs to departures, past passports and check-in, out to the road; and from a gate's bridge. Nobody walks through a wall.
const Dhaka := preload("res://src/dhaka.gd")
func flood(R, u0: float, v0: float, y0: float) -> Dictionary:
	var S := 0.45; var seen := {}; var q := [[roundi(u0 / S), roundi(v0 / S), y0]]; var lo := {}
	while not q.is_empty() and seen.size() < 900000:
		var p: Array = q.pop_back()
		for d in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
			var i: int = p[0] + d[0]; var j: int = p[1] + d[1]
			if absi(i) > 160 or j * S < -7 or j * S > 236: continue      # the middle of the building is enough
			var y: float = p[2]; var key := Vector3i(i, j, roundi(y / 3.0))
			if seen.has(key): continue
			var bad := false; var f = null
			for h in [0.5, 1.0]:      # two half steps, as a walker does
				var u: float = (p[0] + d[0] * h) * S; var v: float = (p[1] + d[1] * h) * S
				if R.shut(u, v, y, 0.27): bad = true; break
				f = R.floor_at(u, v, y)
				if f == null: f = -4.4 if v < 0 and not R.poly(u, v) and y < -3.9 else null
				if f == null: bad = true; break
				y = f
			if bad: continue
			var k2 := Vector3i(i, j, roundi(y / 3.0))
			if seen.has(k2): continue
			seen[k2] = y; q.append([i, j, y]); var fl := "ground" if y < -3 else ("lounge" if absf(y) < 0.3 else ("departures" if y > 5.9 else "stairs")); var v2 := j * S
			if fl == "departures": fl = "road" if v2 > R.V4 + 2 else ("check-in" if v2 > 118 else ("passports passed" if v2 > 72 else fl))
			if fl == "ground" and v2 < -1: fl = "apron"
			lo[fl] = lo.get(fl, 0) + 1
	return lo
func _init() -> void:
	var R := Dhaka.Room.new(Dhaka.data()); var bad := 0; R.open = [-65.3]; var t := Time.get_ticks_msec(); var a := flood(R, -28.1, -6.0, -4.4); print("from the apron: ", a, "  ", Time.get_ticks_msec() - t, " ms")
	for k in ["apron", "ground", "stairs", "lounge", "departures", "passports passed", "check-in", "road"]: if a.get(k, 0) < 20: bad += 1; print("  NOT reached: ", k)
	var b := flood(R, -65.3, -1.5, 0.0); print("from the bridge: ", b); if b.get("lounge", 0) < 1000: bad += 1
	R.open = []; var c := 0
	for i in 400: var u := -300.0 + i * 1.5; if R.poly(u, 1.0) and not (R.shut(u, 0.0, 0.0, 0.27)): c += 1
	print("holes in the glass with no bridge: ", c); bad += c; print("wrong: ", bad); quit()

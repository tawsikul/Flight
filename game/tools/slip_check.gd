extends SceneTree
# How far does a foot that stands on the ground slide? (should be a few cm a step) and does it sink or float?
func _init() -> void:
	var Person = load("res://src/person.gd")
	for o in ["ga", "cap"]:
		for v in [0.6, 1.0, 1.3, 1.65, 2.2, 3.0, 4.4]:
			var p = Person.new(); root.add_child(p); p.setup(o, "a"); var dt := 1.0 / 60; var fy := []; var fz := [[], []]; var z := 0.0; var up := [[], []]
			for i in 60: p.pose({"mode": "walk", "speed": v}, dt)
			for i in 240:
				p.pose({"mode": "walk", "speed": v}, dt); z -= v * dt
				for f in 2: var q: Vector3 = p.P["toe" + ["L", "R"][f]]; fz[f].append(z + q.z); up[f].append(q.y)
			var lo: float = minf(up[0].min(), up[1].min()); var slip := 0.0; var n := 0
			for f in 2:
				for i in range(1, 240):
					if up[f][i] < lo + 0.025 and up[f][i - 1] < lo + 0.025: slip += (fz[f][i] - fz[f][i - 1]) / dt; n += 1
			print("%s %.2f m/s: standing foot moves %+.2f m/s (%d%% of the time down), lowest toe %.3f (rest %.3f)" % [o, v, slip / maxi(n, 1), n * 100 / 478, lo, p.R.toeL.y]); p.queue_free()
	quit()

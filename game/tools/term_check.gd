extends SceneTree
## builds terminals for made-up airports without a picture: how many corners, how long, any errors
const Arch := preload("res://src/arch.gd")
func _init() -> void:
	var roofs := {}
	for i in 40:
		var L: float = [28.0, 56.0, 112.0, 168.0, 224.0, 280.0][i % 6]; var t := Time.get_ticks_msec(); var o := Arch.shell(L, 44.0 + i % 3 * 10, "Town %d" % i, "T%02d" % i, -7.0, [21.0 - L / 2, L / 2 - 21], "T%02d/x" % i)
		roofs[o.plan.roof] = roofs.get(o.plan.roof, 0) + 1
		for q in [o.A, o.W]:
			for b in q.B.values():
				for v in b.P:
					if not v.is_finite(): print("not a number in ", o.plan.roof); break
		if i % 6 == 5 or i < 6: print("%d m %s %s: %d + %d corners, %d ms" % [L, o.plan.roof, o.plan.wall, o.A.corners(), o.W.corners(), Time.get_ticks_msec() - t])
	print(roofs); quit()

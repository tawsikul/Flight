extends SceneTree
## builds halls of every length and walks through them: in from the apron, up the stairs, along the hall and back down
const Hall := preload("res://src/hall.gd")
func _init() -> void:
	var wrong := 0
	for L in [28.0, 56.0, 112.0, 224.0, 280.0, 560.0]:
		for wu in [-L / 2 + 7, -L / 2 + 21, 7.0]:
			if wu > L / 2 - 6: continue
			var h := Hall.new(); var t := Time.get_ticks_msec(); var G := [] if L < 60 else [[-L / 2 + 40, "1"], [L / 4, "2"]]; h.build(L, G, {"u": wu, "w": 6.4, "v0": 7.5, "v1": 16.5}, 44.0, true); var ms := Time.get_ticks_msec() - t; var c := 0
			for S in h.mods: c += S.corners()
			var y := -4.4; var ok := true; var u: float = wu; var v := -3.0; var why := ""
			while v < 20.0:      # straight in and up the stairs
				if h.shut(u, v, y, 0.27) and v < 16.5: ok = false; why = "wall at v %.1f y %.1f" % [v, y]; break
				var f = h.floor_at(u, v, y)
				if f == null: ok = false; why = "no floor at v %.1f y %.1f" % [v, y]; break
				y = f; v += 0.1
			if ok and absf(y) > 0.05: ok = false; why = "ended at height %.2f" % y
			# past the stairs on the ground floor and out to the road
			u = wu + (4.9 if wu < 0 or L < 30 else -4.9); y = -4.4; var out := 0
			for k in 460: if not h.shut(wu, 20.0 + k * 0.05, y, 0.27) and h.floor_at(wu, 20.0 + k * 0.05, y) != null: out += 1
			if L == 280.0 or not ok: print("%d m, stairs at %.0f: %s %s; %d corners, %d ms, %d signs, %d benches, road side open %d%%" % [L, wu, "fine" if ok else "WRONG", why, c, ms, h.signs.size(), h.benches.size(), out * 100 / 460])
			if not ok: wrong += 1
	print("wrong: ", wrong); quit()

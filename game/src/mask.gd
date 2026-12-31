extends RefCounted
## A small grid you can fill shapes and draw wide lines into, the way the browser game uses a hidden drawing surface:
## for the map of what is paved, what is water, and where nothing may grow.
var w := 0; var h := 0; var d := PackedByteArray()
func _init(w_: int, h_: int) -> void: w = w_; h = h_; d.resize(w * h)
func at(i: int, j: int) -> int: return 0 if (i < 0 or j < 0 or i >= w or j >= h) else d[j * w + i]
## fill shapes (rings: flat x, y, x, y...; every second crossing is outside again). px = x * sx + ox
func fill(rings: Array, sx: float, sy: float, ox: float, oy: float, v := 1) -> void:
	var E: Array = []; var y0 := 1e9; var y1 := -1e9
	for r in rings:
		var n: int = r.size() / 2
		if n < 3: continue
		for i in n:
			var k := (i + 1) % n; var ax: float = r[i * 2] * sx + ox; var ay: float = r[i * 2 + 1] * sy + oy; var bx: float = r[k * 2] * sx + ox; var by: float = r[k * 2 + 1] * sy + oy
			if ay == by: continue
			E.append([ax, ay, bx, by] if ay < by else [bx, by, ax, ay]); y0 = minf(y0, minf(ay, by)); y1 = maxf(y1, maxf(ay, by))
	if E.is_empty(): return
	for j in range(maxi(0, floori(y0)), mini(h - 1, ceili(y1)) + 1):
		var y := j + 0.5; var xs: Array = []
		for e in E:
			if y >= e[1] and y < e[3]: xs.append(e[0] + (e[2] - e[0]) * (y - e[1]) / (e[3] - e[1]))
		xs.sort()
		for q in range(0, xs.size() - 1, 2):
			for i in range(maxi(0, ceili(xs[q] - 0.5)), mini(w - 1, floori(xs[q + 1] - 0.5)) + 1): d[j * w + i] = v
## a line with round ends and corners, so many grid squares wide
func stroke(r, wide: float, sx: float, sy: float, ox: float, oy: float, v := 1) -> void:
	var n: int = r.size() / 2; var hw := maxf(wide / 2, 0.5)
	for s in maxi(1, n - 1):
		var k := mini(s + 1, n - 1); var ax: float = r[s * 2] * sx + ox; var ay: float = r[s * 2 + 1] * sy + oy; var bx: float = r[k * 2] * sx + ox; var by: float = r[k * 2 + 1] * sy + oy
		var ex := bx - ax; var ey := by - ay; var l2 := ex * ex + ey * ey
		for j in range(maxi(0, floori(minf(ay, by) - hw)), mini(h - 1, ceili(maxf(ay, by) + hw)) + 1):
			for i in range(maxi(0, floori(minf(ax, bx) - hw)), mini(w - 1, ceili(maxf(ax, bx) + hw)) + 1):
				var px := i + 0.5 - ax; var py := j + 0.5 - ay; var t := clampf((px * ex + py * ey) / l2, 0, 1) if l2 > 0 else 0.0; var qx := px - ex * t; var qy := py - ey * t
				if qx * qx + qy * qy <= hw * hw: d[j * w + i] = v

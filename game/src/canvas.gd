extends RefCounted
## A picture you can paint into beside the game: filled shapes (every second crossing is outside again) and wide lines with
## round ends, see-through where asked. It stands in for the hidden drawing surface the browser game paints the ground on.
var w := 0; var h := 0; var d := PackedByteArray()        # red, green, blue for every dot
var _m := PackedByteArray(); var _hit := PackedInt32Array()   # for wide lines: how much of each dot is covered, and which dots

func _init(im: Image) -> void:
	w = im.get_width(); h = im.get_height(); d = im.get_data(); _m.resize(w * h)

## rings: flat x, y, x, y... in parts of the map square; dot = (x - ox) * S. col: 0..255 each, a: 0..1. pat: (dot x, dot y) -> [r, g, b, a]
func fill(rings: Array, S: float, ox: float, oy: float, r: float, g: float, b: float, a: float, pat := Callable(), dx := 0.0, dy := 0.0) -> void:
	var y0 := 1e9; var y1 := -1e9; var x0 := 1e9; var x1 := -1e9
	for ring in rings:
		for i in range(0, ring.size(), 2):
			var px: float = (ring[i] - ox) * S + dx; var py: float = (ring[i + 1] - oy) * S + dy
			if py < y0: y0 = py
			if py > y1: y1 = py
			if px < x0: x0 = px
			if px > x1: x1 = px
	if y1 < 0 or y0 >= h or x1 < 0 or x0 >= w: return
	var j0 := maxi(0, floori(y0)); var j1 := mini(h - 1, ceili(y1)); var rows: Array = []; rows.resize(j1 - j0 + 1)
	for ring in rings:
		var n: int = ring.size() / 2
		if n < 3: continue
		for i in n:
			var k := (i + 1) % n; var ax: float = (ring[i * 2] - ox) * S + dx; var ay: float = (ring[i * 2 + 1] - oy) * S + dy; var bx: float = (ring[k * 2] - ox) * S + dx; var by: float = (ring[k * 2 + 1] - oy) * S + dy
			if ay == by: continue
			if ay > by: var t := ax; ax = bx; bx = t; t = ay; ay = by; by = t
			var ja := maxi(j0, ceili(ay - 0.5)); var jb := mini(j1, ceili(by - 0.5) - 1); var sl := (bx - ax) / (by - ay)
			for j in range(ja, jb + 1):
				if rows[j - j0] == null: rows[j - j0] = PackedFloat32Array()
				(rows[j - j0] as PackedFloat32Array).append(ax + sl * (j + 0.5 - ay))
	var plain := not pat.is_valid(); var ia := 1.0 - a
	for j in range(j0, j1 + 1):
		var xs = rows[j - j0]
		if xs == null: continue
		xs.sort()
		for q in range(0, xs.size() - 1, 2):
			var ia0 := maxi(0, ceili(xs[q] - 0.5)); var ib0 := mini(w - 1, floori(xs[q + 1] - 0.5)); var o := (j * w + ia0) * 3
			if plain:
				for i in range(ia0, ib0 + 1): d[o] = int(d[o] * ia + r * a); d[o + 1] = int(d[o + 1] * ia + g * a); d[o + 2] = int(d[o + 2] * ia + b * a); o += 3
			else:
				for i in range(ia0, ib0 + 1):
					var c: Array = pat.call(i, j); var ca: float = c[3]
					if ca > 0: d[o] = int(d[o] * (1 - ca) + c[0] * ca); d[o + 1] = int(d[o + 1] * (1 - ca) + c[1] * ca); d[o + 2] = int(d[o + 2] * (1 - ca) + c[2] * ca)
					o += 3
## a line so many dots wide through the rings, painted once however often it crosses itself
func stroke(rings: Array, S: float, ox: float, oy: float, wide: float, r: float, g: float, b: float, a: float) -> void:
	var hw := maxf(wide / 2, 0.4); var reach := hw + 0.5
	for ring in rings:
		var n: int = ring.size() / 2
		for s in maxi(1, n - 1):
			var k := mini(s + 1, n - 1); var ax: float = (ring[s * 2] - ox) * S; var ay: float = (ring[s * 2 + 1] - oy) * S; var bx: float = (ring[k * 2] - ox) * S; var by: float = (ring[k * 2 + 1] - oy) * S
			if maxf(ax, bx) < -reach or minf(ax, bx) > w + reach or maxf(ay, by) < -reach or minf(ay, by) > h + reach: continue
			var ex := bx - ax; var ey := by - ay; var l2 := ex * ex + ey * ey
			for j in range(maxi(0, floori(minf(ay, by) - reach)), mini(h - 1, ceili(maxf(ay, by) + reach)) + 1):
				var py := j + 0.5 - ay; var o := j * w
				for i in range(maxi(0, floori(minf(ax, bx) - reach)), mini(w - 1, ceili(maxf(ax, bx) + reach)) + 1):
					var px := i + 0.5 - ax; var t := clampf((px * ex + py * ey) / l2, 0, 1) if l2 > 0 else 0.0; var qx := px - ex * t; var qy := py - ey * t; var dd := qx * qx + qy * qy
					if dd >= reach * reach: continue
					var cv := int(clampf(reach - sqrt(dd), 0, 1) * 255)
					if cv > _m[o + i]:
						if _m[o + i] == 0: _hit.append(o + i)
						_m[o + i] = cv
	for p in _hit:
		var ca := _m[p] / 255.0 * a; var o := p * 3; d[o] = int(d[o] * (1 - ca) + r * ca); d[o + 1] = int(d[o + 1] * (1 - ca) + g * ca); d[o + 2] = int(d[o + 2] * (1 - ca) + b * ca); _m[p] = 0
	_hit.clear()
func image() -> Image: return Image.create_from_data(w, h, false, Image.FORMAT_RGB8, d)

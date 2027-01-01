extends RefCounted
## The inside of a terminal (buildHall in port.js, lobby in terminal.js): the departure hall upstairs with its shops, food and gates, and the ground floor with
## check-in, baggage, stairs and escalators. The names on the shops are made up. Built only while you walk near it.
## x: along the building, z: out over the apron (inside is minus), y: from the hall's floor. v: how far in from the glass.
const Solid := preload("res://src/solid.gd")
const WHITE := 0xe6e8ea; const STEEL := 0xb4babe; const DARK := 0x262b30; const TILE := 0x8f9499; const UP := 4.4; const DEEP := 32.0; const HIGH := 7.6
const SHOPS := [["Monsoon Tea House", 0x24483c], ["Runway Reads", 0x7a2f26], ["Golden Fibre", 0x8a6a1e], ["Layover Toys", 0x2b5b8c], ["Cloud Desk", 0x3b3f58], ["River & Reed", 0x315d63], ["Altitude Audio", 0x33333a], ["Paper Boat", 0xa0522d], ["Tiger Stitch", 0x8c4a12], ["Window Seat", 0x47556b]]
const FOOD := [["First Light Coffee", 0x3d2a1e, "coffee", ["Black coffee", "Milk coffee", "Lemon tea", "Hot chocolate"]], ["Crosswind Kitchen", 0x7d2b1c, "snack", ["Chicken roll", "Egg paratha", "Vegetable wrap", "Club sandwich"]], ["Tailwind Juice", 0x2d6a3a, "coffee", ["Mango", "Green lime", "Watermelon", "Water"]]]
var mods: Array = []; var signs: Array = []; var pics: Array = []; var benches: Array = []; var stools: Array = []; var solids: Array = []; var low := {"solids": [], "plates": [], "belts": []}; var plates: Array = []; var belts: Array = []; var L := 0.0
var doors: Array = []; var open: Array = []      # doors: [x, name] of every gate; open: the ones with a bridge behind them
var bench_s: Solid; var stool_s: Solid
static func _r(v: float) -> float: return fposmod(absf(v), 1.0)
func _sign(t: String, w: float, h: float, bg: int, x: float, y: float, z: float, turn := 0.0, k := 0.62, fg := 0xffffff) -> void: signs.append([t, w, h, bg, Vector3(x, y, z), turn, k, fg])
func _wall(a: float, b: float, c: float, d: float) -> void: solids.append([a, b, c, d])

## gates: [[x, name], ...]; way: {u, w, v0, v1} the hole of the stairs; both: a door on the road side too
func build(len_: float, gates: Array, way: Dictionary, D: float, both: bool) -> void:
	L = len_; var half := L / 2; var shop := 0; var food := 0; var m0 := -half
	while m0 < half - 0.1:
		var S := Solid.new(); S.hall = true; mods.append(S); var m1 := minf(half, m0 + 28); var w := m1 - m0; var cx := (m0 + m1) / 2; var near = null; var side := false
		for g in gates:
			if near == null and g[0] >= m0 and g[0] < m1: near = g
			if absf(g[0] - cx) < 28 * 1.1: side = true
		var well: bool = way.u > m0 and way.u < m1
		if well:
			var a: float = way.u - way.w / 2; var b: float = way.u + way.w / 2; var v0: float = way.v0; var v1: float = way.v1
			for q in [[m0, a, 0.0, DEEP], [b, m1, 0.0, DEEP], [a, b, 0.0, v0], [a, b, v1, DEEP]]: S.box("tile", TILE, q[1] - q[0], 0.1, q[3] - q[2], (q[0] + q[1]) / 2, -0.05, -(q[2] + q[3]) / 2)
			_lobby(S, m0, m1, way, D, both)
			for q in [[a, -(v0 + v1) / 2, 0.05, v1 - v0], [b, -(v0 + v1) / 2, 0.05, v1 - v0], [way.u, -v0, way.w, 0.05]]: S.box("pane", 0xffffff, q[2], 1.0, q[3], q[0], 0.52, q[1]).box("gloss", STEEL, q[2] + 0.03, 0.06, q[3] + 0.03, q[0], 1.05, q[1]).box("gloss", 0x8d959a, q[2] + 0.03, 0.10, q[3] + 0.03, q[0], 0.05, q[1])
			_wall(a - 0.08, a + 0.08, v0, v1); _wall(b - 0.08, b + 0.08, v0, v1); _wall(a, b, v0 - 0.08, v0 + 0.08); _sign("↓  Ground floor, exit", 3.6, 0.42, 0x0d5b2c, way.u, 2.9, -v1 - 0.4, PI); S.box("gloss", DARK, 3.7, 0.48, 0.05, way.u, 2.9, -v1 - 0.36)
			for e in [-1.5, 1.5]: S.box("steel", STEEL, 0.03, HIGH - 3.2, 0.03, way.u + e, (HIGH + 3.2) / 2, -v1 - 0.36)
		else: S.box("tile", TILE, w, 0.1, DEEP, cx, -0.05, -DEEP / 2)
		S.box("wall", 0xdfe0dd, w, 0.1, DEEP, cx, HIGH + 0.05, -DEEP / 2).box("wall", 0xc6c8c6, w, HIGH, 0.2, cx, HIGH / 2, -DEEP - 0.1); var x := m0 + 2
		while x < m1: S.box("wall", 0xbfc3c4, 0.3, 0.5, DEEP, x, HIGH - 0.25, -DEEP / 2); x += 4
		for v in [5.0, 12.5, 19.5]: S.box("lamp", 0xfff3e0, w - 1, 0.05, 0.22, cx, HIGH - 0.55, -v).box("gloss", STEEL, w, 0.08, 0.34, cx, HIGH - 0.5, -v)
		x = m0      # the glass on the apron side
		while x < m1 - 0.1:
			var g := gates.any(func(q) -> bool: return absf(q[0] - x - 1) < 1.5 or absf(q[0] - x) < 1.5); S.box("gloss", 0x8d959a, 0.1, HIGH, 0.16, x, HIGH / 2, 0)
			if not g: S.box("pane", 0xffffff, 1.9, HIGH - 0.4, 0.03, x + 1, HIGH / 2, 0)
			else: S.box("pane", 0xffffff, 1.9, HIGH - 2.8, 0.03, x + 1, (HIGH + 2.4) / 2, 0)
			x += 2
		S.box("gloss", 0x8d959a, w, 0.14, 0.18, cx, 2.5, 0).box("gloss", 0x8d959a, w, 0.14, 0.18, cx, 5.1, 0).box("gloss", 0x70777c, w, 0.4, 0.2, cx, 0.2, 0)
		if L > 200 and not well:      # moving walkways down the middle
			for q in [[15.2, 1.0], [17.6, -1.0]]:
				var v: float = q[0]; S.box("gloss", 0x3a4046, w - 6, 0.02, 1.3, cx, 0.012, -v); x = m0 + 3.2
				while x < m1 - 3.2: S.box("gloss", 0x24282c, 0.03, 0.022, 1.25, x, 0.014, -v); x += 0.4
				for e in [-0.78, 0.78]: S.box("pane", 0xffffff, w - 6, 0.85, 0.03, cx, 0.45, -v + e).box("rubber", 0x101214, w - 5.6, 0.07, 0.1, cx, 0.92, -v + e); _wall(m0 + 3, m1 - 3, v - e - 0.06, v - e + 0.06)
				belts.append([m0 + 3, m1 - 3, v - 0.7, v + 0.7, q[1] * 0.75, 0.0])
		for k in 3:      # the shops at the back, 9.3 m each
			if m0 + (k + 1) * 9.3 > m1 + 0.4: break
			var x0 := m0 + k * 9.33; var x1 := x0 + 9.33; var c := (x0 + x1) / 2; var f0 := 22.5; var eat := (k == 1 and (side or L < 200)) or (L < 200 and k == 0 and m0 > -half)
			S.box("wall", 0xd8d6cf, 0.24, HIGH, DEEP - f0, x0, HIGH / 2, -(f0 + DEEP) / 2).box("wall", 0xe2e0d9, 9.33, HIGH - 3.1, 0.24, c, (HIGH + 3.1) / 2, -f0); _wall(x0 - 0.14, x0 + 0.14, f0, DEEP)
			if eat: _eat(S, FOOD[food % 3], c, f0); food += 1
			else: _shop(S, SHOPS[shop % SHOPS.size()], shop + 1, c, x0, x1, f0); shop += 1
		for v in [4.6, 7.0, 9.4]:
			x = m0 + 3
			while x < m1 - 2:
				if not gates.any(func(g) -> bool: return absf(g[0] - x) < 5.5) and not (absf(x - way.u) < way.w / 2 + 1.9): benches.append(Vector3(x, 0, -v)); _wall(x - 1.25, x + 1.25, v - 0.42, v + 0.42)
				x += 3.6
		x = m0 + 0.8
		for i in 3: S.box("gloss", [0x2f6a46, 0x2d5a86, 0x4a4f54][i], 0.44, 0.95, 0.42, x + i * 0.48, 0.475, -12.0).box("black", 0x0c0e10, 0.26, 0.07, 0.02, x + i * 0.48, 0.8, -11.78).box("steel", STEEL, 0.46, 0.03, 0.44, x + i * 0.48, 0.965, -12.0)
		_wall(x - 0.25, x + 1.25, 11.75, 12.25); x = m0 + 14; S.tube("steel", 0xd2d6d8, 0.42, 0.42, 3.4, x, 1.7, -13.2, null, 20).tube("gloss", 0x4a5056, 0.43, 0.43, 0.5, x, 2.8, -13.2, null, 20).tube("gloss", 0x4a5056, 0.44, 0.44, 0.14, x, 0.07, -13.2, null, 20)
		for i in 6: var a := i / 6.0 * TAU; S.tube("black", 0x16191c, 0.09, 0.09, 0.03, x + sin(a) * 0.43, 2.8, -13.2 - cos(a) * 0.43, [PI / 2, 0, -a], 12)
		_wall(x - 0.45, x + 0.45, 12.75, 13.65)
		for px in [m0 + 7, m0 + 21]:
			S.box("gloss", 0x5a5f63, 1.5, 0.55, 0.6, px, 0.275, -20.6).box("cloth", 0x3a2c20, 1.4, 0.02, 0.5, px, 0.55, -20.6); _wall(px - 0.78, px + 0.78, 20.25, 20.95)
			for i in 16: var r := _r(sin(i * 7.7 + px) * 4375.5); var a := r * 6.28; var h := 0.5 + r * 0.7; _leaf(S, [0x3f6b34, 0x55803e, 0x2f5a30][i % 3], Vector3(px - 0.6 + i * 0.08, 0.56, -20.7), Vector3(px - 0.52 + i * 0.08, 0.56, -20.5), Vector3(px - 0.5 + i * 0.08 + cos(a) * 0.28, 0.56 + h, -20.6 + sin(a) * 0.3), Vector3(px - 0.6 + i * 0.08 + cos(a) * 0.3, 0.6 + h * 0.9, -20.6 + sin(a) * 0.3))
		if near != null: _gate(S, near[0], near[1])
		if near != null or L < 200:
			pics.append(["board", Vector3(cx, 4.9, -13.9), 0.0, 6.0, 1.9]); pics.append(["board", Vector3(cx, 4.9, -14.1), PI, 6.0, 1.9]); S.box("gloss", DARK, 6.2, 2.0, 0.14, cx, 4.9, -14)
			for e in [-2.4, 2.4]: S.box("steel", STEEL, 0.04, HIGH - 5.9, 0.04, cx + e, (HIGH + 5.9) / 2, -14)
		m0 += 28
	for e in [-1.0, 1.0]: (mods[0 if e < 0 else mods.size() - 1] as Solid).box("wall", 0xcfd1cf, 0.2, HIGH, DEEP, e * (half - 0.4), HIGH / 2, -DEEP / 2)
	var B := Solid.new(); B.hall = true; bench_s = B
	for i in 4: var x := -0.9 + i * 0.6; B.soft("cloth", 0x3b434c, 0.52, 0.08, 0.5, x, 0.43, 0, [0.06, 0, 0], 0.03).soft("cloth", 0x3b434c, 0.52, 0.48, 0.06, x, 0.72, 0.27, [0.18, 0, 0], 0.03)
	for i in 5: B.box("gloss", STEEL, 0.05, 0.04, 0.42, -1.2 + i * 0.6, 0.62, 0.02).box("gloss", STEEL, 0.03, 0.2, 0.03, -1.2 + i * 0.6, 0.52, -0.15)
	B.box("gloss", 0x8f969b, 2.5, 0.06, 0.08, 0, 0.36, 0.05)
	for x in [-0.9, 0.9]: B.box("gloss", 0x8f969b, 0.06, 0.36, 0.06, x, 0.18, 0.05).box("gloss", 0x8f969b, 0.08, 0.03, 0.62, x, 0.015, 0.05)
	stool_s = Solid.new(); stool_s.hall = true; stool_s.tube("cloth", 0x8a5a34, 0.19, 0.18, 0.06, 0, 0.47, 0, null, 16).tube("gloss", STEEL, 0.03, 0.03, 0.44, 0, 0.23, 0, null, 8).tube("gloss", STEEL, 0.17, 0.18, 0.02, 0, 0.01, 0)
	var a0: float = way.u - way.w / 2; var a1: float = way.u + way.w / 2; plates = [[-half + 0.2, a0, 0.22, DEEP - 0.1, 0.0, 0.0], [a1, half - 0.2, 0.22, DEEP - 0.1, 0.0, 0.0], [a0, a1, 0.22, way.v0, 0.0, 0.0], [a0, a1, way.v1, DEEP - 0.1, 0.0, 0.0]]
	_wall(-half - 0.3, half + 0.3, DEEP - 0.1, DEEP + 0.4); _wall(-half - 0.4, -half + 0.55, 0, DEEP); _wall(half - 0.55, half + 0.4, 0, DEEP)
func _leaf(S: Solid, c: int, a: Vector3, b: Vector3, d: Vector3, e: Vector3) -> void: S.quad("cloth", c, a, b, d, e); S.quad("cloth", c, b, a, e, d)
func _eat(S: Solid, Q: Array, c: float, f0: float) -> void:
	_sign(Q[0], 6.4, 0.8, Q[1], c, 3.75, -f0 + 0.14); S.box("wood", 0x7b5b41, 7.4, 1.02, 0.7, c, 0.51, -f0 - 0.6).box("gloss", 0xe9e6df, 7.6, 0.05, 0.86, c, 1.045, -f0 - 0.6); _wall(c - 3.8, c + 3.8, f0 + 0.15, f0 + 1.05)
	S.box("pane", 0xffffff, 2.2, 0.5, 0.6, c - 2.3, 1.33, -f0 - 0.6).box("gloss", 0xb9bdc0, 2.2, 0.03, 0.62, c - 2.3, 1.59, -f0 - 0.6).box("lamp", 0xffe0b0, 2.0, 0.02, 0.04, c - 2.3, 1.56, -f0 - 0.36)
	for i in 8: S.soft("cloth", [0xb98548, 0x9a5f2c, 0xd9b36a, 0x7f9a4a][i % 4], 0.2, 0.09, 0.16, c - 3.2 + i * 0.26, 1.12, -f0 - 0.5 - (i % 2) * 0.2, null, 0.03)
	if Q[2] == "coffee":
		S.box("gloss", 0xc5cacd, 1.0, 0.5, 0.5, c + 1.6, 1.32, -f0 - 0.7).box("black", 0x15181b, 0.9, 0.18, 0.02, c + 1.6, 1.42, -f0 - 0.44).box("gloss", DARK, 1.04, 0.06, 0.54, c + 1.6, 1.6, -f0 - 0.7)
		for e in [-0.25, 0.25]: S.tube("gloss", STEEL, 0.035, 0.035, 0.1, c + 1.6 + e, 1.24, -f0 - 0.42).box("gloss", 0x1b1d20, 0.03, 0.03, 0.18, c + 1.6 + e, 1.24, -f0 - 0.34)
		for i in 9: S.tube("gloss", 0xf2efe8, 0.036, 0.028, 0.1, c + 1.2 + (i % 5) * 0.09, 1.69 + (0.1 if i > 4 else 0.0), -f0 - 0.7, null, 10)
	else:
		S.box("gloss", 0xb9bfc3, 1.5, 0.12, 0.55, c + 1.6, 1.12, -f0 - 0.7)
		for i in 3: S.tube("gloss", STEEL, 0.19, 0.17, 0.13, c + 1.1 + i * 0.5, 1.22, -f0 - 0.7).tube("cloth", [0xc98a2c, 0x8a3a1a, 0xe2d2a2][i], 0.17, 0.17, 0.02, c + 1.1 + i * 0.5, 1.29, -f0 - 0.7)
	S.box("gloss", DARK, 0.34, 0.26, 0.05, c + 0.3, 1.24, -f0 - 0.6, [-0.3, 0, 0]).box("lamp", 0x3a86b8, 0.3, 0.21, 0.052, c + 0.3, 1.245, -f0 - 0.61, [-0.3, 0, 0]); _sign("\n".join(Q[3]), 5.6, 1.5, 0x17191b, c, 2.35, -f0 - 2.6, 0.0, 0.62, 0xf2ead8)
	S.box("wall", 0xcfcabf, 9.1, HIGH, 0.1, c, HIGH / 2, -f0 - 2.7).box("lamp", 0xffe2ba, 7, 0.05, 0.1, c, 3.05, -f0 - 0.2)
	for i in 3:
		var x := c - 3 + i * 3; S.tube("gloss", 0xe6e2d8, 0.38, 0.38, 0.04, x, 0.75, -f0 + 3.0, null, 20).tube("gloss", STEEL, 0.035, 0.035, 0.74, x, 0.37, -f0 + 3.0, null, 8).tube("gloss", STEEL, 0.24, 0.26, 0.03, x, 0.015, -f0 + 3.0); _wall(x - 0.35, x + 0.35, f0 - 3.35, f0 - 2.65)
		for e in [-0.72, 0.72]: stools.append(Vector3(x + e, 0, -f0 + 3.0))
func _shop(S: Solid, Q: Array, shop: int, c: float, x0: float, x1: float, f0: float) -> void:
	_sign(Q[0], 5.6, 0.72, Q[1], c, 3.7, -f0 + 0.14)
	for q in [[x0 + 0.2, c - 1.6, 1], [c + 1.6, x1 - 0.2, 0]]: S.box("pane", 0xffffff, q[1] - q[0], 3, 0.03, (q[0] + q[1]) / 2, 1.5, -f0).box("gloss", 0x4a5056, 0.07, 3.1, 0.12, q[1] if q[2] else q[0], 1.55, -f0); _wall(q[0], q[1], f0 - 0.08, f0 + 0.08)
	var tone := [0xb7825a, 0x6f8fa6, 0x9aa66a, 0xb06a5e, 0xc9b48a, 0x5c6f8a]
	for e in [-1, 1]:
		for i in 4: S.box("wood", 0x8a6a4c, 0.42, 0.04, 6.4, c + e * 4.2, 0.4 + i * 0.52, -f0 - 4.6)
		S.box("wall", 0xcac5ba, 0.05, 2.3, 6.5, c + e * 4.44, 1.15, -f0 - 4.6); _wall(c + e * 4.2 - 0.25, c + e * 4.2 + 0.25, f0 + 1.3, f0 + 7.9)
		for i in 28:
			var r := _r(sin(i * 12.9 + c) * 43758.5)
			if r > 0.15: S.box("cloth", tone[int(r * 37) % 6], 0.24, 0.16 + r * 0.22, 0.3, c + e * 4.18, 0.42 + (i % 4) * 0.52 + 0.08 + r * 0.11, -f0 - 1.8 - (i / 4) * 0.92 - r * 0.1)
	S.box("wood", 0x7b5b41, 2.2, 0.95, 0.6, c, 0.475, -DEEP + 1.6).box("gloss", 0xe9e6df, 2.3, 0.04, 0.7, c, 0.97, -DEEP + 1.6); _wall(c - 1.15, c + 1.15, DEEP - 1.95, DEEP - 1.25)
	for e in [-2, 2]: S.box("wood", 0x8a6a4c, 1.3, 0.8, 0.8, c + e * 0.8, 0.4, -f0 - 3.6).soft("cloth", tone[(shop * 3) % 6], 1.0, 0.18, 0.5, c + e * 0.8, 0.9, -f0 - 3.6, null, 0.05)
	_wall(c - 2.3, c - 0.9, f0 + 3.2, f0 + 4.0); _wall(c + 0.9, c + 2.3, f0 + 3.2, f0 + 4.0); S.box("lamp", 0xffe6c4, 6, 0.04, 0.16, c, 3.0, -f0 - 2.5).box("lamp", 0xffe6c4, 6, 0.04, 0.16, c, 3.0, -f0 - 6.5).box("wall", 0xe6e3da, 9.1, 0.08, DEEP - f0 - 0.2, c, 3.12, -(f0 + DEEP) / 2 - 0.1)
func _gate(S: Solid, x: float, name: String) -> void:
	_sign("Gate " + name, 2.6, 0.7, 0x0f4c81, x, 3.25, -1.2); _sign("Gate " + name, 2.6, 0.7, 0x0f4c81, x, 3.25, -1.24, PI); S.box("gloss", DARK, 2.7, 0.8, 0.03, x, 3.25, -1.22)
	for e in [-1.1, 1.1]: S.box("steel", STEEL, 0.03, HIGH - 3.6, 0.03, x + e, (HIGH + 3.6) / 2, -1.22)
	for e in [-1, 1]: S.box("gloss", 0x3b4248, 0.12, 2.5, 0.3, x + e * 1.2, 1.25, -0.05); _wall(x + e * 1.2 - 0.08, x + e * 1.2 + 0.08, -0.4, 0.3)
	S.box("gloss", 0x3b4248, 2.5, 0.12, 0.3, x, 2.46, -0.05).box("carpet", 0x2f4a66, 2.2, 0.012, 3.0, x, 0.006, -1.4); doors.append([x, name])
	S.box("wood", 0x6f5540, 2.4, 1.05, 0.6, x + 3.6, 0.525, -2.6).box("gloss", 0xe9e6df, 2.5, 0.04, 0.72, x + 3.6, 1.07, -2.6).box("gloss", DARK, 0.5, 0.34, 0.03, x + 3.2, 1.3, -2.6, [0, 0.1, 0]).box("lamp", 0x2d7bb0, 0.46, 0.3, 0.032, x + 3.2, 1.3, -2.602, [0, 0.1, 0]); _wall(x + 2.35, x + 4.85, 2.25, 2.95)
	for i in 4:
		S.tube("gloss", STEEL, 0.025, 0.025, 0.95, x - 2.4, 0.48, -1.6 - i * 1.5, null, 8).tube("gloss", STEEL, 0.16, 0.17, 0.02, x - 2.4, 0.01, -1.6 - i * 1.5)
		if i: S.box("cloth", 0x1f3f66, 0.01, 0.05, 1.45, x - 2.4, 0.9, -0.85 - i * 1.5)
	_wall(x - 2.45, x - 2.35, 1.6, 6.1)

# ---------------------------------------------------------------- the ground floor
func _lobby(S: Solid, m0: float, m1: float, way: Dictionary, D: float, both: bool) -> void:
	var G := -UP; var C := -0.32; var sl: Array = low.solids; var wall := func(a: float, b: float, c: float, d: float) -> void: sl.append([a, b, c, d])
	var cx := (m0 + m1) / 2; var w := m1 - m0; var u: float = way.u; var v0: float = way.v0; var v1: float = way.v1; var hw: float = way.w / 2; var end := D if both else DEEP; var V := end - 0.3
	S.box("tile", 0xa3a6a4, w, 0.1, end + 0.4, cx, G - 0.05, -end / 2)
	for q in [[m0, u - hw, 0.0, end], [u + hw, m1, 0.0, end], [u - hw, u + hw, 0.0, v0], [u - hw, u + hw, v1, end]]:
		if q[1] - q[0] > 0.01 and q[3] - q[2] > 0.01: S.box("wall", 0xd9dad6, q[1] - q[0], 0.08, q[3] - q[2], (q[0] + q[1]) / 2, C + 0.04, -(q[2] + q[3]) / 2)
	for q in [[0.36, true], [V, both]]:
		var z: float = q[0]
		for r in ([[m0, u - 1.95], [u + 1.95, m1]] if q[1] else [[m0, m1]]): S.box("slabs", 0xb9ad98, r[1] - r[0], UP, 0.12, (r[0] + r[1]) / 2, G / 2, -z); wall.call(r[0], r[1], z - 0.15, z + 0.2)
		if q[1]: S.box("slabs", 0xb9ad98, 3.9, UP - 2.9, 0.12, u, (G + 2.9) / 2, -z)
	for x in [m0 + 0.06, m1 - 0.06]: S.box("wall", 0xd3d1ca, 0.12, UP, end, x, G / 2, -end / 2); wall.call(x - 0.2, x + 0.2, 0, end)
	for e in [-1, 1]:      # the side walls: fields of oak laths between stone, a steel skirting, and lit pictures
		var x := m0 + 0.13 if e < 0 else m1 - 0.13; var X := m0 + 0.17 if e < 0 else m1 - 0.17; S.box("gloss", 0x5b6468, 0.05, 0.14, end - 0.8, X, G + 0.07, -end / 2); var v := 1.0; var i := 0
		while v < end - 2:
			var a := minf(4.2, end - 0.6 - v); var b := minf(2.0, end - 0.6 - v - a); S.box("slats", 0xa87b50, 0.07, UP - 0.55, a, x, (G + C) / 2 - 0.02, -(v + a / 2))
			if b > 0.4:
				S.box("slabs", 0xa89a83, 0.09, UP - 0.55, b, x, (G + C) / 2 - 0.02, -(v + a + 0.1 + b / 2))
				if i % 2 == (0 if e < 0 else 1) and b > 1.6: S.box("gloss", DARK, 0.06, 2.0, 1.44, X + (0.04 if e < 0 else -0.04), G + 1.75, -(v + a + 0.1 + b / 2)); pics.append(["poster%d" % ((i + (0 if e < 0 else 3)) % 5), Vector3(X + (0.08 if e < 0 else -0.08), G + 1.75, -(v + a + 0.1 + b / 2)), PI / 2 if e < 0 else -PI / 2, 1.32, 1.86])
			v += 6.4; i += 1
	for v in [7.5, 24.5]:
		if v < V - 2:
			for x in [m0 + 5, m1 - 5]:
				if absf(x - u) > hw + 3.2 or v < v0 - 2 or v > v1 + 2: S.box("slats", 0xb08558, 5.6, 0.06, 4.6, x, C - 0.05, -v)
	for q in [[m0 + 1.3, 8.2], [m1 - 1.3, 8.2], [m0 + 1.3, 17.2], [m1 - 1.3, 17.2]]:
		var x: float = q[0]; var v: float = q[1]
		if v < V - 1 and absf(x - u) > hw + 0.9: S.tube("mould", 0xc2beb3, 0.34, 0.34, UP - 0.3, x, (G + C) / 2, -v, null, 24).tube("gloss", 0x8f979c, 0.37, 0.37, 0.18, x, G + 0.09, -v, null, 24).tube("lamp", 0xffe9c8, 0.40, 0.36, 0.05, x, C - 0.05, -v, null, 24); wall.call(x - 0.36, x + 0.36, v - 0.36, v + 0.36)
	for v in [4.0, 11.0, 21.0, 28.0]:
		if v < V:
			for x in ([m0 + 5, m1 - 5, cx] if v > v1 or v < v0 else [m0 + 5, m1 - 5]): S.box("lamp", 0xfff3e0, 5.5, 0.04, 0.24, x, C - 0.02, -v)
	# the steps: a wide stair in the middle, an escalator on each side
	var n := 26; var r := UP / n; var t := (v1 - v0) / n; var an := atan2(UP, v1 - v0); var ln := Vector2(UP, v1 - v0).length() + 0.4; var mid := -(v0 + v1) / 2
	for i in n: S.box("tile", 0xb7b9b6, 2.9, 0.05, t + 0.03, u, G + (i + 1) * r - 0.025, -(v0 + (i + 0.5) * t)).box("wall", 0x9fa3a2, 2.9, r, 0.02, u, G + (i + 0.5) * r, -(v0 + i * t))
	for e in [-1, 1]:
		var x: float = u + e * (hw - 0.72)
		for i in n: S.box("gloss", 0x33393d, 0.98, 0.05, t + 0.03, x, G + (i + 1) * r - 0.025, -(v0 + (i + 0.5) * t)).box("gloss", 0x4b5257, 0.98, r, 0.02, x, G + (i + 0.5) * r, -(v0 + i * t)).box("lamp", 0xffd34a, 0.98, 0.012, 0.03, x, G + (i + 1) * r + 0.001, -(v0 + i * t + 0.02))
		for k in [-0.58, 0.58]: S.box("gloss", 0xb4babe, 0.10, 0.34, ln, x + k, G + UP / 2 + 0.02, mid, [an, 0, 0]).box("pane", 0xffffff, 0.03, 0.80, ln, x + k, G + UP / 2 + 0.60, mid, [an, 0, 0]).box("rubber", 0x101214, 0.09, 0.07, ln, x + k, G + UP / 2 + 1.03, mid, [an, 0, 0])
	S.quad("wall", 0xc6c8c4, Vector3(u - hw, G, -v0), Vector3(u + hw, G, -v0), Vector3(u + hw, 0, -v1), Vector3(u - hw, 0, -v1))
	for e in [-1, 1]:
		var X: float = u + e * hw; var q := [Vector3(X, G, -v0), Vector3(X, G, -v1), Vector3(X, -0.1, -v1), Vector3(X, G + 0.05, -v0)]; S.quad("slabs", 0xb9ad98, q[0], q[1], q[2], q[3]); S.quad("slabs", 0xb9ad98, q[1], q[0], q[3], q[2]); wall.call(X - 0.08, X + 0.08, v0 + 0.6, v1 + 0.1)
	S.box("slabs", 0xb9ad98, hw * 2, UP - 0.1, 0.1, u, G / 2, -v1 - 0.05); wall.call(u - hw, u + hw, v1, v1 + 0.15); pics.append(["board", Vector3(u, G + 2.42, -v1 - 0.17), PI, 4.5, 2.2]); S.box("gloss", DARK, 4.7, 2.36, 0.08, u, G + 2.42, -v1 - 0.12); benches.append(Vector3(u, G, -v1 - 0.75)); wall.call(u - 1.25, u + 1.25, v1 + 0.4, v1 + 1.1)
	# check-in: a row of desks with their belts and screens, ropes in front
	var right := u < cx; var k0: float = u + hw + 2.2 if right else m0 + 1.2; var k1: float = m1 - 1.2 if right else u - hw - 2.2; var q0 := 19.5
	for i in maxi(2, floori((k1 - k0) / 2.9)):
		var x := k0 + 1.3 + i * 2.9; S.box("wood", 0x7b5b41, 1.5, 1.08, 0.7, x, G + 0.54, -q0 - 2.0).box("gloss", 0xe9e6df, 1.6, 0.05, 0.82, x, G + 1.1, -q0 - 2.0).box("gloss", DARK, 0.42, 0.30, 0.04, x - 0.3, G + 1.32, -q0 - 2.1).box("rubber", 0x1b1d1f, 0.7, 0.30, 2.2, x + 1.2, G + 0.18, -q0 - 2.6).box("gloss", 0xb4babe, 0.8, 0.10, 2.3, x + 1.2, G + 0.10, -q0 - 2.6)
		S.box("gloss", DARK, 1.5, 0.52, 0.06, x, G + 2.72, -q0 - 3.2).box("lamp", 0x2f8fd0 if i % 3 else 0x46b46a, 1.38, 0.42, 0.02, x, G + 2.72, -q0 - 3.16); wall.call(x - 0.85, x + 0.85, q0 + 1.6, q0 + 2.45); wall.call(x + 0.8, x + 1.6, q0 + 1.5, q0 + 3.7)
	S.box("slats", 0x9a6f47, k1 - k0, UP - 0.3, 0.12, (k0 + k1) / 2, G + UP / 2 - 0.1, -q0 - 4.2).box("gloss", 0x12324d, k1 - k0, 0.62, 0.05, (k0 + k1) / 2, G + 3.42, -q0 - 4.1); wall.call(k0, k1, q0 + 4.1, q0 + 4.4); _sign("Check-in", 3.2, 0.5, 0x12324d, (k0 + k1) / 2, G + 3.42, -q0 - 4.06)
	_sign("↑  Departure hall, gates, food", 4.6, 0.46, 0x0f4c81, u, G + 3.3, -v0 + 0.7); _sign("To the planes", 2.6, 0.42, 0x0f4c81, u, G + 3.25, -0.5, PI); S.box("gloss", DARK, 4.7, 0.52, 0.06, u, G + 3.3, -v0 + 0.66).box("gloss", DARK, 2.7, 0.48, 0.05, u, G + 3.25, -0.46)
	if both: _sign("Exit to the road", 2.8, 0.42, 0x0d5b2c, u, G + 3.25, -V + 0.12)
	for i in 5:
		var x := k0 + 1 + i * 2.2
		if x > k1: break
		S.tube("gloss", STEEL, 0.025, 0.025, 0.95, x, G + 0.48, -q0 + 1.2, null, 8).tube("gloss", STEEL, 0.16, 0.17, 0.02, x, G + 0.01, -q0 + 1.2)
		if x + 2.2 < k1 and i < 4: S.box("cloth", 0x1f3f66, 2.15, 0.05, 0.01, x + 1.1, G + 0.9, -q0 + 1.2)
	# the other side: seats, a bag belt that goes round
	var o0: float = m0 + 1.2 if right else u + hw + 2.2; var o1: float = u - hw - 1.4 if right else m1 - 1.2; var ox := (o0 + o1) / 2; var ow := o1 - o0
	if ow > 5.5:
		var bw := minf(ow - 1.6, 7); S.box("gloss", 0xb4babe, bw, 0.42, 3.4, ox, G + 0.21, -12).box("rubber", 0x1b1d1f, bw - 0.3, 0.03, 3.1, ox, G + 0.44, -12).box("gloss", 0x8f969b, bw - 1.9, 0.5, 1.4, ox, G + 0.5, -12); wall.call(ox - bw / 2 - 0.1, ox + bw / 2 + 0.1, 10.2, 13.8)
		for i in 6: S.soft("cloth", [0x2f3f5c, 0x7a2f26, 0x262b30, 0x5a6e3a, 0x8a6a1e, 0x47556b][i], 0.7, 0.32, 0.45, ox - bw / 2 + 0.8 + i * (bw - 1.6) / 5, G + 0.6, -10.75 if i % 2 else -13.25, null, 0.06)
		_sign("Baggage", 2.4, 0.46, 0x12324d, ox, G + 3.2, -10.2); _sign("Baggage", 2.4, 0.46, 0x12324d, ox, G + 3.2, -10.26, PI)
	var kx := (k0 + k1) / 2; var n1 := mini(4, floori((k1 - k0) / 1.5)); var z := -13.6
	for i in n1: var x := kx + (i - (n1 - 1) / 2.0) * 1.35; S.box("gloss", 0xe4e6e4, 0.46, 1.02, 0.34, x, G + 0.51, z).box("gloss", 0x0f4c81, 0.48, 0.10, 0.36, x, G + 0.86, z).box("gloss", DARK, 0.44, 0.38, 0.05, x, G + 1.25, z + 0.02, [-0.42, 0, 0]).box("lamp", 0x9fd4ff, 0.38, 0.30, 0.01, x, G + 1.265, z + 0.052, [-0.42, 0, 0]).box("gloss", 0xe4e6e4, 0.10, 0.5, 0.06, x, G + 1.62, z - 0.12).box("lamp", 0x56c271, 0.30, 0.12, 0.05, x, G + 1.92, z - 0.12); wall.call(x - 0.26, x + 0.26, 13.4, 13.85)
	if n1 > 0: _sign("Self check-in", 1.9, 0.30, 0x0f4c81, kx, G + 2.55, -13.72); S.box("gloss", DARK, 1.96, 0.36, 0.05, kx, G + 2.55, -13.76)
	if ow > 5:
		var iz := -6.4; S.tube("slats", 0xa87b50, 1.35, 1.35, 1.0, ox, G + 0.5, iz, null, 40).tube("slabs", 0xe2dccf, 1.50, 1.50, 0.06, ox, G + 1.05, iz, null, 40).tube("gloss", 0x5b6468, 1.38, 1.38, 0.12, ox, G + 0.06, iz, null, 40).tube("gloss", 0xe9ebeb, 1.7, 1.7, 0.16, ox, C - 0.62, iz, null, 40).tube("lamp", 0xffeccb, 1.62, 1.62, 0.02, ox, C - 0.71, iz, null, 40).box("gloss", DARK, 0.52, 0.34, 0.04, ox + 0.35, G + 1.30, iz, [0, 0.5, 0]).box("gloss", DARK, 0.52, 0.34, 0.04, ox - 0.45, G + 1.30, iz + 0.1, [0, -0.6, 0])
		for a in [0.0, 2.09, 4.19]: S.box("gloss", 0x5b6468, 0.02, 0.56, 0.02, ox + cos(a) * 1.2, C - 0.28, iz + sin(a) * 1.2)
		wall.call(ox - 1.35, ox + 1.35, 5.05, 7.75); _sign("i  Information", 1.8, 0.36, 0x0f4c81, ox, C - 0.98, iz + 1.0); _sign("i  Information", 1.8, 0.36, 0x0f4c81, ox, C - 0.98, iz - 1.0, PI)
		for e in [1, -1]: S.box("gloss", DARK, 1.86, 0.42, 0.04, ox, C - 0.98, iz + e * 0.97)
	for q in [[u - hw - 0.75, v0 + 0.4], [u + hw + 0.75, v0 + 0.4], [m0 + 1.0, 2.0], [m1 - 1.0, 2.0], [m0 + 1.0, V - 1.4], [m1 - 1.0, V - 1.4]]:
		if q[1] > 0.8 and q[1] < V - 0.5: _plant(S, q[0], G, -q[1]); wall.call(q[0] - 0.34, q[0] + 0.34, q[1] - 0.34, q[1] + 0.34)
	for x in [u - 4.6, u + 4.6]:
		if x > m0 + 2.8 and x < m1 - 2.8: benches.append(Vector3(x, G, -2.2)); wall.call(x - 1.25, x + 1.25, 1.88, 2.52)
	S.box("tile", 0x5e6264, 3.4, 0.012, maxf(0.5, v0 - 1.4), u, G + 0.004, -(v0 + 0.8) / 2).box("tile", 0xc9a23a, 0.30, 0.02, maxf(0.5, v0 - 1.6), u, G + 0.006, -(v0 + 0.8) / 2)
	for v in [24.5, 27.0]:
		if v < V - 1 and ow > 4: benches.append(Vector3(ox, G, -v)); wall.call(ox - 1.3, ox + 1.3, v - 0.4, v + 0.4)
	low.plates = [[m0 + 0.2, m1 - 0.2, 0.2, V, G, G], [u - 1.9, u + 1.9, -3.4, 0.6, G, G], [u - hw + 0.05, u + hw - 0.05, v0, v1, G, 0.0]]
	if both: low.plates.append([u - 1.9, u + 1.9, V - 0.3, D + 3.4, G, G])
	for e in [-1, 1]: low.belts.append([u + e * (hw - 0.72) - 0.5, u + e * (hw - 0.72) + 0.5, v0 + 0.1, v1 - 0.05, 0.0, e * 0.6])
func _plant(S: Solid, x: float, y: float, z: float) -> void:
	S.box("mould", 0x4a4d4e, 0.62, 0.62, 0.62, x, y + 0.31, z).box("carpet", 0x2b2118, 0.54, 0.02, 0.54, x, y + 0.625, z)
	for k in 17:
		var a := k * 2.4; var h := 0.75 + 0.55 * ((k * 37) % 11) / 11.0; var c := cos(a); var s := sin(a); var p := Vector3(x, y + 0.6, z); var g: int = [0x2f5a2c, 0x3b6b33, 0x27502a, 0x4a7a3a][k % 4]
		for i in 4:
			var t := (i + 1) / 4.0; var r := 0.10 + 0.52 * t * t; var q := Vector3(x + c * r, y + 0.6 + h * (t - 0.28 * t * t * t), z + s * r); var W := 0.055 * (1 - 0.8 * absf(t - 0.45)); var V0 := 0.055 * (1 - 0.8 * absf(t - 0.70)); var d := Vector3(s, 0, -c)
			_leaf(S, g, p - d * V0, p + d * V0, q if i == 3 else q + d * W, q if i == 3 else q - d * W); p = q

# ---------------------------------------------------------------- where your feet are. u: along, v: how far in, y: from the hall's floor
func floor_at(u: float, v: float, y: float, step := 0.5):      # the highest floor you can stand on here, or null
	var best = null
	if v < 0.3 and v > -1.7 and y > -1.0:
		for g in open: if absf(u - g) < 1.1: return 0.0
	for set_ in [plates, low.plates]:
		for p in set_:
			if u >= p[0] and u <= p[1] and v >= p[2] and v <= p[3]:
				var g: float = p[4] + (p[5] - p[4]) * (v - p[2]) / maxf(1e-6, p[3] - p[2])
				if g <= y + step and (best == null or g > best): best = g
	return best
func shut(u: float, v: float, y: float, r: float) -> bool:
	if y > -1.0 and v > -0.3 - r and v < 0.1 + r and absf(u) < L / 2 + 0.3 + r:      # the glass front, with a hole where a bridge is
		var hole := false
		for g in open: if absf(u - g) < 1.15 - r: hole = true
		if not hole: return true
	for p in (solids if y > -1.0 else low.solids):
		if u > p[0] - r and u < p[1] + r and v > p[2] - r and v < p[3] + r: return true
	return false
## a moving walkway or an escalator under your feet: how it carries you [along, in], metres a second
func carry(u: float, v: float, y: float) -> Vector2:
	for p in (belts if y > -0.3 else low.belts):
		if u > p[0] and u < p[1] and v > p[2] and v < p[3]: return Vector2(p[4], p[5])
	return Vector2.ZERO

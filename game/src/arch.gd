extends RefCounted
## Buildings grown by rules (arch.js). A seed (the airport's own letters) picks a family of roof, a wall, a frame, a colour; the rules then set out every bay,
## post, shutter, gutter and strut. So every airport gets a terminal of its own, the same one as in the browser game, and the same one each time you come back.
## x: along the building, z: out over the apron, y: from the floor of the hall, which lies UP metres over the ground.
const Solid := preload("res://src/solid.gd")
const UP := 4.4; const DEEP := 32.0; const HIGH := 7.6; const MOD := 28.0; const G := -UP
const WHITE := 0xe9ebeb; const STEEL := 0xb4babe; const YEL := 0xd9a514; const BLK := 0x1d2022
const M32 := 0xFFFFFFFF
class Dice:
	var h := 2166136261
	func _init(s: String) -> void:
		for i in s.length(): h = ((h ^ s.unicode_at(i)) * 16777619) & M32
		n()
	func n() -> float:
		h = (h + 0x6D2B79F5) & M32; var t: int = ((h ^ (h >> 15)) * (1 | h)) & M32; t = (((t + (((t ^ (t >> 7)) * (61 | t)) & M32)) & M32) ^ t) & M32; return float((t ^ (t >> 14)) & M32) / 4294967296.0
	func of(L: Array) -> Variant: return L[int(floor(n() * L.size()))]
	func within(a: float, b: float) -> float: return a + (b - a) * n()

static func design(key: String, L: float) -> Dictionary:
	var r := Dice.new(key); var small := L <= 56; var wall: Array = r.of([["stone", 0xc9b48f], ["stone", 0xd9d2c4], ["brick", 0x9a6a50], ["conc", 0xb3ada0], ["conc", 0xc9c6be], ["panel", 0xd2d6d8], ["plaster", 0xdcd5c8], ["brick", 0xb58a68]])
	var d := {"r": r, "small": small}; d["roof"] = r.of(["gable", "gable", "canopy", "gull"]) if small else r.of(["wave", "vault", "fold", "canopy", "gull"]); d["wall"] = wall[0]; d["tone"] = wall[1]
	d["frame"] = r.of([0x8c959b, 0x31373c, 0xe2e6e7, 0x75624e, 0x4a5459]); d["skin"] = r.of(["fin", "blade", "grid"]); d["under"] = r.of(["oak", "oak", "panel"]); d["post"] = r.of(["tree", "round", "vee"]); d["accent"] = r.of([0x0f4c81, 0x1d6b57, 0x9b3024, 0xb8761c, 0x3b4a63, 0x5b3b66]); d["metal"] = r.of([0xc9cfd2, 0xdfe3e4, 0x9aa7ad, 0xb9b2a4]); return d

static func _post(A: Solid, x: float, z: float) -> void: A.tube("body", YEL, 0.09, 0.09, 1.0, x, G + 0.5, z, null, 10); A.tube("body", BLK, 0.092, 0.092, 0.16, x, G + 0.68, z, null, 10); A.ball("body", YEL, 0.09, x, G + 1.0, z, 0.6)
# ---------- the ground floor: bay after bay of seven metres ----------
static func ground_floor(A: Solid, W: Solid, d: Dictionary, L: float, D: float, door: float) -> void:
	var h := L / 2; var r: Dice = d.r; var WALL: String = d.wall; var C: int = d.tone; var top := 3.15; var fr: int = d.frame
	for side in [[0.0, 1.0], [-D, -1.0]]:
		var z0: float = side[0]; var s: float = side[1]; var B := func(k: String, c: int, w: float, hh: float, dp: float, x: float, y: float, o: float, q = null) -> void: A.box(k, c, w, hh, dp, x, y, z0 + s * o, q)
		B.call("conc", 0x8f8d86, L, 2.2, 0.34, 0.0, G - 1.08, -0.13)
		var i := 0
		while i * 7 < L - 0.1:
			var a := -h + i * 7; var b := a + 7; var nl := absf(a - door) < 0.1; var nr := absf(b - door) < 0.1; var inn := floorf((a + 0.01 + h) / MOD) == floorf((door + h) / MOD)
			if not nl: B.call("conc" if WALL == "panel" else WALL, 0xb9b8b2 if WALL == "panel" else C, 0.84, UP - 0.2, 0.46, a, G + (UP - 0.2) / 2, 0.02); B.call("slab", 0x55585a, 0.94, 0.46, 0.56, a, G + 0.23, 0.03)
			a = door + 2.62 if nl else a + 0.42; b = door - 2.62 if nr else b - 0.42; var w := b - a; var c := (a + b) / 2; B.call(WALL, C, w, UP - top - 0.2, 0.30, c, G + (top + UP - 0.2) / 2, -0.15)
			var kind := "office" if nl or nr else str(r.of(["shutter", "dock", "dock", "office", "louvre", "door", "office", "shutter"]) if s > 0 else r.of(["glass", "glass", "glass", "office", "louvre"]))
			if kind == "dock" and inn: kind = "office"
			var ow := minf(w - 0.5, {"shutter": 4.6, "dock": 5.2, "office": 4.9, "louvre": 4.4, "door": 1.3, "glass": w - 0.02}[kind]); var sill := 0.95 if kind == "office" else (0.45 if kind == "louvre" else 0.0); var e := (w - ow) / 2
			if e > 0.02:
				for q in [-1.0, 1.0]: B.call(WALL, C, e, top, 0.30, c + q * (ow + e) / 2, G + top / 2, -0.15)
			if sill > 0: B.call(WALL, C, ow, sill, 0.30, c, G + sill / 2, -0.15)
			if kind != "dock" and kind != "glass": B.call("slab", 0x55585a, w, 0.34, 0.10, c, G + 0.17, 0.03)
			if kind == "office" or kind == "glass":
				var gh := top - sill; W.box("black", 0, ow, gh, 0.06, c, G + sill + gh / 2, z0 - s * 0.24); var n := maxi(2, roundi(ow / 1.55))
				for k in n + 1: B.call("panel", fr, 0.07, gh, 0.14, c - ow / 2 + 0.035 + k * (ow - 0.07) / n, G + sill + gh / 2, -0.18)
				for y in ([sill + 0.04, top - 0.04, 2.35] if kind == "glass" else [sill + 0.04, top - 0.04]): B.call("panel", fr, ow, 0.08, 0.14, c, G + y, -0.18)
				if sill > 0: B.call("slab", 0x9a9c9a, ow + 0.16, 0.07, 0.42, c, G + sill, 0.02)
			elif kind == "shutter":
				var sc: int = r.of([0xa4adb2, 0x8b969c, d.accent, 0xc2c6c4]); B.call("shutter", sc, ow, top - 0.42, 0.08, c, G + (top - 0.42) / 2, -0.24); A.box("panel", 0x8b9499, ow, 0.44, 0.34, c, G + top - 0.22, z0 - s * 0.14); A.box("rubber", BLK, ow, 0.10, 0.12, c, G + 0.05, z0 - s * 0.22)
				for q in [-1.0, 1.0]: B.call("steel", 0x9aa1a5, 0.12, top - 0.42, 0.16, c + q * (ow / 2 - 0.05), G + (top - 0.42) / 2, -0.16); _post(A, c + q * (ow / 2 + 0.25), z0 + s * 0.75)
				B.call("panel", 0xf0f1ee, 0.62, 0.62, 0.04, c - ow / 2 - 0.42, G + 2.45, 0.02)
			elif kind == "dock":
				var dp := 5.4; var zc := z0 - s * dp / 2; var sh := 0x8e9292; A.box("pave", 0x66675f, ow, 0.10, dp, c, G - 0.03, zc); A.box("conc", 0x9a9890, ow, 0.12, dp, c, G + top + 0.06, zc); A.box("plaster", sh, ow, top, 0.12, c, G + top / 2, z0 - s * dp)
				for q in [-1.0, 1.0]: A.box("plaster", sh, 0.12, top, dp, c + q * (ow / 2 + 0.05), G + top / 2, zc); A.box("steel", YEL, 0.10, 1.1, 0.10, c + q * (ow / 2 - 0.12), G + 0.55, z0 + s * 0.1); _post(A, c + q * (ow / 2 + 0.2), z0 + s * 0.75)
				A.box("lamp", 0xfff3dc, ow * 0.7, 0.05, 0.16, c, G + top - 0.05, z0 - s * 1.7); A.box("lamp", 0xfff3dc, ow * 0.7, 0.05, 0.16, c, G + top - 0.05, z0 - s * 4.0)
				# a belt that brings the bags out, and a few cans waiting
				var bx := c - ow * 0.22; A.box("steel", 0x9aa1a5, 1.05, 0.10, 4.6, bx, G + 0.78, z0 - s * 3.0); A.box("rubber", 0x222426, 0.86, 0.04, 4.6, bx, G + 0.85, z0 - s * 3.0)
				for zz in [1.1, 2.9, 4.8]:
					for q in [-0.46, 0.46]: A.box("steel", 0x7d868b, 0.07, 0.76, 0.07, bx + q, G + 0.38, z0 - s * zz)
				for k in 3:
					if r.n() > 0.3: var bc: int = r.of([0x7a2f26, 0x2c3947, 0x4d5a3c, 0x23262b]); A.soft("matt", bc, 0.44, 0.30, 0.66, bx, G + 1.03, z0 - s * (1.6 + k * 1.35), [0, r.within(-0.3, 0.3), 0], 0.06)
				if r.n() > 0.35: A.box("panel", 0xc3c9cb, 1.5, 1.55, 1.5, c + ow * 0.25, G + 0.95, z0 - s * 3.6); A.box("steel", 0x7d868b, 1.56, 0.12, 1.56, c + ow * 0.25, G + 0.14, z0 - s * 3.6); A.box("matt", d.accent, 1.52, 0.34, 1.52, c + ow * 0.25, G + 1.25, z0 - s * 3.6)
			elif kind == "louvre":
				B.call("black", 0x111416, ow, top - sill, 0.05, c, G + (top + sill) / 2, -0.27); var y := sill + 0.12
				while y < top - 0.05: B.call("panel", fr, ow, 0.035, 0.24, c, G + y, -0.10, [s * 0.62, 0, 0]); y += 0.19
				for q in [-1.0, 0.0, 1.0]: B.call("panel", fr, 0.08, top - sill, 0.12, c + q * (ow / 2 - 0.04), G + (top + sill) / 2, -0.02)
			else:
				B.call("panel", r.of([d.accent, 0x6d777c, 0x40484d]), ow - 0.1, 2.2, 0.07, c, G + 1.1, -0.17); A.box(WALL, C, ow, top - 2.25, 0.2, c, G + (top + 2.25) / 2, z0 - s * 0.15)
				for q in [-1.0, 1.0]: B.call("steel", 0x8f979c, 0.07, 2.25, 0.16, c + q * (ow / 2 - 0.03), G + 1.12, -0.12)
				B.call("steel", STEEL, 0.05, 0.24, 0.08, c + ow / 2 - 0.22, G + 1.08, -0.11); B.call("panel", fr, 1.9, 0.08, 1.0, c, G + 2.5, 0.42); A.box("lamp", 0xffe9c6, 0.5, 0.05, 0.12, c, G + 2.44, z0 + s * 0.4); A.box("pave", 0x8c8b84, 1.8, 0.14, 1.0, c, G + 0.05, z0 + s * 0.45)
			if i % 2 == 0 and kind != "door" and not nl: B.call("panel", 0x3a4146, 0.30, 0.22, 0.16, a - 0.42, G + 3.55, 0.30); A.box("lamp", 0xffe2b4, 0.22, 0.05, 0.10, a - 0.42, G + 3.43, z0 + s * 0.32)
			if i % 4 == 2:
				A.bar("steel", fr, Vector3(a - 0.12, HIGH, z0 + s * 0.36), Vector3(a - 0.12, G + 0.1, z0 + s * 0.36), 0.07, 0.07, 8)
				for y in [G + 1, G + 3, 2.0, 5.0]: B.call("steel", fr, 0.2, 0.05, 0.2, a - 0.12, y, 0.30)
			i += 1
		# the edge of the upper floor, with a line in the airport's colour
		B.call("panel", WHITE, L + 0.6, 0.50, 0.62, 0.0, 0.02, 0.06); A.box("body", d.accent, L + 0.64, 0.09, 0.66, 0, -0.17, z0 + s * 0.06)

# ---------- the glass front of the upper floor ----------
static func curtain(A: Solid, W: Solid, d: Dictionary, L: float, D: float) -> void:
	var h := L / 2; var c: int = d.frame; W.box("black", 0, L - 0.4, HIGH, 0.1, 0, HIGH / 2, -0.12); W.box("black", 0, L - 0.4, HIGH, 0.1, 0, HIGH / 2, -D + 0.12); var oak: bool = d.under == "oak"
	for side in [[0.0, 1.0], [-D, -1.0]]:
		var z0: float = side[0]; var s: float = side[1]; var B := func(k: String, q: int, w: float, hh: float, dp: float, x: float, y: float, o: float, r = null) -> void: A.box(k, q, w, hh, dp, x, y, z0 + s * o, r)
		var x := -h; var i := 0
		while x <= h + 0.1:
			var big := i % 2 == 0
			if d.skin == "fin": B.call("panel", c, 0.10 if big else 0.05, HIGH, 0.62 if big else 0.16, x, HIGH / 2, 0.32 if big else 0.10)
			elif d.skin == "grid": B.call("panel", c, 0.13, HIGH, 0.24, x, HIGH / 2, 0.13)
			elif big: B.call("panel", c, 0.13, HIGH, 0.30, x, HIGH / 2, 0.16)
			else: B.call("panel", c, 0.05, HIGH, 0.12, x, HIGH / 2, 0.07)
			if i % 14 == 0 and i > 0: B.call("steel", 0x6f787d, 0.24, HIGH, 0.10, x, HIGH / 2, 0.05)
			x += 2; i += 1
		for y in ([1.25, 2.5, 3.8, 5.1, 6.35] if d.skin == "grid" else [2.5, 5.1]): B.call("panel", c, L, 0.09, 0.20 if d.skin == "grid" else 0.15, 0.0, y, 0.09)
		B.call("panel", c, L, 0.22, 0.34, 0.0, 0.36, 0.12); B.call("panel", c, L, 0.34, 0.40, 0.0, HIGH - 0.10, 0.12)
		if d.skin == "blade":
			for y in [3.9, 5.1, 6.3]:
				B.call("oakH" if oak else "panel", 0xa87f55 if oak else WHITE, L, 0.06, 0.58, 0.0, y, 0.78, [s * 0.30, 0, 0]); var x2 := -h + 4
				while x2 < h: B.call("steel", c, 0.05, 0.07, 0.6, x2, y - 0.03, 0.55); x2 += 8
	# the two ends: wall, a long window, and a steel stair down from the hall
	for s in [-1.0, 1.0]:
		var X: float = s * (h + 0.18); A.box(d.wall, d.tone, 0.40, HIGH + UP + 0.1, D - 0.2, X, (HIGH - UP) / 2, -D / 2); A.box("slab", 0x55585a, 0.5, 0.46, D + 0.1, X, G + 0.23, -D / 2); A.box("panel", WHITE, 0.62, 0.5, D + 0.7, X, 0.02, -D / 2); A.box("body", d.accent, 0.66, 0.09, D + 0.74, X, -0.17, -D / 2)
		W.box("black", 0, 0.06, 4.0, D - 14, s * (h + 0.40), 3.6, -D / 2 - 1); var zc := -D / 2 - 1; var w := D - 14
		for y in [1.55, 5.65]: A.box("panel", c, 0.26, 0.14, w + 0.3, s * (h + 0.46), y, zc)
		var z := -w / 2; var st := w / roundf(w / 3.4)
		while z <= w / 2 + 0.01: A.box("panel", c, 0.24, 4.1, 0.10, s * (h + 0.46), 3.6, zc + z); z += st
		if s > 0:
			var x0 := h + 1.25; var y := 0.0; A.box("panel", 0x6d777c, 0.08, 2.2, 1.1, h + 0.42, 1.12, -3.2); A.box("chequer", 0x8d9294, 1.6, 0.06, 2.2, x0, -0.03, -3.4)
			for f in 2:
				var za := -8.2 if f else -4.5; var zb := -4.5 if f else -8.2; var x := x0 + (0.42 if f else -0.42); var n := 11; var y1 := y - UP / 2
				for i in n: A.box("chequer", 0x8d9294, 0.78, 0.04, 0.32, x, lerpf(y, y1, (i + 0.5) / n), lerpf(za, zb, (i + 0.5) / n))
				for e in [-0.4, 0.4]:
					A.bar("steel", 0x7d868b, Vector3(x + e, y - 0.05, za), Vector3(x + e, y1 - 0.05, zb), 0.05); A.bar("steel", STEEL, Vector3(x + e, y + 0.98, za), Vector3(x + e, y1 + 0.98, zb), 0.025)
					for i in 4: var t := i / 3.0; A.bar("steel", STEEL, Vector3(x + e, lerpf(y, y1, t), lerpf(za, zb, t)), Vector3(x + e, lerpf(y, y1, t) + 0.98, lerpf(za, zb, t)), 0.018, 0.018, 6)
				y = y1
			A.box("chequer", 0x8d9294, 1.6, 0.06, 1.2, x0, -UP / 2 - 0.03, -8.8)
			for q in [[x0 - 0.75, -9.3], [x0 + 0.75, -9.3], [x0 + 0.75, -2.4]]: A.bar("steel", 0x7d868b, Vector3(q[0], G, q[1]), Vector3(q[0], -UP / 2 + 1 if q[1] < -9 else 1.0, q[1]), 0.06)

# ---------- the roofs ----------
# Each gives back how high its underside is over a place (z), where its edges are and where machines may stand
static func roof(kind: String, A: Solid, W: Solid, d: Dictionary, L: float, D: float) -> Dictionary:
	match kind:
		"wave": return _wave(A, W, d, L, D)
		"vault": return _vault(A, W, d, L, D)
		"fold": return _fold(A, W, d, L, D)
		"canopy": return _canopy(A, W, d, L, D)
		"gull": return _gull(A, W, d, L, D)
	return _gable(A, W, d, L, D)
static func _wave(A: Solid, W: Solid, d: Dictionary, L: float, D: float) -> Dictionary:      # one long wing that rises over the apron
	var h := L / 2; var z0 := 9.5; var z1 := -D - 12; var X := h + 5; var fr: int = d.frame; var Y := func(t: float) -> float: return HIGH + 0.6 + 3.4 * sin(PI * pow(maxf(t, 0), 0.8)) * (1 - 0.25 * t)
	var T := func(t: float) -> float: return 0.30 + 0.75 * sin(PI * clampf(t, 0.02, 0.98))
	var Z := func(t: float) -> float: return lerpf(z0, z1, t)
	var nu := maxi(2, roundi(L / 28)); A.sheet("seam", d.metal, nu, 22, func(u: float, v: float) -> Vector3: return Vector3(lerpf(-X, X, u), Y.call(v), Z.call(v)))
	A.sheet(d.under, 0xb08a62 if d.under == "oak" else 0xd9dddd, nu, 22, func(u: float, v: float) -> Vector3: return Vector3(lerpf(-X, X, u), Y.call(1 - v) - T.call(1 - v), Z.call(1 - v)))
	for s in [-1.0, 1.0]: A.sheet("panel", WHITE, 22, 1, func(u: float, v: float) -> Vector3: var t: float = u if s > 0 else 1 - u; return Vector3(s * X, lerpf(Y.call(t) - T.call(t), Y.call(t), v), Z.call(t)))
	for q in [[0.0, 1.0], [1.0, -1.0]]:
		var y: float = Y.call(q[0]); var z: float = Z.call(q[0]); var th: float = T.call(q[0]); var e: float = X * q[1]; A.quad("panel", WHITE, Vector3(-e, y - th, z), Vector3(e, y - th, z), Vector3(e, y, z), Vector3(-e, y, z)); A.bar("steel", d.metal, Vector3(-X, y - 0.02, z + q[1] * 0.10), Vector3(X, y - 0.02, z + q[1] * 0.10), 0.13, 0.13, 10)
	var x := -h + 7
	while x < h:
		for t in [0.36, 0.60]:
			var a := atan2(Y.call(t + 0.01) - Y.call(t - 0.01), Z.call(t - 0.01) - Z.call(t + 0.01)); A.push(x, Y.call(t), Z.call(t), [a, 0, 0]); W.push(x, Y.call(t), Z.call(t), [a, 0, 0]); A.box("panel", WHITE, 5.2, 0.44, 8.4, 0, 0.10, 0); W.box("black", 0, 4.8, 0.06, 8.0, 0, 0.33, 0)
			for q in [-1.6, 0.0, 1.6]: A.box("panel", fr, 0.08, 0.10, 8.0, q, 0.36, 0)
			for q in [-2.7, 0.0, 2.7]: A.box("panel", fr, 4.8, 0.10, 0.08, 0, 0.36, q)
			A.pop(); W.pop()
		x += 14
	var tz := func(z: float) -> float: return clampf((z0 - z) / (z0 - z1), 0, 1)
	return {"at": func(z: float) -> float: return Y.call(tz.call(z)) - T.call(tz.call(z)), "top": func(z: float) -> float: return Y.call(tz.call(z)), "z0": z0, "z1": z1, "flat": func(z: float) -> bool: return z < -DEEP - 2 and z > z1 + 9}
static func _vault(A: Solid, W: Solid, d: Dictionary, L: float, D: float) -> Dictionary:      # a row of barrel vaults, open to both sides under glass
	var h := L / 2; var z0 := 9.0; var z1 := -D - 11; var n := roundi(L / 14); var rise := 3.7; var R := (49 + rise * rise) / (2 * rise); var yb := HIGH + 0.55; var nu := 14; var fr: int = d.frame; var oak: bool = d.under == "oak"; var arc := func(x: float, o := 0.0) -> float: return yb - (R - rise) + sqrt(maxf(0, (R + o) * (R + o) - x * x))
	for k in n:
		var c := -h + 7 + k * 14; var X := func(u: float) -> float: return c + lerpf(-7, 7, u)
		var low := func(u: float) -> float: return maxf(yb - 0.05, arc.call(lerpf(-7, 7, u) * 0.96, -0.36))
		A.sheet("seamH", d.metal, nu, 1, func(u: float, v: float) -> Vector3: return Vector3(X.call(u), arc.call(lerpf(-7, 7, u)), lerpf(z0, z1, v))); A.sheet("oakH" if oak else "plaster", 0xb08a62 if oak else 0xe2dfd8, nu, 1, func(u: float, v: float) -> Vector3: return Vector3(c + lerpf(-6.72, 6.72, u), low.call(u), lerpf(z1, z0, v)))
		A.sheet("panel", WHITE, nu, 1, func(u: float, v: float) -> Vector3: return Vector3(lerpf(c + lerpf(-6.72, 6.72, u), X.call(u), v), lerpf(low.call(u), arc.call(lerpf(-7, 7, u)), v), z0)); A.sheet("panel", WHITE, nu, 1, func(u: float, v: float) -> Vector3: return Vector3(lerpf(c + lerpf(6.72, -6.72, u), X.call(1 - u), v), lerpf(low.call(1 - u), arc.call(lerpf(7, -7, u)), v), z1))
		for q in [[-0.05, 1.0], [-D + 0.05, -1.0]]:
			var z: float = q[0]; var s: float = q[1]; W.sheet("black", 0, nu, 1, func(u: float, v: float) -> Vector3: var e := u if s > 0 else 1 - u; return Vector3(c + lerpf(-6.7, 6.7, e), lerpf(yb - 0.6, low.call(e), v), z))
			for i in range(1, 6): var a := PI * i / 6; var ex := cos(a); var t := (ex + 1) / 2; A.bar("panel", fr, Vector3(c + ex * 1.6, yb + 0.05 + sin(a) * 0.5, z + s * 0.10), Vector3(c + ex * 6.5, maxf(yb, low.call(t)) + 0.02, z + s * 0.10), 0.055, 0.055, 6)
			A.box("panel", fr, 13.4, 0.18, 0.26, c, yb + 0.02, z + s * 0.10); A.sheet("panel", fr, 10, 1, func(u: float, v: float) -> Vector3: var e := u if s > 0 else 1 - u; var a := PI * (1 - e); return Vector3(c + cos(a) * lerpf(1.5, 1.72, v), yb + 0.05 + sin(a) * lerpf(0.46, 0.60, v), z + s * 0.16))
		A.box("panel", WHITE, 1.6, 0.5, z0 - z1 - 16, c, yb + rise + 0.12, (z0 + z1) / 2); var zz := z0 - 10
		while zz > z1 + 10: A.box("panel", fr, 1.7, 0.10, 0.18, c, yb + rise + 0.34, zz); zz -= 1.4
	for k in n + 1: var x := -h + k * 14; A.box("conc", 0xc4c1b8, 0.95, 0.62, z0 - z1 - 0.3, x, yb - 0.12, (z0 + z1) / 2); A.box("steel", 0x7d868b, 0.6, 0.06, z0 - z1 - 0.4, x, yb + 0.21, (z0 + z1) / 2)
	return {"at": func(_z: float) -> float: return yb - 0.43, "top": func(_z: float) -> float: return yb + rise, "z0": z0, "z1": z1, "step": 14.0, "flat": func(_z: float) -> bool: return false, "edge": yb + 0.2}
static func _fold(A: Solid, W: Solid, d: Dictionary, L: float, D: float) -> Dictionary:      # folded plates of concrete
	var h := L / 2; var z0 := 9.0; var z1 := -D - 11; var p := 14.0; var n := roundi(L / p); var yb := HIGH + 0.55; var hi := 3.6; var th := 0.34; var c0 := 0xccc8bd; var fr: int = d.frame
	for k in n:
		for s in [-1.0, 1.0]:
			var c := -h + p / 2 + k * p; var a: float = c + s * p / 2; var u := [Vector3(a, yb, z0), Vector3(c, yb + hi, z0), Vector3(c, yb + hi, z1), Vector3(a, yb, z1)]; var lo: Array = u.map(func(q: Vector3) -> Vector3: return q - Vector3(0, th, 0))
			for q in [[u[0], u[1], u[2], u[3]], [lo[3], lo[2], lo[1], lo[0]], [lo[0], lo[1], u[1], u[0]], [u[3], u[2], lo[2], lo[3]]]:
				if s < 0: A.quad("conc", c0, q[0], q[1], q[2], q[3])
				else: A.quad("conc", c0, q[1], q[0], q[3], q[2])
			for ze in [[-0.05, 1.0], [-D + 0.05, -1.0]]:
				var z: float = ze[0]; var e: float = ze[1]; var y := yb - th; var A1 := Vector3(a, y, z); var C1 := Vector3(c, y, z); var T1 := Vector3(c, y + hi, z)
				if (e > 0) == (s < 0): W.quad("black", 0, A1, C1, T1, T1)
				else: W.quad("black", 0, C1, A1, T1, T1)
				for t in [0.33, 0.66]: A.bar("panel", fr, Vector3(lerpf(a, c, t), y, z + e * 0.10), Vector3(lerpf(a, c, t), y + hi * t, z + e * 0.10), 0.06, 0.06, 6)
				if s < 0: A.bar("panel", fr, Vector3(c, y, z + e * 0.10), Vector3(c, y + hi, z + e * 0.10), 0.08, 0.08, 6); A.box("panel", fr, p, 0.16, 0.26, c, y + 0.05, z + e * 0.10)
	for k in n + 1: A.box("steel", 0x7d868b, 0.7, 0.10, z0 - z1 - 0.4, -h + k * p, yb + 0.07, (z0 + z1) / 2)
	for s in [-1.0, 1.0]: A.box("conc", c0, 0.3, 0.9, z0 - z1, s * (h + 0.1), yb - 0.2, (z0 + z1) / 2)
	return {"at": func(_z: float) -> float: return yb - th, "top": func(_z: float) -> float: return yb + hi, "z0": z0, "z1": z1, "step": p, "flat": func(_z: float) -> bool: return false, "edge": yb}
static func _canopy(A: Solid, W: Solid, d: Dictionary, L: float, D: float) -> Dictionary:      # a flat blade with a deep, ribbed underside
	var h := L / 2; var sm: bool = d.small; var z0 := 6.5 if sm else 10.0; var z1 := -D - (7.0 if sm else 12.0); var y := HIGH + 0.35; var X := h + 4.5; var o: bool = d.under == "oak"; var fr: int = d.frame
	var out := [[z0, y + 0.95], [z0, y + 1.18], [z0 - 1.0, y + 1.75], [z1 + 1.0, y + 1.75], [z1, y + 1.18], [z1, y + 0.95], [z1 + 7, y + 0.02], [z0 - 7, y + 0.02]]; out.reverse(); A.drawn("panel", WHITE, out, -X, X)
	A.quad("oak" if o else "panel", 0xa87f55 if o else 0xd9dddd, Vector3(X - 0.3, y, z0 - 6.9), Vector3(X - 0.3, y + 0.87, z0 - 0.35), Vector3(-X + 0.3, y + 0.87, z0 - 0.35), Vector3(-X + 0.3, y, z0 - 6.9)); A.quad("oak" if o else "panel", 0xa87f55 if o else 0xd9dddd, Vector3(-X + 0.3, y, z1 + 6.9), Vector3(-X + 0.3, y + 0.87, z1 + 0.35), Vector3(X - 0.3, y + 0.87, z1 + 0.35), Vector3(X - 0.3, y, z1 + 6.9))
	A.box("felt", 0x8d8f8c, X * 2 - 3, 0.05, z0 - z1 - 4, 0, y + 1.76, (z0 + z1) / 2); var x := -X + 1.75
	while x < X - 1:
		for q in [[z0 - 0.7, 0.6], [z1 + 0.7, -D - 0.6]]: var e := 1.0 if q[0] > 0 else -1.0; A.push(x, y + 0.30, (q[0] + q[1]) / 2, [e * atan2(0.62, 6.5) * -1, 0, 0]); A.box("oak" if o else "panel", 0x8c6744 if o else 0xc6cbcc, 0.16, 0.42, absf(q[0] - q[1]), 0, 0, 0); A.pop()
		x += 3.5
	x = -h + 7
	while x < h:
		for z in [-9.0, -17.0]:
			A.box("panel", WHITE, 2.7, 0.5, 2.7, x, y + 1.95, z); W.box("black", 0, 2.4, 0.06, 2.4, x, y + 2.22, z)
			for q in [-0.6, 0.6]: A.box("panel", fr, 0.07, 0.08, 2.4, x + q, y + 2.25, z); A.box("panel", fr, 2.4, 0.08, 0.07, x, y + 2.25, z + q)
		x += 7
	if (d.r as Dice).n() > 0.4 and D > 38:
		x = -h + 5
		while x < h - 3:
			for z in [-26.0, -29.6]: A.box("black", 0x101a2c, 2.1, 0.05, 3.2, x, y + 2.35, z, [-0.22, 0, 0]); A.box("steel", STEEL, 0.05, 0.55, 0.05, x, y + 2.1, z - 1.2)
			x += 2.3
	var at := func(z: float) -> float:
		if z > z0 - 7: return lerpf(y, y + 0.92, clampf((z - z0 + 7) / 6.6, 0, 1))
		return lerpf(y, y + 0.92, clampf((z1 + 7 - z) / 6.6, 0, 1)) if z < z1 + 7 else y
	return {"at": at, "top": func(_z: float) -> float: return y + 1.78, "z0": z0, "z1": z1, "flat": func(z: float) -> bool: return z < -DEEP - 1 and z > z1 + 4}
static func _gull(A: Solid, W: Solid, d: Dictionary, L: float, D: float) -> Dictionary:      # two wings that lean together over the middle, high windows under them
	var h := L / 2; var sm: bool = d.small; var z0 := 7.0 if sm else 10.0; var z1 := -D - (7.0 if sm else 11.0); var zm := -D * 0.52; var X := h + 4; var th := 0.55; var o: bool = d.under == "oak"; var nu := maxi(2, roundi(L / 28)); var fr: int = d.frame
	var Y := func(z: float) -> float: return lerpf(HIGH + 1.4, HIGH + 5.2, (z - zm) / (z0 - zm)) if z > zm else lerpf(HIGH + 1.4, HIGH + 4.6, (z - zm) / (z1 - zm))
	for q in [[z0, zm], [zm, z1]]:
		var a: float = q[0]; var b: float = q[1]; A.sheet("seam", d.metal, nu, 1, func(u: float, v: float) -> Vector3: return Vector3(lerpf(-X, X, u), Y.call(lerpf(a, b, v)), lerpf(a, b, v)))
		A.sheet("oak" if o else "panel", 0xb08a62 if o else 0xd9dddd, nu, 1, func(u: float, v: float) -> Vector3: var z := lerpf(b, a, v); return Vector3(lerpf(-X, X, u), Y.call(z) - (th if absf(z - zm) < 1 else 0.30), z))
		for s in [-1.0, 1.0]:
			var ya: float = Y.call(a); var yb: float = Y.call(b); var p := [Vector3(s * X, ya - (th if a == zm else 0.3), a), Vector3(s * X, yb - (th if b == zm else 0.3), b), Vector3(s * X, yb, b), Vector3(s * X, ya, a)]
			if s > 0: A.quad("panel", WHITE, p[0], p[1], p[2], p[3])
			else: A.quad("panel", WHITE, p[1], p[0], p[3], p[2])
	for q in [[z0, 1.0], [z1, -1.0]]: var y: float = Y.call(q[0]); A.box("panel", WHITE, X * 2, 0.42, 0.16, 0, y - 0.12, q[0] + q[1] * 0.06); A.bar("steel", d.metal, Vector3(-X, y + 0.05, q[0] + q[1] * 0.16), Vector3(X, y + 0.05, q[0] + q[1] * 0.16), 0.10, 0.10, 8)
	A.box("steel", 0x7d868b, X * 2, 0.10, 1.0, 0, HIGH + 1.44, zm)
	for q in [[-0.05, 1.0], [-D + 0.05, -1.0]]:
		var z: float = q[0]; var s: float = q[1]; var t: float = Y.call(z) - 0.32; var y0 := HIGH + 0.1; W.box("black", 0, L - 0.4, t - y0, 0.08, 0, (t + y0) / 2, z - s * 0.06); var x := -h
		while x <= h + 0.1: A.box("panel", fr, 0.10, t - y0, 0.24, x, (t + y0) / 2, z + s * 0.10); x += 4
	for s in [-1.0, 1.0]:
		for q in [[0.0, zm], [zm, -D]]:
			var a: float = q[0]; var b: float = q[1]; var x: float = s * (h + 0.18); var p := [Vector3(x, HIGH, a), Vector3(x, HIGH, b), Vector3(x, Y.call(b) - (th if b == zm else 0.3), b), Vector3(x, Y.call(a) - (th if a == zm else 0.3), a)]
			if s > 0: A.quad(d.wall, d.tone, p[0], p[1], p[2], p[3])
			else: A.quad(d.wall, d.tone, p[1], p[0], p[3], p[2])
	return {"at": func(z: float) -> float: return Y.call(z) - 0.32, "top": Y, "z0": z0, "z1": z1, "flat": func(_z: float) -> bool: return false}
static func _gable(A: Solid, W: Solid, d: Dictionary, L: float, D: float) -> Dictionary:      # a tiled roof with gables, for small fields
	var h := L / 2; var z0 := 2.4; var z1 := -D - 2.4; var zm := -D / 2; var X := h + 1.6; var hi := minf(8, D * 0.17); var Y := func(z: float) -> float: return lerpf(HIGH + 0.45, HIGH + 0.45 + hi, 1 - absf(z - zm) / (z0 - zm))
	var T: Array = (d.r as Dice).of([["tiles", 0x9c5a44], ["tiles", 0x8a4a35], ["slate", 0x5d6266]]); var nu := roundi(L / 14); var ym: float = Y.call(zm)
	for q in [[z0, zm], [zm, z1]]:
		var a: float = q[0]; var b: float = q[1]; A.sheet(T[0], T[1], nu, 1, func(u: float, v: float) -> Vector3: return Vector3(lerpf(-X, X, u), Y.call(lerpf(a, b, v)) + 0.05, lerpf(a, b, v))); A.sheet("oakH", 0xa87f55, nu, 1, func(u: float, v: float) -> Vector3: return Vector3(lerpf(-X, X, u), Y.call(lerpf(b, a, v)) - 0.22, lerpf(b, a, v)))
	A.bar(T[0], T[1], Vector3(-X, ym + 0.06, zm), Vector3(X, ym + 0.06, zm), 0.16, 0.16, 8)
	for q in [[z0, 1.0], [z1, -1.0]]:
		var z: float = q[0]; var s: float = q[1]; var y: float = Y.call(z); A.box("panel", WHITE, X * 2, 0.30, 0.06, 0, y - 0.08, z); A.bar("steel", 0x6f787d, Vector3(-X, y - 0.02, z + s * 0.10), Vector3(X, y - 0.02, z + s * 0.10), 0.09, 0.09, 8); var x := -X + 0.8
		while x < X: A.box("oak", 0x8c6744, 0.10, 0.16, 2.3, x, y - 0.05, z - s * 1.15, [s * atan2(hi, z0 - zm), 0, 0]); x += 1.4
	for s in [-1.0, 1.0]:
		var x: float = s * (h + 0.18); var a := Vector3(x, HIGH, 0.1); var b := Vector3(x, HIGH, -D - 0.1); var c := Vector3(x, ym - 0.2, zm)
		if s > 0: A.quad(d.wall, d.tone, a, b, c, c)
		else: A.quad(d.wall, d.tone, b, a, c, c)
		A.push(s * (h + 0.42), HIGH + hi * 0.42, zm, [0, 0, PI / 2]); A.tube("panel", WHITE, 1.05, 1.05, 0.10, 0, 0, 0, null, 24); A.tube("black", 0x20292d, 0.85, 0.85, 0.14, 0, 0, 0, null, 24); A.pop()
		for q in [[z0, zm], [zm, z1]]: var m: float = (q[0] + q[1]) / 2; var l := Vector2(q[0] - q[1], hi).length(); var an := atan2(hi, q[0] - q[1]); A.box("panel", WHITE, 0.08, 0.34, l, s * X, Y.call(m) - 0.06, m, [an if q[0] == z0 else -an, 0, 0])
	# a little lantern on the ridge
	A.box(d.wall, d.tone, 3.0, 1.6, 3.0, 0, ym + 0.3, zm); A.box("panel", WHITE, 3.3, 0.16, 3.3, 0, ym + 1.15, zm)
	for q in [[-1.15, -1.15], [1.15, -1.15], [-1.15, 1.15], [1.15, 1.15]]: A.box("panel", WHITE, 0.22, 1.7, 0.22, q[0], ym + 2.0, zm + q[1])
	W.box("black", 0, 2.1, 1.5, 2.1, 0, ym + 2.0, zm); A.tube(T[0], T[1], 0.05, 2.5, 1.7, 0, ym + 3.7, zm, [0, PI / 4, 0], 4); A.bar("steel", STEEL, Vector3(0, ym + 4.5, zm), Vector3(0, ym + 6.2, zm), 0.03)
	return {"at": func(z: float) -> float: return Y.call(z) - 0.25, "top": Y, "z0": z0, "z1": z1, "flat": func(_z: float) -> bool: return false, "tame": true}

# ---------- small things that stand about ----------
static func lamp_post(A: Solid, x: float, y: float, z: float, s: float, c := 0x8f979c) -> void:
	A.tube("conc", 0x9c9a92, 0.24, 0.27, 0.5, x, y + 0.2, z, null, 12); A.tube("steel", c, 0.06, 0.10, 7.4, x, y + 3.9, z, null, 12); A.bar("steel", c, Vector3(x, y + 7.3, z), Vector3(x, y + 7.75, z + s * 1.7), 0.05, 0.04, 8); A.box("panel", 0x4a5357, 0.34, 0.10, 0.95, x, y + 7.78, z + s * 2.0, [s * -0.12, 0, 0]); A.box("lamp", 0xffe7c2, 0.26, 0.03, 0.7, x, y + 7.72, z + s * 2.0, [s * -0.12, 0, 0])
static func _cart(A: Solid, x: float, y: float, z: float, r: Dice, k: int) -> void:
	A.box("panel", 0x59646c, 1.5, 0.12, 2.6, x, y + 0.45, z); A.box("seam", [0x2f5a86, 0x8a9297, 0x2f5a86][k % 3], 1.62, 0.07, 2.72, x, y + 1.80, z); A.box("panel", 0x59646c, 1.5, 1.3, 0.05, x, y + 1.1, z - 1.28)
	for i in 5:
		if r.n() > 0.25: var c: int = r.of([0x7a2f26, 0x2c3947, 0x6f6a5c, 0x23262b, 0x3a5a4a, 0x8a6a2e]); A.soft("matt", c, 0.62, 0.34, 0.46, x + (i % 2 - 0.5) * 0.68, y + 0.70 + (0.36 if i > 3 else 0.0), z - 0.85 + ((i % 4) >> 1) * 0.85 + (0.4 if i > 3 else 0.0), [0, r.within(-0.2, 0.2), 0])
	for e in [-0.72, 0.72]:
		for q in [-1.2, 0.0, 1.22]: A.box("steel", STEEL, 0.05, 1.3, 0.05, x + e, y + 1.13, z + q)
	for q in [-0.85, 0.85]:
		for e in [-0.62, 0.62]: A.tube("rubber", 0x17181a, 0.2, 0.2, 0.16, x + e, y + 0.2, z + q, [0, 0, PI / 2], 14); A.tube("steel", 0x9aa1a5, 0.1, 0.1, 0.17, x + e, y + 0.2, z + q, [0, 0, PI / 2], 10)
	A.bar("steel", 0x59646c, Vector3(x, y + 0.42, z + 1.3), Vector3(x, y + 0.32, z + 2.0), 0.04)
static func _trolleys(A: Solid, x: float, y: float, z: float, r: Dice) -> void:
	var n := 6 + int(r.n() * 5)
	for i in n:
		var X := x + i * 0.34
		for e in [-0.27, 0.27]: A.bar("steel", STEEL, Vector3(X, y + 0.18, z + e), Vector3(X + 0.85, y + 0.24, z + e), 0.018, 0.018, 5); A.bar("steel", STEEL, Vector3(X, y + 0.18, z + e), Vector3(X - 0.12, y + 1.02, z + e), 0.018, 0.018, 5)
		A.bar("rubber", BLK, Vector3(X - 0.12, y + 1.02, z - 0.27), Vector3(X - 0.12, y + 1.02, z + 0.27), 0.024, 0.024, 5)
	A.box("steel", STEEL, n * 0.34 + 1.4, 0.05, 0.05, x + n * 0.17, y + 0.9, z + 0.42); A.box("panel", 0x4a5357, 0.08, 1.1, 0.08, x - 0.5, y + 0.6, z + 0.42); A.box("panel", 0x4a5357, 0.08, 1.1, 0.08, x + n * 0.34 + 0.8, y + 0.6, z + 0.42)
## a glass porch on the ground with doors that stand open. s: which way it looks
static func porch(S: Solid, u: float, y: float, z: float, s: float, deep: float, d: Dictionary) -> void:
	var c := z + s * deep / 2; var f: int = d.frame; var oak: bool = d.under == "oak"; S.box("panel", WHITE, 5.4, 0.22, deep + 0.6, u, y + 3.62, c + s * 0.1); S.box("oak" if oak else "panel", 0xa87f55 if oak else 0xd9dddd, 5.0, 0.04, deep + 0.3, u, y + 3.49, c + s * 0.1); S.box("panel", 0x20643c, 5.44, 0.60, 0.10, u, y + 3.24, z + s * (deep + 0.14)); S.box("chequer", 0x3d4244, 4.4, 0.05, deep + 0.6, u, y + 0.02, c + s * 0.2)
	for e in [-1.0, 1.0]:
		S.box("panel", f, 0.14, 3.5, 0.14, u + e * 2.45, y + 1.75, z + s * deep); S.box("panel", f, 0.10, 3.4, 0.10, u + e * 2.45, y + 1.7, z + s * 0.12); S.box("pane", 0xffffff, 0.04, 2.9, deep - 0.2, u + e * 2.45, y + 1.46, c); S.box("panel", f, 0.10, 0.10, deep, u + e * 2.45, y + 2.95, c); S.box("panel", f, 0.10, 0.16, deep, u + e * 2.45, y + 0.10, c)
		S.box("pane", 0xffffff, 0.85, 2.8, 0.05, u + e * 1.98, y + 1.42, z + s * deep); S.box("panel", f, 0.07, 2.85, 0.09, u + e * 1.54, y + 1.42, z + s * deep); S.box("steel", STEEL, 0.04, 0.5, 0.05, u + e * 1.60, y + 1.1, z + s * (deep + 0.07))
	S.box("panel", f, 4.9, 0.14, 0.16, u, y + 2.92, z + s * deep); S.box("pane", 0xffffff, 4.8, 0.45, 0.04, u, y + 3.2, z + s * deep); S.box("lamp", 0xfff1da, 3.6, 0.04, 0.3, u, y + 3.46, c)

# ---------- the outside of a terminal ----------
## gives {A: Solid, W: Solid (glass), signs: [{text, h, at, back, flat, wide}], plan}
static func shell(L: float, D: float, name: String, code: String, door: float, piers: Array, key: String) -> Dictionary:
	var A := Solid.new(); var W := Solid.new("glass"); var W0 := Solid.new("glass");      # W: the panes that open into the hall; W0: the windows of the offices below, which stay
	var h := L / 2; var d := design(key, L); var r: Dice = d.r; var signs: Array = []; var fr: int = d.frame
	ground_floor(A, W0, d, L, D, door); curtain(A, W, d, L, D); var R := roof(d.roof, A, W, d, L, D); var tame: bool = R.get("tame", false); var stp: bool = R.has("step"); var under: Callable = R.at; var topc: Callable = R.top; var flat: Callable = R.flat
	# struts from the glass front to the edge over the apron
	if not tame:
		var x := -h + (0.0 if stp else 4.0); var end := h + 0.1 if stp else h - 3.9
		while x <= end:
			var z: float = R.z0 - 1.6; var y: float = under.call(z)
			if d.post == "vee" or stp:
				for s in [-1.0, 1.0]: A.bar("steel", fr, Vector3(x + (s * 0.5 if stp else 0.0), 2.6, 0.5), Vector3(x + s * (0.3 if stp else 1.8), y, z), 0.09, 0.07, 10)
			elif d.post == "tree":
				var m := Vector3(x, 3.6, 3.4); A.bar("steel", fr, Vector3(x, 1.0, 0.5), m, 0.13, 0.10, 10)
				for e in [[-1.7, z], [1.7, z], [-1.4, 2.4], [1.4, 2.4]]: A.bar("steel", fr, m, Vector3(x + e[0], under.call(e[1]), e[1]), 0.07, 0.05, 8)
			else: A.bar("steel", fr, Vector3(x, 1.2, 0.5), Vector3(x, y, z), 0.15, 0.09, 12)
			A.box("steel", 0x6f787d, 0.5, 0.5, 0.14, x, 2.6, 0.46); x += R.get("step", 8.0)
		# columns along the road
		x = -h + (0.0 if stp else 7.0)
		while x <= h + 0.1:
			if absf(x - door) >= 3.2:
				var z := -D - 6.9; var y: float = under.call(z)
				if d.post == "tree":
					var m := y - 4.2; A.bar("steel", fr, Vector3(x, G, z), Vector3(x, m, z), 0.26, 0.20, 14); A.tube("conc", 0x9c9a92, 0.42, 0.48, 0.9, x, G + 0.4, z, null, 16)
					for e in [[-3.2, 2.6], [3.2, 2.6], [-3.2, -2.8], [3.2, -2.8]]: A.bar("steel", fr, Vector3(x, m - 0.1, z), Vector3(x + e[0], under.call(z + e[1]), z + e[1]), 0.11, 0.07, 8)
				elif d.post == "vee":
					for s in [-1.0, 1.0]: A.bar("conc", 0xc4c1b8, Vector3(x + s * 0.25, G, z), Vector3(x + s * 2.6, y, z), 0.30, 0.24, 14)
				else: A.bar("conc", 0xc4c1b8, Vector3(x, G, z), Vector3(x, y, z), 0.46, 0.36, 18); A.tube("conc", 0xb3b0a7, 0.60, 0.60, 0.16, x, G + 0.06, z, null, 18); A.tube("panel", fr, 0.52, 0.40, 0.25, x, y - 0.12, z, null, 18)
			x += 14
	# machines on the roof: air handlers with their fans, ducts
	var mx := -h + 10; var mz := -D * 0.80
	while flat.call(mz) and mx < h - 9:
		var y: float = topc.call(mz) - 0.05; var w := r.within(4, 7); A.box("panel", 0xc3c8c9, w, 1.9, 2.9, mx, y + 1.05, mz); A.box("steel", 0x6f787d, w + 0.1, 0.14, 3.0, mx, y + 0.12, mz); A.box("black", 0x1b2023, w * 0.5, 1.1, 0.05, mx - w * 0.1, y + 1.05, mz + 1.46)
		for i in 7: A.box("panel", 0x9aa3a7, w * 0.5, 0.03, 0.14, mx - w * 0.1, y + 0.58 + i * 0.16, mz + 1.5, [0.5, 0, 0])
		for i in int(w / 2): var X := mx - w / 2 + 1.1 + i * 2; A.tube("panel", 0xaab1b4, 0.78, 0.82, 0.42, X, y + 2.2, mz, null, 18); A.tube("black", 0x15191b, 0.70, 0.70, 0.02, X, y + 2.42, mz, null, 18); A.box("steel", 0x8f979c, 1.4, 0.03, 0.10, X, y + 2.45, mz); A.box("steel", 0x8f979c, 0.10, 0.03, 1.4, X, y + 2.46, mz)
		A.box("corrH", 0xb4babd, r.within(3, 6), 0.8, 0.9, mx + w / 2 + 2, y + 0.9, mz + 0.4); mx += r.within(17, 30)
	# the name, standing free on the edge of the roof on both sides
	var hh := 1.5 if d.small else 2.3
	for q in [[R.z0 - 1.7, 1.0], [R.z1 + 1.7, -1.0]]: signs.append({"text": name.to_upper() + (("  " + code) if code != "" else ""), "h": hh, "z": q[0], "s": q[1], "edge": float(R.edge) if R.has("edge") else float(topc.call(q[0])), "more": 3.4 if stp else 0.0, "roof": true, "wide": L * 0.8})
	for q in [[0.0, 1.0, "Entrance"], [-D, -1.0, "Departures"]]: porch(A, door, G, q[0], q[1], 3.4, d); signs.append({"text": q[2], "h": 0.40, "at": Vector3(door, G + 3.24, q[0] + q[1] * 3.62), "s": q[1], "roof": false, "wide": 3.4})
	# glass walkways that wait for the bridges
	for x in piers:
		A.box("chequer", 0x7e8587, 2.9, 0.14, 15, x, -0.10, 7.6); A.box("panel", 0xcfd4d5, 3.1, 0.34, 15.2, x, -0.34, 7.6); A.box("seam", d.metal, 3.2, 0.20, 15.3, x, 2.88, 7.6); A.box("panel", 0xd6dadb, 2.9, 0.75, 0.1, x, 0.38, 15.05); A.box("conc", 0xa9a69c, 0.75, UP + 1.2, 0.75, x, G / 2 - 0.8, 12); A.box("conc", 0x9a978e, 2.6, 0.45, 0.9, x, -0.70, 12)
		for e in [-1.0, 1.0]:
			A.box("panel", 0xd6dadb, 0.10, 0.62, 15, x + e * 1.45, 0.30, 7.6); A.box("pane", 0xffffff, 0.04, 2.1, 15, x + e * 1.42, 1.66, 7.6); A.box("panel", fr, 0.14, 0.14, 15, x + e * 1.45, 2.74, 7.6); var z := 0.6
			while z <= 15.05: A.box("panel", fr, 0.16, 2.9, 0.10, x + e * 1.48, 1.35, z); z += 2.4
		A.tube("panel", 0xcfd4d5, 2.0, 2.0, 0.40, x, -0.22, 16.6, null, 24); A.tube("panel", WHITE, 2.15, 2.15, 0.25, x, 2.90, 16.6, null, 24); A.tube("corrH", 0xaab3b7, 1.9, 1.9, 2.7, x, 1.35, 16.6, null, 24)
	# the road side: a kerb with paving, a drop-off road, bollards, benches, lamps
	var K := -D - 4; A.box("paver", 0xb0a897, L + 6, 0.16, 7.4, 0, G + 0.05, K - 0.1); A.box("conc", 0xb7b4ab, L + 6, 0.20, 0.24, 0, G + 0.06, K - 3.9); A.box("tar", 0x55585a, L + 26, 0.06, 9.2, 0, G + 0.02, -D - 12.6); var x := -h
	while x < h: A.box("matt", 0xe2e3df, 4, 0.065, 0.14, x, G + 0.025, -D - 12.6); x += 9
	for z in [-8.35, -16.9]: A.box("matt", 0xe2e3df, L + 26, 0.064, 0.12, 0, G + 0.024, -D + z)
	for i in 7: A.box("matt", 0xe9eae6, 0.5, 0.066, 8.2, door - 3 + i, G + 0.026, -D - 12.6)
	x = -h + 3
	while x < h - 2:
		if absf(x - door) > 4.5: A.tube("steel", 0xaab1b5, 0.075, 0.075, 0.95, x, G + 0.58, K - 3.45, null, 10); A.ball("steel", 0xaab1b5, 0.075, x, G + 1.05, K - 3.45, 0.7)
		x += 3.5
	x = -h + 6
	while x < h: lamp_post(A, x, G, -D - 7.35, -1, fr); x += 24
	x = -h + 12
	while x < h - 6:
		if absf(x - door) >= 7:
			A.box("conc", 0xb9b6ad, 0.5, 0.42, 0.55, x - 0.8, G + 0.32, K + 1.6); A.box("conc", 0xb9b6ad, 0.5, 0.42, 0.55, x + 0.8, G + 0.32, K + 1.6)
			for i in 4: A.box("oakH", 0x9a7048, 2.4, 0.05, 0.12, x, G + 0.56, K + 1.40 + i * 0.14)
			A.tube("panel", 0x4a5357, 0.24, 0.22, 0.85, x + 2.3, G + 0.55, K + 1.6, null, 16); A.tube("steel", STEEL, 0.25, 0.25, 0.05, x + 2.3, G + 1.0, K + 1.6, null, 16)
		x += 21
	for q in [door - 17, door + 17]:
		if absf(q) < h - 5: _trolleys(A, q, G, K + 2.6, r)
	# light masts and the small things that stand about on an apron
	for q in [-h - 14, h + 14]:
		A.tube("steel", 0x9aa1a5, 0.20, 0.36, 21, q, G + 10.5, 8, null, 14); A.tube("conc", 0x9c9a92, 0.7, 0.75, 0.7, q, G + 0.3, 8, null, 16); A.box("steel", 0x6f777c, 4.2, 0.16, 0.16, q, G + 20.6, 8.1); A.box("steel", 0x6f777c, 4.2, 0.16, 0.16, q, G + 21.4, 8.1)
		for i in 6: A.box("panel", 0x565e63, 0.62, 0.52, 0.22, q - 1.75 + i * 0.7, G + 21.0, 8.28, [0.5, 0, 0]); A.box("lamp", 0xfff1d8, 0.52, 0.42, 0.04, q - 1.75 + i * 0.7, G + 20.95, 8.42, [0.5, 0, 0])
		for i in 28: A.box("steel", 0x8f979c, 0.34, 0.03, 0.03, q, G + 1.5 + i * 0.68, 8.42)
	for i in roundi(L / 40):
		var X := -h + 22 + i * 38
		if absf(X - door) < 9 or piers.any(func(p) -> bool: return absf(p - X) < 6): continue
		for k in 3: _cart(A, X + k * 2.2, G, 3.8, r, k)
	for q in [[0.0, 1.0], [-D, -1.0]]: W.box("black", 0, 5.2, UP - 0.25, 0.06, door, G + (UP - 0.25) / 2, q[0] - q[1] * 0.2)
	return {"A": A, "W": W, "W0": W0, "signs": signs, "plan": d}

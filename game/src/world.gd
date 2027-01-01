extends RefCounted
## The world: one fixed island. No drawing here. Ported one to one from world.js of the browser game.

const SIZE := 36000.0
static var N := 0
static var CELL := 0.0
static var heights := PackedFloat32Array()
static var AIRPORTS: Array = [
	{"name": "Home", "x": 0.0, "z": 0.0, "hdg": 0.0, "len": 3600.0, "wid": 60.0, "elev": 14.0, "plain": 7500.0},
	{"name": "Ridge", "x": 9500.0, "z": -9500.0, "hdg": 60.0, "len": 1000.0, "wid": 26.0, "elev": 320.0, "plain": 2300.0},
]
## hard surfaces besides the runways: [airport, along, across, length along, width across, kind]
static var PAVED: Array = [
	[0, 0, 200, 3560, 25, "taxi"], [0, -1750, 121, 26, 182, "link"], [0, -900, 121, 26, 182, "link"], [0, 0, 121, 26, 182, "link"], [0, 900, 121, 26, 182, "link"], [0, 1750, 121, 26, 182, "link"],
	[0, 300, 322, 860, 220, "apron"], [0, -1300, 276, 420, 128, "apron"], [0, -620, 300, 300, 176, "apron"],
	[1, -300, 52, 130, 78, "apron"], [1, 120, 30, 16, 34, "link"], [1, -90, 46, 440, 12, "taxi"],
]
static var wet := false
static var grip := 0.0
static var cleared: Array = []      # round places without trees: [x, z, how wide]
static var deck_k := 1.0

static func setup() -> void:
	if N > 0: return
	for a in AIRPORTS:
		a["dx"] = sin(deg_to_rad(a.hdg)); a["dz"] = -cos(deg_to_rad(a.hdg))
	var f := FileAccess.open("res://data/height.bin", FileAccess.READ)
	N = f.get_32(); var k := f.get_double(); var off := f.get_double()
	CELL = SIZE / N
	var n := (N + 1) * (N + 1); heights.resize(n)
	var raw := f.get_buffer(n * 2)
	for i in n:
		heights[i] = raw.decode_u16(i * 2) * k + off

## height of the land (below 0 means sea bed)
static func land(x: float, z: float) -> float:
	if swap_ground.is_valid(): return swap_ground.call(x, z)
	var gx := (x + SIZE / 2) / CELL; var gz := (z + SIZE / 2) / CELL
	if gx < 0 or gz < 0 or gx >= N or gz >= N: return -60.0
	var i := int(floor(gx)); var j := int(floor(gz)); var u := gx - i; var v := gz - j; var k := j * (N + 1) + i
	var a := heights[k]; var b := heights[k + 1]; var c := heights[k + N + 1]; var d := heights[k + N + 2]
	return a + (b - a) * u + (c - a) * v if u + v <= 1.0 else d + (c - d) * (1 - u) + (b - d) * (1 - v)

static func _lip(d: float, h: float) -> float:
	return h * clampf(1 + d / 1.4, 0, 1)

## the runway lies 5 cm above the grass and the taxiways 3 cm, with a gentle lip
static func slab(x: float, z: float) -> float:
	var h := 0.0
	for i in AIRPORTS.size():
		var a: Dictionary = AIRPORTS[i]; var px: float = x - a.x; var pz: float = z - a.z
		if px * px + pz * pz > 6.3e6: continue
		var al: float = px * a.dx + pz * a.dz; var ac: float = pz * a.dx - px * a.dz
		h = maxf(h, _lip(minf(a.len / 2 - absf(al), a.wid / 2 - absf(ac)), 0.05))
		for q in PAVED:
			if q[0] == i: h = maxf(h, _lip(minf(q[3] / 2.0 - absf(al - q[1]), q[4] / 2.0 - absf(ac - q[2])), 0.03))
	return h

## over the real Earth the ground comes from somewhere else (swap in world.js)
static var swap_ground := Callable(); static var swap_water := Callable(); static var swap_paved := Callable(); static var swap_lift := Callable()
static func height(x: float, z: float) -> float:
	if swap_ground.is_valid(): return swap_ground.call(x, z) + (swap_lift.call(x, z) if swap_lift.is_valid() else 0.0)
	return maxf(land(x, z), 0.0) + slab(x, z)

static func rough(x: float, z: float) -> float:
	var k := deck_k if paved(x, z) else 5.0
	return k * (0.011 * sin(x * 0.112 + z * 0.093 + 1.3 * sin(z * 0.021)) + 0.0035 * sin(x * 0.31 - z * 0.27 + 0.7) + (0.002 if k > 1 else 0.0005) * sin(x * 1.21 + z * 0.97))

static func is_water(x: float, z: float) -> bool:
	if swap_water.is_valid(): return swap_water.call(x, z)
	return land(x, z) < 0

static func on_runway(a: Dictionary, x: float, z: float) -> Vector2:      # x = along, y = across
	var px: float = x - a.x; var pz: float = z - a.z
	return Vector2(px * a.dx + pz * a.dz, px * -a.dz + pz * a.dx)

static func paved(x: float, z: float) -> bool:
	if swap_paved.is_valid(): return swap_paved.call(x, z)
	for a in AIRPORTS:
		var r := on_runway(a, x, z)
		if absf(r.x) < a.len / 2 and absf(r.y) < a.wid / 2: return true
	for q in PAVED:
		var r := on_runway(AIRPORTS[q[0]], x, z)
		if absf(r.x - q[1]) < q[3] / 2.0 and absf(r.y - q[2]) < q[4] / 2.0: return true
	return false

## where a plane starts: near the runway's end, or in the air lined up to land
static func start_point(a: Dictionary, in_air: bool, room := 115.0, out := 2600.0) -> Dictionary:
	var back: float = a.len / 2 + out if in_air else a.len / 2 - room
	return {"x": a.x - a.dx * back, "z": a.z - a.dz * back, "hdg": a.hdg}

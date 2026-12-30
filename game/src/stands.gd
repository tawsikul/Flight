extends RefCounted
## Where planes park on the island (stands.js): gates before the terminal, the hangars, the small-plane parking, the cargo stand.

static func isle(i: int) -> Array:
	var L: Array = []
	if i == 0:
		for k in 7: L.append({"al": -30 + k * 110, "nose": 390, "turn": 90, "name": "Gate %d" % (k + 1), "kind": "airliner", "in": true})
		for k in 6: L.append({"al": -1470 + k * 62, "ac": 300, "turn": 270, "name": "Hangar %d" % (k + 1), "kind": "fighter"})
		for k in 6: L.append({"al": -740 + k * 34, "ac": 330, "turn": 270, "name": "Parking %d" % (k + 1), "kind": "prop"})
		L.append({"al": -514, "ac": 296, "turn": 270, "name": "Cargo 1", "kind": "cargo"})
	else:
		for k in 4: L.append({"al": -345 + k * 30, "ac": 64, "turn": 270, "name": "Parking %d" % (k + 1), "kind": "prop"})
	return L

## a free stand that suits this plane: {x, z, hdg, name, in}, or an empty one. free(x, z) says whether nobody stands there
static func pick(a: Dictionary, ai: int, P: Dictionary, free: Callable, luck := -1.0) -> Dictionary:
	if luck < 0: luck = randf()
	var K: String = "fighter" if P.get("mil", false) else ("cargo" if P.get("cargo", false) else P.kind); var L := isle(ai); var half: float = P.length / 2
	if L.is_empty(): return {}
	var S: Array = []
	for i in L.size():
		var q: Dictionary = L[i]; var sc := 0
		if q.kind == K: sc = 5
		elif K == "cargo" and q.kind == "airliner": sc = 2
		elif (K == "airliner" or K == "cargo") and q.kind == "prop": sc = -5
		elif q.kind == "cargo": sc = -9
		S.append([sc, i])
	S.sort_custom(func(x, y): return x[0] > y[0] or (x[0] == y[0] and x[1] < y[1]))
	var top: Array = S.filter(func(q): return q[0] >= S[0][0] - 0.5).slice(0, 12); var n := int(floor(luck * top.size())) % top.size()
	var order: Array = top.slice(n) + top.slice(0, n) + S.filter(func(q): return not top.has(q))
	for e in order:
		var q: Dictionary = L[e[1]]; var al: float = q.al; var ac: float = q.ac if q.has("ac") else q.nose - half - 2
		var x: float = a.x + a.dx * al - a.dz * ac; var z: float = a.z + a.dz * al + a.dx * ac
		if not free.call(x, z): continue
		return {"x": x, "z": z, "hdg": fmod(a.hdg + q.turn, 360.0), "name": q.name, "in": q.get("in", false)}
	return {}

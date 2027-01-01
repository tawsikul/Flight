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
	if a.has("real"): return _pick_real(a, P, K, free, luck)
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

## at a real airport: the stands people have written down, or the ones found beside the taxiways
const FIT := {"cargo": ["cargo|freight|apron|ramp", "\\bga\\b|gate|dock|pier|terminal|general|tie|private|fbo"], "airliner": ["gate|stand|dock|pier|terminal|^[a-z]?\\s?\\d+[a-z]?$", "\\bga\\b|general|cargo|freight|hangar|maint|tie|milit|private|fbo"],
	"prop": ["\\bga\\b|general|tie|ramp|hangar|parking|private|fbo|apron", "gate|dock|pier|terminal|cargo|freight"], "fighter": ["milit|hangar|ramp|apron|cargo|air force|afb", "gate|dock|pier|terminal"]}
static func _pick_real(a: Dictionary, P: Dictionary, K: String, free: Callable, luck: float) -> Dictionary:
	var R: Dictionary = a.real; var L: Array = R.get("stands", [])
	if L.is_empty(): return {}
	var yes := RegEx.create_from_string("(?i)" + FIT[K][0]); var no := RegEx.create_from_string("(?i)" + FIT[K][1]); var S: Array = []
	for i in L.size():
		var q: Dictionary = L[i]; var sc := 0.0
		if yes.search(q.name) != null: sc += 2
		if no.search(q.name) != null: sc -= 2
		if q.real: sc += 1
		if P.span > 30 and q.near < P.span / 2 - 4: sc -= 3
		if K == "airliner" and R.get("term") != null and R.term.gates.any(func(g) -> bool: return is_same(g[1], q)): sc += 4      # right in front of the terminal
		S.append([sc, i])
	S.sort_custom(func(x, y): return x[0] > y[0] or (x[0] == y[0] and x[1] < y[1]))
	var top: Array = S.filter(func(q): return q[0] >= S[0][0] - 0.5).slice(0, 12); var n := int(floor(luck * top.size())) % top.size()
	var order: Array = top.slice(n) + top.slice(0, n) + S.filter(func(q): return not top.has(q)); var named := RegEx.create_from_string("^\\d|^[A-Z]\\d")
	for e in order:
		var q: Dictionary = L[e[1]]; var x: float = R.ox + q.x * R.sc; var z: float = R.oz + q.z * R.sc; var h: float = q.hdg; var inn: bool = q.get("in", false)
		if inn and K != "airliner" and K != "cargo": h = fmod(h + 180, 360.0); inn = false
		if not free.call(x, z): continue
		return {"x": x, "z": z, "hdg": h, "name": ("Stand " + q.name) if named.search(q.name) != null else q.name, "in": inn}
	return {}

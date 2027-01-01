extends Node3D
## Flying over the real Earth (globe.js): puts the island away, brings in the ground and the real airports around you,
## and moves the middle of the flat map along on long flights. Airport list: OurAirports.
## Not here yet: taxiways, aprons, stands and terminals from the map drawing, runway lights, houses, trees and grass.
const Earth = preload("res://src/earth.gd")
const World = preload("res://src/world.gd")
const Rng = preload("res://src/rng.gd")
const Mask = preload("res://src/mask.gd")
const WebMat := preload("res://src/webmat.gd")
const Terminal := preload("res://src/terminal.gd"); const Dhaka := preload("res://src/dhaka.gd")
const Ways = preload("res://src/ways.gd")
const Lamps = preload("res://src/lamps.gd")
const ROUND := 40075016.7
const DEG := PI / 180.0

var m                                  # the game
var E: Earth
var on := false; var here = null; var clock := 0.0; var busy := false; var book = null
var built := {}                        # airport number -> port
var home := {"ports": [], "paved": []}
var asphalt: ShaderMaterial
var paint_font: Font

static func _smooth(a: float, b: float, x: float) -> float:
	var t := clampf((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

func setup(game) -> void:
	m = game; E = Earth.new(); add_child(E); paint_font = load("res://ui/font/barlow-700.woff2")

# ---------------------------------------------------------------- the list of real airports
static var _book = null
static func open_book() -> Dictionary:
	if _book != null: return _book
	var r: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ports.json")); var L: Array = []; var grid := {}; var i := 0
	for p in r.ports:
		var q := {"i": i, "icao": p[0], "iata": p[1], "name": p[2], "city": p[3], "land": r.countries[int(p[4])] if int(p[4]) < r.countries.size() else "", "size": int(p[5]), "lat": float(p[6]), "lon": float(p[7]), "elev": float(p[8]), "rw": p[9], "len": 0.0, "fail": false}
		for w in q.rw: q.len = maxf(q.len, Earth.metres(w[2], w[3], w[4], w[5]))
		var k := floori(q.lat) * 1000 + floori(q.lon)
		if not grid.has(k): grid[k] = []
		grid[k].append(q); q["words"] = _plain(" ".join([q.icao, q.iata, q.name, q.city, q.land])); L.append(q); i += 1
	_book = {"list": L, "grid": grid}; return _book
static func _plain(t: String) -> String:
	var out := ""
	for c in t.to_lower():
		var u := c.unicode_at(0); var base := "aaaaaaeceeeeiiiidnooooo ouuuuyty"
		out += base[u - 0xE0] if (u >= 0xE0 and u <= 0xFF and u != 0xF7) else c
	return out
static func code(c: String):
	for p in open_book().list:
		if p.icao == c or p.iata == c: return p
	return null
static func near(lat: float, lon: float, far: float) -> Array:      # [[metres, airport], ...] nearest first
	var out: Array = []; var n := ceili(far / 111000.0); var mm := mini(180, ceili(far / (111000.0 * maxf(0.05, cos(lat * DEG))))); var grid: Dictionary = open_book().grid
	for j in range(-n, n + 1):
		for i in range(-mm, mm + 1):
			var o := posmod(floori(lon) + i + 180, 360) - 180
			for p in grid.get((floori(lat) + j) * 1000 + o, []):
				var d := Earth.metres(lat, lon, p.lat, p.lon)
				if d < far: out.append([d, p])
	out.sort_custom(func(a, b) -> bool: return a[0] < b[0]); return out
static func find(q: String, most := 30) -> Array:
	var w: Array = Array(_plain(q).split(" ", false)); if w.is_empty(): return []
	var cd := str(w[0]).to_upper() if w.size() == 1 else ""
	var L: Array = open_book().list.filter(func(p) -> bool:
		for x in w:
			if not (p.words as String).contains(x): return false
		return true)
	L.sort_custom(func(a, b) -> bool:
		var ea := 1 if (a.iata == cd or a.icao == cd) else 0; var eb := 1 if (b.iata == cd or b.icao == cd) else 0
		if ea != eb: return ea > eb
		if a.size != b.size: return a.size > b.size
		return a.len > b.len)
	return L.slice(0, most)
static func name_of(p: Dictionary) -> String:
	var rx := RegEx.create_from_string("\\b(International|Intl|Domestic|Regional|Municipal)\\b\\s*"); var t := rx.sub(p.name, "", true); t = RegEx.create_from_string("\\s*(Airport|Airfield|Aerodrome)\\b").sub(t, "").strip_edges()
	return t if t != "" else p.name
static func town(p: Dictionary) -> String:
	var t := RegEx.create_from_string("\\s*\\(.*$").sub(str(p.city), ""); return t if t != "" else name_of(p)

# ---------------------------------------------------------------- stands at a real airport (findStands in stands.js)
static var _stands = null
static func stands_book() -> Dictionary:
	if _stands == null:
		var r = JSON.parse_string(FileAccess.get_file_as_string("res://data/stands.json")); _stands = r if r is Dictionary else {}
	return _stands
## size: 2 big, 1 middle, 0 small. taxi: lines [x,z,x,z..]. rw: runways. houses: outlines. Everything in metres around the airport
static func find_stands(written, size: int, X0: float, Y0: float, k: float, taxi: Array, rw: Array, houses: Array) -> Dictionary:
	var out: Array = []; var web := Ways.Web.new()
	var G := {"away": 125.0, "off": 50.0, "room": 40.0, "gap": 74.0, "w": 64.0, "l": 80.0} if size == 2 else ({"away": 70.0, "off": 42.0, "room": 32.0, "gap": 58.0, "w": 48.0, "l": 62.0} if size == 1 else {"away": 42.0, "off": 24.0, "room": 13.0, "gap": 26.0, "w": 20.0, "l": 24.0})
	for t in taxi: web.line(t)
	web.knit(); var nT := web.P.size()
	var from_rw := func(x: float, z: float) -> float:
		var d := 1e9
		for r in rw:
			var px: float = x - r.x; var pz: float = z - r.z; d = minf(d, Vector2(maxf(0, absf(px * r.dx + pz * r.dz) - r.len / 2), absf(pz * r.dx - px * r.dz)).length())
		return d
	# corners of houses, to keep wings out of walls
	var hg := {}; var HS := 40.0
	for h in houses:
		for i in range(0, h.size(), 2):
			var j: int = (i + 2) % h.size(); var l := Vector2(h[j] - h[i], h[j + 1] - h[i + 1]).length(); var n := maxi(1, ceili(l / 14.0))
			for e in n:
				var x: float = h[i] + (h[j] - h[i]) * e / n; var z: float = h[i + 1] + (h[j + 1] - h[i + 1]) * e / n; var kk := floori(x / HS) * 100003 + floori(z / HS)
				if not hg.has(kk): hg[kk] = PackedFloat32Array()
				var arr: PackedFloat32Array = hg[kk]; arr.append(x); arr.append(z); hg[kk] = arr
	var wall := func(x: float, z: float, r: float) -> float:
		var d := 1e9; var n := ceili(r / HS); var i0 := floori(x / HS); var j0 := floori(z / HS)
		for i in range(i0 - n, i0 + n + 1):
			for j in range(j0 - n, j0 + n + 1):
				var q = hg.get(i * 100003 + j)
				if q != null:
					for c in range(0, q.size(), 2): d = minf(d, Vector2(q[c] - x, q[c + 1] - z).length())
		return d
	# large buildings are most likely the terminal and the hangars
	var big := PackedFloat32Array()
	for h in houses:
		var a := 0.0
		for i in range(0, h.size(), 2): var j: int = (i + 2) % h.size(); a += h[i] * h[j + 1] - h[j] * h[i + 1]
		a = absf(a / 2)
		if a > (3500 if size == 2 else (900 if size > 0 else 300)):
			for i in range(0, h.size(), 2): big.append(h[i]); big.append(h[i + 1]); big.append(minf(1, 0.45 + a / 16000.0))
	var hall := func(x: float, z: float) -> float:
		var v := 0.0
		for i in range(0, big.size(), 3):
			var d := Vector2(big[i] - x, big[i + 1] - z).length()
			if d < 420: v = maxf(v, big[i + 2] * (1 - d / 420))
		return v * 6
	var add := func(x: float, z: float, hdg: float, nm: String, real: bool) -> void:
		for o in out:
			if Vector2(o.x - x, o.z - z).length() < (18.0 if real else G.gap): return
		out.append({"x": x, "z": z, "hdg": fposmod(hdg + 360, 360), "dx": sin(hdg * DEG), "dz": -cos(hdg * DEG), "name": nm, "real": real, "w": G.w, "l": G.l, "near": wall.call(x, z, 90.0), "lead": null, "k": -1, "in": false})
	# the ones people have written down
	if written is String and written != "":
		for q in (written as String).split(";"):
			var f := q.split(",")
			if f.size() < 3: continue
			var x := (Earth.X_(float(f[1])) - X0) * k; var z := (Earth.Y_(float(f[0])) - Y0) * k
			if from_rw.call(x, z) > (75 if size > 0 else 32): add.call(x, z, float(f[2]), f[3] if (f.size() > 3 and f[3] != "") else "Stand", true)
	# none known: beside a taxiway, away from the runway, where nothing is in the way
	for pass_ in 2:
		if not (out.size() < (1 if pass_ == 1 else 4) and nT > 0): break
		if pass_ == 1:
			if size == 0: break
			G.away = 46.0; G.off = 30.0; G.room = 22.0; G.gap = 40.0; G.w = 34.0; G.l = 42.0      # a small apron close to the runway: look again with less room
		var L: Array = []
		for kk in nT:
			var p: Dictionary = web.P[kk]
			if p.e.is_empty() or p.e.size() > 2 or from_rw.call(p.x, p.z) < G.away: continue
			var q: Dictionary = web.P[p.e[0][0]]; var q2: Dictionary = web.P[p.e[1][0]] if p.e.size() > 1 else p; var u := Vector2(q2.x - q.x, q2.z - q.z); u = u / maxf(u.length(), 1e-6)
			if p.e.size() == 1:
				var on_it := false
				for i in nT:
					var t: Dictionary = web.P[i]; var e := Vector2(t.x - p.x, t.z - p.z)
					if e.length() < G.off * 1.6 and e.dot(u) > 6: on_it = true; break
				if not on_it and wall.call(p.x, p.z, G.room) > G.room * 0.8: L.append([1.5 + hall.call(p.x, p.z), p.x, p.z, atan2(u.x, -u.y) / DEG])
				continue
			for s in [-1, 1]:
				var nx: float = -u.y * s; var nz: float = u.x * s; var x: float = p.x + nx * G.off; var z: float = p.z + nz * G.off
				if from_rw.call(x, z) < G.away + G.off * 0.5: continue
				var busy := false
				for i in nT:
					var t: Dictionary = web.P[i]
					if Vector2(t.x - x, t.z - z).length() < G.off * 0.86: busy = true; break
				if busy: continue
				if wall.call(x, z, 130.0) < G.room: continue
				var front: float = wall.call(x + nx * G.l * 0.75, z + nz * G.l * 0.75, 90.0)
				L.append([(0.6 if front < 60 else 0.0) + hall.call(x + nx * G.l * 0.6, z + nz * G.l * 0.6) - from_rw.call(x, z) / 4000.0, x, z, atan2(nx, -nz) / DEG])
		L.sort_custom(func(a, b) -> bool: return a[0] > b[0])
		for q in L:
			if out.size() >= 14: break
			add.call(q[1], q[2], q[3], "Stand %d" % (out.size() + 1), false)
	# no taxiways at all: on the grass beside the runway, facing it
	if out.is_empty():
		var r: Dictionary = rw[0]
		for es in [[-0.36, 1], [-0.36, -1], [0.36, 1]]:
			var e: float = es[0]; var s: float = es[1]; var o: float = r.wid / 2 + G.off + 8; var x: float = r.x + r.dx * r.len * e - r.dz * s * o; var z: float = r.z + r.dz * r.len * e + r.dx * s * o
			if wall.call(x, z, G.room) > G.room * 0.7:
				var before := out.size(); add.call(x, z, atan2(r.dz * s, r.dx * s) / DEG, "Beside the runway", false)
				if out.size() > before: out[out.size() - 1].lead = [x, z, x + r.dz * s * o, z - r.dx * s * o]
	# runways belong to the web too, but rolling along one costs more
	for r in rw: web.line([r.x - r.dx * r.len / 2, r.z - r.dz * r.len / 2, r.x + r.dx * r.len / 2, r.z + r.dz * r.len / 2], 1.8)
	for kk in nT:
		var p: Dictionary = web.P[kk]
		if p.e.size() > 1: continue
		for r in rw:
			var px: float = p.x - r.x; var pz: float = p.z - r.z; var al: float = px * r.dx + pz * r.dz; var ac: float = pz * r.dx - px * r.dz
			if absf(ac) > r.wid / 2 + 45 or absf(al) > r.len / 2 + 40: continue
			var c := clampf(al, -r.len / 2, r.len / 2); var n := web.nearest(r.x + r.dx * c, r.z + r.dz * c, 60.0, func(q) -> bool: return not is_same(q, p) and absf((q.z - r.z) * r.dx - (q.x - r.x) * r.dz) < 1)
			if n >= 0: web.join(kk, n, 1.0)
	# the way in to each stand
	var off_rw := func(q) -> bool: return from_rw.call(q.x, q.z) > 30
	for q in out:
		if q.lead == null:
			var bx: float = q.x - q.dx * G.l * 0.5; var bz: float = q.z - q.dz * G.l * 0.5; var n := web.nearest(bx, bz, 320.0, off_rw); var n2 := web.nearest(q.x, q.z, 60.0, off_rw)
			if n2 >= 0 and Vector2(web.P[n2].x - q.x, web.P[n2].z - q.z).length() < 4:
				q.k = n2; q["in"] = true
				if not web.P[n2].e.is_empty(): var b: Dictionary = web.P[web.P[n2].e[0][0]]; q["in"] = (b.x - q.x) * q.dx + (b.z - q.z) * q.dz < 0
				continue
			if n < 0: q.lead = null; q.k = -1; continue
			var p: Dictionary = web.P[n]; q["in"] = (p.x - q.x) * q.dx + (p.z - q.z) * q.dz < 0; var mm := -0.32 if q["in"] else 0.32; q.lead = [q.x, q.z, q.x + q.dx * G.l * mm, q.z + q.dz * G.l * mm, p.x, p.z]
		else: q["in"] = false
		web.line(q.lead); q.k = web.nearest(q.x, q.z, 6.0)
	web.knit(30.0); return {"stands": out.filter(func(q) -> bool: return q.k >= 0), "web": web}

# ---------------------------------------------------------------- one real airport
static func _high(r: Dictionary, al: float) -> float:
	var v: PackedFloat32Array = r.line; var e := clampf((al / r.len + 0.5) * r.n + 2, 0, v.size() - 1.001); var i := int(e); return v[i] + (v[i + 1] - v[i]) * (e - i)
static func _grid(S: PackedFloat32Array, g: Dictionary, x: float, z: float) -> float:
	var gx := clampf((x - g.x0) / 40.0, 0, g.gw - 1.001); var gz := clampf((z - g.z0) / 40.0, 0, g.gh - 1.001); var i := int(gx); var j := int(gz); var u := gx - i; var v := gz - j; var o: int = j * g.gw + i
	return (S[o] * (1 - u) + S[o + 1] * u) * (1 - v) + (S[o + g.gw] * (1 - u) + S[o + g.gw + 1] * u) * v
static func _blur(S: PackedFloat32Array, gw: int, gh: int, R: int, times: int) -> PackedFloat32Array:
	var a := S.duplicate(); var b := PackedFloat32Array(); b.resize(S.size())
	for t in times:
		for j in gh:
			for i in gw:
				var v := 0.0
				for e in range(-R, R + 1): v += a[j * gw + clampi(i + e, 0, gw - 1)]
				b[j * gw + i] = v / (2 * R + 1)
		for j in gh:
			for i in gw:
				var v := 0.0
				for e in range(-R, R + 1): v += b[clampi(j + e, 0, gh - 1) * gw + i]
				a[j * gw + i] = v / (2 * R + 1)
	return a
## the ground under one airport, levelled. p: the airport's own metres
static func port_shape(port: Dictionary, x: float, z: float, h: float) -> float:
	var g: Dictionary = port.g
	if not (x > g.x0 and x < g.x1 and z > g.z0 and z < g.z1): return h
	var mk := _grid(g.K, g, x, z)
	if mk > 0.002: h += (_grid(g.H, g, x, z) - h) * _smooth(0, 0.8, mk)
	for r in port.rw:
		var px: float = x - r.x; var pz: float = z - r.z; var al: float = px * r.dx + pz * r.dz; var ac: float = absf(pz * r.dx - px * r.dz); var e: float = maxf(0, absf(al) - r.len / 2 - 40)
		if ac < r.wid / 2 + 90 and e < 160:
			var w: float = (1 - _smooth(r.wid / 2 + 14, r.wid / 2 + 90, ac)) * (1 - _smooth(0, 160, e)); h += (_high(r, clampf(al, -r.len / 2 - 60, r.len / 2 + 60)) - h) * w
	var T = port.get("term")
	if T != null and T.has("y"):
		var px: float = x - T.x; var pz: float = z - T.z
		if absf(px) + absf(pz) > (1500.0 if T.has("dac") else 700.0): return h
		var hw: float = T.L / 2; var a := absf(px * T.ux + pz * T.uz); var b: float = -(px * T.nx + pz * T.nz); var out := maxf(maxf(a - hw - 10, -14 - b), maxf(b - T.D - 20, 0))
		if out > 45: return h
		h += (T.y - h) * (1 - _smooth(0, 45, out)); var inn := minf(minf(hw - 1 - a, b - 0.8), T.D - 0.8 - b)
		if inn > 0: h -= 0.45 * minf(1, inn / 1.2)
	return h
static func port_strip(port: Dictionary, x: float, z: float) -> float:
	var d := -99.0
	for r in port.rw:
		if r.soft: continue
		var px: float = x - r.x; var pz: float = z - r.z; d = maxf(d, minf(r.len / 2 - absf(px * r.dx + pz * r.dz), r.wid / 2 - absf(pz * r.dx - px * r.dz)))
	return d
## the numbers painted on a runway end: the list's own, or worked out from the way it points
static func _signs(r: Dictionary) -> Array:
	var out := []
	for e in 2:
		var v := str(r.ids[e]); var rx := RegEx.create_from_string("^\\d")
		if v != "" and rx.search(v) != null: out.append(("0" + v) if RegEx.create_from_string("^\\d(?!\\d)").search(v) != null else v)
		else:
			var n := roundi(fposmod(r.hdg + e * 180, 360) / 10.0); out.append("%02d" % (n if n != 0 else 36))
	return out

func _build(p: Dictionary) -> Variant:
	var X0 := Earth.X_(p.lon); var Y0 := Earth.Y_(p.lat); var k := ROUND * cos(p.lat * DEG); var lx := func(X: float) -> float: return (X - X0) * k
	var lz := func(Y: float) -> float: return (Y - Y0) * k
	var port := {"p": p, "X0": X0, "Y0": Y0, "k": k, "dead": false, "group": Node3D.new(), "ox": 0.0, "oz": 0.0, "sc": 1.0, "rw": []}; var rw: Array = []
	for r in p.rw:
		rw.append({"ids": [str(r[0]), str(r[1])], "a": Vector2(lx.call(Earth.X_(r[3])), lz.call(Earth.Y_(r[2]))), "b": Vector2(lx.call(Earth.X_(r[5])), lz.call(Earth.Y_(r[4]))), "wid": float(r[6]) if float(r[6]) > 0 else (45.0 if p.size > 0 else 23.0), "soft": int(r[7]) == 2, "hard": int(r[7]) == 1, "lit": int(r[8]) != 0 or p.size == 2})
	if rw.is_empty(): return null
	var x0 := 1e9; var x1 := -1e9; var z0 := 1e9; var z1 := -1e9
	for r in rw:
		for e in [r.a, r.b]: x0 = minf(x0, e.x); x1 = maxf(x1, e.x); z0 = minf(z0, e.y); z1 = maxf(z1, e.y)
	x0 -= 900; x1 += 900; z0 -= 900; z1 += 900
	var Z := 16384.0; var ti0 := floori((X0 + x0 / k) * Z); var ti1 := floori((X0 + x1 / k) * Z); var tj0 := floori((Y0 + z0 / k) * Z); var tj1 := floori((Y0 + z1 / k) * Z); var waits: Array = []
	for j in range(floori(tj0 / 4.0), floori(tj1 / 4.0) + 1):
		for i in range(floori(ti0 / 4.0), floori(ti1 / 4.0) + 1):
			var t = E.dem_tile(12, i, j, 300)
			if t != null: waits.append(t)
	var got := 0
	for t in waits:
		if not t.done: await (t.wait as Earth.Job).done
		if not t.bad: got += 1
	if port.dead or (got == 0 and not waits.is_empty()): return null      # no heights at all: the internet is away
	var lines := {"runway": [], "taxiway": []}; var areas: Array = []; var houses: Array = []; var left := [(tj1 - tj0 + 1) * (ti1 - ti0 + 1)]; var all := Earth.Job.new()
	for j in range(tj0, tj1 + 1):
		for i in range(ti0, ti1 + 1): _strips_one(i, j, X0, Y0, k, lines, areas, houses, left, all)
	if not all.fin: await all.done
	if port.dead: return null
	# the map drawing knows better than the list where each runway lies: slide it onto the drawn line
	for r in rw:
		var d0: Vector2 = r.b - r.a; var L0 := maxf(d0.length(), 1.0); var dx: float = d0.x / L0; var dz: float = d0.y / L0; var lo := 1e9; var hi := -1e9; var sx := 0.0; var sy := 0.0; var sxx := 0.0; var sxy := 0.0; var n := 0.0
		for t in lines.runway:
			for i in range(2, t.size(), 2):
				var ex: float = t[i] - t[i - 2]; var ez: float = t[i + 1] - t[i - 1]; var l := Vector2(ex, ez).length()
				if l < 20 or absf(ex * dz - ez * dx) / l > 0.07: continue
				for j in [i - 2, i]:
					var px: float = t[j] - r.a.x; var pz: float = t[j + 1] - r.a.y; var al := px * dx + pz * dz; var ac := pz * dx - px * dz
					if absf(ac) > 90 or al < -700 or al > L0 + 700: continue
					lo = minf(lo, al); hi = maxf(hi, al); sx += al * l; sy += ac * l; sxx += al * al * l; sxy += al * ac * l; n += l
		if n > 0 and hi - lo > L0 * 0.72 and hi - lo < L0 * 1.45:
			var dd := n * sxx - sx * sx; var mm := (n * sxy - sx * sy) / dd if absf(dd) > 1 else 0.0; var c := (sy - mm * sx) / n
			var pt := func(al: float) -> Vector2: return Vector2(r.a.x + dx * al - dz * (mm * al + c), r.a.y + dz * al + dx * (mm * al + c))
			var na: Vector2 = pt.call(lo); var nb: Vector2 = pt.call(hi); r.a = na; r.b = nb
		var d: Vector2 = r.b - r.a; var L := maxf(d.length(), 1.0); r["len"] = L; r["dx"] = d.x / L; r["dz"] = d.y / L; r["x"] = (r.a.x + r.b.x) / 2; r["z"] = (r.a.y + r.b.y) / 2; r["hdg"] = fposmod(atan2(r.dx, -r.dz) / DEG + 360, 360); r["big"] = L > 2000
	rw.sort_custom(func(a, b) -> bool:
		if a.soft != b.soft: return not a.soft
		return a.len * (1.0 if a.wid > 25 else 0.7) > b.len * (1.0 if b.wid > 25 else 0.7))
	var main: Dictionary = rw[0]
	var reach := func(x: float, z: float) -> float:
		var d := 1e9
		for r in rw:
			var px: float = x - r.x; var pz: float = z - r.z; var al: float = absf(px * r.dx + pz * r.dz) - r.len / 2; var ac: float = absf(pz * r.dx - px * r.dz); d = minf(d, Vector2(maxf(0, al), ac).length())
		return d
	var tw := 23.0 if p.size == 2 else (17.0 if p.size == 1 else 10.0)
	var taxi: Array = lines.taxiway.filter(func(t) -> bool: return t.size() >= 4 and reach.call(t[0], t[1]) < 2300 and reach.call(t[t.size() - 2], t[t.size() - 1]) < 2300)
	var own: Dictionary = Dhaka.site(X0, Y0, k) if p.icao == "VGHS" else {}      # Dhaka has its real new terminal
	if not own.is_empty(): taxi.append_array(own.lanes)
	for t in taxi:
		for i in range(0, t.size(), 2): x0 = minf(x0, t[i] - 300); x1 = maxf(x1, t[i] + 300); z0 = minf(z0, t[i + 1] - 300); z1 = maxf(z1, t[i + 1] + 300)
	# ---- where planes park ----
	var written = stands_book().get(p.icao); var fs: Dictionary = await E._work(func() -> Dictionary: return find_stands(written, p.size, X0, Y0, k, taxi, rw, houses))
	if port.dead: return null
	port["stands"] = fs.stands; port["web"] = fs.web; var stands: Array = fs.stands
	# ---- the terminal: the building that looks at the planes ----
	var term: Dictionary = await E._work(func() -> Dictionary:
		if not own.is_empty(): Dhaka.join(own, fs.web, fs.stands); return own
		var t := Terminal.find(houses, fs.stands, taxi, rw, tw, p.size)
		if not t.is_empty() and p.size > 0: Terminal.gates(t, fs.web, fs.stands, p.size)
		return t)
	if port.dead: return null
	port["term"] = null; var box := PackedFloat32Array()
	if not term.is_empty():
		port.term = term
		for e in [[-1, -term.apron], [1, -term.apron], [1, term.D + 20], [-1, term.D + 20]]: var v := Terminal.at(term, e[0] * (term.L / 2 + 16), e[1]); box.append(v.x); box.append(v.y); x0 = minf(x0, v.x - 200); x1 = maxf(x1, v.x + 200); z0 = minf(z0, v.y - 200); z1 = maxf(z1, v.y + 200)
	for q in stands: x0 = minf(x0, q.x - 200); x1 = maxf(x1, q.x + 200); z0 = minf(z0, q.z - 200); z1 = maxf(z1, q.z + 200)
	# ---- level the ground: the free height map has every hangar and tree in it, so smooth it out under the airport ----
	var C := 40.0; var gw := ceili((x1 - x0) / C) + 1; var gh := ceili((z1 - z0) / C) + 1; var raw := PackedFloat32Array(); raw.resize(gw * gh)
	for j in gh:
		for i in gw: raw[j * gw + i] = maxf(0, E.raw_at(X0 + (x0 + i * C) / k, Y0 + (z0 + j * C) / k))
	var lev: Array = await E._work(func() -> Array:
		var H := PackedFloat32Array(); H.resize(gw * gh); var w: Array = []; w.resize(25)
		for j in gh:
			for i in gw:
				var q := 0
				for b in range(-2, 3):
					for a in range(-2, 3): w[q] = raw[clampi(j + b, 0, gh - 1) * gw + clampi(i + a, 0, gw - 1)]; q += 1
				w.sort(); H[j * gw + i] = w[9]
		if not term.is_empty():      # the height map still has the real terminal in it as a hill. Round it take the low ground, not the roofs
			var src := H; H = src.duplicate(); w.resize(81); var R := Vector2(term.L / 2 + 70, term.D + 90).length() + 60
			for j in gh:
				for i in gw:
					var x: float = x0 + i * C - term.x; var z: float = z0 + j * C - term.z
					if x * x + z * z > R * R: continue
					var a: float = absf(x * term.ux + z * term.uz) - term.L / 2; var b: float = -(x * term.nx + z * term.nz); var k2 := 1 - _smooth(40, 110, maxf(maxf(a, b - term.D - 20), maxf(-b - term.apron, 0)))
					if k2 <= 0: continue
					var q := 0
					for n in range(-4, 5):
						for o in range(-4, 5): w[q] = src[clampi(j + n, 0, gh - 1) * gw + clampi(i + o, 0, gw - 1)]; q += 1
					w.sort(); H[j * gw + i] += (minf(src[j * gw + i], w[14] + 0.3) - src[j * gw + i]) * k2
		H = _blur(H, gw, gh, 4, 2); var K := PackedFloat32Array(); K.resize(gw * gh)
		var stamp := func(x: float, z: float, r: float) -> void:
			var ci := (x - x0) / C; var cj := (z - z0) / C; var R := ceili(r / C)
			for j in range(maxi(0, floori(cj) - R), mini(gh - 1, ceili(cj) + R) + 1):
				for i in range(maxi(0, floori(ci) - R), mini(gw - 1, ceili(ci) + R) + 1):
					if Vector2(i - ci, j - cj).length() * C < r: K[j * gw + i] = 1.0
		for r in rw:
			var al: float = -r.len / 2 - 90
			while al <= r.len / 2 + 90: stamp.call(r.x + r.dx * al, r.z + r.dz * al, 190.0); al += 40
		for t in taxi:
			for i in range(2, t.size(), 2):
				var l := Vector2(t[i] - t[i - 2], t[i + 1] - t[i - 1]).length(); var n := maxi(1, ceili(l / 40.0))
				for e in n + 1: stamp.call(t[i - 2] + (t[i] - t[i - 2]) * e / n, t[i - 1] + (t[i + 1] - t[i - 1]) * e / n, 130.0)
		for q in stands:
			stamp.call(q.x, q.z, q.l * 0.5 + 70)
			if q.lead != null:
				var t: Array = q.lead
				for i in range(2, t.size(), 2):
					var l := Vector2(t[i] - t[i - 2], t[i + 1] - t[i - 1]).length(); var n := maxi(1, ceili(l / 40.0))
					for e in n + 1: stamp.call(t[i - 2] + (t[i] - t[i - 2]) * e / n, t[i - 1] + (t[i + 1] - t[i - 1]) * e / n, 110.0)
		if not term.is_empty():
			var a: float = -term.L / 2 - 10
			while a <= term.L / 2 + 10.1:
				var b: float = -term.apron
				while b <= term.D + 20: var v := Terminal.at(term, a, b); stamp.call(v.x, v.y, 100.0); b += 30
				a += 30
		return [H, _blur(K, gw, gh, 1, 2)])
	if port.dead: return null
	var g := {"x0": x0, "z0": z0, "x1": x1, "z1": z1, "gw": gw, "gh": gh, "H": lev[0], "K": lev[1]}; port["g"] = g
	# each runway gets one even line of heights along its middle, and is flat from side to side
	for r in rw:
		var n := maxi(2, ceili(r.len / 60.0)); var v := PackedFloat32Array()
		for i in range(-2, n + 3):
			var al: float = (float(i) / n - 0.5) * r.len; v.append(_grid(g.H, g, r.x + r.dx * al, r.z + r.dz * al))
		for t in 6:
			for i in range(1, v.size() - 1): v[i] = (v[i - 1] + v[i] * 2 + v[i + 1]) / 4
		r["line"] = v; r["n"] = n
	port.rw = rw; port["box"] = [x0, z0, x1, z1]
	if not term.is_empty():      # the ground under it is flat
		var S: Array = []
		for e in [-0.4 * term.L, -0.2 * term.L, 0.0, 0.2 * term.L, 0.4 * term.L, term.well]: var v := Terminal.at(term, e, -5); S.append(port_shape(port, v.x, v.y, maxf(0, E.raw_at(X0 + v.x / k, Y0 + v.y / k))))
		S.sort(); term["y"] = (S[2] + S[3]) / 2
	# the open field: a wide strip beside everything planes roll on, and whatever that closes in. No trees there
	var oR := 170.0 if p.size == 2 else (110.0 if p.size > 0 else 60.0); var oS := 20.0; var oM := oR + 340; var fx := x0 - oM; var fz := z0 - oM; var fw := ceili((x1 - x0 + 2 * oM) / oS); var fh := ceili((z1 - z0 + 2 * oM) / oS)
	var om: Mask = await E._work(func() -> Mask:
		var mk := Mask.new(fw, fh); var a := 1 / oS; var bx := -fx / oS; var bz := -fz / oS
		for t in taxi: mk.stroke(t, (tw + oR * 1.3) / oS, a, a, bx, bz)
		for q in stands:
			if q.lead != null: mk.stroke(q.lead, (tw + oR * 1.3) / oS, a, a, bx, bz)
			else: mk.stroke([q.x, q.z, q.x + 0.01, q.z], 2 * q.l / oS, a, a, bx, bz)
		for t in areas:
			mk.fill([t], a, a, bx, bz); var c: Array = Array(t); c.append(t[0]); c.append(t[1]); mk.stroke(c, oR * 0.6 / oS, a, a, bx, bz)
		if not term.is_empty(): mk.fill([box], a, a, bx, bz)
		for r in rw: var l: float = r.len / 2 + oR * 0.6; mk.stroke([r.x - r.dx * l, r.z - r.dz * l, r.x + r.dx * l, r.z + r.dz * l], (r.wid + oR * 2) / oS, a, a, bx, bz)
		var todo := PackedInt32Array([0]); mk.d[0] = 2      # everything the outside can reach is not the field
		while todo.size() > 0:
			var i := todo[todo.size() - 1]; todo.resize(todo.size() - 1); var x := i % fw
			for j in [(i - 1) if x > 0 else -1, (i + 1) if x < fw - 1 else -1, i - fw, i + fw]:
				if j >= 0 and j < mk.d.size() and mk.d[j] == 0: mk.d[j] = 2; todo.append(j)
		return mk)
	if port.dead: return null
	port["open"] = {"m": om, "fx": fx, "fz": fz, "S": oS}; port["reach"] = oM
	# How rough is it here? A big airport keeps its runways smooth, a small or narrow strip is patched and wavy
	for r in rw:
		var h := 0
		for c in (str(p.icao) if str(p.icao) != "" else str(p.name)) + str(r.ids[0]): h = (h * 31 + c.unicode_at(0)) % 9973
		var age := 0.7 + 0.75 * h / 9973.0; var base := maxf(maxf(0.15 if p.size == 2 else (0.3 if p.size == 1 else 0.7), 0.55 if r.len < 1500 else 0.0), 0.8 if r.wid < 25 else 0.0)
		r["deck"] = {"k": 1.0, "joint": 0.0} if r.soft else {"k": base * age * (1.15 if r.hard else 1.0), "joint": minf(1, 0.25 + base * age) if r.hard else 0.0}
	# ---- a small map of what is paved ----
	var cell := maxf(3.0, maxf((x1 - x0) / 1500.0, (z1 - z0) / 1500.0)); var cw := ceili((x1 - x0) / cell); var ch := ceili((z1 - z0) / cell)
	var pm: Mask = await E._work(func() -> Mask:
		var mk := Mask.new(cw, ch)
		for q in stands:
			var u: float = q.l / 2; var w: float = q.w / 2; var c := PackedFloat32Array()
			for ab in [[u, -w], [u, w], [-u, w], [-u, -w]]: c.append(q.x + q.dx * ab[0] - q.dz * ab[1]); c.append(q.z + q.dz * ab[0] + q.dx * ab[1])
			mk.fill([c], 1 / cell, 1 / cell, -x0 / cell, -z0 / cell)
			if q.lead != null: mk.stroke(q.lead, tw / cell, 1 / cell, 1 / cell, -x0 / cell, -z0 / cell)
		for t in taxi: mk.stroke(t, tw / cell, 1 / cell, 1 / cell, -x0 / cell, -z0 / cell)
		for t in areas: mk.fill([t], 1 / cell, 1 / cell, -x0 / cell, -z0 / cell)
		if not term.is_empty():
			var c := PackedFloat32Array()
			for e in [[-1, -term.apron], [1, -term.apron], [1, 0.0], [-1, 0.0]]: var v := Terminal.at(term, e[0] * (term.L / 2 + 10), e[1]); c.append(v.x); c.append(v.y)
			mk.fill([c], 1 / cell, 1 / cell, -x0 / cell, -z0 / cell)
			for q in term.get("pads", []):
				var c2 := PackedFloat32Array()
				for e in [[q[0], q[2]], [q[1], q[2]], [q[1], q[3]], [q[0], q[3]]]: var v := Terminal.at(term, e[0], e[1]); c2.append(v.x); c2.append(v.y)
				mk.fill([c2], 1 / cell, 1 / cell, -x0 / cell, -z0 / cell)
		return mk)
	if port.dead: return null
	port["pm"] = pm; port["cell"] = cell; port["way"] = {"k": 0.35 if p.size == 2 else (0.5 if p.size > 0 else 0.9), "joint": 0.45}; port["plan"] = {"taxi": taxi, "tw": tw, "houses": houses, "areas": areas}
	# ---- draw it ----
	var pin := PackedFloat32Array(); var ri := 0
	var up := func(x: float, z: float) -> float: return port_shape(port, x, z, maxf(0, E.raw_at(X0 + x / k, Y0 + z / k)))
	var o1 := {"p": PackedVector3Array(), "i": PackedInt32Array()}; var o2 := {"p": PackedVector3Array(), "i": PackedInt32Array()}
	var o0 := {"p": PackedVector3Array(), "i": PackedInt32Array()}
	for q in stands:
		_ribbon(o0, [q.x - q.dx * q.l / 2, q.z - q.dz * q.l / 2, q.x + q.dx * q.l / 2, q.z + q.dz * q.l / 2], q.w, up, 0.03, 12.0, true)
		if q.lead == null: continue
		_ribbon(o0, q.lead, tw, up, 0.03, 15.0)
		if p.size > 0:
			_ribbon(o2, q.lead, 0.3, up, 0.06, 15.0); var f := 0.32 if q["in"] else -0.32; var X: float = q.x + q.dx * q.l * f; var Zz: float = q.z + q.dz * q.l * f
			_ribbon(o2, [q.x, q.z, X, Zz], 0.3, up, 0.06, 15.0); _ribbon(o2, [X + q.dz * 3, Zz - q.dx * 3, X - q.dz * 3, Zz + q.dx * 3], 0.45, up, 0.06, 15.0)
	if not term.is_empty():      # the paving between the terminal and the planes
		var P: Array = houses.duplicate(); var c := PackedFloat32Array()
		for e in [[-1, 0.0], [1, 0.0], [1, term.D], [-1, term.D]]: var v := Terminal.at(term, e[0] * term.L / 2, e[1]); c.append(v.x); c.append(v.y)
		P.append(c); port.plan.houses = P; var op: PackedVector3Array = o0.p; var oi: PackedInt32Array = o0.i
		for q in [[-term.L / 2 - 10, term.L / 2 + 10, -term.apron + 0.4, 0.4]] + term.get("pads", []):
			var na := ceili((q[1] - q[0]) / 15); var nb := ceili((q[3] - q[2]) / 12); var first := op.size()
			for j in nb + 1:
				for i in na + 1: var v := Terminal.at(term, lerpf(q[0], q[1], float(i) / na), lerpf(q[3], q[2], float(j) / nb)); op.append(Vector3(v.x, up.call(v.x, v.y) + 0.022, v.y))
			for j in nb:
				for i in na: var a := first + j * (na + 1) + i; var b := a + 1; var c2 := a + na + 1; oi.append_array(PackedInt32Array([a, b, c2, b, c2 + 1, c2]))
		o0.p = op; o0.i = oi
	for t in own.get("lanes", []): _ribbon(o0, t, tw, up, 0.03, 15.0)
	for v in o0.p: pin.append_array(PackedFloat32Array([v.x, v.z, v.y]))
	if not o0.p.is_empty():
		var sm := _mesh_of(o0); var sl: ShaderMaterial = m.world.tar(Vector3(0.245, 0.24, 0.228) if own.is_empty() else Vector3(0.56, 0.52, 0.445), true, null); sl.set_shader_parameter("curve", Earth.CURVE); sm.material_override = sl; (port.group as Node3D).add_child(sm)
	for t in taxi:
		if own.is_empty() or not own.lanes.has(t): _ribbon(o1, t, tw, up, 0.03, 15.0)
		if p.size > 0: _ribbon(o2, t, 0.32, up, 0.06, 15.0)
	for v in o1.p: pin.append_array(PackedFloat32Array([v.x, v.z, v.y]))
	for q in range(0, o1.i.size(), 3):
		var c3: Vector3 = (o1.p[o1.i[q]] + o1.p[o1.i[q + 1]] + o1.p[o1.i[q + 2]]) / 3.0; pin.append_array(PackedFloat32Array([c3.x, c3.z, c3.y]))
	if not o1.p.is_empty():
		var am := _mesh_of(o1); var ta: ShaderMaterial = m.world.tar(Vector3(0.100, 0.102, 0.106), false, null); ta.set_shader_parameter("curve", Earth.CURVE); am.material_override = ta; (port.group as Node3D).add_child(am)
	if not o2.p.is_empty():
		var ym := _mesh_of(o2); var yl := StandardMaterial3D.new(); yl.albedo_color = Color("c98a08"); yl.roughness = 0.65; ym.material_override = WebMat.of(yl); ym.visibility_range_end = 2500.0; (port.group as Node3D).add_child(ym)
	for r in rw:
		if r.soft: continue
		var n := ceili(r.len / 30.0); var Wd := 4; var pos := PackedVector3Array(); var uv := PackedVector2Array(); var nrm := PackedVector3Array(); var idx := PackedInt32Array()
		for j in n + 1:
			for i in Wd + 1:
				var al: float = (float(j) / n - 0.5) * r.len; var ac: float = (float(i) / Wd - 0.5) * r.wid; var v := Vector3(r.x + r.dx * al - r.dz * ac, _high(r, al) + 0.05, r.z + r.dz * al + r.dx * ac)
				pos.append(v); uv.append(Vector2(float(i) / Wd, 1.0 - float(j) / n)); nrm.append(Vector3.UP); pin.append_array(PackedFloat32Array([v.x, v.z, v.y]))
		for j in n:
			for i in Wd:
				var a := j * (Wd + 1) + i; var b := a + 1; var c := a + Wd + 1; var d := c + 1; idx.append_array(PackedInt32Array([a, c, b, b, c, d]))
				for t in [[a, b, c], [b, d, c]]:
					var q: Vector3 = (pos[t[0]] + pos[t[1]] + pos[t[2]]) / 3.0; pin.append_array(PackedFloat32Array([q.x, q.z, q.y]))
		var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = pos; arr[Mesh.ARRAY_TEX_UV] = uv; arr[Mesh.ARRAY_NORMAL] = nrm; arr[Mesh.ARRAY_INDEX] = idx
		var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); var mi := MeshInstance3D.new(); mi.mesh = am; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		r["sign"] = {"len": r.len, "wid": r.wid, "hdg": r.hdg, "ids": _signs(r)}; var skin: ShaderMaterial = m.world.tar(Vector3(0.088, 0.089, 0.093), false, null); skin.set_shader_parameter("curve", Earth.CURVE); skin.render_priority = ri; r["skin"] = skin; r["fine"] = null
		mi.material_override = skin; mi.sorting_offset = 0.01 * ri; (port.group as Node3D).add_child(mi); ri += 1
	# lights: [place, colour, strength, slope that turns it red (0 = never), shines towards]
	var pts: Array = []; var Wh := Color(1, 0.86, 0.62); var Gn := Color(0.15, 1, 0.35); var Rd := Color(1, 0.08, 0.04); var Bl := Color(0.12, 0.28, 1); var Ap := Color(1, 0.95, 0.85)
	for r in rw:
		if not r.lit or r.soft: continue
		var half: float = r.len / 2
		var L := func(al: float, ac: float, y: float, c: Color, st: float, papi := 0.0, dir := 0.0) -> void:
			var x: float = r.x + r.dx * al - r.dz * ac; var z: float = r.z + r.dz * al + r.dx * ac; pts.append([Vector3(x, (_high(r, al) if absf(al) <= half else up.call(x, z)) + y, z), c, st, papi, dir * r.dx, dir * r.dz])
		var al := -half
		while al <= half:
			for s in [-1, 1]: L.call(al, s * (r.wid / 2 + 1), 0.35, Wh, 1.0)
			al += 60
		for i in range(-8, 9):
			for e in [-1, 1]: L.call(e * half, i * r.wid / 17.0, 0.3, Gn, 1.2, 0.0, e); L.call(e * (half - 1), i * r.wid / 17.0, 0.3, Rd, 1.0, 0.0, -e)
		if p.size == 2 and r.big:
			for e in [-1, 1]:
				for d in range(60, 841, 60):
					for i in range(-2, 3): L.call(e * (half + d), i * 1.2, 0.6, Ap, 1.8, 0.0, e)
				for i in range(-6, 7):
					if absi(i) > 2: L.call(e * (half + 300), i * 2.6, 0.6, Ap, 1.8, 0.0, e)
		if r.len > 900:
			for e in [-1, 1]:
				for i in 4: L.call(e * (half - (330 if r.big else 120)), -e * (r.wid / 2 + 15 + i * 9), 0.8, Color(1, 1, 1), 3.0, (3.5 - i / 3.0) * DEG, e)
	if p.size == 2:
		var n := 0
		for t in taxi:
			for i in range(2, t.size(), 2):
				if n >= 1400: break
				var ex: float = t[i] - t[i - 2]; var ez: float = t[i + 1] - t[i - 1]; var l := Vector2(ex, ez).length()
				if l < 8: continue
				var e := 20.0
				while e < l:
					for s in [-1, 1]:
						var x: float = t[i - 2] + ex * e / l - ez / l * s * (tw / 2 + 1.5); var z: float = t[i - 1] + ez * e / l + ex / l * s * (tw / 2 + 1.5)
						if port_paved(port, x, z) or port_strip(port, x, z) > 0: continue
						pts.append([Vector3(x, up.call(x, z) + 0.35, z), Bl, 0.5, 0.0, 0.0, 0.0]); n += 1
					e += 45
	if not pts.is_empty(): var lm := Lamps.new(); lm.own = pts; (port.group as Node3D).add_child(lm); port["lamps"] = lm
	if not term.is_empty():
		if not own.is_empty():
			var sc: PackedScene = await E._work(func() -> PackedScene: return load("res://port/dhaka_out.scn"))
			if port.dead: return null
			var tg := Dhaka.make(sc); tg.position = Vector3(term.x, term.y + 4.45, term.z); tg.rotation.y = -term.h; (port.group as Node3D).add_child(tg); port["hall"] = tg
	if not term.is_empty() and own.is_empty():
		var cd0: String = p.iata if str(p.iata) != "" else p.icao; var key := cd0 + "/" + name_of(p) + ((" (" + cd0 + ")") if cd0 != "" else ""); var o: Dictionary = await E._work(func() -> Dictionary: return Terminal.plan(term, town(p), cd0, key))
		if port.dead: return null
		var tg := Terminal.make(o, term); tg.position = Vector3(term.x, term.y + 4.45, term.z); tg.rotation.y = -term.h; (port.group as Node3D).add_child(tg); port["hall"] = tg
	port["pins"] = pin; port["main"] = main; port["elev"] = _high(main, 0)
	var cd: String = p.iata if str(p.iata) != "" else p.icao
	port["entry"] = {"real": port, "code": cd, "name": name_of(p) + ((" (" + cd + ")") if cd != "" else ""), "wid": main.wid, "x": 0.0, "z": 0.0, "hdg": main.hdg, "len": main.len, "dx": main.dx, "dz": main.dz, "elev": port.elev, "plain": 0.0}
	return port

func _strips_one(i: int, j: int, X0: float, Y0: float, k: float, lines: Dictionary, areas: Array, houses: Array, left: Array, all: Earth.Job) -> void:
	var o: Dictionary = await E.strips(i, j); var Z := 16384.0
	var loc := func(r) -> PackedFloat32Array:
		var t := PackedFloat32Array(); t.resize(r.size())
		for n in range(0, r.size(), 2): t[n] = ((i + r[n]) / Z - X0) * k; t[n + 1] = ((j + r[n + 1]) / Z - Y0) * k
		return t
	for nm in ["runway", "taxiway"]:
		for r in o[nm]: lines[nm].append(loc.call(r))
	for r in o.area: areas.append(loc.call(r))
	for r in o.house: houses.append(loc.call(r))
	left[0] -= 1
	if left[0] == 0: all.finish()
## a strip laid over the ground: middle line, width, height above the ground
static func _ribbon(out: Dictionary, pts, w: float, up: Callable, high: float, step := 30.0, square := false) -> void:
	var P: Array = []
	for i in range(0, pts.size(), 2):
		var q := Vector2(pts[i], pts[i + 1]); var n := P.size()
		if n > 0 and (P[n - 1] as Vector2).distance_to(q) < 0.4: continue
		if n > 0:
			var a: Vector2 = P[n - 1]; var l := a.distance_to(q); var mm := floori(l / step)
			for kk in range(1, mm + 1):
				if l - kk * step > step * 0.3: P.append(a + (q - a) * kk * step / l)
		P.append(q)
	if P.size() < 2: return
	var p: PackedVector3Array = out.p; var I: PackedInt32Array = out.i
	for kk in P.size():
		var a: Vector2 = P[maxi(0, kk - 1)]; var b: Vector2 = P[mini(P.size() - 1, kk + 1)]; var c: Vector2 = P[kk]; var d := (b - a); var l := maxf(d.length(), 1e-6); d /= l; var f := 1.0
		if kk > 0 and kk < P.size() - 1: var e := c - a; var m2 := maxf(e.length(), 1e-6); f = minf(1.5, 1.0 / maxf(0.4, e.dot(d) / m2))
		var n := p.size()
		for s in [-1, 1]:
			var x: float = c.x - d.y * s * w / 2 * f; var z: float = c.y + d.x * s * w / 2 * f; p.append(Vector3(x, up.call(x, z) + high, z))
		if kk > 0: I.append_array(PackedInt32Array([n - 2, n, n - 1, n - 1, n, n + 1]))
	if w > 5 and not square:
		for c in [P[0], P[P.size() - 1]]:
			var n := p.size(); p.append(Vector3(c.x, up.call(c.x, c.y) + high, c.y))
			for a in 13:
				var x: float = c.x + cos(a / 6.0 * PI) * w / 2; var z: float = c.y + sin(a / 6.0 * PI) * w / 2; p.append(Vector3(x, up.call(x, z) + high, z))
				if a > 0: I.append_array(PackedInt32Array([n, n + a, n + a + 1]))
	out.p = p; out.i = I
static func _mesh_of(o: Dictionary) -> MeshInstance3D:
	var nrm := PackedVector3Array(); nrm.resize(o.p.size()); nrm.fill(Vector3.UP); var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = o.p; arr[Mesh.ARRAY_NORMAL] = nrm; arr[Mesh.ARRAY_INDEX] = o.i
	var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); var mi := MeshInstance3D.new(); mi.mesh = am; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; return mi
static func port_paved(port: Dictionary, x: float, z: float) -> bool:
	var g: Dictionary = port.g
	if not (x > g.x0 and x < g.x1 and z > g.z0 and z < g.z1): return false
	var pm: Mask = port.pm; return pm.at(mini(pm.w - 1, int((x - g.x0) / port.cell)), mini(pm.h - 1, int((z - g.z0) / port.cell))) != 0

## the paint on a runway (runwayPicture in scenery.js): red is paint, green is black tyre marks
class Paint extends Control:
	var a: Dictionary; var light := true; var font: Font; var tw := 256; var th := 4096; var part := 0
	func _draw() -> void:
		var Wd: float = a.wid; var L: float = a.len; var big: bool = L > 2000; var S := Transform2D(0, Vector2(tw / Wd, th / L), 0, Vector2.ZERO); draw_set_transform_matrix(S)
		if part == 0:      # black tyre marks where planes touch down
			var r := Rng.new(3)
			for e in 2:
				for i in (420 if big else 160):
					var t: float = (300 if big else 90) + absf(r.next() + r.next() - 1) * (620 if big else 240) * (1.0 if r.next() < 0.5 else 0.4)
					var s: float = (-1 if r.next() < 0.5 else 1) * (Wd * 0.09 + r.next() * Wd * 0.06) + (r.next() - 0.5) * Wd * 0.08; var l: float = 18 + r.next() * 80
					var col := Color(0, (120 + int(r.next() * 135)) / 255.0, 0, 0.05 + r.next() * 0.16); draw_rect(Rect2(Wd / 2 + s, (L - t - l) if e == 1 else t, 0.35 + r.next() * 0.5, l), col)
			return
		var red := Color(1, 0, 0); var lw := 0.9 if big else 0.45
		draw_rect(Rect2(1.2, 0, lw, L), red); draw_rect(Rect2(Wd - 1.2 - lw, 0, lw, L), red)
		var y := 150.0 if big else 90.0
		while y < L - (150 if big else 90): draw_rect(Rect2(Wd / 2 - lw * 0.5, y, lw, 30), red); y += 50
		for e in 2:
			var Tm := S * (Transform2D(PI, Vector2(Wd, L)) if e == 1 else Transform2D.IDENTITY); draw_set_transform_matrix(Tm); var label: String = a.ids[e]
			var n := 8 if big else 6; var bw := (Wd - 5) / (n * 2 + 1)
			for i in n: draw_rect(Rect2(2.5 + (i + (0.5 if i >= n / 2 else 0.0) + 0.25) * bw * 2, L - (36 if big else 24), bw, 30 if big else 18), red)
			var lt := label.right(1) if label.right(1) in ["L", "R", "C"] else ""; var dg := ""
			for c in label:
				if c >= "0" and c <= "9": dg += c
			var px := 14.0 if big else 8.0; var K := 16.0; var Tt := Tm * Transform2D(0, Vector2(1.0 / K, 1.9 / K), 0, Vector2(Wd / 2, L - (48 if big else 30))); draw_set_transform_matrix(Tt); var fs := int(px * K)
			if lt != "": draw_string(font, Vector2(-font.get_string_size(lt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x / 2, 0), lt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, red)
			draw_string(font, Vector2(-font.get_string_size(dg, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x / 2, ((-12.6 if big else -7.4) * K) if lt != "" else 0.0), dg, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, red)
			draw_set_transform_matrix(Tm)
			if big:
				for s in [-1, 1]:
					draw_rect(Rect2(Wd / 2 + s * 13.5 - 4.5, L - 460, 9, 60), red)
					for q in [[150, 3], [300, 2], [600, 2], [750, 1]]:
						for i in q[1]: draw_rect(Rect2(Wd / 2 + s * (10 + i * 3) - 0.9, L - q[0] - 22.5, 1.8, 22.5), red)
			else:
				for s in [-1, 1]: draw_rect(Rect2(Wd / 2 + s * 5 - 1.5, L - 210, 3, 30), red)
## paints one runway picture off the screen and hands it over as a picture for the graphics chip
func _runway_picture(sign: Dictionary, light: bool) -> Texture2D:
	var big: bool = sign.len > 2000; var tw := 512 if (big and not light) else 256; var th := 8192 if (big and not light) else 4096
	var vp := SubViewport.new(); vp.size = Vector2i(tw, th); vp.render_target_update_mode = SubViewport.UPDATE_ONCE; vp.transparent_bg = false; vp.disable_3d = true
	var bg := ColorRect.new(); bg.color = Color.BLACK; bg.size = Vector2(tw, th); vp.add_child(bg)
	for part in 2:
		var c := Paint.new(); c.a = sign; c.light = light; c.font = paint_font; c.tw = tw; c.th = th; c.part = part; c.size = Vector2(tw, th)
		if part == 0: var cm := CanvasItemMaterial.new(); cm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD; c.material = cm
		vp.add_child(c)
	add_child(vp); await RenderingServer.frame_post_draw; await RenderingServer.frame_post_draw
	var im := vp.get_texture().get_image(); vp.queue_free()
	if im == null or im.is_empty(): return null
	im.convert(Image.FORMAT_RGB8); im.generate_mipmaps(); return ImageTexture.create_from_image(im)
## the sharp paint on a runway takes a lot of memory, so only the two main runways close by get it
func _crisp() -> void:
	if _painting: return
	for b in built.values():
		var d := Vector2(b.ox - m.s.p[0], b.oz - m.s.p[2]).length(); var n := 0
		for r in b.rw:
			if not r.has("skin"): continue
			n += 1
			var want = (true if d < 7000 else (false if d > 14000 else (r.fine == true))) if n <= 2 else false
			if r.fine != null and want == r.fine: continue
			_painting = true; _paint(b, r, want); return
var _painting := false
func _paint(b: Dictionary, r: Dictionary, fine: bool) -> void:
	var t := await _runway_picture(r.sign, not fine); _painting = false
	if b.dead or t == null: r.fine = fine; return
	r.fine = fine; (r.skin as ShaderMaterial).set_shader_parameter("u_map", t); (r.skin as ShaderMaterial).set_shader_parameter("has_map", true)

func _seat(port: Dictionary) -> void:      # put an airport where it belongs on the flat map
	port.ox = E.to_x(port.X0); port.oz = E.to_z(port.Y0); port.sc = E.A.k / port.k; var g: Node3D = port.group; var e: Dictionary = port.entry; g.position = Vector3(port.ox, 0, port.oz); g.scale = Vector3(port.sc, 1, port.sc)
	e.x = port.ox + port.main.x * port.sc; e.z = port.oz + port.main.z * port.sc; e.len = port.main.len * port.sc; e.wid = port.main.wid * port.sc
func _add(port: Dictionary) -> void:
	built[port.p.i] = port; _seat(port); add_child(port.group); var b: Array = port.box
	var er: float = port.reach; m.forest.replant([port.ox + b[0] - er, port.oz + b[1] - er, port.ox + b[2] + er, port.oz + b[3] + er])
	E.reshape(func(n) -> bool:
		var x := E.to_x(n.X); var z := E.to_z(n.Y); var s: float = n.w * E.A.k; return x < port.ox + b[2] and x + s > port.ox + b[0] and z < port.oz + b[3] and z + s > port.oz + b[1])
	if port.get("term") != null:      # houses that stood there already are built again without the ones in the way
		var c := Vector2(port.ox + port.term.x * port.sc, port.oz + port.term.z * port.sc); var w: float = E.A.k / 16384.0
		for t in houses.values():
			var h := Vector2(E.to_x((t.i + 0.5) / 16384.0), E.to_z((t.j + 0.5) / 16384.0))
			if h.distance_to(c) < 700 + w * 0.71: _drop(t)
	_sort()
func _remove(port: Dictionary) -> void:
	port.dead = true; built.erase(port.p.i); (port.group as Node3D).queue_free()
func _sort() -> void:
	var L: Array = []
	for b in built.values(): L.append(b.entry)
	var p := Vector2(m.s.p[0], m.s.p[2]); L.sort_custom(func(a, b) -> bool: return Vector2(a.x, a.z).distance_to(p) < Vector2(b.x, b.z).distance_to(p))
	if here != null and built.has(here.i) and m.s.wheels_down > 0:
		var e: Dictionary = built[here.i].entry; L.erase(e); L.push_front(e)
	if not L.is_empty() and m.s.wheels_down == 0: here = L[0].real.p
	var same := L.size() == World.AIRPORTS.size()
	if same:
		for i in L.size():
			if not is_same(L[i], World.AIRPORTS[i]): same = false
	if not L.is_empty() and not same: World.AIRPORTS.clear(); World.AIRPORTS.append_array(L); m.on_ports()
## these two run beside the game, on a copy of the list of airports
func _shape_for(ports: Array) -> Callable:
	return func(x: float, z: float, h: float) -> float:
		for b in ports: h = port_shape(b, (x - b.ox) / b.sc, (z - b.oz) / b.sc, h)
		return h
func _pins(x0: float, z0: float, x1: float, z1: float, tell: Callable) -> void:
	for b in built.values():
		var q: Array = b.box; var c: float = b.sc; var X: float = b.ox; var Zz: float = b.oz
		if x0 > X + q[2] * c or x1 < X + q[0] * c or z0 > Zz + q[3] * c or z1 < Zz + q[1] * c: continue
		var P: PackedFloat32Array = b.pins; var u0 := (x0 - X) / c; var u1 := (x1 - X) / c; var v0 := (z0 - Zz) / c; var v1 := (z1 - Zz) / c
		for i in range(0, P.size(), 3):
			if P[i] >= u0 and P[i] <= u1 and P[i + 1] >= v0 and P[i + 1] <= v1: tell.call(X + P[i] * c, Zz + P[i + 1] * c, P[i + 2])
func paved(x: float, z: float) -> bool:
	for b in built.values():
		var u: float = (x - b.ox) / b.sc; var v: float = (z - b.oz) / b.sc
		if port_strip(b, u, v) > 0 or port_paved(b, u, v): return true
	return false
func lift(x: float, z: float) -> float:
	for b in built.values():
		var u: float = (x - b.ox) / b.sc; var v: float = (z - b.oz) / b.sc; var d := port_strip(b, u, v)
		if d > -1.4: return 0.05 * clampf(1 + d / 1.4, 0, 1)
		if port_paved(b, u, v): return 0.03
	return 0.0
func deck(x: float, z: float):
	for b in built.values():
		var u: float = (x - b.ox) / b.sc; var v: float = (z - b.oz) / b.sc
		for r in b.rw:
			var px: float = u - r.x; var pz: float = v - r.z
			if absf(px * r.dx + pz * r.dz) < r.len / 2 + 20 and absf(pz * r.dx - px * r.dz) < r.wid / 2 + 3: return r.deck
		if port_paved(b, u, v): return b.way
	return null
func _ground(x: float, z: float) -> float:
	var h := maxf(0.0, E.raw_at(E.m_x(x), E.m_y(z)))
	for b in built.values(): h = port_shape(b, (x - b.ox) / b.sc, (z - b.oz) / b.sc, h)
	return h
func _reshape_all() -> void: E.shape = _shape_for(built.values())

# ---------------------------------------------------------------- going there and coming back
func _away(v: bool) -> void:
	if v and not on:
		home.ports = World.AIRPORTS.duplicate(); home.paved = World.PAVED.duplicate(); m.world.show_island(false); m.forest.ext = self; m.forest.replant(); m.ways.visible = false; World.PAVED.clear()
		World.swap_ground = _ground; World.swap_paved = paved; World.swap_lift = lift; World.swap_water = func(x: float, z: float) -> bool: return not paved(x, z) and E.is_water(x, z)
		E.pins = _pins; _reshape_all(); m.cam.far = 450000.0; on = true; E.turn(true)
	if not v and on:
		on = false; here = null; E.turn(false); m.world.show_island(true); m.forest.ext = null; m.forest.replant(); m.ways.visible = true
		for b in built.values().duplicate(): _remove(b)
		for t in houses.values(): _drop(t)
		World.swap_ground = Callable(); World.swap_paved = Callable(); World.swap_lift = Callable(); World.swap_water = Callable(); m.cam.far = 120000.0
		World.AIRPORTS.clear(); World.AIRPORTS.append_array(home.ports); World.PAVED.clear(); World.PAVED.append_array(home.paved); m.on_ports()
func go_home() -> void: _away(false); E.empty(); plants.clear(); plants_n.clear()
var at: Array:
	get: return [E.A.lat, E.A.lon] if on else [0.0, 0.0]
## where the plane is on the Earth: [lat, lon], or null over the island
func spot():
	return [Earth.lat_of(E.m_y(m.s.p[2])), Earth.lon_of(E.m_x(m.s.p[0]))] if on else null
## fetch everything for one airport and settle there. tell(0..1) reports how far along it is. gives the port, or null
func go(p: Dictionary, tell := Callable()) -> Variant:
	if busy: return null
	busy = true
	if tell.is_valid(): tell.call(0.05)
	for b in built.values().duplicate(): _remove(b)
	for t in houses.values(): _drop(t)
	bare = true; _away(true); here = p; E.leave(); E.anchor(p.lat, p.lon); m.forest.replant(); _reshape_all(); E.prime(0, 0, 13)
	var port = await _build(p)
	if port == null: busy = false; return null
	if tell.is_valid(): tell.call(0.4)
	_add(port); bare = false; _reshape_all(); World.AIRPORTS.clear(); World.AIRPORTS.append(port.entry); m.on_ports(); busy = false; return port
## wait until the ground in view is sharp enough to look at
func settle(tell := Callable(), most := 25000.0) -> void:
	var t0 := Time.get_ticks_msec(); var calm := 0; var top := 1.0
	while Time.get_ticks_msec() - t0 < (most if E.shown > 0 else most * 2.4):
		E.prime(m.s.p[0], m.s.p[2]); E.update(m.cam); var left := float(E.missing + E.fresh.size()); top = maxf(top, left)
		if E.shown > 0 and ((left < 3) if E.best >= 13 else (left == 0 and E.waiting == 0)):
			calm += 1
			if calm > 3: break
		else: calm = 0
		if E.best >= 13 and Time.get_ticks_msec() - t0 > 9000: break      # the close-up ground is painted on the device and may take a little longer: it sharpens while you look
		if tell.is_valid(): tell.call(0.4 + 0.6 * clampf(1 - left / top, 0, 1))
		await get_tree().create_timer(0.05).timeout
## a friend's place on my flat map. at: the middle of their map [lat, lon]; x, z: where they are on it
## where on Earth somebody is: o = the middle of their map, w = where they are on it
static func place_of(o: Array, w: Array) -> Array:
	var k0 := ROUND * cos(o[0] * DEG); var X: float = Earth.X_(o[1]) + w[0] / k0; var Y: float = Earth.Y_(o[0]) + w[1] / k0; return [atan(sinh(PI * (1 - 2 * Y))) / DEG, X * 360 - 180]
func to_here(o: Array, x: float, z: float) -> Vector2:
	var la: float = o[0]; var k0 := ROUND * cos(la * DEG); return Vector2(E.to_x(Earth.X_(o[1]) + x / k0), E.to_z(Earth.Y_(la) + z / k0))
# ---------------------------------------------------------------- trees: where they may stand
var plants := {}; var plants_n: Array = []; var bare := true
func _plant(i: int, j: int) -> Dictionary:
	var k := i * 1000000 + j; var t = plants.get(k)
	if t == null:
		t = {"m": null}; plants[k] = t; plants_n.append(k)
		while plants_n.size() > 60: plants.erase(plants_n.pop_front())
		_plant_load(t, k, i, j)
	return t
func _plant_load(t: Dictionary, k: int, i: int, j: int) -> void:
	var mm: PackedByteArray = await E.cover(i, j, func() -> bool: return plants.get(k) != t)
	t.m = mm if mm.size() == 262144 else PackedByteArray()
	if (t.m as PackedByteArray).is_empty(): var z := PackedByteArray(); z.resize(262144); t.m = z
func open_at(b: Dictionary, x: float, z: float) -> bool:
	var o: Dictionary = b.open; var lx: float = (x - b.ox) / b.sc; var lz: float = (z - b.oz) / b.sc; var a := floori((lx - o.fx) / o.S); var c := floori((lz - o.fz) / o.S); var mk: Mask = o.m
	return a >= 0 and c >= 0 and a < mk.w and c < mk.h and mk.d[c * mk.w + a] != 2
func cover(x: float, z: float, ch: int) -> float:
	if ch == 0:
		for b in built.values():
			if open_at(b, x, z): return 0.0
	var X := E.m_x(x) * 16384.0; var Y := E.m_y(z) * 16384.0; var i := floori(X); var j := floori(Y); var t = plants.get(i * 1000000 + j)
	if t == null or t.m == null: return 1.0 if ch == 2 else 0.0
	return (t.m as PackedByteArray)[(floori((Y - j) * 256) * 256 + floori((X - i) * 256)) * 4 + ch] / 255.0
func cover_ready(x: float, z: float, w: float) -> bool:
	if bare: return false
	var ok := true
	for v in [0.0, w]:
		for u in [0.0, w]:
			if _plant(floori(E.m_x(x + u) * 16384.0), floori(E.m_y(z + v) * 16384.0)).m == null: ok = false
	return ok
func pines(h: float) -> float:
	var l: float = absf(E.A.lat); return clampf((l - 38) / 26, 0, 0.8) + clampf((h - 500 - maxf(0, 40 - l) * 55) / 900, 0, 0.9)

# ---------------------------------------------------------------- houses
var houses := {}                       # square -> {key, i, j, mesh, seen, gone, k}
var wall: ShaderMaterial; var houses_on := true
func _town() -> void:
	var p: Vector3 = m.cam.global_position; var Z := 16384.0; var w: float = E.A.k / Z; var cx := E.m_x(p.x) * Z; var cy := E.m_y(p.z) * Z; var far := 3600.0 if OS.has_feature("mobile") else 4600.0; var most := 2000 if OS.has_feature("mobile") else 2600
	var R := ceili(far / w); var high := p.y - E.ground_at(p.x, p.z) > 3500; var want: Array = []
	if not high and houses_on:
		for j in range(floori(cy) - R, floori(cy) + R + 1):
			for i in range(floori(cx) - R, floori(cx) + R + 1):
				var d := Vector2(maxf(maxf(i - cx, 0), cx - i - 1), maxf(maxf(j - cy, 0), cy - j - 1)).length() * w
				if d < far: want.append([d, i, j])
	want.sort_custom(func(a, b) -> bool: return a[0] < b[0])
	for q in want:
		var key: int = q[1] * 1000000 + q[2]; var t = houses.get(key)
		if t != null: t.seen = clock; continue
		t = {"key": key, "i": q[1], "j": q[2], "mesh": null, "seen": clock, "gone": false, "k": E.A.k}; houses[key] = t; _raise(t, most if q[0] < 2500 else most >> 1)
	for t in houses.values():
		if clock - t.seen > 6: _drop(t)
func _raise(t: Dictionary, most: int) -> void:
	var b = await E.blocks(t.i, t.j, most, _shape_for(built.values()))
	if t.gone or not on: return
	if b == null or b.count == 0 or (b.I as PackedInt32Array).is_empty(): return
	var cutters: Array = []; var w0: float = E.A.k / 16384.0; var X := E.to_x(t.i / 16384.0); var Y := E.to_z(t.j / 16384.0)      # no other house may stand where our terminal and its apron are
	for q in built.values():
		if q.get("term") == null: continue
		var e: Dictionary = q.term; var c := Vector2(q.ox + e.x * q.sc - X, q.oz + e.z * q.sc - Y)
		if c.length() < 3500: cutters.append([c, e])
	if not cutters.is_empty(): b.I = await E._work(func() -> PackedInt32Array: return _spare(b, cutters, w0))
	if t.gone or not on or (b.I as PackedInt32Array).is_empty(): return
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = b.P; arr[Mesh.ARRAY_NORMAL] = b.N; arr[Mesh.ARRAY_COLOR] = b.C; arr[Mesh.ARRAY_TEX_UV] = b.K; arr[Mesh.ARRAY_INDEX] = b.I
	var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); var mi := MeshInstance3D.new(); mi.mesh = am
	if wall == null: wall = ShaderMaterial.new(); wall.shader = load("res://shaders/blocks.gdshader"); wall.set_shader_parameter("u_detail", load("res://tex/detail.webp"))
	mi.material_override = wall; t.k = E.A.k; t.mesh = mi; _place_house(t); add_child(mi)
## the triangles that are left when every house that touches a terminal's ground is taken away
static func _spare(b: Dictionary, cutters: Array, w: float) -> PackedInt32Array:
	var P: PackedVector3Array = b.P; var I: PackedInt32Array = b.I; var G: PackedInt32Array = b.G; var gone := {}
	for q in cutters:
		var c: Vector2 = q[0]; var e: Dictionary = q[1]
		for i in P.size():
			var x := P[i].x * w - c.x; var z := P[i].z * w - c.y
			if absf(x) + absf(z) > 700: continue
			var a: float = x * e.ux + z * e.uz; var d: float = -(x * e.nx + z * e.nz)
			if absf(a) < e.L / 2 + 12 and d > -e.apron and d < e.D + 19: gone[G[i]] = true
	if gone.is_empty(): return I
	var out := PackedInt32Array()
	for i in range(0, I.size(), 3):
		if not gone.has(G[I[i]]): out.append(I[i]); out.append(I[i + 1]); out.append(I[i + 2])
	return out
## is there a terminal's wall here? (its rooms are not built yet, so nobody walks in)
func wall_at(x: float, z: float) -> bool:
	for b in built.values():
		if b.get("term") == null: continue
		var e: Dictionary = b.term; var px: float = (x - b.ox) / b.sc - e.x; var pz: float = (z - b.oz) / b.sc - e.z
		if absf(px * e.ux + pz * e.uz) < e.L / 2 + 0.4 and -(px * e.nx + pz * e.nz) > -0.4 and -(px * e.nx + pz * e.nz) < e.D + 0.4: return true
	return false
func _place_house(t: Dictionary) -> void:
	var w: float = E.A.k / 16384.0; (t.mesh as MeshInstance3D).transform = Transform3D(Basis(Vector3(w, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, w)), Vector3(E.to_x(t.i / 16384.0), 0, E.to_z(t.j / 16384.0)))
func _drop(t: Dictionary) -> void:
	if t.mesh != null: (t.mesh as MeshInstance3D).queue_free(); t.mesh = null
	houses.erase(t.key); t.gone = true

func draw() -> void:
	if on: E.update(m.cam)
func set_dark(k: float) -> void:
	Terminal.set_dark(k)
	if wall != null: wall.set_shader_parameter("night", k); wall.set_shader_parameter("u_snow", E.snow)
	for b in built.values():
		if b.has("lamps") and (b.lamps as Lamps).mat != null: (b.lamps as Lamps).set_dark(k)
func step(dt: float) -> void:
	if not on: return
	var was := clock; clock += dt; var p = m.s.p
	if floori(clock * 2) != floori(was * 2): _town()
	if floori(clock / 2) != floori(was / 2) and not busy:
		# a long way from the middle of the flat map: bring the middle along
		if Vector2(p[0], p[2]).length() > 45000 and m.s.wheels_down == 0:
			var la0 := Earth.lat_of(E.m_y(p[2])); var lo0 := Earth.lon_of(E.m_x(p[0])); var move := E.anchor(la0, lo0)
			for b in built.values(): _seat(b)
			for t in houses.values():
				if t.mesh != null: _place_house(t)
			m.forest.replant(); m.on_move(move)
		var la := Earth.lat_of(E.m_y(p[2])); var lo := Earth.lon_of(E.m_x(p[0])); var nr: Array = near(la, lo, 32000).filter(func(e) -> bool: return e[1].size > 0 or e[0] < 14000).slice(0, 5)
		for b in built.values().duplicate():
			if Earth.metres(la, lo, b.p.lat, b.p.lon) > 60000: _remove(b); _reshape_all()
		_crisp()
		for e in nr:
			if not built.has(e[1].i) and not e[1].fail and built.size() < 7: _more(e[1]); break
		_sort()
func _more(q: Dictionary) -> void:
	busy = true; var b = await _build(q); busy = false
	if b != null and on: _add(b); _reshape_all()
	elif b == null: q.fail = true

extends RefCounted
## Finding the way (nav.js): the two ends of every runway, a route to the one you chose, the two beams of its runway,
## and what the autopilot should do now. The island only: the real Earth is not in this game yet.
const World := preload("res://src/world.gd")
const Phys := preload("res://src/phys.gd")
const SLOPE := 3.0 * PI / 180.0
const GRAV := 9.81; const KT := 1.943844; const FT := 3.28084
var m                                  # the game (main.gd): its plane, its state, its switches
var dest := {}                         # {i: which airport, rw: the runway end you chose or ""}
var route: Array = []; var has_route := false; var leg := {}; var E = null; var seen := -1.0
var hill := {"at": -1.0, "turn": 0.0, "need": 0.0, "shut": false}

static func turn_to(a: float, b: float) -> float: return fposmod(a - b + 540.0, 360.0) - 180.0
static func id_of(e: int, hdg: float, ids = null) -> String:
	if ids != null and e < ids.size():      # the name painted on the real runway, like 14 or 05L
		var v := str(ids[e])
		if v != "" and v[0] >= "0" and v[0] <= "9": return ("0" + v) if (v.length() == 1 or not (v[1] >= "0" and v[1] <= "9")) else v
	var n := roundi(fposmod(hdg + e * 180.0, 360.0) / 10.0)
	return "%02d" % (n if n != 0 else 36)
static func thousands(n: int) -> String:
	var t := str(absi(n)); var out := ""
	while t.length() > 3: out = "," + t.right(3) + out; t = t.left(t.length() - 3)
	return ("-" if n < 0 else "") + t + out

# ---------- runways ----------
## both ends of an airport's runway, each seen the way you land on it: x, z is where the runway begins
static func ends(ax: float, az: float, bx: float, bz: float, more: Dictionary) -> Array:
	var L := Vector2(bx - ax, bz - az).length(); if L == 0: L = 1.0
	var dx := (bx - ax) / L; var dz := (bz - az) / L; var h := fposmod(rad_to_deg(atan2(dx, -dz)) + 360.0, 360.0); var out := []
	for e in 2:
		var k := -1.0 if e == 1 else 1.0; var q := more.duplicate()
		q.merge({"e": e, "name": id_of(e, h, more.get("ids")), "x": bx if e == 1 else ax, "z": bz if e == 1 else az, "dx": dx * k, "dz": dz * k, "hdg": fposmod(h + e * 180.0, 360.0), "len": L}); out.append(q)
	return out
## of an airport that is in the game world now. A real airport gives every runway it has
static func ends_of(a: Dictionary) -> Array:
	if a.get("real") == null: return ends(a.x - a.dx * a.len / 2, a.z - a.dz * a.len / 2, a.x + a.dx * a.len / 2, a.z + a.dz * a.len / 2, {"wid": a.wid, "elev": [a.elev, a.elev], "n": 0, "soft": false})
	var q: Dictionary = a.real; var out := []
	for n in q.rw.size():
		var r: Dictionary = q.rw[n]; var ax: float = q.ox + r.a.x * q.sc; var az: float = q.oz + r.a.y * q.sc; var bx: float = q.ox + r.b.x * q.sc; var bz: float = q.oz + r.b.y * q.sc
		var d := Vector2(bx - ax, bz - az); var l := d.length(); d = d / maxf(l, 1.0); var inn := minf(300.0, l * 0.45)
		out.append_array(ends(ax, az, bx, bz, {"wid": r.wid, "soft": r.soft, "ids": r.ids, "elev": [World.height(ax + d.x * inn, az + d.y * inn), World.height(bx - d.x * inn, bz - d.y * inn)], "n": n}))
	return out
## of an airport that is only a line in the list yet
func ends_far(p: Dictionary) -> Array:
	var e = m.globe.E; var out := []
	for n in p.rw.size():
		var r: Array = p.rw[n]; out.append_array(ends(e.to_x(e.X_(r[3])), e.to_z(e.Y_(r[2])), e.to_x(e.X_(r[5])), e.to_z(e.Y_(r[4])), {"wid": float(r[6]) if float(r[6]) > 0 else 45.0, "soft": int(r[7]) == 2, "ids": [str(r[0]), str(r[1])], "elev": [p.elev, p.elev], "n": n}))
	return out
func built(d: Dictionary):
	if d.has("p"): var b = m.globe.built.get(d.p.i); return b.entry if b != null else null
	return World.AIRPORTS[d.i] if d.get("i", -1) >= 0 and d.i < World.AIRPORTS.size() else null
## the best one: long, hard, into the wind and, when you arrive from far away, not behind your back
## landing: also look at the ground under the way in. (Not in the browser game: there the autopilot can pick the end of Ridge
## whose way in leads through a hill, and flies into it.)
func best(L: Array, x: float, z: float, flying: bool, landing := false):
	var w: Array = m.weather.W.wind; var mean: float = w[0]; var from: float = w[2]; var b = null; var bs := -1e9
	for q in L:
		var v: float = minf(q.len, 3200.0) / 900.0 - (4.0 if q.soft else 0.0) - q.n * 0.05 - q.e * 0.02
		if mean > 1.6: v += mean * cos(deg_to_rad(from - q.hdg)) * 0.55
		if flying:
			var t: float = -((x - q.x) * q.dx + (z - q.z) * q.dz); var D := Vector2(x - q.x, z - q.z).length(); v += clampf(t / maxf(D, 1.0), -1, 1) * 1.1
		if landing:
			for t in range(1000, 8001, 500):
				if World.height(q.x - q.dx * t, q.z - q.dz * t) - q.elev[q.e] > t * tan(SLOPE) - 30: v -= 6.0; break
		if v > bs: bs = v; b = q
	return b
func list(d: Dictionary) -> Array:
	if d.is_empty(): return []
	var a = built(d)
	return ends_of(a) if a != null else (ends_far(d.p) if (d.has("p") and m.globe.on) else [])
## the end you chose, or the best one. Asked for many times a second, so the answer is kept for a moment
func end():
	if dest.is_empty(): return null
	var s = m.s
	if E != null and s.t - seen < 0.2 and s.t >= seen: return E
	var L := list(dest)
	if L.is_empty(): E = null; return null
	var has := false
	for q in L: has = has or q.name == dest.rw
	if dest.rw == "" or not has: dest.rw = best(L, s.p[0], s.p[2], s.wheels_down == 0, true).name
	for q in L:
		if q.name == dest.rw: E = q
	seen = s.t; return E
func names(d: Dictionary) -> Array:
	var out := []
	if d.has("p"):      # the names of the runways of any airport, near or far
		var e = m.globe.E
		for r in d.p.rw:
			var h := fposmod(rad_to_deg(atan2(e.X_(r[5]) - e.X_(r[3]), -(e.Y_(r[4]) - e.Y_(r[2])))) + 360.0, 360.0); out.append(id_of(0, h, [str(r[0]), str(r[1])])); out.append(id_of(1, h, [str(r[0]), str(r[1])]))
		return out
	for q in list(d): out.append(q.name)
	return out
func long_name() -> String:
	if dest.is_empty(): return ""
	if dest.has("p"): return m.Globe.town(dest.p)
	return World.AIRPORTS[dest.i].name if dest.i < World.AIRPORTS.size() else ""
func short_name() -> String:
	if dest.is_empty(): return ""
	if dest.has("p"): return str(dest.p.iata) if str(dest.p.iata) != "" else str(dest.p.icao)
	return World.AIRPORTS[dest.i].name if dest.i < World.AIRPORTS.size() else ""

# ---------- the runway's own map: x = metres still to go before it, y = metres to the right of its line ----------
static func map(q: Dictionary, x: float, z: float) -> Vector2:
	var px: float = x - q.x; var pz: float = z - q.z; return Vector2(-(px * q.dx + pz * q.dz), pz * q.dx - px * q.dz)
func low() -> float:
	var W: Array = m.P.wheels; return -float(W[1].r[1]) if W.size() > 1 else 1.0
func heading() -> float: return Phys.attitude(m.s).x
func track() -> float:
	var s = m.s; var g := Vector2(s.v[0], s.v[2]).length()
	return heading() if g < 15 else fposmod(rad_to_deg(atan2(s.v[0], -s.v[2])) + 360.0, 360.0)
## where you are against the two beams. loc: degrees right of the line, gs: degrees above the glide path, dist: metres to the runway
func dev():
	var q = end(); if q == null: return null
	var s = m.s; var tv := map(q, s.p[0], s.p[2]); var aim := minf(300.0, q.len * 0.14); var far := maxf(60.0, tv.x + aim); var h: float = s.p[1] - low() - q.elev[q.e]
	return {"t": tv.x, "v": tv.y, "h": h, "dist": Vector2(maxf(0.0, tv.x), tv.y).length(), "loc": rad_to_deg(atan2(tv.y, maxf(200.0, tv.x + q.len))), "gs": rad_to_deg(atan2(h, far) - SLOPE), "want": far * tan(SLOPE), "q": q, "facing": turn_to(track(), q.hdg)}

# ---------- speeds ----------
func slowest(f: float) -> float:
	var P: Dictionary = m.P; return sqrt(2 * P.mass * GRAV / (1.225 * P.S * (P.CLmaxClean + f * (P.CLmaxLand - P.CLmaxClean))))
func safe() -> float: return maxf(m.P.vApp, 1.27 * slowest(m.s.flap))
## how fast to go, by how far it still is
func pace(left: float) -> float:
	var P: Dictionary = m.P; var s = m.s; var k: String = P.kind; var V: float = P.vApp
	if k == "prop": return maxf(105 / KT if left > 6000 else 85 / KT, safe())
	var low_down: bool = s.p[1] < 3048; var agl: float = s.p[1] - World.height(s.p[0], s.p[2])
	if k == "airliner" and (hill.shut or (agl < 950 and left > 16000)): return maxf(205 / KT, safe())
	if k == "fighter": return maxf(350 / KT if left > 40000 else (250 / KT if left > 9000 else V * 1.2), safe())
	return maxf(290 / KT if not low_down else (250 / KT if left > 22000 else (210 / KT if left > 7000 else V * 1.13)), safe())

# ---------- the route: straight there, or round by a base leg when you come from the wrong side ----------
func size() -> Vector2:      # x: where final begins, y: the room a turn takes
	var k: String = m.P.kind; return Vector2(4600, 800) if k == "prop" else (Vector2(13000, 2600) if k == "fighter" else Vector2(15000, 2500))
func plan() -> bool:
	var q = end()
	if q == null: route = []; has_route = false; return false
	var s = m.s; var tv := map(q, s.p[0], s.p[2]); var t := tv.x; var v := tv.y; var D := size().x; var R := size().y; var P := []
	if not (t > D + R * 0.6 and absf(v) < (t - D) * 1.7):
		if t > D * 0.6 and t < D * 1.4 and absf(v) > R * 1.6: pass      # already abeam: turn straight in
		else:
			var w := maxf(R * 2.6, minf(absf(v), R * 4)); var sg := signf(v) if v != 0 else 1.0; var mine := Vector2(D + R * 0.4, sg * w); var other := Vector2(mine.x, -mine.y)
			P.append(other if absf(v) < R * 4 and lower(t, v, mine, q) > lower(t, v, other, q) + 120 else mine)
	P.append(Vector2(D, 0)); P.append(Vector2.ZERO); route = P; has_route = true; leg = {"from": Vector2(t, v), "i": 0}; return true
## metres still to fly until final begins
func to_go(t: float, v: float) -> float:
	if not has_route: return maxf(0.0, t - size().x)
	var n := 0.0; var a := Vector2(t, v)
	for i in range(leg.i, route.size() - 1): n += (route[i] as Vector2).distance_to(a); a = route[i]
	return n
## the course that brings you back on a line, softly: far off, a steep cut; close by, almost along it
static func cut(course: float, off: float, look: float, most: float) -> float: return course - clampf(rad_to_deg(atan2(off, look)), -most, most)

# ---------- hills in the way ----------
## when does it hit something on this course? spin: keep turning that way instead
func _hit(c: float, spin: float, is_want: bool, tr: float, V: float, rate: float, air: float, up: float) -> int:
	var s = m.s; var h := tr; var x: float = s.p[0]; var z: float = s.p[2]; const STEP := 4.0; const N := 24
	for i in range(1, N + 1):
		h += spin * rate * STEP if spin != 0 else clampf(turn_to(c, h), -rate * STEP, rate * STEP); x += sin(deg_to_rad(h)) * V * STEP; z -= cos(deg_to_rad(h)) * V * STEP; var top := World.height(x, z)
		if is_want: hill.need = maxf(hill.need, top)
		if top + air * minf(1.0, 0.35 + i / 9.0) > s.p[1] + up * i * STEP:
			if is_want:
				for j in range(i + 1, N + 1): x += sin(deg_to_rad(h)) * V * STEP; z -= cos(deg_to_rad(h)) * V * STEP; hill.need = maxf(hill.need, World.height(x, z))
				return N + 1
			return i
	return 99
## Fly the next minute and a half in thought, turning onto a course: does it stay clear of the ground? If not, take the nearest course that does.
func clear(want: float, tr: float, V: float, lim: float) -> float:
	var s = m.s
	if s.t - hill.at < 0.35 and s.t >= hill.at: return want + hill.turn
	var k: String = m.P.kind; var air := 130.0 if k == "prop" else 220.0; var up: float = (2.6 if k == "prop" else (30.0 if k == "fighter" else 11.0)) if m.sys.ap.vnav else maxf(0.0, minf(s.v[1], 6.0)); var rate := rad_to_deg(GRAV * tan(deg_to_rad(lim * 0.85)) / V)
	hill.need = 0.0; var bst := 0.0; var bt := _hit(want, 0, true, tr, V, rate, air, up); var was: float = hill.turn
	if bt < 99:
		var side := signf(was) if was != 0 else 1.0
		for o in [15, 30, 45, 65, 90, 120, 150, 180]:
			for kk in [side, -side]:
				var t := _hit(want + o * kk, 0, false, tr, V, rate, air, up)
				if t > bt + (2 if (signf(bst) == side and kk != side) else 0): bt = t; bst = o * kk
			if bt == 99: break
		if bt < 99:      # shut in on all sides: climb in a circle until there is a way out
			for kk in [side, -side]:
				var t := _hit(0, kk, false, tr, V, rate, air, up)
				if t > bt: bt = t; bst = turn_to(tr + 100 * kk, want)
	hill.shut = bt < 99; hill.turn = bst; hill.at = s.t; return want + bst
## which side to come round on: the one with lower hills
func lower(t: float, v: float, B: Vector2, q: Dictionary) -> float:
	var at := func(a: float, b: float) -> float: return World.height(q.x - q.dx * a - q.dz * b, q.z - q.dz * a + q.dx * b)
	var one := func(a: Vector2, b: Vector2) -> float:
		var mx := 0.0
		for i in 25: mx = maxf(mx, at.call(a.x + (b.x - a.x) * i / 24.0, a.y + (b.y - a.y) * i / 24.0))
		return mx
	return maxf(one.call(Vector2(t, v), B), one.call(B, Vector2(size().x, 0)))

# ---------- what the autopilot should do now ----------
var bank_max := 25.0      # the bank limit knob
## gives {bank, vs, alt, v} for the hands of the autopilot (main.gd), plus climb, flare, idle when they apply
func steer(a: Vector3) -> Dictionary:
	var P: Dictionary = m.P; var s = m.s; var ap: Dictionary = m.sys.ap; var V := maxf(30.0, Vector2(s.v[0], s.v[2]).length()); var lim := 40.0 if P.kind == "fighter" else 25.0; var tr := track(); var q = end()
	var out := {"bank": 0.0, "vs": null, "alt": ap.tAlt / FT if ap.alt else s.p[1], "v": ap.tSpd / KT if ap.spd else 0.0, "climb": false, "flare": false, "idle": false}
	if not ap.alt and not ap.vs: out.vs = 0.0
	if ap.vs:
		out.vs = ap.tVs / FT / 60.0; var gap: float = ap.tAlt / FT - s.p[1]
		if ap.alt and gap * out.vs > 0 and absf(gap) < absf(s.v[1]) * 7 + 8: ap.vs = false; out.vs = null; m.say("Levelling off at " + thousands(int(ap.tAlt)) + " ft")
	var want = (ap.tHdg + turn_to(tr, a.x)) if ap.hdg else null; var d = dev() if q != null else null
	if d != null:
		# ---- side to side ----
		if ap.nav:
			if not has_route and not plan(): ap.nav = false
			else:
				var i: int = leg.i; var to: Vector2 = route[i]; var fr: Vector2 = leg.from; var ex := to.x - fr.x; var ev := to.y - fr.y; var L := Vector2(ex, ev).length(); if L == 0: L = 1.0
				var ut := ex / L; var uv := ev / L; var left: float = (to.x - d.t) * ut + (to.y - d.v) * uv; var off: float = (d.v - fr.y) * ut - (d.t - fr.x) * uv      # off: how far to the side of this leg
				# compass course of the leg: "t" runs against the runway heading, "v" to its right
				var course: float = q.hdg + rad_to_deg(atan2(uv, -ut)); want = cut(course, -off, maxf(400.0, V * 13), 55)
				if i == route.size() - 1:
					if ap.loc != "on" and d.t < 200: ap.nav = false; ap.hdg = true; ap.tHdg = float(roundi(a.x) % 360); m.say("Past the runway: autopilot holds the heading")
				else:
					var nx: Vector2 = route[i + 1]; var n1 := atan2(nx.y - to.y, -(nx.x - to.x)); var n0 := atan2(uv, -ut); var bend := absf(atan2(sin(n1 - n0), cos(n1 - n0))); var R := V * V / (GRAV * tan(deg_to_rad(lim * 0.86)))
					if left < minf(R * tan(minf(bend, 2.4) / 2) + V * 2.5, 9000.0):
						leg.i += 1; leg.from = to
						if leg.i == route.size() - 1: m.say("Turning to runway " + q.name)
		if ap.nav and want != null: want = clear(want, tr, V, lim)
		var near: bool = d.t > -q.len and d.t < 42000
		if ap.loc == "arm" and near and absf(d.facing) < 100:
			var lead := V * V / (GRAV * tan(deg_to_rad(lim * 0.8))) * (1 - cos(deg_to_rad(minf(90.0, absf(d.facing))))) + V * 2.2
			if absf(d.v) < maxf(lead, 60.0) and absf(d.v) < d.t * 0.35 + 400: ap.loc = "on"; ap.nav = false; m.say("Lined up with runway " + q.name)
		if ap.loc == "on": want = cut(q.hdg, d.v, maxf(260.0, V * 11), 42)
		# ---- up and down ----
		var left2 := to_go(d.t, d.v); var D := size().x
		if ap.vnav and (ap.nav or ap.loc == "on") and ap.gs != "on":
			var line: float = q.elev[q.e] + low() + D * tan(SLOPE) * 0.9 + maxf(0.0, left2 - V * 12) * tan(deg_to_rad(2.9)); var goal := minf(ap.tAlt / FT, line)
			if ap.nav and left2 > 2500: goal = maxf(goal, hill.need + (190.0 if P.kind == "prop" else 320.0))
			if ap.nav and P.kind != "prop" and goal - s.p[1] > 160 and s.p[1] - World.height(s.p[0], s.p[2]) < 1500: out.climb = true
			out.alt = goal; out.vs = 17.0 if out.climb else null; out.v = pace(left2 + (0.0 if ap.loc == "on" else 1.0)); ap.going = roundf(goal * FT / 100.0) * 100
		if ap.app and ap.loc == "on" and ap.gs != "on":
			if d.t > 0 and d.t < 42000 and d.gs > -0.12 and d.gs < 5: ap.gs = "on"; ap.vs = false; m.say("Above the glide path: going down to it" if d.gs > 0.5 else "On the glide path")
		if ap.gs == "on":
			var gone := V * tan(SLOPE); var e: float = d.want - d.h; out.vs = clampf(-gone + clampf(e * 0.16, -gone * 0.8, gone * 1.1), -gone * 2, gone); out.v = maxf(P.vApp * 1.025 + 1.5, safe())
			if d.t > 9000: out.v = maxf(out.v, P.vApp * 1.12)
			_land(out, P)
	lim = minf(lim, bank_max)
	if want != null: out.bank = clampf(turn_to(want, tr) * (1.5 if ap.loc == "on" else 1.35), -lim, lim)
	if ap.gs == "on" and s.p[1] - low() - World.height(s.p[0], s.p[2]) < 60: out.bank = clampf(out.bank, -8, 8)
	return out
## the last metres. Airliners land themselves; small planes and fighters give you the stick
func _land(out: Dictionary, P: Dictionary) -> void:
	var s = m.s; var h: float = s.p[1] - low() - World.height(s.p[0], s.p[2])
	if P.kind != "airliner":
		if h < 50: m.sys.engage(false, s, heading()); m.say("Autopilot off: land it yourself. " + ("Power to idle over the runway, then nose up gently" if P.kind == "prop" else "Hold this nose angle to the ground"))
		return
	var sink := 0.5 + h / 7.0; var gone := Vector2(s.v[0], s.v[2]).length() * tan(SLOPE)
	if h < 45 and sink < gone:
		out.vs = -sink; out.flare = true
		if h < 9: out.idle = true
## rolling out along the middle line. brake: as hard as the rest of the runway asks for
func rollout(a: Vector3):
	var d = dev(); if d == null: return null
	var s = m.s; var V := Vector2(s.v[0], s.v[2]).length()
	return {"yaw": clampf(turn_to(cut(d.q.hdg, d.v, maxf(60.0, V * 4), 20), a.x) * 0.09, -0.6, 0.6), "brake": clampf(V * V / (2 * maxf(60.0, d.q.len + d.t - 220)) / 3.4, 0.32, 1.0), "done": V * KT < 38}

# ---------- the buttons ----------
func _need() -> String:
	if end() != null: return ""
	go({"i": 0}); return "" if end() != null else "Choose where to go first"
func press(k: String) -> String:
	var s = m.s; var ap: Dictionary = m.sys.ap; var sys = m.sys
	if k == "ap": return sys.engage(not ap.on, s, heading())
	if s.wheels_down == 0 and not ap.on and k in ["nav", "loc", "app", "vnav"]: sys.engage(true, s, heading())
	if k == "nav":
		if ap.nav: ap.nav = false; ap.hdg = true; ap.tHdg = float(roundi(heading()) % 360); return "NAV off: holding the heading"
		var no := _need(); if no != "": return no
		route = []; has_route = false
		if not plan(): return "No route"
		ap.nav = true
		if ap.loc == "on": ap.loc = "arm" if ap.app else ""
		ap.gs = ""; return "NAV: flying to " + long_name() + ", runway " + end().name
	if k == "vnav":
		if ap.vnav: ap.vnav = false; ap.tAlt = maxf(500.0, roundf(s.p[1] * FT / 100.0) * 100); ap.tSpd = roundf(s.ias * KT / 5.0) * 5; return "VNAV off"
		var no := _need(); if no != "": return no
		ap.vnav = true; ap.alt = true; ap.spd = true; ap.vs = false
		if not ap.nav and ap.loc != "on":
			route = []; has_route = false
			if plan(): ap.nav = true
		# too low for the trip? Pick a height that suits how far it is
		var km: float = far() / 1000.0; var up := (1500 if km < 25 else (3500 if km < 90 else 6500)) if m.P.kind == "prop" else (3000 if km < 45 else (10000 if km < 130 else (20000 if km < 400 else 33000))); var q = end(); var top := roundf((up + q.elev[q.e] * FT) / 500.0) * 500
		if ap.tAlt < top and ap.loc != "on": ap.tAlt = top; return "VNAV: going to " + thousands(int(top)) + " ft, then down in time to land"
		return "VNAV: it looks after height and speed"
	if k == "loc":
		if ap.loc != "": ap.loc = ""; ap.app = false; ap.gs = ""; return "LOC off"
		var no := _need(); if no != "": return no
		ap.loc = "arm"; return "LOC: waiting for the beam of runway " + end().name
	if k == "app":
		if ap.app:
			ap.app = false; ap.gs = ""
			if ap.loc == "on": ap.loc = ""
			ap.hdg = true; ap.tHdg = float(roundi(heading()) % 360); ap.tAlt = maxf(500.0, roundf(s.p[1] * FT / 100.0) * 100); return "APP off"
		var no := _need(); if no != "": return no
		ap.app = true; ap.gs = ""
		if ap.loc == "": ap.loc = "arm"
		var d = dev()
		if not ap.nav and ap.loc != "on" and (absf(turn_to(_bearing(d), track())) > 70 or d.t < 1500):
			route = []; has_route = false
			if plan(): ap.nav = true
		return "APP: landing on runway " + end().name + (". The plane can land itself" if m.P.kind == "airliner" else "")
	return ""
func _bearing(d: Dictionary) -> float:
	var D := size().x; var t := maxf(0.0, minf(D * 0.7, d.t - 1500)); return fposmod(d.q.hdg + rad_to_deg(atan2(-d.v, d.t - t)) + 360.0, 360.0)
## go somewhere: {i} an airport of the island, {} = nowhere
func go(d: Dictionary, rw := "") -> void:
	var ap: Dictionary = m.sys.ap
	dest = d.duplicate() if not d.is_empty() else {}
	if not dest.is_empty(): dest["rw"] = rw
	E = null; route = []; has_route = false; seen = -1.0
	if ap.nav and (dest.is_empty() or not plan()): ap.nav = false
	if ap.loc == "on": ap.loc = "arm" if ap.app else ""; ap.gs = ""
func runway(name: String) -> void:
	if dest.is_empty(): return
	var ap: Dictionary = m.sys.ap; dest.rw = name; E = null; seen = -1.0
	if ap.nav: plan()
	if ap.loc == "on": ap.loc = "arm" if ap.app else ""; ap.gs = ""
## metres to the runway you are going to, or -1
func far() -> float:
	var q = end(); if q == null: return -1.0
	return Vector2(m.s.p[0] - q.x, m.s.p[2] - q.z).length()
func forget() -> void: E = null; seen = -1.0; hill = {"at": -1.0, "turn": 0.0, "need": 0.0, "shut": false}
## the route drawn on the map screens: points in the world (metres)
func drawn() -> Array:
	var q = end(); if q == null: return []
	var W := func(p: Vector2) -> Vector2: return Vector2(q.x - q.dx * p.x - q.dz * p.y, q.z - q.dz * p.x + q.dx * p.y)
	if m.sys.ap.nav and has_route:
		var out := [Vector2(m.s.p[0], m.s.p[2])]
		for i in range(leg.i, route.size()): out.append(W.call(route[i]))
		return out
	return [W.call(Vector2(size().x, 0)), W.call(Vector2.ZERO)]

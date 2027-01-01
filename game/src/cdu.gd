extends RefCounted
## The flight computer (MCDU / FMC) of the airliners (cdu.js). One set of pages for the screens in the cockpit, the keys beside them, and the big copy you can
## open on the glass. It works on the same route, targets and modes as the autopilot panel, so whatever you change in one place shows in the other.
const Phys := preload("res://src/phys.gd")
const World := preload("res://src/world.gd")
const Globe := preload("res://src/globe.gd")
const Nav := preload("res://src/nav.gd")
const KT := 1.94384; const FT := 3.28084; const COLS := 24
const W := "eef3f6"; const G := "4dff88"; const C := "54d6ff"; const M := "ff72f0"; const A := "ffb63a"
const PAGES := ["MENU", "INIT", "RTE", "DEP", "LEGS", "VNAV", "PROG", "RAD", "ALTN"]
var m; var pg := "RTE"; var sub := 0; var pad := ""; var msg := ""; var msg_t := 0.0; var plan = null; var flight := ""; var del := false; var alt: Array = []; var version := 0

## which key a switch in the cockpit is
static func key_of(label: String) -> String:
	if not label.begins_with("Btn "):      # the 787's two keyboards: A, ~a, Cdu7, ~exec
		var b := label.trim_prefix("~").to_upper()
		if b.length() == 1 and b[0] >= "A" and b[0] <= "Z" and (label.length() == 1 or label[0] == "~"): return b
		if b == "CDU": return "."
		if b == "CDU00": return "/"
		if b.length() == 4 and b.begins_with("CDU"): return b[3]
		return b if b in ["CLR", "DEL", "EXEC"] else ""
	var t := label.substr(4)
	if t.length() == 1 and t[0] >= "A" and t[0] <= "Z": return t
	if t.length() == 4 and t.begins_with("num"): return t[3]
	if t.begins_with("side ") and t.length() == 8: return t[5].to_upper() + t[7]
	return {"zero": "0", "period": ".", "plusminus": "+-", "slash": "/", "sp": " ", "del": "DEL", "clr": "CLR", "exec": "EXEC", "init ref": "INIT", "rte": "RTE", "dep arr": "DEP", "altn": "ALTN", "vnav": "VNAV", "fix": "FIX", "legs": "LEGS", "hold": "HOLD", "fmc comm": "COMM", "prog": "PROG", "menu": "MENU", "nav rad": "RAD", "prev page": "PREV", "next page": "NEXT"}.get(t, "")

static func pad3(v: float) -> String: var n := posmod(roundi(v), 360); return "%03d" % (n if n else 360)
static func cut(t: String, n: int) -> String: return t.to_upper().left(n)
static func clock(t: float) -> String: return "%02d%02d" % [floori(t / 3600), floori(t / 60) % 60] if t > 0 and t < 36e4 else "----"
static func fl(a: float) -> String: return "FL%d" % roundi(a / 100) if a >= 18000 else "%dFT" % roundi(a)
static func st(v) -> Array: return ["ON", G] if (v is bool and v) or (v is String and v == "on") else (["ARM", C] if v is String and v != "" else ["OFF", W])
func note(t: String) -> void: msg = t; msg_t = Time.get_ticks_msec(); version += 1
func go(p: String, n := 0) -> void:
	pg = p; sub = n; version += 1
	if p == "ALTN": alt = _around()
func code(d) -> String: return "" if d == null or d.is_empty() else (str(d.p.icao) if d.has("p") else cut(World.AIRPORTS[d.i].name, 4))
func label(d: Dictionary) -> String: return Globe.town(d.p) if d.has("p") else World.AIRPORTS[d.i].name
func dest() -> Dictionary: return plan.to if plan != null and plan.has("to") else m.nav.dest
func rwy() -> String:
	if plan != null and plan.get("rw", "") != "": return plan.rw
	if plan != null and plan.has("to"): return ""
	var e = m.nav.end(); return e.name if e != null else ""
func names(d: Dictionary) -> Array: return m.nav.names(d) if not d.is_empty() else []
func want(t: Dictionary) -> void:
	if plan == null: plan = {}
	plan.merge(t, true); version += 1
## take what was typed; wrong things go back into the scratchpad with a message
func _take(f: Callable) -> void:
	version += 1
	if del: del = false; pad = ""; f.call(""); return
	if pad == "": return
	var r = f.call(pad)
	if r is bool and not r: note("INVALID ENTRY")
	elif not (r is String and r == "keep"): pad = ""
func _dest(t: String):
	if t == "": want({"to": {}, "rw": ""}); return
	var d = _lookup(t.to_upper().strip_edges())
	if d == null: note("NOT IN DATABASE"); return "keep"
	want({"to": d, "rw": ""})
func _lookup(t: String):
	if not m.globe.on:
		for i in World.AIRPORTS.size(): if World.AIRPORTS[i].name.to_upper().begins_with(t): return {"i": i}
		return null
	var p = Globe.code(t)
	if p == null and t.length() > 3: var L: Array = Globe.find(t, 1); p = (L[0][1] if L[0] is Array else L[0]) if not L.is_empty() else null
	return {"p": p} if p != null else null
func _around() -> Array:
	var s = m.s; var L := []
	if not m.globe.on:
		for i in World.AIRPORTS.size(): L.append({"d": {"i": i}, "m": Vector2(World.AIRPORTS[i].x - s.p[0], World.AIRPORTS[i].z - s.p[2]).length()})
		L.sort_custom(func(a, b) -> bool: return a.m < b.m); return L
	var e = m.globe.spot()
	if e != null: for q in Globe.near(e[0], e[1], 420000.0): if q[1].size > 0 and L.size() < 5: L.append({"d": {"p": q[1]}, "m": q[0]})
	return L
func _alt(t: String):
	var f := t.begins_with("FL"); var n := t.substr(2) if f else t
	if not n.is_valid_int() or n.length() > 5 or n[0] in "+-": return false
	var h := int(n) * (100 if f or n.length() <= 3 else 1)
	if h < 500 or h > m.sys.top_of(m.P): return false
	var ap: Dictionary = m.sys.ap; ap.tAlt = float(h); ap.mine["tAlt"] = true
	if ap.on and not ap.vnav and not ap.alt: ap.alt = true
func _spd(t: String):
	if not t.is_valid_int() or int(t) < 60 or int(t) > 600: return false
	m.sys.ap.tSpd = float(t); m.sys.ap.mine["tSpd"] = true
func _hdg(t: String):
	if not t.is_valid_int() or int(t) < 0 or int(t) > 360: return false
	m.sys.ap.tHdg = float(int(t) % 360); m.sys.ap.mine["tHdg"] = true
func _changed() -> void:
	version += 1; m.hud_t = 0.0
	if m.pit != null: m.pit.agree(m.sys, m.inp)
func exec() -> void:
	if plan == null: return
	var q: Dictionary = plan; plan = null
	if q.has("to"):
		m.nav.go(q.to, q.get("rw", "")); if not q.to.is_empty(): m.say("Route: " + label(q.to) + (", runway " + q.rw if q.get("rw", "") != "" else ""))
	elif q.get("rw", "") != "": m.nav.runway(q.rw)
	_changed()
func _mode(k: String) -> Callable: return func() -> void: var t: String = m.nav.press(k); m.say(t if t != "" else "Nothing to follow yet"); _changed()
func _erase() -> void: plan = null; version += 1
func _to(p: String, n := 0) -> Callable: return func() -> void: go(p, n)

## each page: t the title, n [page, of], rows of [small left, left, colour, small right, right, colour], and what the side keys do
func page() -> Dictionary:
	var s = m.s; var P: Dictionary = m.P; var ap: Dictionary = m.sys.ap; var nav = m.nav; var gs := Vector2(s.v[0], s.v[2]).length(); var hd: float = Phys.attitude(s).x; var d := dest(); var D: Dictionary = nav.dest
	match pg:
		"MENU": return {"t": "MENU", "rows": [["", "<FMC", G, "", "ACT", G], ["", "<PROGRESS", W], ["", "<NAV RADIO", W], ["", "<ALTERNATES", W]], "L1": _to("INIT"), "L2": _to("PROG"), "L3": _to("RAD"), "L4": _to("ALTN")}
		"INIT":
			if posmod(sub, 2) == 1:
				var h := "ISLAND"; var e = m.globe.spot() if m.globe.on else null
				if e != null: h = ("S" if e[0] < 0 else "N") + "%.2f " % absf(e[0]) + ("W" if e[1] < 0 else "E") + "%.2f" % absf(e[1])
				return {"t": "POS REF", "n": [2, 2], "rows": [["POSITION NOW", h, G], ["HEADING", pad3(hd) + "\u00b0", W, "GS", "%dKT" % roundi(gs * KT), W], ["ALTITUDE", "%dFT" % roundi(s.p[1] * FT), W, "MACH", "%.2f" % s.mach, W], [], [], ["", "<PERF INIT", W, "", "ROUTE>", W]], "L6": _to("INIT"), "R6": _to("RTE")}
			var f: Array = P.flaps[clampi(int(P.takeoffFlap), 0, P.flaps.size() - 1)]; var clean := roundi(sqrt(2 * P.mass * 9.81 / (1.225 * P.S * P.CLmaxClean)) * KT * 1.25)
			return {"t": "PERF INIT", "n": [1, 2], "rows": [["AIRCRAFT", cut(P.short, 11), W, "GR WT", "%dT" % roundi(P.mass / 1000), W], ["CRZ ALT", fl(ap.tAlt), G, "CRZ SPD", "%dKT" % roundi(ap.tSpd), G], ["VR", "%dKT" % roundi(P.vRotate * KT), W, "VREF", "%dKT" % roundi(P.vApp * KT), W], ["CLEAN SPD", "%dKT" % clean, W, "FLAPS T/O", cut(str(f[0]), 6), W], [], ["", "<POS REF", W, "", "ROUTE>", W]], "L2": func() -> void: _take(_alt), "R2": func() -> void: _take(_spd), "L6": _to("INIT", 1), "R6": _to("RTE")}
		"RTE":
			var mod := plan != null; var has := not d.is_empty(); var nv := st(ap.nav); var org := "----"; var orw := ""; var home: Dictionary = World.AIRPORTS[clampi(m.home_i, 0, World.AIRPORTS.size() - 1)]
			org = (str(m.globe.here.icao) if m.globe.here != null else "----") if m.globe.on else cut(home.name, 4)
			if s.wheels_down > 0:
				var bd := 5000.0
				for q in Nav.ends_of(home): var l := Vector2(q.x - s.p[0], q.z - s.p[2]).length(); if l < bd: bd = l; orw = q.name
			return {"t": ("MOD " if mod else ("ACT " if not D.is_empty() else "")) + "RTE 1", "n": [1, 1], "rows": [["ORIGIN", org, W, "DEST", code(d) if has else "____", A if mod and plan.has("to") else (M if has else W)], ["RUNWAY", orw if orw != "" else "---", W, "FLT NO", flight if flight != "" else "-----", W], ["", cut(label(d), 14) if has else "TYPE A CODE,", C if has else W, "ARR RWY", rwy() if rwy() != "" else "---", A if mod and plan.get("rw", "") != "" else M], ["", "" if has else "THEN PRESS DEST", W], ["", "<ERASE" if mod else "", A, "", "ARRIVAL>" if has else "", W], ["", "<LEGS", W, "PRESS EXEC" if mod else "NAV " + nv[0], "ACTIVATE>" if mod else (("NAV OFF>" if ap.nav else "NAV ON>") if has else ""), A if mod else nv[1]]],
				"R1": func() -> void:
					if pad != "" or del: _take(_dest)
					else: go("DEP"),
				"R2": func() -> void: _take(func(t: String):
					if t.length() > 8: return false
					flight = t),
				"R3": func() -> void:
					if pad != "": _take(func(t: String):
						var r := t.pad_zeros(2)
						if not names(d).has(r): return false
						want({"rw": r}))
					else: go("DEP"),
				"L5": _erase, "R5": _to("DEP"), "L6": _to("LEGS"), "R6": func() -> void:
					if plan != null: exec()
					elif not m.nav.dest.is_empty(): _mode("nav").call()}
		"DEP":
			var L := names(d); var n := maxi(1, ceili(L.size() / 5.0)); var i := posmod(sub, n); var q := L.slice(i * 5, i * 5 + 5); var R := []; var o := {"t": cut(code(d) if not d.is_empty() else "NO DEST", 6) + " ARRIVALS", "n": [i + 1, n]}
			for k in 5:
				var r: String = q[k] if k < q.size() else ""; var on: bool = r != "" and rwy() == r; R.append(["APPROACHES" if k == 0 else "", "ILS " + r + (" <SEL>" if on else "") if r != "" else "", G if on else W, "RUNWAYS" if k == 0 else "", r, G if on else W])
				if r != "":
					var pick := func() -> void: want({"rw": r})
					o["L%d" % (k + 1)] = pick; o["R%d" % (k + 1)] = pick
			R.append(["", "<ERASE" if plan != null else "", A, "", "ROUTE>", W]); o["rows"] = R; o["L6"] = _erase; o["R6"] = _to("RTE"); return o
		"LEGS":
			var L := []; var q = nav.end() if not D.is_empty() else null
			if q != null:
				var line: Array = nav.drawn(); var a := Vector2(s.p[0], s.p[2]); if line.size() > 2 or ap.nav: line = line.slice(1)
				var n := line.size(); var el: float = World.height(q.x, q.z) * FT
				for i in n:
					var b: Vector2 = line[i]; var v := b - a; var km := v.length() / 1000; var left := Vector2(b.x - q.x, b.y - q.z).length(); var h := el + 50 if i == n - 1 else el + left * tan(0.0524) * FT
					L.append([pad3(rad_to_deg(atan2(v.x, -v.y))) + "\u00b0", "RW" + q.name if i == n - 1 else ("FI" + q.name if i == n - 2 else ["BASE", "TURN", "WPT"][mini(2, n - 3 - i)] + str(n - 2 - i)), ("%.1fNM" if km < 18 else "%.0fNM") % (km / 1.852), fl(minf(maxf(ap.tAlt, h), h))]); a = b
			var n2 := maxi(1, ceili(L.size() / 5.0)); var i2 := posmod(sub, n2); var R := []
			for k in 5:
				var j := i2 * 5 + k
				if j < L.size(): var r: Array = L[j]; R.append([r[0] + "  " + r[2], r[1], W if j else M, "", r[3], C])
				else: R.append([] if k or not L.is_empty() else ["", "NO ROUTE", A])
			R.append(["", "<ROUTE", W, "", "PROGRESS>", W]); return {"t": ("ACT " if not D.is_empty() else "") + "RTE 1 LEGS", "n": [i2 + 1, n2], "rows": R, "L6": _to("RTE"), "R6": _to("PROG")}
		"VNAV":
			var b := st(ap.vnav); var on := st(ap.on); var sp := st(ap.spd)
			return {"t": ("ACT " if ap.vnav else "") + "CRZ", "n": [1, 1], "rows": [["CRZ ALT", fl(ap.tAlt), G, "NOW", "%dFT" % roundi(s.p[1] * FT), W], ["TGT SPD", "%dKT" % roundi(ap.tSpd), G, "NOW", "%dKT" % roundi(s.ias * KT), W], ["HEADING", pad3(ap.tHdg) + "\u00b0", G if ap.hdg and ap.on else W, "MACH", "%.2f" % s.mach, W], ["PATH DOWN", "3.0\u00b0", W, "VERT SPD", str(roundi(s.v[1] * FT * 60 / 50) * 50), W], ["", "<AUTOPILOT " + on[0], on[1], "", "SPD HOLD " + sp[0] + ">", st(ap.spd and ap.on)[1]], ["", "<LEGS", W, "VNAV " + b[0], "VNAV OFF>" if ap.vnav else "VNAV ON>", b[1]]],
				"L1": func() -> void: _take(_alt), "L2": func() -> void: _take(_spd), "L3": func() -> void: _take(_hdg), "L5": func() -> void: m.say(m.sys.engage(not ap.on, m.s, Phys.attitude(m.s).x)); _changed(), "R5": func() -> void: m.say(m.sys.write("apSpd", 1, false, m.s, Phys.attitude(m.s).x, m.P)); _changed(), "L6": _to("LEGS"), "R6": _mode("vnav")}
		"PROG":
			var l: float = nav.far() if not D.is_empty() else -1.0; var t := l / gs if l > 0 and gs > 20 else 0.0; var wd: Array = m.weather.W.wind; var e = nav.end() if not D.is_empty() else null; var ar := "----"
			if t > 0: var q := Time.get_datetime_dict_from_unix_time(int(Time.get_unix_time_from_system() + t + Time.get_time_zone_from_system().bias * 60)); ar = "%02d%02dL" % [q.hour, q.minute]
			return {"t": (cut(flight, 10) + " PROGRESS") if flight != "" else "PROGRESS", "n": [1, 1], "rows": [["TO", code(D) if not D.is_empty() else "----", M, "DIST", "---" if l < 0 else ("%.1fNM" if l < 185000 else "%.0fNM") % (l / 1852), W], ["TIME TO GO", clock(t), G, "ARRIVE", ar, G], ["WIND", pad3(wd[2]) + "\u00b0/%dKT" % roundi(wd[0] * KT), W, "GS", "%dKT" % roundi(gs * KT), W], ["RUNWAY", e.name if e != null else "---", M, "ILS", "ON PATH" if ap.gs == "on" else ("ON LOC" if ap.loc == "on" else ("ARMED" if ap.app or ap.loc != "" else "OFF")), G if ap.loc == "on" else W], [], ["", "<LEGS", W, "", "NAV RADIO>", W]], "L6": _to("LEGS"), "R6": _to("RAD")}
		"RAD":
			var q = nav.end() if not D.is_empty() else null; var f: float = 108.1 + int(q.hdg * 7 + q.len) % 20 * 0.2 if q != null else 0.0; var lo := st(ap.loc); var a = true if ap.gs == "on" else ap.app; var ac := st("arm" if a is bool and a and ap.gs != "on" else a)
			return {"t": "NAV RADIO", "rows": [["ILS", "%.2f/" % f + pad3(q.hdg) + "\u00b0" if q != null else "-----", G, "RUNWAY", q.name if q != null else "---", M], ["", "<LOC " + lo[0], lo[1], "", "APP " + ac[0] + ">", ac[1]], [], [], [], ["", "<PROGRESS", W, "", "ROUTE>", W]], "L2": _mode("loc"), "R2": _mode("app"), "L6": _to("PROG"), "R6": _to("RTE")}
	var o := {"t": "ALTERNATES", "n": [1, 1]}; var R := []
	for k in 5:
		if k < alt.size(): var q: Dictionary = alt[k]; R.append([cut(label(q.d), 14), "<" + code(q.d), W, "DIST" if k == 0 else "", "%.0fNM" % (q.m / 1852), W]); o["L%d" % (k + 1)] = func() -> void: want({"to": q.d, "rw": ""})
		else: R.append([] if k or not alt.is_empty() else ["", "NONE NEARBY", A])
	R.append(["", "<ERASE" if plan != null else "<ROUTE", A if plan != null else W, "", "ACTIVATE>" if plan != null else "", A]); o["rows"] = R; o["R6"] = exec; o["L6"] = func() -> void:
		if plan != null: _erase()
		else: go("RTE")
	return o
func key(k: String) -> void:
	version += 1; if msg != "" and k != "CLR": msg = ""
	if k.length() == 2 and k[0] in "LR" and k[1] in "123456":
		var o := page(); if o.has(k): (o[k] as Callable).call()
		return
	match k:
		"CLR":
			if msg != "": msg = ""
			elif del: del = false
			else: pad = pad.left(-1) if pad.length() > 1 else ""
		"DEL": if pad == "": del = not del
		"EXEC": exec()
		"NEXT": sub += 1
		"PREV": sub -= 1
		"+-": pad = pad.left(-1) + "+" if pad.ends_with("-") else (pad.left(-1) + "-" if pad.ends_with("+") else pad + "-")
		"FIX", "HOLD", "COMM": note("PAGE NOT FITTED")
		_:
			if k in PAGES: go(k)
			elif k.length() == 1: del = false; if pad.length() < 16: pad += k
## the picture, on whatever it gets
func draw(g: Control, S: float, H: float, F: Font) -> void:
	var o := page(); var cw := S * 0.94 / COLS; var x0 := S * 0.03; var rh := H / 14.4; var big := rh * 1.16; var sml := rh * 0.84; g.draw_rect(Rect2(0, 0, S, H), Color("050709"))
	var put := func(t: String, col: float, row: float, c: String, size: float) -> void:
		var f := int(minf(size, cw * 1.62)); t = t.to_upper()
		for i in t.length(): if t[i] != " ": var w := F.get_string_size(t[i], HORIZONTAL_ALIGNMENT_LEFT, -1, f).x; g.draw_string(F, Vector2(x0 + (col + i + 0.5) * cw - w / 2, (row + 0.75) * rh + f * 0.34), t[i], HORIZONTAL_ALIGNMENT_LEFT, -1, f, Color(c))
	var right := func(t: String, row: float, c: String, size: float, end := 24.0) -> void: put.call(t, end - t.length(), row, c, size)
	put.call(o.t, maxf(0, floorf((COLS - o.t.length()) / 2.0)), 0, C, big); if o.has("n") and o.n[1] > 1: right.call("%d/%d" % o.n, 0, W, sml)
	for i in o.rows.size():
		var r: Array = o.rows[i]
		if r.is_empty(): continue
		put.call(r[0], 0.4, 1 + i * 2, "a9bac6", sml); put.call(r[1], 0, 2 + i * 2, r[2], big)
		if r.size() > 3: right.call(r[3], 1 + i * 2, "a9bac6", sml, COLS - 0.4); right.call(r[4], 2 + i * 2, r[5], big)
	g.draw_line(Vector2(x0, 13.02 * rh), Vector2(S - x0, 13.02 * rh), Color(0.63, 0.73, 0.78, 0.35), maxf(1, S / 500))
	if msg != "" and Time.get_ticks_msec() - msg_t > 6000: msg = ""
	put.call(msg if msg != "" else ("DELETE" if del else pad), 0, 13.05, A if msg != "" else W, big); if plan != null: right.call("EXEC", 13.05, G, sml)

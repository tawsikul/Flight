extends RefCounted
const Phys := preload("res://src/phys.gd")
## The engines (systems.js). An engine is no light switch. The starter turns it until it breathes by itself (0.2 of its idle speed),
## then the fuel is lit and it climbs to idle by its own strength. Big planes start one engine after the other. Until an engine is up
## it gives no push and does not listen to the lever. In flight the wind turns it already, so that goes much faster.
const HOW := {"airliner": [5.2, 9.5, 0.30], "fighter": [3.6, 7.5, 0.34], "prop": [1.5, 1.1, 1.3]}
const LIT := 0.2
var E := [{"r": 1.0, "lit": 1, "cold": 0.0, "up": 1.0, "on": 1, "wait": 0}, {"r": 1.0, "lit": 1, "cold": 0.0, "up": 1.0, "on": 1, "wait": 0}]
var mags := 3; var mixture := 1.0; var cutL := 0; var cutR := 0; var run := 1.0; var push := 1.0; var fire := 1.0; var cue := 0; var say = null; var told := ""

static func _smooth(a: float, b: float, x: float) -> float:
	var t := clampf((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
func _two(P: Dictionary) -> int: return 2 if P.get("engines", 1) > 1 else 1
func _wants(P: Dictionary, i: int) -> int:
	if dry: return 0
	if P.kind == "prop": return 1 if mags > 0 and mixture > 0.12 else 0
	return (0 if cutR else 1) if i else (0 if cutL else 1)
func _one(P: Dictionary, i: int) -> String:
	if _two(P) < 2: return "engine"
	return ("right " if i else "left ") + ("engines" if P.get("engines", 1) > 2 else "engine")

func want_run(P: Dictionary) -> float:
	if dry: return 0.0
	if P.kind == "prop": return 1.0 if mags > 0 and mixture > 0.12 else 0.0
	var many: bool = P.get("engines", 1) > 1
	return (0.0 if cutL else 1.0) * (0.5 if many else 1.0) + ((0.0 if cutR else 0.5) if many else 0.0)

func tick(dt: float, P: Dictionary, s, inp: Dictionary) -> void:
	var n := _two(P); var prop: bool = P.kind == "prop"; var h: Array = HOW.get(P.kind, HOW.fighter); var crank: float = h[0]; var climb: float = h[1]; var stop: float = h[2]
	var air: bool = s.wheels_down == 0 and s.ias > 35; var first := 1 if (P.id == "b77w" or P.kind == "fighter") else 0; var r_sum := 0.0; var p_sum := 0.0; var f := 0.0
	for i in n:
		var e: Dictionary = E[i]; var o: Dictionary = E[1 - i]; var w := _wants(P, i)
		if w and not e.on:
			e.wait = 1 if (not air and n > 1 and i != first and _wants(P, 1 - i) and (not E[first].on or E[first].r < 0.92)) else 0
			if not e.wait:
				e.on = 1; e.cold = clampf(1.2 - e.r * 6, 0, 1); cue += 1
				if not air and told != "go%d" % i: say = "Starting the " + _one(P, i); told = "go%d" % i
		if not w and e.on: e.on = 0; e.lit = 0; told = ""
		if e.on and e.r < 1:
			if e.r < LIT: e.r += dt * LIT / (0.8 if air else crank) * ((0.55 + 0.9 * absf(sin(s.t * 13))) if prop else (1.45 - 0.9 * e.r / LIT))
			else:
				e.lit = 1; var x: float = (e.r - LIT) / (1 - LIT); e.r += dt * (1 - LIT) / (minf(climb, 4.2) if air else climb) * (0.42 + 1.25 * sin(PI * minf(0.94, x)))
			if e.r >= 1:
				e.r = 1.0
				if not air and told != "":
					var all: bool = n < 2 or o.r >= 1 or not _wants(P, 1 - i)
					if all:
						say = ("All engines are" if (n > 1 and o.r >= 1) else "The " + _one(P, i) + (" are" if P.get("engines", 1) > 2 else " is")) + " running" + (". Let the parking brake go when you want to roll" if inp.brake else ""); told = ""
		elif not e.on:
			e.r -= dt * (e.r * stop + 0.012)
			if e.r < 0.004: e.r = 0.0
		e.up = _smooth(0.72, 1, e.r); r_sum += e.r / n; p_sum += e.up / n; f = maxf(f, e.up)
	run = 1.0 if r_sum > 0.9995 else r_sum; push = 1.0 if p_sum > 0.9995 else p_sum; fire = 1.0 if f > 0.9995 else f
	s.up = push; s.fire = fire

func still(v: int) -> void:
	for e in E: e.r = float(v); e.lit = v; e.on = v; e.up = float(v); e.cold = 0.0; e.wait = 0
	run = v; push = v; fire = v; say = null; told = ""

## cold: parked with the engines off
func fresh(cold: bool) -> void:
	var c := 1 if cold else 0; mixture = 1.0; mags = 0 if cold else 3; cutL = c; cutR = c; still(1 - c)
	ap.on = false; ap.nav = false; ap.vnav = false; ap.loc = ""; ap.app = false; ap.gs = ""; ap.vs = false; ap.hdg = true; ap.alt = true; ap.spd = true

## all engines at once, for the button outside the cockpit. Gives back what to tell the pilot ("" = nothing)
func engines(v: bool, P: Dictionary) -> String:
	if v: cutL = 0; cutR = 0; mags = 3; mixture = maxf(mixture, 0.9); return ""
	if P.kind == "prop": mags = 0
	else: cutL = 1; cutR = 1
	return "Engine" + ("s" if P.get("engines", 1) > 1 else "") + " off"

func text(P: Dictionary) -> String:
	var w := want_run(P)
	return ("on" if run > 0.97 else "starting %d%%" % roundi(run * 100)) if w > 0.99 else ("one off" if w > 0.3 else ("stopping" if run > 0.05 else "off"))

# ---------------------------------------------------------------- the autopilot's switches (systems.js). Flying to a place, the beams of a
# runway and landing by itself (NAV, VNAV, LOC, APP) belong to nav.js and are not here yet.
const KT := 1.943844; const FT := 3.28084
var ap := {"on": false, "hdg": true, "alt": true, "spd": true, "vs": false, "nav": false, "vnav": false, "loc": "", "app": false, "gs": "", "going": 0.0, "tHdg": 0.0, "tAlt": 3000.0, "tSpd": 200.0, "tVs": 0.0, "mine": {}}
static func top_of(P: Dictionary) -> float: return {"sr71": 90000.0, "conc": 60000.0, "f22": 65000.0, "mig29": 60000.0, "su35": 60000.0, "f16": 55000.0, "b2": 50000.0, "f35": 50000.0}.get(P.id, 45000.0)
static func _on(v: bool) -> String: return "on" if v else "off"
static func thousands(n: int) -> String:
	var t := str(absi(n)); var out := ""
	while t.length() > 3: out = "," + t.right(3) + out; t = t.left(t.length() - 3)
	return ("-" if n < 0 else "") + t + out

func _grab(s, heading: float) -> void:
	var m: Dictionary = ap.mine
	if not m.get("tHdg", false): ap.tHdg = float(roundi(heading) % 360)
	if not m.get("tAlt", false): ap.tAlt = maxf(500.0, roundf(s.p[1] * FT / 100.0) * 100)
	if not m.get("tSpd", false): ap.tSpd = roundf(s.ias * KT / 5.0) * 5
	ap.mine = {}

func engage(v: bool, s, heading: float) -> String:
	if v and s.wheels_down > 0: return "Autopilot works once you are flying"
	ap.on = v
	if v:
		_grab(s, heading)
		if not ap.hdg and not ap.nav and ap.loc == "": ap.hdg = true
		if not ap.vs: ap.alt = true
		ap.spd = true
	else: ap.nav = false; ap.vnav = false; ap.loc = ""; ap.app = false; ap.gs = ""; ap.vs = false
	return "Autopilot " + _on(v)

## a switch of the autopilot was moved. dir: which way a number was turned. keep: hold the target that is set already, not what the
## plane is doing now. Gives back what to tell the pilot
func write(k: String, dir: float, keep: bool, s, heading: float, P: Dictionary) -> String:
	var T4 = {"apHdg": ["tHdg", "Heading hold on"], "apAlt": ["tAlt", "Altitude hold on"], "apSpd": ["tSpd", "Speed hold on"], "apVs": ["tVs", "Climb rate hold on"]}.get(k)
	if T4 != null and not ap.on:
		if keep: ap.mine[T4[0]] = true
		else: ap.mine.erase(T4[0])
		var r := engage(true, s, heading)
		if not ap.on: return r
		if k == "apVs":
			ap.vs = true
			if not keep: ap.tVs = roundf(s.v[1] * FT * 60 / 100.0) * 100
		return T4[1]
	match k:
		"ap": return engage(not ap.on, s, heading)
		"apOff": return engage(false, s, heading)
		"apHdg":
			ap.hdg = keep or not ap.hdg or not ap.on or ap.nav or ap.loc == "on"; ap.nav = false
			if not keep: ap.tHdg = float(roundi(heading) % 360)
			return "Heading hold " + _on(ap.hdg)
		"apAlt":
			ap.alt = keep or not ap.alt or not ap.on or ap.vs or ap.vnav; ap.vs = false; ap.vnav = false
			if not keep: ap.tAlt = maxf(500.0, roundf(s.p[1] * FT / 100.0) * 100)
			return "Altitude hold " + _on(ap.alt)
		"apSpd":
			ap.spd = not ap.spd or keep; ap.vnav = false
			if not keep: ap.tSpd = roundf(s.ias * KT / 5.0) * 5
			return "Speed hold " + _on(ap.spd)
		"apVs":
			ap.vs = not ap.vs or keep; ap.vnav = false
			if not keep: ap.tVs = roundf(s.v[1] * FT * 60 / 100.0) * 100
			return "Climb rate hold " + _on(ap.vs)
		"tHdg": ap.tHdg = fposmod(ap.tHdg + dir, 360.0); return "Heading %03d\u00b0" % roundi(ap.tHdg)
		"tAlt": ap.tAlt = clampf(ap.tAlt + dir * (500.0 if ap.tAlt + dir > 40000 else 100.0), 0, top_of(P)); return "Altitude " + thousands(int(ap.tAlt)) + " ft"
		"tSpd": ap.tSpd = clampf(ap.tSpd + dir * 2, 60, 900); return "Speed %d kt" % roundi(ap.tSpd)
		"tVs": ap.tVs = clampf(ap.tVs + dir * 100, -6000, 6000); ap.vs = true; ap.vnav = false; return "Climb rate %d ft/min" % int(ap.tVs)
	return ""

func ap_text() -> String: return ("landing" if ap.gs == "on" else ("LOC" if ap.loc == "on" else ("NAV" if ap.nav else "on"))) if ap.on else "off"

# ---------------------------------------------------------------- fuel (burn in wing.js, the tank in flock.js)
const FUEL := {"c172": {"full": 144.0}, "b77w": {"full": 145500.0, "dry": 0.033}, "a388": {"full": 254000.0, "dry": 0.034}, "a359": {"full": 111000.0, "dry": 0.029}, "f16": {"full": 3200.0, "dry": 0.075, "wet": 0.21}, "f22": {"full": 8200.0, "dry": 0.072, "wet": 0.2}, "f35": {"full": 8390.0, "dry": 0.082, "wet": 0.21}, "mig29": {"full": 3500.0, "dry": 0.077, "wet": 0.21}, "su35": {"full": 9400.0, "dry": 0.079, "wet": 0.196}, "b2": {"full": 75750.0, "dry": 0.038}, "b789": {"full": 101000.0, "dry": 0.029}, "a225": {"full": 300000.0, "dry": 0.035}, "conc": {"full": 95680.0, "dry": 0.071, "wet": 0.121}, "sr71": {"full": 36700.0, "dry": 0.082, "wet": 0.194}}
var dry := 0; var tank := {"kg": 100.0, "real": true, "said": 0}
static func full(P: Dictionary) -> float: return FUEL[P.id].full
## kilograms a second right now
func burn(P: Dictionary, s) -> float:
	var F: Dictionary = FUEL[P.id]
	if run < 0.05: return 0.0
	if P.kind == "prop": return (4 + 26 * s.thr) / 3600.0 * run
	var sg: float = Phys.air(s.p[1])[1]; var t: float = s.thr; var idle: float = P.get("idle", 0.06); if idle == 0: idle = 0.06
	var rh: float = P.get("reheat", 0.0); var at := rh if rh > 0 else 0.85; var hot: bool = P.kind == "fighter" or rh > 0; var d := minf(t / at, 1.0) if hot else t; var ab := clampf((t - at) / (1 - at), 0, 1) if hot else 0.0
	return ((idle + (1 - idle) * d) * P.thrust * F.dry * (1 + 0.5 * s.mach) + ab * (float(P.get("thrustAB", 0.0)) * float(F.get("wet", 0.0)) - P.thrust * F.dry)) * pow(sg, 0.75) / 3600.0 * run
func fuel_fresh(P: Dictionary) -> void:
	var l: float = P.get("light", 1.0); tank.kg = full(P) * (l if l > 0 else 1.0); tank.said = 0; dry = 0
func low(P: Dictionary) -> float: return tank.kg / full(P) if (tank.real and P.has("id")) else 1.0
## burns the fuel; gives back what to tell the pilot ([text, seconds]) or null
func fuel_step(dt: float, P: Dictionary, s):
	if not tank.real: dry = 1 if starve else 0; return null
	var F := full(P); tank.kg = maxf(0.0, tank.kg - burn(P, s) * dt); var k: float = tank.kg / F; var d := 1 if (tank.kg <= 0 or starve) else 0; var out = null
	if d and not dry and starve: out = ["No fuel pump runs: the engines stop. Switch the pumps on and come lower", 6.0]
	elif d and not dry: out = ["The tanks are empty: the engines stop. Glide to a runway", 6.0]
	dry = d; var lw := 2 if k < 0.08 else (1 if k < 0.2 else 0)
	if lw > tank.said:
		tank.said = lw
		if s.wheels_down == 0 and out == null: out = [("Only " if lw > 1 else "Fuel low: ") + str(roundi(k * 100)) + "% left. Land soon", 5.0]
	if k > 0.3: tank.said = 0
	return out

# ---------------------------------------------------------------- the switches in the cockpit (systems.js): what each one is, by its own name; the first match wins
const WHAT := [
	["breaker", "circuit-breakers|xfr|jettison|oxy|hydraul|bleed|contact/engine|cdu/display|_Cover|obogs"],
	["winL", "Open/Close Left Window"],
	["winR", "Open/Close Right Window"],
	["doorL", "(Open|Close|Open/Close) Left Door"],
	["doorR", "(Open|Close|Open/Close) Right Door"],
	["land", "landing-?light|lighting/ldg"],
	["taxi", "taxi-?light|RwayLight|lighting/taxi"],
	["strobe", "strobe"],
	["beacon", "beacon|anti-collision"],
	["logo", "logo"],
	["nav", "nav-lights|lighting/nav$|wing-tail|extknob"],
	["dome", "dome-white-norm|dome-?intenc|flood-norm|flood-inst|console-flood|dome-white$"],
	["panel", "instruments-norm|instpnl|pri-inst-pnl|panel-flood|master-bright|console-primary|consoleknob|overhead-intenc|integ"],
	["avionics", "master-avionics|power-ufc|power-mmc"],
	["battery", "master-bat|battery-switch|battswitch|ess_bat|elec.*main-pwr"],
	["gen", "master-alt|gen-switch|/gen1|/gen2"],
	["cutL", "engine(\\[0\\])?/cutoff|cutoff-release"],
	["cutR", "engine\\[[123]\\]/cutoff"],
	["mixture", "engine/mixture"],
	["mags", "magnetos"],
	["start", "ign-start|autostart|StartIgnition|jfs-start|apustart"],
	["apNav", "^LNAV Switch"],
	["apVnav", "^VNAV Switch"],
	["apLoc", "^(LOC Switch|Loc$)"],
	["apApp", "^APP Switch"],
	["ap", "ap[12]-master|autoflight/input/ap|\\bAP btn|afds/inputs/AP$|Autopilot Arm|ap-engage|autopilot/.*engage"],
	["apOff", "AP-disengage|trim-ap-disc"],
	["apHdg", "lat-ctrl|HDG (sel|Switch|Mode)|HDGHOLD|hdg-trk"],
	["apHdgOff", "HDGCANCLE"],
	["apAlt", "ALT (Switch|knob)|\\|Alt sel|^Alt$|alt-sel-mode|ALTHOLD|ALT Mode"],
	["apAltOff", "ALTCANCLE"],
	["apSpd", "input/athr|a-thrust|spd-ctrl|SPD Switch|A/T|autothrottle"],
	["apVs", "ver-sub|VS Switch|Vs sel"],
	["tHdg", "heading-bug-deg|autoflight/input/hdg"],
	["tAlt", "autoflight/input/alt|target-altitude|alt-knob"],
	["tSpd", "target-speed-kt|input/kts$"],
	["tVs", "autoflight/input/vs|vertical-speed-fpm|vertical-speed-select"],
	["range", "range-nm|efis.*range"],
	["park", "brake-parking|parking"]]
static var _what: Array = []
var L := {"nav": 1, "beacon": 1, "strobe": 1, "land": 0, "taxi": 0, "logo": 1}; var battery := 1; var gen := 1; var avionics := 1; var dome := 0.0; var flood := 0.35; var panel := 0.6; var open := {"winL": 0, "winR": 0, "doorL": 0, "doorR": 0}; var reach := 0
static func role(w: Dictionary, four: bool) -> String:
	if _what.is_empty():
		for q in WHAT: _what.append([q[0], RegEx.create_from_string("(?i)" + q[1]), str(q[1]).begins_with("^")])
	var label := str(w.label); var prop := str(w.get("prop", "")); var t := prop + "|" + label
	if four and t.to_lower().contains("engine[1]/cutoff"): return "cutL"
	for q in _what:
		if (q[2] and (q[1] as RegEx).search(label) != null) or (not q[2] and ((q[1] as RegEx).search(t) != null or (q[1] as RegEx).search(prop) != null)): return "" if q[0] == "breaker" else q[0]
	return ""
## the value now: the switch in the cockpit shows it. null = it does not follow anything
func reads(k: String, inp: Dictionary):
	if L.has(k): return L[k]
	if open.has(k): return open[k]
	match k:
		"park": return inp.brake
		"cutL": return cutL
		"cutR": return cutR
		"mags": return mags
		"mixture": return mixture
		"battery": return battery
		"gen": return gen
		"avionics": return avionics
		"dome": return dome
		"panel": return panel
		"ap": return 1 if ap.on else 0
		"apHdg": return 1 if ap.hdg else 0
		"apNav": return 1 if ap.nav else 0
		"apVnav": return 1 if ap.vnav else 0
		"apLoc": return 1 if ap.loc != "" and not ap.app else 0
		"apApp": return 1 if ap.app else 0
		"apAlt": return 1 if ap.alt else 0
		"apSpd": return 1 if ap.spd else 0
		"tHdg", "tAlt", "tSpd", "tVs": return ap[k]
	return null
var extra := false; var starve := false      # power from the small engine in the tail or the ground; no fuel pump runs (knobs.gd)
func power() -> bool: return extra or battery > 0 or (gen > 0 and run > 0.4)
## a switch was moved. Gives back what to tell the pilot, or null when it is none of ours
func moved(k: String, v: float, w: Dictionary, P: Dictionary, inp: Dictionary):
	var b := 1 if v > 0.5 else 0
	if L.has(k): L[k] = b; return {"nav": "Navigation lights ", "beacon": "Beacon ", "strobe": "Strobe lights ", "land": "Landing lights ", "taxi": "Taxi lights ", "logo": "Tail lights "}[k] + _on(b > 0)
	if open.has(k): open[k] = 1 - open[k]; return {"winL": "Left window ", "winR": "Right window ", "doorL": "Left door ", "doorR": "Right door "}[k] + ("open" if open[k] else "closed")
	match k:
		"dome", "panel":
			var lo: float = w.get("lo", 0.0); var q := clampf((v - lo) / maxf(1e-3, float(w.get("hi", 1.0)) - lo), 0, 1)
			if k == "dome": dome = q
			else: panel = q
			return ("Cabin light " if k == "dome" else "Panel light ") + "%d%%" % roundi(q * 100)
		"battery": battery = b; return "Battery " + _on(b > 0) + ("" if b or (gen and run > 0.5) else ": screens and lights go dark")
		"gen": gen = b; return "Generator " + _on(b > 0)
		"avionics": avionics = b; return "Avionics " + _on(b > 0)
		"mixture": mixture = v; return "Mixture cut: the engine stops" if v < 0.12 else "Mixture %d%%" % roundi(v * 100)
		"mags": mags = clampi(roundi(v), 0, 3); return ["Ignition off: the engine stops", "Ignition right", "Ignition left", "Ignition both"][mags]
		"cutL", "cutR":
			if k == "cutL": cutL = b
			else: cutR = b
			return (("Left engine " if k == "cutL" else "Right engine ") if P.get("engines", 1) > 1 else "Engine ") + ("fuel cut" if b else "fuel on")
		"start": cutL = 0; cutR = 0; mags = 3; mixture = maxf(mixture, 0.9); return "Engine start"
		"park": inp.brake = float(b); return "Parking brake " + _on(b > 0)
		"range": reach = (reach + 1) % 4; return "Map range %d km" % [8, 15, 30, 60][reach]
	return null

extends RefCounted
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
	if P.kind == "prop": return 1 if mags > 0 and mixture > 0.12 else 0
	return (0 if cutR else 1) if i else (0 if cutL else 1)
func _one(P: Dictionary, i: int) -> String:
	if _two(P) < 2: return "engine"
	return ("right " if i else "left ") + ("engines" if P.get("engines", 1) > 2 else "engine")

func want_run(P: Dictionary) -> float:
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

## all engines at once, for the button outside the cockpit. Gives back what to tell the pilot ("" = nothing)
func engines(v: bool, P: Dictionary) -> String:
	if v: cutL = 0; cutR = 0; mags = 3; mixture = maxf(mixture, 0.9); return ""
	if P.kind == "prop": mags = 0
	else: cutL = 1; cutR = 1
	return "Engine" + ("s" if P.get("engines", 1) > 1 else "") + " off"

func text(P: Dictionary) -> String:
	var w := want_run(P)
	return ("on" if run > 0.97 else "starting %d%%" % roundi(run * 100)) if w > 0.99 else ("one off" if w > 0.3 else ("stopping" if run > 0.05 else "off"))

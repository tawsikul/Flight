extends RefCounted
## Your co-pilot (guide.js). It tells you what comes next, step by step, and it notices a wrong switch. It never stops you from
## doing anything: it says what will happen and lists the steps that put it right. Each step ticks itself off when it is done.
## k: what the plane is doing right now (see _look2 in main.gd). A step is [text, is it done?, the button to press or ""].
const FLAP := "bFlap"; const GEAR := "bGear"; const BRAKE := "bPark"; const POWER := "stL"; const STICK := "stR"; const ENG := "bEng"; const SPOIL := "bSpoil"; const AP := "bAP"; const REV := "bRev"; const PED := "bPed"; const PUSH := "bPush"; const TRIM := "bTrim"
static func kts(v: float) -> String: return "%d kt" % (roundi(v / 5.0) * 5)
static func _th(n: int) -> String:
	var t := str(absi(n)); var out := ""
	while t.length() > 3: out = "," + t.right(3) + out; t = t.left(t.length() - 3)
	return ("-" if n < 0 else "") + t + out

# ---------- mistakes ----------
## each: {id, on: does it count now, title, why: what happens because of it, steps, wait: how long it must last before it is worth saying}
static func mistakes(k: Dictionary) -> Array:
	var P: Dictionary = k.P; var L := []; var air: bool = not k.ground; var jets: bool = k.kind != "prop"; var two: bool = P.engines > 1; var sy = k.sys; var was: Dictionary = k.was
	var add := func(id: String, on: bool, title: String, why: String, steps: Array, wait := 0.0) -> void: L.append({"id": id, "on": on, "title": title, "why": why, "steps": steps, "wait": wait})
	var out: bool = sy.want_run(P) < 0.99 and not sy.dry      # empty tanks are told about where the fuel is counted
	# ---- engines ----
	if jets:
		var both: bool = sy.cutL and (sy.cutR if two else true); var st := [["Keep %s or more: nose a little down" % kts(k.vapp * 1.25), k.kt > k.vapp * 1.12 or k.ground or k.run > 0.95, STICK]]
		if was.get("cutL", false): st.append(["Left fuel lever back to RUN" if two else "Fuel lever back to RUN", not sy.cutL, ENG])
		if two and was.get("cutR", false): st.append(["Right fuel lever back to RUN", not sy.cutR, ENG])
		st.append(["Wait until the engine is up to speed again", k.run > 0.95, ""]); st.append(["Power up and climb back", k.run > 0.95 and k.thr > 0.4, POWER])
		add.call("fuel", out and (air or k.kt > 30), ("You cut the fuel to the engines" if two else "You cut the fuel to the engine") if both else "You cut the fuel to the " + ("left" if sy.cutL else "right") + " engine" + ("s" if P.engines > 2 else ""),
			"With no engine the plane glides down. You have time: about %d min." % maxi(1, roundi(k.agl / 1800.0)) if both else "The plane flies on, but it pulls to one side.", st)
	else:
		var st := [["Keep 65 kt: nose a little down", k.kt > 58 or k.ground or k.run > 0.95, STICK]]
		if was.get("mags", false): st.append(["Turn the key back to BOTH", sy.mags > 2, ENG])
		if was.get("mix", false): st.append(["Push the red mixture knob all the way in", sy.mixture > 0.8, ENG])
		st.append(["Wait until the engine runs again", k.run > 0.95, ""])
		add.call("spark", out and (air or k.kt > 25), "You turned the ignition off" if sy.mags < 1 else "You cut the mixture", "The engine stops without a spark or fuel. The plane glides well at 65 kt.", st)
	# ---- the take-off run ----
	var rolling: bool = k.ground and k.thr > 0.5 and k.runs; var tf: int = P.takeoffFlap; var nf: int = P.flaps.size()
	add.call("brake", rolling and k.brake and k.kt < 40, "The parking brake is still on", "The plane cannot roll freely, and the brakes get very hot.", [["Tap Park brake to let it go", not k.brake, BRAKE]], 0.8)
	add.call("noflaps", rolling and k.kind == "airliner" and k.kt > 15 and k.kt < k.vr - 15 and (k.flaps < mini(2, tf) or k.flaps > tf + 2), "Flaps are not set for take-off" if k.flaps < 2 else "Too much flap for take-off",
		"The wing makes too little lift. You would need far more runway." if k.flaps < 2 else "The flaps hold you back. You would lift off late and climb badly.",
		[["Power to idle", k.thr < 0.2 or k.flapsOkTo, POWER], ["Tap Flaps, then %s" % P.flaps[tf][0], k.flapsOkTo, FLAP], ["Roll back to the start if there is little runway left, then full power", k.flapsOkTo and k.thr > 0.5, POWER]])
	add.call("spoilto", rolling and k.spoilers == 1, "The speed brake is out", "It spoils the lift just when you need it.", [["Tap Spoilers, then Off", k.spoilers != 1, SPOIL]], 0.5)
	# ---- in the air ----
	var slow: bool = not P.autoFlap and air and k.agl > 25 and k.kt < k.vmin * 1.08 and k.flaps < nf - 1 and k.wasFlaps > k.flaps
	add.call("flapsup", slow, "The flaps came up too early", "At %d kt this wing needs flaps. Without them the plane can stall." % k.kt,
		[["Flaps back to %s" % P.flaps[mini(nf - 1, maxi(k.flaps + 1, k.wasFlaps))][0], k.flaps >= mini(nf - 1, k.wasFlaps) or k.kt > k.vclean, FLAP], ["Power up, nose level", k.thr > 0.7 or k.kt > k.vclean, POWER], ["Wait for %s, then bring them in one step at a time" % kts(k.vclean), k.kt > k.vclean, ""]])
	add.call("flapsfast", air and not P.autoFlap and k.flaps > 0 and k.kt > k.vfe + 8, "Too fast for the flaps", "Flaps %s is meant for less than %s. On a real plane they would bend." % [str(P.flaps[k.flaps][0]).to_lower(), kts(k.vfe)],
		[["Slow down below %s, or bring the flaps in a step" % kts(k.vfe), k.kt < k.vfe + 3, FLAP if k.climbing else POWER]], 1.0)
	add.call("gearfast", air and not P.fixedGear and k.gearDown and k.kt > k.vlo + 8, "Too fast with the wheels down", "The wheel doors are made for less than %s." % kts(k.vlo),
		[["Tap Gear to bring the wheels up" if k.climbing else "Slow down below %s" % kts(k.vlo), k.kt < k.vlo + 3 or not k.gearDown, GEAR if k.climbing else POWER]], 1.5)
	add.call("gearlow", air and not P.fixedGear and not k.gearDown and k.agl < 900 and k.vs < -250 and k.kt < k.vapp * 1.35 and not k.climbing, "The wheels are still up", "You are low and coming down, but the wheels are not out.",
		[["Tap Gear", k.gearDown, GEAR], ["Wait until it says down", k.gear > 0.95, GEAR], ["Not down below 200 ft? Full power and climb away", k.gear > 0.95 or k.vs > 200, POWER]], 1.0)
	add.call("brakeair", air and k.agl > 30 and k.brake, "The parking brake is on", "You would touch down with locked wheels and burst the tyres.", [["Tap Park brake to let it go", not k.brake, BRAKE]])
	add.call("spoilpower", air and k.spoilers == 1 and k.thr > 0.62 and not k.ap.on, "Speed brake out and power up", "They fight each other. You burn fuel and climb badly.", [["Tap Spoilers, then Off", k.spoilers != 1, SPOIL]], 2.5)
	add.call("trim", air and not P.fbw and absf(k.trim) > 0.62, "The trim is far off centre", "The nose wants to go up all the time." if k.trim > 0 else "The nose wants to go down all the time.", [["Tap Trim, then Centre", absf(k.trim) < 0.4, TRIM]], 1.0)
	add.call("mach", air and k.kind == "airliner" and P.machMax <= 0 and k.mach > 0.9, "Too fast for this plane", "Above Mach 0.89 the air on the wing breaks away and the plane shakes.",
		[["Power back", k.thr < 0.4 or k.mach < 0.87, POWER], ["Nose level", k.vs > -1500 or k.mach < 0.87, STICK], ["Wait for less than Mach 0.87", k.mach < 0.87, ""]], 1.0)
	add.call("stall", air and k.stall, "The plane is stalling", "The wing has lost its lift because the nose is too high for this speed.",
		[["Push the nose down", not k.stall, STICK], ["Full power", k.thr > 0.85 or k.kt > k.vmin * 1.15, POWER], ["Wings level, then climb gently", not k.stall and k.kt > k.vmin * 1.12 and absf(k.bank) < 15, STICK]], 0.3)
	var fi := [["Power to idle", k.thr < 0.12 or k.kt < k.vapp * 1.15, POWER]]
	if not P.autoFlap: fi.append(["Flaps full", k.flaps >= nf - 1 or k.kt < k.vapp * 1.15, FLAP])
	fi.append(["Wait for %s. Still fast below 300 ft? Full power and go round" % kts(k.vapp * 1.08), k.kt < k.vapp * 1.15, ""])
	add.call("fastin", air and k.final and k.gearDown and k.agl < 700 and k.kt > k.vapp * 1.3 and not k.climbing, "Too fast to land", "Aim for %s. At %d kt you would float along the runway or bounce." % [kts(k.vapp), k.kt], fi, 1.5)
	add.call("grass", k.ground and not k.paved and k.kt > 18 and k.kt < 200 and k.kind != "prop" and not k.wreck, "You are on the grass", "Heavy wheels sink in here and stones get into the engines.",
		[["Power to idle", k.thr < 0.15, POWER], ["Slow down", k.kt < 15 or k.paved, PED], ["Steer back to the hard surface", k.paved, POWER]], 0.7)
	return L

# ---------- what comes next ----------
## {name, S: the steps}, or an empty one when there is nothing to say
static func flow(k: Dictionary) -> Dictionary:
	var P: Dictionary = k.P; var S := []; var many: bool = P.engines > 1; var to: String = k.dest; var last: int = P.flaps.size() - 1; var name := ""; var tf: int = P.takeoffFlap; var ap: Dictionary = k.ap
	var fl := func(i: int) -> String: return str(P.flaps[clampi(i, 0, last)][0])
	var line := func(t: String, ok: bool, what: String) -> void: S.append([t, ok, what])
	if k.wreck: return {}
	# the two that are made to be fast: how to get there
	var fast := func() -> void:
		if P.id == "conc":
			if k.mach < 0.93: line.call("Climb to 28,000 ft. Below Mach 0.95 the burners stay off", k.alt > 27000, STICK); line.call("Then full power: the reheat pushes you through Mach 1", false, POWER)
			elif k.mach < 1.68: line.call("Full power, keep climbing gently", k.thr > 0.93, POWER); line.call("At Mach 1.7: power back to 88 percent, reheat off", false, POWER)
			else: line.call("Reheat off: power 88 percent", k.thr < 0.9, POWER); line.call("Drift up to 55,000 ft. It holds Mach 2 by itself", k.alt > 50000, STICK)
		elif P.id == "sr71":
			if k.alt < 30000 and k.mach < 1.2: line.call("Climb to 30,000 ft, power below the burners", k.alt > 29000, STICK); line.call("Then full power, nose down a little until Mach 1.2", false, POWER)
			elif k.mach < 2.9: line.call("Full power. Climb so that the speed stays near 450 kt", k.thr > 0.9, POWER); line.call("Mach 3 comes above 70,000 ft", false, STICK)
			else: line.call("Mach 3. Fly gently: rough flying can throw an engine out (unstart)", false, STICK); line.call("Turn round early: a turn takes 150 km", false, "")
	var start_eng := "Start the engines" if many else "Start the engine"
	match k.phase:
		"park":
			name = "Ready to go"
			if k.nosein: line.call("Push back: the tug moves you off the stand", k.pushed, PUSH)
			line.call(start_eng, k.runs, ENG)
			if not P.autoFlap and tf: line.call("Flaps %s for take-off" % fl.call(tf), k.flapsOkTo, FLAP)
			line.call("Park brake off", not k.brake and not k.tug, BRAKE); line.call("A little power. Follow the green line to runway %s" % k.rw, false, POWER)
		"taxi":
			name = "Taxi"
			if not k.runs: line.call(start_eng, false, ENG)
			if k.brake and not k.after: line.call("Park brake off", false, BRAKE)
			if k.after:
				if not P.autoFlap: line.call("Flaps up", k.flaps == 0, FLAP)
				line.call("Follow the green line to your stand. About 20 kt" if k.toStand else "Leave the runway and park", false, POWER)
			else:
				if not P.autoFlap and tf: line.call("Flaps %s for take-off" % fl.call(tf), k.flapsOkTo, FLAP)
				line.call("Slower: 20 kt is enough here" if k.gk > 32 else "Green line to runway %s. Steer with the left stick, about 20 kt" % k.rw, false, POWER)
		"stop": name = "Parked"; line.call("Park brake on", k.brake, BRAKE); line.call("Engines off" if many else "Engine off", not k.runs, ENG)
		"line":
			name = "Runway %s" % k.rw
			if not k.runs: line.call(start_eng, false, ENG)
			if not P.autoFlap and tf: line.call("Flaps %s" % fl.call(tf), k.flapsOkTo, FLAP)
			if absf(k.off) > 8: line.call("Line up with the white middle line", false, POWER)
			line.call("Park brake off", not k.brake, BRAKE); line.call("Full power", k.thr > 0.85, POWER); line.call("At %s pull the right stick down gently" % kts(k.vr), false, STICK)
		"roll": name = "Take-off"; line.call("Full power", k.thr > 0.85, POWER); line.call("Keep to the middle. Lift off at %s" % kts(k.vr) if k.kt < k.vr else "Now pull the right stick down gently", false, STICK)
		"climb":
			name = "Climb"
			if not P.fixedGear: line.call("Tap Gear: wheels up", not k.gearDown, GEAR)
			if not P.autoFlap and tf: line.call("Flaps up in steps, from %s" % kts(k.vclean * 0.88) if k.kt < k.vclean else "Flaps up", k.flaps == 0, FLAP)
			line.call("Autopilot on, if you like", ap.on, AP)
			if P.machMax > 0: fast.call()
			if ap.on or to != "": line.call("Tap NAV to fly to %s" % to if to != "" else "Choose where to go: tap To", ap.nav or ap.loc == "on", AP)
		"cruise":
			name = "On the way to " + to if to != "" else "In the air"
			if P.machMax > 0 and not ap.on:
				if not P.fixedGear: line.call("Wheels up", not k.gearDown, GEAR)
				fast.call(); return {"name": "Supersonic" if k.mach > 1 else name, "S": S}
			if to == "": return {"name": name, "S": [["Fly where you like. Tap Autopilot, then To, to choose an airport", false, AP]]}
			if not P.fixedGear: line.call("Wheels up", not k.gearDown, GEAR)
			if not P.autoFlap: line.call("Flaps up", k.flaps == 0, FLAP)
			line.call("NAV: the autopilot follows the route", ap.nav or ap.loc == "on" or not ap.on, AP); line.call("VNAV: it also looks after height and speed", ap.vnav or not ap.on, AP); line.call("%d km to go" % k.km, false, "")
		"approach":
			name = "Approach, runway %s" % k.land; var mid := maxi(1, roundi(last * 0.35)); var big: bool = k.kind == "airliner"
			if ap.on: line.call("APP: it catches the runway beams", ap.app, AP)
			line.call("Slow down below %s" % kts(210.0 if big else k.vapp * 1.45), k.kt < (218.0 if big else k.vapp * 1.55), POWER)
			if not P.autoFlap and last > 1: line.call("Flaps %s" % fl.call(mid), k.flaps >= mid, FLAP)
			if k.left > (16500 if big else (5200 if k.kind == "prop" else 14000)): line.call("%d km to the runway" % roundi(k.left / 1000.0), false, ""); return {"name": name, "S": S}
			if not P.fixedGear: line.call("Tap Gear: wheels down", k.gearDown, GEAR)
			if P.spoilers: line.call("Arm the spoilers", k.spoilers == 2, SPOIL)
			if not P.autoFlap: line.call("Flaps " + fl.call(last).to_lower(), k.flaps >= last, FLAP)
			line.call("It follows the glide path down" if ap.gs == "on" else ("You are high: less power" if k.gs > 0.7 else ("You are low: a little more power" if k.gs < -0.7 else "Fly to the start of the runway at %s" % kts(k.vapp))), false, STICK)
		"flare": name = "Landing"; line.call("Hands off: the autopilot lands. Then brake" if (ap.gs == "on" and k.kind == "airliner") else "Power to idle, then raise the nose a little and wait", false, STICK)
		"landed":
			name = "On the runway"
			if P.reverse > 0: line.call("Reverse", k.rev > 0 or k.kt < 70, REV)
			if P.chute != null: line.call("Chute, to stop short", k.chute > 0 or k.kt < 60, REV)
			line.call("Hold Brake until you are slow", k.kt < 35, PED)
			if P.reverse > 0: line.call("Reverse off below 60 kt", k.rev <= 0 and k.kt < 70, REV)
			line.call("Leave the runway at the next taxiway", false, POWER)
	return {"name": name, "S": S}

# ---------- the card ----------
var on := false                  # the steps of a normal flight; mistakes are told either way
var since := {}; var shut := {}; var card = null; var T := 0.0; var open := false; var done := 0.0
var noticed := Callable(); var settled := Callable()
func reset() -> void: card = null; since = {}; shut = {}
func card_id() -> String: return card.id if card != null else ""
## the pilot tapped Close / Less / All steps on the card
func tap_x(bad: bool, id: String) -> void:
	if bad: shut[id] = true; card = null
	else: open = not open
## called ten times a second: gives back what the card shall show ({} = nothing)
func update(k: Dictionary, dt: float) -> Dictionary:
	T += dt; var M := mistakes(k)
	for m in M:
		if m.on:
			if not since.has(m.id): since[m.id] = T
		else:
			since.erase(m.id)
			if card == null or card.id != m.id: shut.erase(m.id)
	# the first mistake stays on the card until every step is ticked, even if the danger itself has passed
	# on the ground, what went wrong in the air no longer matters, and the other way round
	if card != null:
		var id: String = card.id; var gone := false
		if id in ["brake", "noflaps", "spoilto", "grass"]: gone = not k.ground
		elif id in ["fuel", "spark"]: gone = k.ground and k.kt < 10
		elif id.begins_with("flaps") or id.begins_with("gear") or id in ["spoilpower", "brakeair", "trim", "mach", "stall", "fastin"]: gone = k.ground
		if gone: card = null; done = 0.0
	if card != null:
		var m = null
		for q in M:
			if q.id == card.id: m = q
		if m == null: card = null
		else:
			var ok := true
			for q in m.steps: ok = ok and q[1]
			if ok:
				if done == 0: done = T
				if T - done > 1.6:
					card = null; done = 0.0
					if settled.is_valid(): settled.call(m.id)
			else: done = 0.0
			if card != null:
				if m.on: card.title = m.title; card.why = m.why
				card.steps = m.steps
	if card == null or (card.id != "stall" and since.has("stall") and not shut.has("stall")):
		var n = null
		for q in M:
			if q.id == "stall" and q.on and not shut.has("stall"): n = q
		if n == null:
			for q in M:
				if q.on and not shut.has(q.id) and T - since[q.id] >= q.wait and q.steps.size() > 0: n = q; break
		if n != null and (card == null or card.id != n.id):
			card = {"id": n.id, "title": n.title, "why": n.why, "steps": n.steps}; done = 0.0
			if noticed.is_valid(): noticed.call(n)
	if card != null:
		var n := -1
		for i in card.steps.size():
			if not card.steps[i][1]: n = i; break
		return {"bad": true, "id": card.id, "title": "Fixed" if n < 0 else card.title, "why": "" if n < 0 else card.why, "steps": card.steps, "next": n, "count": "", "more": false, "open": false}
	if not on: return {}
	var f := flow(k)
	if f.is_empty() or f.S.is_empty(): return {}
	var S: Array = f.S; var n := -1
	for i in S.size():
		if not S[i][1]: n = i; break
	var i: int = S.size() - 1 if n < 0 else n
	return {"bad": false, "id": "", "title": f.name, "why": "", "count": "%d of %d" % [mini(i + 1, S.size()), S.size()] if S.size() > 1 else "", "more": S.size() > 1, "open": open, "steps": S if open else [S[i]], "next": i if open else 0}

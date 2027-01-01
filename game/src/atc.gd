extends RefCounted
## What to say on the radio, and what the tower answers (makeAtc in radio.js).
## You call; if no friend sits in the tower, the tower answers by itself, and you read it back.
const Radio := preload("res://src/radio.gd")
var radio: Radio
var m                          # the game (main.gd): it knows what the plane is doing
var given := {}; var later: Array = []; var last = null; var n := 0; var mine = null; var seen := {}
const LABEL := {"push": "Request push back", "taxi": "Request taxi", "ready": "Ready for departure", "air": "Airborne", "in": "Inbound to land", "final": "On final", "around": "Going around", "vac": "Runway vacated", "low": "Ask for a low pass", "wash": "Go to the wash bay", "wind": "Wind check", "radio": "Radio check", "mayday": "Mayday"}
const FIT := {"gate": ["push"], "stand": ["taxi"], "taxi": ["ready", "taxi"], "line": ["ready"], "climb": ["air"], "fly": ["in", "low"], "final": ["final", "around"], "landed": ["vac"]}

func cs() -> String: return "cs-" + str(m.P.id)
func ce() -> String: return "ce-" + str(m.P.id)
func _rw_out() -> String: return Radio.runway(m.atc_rw_out())
func _rw_in() -> String: return Radio.runway(m.atc_rw_in())
func _wind() -> String: return Radio.wind_of(m.weather.W.wind)
func out(voice: String, keys: String, to := 0) -> float:
	var d := radio.play(voice, keys, "You" if voice == "pil" else str(Radio.WHO.get(voice, ""))); n += 1; mine = {"n": n, "v": voice, "k": keys, "to": to, "t": Time.get_ticks_msec()}; return d
func wait(s: float, fn: Callable) -> void: later.append({"t": s, "fn": fn})
func busy() -> bool: return later.size() > 0
func _hour() -> String:
	var h: int = Time.get_time_dict_from_system().hour; return "gm" if h < 12 else ("ga" if h < 18 else "ge")

## what you say for a call
func _say(what: String) -> String:
	match what:
		"push": return "ground %s rpush" % cs()
		"taxi": return "ground %s rtaxi" % cs()
		"ready": return "tower %s ready %s" % [cs(), _rw_out()]
		"air": return "%s air" % cs()
		"in": return "approach %s inb" % cs()
		"final": return "tower %s final %s" % [cs(), _rw_in()]
		"around": return "%s goa" % cs()
		"vac": return "ground %s vac" % cs()
		"low": return "tower %s rlow" % cs()
		"wash": return "ground %s rwash" % cs()
		"wind": return "tower %s rwind" % cs()
		"radio": return "tower %s radio" % cs()
		"mayday": return "mayday %s emerg" % cs()
	return ""
func _to() -> Array: return ["twr", "%s %s %s to" % [cs(), _wind(), _rw_out()], "xto %s %s" % [_rw_out(), ce()], func() -> void: given["to"] = 1]
func _clear() -> void:
	var A := _to(); var d := out(A[0], A[1]); (A[3] as Callable).call(); last = A; wait(d + 0.45, func() -> void: out("pil", A[2]))
## the answer: [whose voice, the clips, what you read back or "", what happens then (or an empty Callable)]
func _answer(what: String) -> Array:
	var no := Callable()
	match what:
		"push": return ["gnd", "%s %s push face" % [cs(), _hour()], "xpush %s" % ce(), func() -> void: given["push"] = 1; m.atc_did("push")]
		"taxi": return ["gnd", "%s taxi %s green %s" % [cs(), _rw_out(), _wind()], "xtaxi %s xgreen %s" % [_rw_out(), ce()], func() -> void: given["taxi"] = 1; m.atc_did("taxi")]
		"ready":
			if m.atc_busy_runway(): return ["twr", "%s holdr" % cs(), "xhold %s" % ce(), func() -> void: wait(9.0, func() -> void:
				if not m.atc_busy_runway(): _clear()
				else: wait(8.0, _clear))]
			return _to()
		"air": return ["twr", "%s up gate2" % cs(), "thanks", func() -> void: given = {}]
		"in": return ["gnd", "%s %s in %s %s cont" % [cs(), _hour(), _rw_in(), _wind()], "%s xcont %s" % [_rw_in(), ce()], func() -> void: given["in"] = 1]
		"final":
			if m.atc_busy_runway(): return ["twr", "%s gor" % cs(), "xgo %s" % ce(), no]
			return ["twr", "%s %s %s land" % [cs(), _wind(), _rw_in()], "xland %s %s" % [_rw_in(), ce()], func() -> void: given["land"] = 1]
		"around": return ["twr", "%s gack" % cs(), "xrog %s" % ce(), func() -> void: given["land"] = 0]
		"vac": return ["gnd", "%s vac green" % cs(), "thanks", func() -> void: given = {}]
		"low": return ["twr", "%s low %s" % [cs(), _wind()], "thanks", no]
		"wash": return ["gnd", "%s wash" % cs(), "xrog %s" % ce(), func() -> void: m.atc_did("wash")]
		"wind": return ["twr", "%s %s" % [cs(), _wind()], "", no]
		"radio": return ["twr", "%s read" % cs(), "", no]
		"mayday": return ["twr", "%s may %s fire" % [cs(), _rw_in()], "", func() -> void: given["land"] = 1; m.atc_did("mayday")]
	return []
func ask(what: String) -> void:
	var man = m.atc_tower_man(); var d := out("pil", _say(what)); given["asked"] = what
	if man != null: return
	wait(d + 0.7 + randf() * 0.8, func() -> void:
		if m.atc_tower_man() != null: return
		var A := _answer(what)
		if A.is_empty(): return
		var d2 := out(A[0], A[1]); last = A
		if (A[3] as Callable).is_valid(): (A[3] as Callable).call()
		if A[2] != "": wait(d2 + 0.45, func() -> void: out("pil", A[2])))
## the calls that make sense now, the likely one first: [label, note, what to ask]
func menu() -> Array:
	var p: String = m.atc_phase(); var man = m.atc_tower_man(); var first: Array = []
	for k in FIT.get(p, []):
		if not (k == "push" and given.get("push", 0)): first.append(k)
	var L: Array = first.duplicate()
	if p == "gate" and given.get("push", 0): L.append("taxi")
	if p in ["gate", "stand", "taxi", "landed"] and m.atc_has_wash(): L.append("wash")
	L.append("wind"); L.append("radio")
	if p in ["climb", "fly", "final"]: L.append("mayday")
	var o := []
	for i in L.size():
		var k: String = L[i]; o.append([LABEL[k], "Fits what you are doing" if (i == 0 and first.size() > 0) else ("Something is badly wrong" if k == "mayday" else ""), k])
	if last != null and man == null: o.append(["Hear it again", "The last answer from the tower", "again"])
	return o
func pick(k: String) -> void:
	if k == "again":
		if last != null: out(last[0], last[1])
	else: ask(k)
## working in the tower: ready answers to a friend's plane. [label, whose voice, the clips after their name]
func desk(d: Dictionary) -> Array:
	var o := []; var rw := _rw_out(); var w := _wind()
	for q in [["Push back approved", "gnd", "push face"], ["Taxi to the runway", "gnd", "taxi %s green %s" % [rw, w]], ["Line up and wait", "twr", "lineup " + rw], ["Cleared for takeoff", "twr", "%s %s to" % [w, rw]], ["Hold position", "twr", "hold"], ["Continue approach", "twr", rw + " cont"], ["Cleared to land", "twr", "%s %s land" % [w, rw]], ["Go around", "twr", "gor"], ["Check wheels down", "twr", "chk"], ["Welcome, taxi to your stand", "gnd", "vac"], ["Stop at once", "twr", "stop"], ["Low pass approved", "twr", "low"], ["Reading you 5 by 5", "twr", "read"], ["Good day", "twr", "bye"]]:
		o.append([q[0], "", false, func() -> void: out(q[1], "cs-%s %s" % [d.plane, q[2]], d.r), true, q[2]])
	return o
## the ready answer that says this, from the panel with the lines (lines.gd)
func give(d: Dictionary, k: String) -> void:
	for q in desk(d): if q.size() > 5 and (" " + q[5] + " ").contains(" " + k + " "): (q[3] as Callable).call(); return
func reset() -> void: given = {}; later = []; last = null
## what goes to the friends with my place: [number, whose voice, the clips, who it is for], for five seconds after it was said
func sent():
	if mine == null or Time.get_ticks_msec() - int(mine.t) > 5000: return null
	return [mine.n, Radio.VOICES.find(mine.v), mine.k, mine.to]
# an answer from a friend who works in the tower, meant for me: I read it back and do it
const BACK := [[" push ", "xpush %ce", "push"], [" taxi ", "xtaxi %rw %ce", "taxi"], [" lineup ", "xline %rw %ce", ""], [" to ", "xto %ce", "to"], [" land ", "xland %ce", "land"], [" gor ", "xgo %ce", ""], [" hold ", "xhold %ce", ""], [" stop ", "xstop %ce", ""], [" cont ", "xcont %ce", ""], [" chk ", "xrog %ce", ""], [" low ", "thanks", ""], [" vac ", "thanks", ""]]
## what a friend said on the radio. d: what their game sent (tx = [number, voice, clips, for whom], r = their own number, n = their name)
func hear(d: Dictionary) -> void:
	var t = d.get("tx")
	if t == null or seen.get(d.r) == t[0]: return
	seen[d.r] = t[0]; var v: String = Radio.VOICES[int(t[1])]; var nm: String = d.get("n", "")
	radio.play("pal" if v == "pil" else v, t[2], (nm if nm != "" else "A friend") if (v == "pil" or v == "pal") else ((nm + ", " if nm != "" else "") + str(Radio.WHO[v]).to_lower()))
	if int(t[3]) == int(m.net.luck):
		for b in BACK:
			if (str(t[2]) + " ").contains(b[0]):
				var k: String = str(b[1]).replace("%ce", ce()).replace("%rw", _rw_out()); var act: String = b[2]
				wait(radio.busy() + 0.5, func() -> void:
					out("pil", k)
					if act != "": given[act] = 1; m.atc_did(act))
				break
func update(dt: float) -> void:
	if later.is_empty(): return
	var go := []; var keep := []
	for l in later:
		l.t -= dt
		if l.t <= 0: go.append(l)
		else: keep.append(l)
	later = keep
	for l in go: (l.fn as Callable).call()
## a call from another game is only taken when it has the right shape
static func good_tx(t):
	if not (t is Array) or t.size() != 4: return null
	for i in [0, 1, 3]:
		if not (t[i] is float or t[i] is int): return null
	if int(t[1]) < 0 or int(t[1]) >= 4 or float(t[1]) != floorf(t[1]) or float(t[0]) != floorf(t[0]) or not (t[2] is String) or (t[2] as String).length() >= 160: return null
	if RegEx.create_from_string("^[a-z0-9 -]+$").search(t[2]) == null: return null
	return [int(t[0]), int(t[1]), t[2], t[3]]

extends RefCounted
const World := preload("res://src/world.gd"); const Phys := preload("res://src/phys.gd")
## All the other switches of the cockpits. systems.gd knows the lamps, the engines and the autopilot; here is every switch that is left: what it is, what it
## is called in plain words, and what it does to the plane. Nothing in a cockpit only clicks.
const KT := 1.943844; const FT := 3.28084
## [what it is, its name, words to find it by]. The first that fits wins. {s} = which one of several (left, right, a number)
const WHAT := [
	["timer", "Timer", "Timer|et-knob|set-btn"], ["volx", "Warning volume", "msl-vol|rwr-vol"], ["oxy", "Oxygen", "obogs"], ["cover", "Cover", "_Cover|consent cover|BlockAlt|BlockP[AB]2"],
	["breaker:beacon", "Beacon breaker", "circuit-breakers/bcnlt"], ["breaker:nav", "Navigation light breaker", "circuit-breakers/navlt"], ["breaker:strobe", "Strobe breaker", "circuit-breakers/strobe"], ["breaker:land", "Landing light breaker", "circuit-breakers/landing"],
	["breaker:flaps", "Flap breaker", "circuit-breakers/flaps"], ["breaker:ap", "Autopilot breaker", "circuit-breakers/autopilot"], ["breaker:radio", "Radio breaker", "circuit-breakers/radio"], ["breaker:pitot", "Speed probe heat breaker", "circuit-breakers/pitot"],
	["breaker:screens", "Instrument breaker", "circuit-breakers/(instr|master|turn)"], ["breaker:lamps", "Cabin light breaker", "circuit-breakers/intlt"],
	["dumparm", "Fuel dump", "jitteson-arm|jettison/arm|fueljettison arm"], ["dump", "Dump valve {s}", "nozzle-switch|jettison/[lr]nozzle|jettison/active|fueljettison active"], ["dumpto", "Fuel to keep", "FuelToRemain|jettison/setting"],
	["xfeed", "Fuel crossfeed {s}", "x-?feed|crossfeed|xfr/|external-transfer|engine/feed"], ["pump", "Fuel pump {s}", "boost-pump|-tk/pump|tank.*/selected|refuel/tanks|master-fuel"],
	["fuelshow", "Fuel gauge", "qty-selector|FUEL QTY"], ["refuel", "Refuelling door", "refuel/switch|ar-knob|tank-inerting"],
	["hyd", "Hydraulic pump {s}", "hydraulics?/|Btn hyd"],
	["apugen", "APU generator", "apu-gen|apu_gen|APU GEN"], ["apu", "APU", "APU/|apustart|jfs-start|apu-start|^APU"], ["ext", "Ground power {s}", "EPC|external_|EXT PWR|commercial"], ["rat", "Wind turbine", "ram-air-turbine|elec/switches/epu"],
	["bleed", "Engine air {s}", "bleed|airsource|airconditioning-source"], ["pack", "Air pack {s}", "pack-on|[lr]pack|pneumatic/pack|airconditioning-enabled|afa_switch"], ["temp", "Cabin temperature", "_temp$|cabin-heat|cabin-air|hotair|[lr]trim-switch|pneumatic/trim|overhead-vent"],
	["valve", "Cabin pressure valve", "pressurization|outflow|valve"], ["fan", "Cabin fan {s}", "recirc|gasper|equip-?cool|islation|galley|pax_sys"],
	["pitot", "Speed probe heat", "pitot-heat|probe-heat"], ["glassheat", "Window heat {s}", "window-heat|windscreen"], ["ice", "Ice protection {s}", "antiice|anti-ice|inlet-heat|wing-heat"], ["wiper", "Wipers", "wiper"],
	["eec", "Engine computer {s}", "eec|max-power|ab-reset|thrust-asym"], ["law", "Flight computers", "pfc-enable|fbw-override|FBW/Switch|digital-backup|FBW Normal"],
	["elec", "Power bus {s}", "bus-tie|bus_tie|gen-bu|backup-generator|generator|contact/|ac_ess|main-pwr|power-(mfd|dl|gps|fcr|st-sta|rdr|left|right)|CARA"],
	["sign", "Seat belt signs", "seatbelt|Seat Belt"], ["smoke", "No smoking signs", "no-?smoking|No Smoking"],
	["hush", "Warning sound", "horn-cutout|ovrd|GS INH|voice-msg-inhibit"], ["evac", "Evacuation alarm", "EVAC"], ["caution", "Warnings cleared", "MST WRN|master-btn|F ack|Ecam clear|elec-reset|caution"],
	["firebell", "Fire handle {s}", "Fire Extingui|/lef$|/ref$|cargo-(aft|fwd)|firehandle"], ["guard", "Guard {s}", "safety_switch"], ["reset", "Reset", "^Reset$"], ["cat", "Heavy load limit", "CAT-III|adv-mode"], ["test", "Test", "test|/bit$|avtr|Flcs|controls/ind$|^Ind$|IND1|BITSYNC"],
	["autobrake", "Autobrake", "autobrake"], ["hook", "Tail hook", "hook"], ["altgear", "Emergency gear", "alt-gear"], ["eject", "Ejection seat", "eject"], ["steer", "Nose wheel steering", "steering"],
	["ttrimY", "Rudder trim", "rudder-trim|switch-pitch"], ["ttrimR", "Aileron trim", "aileron-trim|switch-roll"], ["flapstep", "Flaps", "Flap Switch|alt-flaps|le-flaps"],
	["master", "Weapons", "master-arm|laser-arm|hdpt|em-no-te|GPSDLT|power-st-sta"], ["fire", "Weapon", "alt-rel"], ["flare", "Flares", "cmds-|ew-jett|ew-jmr|jmr-"], ["rwr", "Missile warning", "f16/ews/|vol/rwr"], ["jett", "Drop everything", "EMER JETT|gnd-jett"], ["bay", "Weapon bay", "controls/bd[lr]|[Bb]ay"], ["target", "Targets", "button-a-[ag]|cameras|radar/iff"],
	["hudv", "HUD speed", "hud-velocity"], ["huda", "HUD height", "hud-alt"], ["hudp", "HUD flight path", "hud-fpm|hud-drift|hud-depr|hud-ded"], ["huds", "HUD scales", "hud-scales|hud-test"], ["hudb", "HUD brightness", "hud-|hmd"],
	["squawk0", "Transponder code", "id-code-digit0"], ["squawk1", "Transponder code", "id-code-digit1"], ["squawk2", "Transponder code", "id-code-digit2"], ["squawk3", "Transponder code", "id-code-digit3"], ["ident", "Ident", "transponder/ident|Identify|button-iff"], ["xpdr", "Transponder", "transponder|ant-sel|Knob ?1|Knob Mode|^Knob$"],
	["swap", "Radio {s}", "Swap|c[12]swap|Zeroize|Rcl|DTU|Data Cartridge"], ["tuneM", "Radio {s}", "MHz|mhz-digit|100 kHz|auxcomm|selector"], ["tuneK", "Radio {s}", "kHz|khz"], ["vol", "Radio volume", "vol|COMvol|NAVvol"], ["radio", "Radio {s}", "power-btn|ky58|cipher|COM[12]$|button-com|NAV[12]$|^ADF$|^DME$|^MKR$|^AUTO$|^SENS$|Power Switch|DLNK|Dlnk|rf-switch"],
	["course", "Course", "radials/selected"], ["navmode", "Navigation mode", "mode-panel|switch-position|adf-btn|bfo|ins-knob|ADIRU|nav_switch|airdata|dspl_switch|static-selected"],
	["std", "Altimeter", "baro-std|baro-mode|BARO|kpa-mode"], ["baro", "Altimeter", "setting-inhg"], ["mins", "Minimums", "Mins"], ["metres", "Height in metres", "alt-meters"],
	["fd", "Flight director", "(^|[^m])fd1?$"], ["fpv", "Flight path bird", "fpv|/vv$|trk$|vs-fpa|hdg-trk"], ["mach", "Speed as Mach", "mach|spd-mode"],
	["nd:terr", "Ground on the map", "/terr$"], ["nd:arpt", "Airports on the map", "/arpt$"], ["nd:wpt", "Route on the map", "/wpt$|/cstr$"], ["nd:traf", "Other planes on the map", "/traf$|TFC"], ["nd:wx", "Rain on the map", "/wxr?$|radar"], ["nd:sta", "Radio beacons on the map", "/sta$|/vord$|/ndb$|/pos$|/data$|vor|adf"], ["nd:ls", "Landing beam", "/ls$"],
	["range", "Map range", "Rng inc|ndfull/range|/taxi$"], ["arc", "Map", "ND center|ARC|display-mode|Mode inc|Hdgref|hdgref"],
	["sd:list", "Checklist", "chkl|Check l|checklists"], ["sd:eng", "Engine page", "DSP eng|Sd eng|Ed press"], ["sd:elec", "Electric page", "DSP elec|Sd elac|Sd eldc"], ["sd:hyd", "Hydraulic page", "DSP hyd|Sd hyd"], ["sd:fuel", "Fuel page", "DSP fuel|Sd fuel"], ["sd:air", "Air page", "DSP air|Sd bleed|Sd cond|Sd press"], ["sd:door", "Door page", "DSP door|DSP cam"], ["sd:gear", "Wheel page", "DSP gear|Sd wheel"], ["sd:ctl", "Flight control page", "DSP fctl|Sd fctl|fcsbt"], ["sd:apu", "APU page", "Sd apu"], ["sd:stat", "Status page", "DSP stat|DSP nav|DSP comm|Sd rcl|rcl last|RECALL|LIST"], ["sdnext", "Page", "Sd up|Sd dn|^Cl$"],
	["clb", "Climb power", "CLB|Clb con|Autothrottle"], ["apAlt", "", "FLCH|^Alt$|IASHOLD"], ["apOff", "", "manual-intervention|IASCANCLE|DISC"], ["bank", "Bank limit", "bank-limit"], ["spdon", "", "at-armed|AT Switch|[lr]arm$"], ["apApp", "", "APR Mode|^Gs$"], ["apNav", "", "NAV Mode"], ["apLoc", "", "REV Mode"], ["ap", "", "Mode Switch"],
	["key:E", "Enter", "key\\[10\\]|tsend|current steerpoint|ENTER"], ["key:C", "Clear", "iclr|key\\[11\\]"], ["key:+", "Next place", "Increment|DED Inc"], ["key:-", "Last place", "Decrement"], ["key", "Key", "icp/key|buttons-pressed/i[0-9]"],
	["mfd", "Screen", "MFD|t[123]$|bt[12]$|^LLL"],
	["flood", "Flood light", "CB-int|GLRS|cockpit$|ovhd|flood|dome|aar|data-entry|nvis"], ["extl", "Outside lights", "ext-lighting|wing-lights|lighting/(nose|rwy)|formation"], ["panell", "Panel light", "norm$|bright|lighting/|elmu"],
	["throttle", "Power", "engine\\[0\\]/throttle"], ["primer", "Primer", "Primer"], ["timer", "Timer", "et-knob|Timer|set-btn|clock"], ["horizon", "Horizon", "horizon-offset|caged"],
	["oxy", "Oxygen", "oxy|obogs|o2|pbg"], ["door", "Cockpit door", "ockpit door|DOOR_Switch"], ["window", "Window", "Window|WHandle"], ["seat", "Seat", "seat|[Aa]rmrest"], ["tray", "Table", "tray"], ["blind", "Sun blind", "visor|Visor|Generic float"], ["box", "Glove box", "Glovebox|card|garmin"], ["yoke", "Yoke", "[Yy]oke"], ["starter", "Starter {s}", "Starter"], ["lever", "Lever", "."]]
const ON := ["pump", "hyd", "bleed", "pack", "fan", "ice", "pitot", "glassheat", "eec", "law", "elec", "apugen", "radio", "breaker", "master", "valve", "nd:terr", "nd:arpt", "nd:wpt", "nd:traf", "nd:sta", "nd:ls", "smoke", "fd", "temp", "oxy", "rwr", "inlet"]      # these are on in a plane that is ready to go
const PAGES := ["pfd", "nd", "eng", "sys", "map"]; const PAGE_NAMES := {"pfd": "flying picture", "nd": "map", "eng": "engines", "sys": "systems", "map": "wide map", "fms": "flight data"}
const SD := ["", "eng", "elec", "hyd", "fuel", "air", "door", "gear", "ctl", "apu", "stat", "list"]
static var _re: Array = []
var m; var on := {}; var val := {}; var com := [118.30, 121.90]; var stby := [124.35, 119.10]; var sq := [2, 0, 0, 0]; var baro := 29.92; var mins := 200.0; var typed := ""; var sd := ""; var apu := 0.0; var ab := 0; var wipe := 0; var vol := 1.0; var t0 := -1.0
var tr_y := 0.0; var tr_r := 0.0; var hudb := 1.0; var frozen := -1.0; var iced := 0.0; var air_low := 0.0; var keep := {}; var was_air := false; var rolling := false; var twice := {}; var hush := 0.0; var flags := {"mach": false, "metres": false, "fpv": false, "arc": false, "hudv": 0, "huda": 0, "huds": true, "hudp": true}; var was_agl := 0.0; var dumped := 0.0; var horn_t := 0.0; var has := {}
static func job(w: Dictionary) -> Array:
	if _re.is_empty():
		for q in WHAT: _re.append([q[0], q[1], RegEx.create_from_string("(?i)" + q[2])])
	var p := str(w.get("prop", "")); var l := str(w.label)
	if p.begins_with("it-"):      # the 787's autopilot panel: its buttons are known by where they sit
		var x: float = w.c[0]; var y: float = w.c[1]
		if p.ends_with("/vert") or p.ends_with("/lat") or p.ends_with("armed") or p.ends_with("arm-button"):
			if x < 0.52: return ["apNav" if y > -0.275 else ("apVnav" if y > -0.30 else "apAlt"), ""]
			if x < 0.62: return ["apHdg", ""]
			if x < 0.70: return ["apVs", ""]
			if x < 0.74: return ["apAlt", ""]
			return ["apLoc" if y > -0.30 else "apApp", ""]
	for q in _re:
		if (q[2] as RegEx).search(p) != null or (q[2] as RegEx).search(l) != null: return [q[0], q[1].replace("{s}", which(w)).strip_edges()]
	return ["lever", "Lever"]
static func which(w: Dictionary) -> String:
	var t := str(w.get("prop", "")) + "|" + str(w.label); var r := RegEx.create_from_string("(?:engine|contact/engine_|eng|pump-|system|COM|NAV|comm|external_|batt_|pack|eec|com)\\[?(\\d)\\]?").search(t); var low := t.to_lower()
	var n := ""
	if r != null: n = str(int(r.get_string(1)) + (1 if r.get_string(0).contains("[") else 0))
	var side := "left" if RegEx.create_from_string("(?i)(^|[/ _-])(l|left|leng|lacmp|lnozzle|lpack|ltrim|bleedengl|islationl|secl)([-_ /|]|$|switch)").search(low) != null else ("right" if RegEx.create_from_string("(?i)(^|[/ _-])(r|right|reng|racmp|rnozzle|rpack|rtrim|bleedengr|islationr)([-_ /|]|$|switch)").search(low) != null else "")
	return side if side != "" else n
func setup(main) -> void: m = main
func fresh() -> void:
	on = {}; val = {}; typed = ""; sd = ""; apu = 0.0; ab = 0; wipe = 0; t0 = -1; tr_y = 0; tr_r = 0; frozen = -1; iced = 0; air_low = 0; keep = {}; baro = 29.92; hudb = 1; dumped = 0; m.sys.starve = false; has = {}; cnt = {}; off = {}
	if m.pit != null and is_instance_valid(m.pit): adopt(m.pit.sw)
	flags = {"mach": false, "metres": false, "fpv": false, "arc": false, "hudv": 0, "huda": 0, "huds": true, "hudp": true}
static func key(w: Dictionary) -> String: return str(w.prop) + "|" + str(w.label)
## a cockpit has been built: which switches are ours, and where they stand
func adopt(sw: Array) -> void:
	has = {}
	for w in sw:
		if w.get("cdu", "") != "" or w.role != "": continue
		var j: Array = job(w) if not w.has("job") else w.job; w["job"] = j; var g: String = str(j[0]).get_slice(":", 0) if not str(j[0]).begins_with("nd:") else j[0]; has[g] = int(has.get(g, 0)) + 1; var k := key(w)
		if not on.has(k): on[k] = g in ON
		if w.k == "t": w.to = 1.0 if on[k] else 0.0; w.now = w.to
		if g in ON:
			if w.k == "t": w.to = 1.0 if on[k] else 0.0
			elif w.k == "c" and w.get("v") is Array and w.v.size() > 1: w.n = 1 if on[k] else 0; w.to = float(w.v[w.n])
			elif w.k == "a": w.to = lerpf(w.lo, w.hi, 0.5) if on[k] else float(w.lo)
			w.now = w.to
	_tally()
var cnt := {}; var off := {}      # counted when a switch moves, asked many times a second
func _tally() -> void:
	cnt = {}; off = {}
	for w in m.pit.sw:
		if not w.has("job") or w.role != "": continue
		var g: String = w.job[0]; var v: bool = on.get(key(w), false); var h := g.get_slice(":", 0)
		if v: cnt[g] = int(cnt.get(g, 0)) + 1
		if v and h != g: cnt[h] = int(cnt.get(h, 0)) + 1
		if not v: off[g] = true
func _all(g: String) -> int: return cnt.get(g, 0)      # how many of a kind are on
func dead(g: String) -> bool: return has.get(g, 0) > 0 and m.pit != null and _all(g) == 0
func cut(x: String) -> bool:
	return off.has("breaker:" + x)
func say2(n: String, v: bool) -> String: return n + (": on" if v else ": off")
func _in_cold() -> bool: return m.s.p[1] * FT > 1500 and (m.weather.wet_now > 0.3 or m.weather.snow_now > 0.3) and 15.0 - m.s.p[1] * 0.0065 < 4.0
func _sound(n: String, v := 0.5, r := 1.0) -> void: m.sound.shot(n, v, r)
## a switch was moved: v its new value, dir which way. Gives back what to tell the pilot
func press(w: Dictionary, v: float, dir: float) -> String:
	var j: Array = w.job; var g: String = j[0]; var n: String = j[1]; var k := key(w); var sys = m.sys; var inp: Dictionary = m.inp
	if w.k == "t": on[k] = v > 0.5
	elif w.k == "c": on[k] = int(w.n) % maxi(1, (w.v as Array).size() if w.get("v") is Array else 2) > 0
	elif w.k == "a": on[k] = v > float(w.lo) + 0.02 * (float(w.hi) - float(w.lo))
	else: on[k] = not on.get(k, false)
	_tally(); var o: bool = on[k]; var part := clampf((v - float(w.get("lo", 0.0))) / maxf(1e-3, float(w.get("hi", 1.0)) - float(w.get("lo", 0.0))), 0, 1) if w.k == "a" else (1.0 if o else 0.0)
	if w.k == "t": dir = 3.0 if o else -3.0
	match g:
		"cover": return "Cover " + ("open" if o else "closed")
		"breaker:ap":
			if not o and sys.ap.on: sys.engage(false, m.s, 0.0)
			return say2(n, o)
		"dumparm": return n + (" armed: open a dump valve to let fuel go" if o else " safe")
		"dump": return (n + " open: fuel streams out" if _all("dumparm") > 0 else n + " open, but the dump is not armed") if o else n + " closed"
		"dumpto": return "Fuel to keep %d%%" % roundi(part * 100)
		"pump":
			if dead("pump"): return "All fuel pumps off: above 20,000 ft the engines starve"
			return say2(n, o)
		"fuelshow": sd = "fuel"; return "Fuel %s kg" % sys.thousands(int(sys.tank.kg))
		"refuel": return n + (" open" if o else " closed")
		"hyd":
			if dead("hyd"): return "All hydraulic pumps off: the controls go stiff, gear and flaps stay"
			return say2(n, o)
		"apu":
			val.apu = o
			if o and apu < 0.05: _sound("jet-start", 0.10, 1.5)
			return "APU starting: power without the engines" if o else "APU off"
		"ext": return n + (" connected" if o and m.s.wheels_down > 0 else (" works only on the ground" if o else " off"))
		"rat": return n + (" out: power for the controls from the wind" if o else " in")
		"bleed", "pack":
			if dead(g): return "No fresh air: above 12,000 ft the cabin loses its pressure"
			return say2(n, o)
		"temp": return "Cabin %d°C" % roundi(lerpf(18, 28, part)) if w.k == "a" else say2("Warm air", o)
		"valve": return n + (" automatic" if o else " by hand")
		"pitot": return say2(n, o) + ("" if o else ". In icy cloud the speed will read wrong")
		"ice": return say2(n, o) + ("" if o or not dead("ice") else ". Keep out of icy cloud")
		"wiper": wipe = (wipe + 1) % 4; return "Wipers " + ["off", "slow", "middle", "fast"][wipe]
		"eec": return say2(n, o)
		"law": return n + (" normal" if o else " off: the stick goes straight to the wings")
		"sign", "smoke": _sound("chime", 0.5); return say2(n, o)
		"hush": hush = 90.0; return "Warnings quiet for a while"
		"evac":
			if o:
				for i in 5: m.sound._later(i * 0.45, func() -> void: _sound("altitude", 0.5, 1.4))
			return "Evacuation alarm" + (" sounds" if o else " off")
		"caution": hush = 20.0; air_low = minf(air_low, 0.0); _sound("click", 0.4); return n
		"firebell": _sound("altitude", 0.6, 0.8); return n + ": " + ("no fire, all is well" if not m.s.crashed else "fire bottles fired")
		"test":
			_sound("altitude", 0.5, 1.2); val.test = 2.5; return "Test: every lamp and the warning sound work"
		"autobrake":
			ab = int(round(part * 5)) if w.k == "a" else (ab + 1) % 6
			return "Autobrake " + ("off" if ab == 0 else ["", "1, gentle", "2", "3", "4", "full"][ab])
		"hook": return n + (" down" if o else " up")
		"altgear":
			if inp.gear < 0.5: keep.erase("gear"); m._tap("bGear")
			return "Emergency gear: the wheels fall by themselves"
		"eject":
			if str(w.get("prop", "")).contains("safety"): return "Ejection seat " + ("armed" if o else "safe")
			return "The pin is in. You don't leave a plane that flies"
		"starter": return sys.moved("start", 1.0, w, m.P, inp)
		"inlet": return n + (" moves by itself" if o else " held by hand")
		"chute":
			if m.s.wheels_down == 0: return "The brake parachute is for the runway"
			inp.chute = 0 if inp.chute else 1; return "Brake parachute " + ("out" if inp.chute else "let go")
		"dumpall": return "Fuel dump open: fuel streams out" if o else "Fuel dump closed"
		"parkb": m._tap("bPark"); return "Parking brake " + ("on" if m.parked else "off")
		"nosejob": return n + (" moves only while you stand" if m.s.wheels_down == 0 else ": use the button outside")
		"warn": return _warn(n)
		"volx": return n + " %d%%" % roundi(part * 100)
		"rwr": return say2(n, o)
		"guard": return n + (" open" if o else " closed")
		"reset": sys.battery = 1; sys.gen = 1; return "Electric power reset"
		"cat": return n + (" on" if o else " off")
		"steer": return say2(n, o)
		"ttrimY": tr_y = clampf(tr_y + 0.01 * dir, -0.2, 0.2); return n + " %d%% %s" % [absi(roundi(tr_y * 500)), "right" if tr_y > 0.001 else ("left" if tr_y < -0.001 else "")]
		"ttrimR": tr_r = clampf(tr_r + 0.01 * dir, -0.15, 0.15); return n + " %d%% %s" % [absi(roundi(tr_r * 660)), "right" if tr_r > 0.001 else ("left" if tr_r < -0.001 else "")]
		"flapstep":
			if m.P.get("autoFlap", false): return "The flaps move by themselves here"
			inp.flaps = (int(inp.flaps) + 1) % m.P.flaps.size(); return "Flaps %s" % str(m.P.flaps[int(inp.flaps)][0] if m.P.flaps[int(inp.flaps)] is Array else int(inp.flaps))
		"master": return "Weapons " + ("armed" if armed() else "safe")
		"fire":
			if m.arms.T == null: return "Lock a target first"
			m.arms.shoot(); return "Away"
		"flare":
			if m.s.wheels_down > 0: return "Flares work in the air"
			m.arms.flare(); return "Flares"
		"jett":
			if Time.get_ticks_msec() - int(twice.get("jett", -9999)) > 2500: twice.jett = Time.get_ticks_msec(); return "Press again to drop everything"
			m.arms.left = 0; return "Everything dropped"
		"bay": m.arms._doors(not m.arms.open); return "Weapon bay " + ("open" if m.arms.open else "closed")
		"target": m.arms.press("bLock"); return "Targets"
		"hudv": flags.hudv = (flags.hudv + 1) % 3; return "HUD speed: " + ["airspeed", "true speed", "ground speed"][flags.hudv]
		"huda": flags.huda = (flags.huda + 1) % 2; return "HUD height: " + ["above the sea", "above the ground"][flags.huda]
		"hudp": flags.hudp = not flags.hudp; return say2(n, flags.hudp)
		"huds": flags.huds = not flags.huds; return say2(n, flags.huds)
		"hudb": hudb = lerpf(0.25, 1.5, part) if w.k == "a" else 1.0; return "HUD brightness %d%%" % roundi(hudb * 100)
		"squawk0", "squawk1", "squawk2", "squawk3": var i := int(g.right(1)); sq[i] = posmod(sq[i] + int(signf(dir)), 8); return "Transponder code %d%d%d%d" % sq
		"ident": return "Ident: your dot blinks on the tower's screen"
		"xpdr": val.xp = (int(val.get("xp", 2)) + 1) % 3; return "Transponder " + ["standby", "on", "on, with height"][val.xp]
		"swap": var i := _box(w); var t: float = com[i]; com[i] = stby[i]; stby[i] = t; return "Radio %d on %.2f, next %.2f" % [i + 1, com[i], stby[i]]
		"tuneM", "tuneK": var i := _box(w); stby[i] = 118.0 + fposmod(stby[i] - 118.0 + (1.0 if g == "tuneM" else 0.05) * (dir if dir != 0 else 1.0), 19.0); return "Radio %d: next %.2f" % [i + 1, stby[i]]
		"vol": vol = (part if w.k == "a" else fposmod(vol + 0.25, 1.25)); _radio(); return "Radio volume %d%%" % roundi(vol * 100)
		"radio": _radio(); return say2(n, o)
		"course": return "Course %03d°" % (roundi(v) % 360)
		"navmode": return n + " " + str(1 + int(part * 3) if w.k == "a" else ("B" if o else "A"))
		"std": baro = 29.92; flags["hpa"] = not flags.get("hpa", false); return "Altimeter " + _baro()
		"baro": baro = clampf(baro + 0.01 * dir, 28.0, 31.0); w.to = clampf(baro, float(w.get("lo", 28.0)), float(w.get("hi", 31.0))) if w.k == "a" else w.to; return "Altimeter " + _baro()
		"mins": mins = clampf(mins + (-50.0 if str(w.label).contains("dec") else 50.0), 0, 1000); return "Minimums %d ft" % int(mins)
		"metres", "fpv", "mach", "arc": flags[g] = not flags[g]; return say2(n, flags[g]) if g != "arc" else "Map: " + ("the half ahead" if flags.arc else "all round")
		"fd", "nd:terr", "nd:arpt", "nd:wpt", "nd:traf", "nd:wx", "nd:sta", "nd:ls": return say2(n, o)
		"range": return sys.moved("range", v, w, m.P, inp)
		"sdnext": sd = SD[posmod(SD.find(sd) + (-1 if str(w.label).contains("up") else 1), SD.size())]; return "Page: " + (sd if sd != "" else "all systems")
		"clb":
			if m.s.wheels_down > 0: return "Climb power works in the air"
			inp.throttle = 0.92; return "Climb power"
		"bank": m.nav.bank_max = {25.0: 15.0, 15.0: 10.0}.get(m.nav.bank_max, 25.0); return "Bank limit %d°" % int(m.nav.bank_max)
		"key:C": typed = ""; return "Cleared"
		"key:+", "key:-": m._tap("bMap"); return "Pick a place on the map"
		"key": typed = (typed + _digit(w)).right(5); return typed
		"key:E":
			if typed == "": return "Type a heading or a height first"
			var x := int(typed); var short := typed.length() <= 3; typed = ""; sys.ap["tHdg" if short else "tAlt"] = float(x % 360) if short else clampf(x, 500, sys.top_of(m.P)); return "Heading %03d°" % (x % 360) if short else "Altitude %s ft" % sys.thousands(x)
		"mfd": return screen(w, dir)
		"flood": sys.flood = part if w.k == "a" else (0.8 if o else 0.2); return "Flood light %d%%" % roundi(sys.flood * 100)
		"panell": sys.panel = part if w.k == "a" else (0.8 if o else 0.3); return "Panel light %d%%" % roundi(sys.panel * 100)
		"extl":
			var b := 1 if o else 0; var pr := str(w.prop)
			if pr.contains("nose") or pr.contains("rwy"): sys.L.taxi = b; return say2("Taxi lights", o)
			for q in (["nav", "beacon", "strobe", "logo"] if pr.contains("master") else ["logo"]): sys.L[q] = b
			return say2("Outside lights", o)
		"throttle": inp.throttle = part; return "Power %d%%" % roundi(part * 100)
		"primer": return "Primer: a little fuel for a cold engine"
		"timer":
			if t0 < 0: t0 = m.s.t; return "Timer started"
			var q: float = m.s.t - t0; t0 = -1; return "Timer %d:%02d" % [int(q) / 60, int(q) % 60]
		"oxy": _sound("step-grass0", 0.1); return say2(n, o)
		"door", "window", "box": _sound("door-open" if o else "door-shut", 0.35); return n + (" open" if o else " closed")
		"seat", "tray", "blind", "yoke": return n + (" out" if o else " away")
	if g.begins_with("sd:"): sd = "" if sd == g.substr(3) else g.substr(3); return n if sd != "" else "All systems"
	if g.begins_with("breaker"): return say2(n, o)
	return say2(n, o)
func _warn(n: String) -> String:      # a warning plate pushed in: how is that thing?
	var t := n.to_upper(); var s = m.s; var bad := ""
	if t.contains("FUEL"): bad = "%d%% left" % roundi(m.sys.tank.kg / m.sys.full(m.P) * 100)
	elif t.contains("HYD") and dead("hyd"): bad = "no pressure"
	elif t.contains("GEN") and (not m.sys.gen or m.sys.run < 0.4): bad = "gives no power"
	elif t.contains("ICE") and iced > 0.1: bad = "ice on the wings"
	elif t.contains("CHUTE"): bad = "out" if s.chute > 0 else "packed"
	elif t.contains("OIL") and m.sys.run < 0.3: bad = "no pressure, the engine stands"
	return n.to_lower().capitalize() + ": " + (bad if bad != "" else "all is well")
func _digit(w: Dictionary) -> String:
	if w.has("digit"): return str(w.digit)
	var r := RegEx.create_from_string("(\\d+)").search(str(w.prop).get_slice("/", str(w.prop).get_slice_count("/") - 1)); return r.get_string(1).right(1) if r != null else "0"
func _box(w: Dictionary) -> int: return 1 if (str(w.prop) + str(w.label)).contains("2") or (str(w.prop)).contains("comm[1]") else 0
func _baro() -> String: return "%d hPa" % roundi(baro * 33.8639) if flags.get("hpa", false) else "%.2f in" % baro
func armed() -> bool: return not has.has("master") or _all("master") > 0
func _radio() -> void:
	var i := AudioServer.get_bus_index("Say")
	if i >= 0: AudioServer.set_bus_volume_db(i, linear_to_db(maxf(0.0001, vol * (0.0 if dead("radio") or cut("radio") else 1.0))))
## the button sits beside a screen: that screen shows its next page
func screen(w: Dictionary, _dir := 1.0) -> String:
	var at: Vector3 = w.at; var best = null; var bd := 9.0
	for s in m.pit.glass: var d: float = at.distance_to(s.at) - s.r; if d < bd and not s.sc.hud: bd = d; best = s
	if best == null: return "Screen"
	var c = best.sc.c; var n := ""; var i := -1
	if str(best.sc.page).begins_with("wide"):      # one glass as wide as the panel: each half has its own page
		var h := 1 if at.x > best.at.x else 0; i = PAGES.find(c.half[h] if c.half.size() else (["pfd", "eng"] if best.sc.page == "wideL" else ["nd", "sys"])[h])
		if c.half.is_empty(): c.half = ["pfd", "eng"] if best.sc.page == "wideL" else ["nd", "sys"]
		n = PAGES[(i + 1) % PAGES.size()]; c.half[h] = n
	else: n = PAGES[(PAGES.find(c.page) + 1) % PAGES.size()]; c.page = n
	best.sc.last = -9.0; return "Screen: " + PAGE_NAMES[n]
## once a step of the flight, after the hands and the autopilot have decided what they want
func step(dt: float) -> void:
	hush = maxf(0.0, hush - dt); val.test = maxf(0.0, float(val.get("test", 0.0)) - dt); apu = move_toward(apu, 1.0 if val.get("apu", false) else 0.0, dt / 14.0); var s = m.s; var inp: Dictionary = m.inp; var sys = m.sys; var air: bool = s.wheels_down == 0
	sys.extra = apu > 0.95 or (not air and _all("ext") > 0 if has.has("ext") else false)
	if m.pit == null: return
	inp.yaw = clampf(inp.yaw + tr_y, -1, 1); inp.roll = clampf(inp.roll + tr_r, -1, 1)
	var soft: bool = dead("hyd") and not (has.has("rat") and _all("rat") > 0)
	if soft: inp.pitch *= 0.45; inp.roll *= 0.4; inp.yaw *= 0.4
	for q in [["gear", soft], ["flaps", soft or cut("flaps")]]:      # no pressure, no current: they stay where they are
		if q[1]:
			if not keep.has(q[0]): keep[q[0]] = inp[q[0]]
			elif inp[q[0]] != keep[q[0]]: inp[q[0]] = keep[q[0]]; m.say("Nothing moves it: switch the pumps on" if soft else "The flap breaker is out")
		else: keep.erase(q[0])
	for q in ["beacon", "nav", "strobe", "land"]: if sys.L[q] and cut(q): sys.L[q] = 0
	sys.starve = dead("pump") and s.p[1] * FT > 20000
	var flow := 45.0 * _all("dump") if _all("dumparm") > 0 else (30.0 if _all("dumpall") > 0 else 0.0)
	if flow > 0 and sys.tank.kg > sys.full(m.P) * 0.08: sys.tank.kg -= flow * dt; dumped = 1.0
	else: dumped = 0.0
	# ice grows in cold cloud where nothing keeps it off
	var cold := _in_cold(); iced = clampf(iced + dt * (0.012 if cold and (dead("ice")) else -0.03), 0, 1)
	if iced > 0.02: s.up *= 1.0 - 0.14 * iced
	if iced > 0.3 and not val.get("iced", false): val.iced = true; m.say("Ice on the wings: switch the ice protection on", 5)
	if iced < 0.1: val.iced = false
	if cold and (dead("pitot") or cut("pitot")): frozen = s.ias if frozen < 0 else frozen + (s.ias * (0.55 + 0.1 * sin(s.t * 0.3)) - frozen) * dt * 0.05
	else: frozen = -1.0
	# no fresh air up high: the cabin climbs
	if m.P.kind != "prop" and air and (dead("pack") or dead("bleed")) and s.p[1] * FT > 12000: air_low += dt
	else: air_low = maxf(0.0, air_low - dt * 3)
	horn_t -= dt
	if air_low > 25 and horn_t < 0 and hush <= 0: horn_t = 2.2; _sound("altitude", 0.6, 0.75); m.say("Cabin pressure: packs on, or come down to 10,000 ft", 3)
	# autobrake: after the touch, until you push the power or brake yourself
	if was_air and not air: rolling = ab > 0
	if rolling:
		if inp.throttle > 0.3 or inp.pedal > 0.55 * ab / 5.0 + 0.5 or Vector2(s.v[0], s.v[2]).length() < 4: rolling = false
		elif s.wheels_down > 1: inp.pedal = maxf(inp.pedal, 0.12 + 0.16 * ab)
	was_air = air; var agl: float = (s.p[1] - World.height(s.p[0], s.p[2])) * FT
	if air and mins > 0 and was_agl > mins and agl <= mins and s.v[1] < -1 and inp.gear > 0.5: m.say("Minimums", 2)
	was_agl = agl
## what the screens must know: laid over what the plane really does
func seen(d: Dictionary) -> Dictionary:
	var o := {"sd": sd, "fd": _nd("fd"), "nd": {"terr": _nd("nd:terr"), "arpt": _nd("nd:arpt"), "wpt": _nd("nd:wpt"), "traf": _nd("nd:traf"), "wx": has.has("nd:wx") and _nd("nd:wx"), "sta": _nd("nd:sta")}, "arc": flags.arc, "typed": typed, "fpv": flags.fpv, "metres": flags.metres, "as_mach": flags.mach, "baro": _baro(), "hud": flags, "test": float(val.get("test", 0.0)) > 0, "com": com}
	if absf(baro - 29.92) > 0.004: o["alt"] = d.alt + (baro - 29.92) * 1000
	if frozen >= 0: o["speed"] = frozen * KT
	if not _nd("nd:ls"): o["ils"] = null
	o["tas"] = m.s.ias * KT / sqrt(maxf(0.05, Phys.air(m.s.p[1])[1])); var tr := []
	if o.nd.traf:
		for id in m.friends.others: var g = m.friends.others[id].model; if g != null and g.visible: tr.append([g.position.x, g.position.z, g.position.y])
	o["traffic"] = tr; o["rain"] = m.weather.fall_now; o["bar"] = [clampf(wrapf(m.sys.ap.tHdg - d.heading, -180, 180) * 0.9 - d.bank, -30, 30), clampf((m.sys.ap.tAlt - d.alt) / 250.0, -10, 10) - clampf(d.vs / 250.0, -10, 10)] if m.sys.ap.on else []
	if sd != "": o["rows"] = rows(d)
	return o
func _nd(g: String) -> bool: return not has.has(g) or _any(g)
func _any(g: String) -> bool:
	return cnt.get(g, 0) > 0
func _c(g: String) -> Array: var n: int = has.get(g, 0); var a := _all(g) if n else 0; return ["%d of %d on" % [a, n] if n else "on", n > 0 and a == 0]
## the pages of the systems screen: [title, rows of [name, value, is it a worry]]
func rows(d: Dictionary) -> Array:
	var sys = m.sys; var s = m.s
	var r := func(n: String, g: String) -> Array: return [n] + _c(g)
	match sd:
		"eng": return ["ENGINES", [["N1", "%.1f %%" % d.n1, d.n1 > 101], ["EGT", "%d °C" % roundi(d.egt), d.egt > 920], ["FUEL FLOW", "%d kg/h" % roundi(d.flow), false], ["STATE", sys.text(m.P).to_upper(), sys.run < 0.9], r.call("COMPUTERS", "eec"), ["ICE", "%d %%" % roundi(iced * 100), iced > 0.2]]]
		"elec": return ["ELECTRIC", [["BATTERY", "ON" if sys.battery else "OFF", not sys.battery], ["GENERATORS", ("ON" if sys.run > 0.4 else "NO ENGINE") if sys.gen else "OFF", not sys.gen or sys.run < 0.4], ["APU", "%d %%" % roundi(apu * 100), false], r.call("GROUND POWER", "ext"), r.call("BUSES", "elec"), ["SCREENS", "POWERED" if sys.power() else "DARK", false]]]
		"hyd": return ["HYDRAULIC", [r.call("PUMPS", "hyd"), ["PRESSURE", "0 psi" if dead("hyd") else "%d psi" % (3000 + roundi(absf(m.inp.pitch) * -180)), dead("hyd")], ["CONTROLS", "STIFF" if dead("hyd") else "NORMAL", dead("hyd")], ["GEAR", "DOWN" if s.gear > 0.98 else ("UP" if s.gear < 0.02 else "MOVING"), false], ["FLAPS", "%d %%" % roundi(s.flap * 100), false]]]
		"fuel": return ["FUEL", [["IN THE TANKS", sys.thousands(int(sys.tank.kg)) + " kg", d.low], ["FULL", "%d %%" % roundi(sys.tank.kg / sys.full(m.P) * 100), false], r.call("PUMPS", "pump"), r.call("CROSSFEED", "xfeed"), ["DUMP", "OPEN" if dumped > 0 else "SHUT", dumped > 0], ["LASTS", "%d min" % roundi(sys.tank.kg / maxf(60.0, d.flow) * 60), d.low]]]
		"air": return ["AIR", [r.call("ENGINE AIR", "bleed"), r.call("PACKS", "pack"), ["CABIN HEIGHT", "%d ft" % roundi(minf(d.alt, 1000 + maxf(0, d.alt) * 0.17 + maxf(0.0, air_low) * 300) / 100) + "00 ft".left(0), air_low > 20], ["OUTSIDE", "%d °C" % roundi(maxf(-56.5, 15 - s.p[1] * 0.0065)), false], r.call("ICE PROTECTION", "ice"), r.call("WINDOW HEAT", "glassheat")]]
		"door": return ["DOORS", [["CABIN DOORS", "SHUT", false], ["CARGO", "SHUT", false], ["COCKPIT DOOR", "OPEN" if _all("door") > 0 else "SHUT", false], ["SEAT BELTS", "ON" if _all("sign") > 0 else "OFF", false]]]
		"gear": return ["WHEELS", [["GEAR", "DOWN" if s.gear > 0.98 else ("UP" if s.gear < 0.02 else "MOVING"), s.gear > 0.02 and s.gear < 0.98], ["BRAKES", "PARKED" if m.inp.brake > 0.5 else ("%d %%" % roundi(m.inp.pedal * 100)), m.inp.brake > 0.5], ["AUTOBRAKE", "OFF" if ab == 0 else str(ab), false], ["ON THE GROUND", "%d WHEELS" % s.wheels_down, false], ["GROUND SPEED", "%d kt" % roundi(d.gs), false]]]
		"ctl": return ["CONTROLS", [["ELEVATOR", "%+d %%" % roundi(m.inp.pitch * 100), false], ["AILERONS", "%+d %%" % roundi(m.inp.roll * 100), false], ["RUDDER", "%+d %%" % roundi(m.inp.yaw * 100), false], ["SPOILERS", "%d %%" % roundi(s.spoil * 100), false], ["FLAPS", "%d %%" % roundi(s.flap * 100), false], ["COMPUTERS", "NORMAL" if not dead("law") else "OFF", dead("law")]]]
		"apu": return ["APU", [["SPEED", "%d %%" % roundi(apu * 100), false], ["GIVES POWER", "YES" if apu > 0.95 else "NO", false], r.call("GENERATOR", "apugen")]]
		"stat":
			var w: Array = []
			for q in [["hyd", "NO HYDRAULIC PRESSURE"], ["pump", "FUEL PUMPS OFF"], ["pack", "NO FRESH AIR"], ["bleed", "NO ENGINE AIR"], ["pitot", "SPEED PROBES COLD"], ["ice", "NO ICE PROTECTION"], ["law", "FLIGHT COMPUTERS OFF"]]: if dead(q[0]): w.append([q[1], "", true])
			if d.low: w.append(["FUEL LOW", "", true])
			return ["STATUS", w if w.size() else [["EVERYTHING WORKS", "", false], ["RADIO 1", "%.2f" % com[0], false], ["TRANSPONDER", "%d%d%d%d" % sq, false], ["ALTIMETER", _baro(), false]]]
		"list": var i: Dictionary = m.inp; return ["CHECKLIST", [["BEFORE TAKE-OFF", "", false], ["FLAPS", "SET" if i.flaps > 0 else "NOT SET", i.flaps <= 0], ["SPEED BRAKE", "IN" if i.spoilers <= 0 else "OUT", i.spoilers > 0], ["ENGINES", sys.text(m.P).to_upper(), sys.run < 0.97], ["PARK BRAKE", "OFF" if i.brake < 0.5 else "ON", i.brake > 0.5], ["LANDING LIGHTS", "ON" if sys.L.land else "OFF", not sys.L.land]]]
	return ["SYSTEMS", []]

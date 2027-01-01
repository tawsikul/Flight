extends Node
## Real recordings, mixed live from what the plane is doing (audio.js). Every loop was cut so that its end runs into its beginning.
const LOOPS := ["prop-idle", "prop", "horn", "roll", "wind", "jet-idle", "jet-roar", "jet-deep", "burner", "in-jet", "in-burner", "in-whine", "fan", "fan-roar", "gear", "flaps", "rumble", "buffet", "rain", "rain-glass", "grass", "gyro", "breath", "outside", "brake", "vents", "xwb", "xwb-fan", "b77-roar", "b77-fan", "b77-rev"]
# what makes each engine sound like itself. roar, fan: how fast the recording runs. deep, air: how much of the low end and of the hiss. own: its own recording. saw: the growl of a big fan at high power
const KIND := {
	"b77w": {"fan": 0.86, "roar": 0.80, "deep": 1.25, "saw": [40.5, 1.0], "own": ["b77-fan", "b77-roar"]}, "a388": {"fan": 1.0, "roar": 1.0, "deep": 1.0, "saw": [47.0, 0.30]}, "a359": {"fan": 1.04, "roar": 0.96, "deep": 0.9, "saw": [44.5, 0.45], "own": ["xwb-fan", "xwb"]},
	"b2": {"fan": 0.62, "roar": 1.05, "deep": 1.25, "saw": [38.0, 0.06]}, "f16": {"jet": 1.10, "deep": 0.80, "roar": 1.05}, "f22": {"jet": 0.93, "deep": 1.25, "roar": 1.0}, "f35": {"jet": 0.82, "deep": 1.45, "roar": 0.95}, "b789": {"fan": 1.10, "roar": 0.84, "deep": 1.0, "saw": [42.0, 0.55], "own": ["xwb-fan", "xwb"]},
	"a225": {"fan": 0.90, "roar": 1.15, "deep": 1.35, "saw": [43.0, 0.9]}, "conc": {"fan": 0.55, "roar": 1.35, "deep": 1.6, "saw": [38.0, 0.0]}, "sr71": {"jet": 0.74, "deep": 1.5, "roar": 1.1}, "mig29": {"jet": 1.18, "deep": 1.0, "roar": 1.12}, "su35": {"jet": 1.0, "deep": 1.3, "roar": 1.1}}
const LEAD := {"boom": 1.56}      # quiet seconds before the bang in a recording
const VOICE := {"airliner": [["fan-roar", 0.95, 0.72], ["fan", 0.55, 0.66]], "fighter": [["jet-roar", 1.05, 0.82], ["jet-deep", 0.75, 0.86]], "prop": [["prop", 0.75, 0.78]]}
var L := {}; var want := {}; var S := {}; var was := {"burn": 0.0, "mach": 0.0, "crash": "", "gear": 1.0, "flap": 0.0, "t": 0.0, "go": 0.0, "nose": 0}; var ring := 0.0; var effort := 0.0; var shower := 0.0; var pals := {}; var pool: Array = []; var log: Array = []
var low: AudioEffectLowPassFilter; var cut := 17000.0; var saw: Array = []; var saw_v := 0.0; var saw_f := 40.0; var saw_low: AudioEffectLowPassFilter; var VT := {}; var talk: AudioStreamPlayer; var talk_end := 0.0; var clock := 0.0; var words: Array = []; var inside_ := true; var duck := 1.0; var ducked := false; var muted := false
static func _sm(a: float, b: float, x: float) -> float: var t := clampf((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
static func _bus(name: String, to: String) -> int:
	var i := AudioServer.get_bus_index(name)
	if i < 0: i = AudioServer.bus_count; AudioServer.add_bus(i); AudioServer.set_bus_name(i, name); AudioServer.set_bus_send(i, to)
	return i
static func _fx(bus: int, e: AudioEffect) -> AudioEffect: 
	for k in AudioServer.get_bus_effect_count(bus): if AudioServer.get_bus_effect(bus, k).get_class() == e.get_class(): return AudioServer.get_bus_effect(bus, k)
	AudioServer.add_bus_effect(bus, e); return e
func _ready() -> void:
	var mix := _bus("Mix", "Master"); var c := AudioEffectCompressor.new(); c.threshold = -12; c.ratio = 6; _fx(mix, c); var ear := _bus("Ear", "Mix"); low = _fx(ear, AudioEffectLowPassFilter.new()); low.cutoff_hz = 17000
	var g := _bus("Growl", "Ear"); saw_low = _fx(g, AudioEffectLowPassFilter.new()); saw_low.cutoff_hz = 1700
	for i in 3: var b := _bus("Pal%d" % i, "Ear"); _fx(b, AudioEffectLowPassFilter.new()); _fx(b, AudioEffectPanner.new())
	var bl := _bus("Bang", "Mix"); _fx(bl, AudioEffectLowPassFilter.new()); _fx(bl, AudioEffectPanner.new())
	for n in LOOPS: var p := AudioStreamPlayer.new(); var st: AudioStreamOggVorbis = load("res://snd/%s.ogg" % n); st.loop = true; p.stream = st; p.bus = "Ear"; add_child(p); L[n] = [p, 0.0, 1.0]
	for i in 14: var p := AudioStreamPlayer.new(); p.bus = "Ear"; add_child(p); pool.append(p)
	talk = AudioStreamPlayer.new(); talk.stream = load("res://snd/voice.mp3"); add_child(talk); var f := FileAccess.open("res://data/voice.json", FileAccess.READ); VT = JSON.parse_string(f.get_as_text()) if f != null else {}
	# the growl: many overtones of the turning fan, no two equally loud, from two engines that never turn at quite the same speed
	var N := 2048; var d := PackedByteArray(); d.resize(N * 2); var v := PackedFloat32Array(); v.resize(N); var top := 0.0
	for k in range(2, 64): var h := fposmod(absf(sin(k * 91.7 + 3.1) * 43758.5), 1.0); var a := (0.25 + 0.75 * h * h) * exp(-pow((k - 17) / 17.0, 2)); for i in N: v[i] += a * sin(TAU * k * i / N)
	for i in N: top = maxf(top, absf(v[i]))
	for i in N: d.encode_s16(i * 2, int(v[i] / top * 32000))
	for i in 2: var w := AudioStreamWAV.new(); w.format = AudioStreamWAV.FORMAT_16_BITS; w.mix_rate = 44100; w.data = d; w.loop_mode = AudioStreamWAV.LOOP_FORWARD; w.loop_end = N; var p := AudioStreamPlayer.new(); p.stream = w; p.bus = "Growl"; add_child(p); saw.append(p)
func _loop(n: String, vol: float, rate := 1.0) -> void: want[n] = [maxf(0.0, vol), clampf(rate, 0.3, 3)]
func shot(n: String, vol := 1.0, rate := 1.0, bus := "Ear") -> void:
	if vol < 0.004 or muted: return
	if not S.has(n): S[n] = load("res://snd/%s.mp3" % n)
	log.append(n)
	if log.size() > 60: log.pop_front()
	var p: AudioStreamPlayer = null
	for q in pool: if not q.playing: p = q; break
	if p == null: return
	p.stream = S[n]; p.bus = bus; p.volume_db = linear_to_db(vol); p.pitch_scale = clampf(rate, 0.3, 3); p.play(LEAD.get(n, 0.0))
func _later(sec: float, f: Callable) -> void: get_tree().create_timer(sec).timeout.connect(f)
## the double bang of a plane faster than sound: nose and tail, a hand's breadth apart, then the sky rolls after it. The further away, the duller
func blast(vol: float, pan: float, bright: float, gap: float) -> void:
	var b := AudioServer.get_bus_index("Bang"); AudioServer.get_bus_effect(b, 0).cutoff_hz = clampf(bright, 160, 18000); AudioServer.get_bus_effect(b, 1).pan = clampf(pan, -1, 1)
	shot("boom", 1.15 * vol, 1.30, "Bang"); _later(gap, shot.bind("boom", 1.05 * vol, 1.16, "Bang")); _later(gap + 0.12, shot.bind("thunder1", 0.42 * vol, 0.72, "Bang"))
	if bright > 6000: shot("crash", 0.35 * vol, 1.5, "Bang"); _later(gap, shot.bind("crash", 0.30 * vol, 1.3, "Bang"))
func gust(k: float) -> void:      # air that rushes past the ears
	var p := AudioStreamPlayer.new(); p.stream = L.wind[0].stream; p.bus = "Ear"; p.volume_db = -60; p.pitch_scale = 1.35; add_child(p); p.play(); var t := create_tween(); t.tween_property(p, "volume_db", linear_to_db(minf(1, k * 1.1)), 0.07); t.tween_interval(0.15); t.tween_property(p, "volume_db", -45.0, 1.9); t.tween_callback(p.queue_free); create_tween().tween_property(p, "pitch_scale", 0.65, 1.8)
## planes of friends: heard from where they were when the sound left them, higher as they come and lower as they go. list: [{id, P, d, rate, pan, thr, burn}]
func others(list: Array, damp: float, dt: float) -> void:
	var W: Array = []
	for o in list: var v: float = minf(1.3, 34 / maxf(o.d, 14)) * (0.16 + 0.84 * pow(o.thr, 1.3) + 0.6 * o.burn) * (0.45 if o.P.kind == "prop" else 1.0); if v > 0.004: W.append([v, o])
	W.sort_custom(func(a, b) -> bool: return a[0] > b[0]); W = W.slice(0, 3); var live := {}
	for w in W: live[w[1].id] = w
	for id in pals.keys():
		if not live.has(id) or pals[id].kind != live[id][1].P.kind: for q in pals[id].src: q[0].queue_free()
		else: continue
		pals.erase(id)
	for id in live:
		var o: Dictionary = live[id][1]; var v: float = live[id][0]
		if not pals.has(id):
			var used := pals.values().map(func(q) -> int: return q.bus); var b := 0
			while used.has(b): b += 1
			var src: Array = []
			for q in VOICE.get(o.P.kind, VOICE.airliner): var p := AudioStreamPlayer.new(); p.stream = L[q[0]][0].stream; p.bus = "Pal%d" % b; p.volume_db = -60; add_child(p); p.play(randf()); src.append([p, q[1], q[2], 0.0])
			pals[id] = {"kind": o.P.kind, "bus": b, "src": src, "cut": 8000.0, "pan": 0.0}
		var V: Dictionary = pals[id]; var k := 1 - exp(-dt / 0.06)
		for q in V.src: q[3] += (v * q[1] * damp - q[3]) * k; q[0].volume_db = linear_to_db(maxf(q[3], 0.0005)); q[0].pitch_scale = clampf(q[2] * (0.8 + 0.4 * o.thr) * o.rate, 0.3, 3)
		var bi := AudioServer.get_bus_index("Pal%d" % V.bus); V.cut += (400 + 15000 * exp(-o.d / 1500.0) - V.cut) * k; V.pan += (o.pan - V.pan) * k; AudioServer.get_bus_effect(bi, 0).cutoff_hz = V.cut; AudioServer.get_bus_effect(bi, 1).pan = V.pan
## one word of the cockpit voice; words wait for each other
func voice(n: String) -> void:
	if not VT.has(n) or muted: return
	if words.size() < 2: words.append(n)
func _words() -> void:
	if talk.playing and clock >= talk_end: talk.stop()
	if words.is_empty() or clock < talk_end + 0.05: return
	var q: Array = VT[words.pop_front()]; talk.volume_db = 0.0 if inside_ else -5.0; talk.play(q[0]); talk_end = clock + q[1]
func rain(k: float, inside: bool) -> void: var b := 0.8 if shower > 0 else 0.0; _loop("rain", maxf(k, b) * (0.35 if inside else 0.8)); _loop("rain-glass", maxf(k, b) * 0.75 if inside else 0.0)

## inside: sitting in the cockpit. side: -1 = camera ahead of the plane, 1 = behind it. dist: metres to the camera. X: the rest
func update(s, P: Dictionary, inside: bool, side: float, dist: float, dt: float, X: Dictionary) -> void:
	clock += dt; _words(); var quiet: float = 0.0 if s.crashed != "" else X.live; var sp: float = s.ias; var place: int = X.get("place", 0); var near := 1.0 if inside else clampf(30 / maxf(dist, 12), 0.15, 1.3) * (0.6 if place == 3 else 1.0); var k: float = quiet * near * (1 - X.get("hush", 0.0)); var thr: float = maxf(s.thr, s.rev * 0.78); inside_ = inside; var K: Dictionary = KIND.get(P.id, {}); var cab := place == 2; var room := place == 3
	ring *= exp(-dt * 0.75); if ring < 0.01: ring = 0
	var to := (2700.0 if cab else (850.0 if room else (3800.0 if inside else 17000.0))) * pow(0.025, ring); cut += (to - cut) * (1 - exp(-dt / (0.02 if ring > 0.6 else 0.15))); low.cutoff_hz = clampf(cut, 60, 18000); was.t += dt
	var prop: bool = P.kind == "prop"; var air: bool = P.kind == "airliner"; var ft: bool = P.kind == "fighter"; var behind := 0.55 + 0.45 * (side * 0.5 + 0.5); var ahead := 0.55 + 0.45 * (0.5 - side * 0.5)
	# the engine's own sound: gone when it is off, and it sinks away or winds up while it stops or starts
	var run: float = X.run; var E := 0.0 if run < 0.03 else _sm(0.03, 0.75, run); var W := 0.45 + 0.55 * run; var jet: float = K.get("jet", 1.0); var deep: float = K.get("deep", 1.0); var roar: float = K.get("roar", 1.0)
	_loop("prop-idle", k * E * (1 - _sm(0.12, 0.45, thr)) * 0.46 if prop else 0.0, (0.85 + thr * 0.7) * W); _loop("prop", k * E * _sm(0.08, 0.4, thr) * (0.34 + 0.86 * thr) if prop else 0.0, (0.62 + thr * 0.42 + sp * 0.0012) * W)
	var b: float = s.burner if ft or P.get("reheat", false) else 0.0; var out := ft and not inside
	_loop("jet-idle", k * E * 0.50 * ahead * (1 - 0.25 * thr) if out else 0.0, (0.92 + thr * 0.55) * W * jet); _loop("jet-roar", k * E * _sm(0.06, 0.9, thr) * behind * 0.95 * roar if out else 0.0, (0.75 + thr * 0.4) * W * jet); _loop("jet-deep", k * E * thr * thr * behind * 0.7 * deep if out else 0.0, (0.8 + thr * 0.35) * W * jet)
	_loop("burner", k * E * _sm(0, 0.3, b) * behind * 1.15 if not inside else 0.0, (0.96 + 0.06 * b) * (0.5 + jet * 0.5)); _loop("in-jet", quiet * E * (0.26 + 0.52 * pow(thr, 1.3)) if ft and inside else 0.0, (0.85 + thr * 0.35) * W * jet); _loop("in-whine", quiet * E * 0.12 * (0.4 + thr) if ft and inside else 0.0, (0.7 + thr * 0.5) * W); _loop("in-burner", quiet * E * _sm(0, 0.3, b) * 0.8 if inside else 0.0)
	# airliners. In front of the engines you hear the fan, behind them the roar. Up in the cockpit both are far away, and full power is still clearly heard
	var fwd: float = X.get("fwd", 0.0) if cab else (0.75 if inside else -side); var front := 0.5 + 0.5 * fwd; var rear := 0.5 - 0.5 * fwd; var own: Array = K.get("own", []); var has := 0.0 if own.is_empty() else 1.0; var rv := _sm(0.08, 0.7, s.rev) if air else 0.0
	var fan_v := k * E * (0.10 + 0.24 * front if cab else (0.16 if inside else 0.32 + 0.46 * front)) * (0.42 + 0.58 * thr) if air else 0.0; var roar_v := k * E * (0.24 + 0.46 * rear if cab else (0.40 if inside else 0.50 + 0.55 * rear)) * (0.12 + 0.88 * pow(thr, 1.35)) if air else 0.0
	_loop("fan", fan_v * (1 - has * 0.75), (0.55 + thr * 0.6) * W * K.get("fan", 1.0)); _loop("xwb-fan", fan_v * 0.85 if own.has("xwb-fan") else 0.0, (0.62 + thr * 0.55) * W); _loop("b77-fan", fan_v * 0.95 if own.has("b77-fan") else 0.0, (0.58 + thr * 0.52) * W); _loop("fan-roar", roar_v * (1 - has * 0.7) * (0.7 + 0.3 * deep), (0.7 + thr * 0.45) * W * roar); _loop("xwb", roar_v * 0.95 if own.has("xwb") else 0.0, (0.72 + thr * 0.42) * W); _loop("b77-roar", roar_v * 1.05 if own.has("b77-roar") else 0.0, (0.70 + thr * 0.44) * W)
	_loop("b77-rev", rv * k * E * (0.42 if cab else (0.30 if inside else 0.75)), (0.82 + 0.25 * thr) * roar / (0.8 if own.has("b77-roar") else 1.0))      # the doors in the engines open and throw the air forward
	var Q: Array = K.get("saw", [40.0, 0.0]); _growl(Q[0] * (0.22 + 0.80 * thr), k * E * Q[1] * _sm(0.66, 0.95, thr) * (0.030 + 0.075 * front if cab else (0.045 if inside else 0.05 + 0.12 * front)) if air else 0.0, -fwd, dt)
	var roll := Vector2(s.v[0], s.v[2]).length(); var dn: bool = s.wheels_down > 0; var nr := 1.0 if inside else near; var paved: bool = X.paved
	_loop("wind", quiet * (0.42 if cab else (0.55 if inside else 0.28)) * pow(_sm(20, 250, sp), 1.25) * (1 + 0.5 * s.spoil + (0.0 if P.fixedGear else 0.35 * s.gear)), 0.75 + sp / 420); _loop("grass", quiet * _sm(0.6, 22, roll) * 0.9 * nr if dn and not paved else 0.0, 0.7 + roll / 60); _loop("roll", quiet * _sm(1, 55, roll) * (0.42 + 0.3 * minf(1, X.get("deck", 1.0))) * nr if dn and paved else 0.0, 0.6 + roll / 80)
	_loop("horn", quiet * 0.4 if prop and not dn and s.alpha_k > 0.86 else 0.0); _loop("buffet", quiet * 0.7 * _sm(0.1, 0.6, s.stall) if not prop and s.stall > 0.1 and not dn else (quiet * 0.35 * _sm(6.5, 9, s.g) if ft and s.g > 6.5 else 0.0)); _loop("rumble", k * (0.16 if inside else 0.22) * _sm(0.6, 1, thr) * deep if air and thr > 0.6 and run > 0.5 else (quiet * 0.25 * (1.0 if inside else 0.4) * _sm(120, 330, sp) if not dn and not prop else 0.0), 0.9)
	_loop("gear", quiet * (0.7 if inside else 0.4 * near) if not P.fixedGear and s.gear > 0.02 and s.gear < 0.98 else 0.0); var fm: bool = absf(s.flap - was.flap) > 1e-5 and not P.get("autoFlap", false); was.flap = s.flap; _loop("flaps", quiet * (0.55 if inside else 0.22 * near) if fm else 0.0, 1.0 if prop else 0.8)
	# small things: gyros and air vents, the pilot's own breath under g, brakes rubbing, birds and wind on a quiet field
	var power: bool = X.power; var pant: float = X.get("pant", 0.0); _loop("gyro", 0.10 * quiet if inside and power else 0.0, 1.0 if prop else 1.25); _loop("vents", quiet * float(X.get("vents", 1.0)) * (0.30 if cab else 0.20) * (1 - 0.35 * thr) if inside and not prop and power else 0.0, 0.9 if air else 1.1)
	_loop("breath", 0.12 + 0.5 * effort if effort > 0.08 else (quiet * maxf(0.10 + 0.45 * _sm(2, 7, s.g) if ft else 0.0, 0.62 * pant) if inside and (ft or pant > 0.05) else 0.0), 0.9 + 0.35 * _sm(2, 7, s.g)); _loop("brake", quiet * nr * 0.55 * _sm(0.4, 5, roll) * (1 - _sm(30, 70, roll)) if dn and X.brake > 0.05 else 0.0, 0.75 + roll / 45); _loop("outside", 0.5 * quiet * (1 - _sm(12, 60, sp)) * (1 - 0.75 * thr) * (1 - X.get("rain", 0.0)) if not inside and s.p[1] < 900 else 0.0)
	# the engines being started and stopped
	var sy = X.sys; var on := 0; var lit := 0
	for e in sy.E: on += int(e.on); lit += int(e.lit)
	if was.has("cue") and was.id == P.id and quiet > 0:
		if sy.cue > was.cue and run < 1: shot("prop-start" if prop else "jet-start", 0.8 * nr, 0.86 if air else 1.0)
		if on < was.eon: shot("prop-stop" if prop else "jet-stop", 0.8 * nr)
		if lit > was.lit and not prop and run < 1: shot("ignite", 0.22 * nr, 0.55 if air else 0.7)
	was.cue = sy.cue; was.eon = on; was.lit = lit; was.id = P.id
	if was.has("fl") and was.fl != X.flaps: shot("lever", 0.6 if inside else 0.0)
	was.fl = X.flaps
	if was.get("ap", false) and not X.ap: shot("ap-off", 0.7 if inside else 0.3)
	was.ap = X.ap
	if ft and inside and was.get("want", 0.0) <= 0.86 and X.want > 0.86: shot("detent", 0.8)
	was.want = X.want
	# the nose wheel coming down, and the joints in the runway under you
	if s.on[0] and not was.nose and was.t > 1 and roll > 8: shot("bump", 0.5 * nr, 0.8 if air else 1.1)
	was.nose = s.on[0]; was.go += roll * dt
	if dn and paved and was.go > 23 + 9 * sin(s.p[2]): was.go = 0.0; var J: float = X.get("joint", 1.0); if roll > 6 and J > 0: shot("bump", 0.10 * J * nr * quiet * _sm(6, 40, roll), 1.3 + randf() * 0.3)
	if inside and ft and not dn and quiet > 0:      # the fighters warn you about the ground
		var agl: float = X.agl; var vs: float = s.v[1]
		if was.t > 2.6 and agl > 12 and vs < -25 and agl / -vs < 6: was.t = 0.2; shot("pullup", 0.8)
		elif was.t > 6 and agl < 120 and vs < -6 and s.gear < 0.1: was.t = 1.0; shot("altitude", 0.7)
	if s.touch > 0:
		var h := clampf(s.touch / 2.5, 0.2, 1); shot("touch", h * nr * quiet, (0.7 if air else 1.0) * (0.85 if inside else 1.0)); var hear := near if not inside else (0.12 if prop and s.touch > 2.4 else 0.0)      # a closed cockpit keeps the chirp of the tyres out
		if roll > 18:
			if not paved: shot("touch-grass", (0.25 + 0.5 * h) * (0.6 if inside else near) * quiet, 0.9 + randf() * 0.25)
			elif hear > 0: shot("screech", (0.25 + 0.5 * h) * hear * quiet, 0.9 + randf() * 0.25)
		s.touch = 0.0      # heard: forget it (the flight model only ever raises it)
	if b > 0.05 and was.burn <= 0.05: shot("ignite", (0.5 if inside else near) * quiet)
	was.burn = b
	if s.mach > 1.0 and was.mach <= 1.0 and was.t > 5 and inside: shot("bump", 0.35, 0.7); was.t = 0.0      # whoever sits inside never hears the bang: it stays behind
	was.mach = s.mach
	if s.crashed != "" and was.crash == "": shot("splash" if s.crashed.to_lower().contains("water") else "crash", 1.0)
	was.crash = s.crashed; var gs := 1.0 if s.gear > 0.98 else (0.0 if s.gear < 0.02 else 0.5)
	if gs != was.gear:
		if not P.fixedGear: shot("uplock" if gs == 0.5 else "lock", (0.8 if inside else 0.4 * near) * quiet)
		was.gear = gs
	_mix(dt)
func _growl(f: float, vol: float, side: float, dt: float) -> void:
	saw_v += (vol - saw_v) * (1 - exp(-dt / 0.15)); saw_f += (f - saw_f) * (1 - exp(-dt / 0.2)); var yes := saw_v > 0.001
	for i in 2:
		var p: AudioStreamPlayer = saw[i]
		if yes: p.volume_db = linear_to_db(saw_v * 2.2); p.pitch_scale = maxf(0.05, saw_f * (1.0065 if i else 1.0) / 21.533); if not p.playing: p.play()
		elif p.playing: p.stop()
	saw_low.cutoff_hz = 900 if side > 0 else 1700
func _mix(dt: float) -> void:
	var k := 1 - exp(-dt / 0.08); duck += ((0.42 if ducked else 1.0) - duck) * (1 - exp(-dt / 0.12)); AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Mix"), linear_to_db(0.8 * duck))
	for n in L:
		var q: Array = L[n]; var w: Array = want.get(n, [0.0, 1.0]); var p: AudioStreamPlayer = q[0]; q[1] += (w[0] - q[1]) * k; q[2] += (w[1] - q[2]) * k
		if q[1] > 0.002: p.volume_db = linear_to_db(q[1]); p.pitch_scale = maxf(0.05, q[2]); if not p.playing: p.play(randf() * 1.5)
		elif p.playing: p.stop()      # what nobody hears costs nothing
func hush_all(dt: float) -> void:
	for n in L: want[n] = [0.0, 1.0]
	_growl(40, 0, 0, dt); _mix(dt); others([], 0, dt)

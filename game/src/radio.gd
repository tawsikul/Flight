extends Node
## The radio (radio.js): ready-made calls, spoken by recorded voices joined word by word, with the sound of a real aircraft radio.
## The voices are stored as plain sound (data/r-<voice>.bin, 11,025 samples a second); a message is put together and given its
## narrow, slightly rough headset sound here, then played as one piece.
signal show(text: String, secs: float)
const SR := 11025
const SIGNS := {"c172": "Foxtrot Lima Yankee", "b77w": "Skyliner 21 heavy", "a388": "Skyliner 8 super", "a359": "Skyliner 35 heavy", "f16": "Falcon 1", "f22": "Raptor 1", "f35": "Lightning 1", "b2": "Spirit 1", "sr71": "Habu 7", "conc": "Skyliner 1", "mig29": "Bengal 1", "su35": "Cobra 1", "a225": "Antonov 225 super", "b789": "Skyliner 78 heavy"}
const VOICES := ["twr", "gnd", "pil", "pal"]
const WHO := {"twr": "Tower", "gnd": "Ground"}
# what each clip says, for the line of text
const VTEXT := {"bom": {"n50": "fifty.", "n40": "forty.", "n30": "thirty.", "n20": "twenty.", "n10": "ten.", "n5": "five.", "n4": "four.", "n3": "three.", "n2": "two.", "n1": "one.", "fwd": "forward,", "back": "back,", "up": "up,", "down": "down,", "left": "left,", "right": "right,", "hi": "Good to see you. The boom is ready.", "pre": "Stop behind the boom, and hold there.", "clr": "You are steady. Cleared to contact.", "steady": "Steady.", "contact": "Contact.", "flow": "Taking fuel. Hold it right there.", "half": "Half full.", "full": "Tanks full. Disconnect.", "disc": "Disconnect.", "brk": "Breakaway, breakaway, breakaway!", "bye": "Good flying. You are cleared to leave.", "again": "Move back, and try again.", "slow": "Too fast. Slow down.", "tl": "Tanker turning left.", "tr": "Tanker turning right.", "out": "Tanker rolling out."},
	"lea": {"join": "You are cleared to join.", "rightw": "Take the right wing.", "leftw": "Take the left wing.", "trailw": "Go line astern.", "tl": "Turning left.", "tr": "Turning right.", "out": "Rolling out.", "good": "Good position. Hold it there.", "smon": "Smoke on.", "smoff": "Smoke off.", "close": "Too close. Ease out.", "far": "You are falling behind. Close up.", "bye": "Nice flying. You are free to leave."},
	"com": {"bo": "Bay doors open.", "bc": "Bay doors closed.", "one": "Bomb gone.", "away": "Bombs away!", "ten": "Ten seconds.", "five": "Five seconds. Hold it steady.", "now": "Release.", "hit": "Direct hit! Nice.", "near": "Good drop. Very close.", "miss": "That one missed.", "out": "All bombs gone.", "load": "Bombs loaded. We are ready.", "shut": "The doors are still closed.", "rng": "The range is ahead of us.", "left": "Come left a little.", "right": "Come right a little.", "line": "On line.", "fast": "Too fast for the doors. Slow down.", "away2": "Turning for home.", "lock": "Locked.", "rdy": "In range. Shoot!", "gone": "Missile away.", "splash": "Target destroyed!", "mist": "It missed. Try again.", "wide": "We are too close. Flying out first, then we turn in.", "next": "Next target.", "done": "Everything is hit. Well done.", "turn": "Turning to the target."}}
const PTEXT := {"air": "airborne.", "vac": "runway vacated.", "stop": "stopping."}
const TEXT := {"left": "left", "right": "right", "centre": "centre", "rw": "runway", "wind": "wind", "deg": "degrees,", "knots": "knots.", "calm": "wind calm.", "stand": "stand", "gate": "gate", "push": "push back and start approved.", "face": "Advise when ready to taxi.", "start": "start up approved.", "taxi": "taxi to holding point,", "green": "Follow the green line.", "hold": "hold position.", "holdr": "hold position. Traffic on the runway.", "lineup": "line up and wait,", "to": "cleared for takeoff.", "land": "cleared to land.", "cont": "continue approach. Report on final.", "gor": "go around. I say again, go around.", "gack": "roger. Climb straight ahead, and report on final again.", "air": "airborne. Contact departure. Have a good flight.", "up": "radar contact. Climb as you like.", "in": "good day. Expect", "vac": "welcome. Taxi to your stand.", "low": "low pass approved.", "read": "reading you five by five.", "may": "roger your mayday. The runway is yours. All other traffic is held.", "fire": "Fire trucks are standing by.", "bye": "good day.", "gm": "good morning.", "ga": "good afternoon.", "ge": "good evening.", "gate2": "You are number one.", "stop": "stop immediately.", "say": "say again.", "rog": "roger.", "wash": "roger. Taxi to the wash bay, behind the hangars.", "tug": "the tug is on its way.", "chk": "check wheels down.",
	"tower": "Tower,", "ground": "Ground,", "approach": "Approach,", "rpush": "at the gate, request push back and start.", "rtaxi": "request taxi.", "ready": "ready for departure.", "inb": "inbound for landing.", "final": "on final.", "goa": "going around.", "rwind": "request wind check.", "radio": "radio check.", "mayday": "Mayday, mayday, mayday.", "emerg": "returning to land.", "rlow": "request low pass.", "thanks": "thank you. Good day.", "xpush": "push and start approved.", "xtaxi": "taxi to holding point,", "xgreen": "follow the greens.", "xto": "cleared for takeoff.", "xland": "cleared to land.", "xcont": "continue approach.", "xgo": "going around.", "xhold": "holding position.", "xline": "lining up,", "xrog": "roger.", "xstop": "stopping.", "rwash": "request taxi to the wash bay."}

var T := {}                    # the clip table: voice -> key -> [where it begins, how long], in seconds
var B := {}                    # voice -> the sound itself (16-bit samples as bytes)
var end_at := 0.0              # when the last message is over (seconds on the game's own clock)
var heard: Array = []          # what was said, newest last (for tests)
var muted := false
var _rx := {}

static func pad(n: float, w: int) -> String: return str(roundi(n)).pad_zeros(w)
static func digits(n: float, w: int, last := false) -> String:
	var s := pad(n, w); var out := []
	for i in s.length(): out.append(("e" if (last and i == s.length() - 1) else "d") + s[i])
	return " ".join(out)
## the clips that say a runway's name
static func runway(name: String, last := true) -> String:
	var rx := RegEx.create_from_string("^(\\d+)([LRC]?)"); var m := rx.search(name)
	if m == null: return "rw"
	var side := m.get_string(2); return "rw " + digits(float(m.get_string(1)), 2, last and side == "") + (" " + {"L": "left", "R": "right", "C": "centre"}[side] if side != "" else "")
## the clips that say the wind: w = [metres a second, gusts, where it comes from]
static func wind_of(w: Array) -> String:
	var v: float = w[0] * 1.944
	return "calm" if v < 3 else "wind %s deg %s knots" % [digits(float((roundi(w[2] / 10.0) * 10 + 359) % 360 + 1), 3), digits(v, 2, true)]

var _task := -1
func now() -> float: return Time.get_ticks_msec() / 1000.0
func load_voices(list: Array = ["twr", "gnd", "pil", "pal", "twr2", "gnd2", "pil2", "pal2"]) -> void:
	if T.is_empty():
		var f := FileAccess.open("res://data/radio.json", FileAccess.READ)
		if f != null: T = JSON.parse_string(f.get_as_text())
	for v in list:
		if B.has(v): continue
		var f := FileAccess.open("res://data/r-%s.bin" % v, FileAccess.READ)
		if f != null: B[v] = f.get_buffer(f.get_length())
func ready() -> bool: return not T.is_empty()
func busy() -> float: return maxf(0.0, end_at - now())

func _sub(pat: String, s: String, rep: String) -> String:
	if not _rx.has(pat): _rx[pat] = RegEx.create_from_string(pat)
	return (_rx[pat] as RegEx).sub(s, rep, true)
## the words of a message, the way they are shown
func words(keys: String, voice: String) -> String:
	var o := ""; var dig := ""; var rd := RegEx.create_from_string("^[de]\\d$")
	for k in keys.split(" ", false):
		if rd.search(k) != null: dig += k[1]; continue
		if dig != "" and k in ["left", "right", "centre"]: dig += "C" if k == "centre" else k[0].to_upper(); continue
		if dig != "": o += " " + dig; dig = ""
		var t := ""
		if k.begins_with("cs-") or k.begins_with("ce-"): t = str(SIGNS.get(k.substr(3), "")) + ("," if k[1] == "s" else ".")
		elif VTEXT.has(voice) and VTEXT[voice].has(k): t = VTEXT[voice][k]
		elif voice[0] == "p" and PTEXT.has(k): t = PTEXT[k]
		else: t = TEXT.get(k, "")
		o += " " + t
	if dig != "": o += " " + dig
	o = o.strip_edges(); o = _sub(" ([,.])", o, "$1"); o = _sub("(\\d[LRC]?) (?=[A-Z])", o, "$1. "); o = _sub("(?i)(runway \\d+[LRC]?) (?=[a-z])", o, "$1, ")
	o = _sub("(Skyliner|Falcon|Raptor|Lightning|Spirit|Habu) (\\d+)\\. ", o, "$1 $2 "); o = _sub("(\\d[LRC]?)\\. (Skyliner|Falcon|Raptor|Lightning|Spirit|Habu|Foxtrot)", o, "$1, $2")
	# a capital at the start and after every full stop
	var rc := RegEx.create_from_string("(^|\\. )([a-z])"); var out := ""; var at := 0
	for m in rc.search_all(o): out += o.substr(at, m.get_start(2) - at) + m.get_string(2).to_upper(); at = m.get_end(2)
	o = out + o.substr(at); o = _sub("(\\d)$", o, "$1.")
	return o

## One message. voice: whose voice, keys: the clips, who: what to show in front of it. Gives how long until it is over
func play(voice: String, keys: String, who := "") -> float:
	show.emit((who + ": " if who != "" else "") + words(keys, voice), 6.0); heard.append([voice, keys])
	if heard.size() > 60: heard.pop_front()
	if T.is_empty() or not B.has(voice): load_voices(); load_voices([voice])
	if muted or T.is_empty() or not B.has(voice): return 2.4
	var t0 := maxf(now() + 0.05, end_at + 0.35); var clips := []; var t := 0.09
	for k in keys.split(" ", false):
		var v := voice
		if not T[voice].has(k) and T.has(voice + "2") and B.has(voice + "2"): v = voice + "2"
		if not T.has(v) or not T[v].has(k): continue
		var q: Array = T[v][k]; clips.append([v, float(q[0]), float(q[1]), t]); t += float(q[1]) - (0.07 if (k.length() == 2 and k[0] == "d" and k[1].is_valid_int()) else 0.015)
	end_at = t0 + t + 0.14
	if _task >= 0: WorkerThreadPool.wait_for_task_completion(_task)      # a finished helper keeps what it was handed until somebody waits for it
	_task = WorkerThreadPool.add_task(_render.bind(clips, t, t0))
	return end_at - now()
# puts the clips in a row, lays the hiss under them and the crackle at the end, and runs it all through the headset
func _render(clips: Array, t: float, t0: float) -> void:
	var n := int((t + 0.16) * SR); var f := PackedFloat32Array(); f.resize(n)
	for c in clips:
		var src: PackedByteArray = B[c[0]]; var a := int(c[1] * SR); var len := int(c[2] * SR); var at := int(c[3] * SR); var most := src.size() / 2
		for i in len:
			if at + i >= n or a + i >= most: break
			f[at + i] += src.decode_s16((a + i) * 2) / 32768.0
	_burst(f, 0.0, t + 0.05, 0.022); _burst(f, t + 0.05, 0.085, 0.16)
	# the headset: louder, nothing below 420 Hz, nothing above 2,900 Hz, pressed flat at the top, then turned down
	var hp := _biquad(true, 420.0, 1.0); var lp := _biquad(false, 2900.0, 1.1); var x1 := 0.0; var x2 := 0.0; var y1 := 0.0; var y2 := 0.0; var u1 := 0.0; var u2 := 0.0; var w1 := 0.0; var w2 := 0.0; var k := 1.0 / tanh(2.6)
	var out := PackedByteArray(); out.resize(n * 2)
	for i in n:
		var x := f[i] * 1.5; var y: float = hp[0] * x + hp[1] * x1 + hp[2] * x2 - hp[3] * y1 - hp[4] * y2; x2 = x1; x1 = x; y2 = y1; y1 = y
		var w: float = lp[0] * y + lp[1] * u1 + lp[2] * u2 - lp[3] * w1 - lp[4] * w2; u2 = u1; u1 = y; w2 = w1; w1 = w
		out.encode_s16(i * 2, int(clampf(tanh(clampf(w, -1.0, 1.0) * 2.6) * k * 0.5, -1.0, 1.0) * 32767.0))
	var st := AudioStreamWAV.new(); st.format = AudioStreamWAV.FORMAT_16_BITS; st.mix_rate = SR; st.stereo = false; st.data = out
	_start.call_deferred(st, t0)
func _start(st: AudioStreamWAV, t0: float) -> void:
	var wait := t0 - now()
	if wait > 0.01: await get_tree().create_timer(wait).timeout
	var p := AudioStreamPlayer.new(); p.stream = st; p.volume_db = 0.0; add_child(p); p.play(); p.finished.connect(p.queue_free)
static func _burst(f: PackedFloat32Array, t0: float, dur: float, vol: float) -> void:
	var a := int(t0 * SR); var n := int(dur * SR); var ramp := int(0.02 * SR)
	for i in n:
		if a + i >= f.size(): break
		f[a + i] += (randf() * 2.0 - 1.0) * vol * (1.0 if i < n - ramp else float(n - i) / ramp)
# the two filters of a web browser's sound system, so the radio sounds the same: [b0, b1, b2, a1, a2]
static func _biquad(high: bool, hz: float, q_db: float) -> Array:
	var w := TAU * hz / SR; var c := cos(w); var al := sin(w) / (2.0 * pow(10.0, q_db / 20.0)); var a0 := 1.0 + al
	return [(1 + c) / 2 / a0, -(1 + c) / a0, (1 + c) / 2 / a0, -2 * c / a0, (1 - al) / a0] if high else [(1 - c) / 2 / a0, (1 - c) / a0, (1 - c) / 2 / a0, -2 * c / a0, (1 - al) / a0]

## a voice through a radio: typed messages and the live voice of friends go through here
func say_bus() -> void:
	var i := AudioServer.get_bus_index("Say")
	if i < 0:
		i = AudioServer.bus_count; AudioServer.add_bus(i); AudioServer.set_bus_name(i, "Say"); AudioServer.set_bus_send(i, "Master"); var c := AudioEffectCompressor.new(); c.threshold = -22; c.ratio = 8; c.gain = 10; var hp := AudioEffectHighPassFilter.new(); hp.cutoff_hz = 420; var lp := AudioEffectLowPassFilter.new(); lp.cutoff_hz = 2900; var ds := AudioEffectDistortion.new(); ds.mode = AudioEffectDistortion.MODE_ATAN; ds.drive = 0.25; ds.post_gain = -4
		for e in [hp, c, ds, lp]: AudioServer.add_bus_effect(i, e)
## the click of the button when somebody starts or stops talking
func squelch(len: float, vol: float) -> void:
	say_bus(); var f := PackedFloat32Array(); f.resize(int((len + 0.02) * SR)); _burst(f, 0.0, len, vol); var d := PackedByteArray(); d.resize(f.size() * 2)
	for k in f.size(): d.encode_s16(k * 2, int(clampf(f[k], -1, 1) * 32767))
	var w := AudioStreamWAV.new(); w.format = AudioStreamWAV.FORMAT_16_BITS; w.mix_rate = SR; w.data = d; var p := AudioStreamPlayer.new(); p.stream = w; p.bus = "Say"; add_child(p); p.finished.connect(p.queue_free); p.play()

## a typed message, read out loud. The words go to our relay, which gives them back spoken; every device then puts the radio on top.
## Without that voice, or for words in another alphabet, the device's own voice reads.
func speak(text: String, v: int, who: String, m) -> void:
	show.emit((who + ": " if who != "" else "") + text, maxf(6.0, text.length() / 11.0)); heard.append(["say", text])
	if heard.size() > 60: heard.pop_front()
	if muted: return
	var plain := true; for ch in text: var u := ch.unicode_at(0); if u > 0x24f and (u < 0x2000 or u > 0x206f): plain = false
	var b := PackedByteArray()
	if plain:
		var h := HTTPRequest.new(); h.timeout = 7.0; add_child(h)
		if h.request("%s/say?v=%d" % [m.WX, v], ["Origin: https://tawsikul.github.io", "Content-Type: text/plain"], HTTPClient.METHOD_POST, text) == OK:
			var r: Array = await h.request_completed
			if r[0] == HTTPRequest.RESULT_SUCCESS and r[1] == 200: for q in r[2]: if q.to_lower().begins_with("content-type: audio"): b = r[3]
		h.queue_free()
	if b.is_empty(): _own(text, v, plain); return
	say_bus()
	var st := AudioStreamMP3.new(); st.data = b; var len := st.get_length()
	if len <= 0.05: _own(text, v, plain); return
	var t0 := maxf(now() + 0.05, end_at + 0.35); end_at = t0 + len + 0.28; var f := PackedFloat32Array(); f.resize(int((len + 0.3) * SR)); _burst(f, 0.0, 0.05, 0.12); _burst(f, 0.05, len + 0.12, 0.022); _burst(f, len + 0.17, 0.1, 0.18); var d := PackedByteArray(); d.resize(f.size() * 2)
	for k in f.size(): d.encode_s16(k * 2, int(clampf(f[k], -1, 1) * 32767))
	var hs := AudioStreamWAV.new(); hs.format = AudioStreamWAV.FORMAT_16_BITS; hs.mix_rate = SR; hs.data = d; var wait := t0 - now()
	if wait > 0.01: await get_tree().create_timer(wait).timeout
	for q in [[hs, 0.0], [st, 0.12]]:
		var p := AudioStreamPlayer.new(); p.stream = q[0]; p.bus = "Say"; add_child(p); p.finished.connect(p.queue_free)
		if q[1] > 0: await get_tree().create_timer(q[1]).timeout
		p.play()
func _own(text: String, v: int, plain: bool) -> void:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH): return
	var bn := false; for ch in text: if ch.unicode_at(0) >= 0x980 and ch.unicode_at(0) <= 0x9ff: bn = true
	var L := DisplayServer.tts_get_voices_for_language("bn" if bn else "en"); if L.is_empty() and plain: return
	end_at = maxf(end_at, now()) + 0.6 + text.length() / 13.0; DisplayServer.tts_speak(text, L[0] if not L.is_empty() else "", 60, 0.75 + v * 0.05 if v < 7 else 1.1 + (v - 7) * 0.06, 1.08)

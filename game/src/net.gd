extends RefCounted
const Atc := preload("res://src/atc.gd")
## Other players (net.js and wire.js of the browser game). Everyone with the same code meets in one private sky, at the game's own relay.
## The messages are the same as the browser game's, sealed the same way, so a phone app, an iPad app, a PC and a browser all see each other.
## (The browser game also tries a straight line from device to device; the apps talk through the relay only.)
const Gcm = preload("res://src/gcm.gd")
const Track = preload("res://src/track.gd")
const RELAY := "wss://flight-relay.tawsikul.workers.dev"
const HOME := "https://tawsikul.github.io"      # the relay lets only the game in, and asks where it comes from

signal changed
signal came(id: String, d: Dictionary)
signal went(id: String)

var globe = null
var code := ""; var me := ""; var luck := randi() % 1000000000
var peers := {}; var tracks := {}; var friends := {}
var online := false; var up := false
var ground := Callable()
var _ws: WebSocketPeer; var _gcm: Gcm; var _topic := ""; var _n := 0
var _wait := 0.8; var _retry := 0.0; var _heard := 0.0; var _beat := 0.0; var _sec := 0.0; var _tick := 0
var _was := 0.0; var _gap := 46.0; var _thr := 0.0; var _slow := 0.0
var relay := RELAY

static func now() -> float: return Time.get_ticks_usec() / 1000.0
static func tidy(c: String) -> String:
	var out := ""
	for ch in c.to_upper():
		if (ch >= "A" and ch <= "Z") or (ch >= "0" and ch <= "9"): out += ch
	return out.left(12)
static func fresh() -> String:
	var A := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"; var b := Crypto.new().generate_random_bytes(6); var out := ""
	for x in b: out += A[x % A.length()]
	return out
static func clean_name(v) -> String:
	if not v is String: return ""
	var rx := RegEx.create_from_string("[^\\p{L}\\p{N} ._-]"); return rx.sub(v, "", true).strip_edges().left(14)

func join(c: String) -> void:
	leave()
	if c == "": return
	code = c; me = Crypto.new().generate_random_bytes(6).hex_encode(); _topic = "flightsim-" + ("flight room " + c).sha256_text().left(24); _gcm = Gcm.new(("flight key " + c).sha256_buffer()); _n = 0
	_wait = 0.8; _retry = 0.0; _open(); changed.emit()

func leave() -> void:
	if code != "" and up: _say({"k": "bye"})
	if _ws: _ws.close(); _ws = null
	code = ""; up = false; online = false; friends.clear()
	for id in peers.keys(): _drop(id)
	changed.emit()

func _open() -> void:
	_ws = WebSocketPeer.new()
	if not OS.has_feature("web"): _ws.handshake_headers = PackedStringArray(["Origin: " + HOME])
	_ws.inbound_buffer_size = 1 << 20; _ws.max_queued_packets = 4096
	if _ws.connect_to_url(relay.trim_suffix("/") + "/room/" + _topic) != OK: _ws = null

func _say(o: Dictionary) -> void:
	if not up or _ws == null: return
	_n += 1; o["from"] = me; o["n"] = _n; _ws.send(_gcm.seal(JSON.stringify(o).to_utf8_buffer()))

func _drop(id: String) -> void:
	if peers.erase(id): went.emit(id)
	tracks.erase(id)

func _gone(id: String) -> void:
	if friends.erase(id): _drop(id); changed.emit()

static func _num(x, m := 1e6) -> bool: return (x is float or x is int) and is_finite(x) and absf(x) <= m
static func _nums(a, n: int, m := 1e6) -> bool:
	if not a is Array or a.size() != n: return false
	for x in a:
		if not _num(x, m): return false
	return true

## a typed message: a number, the words, whose voice
static func good_ty(t) -> Variant:
	if not t is Array or t.size() != 3 or not _num(t[0], 1e13) or not t[1] is String or t[1].length() < 1 or t[1].length() > 140 or not _num(t[2], 11) or t[2] < 0: return null
	for ch in t[1]: if ch.unicode_at(0) < 32 or ch.unicode_at(0) == 127: return null
	return [int(t[0]), t[1], int(t[2])]
## Whatever arrives is checked before use: another player's game could send anything.
static func read(d) -> Variant:
	if not d is Dictionary or not _nums(d.get("f"), 10): return null
	var rx := RegEx.create_from_string("^[a-z0-9]{2,8}$"); var pl = d.get("plane"); var gd = d.get("gd")
	return {"f": d.f, "t": d.t if _num(d.get("t"), 1e13) else null, "r": int(d.r) if _num(d.get("r"), 1e9) else 0, "at": now(),
		"gd": float(gd) if _num(gd, 60) else null, "gdu": not d.has("gd") or (gd != null and not _num(gd, 60)),
		"o": d.o if _nums(d.get("o"), 2, 400) else [0.0, 0.0], "c": d.c if _nums(d.get("c"), 6, 2) else [0.0, 0.0, 0.0, 0.0, 0.0, 0.0], "n": clean_name(d.get("n")),
		"rd": int(d.rd) if _num(d.get("rd"), 1e9) else 0, "mn": _num(d.get("mn"), 2) and d.mn == 1, "rv": _num(d.get("rv"), 2) and d.rv == 1, "pc": _num(d.get("pc"), 2) and d.pc == 1,
		"thr": clampf(d.thr, 0, 1) if _num(d.get("thr")) else 0.5, "gear": clampf(d.gear, 0, 1) if _num(d.get("gear")) else 1.0, "down": _num(d.get("down"), 2) and d.down == 1,
		"plane": pl if pl is String and rx.search(pl) != null else "c172", "tx": Atc.good_tx(d.get("tx")), "tw": _num(d.get("tw"), 2) and d.tw == 1,
		"w": [d.w[0], d.w[1], d.w[2], d.w[3], clampf(d.w[4], -6, 6)] if _nums(d.get("w"), 5, 1e7) else null, "sm": clampi(int(d.sm), 0, 5) if _num(d.get("sm"), 9) else 0, "bd": _num(d.get("bd"), 2) and d.bd == 1, "bm": int(d.bm) if _num(d.get("bm"), 1e9) else 0, "wg": _num(d.get("wg"), 2) and d.wg == 1, "al": (d.al as Array).duplicate() if _nums(d.get("al"), 7, 4000) and (d.al[0] == 1 or d.al[0] == 2) else null, "bb": (d.bb as Array).duplicate() if (_nums(d.get("bb"), 10, 1e6) or _nums(d.get("bb"), 20, 1e6)) else null, "fl": clampi(int(d.fl), 0, 1000000) if _num(d.get("fl"), 1e9) else 0, "nt": _num(d.get("nt"), 2) and d.nt == 1, "st": clampi(int(d.st), 0, 3) if _num(d.get("st"), 9) else 0, "gv": int(d.gv) if _num(d.get("gv"), 1e9) else 0, "k": (d.k as Array).duplicate() if _nums(d.get("k"), 6, 9) else null, "u": (d.u as Array).duplicate() if _nums(d.get("u"), 9, 9) else null, "ask": _num(d.get("ask"), 2) and d.ask == 1, "rm": (d.rm as Array).duplicate() if _nums(d.get("rm"), 5, 60) else null, "dm": (d.dm as Array).map(func(v): return clampf(v, 0, 1)) if _nums(d.get("dm"), 4, 2) else null, "ty": good_ty(d.get("ty")), "mc": _num(d.get("mc"), 2) and d.mc == 1, "by": _num(d.get("by"), 2) and d.by == 1, "ht": d.get("ht"), "rq": (d.rq as Array).duplicate() if _nums(d.get("rq"), 3, 1e9) else null, "ra": (d.ra as Array).duplicate() if _nums(d.get("ra"), 3, 1e9) else null, "mt": (d.mt as Array).duplicate() if _nums(d.get("mt"), 4, 1e9) else null, "vh": (d.vh as Array).duplicate() if _nums(d.get("vh"), 9, 1e9) else null}

func _put(id: String, raw) -> void:
	var d = read(raw)
	if d == null: return
	var real: bool = d.o[0] != 0 or d.o[1] != 0; var mine: bool = globe != null and globe.on; d["far"] = real != mine      # over the real Earth and over the island are two worlds
	d["w0"] = [d.f[0], d.f[2]]
	if real and mine:      # their flat map has its middle somewhere else: bring them onto mine
		var q: Vector2 = globe.to_here(d.o, d.f[0], d.f[2]); d.f[0] = q.x; d.f[2] = q.y
		if d.w != null: var w2: Vector2 = globe.to_here(d.o, d.w[0], d.w[2]); d.w[0] = w2.x; d.w[2] = w2.y
		if d.vh != null: var w3: Vector2 = globe.to_here(d.o, d.vh[1], d.vh[2]); d.vh[1] = w3.x; d.vh[2] = w3.y
	var T: Track = tracks.get(id)
	if T == null: T = Track.new(ground); tracks[id] = T
	var isnew := not peers.has(id)
	if T.add(d, now()): peers[id] = d
	elif not isnew: peers[id].at = now()
	if isnew and peers.has(id): came.emit(id, d)
	changed.emit()

func _hear(b: PackedByteArray) -> void:
	if b.size() > 20000: return
	var plain := _gcm.open(b)
	if plain.is_empty(): return
	var o = JSON.parse_string(plain.get_string_from_utf8())
	if not o is Dictionary or not o.get("from") is String or o.from == me or o.from.length() > 20: return
	if o.get("to") is String and o.to != "" and o.to != me: return
	if not friends.has(o.from):
		if friends.size() >= 12: return
		friends[o.from] = {"at": 0.0}; _say({"k": "hi"}); changed.emit()
	friends[o.from].at = now()
	match o.get("k"):
		"s": _put(o.from, o.get("d"))
		"bye": _gone(o.from)
		"v": voice.emit(o.from, o.get("a"))
		"m": music.emit(o.from, o.get("a"), o.get("q"), o.get("o", 0))
signal voice(id: String, a)
func send_voice(a: String, q: int) -> void: if up and not friends.is_empty(): _say({"k": "v", "a": a, "q": q})
signal music(id: String, a, q, o)
func send_music(a: String, q: int) -> void: if up and not friends.is_empty(): _say({"k": "m", "a": a, "q": q, "o": 0})

## every picture: keeps the line alive and reads what came
func poll() -> void:
	if code == "": return
	var t := now()
	if _ws == null:
		if t >= _retry: _open()
		return
	_ws.poll(); var st := _ws.get_ready_state()
	if st == WebSocketPeer.STATE_OPEN:
		if not up: up = true; _wait = 0.8; _heard = t; _beat = t; _say({"k": "hi"}); _state()
		while _ws.get_available_packet_count() > 0:
			var pk := _ws.get_packet(); _heard = t
			if not _ws.was_string_packet(): _hear(pk)
		if t - _beat > 10000:
			_beat = t
			if t - _heard > 26000: _ws.close()
			else: _ws.send_text("ping")
	elif st == WebSocketPeer.STATE_CLOSED:
		_ws = null; _retry = t + _wait * 1000; _wait = minf(20.0, _wait * 1.7)
		if up: up = false; _state()
	if t - _sec > 1000:
		_sec = t; _tick += 1
		if _tick % 3 == 0: _say({"k": "hi"})
		for id in friends.keys():
			if t - friends[id].at > 9000: _gone(id)
		for id in peers.keys():
			if t - peers[id].at > 12000: _drop(id); changed.emit()

func _state() -> void:
	online = up; changed.emit()

static func _r(x: float, k: float) -> float: return roundf(x * k) / k

## What one player tells the others. Kept small: position, speed, attitude, controls, engine, wheels, type.
func pack(g: Dictionary, t: float) -> Dictionary:
	var s = g.s; var d := {"t": roundi(t), "r": luck,
		"f": [_r(s.p[0], 100), _r(s.p[1], 100), _r(s.p[2], 100), _r(s.v[0], 100), _r(s.v[1], 100), _r(s.v[2], 100), _r(s.q[0], 1e5), _r(s.q[1], 1e5), _r(s.q[2], 1e5), _r(s.q[3], 1e5)],
		"c": [_r(s.ail, 50), _r(s.el, 50), _r(s.rud, 50), _r(s.flap, 50), _r(s.spoil, 50), _r(s.burner, 50)],
		"thr": _r(s.thr, 100), "gear": _r(s.gear, 50), "down": 1 if s.crashed != "" else 0, "plane": g.plane, "gd": _r(g.gd, 100) if g.gd != null else null}
	if g.get("name", "") != "": d["n"] = g.name
	if g.get("mn", false): d["mn"] = 1
	if g.get("tx") != null: d["tx"] = g.tx
	if g.get("walk") != null: d["w"] = g.walk
	if g.get("vh") != null: d["vh"] = g.vh
	var ex: Dictionary = g.get("extra", {})
	for k in ex: d[k] = ex[k]
	if g.get("at") != null and (g.at[0] != 0 or g.at[1] != 0): d["o"] = [snappedf(g.at[0], 1e-7), snappedf(g.at[1], 1e-7)]
	if s.rev > 0.02: d["rv"] = 1
	if s.chute > 0.05: d["pc"] = 1
	return d

## twenty times a second in flight, ten on a slow taxi, four when nothing moves at all
func tick(t: float, get_state: Callable) -> void:
	if code == "" or not up: return
	var n := now()
	if n - _was <= _gap: return
	_was = n; var g: Dictionary = get_state.call(); var s = g.s; var sp := Vector3(s.v[0], s.v[1], s.v[2]).length()
	_gap = 46.0 if (g.get("walk") != null or g.get("vh") != null or s.crashed != "" or sp > 14 or s.wheels_down == 0) else (92.0 if (sp > 0.05 or Vector3(s.w[0], s.w[1], s.w[2]).length() > 0.004 or absf(s.thr - _thr) > 0.01) else 240.0)
	_thr = s.thr
	if friends.is_empty(): return
	_say({"k": "s", "d": pack(g, t)})

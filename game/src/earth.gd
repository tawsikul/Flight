extends Node3D
## The real Earth (earth.js, and the fetching half of earthwork.js). The whole planet is there, but only the part around the
## plane is on the device: squares of ground load as you come near, each one splitting into four sharper ones while you get closer.
## Heights: VersaTiles / Mapterhorn. Pictures: VersaTiles satellite, Sentinel-2 cloudless by EOX, USGS.
## Not here yet: the ground painted from the map drawing where no air photo exists (levels 14 to 16), and the wet map.
const RAD := PI / 180.0
const ROUND := 40075016.7
const DEM := 512
const DEEP := 12
const MAXZ := 17
const CURVE := 1.0 / 12742000.0
static var VT := "https://tiles.versatiles.org/tiles/"
static var EOX := "https://tiles.maps.eox.at/wmts/1.0.0/s2cloudless-2024_3857/default/g/"
static var USGS := "https://basemap.nationalmap.gov/arcgis/rest/services/USGSImageryOnly/MapServer/tile/"

static func X_(lon: float) -> float: return (lon + 180.0) / 360.0
static func Y_(lat: float) -> float: return (1.0 - asinh(tan(lat * RAD)) / PI) / 2.0
static func lon_of(X: float) -> float: return X * 360.0 - 180.0
static func lat_of(Y: float) -> float: return atan(sinh(PI * (1.0 - 2.0 * Y))) / RAD
static func metres(la1: float, lo1: float, la2: float, lo2: float) -> float:
	var a := pow(sin((la2 - la1) * RAD / 2), 2) + cos(la1 * RAD) * cos(la2 * RAD) * pow(sin((lo2 - lo1) * RAD / 2), 2); return 12742000.0 * asin(sqrt(a))
static func _smooth(a: float, b: float, x: float) -> float:
	var t := clampf((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

## something that is asked for now and arrives later
class Job:
	signal done
	var fin := false; var out = null
	func finish(v = null) -> void:
		if fin: return
		out = v; fin = true; done.emit()

## one square of ground
class Sq:
	var k := 0; var z := 0; var x := 0; var y := 0; var X := 0.0; var Y := 0.0; var w := 1.0
	var mesh: MeshInstance3D = null; var mat: ShaderMaterial = null; var tex: Texture2D = null; var pic := Vector3(1, 0, 0); var from: Sq = null; var lent := 0
	var ready := false; var asked := false; var none := false; var more := true; var busy := false
	var lo := 0.0; var hi := 0.0; var used := 0; var at := -1; var x0 := 0.0; var z0 := 0.0; var s := 1.0; var tries := 0; var need := -1000000000; var pri := 0.0; var retry_at := 0

var A := {"lat": 0.0, "lon": 0.0, "X": 0.5, "Y": 0.5, "k": ROUND}
var on := false; var stamp := 0; var frame := 0; var era := 0
var Q := 40; var W := 43; var cap := 110
var shape := Callable(); var pins := Callable()      # flat places (runways) push the ground into shape
var dem := {}; var nodes := {}; var fresh: Array = []; var list: Array = []; var own := 0
var split := 1.25; var shown := 0; var best := 0; var missing := 0
var _idx := PackedInt32Array(); var _shader: Shader; var _tex := {}; var _sharp := {}; var _wide := {}; var _wide_n: Array = []
var _http: Array = []; var _queue: Array = []; var _flying := 0; var wet := 0.0; var snow := 0.0

func _ready() -> void:
	visible = false; _shader = load("res://shaders/earth.gdshader")
	for n in ["detail", "waves", "land_far"]: _tex[n] = load("res://tex/%s.webp" % n)
	_tex["gr"] = load("res://tex/s_grass_c.webp"); _tex["grn"] = load("res://tex/s_grass_n.webp")
	for i in 6:
		var h := HTTPRequest.new(); h.use_threads = not OS.has_feature("web"); h.timeout = 30.0; add_child(h); _http.append([h, null]); h.request_completed.connect(_arrived.bind(i))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("tiles="): VT = a.substr(6) + "/vt/"; EOX = a.substr(6) + "/eox/"; USGS = a.substr(6) + "/usgs/"
	if OS.has_feature("mobile"): cap = 84
	set_quality(true)

func set_quality(high: bool) -> void:
	var q := 56 if high and not OS.has_feature("mobile") else 40
	if q == Q and not _idx.is_empty(): return
	Q = q; W = Q + 3; _idx = PackedInt32Array()
	for j in W - 1:
		for i in W - 1:
			var a := j * W + i; var b := a + 1; var c := a + W; var d := c + 1; _idx.append_array(PackedInt32Array([a, b, c, b, d, c]))

# ---------------------------------------------------------------- from the map to metres around the anchor and back. x is east, z is south
func to_x(X: float) -> float: return (X - A.X) * A.k
func to_z(Y: float) -> float: return (Y - A.Y) * A.k
func m_x(x: float) -> float: return A.X + x / A.k
func m_y(z: float) -> float: return A.Y + z / A.k

# ---------------------------------------------------------------- fetching
## gives the bytes, null when there is nothing there (the sea, or past the sharpest level), or false when it could not be had
func _fetch_url(url: String, pri := 0.0, drop := Callable()) -> Variant:
	var j := Job.new(); _queue.append({"url": url, "pri": pri, "drop": drop, "job": j, "tries": 0}); _pump()
	if not j.fin: await j.done
	return j.out
func _pump() -> void:
	while not _queue.is_empty():
		var free := -1
		for i in _http.size():
			if _http[i][1] == null: free = i; break
		if free < 0: return
		_queue.sort_custom(func(a, b) -> bool: return a.pri > b.pri); var q: Dictionary = _queue.pop_front()
		if (q.drop as Callable).is_valid() and q.drop.call(): (q.job as Job).finish(false); continue
		_http[free][1] = q
		if (_http[free][0] as HTTPRequest).request(q.url) != OK: _http[free][1] = null; (q.job as Job).finish(false)
func _arrived(result: int, code: int, _head: PackedStringArray, body: PackedByteArray, i: int) -> void:
	var q = _http[i][1]; _http[i][1] = null
	if q != null:
		if result == HTTPRequest.RESULT_SUCCESS and code == 200: (q.job as Job).finish(body)
		elif result == HTTPRequest.RESULT_SUCCESS and (code == 404 or code == 204): (q.job as Job).finish(null)
		elif q.tries < 2: q.tries += 1; get_tree().create_timer(0.7 * q.tries).timeout.connect(func() -> void: _queue.append(q); _pump())
		else: (q.job as Job).finish(false)
	_pump()
var waiting: int:
	get: return _queue.size() + _flying + _busy_http()
func _busy_http() -> int:
	var n := 0
	for h in _http:
		if h[1] != null: n += 1
	return n
static var BESIDE := OS.has_feature("threads") and not "alone" in OS.get_cmdline_user_args(); var _line: Array = []; static var took := {}      # took: test "jobs", how long each kind of job took
func _process(_dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	while not _line.is_empty() and Time.get_ticks_usec() - t0 < 5000:
		var q: Array = _line.pop_front(); var t1 := Time.get_ticks_usec(); var fn: Callable = q[0]; var r = fn.call() if fn.is_valid() else null
		if jobs: var k: String = q[2]; var e: Array = took.get(k, [0, 0, 0]); var d := Time.get_ticks_usec() - t1; took[k] = [e[0] + 1, e[1] + d, maxi(e[2], d)]
		(q[1] as Job).finish(r)
static var jobs := "jobs" in OS.get_cmdline_user_args()
## work that is done beside the game, so it never holds up a picture
func _work(fn: Callable) -> Variant:
	var j := Job.new(); _flying += 1
	if not BESIDE:      # the web page has no helpers: the jobs wait in line, and every picture does a few milliseconds of them
		_line.append([fn, j, str(get_stack()[1].line) + get_stack()[1].function if jobs and not get_stack().is_empty() else ""])
		await j.done; _flying -= 1; return j.out
	var id := WorkerThreadPool.add_task(func() -> void:
		var r = fn.call() if fn.is_valid() else null; j.finish.call_deferred(r))
	if not j.fin: await j.done
	# A finished task keeps everything it was handed (pictures, height maps, map drawings) until somebody waits for it.
	# Nobody did, so every one of them stayed in memory for good: hundreds of megabytes after a few minutes over the real Earth.
	WorkerThreadPool.wait_for_task_completion(id)
	_flying -= 1; return j.out

static func _decode(b: PackedByteArray) -> Image:
	var im := Image.new(); var e := ERR_FILE_UNRECOGNIZED
	if b.size() > 12 and b[0] == 0x52 and b[1] == 0x49: e = im.load_webp_from_buffer(b)
	elif b.size() > 3 and b[0] == 0xFF and b[1] == 0xD8: e = im.load_jpg_from_buffer(b)
	elif b.size() > 8 and b[0] == 0x89: e = im.load_png_from_buffer(b)
	if e != OK or im.is_empty(): return null
	return im

# ---------------------------------------------------------------- ground heights: a picture whose colours spell out metres
static func _heights(b) -> PackedFloat32Array:
	var out := PackedFloat32Array(); out.resize(DEM * DEM)
	if b == null: return out
	var im := _decode(b)
	if im == null: return out
	if im.get_width() != DEM or im.get_height() != DEM: im.resize(DEM, DEM, Image.INTERPOLATE_BILINEAR)
	im.convert(Image.FORMAT_RGB8); var d := im.get_data()
	for i in DEM * DEM:
		var o := i * 3; out[i] = clampf(roundf((d[o] * 256.0 + d[o + 1] + d[o + 2] / 256.0 - 32768.0 + 1000.0) * 6.0), 0, 65535) / 6.0 - 1000.0      # kept in sixths of a metre, as the browser game does
	return out
static func _dem_key(z: int, x: int, y: int) -> int: return z * 10000000000 + x * 100000 + y
func dem_tile(z: int, x: int, y: int, pri := 5.0) -> Variant:
	var n := 1 << z
	if y < 0 or y >= n: return null
	x = posmod(x, n); var k := _dem_key(z, x, y); var t = dem.get(k)
	if t == null: t = {"k": k, "h": null, "done": false, "bad": false, "used": frame, "wait": Job.new()}; dem[k] = t; _dem_load(t, z, x, y, pri + 100)
	t.used = frame; return t
func _dem_load(t: Dictionary, z: int, x: int, y: int, pri: float) -> void:
	var e := era; var b = await _fetch_url(VT + "elevation-raster/%d/%d/%d" % [z, x, y], pri, func() -> bool: return (era != e and z > 8) or frame - t.used > 400)
	if b is bool:
		t.done = true; t.bad = true; (t.wait as Job).finish(); get_tree().create_timer(5.0).timeout.connect(func() -> void: if dem.get(t.k) == t: dem.erase(t.k)); return
	t.h = await _work(func() -> PackedFloat32Array: return _heights(b)); t.done = true; (t.wait as Job).finish()
func _peek(z: int, x: int, y: int) -> Variant:
	var t = dem.get(_dem_key(z, posmod(x, 1 << z), y))
	if t == null: return null
	t.used = frame; return t.h
## height at one level of detail, or null if that square is not here yet
func level(z: int, X: float, Y: float) -> Variant:
	var n := float((1 << z) * DEM); var gx := X * n - 0.5; var gy := Y * n - 0.5; var i := floori(gx); var j := floori(gy); var u := gx - i; var v := gy - j
	var tx := floori(float(i) / DEM); var ty := floori(float(j) / DEM); var T = _peek(z, tx, ty)
	if T == null: return null
	var a := i - tx * DEM; var b := j - ty * DEM
	if a < DEM - 1 and b < DEM - 1:
		var o := b * DEM + a; return (T[o] * (1 - u) + T[o + 1] * u) * (1 - v) + (T[o + DEM] * (1 - u) + T[o + DEM + 1] * u) * v
	var g := func(p: int, q: int) -> float:
		var s := floori(float(p) / DEM); var t := floori(float(q) / DEM); var Wt = T if (s == tx and t == ty) else _peek(z, s, t)
		return Wt[(q - t * DEM) * DEM + p - s * DEM] if Wt != null else T[mini(b, DEM - 1) * DEM + mini(a, DEM - 1)]
	return (g.call(i, j) * (1 - u) + g.call(i + 1, j) * u) * (1 - v) + (g.call(i, j + 1) * (1 - u) + g.call(i + 1, j + 1) * u) * v
func raw_at(X: float, Y: float) -> float:
	for z in range(DEEP, 4, -1):
		var h = level(z, X, Y)
		if h != null: return h
	return 0.0
func ground_at(x: float, z: float) -> float:
	var h := maxf(0.0, raw_at(m_x(x), m_y(z))); return shape.call(x, z, h) if shape.is_valid() else h
# ---------------------------------------------------------------- map drawings (OpenStreetMap, packed as vector tiles)
const Mvt = preload("res://src/mvt.gd")
const Mask = preload("res://src/mask.gd")
const LAYERS := ["ocean", "water_polygons", "water_lines", "land", "sites", "streets", "street_polygons", "buildings", "bridges", "pier_polygons"]
var DRAW_KEEP := 28      # each drawing of a town is several megabytes
var _draw := {}; var _draw_n: Array = []; var _wet := {}; var _wet_n: Array = []
## the drawing of one 2 km square: {layer: [{type, props, rings}]}, empty when there is none
func drawing(z: int, x: int, y: int, pri := 50.0) -> Dictionary:
	var k := "%d/%d/%d" % [z, x, y]
	if not _draw.has(k):
		var j := Job.new(); _draw[k] = j; _draw_n.append(k)
		while _draw_n.size() > DRAW_KEEP: _draw.erase(_draw_n.pop_front())
		var b = await _fetch_url(VT + "osm-vector/" + k, pri)
		if b is PackedByteArray: j.finish(await _work(func() -> Dictionary: return Mvt.parse(b, LAYERS)))
		else:
			j.finish({})
			if b is bool: _draw.erase(k); _draw_n.erase(k)      # could not be had: ask again another time
		return j.out
	var w: Job = _draw[k]
	if not w.fin: await w.done
	return w.out
## runways, taxiways and aprons in a square
func strips(x: int, y: int) -> Dictionary:
	var V: Dictionary = await drawing(14, x, y, 300); var o := {"runway": [], "taxiway": [], "area": [], "house": []}
	for F in V.get("streets", []):
		var kd = F.props.get("kind", "")
		if o.has(kd) and kd != "area" and kd != "house" and F.type == 2:
			for r in F.rings: o[kd].append(r)
	for F in V.get("street_polygons", []):
		var kd := str(F.props.get("kind", ""))
		if kd.contains("runway") or kd.contains("taxiway") or kd.contains("apron"):
			for r in F.rings: o.area.append(r)
	if not (o.runway.is_empty() and o.taxiway.is_empty() and o.area.is_empty()):
		for F in V.get("buildings", []):
			if not F.rings.is_empty() and F.rings[0].size() > 6: o.house.append(F.rings[0])
	return o
## which spots are water, on a grid of 256 by 256 for one 2 km square
func _wet_load(t: Dictionary, x: int, y: int) -> void:
	var V: Dictionary = await drawing(14, x, y, 50)
	t.m = await _work(func() -> PackedByteArray:
		var mk := Mask.new(256, 256)
		for F in V.get("ocean", []) + V.get("water_polygons", []):
			var kd := str(F.props.get("kind", ""))
			if kd.contains("swimming") or kd.contains("glacier"): continue
			mk.fill(F.rings, 256, 256, 0, 0)
		return mk.d)
func is_water(x: float, z: float) -> bool:
	var X := m_x(x) * 16384.0; var Y := m_y(z) * 16384.0; var i := floori(X); var j := floori(Y); var k := i * 1000000 + j; var t = _wet.get(k)
	if t == null:
		t = {"m": null}; _wet[k] = t; _wet_n.append(k)
		while _wet_n.size() > 40: _wet.erase(_wet_n.pop_front())
		_wet_load(t, i, j)
	return t.m[floori((Y - j) * 256) * 256 + floori((X - i) * 256)] != 0 if t.m != null else raw_at(X / 16384.0, Y / 16384.0) <= 0.0

# ---------------------------------------------------------------- pictures of the ground
static func _usa(la: float, lo: float) -> bool: return (la > 24.4 and la < 49.4 and lo > -125 and lo < -66.8) or (la > 18.8 and la < 22.4 and lo > -160.6 and lo < -154.6) or (la > 17.8 and la < 18.6 and lo > -67.4 and lo < -65.1)
## one picture: an Image, null when there is none, false when it could not be had
func _picture(url: String, pri: float, drop: Callable) -> Variant:
	var b = await _fetch_url(url, pri, drop)
	if b is bool: return false
	if b == null: return null
	var im = await _work(func() -> Image:
		var q := _decode(b)
		if q != null: q.convert(Image.FORMAT_RGB8)
		return q)
	return im if im != null else false
func _photo(z: int, x: int, y: int, pri: float, drop: Callable) -> Variant: return await _picture(VT + "satellite-raster/%d/%d/%d" % [z, x, y], pri, drop)
## is there a real air photo here? asked once per 5 km square
func _is_sharp(z: int, x: int, y: int, pri: float) -> bool:
	var s := z - 13; var k := "%d/%d" % [x >> s, y >> s]
	if not _sharp.has(k):
		var j := Job.new(); _sharp[k] = j; var b = await _fetch_url(VT + "satellite-raster/13/%d/%d" % [x >> s, y >> s], pri + 1, Callable()); j.finish(b is PackedByteArray)
		if b is bool: _sharp.erase(k)      # could not ask: ask again another time
		return j.out
	var w: Job = _sharp[k]
	if not w.fin: await w.done
	return w.out
## the wide picture two levels of colour are matched to, kept for the squares cut from it
func _wide_one(x: int, y: int, pri: float) -> Variant:
	var k := "%d/%d" % [x, y]
	if not _wide.has(k):
		var j := Job.new(); _wide[k] = j; _wide_n.append(k)
		while _wide_n.size() > 14: _wide.erase(_wide_n.pop_front())
		var im = await _photo(12, x, y, pri + 1, Callable()); j.finish(im if im is Image else null); return j.out
	var w: Job = _wide[k]
	if not w.fin: await w.done
	return w.out
static func _tone(im: Image, sx: int, sy: int, s: int) -> Array:
	var d := im.get_data(); var w := im.get_width(); var m := [0.0, 0.0, 0.0]; var n := 0; var step := maxi(1, s / 16)
	for j in range(sy, mini(sy + s, im.get_height()), step):
		for i in range(sx, mini(sx + s, w), step):
			var o := (j * w + i) * 3; m[0] += d[o]; m[1] += d[o + 1]; m[2] += d[o + 2]; n += 1
	return [m[0] / maxi(n, 1), m[1] / maxi(n, 1), m[2] / maxi(n, 1)]
## free satellite pictures are pushed hard: bring back bare ground that burnt out to white, and calm the greens
static func _calm(im: Image) -> void:
	var d := im.get_data(); var n := d.size()
	for i in range(0, n, 3):
		var r := float(d[i]); var g := float(d[i + 1]); var b := float(d[i + 2]); var l := r * 0.3 + g * 0.59 + b * 0.11; var k := (120 + (l - 120) * 0.42) / l if l > 120 else 1.0; var s := 0.72
		r = (l + (r - l) * s) * k; g = (l + (g - l) * s) * k; b = (l + (b - l) * s) * k; var h := maxf(0.0, l - 110) / 145.0
		d[i] = clampi(roundi(r + h * 6), 0, 255); d[i + 1] = clampi(roundi(g - h * 6), 0, 255); d[i + 2] = clampi(roundi(b - h * 26), 0, 255)
	im.set_data(im.get_width(), im.get_height(), false, Image.FORMAT_RGB8, d)
## two sources never have quite the same colours: move the sharper one to the tone of the wide one
static func _fit(im: Image, up: Image, z: int, x: int, y: int) -> void:
	if up == null: return
	var s := z - 12; var n := DEM >> s; var a := _tone(up, (x & ((1 << s) - 1)) * n, (y & ((1 << s) - 1)) * n, n); var b := _tone(im, 0, 0, im.get_width())
	var s0 := clampf((a[0] + a[1] + a[2] + 18) / (b[0] + b[1] + b[2] + 18), 0.6, 1.35); var k := [1.0, 1.0, 1.0]
	for c in 3: k[c] = clampf(s0 * pow((a[c] + 14) / (b[c] + 14) / s0, 0.45), 0.55, 1.4)
	var d := im.get_data()
	for i in range(0, d.size(), 3):
		d[i] = mini(255, roundi(d[i] * k[0])); d[i + 1] = mini(255, roundi(d[i + 1] * k[1])); d[i + 2] = mini(255, roundi(d[i + 2] * k[2]))
	im.set_data(im.get_width(), im.get_height(), false, Image.FORMAT_RGB8, d)
# ---------------------------------------------------------------- where no air photo exists, paint one (painted() in earthwork.js)
const Canvas = preload("res://src/canvas.gd")
const ROAD := {"motorway": 24.0, "trunk": 18.0, "primary": 13.0, "secondary": 11.0, "tertiary": 9.0, "unclassified": 6.0, "residential": 6.0, "living_street": 5.0, "service": 4.0, "pedestrian": 5.0, "track": 3.0, "footway": 1.8, "path": 1.5, "steps": 2.0, "cycleway": 2.2, "rail": 4.0, "light_rail": 3.0, "subway": 0.0, "tram": 2.5, "busway": 7.0}
const LAND := {"forest": "w", "wood": "w", "orchard": "w", "vineyard": "c", "farmland": "c", "grass": "g", "meadow": "g", "park": "g", "golf_course": "g", "scrub": "s", "heath": "s", "beach": "b", "sand": "b", "residential": "u", "commercial": "u", "industrial": "u", "retail": "u", "railway": "u", "quarry": "q", "cemetery": "g"}
const ROOFS := [[150, 146, 140], [168, 160, 150], [134, 130, 126], [176, 170, 164], [140, 92, 74], [158, 108, 84], [120, 122, 126], [186, 182, 176], [112, 104, 98], [150, 128, 108]]
static var _leaf := PackedByteArray(); static var _crop := PackedFloat32Array(); static var _pat_lock := Mutex.new()
## the two patterns: tree tops for woods, furrows for fields. Always the same ones
static func _patterns() -> void:
	_pat_lock.lock()
	if _leaf.is_empty():
		var s := [7]; var r := func() -> float: s[0] = (s[0] * 16807) % 2147483647; return s[0] / 2147483647.0
		var R := PackedFloat32Array(); R.resize(65536 * 4)
		var dot := func(cx: float, cy: float, q: float, cr: float, cg: float, cb: float, ca: float) -> void:
			for j in range(floori(cy - q), ceili(cy + q) + 1):
				for i in range(floori(cx - q), ceili(cx + q) + 1):
					if (i + 0.5 - cx) * (i + 0.5 - cx) + (j + 0.5 - cy) * (j + 0.5 - cy) > q * q: continue
					var o := (posmod(j, 256) * 256 + posmod(i, 256)) * 4; var da := R[o + 3]; var oa := ca + da * (1 - ca)
					R[o] = (cr * ca + R[o] * da * (1 - ca)) / oa; R[o + 1] = (cg * ca + R[o + 1] * da * (1 - ca)) / oa; R[o + 2] = (cb * ca + R[o + 2] * da * (1 - ca)) / oa; R[o + 3] = oa
		for i in 1500:
			var x: float = r.call() * 256; var y: float = r.call() * 256; var q: float = 3 + r.call() * 5; var dd: float = r.call()
			dot.call(x + q * 0.35, y + q * 0.35, q, 6.0, 14.0, 4.0, 0.30 + dd * 0.2); dot.call(x - q * 0.2, y - q * 0.2, q * 0.72, float(70 + int(dd * 40)), float(92 + int(dd * 40)), float(40 + int(dd * 20)), 0.34)
		var L := PackedByteArray(); L.resize(65536 * 4)
		for i in 65536 * 4: L[i] = int(clampf(R[i] * (255.0 if i % 4 == 3 else 1.0), 0, 255))
		var C := PackedFloat32Array(); C.resize(64)
		for i in 64: C[i] = 0.05 + r.call() * 0.05
		_crop = C; _leaf = L
	_pat_lock.unlock()
## the soft picture of one 2 km square, kept for the squares cut from it
var _soft := {}; var _soft_n: Array = []; var _tones := {}
func _soft_one(tx: int, ty: int, pri: float) -> Variant:
	var k := "%d/%d" % [tx, ty]
	if not _soft.has(k):
		var j := Job.new(); _soft[k] = j; _soft_n.append(k)
		while _soft_n.size() > 16: var old: String = _soft_n.pop_front(); _soft.erase(old); _tones.erase(old)
		var im = await _picture(EOX + "14/%d/%d.jpg" % [ty, tx], pri + 1, Callable()); j.finish(im)
		if im is bool: _soft.erase(k); _soft_n.erase(k)
		return im
	var w: Job = _soft[k]
	if not w.fin: await w.done
	return w.out
static func _gain(im: Image, up: Image, z: int, x: int, y: int) -> Array:
	if up == null: return [1.0, 1.0, 1.0]
	var s := z - 12; var n := DEM >> s; var a := _tone(up, (x & ((1 << s) - 1)) * n, (y & ((1 << s) - 1)) * n, n); var b := _tone(im, 0, 0, im.get_width())
	var s0 := clampf((a[0] + a[1] + a[2] + 18) / (b[0] + b[1] + b[2] + 18), 0.6, 1.35); var k := [1.0, 1.0, 1.0]
	for c in 3: k[c] = clampf(s0 * pow((a[c] + 14) / (b[c] + 14) / s0, 0.45), 0.55, 1.4)
	return k
static func _tint(im: Image, k: Array) -> void:
	var d := im.get_data()
	for i in range(0, d.size(), 3):
		d[i] = mini(255, roundi(d[i] * k[0])); d[i + 1] = mini(255, roundi(d[i + 1] * k[1])); d[i + 2] = mini(255, roundi(d[i + 2] * k[2]))
	im.set_data(im.get_width(), im.get_height(), false, Image.FORMAT_RGB8, d)
func _painted(z: int, x: int, y: int, pri: float, _drop: Callable) -> Variant:
	var s := z - 14; var tx := x >> s; var ty := y >> s; var base = await _soft_one(tx, ty, pri)
	if base is bool: return false
	if base == null: return null
	var V: Dictionary = await drawing(14, tx, ty, pri); var k := "%d/%d" % [tx, ty]
	if not _tones.has(k):      # the same colour step for every square cut from one 2 km picture
		var up = await _wide_one(tx >> 2, ty >> 2, pri)
		_tones[k] = await _work(func() -> Array:
			var c: Image = base.duplicate(); _calm(c); return _gain(c, up, 14, tx, ty))
	var gain: Array = _tones[k]
	return await _work(func() -> Image: return _paint(base, V, gain, z, x, y))
static func _paint(base: Image, V: Dictionary, gain: Array, z: int, x: int, y: int) -> Image:
	_patterns(); var s := z - 14; var n := 1 << s; var ox := float(x & (n - 1)) / n; var oy := float(y & (n - 1)) / n; var S := float(DEM * n); var metre := S / (ROUND * cos(lat_of((y + 0.5) / float(1 << z)) * RAD) / 16384.0)      # dots for each metre
	var bw := base.get_width(); var reg := base.get_region(Rect2i(int(ox * bw), int(oy * bw), maxi(1, bw / n), maxi(1, bw / n))); reg.resize(DEM, DEM, Image.INTERPOLATE_CUBIC); reg.convert(Image.FORMAT_RGB8); _calm(reg); _tint(reg, gain)
	var c := Canvas.new(reg); var k1 := maxf(0.35, metre * 0.95); var leaf := _leaf; var crop := _crop; var wets: Array = []
	var wood := func(i: int, j: int) -> Array:
		var o := (posmod(int((j + oy * S) / k1), 256) * 256 + posmod(int((i + ox * S) / k1), 256)) * 4; return [leaf[o], leaf[o + 1], leaf[o + 2], leaf[o + 3] / 255.0]
	for F in V.get("land", []):
		var kd = LAND.get(F.props.get("kind", ""), "")
		if kd == "w": c.fill(F.rings, S, ox, oy, 34, 50, 22, 0.34); c.fill(F.rings, S, ox, oy, 0, 0, 0, 0, wood)
		elif kd == "c":
			var a := fposmod(F.rings[0][0] * 997 + F.rings[0][1] * 577, 3.0) * 57.0 * RAD; var ca := cos(a); var sa := sin(a)
			var furrow := func(i: int, j: int) -> Array:
				var py := fposmod((-(i + ox * S) * sa + (j + oy * S) * ca) / k1, 256.0); var row := int(py / 4.0)
				if py - row * 4.0 >= 2.6: return [0, 0, 0, 0.0]
				return [255, 245, 200, crop[row]] if row % 2 == 1 else [10, 20, 0, crop[row]]
			c.fill(F.rings, S, ox, oy, 0, 0, 0, 0, furrow)
		elif kd == "b": c.fill(F.rings, S, ox, oy, 214, 196, 150, 0.35)
		elif kd == "g": c.fill(F.rings, S, ox, oy, 92, 116, 52, 0.18)
	for F in V.get("water_lines", []):
		if F.props.get("tunnel", false): continue
		c.stroke(F.rings, S, ox, oy, maxf(0.8, metre * {"river": 14.0, "canal": 9.0, "stream": 2.5, "ditch": 1.6}.get(F.props.get("kind", ""), 2.5)), 38, 58, 54, 0.8)
	for F in V.get("ocean", []) + V.get("water_polygons", []):
		var kd := str(F.props.get("kind", ""))
		if kd.contains("swimming") or kd.contains("glacier"): continue
		c.fill(F.rings, S, ox, oy, 40, 62, 60, 0.42); wets.append(F)
	for F in V.get("pier_polygons", []): c.fill(F.rings, S, ox, oy, 128, 122, 112, 1.0)
	for F in V.get("street_polygons", []):
		var kd := str(F.props.get("kind", ""))
		if kd.contains("runway") or kd.contains("taxiway"): c.fill(F.rings, S, ox, oy, 92, 93, 94, 1.0)
		else: c.fill(F.rings, S, ox, oy, 128, 124, 118, 0.8)
	var roads: Array = []
	for F in V.get("streets", []):
		if F.props.get("tunnel", false): continue
		var kd := str(F.props.get("kind", "")); var wd: float = (26.0 if kd == "runway" else 11.0) if (kd == "runway" or kd == "taxiway") else (6.0 if F.props.get("link", false) else ROAD.get(kd, 0.0))
		if wd * metre > 0.45: roads.append([F, wd, kd])
	roads.sort_custom(func(a, b) -> bool: return a[1] < b[1])
	for q in roads:
		if q[1] * metre > 1.6 and q[2] != "track" and not q[0].props.get("rail", false): c.stroke(q[0].rings, S, ox, oy, q[1] * metre + maxf(1, metre * 1.6), 50, 48, 44, 0.32)
	for q in roads:
		var pr: Dictionary = q[0].props; var kd: String = q[2]; var sf := str(pr.get("surface", "")); var dirt := kd == "track" or kd == "path" or kd == "footway" or sf.contains("unpaved") or sf.contains("dirt") or sf.contains("gravel") or sf.contains("ground") or sf.contains("sand") or sf.contains("earth")
		var wd := maxf(0.8, q[1] * metre)
		if kd == "runway": c.stroke(q[0].rings, S, ox, oy, wd, 84, 85, 87, 1.0)
		elif kd == "taxiway": c.stroke(q[0].rings, S, ox, oy, wd, 98, 99, 100, 1.0)
		elif pr.get("rail", false) or kd.contains("rail") or kd.contains("tram"): c.stroke(q[0].rings, S, ox, oy, wd, 94, 86, 78, 1.0)
		elif dirt: c.stroke(q[0].rings, S, ox, oy, wd, 172, 148, 112, 0.75)
		elif q[1] > 12: c.stroke(q[0].rings, S, ox, oy, wd, 112, 112, 114, 1.0)
		else: c.stroke(q[0].rings, S, ox, oy, wd, 130, 128, 124, 1.0)
	var sh := clampf(metre * 4, 1, 9); var B: Array = V.get("buildings", []).filter(func(F) -> bool: return F.type == 3)
	if metre * 9 > 1.5:
		for F in B: c.fill(F.rings, S, ox, oy, 10, 14, 20, 0.34, Callable(), sh * 0.7, -sh * 0.5)
	for F in B:
		if F.rings.is_empty() or F.rings[0].size() < 2: continue
		var hv := sin(F.rings[0][0] * 12989.8 + F.rings[0][1] * 78233.1) * 43758.5; var q: Array = ROOFS[int((hv - floorf(hv)) * ROOFS.size()) % ROOFS.size()]; c.fill(F.rings, S, ox, oy, q[0], q[1], q[2], 1.0)
	# where the water is, for the ripples and the sky in it
	var wm: Mask = null
	if not wets.is_empty():
		wm = Mask.new(DEM, DEM)
		for F in wets: wm.fill(F.rings, S, S, -ox * S, -oy * S, 1)
		for q in roads:
			if q[1] * metre > 0.8:
				for r in q[0].rings: wm.stroke(r, q[1] * metre, S, S, -ox * S, -oy * S, 0)
		for F in V.get("pier_polygons", []): wm.fill(F.rings, S, S, -ox * S, -oy * S, 0)
	# fine grain, so nothing looks like a flat colour
	var d := c.d; var out := PackedByteArray(); out.resize(DEM * DEM * 4); var qn := ((x * 73856093) ^ (y * 19349663)) & 0xFFFFFFFF
	for i in DEM * DEM:
		qn = (qn * 1664525 + 1013904223) & 0xFFFFFFFF; var e := ((qn >> 24) - 128) * 0.055; var o := i * 3; var p := i * 4
		out[p] = clampi(int(d[o] + e), 0, 255); out[p + 1] = clampi(int(d[o + 1] + e), 0, 255); out[p + 2] = clampi(int(d[o + 2] + e), 0, 255); out[p + 3] = 204 if (wm != null and wm.d[i] != 0) else 255
	return Image.create_from_data(DEM, DEM, false, Image.FORMAT_RGBA8, out)

# ---------------------------------------------------------------- where trees, grass and nothing grow, on a grid of 256 by 256: [trees, fields, keep clear, water] (cover() in earthwork.js)
static func _cover(V: Dictionary, im, real: bool, y: int) -> PackedByteArray:
	var o := PackedByteArray(); o.resize(262144); var m := 256.0 / (ROUND * cos(lat_of((y + 0.5) / 16384.0) * RAD) / 16384.0)
	if im is Image:
		var q: Image = im
		if q.get_width() != 256 or q.get_height() != 256: q = q.duplicate(); q.resize(256, 256, Image.INTERPOLATE_BILINEAR)
		if q.get_format() != Image.FORMAT_RGB8: q.convert(Image.FORMAT_RGB8)
		var d := q.get_data()
		for i in 65536:
			var r: float = d[i * 3]; var G: float = d[i * 3 + 1]; var b: float = d[i * 3 + 2]; var l := r * 0.3 + G * 0.59 + b * 0.11; var gr := G - maxf(r, b * 1.02)
			var t := (clampf((92 - l) / 34, 0, 1) * clampf((gr + 5) / 7, 0, 1) * (1.0 if l > 16 else 0.0)) if real else (clampf((66 - l) / 26, 0, 1) * clampf((gr + 2) / 9, 0, 1) * (1.0 if l > 9 else 0.0))
			o[i * 4] = int(t * 235); o[i * 4 + 1] = int(clampf((gr - (6.0 if l > 125 else 0.0)) * 22 + 90, 0, 255))
	var wood := Mask.new(256, 256); var wet := Mask.new(256, 256); var hard := Mask.new(256, 256); var bare := Mask.new(256, 256)      # bare: nothing grows, not even grass
	for F in V.get("land", []):
		if LAND.get(F.props.get("kind", ""), "") == "w": wood.fill(F.rings, 256, 256, 0, 0)
	for F in V.get("ocean", []) + V.get("water_polygons", []): wet.fill(F.rings, 256, 256, 0, 0); bare.fill(F.rings, 256, 256, 0, 0)
	for F in V.get("street_polygons", []): hard.fill(F.rings, 256, 256, 0, 0); bare.fill(F.rings, 256, 256, 0, 0)
	for F in V.get("buildings", []):
		hard.fill(F.rings, 256, 256, 0, 0); bare.fill(F.rings, 256, 256, 0, 0)
		for r in F.rings: var c: PackedFloat32Array = r; c.append(r[0]); c.append(r[1]); hard.stroke(c, 5 * m, 256, 256, 0, 0)
	for F in V.get("streets", []):
		if F.props.get("tunnel", false): continue
		var k: String = F.props.get("kind", ""); var w: float = 330.0 if k == "runway" else (150.0 if k == "taxiway" else ROAD.get(k, 0.0)); var w2: float = ROAD.get(k, 0.0)
		for r in F.rings:
			if w > 2: hard.stroke(r, (w + 5) * m, 256, 256, 0, 0)
			if w2 > 2: bare.stroke(r, w2 * m, 256, 256, 0, 0)
	for F in V.get("water_lines", []):
		var k: String = F.props.get("kind", "")
		if k == "river" or k == "canal":
			for r in F.rings: hard.stroke(r, 14 * m, 256, 256, 0, 0)
	for i in 65536:
		if wood.d[i] > 0: o[i * 4] = maxi(o[i * 4], 225)
		if hard.d[i] > 0 or wet.d[i] > 0: o[i * 4 + 2] = 255; o[i * 4] = 0
		if wet.d[i] > 0: o[i * 4 + 3] = 255
		if bare.d[i] > 0: o[i * 4 + 1] = 0
	return o
func cover(x: int, y: int, drop: Callable) -> PackedByteArray:
	var V: Dictionary = await drawing(14, x, y, 30); var real := await _is_sharp(14, x, y, 30)
	var im = (await _photo(14, x, y, 30, drop)) if real else (await _picture(EOX + "14/%d/%d.jpg" % [y, x], 30, drop))
	return await _work(func() -> PackedByteArray: return _cover(V, im, real, y))

# ---------------------------------------------------------------- buildings as real blocks: walls and roofs for one 2 km square (blocks() in earthwork.js)
static func _flat_roof(r) -> PackedInt32Array:      # cut a flat outline into triangles, one ear at a time
	var n: int = r.size() / 2; var I: Array = range(n); var out := PackedInt32Array(); var guard := 0
	while I.size() > 3 and guard < 4000:
		guard += 1; var cut := false
		for i in I.size():
			var a: int = I[(i + I.size() - 1) % I.size()]; var b: int = I[i]; var c: int = I[(i + 1) % I.size()]
			var ax: float = r[a * 2]; var ay: float = r[a * 2 + 1]; var bx: float = r[b * 2]; var by: float = r[b * 2 + 1]; var cx: float = r[c * 2]; var cy: float = r[c * 2 + 1]
			if (bx - ax) * (cy - ay) - (cx - ax) * (by - ay) <= 0: continue
			var ok := true
			for p in I:
				if p == a or p == b or p == c: continue
				var px: float = r[p * 2]; var py: float = r[p * 2 + 1]
				if (bx - ax) * (py - ay) - (px - ax) * (by - ay) >= 0 and (cx - bx) * (py - by) - (px - bx) * (cy - by) >= 0 and (ax - cx) * (py - cy) - (px - cx) * (ay - cy) >= 0: ok = false; break
			if ok: out.append(a); out.append(b); out.append(c); I.remove_at(i); cut = true; break
		if not cut: break
	if I.size() == 3: out.append(I[0]); out.append(I[1]); out.append(I[2])
	return out
## gives {P, C, K, I, count}: corners (x and z in parts of the square, y in metres above the ground there, below 0 = the foot), colours (alpha 1 = roof), metres along the wall and up it
static func _blocks(V: Dictionary, y: int, most: int, ground: Callable) -> Dictionary:
	var size := ROUND * cos(lat_of((y + 0.5) / 16384.0) * RAD) / 16384.0; var L: Array = []
	for F in V.get("buildings", []):
		if F.type != 3 or F.props.get("hide_3d", false) or F.rings.is_empty(): continue
		var r = F.rings[0]
		if r.size() < 6: continue
		var a := 0.0; var cx := 0.0; var cy := 0.0; var m: int = r.size()
		for i in range(0, m, 2): var j := (i + 2) % m; a += r[i] * r[j + 1] - r[j] * r[i + 1]; cx += r[i]; cy += r[i + 1]
		cx /= m / 2.0; cy /= m / 2.0
		if cx < 0 or cy < 0 or cx >= 1 or cy >= 1: continue
		var A := absf(a) / 2 * size * size
		if A < 18: continue
		L.append([F, A, a, cx, cy])
	L.sort_custom(func(p, q) -> bool: return p[1] > q[1])
	if L.size() > most: L.resize(most)
	var P := PackedVector3Array(); var N := PackedVector3Array(); var C := PackedColorArray(); var K := PackedVector2Array(); var I := PackedInt32Array(); var G := PackedInt32Array(); var v := 0; var hn := 0      # G: which house a corner belongs to
	for q in L:
		var F: Dictionary = q[0]; var A: float = q[1]; var r: PackedFloat32Array = F.rings[0]
		if r.size() >= 4 and r[0] == r[r.size() - 2] and r[1] == r[r.size() - 1]: r = r.slice(0, r.size() - 2)
		if q[2] < 0:
			var rv := PackedFloat32Array()
			for i in range(r.size() - 2, -1, -2): rv.append(r[i]); rv.append(r[i + 1])
			r = rv
		if r.size() > 120 or r.size() < 6: continue
		var hv := sin(r[0] * 12989.8 + r[1] * 78233.1) * 43758.5; var h0 := hv - floorf(hv); var ph = F.props.get("height", 0); var hp: float = float(ph) if (ph is float or ph is int) else str(ph).to_float()
		var H := clampf(hp if hp > 1 else ((9 + h0 * 7) if A > 3000 else ((7 + h0 * 11) if A > 500 else 3.6 + h0 * 5)), 2.5, 830); var pl = F.props.get("min_height", 0); var lo := clampf(float(pl) if (pl is float or pl is int) else str(pl).to_float(), 0, H - 1)
		var hf := sin(F.rings[0][0] * 12989.8 + F.rings[0][1] * 78233.1) * 43758.5; var rf: Array = ROOFS[int((hf - floorf(hf)) * ROOFS.size()) % ROOFS.size()]; var wc := Color((rf[0] * 0.55 + 96) / 255.0, (rf[1] * 0.55 + 94) / 255.0, (rf[2] * 0.55 + 92) / 255.0, 0.0); var rc := Color(rf[0] / 255.0, rf[1] / 255.0, rf[2] / 255.0, 1.0)
		var g: float = ground.call(q[3], q[4]); var n: int = r.size() / 2
		for i in n:
			var j := (i + 1) % n; var x0 := r[i * 2]; var y0 := r[i * 2 + 1]; var x1 := r[j * 2]; var y1 := r[j * 2 + 1]; var dx := x1 - x0; var dy := y1 - y0; var l := maxf(sqrt(dx * dx + dy * dy), 1e-9); var ln := l * size
			if ln < 0.3: continue
			var nr := Vector3(dy / l, 0, -dx / l); var foot := (g - 2.5) if lo <= 0 else g + lo
			P.append(Vector3(x0, foot, y0)); P.append(Vector3(x1, foot, y1)); P.append(Vector3(x1, g + H, y1)); P.append(Vector3(x0, g + H, y0))
			K.append(Vector2(0, lo)); K.append(Vector2(ln, lo)); K.append(Vector2(ln, H)); K.append(Vector2(0, H))
			for e in 4: N.append(nr); C.append(wc)
			I.append_array(PackedInt32Array([v, v + 1, v + 2, v, v + 2, v + 3])); v += 4
		var T := _flat_roof(r)
		for i in n: P.append(Vector3(r[i * 2], g + H, r[i * 2 + 1])); N.append(Vector3.UP); C.append(rc); K.append(Vector2.ZERO)
		for i in range(0, T.size(), 3): I.append_array(PackedInt32Array([v + T[i], v + T[i + 1], v + T[i + 2]]))
		v += n; hn += 1
		while G.size() < P.size(): G.append(hn)
	return {"P": P, "N": N, "C": C, "K": K, "I": I, "G": G, "count": L.size()}
## the houses of one 2 km square, standing on the ground as it is now. gives the arrays, or null when there are none
func blocks(x: int, y: int, most: int, sh: Callable) -> Variant:
	var V: Dictionary = await drawing(14, x, y, 8)
	if V.get("buildings", []).is_empty(): return null
	var t = dem_tile(12, x >> 2, y >> 2, 20)
	if t != null and not t.done: await (t.wait as Job).done
	var T = t.h if t != null else null; var tx := x >> 2; var ty := y >> 2; var ax: float = A.X; var ay: float = A.Y; var ak: float = A.k
	var ground := func(u: float, v: float) -> float:      # u, v: parts of this square
		var X := (x + u) / 16384.0; var Y := (y + v) / 16384.0; var h := 0.0
		if T != null:
			var gx := X * 4096.0 * DEM - 0.5 - tx * DEM; var gy := Y * 4096.0 * DEM - 0.5 - ty * DEM; var i := clampi(floori(gx), 0, DEM - 2); var j := clampi(floori(gy), 0, DEM - 2); var fu := clampf(gx - i, 0, 1); var fv := clampf(gy - j, 0, 1); var o := j * DEM + i
			h = maxf(0.0, (T[o] * (1 - fu) + T[o + 1] * fu) * (1 - fv) + (T[o + DEM] * (1 - fu) + T[o + DEM + 1] * fu) * fv)
		return sh.call((X - ax) * ak, (Y - ay) * ak, h) if sh.is_valid() else h
	return await _work(func() -> Dictionary: return _blocks(V, y, most, ground))

## four smaller pictures side by side as one
func _quads(urls: Array, pri: float, drop: Callable) -> Variant:
	var res := [null, null, null, null]; var left := [4]; var j := Job.new()
	for i in 4: _quad_one(urls[i], i, res, left, j, pri, drop)
	if not j.fin: await j.done
	for q in res:
		if q is bool: return false
	for q in res:
		if q == null: return null
	return await _work(func() -> Image:
		var c := Image.create(DEM, DEM, false, Image.FORMAT_RGB8)
		for i in 4:
			var q: Image = res[i]
			if q.get_width() != 256 or q.get_height() != 256: q.resize(256, 256, Image.INTERPOLATE_BILINEAR)
			c.blit_rect(q, Rect2i(0, 0, 256, 256), Vector2i(i % 2 * 256, (i >> 1) * 256))
		return c)
func _quad_one(url: String, i: int, res: Array, left: Array, j: Job, pri: float, drop: Callable) -> void:
	res[i] = await _picture(url, pri, drop); left[0] -= 1
	if left[0] == 0: j.finish()
## the picture itself, and how deep it goes. gives [Image, more], null (nothing here) or false (ask again)
func _image(z: int, x: int, y: int, pri: float, drop: Callable) -> Variant:
	var im
	if z <= 12:
		im = await _photo(z, x, y, pri, drop)
		if im is bool: return false
		return [im, true] if im != null else null
	if await _is_sharp(z, x, y, pri):
		im = await _photo(z, x, y, pri, drop)
		if im is bool: return false
		if im != null: return [im, z < 17]
	var n := float(1 << z); var la := lat_of((y + 0.5) / n); var lo := (x + 0.5) / n * 360.0 - 180.0; var us := _usa(la, lo)
	if us and z <= 15:
		im = await _quads([USGS + "%d/%d/%d" % [z + 1, 2 * y, 2 * x], USGS + "%d/%d/%d" % [z + 1, 2 * y, 2 * x + 1], USGS + "%d/%d/%d" % [z + 1, 2 * y + 1, 2 * x], USGS + "%d/%d/%d" % [z + 1, 2 * y + 1, 2 * x + 1]], pri, drop)
		if im is bool: return false
		if im != null:
			var up = await _wide_one(x >> (z - 12), y >> (z - 12), pri); await _work(func() -> bool: _fit(im, up, z, x, y); return true); return [im, z < 15]
	if (us and z > 15) or z > 16: return null
	if z == 13:
		im = await _quads([EOX + "14/%d/%d.jpg" % [2 * y, 2 * x], EOX + "14/%d/%d.jpg" % [2 * y, 2 * x + 1], EOX + "14/%d/%d.jpg" % [2 * y + 1, 2 * x], EOX + "14/%d/%d.jpg" % [2 * y + 1, 2 * x + 1]], pri, drop)
		if im is bool: return false
		if im == null: return null
		var up2 = await _wide_one(x, y, pri); await _work(func() -> bool: _calm(im); _fit(im, up2, z, x, y); return true); return [im, true]
	var pm = await _painted(z, x, y, pri, drop)      # no air photo here: paint the ground from the soft picture and the map drawing
	if pm is bool: return false
	return [pm, z < 16] if pm != null else null

# ---------------------------------------------------------------- squares of ground
static func _key(z: int, x: int, y: int) -> int: return z * 1000000000000 + x * 1000000 + y
func node(z: int, x: int, y: int) -> Sq:
	var k := _key(z, x, y); var n: Sq = nodes.get(k)
	if n == null: n = Sq.new(); n.k = k; n.z = z; n.x = x; n.y = y; var p := float(1 << z); n.X = x / p; n.Y = y / p; n.w = 1.0 / p; nodes[k] = n
	return n
func _put(n: Sq) -> void:
	if n.at == stamp: return
	n.at = stamp; n.x0 = to_x(n.X); n.z0 = to_z(n.Y); n.s = n.w * A.k
	if n.mesh != null: n.mesh.transform = Transform3D(Basis(Vector3(n.s, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, n.s)), Vector3(n.x0, 0, n.z0))
## shape one square: heights and the way each spot faces. Done beside the game; T: the height tiles it lies on
func _sculpt(n: Sq, zd: int, T: Dictionary, sh: Callable, ax: float, ay: float, ak: float) -> Array:
	var E := Q + 2; var P := PackedFloat32Array(); P.resize((Q + 3) * (Q + 3)); var step := n.w / Q; var dm := n.w * ak / Q; var lo := 1e9; var hi := -1e9; var nn := float((1 << zd) * DEM)
	for j in range(-1, Q + 2):
		for i in range(-1, Q + 2):
			var X := n.X + i * step; var Y := n.Y + j * step; var gx := X * nn - 0.5; var gy := Y * nn - 0.5; var gi := floori(gx); var gj := floori(gy); var u := gx - gi; var v := gy - gj; var q := 0.0; var c := [0.0, 0.0, 0.0, 0.0]
			for e in 4:
				var pi := gi + (e & 1); var pj := gj + (e >> 1); var tx := floori(float(pi) / DEM); var ty := floori(float(pj) / DEM); var t = T.get(tx * 100000 + ty)
				if t == null:      # past the edge of what is here: the nearest spot that is
					for kk in T: t = T[kk]; tx = kk / 100000; ty = kk % 100000; break
					if t == null: continue
				c[e] = t[clampi(pj - ty * DEM, 0, DEM - 1) * DEM + clampi(pi - tx * DEM, 0, DEM - 1)]
			q = maxf(0.0, (c[0] * (1 - u) + c[1] * u) * (1 - v) + (c[2] * (1 - u) + c[3] * u) * v)
			if sh.is_valid(): q = sh.call((X - ax) * ak, (Y - ay) * ak, q)
			P[(j + 1) * (E + 1) + i + 1] = q
	var vs := PackedVector3Array(); vs.resize(W * W); var cs := PackedColorArray(); cs.resize(W * W); var uv := PackedVector2Array(); uv.resize(W * W); var drop := maxf(6.0, n.w * ak * 0.02)
	for j in W:
		for i in W:
			var a := clampi(i - 1, 0, Q) + 1; var b := clampi(j - 1, 0, Q) + 1; var o := b * (E + 1) + a; var q := P[o]; var t := j * W + i
			if q < lo: lo = q
			if q > hi: hi = q
			var sx := (P[o - 1] - P[o + 1]) / (2 * dm); var sz := (P[o - E - 1] - P[o + E + 1]) / (2 * dm); var l := 1.0 / sqrt(sx * sx + 1 + sz * sz)
			var sea := 1.0 if (q <= 0.001 and P[o - 1] <= 0.001 and P[o + 1] <= 0.001 and P[o - E - 1] <= 0.001 and P[o + E + 1] <= 0.001) else 0.0
			var edge := i == 0 or j == 0 or i == W - 1 or j == W - 1; var u2 := float(a - 1) / Q; var v2 := float(b - 1) / Q
			vs[t] = Vector3(u2, q - (drop if edge else 0.0), v2); uv[t] = Vector2(u2, v2); cs[t] = Color(sx * l * 0.5 + 0.5, l, sz * l * 0.5 + 0.5, sea)
	return [vs, cs, uv, lo, hi]
func _maker(n: Sq) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = _shader; m.set_shader_parameter("map", n.tex); m.set_shader_parameter("u_pic", n.pic); m.set_shader_parameter("u_detail", _tex.detail); m.set_shader_parameter("t_gr", _tex.gr); m.set_shader_parameter("t_gr_n", _tex.grn); m.set_shader_parameter("t_wood", _tex.land_far); m.set_shader_parameter("t_wave", _tex.waves)
	m.set_shader_parameter("u_wet", wet); m.set_shader_parameter("u_snow", snow); return m
func _tiles_for(n: Sq, zd: int) -> Dictionary:
	var k := 1 << zd; var e := 1.5 / (k * DEM); var T := {}
	for Y in [n.Y - e, n.Y + n.w + e]:
		for X in [n.X - e, n.X + n.w + e]:
			var tx := floori(X * k); var ty := floori(Y * k); var h = _peek(zd, tx, ty)
			if h != null: T[tx * 100000 + ty] = h
	return T
## the shape and the picture are here: put the square into the world
func _build(n: Sq) -> void:
	n.busy = true; var zd := clampi(n.z - 2, 0, DEEP); var T := _tiles_for(n, zd); var e := era
	var r: Array = await _work(_sculpt.bind(n, zd, T, shape, A.X, A.Y, A.k))
	n.busy = false
	if not nodes.has(n.k) or nodes[n.k] != n: return
	n.lo = r[3]; n.hi = r[4]; _pin(n, r[0]); var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = r[0]; arr[Mesh.ARRAY_COLOR] = r[1]; arr[Mesh.ARRAY_TEX_UV] = r[2]; arr[Mesh.ARRAY_INDEX] = _idx
	var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	if n.mesh == null:
		n.mat = _maker(n); n.mesh = MeshInstance3D.new(); n.mesh.material_override = n.mat; n.mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.mesh.visible = false; add_child(n.mesh)
	n.mesh.mesh = am; n.at = -1; _put(n); n.ready = true
## big squares have few corners, so a runway could end up under the slope between two of them: push those corners down below everything that is paved
func _pin(n: Sq, vs: PackedVector3Array) -> void:
	if not pins.is_valid(): return
	_put(n); var dm := n.s / Q; var low := [false]
	pins.call(n.x0, n.z0, n.x0 + n.s, n.z0 + n.s, func(x: float, z: float, y: float) -> void:
		var u := (x - n.x0) / dm; var v := (z - n.z0) / dm
		if u < 0 or v < 0 or u > Q or v > Q: return
		var i := mini(Q - 1, int(u)); var j := mini(Q - 1, int(v)); var a := u - i; var b := v - j; var o := (j + 1) * W + i + 1; var up := a + b <= 1; var h0: float = vs[o].y if up else vs[o + W + 1].y
		var g: float = h0 + (vs[o + 1].y - h0) * a + (vs[o + W].y - h0) * b if up else h0 + (vs[o + W].y - h0) * (1 - a) + (vs[o + 1].y - h0) * (1 - b); var e := g - y + 0.045 + minf(1.5, dm * 0.003)
		if e <= 0: return
		vs[o if up else o + W + 1].y -= e; vs[o + 1].y -= e; vs[o + W].y -= e; low[0] = true)
	if low[0]:
		var drop := maxf(6.0, n.s * 0.02)
		for j in W:
			for i in W:
				if i == 0 or j == 0 or i == W - 1 or j == W - 1: vs[j * W + i].y = vs[clampi(j, 1, W - 2) * W + clampi(i, 1, W - 2)].y - drop
## squares under something new that is flat: shape them again
func reshape(test: Callable) -> void:
	for n in nodes.values():
		if (n as Sq).mesh != null and (n as Sq).ready and not (n as Sq).busy and test.call(n): _build(n)
func _ask(n: Sq, pri: float) -> void:
	n.pri = pri
	if n.asked or n.none or frame < n.retry_at: return
	n.asked = true; _load(n, pri)
func _load(n: Sq, pri: float) -> void:
	var zd := clampi(n.z - 2, 0, DEEP); var k := 1 << zd; var e := 1.5 / (k * DEM); var ts: Array = []
	for Y in [n.Y - e, n.Y + n.w + e]:
		for X in [n.X - e, n.X + n.w + e]:
			var t = dem_tile(zd, floori(X * k), floori(Y * k), pri)
			if t != null and not ts.has(t): ts.append(t)
	var e0 := era; var r = await _image(n.z, n.x, n.y, pri, func() -> bool: return (era != e0 or frame - n.used > 240) and n.z > 7)
	for t in ts:
		if not t.done: await (t.wait as Job).done
	if r is bool:
		n.asked = false; n.tries += 1
		if n.tries > 4: n.tries = 0; n.retry_at = frame + 1200
		return
	if r == null: n.none = true; return
	n.more = r[1]; var im: Image = r[0]
	await _work(func() -> bool: im.generate_mipmaps(); return true)
	fresh.append([n, im])
## pictures that have arrived go to the graphics chip a few at a time
func _admit(most: int) -> void:
	var c := 0; fresh.sort_custom(func(a, b) -> bool: return (a[0] as Sq).pri > (b[0] as Sq).pri)
	while not fresh.is_empty() and c < most:
		var q: Array = fresh.pop_front(); var n: Sq = q[0]
		if n.ready or n.busy or not nodes.has(n.k): continue
		n.tex = ImageTexture.create_from_image(q[1]); own += 1; c += 1; _build(n)
## no picture for this square (open sea next to a coast): it takes its corner of the bigger picture above it, so the squares beside it can still get sharper
func _borrow(q: Sq, n: Sq) -> void:
	var o: Sq = n.from if n.from != null else n; var p := n.pic; q.from = o; o.lent += 1; q.pic = Vector3(p.x / 2, p.y + (q.x & 1) * p.x / 2, p.z + (q.y & 1) * p.x / 2); q.tex = o.tex; q.more = q.z < 12; _build(q)
func _forget(n: Sq) -> void:
	if n.from != null: n.from.lent -= 1; n.tex = null; n.from = null
	if n.mesh != null: n.mesh.queue_free(); n.mesh = null
	if n.tex != null: n.tex = null; own -= 1
	nodes.erase(n.k)

# ---------------------------------------------------------------- choose the squares to draw
var _planes: Array = []; var _p := Vector3.ZERO; var _hi := 0.0; var _reach := 60000.0; var _room := true
static func _sees(planes: Array, a: Vector3, b: Vector3) -> bool:
	for pl in planes:
		var n: Vector3 = (pl as Plane).normal      # a camera's planes face outwards: the box is out of sight when it lies wholly in front of one
		if (pl as Plane).distance_to(Vector3(a.x if n.x > 0 else b.x, a.y if n.y > 0 else b.y, a.z if n.z > 0 else b.z)) > 0: return false
	return true
func update(cam: Camera3D) -> void:
	if not on: return
	frame += 1; _admit(3 if Q > 40 else 2); _planes = cam.get_frustum(); _p = cam.global_position; var g := ground_at(_p.x, _p.z); _hi = maxf(0.0, _p.y - g)
	var H := float(get_viewport().get_visible_rect().size.y); var pix := 2 * tan(cam.fov * RAD / 2) / maxf(H, 200.0); split = clampf(1 / (512 * 1.5 * pix) * (1.0 if Q > 40 else 0.7), 0.85, 5); _reach = minf(420000, 60000 + 3570 * sqrt(_p.y + 50) * 1.05)
	_room = own + fresh.size() + waiting < cap * 0.92
	for n in list:
		if (n as Sq).mesh != null: (n as Sq).mesh.visible = false
	list.clear(); shown = 0; best = 0; missing = 0
	var z := 7; var k := 1 << z; var r: float = _reach / A.k
	for y in range(floori((m_y(_p.z) - r) * k), floori((m_y(_p.z) + r) * k) + 1):
		if y < 0 or y >= k: continue
		for x in range(floori((m_x(_p.x) - r) * k), floori((m_x(_p.x) + r) * k) + 1): _go(node(z, posmod(x, k), y))
	# always know the ground right under the plane, and roughly for a long way ahead
	if frame % 20 == 1:
		var q := 1 << DEEP; var cx := m_x(_p.x) * q; var cy := m_y(_p.z) * q
		for j in range(-1, 2):
			for i in range(-1, 2):
				if absf(cx - floorf(cx) - 0.5 - i) < 0.85 and absf(cy - floorf(cy) - 0.5 - j) < 0.85: dem_tile(DEEP, floori(cx) + i, floori(cy) + j, 60)
		var w := 1 << 8; var ax := m_x(_p.x) * w; var ay := m_y(_p.z) * w
		for j in range(-1, 2):
			for i in range(-1, 2): dem_tile(8, floori(ax) + i, floori(ay) + j, 40)
	# let go of what has not been needed for the longest time
	if frame % 15 == 0:
		if own > cap:
			var busy := {}
			for n in nodes.values():
				if (n as Sq).ready: busy[_key(n.z - 1, n.x >> 1, n.y >> 1)] = true
			var L: Array = nodes.values().filter(func(n) -> bool: return n.ready and n.lent == 0 and n.z > 8 and not busy.has(n.k) and frame - n.need > 45 and not n.busy)
			L.sort_custom(func(a, b) -> bool: return a.need < b.need or (a.need == b.need and a.z > b.z))
			for i in mini(L.size(), own - cap): _forget(L[i])
		if nodes.size() > 1500:
			for n in nodes.values():
				if not (n as Sq).ready and not (n as Sq).asked and frame - (n as Sq).used > 600: nodes.erase(n.k)
		var D: Array = dem.values().filter(func(t) -> bool: return t.done)
		if D.size() > 46:
			D.sort_custom(func(a, b) -> bool: return a.used < b.used)
			for i in D.size() - 46:
				if frame - D[i].used > 120: dem.erase(D[i].k)
func _go(n: Sq) -> void:
	_put(n); n.used = frame; var p := _p; var dx := maxf(maxf(n.x0 - p.x, 0), p.x - n.x0 - n.s); var dz := maxf(maxf(n.z0 - p.z, 0), p.z - n.z0 - n.s); var flat := Vector2(dx, dz).length(); var up := maxf(0, p.y - n.hi) if n.ready else _hi; var d := Vector2(flat, up * 0.9).length()
	if flat > _reach: return
	var lo := n.lo if n.ready else -100.0; var top := n.hi if n.ready else 9000.0; var far := flat + n.s * 1.42
	var see := _sees(_planes, Vector3(n.x0, lo - far * far * CURVE - 60, n.z0), Vector3(n.x0 + n.s, top + 5, n.z0 + n.s)); var pri := n.s / (d + n.s * 0.15) * (3 if see else 1) + (20 if n.z < 9 else 0)
	if see: n.need = frame
	if not n.ready:
		if see or _room or n.z < 9: _ask(n, pri)
		if see: missing += 1
		return
	if d < n.s * split and n.more and n.z < MAXZ:
		var c: Array = []; var all := true; var no := 0
		for i in 4: c.append(node(n.z + 1, n.x * 2 + (i & 1), n.y * 2 + (i >> 1)))
		for q in c:
			if (q as Sq).none:
				no += 1
				if not (q as Sq).ready and not (q as Sq).busy: (q as Sq).used = frame; _borrow(q, n)
				if not (q as Sq).ready: all = false
			elif not (q as Sq).ready: all = false
		if no == 4 and n.z >= 12: n.more = false
		elif all:
			if see:
				for q in c: (q as Sq).need = frame
			for q in c: _go(q)
			return
		elif see or _room:
			for q in c:
				(q as Sq).used = frame
				if see: (q as Sq).need = frame
				if not (q as Sq).ready and not (q as Sq).none:
					_ask(q, n.s / 2 / (d + n.s * 0.1) * (3 if see else 1))
					if see: missing += 1
	if see and n.mesh != null: n.mesh.visible = true; list.append(n); shown += 1; best = maxi(best, n.z)

## ask for every level of detail at one spot at the same time, instead of waiting for one before asking for the next
func prime(x: float, z: float, to := 15) -> void:
	var X := m_x(x); var Y := m_y(z)
	for k in range(7, to + 1):
		var n := float(1 << k); var i := floori(X * n) >> 1; var j := floori(Y * n) >> 1
		for c in (4 if k > 7 else 1):
			var q := node(k, i * 2 + (c & 1), j * 2 + (c >> 1)) if k > 7 else node(k, floori(X * n), floori(Y * n)); q.used = frame; _ask(q, 200 - k)

var stats: Dictionary:
	get: return {"shown": shown, "best": best, "missing": missing, "waiting": waiting, "ready": nodes.values().filter(func(n) -> bool: return n.ready).size(), "own": own, "dem": dem.size(), "fresh": fresh.size()}
func leave() -> void: era += 1
## back to the island: give all of it back
func empty() -> void:
	era += 1
	for n in nodes.values(): _forget(n)
	nodes.clear(); dem.clear(); _draw.clear(); _draw_n.clear(); _soft.clear(); _soft_n.clear(); _tones.clear(); _wet.clear(); _wet_n.clear(); fresh.clear(); _queue.clear(); list.clear(); own = 0; _wide.clear(); _wide_n.clear()
## put the middle of the flat map here. gives how far everything has to move: a Callable (x, z) -> Vector2
func anchor(lat: float, lon: float) -> Callable:
	var o := {"X": A.X, "Y": A.Y, "k": A.k}; A.lat = lat; A.lon = lon; A.X = X_(lon); A.Y = Y_(lat); A.k = ROUND * cos(lat * RAD); stamp += 1
	return func(x: float, z: float) -> Vector2: return Vector2((o.X + x / o.k - A.X) * A.k, (o.Y + z / o.k - A.Y) * A.k)
func turn(v: bool) -> void: on = v; visible = v
func set_weather(w: float, s: float) -> void:
	if absf(w - wet) < 0.004 and absf(s - snow) < 0.004: return
	wet = w; snow = s
	for n in nodes.values():
		if (n as Sq).mat != null: (n as Sq).mat.set_shader_parameter("u_wet", wet); (n as Sq).mat.set_shader_parameter("u_snow", snow)

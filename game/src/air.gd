extends RefCounted
## The light of the sky, worked out the way the browser game does it (gfx.js: skyTexture, sunLight, setTime). The clear skies for twenty sun
## heights are baked into data/sky.bin by tools/sky_bake.mjs (the same sums); here they are blended, dimmed for the moon, greyed for cloud,
## and handed to every shader as shared values (shaders/air.gdshaderinc). All light is given already multiplied by the picture's brightness
## ("ex"), because the engine's own brightness setting stays fixed.
const W := 192; const HH := 64; const SUN := 21.0
const RE := 6371e3; const RA := 6471e3; const BR := [5.8e-6, 13.5e-6, 33.1e-6]; const BO := [0.65e-6, 1.88e-6, 0.085e-6]
const TIMES := {"morning": {"el": 24.0, "az": 118.0, "dust": 6e-6, "haze": 3.3e-5, "exp": 0.95, "fill": 2.1, "mist": 8e-4}, "noon": {"el": 56.0, "az": 160.0, "dust": 4e-6, "haze": 2.3e-5, "exp": 0.8, "fill": 2.1, "mist": 1.2e-4},
	"sunset": {"el": 5.5, "az": 262.0, "dust": 8e-6, "haze": 4e-5, "exp": 1.7, "fill": 1.5, "mist": 6e-4}, "dusk": {"el": -1.5, "az": 268.0, "dust": 6e-6, "haze": 3.8e-5, "exp": 5.5, "fill": 1.1, "mist": 9e-4},
	"night": {"el": 40.0, "az": 148.0, "dust": 3e-6, "haze": 2.6e-5, "exp": 7.0, "fill": 1.5, "mist": 0.0, "moon": true}}
const STEPS := [[-7.0, 6e-6, 3.6e-5, 15.0, 1.1, 3e-4], [-4.0, 6e-6, 3.8e-5, 10.0, 1.1, 6e-4], [-1.5, 6e-6, 3.8e-5, 5.5, 1.1, 9e-4], [2.0, 7e-6, 4e-5, 2.7, 1.3, 7e-4], [5.5, 8e-6, 4e-5, 1.7, 1.5, 6e-4], [12.0, 7e-6, 3.7e-5, 1.2, 1.9, 7e-4], [24.0, 6e-6, 3.3e-5, 0.95, 2.1, 5e-4], [56.0, 4e-6, 2.3e-5, 0.8, 2.1, 1.2e-4]]
const NAMES := {"g_tone": RenderingServer.GLOBAL_VAR_TYPE_VEC4, "g_pit": RenderingServer.GLOBAL_VAR_TYPE_MAT4, "g_cab": RenderingServer.GLOBAL_VAR_TYPE_MAT4, "g_pit_z": RenderingServer.GLOBAL_VAR_TYPE_FLOAT, "g_sky": RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, "g_cloud": RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, "g_sun_h": RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, "g_sky_turn": RenderingServer.GLOBAL_VAR_TYPE_FLOAT, "g_ex": RenderingServer.GLOBAL_VAR_TYPE_FLOAT, "g_fill": RenderingServer.GLOBAL_VAR_TYPE_FLOAT, "g_night": RenderingServer.GLOBAL_VAR_TYPE_FLOAT, "g_sun_k": RenderingServer.GLOBAL_VAR_TYPE_FLOAT, "g_mist": RenderingServer.GLOBAL_VAR_TYPE_FLOAT,
	"g_sun_dir": RenderingServer.GLOBAL_VAR_TYPE_VEC3, "g_sun_e": RenderingServer.GLOBAL_VAR_TYPE_VEC3, "g_sun_col": RenderingServer.GLOBAL_VAR_TYPE_VEC3, "g_sun_c": RenderingServer.GLOBAL_VAR_TYPE_VEC3, "g_fog_c": RenderingServer.GLOBAL_VAR_TYPE_VEC3, "g_amb_up": RenderingServer.GLOBAL_VAR_TYPE_VEC3, "g_amb_dn": RenderingServer.GLOBAL_VAR_TYPE_VEC3,
	"g_haze": RenderingServer.GLOBAL_VAR_TYPE_VEC4, "g_fog": RenderingServer.GLOBAL_VAR_TYPE_VEC4, "g_cloud_p": RenderingServer.GLOBAL_VAR_TYPE_VEC4, "g_cam": RenderingServer.GLOBAL_VAR_TYPE_VEC4, "g_sun_hp": RenderingServer.GLOBAL_VAR_TYPE_VEC4}
static var ready := false; static var blank: ImageTexture
var data: PackedByteArray; var els: Array = []; var raws := {}; var tex: ImageTexture; var key := ""; var now := {}; var sky_avg := Vector3.ZERO; var sky_top := Vector3.ZERO; var clear_avg := Vector3.ZERO; var clear_top := Vector3.ZERO

## the shared values must exist before any shader that names them is loaded
static func declare() -> void:
	if ready: return
	ready = true; var im := Image.create(2, 2, false, Image.FORMAT_RGBA8); im.fill(Color(0, 0, 0, 1)); blank = ImageTexture.create_from_image(im)
	for n in NAMES:
		var t: int = NAMES[n]; var v: Variant = 0.0
		if t == RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D: v = blank.get_rid()
		elif t == RenderingServer.GLOBAL_VAR_TYPE_MAT4: v = Projection.IDENTITY
		elif t == RenderingServer.GLOBAL_VAR_TYPE_VEC3: v = Vector3.ZERO
		elif t == RenderingServer.GLOBAL_VAR_TYPE_VEC4: v = Vector4.ZERO
		RenderingServer.global_shader_parameter_add(n, t, v)
	put("g_tone", Vector4(0.861, 1, 1, 0)); put("g_pit_z", 1.0); put("g_haze", Vector4(7e-5, 1500, 0, 0)); put("g_fog", Vector4(0, 2400, 0, 0)); put("g_ex", 1.0); put("g_sun_dir", Vector3(0, 1, 0)); put("g_sun_hp", Vector4(0, 0, 0, 0)); put("g_cloud_p", Vector4(0, 0, 1.0 / 14000.0, 0))
static func put(n: String, v: Variant) -> void: RenderingServer.global_shader_parameter_set(n, v.get_rid() if v is Texture2D else v)

func _init() -> void:
	declare(); data = FileAccess.get_file_as_bytes("res://data/sky.bin"); var n := data.decode_u32(0)
	for i in n: els.append(data.decode_float(4 + i * (8 + W * HH * 6)))
func _raw(i: int) -> PackedFloat32Array:
	if raws.has(i): return raws[i]
	var at := 4 + i * (8 + W * HH * 6) + 8; var r := PackedFloat32Array(); r.resize(W * HH * 3)
	for q in W * HH * 3: r[q] = data.decode_half(at + q * 2)
	if raws.size() > 5: raws.erase(raws.keys()[0])
	raws[i] = r; return r
## the clear sky for a sun this high (degrees): one baked sky, or two blended
func _clear(el: float, moon: bool) -> PackedFloat32Array:
	var last := els.size() - 1
	if moon: return _raw(last)
	var e := clampf(el, els[0], els[last - 1]); var i := 1
	while i < last - 1 and els[i] < e: i += 1
	var a: float = els[i - 1]; var b: float = els[i]; var k := clampf((e - a) / (b - a), 0, 1)
	if k < 0.004: return _raw(i - 1)
	if k > 0.996: return _raw(i)
	var ra := _raw(i - 1); var rb := _raw(i); var r := PackedFloat32Array(); r.resize(ra.size())
	for q in ra.size(): r[q] = ra[q] + (rb[q] - ra[q]) * k
	return r
## the low sky towards an evening sun is gold and rose, not lemon and green
static func _gold(r: PackedFloat32Array, k: float, late := 0.0) -> PackedFloat32Array:
	if k < 0.01 and late < 0.01: return r
	r = r.duplicate()
	for j in HH:
		var low := k * (1.0 - smoothstep(0.25, 0.85, float(j) / HH))
		for i in W:
			var c := cos((float(i) / W - 0.25) * TAU) * 0.5 + 0.5; var q := (j * W + i) * 3; var w := low * (0.35 + 0.65 * c); r[q] *= 1.0 + 0.06 * w; r[q + 1] *= 1.0 - 0.21 * w; r[q + 2] *= 1.0 - (0.20 * c - 0.14) * w
			if late > 0.0:      # after sunset the side away from the sun is mauve, never sea green
				var g: float = r[q + 1]; var most := lerpf(g, minf(g, lerpf((r[q] + r[q + 2]) * 0.5, r[q + 2], 0.25) * 0.93), late * (1.0 - c * c)); r[q] = lerpf(r[q], maxf(r[q], most * 1.12), late * (1.0 - c) * (1.0 - smoothstep(0.1, 0.6, float(j) / HH))); r[q + 1] = most
	return r
## skyTexture(): dims and greys the clear sky; sets sky_avg and sky_top; returns the picture's numbers when asked
func _compose(raw: PackedFloat32Array, grey: float, down: Vector3, dim: float, make: bool) -> PackedFloat32Array:
	var out := PackedFloat32Array(); var H := HH * 2
	if make: out.resize(W * H * 4)
	var ax := 0.0; var ay := 0.0; var az := 0.0; var tx := 0.0; var ty := 0.0; var tz := 0.0; var dx := dim * 0.62 if dim != 1.0 else 1.0; var dy := dim * 0.74 if dim != 1.0 else 1.0; var dz := dim * 0.92 if dim != 1.0 else 1.0
	for j in HH:
		var y := maxf(pow((j + 0.5) / HH, 2.0), 0.0008); var wt := 2.0 * y * (2.0 * (j + 0.5) / HH / HH) / W * SUN; var gk := (0.62 + 0.55 * y) / SUN * grey; var g1 := 1.0 - grey; var at := j * W * 3; var o := (HH + j) * W * 4
		for i in W:
			var cx := raw[at] * dx * g1 + down.x * gk; var cy := raw[at + 1] * dy * g1 + down.y * gk; var cz := raw[at + 2] * dz * g1 + down.z * gk; at += 3
			ax += cx * wt; ay += cy * wt; az += cz * wt
			if j > HH - 4: tx += cx; ty += cy; tz += cz
			if make:
				cx = minf(60.0, cx * SUN); cy = minf(60.0, cy * SUN); cz = minf(60.0, cz * SUN); out[o] = cx; out[o + 1] = cy; out[o + 2] = cz; out[o + 3] = 1.0; o += 4
				if j == 5:
					for e in HH:
						var k := 1.0 - 0.4 * pow(float(e) / HH, 1.5); var q := ((HH - 1 - e) * W + i) * 4; out[q] = cx * k; out[q + 1] = cy * k; out[q + 2] = cz * k; out[q + 3] = 1.0
	sky_avg = Vector3(ax, ay, az); sky_top = Vector3(tx, ty, tz) * SUN / W / 3.0; return out
static func _hit(o: Vector3, d: Vector3, r: float) -> float:
	var b := o.dot(d); var c := o.length_squared() - r * r; var q := b * b - c; return -1.0 if q < 0 else -b + sqrt(q)
## how much of the sun's light gets through the air to the ground, per colour (sunLight() in gfx.js)
static func sun_light(dir: Vector3, dust: float, up := 200.0) -> Vector3:
	var o := Vector3(0, RE + up, 0); var L := _hit(o, dir, RA); var n := 24; var s := L / n; var r := 0.0; var m := 0.0; var z := 0.0; var ok := true
	for i in n:
		var h := (o + dir * ((i + 0.5) * s)).length() - RE
		if h < 0: ok = false; break
		r += exp(-h / 8000.0); m += exp(-h / 1200.0); z += maxf(0.0, 1.0 - absf(h - 25000.0) / 15000.0)
	if not ok: r = 1e7; m = 1e7; z = 1e7; s = 1.0
	return Vector3(exp(-(BR[0] * r * s + dust * 1.1 * m * s + BO[0] * z * s)), exp(-(BR[1] * r * s + dust * 1.1 * m * s + BO[1] * z * s)), exp(-(BR[2] * r * s + dust * 1.1 * m * s + BO[2] * z * s)))
static func _fill(c: Vector3, fill: float) -> Vector3:
	var l := c.dot(Vector3(0.2126, 0.7152, 0.0722)); return Vector3(l, l, l).lerp(c, 0.4) * Vector3(1.03, 1.0, 0.98) * fill
## the numbers for a sun height that is not one of the fixed times (daylight() in gfx.js)
static func daylight(el: float, az: float) -> Dictionary:
	if el < -7: var n: Dictionary = TIMES.night.duplicate(); n.az = fposmod(az + 150.0, 360.0); return n
	var e := minf(56.0, el); var i := 1
	while STEPS[i][0] < e: i += 1
	var a: Array = STEPS[i - 1]; var b: Array = STEPS[i]; var k := maxf(0.0, (e - a[0]) / (b[0] - a[0]))
	return {"el": el, "az": az, "dust": lerpf(a[1], b[1], k), "haze": lerpf(a[2], b[2], k), "exp": exp(lerpf(log(a[3]), log(b[3]), k)), "fill": lerpf(a[4], b[4], k), "mist": lerpf(a[5], b[5], k)}
## setTime() in gfx.js. T: one of TIMES or daylight(); wx: cover 0..1, light 0..1, fog (bool). Returns what the rest of the scene needs.
func apply(T: Dictionary, cover: float, light: float, fog: bool, flash := 0.0) -> Dictionary:
	var moon: bool = T.get("moon", false); var M := 0.013 if moon else 1.0; var e := deg_to_rad(T.el); var a := deg_to_rad(T.az)
	var d := Vector3(sin(a) * cos(e), sin(e), -cos(a) * cos(e)); var s := sun_light(d, T.dust); var gold := clampf((T.el + 1.0) / 3.0, 0, 1) * clampf((17.0 - T.el) / 10.0, 0, 1) if not moon else 0.0      # the golden hour
	s *= Vector3.ONE.lerp(Vector3(1.12, 0.82, 0.67), gold)
	if moon: s *= Vector3(0.8, 0.93, 1.12) * M
	var low := clampf((T.el + 1.5) / 4.0, 0, 1); var open := pow(1.0 - cover, 1.6) * (0.5 if fog else 1.0); var k := "%.3f %.3f %.3f %s" % [T.el, cover, light, moon]
	var ex: float = T.exp * (pow(light, -0.5) if cover > 0 else 1.0)
	if k != key:
		key = k; var raw := _gold(_clear(T.el, moon), gold, clampf((2.0 - T.el) / 3.0, 0, 1) * clampf((T.el + 7.0) / 3.0, 0, 1) if not moon else 0.0); var pic := _compose(raw, 0.0, Vector3.ZERO, M, cover <= 0.0); clear_avg = sky_avg; clear_top = sky_top
		var dn := (s * 5.2 * low * maxf(0.0, d.y) + sky_avg * PI) * light * Vector3(0.97, 1.0, 1.05) / PI
		if cover > 0.0: pic = _compose(raw, cover, dn, M, true)
		var im := Image.create_from_data(W, HH * 2, false, Image.FORMAT_RGBAF, pic.to_byte_array()); im.convert(Image.FORMAT_RGBAH)
		if tex == null: tex = ImageTexture.create_from_image(im); put("g_sky", tex)
		else: tex.update(im)
		now = {"dn": dn}
	var hi := sun_light(Vector3(sin(a) * cos(e), sin(maxf(e, -0.036)), -cos(a) * cos(e)).normalized(), T.dust, 5200.0) * (Vector3(0.8, 0.93, 1.12) * M if moon else Vector3.ONE) * clampf((T.el + 4.5) / 3.0, 0, 1)
	var hl := maxf(hi.x, maxf(hi.y, hi.z)); var warm := clampf((16.0 - T.el) / 14.0, 0, 1) if not moon else 0.0; hi = hi.lerp(Vector3(1.0, 0.50, 0.40) * hl, 0.55 * warm)      # the pink of evening clouds
	put("g_sun_c", hi * 5.2 * open * ex * lerpf(1.0, 0.62, clampf((2.0 - T.el) / 3.5, 0, 1)))
	var dn2: Vector3 = now.dn; var sun_i := 5.2 * low * open; var kk := sun_i * maxf(0.0, d.y) / 3.14
	put("g_sky_turn", a / TAU); put("g_ex", ex); put("g_sun_dir", d); put("g_sun_e", s * (sun_i if sun_i > 0.01 else 0.0) * ex); put("g_sun_col", s * ex); put("g_sun_k", open); put("g_night", 1.0 if moon else clampf((-2.0 - T.el) / 6.0, 0, 1))
	put("g_haze", Vector4(T.haze, 1500.0, 0.22 if T.el < 2 else (0.03 if T.el < 10 else 0.0), 0)); put("g_fill", 1.25 if cover > 0.5 else T.get("fill", 2.1)); put("g_mist", 0.0 if cover > 0.5 else T.mist)
	var fog_c := dn2 * (1.0 if fog else 0.95); put("g_fog_c", fog_c * ex); var up := sky_avg * PI + Vector3.ONE * flash * 2.0; put("g_amb_up", up * ex); var dnc := Vector3(0.13, 0.15, 0.085) * (sky_top * 1.6 + s * kk) * PI; put("g_amb_dn", dnc * ex)
	# how much less (and how much greyer) the soft light is under this weather than under a clear sky: for materials that keep the engine's own light
	var fill_now: float = 1.25 if cover > 0.5 else T.get("fill", 2.1); var mid_now: Vector3 = dnc.lerp(sky_avg * PI, 0.75) * ex; var k0 := 5.2 * low * maxf(0.0, d.y) / 3.14; var mid_clear: Vector3 = (Vector3(0.13, 0.15, 0.085) * (clear_top * 1.6 + s * k0) * PI).lerp(clear_avg * PI, 0.75) * T.exp
	var amb_k: Vector3 = _fill(mid_now, fill_now) / _fill(mid_clear, T.get("fill", 2.1)).max(Vector3.ONE * 1e-6)
	return {"amb_k": amb_k, "dir": d, "sun": s, "sun_i": sun_i, "ex": ex, "open": open, "low": low, "fog_c": fog_c, "up": up, "dn": dnc, "avg": sky_avg, "top": sky_top, "moon": moon, "fill": 1.25 if cover > 0.5 else T.get("fill", 2.1)}

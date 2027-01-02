extends Node3D
## The weather (weather.js): the same kinds with the same numbers: how much cloud, how much light, how far you see, rain or snow,
## a wet or white runway, and the wind with its gusts: the same gusts for the same place and time, so it feels like air and not like
## noise. Under a thunderstorm a column of cold air falls near the runway. Not here yet: the grey layer as a thing you can climb
## through into the sun, lightning bolts you can see, and thunder.
const World = preload("res://src/world.gd")
const Rng = preload("res://src/rng.gd")
const WEATHER := {
	"clear": {"name": "Clear", "note": "Blue sky, big clouds far away", "puffs": 0.2, "wind": [2.0, 0.2, 20.0]},
	"fair": {"name": "Fair", "note": "White clouds, good for flying", "puffs": 1.0, "wind": [3.0, 0.5, 30.0]},
	"cloudy": {"name": "Cloudy", "note": "A grey layer with gaps", "cover": 0.72, "light": 0.5, "puffs": 0.5, "see": 32000.0, "low": 2600.0, "wind": [5.0, 1.0, 40.0]},
	"rain": {"name": "Rain", "note": "Steady rain, wet runway", "cover": 1.0, "light": 0.3, "puffs": 0.0, "see": 11000.0, "low": 2400.0, "rain": 0.6, "wet": 0.7, "wind": [7.0, 1.6, 40.0]},
	"storm": {"name": "Thunderstorm", "note": "Heavy rain, lightning, strong gusts", "cover": 1.0, "light": 0.15, "puffs": 0.0, "see": 6500.0, "low": 2400.0, "rain": 1.0, "wet": 1.0, "wind": [11.0, 4.0, 50.0], "bolt": true},
	"fog": {"name": "Fog", "note": "You see about 600 m. Clear above it", "cover": 0.0, "light": 0.8, "puffs": 0.3, "see": 620.0, "low": 70.0, "wet": 0.15, "wind": [1.0, 0.1, 0.0]},
	"snow": {"name": "Snow", "note": "Snowfall, white land, slippery runway", "cover": 1.0, "light": 0.42, "puffs": 0.0, "see": 3200.0, "low": 2400.0, "snow": 1.0, "wind": [5.0, 1.2, 35.0]}}
const DECK := 1750.0; const THICK := 170.0
const DROPS := 9000; var drops: MultiMeshInstance3D; var drop_mat: ShaderMaterial; var deck: MeshInstance3D; var deck_mat: ShaderMaterial; var drop_off := Vector3.ZERO; var last_cam := Vector3.ZERO; var had_cam := false; var drop_n := 5000; var fov := 62.0; var inside := false
var glass: MeshInstance3D; var glass_mat: ShaderMaterial; var carried := 0.0; var glassy := false; var seat := Basis.IDENTITY
var id := "fair"; var W: Dictionary = WEATHER.fair; var murk := 0.0; var wet_now := 0.0; var snow_now := 0.0; var fall_now := 0.0; var clock := 0.0; var flash := 0.0; var next_bolt := 6.0
var hill := 0.0; var heat := 0.0; var air_at := Vector2(1e9, 0); var rough := 0.0; var sun_up := 0.4; var night := 0.0
var cell := {"on": false, "x": 0.0, "z": 0.0, "R": 850.0, "A": 0.0, "key": ""}
var near := 0.3      # how close to your eyes a drop may come: farther when a roof, a hull or a window is over you; 9 = none at all, in a building
var rain: CPUParticles3D; var snow: CPUParticles3D

static func _smooth(a: float, b: float, x: float) -> float:
	var t := clampf((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

func _ready() -> void:
	for kind in 2:
		var p := CPUParticles3D.new(); p.amount = 900 if kind == 0 else 700; p.lifetime = 0.9 if kind == 0 else 3.2; p.local_coords = false; p.emitting = false; p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; p.emission_box_extents = Vector3(22, 1, 22)
		p.direction = Vector3(0, -1, 0); p.spread = 3.0 if kind == 0 else 25.0; p.gravity = Vector3.ZERO; p.initial_velocity_min = 24.0 if kind == 0 else 1.6; p.initial_velocity_max = 30.0 if kind == 0 else 2.6
		var q := QuadMesh.new(); q.size = Vector2(0.018, 0.9) if kind == 0 else Vector2(0.07, 0.07); var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.82, 0.86, 0.92, 0.32) if kind == 0 else Color(1, 1, 1, 0.85); m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y if kind == 0 else BaseMaterial3D.BILLBOARD_ENABLED; m.cull_mode = BaseMaterial3D.CULL_DISABLED; q.material = m; p.mesh = q; p.top_level = true; add_child(p)
		if kind == 0: rain = p
		else: snow = p
	# what falls, as in the browser game: one box of drops round the camera (shaders/drops.gdshader)
	var r := Rng.new(91); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; var am := ArrayMesh.new(); var ar := []; ar.resize(Mesh.ARRAY_MAX)
	ar[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-1, 0, 0), Vector3(1, 0, 0), Vector3(1, 1, 0), Vector3(-1, 1, 0)]); ar[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3]); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar)
	mm.mesh = am; mm.instance_count = DROPS; mm.visible_instance_count = 0
	for i in DROPS: mm.set_instance_transform(i, Transform3D.IDENTITY); mm.set_instance_custom_data(i, Color(r.next(), r.next(), r.next(), r.next()))
	glass = MeshInstance3D.new(); var gq := QuadMesh.new(); gq.size = Vector2.ONE; glass.mesh = gq; glass_mat = ShaderMaterial.new(); glass_mat.shader = load("res://shaders/glassrain.gdshader"); glass_mat.render_priority = 127; glass.material_override = glass_mat; glass.extra_cull_margin = 16000; glass.ignore_occlusion_culling = true; glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; glass.visible = false; add_child(glass)
	drop_mat = ShaderMaterial.new(); drop_mat.shader = load("res://shaders/drops.gdshader"); drop_mat.render_priority = 6
	drops = MultiMeshInstance3D.new(); drops.multimesh = mm; drops.material_override = drop_mat; drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; drops.custom_aabb = AABB(Vector3(-30, -30, -30), Vector3(60, 60, 60)); drops.top_level = true; drops.visible = false; add_child(drops)
	# the grey layer: a wide ring of sky at 1750 m that follows you (shaders/deck.gdshader)
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var SEG := 64; var RINGS := 24
	for i in RINGS:
		var r0 := 90000.0 * pow(float(i) / RINGS, 2.6); var r1 := 90000.0 * pow(float(i + 1) / RINGS, 2.6)
		for j in SEG:
			var a0 := TAU * j / SEG; var a1 := TAU * (j + 1) / SEG; var p00 := Vector3(cos(a0) * r0, 0, sin(a0) * r0); var p01 := Vector3(cos(a1) * r0, 0, sin(a1) * r0); var p10 := Vector3(cos(a0) * r1, 0, sin(a0) * r1); var p11 := Vector3(cos(a1) * r1, 0, sin(a1) * r1)
			for v in [p00, p10, p11, p00, p11, p01]: st.add_vertex(v)
	deck_mat = ShaderMaterial.new(); deck_mat.shader = load("res://shaders/deck.gdshader"); deck_mat.set_shader_parameter("u_detail", load("res://tex/detail.webp")); deck_mat.render_priority = -3
	deck = MeshInstance3D.new(); deck.mesh = st.commit(); deck.material_override = deck_mat; deck.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; deck.custom_aabb = AABB(Vector3(-95000, -10, -95000), Vector3(190000, 20, 190000)); deck.top_level = true; deck.visible = false; add_child(deck)

# ---------- the real weather at a place on Earth, right now (livewx.js) ----------
var live := {"name": "Live", "note": "The real weather there right now", "puffs": 1.0, "wind": [3.0, 0.5, 30.0]}
func table(n: String) -> Dictionary: return live if n == "live" else WEATHER.get(n, WEATHER.fair)
## cover 0..1, see in metres (0 = far), rain and snow 0..1, wind in m/s
func live_set(o: Dictionary) -> Dictionary:
	var c: float = o.cover; var wet: float = maxf(o.rain, 0.0); var sn: float = o.snow; var Wn := {"name": "Live", "wind": [o.wind, maxf(0.15, o.gust), o.from], "puffs": 0.12 if c < 0.12 else (0.45 if c < 0.3 else (1.0 if c < 0.6 else 0.5))}
	if c >= 0.88: Wn.merge({"cover": 1.0, "light": 0.3 if wet > 0.5 else 0.45, "puffs": 0.0, "see": 24000.0, "low": 2400.0}, true)
	elif c >= 0.6: Wn.merge({"cover": 0.72, "light": 0.55, "see": 36000.0, "low": 2600.0}, true)
	if o.see > 0:
		Wn["see"] = clampf(o.see * 1.1, 250, 1200) if o.see < 1100 else clampf(o.see * 2.1, 3500, 40000); Wn["low"] = 90.0 if o.see < 1100 else 750.0; Wn["foggy"] = o.see < 1100
		if not Wn.has("light"): Wn["light"] = 0.9
	if wet > 0: Wn["rain"] = wet; Wn["wet"] = clampf(0.4 + wet * 0.6, 0, 1); Wn["see"] = minf(Wn.get("see", 1e9), 16000 - wet * 9000); Wn["low"] = 2400.0
	if sn > 0: Wn["snow"] = sn; Wn["see"] = minf(Wn.get("see", 1e9), 9000 - sn * 6500); Wn["low"] = 2400.0
	if o.storm: Wn["bolt"] = true; Wn["light"] = 0.2
	var w := roundi(o.wind / 0.514444); var v := (("%d m" % (roundi(o.see / 100.0) * 100)) if o.see < 5000 else ("%d km" % roundi(o.see / 1000.0))) if o.see > 0 else "over 10 km"; var d10 := roundi(o.from / 10.0) * 10
	Wn["note"] = "%s: %s%s, %s, you see %s%s" % [o.from_, "thunderstorm, " if o.storm else ("snow, " if sn > 0 else ("rain, " if wet > 0 else "")), "clear sky" if c < 0.12 else ("some cloud" if c < 0.6 else ("mostly cloudy" if c < 0.88 else "overcast")), "calm" if w < 2 else "wind %03d° %d kt" % [d10 if d10 != 0 else 360, w], v, "" if o.temp == null else ", %d °C" % roundi(o.temp)]
	live = Wn
	if id == "live": W = live
	return Wn
## an airport's own report (METAR), as the game's relay hands it on
static func read_report(m: Dictionary) -> Dictionary:
	var x := str(m.get("wx", "")); var C := {"CLR": 0.0, "SKC": 0.0, "NSC": 0.0, "NCD": 0.0, "CAVOK": 0.0, "FEW": 0.2, "SCT": 0.45, "BKN": 0.75, "OVC": 1.0, "VV": 1.0, "OVX": 1.0}; var cover := 0.0
	for q in m.get("clouds", []): cover = maxf(cover, C.get(str(q), 0.0))
	var vs := str(m.get("vis", "")); var mi := vs.to_float() if vs.is_valid_float() or (vs.length() > 0 and vs.substr(0, 1).is_valid_int()) else NAN; var see := 0.0 if (is_nan(mi) or mi >= 6 or vs.contains("+")) else mi * 1609
	var hard := 1.0 if x.contains("+") else (0.3 if x.contains("-") else 0.6); var w: float = float(m.get("spd", 0)) * 0.514444 if m.get("spd") != null else 0.0; var g: float = float(m.get("gst", 0)) * 0.514444 if m.get("gst") != null else 0.0
	var fogs := x.contains("MIFG") or x.contains("BCFG") or x.contains("PRFG"); var rainy := (x.contains("RA") or x.contains("DZ") or x.contains("SH")) and not x.contains("SN"); var dr = m.get("dir"); var tp = m.get("temp")
	return {"cover": cover, "see": maxf(see, 2500.0) if (fogs and see > 0) else see, "rain": (0.25 if x.contains("DZ") else hard) if rainy else 0.0, "snow": hard if (x.contains("SN") or x.contains("SG")) else 0.0, "storm": x.contains("TS"), "wind": w, "gust": (g - w) * 0.8 if g > w else w * 0.16, "from": float(dr) if (dr is float or dr is int) else 0.0, "temp": float(tp) if (tp is float or tp is int) else null, "from_": str(m.get("id", ""))}
## what the weather model says for a spot (Open-Meteo), when no airport close by reports
static func read_model(c: Dictionary) -> Dictionary:
	var k := int(c.get("weather_code", 0)); var rn: float = {51: 0.15, 53: 0.25, 55: 0.35, 61: 0.3, 63: 0.6, 65: 1.0, 66: 0.4, 67: 0.8, 80: 0.4, 81: 0.7, 82: 1.0, 95: 0.8, 96: 0.9, 99: 1.0}.get(k, 0.0); var sn: float = {71: 0.3, 73: 0.6, 75: 1.0, 77: 0.4, 85: 0.4, 86: 0.9}.get(k, 0.0)
	var vis := float(c.get("visibility", 0) if c.get("visibility") != null else 0); var ws := float(c.get("wind_speed_10m", 0) if c.get("wind_speed_10m") != null else 0); var wg := float(c.get("wind_gusts_10m", 0) if c.get("wind_gusts_10m") != null else 0); var tp = c.get("temperature_2m")
	return {"cover": float(c.get("cloud_cover", 0) if c.get("cloud_cover") != null else 0) / 100.0, "see": 0.0 if vis >= 10000 else vis, "rain": rn, "snow": sn, "storm": k >= 95, "wind": ws, "gust": maxf(0.1, (wg - ws) * 0.6), "from": float(c.get("wind_direction_10m", 0) if c.get("wind_direction_10m") != null else 0), "temp": float(tp) if (tp is float or tp is int) else null, "from_": "Open-Meteo"}

func choose(n: String, quick := true) -> void:
	id = n if (WEATHER.has(n) or n == "live") else "fair"; W = live if id == "live" else WEATHER[id]
	if quick: wet_now = W.get("wet", 0.0); snow_now = W.get("snow", 0.0); fall_now = maxf(W.get("rain", 0.0), W.get("snow", 0.0)); murk = 3.0 / W.see if W.has("see") else 0.0
	cell.key = ""

## how rough the air is here, from the weather itself: gusts, warm air rising on a sunny day, wind tumbling over hills, and the inside of cloud
func _rough_air(p: PackedFloat64Array, up: float) -> float:
	if Vector2(p[0] - air_at.x, p[2] - air_at.y).length() > 60:
		air_at = Vector2(p[0], p[2]); var lo := 1e9; var hi := -1e9
		for i in 6:
			var a := i * 1.047; var h := maxf(0.0, World.height(p[0] + cos(a) * 900, p[2] + sin(a) * 900)); lo = minf(lo, h); hi = maxf(hi, h)
		hill = clampf((hi - lo) / 500.0, 0, 1.4); heat = 0.0 if World.is_water(p[0], p[2]) else clampf(sun_up * 1.3, 0, 1) * (1 - night) * (1 - W.get("cover", 0.0))
	var mean: float = W.wind[0]; var cloud := (1.1 + (2.6 if W.get("bolt", false) else 0.0)) if (W.get("cover", 0.0) > 0.5 and absf(p[1] - DECK) < THICK * 1.4) else 0.0
	return mean * 0.13 * hill * (1 - _smooth(500, 2200, up)) + 0.75 * heat * _smooth(20, 250, up) * (1 - _smooth(1300, 2300, p[1])) + cloud

## wind shear: under a thunderstorm, or with really strong gusts, a column of cold air falls on the approach and spreads out along the ground
func _shear_now(p: PackedFloat64Array) -> void:
	var bad: bool = W.get("bolt", false) or W.wind[1] > 4.6
	if not bad: cell.on = false; return
	var a = null; var bd := 9000.0
	for q in World.AIRPORTS:
		var d := Vector2(q.x - p[0], q.z - p[2]).length()
		if d < bd: bd = d; a = q
	if a == null: cell.on = false; return
	var slot := int(floor(Time.get_unix_time_from_system() / 600.0)); var key := "%d%s%d" % [slot, a.name, roundi(a.x)]
	if key == cell.key: return
	cell.key = key; var r := Rng.new((slot * 7919 + roundi(a.len) * 31) & 0xFFFFFFFF); var h1 := r.next(); var h2 := r.next(); var h3 := r.next(); cell.on = h1 < 0.8 if W.get("bolt", false) else h1 < 0.4
	var wx := -sin(deg_to_rad(W.wind[2])); var wz := cos(deg_to_rad(W.wind[2])); var sg := -1.0 if a.dx * wx + a.dz * wz > 0 else 1.0; var al: float = sg * (a.len / 2 + 900 + h2 * 1500); var ac := (h3 - 0.5) * 900
	cell.x = a.x + a.dx * al - a.dz * ac; cell.z = a.z + a.dz * al + a.dx * ac; cell.A = 15.0 if W.get("bolt", false) else 10.0

## the wind at a place and a moment: [x, y, z, how it rolls the plane]
func wind(p: PackedFloat64Array, t: float) -> PackedFloat64Array:
	var mean: float = W.wind[0]; var gust: float = W.wind[1]; var from: float = W.wind[2]; var up: float = p[1] - maxf(0.0, World.height(p[0], p[2])); var k := 0.45 + 0.55 * _smooth(0, 300, up); var a := deg_to_rad(from)
	var g := gust * (0.35 + 0.65 * _smooth(4, 90, up)) + _rough_air(p, up); var q: float = p[0] * 0.011 + p[2] * 0.009; var h: float = p[1] * 0.013
	var gx := sin(q + t * 0.9) + 0.6 * sin(q * 2.3 - t * 1.7 + h) + 0.35 * sin(q * 5.1 + t * 3.1); var gz := sin(q * 0.8 - t * 0.7 + 2) + 0.6 * sin(q * 2.9 + t * 1.3 + 1) + 0.35 * sin(q * 4.7 - t * 2.7); var gy := sin(q * 1.4 + t * 0.6 + 4) + 0.7 * sin(q * 3.7 - t * 2.1 + h * 2)
	var out := PackedFloat64Array([-sin(a) * mean * k + gx * g * 0.5, gy * g * 0.42 * _smooth(3, 60, up), cos(a) * mean * k + gz * g * 0.5, (sin(q * 1.9 + t * 1.6 + 1.3) + 0.6 * sin(q * 4.3 - t * 2.9)) * g * 0.05 * _smooth(3, 40, up)])
	# short sharp bumps on top of the long swells
	var b := g * 0.2 * _smooth(3, 40, up); out[0] += sin(q * 13 + t * 4.1) * b * 0.6; out[1] += (sin(q * 17 - t * 5.3 + h * 5) + 0.7 * sin(q * 29 + t * 7.7)) * b * 0.7; rough = g
	if cell.on:
		var dx: float = p[0] - cell.x; var dz: float = p[2] - cell.z; var r: float = Vector2(dx, dz).length() / cell.R
		if r < 3:
			var e := exp(-r * r); var low := 1 - _smooth(120, 700, up); var vr: float = cell.A * 1.9 * r * e * low / maxf(r * cell.R, 1.0); out[0] += dx * vr; out[2] += dz * vr; out[1] -= cell.A * 0.62 * e * _smooth(5, 220, up) * (1 - _smooth(900, 1700, up))
	return out

## every picture: the runway gets wet or white little by little, rain and snow fall round the camera, lightning lights the sky
var wipe := 1.0      # the wipers keep that much of the rain
func update(dt: float, cam: Vector3, me: PackedFloat64Array) -> void:
	clock += dt; _shear_now(me)
	var k := 1 - exp(-dt / 2.5); wet_now += (W.get("wet", 0.0) - wet_now) * k * 0.4; snow_now += (W.get("snow", 0.0) - snow_now) * k * 0.4; fall_now += (maxf(W.get("rain", 0.0), W.get("snow", 0.0)) - fall_now) * minf(1, k * 3)
	World.wet = wet_now > 0.35; World.grip = 0.42 if snow_now > 0.4 else (0.62 if World.wet else 1.0)
	murk += ((3.0 / W.see if W.has("see") else 0.0) - murk) * k
	var snowing := snow_now > 0.4 and not W.has("rain"); var wd := wind(PackedFloat64Array([cam.x, cam.y, cam.z]), clock)
	rain.emitting = false; snow.emitting = false
	# drops: fall and wind, seen from a moving camera (the box wraps round you, so the same few thousand drops are always near)
	var fall := 1.3 if snowing else 8.5; var cv := cam - last_cam; last_cam = cam; var jump := cv.length() > 40.0 or not had_cam or dt <= 0.0; had_cam = true; var vel := Vector3.ZERO if jump else cv / maxf(dt, 0.001)
	var D := Vector3(wd[0] * dt, -fall * dt, wd[2] * dt)
	for i in 3: drop_off[i] = fposmod(drop_off[i] + (D[i] - (0.0 if jump else cv[i])) / 22.0, 1.0)
	var run := Vector3(wd[0] - vel.x, -fall - vel.y, wd[2] - vel.z) * (0.006 if snowing else 0.02)
	if run.length() > 2.2: run = run.normalized() * 2.2
	drop_mat.set_shader_parameter("u_off", drop_off); drop_mat.set_shader_parameter("u_run", run); drop_mat.set_shader_parameter("u_kind", 1.0 if snowing else 0.0); drop_mat.set_shader_parameter("u_amt", minf(1.0, fall_now * 1.6) * (1.0 - 0.6 * _smooth(110, 330, vel.length())))
	drop_mat.set_shader_parameter("u_pix", 1.7 * tan(deg_to_rad(fov) / 2.0) / maxf(float(get_viewport().size.y) * get_viewport().scaling_3d_scale, 300.0)); drop_mat.set_shader_parameter("u_in", near)
	drops.visible = fall_now > 0.02 and near < 9.0; drops.global_position = cam; drops.multimesh.visible_instance_count = roundi(drop_n * clampf(0.25 + fall_now * 0.75, 0, 1))
	var cover: float = W.get("cover", 0.0); deck.visible = cover > 0.0; deck.global_position = Vector3(cam.x, 1750.0, cam.z); deck_mat.set_shader_parameter("u_cov", (1.25 if cover >= 1.0 else 0.62) if cover > 0.0 else 0.0); deck_mat.set_shader_parameter("u_low", 1.0 if W.get("bolt", false) else 0.0)
	# rain on the glass: what the air that blows over it does to the drops
	var gv := Vector3(vel.x - wd[0], vel.y, vel.z - wd[2]).length(); glass.global_position = cam; glass.visible = inside and glassy and not snowing and fall_now > 0.02
	if glass.visible:
		carried = fmod(carried + dt * minf(5.0, 0.4 + gv * 0.036), 900.0); glass_mat.set_shader_parameter("drop", fall_now * wipe); glass_mat.set_shader_parameter("blow", Vector4(1 - _smooth(11, 27, gv), _smooth(9, 24, gv), _smooth(35, 230, gv), carried)); glass_mat.set_shader_parameter("seat", seat)
	rain.global_position = cam + Vector3(0, 14, 0); snow.global_position = cam + Vector3(0, 6, 0)
	rain.direction = Vector3(wd[0] / 28.0, -1, wd[2] / 28.0).normalized(); snow.direction = Vector3(wd[0] / 2.0, -1, wd[2] / 2.0).normalized()
	flash = maxf(0.0, flash - dt * 4.5)
	if W.get("bolt", false):
		next_bolt -= dt
		if next_bolt <= 0: next_bolt = 4 + randf() * 9; flash = 1.0

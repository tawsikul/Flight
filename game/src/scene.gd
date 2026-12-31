extends Node3D
const World = preload("res://src/world.gd")
const Airport = preload("res://src/airport.gd")
const Lamps = preload("res://src/lamps.gd")
## The times of day (TIMES in gfx.js): where the sun stands. The colours of sky and light for each are set by hand here to come
## close to the browser game, which works them out from the air itself.
const TIMES := {"morning": {"name": "Morning", "el": 24.0, "az": 118.0}, "noon": {"name": "Midday", "el": 56.0, "az": 160.0}, "sunset": {"name": "Sunset", "el": 5.5, "az": 262.0}, "dusk": {"name": "Dusk", "el": -1.5, "az": 268.0}, "night": {"name": "Night", "el": 40.0, "az": 148.0}}
const LOOK := {      # sky top, sky at the horizon, sunlight colour and strength, light from the sky, picture brightness, haze colour, how dark for the lamps
	"morning": [Color(0.16, 0.36, 0.72), Color(0.62, 0.76, 0.90), Color(1.0, 0.955, 0.88), 1.05, 0.62, 0.92, Color(0.68, 0.78, 0.90), 0.0],
	"noon": [Color(0.13, 0.33, 0.74), Color(0.60, 0.76, 0.93), Color(1.0, 0.98, 0.94), 1.12, 0.66, 0.88, Color(0.68, 0.79, 0.92), 0.0],
	"sunset": [Color(0.42, 0.55, 0.74), Color(0.80, 0.76, 0.70), Color(1.0, 0.80, 0.62), 0.78, 1.0, 1.0, Color(0.78, 0.74, 0.72), 0.15],
	"dusk": [Color(0.30, 0.30, 0.48), Color(0.72, 0.56, 0.62), Color(0.80, 0.60, 0.70), 0.14, 0.70, 1.0, Color(0.45, 0.38, 0.48), 0.75],
	"night": [Color(0.015, 0.03, 0.09), Color(0.05, 0.08, 0.16), Color(0.55, 0.66, 1.0), 0.30, 0.40, 1.15, Color(0.04, 0.06, 0.11), 1.0]}
var dark_k := 0.0; var ground_mats: Array = []; var wx := {"cover": 0.0, "light": 1.0, "murk": 0.0, "flash": 0.0}
var time_id := "morning"; var lamps: Lamps; var sky_mat: ProceduralSkyMaterial
## Everything you see of the island: ground, sea, runways, sky and sun.

const CH := 32                 # cells in one piece of ground
const LODS := [[32, 0.0, 2600.0], [16, 2600.0, 6200.0], [8, 6200.0, 13000.0], [4, 13000.0, 0.0]]
var sun: DirectionalLight3D
var env: Environment
var detail: Texture2D

func _ready() -> void:
	detail = load("res://tex/detail.webp"); mobile = RenderingServer.get_current_rendering_method() != "gl_compatibility"
	_sky(); _land(); _sea(); _airports()
	if mobile:      # plain light from the sky in the colour of the hour, the film curve of the browser game, pale haze
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.tonemap_mode = Environment.TONE_MAPPER_ACES; env.fog_aerial_perspective = 0.2; sky_mat.sky_curve = 0.18
	lamps = Lamps.new(); add_child(lamps); set_time(time_id)

## what the weather does to the light and the ground (cover 0..1, light 0..1, murk = 3 / how far you see, wet, snow, a flash of lightning)
var shadows := true      # the graphics level may switch them off
func set_weather(cover: float, light: float, murk: float, wet: float, snow: float, flash: float) -> void:
	var same: bool = absf(wx.cover - cover) < 0.002 and absf(wx.light - light) < 0.002 and absf(wx.murk - murk) < 0.000002 and absf(wx.flash - flash) < 0.01
	for m in ground_mats: (m as ShaderMaterial).set_shader_parameter("u_wet", wet); (m as ShaderMaterial).set_shader_parameter("u_snow", snow)
	if same: return
	wx = {"cover": cover, "light": light, "murk": murk, "flash": flash}; set_time(time_id)

# ---------- the real time of day at a place (sunAt, daylight in gfx.js) ----------
var sun0 := {"el": 24.0, "az": 118.0}
## where the sun stands at a moment (seconds since 1970) over a place
static func sun_at(secs: float, lat: float, lon: float) -> Dictionary:
	var R := PI / 180.0; var n := secs / 86400.0 - 10957.5; var L := fmod(280.46 + 0.9856474 * n, 360.0); var g := (357.528 + 0.9856003 * n) * R; var l := (L + 1.915 * sin(g) + 0.02 * sin(2 * g)) * R; var ob := 23.439 * R
	var dec := asin(sin(ob) * sin(l)); var ra := atan2(cos(ob) * sin(l), cos(l)); var st := (280.46062 + 360.98564737 * n + lon) * R; var H := st - ra; var f := lat * R
	var el := asin(sin(f) * sin(dec) + cos(f) * cos(dec) * cos(H)); var az := atan2(-sin(H), tan(dec) * cos(f) - sin(f) * cos(H)); return {"el": el / R, "az": fposmod(az / R + 360.0, 360.0)}
func set_sun(o: Dictionary) -> void:
	sun0 = o
	if time_id == "live": set_time("live")
## the look for any height of the sun: between the hand-made ones on either side
func _live_look() -> Array:
	var el: float = sun0.el
	if el < -7: return _tab().night
	var steps := [[-7.0, "night"], [-1.5, "dusk"], [5.5, "sunset"], [24.0, "morning"], [56.0, "noon"]]; var e := minf(56.0, el); var i := 1
	while steps[i][0] < e: i += 1
	var a: Array = _tab()[steps[i - 1][1]]; var b: Array = _tab()[steps[i][1]]; var k := clampf((e - steps[i - 1][0]) / (steps[i][0] - steps[i - 1][0]), 0, 1); var out := []
	for j in a.size(): out.append((a[j] as Color).lerp(b[j], k) if a[j] is Color else lerpf(a[j], b[j], k))
	return out
## The same for the renderer that iPad, phones and PC use ("mobile"). It lights and tones a scene differently from the one the web
## uses, so it has numbers of its own. They were found by measuring the browser game's pictures at each time of day and turning the
## colours back into scene light (check/inv.py): with the same film curve (ACES at 0.861) and the same last touches (film.gdshader),
## equal light gives an equal picture. Two more per row: the colour of the light from the sky, and how much thicker the haze is.
const LOOK_M := {
	"morning": [Color(0.385, 0.53, 0.71), Color(0.66, 0.79, 0.92), Color(1.0, 0.91, 0.81), 1.46, 0.50, 0.861, Color(0.80, 0.80, 0.78), 0.0, Color(0.95, 1.0, 1.16), 3.0],
	"noon": [Color(0.378, 0.535, 0.73), Color(0.65, 0.80, 0.945), Color(1.0, 0.93, 0.875), 1.06, 0.68, 0.861, Color(0.84, 0.84, 0.82), 0.0, Color(0.966, 1.0, 1.137), 3.0],
	"sunset": [Color(0.434, 0.537, 0.658), Color(0.76, 0.77, 0.77), Color(1.0, 0.76, 0.56), 0.85, 0.34, 0.861, Color(0.56, 0.606, 0.585), 0.15, Color(0.996, 1.0, 1.10), 3.0],
	"dusk": [Color(0.41, 0.397, 0.48), Color(0.686, 0.572, 0.596), Color(0.85, 0.60, 0.70), 0.10, 0.165, 0.861, Color(0.39, 0.36, 0.40), 0.75, Color(1.0, 0.95, 1.05), 3.0],
	"night": [Color(0.07, 0.14, 0.235), Color(0.195, 0.258, 0.339), Color(0.90, 0.93, 1.0), 0.12, 0.06, 0.861, Color(0.24, 0.255, 0.275), 1.0, Color(0.95, 0.97, 1.05), 3.0]}
const MK := 0.375      # the same tar comes out this much too bright there
var mobile := false
func _tab() -> Dictionary: return LOOK_M if mobile else LOOK
func set_time(id: String) -> void:
	if not TIMES.has(id) and id != "live": id = "morning"
	time_id = id; var live := id == "live"; var moon: bool = live and sun0.el < -7
	var t: Dictionary = ({"el": TIMES.night.el, "az": fposmod(sun0.az + 150.0, 360.0)} if moon else sun0) if live else TIMES[id]; var k: Array = _live_look() if live else _tab()[id]; var el := deg_to_rad(t.el); var az := deg_to_rad(t.az)
	var to_sun := Vector3(sin(az) * cos(el), sin(el), -cos(az) * cos(el))      # north is -z, east is +x
	if id == "dusk" or (live and not moon and sun0.el < 2.0): to_sun = Vector3(to_sun.x, 0.035, to_sun.z).normalized()      # the sun is just under the edge of the world: the last light comes in flat
	sun.look_at_from_position(Vector3.ZERO, -to_sun, Vector3.UP); sun.light_color = k[2]; sun.light_energy = k[3]
	sky_mat.sky_top_color = k[0]; sky_mat.sky_horizon_color = k[1]; sky_mat.ground_horizon_color = (k[1] as Color).lerp(k[0], 0.15); sky_mat.ground_bottom_color = (k[0] as Color).lerp(Color(0.2, 0.25, 0.22), 0.5) * (1.0 if k[7] < 0.5 else 0.3)
	env.ambient_light_energy = k[4]; env.ambient_light_color = k[8] if mobile else (Color(0.80, 0.80, 0.78) as Color).lerp(k[0], 0.5 * k[7]); env.tonemap_exposure = k[5]; env.fog_light_color = k[6]
	# the weather on top: a grey sky lets less light through, murk closes the view in
	var cover: float = wx.cover; var light: float = wx.light; var grey := Color(0.58, 0.60, 0.63) * (0.35 + 0.65 * light) * ((k[1] as Color).get_luminance() / 0.74 if k[7] > 0.3 else 1.0)
	sky_mat.sky_top_color = (k[0] as Color).lerp(grey * 0.82, cover); sky_mat.sky_horizon_color = (k[1] as Color).lerp(grey, cover); sky_mat.ground_horizon_color = sky_mat.sky_horizon_color.lerp(sky_mat.sky_top_color, 0.15)
	sun.light_energy = k[3] * (1 - 0.88 * cover) * lerpf(1.0, light, 0.5); env.ambient_light_energy = k[4] * lerpf(1.0, 0.55 + 0.6 * light, cover) + 2.5 * wx.flash; sun.shadow_enabled = shadows and cover < 0.9
	env.fog_density = 0.000035 * (k[9] if mobile else 1.0) + wx.murk * 0.55; env.fog_light_color = (k[6] as Color).lerp(grey, maxf(cover, clampf(wx.murk * 400.0, 0, 1))); env.fog_sky_affect = clampf(wx.murk * 900.0, 0, 1)
	dark_k = maxf(k[7], cover * (1 - light) * 0.9)
	if lamps: lamps.set_dark(dark_k)
	_tune()
	sky_mat.sky_cover = _stars() if (id == "night" or moon) else null; sky_mat.sky_cover_modulate = Color(1.4, 1.4, 1.4, 1) if mobile else Color(1, 1, 1, 1)

static var star_tex: ImageTexture
## the stars: a picture of the whole sky, made once
static func _stars() -> ImageTexture:
	if star_tex == null:
		var im := Image.create(2048, 1024, false, Image.FORMAT_RGB8); im.fill(Color.BLACK); var rng := RandomNumberGenerator.new(); rng.seed = 7
		for i in 6000:
			var y := int(acos(rng.randf_range(-1, 1)) / PI * 1023); var x := rng.randi_range(0, 2047); var b := pow(rng.randf(), 3.0) * 0.9 + 0.1
			im.set_pixel(x, y, Color(b, b, b * rng.randf_range(0.85, 1.0)))
			if b > 0.6: im.set_pixel((x + 1) % 2048, y, Color(b, b, b) * 0.5)
		star_tex = ImageTexture.create_from_image(im)
	return star_tex

func _sky() -> void:
	sky_mat = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.16, 0.36, 0.72); sky_mat.sky_horizon_color = Color(0.62, 0.76, 0.90); sky_mat.sky_curve = 0.12
	sky_mat.ground_bottom_color = Color(0.20, 0.25, 0.22); sky_mat.ground_horizon_color = Color(0.62, 0.74, 0.86); sky_mat.ground_curve = 0.05
	sky_mat.sun_angle_max = 6.0; sky_mat.sun_curve = 0.12; sky_mat.energy_multiplier = 1.0
	var sky := Sky.new(); sky.sky_material = sky_mat; sky.radiance_size = Sky.RADIANCE_SIZE_128; sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env = Environment.new(); env.background_mode = Environment.BG_SKY; env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.ambient_light_energy = 0.62; env.ambient_light_sky_contribution = 0.45; env.ambient_light_color = Color(0.80, 0.80, 0.78); env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC; env.tonemap_white = 7.0; env.tonemap_exposure = 0.92
	env.fog_enabled = true; env.fog_mode = Environment.FOG_MODE_EXPONENTIAL; env.fog_density = 0.000035; env.fog_aerial_perspective = 0.85; env.fog_sky_affect = 0.0; env.fog_light_color = Color(0.68, 0.78, 0.90); env.fog_sun_scatter = 0.15
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	sun = DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-38, -125, 0); sun.light_color = Color(1.0, 0.955, 0.88); sun.light_energy = 1.05
	sun.shadow_enabled = true; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS; sun.directional_shadow_max_distance = 900.0; sun.directional_shadow_split_1 = 0.06; sun.directional_shadow_split_2 = 0.18; sun.directional_shadow_split_3 = 0.45; sun.shadow_bias = 0.04; sun.shadow_normal_bias = 1.5; sun.directional_shadow_blend_splits = true
	add_child(sun)

static func grid(q: int, step: float) -> ArrayMesh:
	# a flat square of q x q cells from 0 to 1, with one more ring round it that hangs down (y = step) to hide the joins between coarse and fine pieces
	var W := q + 3; var pos := PackedVector3Array(); var idx := PackedInt32Array()
	for j in range(-1, q + 2):
		for i in range(-1, q + 2):
			var e := i < 0 or j < 0 or i > q or j > q
			pos.append(Vector3(clampf(i, 0, q) / float(q), step if e else 0.0, clampf(j, 0, q) / float(q)))
	for j in W - 1:
		for i in W - 1:
			var a := j * W + i; var b := a + 1; var c := a + W; var d := c + 1
			idx.append_array(PackedInt32Array([a, b, c, b, d, c]))
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = pos; arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); return m

func _land() -> void:
	var N: int = World.N; var V1 := N + 1
	var img := Image.create_from_data(V1, V1, false, Image.FORMAT_RF, World.heights.to_byte_array())
	var hgt := ImageTexture.create_from_image(img)
	var mat := ShaderMaterial.new(); mat.shader = load("res://shaders/land.gdshader"); ground_mats.append(mat)
	mat.set_shader_parameter("u_hgt", hgt); mat.set_shader_parameter("u_slope", load("res://tex/slope.webp")); mat.set_shader_parameter("u_cover", load("res://tex/cover.webp")); mat.set_shader_parameter("u_detail", detail)
	mat.set_shader_parameter("t_field", load("res://tex/field.webp")); mat.set_shader_parameter("t_wood", load("res://tex/wood.webp")); mat.set_shader_parameter("t_rock", load("res://tex/rock.webp"))
	mat.set_shader_parameter("u_size", World.SIZE); mat.set_shader_parameter("u_n", float(N))
	var meshes := []
	for l in LODS: meshes.append(grid(l[0], float(CH / l[0])))
	var cs: float = CH * World.CELL; var n := N / CH
	for cj in n:
		for ci in n:
			var lo := 1e9; var hi := -1e9
			for j in range(cj * CH, cj * CH + CH + 1, 2):
				for i in range(ci * CH, ci * CH + CH + 1, 2):
					var h := World.heights[j * V1 + i]; lo = minf(lo, h); hi = maxf(hi, h)
			if hi < -3.0: continue                      # only sea bed here: the sea covers it
			for k in LODS.size():
				var mi := MeshInstance3D.new(); mi.mesh = meshes[k]; mi.material_override = mat
				mi.transform = Transform3D(Basis().scaled(Vector3(cs, 1, cs)), Vector3(-World.SIZE / 2 + ci * cs, 0, -World.SIZE / 2 + cj * cs))
				mi.custom_aabb = AABB(Vector3(0, lo - 120, 0), Vector3(1, hi - lo + 160, 1))
				mi.visibility_range_begin = LODS[k][1]; mi.visibility_range_end = LODS[k][2]; mi.visibility_range_begin_margin = 0.0; mi.visibility_range_end_margin = 0.0
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(mi)

func _sea() -> void:
	var N: int = World.N; var V1 := N + 1; var d := PackedByteArray(); d.resize(V1 * V1)
	for i in V1 * V1: d[i] = int(clampf(-World.heights[i], 0.0, 60.0) / 60.0 * 255.0)
	var dep := ImageTexture.create_from_image(Image.create_from_data(V1, V1, false, Image.FORMAT_L8, d))
	var mat := ShaderMaterial.new(); mat.shader = load("res://shaders/sea.gdshader"); mat.set_shader_parameter("u_waves", load("res://tex/waves.webp")); mat.set_shader_parameter("u_depth", dep); mat.set_shader_parameter("u_size", World.SIZE)
	var pm := PlaneMesh.new(); pm.size = Vector2(400000, 400000); pm.subdivide_width = 8; pm.subdivide_depth = 8
	var mi := MeshInstance3D.new(); mi.mesh = pm; mi.material_override = mat; mi.position.y = 0.0; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)

## a strip of paving that follows the ground: along/across in the airport's own directions
func _strip(a: Dictionary, al0: float, ac0: float, l: float, w: float, mat: Material, lift: float) -> void:
	var nl := maxi(1, int(ceil(l / 40.0))); var nw := maxi(1, int(ceil(w / 40.0)))
	var pos := PackedVector3Array(); var uv := PackedVector2Array(); var idx := PackedInt32Array(); var nrm := PackedVector3Array()
	for j in nl + 1:
		for i in nw + 1:
			var al := al0 - l / 2 + l * j / nl; var ac := ac0 - w / 2 + w * i / nw
			var x: float = a.x + al * a.dx - ac * a.dz; var z: float = a.z + al * a.dz + ac * a.dx
			pos.append(Vector3(x, World.height(x, z) + lift, z)); uv.append(Vector2(float(i) / nw, 1.0 - float(j) / nl)); nrm.append(Vector3.UP)
	for j in nl:
		for i in nw:
			var p := j * (nw + 1) + i; var q := p + 1; var r := p + nw + 1; var s := r + 1
			idx.append_array(PackedInt32Array([p, r, q, q, r, s]))
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = pos; arr[Mesh.ARRAY_TEX_UV] = uv; arr[Mesh.ARRAY_NORMAL] = nrm; arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new(); mi.mesh = m; mi.material_override = mat; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)

## the island and everything on it: away while you fly over the real Earth
func show_island(v: bool) -> void:
	for c in get_children():
		if not (c is WorldEnvironment or c is DirectionalLight3D): (c as Node3D).visible = v
func tar(tint: Vector3, slabs: bool, map: Texture2D = null) -> ShaderMaterial: return _tar(tint, slabs, map)
func _tar(tint: Vector3, slabs: bool, map: Texture2D = null) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/tarmac.gdshader"); ground_mats.append(m); m.set_shader_parameter("u_detail", detail); m.set_shader_parameter("tint", tint); m.set_shader_parameter("slabs", slabs)
	if map: m.set_shader_parameter("u_map", map); m.set_shader_parameter("has_map", true)
	if mobile: m.set_shader_parameter("mk", MK); m.set_shader_parameter("paint_k", 0.72)
	return m

func _airports() -> void:
	Airport.build_all(self)
	var asphalt := _tar(Vector3(0.100, 0.102, 0.106), false); var slab := _tar(Vector3(0.245, 0.24, 0.228), true); slab.set_shader_parameter("gain", 2.0)
	var yellow := StandardMaterial3D.new(); yellow.albedo_color = Color("c98a08"); yellow.roughness = 0.65
	var white := StandardMaterial3D.new(); white.albedo_color = Color("c4c4bd"); white.roughness = 0.65; var red := StandardMaterial3D.new(); red.albedo_color = Color("9c1f14"); red.roughness = 0.65
	for ai in World.AIRPORTS.size():
		var a: Dictionary = World.AIRPORTS[ai]
		for q in World.PAVED:
			if q[0] == ai: _strip(a, q[1], q[2], q[3], q[4], slab if q[5] == "apron" else asphalt, 0.012)
		_strip(a, 0, 0, a.len, a.wid, _tar(Vector3(0.088, 0.089, 0.093), false, load("res://tex/runway_%s.png" % str(a.name).to_lower())), 0.02)
		# the painted lines, as in the browser game
		var line := func(al: float, ac: float, l: float, w: float, m: Material = yellow) -> void: _strip(a, al, ac, l, w, m, 0.035)
		if ai == 0:
			line.call(0, 200, 3530, 0.35)
			for sd in [-12, 12]: line.call(0, 200 + sd, 3530, 0.25)
			for al in [-1750, -900, 0, 900, 1750]:
				line.call(al, 100, 0.35, 200); line.call(al, 52, 26, 0.35); line.call(al, 53.2, 26, 0.35)
				for i in 9: line.call(al - 12 + i * 3, 54.6, 1.5, 0.35)
			line.call(300, 262, 800, 0.35)
			for i in 7:
				var al := -30 + i * 110; line.call(al, 326, 0.35, 128); line.call(al, 388, 6, 0.5, white); line.call(al + 52, 345, 0.25, 130, red)
		else:
			line.call(-90, 46, 440, 0.25); line.call(120, 24, 0.25, 40)


## the look of this moment, whichever way the time was chosen
func look() -> Array: return _live_look() if time_id == "live" else _tab()[time_id]
func is_night() -> bool: return time_id == "night" or (time_id == "live" and sun0.el < -7)
## for test pictures: try other light numbers without changing the code (lk=sun:0.8,amb:0.5,...)
static var TUNE := {}
func _tune() -> void:
	if TUNE.is_empty(): return
	if TUNE.has("tr"): sky_mat.sky_top_color = Color(TUNE.tr, TUNE.tg, TUNE.tb)
	if TUNE.has("hr"): sky_mat.sky_horizon_color = Color(TUNE.hr, TUNE.hg, TUNE.hb); sky_mat.ground_horizon_color = sky_mat.sky_horizon_color
	if TUNE.has("fr"): env.fog_light_color = Color(TUNE.fr, TUNE.fg, TUNE.fb)
	if TUNE.has("curve"): sky_mat.sky_curve = TUNE.curve
	if TUNE.has("ap"): env.fog_aerial_perspective = TUNE.ap
	if TUNE.has("sunE"): sun.light_energy = TUNE.sunE
	if TUNE.has("ambE"): env.ambient_light_energy = TUNE.ambE
	if TUNE.has("sr"): sun.light_color = Color(TUNE.sr, TUNE.sg, TUNE.sb)
	if TUNE.has("ar"): env.ambient_light_color = Color(TUNE.ar, TUNE.ag, TUNE.ab)
	if TUNE.has("expA"): env.tonemap_exposure = TUNE.expA
	if TUNE.has("mk"):
		for gm in ground_mats: (gm as ShaderMaterial).set_shader_parameter("mk", TUNE.mk)
	if TUNE.has("sun"): sun.light_energy *= TUNE.sun
	if TUNE.has("amb"): env.ambient_light_energy *= TUNE.amb
	if TUNE.has("src"): env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY if TUNE.src > 0.5 else Environment.AMBIENT_SOURCE_COLOR
	if TUNE.has("sc"): env.ambient_light_sky_contribution = TUNE.sc
	if TUNE.has("exp"): env.tonemap_exposure *= TUNE.exp
	if TUNE.has("tm"): env.tonemap_mode = int(TUNE.tm) as Environment.ToneMapper
	if TUNE.has("white"): env.tonemap_white = TUNE.white
	if TUNE.has("fog"): env.fog_density *= TUNE.fog
	if TUNE.has("refl"): env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY if TUNE.refl > 0.5 else Environment.REFLECTION_SOURCE_DISABLED
	if TUNE.has("sat"): env.adjustment_enabled = true; env.adjustment_saturation = TUNE.sat
	if TUNE.has("con"): env.adjustment_enabled = true; env.adjustment_contrast = TUNE.con

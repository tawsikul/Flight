extends MultiMeshInstance3D
## The lamps of the two airports (makeAirports in scenery.js): along the runway edges, green and red at its ends, the rows that lead
## in to the long runway, blue along the taxiway, the flood lamps on the masts, and the four lamps that show the right way down.
const World = preload("res://src/world.gd")
var mat: ShaderMaterial

var own: Array = []            # a real airport's lamps: given, not worked out from the island
func _ready() -> void:
	if not own.is_empty(): fill(own); mat.set_shader_parameter("curve", 1.0 / 12742000.0); return
	var pts: Array = []
	for ai in World.AIRPORTS.size():
		var a: Dictionary = World.AIRPORTS[ai]; var half: float = a.len / 2
		# [along, across, up, colour, strength, slope that turns it red (0 = never), shines towards]
		var L := func(al: float, ac: float, y: float, c: Color, st: float, papi := 0.0, dir := 0.0) -> void:
			pts.append([Vector3(a.x + a.dx * al - a.dz * ac, a.elev + y, a.z + a.dz * al + a.dx * ac), c, st, papi, dir * a.dx, dir * a.dz])
		var W := Color(1, 0.86, 0.62); var Gn := Color(0.15, 1, 0.35); var Rd := Color(1, 0.08, 0.04); var Bl := Color(0.12, 0.28, 1); var Wh := Color(1, 0.95, 0.85)
		var al := -half
		while al <= half:
			for sd in [-1, 1]: L.call(al, sd * (a.wid / 2 + 1), 0.35, W, 1.0)
			al += 60
		for i in range(-8, 9):
			for e in [-1, 1]: L.call(e * half, i * a.wid / 17.0, 0.3, Gn, 1.2, 0.0, e); L.call(e * (half - 1), i * a.wid / 17.0, 0.3, Rd, 1.0, 0.0, -e)
		if ai == 0:
			for e in [-1, 1]:
				for d in range(60, 901, 30):
					for i in range(-2, 3): L.call(e * (half + d), i * 1.2, 0.6, Wh, 1.8, 0.0, e)
				for i in range(-6, 7):
					if absi(i) > 2: L.call(e * (half + 300), i * 2.6, 0.6, Wh, 1.8, 0.0, e)
			al = -half
			while al <= half:
				for sd in [-1, 1]: L.call(al, 200 + sd * 14, 0.35, Bl, 0.5)
				al += 40
			for i in 8: L.call(-90 + i * 112, 416, 29, Color(1, 0.8, 0.5), 9.0)
		for e in [-1, 1]:
			for i in 4: L.call(e * (half - (120 if ai else 330)), -e * (a.wid / 2 + 15 + i * 9), 0.8, Color(1, 1, 1), 3.0, deg_to_rad(3.5 - i / 3.0), e)
	fill(pts)

## pts: [[place, colour, strength, slope that turns it red, shines towards x, z], ...]
func fill(pts: Array) -> void:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; var q := QuadMesh.new(); q.size = Vector2(1, 1); mm.mesh = q; mm.instance_count = pts.size()
	for i in pts.size():
		var p: Array = pts[i]; var c: Color = p[1]; mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(maxf(c.r, 0.001), maxf(c.g, 0.001), maxf(c.b, 0.001))), p[0])); mm.set_instance_custom_data(i, Color(p[3], p[4], p[5], p[2]))
	multimesh = mm; mat = ShaderMaterial.new(); mat.shader = load("res://shaders/runlamp.gdshader"); material_override = mat; cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-20000, -100, -20000), Vector3(40000, 3000, 40000))

func set_dark(k: float) -> void: mat.set_shader_parameter("dark", k)

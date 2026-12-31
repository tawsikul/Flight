extends MultiMeshInstance3D
const Rng = preload("res://src/rng.gd")
## Fair-weather clouds over the island: 74 heaps of soft puffs, in the same places as in the browser game.
const WR := 40000.0
var heaps: Array = []      # [centre: Vector3, puffs: Array of [x, y, z, size, picture, up, turn]]
var n := 0
var tick := 0
var mat: ShaderMaterial
var puffs := 1.0       # how many of the single clouds the weather has (0..1)

func _ready() -> void:
	var r := Rng.new(21)
	for i in 74:
		var cx := (r.next() - 0.5) * WR; var cz := (r.next() - 0.5) * WR; var base := 1750 + r.next() * 260; var R0 := 380 + r.next() * r.next() * 1100; var tall := 0.32 + r.next() * 0.5; var cnt := 12 + int(R0 / 50)
		var L: Array = []; var mid := Vector3.ZERO
		for k in cnt:
			var a := r.next() * 6.283; var d := sqrt(r.next()) * R0; var e := 1 - d / R0; var h := r.next() * R0 * tall * (0.25 + e); var s := R0 * (0.34 + r.next() * 0.3) * (0.62 + e * 0.5)
			var p := [cx + cos(a) * d, base + h + s * 0.22, cz + sin(a) * d * 0.8, s, float(int(r.next() * 16)), minf(1, (h + s * 0.35) / (R0 * tall)), r.next() * 6.28]
			L.append(p); mid += Vector3(p[0], p[1], p[2]) / cnt
		heaps.append([mid, L, i]); n += cnt
	var qm := QuadMesh.new(); qm.size = Vector2(2, 2)
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = qm; mm.instance_count = n; multimesh = mm
	mat = ShaderMaterial.new(); mat.shader = load("res://shaders/cloud.gdshader"); mat.set_shader_parameter("t_c", load("res://tex/cloud.webp")); material_override = mat
	custom_aabb = AABB(Vector3(-WR, 0, -WR), Vector3(2 * WR, 6000, 2 * WR)); cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func set_sun(_d: Vector3) -> void: pass
## the light on the clouds: from the sun, from the sky above and from the sky at the side
func set_light(_sun_e: Color, _up: Color, _side: Color) -> void: pass      # the shader reads the shared light now (air.gd)

## The clouds' shadows on the ground: a picture of the whole cloud field from above (the "shade" canvas of terrain.js), which every shader
## that knows the sun can look up (cloud_shade in air.gdshaderinc).
func shade_picture() -> ImageTexture:
	var S := 512; var px := PackedFloat32Array(); px.resize(S * S)
	for h in heaps:
		for p in h[1]:
			var gx: float = (p[0] / WR + 0.5) * S; var gz: float = (p[2] / WR + 0.5) * S; var gr: float = p[3] / WR * S * 0.95; var r := int(ceil(gr))
			for dz in range(-r, r + 1):
				for dx in range(-r, r + 1):
					var x := int(floor(gx)) + dx; var z := int(floor(gz)) + dz; var d := Vector2(x + 0.5 - gx, z + 0.5 - gz).length()
					if d >= gr: continue
					var i := posmod(z, S) * S + posmod(x, S); px[i] += (1.0 - px[i]) * 0.34 * (1.0 - d / gr)
	var by := PackedByteArray(); by.resize(S * S)
	for i in S * S: by[i] = int(clampf(px[i], 0, 1) * 255.0)
	var im := Image.create_from_data(S, S, false, Image.FORMAT_L8, by); im.generate_mipmaps(); return ImageTexture.create_from_image(im)

## far ones first, so near ones cover them
func update(p: Vector3) -> void:
	tick += 1
	if tick % 20 != 1: return
	var order: Array = []
	for h in heaps: order.append([(h[0] as Vector3).distance_squared_to(p), h])
	order.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var buf := PackedFloat32Array(); buf.resize(n * 16); var o := 0; var left := order.size()
	for e in order:
		var L: Array = e[1][1]; left -= 1
		if left < 8:      # the heaps round you: their own puffs in order too
			L = L.duplicate(); L.sort_custom(func(a: Array, b: Array) -> bool: return Vector3(a[0], a[1], a[2]).distance_squared_to(p) > Vector3(b[0], b[1], b[2]).distance_squared_to(p))
		var there: bool = e[1][2] < ceili(74 * puffs)
		for q in L:
			buf[o] = 1; buf[o + 3] = q[0]; buf[o + 5] = 1; buf[o + 7] = q[1]; buf[o + 10] = 1; buf[o + 11] = q[2]; buf[o + 12] = q[4]; buf[o + 13] = q[5]; buf[o + 14] = q[6]; buf[o + 15] = q[3] if there else 0.0; o += 16
	multimesh.buffer = buf

extends MultiMeshInstance3D
const World = preload("res://src/world.gd")
const Rng = preload("res://src/rng.gd")
## Blades of grass round the camera when it is low (scenery.js "real grass blades"), on the island and over the real Earth. Only the tiles in front of you are drawn.
const GS := 0.4; const B := 12; const TILE := GS * B; const NP := 64
var mat: ShaderMaterial; var forest; var near := 26.4; var on := true
var pat := PackedFloat32Array(); var mark := PackedInt32Array(); var tex: ImageTexture; var img: Image; var last := Vector2i(1 << 30, 0); var more := true; var roll := 0

func _ready() -> void:
	mat = ShaderMaterial.new(); mat.shader = load("res://shaders/grass.gdshader"); mat.set_shader_parameter("u_detail", load("res://tex/detail.webp")); material_override = mat; cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; custom_aabb = AABB(Vector3.ONE * -1e6, Vector3.ONE * 2e6)
	pat.resize(NP * NP * 2); mark.resize(NP * NP * 2); reset(); img = Image.create_from_data(NP, NP, false, Image.FORMAT_RGF, pat.to_byte_array()); tex = ImageTexture.create_from_image(img); mat.set_shader_parameter("u_pat", tex); visible = false
func build(level: String) -> void:
	on = level != "low"; near = 26.4 if level == "high" else 14.4
	if not on: visible = false; return
	var nb := 8 if level == "high" else 6; var r := Rng.new(77); var V := PackedVector3Array(); var N := PackedVector3Array(); var U := PackedVector2Array(); var U2 := PackedVector2Array(); var I := PackedInt32Array(); var blades := []
	for b in nb: var a := float(b) / nb * 6.283 + r.next(); var d := 0.06 + 0.2 * r.next(); var f := r.next() * 6.283; blades.append([a, d, f, 0.55 + 0.45 * r.next(), r.next()])
	for j in B:
		for i in B:
			for q in blades:
				var o := V.size()
				for ts in [[0.0, -1.0], [0.0, 1.0], [0.52, -0.8], [0.52, 0.8], [1.0, 0.0]]: V.append(Vector3(cos(q[0]) * q[1], ts[0], sin(q[0]) * q[1])); N.append(Vector3(cos(q[2]), ts[1], sin(q[2]))); U.append(Vector2(q[3], q[4])); U2.append(Vector2(i, j))
				for k in [0, 1, 2, 1, 3, 2, 2, 3, 4]: I.append(o + k)
	var ar := []; ar.resize(Mesh.ARRAY_MAX); ar[Mesh.ARRAY_VERTEX] = V; ar[Mesh.ARRAY_NORMAL] = N; ar[Mesh.ARRAY_TEX_UV] = U; ar[Mesh.ARRAY_TEX_UV2] = U2; ar[Mesh.ARRAY_INDEX] = I
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = m; mm.instance_count = 160; mm.visible_instance_count = 0; multimesh = mm; mat.set_shader_parameter("u_range", near)
## the ground was moved or changed: look at all of it again
func reset() -> void: mark.fill(-2147483648); more = true
func _amount(x: float, z: float) -> float:
	if World.paved(x, z) or World.is_water(x, z): return 0.0
	if forest.ext != null: return clampf(forest.cov(x, z, 1, forest.ext), 0, 1)
	var h := World.land(x, z)
	if h < 4.0 or forest.cov(x, z, 2) > 0.4: return 0.0
	var k := 1.0 - 0.45 * smoothstep(0.35, 0.62, forest.cov(x, z, 0)); var e := 1e9
	for a in World.AIRPORTS: var q: Vector2 = World.on_runway(a, x, z); e = minf(e, maxf(absf(q.x) - a.len / 2.0, absf(q.y) - a.wid / 2.0))
	return k * lerpf(0.60, 1.0, smoothstep(0.0, 60.0, e))      # mown beside the runway
func update(cam: Camera3D, snow: float, wash: Vector4) -> void:
	if not on or multimesh == null: return
	var p := cam.global_position; var g := World.height(p.x, p.z)
	if p.y - g > 18.0 or p.y < g - 2.0: visible = false; return
	var fw := -cam.global_transform.basis.z; var f2 := Vector2(fw.x, fw.z); f2 = f2.normalized() if f2.length() > 0.05 else Vector2(0, -1); var mid := Vector2(p.x, p.z) + f2 * near * 0.7
	# the map scrolls with you: only squares that are new get worked out, a limited number each frame
	var x0 := floori(mid.x) - NP / 2; var z0 := floori(mid.y) - NP / 2; var n := 0; var real: bool = forest.ext != null
	if real and not forest.ext.cover_ready(x0, z0, NP): visible = false; return
	if more or last != Vector2i(x0, z0):
		last = Vector2i(x0, z0); more = false
		for dj in NP:
			var z := z0 + dj
			for di in NP:
				var x := x0 + di; var o := ((z & 63) * NP + (x & 63)) * 2
				if mark[o] == x and mark[o + 1] == z: continue
				if n >= 420: pat[o + 1] = 0.0; more = true; continue
				n += 1; mark[o] = x; mark[o + 1] = z; pat[o] = World.height(x, z); pat[o + 1] = _amount(x, z)
	if real:      # the real ground gets finer while the map loads: look at a few squares again every frame
		for q in 24: roll = (roll + 1) % (NP * NP); var x := x0 + roll % NP; var z := z0 + roll / NP; var o := ((z & 63) * NP + (x & 63)) * 2; pat[o] = World.height(x, z); pat[o + 1] = _amount(x, z); n += 1
	if n > 0: img.set_data(NP, NP, false, Image.FORMAT_RGF, pat.to_byte_array()); tex.update(img)
	# the tiles you can see
	var i0 := floori((mid.x - near) / TILE); var i1 := floori((mid.x + near) / TILE); var j0 := floori((mid.y - near) / TILE); var j1 := floori((mid.y + near) / TILE); var c := 0; var vs := cam.get_viewport().get_visible_rect().size
	var half := atan(tan(deg_to_rad(cam.fov) / 2.0) * sqrt(1.0 + pow(vs.x / vs.y, 2.0))); var cs := cos(minf(half, 1.5))
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var x := (i + 0.5) * TILE; var z := (j + 0.5) * TILE
			if Vector2(x - mid.x, z - mid.y).length() > near + TILE * 0.72 or c >= multimesh.instance_count: continue
			var gy := pat[((floori(z) & 63) * NP + (floori(x) & 63)) * 2]; var d := Vector3(x, gy + 0.2, z) - p; var L := d.length()
			if L > 4.2 and d.dot(fw) + 3.9 < cs * L: continue
			multimesh.set_instance_transform(c, Transform3D(Basis.IDENTITY, Vector3(i * TILE, 0, j * TILE))); c += 1
	multimesh.visible_instance_count = c; visible = c > 0; mat.set_shader_parameter("u_eye", p); mat.set_shader_parameter("u_mid", mid); mat.set_shader_parameter("u_snow", snow); mat.set_shader_parameter("u_wash", wash)

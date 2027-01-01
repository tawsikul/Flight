extends Node3D
const WebMat := preload("res://src/webmat.gd")
const World = preload("res://src/world.gd")
const Rng = preload("res://src/rng.gd")
## The forest. The land is covered in square patches of trees, made as you come near, always the same trees in the same places (the browser game's rule).
## Far trees are crossed pictures; the ones right next to you are full models.

const T := 300.0
const KIND := [[15.5, 10.2], [15.0, 7.58], [13.0, 7.29], [16.0, 3.55], [22.0, 4.12], [9.0, 5.76]]
const THIN := 850.0
var K := 17; var STEP := 12.0; var NEAR := 105.0; var MANY := 110
var m := 25; var MAX := 625; var R := 0.0
var cover: PackedByteArray
var slots := {}            # Vector2i -> {mmi, n, c, r, data}
var pool: Array = []
var busy := {}
var done: Array = []
var lock := Mutex.new()
var card: ArrayMesh
var mat: ShaderMaterial
var close: Array = []      # per kind: [MultiMeshInstance3D, ...]
var last_pack := Vector3(1e9, 0, 0); var last_near := Vector3(1e9, 0, 0)
var clear: Array = []

func _ready() -> void:
	m = int(floor(T / STEP)); MAX = m * m; R = K * T / 2 - T * 0.6
	cover = FileAccess.get_file_as_bytes("res://data/cover.bin")
	for a in World.AIRPORTS: clear.append(a.len / 2 + 900)
	# two crossed pictures from the side and one from above
	var pos := PackedVector3Array(); var uv := PackedVector2Array(); var nrm := PackedVector3Array(); var idx := PackedInt32Array()
	for k in 3:
		for q in [[-1.0, 0.0], [1.0, 0.0], [1.0, 1.0], [-1.0, 1.0]]:
			var u: float = q[0]; var v: float = q[1]
			pos.append(Vector3(0.0 if k == 1 else u, -1.0 if k == 2 else v, 1 - 2 * v if k == 2 else (-u if k == 1 else 0.0)))
			var tv := v * 340.0 / 1365.0 if k == 2 else ((853.0 if k == 1 else 341.0) / 1365.0 + v * 512.0 / 1365.0)
			uv.append(Vector2(u * 0.5 + 0.5, 1.0 - tv)); nrm.append([Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)][k])
		var o := k * 4; idx.append_array(PackedInt32Array([o, o + 1, o + 2, o, o + 2, o + 3]))
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = pos; arr[Mesh.ARRAY_TEX_UV] = uv; arr[Mesh.ARRAY_NORMAL] = nrm; arr[Mesh.ARRAY_INDEX] = idx
	card = ArrayMesh.new(); card.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mat = ShaderMaterial.new(); mat.shader = load("res://shaders/treefar.gdshader"); mat.set_shader_parameter("t_far", load("res://models/tex/tree-far.webp")); mat.set_shader_parameter("t_farn", load("res://models/tex/tree-farn.webp")); mat.set_shader_parameter("u_near", 0.0); mat.set_shader_parameter("u_r", R)
	# The trees right next to you used to be simple built models. Now every tree is drawn from the photographs of real tree models
	# (tools/bake_trees.gd), which look better and cost less.

func _close_models() -> void:
	var sc: Node3D = (load("res://models/trees.glb") as PackedScene).instantiate()
	var sheet: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://models/trees.json"))
	for k in 6: close.append([])
	for e in sheet.meshes:
		var mi := sc.find_child(e.node, true, false) as MeshInstance3D
		if mi == null: continue
		var k := int(str(e.part).substr(1)); var leaf: bool = str(e.mat).begins_with("leaf")
		var s := StandardMaterial3D.new(); s.albedo_texture = load("res://models/tex/" + sheet.mats[e.mat].map); s.roughness = 0.95; s.vertex_color_use_as_albedo = true; s.cull_mode = BaseMaterial3D.CULL_DISABLED; s.metallic_specular = 0.1
		if leaf: s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; s.alpha_scissor_threshold = 0.42; s.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE; s.backlight_enabled = true; s.backlight = Color(0.25, 0.32, 0.12)
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = mi.mesh; mm.instance_count = MANY; mm.visible_instance_count = 0
		var o := MultiMeshInstance3D.new(); o.multimesh = mm; o.material_override = WebMat.of(s); o.custom_aabb = AABB(Vector3(-1e5, -1e3, -1e5), Vector3(2e5, 1e4, 2e5)); add_child(o); close[k].append(o)
	sc.free()

var on_replant := Callable()
var ext = null             # over the real Earth: the globe, which knows where trees may stand there
var epoch := 0
func cov(x: float, z: float, ch: int, e = null) -> float:
	if e != null: return e.cover(x, z, ch)
	var i := int((x / World.SIZE + 0.5) * 1024); var j := int((z / World.SIZE + 0.5) * 1024)
	return 0.0 if (i < 0 or j < 0 or i >= 1024 or j >= 1024) else cover[(j * 1024 + i) * 3 + ch] / 255.0

## works out one patch (on a helper thread): where its trees stand, which kind, how big
func _fill(key: Vector2i, ep: int) -> void:
	var d := _make(key, null); d.append(ep); lock.lock(); done.append(d); lock.unlock()
func _make(key: Vector2i, e) -> Array:
	var ti := key.x; var tj := key.y; var r := Rng.new(ti * 7919 + tj * 104729 + 5); var X := ti * T; var Z := tj * T
	var L: Array = []; var lo := 1e9; var hi := -1e9
	for j in m:
		for i in m:
			var x := X + (i + r.next()) * STEP; var z := Z + (j + r.next()) * STEP; var p := r.next(); var q := r.next(); var w := r.next()
			var f := cov(x, z, 0, e); var ok := p < maxf(0, f - 0.25) * 1.35
			if not ok and e == null and p < 0.012 + cov(x, z, 1) * 0.008:
				ok = cov(x, z, 2) < 0.4
				if ok:
					for k in World.AIRPORTS.size():
						var rr := World.on_runway(World.AIRPORTS[k], x, z)
						if absf(rr.x) < clear[k] + 600 and rr.y > -260 and rr.y < 520: ok = false; break
			if ok and e == null: for q3 in World.cleared: if Vector2(x - q3[0], z - q3[1]).length() < q3[2]: ok = false
			if not ok: continue
			var h := World.land(x, z)
			if (cov(x, z, 2, e) > 0.4) if e != null else (h < 5 or h > 1050 or cov(x, z, 2) > 0.55): continue
			var pine: bool = (w < e.pines(h)) if e != null else (h + (w - 0.5) * 260 > 210)
			var kind := (3 if q < 0.55 else 4) if pine else (0 if q < 0.42 else (1 if q < 0.74 else (2 if q < 0.86 else 5)))
			var sc := (0.72 + w * 0.6) * (0.7 if (h > 800 and e == null) else 1.0)
			var a := (ti * m + i) * 0.7548776662466927 + (tj * m + j) * 0.5698402909980532; var rk: float = a - floorf(a)
			L.append([rk, x, h - 0.25, z, sc, kind + rk * 0.98, fmod(q * 41, TAU)]); lo = minf(lo, h); hi = maxf(hi, h)
	L.sort_custom(func(a2: Array, b2: Array) -> bool: return a2[0] < b2[0])      # the ones that stay longest come first, so a far patch only shows the start of its list
	var buf := PackedFloat32Array(); buf.resize(MAX * 16)
	for n in L.size():
		var q2: Array = L[n]; var o := n * 16
		buf[o] = 1; buf[o + 3] = q2[1]; buf[o + 5] = 1; buf[o + 7] = q2[2]; buf[o + 10] = 1; buf[o + 11] = q2[3]; buf[o + 12] = q2[5]; buf[o + 13] = q2[6]; buf[o + 15] = q2[4]
	return [key, buf, L.size(), Vector3(X + T / 2, (lo + hi) / 2 + 9, Z + T / 2), Vector2(T * 0.72, (hi - lo) / 2 + 14).length()]
## start again: everywhere, or only in a box [x0, z0, x1, z1]
func replant(b = null) -> void:
	if on_replant.is_valid(): on_replant.call()
	for key in slots.keys():
		if b != null and (key.x * T > b[2] or key.x * T + T < b[0] or key.y * T > b[3] or key.y * T + T < b[1]): continue
		var s: Dictionary = slots[key]
		if s.mmi != null: s.mmi.visible = false; pool.append(s.mmi)
		slots.erase(key)
	if b == null: epoch += 1
	last_pack.x = 1e9; last_near.x = 1e9
func _put(d: Array, want: Dictionary) -> bool:
	var key: Vector2i = d[0]
	if not want.has(key): return false
	if d[2] == 0: slots[key] = {"mmi": null, "n": 0}; return false
	var o := _take(); o.multimesh.buffer = d[1]; o.custom_aabb = AABB(d[3] - Vector3(T * 0.6, d[4], T * 0.6), Vector3(T * 1.2, d[4] * 2, T * 1.2)); o.visible = true
	slots[key] = {"mmi": o, "n": d[2], "c": d[3], "r": d[4], "buf": d[1]}; return true

func _take() -> MultiMeshInstance3D:
	if pool.size(): return pool.pop_back()
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = card; mm.instance_count = MAX; mm.visible_instance_count = 0
	var o := MultiMeshInstance3D.new(); o.multimesh = mm; o.material_override = mat; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(o); return o

var tasks: Array = []
## leaving the game: let the helpers finish first, so none of them works on a forest that is gone
func _exit_tree() -> void:
	for id in tasks: WorkerThreadPool.wait_for_task_completion(id)
	tasks.clear()
func update(p: Vector3) -> void:
	if tasks.size() > 64:
		var left: Array = []
		for id in tasks:
			if WorkerThreadPool.is_task_completed(id): WorkerThreadPool.wait_for_task_completion(id)
			else: left.append(id)
		tasks = left
	visible = p.y < 5000
	var ci := int(floor(p.x / T - (K - 1) / 2.0)); var cj := int(floor(p.z / T - (K - 1) / 2.0)); var want := {}; var changed := false; var todo: Array = []
	for j in K:
		for i in K:
			var key := Vector2i(ci + i, cj + j); want[key] = true
			if slots.has(key) or busy.has(key): continue
			if ext == null: busy[key] = true; tasks.append(WorkerThreadPool.add_task(_fill.bind(key, epoch)))
			else: todo.append([Vector2((key.x + 0.5) * T - p.x, (key.y + 0.5) * T - p.z).length_squared(), key])
	for key in slots.keys():
		if not want.has(key):
			var s: Dictionary = slots[key]
			if s.mmi != null: s.mmi.visible = false; pool.append(s.mmi); changed = true
			slots.erase(key)
	lock.lock(); var got := done; done = []; lock.unlock()
	for d in got:
		busy.erase(d[0])
		if d[5] == epoch and ext == null and _put(d, want): changed = true
	if ext != null and todo.size() > 0:      # over the real Earth the nearest patches are worked out here, a few each picture, once the map of that place is in
		todo.sort_custom(func(a2: Array, b2: Array) -> bool: return a2[0] < b2[0]); var n := 0
		for q in todo.slice(0, 6):
			var key: Vector2i = q[1]
			if not ext.cover_ready(key.x * T, key.y * T, T): continue
			if _put(_make(key, ext), want): changed = true
			n += 1
			if n >= 2: break
	if changed or last_pack.distance_squared_to(p) > 900: _pack(p)
	if changed or last_near.distance_squared_to(p) > 9: _near(p)

## far patches show fewer of their trees
var density := 1.0      # the graphics level: how many of the far trees are drawn
func set_density(v: float) -> void: density = v; _pack(last_pack)
func _pack(p: Vector3) -> void:
	last_pack = p
	for key in slots:
		var s: Dictionary = slots[key]
		if s.mmi == null: continue
		var dn: float = maxf(0.0, s.c.distance_to(p) - s.r - 45)
		var keep := 1.0 if dn <= THIN else pow(THIN / dn, 1.2)
		s.mmi.multimesh.visible_instance_count = mini(s.n, int(ceil(s.n * (keep + 0.08) * density)) + 2)

## the trees right next to you are full models
func _near(p: Vector3) -> void:
	if close.is_empty(): last_near = p; return
	last_near = p; var cnt := [0, 0, 0, 0, 0, 0]
	for key in slots:
		var s: Dictionary = slots[key]
		if s.mmi == null or Vector2((key.x + 0.5) * T - p.x, (key.y + 0.5) * T - p.z).length() > NEAR + 230: continue
		var b: PackedFloat32Array = s.buf
		for i in s.n:
			var o: int = i * 16; var x := b[o + 3]; var y := b[o + 7]; var z := b[o + 11]
			if Vector3(x, y, z).distance_squared_to(p) > (NEAR + 5) * (NEAR + 5): continue
			var k := int(b[o + 12])
			if cnt[k] >= MANY: continue
			var an := b[o + 13]; var sc := b[o + 15]; var t := fposmod(an * 7.7, 1.0)
			var basis := Basis(Vector3.UP, an).scaled(Vector3(sc, sc, sc)) * Basis(Vector3(1, 0, 0), Vector3((fposmod(an * 3.7, 1.0) - 0.5) * 0.1, 1, (fposmod(an * 5.3, 1.0) - 0.5) * 0.1), Vector3(0, 0, 1))
			var tr := Transform3D(basis, Vector3(x, y, z)); var col := Color(0.78 + 0.52 * t, 0.86 + 0.27 * t, 0.84 + 0.10 * t)
			for q in close[k]: q.multimesh.set_instance_transform(cnt[k], tr); q.multimesh.set_instance_color(cnt[k], col)
			cnt[k] += 1
	for k in 6:
		for q in close[k]: q.multimesh.visible_instance_count = cnt[k]

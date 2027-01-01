extends SceneTree
# Takes the pictures the far trees are made of, from real tree models (Poly Haven, CC0): for each tree a view from the front, one
# from the side and one from above; each as colours, as surface directions and as depth. tools/trees_atlas.py puts them together.
# Run with the mobile renderer under xvfb: godot --path game --rendering-method mobile --rendering-driver vulkan -s tools/bake_trees.gd
const SRC := "/home/claude/ph/"; const OUT := "/tmp/trees/"
# [kind, model folder, file, node name part ("" = all), height in the game (m)]
# [kind, model folder, file, node name part ("" = all), height in the game (m), turned by (degrees), the picture that says where leaves are see-through]
const TREES := [[0, "jacaranda_tree", "jacaranda_tree_1k.gltf", "", 15.5, 0.0, "jacaranda_tree_leaves_alpha_1k.png"], [1, "island_tree_01", "island_tree_01_1k.gltf", "", 15.0, 0.0, "island_tree_01_leaves_alpha_1k.png"], [2, "island_tree_01", "island_tree_01_1k.gltf", "", 13.0, 115.0, "island_tree_01_leaves_alpha_1k.png"],
	[3, "fir_tree_01", "fir_tree_01_1k.gltf", "_b_", 16.0, 0.0, "fir_tree_01_twig_alpha_1k.png"], [4, "fir_tree_01", "fir_tree_01_1k.gltf", "_a_", 22.0, 0.0, "fir_tree_01_twig_alpha_1k.png"], [5, "tree_small_02", "tree_small_02_1k.gltf", "", 9.0, 0.0, "tree_small_02_leaves_alpha_1k.png"]]
const PASS := "shader_type spatial; render_mode unshaded, cull_disabled; uniform sampler2D t_col : source_color; uniform sampler2D t_cut; uniform bool cut = false; uniform int mode = 0; uniform float near_d = 0.0; uniform float far_d = 1.0; varying vec3 n; varying float d; vec3 lin(vec3 c) { return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c)); } void vertex() { n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz); d = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z; } void fragment() { if (cut && texture(t_cut, UV).r < 0.45) discard; if (mode == 0) { ALBEDO = texture(t_col, UV).rgb; } else if (mode == 1) { vec3 q = normalize(n); vec3 toc = normalize((INV_VIEW_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz); if (dot(q, toc) < 0.0) q = reflect(q, toc); ALBEDO = lin(q * 0.5 + 0.5); } else { ALBEDO = lin(vec3(clamp((d - near_d) / (far_d - near_d), 0.0, 1.0))); } }"
func _mesh_nodes(n: Node, out: Array) -> void:
	if n is MeshInstance3D: out.append(n)
	for c in n.get_children(): _mesh_nodes(c, out)
func _init() -> void:
	var sheet := {}; var sh := Shader.new(); sh.code = PASS; var last := ""; var scene: Node3D = null
	for T in TREES:
		if last != T[1]:
			if scene != null: scene.free()
			var doc := GLTFDocument.new(); var st := GLTFState.new(); var err := doc.append_from_file(SRC + T[1] + "/" + T[2], st)
			if err != OK: print("could not read ", T[1]); continue
			scene = doc.generate_scene(st); last = T[1]
		scene.rotation_degrees.y = T[5]; var all: Array = []; _mesh_nodes(scene, all); var use: Array = []; var cut_tex := ImageTexture.create_from_image(Image.load_from_file(SRC + T[1] + "/textures/" + T[6])); var mats: Array = []
		for mi in all:
			var keep: bool = T[3] == "" or str(mi.name).contains(T[3]) or (mi.get_parent() != null and str(mi.get_parent().name).contains(T[3]))
			if keep: use.append(mi)
			else: mi.visible = false
		# where it stands, how tall and how wide it is
		var lo := 1e9; var hi := -1e9; var pts: Array = []
		for mi in use:
			var xf: Transform3D = _to_root(mi, scene); var mesh: Mesh = mi.mesh
			for s in mesh.get_surface_count():      # every surface gets the bake's own material, with the model's colours and its see-through leaves
				var om: Material = mesh.surface_get_material(s); var sm := ShaderMaterial.new(); sm.shader = sh; var nm := str(om.resource_name).to_lower() if om != null else ""
				if om is BaseMaterial3D: sm.set_shader_parameter("t_col", (om as BaseMaterial3D).albedo_texture)
				if nm.contains("leaves") or nm.contains("twig"): sm.set_shader_parameter("t_cut", cut_tex); sm.set_shader_parameter("cut", true)
				(mi as MeshInstance3D).set_surface_override_material(s, sm); mats.append(sm)
			for s in mesh.get_surface_count():
				var V: PackedVector3Array = mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
				for i in range(0, V.size(), 7): var p := xf * V[i]; pts.append(p); lo = minf(lo, p.y); hi = maxf(hi, p.y)
		var h := hi - lo; var bx := 0.0; var bz := 0.0; var bn := 0
		for p in pts:
			if p.y < lo + 0.04 * h: bx += p.x; bz += p.z; bn += 1
		bx /= maxi(1, bn); bz /= maxi(1, bn); var rmax := 0.0; var wsum := 0.0; var hsum := 0.0
		for p in pts: rmax = maxf(rmax, maxf(absf(p.x - bx), absf(p.z - bz)))
		for p in pts:
			var r := Vector2(p.x - bx, p.z - bz).length()
			if r > 0.55 * rmax: wsum += 1; hsum += (p.y - lo) / h
		var k: float = T[4] / h; var topf := hsum / maxf(1, wsum); sheet[str(T[0])] = {"model": T[1], "height": T[4], "half": snappedf(rmax * k, 0.01), "top": snappedf(topf, 0.01), "real_h": snappedf(h, 0.01), "meshes": use.size(), "points": pts.size()}
		print("kind ", T[0], " ", T[1], T[3], ": real height ", snappedf(h, 0.01), " m, widest ", snappedf(rmax, 0.01), " m, in the game ", sheet[str(T[0])])
		# the three views
		for view in ["a", "b", "top"]:
			var W := 2048 if view == "top" else int(round(2048.0 * 2 * rmax / h)); var Hh := 2048; W = clampi(W, 256, 4096)
			var vp := SubViewport.new(); vp.size = Vector2i(W, Hh); vp.own_world_3d = true; vp.transparent_bg = true; vp.msaa_3d = Viewport.MSAA_4X; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; root.add_child(vp)
			var env := Environment.new(); env.background_mode = Environment.BG_CLEAR_COLOR; env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color.WHITE; env.ambient_light_energy = 1.0; env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
			var we := WorldEnvironment.new(); we.environment = env; vp.add_child(we)
			if scene.get_parent() != null: scene.get_parent().remove_child(scene)
			vp.add_child(scene); var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; vp.add_child(cam); var c := Vector3(bx, lo + h / 2, bz); var far := 4 * maxf(h, rmax) + 10
			if view == "a": cam.size = h; cam.look_at_from_position(c + Vector3(0, 0, far / 2), c, Vector3.UP)
			elif view == "b": cam.size = h; cam.look_at_from_position(c + Vector3(far / 2, 0, 0), c, Vector3.UP)
			else: cam.size = 2 * rmax; cam.look_at_from_position(Vector3(bx, hi + far / 2 - h, bz), Vector3(bx, lo, bz), Vector3(0, 0, -1))
			cam.near = 0.05; cam.far = far * 2; cam.current = true
			for pass_name in ["col", "nrm", "dep"]:
				var dn := far / 2 - (rmax if view != "top" else h) - 0.2
				for sm in mats: sm.set_shader_parameter("mode", ["col", "nrm", "dep"].find(pass_name)); sm.set_shader_parameter("near_d", dn); sm.set_shader_parameter("far_d", dn + 2 * (rmax if view != "top" else h / 2) + 0.4)
				for f in 3: await process_frame
				await RenderingServer.frame_post_draw
				var im := vp.get_texture().get_image(); im.save_png(OUT + "k%d_%s_%s.png" % [T[0], view, pass_name])
			vp.remove_child(scene); vp.queue_free()
		for mi in all: (mi as MeshInstance3D).visible = true
	var f := FileAccess.open(OUT + "sheet.json", FileAccess.WRITE); f.store_string(JSON.stringify(sheet)); f.close(); print("done"); quit()
func _to_root(n: Node3D, top: Node) -> Transform3D:
	var t := n.transform; var p := n.get_parent()
	while p != null and p != top and p is Node3D: t = (p as Node3D).transform * t; p = p.get_parent()
	if top is Node3D: t = (top as Node3D).transform * t
	return t

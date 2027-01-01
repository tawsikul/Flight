extends SceneTree
# The three outfits from the front, standing (people_front.gd -- speed)
func _init() -> void:
	var Person = load("res://src/person.gd"); var w := Node3D.new(); root.add_child(w); var sp := 0.0
	for a in OS.get_cmdline_user_args(): sp = float(a)
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.55, 0.65, 0.75); env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.75, 0.75, 0.78); env.environment.tonemap_mode = Environment.TONE_MAPPER_ACES; w.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-35, 150, 0); sun.light_energy = 1.4; sun.shadow_enabled = true; w.add_child(sun)
	var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(30, 30); fl.mesh = pm; var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.45, 0.47, 0.45); fl.material_override = fm; w.add_child(fl)
	var L := []
	for k in 4:
		var p = Person.new(); w.add_child(p); p.setup(["ga", "jet", "cap", "ga"][k], ["a", "b", "c", "b"][k]); p.position = Vector3(1.55 - k * 1.05, 0, 0); p.rotation.y = 0.0 if k < 3 else 0.9; p.mv_t = 0.25 * k; L.append(p)
	var cam := Camera3D.new(); cam.fov = 26; w.add_child(cam); cam.look_at_from_position(Vector3(0, 1.15, -5.0), Vector3(0, 0.95, 0)); cam.current = true
	for i in 6:
		for p in L: p.pose({"mode": "walk", "speed": sp, "look": [0.0, 0.0]}, 0.25 if i < 5 else 0.0)
		await process_frame
	for i in 5: await process_frame
	root.get_texture().get_image().save_png("/tmp/front.png"); quit(0)

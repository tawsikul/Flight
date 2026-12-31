extends SceneTree
# A strip of pictures of one recorded movement on our pilots: moves_shot.gd -- speed  (six people, each a sixth of the loop further on, seen from the side; the last from the front)
func _init() -> void:
	var Person = load("res://src/person.gd"); var w := Node3D.new(); root.add_child(w); var sp := 1.3
	for a in OS.get_cmdline_user_args(): sp = float(a)
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.55, 0.65, 0.75); env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.6, 0.6, 0.6); w.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-45, 30, 0); w.add_child(sun)
	var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(30, 30); fl.mesh = pm; var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.45, 0.47, 0.45); fl.material_override = fm; w.add_child(fl)
	var L := []
	for k in 7:
		var p = Person.new(); w.add_child(p); p.setup(["ga", "jet", "cap"][k % 3], ["a", "b", "c"][k % 3]); p.position = Vector3(-3.6 + k * 1.2, 0, 0); p.rotation.y = -PI / 2 if k < 6 else PI; L.append(p)
	var cam := Camera3D.new(); cam.fov = 40; w.add_child(cam); cam.look_at_from_position(Vector3(0, 1.1, -6.4), Vector3(0, 0.95, 0)); cam.current = true
	for i in 3:
		for k in 7: L[k].pose({"mode": "walk", "speed": sp}, 0.3); L[k].mv_t = k / 6.0 if k < 6 else 0.25; L[k].idle_t = k / 6.0; L[k].pose({"mode": "walk", "speed": sp}, 0.0001)
		await process_frame
	for i in 5: await process_frame
	root.get_texture().get_image().save_png("/tmp/moves.png"); print("saved"); quit(0)

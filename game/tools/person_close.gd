extends SceneTree
# close pictures of one person in the game: -- outfit
func _init() -> void:
	var Person = load("res://src/person.gd"); var w := Node3D.new(); root.add_child(w); var a := OS.get_cmdline_user_args(); var id: String = a[0]; var sk: String = a[1] if a.size() > 1 else "a"
	var env := WorldEnvironment.new(); var e := Environment.new(); env.environment = e; e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.55, 0.65, 0.75); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.7, 0.8, 1.0); e.ambient_light_energy = 0.6; e.tonemap_mode = Environment.TONE_MAPPER_AGX; w.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-42, 150, 0); sun.light_energy = 1.6; sun.shadow_enabled = true; w.add_child(sun)
	var L := []; var k := 0
	for q in [[0.0, PI], [1.4, PI * 0.75], [1.4, 0.3], [4.2, PI * 0.7]]: var p = Person.new(); w.add_child(p); p.setup(id, sk); p.position = Vector3(1.05 - k * 0.72, 0, 0); p.rotation.y = q[1]; L.append([p, q[0]]); k += 1
	var cam := Camera3D.new(); cam.fov = 26; w.add_child(cam); cam.look_at_from_position(Vector3(0, 1.45, -2.9), Vector3(0, 1.28, 0)); cam.current = true
	for i in 9:
		for q in L: q[0].pose({"mode": "walk", "speed": q[1]}, 0.1 if i > 0 else 0.001)
		await process_frame
	for i in 4: await process_frame
	root.get_texture().get_image().save_png("/tmp/pc1.png"); cam.fov = 13; cam.look_at_from_position(Vector3(1.0, 1.62, -1.9), Vector3(1.0, 1.60, 0))
	for i in 4: await process_frame
	root.get_texture().get_image().save_png("/tmp/pc2.png"); quit()

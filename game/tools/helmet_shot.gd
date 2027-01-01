extends SceneTree
# the fighter pilot's helmet from the front, from the side, and with the mask on
func _init() -> void:
	var Person = load("res://src/person.gd"); var w := Node3D.new(); root.add_child(w)
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.55, 0.65, 0.75); env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.6, 0.7, 0.8); env.environment.ambient_light_energy = 0.7; w.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-40, 200, 0); w.add_child(sun); var L := []
	for k in 4:
		var p = Person.new(); w.add_child(p); p.setup("jet", ["a", "b", "c", "a"][k]); p.position = Vector3(-0.9 + k * 0.6, 0, 0); p.rotation.y = [0.0, 0.8, PI / 2, -0.5][k]; L.append(p)
	var cam := Camera3D.new(); w.add_child(cam); cam.fov = 26; cam.look_at_from_position(Vector3(0, 1.62, -3.6), Vector3(0, 1.58, 0)); cam.current = true
	for i in 6:
		for p in L: p.pose({"mode": "walk", "speed": 0.0}, 0.1)
		(L[3].hat.get_child(3) as Node3D).visible = true; await process_frame
	root.get_texture().get_image().save_png("/tmp/helmet.png"); quit(0)

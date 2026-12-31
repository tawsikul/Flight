extends SceneTree
# A picture of the people: standing, walking and running, in the three outfits, from the side and from the front.
func _init() -> void:
	var Person = load("res://src/person.gd"); var w := Node3D.new(); root.add_child(w)
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.55, 0.65, 0.75); env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.7, 0.75, 0.8); env.environment.ambient_light_energy = 0.7; w.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-45, 30, 0); w.add_child(sun)
	var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(30, 30); fl.mesh = pm; var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.45, 0.47, 0.45); fl.material_override = fm; w.add_child(fl)
	var L := []; var k := 0
	for q in [["ga", "a", 0.0, 0.0], ["ga", "a", 1.4, 0.0], ["jet", "b", 1.4, 0.3], ["cap", "c", 4.2, 0.0], ["cap", "a", 4.2, 0.35], ["ga", "c", 0.0, 0.0]]:
		var p = Person.new(); w.add_child(p); p.setup(q[0], q[1]); p.position = Vector3(-3.0 + k * 1.2, 0, 0); p.rotation.y = -PI / 2 if k < 5 else PI; p.phase = q[3]; L.append([p, q[2]]); k += 1
	var cam := Camera3D.new(); cam.position = Vector3(0, 1.1, -5.2); cam.fov = 40; w.add_child(cam); cam.look_at_from_position(Vector3(0, 1.1, -5.2), Vector3(0, 0.95, 0)); cam.current = true
	for i in 8:
		for q in L: q[0].pose({"mode": "walk", "speed": q[1]}, 0.12 if i > 0 else 0.001)
		await process_frame
	for i in 6: await process_frame
	root.get_texture().get_image().save_png("/tmp/person.png"); print("saved; steps ", L[1][0].steps, " hips at ", L[1][0].P.hips, " left foot ", L[1][0].P.footL, " right foot ", L[1][0].P.footR); quit(0)

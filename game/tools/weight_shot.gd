extends SceneTree
# Weight: standing, starting off, running, braking hard, running round a bend (front), turning on the spot x2 on our pilots: moves_shot.gd -- speed  (six people, each a sixth of the loop further on, seen from the side; the last from the front)
func _init() -> void:
	var Person = load("res://src/person.gd"); var w := Node3D.new(); root.add_child(w); var sp := 1.3
	for a in OS.get_cmdline_user_args(): sp = float(a)
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.55, 0.65, 0.75); env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.6, 0.6, 0.6); w.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-45, 30, 0); w.add_child(sun)
	var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(30, 30); fl.mesh = pm; var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.45, 0.47, 0.45); fl.material_override = fm; w.add_child(fl)
	var L := []
	for k in 7:
		var p = Person.new(); w.add_child(p); p.setup(["ga", "jet", "cap"][k % 3], ["a", "b", "c"][k % 3]); p.position = Vector3(-3.6 + k * 1.2, 0, 0); p.rotation.y = [-PI / 2, -PI / 2, -PI / 2, -PI / 2, PI, PI, PI][k]; L.append(p)
	var cam := Camera3D.new(); cam.fov = 40; w.add_child(cam); cam.look_at_from_position(Vector3(0, 1.1, -6.4), Vector3(0, 0.95, 0)); cam.current = true
	var dt := 1.0 / 60
	for i in 90:
		var t := i * dt; var back := 90 - i
		var V := [0.0, 4.4 * (1 - exp(-6.0 * maxf(0, t - 1.2))), 4.4, 4.4 * exp(-9.0 * maxf(0, t - 1.33)), 4.4, 0.0, 0.0]; var W := [0, 0, 0, 0, 2.2, 3.0, -3.0]
		for k in 7:
			L[k].rotation.y += W[k] * dt - (W[k] * 90 * dt if i == 0 else 0.0); L[k].pose({"mode": "walk", "speed": V[k]}, dt)
	for i in 5: await process_frame
	root.get_texture().get_image().save_png("/tmp/weight.png"); print("saved"); quit(0)

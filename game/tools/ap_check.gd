extends SceneTree
# The autopilot: switch it on in the air, ask for 2,000 ft more, a turn of 70 degrees and a speed, and see whether it gets there and holds it.
func _init() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m)
	await create_timer(0.5).timeout
	var bad := 0; Engine.time_scale = 8.0
	for id in ["b77w", "c172", "f22"]:
		m.weather.choose("clear"); m.set_plane(id, true); m._show("fly"); await create_timer(4.0).timeout
		m._tap("ap:mode:ap"); var A: Dictionary = m.sys.ap; var alt0: float = A.tAlt; var hdg0: float = A.tHdg; var spd0: float = A.tSpd
		print(id, ": autopilot ", m.sys.ap_text(), "  holds ", alt0, " ft, ", hdg0, " deg, ", spd0, " kt")
		m._tap("ap:turn:tAlt:20"); m._tap("ap:hold:tAlt:apAlt"); m._tap("ap:turn:tHdg:70"); m._tap("ap:hold:tHdg:apHdg")
		print("  asked for ", A.tAlt, " ft, ", A.tHdg, " deg  (alt held: ", A.alt, ", hdg held: ", A.hdg, ")")
		await create_timer(150.0).timeout
		var att: Vector3 = m.Phys.attitude(m.s); var alt: float = m.s.p[1] * 3.28084; var kt: float = m.s.ias * 1.943844; var dh := absf(wrapf(att.x - A.tHdg, -180, 180))
		print("  after 150 s: ", roundi(alt), " ft, heading ", roundi(att.x), ", ", roundi(kt), " kt, bank ", snappedf(att.z, 0.1), ", climbing ", roundi(m.s.v[1] * 196.85), " ft/min; autopilot ", m.sys.ap_text(), "  ", m.s.crashed)
		if absf(alt - A.tAlt) > 150 or dh > 4 or absf(kt - A.tSpd) > 10 or not A.on or m.s.crashed != "": bad += 1
		# take the stick: it lets go
		m.stick_r = Vector2(0.9, 0); await create_timer(2.0).timeout; m.stick_r = Vector2.ZERO
		print("  after a pull on the stick: autopilot ", m.sys.ap_text())
		if A.on: bad += 1
	print("wrong: ", bad); Engine.time_scale = 1.0; quit(1 if bad else 0)

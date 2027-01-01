extends SceneTree
## Concorde's nose by itself and by hand; the An-225: open the nose, walk up the ramp into the hold, its walls stop you, walk out, it closes before taxi
var m; var bad := 0
func no(what: String, ok: bool) -> void: print("" if ok else "** NOT ", what); if not ok: bad += 1
func _init() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await create_timer(0.5).timeout; m.weather.choose("clear"); m._set_plane("conc", "stand"); m._show("fly"); m.start("stand"); await create_timer(0.5).timeout
	no("on the ground 5 degrees: %.2f visor %.2f" % [m.nose.mine.droop, m.nose.mine.visor], absf(m.nose.mine.droop - 0.4) < 0.01); m.hud_t = 0.0; await create_timer(0.3).timeout; no("button: " + m.H.t.tNose.text, m.H.b.bNose.visible)
	m.nose.mode = 4; for i in 400: m.nose.step(0.05)
	no("all down", m.nose.mine.droop > 0.99); m.nose.mode = 1; for i in 400: m.nose.step(0.05)
	no("up", m.nose.mine.droop < 0.01 and m.nose.mine.visor < 0.01); m.nose.mode = 0; m.start("high"); await create_timer(0.3).timeout; for i in 400: m.nose.step(0.05)
	no("fast: straight, visor up", m.nose.mine.droop < 0.01 and m.nose.mine.visor < 0.01)
	m._set_plane("a225", "stand"); m.start("stand"); await create_timer(0.6).timeout; m.hud_t = 0.0; await create_timer(0.3).timeout; no("button: " + m.H.t.tNose.text, m.H.b.bNose.visible); m.nose.tap(); for i in 600: m.nose.step(0.05)
	no("open %.2f" % m.nose.bow, m.nose.bow > 0.99); await create_timer(0.3).timeout; var M: Node3D = m.model; var at := func(r: float, a: float) -> Vector3: return M.position + M.basis * Vector3(r, 0, -a)
	m._tap("bOut"); await create_timer(0.5).timeout; no("on foot", m.crew.on); var p: Vector3 = at.call(0.0, 39.0); m.crew.x = p.x; m.crew.z = p.z; m.crew.y = m.World.height(p.x, p.z); await create_timer(0.2).timeout; var stuck := ""
	for a in range(390, -120, -2):      # a straight walk in beside the loads
		p = at.call(1.5 if a < 20 else 0.0, a / 10.0)
		if m.crew.blocked(p.x, p.z) and stuck == "": stuck = "%.1f" % (a / 10.0)
		m.crew.x = p.x; m.crew.z = p.z; m.crew.y = m.crew.level(p.x, p.z)
	no("walked in, stopped at '%s', floor %.2f above the plane's middle" % [stuck, m.crew.y - M.position.y], stuck == "" and absf(m.crew.y - M.position.y + 2.8) < 0.1)
	p = at.call(0.0, -2.0); no("a load stops you", m.crew.blocked(p.x, p.z)); p = at.call(3.0, 15.0); no("the wall stops you", m.crew.blocked(p.x, p.z)); print("wrong: ", bad); quit()

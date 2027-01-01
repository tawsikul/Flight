extends SceneTree
## with the real browser game in the same sky (check/ride.py): sit with them, ask for the controls, fly, hand back, say something, get out; then they sit with me
var m; var bad := 0
func no(what: String, ok: bool) -> void: print("G: ", "" if ok else "** NOT ", what); if not ok: bad += 1
func until(f: Callable, most: float) -> bool:
	var t := Time.get_ticks_msec(); while not f.call() and Time.get_ticks_msec() - t < most * 1000: await create_timer(0.1).timeout
	return f.call()
func _init() -> void:
	var code := ""; for a in OS.get_cmdline_user_args(): if a.begins_with("sky="): code = a.substr(4)
	m = load("res://main.tscn").instantiate(); root.add_child(m); await create_timer(0.5).timeout; m.weather.choose("clear"); m.pilot = "Godot One"; m.set_plane("b77w", "stand"); m._show("fly"); m.net.join(code)
	no("a friend is there", await until(func(): return m.net.peers.size() > 0 and m.friends.others.size() > 0, 40)); var k: String = m.net.peers.keys()[0]; await create_timer(2.0).timeout; var d = m.net.peers[k]; print("G: they fly ", d.plane, ", asked ", d.n)
	m._pals(); await create_timer(0.3).timeout; no("list shows 'Sit with them'", m.H.t.has("pals:sit:" + k)); m._tap("pals:sit:" + k); await create_timer(1.5).timeout
	no("in their plane, %s, seat %d, view %s" % [m.P.id, m.ride.seat(), m.view], m.ride.on and m.P.id == m.net.peers[k].plane and m.ride.seat() == 1); no("their own plane hidden", not m.friends.others[k].model.visible)
	await create_timer(3.0).timeout; d = m.net.peers[k]; no("I am where they are: %.1f m apart" % Vector3(m.s.p[0] - d.f[0], m.s.p[1] - d.f[1], m.s.p[2] - d.f[2]).length(), Vector3(m.s.p[0] - d.f[0], m.s.p[1] - d.f[1], m.s.p[2] - d.f[2]).length() < 60); no("their pilot sits beside me", m.pit.pals.size() == 1)
	m.hud_t = 0.0; await create_timer(0.3).timeout; no("button '%s'" % m.H.t.bCtl.text, m.H.b.bCtl.visible); m._tap("bCtl"); no("the controls are mine", await until(func(): return m.ride.have, 15)); m.stick_r = Vector2(0.8, 0.0); await create_timer(4.0).timeout; print("G: my stick right; roll of the plane now ", m.Phys.attitude(m.s).z); m.stick_r = Vector2.ZERO; m._tap("bCtl"); no("handed back", await until(func(): return not m.ride.have, 15))
	m.ride.send("Now you come over"); await create_timer(0.5).timeout; m._tap("bOut"); await create_timer(1.5).timeout; no("out again in my own %s" % m.P.id, not m.ride.on and m.P.id == "b77w")
	no("they sit with me", await until(func(): return m.ride.company().size() == 1, 30)); await create_timer(1.0).timeout; m.cams.pick("captain"); await create_timer(1.0).timeout; no("seen in the cockpit beside me", m.pit != null and m.pit.pals.size() == 1); m.cams.pick("chase"); await create_timer(0.5).timeout; print("G: people seen from outside: ", m.ride.out_.keys()); m.hud_t = 0; await create_timer(0.3).timeout; no("button '%s'" % m.H.t.bCtl.text, m.H.b.bCtl.visible); m._tap("bCtl"); await create_timer(6.0).timeout
	var moved: bool = await until(func(): return m.inp.roll < -0.3, 20); no("their stick moves my yoke: roll %.2f" % m.inp.roll, moved); m._tap("bCtl"); await create_timer(1.0).timeout; no("taken back", m.ride.gave == 0); await create_timer(2.0).timeout; print("G: wrong: ", bad); quit()

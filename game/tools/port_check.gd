extends SceneTree
## up the tower on foot, floor by floor; the lift; working as the tower; the wash bay washes; and a tower at a real airport
var m; var c; var bad := 0
func no(what: String, ok: bool) -> void: print("" if ok else "** NOT ", what); if not ok: bad += 1
func walk(way: Array, most: float) -> int:
	var i := 0; var t := 0.0
	while i < way.size() and t < most:
		var d: Vector2 = way[i] - Vector2(c.x, c.z)
		if d.length() < 0.2: i += 1; continue
		c.cam_yaw = atan2(-d.x, -d.y); m.look = Vector2.ZERO; m.pad_l = Vector2(0, -0.7); await create_timer(0.03).timeout; t += 0.03
	m.pad_l = Vector2.ZERO; return i
func _init() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await create_timer(0.5).timeout; m.weather.choose("clear"); m.set_plane("c172", "stand"); m._show("fly"); m.start("stand"); await create_timer(1.5).timeout; c = m.crew; var P = m.port; no("a tower and a wash bay", P.T != null and P.wash != null); m._tap("bOut"); await create_timer(0.3).timeout
	var T = P.T; var at := func(u: float, w: float) -> Vector2: return P.back(T, u, w)
	var q: Vector2 = at.call(0, -7); c.put(Vector3(q.x, m.World.height(q.x, q.y), q.y)); await create_timer(0.3).timeout; no("in front of the door, free %s" % [not c.blocked(c.x, c.z)], not c.blocked(c.x, c.z))
	var way := [at.call(0, -4.2), at.call(0, -1.9)]; for k in 6: way.append_array([at.call(-1.2, -1.7), at.call(-1.2, 1.7), at.call(1.2, 1.8), at.call(1.2, -1.75)])
	way.resize(way.size() - 1); way.append(at.call(1.2, -1.75)); var n: int = await walk(way, 90); no("up the steps: %d of %d, %.2f over the ground (top %.2f), where %d" % [n, way.size(), c.y - T.y, P.H, P.where()], n == way.size() and absf(c.y - T.y - P.H) < 0.1)
	m.hud_t = 0.0; await create_timer(0.3).timeout; no("button '%s'" % m.H.t.bWork.text, m.H.b.bWork.visible); m._tap("bWork"); await create_timer(1.2).timeout; no("working as the tower", P.work and m._net_state().extra.get("tw") == 1); m._tap("bLift"); await create_timer(0.8).timeout; no("lift down: %.2f, still working %s" % [c.y - T.y, P.work], absf(c.y - T.y - 0.18) < 0.1 and not P.work); m._tap("bLift"); await create_timer(0.8).timeout; no("lift up: %.2f" % (c.y - T.y), absf(c.y - T.y - P.H) < 0.1)
	c.inn(); m.start(false); await create_timer(0.3).timeout; var s = m.s; s.p[0] = P.wash.x; s.p[2] = P.wash.z; s.p[1] = m.World.height(P.wash.x, P.wash.z) + m.P.gearH; P.dirt = 0.5; await create_timer(1.0).timeout; no("washing", P.bath); no("mud on the paint", P.dirty); Engine.time_scale = 2.5; await create_timer(17.0).timeout; Engine.time_scale = 1.0; no("clean: %.2f" % P.dirt, P.dirt < 0.01 and not P.bath)
	print("wrong: ", bad); quit()

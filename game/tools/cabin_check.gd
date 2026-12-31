extends SceneTree
## up from the captain's seat, through the cockpit door, down the aisle to the back (A380: up the front stairs, along the upper deck and down the back ones), sit in a seat,
## blind, table, get up, back to the front, open the front door with the stairs there, out and down, up and in again, back into the cockpit and sit down
var m; var c; var I; var line := ""; var bad := 0
func no(what: String, ok: bool) -> void:
	line += ("" if ok else "** NOT ") + what + "; "
	if not ok: bad += 1
func walk(way: Array, most := 60.0, run := 0.8) -> int:      # way: [x, z] on the plane, or in the world when on foot outside. gives how far it came
	var i := 0; var t := 0.0; var was: bool = c.cab
	while i < way.size() and t < most:
		if c.cab != was or (I.on and not c.on): break
		var p := Vector2(c.c.x, c.c.z) if c.cab else Vector2(c.x, c.z); var d: Vector2 = way[i] - p
		if d.length() < 0.16: i += 1; continue
		c.cam_yaw = atan2(-d.x, -d.y); m.look = Vector2.ZERO; m.pad_l = Vector2(0, -(run if d.length() > 0.8 else 0.35)); await create_timer(0.03).timeout; t += 0.03 * Engine.time_scale
	m.pad_l = Vector2.ZERO; return i
func _init() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await create_timer(0.5).timeout; m.weather.choose("clear"); c = m.crew; I = m.inside
	for id in ["b77w", "a388", "a359", "b789", "conc"]:
		m.set_plane(id, "stand"); m._show("fly"); m.start("stand"); m._tap("bCam"); m.cams.pick("captain"); await create_timer(1.0).timeout; line = id + ": "
		m.H.shut_menu(); m._tap("bUp"); await create_timer(0.3).timeout; no("up", I.on and I.stand); var C = I.C
		if C == null: print(line, " no cabin"); bad += 1; continue
		# to the door: stand in front of it, open it, walk through
		var e: Vector3 = m.model.eye; var gx: float = (C.pit.x0 + C.pit.x1) / 2 - e.x; var q = I.free_spot(gx, C.pit.wall - e.z - 0.55); no("floor at the door %.2f m from its middle" % absf(q.x - gx), absf(q.x - gx) < 0.45); I.x = q.x; I.z = q.y; m.hud_t = 0.0; await create_timer(0.3).timeout
		no("'%s'" % m.H.t["bDoor"].text if m.H.t.has("bDoor") else "door button", m.H.b.bDoor.visible); m._tap("bDoor"); await create_timer(1.3).timeout; var t := 0.0
		while I.on and t < 6.0: var d := Vector2(gx - I.x, 0.5); m.look = Vector2(-atan2(-d.x * 2, -d.y), 0); m.pad_l = Vector2(0, -0.8); await create_timer(0.03).timeout; t += 0.03
		m.pad_l = Vector2.ZERO; no("through the door after %.1f s" % t, c.cab and c.on); await create_timer(0.2).timeout
		if not c.cab: print(line); continue
		no("floor %.2f" % c.c.y, absf(c.c.y - C.pit_y) < 0.1)
		# the aisle: from the front door to the back
		var A: float = C.decks[0].A; var one: bool = id == "conc"; A = 0.0 if one else 1.3; var D: Dictionary = C.D; var Z1: float = C.decks[0].z1 - 1.0; var way := [Vector2(gx + e.x, C.pit.wall + 0.75), Vector2(gx + e.x, D.z - 0.2)]
		for d in C.decks[0].sec: way.append(Vector2(-(0.0 if one else d.A), d.z0 + 0.2)); way.append(Vector2(-(0.0 if one else d.A), d.z1 - 0.3))
		way.append(Vector2(0.0 if one else -1.0, Z1)); Engine.time_scale = 2.0; var n: int = await walk(way, 90.0); no("aisle %d of %d (at %.1f, %.1f)" % [n, way.size(), c.c.x, c.c.z], n == way.size())
		if id == "a388":
			c.c = Vector3(0, C.decks[0].F, -18.0); n = await walk([Vector2(0, -19.0), Vector2(0, -23.5)], 25.0); no("up the stairs to %.2f" % c.c.y, n == 2 and absf(c.c.y - C.decks[1].F) < 0.1)
			var up: Array = [Vector2(0, -24.0 + 0.4), Vector2(1.0, -23.6), Vector2(1.0, -22.8), Vector2(1.4, -21.5), Vector2(1.4, -18.4)]; for d in C.decks[1].sec:
				if d.t == "biz": up.append(Vector2(1.02, -9.3)); up.append(Vector2(1.0, -7.66)); up.append(Vector2(1.37, -7.66))
				up.append(Vector2(d.A, d.z0 + 0.6)); up.append(Vector2(d.A, d.z1 - 0.3))
			n = await walk(up, 80.0); no("upper deck %d of %d (at %.1f, %.1f, %.1f)" % [n, up.size(), c.c.x, c.c.y, c.c.z], n == up.size())
		Engine.time_scale = 1.0
		# a seat by the window
		var s = null
		for o in C.seats: if o.t in ["eco", "prem"] and o.let == "A" and int(o.row) > 36 or (one and int(o.row) == 8 and o.let == "A"): s = o; break
		c.c = Vector3((-C.decks[int(s.d)].A if one == false else 0.0) + 0.0, s.y, s.z - 0.1); I.spot = s; m._tap("bSitC"); await create_timer(0.3).timeout; no("sit in " + I.name_of(s) + " eyes %.2f over the floor" % (c.head.origin.y - s.y), I.seat != null); var bi: int = I.blind(); no("blind", bi >= 0); m._tap("bBlind"); m._tap("bTable"); m._tap("bLamp"); await create_timer(0.6).timeout; no("table", C.tray.visible or I.ahead() == null); m._tap("bSitC"); await create_timer(0.3).timeout; no("up again at %.2f" % c.c.x, I.seat == null and not C.shut(c.c.x, c.c.z, c.c.y))
		# the front door, with the stairs in front of it
		var Y = m.yard; var W = Y.door_of(m.P, m.model); var st = Y.stairs; st.on = true; st.x = W.x + W.nx * 4.3; st.z = W.z + W.nz * 4.3; st.h = atan2(-W.nx, W.nz); c.c = Vector3(D.x + 1.1, D.y, D.z)
		Y.drive = st; await create_timer(4.0).timeout; Y.drive = null; await create_timer(0.3).timeout; m.hud_t = 0.0; await create_timer(0.2).timeout; m._tap("bDoor"); await create_timer(3.6).timeout; no("front door open", C.open > 0.95)
		await walk([Vector2(D.x + 0.5, D.z), Vector2(D.x - 1.5, D.z)], 6.0); await create_timer(0.2).timeout; no("out on the steps (floor there %s, stairs top %.2f, said %s), %.2f under the door" % [Y.floor_at(W.x + W.nx * 0.5, W.z + W.nz * 0.5, W.y + 0.2), st.y + st.up, m.H.t["tell"].text if m.H.t.has("tell") else "", W.y - c.y], not c.cab and absf(c.y - W.y) < 0.4)
		var n2 := Vector2(W.nx, W.nz); var S2 := Vector2(W.x, W.z); await walk([S2 + n2 * 1.5, S2 + n2 * 10.5], 20.0); await create_timer(0.3).timeout; no("down on the ground %.2f" % (c.y - m.World.height(c.x, c.z)), c.y - m.World.height(c.x, c.z) < 0.2)
		await walk([S2 + n2 * 11.0, S2 + n2 * 10.0, S2 + n2 * 1.5, S2 - n2 * 0.6], 30.0); await create_timer(0.2).timeout; no("up and in again", c.cab)
		if c.cab:
			await walk([Vector2(gx + e.x, D.z), Vector2(gx + e.x, C.pit.wall + 1.0), Vector2(gx + e.x, C.pit.wall - 0.4)], 12.0); await create_timer(0.3).timeout; no("back in the cockpit from %.2f, %.2f, %.2f" % [c.c.x, c.c.y, c.c.z], I.on and not c.on); 
			if I.on: q = I.free_spot(I._at(0).x + 0.42, 0.5); I.x = q.x; I.z = q.y; m.hud_t = 0.0; await create_timer(0.3).timeout; m._tap("bUp"); await create_timer(0.3).timeout; no("seated, view %s" % m.view, not I.on and m.view == "pilot")
		print(line)
	print("wrong: ", bad); quit()

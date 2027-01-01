extends Node3D
## The planes of the friends in the same sky (drawOthers in game.js): each one stands where its track says, and moves its
## flaps, wheels and rudders as its pilot does.
const Parts := preload("res://src/parts.gd")
const PlaneModel = preload("res://src/plane.gd")
const World = preload("res://src/world.gd")
const Phys = preload("res://src/phys.gd")
const Net = preload("res://src/net.gd")

var net: Net
var planes: Dictionary
var others := {}            # id -> {model, c, type, P, name}
var night := 0.0
var ride = null; var nose = null; var fx = null; var sun_dir := Vector3.UP      # the effects (fx.gd), for the flames of their engines

func update(dt: float) -> void:
	var now := Net.now()
	for id in net.peers:
		var d: Dictionary = net.peers[id]; var o = others.get(id)
		if o != null and o.type != d.plane: o.model.queue_free(); others.erase(id); o = null
		if o == null:
			var Q: Dictionary = planes.get(d.plane, planes.c172)
			if not Parts.have(Q.id): Parts.fetch(Q.id); continue      # the web page fetches it now; the friend appears when it is here
			var m := PlaneModel.new(); add_child(m); m.setup(Q)
			o = {"model": m, "c": (d.c as Array).duplicate(), "type": d.plane, "P": Q, "name": Q.name, "rig": fx.make_rig(m, Q) if fx != null else null}; others[id] = o
		var T = net.tracks.get(id); var g: PlaneModel = o.model
		if T == null or T.last == null: continue
		if d.far or d.rd != 0 or (ride != null and ride.on and d.r == ride.r): g.visible = false; continue          # over the real Earth, a passenger in somebody's plane, or I sit in this one
		g.visible = true
		if T.at(now): g.position = T.p; g.quaternion = T.q
		var e := 1 - exp(-dt * 12)
		for i in 6: o.c[i] += (d.c[i] - o.c[i]) * e
		o.name = (d.n + ", " + o.P.short) if d.n != "" else o.P.name
		var c: Array = o.c; var f: Array = d.f; var sp := Vector2(f[3], f[5]).length(); var agl: float = f[1] - World.height(f[0], f[2])
		var bn: float = c[5] if (o.P.get("kind", "") == "fighter" or o.P.get("reheat", false)) else 0.0
		g.pose({"rev": 1.0 if d.rv else 0.0, "thr": 0.0 if d.down else d.thr, "gear": d.gear, "burner": bn, "ail": c[0], "el": c[1], "rud": c[2], "flap": c[3], "spoil": c[4], "speed": sp,
			"steer": c[2] * Phys.nose_angle(o.P, sp) if agl < o.P.gearH + 0.6 else 0.0, "down": agl < 7, "comp": [0.0, 0.0, 0.0], "sq": [0.0, 0.0, 0.0], "run": 1.0}.merged(nose.pal(id, sp, d.gear, d.gdu or d.gd == null, dt) if nose != null and o.P.get("reheat", 0) and o.P.kind == "airliner" else {}), dt)
		g.lights(now / 1000.0, night, {"nav": 1.0, "beacon": 1.0, "strobe": 1.0}, not d.down)
		if o.rig != null: o.rig.pose({"thr": 0.0 if d.down else d.thr, "burner": bn}, dt, night, fx.lit, sun_dir)      # their afterburner flames
	for id in others.keys():
		if not net.peers.has(id): others[id].model.queue_free(); others.erase(id)

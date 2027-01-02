extends Control
## The fighting screen: a round radar, every plane in a box, a lock that closes round the target, the spot to aim the gun at, where a missile comes from,
## and four round buttons beside the right stick: gun, missile, lock, flares. Our own drawing. It sits over the picture, under the other buttons.
const World := preload("res://src/world.gd"); const WebMat := preload("res://src/webmat.gd")
const F7 := preload("res://ui/font/barlow-700.woff2")
const OK := Color("7df5a4"); const WAIT := Color("ffc04d"); const RED := Color("ff4f3d"); const ROUND := 1000.0
var a; var m; var H; var on := false; var hot := false; var hot_t := 0.0
var K := {}; var held := -1.0; var gun := false; var heat := 0.0; var next := 0.0; var fly: Array = []; var tr: MultiMeshInstance3D; var hit_t := 0.0; var hp := {}; var snd: AudioStreamPlayer; var sweep := 0.0; var hint_t := 0.0; var kills := 0
var scope: Scope

func setup(arms) -> void:
	a = arms; m = arms.m; H = m.H; set_anchors_preset(Control.PRESET_FULL_RECT); mouse_filter = Control.MOUSE_FILTER_IGNORE; H.add_child(self); H.move_child(self, 0)
	for q in [["fGun", "Gun", ""], ["fMis", "Missile", "6"], ["fLock", "Lock", "next"], ["fFlare", "Flares", ""]]:
		var k = H.button(q[0], q[1], "n" + q[0], q[2], "under"); k.visible = false; H.add_child(k); K[q[0]] = k
	K.fGun.down.connect(func(_p) -> void: gun = true); K.fGun.up.connect(func() -> void: gun = false)
	K.fMis.down.connect(func(_p) -> void: a.shoot()); K.fFlare.down.connect(func(_p) -> void: a.flare())
	K.fLock.down.connect(func(_p) -> void: held = 0.0); K.fLock.up.connect(func() -> void:
		if held >= 0 and held < 0.45: lock_next()
		held = -1.0)
	scope = Scope.new(); scope.f = self; scope.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(scope); H.resized.connect(_place); _place()
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; var bx := BoxMesh.new(); bx.size = Vector3(0.11, 0.11, 9.0); mm.mesh = bx; mm.instance_count = 48; mm.visible_instance_count = 0
	var mt := StandardMaterial3D.new(); mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mt.albedo_color = Color(5.0, 2.4, 0.7); mt.disable_fog = true; tr = MultiMeshInstance3D.new(); tr.multimesh = mm; tr.material_override = WebMat.of(mt); tr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; tr.custom_aabb = AABB(Vector3.ONE * -1e6, Vector3.ONE * 2e6); a.add_child(tr)
	snd = AudioStreamPlayer.new(); var st: AudioStreamOggVorbis = load("res://snd/gun.ogg"); st.loop = true; snd.stream = st; snd.bus = "Ear" if AudioServer.get_bus_index("Ear") >= 0 else "Master"; snd.volume_db = -5; add_child(snd)

func _round(k, d: float, edge: Color) -> void:
	var r := int(d / 2); k.custom_minimum_size = Vector2(d, d); k.size = Vector2(d, d); k.looks(H.box(Color(0.05, 0.09, 0.12, 0.58), edge, 2, r, 2, 2), H.box(Color(edge.r, edge.g, edge.b, 0.45), edge, 3, r, 2, 2), H.box(Color(edge.r, edge.g, edge.b, 0.30), edge, 3, r, 2, 2))
## round the right stick, where the thumb is: gun lowest, then missile, lock, flares
func _place() -> void:
	var S: Rect2 = H.stR.get_rect(); var r := S.size.x / 2; var c := S.position + Vector2(r, r); var big := clampf(r * 1.18, 58, 84); var sm := big * 0.78
	for q in [["fGun", 190.0, big, WAIT], ["fMis", 148.0, big, RED], ["fLock", 108.0, sm, OK], ["fFlare", 70.0, sm, Color("9fd4ff")]]:
		var k = K[q[0]]; _round(k, q[2], q[3]); var R: float = r + 11 + q[2] / 2; var n := deg_to_rad(q[1]); k.position = c + Vector2(cos(n), -sin(n)) * R - Vector2.ONE * q[2] / 2
		(H.t[q[0]] as Label).add_theme_font_size_override("font_size", int(clampf(q[2] * 0.2, 12, 16))); (H.t["n" + q[0]] as Label).add_theme_font_size_override("font_size", 11)
	var vp: Vector2 = H.size; var ms := clampf(minf(vp.x, vp.y) * 0.24, 108, 196); scope.size = Vector2(ms, ms); scope.position = Vector2(H.inset[0] + H.COL + 12, H.inset[1] + (44 if m.globe.on else 2))

## all that can be locked in the air, the nearest first
func contacts(far := 24000.0) -> Array:
	var L: Array = []; var c: Vector3 = a._pos()
	for id in m.net.peers: var q = a.foe(id); if q != null and q.air: L.append(q)
	for q in a.D: if q.down <= 0: L.append(q)
	L = L.filter(func(q) -> bool: return q.p.distance_to(c) < far); L.sort_custom(func(x, y) -> bool: return x.p.distance_to(c) < y.p.distance_to(c)); return L
## one tap: straight on to the plane nearest to your nose; another tap: the next one. Friends come before drones, then what stands on the range
func lock_next() -> void:
	var c: Vector3 = a._pos(); var f: Vector3 = a._quat() * Vector3(0, 0, -1); var L := contacts(60000.0)
	if a.range_() != null and not m.globe.on: L.append_array(a.R.T.filter(func(q) -> bool: return q.down <= 0))
	if L.is_empty(): m.say("Nothing to lock here"); return
	var mark := func(q) -> float: return rad_to_deg(f.angle_to(q.p - c)) + q.p.distance_to(c) / 400.0 + (0.0 if q.id != "" else (60.0 if q.air or not q.ground else 120.0))
	L.sort_custom(func(x, y) -> bool: return mark.call(x) < mark.call(y)); var i := L.find(a.T); a.lock(L[(i + 1) % L.size()])

var was_key := false
func key_gun(v: bool) -> void:
	if v != was_key: was_key = v; gun = v
func step(dt: float) -> void:
	var s = m.s; on = a.LOAD.has(m.P.id) and m.P.id != a.BOMBER and s.wheels_down == 0 and s.crashed == "" and not m.crew.on and not m.ride.on
	if held >= 0:
		held += dt
		if held > 0.45: held = -1.0; H.open_menu("fLock", a.menu())
	if not on: gun = false
	hit_t = maxf(0, hit_t - dt); hot_t = maxf(0, hot_t - dt); heat = clampf(heat + (dt / 5.0 if gun else -dt / 3.0), 0, 1)
	if gun and not m.knobs.armed(): gun = false; m.say("The weapons are safe: switch the master arm on")
	if gun and heat >= 1: gun = false; m.say("The gun is hot. Let it cool")
	next -= dt; _turning(dt)
	while gun and next <= 0: next = maxf(next, -0.1) + 1.0 / 18; _shot()
	_rounds(dt); var c := contacts(9000.0); if a.T != null or not c.is_empty() or a.alarm.visible or gun: hot_t = 5.0
	hot = on and hot_t > 0
var turn_a := Vector3.ZERO; var turn_v := Vector3.ZERO; var turn_of = null      # how hard the target turns
func _turning(dt: float) -> void:
	var q = a.T
	if q == null or q != turn_of: turn_of = q; turn_a = Vector3.ZERO; turn_v = q.v if q != null else Vector3.ZERO; return
	turn_a = turn_a.lerp(((q.v - turn_v) / dt).limit_length(95.0), 1 - exp(-dt * 3.0)); turn_v = q.v
func lead(q) -> Vector3:      # where to aim so that the rounds and the plane meet
	var c: Vector3 = a._pos(); var t: float = q.p.distance_to(c) / ROUND
	for i in 2: t = (q.p + (q.v - a._vel()) * t).distance_to(c) / ROUND
	return q.p + (q.v - a._vel()) * t + Vector3(0, 4.9 * t * t, 0) + turn_a * 0.5 * t * t
func _shot() -> void:
	var q: Quaternion = a._quat(); var f := q * Vector3(0, 0, -1); var p: Vector3 = a._pos() + q * Vector3(m.P.span * 0.08, 0.35, -m.P.length * 0.28); var T = a.T; hot_t = 10.0
	if T != null and not T.ground and T.p.distance_to(p) < 1700: var to := (lead(T) - p).normalized(); if f.angle_to(to) < 0.075: f = to      # a helping hand: a thumb on glass is not a stick
	elif T != null and T.ground and T.p.distance_to(p) < 2600 and f.angle_to(T.p - p) < 0.06: f = (T.p + Vector3(0, 2, 0) - p).normalized()
	f = (f + Vector3(a._rs(), a._rs(), a._rs()) * 0.0022).normalized(); fly.append([p, a._vel() + f * ROUND, 0.0]); if fly.size() > 48: fly.pop_front()
	m.fx.puff({"x": p.x, "y": p.y, "z": p.z, "vx": m.s.v[0], "vy": m.s.v[1], "vz": m.s.v[2], "s": 0.5, "gr": 2.0, "life": 0.04, "c": [9.0, 6.0, 2.6], "a": 0.8, "hot": 1}); a.shake = maxf(a.shake, 0.05)
func _rounds(dt: float) -> void:
	if fly.is_empty(): return
	var L: Array = contacts(4000.0)
	if a.R != null and not m.globe.on: L.append_array(a.R.T.filter(func(q) -> bool: return q.down <= 0))
	for b in fly:
		var p0: Vector3 = b[0]; b[1].y -= 9.8 * dt; b[0] += b[1] * dt; b[2] += dt; var gone: bool = b[2] > 1.9
		for q in L:
			var rad := 9.0 if q.ground else 7.0
			if q.id != "": rad = clampf(float(m.friends.others[q.id].P.span) * 0.5, 6, 22)
			var v: Vector3 = b[1] - q.v; var at: Vector3 = Geometry3D.get_closest_point_to_segment(q.p, p0, p0 + v * dt)
			if at.distance_to(q.p) < rad: gone = true; _struck(q, at); break
		if not gone and b[0].y < World.height(b[0].x, b[0].z): gone = true; m.fx.puff({"x": b[0].x, "y": b[0].y + 0.5, "z": b[0].z, "vx": 0.0, "vy": 5.0, "vz": 0.0, "s": 0.7, "gr": 3.0, "life": 0.9, "c": [0.4, 0.33, 0.24], "a": 0.6, "up": -4.0, "drag": 1.0})
		if gone: b[2] = 99.0
	fly = fly.filter(func(b) -> bool: return b[2] < 90)
func _struck(q, at: Vector3) -> void:
	hit_t = 0.22; m._play("click", 0.5, 0.7); m.fx.puff({"x": at.x, "y": at.y, "z": at.z, "vx": q.v.x, "vy": q.v.y, "vz": q.v.z, "s": 0.6, "gr": 5.0, "life": 0.12, "c": [9.0, 5.0, 2.0], "a": 0.9, "hot": 1}); var k: String = q.id if q.id != "" else str(q.i); hp[k] = int(hp.get(k, 0)) + 1
	if hp[k] < (14 if q.ground else (9 if q.id != "" else 7)): return
	hp[k] = 0
	if q.id != "": a.shell(q); return      # a friend: his own game decides what it does to his plane, as with a missile
	a._bang(q.p, q.ground, not q.ground); a._ruin(q); kills += 1; m.say(("Direct hit: " if q.ground else "Shot down: ") + q.name.to_lower(), 4); a._say("hit" if q.ground else "splash"); if a.T == q: a.unlock(true)

func draw_now(dt: float, _cam: Camera3D) -> void:
	var show: bool = on and m.screen == "fly" and a.see == null; visible = show
	var mm: MultiMesh = tr.multimesh; mm.visible_instance_count = fly.size()
	for i in fly.size(): var d: Vector3 = (fly[i][1] as Vector3).normalized(); mm.set_instance_transform(i, Transform3D(Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.99 else Vector3.RIGHT), fly[i][0]))
	var loud: bool = gun and not m.muted and m.screen == "fly"
	if loud != snd.playing: snd.playing = loud
	for k in K: if K[k].visible != show: K[k].visible = show
	if H.t.capR.visible == show: H.t.capR.visible = not show
	scope.visible = show and hot
	if not show: return
	sweep = fposmod(sweep + dt * 1.9, TAU); hint_t += dt; H.txt("nfMis", str(a.left)); H.txt("nfGun", "hot" if heat > 0.75 else ""); H.txt("nfLock", "next" if a.T != null else "on"); K.fMis.on = a.run.get("ready", false); K.fMis.off = a.T == null or a.left <= 0; K.fFlare.on = a.alarm.visible and fmod(hint_t, 0.3) < 0.15
	if K.fLock.position.x < 1: _place()
	queue_redraw()
	if scope.visible: scope.queue_redraw()

func _at(p: Vector3) -> Array:      # [where on the screen, is it really there]
	var cam: Camera3D = m.cam; var v: Vector3 = cam.global_transform.affine_inverse() * p; var h := tan(deg_to_rad(cam.fov) / 2); var z := maxf(absf(v.z), 0.01); var X := v.x / (z * h * size.x / maxf(1, size.y)); var Y := v.y / (z * h); var gone := v.z > 0 or absf(X) > 0.86 or absf(Y) > 0.80
	if gone: var k := maxf(maxf(absf(X) / 0.72, absf(Y) / 0.56), 1e-3); X /= k; Y /= k
	return [Vector2((X + 1) / 2 * size.x, (1 - Y) / 2 * size.y), not gone]
func _words(o: Vector2, t: String, c: Color, s := 14) -> void:
	var w := F7.get_string_size(t, 0, -1, s).x; draw_string_outline(F7, o - Vector2(w / 2, 0), t, 0, -1, s, 4, Color(0, 0, 0, 0.55 * c.a)); draw_string(F7, o - Vector2(w / 2, 0), t, 0, -1, s, c)
func _corners(o: Vector2, r: float, l: float, c: Color, w: float) -> void:
	for q in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]: draw_polyline(PackedVector2Array([o + q * Vector2(r - l, r), o + q * r, o + q * Vector2(r, r - l)]), c, w, true)
static func far(d: float) -> String: return "%.1f km" % (d / 1000) if d > 950 else "%d m" % (roundi(d / 10) * 10)
func _draw() -> void:
	if a == null or not on: return
	var me: Vector3 = a._pos(); var T = a.T; var f: Vector3 = a._quat() * Vector3(0, 0, -1)
	# where the nose points, and the ring the seeker looks through
	var n := _at(me + f * 1500.0)
	if n[1]:
		var c := Color(OK, 0.9 if hot else 0.45); for q in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]: draw_line(n[0] + q * 5, n[0] + q * 13, c, 2, true)
		if T != null: draw_arc(n[0], size.y * 0.15, 0, TAU, 64, Color(OK, 0.30), 1.5, true)
		if hit_t > 0: for q in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]: draw_line(n[0] + q * 7, n[0] + q * 17, Color.WHITE, 3, true)
	var shown := 0
	for q in contacts():
		if q == T: continue
		var o := _at(q.p); var d: float = q.p.distance_to(me); shown += 1
		if shown > 8: break
		if not o[1]: continue
		var c := Color(WAIT if q.id != "" else OK, clampf(1.15 - d / 26000.0, 0.35, 0.9)); draw_rect(Rect2(o[0] - Vector2(11, 11), Vector2(22, 22)), c, false, 1.5); _words(o[0] + Vector2(0, 26), q.name + "  " + far(d), c, 13)
	if T != null:
		var o := _at(T.p); var lk: float = a.run.get("lk", 0.0); var ready: bool = a.run.get("ready", false); var c: Color = RED if ready else WAIT; var d: float = T.p.distance_to(me)
		if not o[1]:
			var g: Vector2 = (o[0] - size / 2).normalized(); var s := g.orthogonal(); draw_colored_polygon(PackedVector2Array([o[0] + g * 22, o[0] - g * 8 + s * 14, o[0] - g * 8 - s * 14]), c); _words(o[0] - g * 30 + Vector2(0, 5), far(d), c)
		else:
			_corners(o[0], lerpf(46, 21, lk), 9, c, 3)
			if lk > 0.02 and not ready: draw_arc(o[0], 33, -PI / 2, -PI / 2 + TAU * lk, 40, c, 3, true)
			if ready: var r := 31.0 + 2.5 * sin(hint_t * 14); draw_polyline(PackedVector2Array([o[0] + Vector2(0, -r), o[0] + Vector2(r, 0), o[0] + Vector2(0, r), o[0] + Vector2(-r, 0), o[0] + Vector2(0, -r)]), c, 2.5, true); _words(o[0] + Vector2(0, -42), "SHOOT", c, 17)
			elif lk > 0.02: _words(o[0] + Vector2(0, -42), "LOCKING", c, 14)
			_words(o[0] + Vector2(0, 56), T.name + "  " + far(d), c, 15)
			if not T.ground: _words(o[0] + Vector2(0, 73), "%d kt  %+d ft" % [roundi(T.v.length() * 1.94384), roundi((T.p.y - me.y) * 3.28084 / 100) * 100], Color(c, 0.85), 12)
		if not T.ground and d < 1700:      # the gun: put the cross on this ring
			var l := _at(lead(T)); var good := f.angle_to(lead(T) - me) < 0.05
			if l[1]:
				var g := Color(RED if good else OK, 0.95); draw_arc(l[0], 12, 0, TAU, 28, g, 2.5, true); draw_circle(l[0], 2.5, g)
				if o[1]: draw_line(l[0], l[0].lerp(o[0], 0.8), Color(g, 0.35), 1.5, true)
				if good: _words(l[0] + Vector2(0, 30), "GUN", g, 14)
	# a missile on its way to you: from which side
	if a.alarm.visible and a.from != null:
		var v: Vector3 = (m.cam as Camera3D).global_transform.basis.inverse() * (a.from - me); var an := atan2(-v.y * 0.35 + v.z, v.x); var k := 1.0 if fmod(hint_t, 0.26) < 0.15 else 0.45; var mid := size / 2; draw_arc(mid, size.y * 0.23, an - 0.34, an + 0.34, 24, Color(RED, k), 9, true); _words(mid + Vector2(cos(an), sin(an)) * size.y * 0.285, "MISSILE", Color(RED, k), 17)

class Scope extends Control:
	var f
	func _draw() -> void:
		var r := size.x / 2; var o := Vector2(r, r); var a = f.a; var me: Vector3 = a._pos(); var s = f.m.s; var fw: Vector3 = a._quat() * Vector3(0, 0, -1); var hd := atan2(fw.x, -fw.z); var far := 12000.0
		if a.T != null: var d: float = Vector2(a.T.p.x - me.x, a.T.p.z - me.z).length(); far = 6000.0 if d < 5000 else (12000.0 if d < 11000 else (24000.0 if d < 23000 else 60000.0))
		var g := f.OK as Color; draw_circle(o, r, Color(0.02, 0.07, 0.055, 0.74)); draw_arc(o, r - 1.5, 0, TAU, 72, Color(g, 0.75), 2, true)
		for k in [1.0 / 3, 2.0 / 3]: draw_arc(o, r * k, 0, TAU, 56, Color(g, 0.22), 1, true)
		draw_line(o, o + Vector2(0, -r + 3), Color(g, 0.28), 1, true); draw_line(o - Vector2(r - 3, 0), o + Vector2(r - 3, 0), Color(g, 0.15), 1, true)
		for i in 16: var t: float = f.sweep - i * 0.035; draw_line(o, o + Vector2(sin(t), -cos(t)) * (r - 3), Color(g, 0.20 * (1 - i / 16.0)), 3)
		for q in f.contacts(far): _blip(o, r, far, hd, me, q.p, atan2(q.v.x, -q.v.z), f.WAIT if q.id != "" else g, q == a.T)
		if a.T != null and a.T.ground: _blip(o, r, far, hd, me, a.T.p, 99.0, f.WAIT, true)
		for b in a.shots:
			if b.k != 2: continue
			var w := _spot(o, r, far, hd, me, b.p); draw_circle(w, 3, Color.WHITE if b.mine else (f.RED if fmod(f.hint_t, 0.24) < 0.15 else Color(f.RED, 0.3)))
		draw_colored_polygon(PackedVector2Array([o + Vector2(0, -7), o + Vector2(5, 6), o + Vector2(0, 3), o + Vector2(-5, 6)]), Color.WHITE); draw_string(f.F7, Vector2(r * 0.18, r * 1.93), "%d km" % int(far / 1000), 0, -1, 11, Color(g, 0.9))
	func _spot(o: Vector2, r: float, far: float, hd: float, me: Vector3, p: Vector3) -> Vector2: return o + (Vector2(p.x - me.x, p.z - me.z).rotated(-hd) / far * (r - 4)).limit_length(r - 6)
	func _blip(o: Vector2, r: float, far: float, hd: float, me: Vector3, p: Vector3, way: float, c: Color, sel: bool) -> void:
		var w := _spot(o, r, far, hd, me, p)
		if way > 90: draw_rect(Rect2(w - Vector2(3.5, 3.5), Vector2(7, 7)), c)
		else: var d := Vector2(sin(way - hd), -cos(way - hd)); var n := d.orthogonal(); draw_colored_polygon(PackedVector2Array([w + d * 7, w - d * 4 + n * 4.5, w - d * 4 - n * 4.5]), c)
		if sel: draw_arc(w, 10, 0, TAU, 24, f.RED, 2, true)

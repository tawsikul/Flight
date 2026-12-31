extends Control
## The small map in the corner (groundmap.js): the airport from above, turned so that your nose points up, your plane in orange,
## friends in blue. Drawn from the same lines the game itself uses.
const World = preload("res://src/world.gd")
const Stands = preload("res://src/stands.gd")
const INK := {"land": Color("22332b"), "apron": Color("59616a"), "taxi": Color("4a525b"), "run": Color("2b2f34"), "house": Color("8b97a2"), "gate": Color("cfd8de"), "line": Color("e2b13c"), "me": Color("ff8a2a"), "pal": Color("5fb4ff")}
var shapes: Array = []
var me := {}; var pals: Array = []; var zoom := 0.0; var font: Font; var mt := 0.0
var view = null                # the big map: {x, z, k} to look at, north up, instead of following the plane
var fs := 10.5                 # size of the words
var route: Array = []          # the way the autopilot flies, in world metres
var way: Array = []            # the green line on the ground
var plan := {}                 # the push back plan: {L: the way of the tail, ok, G: {x, z, h} where the plane shall stand}

func _init() -> void: clip_contents = true; mouse_filter = Control.MOUSE_FILTER_IGNORE

## what lies on the ground at one airport, in world metres
## many shapes as one piece that is drawn in one go (cut into triangles once, not at every picture)
static func _pour(polys: Array) -> ArrayMesh:
	var vs := PackedVector2Array(); var ix := PackedInt32Array()
	for p in polys:
		var q: PackedVector2Array = p
		if q.size() > 3 and q[0].distance_to(q[q.size() - 1]) < 0.01: q = q.slice(0, q.size() - 1)
		if q.size() < 3: continue
		var t := Geometry2D.triangulate_polygon(q)
		if t.is_empty(): continue
		var o := vs.size(); vs.append_array(q)
		for k in t: ix.append(o + k)
	if ix.is_empty(): return null
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = vs; arr[Mesh.ARRAY_INDEX] = ix; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); return m
## a real airport: everything from the lines the game itself lays on the ground there
static func _real_shapes(a: Dictionary) -> Dictionary:
	var S := {"runs": [], "taxi": [], "pads": [], "houses": [], "stands": [], "wide": [], "pads_m": null, "houses_m": null}; var q: Dictionary = a.real; var pl: Dictionary = q.get("plan", {})
	var L := func(t) -> PackedVector2Array:
		var o := PackedVector2Array()
		for k in range(0, t.size(), 2): o.append(Vector2(q.ox + t[k] * q.sc, q.oz + t[k + 1] * q.sc))
		return o
	for r in q.rw: S.runs.append({"a": Vector2(q.ox + r.a.x * q.sc, q.oz + r.a.y * q.sc), "b": Vector2(q.ox + r.b.x * q.sc, q.oz + r.b.y * q.sc), "w": r.wid, "soft": r.soft, "ids": r.sign.ids if r.has("sign") else r.ids})
	var tw: float = pl.get("tw", 18.0)
	for t in pl.get("taxi", []): S.wide.append([L.call(t), tw])
	var pads: Array = []; var houses: Array = []
	for s in q.get("stands", []):
		if s.lead != null: S.wide.append([L.call(s.lead), tw * 0.8])
		var at := func(u: float, v: float) -> Vector2: return Vector2(q.ox + (s.x + s.dx * u - s.dz * v) * q.sc, q.oz + (s.z + s.dz * u + s.dx * v) * q.sc)
		pads.append(PackedVector2Array([at.call(s.l / 2, -s.w / 2), at.call(s.l / 2, s.w / 2), at.call(-s.l / 2, s.w / 2), at.call(-s.l / 2, -s.w / 2)]))
		S.stands.append([Vector2(q.ox + s.x * q.sc, q.oz + s.z * q.sc), RegEx.create_from_string("^(Gate|Stand|Parking|Hangar)\\s+").sub(s.name, "")])
	for t in pl.get("areas", []): pads.append(L.call(t))
	for h in pl.get("houses", []): houses.append(L.call(h))
	S.pads_m = _pour(pads); S.houses_m = _pour(houses); return S
static func shapes_of(a: Dictionary, i: int) -> Dictionary:
	if a.has("real"): return _real_shapes(a)
	var S := {"runs": [], "taxi": [], "pads": [], "houses": [], "stands": []}
	var at := func(al: float, ac: float) -> Vector2: return Vector2(a.x + a.dx * al - a.dz * ac, a.z + a.dz * al + a.dx * ac)
	var box := func(al: float, ac: float, l: float, w: float) -> PackedVector2Array: return PackedVector2Array([at.call(al - l / 2, ac - w / 2), at.call(al + l / 2, ac - w / 2), at.call(al + l / 2, ac + w / 2), at.call(al - l / 2, ac + w / 2)])
	var h: float = a.len / 2; var n := roundi(a.hdg / 10.0)
	S.runs.append({"a": at.call(-h, 0), "b": at.call(h, 0), "w": a.wid, "ids": ["%02d" % (n if n else 36), "%02d" % ((n + 18) % 36 if (n + 18) % 36 else 36)]})
	for q in World.PAVED:
		if q[0] == i: S.pads.append(box.call(q[1], q[2], q[3], q[4]))
	var T: Array = []
	if i == 0:
		T.append([at.call(-1775, 200), at.call(1775, 200)])
		for al in [-1750, -900, 0, 900, 1750]: T.append([at.call(al, 200), at.call(al, 20)])
		T.append([at.call(-100, 262), at.call(700, 262)])
		for g in 7: T.append([at.call(-30 + g * 110, 262), at.call(-30 + g * 110, 388)])
		S.houses.append_array([box.call(300, 458, 560, 34), box.call(-190, 452, 18, 18), box.call(-225, 440, 24, 30), box.call(-640, 432, 54, 124)])
		for g in 6: S.houses.append(box.call(-1470 + g * 62, 356, 44, 44))
	else:
		T.append_array([[at.call(-300, 46), at.call(130, 46)], [at.call(120, 46), at.call(120, 0)]]); S.houses.append_array([box.call(-330, 104, 12, 12), box.call(-279, 104, 46, 24), box.call(-386, 96, 26, 26)])
	S.taxi = T
	var rx := RegEx.create_from_string("^(Gate|Stand|Parking|Hangar)\\s+")
	for s in Stands.isle(i):
		var ac: float = s.ac if s.has("ac") else s.nose - 30; var p: Vector2 = at.call(s.al, ac); S.stands.append([p, rx.sub(s.name, "")])
	return S

## the outline of a plane from above, to scale: nose up at 0,0 = the balance point
static func plan_shape(P: Dictionary) -> PackedVector2Array:
	var L: float = P.length; var W: float = P.span / 2; var b: float = (0.044 if P.kind == "airliner" else 0.05) * L; var f: float = -L * ((1 - P.cgFrac * 0.86) if P.get("cgFrac", 0) else 0.45); var t := f + L
	var sw: float = tan(deg_to_rad(P.sweep if P.get("sweep", 0) else (32.0 if P.kind == "airliner" else 2.0))) * W; var c: float = P.S / P.span; var r := -c * 0.75; var tip := c * (0.35 if P.kind == "fighter" else 0.42)
	var half: Array = [Vector2(0, f), Vector2(b * 0.6, f + L * 0.035), Vector2(b, f + L * 0.13), Vector2(b, r), Vector2(W, r + sw), Vector2(W, r + sw + tip), Vector2(b, r + c * 1.55), Vector2(b * 0.8, t - L * 0.13), Vector2(W * 0.36, t - L * 0.045), Vector2(W * 0.36, t), Vector2(0, t - L * 0.02)]
	var out := PackedVector2Array(half)
	for k in range(half.size() - 2, 0, -1): out.append(Vector2(-half[k].x, half[k].y))
	return out

func feed(m: Dictionary, friends: Array, dt: float) -> void:
	me = m; pals = friends; mt -= dt
	if shapes.is_empty():
		for i in World.AIRPORTS.size(): shapes.append(shapes_of(World.AIRPORTS[i], i))
	if mt <= 0:
		mt = 0.1; var S := size.x; var want: float = (clampf(5200.0 / maxf(900.0, m.agl * 9), 0.006, 0.09) * S / 170.0) if m.air else (0.09 if m.v > 25 else 0.32)
		zoom = (zoom + (want - zoom) * 0.12) if zoom > 0 else want
	queue_redraw()

func _plane(o: Dictionary, k: float, px_size: float, fill: Color, edge: bool) -> void:
	var s := maxf(1.0, px_size / k / o.P.span); var pts := plan_shape(o.P); var xf := Transform2D(o.h, Vector2(o.x, o.z)) * Transform2D(0.0, Vector2(s, s), 0.0, Vector2.ZERO)
	var w := xf * pts; draw_colored_polygon(w, fill)
	if edge: w.append(w[0]); draw_polyline(w, Color.WHITE, 1.2 / k, true)

func _draw() -> void:
	if me.is_empty() or (view == null and zoom <= 0): return
	var S := size.x; var H := size.y; var k := zoom; var px := 1.0 / k; var f := Vector2(sin(me.h), -cos(me.h)); var up := S * 0.16 / k; var v := Vector2(me.x, me.z) + f * up; var turn: float = me.h
	if view != null: k = view.k; px = 1.0 / k; v = Vector2(view.x, view.z); turn = 0.0
	draw_rect(Rect2(Vector2.ZERO, size), INK.land)
	var xf := Transform2D(0.0, Vector2(S / 2, H / 2)) * Transform2D(-turn, Vector2.ZERO) * Transform2D(0.0, Vector2(k, k), 0.0, Vector2.ZERO) * Transform2D(0.0, -v)
	draw_set_transform_matrix(xf)
	for M in shapes:
		if (M.runs[0].a as Vector2).distance_to(v) > 9000 + 600 / k: continue
		for p in M.pads: draw_colored_polygon(p, INK.apron)
		if M.get("pads_m") != null: draw_mesh(M.pads_m, null, Transform2D.IDENTITY, INK.apron)
		for t in M.get("wide", []): draw_polyline(t[0], INK.taxi, maxf(t[1], 1.6 * px), true)
	for M in shapes:
		if (M.runs[0].a as Vector2).distance_to(v) > 9000 + 600 / k: continue
		if k > 0.05:
			for p in M.houses: draw_colored_polygon(p, INK.house)
			if M.get("houses_m") != null: draw_mesh(M.houses_m, null, Transform2D.IDENTITY, INK.house)
		if k > 0.12:
			for t in M.taxi: draw_line(t[0], t[1], INK.line, maxf(0.35, 0.8 * px), true)
			for t in M.get("wide", []): draw_polyline(t[0], INK.line, maxf(0.35, 0.8 * px), true)
		for r in M.runs:
			draw_line(r.a, r.b, Color("4c6b46") if r.get("soft", false) else INK.run, maxf(r.w, 3 * px))
			if k > 0.03 and not r.get("soft", false): draw_dashed_line(r.a, r.b, Color("e8edf0"), maxf(0.9, px), 30.0, true)
	if way.size() > 1: draw_polyline(PackedVector2Array(way), Color("4dff9a"), maxf(1.2, 3 * px), true)
	if route.size() > 1: draw_polyline(PackedVector2Array(route), Color("ff72f0"), 2.5 * px, true)
	var good := Color("4dff9a"); var poor := Color("ff6a52")
	if not plan.is_empty():      # the way the tail goes: a wide soft band, and a dashed line in its middle
		var L := PackedVector2Array(plan.L); draw_polyline(L, Color(77 / 255.0, 1, 154 / 255.0, 0.28) if plan.ok else Color(1, 90 / 255.0, 70 / 255.0, 0.28), float(me.P.get("track", 6.0)), true)
		for i in range(1, L.size()): draw_line(L[i - 1], L[i], good if plan.ok else poor, 2.4 * px, true) if i % 2 == 1 else null
	for o in pals: _plane(o, k, 15.0, INK.pal, false)
	_plane(me, k, 20.0, INK.me, true)
	if not plan.is_empty():      # where it shall stand: the outline, with a white dot at the nose to turn it by
		var G: Dictionary = plan.G; var gx := Transform2D(G.h, Vector2(G.x, G.z)); var w: PackedVector2Array = gx * plan_shape(me.P); var col := good if plan.ok else poor
		draw_colored_polygon(w, Color(77 / 255.0, 1, 154 / 255.0, 0.30) if plan.ok else Color(1, 90 / 255.0, 70 / 255.0, 0.30)); w.append(w[0]); draw_polyline(w, col, 2.4 * px, true)
		var r: float = me.P.length * 0.62 + 16 * px; draw_line(gx * Vector2(0, -me.P.length * 0.5), gx * Vector2(0, -r), col, 2.4 * px, true); draw_circle(gx * Vector2(0, -r), 13 * px, Color.WHITE); draw_arc(gx * Vector2(0, -r), 13 * px, 0, TAU, 28, col, 2.4 * px, true)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	# words stay upright and the same size
	var at := func(p: Vector2) -> Vector2: return xf * p
	var word := func(t: String, p: Vector2, fs: float, col: Color, box) -> void:
		var q: Vector2 = at.call(p)
		if q.x < -40 or q.y < -20 or q.x > S + 40 or q.y > H + 20 or t == "": return
		var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, int(fs)).x
		if box != null: draw_rect(Rect2(q.x - w / 2 - 4, q.y - fs * 0.62, w + 8, fs * 1.24), box)
		draw_string(font, Vector2(q.x - w / 2, q.y + fs * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, int(fs), col)
	for M in shapes:
		if k > 0.022:
			for r in M.runs:
				var d: Vector2 = ((r.b as Vector2) - r.a).normalized(); var o := maxf(40.0, 26.0 / k)
				word.call(r.ids[0], (r.a as Vector2) - d * o, fs * 1.15, Color.WHITE, Color(150 / 255.0, 24 / 255.0, 16 / 255.0, 0.92)); word.call(r.ids[1], (r.b as Vector2) + d * o, fs * 1.15, Color.WHITE, Color(150 / 255.0, 24 / 255.0, 16 / 255.0, 0.92))
		if k > 0.42:
			for s in M.stands: word.call(s[1], s[0], fs, INK.gate, Color(20 / 255.0, 28 / 255.0, 34 / 255.0, 0.65))
	for o in pals:
		if o.get("name", "") != "" and k > 0.004: word.call(o.name, Vector2(o.x, o.z - 26 / k), fs, Color("d6ebff"), null)
	if view != null: return
	# north, and how far a finger's width is
	draw_set_transform_matrix(Transform2D(-turn, Vector2(S - 15, 15)))
	draw_colored_polygon(PackedVector2Array([Vector2(0, -9), Vector2(4, 5), Vector2(0, 2), Vector2(-4, 5)]), Color.WHITE)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	var b := 20000
	for x in [20, 50, 100, 200, 500, 1000, 2000, 5000, 10000, 20000]:
		if x * k > 34: b = x; break
	draw_rect(Rect2(8, H - 8, b * k, 2), Color(1, 1, 1, 0.9)); draw_string(font, Vector2(8, H - 12), ("%d m" % b) if b < 1000 else ("%d km" % (b / 1000)), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1, 1, 1, 0.9))

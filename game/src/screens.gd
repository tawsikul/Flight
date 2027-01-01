extends RefCounted
## What the cockpit screens show (screens.js). Every page draws from the same live figures.
const World := preload("res://src/world.gd")
const DEG := PI / 180.0
const G := Color("5dff8f"); const C := Color("46d9ff"); const M := Color("ff5cf0"); const A := Color("ffb02e"); const R := Color("ff4438"); const W := Color("f2f5f7"); const BG := Color("05070a"); const GREY := Color("9fb2c4")
static var pic: ImageTexture; static var pic_task := -1; static var pic_im: Image
static func turn(a: float) -> float: return fposmod(a, 360.0)
static func pad3(a: float) -> String: return "%03d" % (roundi(turn(a)) % 360)
static func many(v: float) -> String:      # 12,345
	var s := str(absi(roundi(v))); var o := ""
	while s.length() > 3: o = "," + s.right(3) + o; s = s.left(-3)
	return ("-" if v < 0 else "") + s + o
## the island seen from above, worked out once beside the game
static func island() -> Texture2D:
	if pic != null: return pic
	if pic_task < 0:
		pic_task = WorkerThreadPool.add_task(func() -> void:
			var N := 192; var im := Image.create(N, N, false, Image.FORMAT_RGB8)
			for j in N:
				for i in N:
					var x: float = ((i + 0.5) / N - 0.5) * World.SIZE; var z: float = ((j + 0.5) / N - 0.5) * World.SIZE; var h: float = World.land(x, z); var s: float = clampf((h - World.land(x - 90, z - 90)) / 70.0, -1, 1) * 16 if h >= 0 else 0.0
					var c := [6, 26, 48] if h < 0 else ([20, 58, 30] if h < 250 else ([62, 70, 26] if h < 700 else ([92, 62, 28] if h < 1300 else [120, 104, 92]))); im.set_pixel(i, j, Color8(clampi(int(c[0] + s), 0, 255), clampi(int(c[1] + s), 0, 255), clampi(int(c[2] + s), 0, 255)))
			pic_im = im)
	elif WorkerThreadPool.is_task_completed(pic_task): WorkerThreadPool.wait_for_task_completion(pic_task); pic_task = -1; pic = ImageTexture.create_from_image(pic_im); pic_im = null
	return pic
static func quit() -> void:
	if pic_task >= 0 and pic == null: WorkerThreadPool.wait_for_task_completion(pic_task); pic_task = -1

class Page extends Control:
	const L := preload("res://src/screens.gd"); static var fonts := {}
	var half: Array = []; var comp = null; var page := ""; var d := {}; var S := 512.0; var H := 512.0; var q := {}; var T := Transform2D.IDENTITY
	func at(t: Transform2D) -> void: T = t; draw_set_transform_matrix(t)
	func face() -> Font:
		if not fonts.has(600): fonts[600] = load("res://ui/font/barlow-600.woff2")
		return fonts[600]
	func text(s, x: float, y: float, col := W, size := 18.0, al := 0, bold := false) -> void:      # al: 0 middle, -1 starts here, 1 ends here
		var k := 700 if bold else 600
		if not fonts.has(k): fonts[k] = load("res://ui/font/barlow-%d.woff2" % k)
		var f: Font = fonts[k]; var n := maxi(1, roundi(size)); var t := str(s); var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, n).x * 0.94; draw_set_transform_matrix(T * Transform2D(0, Vector2(0.94, 1), 0, Vector2(x - w * (0.5 if al == 0 else (1.0 if al > 0 else 0.0)), y + size * 0.35))); draw_string(f, Vector2.ZERO, t, HORIZONTAL_ALIGNMENT_LEFT, -1, n, col); draw_set_transform_matrix(T)
	func line(x0: float, y0: float, x1: float, y1: float, c: Color, w := 2.0) -> void: draw_line(Vector2(x0, y0), Vector2(x1, y1), c, w, true)
	func box(x: float, y: float, w: float, h: float, c: Color) -> void: draw_rect(Rect2(x, y, w, h), c)
	func frame(x: float, y: float, w: float, h: float, c: Color, lw := 2.0) -> void: draw_rect(Rect2(x, y, w, h), c, false, lw)
	func poly(P: Array, c: Color) -> void:
		var v := PackedVector2Array()
		for i in range(0, P.size(), 2): v.append(Vector2(P[i], P[i + 1]))
		draw_colored_polygon(v, c)
	func _draw() -> void:
		if d.is_empty(): return
		T = Transform2D.IDENTITY
		if d.get("test", false) and page != "hud": box(0, 0, S, H, [R, G, Color("3f96e6"), W][int(Time.get_ticks_msec() / 400) % 4]); return      # the lamp test
		if half.size() == 2:
			one(half[0], S / 2, H); box(S / 2, 0, S / 2, H, BG); at(Transform2D(0, Vector2(S / 2, 0))); one(half[1], S / 2, H); at(Transform2D.IDENTITY); return
		match page:
			"pfd": pfd(S, H)
			"nd": nd(S, H, d.range, not d.get("arc", false))
			"map": nd(S, H, 20.0, true)
			"eng": eng(S, H)
			"sys": sys(S, H)
			"fms": fms(S, H)
			"cdu": comp.draw(self, S, H, face())
			"ded": ded(S, H)
			"hud": hud(S, H)
			"tdi": tdi(S, H)
			"teb": teb(S, H)
			"wideL": pfd(S / 2, H * 0.99); box(S / 2, 0, S / 2, H, BG); at(Transform2D(0, Vector2(S / 2, 0))); eng(S / 2, H); at(Transform2D.IDENTITY)
			"wideR": nd(S / 2, H, d.range, true); at(Transform2D(0, Vector2(S / 2, 0))); sys(S / 2, H); at(Transform2D.IDENTITY)
			"num0": num("%03d" % roundi(d.speed))
			"num1": num("%.2f" % d.mach)
			"num2": num(L.pad3(d.heading))
			"num3": num("%03d" % roundi(d.alt / 100))
			"num4": num(L.pad3(d.home_hdg))
			"com1": num("118.30")
			"com2": num("121.90")
	func one(p: String, S: float, H: float) -> void:
		match p:
			"pfd": pfd(S, H * 0.99)
			"nd": nd(S, H, d.range, true)
			"eng": eng(S, H)
			"sys": sys(S, H)
			"map": nd(S, H, 20.0, true)
	func num(s: String) -> void: box(0, 0, S, H, Color("060707")); text(s, S / 2, H * 0.54, Color("f2f3ec"), H * 0.86, 0, true)
	func tape(x: float, w: float, H: float, v: float, step: float, px: float, big: int, left: bool, label: String) -> void:
		box(x, 44, w, H - 100, Color(0.196, 0.235, 0.282, 0.62)); var cy := H * 0.46; var edge := x + w if left else x; var n := ceili((v - H * 0.5 / px) / step)
		while n * step < v + H * 0.5 / px:
			var y := cy - (n * step - v) * px
			if n >= 0 and y > 48 and y < H - 60:
				var m := n % big == 0; line(edge, y, edge + (-1 if left else 1) * (14 if m else 8), y, W)
				if m and absf(y - cy) > 24 and y > 54 and y < H - 66: text(n * step if step != floorf(step) else int(n * step), x + w - 20 if left else x + 20, y, W, 19, 1 if left else -1)
			n += 1
		box(x + 2, cy - 19, w - 4, 38, Color.BLACK); frame(x + 2, cy - 19, w - 4, 38, W); text(label, x + w / 2, cy + 1, G, 28 if left else 24, 0, true)
	func pfd(S: float, H: float) -> void:
		box(0, 0, S, H, BG); var cx := S * 0.47; var cy := H * 0.46; var r := minf(S * 0.27, H * 0.33); var k := r / 24; var base := T
		at(base * Transform2D(-d.bank * DEG, Vector2(cx, cy)) * Transform2D(0, Vector2(0, d.pitch * k)))
		draw_polygon(PackedVector2Array([Vector2(-900, -2400), Vector2(900, -2400), Vector2(900, -r * 2), Vector2(-900, -r * 2)]), PackedColorArray([Color("0d4fa3")])); draw_polygon(PackedVector2Array([Vector2(-900, -r * 2), Vector2(900, -r * 2), Vector2(900, 0), Vector2(-900, 0)]), PackedColorArray([Color("0d4fa3"), Color("0d4fa3"), Color("3f96e6"), Color("3f96e6")])); box(-900, 0, 1800, 2400, Color("6e451d")); line(-900, 0, 900, 0, W, 2.5)
		for p in range(-90, 91, 5):
			if p != 0 and absf(p - d.pitch) < 28:
				var w := 18.0 if p % 10 != 0 else 44.0; line(-w, -p * k, w, -p * k, W, 2.5)
				if p % 10 == 0: text(absi(p), w + 18, -p * k, W, 16); text(absi(p), -w - 18, -p * k, W, 16)
		at(base); box(0, 0, S, cy - r, BG); box(0, cy + r, S, H - cy - r, BG); box(0, 0, cx - r, H, BG); box(cx + r, 0, S - cx - r, H, BG)
		for s in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:      # round corners
			var P := PackedVector2Array([Vector2(cx + s[0] * r, cy + s[1] * r)]); var u := 26.0; var o := Vector2(cx + s[0] * (r - u), cy + s[1] * (r - u))
			for i in 7: var a := i / 6.0 * PI / 2; P.append(o + Vector2(s[0] * cos(a), s[1] * sin(a)) * u)
			draw_colored_polygon(P, BG)
		if str(d.ap) != "": text(d.ap, S * 0.47, H * 0.045, G, S * 0.042, 0, true)
		at(base * Transform2D(0, Vector2(cx, cy)))
		for b in [-60, -45, -30, -20, -10, 0, 10, 20, 30, 45, 60]: var a: float = (b - 90) * DEG; var l := 7.0 if b % 30 != 0 else 13.0; line(cos(a) * (r + 2), sin(a) * (r + 2), cos(a) * (r + 2 + l), sin(a) * (r + 2 + l), W)
		at(base * Transform2D(-clampf(d.bank, -62, 62) * DEG, Vector2(cx, cy))); poly([0, -r + 1, -9, -r + 16, 9, -r + 16], A); at(base)
		for s in [-1, 1]:
			box(cx + (r * 0.3 if s > 0 else -r * 0.75), cy - 4, r * 0.45, 8, Color("111111")); frame(cx + (r * 0.3 if s > 0 else -r * 0.75), cy - 4, r * 0.45, 8, A, 3); box(cx + (r * 0.3 if s > 0 else -r * 0.3 - 7), cy, 7, 12, A)
		box(cx - 4, cy - 4, 8, 8, A)
		tape(S * 0.02, S * 0.15, H, d.speed, 10, H * 0.0062, 2, true, str(roundi(d.speed))); tape(S * 0.79, S * 0.155, H, d.alt, 100, H * 0.00066, 2, false, str(roundi(d.alt / 10) * 10))
		box(S * 0.955, H * 0.2, S * 0.04, H * 0.52, Color(0.196, 0.235, 0.282, 0.5)); line(S * 0.995, cy, S * 0.957, cy - clampf(d.vs / 4000, -1, 1) * H * 0.24, G, 4)
		if absf(d.vs) > 250: text(("+" if d.vs > 0 else "") + str(roundi(d.vs / 100) * 100), S * 0.93, H * 0.79, G, 17)
		box(cx - r, H * 0.86, r * 2, H * 0.12, Color(0.196, 0.235, 0.282, 0.62)); var qh := r / 26; var h := ceili((d.heading - 26) / 5) * 5
		while h < d.heading + 26:
			var x: float = cx + (h - d.heading) * qh; line(x, H * 0.86, x, H * (0.875 if h % 10 != 0 else 0.885), W)
			if h % 10 == 0 and absf(x - cx) < r - 8: text(int(L.turn(h) / 10), x, H * 0.92, W, 18)
			h += 5
		poly([cx, H * 0.865, cx - 8, H * 0.85, cx + 8, H * 0.85], A)
		if d.mach > 0.3: text("M %.2f" % d.mach, S * 0.095, H * 0.92, G, 20)
		if d.agl < 2500 or d.ground: text("GND" if d.ground else "AGL %d" % (roundi(minf(d.agl, 2500) / 10) * 10), cx, cy + r - 16, G, 19, 0, true)
		if d.get("fd", true) and not d.get("bar", []).is_empty() and not d.ground: line(cx + d.bar[0] / 30.0 * r * 0.7, cy - r * 0.45, cx + d.bar[0] / 30.0 * r * 0.7, cy + r * 0.45, M, 3); line(cx - r * 0.45, cy - d.bar[1] / 10.0 * r * 0.6, cx + r * 0.45, cy - d.bar[1] / 10.0 * r * 0.6, M, 3)
		if d.get("fpv", false) and not d.ground: var bx: float = cx + clampf(d.slip / DEG, -15, 15) * k; var by: float = cy + clampf(d.pitch - d.path / DEG, -20, 20) * k; draw_arc(Vector2(bx, by), 8, 0, TAU, 20, G, 3); line(bx - 8, by, bx - 24, by, G, 3); line(bx + 8, by, bx + 24, by, G, 3); line(bx, by - 8, bx, by - 17, G, 3)
		if d.has("baro"): text(d.baro, S * 0.87, H * 0.92, G, 17)
		if d.get("metres", false): text("%d m" % roundi(d.alt / 3.28084), S * 0.87, H * 0.055, M, 20, 0, true)
		if d.get("as_mach", false): text("M %.3f" % d.mach, S * 0.095, H * 0.055, M, 20, 0, true)
		if d.stall: text("STALL", cx, cy - r * 0.55, R, 34, 0, true)
		if d.ils != null: beams(cx, cy, r, S, H, d.ils)
	func beams(cx: float, cy: float, r: float, S: float, H: float, q: Dictionary) -> void:
		var y := cy + r + H * 0.022; var x := cx + r + S * 0.022; var u := r * 0.72
		for i in [-1.0, -0.5, 0.5, 1.0]: draw_arc(Vector2(cx + u * i, y), 4, 0, TAU, 12, W, 2); draw_arc(Vector2(x, cy + u * i), 4, 0, TAU, 12, W, 2)
		line(cx, y - 8, cx, y + 8, W); line(x - 8, cy, x + 8, cy, W); var dm := func(a: float, b: float) -> void: poly([a, b - 9, a + 7, b, a, b + 9, a - 7, b], M)
		dm.call(cx - u * clampf(q.loc / 2.5, -1.06, 1.06), y)
		if q.gs_on: dm.call(x, cy + u * clampf(q.gs / 0.7, -1.06, 1.06))
		text(q.name, cx - r + 4, cy - r - H * 0.018, M, S * 0.036, -1, true)
	func nd(S: float, H: float, km: float, full: bool) -> void:
		var bg := Color("03060a"); var cx := S / 2; var cy := H * 0.52 if full else H * 0.72; var r := minf(S, H) * 0.41 if full else minf(S * 0.47, H * 0.6); var px := r / (km * 1000); var base := T; box(0, 0, S, H, bg); draw_circle(Vector2(cx, cy), r, Color("061a30") if d.pic == null else Color("051627"))
		at(base * Transform2D(-d.heading * DEG, Vector2(cx, cy)) * Transform2D(0, Vector2(px, px), 0, Vector2.ZERO))
		var nf: Dictionary = d.get("nd", {})
		if d.pic != null and nf.get("terr", true): var Z: float = World.SIZE; draw_texture_rect(d.pic, Rect2(-Z / 2 - d.x, -Z / 2 - d.z, Z, Z), false, Color(1, 1, 1, 0.85))
		var here := T
		for a in (World.AIRPORTS if nf.get("arpt", true) else []):
			if Vector2(a.x - d.x, a.z - d.z).length() > km * 1600 + a.len: continue
			at(here * Transform2D(a.hdg * DEG, Vector2(a.x - d.x, a.z - d.z))); var w := maxf(a.wid, 5 / px); box(-w / 2, -a.len / 2, w, a.len, W)
			for s in [-1, 1]: draw_dashed_line(Vector2(0, s * a.len / 2), Vector2(0, s * (a.len / 2 + 9000)), C, 1.5 / px, 8 / px)
		at(here)
		if nf.get("wx", false) and d.get("rain", 0.0) > 0.05:      # showers as the radar paints them
			for i in 26: var a := i * 2.4; var far2: float = (0.15 + fposmod(i * 0.377, 1.0)) * km * 1000; var ww: float = (600 + 1500 * fposmod(i * 0.61, 1.0)) * d.rain; draw_circle(Vector2(cos(a), sin(a)) * far2, ww, Color(0.1, 0.8, 0.2, 0.35)); draw_circle(Vector2(cos(a), sin(a)) * far2, ww * 0.45, Color(0.95, 0.85, 0.1, 0.45))
		if d.route.size() > 1 and nf.get("wpt", true):
			var P := PackedVector2Array()
			for v in d.route: P.append(Vector2(v[0] - d.x, v[1] - d.z) if v is Array else Vector2(v.x - d.x, v.y - d.z))
			draw_polyline(P, M, 3 / px)
		at(base)      # what sticks out of the circle is covered again
		var ring := PackedVector2Array(); var far := S + H
		for i in 65: ring.append(Vector2(cx, cy) + Vector2(cos(i / 64.0 * TAU), sin(i / 64.0 * TAU)) * r)
		for i in 64: draw_colored_polygon(PackedVector2Array([ring[i], ring[i + 1], Vector2(cx, cy) + (ring[i + 1] - Vector2(cx, cy)) / r * far, Vector2(cx, cy) + (ring[i] - Vector2(cx, cy)) / r * far]), bg)
		at(base * Transform2D(0, Vector2(cx, cy))); draw_arc(Vector2.ZERO, r, 0, TAU, 72, W, 2, true)
		for h in range(0, 360, 10): var a: float = (h - d.heading - 90) * DEG; var l := 8.0 if h % 30 != 0 else 15.0; line(cos(a) * r, sin(a) * r, cos(a) * (r - l), sin(a) * (r - l), W)
		for h in range(0, 360, 30): var a: float = (h - d.heading - 90) * DEG; text({0: "N", 90: "E", 180: "S", 270: "W"}.get(h, str(h / 10)), cos(a) * (r - 28), sin(a) * (r - 28), W if h % 90 != 0 else G, 20, 0, true)
		if nf.get("traf", true):
			for q in d.get("traffic", []):
				var v := Vector2(q[0] - d.x, q[1] - d.z).rotated(-d.heading * DEG) * px
				if v.length() < r - 12: poly([v.x, v.y - 9, v.x + 7, v.y, v.x, v.y + 9, v.x - 7, v.y], C); text("%+03d" % roundi((q[2] * 3.28084 - d.alt) / 100.0), v.x, v.y + 20, C, 15)
		for a in (World.AIRPORTS.slice(0, 6) if nf.get("arpt", true) else []): var dx: float = a.x - d.x; var dz: float = a.z - d.z; var b: float = (atan2(dx, -dz) / DEG - d.heading - 90) * DEG; var m := minf(Vector2(dx, dz).length() * px, r - 46); text((str(a.code) if str(a.get("code", "")) != "" else str(a.name)).to_upper(), cos(b) * m + 8, sin(b) * m - 16, C, 17, -1, true)
		for i in 24: draw_arc(Vector2.ZERO, r / 2, i / 24.0 * TAU, (i + 0.45) / 24.0 * TAU, 4, Color(1, 1, 1, 0.35), 2)
		line(0, -16, 0, 16, A, 3); line(-16, -2, 16, -2, A, 3); line(-7, 12, 7, 12, A, 3); at(base)
		box(cx - 34, 6, 68, 28, Color.BLACK); frame(cx - 34, 6, 68, 28, W); text(L.pad3(d.heading), cx, 21, G, 22, 0, true); text("GS %d" % roundi(d.gs), 10, 20, W, 18, -1); text("%d km" % roundi(km), S - 10, 20, C, 18, 1); text((str(d.to) if str(d.to) != "" else "HOME").to_upper() + " " + str(d.home), S - 10, H - 18, M, 18, 1)
	func dial(x: float, y: float, r: float, v: float, label: String, val: String, col := G, red := 1.01) -> void:
		var a0 := -210 * DEG; var a1 := 30 * DEG; var k := clampf(v, 0, 1); var o := Vector2(x, y); draw_arc(o, r, a0, a1, 40, Color("2b3540"), r * 0.13, true); draw_arc(o, r, a0, a0 + (a1 - a0) * maxf(0.004, k), 40, R if v > red else col, r * 0.13, true)
		var a := a0 + (a1 - a0) * k; line(x + cos(a) * r * 0.35, y + sin(a) * r * 0.35, x + cos(a) * r * 1.02, y + sin(a) * r * 1.02, W, 4); text(val, x + r * 0.42, y + r * 0.42, W, r * 0.36, 0, true); text(label, x, y + r * 0.86, C, r * 0.26)
	func eng(S: float, H: float) -> void:
		box(0, 0, S, H, BG); var n: int = d.engines; var r := minf(S / (n * 2.45), H * 0.19); text("ENGINE", S / 2, 18, C, 20, 0, true)
		for i in n: var x := S * (i + 0.5) / n; dial(x, H * 0.26, r, d.n1 / 110, "RPM" if d.prop else "N1 %", str(roundi(d.rpm)) if d.prop else "%.1f" % d.n1, G, 0.96); dial(x, H * 0.62, r * 0.82, (d.egt - 200) / 800, "EGT °C", str(roundi(d.egt)), A if d.burner > 0.05 else G, 0.92)
		if d.burner > 0.05: box(S * 0.3, H * 0.845, S * 0.4, 30, A); text("AFTERBURNER %d%%" % roundi(d.burner * 100), S / 2, H * 0.845 + 16, Color.BLACK, 19, 0, true)
		else: text("POWER %d%%" % roundi(d.power * 100), S / 2, H * 0.88, W, 22, 0, true)
		text("FUEL " + L.many(d.fuel) + " kg   FLOW " + L.many(d.flow) + " kg/h", S / 2, H * 0.955, A if d.low else GREY, 17)
	func sys(S: float, H: float) -> void:
		if d.has("rows"):
			box(0, 0, S, H, BG); var q: Array = d.rows; text(q[0], S / 2, 24, C, 26, 0, true); line(S * 0.06, 46, S * 0.94, 46, Color("2b3540"), 2); var n: int = maxi(5, q[1].size()); var z := minf(23.0, H * 0.066)
			for i in q[1].size(): var w: Array = q[1][i]; var y: float = 46 + (i + 0.6) * (H - 60) / n; text(w[0], S * 0.07, y, (A if w[2] else GREY) if w[1] != "" else (A if w[2] else G), z, -1, w[1] == ""); text(w[1], S * 0.93, y, A if w[2] else G, z, 1, true)
			return
		box(0, 0, S, H, BG); text("SYSTEMS", S / 2, 18, C, 20, 0, true); var cx := S * 0.5; var y0 := H * 0.27; var u := minf(S, H) / 400; var pc := Color("7f92a5")
		for q in [[0, -60, 0, 66], [-92, 22, 0, -14], [0, -14, 92, 22], [-34, 66, 0, 52], [0, 52, 34, 66]]: line(cx + q[0] * u, y0 + q[1] * u, cx + q[2] * u, y0 + q[3] * u, pc, 3)
		for q in [[0, -40], [-26, 16], [26, 16]]:
			var c := G if d.gear > 0.98 else (A if d.gear > 0.02 else Color("54616e"))
			if d.gear > 0.02: draw_circle(Vector2(cx + q[0] * u, y0 + q[1] * u), 10 * u, c)
			else: draw_arc(Vector2(cx + q[0] * u, y0 + q[1] * u), 10 * u, 0, TAU, 20, c, 3)
		for i in d.lines.size(): var rows: Array = d.lines[i]; var y: float = H * 0.52 + i * H * 0.079; text(rows[0], S * 0.09, y, GREY, 19 * u + 2, -1); text(rows[1], S * 0.91, y, A if rows.size() > 2 and rows[2] else G, 21 * u + 2, 1, true)
	func fms(S: float, H: float) -> void:
		box(0, 0, S, H, BG); text("FLIGHT", S / 2, 22, C, 24, 0, true); var rows := [[(str(d.to) if str(d.to) != "" else "HOME").to_upper(), d.home], ["HEADING THERE", L.pad3(d.home_hdg) + "°"], ["GROUND SPEED", "%d kt" % roundi(d.gs)], ["HEIGHT", L.many(d.alt) + " ft"], ["LAND AT", "%d kt" % d.vapp], ["LIFT OFF AT", "%d kt" % d.vr]]
		for i in 6: var y := H * 0.2 + i * H * 0.135; text(rows[i][0], 18, y, GREY, 22, -1); text(rows[i][1], S - 18, y, G, 24, 1, true)
	func ded(S: float, H: float) -> void:
		box(0, 0, S, H, Color("020603")); var s := H / 5.4; var rows := ["HDG %s   GS %d" % [L.pad3(d.heading), roundi(d.gs)], "%s %s  %s" % [(str(d.to) if str(d.to) != "" else "HOME").to_upper().left(9), L.pad3(d.home_hdg), d.home], "ALT %d  M %.2f" % [roundi(d.alt), d.mach], ("> " + str(d.typed) + "_") if str(d.get("typed", "")) != "" else "LAND %d  G %.1f" % [d.vapp, d.g]]
		for i in 4: text(rows[i], S * 0.05, s * (i + 0.9), Color("b8ff5a"), s * 0.86, -1)
	func hud(S: float, H: float) -> void:      # green figures on the glass in front of the pilot, lined up with the world outside
		box(0, 0, S, H, Color.BLACK); var k: float = S / q.w * q.dist * tan(DEG); var cx: float = S / 2 - q.x / q.w * S; var cy: float = H / 2 + q.y / q.h * H; at(Transform2D(-d.bank * DEG, Vector2(cx, cy)))
		for p in range(-90, 91, 5):
			var y: float = (d.pitch - p) * k
			if absf(y) > H: continue
			var w := S * 0.12 if p != 0 else S * 0.3; var gap := S * 0.08
			for s in [-1, 1]:
				if p < 0:
					for i in 3: line(s * (gap + w * i / 3), y, s * (gap + w * i / 3 + w * 0.18), y, G, 5)
				else:
					line(s * gap, y, s * (gap + w), y, G, 5)
					if p != 0: line(s * (gap + w), y, s * (gap + w), y + 14, G, 5)
			if p != 0: text(absi(p), gap + w + 30, y, G, 32)
		at(Transform2D.IDENTITY); var hf: Dictionary = d.get("hud", {}); var fx: float = cx + d.slip / DEG * k; var fy: float = cy - d.path / DEG * k; 
		if hf.get("hudp", true): draw_arc(Vector2(fx, fy), 14, 0, TAU, 24, G, 5); line(fx - 14, fy, fx - 36, fy, G, 5); line(fx + 14, fy, fx + 36, fy, G, 5); line(fx, fy - 14, fx, fy - 28, G, 5)
		if not hf.get("huds", true): return
		var y := H * 0.6; var hv := int(hf.get("hudv", 0)); text(roundi([d.speed, d.get("tas", d.speed), d.gs][hv]), S * 0.1, y, G, 50, -1, true); text(roundi((d.agl if int(hf.get("huda", 0)) else d.alt) / 10) * 10, S * 0.9, y, G, 50, 1, true)
		if hv: text(["", "TRUE", "GND"][hv], S * 0.1, y - 42, G, 26, -1)
		if int(hf.get("huda", 0)): text("RADAR", S * 0.9, y - 42, G, 26, 1); text("M%.2f" % d.mach, S * 0.14, y + 50, G, 34, -1); text("%.1f G" % d.g, S * 0.86, y + 50, G, 34, 1); text(L.pad3(d.heading), S / 2, H * 0.93, G, 44, 0, true)
	func tdi(S: float, H: float) -> void:
		box(0, 0, S, H, Color("070303")); var rows := [["KEAS", "%03d" % roundi(d.speed)], ["ALT", "%05d" % (roundi(d.alt / 100) * 100)], ["MACH", "%.2f" % d.mach]]
		for i in 3:
			var y: float = H * (0.19 + i * 0.315); text(rows[i][0], S * 0.05, y, Color("c9cfc8"), S * 0.075, -1); text(rows[i][1], S * 0.96, y, Color("ff6a3a"), H * 0.27, 1, true)
	func teb(S: float, H: float) -> void:
		box(0, 0, S, H, Color("0a0b0b"))
		for i in 2: var x := S * (0.27 + i * 0.46); box(x - S * 0.17, H * 0.30, S * 0.34, H * 0.56, Color("e9ebe4")); text("%02d" % int(d.teb[i]), x, H * 0.59, Color("111111"), H * 0.50, 0, true); text("R" if i else "L", x, H * 0.15, Color("dfe5de"), H * 0.20)

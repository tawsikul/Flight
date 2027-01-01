extends RefCounted
## Planes that touch (bump.js). Each player's game works out what happens to its own plane; the one that notices first tells the other, so both feel the
## same knock even when the internet is a little behind. A light touch hurts the part that was hit, a heavy one wrecks the plane.
const Net := preload("res://src/net.gd")
const PARTS := ["Left wing", "Right wing", "Tail", "Engine"]; const TOUGH := 25.0      # joules for each kilogram of plane that wreck it: two equal planes meeting at 10 m/s
static var shapes := {}                 # every plane as a cloud of small balls: {r, reach, p, box}
var m; var seen := {}; var quiet := 0.0; var id := randi() % 1000000; var out_ = null; var out_t := 0.0; var scrape := 0.0; var smoke_t := 0.0

static func shape(k: String):
	if shapes.is_empty():
		var J: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/shapes.json"))
		for q in J:
			var P := PackedVector3Array(); var L: Array = J[q].p
			for i in range(0, L.size(), 3): P.append(Vector3(L[i], L[i + 1], L[i + 2]) / 100.0)
			var b := AABB(P[0], Vector3.ZERO); for v in P: b = b.expand(v)
			shapes[q] = {"r": J[q].r, "reach": J[q].reach, "p": P, "box": b}
	return shapes.get(k)
## where two planes overlap. d: from the first to the second. gives [n: the way out for the first, c: the spot from its middle, pen: how deep], in world directions, or null
static func meet(ka: String, qa: Quaternion, kb: String, qb: Quaternion, d: Vector3):
	var S = shape(ka); var T = shape(kb)
	if S == null or T == null or d.length() > S.reach + T.reach: return null
	var R: float = S.r + T.r; var inv := qa.inverse(); var B: PackedVector3Array = Transform3D(Basis(inv * qb), inv * d) * (T.p as PackedVector3Array); var box: AABB = (S.box as AABB).grow(R); var nb := PackedVector3Array(); var hull := AABB()
	for v in B:
		if box.has_point(v): hull = AABB(v, Vector3.ZERO) if nb.is_empty() else hull.expand(v); nb.append(v)
	if nb.is_empty(): return null
	hull = hull.grow(R); var W := 0.0; var pen := 0.0; var n := Vector3.ZERO; var c := Vector3.ZERO; var R2 := R * R; var f: float = T.r / R
	for a in S.p:
		if not hull.has_point(a): continue
		for b in nb:
			var x: Vector3 = a - b; var q := x.length_squared()
			if q >= R2: continue
			var l := maxf(sqrt(q), 1e-6); var p := R - l; W += p; pen = maxf(pen, p); n += x * (p / l); c += (b + x * f) * p
	if W <= 0: return null
	var ln := n.length(); return [qa * (n / ln) if ln > W * 0.05 else (-d.normalized() if d.length() > 0.1 else Vector3.UP), qa * (c / W), pen]
func _q() -> Quaternion: var q = m.s.q; return Quaternion(q[0], q[1], q[2], q[3])
func _at(l: Vector3) -> int: return 2 if l.z > m.P.length * 0.27 else ((0 if l.x < 0 else 1) if absf(l.x) > m.P.span * 0.16 else 3)
## energy: joules shared in the hit
func _hurt(J: Vector3, at: Vector3, energy: float, who: String) -> void:
	var s = m.s; var P: Dictionary = m.P; var Q := _q(); var hit := sqrt(energy / P.mass / TOUGH); var part := _at(Q.inverse() * at); var L := Q.inverse() * at.cross(J); var I := [P.Ix, P.Iy, P.Iz]; var more := 0.0; var gone := false
	for i in 3: s.v[i] += clampf(J[i] / P.mass, -60, 60); s.w[i] += clampf(L[i] / I[i], -2.6, 2.6)
	if hit > 0.07: more = hit; s.dmg[part] = minf(1, s.dmg[part] + hit); gone = s.dmg[part] >= 1
	if gone and s.crashed == "": s.fall = true; for i in 3: s.w[i] = clampf(s.w[i] + (randf() - 0.5) * 3, -4, 4)
	# what you hear, see and read
	var hard := minf(1, hit); var big := 2.4 if P.kind == "airliner" else 1.0; var now := Net.now(); var w := Vector3(s.p[0], s.p[1], s.p[2]) + at
	if hit > 0.02 and (more > 0 or now - scrape > 350): scrape = now; m._play("boom" if gone else ("crash" if hard > 0.25 else "bump"), 1.0 if gone else clampf(0.25 + hard, 0, 0.9), 1.0 if gone else 1.25 - hard * 0.3)
	for i in int(6 + hard * 30):
		var k := i % 3 != 0; var a := func() -> float: return (randf() - 0.5) * 2
		m.fx.puff({"x": w.x + a.call() * 0.4 * big, "y": w.y + a.call() * 0.4 * big, "z": w.z + a.call() * 0.4 * big, "vx": s.v[0] * 0.75 + a.call() * 7, "vy": s.v[1] * 0.75 + a.call() * 6, "vz": s.v[2] * 0.75 + a.call() * 7, "s": (0.05 if k else 0.3) * big, "gr": 0.02 if k else 1.6 * big, "life": 0.5 if k else 1.1, "c": [9.0, 4.2, 1.2] if k else [0.3, 0.3, 0.3], "a": 0.95 if k else 0.4, "drag": 0.5, "up": -4.0})
	if gone and s.crashed == "": s.crashed = "You hit " + who; m.say(PARTS[part] + " broken")
	elif more > 0: m.say("You touched " + who + ": " + PARTS[part].to_lower() + " damaged")
## k: who; d: {plane, v, ht, r, down}; pb, qb: where it is
func check(k: String, d: Dictionary, who: String, pb: Vector3, qb: Quaternion, now: float, dt: float) -> void:
	var s = m.s; var P: Dictionary = m.P; var ht = d.ht if Net._nums(d.ht, 9, 1e7) else null; var vb: Vector3 = d.v; var at := Vector3(s.p[0], s.p[1], s.p[2])
	if not seen.has(k): seen[k] = {"loose": false, "until": now + 2500, "hit": -1e9, "last": ht[0] if ht != null else -1, "p": pb}
	var M: Dictionary = seen[k]
	if pb.distance_to(M.p) > 60 + vb.length() * 0.6: M.loose = false; M.until = now + 2500      # they started again somewhere else
	M.p = pb
	# the other game felt a knock with me: take my half of it
	if ht != null and ht[0] != M.last:
		M.last = ht[0]
		if int(ht[1]) == m.net.luck and now - M.hit > 900 and now > quiet and s.crashed == "": M.hit = now; _hurt(Vector3(ht[2], ht[3], ht[4]) * 1000, _q() * Vector3(ht[5], ht[6], ht[7]), maxf(0, ht[8]) * 1000, who); return
	if d.down or s.crashed != "": M.loose = false; M.until = now + 1500; return
	var va := Vector3(s.v[0], s.v[1], s.v[2]); var rel := va - vb; var n := clampi(ceili(rel.length() * dt / 0.5), 1, 14); var c = null; var S = shape(P.id); var T = shape(d.plane)
	if S == null or T == null or not m.planes.has(d.plane): return
	if (pb - at).length() < S.reach + T.reach + rel.length() * dt:
		for i in range(n - 1, -1, -1): c = meet(P.id, _q(), d.plane, qb, pb - at + rel * (i / float(n) * dt)); if c != null: break
	if not M.loose:
		if c == null and now > M.until and now > quiet: M.loose = true      # planes that start inside each other pass through until they are apart
		return
	if c == null: return
	var Q: Dictionary = m.planes[d.plane]; var qn: Vector3 = c[0]; var spot: Vector3 = c[1]; var w := Vector3(s.w[0], s.w[1], s.w[2]); var v := rel + _q() * w.cross(_q().inverse() * spot); var vn := v.dot(qn); var mm: float = P.mass * Q.mass / (P.mass + Q.mass); var mine: float = Q.mass / (P.mass + Q.mass)
	for i in 3: s.p[i] += qn[i] * minf(c[2], 0.6) * mine
	if vn > -0.05: return
	var vt := v - qn * vn; var t := vt.length(); var slide := minf(0.3 * -vn, t * 0.2); var J: Vector3 = qn * (-1.15 * vn * mm); if t > 0.01: J -= vt / t * slide * mm
	var E := 0.5 * mm * (vn * vn + 0.25 * pow(minf(t, 160), 2) * clampf((-vn - 0.3) / 2, 0, 1)); var first: bool = now - M.hit > 250; M.hit = now      # sliding along each other only tears metal when you also press
	var there: Vector3 = qb.inverse() * (spot + Vector3(s.p[0], s.p[1], s.p[2]) - pb)
	if first or E > (out_.E if out_ != null else 0.0): id += 1; out_ = {"E": E, "m": [id, d.r, snappedf(-J.x / 1000, 0.001), snappedf(-J.y / 1000, 0.001), snappedf(-J.z / 1000, 0.001), snappedf(there.x, 0.01), snappedf(there.y, 0.01), snappedf(there.z, 0.01), snappedf(E / 1000, 0.001)]}; out_t = now + 1500
	_hurt(J, spot, E if first else E * 0.25, who)
func report() -> Dictionary: return {"ht": out_.m} if out_ != null and Net.now() < out_t else {}
func rest(ms := 3000.0) -> void:
	quiet = Net.now() + ms
	for k in seen: seen[k].loose = false; seen[k].until = quiet
func step(dt: float) -> void:
	var now := Net.now(); var net = m.net; var s = m.s
	for k in net.peers:
		var d: Dictionary = net.peers[k]; var T = net.tracks.get(k)
		if d.rd or d.far or T == null or T.last == null or not T.at(now): seen.erase(k); continue
		check(k, {"plane": d.plane, "v": Vector3(d.f[3], d.f[4], d.f[5]), "ht": d.ht, "r": d.r, "down": d.down}, d.n if d.n != "" else "the other plane", T.p, T.q, now, dt)
	var L: Array = m.flock.solid()
	for q in L: check(q[0], {"plane": q[1], "v": q[4], "ht": null, "r": -1, "down": false}, q[5], q[2], q[3], now, dt)
	for k in seen.keys(): if k.begins_with("ai-") and not L.any(func(q): return q[0] == k) or not k.begins_with("ai-") and not net.peers.has(k): seen.erase(k)
	_scrape(now)
var rub_t := 0.0; var rub_say := 0.0
## a wing, the tail or the belly rubbing along the runway: sparks, a scraping noise and a word about it
func _scrape(now: float) -> void:
	var s = m.s
	if not s.scrape > 3 or s.crashed != "": return
	if now - rub_t >= 40:
		rub_t = now; var big := 2.2 if m.P.kind == "airliner" else 1.0; var hard: bool = m.World.paved(s.at[0], s.at[2]); var a := func() -> float: return (randf() - 0.5) * 2
		for i in 5: m.fx.puff({"x": s.at[0] + a.call() * 0.3 * big, "y": s.at[1] + 0.08, "z": s.at[2] + a.call() * 0.3 * big, "vx": s.v[0] * 0.55 + a.call() * 4, "vy": 1 + randf() * 3.5, "vz": s.v[2] * 0.55 + a.call() * 4, "s": 0.05 * big if hard else 0.35 * big, "gr": 0.02 if hard else 1.4 * big, "life": 0.45 if hard else 1.2, "c": [9.0, 4.4, 1.4] if hard else [0.32, 0.27, 0.2], "a": 0.95 if hard else 0.35, "drag": 0.4, "up": -7.0 if hard else 0.0})
	if now - scrape > 260: scrape = now; m._play("bump", clampf(0.25 + s.scrape * 0.006, 0, 0.8), 0.8 + randf() * 0.4)
	if now - rub_say > 5000 and not s.belly: rub_say = now; m.say(["Left wing touched the ground", "Right wing touched the ground", "The tail touched the ground", "An engine touched the ground"][clampi(int(s.rub), 0, 3)])
## a hurt engine smokes and a torn wing leaks a thin white trail, on my plane and on my friends'
func leaks(dt: float) -> void:
	smoke_t -= dt
	if smoke_t > 0: return
	smoke_t = 0.045; var s = m.s
	if s.crashed == "": _leak(m.model.global_transform, m.P, Vector3(s.v[0], s.v[1], s.v[2]), s.dmg)
	for k in m.net.peers:
		var d: Dictionary = m.net.peers[k]; var o = m.friends.others.get(k)
		if d.dm != null and o != null and o.model.visible and not d.down: _leak(o.model.global_transform, o.P, Vector3(d.f[3], d.f[4], d.f[5]), d.dm)
func _leak(g: Transform3D, Q: Dictionary, v: Vector3, H) -> void:
	var big := 3.0 if Q.kind == "airliner" else 1.0
	for i in [3, 0, 1]:
		if not H[i] > 0.2: continue
		var w := g * (Vector3((randf() - 0.5) * 0.4, 0.2, -Q.length * 0.3 if Q.kind == "prop" else Q.length * 0.35) if i == 3 else Vector3((1 if i else -1) * Q.span * 0.33, 0.1, Q.length * 0.06)); var o := {"x": w.x, "y": w.y, "z": w.z, "vx": v.x * 0.25, "vy": v.y * 0.25 + 0.6, "vz": v.z * 0.25, "drag": 0.8, "up": 0.5}
		o.merge({"s": 0.4 * big, "gr": 1.6 * big, "life": 1.6 + H[3], "c": [0.09, 0.085, 0.08], "a": 0.25 + H[3] * 0.45} if i == 3 else {"s": 0.12 * big, "gr": 0.8 * big, "life": 0.9, "c": [0.85, 0.87, 0.9], "a": 0.12 + H[i] * 0.25}); m.fx.puff(o)

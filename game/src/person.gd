extends Node3D
## People (person.js): a real human shape with a skeleton. Nothing here is recorded; walking, running, standing and sitting are
## worked out from where the feet and hands should be, so feet never slide and hands stay on the controls.
const WebMat := preload("res://src/webmat.gd")
const RAD := PI / 180.0
var sk: Skeleton3D; var ok := false; var tall := 1.8; var steps := 1; var outfit := "ga"
var R := {}; var Q := {}; var P := {}; var F := {}; var idx := {}; var parent := {}; var names: Array = []; var body: Array = []
var phase := 0.0; var amt := 0.0; var clock := randf() * 20.0; var look_y := 0.0; var look_p := 0.0; var SHORT := {"chest": 1.0, "neck": 1.0, "clavL": 1.0, "clavR": 1.0}; var short := 0.0
var sit_eye := Vector3.ZERO; var lean_now = null
static var cache := {}
## Recorded movement (data/moves.*, baked by tools/bake_moves.py from Quaternius' Universal Animation Library, CC0): standing, walking, jogging, sprinting.
## Sitting in the cockpit, bending and crouching are still worked out from where hands and feet must be.
static var moves := {}; const WALK_M := 1.34; const RUN_K := [[1.3, 0.0], [1.65, 0.11], [2.2, 0.225], [3.0, 0.262], [4.4, 0.35], [6.0, 0.45]]
var v_was := 0.0; var yaw_was := 0.0; var push := 0.0; var turn := 0.0      # weight: how hard we speed up or brake (m/s2) and how fast we turn (rad/s), both smoothed
var mv_t := 0.0; var rise := 0.0; var idle_t := randf(); var recorded := true
static func _moves() -> Dictionary:
	if moves.is_empty():
		moves = {"ok": false}
		if FileAccess.file_exists("res://data/moves.json") and FileAccess.file_exists("res://data/moves.bin"):
			var h: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/moves.json")); h["data"] = FileAccess.get_file_as_bytes("res://data/moves.bin").to_float32_array(); h["ok"] = true; moves = h
	return moves
## one movement at a point of its loop (0..1): [hips shift, turns of the bones]
func _clip(key: String, tau: float) -> Array:
	var M := moves; var c: Dictionary = M.clips[key]; var n: int = c.n; var B: int = (M.bones as Array).size(); var w := 3 + B * 4; var x := fposmod(tau, 1.0) * n; var i0 := int(x) % n; var i1 := (i0 + 1) % n; var k := x - int(x); var D: PackedFloat32Array = M.data
	var a: int = int(c.at) + i0 * w; var b: int = int(c.at) + i1 * w; var out: Array = [Vector3(D[a], D[a + 1], D[a + 2]).lerp(Vector3(D[b], D[b + 1], D[b + 2]), k)]
	for j in B:
		var o := 3 + j * 4; out.append(Quaternion(D[a + o], D[a + o + 1], D[a + o + 2], D[a + o + 3]).slerp(Quaternion(D[b + o], D[b + o + 1], D[b + o + 2], D[b + o + 3]), k))
	return out
## the recorded way of standing is a fighter's: feet wide, knees bent, chest turned. Ours stands at ease: legs straight under the hips, weight a little on one side
func _calm(a: Array) -> Array:
	var bn: Array = moves.bones; var sway := sin(clock * 0.43); a[0] = Vector3(0.012 * sway, 0, 0)
	for j in bn.size():
		var n: String = bn[j]; var q: Quaternion = a[j + 1]
		match n.substr(0, 3):
			"leg", "shi": q = _eul(0.02 if n[0] == "l" else -0.03, 0, (0.085 + 0.012 * sway) if n.ends_with("L") else (-0.085 + 0.012 * sway))
			"foo", "toe": q = _eul(0, 0.10 if n.ends_with("L") else -0.10, 0)
			"hip": q = _eul(0, 0.0, 0.01 * sway)
			"spi", "che", "nec", "hea": q = Quaternion.IDENTITY.slerp(q, 0.30)
			_: q = Quaternion.IDENTITY.slerp(q, 0.85) if n.begins_with("clav") else q
		a[j + 1] = q
	return a
static func _mix(a: Array, b: Array, k: float) -> Array:
	if k <= 0.001: return a
	if k >= 0.999: return b
	var out: Array = [(a[0] as Vector3).lerp(b[0], k)]
	for j in range(1, a.size()): out.append((a[j] as Quaternion).slerp(b[j], k))
	return out
func _recorded(v: float, back: bool, dt: float) -> void:
	# one step cycle covers as much ground as the speed asks for: a walk's cycle is WALK_M long; above that the legs take part of each, so feet stay
	# where they land. The trunk and arms turn to running sooner than the legs.
	var M := moves; var wk := "formal" if outfit == "cap" else "walk"; var spin := _smooth(0.5, 1.8, absf(turn)) * (1 - _smooth(0.1, 0.5, v)); var go := maxf(_smooth(0.05, 0.45, v), 0.6 * spin); var T := minf(2.6, WALK_M / maxf(v, 0.1)) if v < 1.3 else (lerpf(WALK_M / 1.3, 0.76, (v - 1.3) / 1.7) if v < 3.0 else lerpf(0.76, 0.68, minf(1.0, (v - 3.0) / 1.4)))
	var kl := 0.0      # how much of the run the legs take: measured so that the standing foot does not slide (tools/slip_check.gd)
	for i in RUN_K.size() - 1:
		if v > RUN_K[i][0]: kl = lerpf(RUN_K[i][1], RUN_K[i + 1][1], minf(1.0, (v - RUN_K[i][0]) / (RUN_K[i + 1][0] - RUN_K[i][0])))
	var k1 := maxf(kl, _smooth(1.7, 3.0, v) * 0.72)
	mv_t = fposmod(mv_t + (-1.0 if back else 1.0) * dt / T * (1.0 if v > 0.02 else 0.0) + dt * spin * 1.25 * (1 - _smooth(0.1, 0.5, v)), 1.0); idle_t = fposmod(idle_t + dt / float(M.clips.idle.dur), 1.0)
	var pose_m: Array = _clip(wk, mv_t + float(M.clips[wk].front_l)); var low: float = M.clips[wk].low
	if k1 > 0.001:
		var pj: Array = _clip("jog", mv_t + float(M.clips.jog.front_l)); var bn: Array = M.bones; low = lerpf(low, M.clips.jog.low, kl); pose_m[0] = (pose_m[0] as Vector3).lerp(pj[0], kl)
		for j in bn.size(): var leg: bool = (bn[j] as String).substr(0, 3) in ["leg", "shi", "foo", "toe"]; pose_m[j + 1] = (pose_m[j + 1] as Quaternion).slerp(pj[j + 1], kl if leg else k1)
	if go < 0.999: pose_m = _mix(_calm(_clip("idle", idle_t)), pose_m, go); low = lerpf(R.footL.y, low, go)
	var bones: Array = M.bones
	for j in bones.size(): Q[bones[j]] = pose_m[j + 1]
	P.hips = R.hips + (pose_m[0] as Vector3) + Vector3(0, (R.footL as Vector3).y - low, 0)
	# weight: the trunk leans into a start and back against a stop, and into a bend; the shoulders lead the turn. The legs stay under it
	var ln := clampf(-push * 0.030, -0.17, 0.15) * (-1.0 if back else 1.0); var bk := clampf(turn * v * 0.045, -0.24, 0.24); var tw := clampf(turn * 0.07, -0.22, 0.22)
	if absf(ln) + absf(bk) + absf(tw) > 0.002:
		P.hips = (P.hips as Vector3) + Vector3(-bk * 0.22, -absf(ln) * 0.05, ln * 0.22)
		for q in [["hips", 0.35], ["spine", 0.70], ["chest", 1.0], ["neck", 0.60], ["head", 0.25]]: Q[q[0]] = _eul(ln * q[1], tw * q[1], bk * q[1]) * (Q[q[0]] as Quaternion)
		var up_ := _eul(ln, tw, bk); var arm := _eul(ln * 0.55, tw, bk * 0.6)
		for f in ["L", "R"]:
			Q["clav" + f] = up_ * (Q["clav" + f] as Quaternion)
			for n in ["arm", "fore", "hand"]: Q[n + f] = arm * (Q[n + f] as Quaternion)
	Q.neck = _eul(look_p * 0.35, look_y * 0.45, 0) * (Q.neck as Quaternion); Q.head = _eul(look_p * 0.6, look_y * 0.55, 0) * (Q.head as Quaternion)
	for f in ["L", "R"]:
		Q["sho" + f] = (Q["clav" + f] as Quaternion).slerp(Q["arm" + f], 0.5); Q["twi" + f] = (Q["fore" + f] as Quaternion).slerp(Q["hand" + f], 0.5)
	for n in names:
		var p: String = parent[n]
		if p != "": P[n] = P[p] + (Q[p] as Quaternion) * (R[n] - R[p])
	# stand tall: the hips come up as far as the standing leg allows (the recorded stance is a slight crouch), the feet stay where they are
	var up := 0.055 * (1.0 - 0.45 * k1)
	for f in ["L", "R"]:
		var A: Vector3 = P["leg" + f]; var C: Vector3 = P["foot" + f]; var L: float = ((R["leg" + f] as Vector3).distance_to(R["shin" + f]) + (R["shin" + f] as Vector3).distance_to(R["foot" + f])) * 0.992; var h := Vector2(A.x - C.x, A.z - C.z).length()
		if C.y < (R["foot" + f] as Vector3).y + 0.05: up = minf(up, C.y + sqrt(maxf(0.0, L * L - h * h)) - A.y)
	rise += (maxf(0.0, up) - rise) * (1 - exp(-dt * 14))
	for n in names: P[n] = P[n] + Vector3(0, rise, 0)
	for f in ["L", "R"]: _ground(f); _fingers(f, _loose(0.42 + k1 * 0.5))
	phase = mv_t
static func _arc(a: Vector3, b: Vector3) -> Quaternion: return Quaternion(a.normalized(), b.normalized()) if a.normalized().dot(b.normalized()) > -0.999 else Quaternion.IDENTITY
## no part of a sole goes into the ground: the ankle is lifted just enough and the knee bends for it
func _ground(f: String) -> void:
	var A: Vector3 = P["leg" + f]; var B: Vector3 = P["shin" + f]; var C: Vector3 = P["foot" + f]; var qf: Quaternion = Q["foot" + f]; var qt: Quaternion = Q["toe" + f]; var ay: float = R["foot" + f].y; var ty: float = R["toe" + f].y; var tp: Vector3 = P["toe" + f]
	var C0 := C - Vector3(0, rise, 0); var tp0 := tp - Vector3(0, rise, 0); var low := minf(minf((C0 + qf * Vector3(0, -ay, 0.055)).y, (tp0 + qf * Vector3(0, -ty, 0)).y), (tp0 + qt * Vector3(0, -ty, -0.075)).y)
	if low >= 0.0 and rise < 0.001: return
	var N := C0 + Vector3(0, maxf(0.0, -low), 0); var a := A.distance_to(B); var b := B.distance_to(C); var d := N - A; var L := clampf(d.length(), absf(a - b) + 0.01, a + b - 0.0005); var u := d.normalized(); N = A + u * L
	var side := (B - A) - u * (B - A).dot(u)
	if side.length() < 0.004: side = Vector3(0, 0, -1) - u * -u.z
	var x := (a * a - b * b + L * L) / (2 * L); var K := A + u * x + side.normalized() * sqrt(maxf(0.0, a * a - x * x))
	Q["leg" + f] = _arc(B - A, K - A) * (Q["leg" + f] as Quaternion); Q["shin" + f] = _arc(C - B, N - K) * (Q["shin" + f] as Quaternion); P["shin" + f] = K; P["foot" + f] = N; P["toe" + f] = tp + (N - C)


static func _mat(sheet: Dictionary, k: String, skin: String) -> StandardMaterial3D:
	var key := k + "|" + JSON.stringify(sheet.mats[k]) + "|" + (skin if k == "skin" or sheet.mats[k].has("alt") else "")
	if cache.has(key): return cache[key]
	var m: Dictionary = sheet.mats[k]; var s := StandardMaterial3D.new(); var map: String = m.get("map", "")
	if k == "skin" and skin != "a" and map.begins_with("man-skin"): map = "man-skin-%s.webp" % skin
	elif skin == "o": map = "hf-sr.webp"      # the orange pressure suit of the SR-71
	elif skin != "a" and m.has("alt"): map = str(m.alt[0 if skin == "b" else 1])      # the same man with another colour of skin and hair
	if map != "": s.albedo_texture = load("res://people/tex/" + map)
	if m.has("nrm"): s.normal_enabled = true; s.normal_texture = load("res://people/tex/" + m.nrm); s.normal_scale = 1.3
	if m.has("orm"): s.roughness_texture = load("res://people/tex/" + m.orm); s.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN; s.metallic = 1.0; s.metallic_texture = s.roughness_texture; s.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE; s.normal_scale = 1.0
	s.roughness = m.get("rough", 0.7); s.cull_mode = BaseMaterial3D.CULL_DISABLED if (k == "suit" or m.get("cut", 0)) else BaseMaterial3D.CULL_BACK
	if m.get("cut", 0): s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; s.alpha_scissor_threshold = 0.35
	if m.has("col"): s.albedo_color = Color(m.col[0], m.col[1], m.col[2])
	cache[key] = s; return s

## outfit: "ga" (small planes), "jet" (flight suit) or "cap" (captain); skin: "a", "b" or "c"
func setup(outfit_ := "ga", skin := "a") -> void:
	outfit = outfit_; var g: Node3D = load("res://people/man-%s.glb" % outfit).instantiate(); add_child(g); sk = g.find_children("*", "Skeleton3D", true, false)[0]
	var f := FileAccess.open("res://people/man-%s.json" % outfit, FileAccess.READ); var M: Dictionary = JSON.parse_string(f.get_as_text())
	for c in sk.get_children():
		if c is MeshInstance3D:
			var mi: MeshInstance3D = c; var k := str(mi.name).get_slice("__", 1)
			if outfit == "jet" and k == "hair": mi.visible = false      # under the helmet
			mi.set_surface_override_material(0, WebMat.of(_mat(M, k, skin))); mi.extra_cull_margin = 3.0; body.append(mi)
	for b in M.bones:
		var n: String = b.name; names.append(n); idx[n] = sk.find_bone(n); R[n] = Vector3(b.p[0], b.p[1], b.p[2]); Q[n] = Quaternion.IDENTITY; P[n] = R[n]; parent[n] = b.get("parent", "") if b.get("parent") != null else ""
	for f2 in ["L", "R"]:
		var palm := Vector3(M.palm[f2][0], M.palm[f2][1], M.palm[f2][2]); var J := func(a: int, c: int) -> Vector3: return R["f%d%d%s" % [a, c, f2]] if c < 4 else Vector3(M.ends[f2][a - 1][0], M.ends[f2][a - 1][1], M.ends[f2][a - 1][2])
		var d: Vector3 = (J.call(3, 1) - R["hand" + f2]).normalized(); var over: Vector3 = (J.call(5, 1) - J.call(1, 1)).normalized(); var ax := []; var tip: Vector3 = J.call(2, 4) - J.call(2, 3)
		for a in range(1, 6):
			for c in range(1, 4): ax.append(((J.call(a, c + 1) - J.call(a, c)) as Vector3).normalized().cross(palm if a > 1 else over).normalized())
		var across := d
		if d.cross(J.call(1, 2) - J.call(1, 1)).dot(palm) < 0: across = -d
		F[f2] = {"palm": palm, "d": d, "ax": ax, "across": across, "tip": tip, "arm": R["hand" + f2] - R["fore" + f2]}
	hand_less = clampf(0.1186 - (R.f31L as Vector3).distance_to(R.handL), -0.03, 0.03)
	if outfit == "jet" and not M.get("hat", false): _helmet()
	ok = true; pose({"mode": "walk", "speed": 0.0}, 0.001)

## where the eyes are, measured from the feet
func eye() -> Vector3: return (Q.head as Quaternion) * Vector3(0, 0.034, -0.126) + P.head
# ---------------------------------------------------------------- a fighter pilot's helmet: an egg with an opening cut for the face, and a dark visor (wear in person.js)
var hand_less := 0.0; var hat: Node3D = null; static var hats: Array = []
static func _ball(st: SurfaceTool, ws: int, hs: int, p0: float, pl: float, t0: float, tl: float, at: Vector3, sc: Vector3, egg := false) -> void:
	var V := []; var N := []
	for j in hs + 1:
		for i in ws + 1:
			var ph := p0 + pl * i / ws; var th := t0 + tl * j / hs; var v := Vector3(-cos(ph) * sin(th), cos(th), sin(ph) * sin(th)); var n := (v / sc).normalized()
			if egg and v.y < -0.45: var k := 1 - (-0.45 - v.y) * 0.12; v.x *= k * 1.02; v.z *= k
			V.append(v); N.append(n)
	var hole := func(i: int) -> bool: var q: Vector3 = V[i] * sc; return egg and q.z < -0.030 and q.y < 0.040 - maxf(0.0, absf(q.x) - 0.05) * 0.35 and absf(q.x) < 0.106
	for j in hs:
		for i in ws:
			var a := j * (ws + 1) + i; var b := a + ws + 1
			for tri in [[a, a + 1, b], [a + 1, b + 1, b]]:
				if hole.call(tri[0]) and hole.call(tri[1]) and hole.call(tri[2]): continue
				for q in tri: st.set_normal(N[q]); st.add_vertex(at + V[q] * sc)
static func _pipe(st: SurfaceTool, L: Array, r: float, sides := 12, rib := 0.0) -> void:
	var R1 := []; var up := Vector3.RIGHT
	for i in L.size():
		var d: Vector3 = (L[mini(i + 1, L.size() - 1)] - L[maxi(i - 1, 0)]).normalized(); var a := (up - d * up.dot(d)).normalized(); var b := d.cross(a); up = a; var q := []
		for k in sides + 1: var n := a * cos(TAU * k / sides) + b * sin(TAU * k / sides); q.append([L[i] + n * (r + (rib if i % 2 else 0.0)), n])
		R1.append(q)
	for i in L.size() - 1:
		for k in sides:
			for q in [R1[i][k], R1[i][k + 1], R1[i + 1][k], R1[i][k + 1], R1[i + 1][k + 1], R1[i + 1][k]]: st.set_normal(q[1]); st.add_vertex(q[0])
static func _cap(st: SurfaceTool, c: Vector3, ax: Vector3, r0: float, r1: float, h: float, n := 24) -> void:
	var a := (Vector3.UP if absf(ax.y) < 0.9 else Vector3.RIGHT).cross(ax).normalized(); var b := ax.cross(a); var p := func(k: int, r: float, u: float) -> Vector3: return c + ax * u + (a * cos(TAU * k / n) + b * sin(TAU * k / n)) * r
	for k in n:
		var m: Vector3 = (p.call(k, 1.0, 0.0) + p.call(k + 1, 1.0, 0.0) - c * 2).normalized()
		for v in [p.call(k, r0, -h / 2), p.call(k, r1, h / 2), p.call(k + 1, r0, -h / 2), p.call(k + 1, r0, -h / 2), p.call(k, r1, h / 2), p.call(k + 1, r1, h / 2)]: st.set_normal(m); st.add_vertex(v)
		for v in [c + ax * h / 2, p.call(k, r1, h / 2), p.call(k + 1, r1, h / 2)]: st.set_normal(ax); st.add_vertex(v)
func _helmet() -> void:
	if hats.is_empty():
		var C := Vector3(0, 0.062, -0.030); var S := Vector3(0.123, 0.126, 0.157)
		for q in [[Color8(0x56, 0x5c, 0x60), 0.34, 0.0], [Color8(0x12, 0x0d, 0x07), 0.06, 0.75], [Color8(0x1b, 0x1d, 0x1e), 0.72, 0.0], [Color8(0x1b, 0x1d, 0x1e), 0.72, 0.0]]:
			var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var i := hats.size()
			if i == 0:
				_ball(st, 64, 44, 0, TAU, 0, PI * 0.80, C, S, true)
				for s in [-1, 1]: _cap(st, Vector3(s * 0.124, 0.030, -0.030), Vector3(s, 0, 0), 0.042, 0.034, 0.016)
			elif i == 1: _ball(st, 40, 16, PI * 1.13, PI * 0.74, PI * 0.355, PI * 0.27, C, S * Vector3(1.035, 1.035, 1.045))
			elif i == 3:      # the oxygen mask with its hose, worn in the plane
				_ball(st, 26, 20, 0, TAU, 0, PI, Vector3(0, -0.022, -0.146), Vector3(0.043, 0.050, 0.044)); _cap(st, Vector3(0, -0.030, -0.192), Vector3(0, 0, -1), 0.022, 0.019, 0.026, 18)
				var cv := Curve3D.new(); var pt := [Vector3(0, -0.050, -0.178), Vector3(0.012, -0.110, -0.186), Vector3(0.070, -0.215, -0.165), Vector3(0.130, -0.360, -0.110)]
				for k in 4: var tg: Vector3 = (pt[mini(k + 1, 3)] - pt[maxi(k - 1, 0)]) / 6; cv.add_point(pt[k], -tg, tg)
				var L := []; for k in 91: L.append(cv.sample_baked(cv.get_baked_length() * k / 90, true))
				_pipe(st, L, 0.0135, 12, 0.0022)
				for s in [-1, 1]: _cap(st, Vector3(s * 0.080, -0.006, -0.118), Basis.from_euler(Vector3(0.9, 0, s * -0.55)) * Vector3.UP, 0.006, 0.006, 0.09, 8)
			else:
				for s in [-1, 1]: _cap(st, Vector3(s * 0.127, 0.062, -0.085), Vector3(s, 0, 0), 0.010, 0.010, 0.012, 16)
				var rim := []; for k in 41: var a := PI * 0.10 + PI * 0.80 * k / 40; rim.append(C + Vector3(cos(a) * S.x * 0.96, 0.055, -sin(a) * S.z * 0.96))
				_pipe(st, rim, 0.0028, 8)
			var m := StandardMaterial3D.new(); m.albedo_color = q[0]; m.roughness = q[1]; m.metallic = q[2]; m.cull_mode = BaseMaterial3D.CULL_DISABLED; hats.append([st.commit(), m])
	hat = Node3D.new(); add_child(hat)
	for q in hats: var mi := MeshInstance3D.new(); mi.name = "hat%d__helmet" % hat.get_child_count(); mi.mesh = q[0]; mi.set_surface_override_material(0, WebMat.of(q[1])); hat.add_child(mi); body.append(mi)
## looking out of your own eyes, the head is not drawn but still throws its shadow, and clothes show only their outside
var own := false
func first(on: bool) -> void:
	if own == on: return
	own = on
	for mi in body:
		var tag := str(mi.name).get_slice("__", 0)
		if not tag in ["suit", "shoe", "hand"]: (mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if on else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		elif tag == "suit":
			var m: StandardMaterial3D = WebMat.plain((mi as MeshInstance3D).get_surface_override_material(0))
			if on:
				if not mi.has_meta("thin"): var t2: StandardMaterial3D = m.duplicate(); t2.cull_mode = BaseMaterial3D.CULL_BACK; mi.set_meta("thin", t2); mi.set_meta("mat", m)
				(mi as MeshInstance3D).set_surface_override_material(0, WebMat.of(mi.get_meta("thin")))
			elif mi.has_meta("mat"): (mi as MeshInstance3D).set_surface_override_material(0, WebMat.of(mi.get_meta("mat")))

static func _smooth(a: float, b: float, x: float) -> float:
	var t := clampf((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
static func _eul(x: float, y: float, z: float) -> Quaternion: return Quaternion.from_euler(Vector3(x, y, z))      # turns in the order Y, X, Z, as in the browser game
# a turn that takes one direction (and the way its joint bends) onto another
static func _frame(d: Vector3, n: Vector3) -> Basis:
	var x := d.normalized(); var y := n - x * x.dot(n)
	if y.length_squared() < 1e-8: y = Vector3(0.01, 0.02, 1) - x * x.z
	y = y.normalized(); return Basis(x, y, x.cross(y))
static func _aim(d0: Vector3, n0: Vector3, d1: Vector3, n1: Vector3) -> Quaternion: return (_frame(d1, n1) * _frame(d0, n0).inverse()).get_rotation_quaternion()
# where a joint sits once its parent has turned
func _child(c: String, p: String, k := -1.0) -> void:
	if k < 0: k = SHORT.get(c, 1.0)
	P[c] = (Q[p] as Quaternion) * ((R[c] - R[p]) * k) + P[p]
# two bones that must reach a point: the first two turn, and the joint between them bends towards `pole`
func _reach(a: String, b: String, c: String, goal: Vector3, pole: Vector3, bend: Vector3, ln := 1.0) -> void:
	var L1: float = (R[b] as Vector3).distance_to(R[a]) * ln; var L2: float = (R[c] as Vector3).distance_to(R[b]) * ln; var d: Vector3 = goal - P[a]; var D := clampf(d.length(), absf(L1 - L2) + 0.01, (L1 + L2) * 0.9985); d = d.normalized()
	var k := (D * D + L1 * L1 - L2 * L2) / (2 * D); var h := sqrt(maxf(0.0, L1 * L1 - k * k)); var n := (pole - d * d.dot(pole)).normalized()
	P[b] = P[a] + d * k + n * h; var u: Vector3 = P[a] + d * D; Q[a] = _aim(R[b] - R[a], bend, P[b] - P[a], n); P[c] = u; Q[b] = _aim(R[c] - R[b], bend, u - P[b], n)
const BACK := Vector3(0, 0, 1); const FRONT := Vector3(0, 0, -1)

## s: {mode: "walk" | "sit", speed, look: [yaw, pitch], seat, tuck, bend: [forward, to the right, twist], low, up}.
## A seat is measured from the pilot's eye: {lean, feet: {L, R}: ankles [x, y, z, tilt], hands: {L, R}: {p, f, n, c, w, g, most}, elbow, short}
func pose(s: Dictionary, dt: float) -> void:
	if not ok: return
	clock += dt; var v: float = s.get("speed", 0.0); var sit: bool = s.get("mode", "walk") == "sit"; amt += ((0.0 if sit else _smooth(0.05, 0.5, absf(v))) - amt) * (1 - exp(-dt * 9)); var run := _smooth(2.2, 3.4, absf(v)); var T := clampf(1.30 - 0.17 * absf(v), 0.66, 1.25)
	if dt > 0:
		var a := clampf((v - v_was) / dt, -9.0, 9.0); var w := clampf(wrapf(rotation.y - yaw_was, -PI, PI) / dt, -5.0, 5.0); v_was = v; yaw_was = rotation.y
		push += (a - push) * (1 - exp(-dt * 7)); turn += (w - turn) * (1 - exp(-dt * 7))
	var was := phase; phase = fposmod(phase + dt / T * (signf(v) if v != 0 else 1.0) * (1.0 if absf(v) > 0.02 else 0.0) + 1, 1.0)
	if (was < 0.5) != (phase < 0.5): steps += 1
	var c2 := cos(phase * 2 * TAU); var s1 := sin(phase * TAU); var c1 := cos(phase * TAU); var br := sin(clock * 1.5); var sway := sin(clock * 0.43)
	var lk = s.get("look"); var ly: float = lk[0] if lk != null else sin(clock * 0.31) * 0.25 * (1 - amt); var lp: float = lk[1] if lk != null else 0.0
	look_y += (clampf(ly, -1.25, 1.25) - look_y) * (1 - exp(-dt * 8)); look_p += (clampf(lp, -0.8, 0.6) - look_p) * (1 - exp(-dt * 8))
	var b: Array = s.get("bend", [0.0, 0.0, 0.0]); var low: float = 0.0 if sit else s.get("low", 0.0); var S = s.get("seat"); var lean: float = (S.get("lean", 0.16) if sit else -0.035 * amt - 0.20 * run); var off := Vector3.ZERO
	# hips
	if sit:
		if lean_now == null or lean_now != lean or short != S.get("short", 0.0): _build(S.get("short", 0.0)); lean_now = lean; _settle(lean)
		off = sit_eye; var up: float = s.get("up", 0.0); P.hips = R.hips + Vector3(0, up, -up * 0.5); Q.hips = _eul(lean + 0.10, 0, -b[1] * 0.12)
	else:
		if short != 0: _build(0.0); lean_now = null
		var h: Vector3 = R.hips; h.z += b[0] * 0.17; h.x -= b[1] * 0.10; h.y += -low - 0.012 - amt * (0.026 + run * 0.05) - c2 * amt * (0.016 + run * 0.022); h.x += amt * s1 * 0.022 * (1 - run * 0.6) + (1 - amt) * sway * 0.012; P.hips = h
		Q.hips = _eul(lean * 0.5 - b[0] * 0.4 - low * 0.3, amt * c1 * 0.11, amt * s1 * 0.035 - b[1] * 0.25)
	var tk: float = s.get("tuck", 0.0) if sit else 0.0
	_child("spine", "hips"); Q.spine = _eul(lean + tk - b[0] * 0.62 - low * 0.5, amt * c1 * 0.02 - b[2] * 0.5, -amt * s1 * 0.02 - b[1] * 0.62)
	_child("chest", "spine"); Q.chest = _eul(lean + tk + (-0.05 if sit else 0.0) + br * 0.008 - b[0] - low * 0.5, -amt * c1 * 0.13 + look_y * 0.10 - b[2], -amt * s1 * 0.02 - b[1])
	_child("neck", "chest"); Q.neck = _eul(lean * 0.4 + look_p * 0.35 - b[0] * 0.4, look_y * 0.45 - b[2] * 0.4, -b[1] * 0.35); _child("head", "neck"); Q.head = _eul(look_p * 0.95, look_y, -amt * s1 * 0.01 - b[1] * 0.12)
	var scale_of := {}
	for f in ["L", "R"]:
		var sd := -1.0 if f == "L" else 1.0; var ph := fposmod(phase + (0.0 if f == "L" else 0.5), 1.0); var goal := Vector3.ZERO; var pole := Vector3.ZERO
		# legs
		_child("leg" + f, "hips"); var fp := 0.0; var toe := 0.0
		if sit:
			var t0: Array = S.feet[f]; goal = Vector3(t0[0], t0[1], t0[2]) + off; pole = Vector3(sd * 0.22, 1, -0.4); fp = t0[3] if t0.size() > 3 else 0.4
		else:
			var duty := 0.62 - run * 0.25; var stride := absf(v) * T * duty; var ay: float = R["foot" + f].y; var wide := lerpf(0.105, 0.075, amt); var zf := 0.0; var yf := 0.0
			if ph < duty:
				var q := ph / duty; zf = -stride / 2 + stride * q; var o2 := _smooth(0.70, 1, q); yf = ay + o2 * (0.062 + run * 0.03); fp = (1 - _smooth(0, 0.16, q)) * 0.30 * (1 - run * 0.8) - o2 * 0.72; toe = o2 * 0.55
			else:
				var q := (ph - duty) / (1 - duty); var w := q * q * (3 - 2 * q); zf = stride / 2 - stride * w; yf = ay + (0.062 + run * 0.03) * (1 - w) + sin(PI * q) * (0.055 + run * 0.16); fp = -0.72 * (1 - _smooth(0, 0.55, q)) + 0.30 * _smooth(0.55, 1, q) * (1 - run * 0.8)
			goal = Vector3(sd * wide + P.hips.x * 0.4, lerpf(ay, yf, amt), lerpf(sd * 0.03, zf, amt)); fp *= amt; pole = Vector3(sd * 0.10, 0, -1)
		_reach("leg" + f, "shin" + f, "foot" + f, goal, pole, FRONT); Q["foot" + f] = _eul(fp, -sd * (0.08 if sit else 0.13), 0); _child("toe" + f, "foot" + f); Q["toe" + f] = _eul(fp + toe, -sd * 0.1, 0)
		# arms, then the hand: which way the fingers point and which way the palm faces
		var H = S.get("hands", {}).get(f) if (S != null and S.has("hands")) else null; var k := 1.07; _child("clav" + f, "chest"); var hd := Vector3.ZERO; var hn := Vector3.ZERO
		if H != null:
			hd = Vector3(H.f[0], H.f[1], H.f[2]).normalized(); hn = Vector3(H.n[0], H.n[1], H.n[2]).normalized()
			if H.has("w"): goal = Vector3(H.w[0], H.w[1], H.w[2]) + off + hd * hand_less      # the grips were measured with the first body's hand: a shorter hand comes that much closer
			else: goal = Vector3(H.p[0], H.p[1], H.p[2]) + off - hd * 0.092 - hn * 0.022
		var full: float = (R["arm" + f] as Vector3).distance_to(R["fore" + f]) + (R["fore" + f] as Vector3).distance_to(R["hand" + f])
		var turn_in := func(v2: float) -> float: Q["clav" + f] = (Q.chest as Quaternion) * _eul(0, sd * v2, sd * (0.02 if H != null else -0.12)); _child("arm" + f, "clav" + f); return (P["arm" + f] as Vector3).distance_to(goal)
		var miss: float = turn_in.call(0.0) - full * 1.07
		if H != null and miss > -0.02:
			miss = turn_in.call(clampf((miss + 0.02) * 5.5, 0, 0.55)) - full * 1.07
			if miss > -0.004: k = minf(H.get("most", 1.24), ((P["arm" + f] as Vector3).distance_to(goal) + 0.004) / full)
		var curl := 0.55
		if H != null:
			pole = Vector3(sd * S.get("elbow", 0.85), -0.75, 0.25); _reach("arm" + f, "fore" + f, "hand" + f, goal, pole, BACK, k); curl = H.get("c", 1.05)
		else:
			var a := cos((phase + (0.5 if f == "L" else 0.0)) * TAU); var sw := amt * a * (0.40 + run * 0.35) + (0.5 if sit else 0.02); var fl := 0.16 + amt * (0.14 + 0.12 * a) + run * 1.2 + (0.95 if sit else 0.0); var wx := sd * (0.13 - amt * 0.02)
			var d := Vector3(wx, -cos(sw), -sin(sw)).normalized(); var k1 := Vector3(wx * 0.35 - sd * run * 0.25, -cos(sw + fl), -sin(sw + fl)).normalized()
			goal = P["arm" + f] + d * (k * (R["fore" + f] as Vector3).distance_to(R["arm" + f])) + k1 * (k * (F[f].arm as Vector3).length()); pole = Vector3(sd * 0.22, 0, 1); _reach("arm" + f, "fore" + f, "hand" + f, goal, pole, BACK, k)
			hd = (P["hand" + f] - P["fore" + f]).normalized(); hn = Vector3(-sd, -1.2 if sit else 0.0, 0.25); curl = 0.42 + run * 0.6
		Q["hand" + f] = _aim(F[f].d, F[f].palm, hd, hn); Q["sho" + f] = (Q["clav" + f] as Quaternion).slerp(Q["arm" + f], 0.5); _child("sho" + f, "clav" + f); _child("twi" + f, "fore" + f, k)
		for c in ["fore" + f, "hand" + f, "twi" + f]: scale_of[c] = k
		var q0 := _aim(F[f].arm, F[f].palm, P["hand" + f] - P["fore" + f], hn); Q["twi" + f] = (Q["fore" + f] as Quaternion).slerp(q0, 0.6)
		_fingers(f, H.g if (H != null and H.has("g")) else _loose(curl))
	if recorded and not sit and (S == null or not S.has("hands")) and absf(b[0]) + absf(b[1]) + absf(b[2]) < 0.01 and low < 0.01 and _moves().ok: _recorded(absf(v), v < 0, dt); scale_of = {}
	for n in names:
		var p: String = parent[n]; var i: int = idx[n]
		if p != "": sk.set_bone_pose_rotation(i, ((Q[p] as Quaternion).inverse() * Q[n]).normalized()); sk.set_bone_pose_position(i, (R[n] - R[p]) * float(scale_of.get(n, SHORT.get(n, 1.0))))
		else: sk.set_bone_pose_rotation(i, (Q[n] as Quaternion).normalized()); sk.set_bone_pose_position(i, P[n])
	if hat != null: (hat.get_child(3) as Node3D).visible = sit; hat.quaternion = (Q.head as Quaternion).normalized(); hat.position = P.head

# bend every joint of a hand. g: see seats.js
func _joint(f: String, a: int, c: int, g: Array) -> Quaternion:
	var h: Dictionary = F[f]; var qj := Quaternion(h.ax[(a - 1) * 3 + c - 1], float(g[(a - 1) * 3 + c]) * RAD)
	if c == 1: qj = (Quaternion(h.across, float(g[0]) * RAD) if a == 1 else Quaternion(h.palm, (float(g[14 + a]) if g.size() > 14 + a else 0.0) * RAD)) * qj
	return qj
func _fingers(f: String, g: Array) -> void:
	for a in range(1, 6):
		for c in range(1, 4):
			var k := "f%d%d%s" % [a, c, f]; var p := ("f%d%d%s" % [a, c - 1, f]) if c > 1 else "hand" + f; _child(k, p); Q[k] = (Q[p] as Quaternion) * _joint(f, a, c, g)
# a hand at rest: the little finger bends a bit more than the first
func _loose(c: float) -> Array:
	var soft := []; soft.resize(20); soft.fill(0.0); var d := c * 57; soft[0] = d * 0.3; soft[1] = -6.0; soft[2] = d * 0.2; soft[3] = d * 0.3
	for a in 4: var k := 0.72 + a * 0.12; soft[4 + a * 3] = d * 0.75 * k; soft[5 + a * 3] = d * 0.95 * k; soft[6 + a * 3] = d * 0.5 * k
	return soft
# a seat with a low roof over it takes a shorter back: that many metres come out between the hips and the neck
func _build(m: float) -> void: short = m; SHORT.chest = 1 - m * 2.4; SHORT.neck = 1 - m * 1.75; SHORT.clavL = SHORT.neck; SHORT.clavR = SHORT.neck
# where the eyes are when sitting with this lean and looking ahead: the seat is measured from there
func _settle(lean: float) -> void:
	P.hips = R.hips; Q.hips = _eul(lean + 0.10, 0, 0); _child("spine", "hips"); Q.spine = _eul(lean, 0, 0); _child("chest", "spine"); Q.chest = _eul(lean - 0.05, 0, 0); _child("neck", "chest"); Q.neck = _eul(lean * 0.4, 0, 0); _child("head", "neck"); sit_eye = Vector3(0, 0.034, -0.126) + P.head

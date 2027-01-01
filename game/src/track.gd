extends RefCounted
## Where a friend's plane is right now (net.js, makeTrack). Every friend has a small store of his own messages and a delay of his own,
## measured from how evenly his messages arrive. Inside the store the way is drawn smoothly from message to message, never guessed.
## Then the plane is moved ahead by that delay along the way it flies, so that two who fly side by side really are side by side.
## On its wheels only the way along the ground is moved ahead; it stands on the ground of this world.

class Glide:
	var a := 0.0; var b := 0.0; var t0 := 0.0; var tau := 1.0
	func at(t: float) -> float: return b + (a - b) * exp(-maxf(0.0, t - t0) / tau)
	func to(v: float, t: float, k: float) -> void: a = at(t); b = v; t0 = t; tau = k
	func put(v: float) -> void: a = v; b = v

class Note:
	var t := 0.0; var p: Vector3; var v: Vector3; var q: Quaternion; var low := false; var h = null; var air := 1.0

var B: Array = []; var last = null; var came: Array = []; var eT := 0.0
var off := Glide.new(); var lag := Glide.new(); var eP := Vector3.ZERO; var eQ := Quaternion.IDENTITY
var ground: Callable
var p := Vector3.ZERO; var q := Quaternion.IDENTITY      # the answer of at()

func _init(g := Callable()) -> void: ground = g

func _note(n: Dictionary) -> Note:
	var f: Array = n.f; var o := Note.new(); o.t = n.t; o.p = Vector3(f[0], f[1], f[2]); o.v = Vector3(f[3], f[4], f[5]); o.q = Quaternion(f[6], f[7], f[8], f[9]).normalized()
	o.low = true if n.gd != null else (n.gdu and absf(f[4]) < 0.4 and Vector2(f[3], f[5]).length() < 25)
	o.h = n.gd; return o

func _fly() -> void:
	for i in range(1, B.size()):
		var h: float = (B[i].t - B[i - 1].t) / 1000.0; B[i].air = clampf(B[i - 1].air + (-h / 0.25 if B[i].low else h / 0.8), 0, 1)

func _spot(t: float) -> int:
	var i := B.size() - 2
	while i > 0 and B[i].t > t: i -= 1
	return maxi(0, i)

func _speed(t: float) -> Vector3:
	if B.size() < 2: return B[0].v
	var i := _spot(t); var a: Note = B[i]; var b: Note = B[i + 1]; return a.v.lerp(b.v, clampf((t - a.t) / maxf(1e-6, b.t - a.t), 0, 1))

func _turn(t: float) -> Quaternion:
	if B.size() < 2: return B[0].q
	var i := _spot(t); var a: Note = B[i]; var b: Note = B[i + 1]; return a.q.slerp(b.q, clampf((t - a.t) / maxf(1e-6, b.t - a.t), 0, 1))

func _guess(now: float) -> void:
	var D := lag.at(now); var T := now - off.at(now) - D; var z: Note = B[B.size() - 1]; var t := clampf(T, B[0].t, z.t); var dry := maxf(0.0, T - z.t); var L := (D + dry) / 1000.0
	if L > 0.55: L = 0.55 + 0.45 * (1 - exp(-(L - 0.55) / 0.45))
	var air := z.air; var h = z.h; var v := z.v; var w := Vector3.ZERO; var va := Vector3.ZERO
	if B.size() < 2: p = z.p; q = z.q
	else:
		var i := _spot(t); var a: Note = B[i]; var b: Note = B[i + 1]; var H := (b.t - a.t) / 1000.0; var u := clampf((t - a.t) / maxf(1e-6, b.t - a.t), 0, 1); var u2 := u * u; var u3 := u2 * u; v = _speed(t)
		p = a.p * (2 * u3 - 3 * u2 + 1) + b.p * (3 * u2 - 2 * u3)
		if H < 1.2: p += a.v * ((u3 - 2 * u2 + u) * H) + b.v * ((u3 - u2) * H)
		air = a.air + (b.air - a.air) * u; h = (a.h + (b.h - a.h) * u) if a.h != null and b.h != null else (a.h if u < 0.5 else b.h)
		q = _turn(t); var k := minf(140.0, t - B[0].t)
		if k > 30:
			va = ((v - _speed(t - k)) / (k / 1000.0)).limit_length(100); var dq := _turn(t - k).inverse() * q
			if dq.w < 0: dq = -dq
			var sn := sqrt(maxf(0.0, 1 - dq.w * dq.w))
			if sn > 1e-5: w = (Vector3(dq.x, dq.y, dq.z) * (2 * acos(minf(1.0, dq.w)) / sn / (k / 1000.0))).limit_length(9)
	var la := minf(L, 0.35); p.x += v.x * L + 0.5 * va.x * la * L; p.z += v.z * L + 0.5 * va.z * la * L; p.y += (v.y * L + 0.5 * va.y * la * L) * air; w.x *= air; w.z *= air; var g := w.length()
	if g > 1e-3: q = (q * Quaternion(w / g, g * minf(L, 0.42))).normalized()      # it goes on turning about its own axes: a roll stays a roll
	# on its wheels it stands on the ground of this world, as high as it stands at home
	if air < 1 and h != null and ground.is_valid():
		var y: float = ground.call(p.x, p.z) + h
		if absf(y - p.y) < 6: p.y = y + (p.y - y) * air

## fills p and q; false when nothing is known yet
func at(now: float) -> bool:
	if B.is_empty(): return false
	_guess(now); var k := exp(-(now - eT) / 170.0)
	if k > 0.004: p += eP * k; q = (Quaternion.IDENTITY.slerp(eQ, k) * q).normalized()
	return true

func delay(now: float) -> float: return lag.at(now)

func _reset(n: Dictionary, now: float, o: float) -> void:
	last = n; B = [_note(n)]; B[0].air = 0.0 if B[0].low else 1.0; came = [[now, o]]; off.put(o); lag.put(90); eP = Vector3.ZERO; eQ = Quaternion.IDENTITY

func add(n: Dictionary, now: float) -> bool:
	if n.t == null: n.t = now
	var o: float = now - n.t
	if last != null and (n.o[0] != last.o[0] or n.o[1] != last.o[1]): last = null
	if last == null: _reset(n, now, o); return true
	var z: Note = B[B.size() - 1]; var f: Array = n.f
	if absf(n.t - last.t) > 4000 or absf(o - off.at(now)) > 3000 or (n.t > last.t and Vector3(f[0], f[1], f[2]).distance_to(z.p) > 120 + maxf(z.v.length(), Vector3(f[3], f[4], f[5]).length()) * (n.t - z.t) / 1000.0 * 2):
		_reset(n, now, o); return true
	# one that was overtaken on the way still helps to draw the way
	if n.t <= last.t:
		if n.t > B[0].t and not B.any(func(b): return b.t == n.t): B.append(_note(n)); B.sort_custom(func(a, b): return a.t < b.t); _fly()
		return false
	at(now); var p0 := p; var q0 := q
	came.append([now, o])
	while came.size() > 3 and now - came[0][0] > 3500: came.pop_front()
	var base := 1e12
	for c in came: base = minf(base, c[1])
	var late: Array = came.map(func(c): return c[1] - base); late.sort(); var jit: float = late[int(floor((late.size() - 1) * 0.92))]
	B.append(_note(n)); B[B.size() - 1].air = B[B.size() - 2].air; _fly()
	while B.size() > 3 and n.t - B[1].t > 1600: B.pop_front()
	var gaps: Array = []
	for i in range(maxi(1, B.size() - 12), B.size()): gaps.append(B[i].t - B[i - 1].t)
	gaps.sort(); var want := clampf(gaps[gaps.size() >> 1] * 1.1 + jit * 1.1 + 6, 45, 420); var D := lag.at(now)
	if absf(base - off.at(now)) > 1: off.to(base, now, 900)
	if absf(want - D) > 2: lag.to(want, now, 300.0 if want > D else 2600.0)
	last = n
	# whatever still differs from what was on the screen a moment ago melts away
	_guess(now); eP = p0 - p
	if eP.length() > 150: eP = Vector3.ZERO
	eQ = (q0 * q.inverse()).normalized(); eT = now; return true

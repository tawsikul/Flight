extends RefCounted
## Flying together (wing.js): the leader's flight, and the steady hands that hold a plane on a spot beside or behind it. Only sums, so it can be tested without a screen.
const Phys := preload("res://src/phys.gd")
const G := 9.81; const DEG := PI / 180.0
static func smooth_wrap(a: float, b: float) -> float: return a + fposmod(b - a + PI * 3, TAU) - PI
## heading, pitch and bank in radians -> which way the plane is turned
static func turn_of(psi: float, th: float, phi: float) -> Quaternion: return Quaternion(Vector3.UP, -psi) * Quaternion(Vector3.RIGHT, th) * Quaternion(Vector3(0, 0, 1), -phi)
## the angle between the nose and the air that carries n times the weight at this speed
static func alpha_for(P: Dictionary, V: float, rho: float, n: float) -> float: return (n * P.mass * G / (0.5 * rho * V * V * P.S) - P.CL0) / P.CLa

## flies long ovals: straight, a gentle turn round, straight back. Keeps clear of hills
class Leader:
	var P: Dictionary; var p: Vector3; var v := Vector3.ZERO; var q := Quaternion.IDENTITY; var frame := Quaternion.IDENTITY; var psi := 0.0; var phi := 0.0; var th := 0.0; var dphi := 0.0; var vy := 0.0; var ias := 0.0; var y0 := 0.0; var t := 0.0; var left := 0.0; var rem := 0.0; var side := 1.0; var w := Vector3.ZERO; var said := ""; var need := 0.0; var hill_t := 0.0; var run := 0.0; var bank := 20.0; var leg := 80.0; var boom := false
	func _init(P_: Dictionary, at: Vector3, hdg: float, ias_: float, bank_ := 20.0, leg_ := 80.0, side_ := 1.0) -> void: P = P_; p = at; psi = hdg * PI / 180; ias = ias_; y0 = at.y; need = y0; bank = bank_; leg = leg_; left = leg_; side = side_
	func step(dt: float, height: Callable, wind = null) -> void:
		t += dt; var A := Phys.air(p.y); var V := ias * sqrt(1.225 / A[0]) + run; var want := 0.0; var rate := 9.81 * tan(phi) / V; var D := PI / 180
		if rem > 0:
			rem -= absf(rate) * dt; want = side * bank * D if rem > absf(rate) * (absf(phi) / (3 * D) * 0.5 + 0.9) else 0.0
			if rem <= 0 or (want == 0 and absf(phi) < 0.6 * D): rem = 0; left = leg
		else:
			left -= dt
			if left <= 0: rem = PI; said = "right" if side > 0 else "left"
		dphi += (clampf((want - phi) * 0.7, -3 * D, 3 * D) - dphi) * (1 - exp(-dt / 0.7)); phi += dphi * dt; psi += rate * dt; hill_t -= dt
		if hill_t <= 0:
			hill_t = 1.5; var top := 0.0
			for s in [0.0, 8.0, 18.0, 30.0, 45.0]: for a in [-0.35, 0.0, 0.35]: top = maxf(top, height.call(p.x + sin(psi + a) * V * s, p.z - cos(psi + a) * V * s))
			need = maxf(y0, top + 450)
		vy += (clampf((need - p.y) * 0.05, -3, 3.0 if P.kind == "prop" else 9.0) - vy) * (1 - exp(-dt / 3))
		if wind != null: w.x += (wind[0] - w.x) * (1 - exp(-dt / 6)); w.z += (wind[2] - w.z) * (1 - exp(-dt / 6))      # it drifts with the wind like everybody else
		var sway := 0.05 * sin(t * 0.9) + 0.04 * sin(t * 0.37 + 1); v = Vector3(sin(psi) * V + w.x, vy + sway, -cos(psi) * V + w.z); p += v * dt
		th = clampf((1 / maxf(0.4, cos(phi)) * P.mass * 9.81 / (0.5 * A[0] * V * V * P.S) - P.CL0) / P.CLa, -0.1, 0.25) + asin(clampf(vy / V, -0.3, 0.3)); q = _turn(psi, th, phi); frame = _turn(psi, 0, 0.0 if P.kind == "airliner" and not boom else phi)
	static func _turn(a: float, b: float, c: float) -> Quaternion: return Quaternion(Vector3.UP, -a) * Quaternion(Vector3.RIGHT, b) * Quaternion(Vector3(0, 0, 1), -c)

## the places beside the leader: right, up and back from the leader's middle to mine, in metres
static func slot_of(name: String, L: Dictionary, P: Dictionary) -> Vector3:
	var w: float = (L.span + P.span) / 2; var big: bool = maxf(L.span, P.span) > 40; var gap := 14.0 if big else (6.0 if L.kind == "prop" else 3.0)
	if name == "trail": return Vector3(0, -maxf(2.5, L.length * 0.22), (L.length + P.length) / 2 + (45.0 if big else (14.0 if L.kind == "prop" else 10.0)))
	return Vector3((w + gap) * (1 if name == "right" else -1), -0.6 - w * 0.03, L.length * 0.55 + (14.0 if big else 3.0))

## where the spot is, how fast it moves and how it speeds up, from one moment to the next
class Spot:
	var p := Vector3.ZERO; var v := Vector3.ZERO; var a := Vector3.ZERO; var p0 = null; var f0: Quaternion; var v0 = null
	func reset() -> void: p0 = null; v0 = null; a = Vector3.ZERO
	## told: the leader's speed when it is known (a friend sends it); otherwise it is worked out from how far the leader moved
	func move(at: Vector3, frame: Quaternion, o: Vector3, dt: float, soft := 0.12, told = null, exact := false) -> Spot:      # exact: told is the true speed at this moment, not one from a message
		var r := frame * o; p = at + r
		if p0 != null and dt > 0:
			var b := f0 * o; var e := 1 - exp(-dt / soft); var u: Vector3 = told + (r - b) / dt if told != null else ((p - p0 - b) / dt)
			if told != null and v0 != null and not exact: u = v0 + (u - v0) * e
			if v0 != null: for i in 3: a[i] += (clampf((u[i] - v0[i]) / dt, -40, 40) - a[i]) * e
			v0 = u; v = u
		elif told != null: v = told; v0 = told
		p0 = at; f0 = frame; return self

## steady hands: moves the same stick, rudder and power lever that you move
const HANDS := {
	"fighter": {"kR": 0.3, "dR": 1.0, "kU": 0.3, "dU": 1.0, "kF": 0.25, "T": [0.07, 0.022], "bank": 65.0, "n": 5.0, "side": 13.0, "kr": 3.5, "lead": 0.9, "ki": 0.05, "close": 45.0, "slow": 0.7},
	"airliner": {"kR": 0.12, "dR": 0.4, "kU": 0.15, "dU": 0.45, "kF": 0.12, "T": [0.16, 0.012], "bank": 36.0, "n": 1.6, "side": 5.5, "kr": 1.4, "lead": 0.9, "ki": 0.01, "close": 20.0, "slow": 0.25},
	"prop": {"kR": 0.25, "dR": 0.7, "kU": 0.25, "dU": 0.8, "kF": 0.2, "T": [0.12, 0.03], "bank": 45.0, "n": 2.2, "side": 7.0, "kr": 2.0, "lead": 0.0, "ki": 0.07, "close": 12.0, "slow": 0.5},
	"bomber": {"kR": 0.12, "dR": 0.4, "kU": 0.15, "dU": 0.45, "kF": 0.12, "T": [0.16, 0.012], "bank": 47.0, "n": 1.8, "side": 10.0, "kr": 1.4, "lead": 0.9, "ki": 0.01, "close": 20.0, "slow": 0.25},      # an airliner that has to turn harder
	"attack": {"kR": 0.3, "dR": 1.0, "kU": 0.3, "dU": 1.0, "kF": 0.25, "T": [0.07, 0.022], "bank": 72.0, "n": 5.0, "side": 26.0, "kr": 3.5, "lead": 0.9, "ki": 0.05, "close": 45.0, "slow": 0.7}}
class Hands:
	var ti = null; var iR := 0.0; var iU := 0.0; var pitch := 0.0; var roll := 0.0; var yaw := 0.0; var thr := 0.0; var slow := false
	func reset(t = null) -> void: ti = t; iR = 0; iU = 0
	## ahead: how much later the spot is than the plane, in seconds
	func fly(s, P: Dictionary, S: Spot, dt: float, w: Vector3, trim := 0.0, ahead := 0.0, soft := 1.0, style := "") -> void:
		var H: Dictionary = HANDS[style if style != "" else P.kind]; var sp := Vector3(s.p[0], s.p[1], s.p[2]); var sv := Vector3(s.v[0], s.v[1], s.v[2]); var va := sv - w; var V := maxf(20, va.length()); var f := va / V; var rho: float = Phys.air(sp.y)[0]; var R0 := f.cross(Vector3.UP); var R := R0 / maxf(0.2, R0.length()); var U := R.cross(f); var e := S.p - sp - sv * ahead; var ve := S.v - sv; var E := e.length(); var eF := e.dot(f); var eR := e.dot(R); var eU := e.dot(U)
		# close in on the spot: quicker from far away, never faster than it can slow down again
		var vmax := minf(H.close, sqrt(2 * H.slow * soft * E) + 0.2); var c := minf(1, vmax / maxf(0.01, Vector3(eF * H.kF, eR * H.kR, eU * H.kU).length()))
		if E < 9: iR = clampf(iR + eR * H.ki * dt, -1.2, 1.2); iU = clampf(iU + eU * H.ki * dt, -1.2, 1.2)
		else: iR = 0; iU = 0
		var aR: float = clampf(S.a.dot(R) + H.dR * (eR * H.kR * c + iR + ve.dot(R)), -H.side, H.side); var aU: float = clampf(S.a.dot(U) + H.dU * (eU * H.kU * c + iU + ve.dot(U)), -7, H.side) + 9.81 * U.y; var at := Phys.attitude(s); var bk := deg_to_rad(at.z); var bank := clampf(rad_to_deg(atan2(aR, maxf(0.2 * 9.81, aU))), -H.bank, H.bank); var n := clampf((aU * cos(bk) + aR * sin(bk)) / 9.81, 0, H.n)
		var pr: float = -s.w[2]; var pp: float = clampf(deg_to_rad(bank - at.z) * H.kr, -1.2, 1.2) - P.get("rollLag", 0.0) * H.kr * H.lead * pr
		if P.fbw: roll = clampf(pp / P.pmax, -0.9, 0.9)
		else: var pa: float = P.Cla / -P.Clp * 2 * V / P.span; roll = clampf(pp / pa + (pp - pr) * 0.25, -0.8, 0.8)
		# pitch: the angle that carries n times the weight
		var qS: float = 0.5 * rho * V * V * P.S; var aF := func(x: float) -> float: return (x * P.mass * 9.81 / qS - P.CL0) / P.CLa
		if P.fbw:
			var cb := cos(bk); var path := sqrt(maxf(0, 1 - pow(sv.y / V, 2))); var t0: float = aF.call(path * (minf(1 / maxf(cb, 0.3), 1.19) if P.get("turnComp", false) else 1.0)); var want: float = aF.call(n); var up: float = minf(aF.call(P.gmax), (P.protect * P.CLmaxClean - P.CL0) / P.CLa); var dn: float = maxf(aF.call(P.gmin), -(0.6 * P.CLmaxClean + P.CL0) / P.CLa)
			pitch = clampf((want - t0) / maxf(1e-3, up - t0) if want >= t0 else -(t0 - want) / maxf(1e-3, t0 - dn), -0.8, 0.8)
		else: var want := clampf(aF.call(n), -0.12, 0.24); pitch = clampf(-(P.Cm0 + P.Cma * want) / P.Cme - trim * 0.35 + (want - s.alpha) * 1.2 - s.w[0] * 0.05, -0.8, 0.8)
		yaw = 0.0 if P.fbw else clampf(1.4 * s.beta, -0.35, 0.35)
		# power: what the speed along the nose needs
		if ti == null: ti = s.thr
		var dv: float = ve.dot(f) + eF * H.kF * c; var raw: float = ti + dv * H.T[0] + S.a.dot(f) * 0.05
		if (raw < 1 or dv < 0) and (raw > 0 or dv > 0): ti = clampf(ti + clampf(dv, -4, 4) * H.T[1] * dt, 0, 1)
		thr = clampf(raw, 0, 0.85 if P.kind == "fighter" and E < 400 else 1.0); slow = dv < (-0.6 if slow else -2.5) and raw < 0.05

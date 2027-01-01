extends RefCounted
## Flight model. One set of rules for every aircraft; what makes a Cessna feel different from an A380 is only the numbers in planes.json.
## Ported line by line from phys.js of the browser game, and checked against it number by number (tools/phys_check).
##
## Axes of the plane ("body" axes): forward is -Z, up is +Y, right is +X.
## p position, v velocity (world, metres and m/s), q orientation (quaternion x,y,z,w), w turn rates (body axes, rad/s).

const DEG := PI / 180.0
const REV_OFF := 14.0
const REV_FULL := 31.0
const RHO0 := 1.225
const GRAV := 9.81

## what every plane may leave out in planes.json
const P_DEFAULTS := {"reverse": 0.0, "reheat": 0.0, "ram": 0.0, "chute": null, "cobra": 0.0, "pedal": 0.0, "autoFlap": false, "fixedGear": false, "turnComp": false,
	"thrust": 0.0, "thrustAB": 0.0, "machMax": 0.0, "vmo": 0.0, "protect": 1.0, "pmax": 0.0, "rollLag": 0.5, "power": 0.0, "propEff": 0.0, "staticThrust": 0.0, "engines": 1, "delta": false}

static var full_pull := true      # false: as the browser game flies, to compare the two
static func prepare(P: Dictionary) -> Dictionary:
	for k in P_DEFAULTS:
		if not P.has(k): P[k] = P_DEFAULTS[k]
	for wh in P.wheels:
		for k in ["steel", "steer", "brake"]:
			if not wh.has(k): wh[k] = false
	return P

class State:
	var P: Dictionary
	var p := PackedFloat64Array([0, 0, 0])
	var v := PackedFloat64Array([0, 0, 0])
	var q := PackedFloat64Array([0, 0, 0, 1])
	var w := PackedFloat64Array([0, 0, 0])
	var thr := 0.0; var flap := 0.0; var gear := 1.0; var spoil := 0.0; var el := 0.0; var ail := 0.0; var rud := 0.0
	var crashed := ""
	var comp := PackedFloat64Array([0, 0, 0]); var sq := PackedFloat64Array([0, 0, 0]); var on := PackedInt32Array([0, 0, 0]); var skid := PackedFloat64Array([0, 0, 0])
	var legs: Array = []            # per wheel: [x, v, rim]
	var feel := PackedFloat64Array([0, GRAV, 0])
	var hard := 0.0; var cushion := 0.0; var chute := 0.0; var chute_cut := 0; var touch := 0.0; var alpha_k := 0.0
	var wheels_down := 0; var air_t := 0.0; var pc := 0.0; var alpha := 0.0; var beta := 0.0; var ias := 0.0; var mach := 0.0; var stall := 0.0; var g := 1.0; var t := 0.0
	var burner := 0.0; var rev := 0.0; var scrape := 0.0; var belly := false; var felt := false
	var dmg := PackedFloat64Array([0, 0, 0, 0])      # left wing, right wing, tail, engine, from 0 (whole) to 1 (gone)
	var fall := false; var again := false
	var nose := 0.0; var cobra := 0.0; var a_was := 0.0; var a0 := 0.0
	var at := PackedFloat64Array([0, 0, 0]); var rub := 0
	var wet := 0; var wet_v := 0.0; var wet_at := PackedFloat64Array([0, 0, 0])      # a wing tip in the water: 1 left, 2 right; how fast; where
	var up := 1.0          # an engine that is starting or stopping (push ?? run ?? 1)
	var fire := 1.0        # an engine that is not up yet does not listen to the lever
	var loss := 1.0
	var no_ab := false

static func smooth(a: float, b: float, x: float) -> float:
	var t := clampf((x - a) / (b - a), 0.0, 1.0); return t * t * (3 - 2 * t)
static func approach(x: float, target: float, max_step: float) -> float:
	return x + clampf(target - x, -max_step, max_step)

## rotate v from body axes to world axes, and back
static func rot(q: PackedFloat64Array, v: PackedFloat64Array) -> PackedFloat64Array:
	var x := q[0]; var y := q[1]; var z := q[2]; var w := q[3]; var a := v[0]; var b := v[1]; var c := v[2]
	var tx := 2 * (y * c - z * b); var ty := 2 * (z * a - x * c); var tz := 2 * (x * b - y * a)
	return PackedFloat64Array([a + w * tx + y * tz - z * ty, b + w * ty + z * tx - x * tz, c + w * tz + x * ty - y * tx])
static func rot_inv(q: PackedFloat64Array, v: PackedFloat64Array) -> PackedFloat64Array:
	return rot(PackedFloat64Array([-q[0], -q[1], -q[2], q[3]]), v)
static func cross(a: PackedFloat64Array, b: PackedFloat64Array) -> PackedFloat64Array:
	return PackedFloat64Array([a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]])
static func dot3(a: PackedFloat64Array, b: PackedFloat64Array) -> float:
	return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
static func v3(a) -> PackedFloat64Array:
	return PackedFloat64Array([a[0], a[1], a[2]])

## air gets thinner and colder with height (standard atmosphere): [rho, sigma, sound]
static func air(h: float) -> PackedFloat64Array:
	h = clampf(h, 0, 25000)
	var T := maxf(216.65, 288.15 - 0.0065 * h)
	var sigma := pow(1 - 2.2558e-5 * h, 4.2559) if h < 11000 else 0.2971 * exp(-(h - 11000) / 6341.6)
	return PackedFloat64Array([RHO0 * sigma, sigma, sqrt(401.87 * T)])

## Lift of the wing at an angle to the air: [lift coefficient, how stalled 0..1]
static func _lift_side(a: float, CL0: float, CLa: float, CLmax: float) -> PackedFloat64Array:
	var a_pk := (CLmax - CL0) / CLa + 2 * DEG; var a1 := a_pk - 5 * DEG
	if a <= a1: return PackedFloat64Array([CL0 + CLa * a, 0])
	if a <= a_pk:
		var t := (a - a1) / (a_pk - a1); var y0 := CL0 + CLa * a1; var m0 := CLa * (a_pk - a1); var t2 := t * t; var t3 := t2 * t
		return PackedFloat64Array([(2 * t3 - 3 * t2 + 1) * y0 + (t3 - 2 * t2 + t) * m0 + (-2 * t3 + 3 * t2) * CLmax, 0])
	var sig := smooth(a_pk, a_pk + 12 * DEG, a)
	return PackedFloat64Array([lerpf(CLmax, 1.05 * sin(2 * a), sig), sig])
static func _lift_curve(a: float, CL0: float, CLa: float, CLmax: float, CLmax_neg: float) -> PackedFloat64Array:
	if CL0 + CLa * a >= 0: return _lift_side(a, CL0, CLa, CLmax)
	var r := _lift_side(-a, -CL0, CLa, CLmax_neg); r[0] = -r[0]; return r

static func new_state(P: Dictionary) -> State:
	var s := State.new(); s.P = P
	for i in P.wheels.size(): s.legs.append(PackedFloat64Array([0, 0, 0]))
	return s

## Put the plane at x,z facing a compass heading (0 = north = -Z, 90 = east = +X).
## agl > 0 starts it in the air at that height above the ground, flying at `speed` m/s.
static func spawn(P: Dictionary, x: float, z: float, heading_deg: float, env, agl := 0.0, speed := 0.0, throttle := 0.0, flap := 0.0) -> State:
	var th := -heading_deg * DEG / 2
	var s := new_state(P)
	s.q = PackedFloat64Array([0, sin(th), 0, cos(th)])
	s.p = PackedFloat64Array([x, env.height(x, z) + (agl if agl > 0 else P.gearH - P.sag), z])
	s.v = rot(s.q, PackedFloat64Array([0, 0, -speed]))
	if agl <= 0:
		for i in s.legs.size(): s.legs[i][0] = P.wheels[i].x0
	s.thr = throttle; s.flap = flap; s.air_t = 1.0 if agl > 0 else 0.0
	if agl > 0:          # start already flying level: nose raised by the angle the wing needs at this speed
		var a := clampf((2 * P.mass * GRAV / (air(s.p[1])[0] * speed * speed * P.S) - P.CL0 - flap * P.dCL0) / P.CLa, -0.1, 0.3); var c := cos(a / 2); var sn := sin(a / 2)
		var qx := s.q[0]; var qy := s.q[1]; var qz := s.q[2]; var qw := s.q[3]
		s.q = PackedFloat64Array([qw * sn + qx * c, qy * c + qz * sn, qz * c - qy * sn, qw * c - qx * sn])
	return s

## Readouts for the instruments: heading, pitch, bank in degrees
static func attitude(s: State) -> Vector3:
	var f := rot(s.q, PackedFloat64Array([0, 0, -1])); var r := rot(s.q, PackedFloat64Array([1, 0, 0])); var u := rot(s.q, PackedFloat64Array([0, 1, 0]))
	var hdg := atan2(f[0], -f[2]) / DEG
	if hdg < 0: hdg += 360
	return Vector3(hdg, asin(clampf(f[1], -1, 1)) / DEG, atan2(-r[1], u[1]) / DEG)

## engine push with everything running, no reverse: [newtons, burner 0..1 or -1 when this kind has none]
static func _thrust_run(P: Dictionary, s: State, V: float, mach: float, sigma: float) -> PackedFloat64Array:
	var t := s.thr
	if P.kind == "prop": return PackedFloat64Array([t * minf(P.staticThrust, P.power * P.propEff / maxf(V, 1)) * sigma, -1])
	if P.reheat > 0:      # an airliner with burners: the last tenth of the lever lights them
		var ias := V * sqrt(sigma); var M := minf(mach, P.machMax + 0.1); var over := 1 - 0.96 * maxf(smooth(P.vmo * 0.97, P.vmo * 1.06, ias), smooth(P.machMax, P.machMax + 0.08, mach)); var ab := clampf((t - P.reheat) / (1 - P.reheat), 0, 1)
		return PackedFloat64Array([((P.idle + (1 - P.idle) * minf(t / P.reheat, 1)) * P.thrust + ab * (P.thrustAB - P.thrust)) * pow(sigma, 0.8) * (1 - 0.30 * minf(M, 1) + P.ram * pow(maxf(0, M - 0.9), 1.35)) * over * s.loss, ab])
	if P.kind == "airliner" and P.ram == 0: return PackedFloat64Array([(P.idle + (1 - P.idle) * t) * P.thrust * pow(sigma, 0.7) * maxf(0.4, 1 - 0.9 * mach + 0.4 * mach * mach), -1])
	# fighter: full dry power at 85% of the lever, afterburner from there to 100%
	var dry: float = P.idle + (1 - P.idle) * minf(t / 0.85, 1); var ab2 := 0.0 if s.no_ab else clampf((t - 0.85) / 0.15, 0, 1)
	if P.ram > 0:
		var ias2 := V * sqrt(sigma); var M2 := minf(mach, P.machMax + 0.15); var over2 := 1 - 0.96 * maxf(smooth(P.vmo * 0.97, P.vmo * 1.06, ias2), smooth(P.machMax, P.machMax + 0.12, mach))
		return PackedFloat64Array([(dry * P.thrust + ab2 * (P.thrustAB - P.thrust)) * pow(sigma, 0.8) * (1 - 0.30 * minf(M2, 1) + P.ram * pow(maxf(0, M2 - 0.9), 1.35)) * over2 * s.loss, ab2])
	return PackedFloat64Array([(dry * P.thrust + ab2 * (P.thrustAB - P.thrust)) * pow(sigma, 0.75) * (1 - 0.1 * minf(mach, 2.6) + 0.2 * pow(minf(mach, 2.6), 2)), ab2])

## Total engine push in newtons
static func thrust(P: Dictionary, s: State, V: float, mach: float, sigma: float) -> float:
	var r := _thrust_run(P, s, V, mach, sigma)
	var f := r[0]
	if s.rev > 0: f = lerpf(f, -P.reverse * P.thrust * sigma, s.rev)
	if s.up < 1:
		if s.up < 0.9: s.burner = 0
		return f * s.up
	if s.rev <= 0 and r[1] >= 0: s.burner = r[1]
	return f

## a wreck in the air falls, turning over, until it meets the ground
static func _tumble(s: State, dt: float, env) -> void:
	var V := sqrt(s.v[0] * s.v[0] + s.v[1] * s.v[1] + s.v[2] * s.v[2]); var k := maxf(0, 1 - V * 0.0016 * dt); s.v[1] -= GRAV * dt
	for i in 3: s.v[i] *= k; s.p[i] += s.v[i] * dt
	var x := s.q[0]; var y := s.q[1]; var z := s.q[2]; var w := s.q[3]; var a := s.w[0]; var b := s.w[1]; var c := s.w[2]; var h := 0.5 * dt
	s.q = PackedFloat64Array([x + h * (w * a + y * c - z * b), y + h * (w * b + z * a - x * c), z + h * (w * c + x * b - y * a), w - h * (x * a + y * b + z * c)])
	var l := sqrt(s.q[0] * s.q[0] + s.q[1] * s.q[1] + s.q[2] * s.q[2] + s.q[3] * s.q[3])
	for i in 4: s.q[i] /= l
	var g: float = env.height(s.p[0], s.p[2]) + s.P.gearH * 0.45
	if s.p[1] < g:
		s.p[1] = g; s.again = s.v[1] < -8; s.v = PackedFloat64Array([0, 0, 0]); s.w = PackedFloat64Array([0, 0, 0]); s.fall = false

## how far the front wheel can turn at this speed, in degrees
static func nose_angle(P: Dictionary, v: float) -> float:
	return (P.steer - P.pedal) / (1 + pow(v / P.steerV, 2)) + P.pedal / (1 + pow(v / 40.0, 2))

## Advance the plane by dt seconds.
## inp: pitch (+1 = nose up), roll (+1 = right), yaw (+1 = nose right), all -1..1; throttle 0..1, brake 0..1, flaps (position number),
##      gear (1 down, 0 up), spoilers (0 off, 1 flight, 2 armed for landing), trim -1..1, rev, chute, pedal, cobra.
## env: height(x,z), is_water(x,z), paved(x,z), rough(x,z), wet, grip; wind: null or a Callable(p, t) -> [x, y, z, roll]
static func step(s: State, inp: Dictionary, dt: float, env, wind = null) -> void:
	if s.crashed != "":
		if s.fall: _tumble(s, dt, env)
		return
	var P := s.P; var q := s.q; var m: float = P.mass; var W := m * GRAV
	s.t += dt
	var on_ground := s.wheels_down > 0
	s.air_t = maxf(0, s.air_t - dt * 2) if on_ground else minf(1, s.air_t + dt / 1.5)
	var airliner: bool = P.kind == "airliner"

	# ---- things that take time to move: engine, flaps, wheels, spoilers ----
	s.thr = approach(s.thr, clampf(inp.throttle, 0, 1) * s.fire, dt * P.spool)
	var gear_want := 1.0 if (P.fixedGear or on_ground) else (s.gear if s.belly else (1.0 if inp.gear else 0.0))
	# reverse thrust: only on the ground, with the levers at idle, and only while it rolls fast
	var roll := -rot_inv(q, s.v)[2]
	s.rev = approach(s.rev, clampf(inp.get("rev", 0.0), 0, 1) * smooth(REV_OFF, REV_FULL, roll) if (P.reverse > 0 and on_ground and s.thr < 0.12) else 0.0, dt * (2.5 if roll < REV_OFF else 0.9))
	s.gear = approach(s.gear, gear_want, dt / (9.0 if airliner else 4.0))
	var flap_want: float = (1.0 if gear_want > 0 else 0.0) if P.autoFlap else P.flaps[clampi(int(inp.flaps), 0, P.flaps.size() - 1)][1]
	s.flap = approach(s.flap, flap_want, dt * (0.07 if airliner else 0.2))
	var sp_want := 0.0
	if P.spoilers: sp_want = 0.5 if int(inp.spoilers) == 1 else (1.0 if int(inp.spoilers) == 2 and s.wheels_down >= 2 and inp.throttle < 0.25 else 0.0)
	s.spoil = approach(s.spoil, sp_want, dt * 2)

	# ---- air ----
	var wd = wind.call(s.p, s.t) if wind != null else null        # the wind carries the air past the plane
	var vb := rot_inv(q, PackedFloat64Array([s.v[0] - wd[0], s.v[1] - wd[1], s.v[2] - wd[2]]) if wd != null else s.v)
	var V := sqrt(vb[0] * vb[0] + vb[1] * vb[1] + vb[2] * vb[2])
	var A := air(s.p[1]); var rho := A[0]; var mach := V / A[2]
	var qd := 0.5 * rho * V * V                         # pressure of the air stream
	var alpha := 0.0; var beta := 0.0
	if V > 0.5: alpha = atan2(-vb[1], -vb[2]); beta = asin(clampf(vb[0] / V, -1, 1))

	var f := s.flap; var CL0: float = P.CL0 + f * P.dCL0; var CLmax: float = P.CLmaxClean + f * (P.CLmaxLand - P.CLmaxClean)
	var sp_lift := 1 - 0.45 * s.spoil * (1.0 if airliner else 0.3)
	# Close to the ground the air under the wing cannot get out of the way (ground effect). It fades out about one wingspan up.
	var up := maxf(0.3, s.p[1] - env.height(s.p[0], s.p[2]) + P.wingY); var gq := pow(16 * up / P.span, 2); var free := gq / (1 + gq); var near := 1 - free; s.cushion = near
	var lc := _lift_curve(alpha, CL0 * (1 + 0.11 * near), P.CLa * (1 + 0.11 * near), CLmax, 0.75 * P.CLmaxClean); var CLc := lc[0]; var sig := lc[1]
	var H := s.dmg; var CL := CLc * sp_lift * (1 - 0.3 * (H[0] + H[1]))
	var sa := sin(alpha); var sb := sin(beta)
	var wv := 0.0
	if mach > P.mcrit: wv = minf(1, pow((mach - P.mcrit) / 0.1, 2)) / (1 + 0.6 * (mach - 1.1) if mach > 1.1 else 1.0)
	var CDa: float = P.CD0 + P.CDgear * s.gear + P.CDflap * f + 0.06 * s.spoil + P.K * free * CLc * CLc + P.kwave * wv
	var CD := lerpf(CDa, P.CD0 + 1.9 * sa * sa, sig) + 0.6 * sb * sb + 0.035 * (H[0] + H[1] + H[2])

	var Fb := PackedFloat64Array([0, 0, 0])
	var lift := 0.0
	if V > 0.5:
		var wx := vb[0] / V; var wy := vb[1] / V; var wz := vb[2] / V; var D: float = qd * P.S * CD; var n := sqrt(wz * wz + wy * wy)
		if n == 0: n = 1
		Fb[0] -= wx * D; Fb[1] -= wy * D; Fb[2] -= wz * D
		lift = qd * P.S * CL
		Fb[1] += (-wz / n) * lift; Fb[2] += (wy / n) * lift
		Fb[0] += qd * P.S * P.CYb * beta
	# the brake parachute: opens in about a second and pulls straight back along the wind
	var ch_x := 0.0; var ch_y := 0.0
	if P.chute != null:
		var C: Dictionary = P.chute; var want: bool = inp.get("chute", 0) and not s.chute_cut
		if want and (V > C.vmax or s.air_t > 0.5 and s.chute > 0.2) or s.chute > 0.5 and V < 3.5: s.chute_cut = 1
		s.chute = approach(s.chute, 1, dt * 0.85) if (want and not s.chute_cut) else 0.0
		if s.chute > 0 and V > 0.5:
			var D2: float = qd * C.CdA * smooth(0.35, 1, s.chute) / V; var r = C.at; var cx := -vb[0] * D2; var cy := -vb[1] * D2; var cz := -vb[2] * D2
			Fb[0] += cx; Fb[1] += cy; Fb[2] += cz; ch_x = r[1] * cz - r[2] * cy; ch_y = r[2] * cx - r[0] * cz
	var pull := thrust(P, s, maxf(-vb[2], 0), mach, A[1]); Fb[2] -= pull * (1 - 0.85 * H[3])

	# ---- what the controls ask for ----
	var pr := -s.w[2]; var qr := s.w[0]; var rr := -s.w[1]        # roll right, pitch up, yaw right
	var el_cmd: float = inp.pitch + (0.0 if P.fbw else inp.trim * 0.35); var ail_cmd: float = inp.roll; var rud_cmd: float = inp.yaw
	if P.fbw:
		# Fly-by-wire. The stick asks for g, not for a surface angle: hands off holds the flight path, full back gives the plane's
		# g limit or its highest safe angle, whichever comes first. The computer works out the elevator for that.
		var qS: float = maxf(qd, 0.5 * RHO0 * P.vmin * P.vmin) * P.S * sp_lift
		var ry := 2 * (q[0] * q[1] + q[3] * q[2]); var uy := 1 - 2 * (q[0] * q[0] + q[2] * q[2])
		var cos_bank := uy / sqrt(ry * ry + uy * uy) if uy > 0 else 1.0; var cos_path := sqrt(maxf(0, 1 - pow(s.v[1] / V, 2))) if V > 5 else 1.0
		var n0 := cos_path * (minf(1 / maxf(cos_bank, 0.3), 1.19) if P.turnComp else 1.0)
		var a_lim: float = (P.protect * CLmax - CL0) / P.CLa; var a_low: float = -(0.6 * P.CLmaxClean + CL0) / P.CLa
		var a_trim := clampf((n0 * W / qS - CL0) / P.CLa, a_low, a_lim)
		var a_up := clampf((P.gmax * W / qS - CL0) / P.CLa, a_trim, a_lim); var a_dn := clampf((P.gmin * W / qS - CL0) / P.CLa, a_low, a_trim)
		var a_cmd := lerpf(a_trim, a_up, inp.pitch) if inp.pitch >= 0 else lerpf(a_trim, a_dn, -inp.pitch)
		var ease := 0.0
		if on_ground:
			var pitch_now := asin(clampf(2 * (q[3] * q[0] - q[1] * q[2]), -1, 1))
			ease = (clampf(-qr * 5, 0, 0.7) if s.wheels_down < 3 else 0.0) + minf(0, (0.06 - qr) * 8) + minf(0, ((P.tailStrike - 2) * DEG - pitch_now) * 8)
		if full_pull and s.g > P.gmax and inp.pitch > 0: a_cmd -= minf((s.g - P.gmax) * W / qS / P.CLa * 1.5, a_cmd - a_trim)      # never past the limit for long
		# the air also holds back a nose that turns. Without this share of elevator a full pull stopped at two thirds of the limit
		var turn: float = (((CL0 + P.CLa * a_cmd) * qS / W - n0) * 9.81 / maxf(V, P.vmin) * P.chord / (2 * maxf(V, P.vmin))) * P.Cmq * 0.9 if full_pull else 0.0
		el_cmd = lerpf(clampf(inp.pitch + ease, -1, 1), -(P.Cma * a_cmd + turn) / P.Cme, s.air_t)
		# roll: the stick asks for a roll rate
		s.pc += (inp.roll * P.pmax - s.pc) * minf(1, dt / P.rollLag)
		var p_cmd := s.pc; var p_air: float = P.Cla / -P.Clp * 2 * maxf(V, P.vmin) / P.span
		var q_ref: float = 0.5 * RHO0 * pow(1.25 * P.vsLand0, 2)
		ail_cmd = clampf(p_cmd / p_air + 1.5 * (p_cmd - pr) / P.pmax * minf(1, q_ref / maxf(qd, 1)), -1, 1)
		rud_cmd = clampf(inp.yaw + s.air_t * clampf(2 * beta, -0.4, 0.4), -1, 1)   # keeps the turn tidy
	s.el = approach(s.el, clampf(el_cmd, -1, 1), dt * 7)
	s.ail = approach(s.ail, clampf(ail_cmd, -1, 1), dt * 7)
	s.rud = approach(s.rud, clampf(rud_cmd, -1, 1), dt * 7)

	# ---- turning forces ----
	var Vs: float = maxf(V, P.vmin)
	var qt := 0.5 * rho * (V * V + pow(s.thr * 14, 2)) if P.kind == "prop" else qd   # the tail feels the propeller's wind
	var aC := clampf(alpha, -0.7, 0.7)
	var wroll: float = wd[3] if (wd != null and wd.size() > 3) else 0.0
	var M: float = qd * P.S * P.chord * (P.Cm0 + P.Cma * aC + P.Cmq * qr * P.chord / (2 * Vs)) + qt * P.S * P.chord * P.Cme * s.el * (1 - 0.6 * H[2])
	var Lr: float = qd * P.S * P.span * (P.Cla * s.ail * (1 - 0.6 * sig) + P.Clp * (pr - wroll) * P.span / (2 * Vs) + P.Clb * beta - 0.06 * CL * (H[0] - H[1]))
	var Nn: float = qd * P.S * P.span * (P.Cnb * beta + P.Cnr * rr * P.span / (2 * Vs) + P.Cna * s.ail) + qt * P.S * P.span * P.Cnd * s.rud * (1 - 0.7 * H[2]) - qd * P.S * P.span * 0.004 * (H[0] - H[1])
	var tq := PackedFloat64Array([M + ch_x, -Nn + ch_y, -Lr])

	# the cobra: the pilot switches the angle limit off and pulls
	if P.cobra > 0:
		if inp.get("cobra", 0):
			inp.cobra = 0
			if s.cobra <= 0 and s.wheels_down == 0: s.cobra = 1e-6; s.a_was = alpha; s.a0 = alpha
		if s.cobra > 0:
			s.cobra += dt
			var c := s.cobra; var want_a := _cobra_at(s, P, c); var rate := (_cobra_at(s, P, c + 0.01) - _cobra_at(s, P, c - 0.01)) / 0.02; var a1 := (alpha - s.a_was) / dt; s.a_was = alpha
			tq[0] = P.Ix * clampf(40 * (want_a - alpha) + 11 * (rate - a1), -9, 9); tq[1] = P.Iy * (-5 * s.w[1] - (3 * beta if alpha < 1 else 0.0)); tq[2] = P.Iz * (-5 * s.w[2]); s.pc = 0
			if c > 1.35 + 0.35 + 1.9 + 0.25 or s.wheels_down > 0 or on_ground: s.cobra = 0

	var F := rot(q, Fb)
	F[1] -= W

	# ---- ground ----
	var down := 0
	# the front wheel: the hand wheel turns it all the way when you crawl, faster than that only the pedals are left
	var speed := sqrt(s.v[0] * s.v[0] + s.v[1] * s.v[1] + s.v[2] * s.v[2])
	var to: float = inp.yaw * nose_angle(P, speed) if s.on[0] else 0.0
	s.nose = s.nose + clampf(to - s.nose, -48 * dt, 48 * dt)
	var brake := clampf(maxf(inp.get("brake", 0.0), inp.get("pedal", 0.0)), 0, 1)
	if s.gear > 0.95:
		for i in P.wheels.size():
			var wh: Dictionary = P.wheels[i]; var leg: PackedFloat64Array = s.legs[i]; var whr := v3(wh.r); var rw := rot(q, whr); var px := s.p[0] + rw[0]; var pz := s.p[2] + rw[2]
			var gy0: float = env.height(px, pz) + env.rough(px, pz)      # no runway is perfectly smooth
			var pen := gy0 - (s.p[1] + rw[1])                  # how far the fully stretched wheel would be below the ground
			var vp := rot(q, cross(s.w, whr)); vp[0] += s.v[0]; vp[1] += s.v[1]; vp[2] += s.v[2]
			if pen > 0:
				if env.is_water(px, pz): s.crashed = "You went into the water"; return
				# legs are built for about 3 m/s and hold well past that
				var hit := -vp[1]; var hurt: float = P.crashVz * 1.25; var brk: float = P.crashVz * (2.6 if wh.steer else 2.05)
				if not s.on[i] and s.air_t > 0.2:
					if hit > brk: s.crashed = "Landed too hard: " + str(roundi(hit * 197 / 10) * 10) + " feet a minute"; return
					if hit > hurt:
						var kk := 0.18 + 0.5 * (hit - hurt) / (brk - hurt); s.dmg[3] = minf(1, s.dmg[3] + kk * 0.6); var side_i := 0 if wh.r[0] < 0 else 1; s.dmg[side_i] = minf(1, s.dmg[side_i] + kk * 0.5); s.hard = hit
				if pen > wh.S + wh.t0 * 6 + 1.5: s.crashed = "You hit the ground"; return
			# leg and tyre in four small steps: x = how far the leg is pressed in, d = how far the tyre is squashed
			var Fs := 0.0; var Nw := 0.0; var d := 0.0; var hs := dt / 4
			for k in 4:
				d = pen - vp[1] * hs * (k + 1) - leg[0]
				var n: float = maxf(0, wh.Kt * d - 0.10 * wh.Kt / 60 * (vp[1] + leg[1])) if d > 0 else 0.0
				var gas: float = wh.load * leg[0] / wh.x0 if wh.steel else minf(wh.F0 * pow(wh.H / maxf(wh.H - leg[0], wh.H * 0.05), 1.25), 14 * wh.load)
				var ff: float = maxf(0, gas + wh.c1 * leg[1] + (wh.c2 if leg[1] > 0 else -wh.c3) * leg[1] * leg[1])      # oil resists more on the way out
				leg[1] += (n - ff) / wh.mu * hs; leg[0] += leg[1] * hs
				if leg[0] < 0: leg[0] = 0; leg[1] = maxf(0, leg[1])
				var Fk := ff
				if leg[0] > wh.S: leg[0] = wh.S; leg[1] = minf(0, leg[1]); Fk = maxf(ff, n)
				if leg[0] <= 0 and n <= 0: Fk = 0
				Fs += Fk / 4; Nw += n / 4
			s.comp[i] = leg[0] + maxf(0, minf(d, wh.t0 * 3)) - wh.rest; s.sq[i] = maxf(0, minf(d, wh.t0 * 3))
			var was := s.on[i]; s.on[i] = 1 if Nw > 0 else 0
			if Nw <= 0:
				leg[2] *= 1 - 0.12 * dt; s.skid[i] = 0
				s.legs[i] = leg
				continue
			if not was and s.air_t > 0.25: s.touch = maxf(s.touch, 0.3 - vp[1])
			var Fn := Fs
			# which way this wheel rolls; the nose wheel steers with the rudder, less at speed
			var st := s.nose * DEG if wh.steer else 0.0
			var fw := rot(q, PackedFloat64Array([sin(st), 0, -cos(st)])); fw[1] = 0
			var fl := sqrt(fw[0] * fw[0] + fw[2] * fw[2])
			var Fw := PackedFloat64Array([0, Fn, 0]); s.skid[i] = 0
			if fl > 0.2:
				fw[0] /= fl; fw[2] /= fl
				var rt := PackedFloat64Array([-fw[2], 0, fw[0]]); var hard: bool = env.paved(px, pz)
				var grip: float = (env.grip if env.grip > 0 else (0.62 if env.wet else 1.0)) if hard else 1.0
				var vf := dot3(vp, fw); var side := absf(dot3(vp, rt))
				var slip := vf - leg[2]                         # a wheel that is not turning yet scrubs until it is up to speed
				if absf(slip) > 1.5:
					var Fx := 0.7 * grip * Nw * signf(slip); leg[2] += clampf(Fx / wh.meq * dt, -absf(slip), absf(slip)); Fw[0] -= fw[0] * Fx; Fw[2] -= fw[2] * Fx; s.skid[i] = minf(1, absf(slip) / 45) * minf(1.4, Nw / wh.load)
				else: leg[2] = vf
				s.skid[i] = maxf(s.skid[i], smooth(3, 9, side) * 0.7)
				var mu: float = (0.02 if hard else 0.07) + (brake * 0.5 * grip if wh.brake else 0.0)
				var Ff := -clampf(vf * (9 + (60 * brake if wh.brake else 0.0)) * wh.share * m, -mu * Fn, mu * Fn)
				var ms: float = minf(0.85 * grip, P.sideGrip); var Fr := -clampf(dot3(vp, rt) * 24 * wh.share * m, -ms * Fn, ms * Fn)      # sideways a tyre slides before it can tip the plane over
				Fw[0] += fw[0] * Ff + rt[0] * Fr; Fw[2] += fw[2] * Ff + rt[2] * Fr
			s.legs[i] = leg
			F[0] += Fw[0]; F[1] += Fw[1]; F[2] += Fw[2]
			var tt := rot_inv(q, cross(rw, Fw)); tq[0] += tt[0]; tq[1] += tt[1]; tq[2] += tt[2]
			down += 1
	else:
		for i in 3: s.on[i] = 0; s.skid[i] = 0
	# ---- the body itself touching the ground ----
	# A light touch scrapes, a hard knock breaks. What counts is how fast that spot moves into the ground.
	var all: int = P.hull.size(); s.scrape = 0; s.belly = false; s.wet = 0
	for i in all + 1:
		var h := v3(P.hull[i] if i < all else P.tailSkid); var rw2 := rot(q, h); var px2 := s.p[0] + rw2[0]; var pz2 := s.p[2] + rw2[2]; var gy: float = env.height(px2, pz2); var pen2 := gy - (s.p[1] + rw2[1])
		if pen2 <= 0: continue
		if env.is_water(px2, pz2):
			# A wing tip that only skims the water does not end the flight: the wing rips through it. The water drags at that tip, so the
			# plane swings round towards it, and pushes it up a little. Too deep, too hard or too slow, and it is over.
			# (His wish no. 97. This is not in the browser game; everything else here is the browser game's flight model line by line.)
			var vt := rot(q, cross(s.w, h)); vt[0] += s.v[0]; vt[1] += s.v[1]; vt[2] += s.v[2]; var spw := sqrt(vt[0] * vt[0] + vt[2] * vt[2]); var sink := -vt[1]
			var most_deep: float = maxf(1.1, P.span * 0.035)      # a long wing may go in further before the water wins
			if not (i == 1 or i == 2) or pen2 > most_deep or sink > 7.0 or spw < 12.0: s.crashed = "You went into the water"; return
			var mew: float = 1 / (1 / m + h[0] * h[0] / P.Iz + h[2] * h[2] / P.Ix); var deep := clampf(pen2 / 0.6, 0.05, 1.0); var area: float = minf(pen2, most_deep) * maxf(0.5, 0.45 * P.S / P.span)
			var drag := minf(0.5 * 1000.0 * spw * spw * 0.12 * area, mew * spw * 0.35) * deep; var lift_w := mew * (30.0 * pen2 + 4.0 * maxf(0.0, sink))
			var Fw3 := PackedFloat64Array([-vt[0] / spw * drag, lift_w, -vt[2] / spw * drag]); F[0] += Fw3[0]; F[1] += Fw3[1]; F[2] += Fw3[2]
			var t3 := rot_inv(q, cross(rw2, Fw3)); tq[0] += t3[0]; tq[1] += t3[1]; tq[2] += t3[2]
			var side := 1 if i == 1 else 0; s.dmg[side] = minf(1, s.dmg[side] + (dt * 0.02 * spw / 50.0 if s.dmg[side] < 0.35 else 0.0))
			s.wet = 2 if i == 1 else 1; s.wet_v = spw; s.wet_at = PackedFloat64Array([px2, gy, pz2]); continue
		var vp2 := rot(q, cross(s.w, h)); vp2[0] += s.v[0]; vp2[1] += s.v[1]; vp2[2] += s.v[2]
		var nx: float = (env.height(px2 - 1.5, pz2) - env.height(px2 + 1.5, pz2)) / 3; var nz: float = (env.height(px2, pz2 - 1.5) - env.height(px2, pz2 + 1.5)) / 3; var nl := sqrt(nx * nx + 1 + nz * nz); nx /= nl; nz /= nl; var ny := 1 / nl
		var into := -(vp2[0] * nx + vp2[1] * ny + vp2[2] * nz); var along := sqrt(maxf(0, dot3(vp2, vp2) - into * into)); var wing := i == 1 or i == 2; var pod := i > 5 and i < all; var tail := i == all or i == 3
		var most := 13.0 if wing else (9.0 if pod else (11.0 if tail else (8.0 if i == 4 else 9.0)))
		if into > most or pen2 > (4.0 if wing else 2.6) or (i == 4 and along > 12):
			s.crashed = "You turned over" if i == 4 else ("You landed too hard with the wheels up" if (s.gear < 0.95 and into < 10 and env.paved(px2, pz2) and not wing) else "You hit the ground"); return
		var part := (1 if i == 1 else 0) if wing else (2 if tail else 3); var knock := clampf((into - most * 0.5) / most, 0, 1); var rubk := dt * along * (0.00025 if wing else 0.0006) if along > 4 else 0.0
		s.dmg[part] = minf(1, s.dmg[part] + (rubk if s.dmg[part] < 0.35 else 0.0) + (knock * 0.3 if (s.air_t > 0 or not s.felt) else 0.0)); s.felt = knock > 0
		if along > 2: s.scrape = maxf(s.scrape, along); s.at = PackedFloat64Array([px2, gy, pz2]); s.rub = part
		if not wing and not tail: s.belly = s.belly or s.gear < 0.95
		# it carries as much weight as it can at that distance from the middle
		var me: float = 1 / (1 / m + h[0] * h[0] / P.Iz + h[2] * h[2] / P.Ix); var Fn2 := maxf(0, me * (420 * minf(pen2, 0.5) + 20 * into)); var mu2 := 0.12 if wing else (0.34 if env.paved(px2, pz2) else 0.45)
		var Fw2 := PackedFloat64Array([-clampf(vp2[0] * 2 * me, -mu2 * Fn2, mu2 * Fn2), Fn2, -clampf(vp2[2] * 2 * me, -mu2 * Fn2, mu2 * Fn2)])
		F[0] += Fw2[0]; F[1] += Fw2[1]; F[2] += Fw2[2]
		var t2 := rot_inv(q, cross(rw2, Fw2)); tq[0] += t2[0]; tq[1] += t2[1]; tq[2] += t2[2]

	# ---- move ----
	s.v[0] += F[0] / m * dt; s.v[1] += F[1] / m * dt; s.v[2] += F[2] / m * dt
	if brake > 0.9 and down > 1 and pull < 2.6 * m and sqrt(s.v[0] * s.v[0] + s.v[2] * s.v[2]) < 0.05: s.v[0] *= 0.1; s.v[2] *= 0.1      # locked wheels stick to the ground
	s.p[0] += s.v[0] * dt; s.p[1] += s.v[1] * dt; s.p[2] += s.v[2] * dt

	var w := s.w; var Iw := PackedFloat64Array([P.Ix * w[0], P.Iy * w[1], P.Iz * w[2]]); var gyv := cross(w, Iw)
	w[0] += (tq[0] - gyv[0]) / P.Ix * dt - 0.04 * w[0] * dt
	w[1] += (tq[1] - gyv[1]) / P.Iy * dt - 0.04 * w[1] * dt
	w[2] += (tq[2] - gyv[2]) / P.Iz * dt - 0.04 * w[2] * dt
	s.w = w
	var x := q[0]; var y := q[1]; var z := q[2]; var qw := q[3]; var hh := 0.5 * dt
	q[0] = x + hh * (qw * w[0] + y * w[2] - z * w[1])
	q[1] = y + hh * (qw * w[1] + z * w[0] - x * w[2])
	q[2] = z + hh * (qw * w[2] + x * w[1] - y * w[0])
	q[3] = qw - hh * (x * w[0] + y * w[1] + z * w[2])
	var ql := sqrt(q[0] * q[0] + q[1] * q[1] + q[2] * q[2] + q[3] * q[3]); q[0] /= ql; q[1] /= ql; q[2] /= ql; q[3] /= ql
	s.q = q

	# what a person inside feels: the push on the body, without gravity (body axes, m/s2)
	var a := rot_inv(q, PackedFloat64Array([F[0] / m, F[1] / m + GRAV, F[2] / m])); var kf := minf(1, dt * 60)
	for i in 3: s.feel[i] += (a[i] - s.feel[i]) * kf
	s.alpha = alpha; s.beta = beta; s.ias = V * sqrt(rho / RHO0); s.mach = mach; s.wheels_down = down
	s.stall = sig if (down == 0 and V > 5) else 0.0; s.alpha_k = CLc / CLmax; s.g = lift / W

static func _cobra_at(s: State, P: Dictionary, c: float) -> float:
	var top: float = P.cobra * DEG; var end := 7 * DEG
	if c < 1.35: return lerpf(s.a0, top, smooth(0, 1.35, c))
	if c < 1.35 + 0.35: return top
	return lerpf(top, end, smooth(1.35 + 0.35, 1.35 + 0.35 + 1.9, c))

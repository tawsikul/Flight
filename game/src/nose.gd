extends RefCounted
## Concorde's nose: bent down 12.5 degrees the pilots can see the runway over it, and 5 degrees is for take-off and taxiing. Fast, it is straight, with a second windscreen, the
## visor, pushed up in front of the real one. By itself it does what the crews did. And the An-225, whose whole nose swings up so you can walk in over the ramp.
const Yard := preload("res://src/yard.gd"); const World := preload("res://src/world.gd")
const SAYS := ["by itself", "up", "visor down", "5\u00b0", "12.5\u00b0"]
var m; var mode := 0; var bow_up := false; var bow := 0.0; var mine := {}; var pals := {}; var id := ""
# the hold: with the nose open you can walk up the ramp and in. Counted from the plane's middle: right, ahead, height
var hold := Yard.Floor.new([[-2.8, 2.8, -13.0, 28.85, -2.80, -2.80], [-2.55, 2.55, 28.8, 36.62, -2.80, -5.98]], [[1.75, 3.4, -7.9, 4.0], [-3.4, -1.75, -7.9, 4.0], [-1.25, 1.25, -3.4, -0.2], [-1.25, 1.25, -7.2, -4.0], [-1.25, 1.25, -11.0, -7.8]])
func reset() -> void: bow = 0.0; bow_up = false
## o: {droop, visor, ..}. By what the plane does the nose knows where to go. set_: 0 by itself, 1 up, 2 visor down, 3 five degrees, 4 all down
static func at(o: Dictionary, V: float, gear: bool, air: bool, dt: float, set_ := 0) -> void:
	if not o.has("droop"): o.droop = 0.4; o.visor = 1.0; o.fast = false; o.up = 0.0
	if V > 60: o.fast = o.fast or air
	if not air and V < 5: o.fast = false
	var w: float = [0.0, 0.0, 0.0, 0.4, 1.0][set_] if set_ else ((1.0 if o.fast and V > 20 else 0.4) if not air else (1.0 if gear and V < 135 and o.up > 25 else (0.4 if V < 128 or gear else 0.0)))
	var v: float = (1.0 if set_ > 1 else 0.0) if set_ else (1.0 if w > 0 or (air and V < 140) else 0.0); o.up = o.up + dt if air else 0.0
	if v == 1.0 or o.droop < 0.01: o.visor = move_toward(o.visor, v, dt / 5)
	if w == 0.0 or o.visor > 0.98: o.droop = move_toward(o.droop, w, dt / 9)
func step(dt: float) -> Dictionary:
	var P: Dictionary = m.P; var s = m.s; var v := Vector2(s.v[0], s.v[2]).length(); var down: bool = s.wheels_down > 0
	if id != P.id: id = P.id; mine = {}; bow = 0.0; bow_up = false; mode = 0
	if P.get("cargo", false):
		if bow_up and not (down and v < 0.6): bow_up = false
		bow = clampf(bow + (dt if bow_up and s.crashed == "" and down and v < 0.4 else -dt * 1.5) / 24, 0, 1); return {"bow": bow}
	if P.get("reheat", 0) and P.kind == "airliner": at(mine, Vector3(s.v[0], s.v[1], s.v[2]).length(), s.gear > 0.5, not down, dt, mode); return {"nose": mine.droop, "visor": mine.visor}
	return {}
func pal(k: String, V: float, gear: float, air: bool, dt: float) -> Dictionary:
	if not pals.has(k): pals[k] = {}
	at(pals[k], V, gear > 0.5, air, dt); return {"nose": pals[k].droop, "visor": pals[k].visor}
func _place() -> bool:
	if not m.P.get("cargo", false) or bow < 0.97 or m.s.wheels_down == 0: return false
	var f: Vector3 = m.model.basis * Vector3(0, 0, -1); hold.x = m.model.position.x; hold.y = m.model.position.y; hold.z = m.model.position.z; hold.h = atan2(f.x, -f.z); return true
func floor_at(X: float, Z: float, Y: float):
	if not _place(): return null
	var q: Vector2 = hold.loc(X, Z); var best = null
	for p in hold.plates:
		if q.x >= p[0] and q.x <= p[1] and q.y >= p[2] and q.y <= p[3]:
			var g: float = hold.y + p[4] + (p[5] - p[4]) * (q.y - p[2]) / (p[3] - p[2])
			if g <= Y + 0.5 and (best == null or g > best): best = g
	return best
## inside the hold its walls and the loads stop you, and nothing else does
func shut(X: float, Z: float, Y: float, r: float):
	if not _place(): return null
	var q: Vector2 = hold.loc(X, Z)
	if q.y > 36.9 or q.y < -14 or absf(q.x) > 3.6 or Y < hold.y - 6.6 or Y > hold.y + 1.5: return null
	if q.y > 36.0: return null if absf(q.x) < 2.55 else null
	if floor_at(X, Z, Y) == null and floor_at(X, Z, Y + 0.3) == null: return null if q.y > 28.8 else true
	if q.y < 28.8 and (absf(q.x) > 2.8 - r or q.y < -13 + r): return true
	for p in hold.solids: if q.x > p[0] - r and q.x < p[1] + r and q.y > p[2] - r and q.y < p[3] + r: return true
	return false
func tap() -> void:
	if m.P.get("cargo", false): bow_up = not bow_up; m.hud_t = 0.0; return
	var L := []
	for q in [["By itself", "It knows when"], ["Nose up, visor up", "For flying fast"], ["Visor down", "To see better"], ["Nose 5\u00b0", "Taxi and take-off"], ["Nose 12.5\u00b0", "Landing"]]: var i := L.size(); L.append([q[0], q[1], mode == i, func() -> void: mode = i; m.hud_t = 0.0])
	m.H.open_menu("bNose", L)
func hud() -> void:
	var P: Dictionary = m.P; var s = m.s; var cargo: bool = P.get("cargo", false); var v: bool = (mine.has("droop") or (cargo and s.wheels_down > 0 and Vector2(s.v[0], s.v[2]).length() < 0.5)) and m.screen == "fly" and not m.ride.on and not m.crew.on
	m.H.b.bNose.visible = v
	if v: m.H.txt("tNose", ("close it" if bow_up else "open it") if cargo else (SAYS[mode] if mode else ("12.5\u00b0 down" if mine.droop > 0.98 else ("%s\u00b0 down" % snappedf(mine.droop * 12.5, 0.1) if mine.droop > 0.02 else ("up, visor down" if mine.visor > 0.5 else "up")))))

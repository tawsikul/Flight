extends RefCounted
## The cameras (cameras.js): the same ones, in the same places, with the same names and groups as the browser game.
## Not here yet: the two cameras you fly yourself (Free, Drone).
const World = preload("res://src/world.gd")
const CAMS := {
	"captain": {"name": "Captain", "seat": 0}, "first": {"name": "First officer", "seat": 1}, "third": {"name": "Back seat", "seat": 2}, "fourth": {"name": "Back seat", "seat": 3}, "instr": {"name": "Instruments", "seat": 0, "part": 0}, "levers": {"name": "Levers", "seat": 0, "part": 1}, "chase": {"name": "Chase", "orbit": 1},
	"locked": {"name": "Locked", "orbit": 1, "rigid": 1, "az": 0.0, "el": 17.0, "d": 1.0}, "side": {"name": "Side", "orbit": 1, "az": 90.0, "el": 7.0, "d": 0.95}, "scenic": {"name": "Scenic", "orbit": 1, "az": 138.0, "el": 11.0, "d": 0.9},
	"scenictop": {"name": "Scenic top", "orbit": 1, "az": 52.0, "el": 44.0, "d": 1.0}, "circle": {"name": "Circling", "orbit": 1, "az": 20.0, "el": 14.0, "d": 1.05, "spin": 9.0},
	"back": {"name": "Look back", "mount": 1}, "w_both": {"name": "Me and my friend", "watch": "both"}, "w_zoom": {"name": "Zoom on the friend", "watch": "zoom"}, "w_spot": {"name": "Spotter", "world": 1, "watch": 1, "as": "spotter"}, "w_fly": {"name": "Fly-by", "world": 1, "watch": 1, "as": "flyby"}, "w_side": {"name": "Beside the friend", "orbit": 1, "az": 138.0, "el": 9.0, "d": 0.85, "spin": 4.0, "watch": 1}, "w_chase": {"name": "Behind the friend", "orbit": 1, "az": 0.0, "el": 12.0, "d": 1.05, "watch": 1},
	"tail": {"name": "Tail", "mount": 1}, "belly": {"name": "Belly", "mount": 1}, "lwing": {"name": "Left wing", "mount": 1}, "rwing": {"name": "Right wing", "mount": 1}, "tip": {"name": "Wing tip", "mount": 1}, "wheels": {"name": "Wheels", "mount": 1}, "engine": {"name": "Engine", "mount": 1}, "front": {"name": "Front", "mount": 1},
	"tower": {"name": "Tower", "world": 1}, "spotter": {"name": "Spotter", "world": 1}, "flyby": {"name": "Fly-by", "world": 1}, "topdown": {"name": "Top down", "down": 1.7, "noseUp": 1}, "overhead": {"name": "Overhead", "down": 9.0},
	"movie": {"name": "Movie"}, "walk": {"name": "On foot", "walk": 1}}
const GROUPS := [["Cockpit", ["captain", "first", "third", "fourth", "instr", "levers"]], ["Outside", ["chase", "locked", "side", "scenic", "scenictop", "circle"]], ["On the plane", ["back", "tail", "belly", "lwing", "rwing", "tip", "wheels", "engine", "front"]], ["World", ["tower", "spotter", "flyby", "topdown", "overhead"]], ["Movie", ["movie"]], ["Friend", ["w_both", "w_zoom", "w_spot", "w_fly", "w_side", "w_chase"]]]
# Cameras bolted to each plane: right, up, back from its balance point in metres, then which way they point (degrees right of straight ahead, degrees up)
const MOUNT := {
	"b2": {"back": [0, 1.9, 1.0, 180, -12], "tail": [0, 3.6, 7.5, 0, -14], "belly": [0, -1.7, 4.5, 0, 0], "lwing": [-3.0, 1.9, 2.4, -58, -12], "rwing": [3.0, 2.1, -2.6, 118, -14], "tip": [-25.0, 1.9, 7.8, 62, -6], "wheels": [0, -1.5, -5.0, 180, 0], "engine": [-3.4, 2.4, -3.4, -165, -18], "front": [2.6, 2.3, -11.5, -164, -12]},
	"c172": {"back": [0.35, 0.8, 2.0, 180, -7], "tail": [0, 1.75, 4.2, 0, -9], "belly": [0, -0.84, 3.7, 0, 3], "lwing": [-0.95, 0.12, 2.3, -44, 9], "rwing": [0.85, 0.75, -1.9, 132, 0], "tip": [-5.7, 1.7, 1.7, 62, -14], "wheels": [-2.7, -0.5, -2.3, 151, -7], "engine": [1.9, 0.55, -3.9, -133, -11], "front": [0.9, 0.95, -4.2, -166, -10]},
	"su35": {"back": [0, 1.45, 2.2, 180, -9], "tail": [0, 3.3, 7.2, 0, -12], "belly": [0, -1.75, 7.6, 0, 0], "lwing": [-1.3, 2.05, 2.8, -46, -17], "rwing": [1.5, 2.2, -4.0, 130, -16], "tip": [-7.6, 1.3, 4.6, 56, -9], "wheels": [0, -1.75, -4.0, 180, 0], "engine": [4.8, 1.8, 17.2, -25, -8], "front": [1.7, 2.1, -13.6, -164, -8]},
	"mig29": {"back": [0, 1.25, 1.9, 180, -9], "tail": [0, 2.7, 4.2, 0, -12], "belly": [0, -1.35, 5.4, 0, 0], "lwing": [-1.2, 1.75, 2.6, -46, -17], "rwing": [1.3, 1.9, -2.6, 130, -16], "tip": [-6.0, 1.2, 3.4, 56, -9], "wheels": [0, -1.25, -2.4, 180, 0], "engine": [3.8, 1.5, 13.6, -25, -8], "front": [1.5, 1.7, -10.9, -164, -8]},
	"f16": {"back": [1.15, 1.35, 2.5, 172, -10], "tail": [0, 3.2, 3.1, 0, -13], "belly": [0, -1.2, 5.0, 0, 1], "lwing": [-1.4, 1.7, 4.4, -38, -15], "rwing": [1.05, 1.75, -3.0, 130, -16], "tip": [-5.1, 1.1, 2.7, 56, -9], "wheels": [0, -1.1, -2.7, 180, 0], "engine": [3.2, 1.4, 12.5, -25, -9], "front": [1.3, 1.5, -8.9, -164, -8]},
	"f22": {"back": [0, 1.3, 2.4, 180, -9], "tail": [0, 3.0, 4.6, 0, -12], "belly": [0, -1.25, 6.6, 0, 0], "lwing": [-1.3, 1.75, 1.9, -46, -17], "rwing": [1.4, 1.9, -3.6, 128, -16], "tip": [-7.1, 1.2, 4.2, 56, -9], "wheels": [0, -1.4, -3.6, 180, 0], "engine": [4.2, 1.6, 15.5, -24, -8], "front": [1.4, 1.8, -11.4, -165, -8]},
	"f35": {"back": [0, 1.75, 1.4, 180, -11], "tail": [0, 2.35, 4.7, 0, -11], "belly": [0, -1.45, 4.9, 0, 0], "lwing": [-1.15, 1.75, 2.2, -44, -17], "rwing": [1.25, 1.95, -4.0, 128, -16], "tip": [-5.6, 1.3, 3.1, 56, -9], "wheels": [0, -1.45, -3.8, 180, 0], "engine": [3.6, 1.5, 13, -25, -9], "front": [1.4, 1.6, -10.6, -164, -7]},
	"b789": {"back": [1.7, 5.0, 13, 180, -5], "tail": [0, 10.6, 25.6, 0, -12], "belly": [0, -3.0, 17.5, 0, -2], "lwing": [-3.4, 1.5, 11, -48, -7], "rwing": [3.4, 1.6, -13, 136, -8], "tip": [-28.6, 4.0, 13.4, 60, -7], "wheels": [0, -3.8, -8.5, 180, -1], "engine": [-4.4, 0.2, -18.5, -152, -8], "front": [7, 3.2, -39, -154, -7]},
	"a225": {"back": [0, 6.2, 18, 180, -5], "tail": [0, 13.5, 36, 0, -10], "belly": [0, -5.1, 19, 0, 2], "lwing": [-4.2, 7.2, 13, -50, -10], "rwing": [4.4, 7.4, -9, 128, -11], "tip": [-42.6, 2.6, 17.2, 58, -4], "wheels": [0, -4.6, -13, 180, 1], "engine": [-6.2, 1.2, -19, -132, -6], "front": [10, 4.6, -52, -154, -7]},
	"conc": {"back": [1.5, 3.6, 6.5, 180, -8], "tail": [0, 9.3, 21.0, 0, -11], "belly": [0, -2.0, 13.5, 0, -1], "lwing": [-2.0, 2.4, 9.5, -44, -9], "rwing": [2.2, 2.7, -12.5, 142, -11], "tip": [-14.2, 1.6, 14.4, 56, -7], "wheels": [0, -2.6, -9.5, 180, 0], "engine": [-9.6, 0.7, -5.5, -158, -7], "front": [4.2, 2.6, -38.5, -160, -5]},
	"sr71": {"back": [0, 2.1, 1.6, 180, -9], "tail": [0, 4.6, 8.6, 0, -13], "belly": [0, -1.75, 9.5, 0, 1], "lwing": [-1.5, 2.1, 5.5, -40, -13], "rwing": [2.2, 2.6, -6.5, 138, -14], "tip": [-9.6, 1.3, 7.6, 58, -8], "wheels": [0, -1.6, -6.2, 180, 0], "engine": [-6.6, 1.0, -7.5, -160, -7], "front": [2.6, 1.7, -23.5, -166, -5]},
	"a359": {"back": [1.8, 5.0, 13.5, 180, -5], "tail": [0, 10.4, 27.6, 0, -11], "belly": [0, -3.2, 19.5, 0, -2], "lwing": [-3.5, 1.4, 12, -48, -6], "rwing": [3.5, 1.4, -14.5, 136, -7], "tip": [-31.2, 4.7, 14.6, 60, -7], "wheels": [0, -4.0, -9, 180, -2], "engine": [-4.6, 0, -20, -152, -9], "front": [7, 3.2, -42, -154, -7]},
	"b77w": {"back": [1.8, 4.8, 16.5, 180, -5], "tail": [0, 10.8, 31, 0, -11], "belly": [0, -3.6, 22.5, 0, -3], "lwing": [-3.6, 1.3, 13.5, -48, -6], "rwing": [3.6, 1.3, -15.5, 136, -7], "tip": [-30.4, 4.2, 15, 58, -7], "wheels": [0, -4.3, -9.5, 180, -2], "engine": [-4.4, 0, -21, -152, -9], "front": [7, 3.2, -45, -154, -7]},
	"a388": {"back": [2.3, 6.3, 16, 180, -5], "tail": [0, 14.2, 30.2, 0, -13], "belly": [0, -4.4, 21, 0, -3], "lwing": [-4.2, 3.0, 16.5, -48, -9], "rwing": [4.2, 3.0, -15, 134, -10], "tip": [-38.6, 4.4, 21, 56, -7], "wheels": [0, -5.4, -10, 180, -2], "engine": [-7.5, 0.3, -21, -146, -8], "front": [8, 4.6, -43, -154, -8]}}
const TOWERS := [{"across": 452.0, "along": -190.0, "h": 58.0}, {"across": 104.0, "along": -330.0, "h": 16.0}]      # beside the runway, metres

# where everybody sits, in metres from the captain's eyes: right, up, back, and their names; and where the close looks point: right, up (radians), zoom
const SEATS := {"c172": [["Pilot", 0, 0, 0], ["Co-pilot", 0.42, 0, 0], ["Back seat left", 0, 0, 0.76], ["Back seat right", 0.42, 0, 0.76]], "a388": [["Captain", 0, 0, 0], ["First officer", 1.12, 0, 0], ["Observer", 0.56, 0.12, 1.05]], "b77w": [["Captain", 0, 0, 0], ["First officer", 1.14, 0, 0], ["Observer", 0.57, 0.12, 1.05]], "conc": [["Captain", 0, 0, 0], ["First officer", 1.04, 0, 0], ["Flight engineer", 0.84, 0, 1.35]], "b2": [["Pilot", 0, 0, 0], ["Mission commander", 1.32, 0, 0]]}
const SAME := {"a359": "a388", "b789": "b77w", "a225": "conc"}
const PART := {"c172": [[0.1, -0.42, 1.5], [0.42, -0.72, 1.7]], "f16": [[0, -0.62, 1.45], [-0.92, -0.86, 1.25]], "f22": [[0, -0.55, 1.35], [-0.8, -0.95, 1.4]], "f35": [[0, -0.5, 1.35], [-0.85, -0.85, 1.4]], "a388": [[0.06, -0.6, 1.5], [0.95, -0.95, 1.4]], "a359": [[0.06, -0.6, 1.5], [0.95, -0.95, 1.4]], "b77w": [[0.1, -0.44, 1.5], [0.85, -0.72, 1.4]], "b2": [[0, -0.58, 1.35], [-0.72, -0.98, 1.4]], "sr71": [[0, -0.56, 1.35], [-0.72, -0.98, 1.4]], "mig29": [[0, -0.56, 1.35], [-0.72, -0.98, 1.4]], "su35": [[0, -0.56, 1.35], [-0.72, -0.98, 1.4]], "b789": [[0.1, -0.42, 1.5], [0.80, -0.80, 1.4]], "a225": [[0.1, -0.50, 1.4], [0.86, -0.80, 1.4]], "conc": [[0.1, -0.50, 1.4], [0.86, -0.80, 1.4]]}
var plane := "c172"
const TIGHT := {"f16": [0.27, 0.06, 0.40], "f22": [0.33, 0.06, 0.42], "f35": [0.32, 0.05, 0.42], "sr71": [0.27, 0.06, 0.40], "mig29": [0.27, 0.06, 0.40], "su35": [0.27, 0.06, 0.40]}      # with a friend aboard, the friend squeezes in behind the pilot's shoulder
var crowd := false
func seats() -> Array:
	var L: Array = SEATS.get(SAME.get(plane, plane), [["Pilot", 0, 0, 0]])
	return L + [["Squeezed in"] + TIGHT[plane]] if crowd and TIGHT.has(plane) else L
var watching := false      # the camera is locked on a friend
func fits(k: String) -> bool: return (watching or not CAMS[k].has("watch")) and int(CAMS[k].get("seat", 0)) < seats().size()
var id := "chase"; var cur := "chase"; var fresh := true; var zoom := 1.0; var t := 0.0
var cam_dir := Vector3(0, 0, -1); var off := Vector3.ZERO; var spot := Vector3.ZERO; var spot_set = false; var spot_t := 0.0; var auto := 62.0
var film_left := 0.0; var film_seen: Array = []
var head := Transform3D.IDENTITY      # in the captain's seat: how the eyes are turned and shifted, in the plane's own axes
var look := Vector2.ZERO          # x: turned (yaw), y: tilted, as the game keeps them (y is minus the browser game's pitch)
var dist_k := 1.0                 # tests: nearer or further

func name_of(k: String) -> String: return seats()[CAMS[k].seat][0] if CAMS[k].has("seat") and not CAMS[k].has("part") and fits(k) else CAMS[k].name
func all() -> Array:
	var out := []
	for g in GROUPS: out.append_array((g[1] as Array).filter(fits))
	return out
func peek(d: int) -> String:
	var a := all(); return name_of(a[(a.find(id) + d + a.size()) % a.size()])
func step(d: int) -> void:
	var a := all(); pick(a[(a.find(id) + d + a.size()) % a.size()])
const SEAT_CAMS := ["captain", "first", "third", "fourth"]
func inside() -> bool: return CAMS[cur].has("seat")

func use(k: String) -> void:
	cur = k; fresh = true; spot_set = false; t = 0.0; look = Vector2.ZERO; zoom = 1.0
func pick(k: String) -> void:
	if not CAMS.has(k) or not fits(k): return
	id = k
	if k == "movie": film_left = 0.0; film_seen = []
	else: use(k)

static func _ground(x: float, z: float) -> float: return maxf(0.0, World.height(x, z))
static func _zoomed(f: float, z: float) -> float: return rad_to_deg(2 * atan(tan(deg_to_rad(f) / 2) / z))
func _nearest(p: Vector3) -> Array:
	var b := 0; var bd := 1e9
	for i in World.AIRPORTS.size():
		var a: Dictionary = World.AIRPORTS[i]; var d := Vector2(p.x - a.x, p.z - a.z).length()
		if d < bd: bd = d; b = i
	return [b, bd]
static func _at(a: Dictionary, across: float, along: float) -> Vector2: return Vector2(a.x + a.dx * along - a.dz * across, a.z + a.dz * along + a.dx * across)

## the movie camera: cuts between the best angles by itself
func _cut(s, p: Vector3) -> void:
	var far: float = _nearest(p)[1]; var agl := p.y - World.height(p.x, p.z); var sp := Vector3(s.v[0], s.v[1], s.v[2]).length(); var list := ["scenic", "side", "tail", "lwing", "rwing", "tip", "engine", "scenictop", "circle", "front"]
	if sp > 25: list.append_array(["flyby", "flyby", "flyby"])
	if s.gear > 0.9 and agl < 400: list.append_array(["wheels", "belly", "wheels"])
	if far < 5000: list.append_array(["tower", "spotter"])
	var pool := list.filter(func(k): return not film_seen.has(k)); var k: String = pool[randi() % pool.size()]; film_seen.append(k); film_seen = film_seen.slice(-5); film_left = 9.0 if k == "flyby" else 6 + randf() * 3; use(k)

func update(dt: float, cam: Camera3D, s, P: Dictionary, p: Vector3, eye: Vector3) -> void:
	if id == "movie":
		film_left -= dt
		if film_left <= 0: _cut(s, p)
	t += dt; var qp := Quaternion(s.q[0], s.q[1], s.q[2], s.q[3]); var c: Dictionary = CAMS[cur]; var yaw := look.x; var pitch := -look.y
	var D: float = (0.75 * (P.span + P.length) + 2) / zoom / dist_k; cam.near = 0.6
	if c.has("walk"): fresh = false; return      # on foot: the walker places the camera
	if c.has("orbit"): _orbit(c, dt, cam, s, P, p, qp, D, yaw, pitch); cam.fov = 62
	elif c.has("world"): _standing(dt, cam, s, P, p, yaw, pitch)
	elif c.has("down"):
		var h: float = (D * c.down) if c.has("noseUp") else maxf(500.0 / zoom, D * c.down); var f := qp * Vector3(0, 0, -1)
		if Vector2(f.x, f.z).length() > 0.2:
			var d := Vector3(f.x, 0, f.z).normalized(); cam_dir = d if fresh else cam_dir.lerp(d, 1 - exp(-dt * 6))
		var up := (Vector3(cam_dir.x, 0, cam_dir.z).normalized() if c.has("noseUp") else Vector3(0, 0, -1)).rotated(Vector3.UP, yaw)
		cam.look_at_from_position(p + Vector3(0, h, 0), p, up); cam.fov = 50
	elif c.has("mount"):
		var m: Array = MOUNT.get(P.id, MOUNT.c172)[cur]; cam.near = 0.3
		cam.global_transform = Transform3D(Basis(qp) * Basis.from_euler(Vector3(clampf(deg_to_rad(m[4]) + pitch, -1.5, 1.5), -deg_to_rad(m[3]) - yaw, 0), EULER_ORDER_YXZ), p + qp * Vector3(m[0], m[1], m[2])); cam.fov = _zoomed(62, zoom)
	elif c.has("watch"): _watch(c, dt, cam, P, p, yaw, pitch)
	else:      # the captain's seat
		cam.near = 0.06; cam.fov = _zoomed(62, zoom); var st: Array = seats()[int(c.seat)] if int(c.seat) < seats().size() else seats()[0]; var by := 0.0; var bp := -0.1
		if c.has("part"): var q: Array = PART.get(plane, PART.c172)[c.part]; by = q[0]; bp = q[1]; cam.fov = _zoomed(62, zoom * q[2])
		head = Transform3D(Basis.from_euler(Vector3(clampf(pitch * 0.9 + bp, -1.45, 1.35), -(yaw + by), 0), EULER_ORDER_YXZ), Vector3(st[1], st[2], st[3]))
		cam.global_transform = Transform3D(Basis(qp) * head.basis, p + qp * (eye + head.origin))
	fresh = false

## locked on a friend: mine = my own plane, set by main.gd before update(); p and P are the friend's
var mine := Vector3.ZERO; var mine_size := 12.0; var hand := 0.0
func _watch(c: Dictionary, dt: float, cam: Camera3D, P: Dictionary, p: Vector3, yaw: float, pitch: float) -> void:
	var to := p - mine; var far := maxf(to.length(), 1.0); to /= far; if absf(to.y) > 0.97: to = Vector3(to.x + 0.25, to.y, to.z).normalized()
	cam_dir = to if fresh else cam_dir.slerp(to, 1 - exp(-dt * 7)).normalized(); var side := cam_dir.cross(Vector3.UP).normalized(); var size: float = maxf(P.span, P.length); var D := mine_size * 1.5 / dist_k
	if c.watch == "both":      # over my shoulder: my plane big in front, the friend in the middle
		var at := mine - cam_dir.rotated(Vector3.UP, -yaw) * D / zoom + Vector3(0, D * (0.30 - pitch * 0.7), 0) + side * D * 0.16; at.y = maxf(at.y, _ground(at.x, at.z) + 1.5)
		cam.look_at_from_position(at, mine.lerp(p, clampf(far / 1500.0, 0.55, 1.0)) if yaw == 0 and pitch == 0 else mine, Vector3.UP); cam.fov = 58; return
	var eye := mine + Vector3(0, mine_size * 0.45, 0) + cam_dir * mine_size * 0.7; eye.y = maxf(eye.y, _ground(eye.x, eye.z) + 1.7); aim_at(dt, cam, eye, p, size, yaw, pitch)
## a long lens held by hand: points at a plane, keeps it about a third of the picture wide, breathes a little
func aim_at(dt: float, cam: Camera3D, eye: Vector3, p: Vector3, size: float, yaw: float, pitch: float) -> void:
	hand += dt; var want := clampf(rad_to_deg(2 * atan(size * 1.35 / maxf(1.0, eye.distance_to(p)))), 1.4, 60.0); auto = want if fresh else auto + (want - auto) * (1 - exp(-dt * 2.2)); cam.look_at_from_position(eye, p, Vector3.UP if absf((p - eye).normalized().y) < 0.995 else Vector3.RIGHT); cam.fov = _zoomed(auto, zoom)
	var k := deg_to_rad(cam.fov) * 0.011; cam.rotate_object_local(Vector3.UP, k * (sin(hand * 1.7) + 0.6 * sin(hand * 4.1 + 1.0)) - yaw); cam.rotate_object_local(Vector3.RIGHT, k * (sin(hand * 1.3 + 2.0) + 0.5 * sin(hand * 5.3)) + pitch)

## outside, following the plane
func _orbit(c: Dictionary, dt: float, cam: Camera3D, s, P: Dictionary, p: Vector3, qp: Quaternion, D: float, yaw: float, pitch: float) -> void:
	var v := Vector3(s.v[0], s.v[1], s.v[2]); var sp := v.length(); var f := qp * Vector3(0, 0, -1); var near := 1 - exp(-dt * 9); var want: Vector3
	if c.has("rigid"):
		var az: float = -(deg_to_rad(c.az) + yaw); var el := clampf(deg_to_rad(c.el) - pitch * 0.9, -1.2, 1.45); var E: float = D * c.d
		want = Vector3(sin(az) * cos(el), sin(el), cos(az) * cos(el)) * E; off = want if fresh else off.lerp(want, near)
		var w := qp * off; var lift := _ground(p.x + w.x, p.z + w.z) + 1.5 - p.y
		if w.y < lift: w.y = lift
		cam.look_at_from_position(p + w, p + qp * Vector3(0, P.length * 0.05, 0), qp * Vector3.UP); return
	# follow where the plane is going; the horizon stays level so you can read the bank
	var dir := (v / sp).lerp(f, 0.35) if sp > 18 else f
	dir.y = clampf(dir.y, -0.8, 0.8); dir = dir.normalized(); cam_dir = dir if fresh else cam_dir.lerp(dir, 1 - exp(-dt * 3.5)).normalized()
	var E2 := D * (1 + 0.16 * clampf((sp - 60) / 240.0, 0, 1)); var aim: Vector3
	if cur == "chase":
		var d2 := cam_dir.rotated(Vector3.UP, -yaw); var h := clampf(0.32 + pitch * -0.9, -0.2, 1.4)      # dragging swings the camera around the plane
		want = Vector3(-d2.x * E2, -d2.y * E2 + E2 * h, -d2.z * E2); aim = p + d2 * D * 1.3 + Vector3(0, D * 0.19, 0)
		# while you look around, the view settles on the plane itself: little by little, never in one jump
		var m := clampf(Vector2(yaw, pitch).length() / 0.6, 0, 1); aim = aim.lerp(p, m * m * (3 - 2 * m))
	else:
		var flat := Vector3(cam_dir.x, 0, cam_dir.z).normalized().rotated(Vector3.UP, -(deg_to_rad(c.az) + deg_to_rad(c.get("spin", 0.0)) * t + yaw)); var el2 := clampf(deg_to_rad(c.el) - pitch * 0.9, -0.3, 1.5)
		want = Vector3(-flat.x * cos(el2), sin(el2), -flat.z * cos(el2)) * (E2 * c.d); aim = p + Vector3(0, P.length * 0.03, 0)
	# the camera hangs on the plane itself; only its angle and distance ease in, so speed cannot shake it
	want.y = maxf(want.y, _ground(p.x + want.x, p.z + want.z) + 1.5 - p.y)
	off = want if fresh else off.lerp(want, near)
	cam.look_at_from_position(p + off, aim, Vector3.UP)

## standing still in the world, turning and zooming to follow the plane
func _standing(dt: float, cam: Camera3D, s, P: Dictionary, p: Vector3, yaw: float, pitch: float) -> void:
	var kind: String = CAMS[cur].get("as", cur); var v := Vector3(s.v[0], s.v[1], s.v[2]); var sp := v.length(); var size: float = maxf(P.span, P.length); var nr := _nearest(p); var ai: int = nr[0]; var far: float = nr[1]; var a: Dictionary = World.AIRPORTS[ai]; spot_t += dt
	var ahead := func(secs: float, side: float, h) -> void:
		var L := maxf(40.0, sp * secs); var f := Quaternion(s.q[0], s.q[1], s.q[2], s.q[3]) * Vector3(0, 0, -1); var hd := (v / sp) if sp > 5 else Vector3(f.x, 0, f.z)
		spot = Vector3(p.x + hd.x * L - hd.z * side, 0, p.z + hd.z * L + hd.x * side); var g := _ground(spot.x, spot.z); spot.y = (g + 2) if h == null else maxf(g + 3, p.y + hd.y * L + h); spot_set = true; spot_t = 0.0
	if kind == "tower":
		var T: Dictionary = TOWERS[ai] if (ai < TOWERS.size() and not a.has("real")) else TOWERS[1]; var xz := _at(a, T.across, T.along); spot = Vector3(xz.x, a.elev + T.h, xz.y)
	elif kind == "spotter" and far < 6500:
		var along: float = (p.x - a.x) * a.dx + (p.z - a.z) * a.dz; var same: bool = spot_set is int and spot_set == ai + 1; var end = null if (absf(along) < a.len * 0.12 and same) else (signf(along) if along != 0 else 1.0)
		if end != null or not same:
			var xz := _at(a, -(a.wid / 2 + 45), (end if end != null else 1.0) * (a.len / 2 - minf(450, a.len * 0.25))); spot = Vector3(xz.x, _ground(xz.x, xz.y) + 2, xz.y)
		spot_set = ai + 1
	elif kind == "spotter":
		var d := spot.distance_to(p); var past: bool = (p.x - spot.x) * v.x + (p.z - spot.z) * v.z > 0
		if not (spot_set is bool and spot_set) or (past and d > maxf(1200, sp * 9)): ahead.call(12.0, 260.0, null)
	else:
		var d := spot.distance_to(p); var past: bool = (p - spot).dot(v) > 0
		if (spot_set is bool and not spot_set) or (past and d > maxf(size * 3, sp * 3.6)) or d > maxf(400, sp * 9):
			var side := (-1.0 if randf() < 0.5 else 1.0) * (size * 0.75 + 7 + randf() * size * 0.5); ahead.call(3.4, side, (randf() - 0.35) * size * 0.45); fresh = true
	cam.look_at_from_position(spot, p, Vector3.UP)
	if yaw != 0 or pitch != 0: cam.global_rotate(Vector3.UP, -yaw); cam.rotate_object_local(Vector3.RIGHT, pitch)
	var target := clampf(rad_to_deg(2 * atan(size * (1.5 if kind == "flyby" else 1.15) / maxf(1.0, spot.distance_to(p)))), 24.0 if kind == "flyby" else 1.6, 62)
	auto = target if fresh else auto + (target - auto) * (1 - exp(-dt * 3)); cam.fov = _zoomed(auto, zoom)

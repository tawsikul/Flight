extends RefCounted
## Building blocks (solids.js): boxes, tubes, plates and curved sheets, joined into one mesh per kind of surface, so a whole building is a few draws.
## Can be used on a helper thread: it only fills lists; mesh() makes the real things afterwards.
const Airport := preload("res://src/airport.gd")
# how rough, how much metal, which picture lies on it (number in Airport.SURF), turned by a quarter?
const STD := {"body": [0.45, 0.05, 0, 0], "matt": [0.88, 0.0, 0, 0], "steel": [0.32, 0.75, 0, 0], "rubber": [0.95, 0.0, 0, 0], "black": [0.12, 0.3, 0, 0], "conc": [0.80, 0.0, 1, 0], "pave": [0.86, 0.0, 2, 0], "brick": [0.90, 0.0, 3, 0], "stone": [0.55, 0.0, 4, 0], "plaster": [0.92, 0.0, 5, 0],
	"corr": [0.46, 0.35, 6, 0], "corrH": [0.46, 0.35, 6, 1], "shutter": [0.50, 0.45, 7, 0], "terra": [0.22, 0.0, 8, 0], "slab": [0.66, 0.0, 9, 0], "oak": [0.50, 0.0, 10, 0], "oakH": [0.50, 0.0, 10, 1], "tiles": [0.88, 0.0, 12, 0], "tilesH": [0.88, 0.0, 12, 1], "tar": [0.82, 0.0, 13, 0], "panel": [0.34, 0.30, 15, 0],
	"seam": [0.38, 0.45, 16, 0], "seamH": [0.38, 0.45, 16, 1], "chequer": [0.45, 0.8, 17, 0], "paver": [0.86, 0.0, 18, 0], "felt": [0.92, 0.0, 19, 0], "slate": [0.80, 0.0, 21, 0]}
const ROOM := ["wall", "cloth", "carpet", "tile", "wood", "gloss", "lamp", "slabs", "slats", "mould", "brickw"]      # what is inside a lit room; one material, every corner carries the number of its kind
var hall := false; var mixed := false      # mixed: outdoor things with rooms in them (a jet bridge)
class Lot:
	var P := PackedVector3Array(); var N := PackedVector3Array(); var C := PackedColorArray(); var X := PackedVector2Array(); var I := PackedInt32Array()
var B := {}; var at: Array[Transform3D] = [Transform3D.IDENTITY]; var one := ""      # one: everything into this kind (glass)
static var cols := {}

func _init(all := "") -> void: one = all
static func _col(c: int) -> Color:
	if not cols.has(c): cols[c] = Color.hex((c << 8) | 255).srgb_to_linear()
	return cols[c]
func _lot(k: String) -> Lot:
	var b := one if one != "" else ("shell" if STD.has(k) else ("hall" if (hall or mixed) and ROOM.has(k) else k))
	if not B.has(b): B[b] = Lot.new()
	return B[b]
static func _xf(x: float, y: float, z: float, r) -> Transform3D:
	return Transform3D(Basis.IDENTITY if r == null else Basis.from_euler(Vector3(r[0], r[1], r[2]), EULER_ORDER_XYZ), Vector3(x, y, z))
func push(x := 0.0, y := 0.0, z := 0.0, r = null): at.append(at[at.size() - 1] * _xf(x, y, z, r)); return self
func pop(): at.pop_back(); return self
static func _rm(k: String) -> Vector2:
	var q = STD.get(k)
	if q == null and ROOM.has(k): return Vector2(ROOM.find(k), 0)
	return Vector2(0.5, 0) if q == null else Vector2(q[0], q[1] + 2.0 * q[3] + 4.0 * q[2])
## P, N: places and the way they face; I: triangles that run anticlockwise seen from the front (turned round here for this engine)
func _add(k: String, c: int, T: Transform3D, P: PackedVector3Array, N: PackedVector3Array, I: PackedInt32Array):
	if hall and k in ["steel", "black", "rubber"]: k = "gloss"      # indoors one material does it all
	var b := _lot(k); var o := b.P.size(); var W: Transform3D = at[at.size() - 1] * T; var nb := W.basis.inverse().transposed(); var cc := _col(c); var x := _rm(k)
	for i in P.size(): b.P.append(W * P[i]); b.N.append((nb * N[i]).normalized()); b.C.append(cc); b.X.append(x)
	for i in range(0, I.size(), 3): b.I.append(o + I[i]); b.I.append(o + I[i + 2]); b.I.append(o + I[i + 1])
	return self
const FACE := [[Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0)], [Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)], [Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1)], [Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)], [Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)], [Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0)]]
func box(k: String, c: int, w: float, h: float, d: float, x: float, y: float, z: float, r = null):
	if hall and k in ["steel", "black", "rubber"]: k = "gloss"
	var b := _lot(k); var W: Transform3D = at[at.size() - 1] * _xf(x, y, z, r); var H := Vector3(w, h, d) * 0.5; var cc := _col(c); var xx := _rm(k)
	for f in FACE:
		var o := b.P.size(); var n: Vector3 = (W.basis * f[0]).normalized(); var m: Vector3 = f[0] * H; var u: Vector3 = f[1] * H; var v: Vector3 = f[2] * H
		b.P.append(W * (m - u - v)); b.P.append(W * (m + u - v)); b.P.append(W * (m + u + v)); b.P.append(W * (m - u + v))
		for i in 4: b.N.append(n); b.C.append(cc); b.X.append(xx)
		b.I.append(o); b.I.append(o + 2); b.I.append(o + 1); b.I.append(o); b.I.append(o + 3); b.I.append(o + 2)
	return self
## a box with soft edges, for seats and cushions
func soft(k: String, c: int, w: float, h: float, d: float, x: float, y: float, z: float, r = null, e := 0.03):
	if not hall: return box(k, c, w, h, d, x, y, z, r)
	var H := Vector3(w, h, d) * 0.5; e = minf(e, minf(H.x, minf(H.y, H.z))); var P := PackedVector3Array(); var N := PackedVector3Array(); var I := PackedInt32Array(); var S := [-1.0, -0.82, 0.82, 1.0]
	for f in FACE:
		var o := P.size()
		for j in 4:
			for i in 4:
				var q: Vector3 = f[0] + f[1] * S[i] + f[2] * S[j]; var b := Vector3.ZERO; var n := Vector3.ZERO
				for a in 3: b[a] = signf(q[a]) * (H[a] - e); n[a] = signf(q[a]) if absf(q[a]) > 0.99 else 0.0
				n = n.normalized(); P.append(b + n * e); N.append(n)
		for j in 3:
			for i in 3: var a := o + j * 4 + i; I.append_array(PackedInt32Array([a, a + 1, a + 5, a, a + 5, a + 4]))
	return _add(k, c, _xf(x, y, z, r), P, N, I)
## r1: at the top, r2: at the bottom
func _pipe(k: String, c: int, r1: float, r2: float, h: float, T: Transform3D, n: int, ends: bool):
	var P := PackedVector3Array(); var N := PackedVector3Array(); var I := PackedInt32Array(); var sl := (r2 - r1) / maxf(h, 1e-6)
	for i in n + 1:
		var a := TAU * i / n; var s := sin(a); var q := cos(a); var nn := Vector3(s, sl, q).normalized(); P.append(Vector3(s * r2, -h / 2, q * r2)); P.append(Vector3(s * r1, h / 2, q * r1)); N.append(nn); N.append(nn)
		if i < n: var o := i * 2; I.append_array(PackedInt32Array([o, o + 2, o + 3, o, o + 3, o + 1]))
	if ends:
		for e in [[r1, 1.0], [r2, -1.0]]:
			if e[0] < 0.001: continue
			var o := P.size(); P.append(Vector3(0, e[1] * h / 2, 0)); N.append(Vector3(0, e[1], 0))
			for i in n + 1: var a := TAU * i / n; P.append(Vector3(sin(a) * e[0], e[1] * h / 2, cos(a) * e[0])); N.append(Vector3(0, e[1], 0))
			for i in n:
				if e[1] > 0: I.append_array(PackedInt32Array([o, o + 1 + i, o + 2 + i]))
				else: I.append_array(PackedInt32Array([o, o + 2 + i, o + 1 + i]))
	return _add(k, c, T, P, N, I)
func tube(k: String, c: int, r1: float, r2: float, h: float, x: float, y: float, z: float, r = null, n := 14): return _pipe(k, c, r1, r2, h, _xf(x, y, z, r), n, true)
## a round bar from one place to another
func bar(k: String, c: int, p: Vector3, q: Vector3, r1: float, r2 := -1.0, n := 8):
	var d := q - p; var l := maxf(d.length(), 1e-6); var u := d / l; var b := Basis(Quaternion(Vector3.UP, u)) if u.y > -0.9999 else Basis(Vector3.RIGHT, PI); return _pipe(k, c, r1 if r2 < 0 else r2, r1, l, Transform3D(b, (p + q) / 2), n, false)
func ball(k: String, c: int, r: float, x: float, y: float, z: float, sy := 1.0):
	return sheet(k, c, 10, 6, func(u: float, v: float) -> Vector3: var a := u * TAU; var e := (0.5 - v) * PI * 0.998; return Vector3(x - cos(a) * cos(e) * r, y + sin(e) * r * sy, z + sin(a) * cos(e) * r) , false, true)
func quad(k: String, c: int, a: Vector3, b: Vector3, d: Vector3, e: Vector3):
	var n := (b - a).cross(d - a)
	if n.length_squared() < 1e-12: n = (d - a).cross(e - a)
	n = n.normalized(); return _add(k, c, Transform3D.IDENTITY, PackedVector3Array([a, b, d, e]), PackedVector3Array([n, n, n, n]), PackedInt32Array([0, 1, 2, 0, 2, 3]))
## a curved sheet: f(u, v) gives a place, u and v from 0 to 1; seen from the side where u to v turns anticlockwise. The light follows the curve
func sheet(k: String, c: int, nu: int, nv: int, f: Callable, _both := false, flip := false):
	var P := PackedVector3Array(); var N := PackedVector3Array(); var I := PackedInt32Array(); var e := 1e-3
	for j in nv + 1:
		for i in nu + 1:
			var u := float(i) / nu; var v := float(j) / nv; var x: Vector3 = f.call(minf(1, u + e), v) - f.call(maxf(0, u - e), v); var y: Vector3 = f.call(u, minf(1, v + e)) - f.call(u, maxf(0, v - e)); P.append(f.call(u, v)); var n := x.cross(y).normalized(); N.append(-n if flip else n)
	for j in nv:
		for i in nu:
			var a := j * (nu + 1) + i; var b := a + 1; var d := a + nu + 1
			I.append_array(PackedInt32Array([a, d + 1, b, a, d, d + 1]) if flip else PackedInt32Array([a, b, d + 1, a, d + 1, d]))
	return _add(k, c, Transform3D.IDENTITY, P, N, I)
## an outline in z and y ([[z, y], ...], anticlockwise seen from +x), drawn out from x0 to x1, ends closed
func drawn(k: String, c: int, L: Array, x0: float, x1: float):
	var n := L.size(); var P := PackedVector3Array(); var N := PackedVector3Array(); var I := PackedInt32Array()
	for i in n:
		var a: Array = L[i]; var b: Array = L[(i + 1) % n]; var dz: float = b[0] - a[0]; var dy: float = b[1] - a[1]; var l := maxf(Vector2(dz, dy).length(), 1e-6); var q := Vector3(0, dz / l, -dy / l); var o := P.size()
		P.append_array(PackedVector3Array([Vector3(x0, a[1], a[0]), Vector3(x0, b[1], b[0]), Vector3(x1, b[1], b[0]), Vector3(x1, a[1], a[0])])); N.append_array(PackedVector3Array([q, q, q, q])); I.append_array(PackedInt32Array([o, o + 1, o + 2, o, o + 2, o + 3]))
	var pts := PackedVector2Array()
	for a in L: pts.append(Vector2(a[0], a[1]))
	var T := Geometry2D.triangulate_polygon(pts)
	for e in [[x0, -1.0], [x1, 1.0]]:
		var o := P.size()
		for a in L: P.append(Vector3(e[0], a[1], a[0])); N.append(Vector3(e[1], 0, 0))
		for i in range(0, T.size(), 3): I.append_array(PackedInt32Array([o + T[i], o + T[i + 1], o + T[i + 2]]))
	return _add(k, c, Transform3D.IDENTITY, P, N, I)
func corners() -> int:
	var n := 0
	for b in B.values(): n += (b as Lot).P.size()
	return n
## the finished meshes: kind -> ArrayMesh (on the main thread)
func meshes() -> Dictionary:
	var out := {}
	for k in B:
		var b: Lot = B[k]
		if b.I.is_empty(): continue
		var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = b.P; a[Mesh.ARRAY_NORMAL] = b.N; a[Mesh.ARRAY_COLOR] = b.C; a[Mesh.ARRAY_TEX_UV2] = b.X; a[Mesh.ARRAY_INDEX] = b.I; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); out[k] = m
	return out

extends RefCounted
const KEEP := {"kind": 1, "tunnel": 1, "bridge": 1, "rail": 1, "link": 1, "height": 1, "min_height": 1, "hide_3d": 1}
## Map drawings (OpenStreetMap, packed as vector tiles): parse() in earthwork.js. Gives {layer name: [{type, props, rings}]};
## every ring is a flat list x, y, x, y... in parts of the square (0..1), with "closed" kept beside it in `shut`.
static func parse(b: PackedByteArray, want: Array = []) -> Dictionary:
	var out := {}; var p := [0]; var n := b.size()
	var vi := func() -> int:
		var r := 0; var sh := 0
		while true:
			var c := b[p[0]]; p[0] += 1; r |= (c & 127) << sh; sh += 7
			if c & 128 == 0: break
		return r
	var skip := func(w: int) -> void:
		if w == 0: vi.call()
		elif w == 1: p[0] += 8
		elif w == 2: var k: int = vi.call(); p[0] += k
		elif w == 5: p[0] += 4
	while p[0] < n:
		var t: int = vi.call()
		if t != 26: skip.call(t & 7); continue
		var ln: int = vi.call(); var end: int = ln + p[0]; var L := {"name": "", "keys": [], "vals": [], "ext": 4096.0, "f": []}; var at: int = p[0]; var k := 0
		while p[0] < end:
			k = vi.call()
			if k == 10: var m: int = vi.call(); L.name = b.slice(p[0], p[0] + m).get_string_from_utf8(); p[0] += m
			else: skip.call(k & 7)
		if not want.is_empty() and not want.has(L.name): p[0] = end; continue
		p[0] = at
		while p[0] < end:
			k = vi.call()
			if k == 18: var m: int = vi.call(); L.f.append([p[0], p[0] + m]); p[0] += m
			elif k == 26: var m: int = vi.call(); L.keys.append(b.slice(p[0], p[0] + m).get_string_from_utf8()); p[0] += m
			elif k == 40: L.ext = float(vi.call())
			elif k == 34:
				var m: int = vi.call(); var e: int = m + p[0]; var v = null
				while p[0] < e:
					var q: int = vi.call(); var w := q >> 3
					if w == 1: var s: int = vi.call(); v = b.slice(p[0], p[0] + s).get_string_from_utf8(); p[0] += s
					elif w == 2: v = b.decode_float(p[0]); p[0] += 4
					elif w == 3: v = b.decode_double(p[0]); p[0] += 8
					elif w == 4 or w == 5: v = vi.call()
					elif w == 6: var z: int = vi.call(); v = -(z + 1) / 2 if z % 2 else z / 2
					elif w == 7: v = vi.call() != 0
					else: skip.call(q & 7)
				L.vals.append(v)
			else: skip.call(k & 7)
		p[0] = end; var F: Array = []; var ext: float = L.ext
		for fe in L.f:
			p[0] = fe[0]; var type := 0; var tg = null; var ge = null
			while p[0] < fe[1]:
				k = vi.call()
				if k == 24: type = vi.call()
				elif k == 18: var m: int = vi.call(); tg = [p[0], p[0] + m]; p[0] += m
				elif k == 34: var m: int = vi.call(); ge = [p[0], p[0] + m]; p[0] += m
				else: skip.call(k & 7)
			var props := {}
			if tg != null:
				p[0] = tg[0]
				while p[0] < tg[1]:
					var i: int = vi.call(); var j: int = vi.call()
					if KEEP.has(L.keys[i]): props[L.keys[i]] = L.vals[j]      # only what the game looks at: names and the rest would fill the memory
			var rings: Array = []; var cur := PackedFloat32Array(); var X := 0; var Y := 0; var has := false
			if ge != null:
				p[0] = ge[0]
				while p[0] < ge[1]:
					var c: int = vi.call(); var id := c & 7; var cnt := c >> 3
					if id == 7: continue
					for i in cnt:
						var dx: int = vi.call(); var dy: int = vi.call(); X += (dx >> 1) ^ -(dx & 1); Y += (dy >> 1) ^ -(dy & 1)
						if id == 1:
							if has: rings.append(cur)
							cur = PackedFloat32Array(); has = true
						cur.append(X / ext); cur.append(Y / ext)
				if has: rings.append(cur)
			F.append({"type": type, "props": props, "rings": rings})
		p[0] = end; out[L.name] = F
	return out

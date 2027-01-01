extends SceneTree
# What an airport of the real Earth is made of, in megabytes.
func size_of(v, depth := 0) -> float:
	if depth > 6: return 0.0
	if v is PackedFloat32Array or v is PackedInt32Array: return v.size() * 4.0
	if v is PackedFloat64Array or v is PackedVector2Array: return v.size() * 8.0
	if v is PackedByteArray: return v.size() * 1.0
	if v is PackedVector3Array: return v.size() * 12.0
	if v is PackedColorArray: return v.size() * 16.0
	if v is Array:
		var s: float = 16.0 * v.size()
		for e in v: s += size_of(e, depth + 1)
		return s
	if v is Dictionary:
		var s: float = 64.0 * v.size()
		for k in v: s += size_of(v[k], depth + 1)
		return s
	if v is Image: return (v as Image).get_data().size() * 1.0
	if v is ImageTexture: return (v as ImageTexture).get_width() * (v as ImageTexture).get_height() * 4.0 * 1.33
	if v is ViewportTexture: return (v as ViewportTexture).get_width() * (v as ViewportTexture).get_height() * 4.0
	if v is MeshInstance3D and (v as MeshInstance3D).mesh is ArrayMesh:
		var s := 0.0; var am: ArrayMesh = (v as MeshInstance3D).mesh
		for i in am.get_surface_count(): s += am.surface_get_array_len(i) * 40.0 + am.surface_get_array_index_len(i) * 4.0
		return s
	if v is Node:
		var s := 0.0
		for c in (v as Node).get_children(): s += size_of(c, depth + 1)
		return s
	if v is Object and v.get_script() != null:
		var s := 0.0
		for p in (v as Object).get_property_list():
			if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE: s += size_of((v as Object).get(p.name), depth + 1)
		return s
	return 8.0
func _init() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m)
	await create_timer(1.5).timeout
	var G = m.Globe; m.weather.choose("clear"); m.set_plane("b77w", false); m._show("fly"); await m.visit(G.code("VGHS"), false); await create_timer(2.0).timeout
	var port: Dictionary = m.globe.built.values()[0]; var L: Array = []
	for k in port: L.append([size_of(port[k]) / 1048576.0, k])
	L.sort_custom(func(a, b) -> bool: return a[0] > b[0])
	print("airport parts (MB): ", L.slice(0, 12).map(func(q): return "%s %.1f" % [q[1], q[0]]))
	print("book ", snappedf(size_of(G.open_book()) / 1048576.0, 0.1), " MB; lamps ", snappedf(size_of(m.world.lamps) / 1048576.0, 0.1), "; ways ", snappedf(size_of(m.ways) / 1048576.0, 0.1), "; earth dem ", snappedf(size_of(m.globe.E.dem) / 1048576.0, 0.1), " nodes ", snappedf(size_of(m.globe.E.nodes) / 1048576.0, 0.1), " draw ", snappedf(size_of(m.globe.E._draw) / 1048576.0, 0.1)); quit()

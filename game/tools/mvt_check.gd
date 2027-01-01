extends SceneTree
func _init() -> void:
	var Mvt = load("res://src/mvt.gd"); var b := FileAccess.get_file_as_bytes("/tmp/dac14.mvt"); var t0 := Time.get_ticks_msec(); var V: Dictionary = Mvt.parse(b, ["ocean", "water_polygons", "water_lines", "land", "sites", "streets", "street_polygons", "buildings", "bridges", "pier_polygons"])
	print("parsed ", b.size(), " bytes in ", Time.get_ticks_msec() - t0, " ms")
	for k in V:
		var kinds := {}
		for F in V[k]: var kd = F.props.get("kind", "?"); kinds[kd] = kinds.get(kd, 0) + 1
		print("  ", k, ": ", V[k].size(), " ", kinds)
	for F in V.get("streets", []):
		if F.props.get("kind") == "runway" or F.props.get("kind") == "taxiway": print("  ", F.props.kind, " type ", F.type, " first ring ", (F.rings[0] as PackedFloat32Array).size() / 2, " points from ", Vector2(F.rings[0][0], F.rings[0][1])); break
	quit(0)

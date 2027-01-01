extends SceneTree
const Pit := preload("res://src/pit.gd"); const Sys := preload("res://src/systems.gd"); const Knobs := preload("res://src/knobs.gd"); const Cdu := preload("res://src/cdu.gd")
func _init() -> void:
	await process_frame
	for id in ["c172", "f16", "f22", "f35", "a388", "a359", "b77w", "b789", "sr71", "conc", "mig29", "su35", "a225", "b2"]:
		var p := Pit.new(); root.add_child(p); p.setup(id); var f := FileAccess.open("/tmp/sw/%s.txt" % id, FileAccess.WRITE); var dead := 0
		for w in p.sw:
			var r := Sys.role(w, p.file == "a388"); var c := str(Cdu.key_of(str(w.label)))
			if r != "" or c == "": f.store_line("%-16s %-28s %s | %s | %s" % [r if r != "" else Knobs.job(w)[0], "" if r != "" else Knobs.job(w)[1], w.get("prop", ""), w.label, w.k])
			if r == "" and c == "" and Knobs.job(w)[0] == "lever": dead += 1
		print(id, " file ", p.file, ": ", p.sw.size(), " switches, no job: ", dead, " screens ", p.H.get("screens", []).map(func(q): return q.page), " parts ", p.parts.size()); p.free()
	quit()

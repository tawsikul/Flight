extends SceneTree
## a friend for pictures: joins sky=CODE and, with "asks", keeps asking to be led
func _init() -> void:
	var m = load("res://main.tscn").instantiate(); var code := ""
	for a in OS.get_cmdline_user_args(): if a.begins_with("sky="): code = a.substr(4)
	root.add_child(m); await create_timer(0.5).timeout; m.pilot = "Rafi"; m._set_plane("f16", "stand"); m._show("fly"); m.start(not "parked" in OS.get_cmdline_user_args()); m.net.join(code)
	for i in 400:
		await create_timer(1.0).timeout
		if "asks" in OS.get_cmdline_user_args() and not m.net.peers.is_empty() and m.meet.out == null: m.meet.request(m.net.peers.keys()[0], 1)
	quit()

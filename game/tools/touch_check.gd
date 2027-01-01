extends SceneTree
# Fingers: buttons never lose a tap or stay stuck, lists can be slid on, sticks are full at the edge of their ring, power and rudder do not mix by accident.
var m; var bad := 0
func touch(i: int, p: Vector2, down: bool) -> void: var e := InputEventScreenTouch.new(); e.index = i; e.position = p; e.pressed = down; Input.parse_input_event(e); await create_timer(0.1).timeout
func drag(i: int, a: Vector2, b: Vector2, n := 12) -> void:
	for k in n: var e := InputEventScreenDrag.new(); e.index = i; e.position = a.lerp(b, (k + 1.0) / n); e.relative = (b - a) / n; Input.parse_input_event(e); await process_frame
	await create_timer(0.1).timeout
func ok(what: String, v: bool, more = "") -> void: print("  ok   " if v else "  WRONG ", what, "  ", more); if not v: bad += 1
func mid(id: String) -> Vector2: return m.H.b[id].get_global_rect().get_center()
func _init() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await create_timer(0.5).timeout
	m.weather.choose("clear"); m.set_plane("b77w", false); m._show("fly"); m.start(false); m.arms.left = 0; await create_timer(1.0).timeout
	var H = m.H; var L = H.stL; var R = H.stR; var lh: Vector2 = L.global_position + L.size / 2; var rh: Vector2 = R.global_position + R.size / 2; var r: float = L.size.x / 2
	# buttons
	var p := mid("bPed"); await touch(0, p, true); ok("the brake pad brakes, no stick is called", m.foot > 0 and L.touch < 0); await drag(0, p, p + Vector2(0, -60)); ok("sliding up brakes harder", m.foot > 0.9, m.foot); await touch(0, p + Vector2(0, -60), false); ok("letting go outside it lets the brake go", m.foot == 0)
	var was: bool = m.parked; p = mid("bPark"); await touch(0, p, true); await drag(0, p, p + Vector2(20, 9)); await touch(0, p + Vector2(20, 9), false); ok("a tap with a moving thumb counts", m.parked != was)
	was = m.parked; await touch(0, p, true); await drag(0, p, p + Vector2(260, -200)); await touch(0, p + Vector2(260, -200), false); ok("dragging far away calls it off", m.parked == was); ok("and it is not stuck", H.b.bPark._touch < 0)
	await touch(0, p, true); H.b.bPark.visible = false; H.b.bPark.visible = true; await create_timer(0.05).timeout; await touch(0, p, false); ok("a row laid out anew does not lose the tap", m.parked != was)
	# three fingers at once
	await touch(0, lh, true); await touch(1, rh, true); was = m.parked; await touch(2, p, true); await touch(2, p, false); ok("a button works while both thumbs fly", m.parked != was and L.touch == 0 and R.touch == 1); await touch(0, lh, false); await touch(1, rh, false)
	# sliding on a list
	for q in [["bSpoil", "spoilers"], ["bFlap", "flaps"]]:
		m.inp[q[1]] = 0; p = mid(q[0]); await touch(0, p, true); await create_timer(0.1).timeout; ok(q[0] + ": the list opens under the thumb", H.menu.visible and H.menu_for == q[0]); await drag(0, p, p + Vector2(0, 70)); await touch(0, p + Vector2(0, 70), false); ok("two steps down chooses the third", int(m.inp[q[1]]) == 2 and not H.menu.visible, m.inp[q[1]])
		await touch(0, p, true); await create_timer(0.1).timeout; await drag(0, p, p + Vector2(0, -36)); await touch(0, p + Vector2(0, -36), false); ok("one step up again", int(m.inp[q[1]]) == 1, m.inp[q[1]])
		await touch(0, p, true); await create_timer(0.1).timeout; var it: Control = H.menu.get_node("V").get_child(0); var at := it.get_global_rect().get_center(); await drag(0, p, at); await touch(0, at, false); ok("sliding onto the list itself chooses what lies there", int(m.inp[q[1]]) == 0, m.inp[q[1]])
		await touch(0, p, true); await touch(0, p, false); ok("a short tap leaves it open", H.menu.visible); at = (H.menu.get_node("V").get_child(1) as Control).get_global_rect().get_center(); await create_timer(0.1).timeout; at = (H.menu.get_node("V").get_child(1) as Control).get_global_rect().get_center(); await touch(0, at, true); await touch(0, at, false); ok("and then you tap one", int(m.inp[q[1]]) == 1 and not H.menu.visible, m.inp[q[1]])
		await touch(0, p, true); await touch(0, p, false); await touch(0, p, true); await touch(0, p, false); ok("a second tap shuts it", not H.menu.visible); m.inp[q[1]] = 0
	# the right stick
	await touch(1, rh, true); await drag(1, rh, rh + Vector2(0, r)); await create_timer(0.35).timeout; ok("the edge of the ring is a full pull", m.inp.pitch > 0.985, m.inp.pitch); await drag(1, rh + Vector2(0, r), rh + Vector2(0, r * 0.3)); await create_timer(0.35).timeout; ok("a small pull is gentle", m.inp.pitch > 0.1 and m.inp.pitch < 0.25, m.inp.pitch); await touch(1, rh, false); await create_timer(0.3).timeout; ok("and it goes back to the middle", absf(m.inp.pitch) < 0.01)
	# the left one
	await touch(0, lh, true); var ring: Vector2 = L.ring; await drag(0, lh, lh + Vector2(14, -r)); ok("pushing up gives power, no rudder", m.inp.throttle > 0.35 and m.rud_touch == 0.0, [m.inp.throttle, m.rud_touch]); await drag(0, lh + Vector2(14, -r), lh + Vector2(14, -r * 3)); ok("on to full", m.inp.throttle == 1.0, m.inp.throttle); ok("the ring stays put", L.ring == ring); await touch(0, lh, false); ok("the power stays", m.inp.throttle == 1.0)
	await touch(0, lh, true); await drag(0, lh, lh + Vector2(r, 16)); ok("sideways is rudder, the power does not creep", m.rud_touch > 0.9 and m.inp.throttle == 1.0, [m.rud_touch, m.inp.throttle]); await touch(0, lh, false); ok("the rudder goes back", m.rud_touch == 0.0)
	m.inp.throttle = 0.3; await touch(0, lh, true); await drag(0, lh, lh + Vector2(0, r * 3)); ok("idle is a stop", m.inp.throttle == 0.0 and m.inp.rev == 0.0, m.inp.rev); await touch(0, lh, false); await touch(0, lh, true); await drag(0, lh, lh + Vector2(0, r * 1.5)); ok("pulling down once more gives reverse", m.inp.rev > 0.3 or m.s.v[2] * m.s.v[2] + m.s.v[0] * m.s.v[0] < 200, [m.inp.rev, m.lever.pull]); await touch(0, lh, false)
	# the camera
	var c := Vector2(600, 250); await touch(0, c, true); ok("a finger in the middle is the camera", L.touch < 0 and R.touch < 0 and m.look_touch == 0); await touch(1, rh, true); ok("and a stick still works beside it", R.touch == 1); await touch(0, c, false); await touch(1, rh, false); ok("all free again", L.touch < 0 and R.touch < 0 and m.look_touch < 0)
	print("wrong: ", bad); quit(0)

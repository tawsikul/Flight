extends SceneTree
# Fingers: a touch on the brake or on a button must never call a stick; the ring stays put while the thumb drags.
var m
func touch(i: int, p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new(); e.index = i; e.position = p; e.pressed = down; Input.parse_input_event(e)
func drag(i: int, p: Vector2, rel: Vector2) -> void:
	var e := InputEventScreenDrag.new(); e.index = i; e.position = p; e.relative = rel; Input.parse_input_event(e)
func _init() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m)
	await create_timer(0.5).timeout
	m.weather.choose("clear"); m.set_plane("b77w", false); m._show("fly"); m.start(false); await create_timer(1.0).timeout
	var H = m.H; var bad := 0; var L = H.stL; var home: Vector2 = L.global_position + L.size / 2
	# 1. the brake under the left stick
	var ped: Vector2 = H.b.bPed.get_global_rect().get_center(); touch(0, ped, true); await create_timer(0.2).timeout
	print("finger on Brake: stick taken ", L.touch >= 0, ", brake foot ", snappedf(m.foot, 0.01), ", near the stick ", L.near(ped)); if L.touch >= 0 or m.foot <= 0: bad += 1
	drag(0, ped + Vector2(0, -40), Vector2(0, -40)); await create_timer(0.2).timeout; print("  slid up 40: brake ", snappedf(m.foot, 0.01), " rudder ", snappedf(m.rud_touch, 0.01), " power ", snappedf(m.inp.throttle, 0.01)); if m.inp.throttle > 0 or m.rud_touch != 0: bad += 1
	touch(0, ped + Vector2(0, -40), false); await create_timer(0.2).timeout; print("  let go: brake ", snappedf(m.foot, 0.01)); if m.foot != 0: bad += 1
	# 2. the Spoilers button beside the stick
	var sp: Vector2 = H.b.bSpoil.get_global_rect().get_center(); var s0: int = m.inp.spoilers; touch(0, sp, true); await create_timer(0.1).timeout; var took: bool = L.touch >= 0; touch(0, sp, false); await create_timer(0.2).timeout
	print("finger on Spoilers: stick taken ", took, ", menu open ", H.menu.visible, " for ", H.menu_for, ", near the stick ", L.near(sp)); if took: bad += 1
	touch(1, Vector2(600, 300), true); await create_timer(0.1).timeout; touch(1, Vector2(600, 300), false); await create_timer(0.2).timeout
	# 3. the thumb on the stick, then a long drag up
	touch(0, home + Vector2(10, 5), true); await create_timer(0.1).timeout; var ring0: Vector2 = L.ring; var p := home + Vector2(10, 5)
	for i in 30: p += Vector2(0, -12); drag(0, p, Vector2(0, -12)); await process_frame
	print("thumb on the stick, dragged 360 up: taken ", L.touch >= 0, ", ring moved by ", (L.ring - ring0).length(), " (ring at ", L.ring, "), dot at ", L.knob, ", power ", snappedf(m.inp.throttle, 0.01)); if (L.ring - ring0).length() > 0.01 or m.inp.throttle <= 0.3: bad += 1
	for i in 10: p += Vector2(15, 0); drag(0, p, Vector2(15, 0)); await process_frame
	print("  then 150 right: rudder ", snappedf(m.rud_touch, 0.01), " ring still ", L.ring); touch(0, p, false); await create_timer(0.2).timeout; print("  let go: rudder ", m.rud_touch, " ring ", L.ring, " power kept ", snappedf(m.inp.throttle, 0.01)); if m.rud_touch != 0 or L.ring != Vector2.ZERO: bad += 1
	# 4. a finger on the open picture above the stick: the ring comes to it, but only as far as its corner goes
	var up := home + Vector2(30, -L.size.x * 1.6); touch(0, up, true); await create_timer(0.1).timeout
	print("finger on the open picture above the stick: taken ", L.touch >= 0, ", ring came to ", L.ring, " (most up ", -L.size.x * 1.15, ")"); if L.touch < 0 or L.ring.y < -L.size.x * 1.15 - 0.01: bad += 1
	touch(0, up, false); await create_timer(0.1).timeout
	var low := home + Vector2(0, L.size.x * 0.45); touch(0, low, true); await create_timer(0.1).timeout; print("finger at the stick's lower edge: taken ", L.touch >= 0, ", ring ", L.ring, " (never below home)"); if L.ring.y > 0.01: bad += 1
	touch(0, low, false); await create_timer(0.1).timeout
	# 5. far from both sticks: the camera, not a stick
	touch(0, Vector2(600, 250), true); await create_timer(0.1).timeout; print("finger in the middle: left stick ", L.touch >= 0, " right stick ", H.stR.touch >= 0, " camera finger ", m.look_touch); if L.touch >= 0 or H.stR.touch >= 0 or m.look_touch != 0: bad += 1
	touch(0, Vector2(600, 250), false)
	print("wrong: ", bad); quit(0)

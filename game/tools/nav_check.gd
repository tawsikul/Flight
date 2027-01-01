extends SceneTree
# The "Approach" start: out to one side on the autopilot. Tap APP and see whether it finds the runway, follows the two beams and,
# in an airliner, lands and stops on the middle line. Small planes and fighters must hand the stick back at 50 ft.
func _init() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m)
	await create_timer(0.5).timeout
	var bad := 0; Engine.time_scale = 8.0
	for id in ["b77w", "c172", "f22", "a388"]:
		m.weather.choose("clear"); m.set_plane(id, "far"); m._show("fly"); await create_timer(1.0).timeout
		var A: Dictionary = m.sys.ap; var q = m.nav.end(); var d0 = m.nav.dev()
		print(id, ": starts ", roundi(d0.t), " m out, ", roundi(d0.v), " m to the side, ", roundi(m.s.p[1] * 3.28084), " ft, ", roundi(m.s.ias * 1.943844), " kt, autopilot ", m.sys.ap_text(), ", to ", m.nav.long_name(), " runway ", q.name)
		m._tap("ap:mode:app"); m._tap("ap:mode:vnav"); var said := {}; var t := 0.0; var gs_at := -1.0; var worst_loc := 0.0; var worst_gs := 0.0; var touch_v := 0.0; var touch_at = null; var was_air := true; var end_why := ""
		while t < 900:
			await create_timer(0.5).timeout; t += 0.5; var d = m.nav.dev(); var key: String = m.sys.ap_text() + ("+nav" if A.nav else "") + ("+gs" if A.gs == "on" else "")
			if not said.has(key): said[key] = true; print("   ", snappedf(t, 0.5), " s: ", key, "  t ", roundi(d.t), " v ", roundi(d.v), " h ", roundi(d.h), " kt ", roundi(m.s.ias * 1.943844))
			if A.gs == "on":
				if gs_at < 0: gs_at = t
				m.inp.gear = 1; m.inp.flaps = m.P.flaps.size() - 1
				if m.P.kind == "airliner": m.inp.spoilers = 2
				if t - gs_at > 70 and d.h > 60: worst_loc = maxf(worst_loc, absf(d.loc)); worst_gs = maxf(worst_gs, absf(d.gs))
			if was_air and m.s.wheels_down > 0: was_air = false; touch_at = d; touch_v = m.s.v[1]
			if m.s.crashed != "": end_why = "CRASHED: " + m.s.crashed; break
			if not A.on: end_why = "autopilot off"; break
		var d = m.nav.dev(); var kt: float = Vector2(m.s.v[0], m.s.v[2]).length() * 1.943844
		print("  ", end_why, " after ", t, " s: ", roundi(d.h), " m up, ", roundi(d.t), " m before the runway, ", snappedf(d.v, 0.1), " m off the line, ", roundi(kt), " kt; worst on the beams: ", snappedf(worst_loc, 0.01), " deg side, ", snappedf(worst_gs, 0.01), " deg up/down")
		if m.P.kind == "airliner":
			if touch_at == null: bad += 1; print("  never touched down")
			else:
				print("  touched down ", roundi(-touch_at.t), " m into the runway, ", snappedf(touch_at.v, 0.1), " m off the line, sinking ", snappedf(-touch_v, 0.01), " m/s; stopped at ", roundi(kt), " kt, ", roundi(-d.t), " m in (runway ", roundi(q.len), " m)")
				if absf(touch_at.v) > 8 or -touch_v > 3.5 or -touch_at.t < 0 or -d.t > q.len or kt > 40 or m.s.crashed != "": bad += 1
		else:
			if m.s.crashed != "" or d.h > 60 or d.h < 20 or absf(d.v) > 25: bad += 1
		if worst_loc > 0.6 or worst_gs > 0.5 or gs_at < 0: bad += 1
	print("wrong: ", bad); Engine.time_scale = 1.0; quit(1 if bad else 0)

extends SceneTree
# The real weather and the real time of day over the real Earth.
func _init() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m)
	await create_timer(0.5).timeout
	var bad := 0; var G = m.Globe; var Wx = m.weather
	var r: Dictionary = Wx.read_report({"id": "VGHS", "lat": 23.846, "lon": 90.4, "t": 0, "dir": 300, "spd": 6, "vis": 1.99, "temp": 24, "wx": "HZ", "clouds": []}); var w: Dictionary = Wx.live_set(r); print("report: ", r, "\n  -> ", w)
	if absf(w.see - 1.99 * 1609 * 2.1) > 2 or w.note != "VGHS: clear sky, wind 300° 6 kt, you see 3200 m, 24 °C": bad += 1
	r = Wx.read_report({"id": "EGLL", "dir": "VRB", "spd": 14, "gst": 27, "vis": "10+", "temp": 3, "wx": "+TSRA", "clouds": ["FEW", "BKN", "OVC"]}); w = Wx.live_set(r); print("storm: ", w)
	if not w.get("bolt", false) or w.cover != 1.0 or w.rain != 1.0: bad += 1
	w = Wx.live_set(Wx.read_model({"temperature_2m": -4.2, "weather_code": 73, "cloud_cover": 100, "wind_speed_10m": 5.5, "wind_direction_10m": 20, "wind_gusts_10m": 9.5, "visibility": 2400.0})); print("model: ", w)
	if w.get("snow", 0.0) != 0.6 or not str(w.note).begins_with("Open-Meteo: snow, overcast"): bad += 1
	var sn: Dictionary = m.IslandScene.sun_at(1798718400.0, 23.8, 90.4); print("sun over Dhaka at 12:00 UTC on 31 Dec 2026: ", sn, "; noon there (06:00 UTC): ", m.IslandScene.sun_at(1798699200.0, 23.8, 90.4))
	var nn: Dictionary = m.IslandScene.sun_at(1798699200.0, 23.8, 90.4)      # 12:40 in Dhaka on 31 Dec: just past its highest, 90 - 23.8 - 23.1 = 43 at most
	if absf(nn.el - 42.2) > 1.5 or absf(nn.az - 192) > 4 or sn.el > -6 or sn.el < -12: bad += 1
	for el in [-20.0, -4.0, 2.0, 15.0, 40.0, 70.0]: m.world.set_time("live"); m.world.set_sun({"el": el, "az": 200.0}); m._light_clouds()
	m.wxe = "live"; m.set_plane("c172", false); m._show("fly"); await m.visit(G.code("VGHS"), false)
	print("at Dhaka: weather ", Wx.id, " '", Wx.W.get("note", ""), "' wind ", Wx.W.wind, " see ", Wx.W.get("see", 0), "; clock ", m._clock_at(), "; time ", m._time_name(), " sun ", m.world.sun0)
	if Wx.id != "live" or not str(Wx.W.get("note", "")).contains(":"): bad += 1
	for id in ["bWx", "bTime"]: m._tap(id); await create_timer(0.1).timeout; m.H.shut_menu()
	m._go_home()
	for id in ["hWx", "hTime"]: m._tap(id); await create_timer(0.1).timeout; m.H.shut_pick()
	await m.visit(null, false); print("island: weather ", Wx.id); if Wx.id == "live": bad += 1
	m._set_time("morning"); print("wrong: ", bad); quit()

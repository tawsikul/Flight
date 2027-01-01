extends SceneTree
## prints the light model's numbers for the five fixed times, beside the hand-calibrated table (LOOK_M)
func _init() -> void:
	var Air = load("res://src/air.gd"); var S = load("res://src/scene.gd"); var a = Air.new()
	for id in ["morning", "noon", "sunset", "dusk", "night"]:
		var r: Dictionary = a.apply(Air.TIMES[id], 0.0, 1.0, false); var k: Array = S.LOOK_M[id]
		var se: Vector3 = r.sun * (r.sun_i * r.ex / PI); var up: Vector3 = r.up * r.ex; var dn: Vector3 = r.dn * r.ex; var mid := dn.lerp(up, 0.75)
		var l := mid.dot(Vector3(0.2126, 0.7152, 0.0722)); var fill: Vector3 = (Vector3(l, l, l).lerp(mid, 0.4)) * Vector3(1.03, 1.0, 0.98) * r.fill / PI
		print(id, " sun model ", se.snapped(Vector3(0.001, 0.001, 0.001)), " table ", Vector3(k[2].r, k[2].g, k[2].b) * k[3], " | amb model ", fill.snapped(Vector3(0.001, 0.001, 0.001)), " table ", (Vector3(k[8].r, k[8].g, k[8].b) * k[4]).snapped(Vector3(0.001, 0.001, 0.001)), " up ", (up / PI).snapped(Vector3(0.001, 0.001, 0.001)))
	quit()

extends SceneTree
# Checks the sealing against Node's own AES-GCM: opens what Node sealed, and seals something for Node to open.
const Gcm = preload("res://src/gcm.gd")
func _init() -> void:
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/gcm_ref.json")); var bad := 0
	var key := "flight key TESTCODE".sha256_buffer(); var g := Gcm.new(key)
	for c in j.cases:
		var p := g.open(Marshalls.base64_to_raw(c.sealed))
		if p.get_string_from_utf8() != c.plain: bad += 1; print("differs: ", c.plain.left(40))
	var broken: PackedByteArray = Marshalls.base64_to_raw(j.cases[1].sealed); broken[20] ^= 1
	if g.open(broken).size() != 0: bad += 1; print("a changed message was accepted")
	var out := []; var t0 := Time.get_ticks_usec()
	for c in j.cases: out.append(Marshalls.raw_to_base64(g.seal((c.plain as String).to_utf8_buffer())))
	var us := (Time.get_ticks_usec() - t0) / float(j.cases.size())
	var f := FileAccess.open("user://gcm_out.json", FileAccess.WRITE); f.store_string(JSON.stringify(out)); f.close()
	print("cases ", j.cases.size(), "  wrong ", bad, "  sealing takes ", snappedf(us / 1000.0, 0.01), " ms each  topic ", ("flight room TESTCODE".sha256_text()).left(24))
	quit(1 if bad else 0)

extends PanelContainer
## Something you tap. It listens to every finger by itself, so a button works while two thumbs are on the sticks.
signal tapped
signal down(pos: Vector2)
signal moved(pos: Vector2)
signal up
var st := {}                 # "normal", "down", "on": the looks
var on := false: set = set_on
var off := false: set = set_off
var arm := false: set = set_arm       # waiting: a dashed warm edge
var _touch := -1; var _at := Vector2.ZERO

func _init() -> void: mouse_filter = Control.MOUSE_FILTER_PASS
func looks(normal: StyleBox, pressed: StyleBox = null, lit: StyleBox = null) -> void:
	st = {"normal": normal, "down": pressed if pressed else normal, "on": lit if lit else normal}; _apply()
func set_on(v: bool) -> void: on = v; _apply()
func set_arm(v: bool) -> void:
	if arm != v: arm = v; queue_redraw()
func _draw() -> void:
	if not arm: return
	var c := Color(1, 138 / 255.0, 42 / 255.0); var r := Rect2(Vector2(0.5, 0.5), size - Vector2.ONE)
	for q in [[r.position, Vector2(r.end.x, r.position.y)], [Vector2(r.end.x, r.position.y), r.end], [r.end, Vector2(r.position.x, r.end.y)], [Vector2(r.position.x, r.end.y), r.position]]: draw_dashed_line(q[0], q[1], c, 1.5, 4.0)
func set_off(v: bool) -> void: off = v; modulate.a = 0.5 if v else 1.0
func _apply() -> void:
	if st.is_empty(): return
	add_theme_stylebox_override("panel", st.down if _touch >= 0 else (st.on if on else st.normal))
func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and _touch >= 0: _touch = -1; _apply()
func _gui_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed and _touch < 0 and not off: _touch = e.index; _at = e.position; _apply(); down.emit(e.position)
		elif not e.pressed and e.index == _touch:
			_touch = -1; _apply(); up.emit()
			if e.position.distance_to(_at) < 16: tapped.emit(); accept_event()
	elif e is InputEventScreenDrag and e.index == _touch: moved.emit(e.position)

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
var slide := false           # a button you can also slide on (spoilers, flaps, trim): it answers the press itself, see Hud.slides()
var _rolls := false          # inside a list that scrolls a moving finger means scrolling, not tapping
func _ready() -> void:
	set_process_input(false); var q := get_parent()
	while q != null and not _rolls: _rolls = q is ScrollContainer; q = q.get_parent()
func _let_go(tell: bool) -> void:
	if _touch < 0: return
	_touch = -1; set_process_input(false); _apply()
	if tell: up.emit()
func _notification(what: int) -> void:
	# a row that is laid out anew hides and shows its buttons within one moment: the finger stays on it then
	if what == NOTIFICATION_VISIBILITY_CHANGED and _touch >= 0: _gone.call_deferred()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED: _let_go(true)
func _gone() -> void:
	if not is_inside_tree() or not is_visible_in_tree(): _let_go(true)
func _gui_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch and e.pressed and _touch < 0 and not off:
		_touch = e.index; _at = get_global_transform_with_canvas() * e.position; set_process_input(true); _apply(); down.emit(e.position)
## from here on the finger itself is followed, wherever it goes, so letting go is never missed
func _input(e: InputEvent) -> void:
	if e is InputEventScreenDrag and e.index == _touch: moved.emit(get_global_transform_with_canvas().affine_inverse() * e.position)
	elif e is InputEventScreenTouch and e.index == _touch:
		if e.pressed: return
		var p: Vector2 = e.position; var far := p.distance_to(_at); var hit := far < 16 if _rolls else (far < 24 or Rect2(Vector2(-14, -14), size + Vector2(28, 28)).has_point(get_global_transform_with_canvas().affine_inverse() * p))
		_let_go(true)
		if hit and not slide and not e.canceled: tapped.emit()

class_name ThumbStick
extends Control
## A thumb stick. The dot goes with your thumb, far past the ring: the long way gives small, exact movements.
## Wherever you put the thumb down is the middle. Past the end, the middle comes along, so turning back works at once.
signal moved(x: float, y: float, dy_px: float)
signal released
signal pressed
const REACH := 1.3
@export var box := false       # each direction has its own full travel
var touch := -1
var origin := Vector2.ZERO
var knob := Vector2.ZERO
var last_y := 0.0
var label := ""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed and touch < 0 and get_global_rect().grow(size.x * 0.35).has_point(e.position):
			touch = e.index; origin = e.position; last_y = e.position.y; knob = Vector2.ZERO; pressed.emit(); queue_redraw(); get_viewport().set_input_as_handled()
		elif not e.pressed and e.index == touch:
			touch = -1; knob = Vector2.ZERO; released.emit(); queue_redraw()
	elif e is InputEventScreenDrag and e.index == touch:
		var r := maxf(40.0, size.x * REACH); var v: Vector2 = (e.position - origin) / r
		if box:
			var c := Vector2(clampf(v.x, -1, 1), clampf(v.y, -1, 1)); origin += (v - c) * r; v = c
		elif v.length() > 1.0:
			origin += v * r * (1.0 - 1.0 / v.length()); v = v.normalized()
		knob = v; var dy: float = last_y - e.position.y; last_y = e.position.y
		moved.emit(v.x, v.y, dy); queue_redraw(); get_viewport().set_input_as_handled()

func _draw() -> void:
	var c := size / 2; var r := size.x / 2
	if touch >= 0: c = origin - global_position
	draw_arc(c, r, 0, TAU, 48, Color(1, 1, 1, 0.55 if touch >= 0 else 0.35), 2.0, true)
	draw_circle(c, r, Color(0.04, 0.06, 0.09, 0.22))
	draw_circle(c + knob * maxf(40.0, size.x * REACH), r * 0.36, Color(1, 1, 1, 0.80 if touch >= 0 else 0.5))
	if label != "" and touch < 0:
		var f := get_theme_default_font(); draw_string(f, Vector2(0, size.y + 18), label, HORIZONTAL_ALIGNMENT_CENTER, size.x, 14, Color(1, 1, 1, 0.75))

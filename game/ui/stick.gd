extends Control
## A thumb stick (thumb() in game.js). The ring comes to where the thumb lands, but it never leaves its own corner, and it
## stays there while you drag: only the dot goes with your thumb, far past the ring, so the long way gives small, exact movements.
## A finger on a button never calls the stick.
signal moved(x: float, y: float, dy_px: float)
signal released
signal pressed
@export var box := false       # each direction has its own full travel
var side := -1                 # -1: the left stick, 1: the right one
var reach := 1.3               # how far full stick is, in widths of the ring
var tight := false             # in the cockpit the ring wanders less
var blocked := Callable()      # is something else (a button, a panel) under this spot?
var touch := -1
var origin := Vector2.ZERO     # where the thumb counts from
var ring := Vector2.ZERO       # how far the ring has come away from its home
var knob := Vector2.ZERO
var last_y := 0.0
var label := ""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _room() -> float: return 0.55 if tight else 1.15
func _r() -> float: return maxf(40.0, size.x * reach)
## the corner the ring may wander in: [left, right, top, home x, home y]
func _corner() -> Array:
	var w := size.x; var c := global_position + size / 2; var far := maxf(0.0, minf(w * _room(), absf(get_viewport_rect().size.x / 2 - c.x) - w * 0.75))
	return [c.x if side < 0 else c.x - far, c.x + far if side < 0 else c.x, c.y - w * _room(), c.x, c.y]
## does a finger at this spot call the stick?
func near(p: Vector2) -> bool:
	var c := _corner(); var m := size.x * (0.55 if tight else 0.8)
	return touch < 0 and size.x > 0 and p.x > c[0] - m and p.x < c[1] + m and p.y > c[2] - m and p.y < c[4] + m

func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed and touch < 0 and is_visible_in_tree() and near(e.position) and not (blocked.is_valid() and blocked.call(e.position)):
			var c := _corner(); touch = e.index; origin = e.position; last_y = e.position.y; knob = Vector2.ZERO
			ring = Vector2(clampf(origin.x, c[0], c[1]) - c[3], clampf(origin.y, c[2], c[4]) - c[4]); pressed.emit(); queue_redraw(); get_viewport().set_input_as_handled()
		elif not e.pressed and e.index == touch:
			touch = -1; knob = Vector2.ZERO; ring = Vector2.ZERO; released.emit(); queue_redraw()
	elif e is InputEventScreenDrag and e.index == touch:
		var r := _r(); var v: Vector2 = (e.position - origin) / r
		if box:
			var c := Vector2(clampf(v.x, -1, 1), clampf(v.y, -1, 1)); origin += (v - c) * r; v = c
		elif v.length() > 1.0:
			origin += v * r * (1.0 - 1.0 / v.length()); v = v.normalized()
		knob = v; var dy: float = last_y - e.position.y; last_y = e.position.y
		moved.emit(v.x, v.y, dy); queue_redraw(); get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and touch >= 0 and not is_visible_in_tree(): touch = -1; knob = Vector2.ZERO; ring = Vector2.ZERO; released.emit(); queue_redraw()

## drawn like the browser game's: a dark glass ring with a thin line, a white dot a third as wide
func _draw() -> void:
	var c := size / 2 + ring; var r := size.x / 2
	draw_circle(c, r, Color(12 / 255.0, 18 / 255.0, 26 / 255.0, 0.46)); draw_arc(c, r - 0.5, 0, TAU, 64, Color(1, 1, 1, 0.5), 1.0, true)
	var k := c + knob * _r()
	draw_circle(k + Vector2(0, 2), r * 0.34 + 2, Color(0, 0, 0, 0.12)); draw_circle(k, r * 0.34, Color(1, 1, 1, 0.88))

extends Control
## A thumb stick, as in Infinite Flight: a ring with a dot in it. The ring comes to where the thumb lands, but never leaves its own
## corner, and stays there while you drag. Full stick is at the edge of the ring. Right: roll and pitch, back to the middle when you let
## go. Left: the power up and down, which stays where you leave it, and the rudder left and right.
## A finger on a button never calls the stick.
signal moved(x: float, y: float, dy_px: float)
signal released
signal pressed
@export var box := false       # each direction has its own full travel
var side := -1                 # -1: the left stick, 1: the right one
var reach := 0.5               # how far full stick is, in widths of the ring: its edge
var power := -1.0              # the left stick shows the power by the height of its dot; -1: no power here (on foot)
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
		# past the edge it stays full; much further out the middle comes along, so the way back is never long
		const FAR := 1.5
		if box:
			var c := Vector2(clampf(v.x, -FAR, FAR), clampf(v.y, -FAR, FAR)); origin += (v - c) * r; v = c.clamp(-Vector2.ONE, Vector2.ONE)
		elif v.length() > 1.0:
			if v.length() > FAR: origin += v * r * (1.0 - FAR / v.length())
			v = v.normalized()
		knob = v.limit_length(1.0); var dy: float = last_y - e.position.y; last_y = e.position.y
		moved.emit(v.x, v.y, dy); queue_redraw(); get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if touch >= 0 and ((what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree()) or what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED): touch = -1; knob = Vector2.ZERO; ring = Vector2.ZERO; released.emit(); queue_redraw()

func set_power(v: float) -> void:
	if absf(v - power) > 0.002 or (v < 0) != (power < 0): power = v; queue_redraw()
## a dark glass ring with a thin line, and a white dot that stays inside it
func _draw() -> void:
	var c := size / 2 + ring; var r := size.x / 2; var held := touch >= 0
	draw_circle(c, r, Color(12 / 255.0, 18 / 255.0, 26 / 255.0, 0.46)); draw_arc(c, r - 0.5, 0, TAU, 64, Color(1, 1, 1, 0.75 if held else 0.5), 1.5 if held else 1.0, true)
	var far := r * 0.72; var k := c + knob * far
	if power >= 0:      # the slot of the power lever, with idle at the bottom and full at the top
		draw_line(c - Vector2(0, far), c + Vector2(0, far), Color(1, 1, 1, 0.20), 2.0, true); k = c + Vector2(knob.x * far * sqrt(maxf(0, 1 - pow(1 - 2 * power, 2) * 0.8)), (1 - 2 * power) * far)
	else:
		draw_line(c - Vector2(5, 0), c + Vector2(5, 0), Color(1, 1, 1, 0.28), 1.0); draw_line(c - Vector2(0, 5), c + Vector2(0, 5), Color(1, 1, 1, 0.28), 1.0)
	var full := knob.length() > 0.985 and held and power < 0
	draw_circle(k + Vector2(0, 2), r * 0.28 + 2, Color(0, 0, 0, 0.14)); draw_circle(k, r * 0.28, Color(1, 0.72, 0.42, 0.95) if full else Color(1, 1, 1, 0.9))

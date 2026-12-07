extends Control
## Прицел, заменяющий системный курсор во время боя.

var accent := Color(0.88, 0.65, 0.29)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _draw() -> void:
	var m := get_local_mouse_position()
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.006)
	var r := 9.0 + pulse * 1.5
	draw_arc(m, r, 0.0, TAU, 24, Color(accent.r, accent.g, accent.b, 0.85), 1.5)
	draw_arc(m, r + 5.0, 0.0, TAU, 24, Color(accent.r, accent.g, accent.b, 0.18), 1.0)
	draw_line(m + Vector2(-15, 0), m + Vector2(-6, 0), Color(1, 1, 1, 0.7), 1.5)
	draw_line(m + Vector2(6, 0), m + Vector2(15, 0), Color(1, 1, 1, 0.7), 1.5)
	draw_line(m + Vector2(0, -15), m + Vector2(0, -6), Color(1, 1, 1, 0.7), 1.5)
	draw_line(m + Vector2(0, 6), m + Vector2(0, 15), Color(1, 1, 1, 0.7), 1.5)
	draw_circle(m, 1.6, Color(1, 1, 1, 0.9))

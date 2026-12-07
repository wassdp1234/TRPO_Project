extends Node2D
## Расширяющаяся вспышка/кольцо — визуальный эффект взрывов и смертей.

var radius := 60.0
var color := Color.WHITE
var duration := 0.38
var t := 0.0


func setup(pos: Vector2, radius_value: float, color_value: Color, duration_value: float = 0.38) -> void:
	global_position = pos
	radius = radius_value
	color = color_value
	duration = duration_value


func _process(delta: float) -> void:
	t += delta
	queue_redraw()
	if t >= duration:
		queue_free()


func _draw() -> void:
	var k := clampf(t / maxf(0.01, duration), 0.0, 1.0)
	var eased := 1.0 - pow(1.0 - k, 3.0)
	draw_circle(Vector2.ZERO, radius * (0.25 + eased * 0.85), Color(color.r, color.g, color.b, 0.22 * (1.0 - k)))
	draw_arc(Vector2.ZERO, radius * (0.2 + eased), 0.0, TAU, 56, Color(color.r, color.g, color.b, 0.9 * (1.0 - k)), 5.0 * (1.0 - k) + 1.0)
	draw_arc(Vector2.ZERO, radius * (0.1 + eased * 0.6), 0.0, TAU, 40, Color(1, 1, 1, 0.5 * (1.0 - k)), 2.0)

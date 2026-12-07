extends Node2D
## Визуальный эффект удара Стража: расходящееся кольцо и два серпа вокруг героя.

var radius := 120.0
var color := Color.WHITE
var duration := 0.24
var start_angle := 0.0
var t := 0.0


func setup(pos: Vector2, radius_value: float, color_value: Color, duration_value: float, angle_value: float) -> void:
	global_position = pos
	radius = radius_value
	color = color_value
	duration = maxf(0.05, duration_value)
	start_angle = angle_value


func _process(delta: float) -> void:
	t += delta
	queue_redraw()
	if t >= duration:
		queue_free()


func _draw() -> void:
	var k := clampf(t / maxf(0.01, duration), 0.0, 1.0)
	var eased := 1.0 - pow(1.0 - k, 2.0)
	var r := radius * (0.72 + 0.28 * eased)
	var alpha := 1.0 - k

	draw_circle(Vector2.ZERO, r, Color(color.r, color.g, color.b, 0.07 * alpha))
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 72, Color(color.r, color.g, color.b, 0.55 * alpha), 5.0 * alpha + 1.0)
	draw_arc(Vector2.ZERO, r * 0.82, 0.0, TAU, 64, Color(1, 1, 1, 0.28 * alpha), 2.0 * alpha + 1.0)

	for side in [-1.0, 1.0]:
		var center_angle: float = start_angle + float(side) * 0.85
		var a0: float = center_angle - 0.55
		var a1: float = center_angle + 0.55
		draw_arc(Vector2.ZERO, r * 0.92, a0, a1, 24, Color(1, 1, 1, 0.75 * alpha), 7.0 * alpha + 1.0)
		draw_arc(Vector2.ZERO, r * 0.92, a0, a1, 24, Color(color.r, color.g, color.b, 0.9 * alpha), 3.0 * alpha + 1.0)

extends Node2D
## Визуальный эффект удара Стража: сектор-полумесяц в сторону прицела
## (или полное кольцо для круговой казни).

var radius := 120.0
var color := Color.WHITE
var duration := 0.24
var start_angle := 0.0
var arc_deg := 120.0
var t := 0.0


func setup(pos: Vector2, radius_value: float, color_value: Color, duration_value: float, angle_value: float, arc_deg_value: float = 360.0) -> void:
	global_position = pos
	radius = radius_value
	color = color_value
	duration = maxf(0.05, duration_value)
	start_angle = angle_value
	arc_deg = arc_deg_value
	t = 0.0


func _process(delta: float) -> void:
	t += delta
	queue_redraw()
	if t >= duration:
		queue_free()


func _draw() -> void:
	var k := clampf(t / maxf(0.01, duration), 0.0, 1.0)
	var eased := 1.0 - pow(1.0 - k, 2.0)
	var r := radius * (0.74 + 0.26 * eased)
	var alpha := 1.0 - k

	if arc_deg >= 359.0:
		draw_circle(Vector2.ZERO, r, Color(color.r, color.g, color.b, 0.09 * alpha))
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 72, Color(color.r, color.g, color.b, 0.65 * alpha), 5.0 * alpha + 1.5)
		draw_arc(Vector2.ZERO, r * 0.82, 0.0, TAU, 64, Color(1, 1, 1, 0.34 * alpha), 2.0 * alpha + 1.0)
		for i in 6:
			var a := TAU * float(i) / 6.0 + start_angle
			draw_line(Vector2.RIGHT.rotated(a) * r * 0.55, Vector2.RIGHT.rotated(a) * r * 0.95, Color(1, 1, 1, 0.32 * alpha), 3.0 * alpha + 1.0)
		return

	var half := deg_to_rad(arc_deg) * 0.5
	var a0 := start_angle - half
	var a1 := start_angle + half
	var seg := 22
	var sector := PackedVector2Array()
	sector.append(Vector2.ZERO)
	for i in seg + 1:
		var a := lerpf(a0, a1, float(i) / float(seg))
		sector.append(Vector2.RIGHT.rotated(a) * r)
	draw_colored_polygon(sector, Color(color.r, color.g, color.b, 0.10 * alpha))
	draw_arc(Vector2.ZERO, r, a0, a1, seg, Color(color.r, color.g, color.b, 0.8 * alpha), 6.0 * alpha + 1.5)
	draw_arc(Vector2.ZERO, r * 0.8, a0 + 0.08, a1 - 0.08, seg, Color(1, 1, 1, 0.42 * alpha), 2.5 * alpha + 1.0)
	draw_arc(Vector2.ZERO, r * 0.93, a0 - 0.14, a0 + 0.2, 8, Color(1, 1, 1, 0.72 * alpha), 5.0 * alpha + 1.0)
	draw_arc(Vector2.ZERO, r * 0.93, a1 - 0.2, a1 + 0.14, 8, Color(1, 1, 1, 0.72 * alpha), 5.0 * alpha + 1.0)

extends Node2D
## Направленный телеграф рывка: полоса-дорожка со стрелкой, заполняющаяся
## к моменту броска. Урон не наносит — только показывает направление и длину.

var origin := Vector2.ZERO
var dir := Vector2.RIGHT
var length := 220.0
var width := 44.0
var delay := 0.4
var color := Color(1.0, 0.5, 0.3)
var t := 0.0
var fade := 0.2


func _ready() -> void:
	add_to_group("line_telegraphs")
	z_index = 1


func setup(pos: Vector2, dir_value: Vector2, length_value: float, width_value: float, delay_value: float, color_value: Color) -> void:
	global_position = pos
	origin = pos
	dir = dir_value.normalized() if dir_value.length() > 0.001 else Vector2.RIGHT
	length = maxf(40.0, length_value)
	width = maxf(18.0, width_value)
	delay = maxf(0.05, delay_value)
	color = color_value
	t = 0.0
	rotation = dir.angle()
	queue_redraw()


func _process(delta: float) -> void:
	t += delta
	queue_redraw()
	if t >= delay + fade:
		queue_free()


func _draw() -> void:
	var k := clampf(t / maxf(0.01, delay), 0.0, 1.0)
	var after := clampf((t - delay) / fade, 0.0, 1.0)
	var alpha := 1.0 - after
	if alpha <= 0.0:
		return
	var half := width * 0.5
	var len_now := length * (0.25 + 0.75 * k)
	var pulse := 1.0 if t >= delay else 0.5 + 0.5 * sin(t * 26.0)
	# Дорожка и её заполнение от источника к цели.
	draw_rect(Rect2(Vector2(0, -half), Vector2(length, width)), Color(color.r, color.g, color.b, (0.06 + 0.08 * k) * alpha))
	draw_rect(Rect2(Vector2(0, -half * 0.72), Vector2(len_now, width * 0.72)), Color(color.r, color.g, color.b, (0.16 + 0.16 * k) * alpha))
	draw_rect(Rect2(Vector2(0, -2.0), Vector2(len_now, 4.0)), Color(1.0, 0.92, 0.8, (0.22 + 0.3 * k) * alpha))
	# Границы.
	var edge_col := Color(color.r, color.g, color.b, (0.55 + 0.35 * pulse) * alpha)
	draw_line(Vector2(0, -half), Vector2(length, -half), edge_col, 2.0, true)
	draw_line(Vector2(0, half), Vector2(length, half), edge_col, 2.0, true)
	draw_line(Vector2(0, -half), Vector2(0, half), edge_col, 2.0, true)
	# Бегущие шевроны.
	var chev_spacing := 44.0
	var shift := fmod(t * 90.0, chev_spacing)
	var cx := shift
	while cx < length - 16.0:
		var ca := alpha * (0.32 + 0.45 * k)
		draw_polyline(PackedVector2Array([
			Vector2(cx - 8.0, -half * 0.55), Vector2(cx + 2.0, 0.0), Vector2(cx - 8.0, half * 0.55),
		]), Color(1.0, 0.9, 0.78, ca), 2.4, true)
		cx += chev_spacing
	# Наконечник-стрелка.
	var tip := Vector2(length + 26.0, 0.0)
	var neck := Vector2(length, 0.0)
	var head_h := half + 8.0
	var head_col := Color(color.r, color.g, color.b, (0.35 + 0.45 * k) * alpha)
	draw_colored_polygon(PackedVector2Array([
		neck + Vector2(-14.0, -head_h), tip, neck + Vector2(-14.0, head_h), neck + Vector2(-4.0, 0.0),
	]), head_col)
	draw_polyline(PackedVector2Array([
		neck + Vector2(-14.0, -head_h), tip, neck + Vector2(-14.0, head_h),
	]), Color(1.0, 0.94, 0.85, (0.6 + 0.3 * pulse) * alpha), 2.5, true)
	# Круг-метка у источника.
	draw_arc(Vector2.ZERO, 14.0 + (1.0 - k) * 8.0, 0.0, TAU, 20, Color(1.0, 0.9, 0.75, 0.55 * alpha), 2.0, true)

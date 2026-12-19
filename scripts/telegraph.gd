extends Node2D
## Круговой телеграф: зона, которая заполняется к моменту взрыва.
## Стили: "slam" — удар по площади, "mine" — мина Мортирщика (вращающийся крест),
## "boss" — рунная печать Хранителя (кольца и насечки).

var game: Node
var radius := 90.0
var delay := 0.9
var damage := 20.0
var color := Color(1, 0.5, 0.2)
var style := "slam"
var t := 0.0
var exploded := false
var duration := 0.34


func setup(game_ref: Node, pos: Vector2, radius_value: float, damage_value: float, delay_value: float, color_value: Color, style_value: String = "slam") -> void:
	game = game_ref
	global_position = pos
	radius = radius_value
	damage = damage_value
	delay = delay_value
	color = color_value
	style = style_value
	t = 0.0


func _process(delta: float) -> void:
	if exploded:
		t += delta
		queue_redraw()
		if t >= duration:
			queue_free()
		return
	t += delta
	queue_redraw()
	if t >= delay:
		_explode()


func _explode() -> void:
	exploded = true
	t = 0.0
	if game != null and is_instance_valid(game):
		var player = game.player
		if player != null and is_instance_valid(player) and player.alive:
			if player.global_position.distance_to(global_position) < radius + 18.0:
				player.take_damage(damage)
		game.spawn_blast(global_position, radius, color)
		game.shake(9.0)
		Audio.sfx("explosion", -6.0, 1.0, 0.03)
	queue_redraw()


func _draw() -> void:
	if exploded:
		var k := clampf(t / duration, 0.0, 1.0)
		draw_circle(Vector2.ZERO, radius * (0.6 + 0.5 * k), Color(1.0, 0.9, 0.7, 0.35 * (1.0 - k)))
		draw_arc(Vector2.ZERO, radius * (0.7 + 0.4 * k), 0.0, TAU, 56, Color(color.r, color.g, color.b, 0.8 * (1.0 - k)), 4.0 * (1.0 - k) + 1.0)
		return
	var k := clampf(t / maxf(0.01, delay), 0.0, 1.0)
	var pulse := 0.5 + 0.5 * sin(t * 9.0)
	var c_main := Color(color.r, color.g, color.b, 1.0)
	var c_soft := Color(1.0, 0.92, 0.82, 1.0)
	# Общая заливка и внешнее кольцо.
	draw_circle(Vector2.ZERO, radius, Color(color.r, color.g, color.b, 0.07 + 0.1 * k))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 56, Color(color.r, color.g, color.b, 0.75), 2.5, true)
	# Растущая зона поражения.
	draw_circle(Vector2.ZERO, radius * k, Color(color.r, color.g, color.b, 0.10 + 0.12 * k))
	draw_arc(Vector2.ZERO, radius * k, 0.0, TAU, 48, Color(c_main.r, c_main.g, c_main.b, 0.55), 1.8, true)
	match style:
		"mine":
			# Вращающийся прицел-мина: спицы, крест и зубчатое кольцо.
			var spin := t * 2.4
			for i in 4:
				var a := spin + TAU * float(i) / 4.0
				var d := Vector2(cos(a), sin(a))
				draw_line(d * radius * 0.12, d * radius * 0.96, Color(c_main.r, c_main.g, c_main.b, 0.55), 2.2, true)
				draw_colored_polygon(PackedVector2Array([
					d * radius * 1.04,
					(d.rotated(0.16)) * radius * 0.88,
					(d.rotated(-0.16)) * radius * 0.88,
				]), Color(1.0, 0.72, 0.38, 0.85))
			draw_arc(Vector2.ZERO, radius * 0.72, -spin, -spin + TAU, 28, Color(1.0, 0.78, 0.46, 0.65), 2.2, true)
			draw_arc(Vector2.ZERO, radius * 0.42, spin, spin + TAU, 24, Color(c_main.r, c_main.g, c_main.b, 0.8), 2.0, true)
			draw_circle(Vector2.ZERO, radius * 0.1 * (1.0 + 0.3 * pulse), Color(1.0, 0.62, 0.3, 0.9))
		"boss":
			# Рунная печать Хранителя: двойные кольца, насечки и вращающийся ромб.
			var spin2 := t * 1.1
			for i in 8:
				var a2 := spin2 + TAU * float(i) / 8.0
				var d2 := Vector2(cos(a2), sin(a2))
				draw_line(d2 * radius * 0.88, d2 * radius * 1.06, Color(c_soft.r, c_soft.g, c_soft.b, 0.6 + 0.3 * pulse), 2.6, true)
				draw_circle(d2 * radius * 0.86, 2.2, Color(c_soft.r, c_soft.g, c_soft.b, 0.75))
			draw_arc(Vector2.ZERO, radius * 0.72, -spin2, -spin2 + TAU * 0.75, 24, Color(c_main.r, c_main.g, c_main.b, 0.7), 2.2, true)
			draw_arc(Vector2.ZERO, radius * 0.72, -spin2 + TAU * 0.75, -spin2 + TAU, 12, Color(c_main.r, c_main.g, c_main.b, 0.28), 1.6, true)
			var rd := radius * 0.34
			draw_polyline(PackedVector2Array([
				Vector2(0, -rd), Vector2(rd, 0), Vector2(0, rd), Vector2(-rd, 0), Vector2(0, -rd),
			]), Color(c_soft.r, c_soft.g, c_soft.b, 0.55 + 0.25 * pulse), 2.2, true)
			draw_circle(Vector2.ZERO, radius * 0.08, Color(c_soft.r, c_soft.g, c_soft.b, 0.75))
		_:
			# Удар по площади: заполняющийся сектор и пульсирующая кромка.
			var a_end := -PI * 0.5 + TAU * k
			draw_arc(Vector2.ZERO, radius * 0.94, -PI * 0.5, a_end, 48, Color(c_soft.r, c_soft.g, c_soft.b, 0.75), 3.6, true)
			for i in 4:
				var a3 := t * 0.9 + TAU * float(i) / 4.0
				var d3 := Vector2(cos(a3), sin(a3))
				draw_line(d3 * radius * 0.62, d3 * radius * 0.86, Color(c_main.r, c_main.g, c_main.b, 0.45 + 0.3 * pulse), 2.4, true)
			draw_circle(Vector2.ZERO, radius * 0.07 * (1.0 + 0.35 * pulse), Color(c_soft.r, c_soft.g, c_soft.b, 0.75))
	# Финальная вспышка кромки перед взрывом.
	if k > 0.78:
		var fk := (k - 0.78) / 0.22
		draw_arc(Vector2.ZERO, radius * (0.96 + 0.06 * fk), 0.0, TAU, 56, Color(1.0, 0.94, 0.84, 0.35 + 0.5 * fk), 3.0 + 2.0 * fk, true)

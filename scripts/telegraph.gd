extends Node2D
## Телеграф атаки: круг растёт, затем взрывается и наносит урон в радиусе.

var game: Node
var radius := 90.0
var delay := 0.9
var damage := 20.0
var color := Color(1, 0.5, 0.2)
var t := 0.0
var exploded := false
var duration := 0.34


func setup(game_ref: Node, pos: Vector2, radius_value: float, damage_value: float, delay_value: float, color_value: Color) -> void:
	game = game_ref
	global_position = pos
	radius = radius_value
	damage = damage_value
	delay = delay_value
	color = color_value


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
	if not exploded:
		var k := clampf(t / maxf(0.01, delay), 0.0, 1.0)
		draw_circle(Vector2.ZERO, radius, Color(color.r, color.g, color.b, 0.08 + 0.1 * k))
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 56, Color(color.r, color.g, color.b, 0.75), 2.5)
		draw_circle(Vector2.ZERO, radius * k, Color(color.r, color.g, color.b, 0.16))
		draw_arc(Vector2.ZERO, radius * k, 0.0, TAU, 40, Color(color.r, color.g, color.b, 0.45), 1.5)
	else:
		var k := clampf(t / duration, 0.0, 1.0)
		draw_circle(Vector2.ZERO, radius * (0.6 + 0.5 * k), Color(1.0, 0.9, 0.7, 0.35 * (1.0 - k)))
		draw_arc(Vector2.ZERO, radius * (0.7 + 0.4 * k), 0.0, TAU, 56, Color(color.r, color.g, color.b, 0.8 * (1.0 - k)), 4.0 * (1.0 - k) + 1.0)

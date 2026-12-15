extends Node2D
## Костёр привала: лечит игрока один раз, когда тот подходит к огню.

var game: Node
var used := false
var t := 0.0
var heal_frac := 0.25
var tag: Label


func _ready() -> void:
	add_to_group("campfires")
	tag = Label.new()
	tag.text = "ПРИВАЛ"
	tag.size = Vector2(180, 18)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.add_theme_font_size_override("font_size", 11)
	tag.add_theme_color_override("font_color", Color(1.0, 0.74, 0.4))
	tag.add_theme_constant_override("outline_size", 4)
	tag.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.position = Vector2(-90, -86)
	add_child(tag)


func setup(game_ref: Node) -> void:
	game = game_ref


func _process(delta: float) -> void:
	t += delta
	if not used and game != null:
		var player = game.player
		if player != null and is_instance_valid(player) and player.alive:
			if global_position.distance_to(player.global_position) < 96.0:
				used = true
				player.heal(player.max_hp * heal_frac)
				if game.hud != null:
					game.hud.toast("Привал: костёр восстановил здоровье")
				game.spawn_blast(global_position, 120.0, Color(1.0, 0.66, 0.3), 0.55)
				Audio.sfx("pickup", -6.0, 1.3, 0.04)
				tag.text = "ПРИВАЛ ИСПОЛЬЗОВАН"
	queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2(0, 16), 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 48.0, Color(0, 0, 0, 0.35))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	for i in 7:
		var a := TAU * float(i) / 7.0 + 0.3
		var stone := Vector2(cos(a), sin(a) * 0.6) * 36.0 + Vector2(0, 8)
		draw_circle(stone, 7.5, Color(0.34, 0.3, 0.28))
		draw_circle(stone + Vector2(-1.5, -2.0), 4.6, Color(0.5, 0.45, 0.41))

	draw_line(Vector2(-24, 12), Vector2(22, -2), Color(0.3, 0.2, 0.13), 8.0)
	draw_line(Vector2(24, 12), Vector2(-22, -2), Color(0.38, 0.25, 0.16), 8.0)

	if used:
		var ember := 0.5 + 0.18 * sin(t * 3.0)
		draw_circle(Vector2(0, 2), 9.0, Color(0.78, 0.32, 0.16, ember))
		draw_circle(Vector2(2, 0), 4.0, Color(1.0, 0.55, 0.25, ember))
		return

	var flick := sin(t * 9.0) * 3.0
	var flick2 := sin(t * 13.0 + 1.3) * 2.2
	draw_circle(Vector2(0, -12), 34.0 + sin(t * 6.0) * 3.0, Color(1.0, 0.5, 0.16, 0.1))
	draw_colored_polygon(PackedVector2Array([
		Vector2(-15, 8), Vector2(-11 + flick2, -14), Vector2(-2, -36 + flick),
		Vector2(8, -18), Vector2(15, 8), Vector2(0, 13),
	]), Color(1.0, 0.42, 0.12))
	draw_colored_polygon(PackedVector2Array([
		Vector2(-9, 8), Vector2(-4 + flick2, -10), Vector2(2, -25 + flick * 0.7),
		Vector2(9, -7), Vector2(9, 8), Vector2(0, 11),
	]), Color(1.0, 0.78, 0.28))
	draw_circle(Vector2(0, -1), 4.5, Color(1.0, 0.95, 0.7))

	for i in 4:
		var k := fmod(t * 0.85 + float(i) * 0.27, 1.0)
		draw_circle(Vector2(sin(t * 5.0 + float(i) * 2.1) * 12.0 * k, -18.0 - 46.0 * k), 2.4 * (1.0 - k), Color(1.0, 0.76, 0.36, 1.0 - k))

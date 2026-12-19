extends Node2D
## Костёр привала (в духе Slay the Spire): по E открывает выбор — отдохнуть,
## заточить предмет или помолиться. Одно использование на локацию.

var game: Node
var used := false
var near := false
var t := 0.0
var heal_frac := 0.25
var tag: Label
var hint: Label
var light_node: PointLight2D


func _ready() -> void:
	add_to_group("campfires")
	add_to_group("interactables")
	tag = Label.new()
	tag.text = "ПРИВАЛ"
	tag.size = Vector2(180, 18)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.add_theme_font_size_override("font_size", 11)
	tag.add_theme_color_override("font_color", Color(1.0, 0.74, 0.4))
	tag.add_theme_constant_override("outline_size", 4)
	tag.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.position = Vector2(-90, -100)
	add_child(tag)
	hint = Label.new()
	hint.size = Vector2(320, 22)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", Color(1.0, 0.86, 0.5))
	hint.add_theme_constant_override("outline_size", 4)
	hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.position = Vector2(-160, -126)
	hint.visible = false
	add_child(hint)


func setup(game_ref: Node) -> void:
	game = game_ref
	if game != null and is_instance_valid(game) and game.has_method("make_light"):
		light_node = game.make_light(self, Vector2(0, -14), Color(1.0, 0.6, 0.28), 0.9, 440.0, 0.22, 7.5)


func can_interact() -> bool:
	return near and not used


func _process(delta: float) -> void:
	t += delta
	var player = null
	if game != null and is_instance_valid(game):
		player = game.player
	near = player != null and is_instance_valid(player) and global_position.distance_to(player.global_position) < 122.0
	if hint != null:
		hint.visible = near and not used
		if hint.visible:
			hint.text = "E — привал: отдохнуть / заточить / помолиться"
			hint.add_theme_color_override("font_color", Color(1.0, 0.86, 0.5))
	if tag != null:
		tag.modulate.a = 0.45 if used else 1.0
	queue_redraw()


func interact() -> bool:
	if not near or used:
		return false
	if game != null and is_instance_valid(game) and game.has_method("open_campfire"):
		game.open_campfire(self)
		return true
	return false


func mark_used() -> void:
	used = true
	if hint != null:
		hint.visible = false
	if light_node != null:
		light_node.base_energy *= 0.3
		light_node.flicker_amount = 0.06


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

extends Area2D
## Подбираемый объект: опыт, золото, лечение, предмет, печать.

var game: Node
var kind := "xp"
var value := 1.0
var item_id := ""
var rarity := 0
var source := "world"
var color := Color.WHITE
var state := {}
var collected := false
var t := 0.0
var base_y := 0.0
var drift := Vector2.ZERO
## Притяжение «Чёрной дырой» (легендарный магнит): летит к герою с любого расстояния.
var vacuum := false
var vacuum_target: Node2D

var sprite: Sprite2D


func _ready() -> void:
	sprite = $Sprite
	game = get_tree().get_first_node_in_group("game")


func setup(cfg: Dictionary) -> void:
	global_position = cfg.get("pos", Vector2.ZERO)
	kind = str(cfg.get("type", "xp"))
	value = float(cfg.get("value", 1.0))
	item_id = str(cfg.get("item_id", ""))
	rarity = int(cfg.get("rarity", 0))
	source = str(cfg.get("source", "world"))
	t = randf_range(0.0, 6.0)
	base_y = 0.0
	drift = Vector2(randf_range(-10, 10), randf_range(-10, 10))

	var path := "res://art/pickup_xp.svg"
	match kind:
		"gold":
			path = "res://art/pickup_gold.svg"
			color = Color(1.0, 0.85, 0.35)
		"heal":
			path = "res://art/pickup_heal.svg"
			color = Color(1.0, 0.55, 0.6)
		"item":
			path = DB.item_icon_path(item_id)
			color = DB.item_color(item_id, rarity)
		"sigil":
			path = "res://art/pickup_sigil.svg"
			color = Color(0.85, 0.7, 1.0)
		_:
			path = "res://art/pickup_xp.svg"
			color = Color(0.45, 0.85, 1.0)
	if ResourceLoader.exists(path):
		sprite.texture = load(path)
	if kind == "item":
		# У предметов свои цветные иконки — не перекрашиваем их, только аура по редкости.
		sprite.modulate = Color(1, 1, 1)
		sprite.scale = Vector2(1.0, 1.0)
	else:
		sprite.modulate = color
		if kind == "sigil":
			sprite.scale = Vector2(1.5, 1.5)
		else:
			sprite.scale = Vector2(0.9, 0.9)
	queue_redraw()


func vacuum_to(target: Node2D) -> void:
	vacuum = true
	vacuum_target = target


func get_label() -> String:
	match kind:
		"item":
			return DB.item_name(item_id, rarity)
		"sigil":
			return "Печать обета"
		"gold":
			return "%d золота" % int(value)
		"heal":
			return "Лечение"
		_:
			return "Опыт"


func _physics_process(delta: float) -> void:
	if collected or game == null:
		return
	t += delta
	var player = game.player
	if player == null or not is_instance_valid(player) or not player.alive:
		return

	var to_player: Vector2 = player.global_position - global_position
	var dist := to_player.length()
	var magnet := float(player.stats.get("magnet", 80.0)) if kind != "sigil" else 9999.0
	if dist < magnet or vacuum:
		var pull_dir := to_player.normalized()
		var speed := 780.0 if (vacuum and dist >= magnet) else lerpf(180.0, 720.0, clampf(1.0 - dist / maxf(1.0, magnet), 0.0, 1.0))
		global_position += pull_dir * speed * delta
		base_y = lerpf(base_y, 0.0, 10.0 * delta)
		sprite.position.y = sin(t * 8.0) * 1.5
		if dist < 28.0:
			_collect()
			return
	else:
		sprite.position = Vector2(sin(t * 1.6) * 1.7, sin(t * 3.1) * 3.2 - 2.0)
		global_position += drift * delta * 0.15
		if t > 70.0:
			var fade := clampf((90.0 - t) / 20.0, 0.0, 1.0)
			var base_col := Color(1, 1, 1) if kind == "item" else color
			sprite.modulate = Color(base_col.r, base_col.g, base_col.b, fade)
			if t > 90.0:
				queue_free()
	sprite.rotation = sin(t * 1.2) * 0.12


func _collect() -> void:
	if collected:
		return
	collected = true
	if game != null and is_instance_valid(game):
		game.collect_pickup(self)
	queue_free()


func _draw() -> void:
	var pulse := 0.5 + 0.5 * sin(t * 3.0)
	var r := 18.0 if kind != "sigil" else 25.0
	draw_circle(Vector2.ZERO, r + pulse * 3.0, Color(color.r, color.g, color.b, 0.10))
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 28, Color(color.r, color.g, color.b, 0.35 + pulse * 0.2), 1.5)
	if kind == "item" or kind == "sigil":
		draw_arc(Vector2.ZERO, r + 5.0, -PI * 0.5, -PI * 0.5 + TAU * 0.7, 28, Color(color.r, color.g, color.b, 0.5), 1.0)

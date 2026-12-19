extends StaticBody2D
## Разрушаемый объект окружения: ящик с припасами или взрывная бочка.
## Ломается от атак игрока; бочка взрывается и бьёт врагов вокруг.

var game: Node
var kind := "crate"
var hp := 24.0
var max_hp := 24.0
var radius := 22.0
var alive := true
var flash := 0.0
var t := 0.0
var accent := Color(1.0, 0.84, 0.42)


func _ready() -> void:
	add_to_group("crates")
	add_to_group("targetable")
	collision_layer = 2
	collision_mask = 0
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = radius
	shape.shape = circle
	add_child(shape)
	t = randf_range(0.0, 4.0)


func setup(cfg: Dictionary, game_ref: Node) -> void:
	game = game_ref
	kind = str(cfg.get("kind", "crate"))
	hp = float(cfg.get("hp", 52.0 if kind == "barrel" else 22.0))
	max_hp = hp
	if game != null and "location" in game:
		accent = game.location.get("palette", {}).get("accent", accent)


func is_targetable() -> bool:
	return alive


func _process(delta: float) -> void:
	t += delta
	if flash > 0.0:
		flash = maxf(0.0, flash - delta)
	queue_redraw()


func take_damage(amount: float, crit: bool = false, _dir: Vector2 = Vector2.ZERO) -> void:
	if not alive:
		return
	hp -= amount
	flash = 0.1
	GameState.total_damage += amount
	if game != null and is_instance_valid(game):
		var color := Color(1.0, 0.9, 0.4) if crit else Color(1.0, 0.95, 0.9)
		game.spawn_damage_number(global_position + Vector2(randf_range(-8, 8), -32), "%d" % int(round(amount)), color, 20 if crit else 15, crit)
		Audio.sfx("hit", -14.0, randf_range(1.1, 1.3), 0.03)
	if hp <= 0.0:
		_die()


func _die() -> void:
	if not alive:
		return
	alive = false
	if game != null and is_instance_valid(game):
		if kind == "barrel":
			# «Ржавый дождь» усиливает взрывы бочек на 30%.
			var power := 1.0
			if game.has_method("barrel_power_mult"):
				power = float(game.barrel_power_mult())
			game.spawn_blast(global_position, 165.0 * power, Color(1.0, 0.55, 0.22), 0.42)
			game.spawn_blast(global_position, 92.0 * power, Color(1.0, 0.9, 0.6), 0.25)
			game.spawn_burst(global_position, Color(1.0, 0.55, 0.25), 26, 360.0, 1.3, 0.6, Vector2(0, 120))
			game.spawn_burst(global_position, Color(0.35, 0.32, 0.3, 0.7), 12, 120.0, 1.9, 0.9, Vector2(0, -40))
			game.shake(9.0 * power)
			game.camera_kick(0.04)
			game.hitstop(0.05)
			Audio.sfx("explosion", -7.0, 0.9, 0.04)
			if game.has_method("damage_enemies_in_radius"):
				game.damage_enemies_in_radius(global_position, 155.0 * power, 48.0 * power, get_instance_id())
			var player = game.player
			if player != null and is_instance_valid(player) and player.alive:
				if player.global_position.distance_to(global_position) <= 118.0 * power:
					player.take_damage(16.0 * power)
		else:
			game.spawn_death_fx(global_position, radius, false)
			game.spawn_burst(global_position, Color(0.62, 0.43, 0.26), 14, 220.0, 0.9, 0.5, Vector2(0, 160))
			game.hitstop(0.02)
			if game.has_method("spawn_crate_loot"):
				game.spawn_crate_loot(global_position)
			Audio.sfx("gate", -12.0, 1.4, 0.03)
		if game.has_method("on_crate_destroyed"):
			game.on_crate_destroyed(kind)
	queue_free()


func _draw() -> void:
	# Тень
	draw_set_transform(Vector2(0, 20), 0.0, Vector2(1.0, 0.42))
	draw_circle(Vector2.ZERO, 28.0, Color(0, 0, 0, 0.34))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if kind == "barrel":
		_draw_barrel()
	else:
		_draw_crate()

	if flash > 0.0:
		draw_circle(Vector2(0, -4), 30.0, Color(1, 1, 1, 0.35 * clampf(flash / 0.1, 0.0, 1.0)))


func _draw_crate() -> void:
	var wood := Color(0.5, 0.33, 0.19)
	var wood_dark := Color(0.3, 0.19, 0.11)
	var wood_light := Color(0.61, 0.42, 0.25)
	draw_rect(Rect2(-23, -28, 46, 46), wood)
	draw_rect(Rect2(-23, -28, 46, 46), Color(0.08, 0.05, 0.04, 0.9), false, 2.5)
	for i in 3:
		draw_line(Vector2(-23, -19 + i * 14), Vector2(23, -19 + i * 14), wood_dark, 2.0)
	draw_line(Vector2(-22, -27), Vector2(22, 17), wood_light, 4.0, true)
	draw_line(Vector2(22, -27), Vector2(-22, 17), wood_dark, 4.0, true)
	# Металлические уголки
	var metal := accent.lerp(Color(1.0, 0.85, 0.5), 0.3)
	for corner in [Vector2(-23, -28), Vector2(13, -28), Vector2(-23, 8), Vector2(13, 8)]:
		draw_rect(Rect2(corner.x, corner.y, 10, 10), metal)
	draw_rect(Rect2(-5, -12, 10, 10), metal.darkened(0.15))


func _draw_barrel() -> void:
	var body := Color(0.34, 0.24, 0.26)
	var body_dark := Color(0.2, 0.14, 0.17)
	var metal := accent.lerp(Color(1.0, 0.82, 0.45), 0.25)
	var pulse := 0.5 + 0.5 * sin(t * 4.0)

	# Бочка (цилиндр)
	draw_rect(Rect2(-18, -34, 36, 48), body)
	draw_rect(Rect2(-18, -34, 7, 48), body.lightened(0.14))
	draw_rect(Rect2(11, -34, 7, 48), body_dark)
	draw_rect(Rect2(-18, -34, 36, 48), Color(0.06, 0.04, 0.05, 0.9), false, 2.5)
	draw_rect(Rect2(-20, -28, 40, 6), metal)
	draw_rect(Rect2(-20, 2, 40, 6), metal)
	# Верхний эллипс
	draw_set_transform(Vector2(0, -34), 0.0, Vector2(1.0, 0.42))
	draw_circle(Vector2.ZERO, 19.0, metal.darkened(0.15))
	draw_circle(Vector2.ZERO, 14.0, body_dark)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Пылающий предупреждающий знак
	draw_circle(Vector2(0, -10), 11.0 + pulse * 1.5, Color(1.0, 0.5, 0.2, 0.22 + pulse * 0.14))
	draw_colored_polygon(PackedVector2Array([
		Vector2(0, -19), Vector2(8, -5), Vector2(3, -5), Vector2(4, 1), Vector2(-4, -4), Vector2(-1, -9), Vector2(-6, -5),
	]), Color(1.0, 0.75, 0.3, 0.95))
	draw_circle(Vector2(0, -9), 3.0, Color(1.0, 0.95, 0.75, 0.9))

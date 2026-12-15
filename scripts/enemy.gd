extends CharacterBody2D
## Враг: преследует игрока, бьёт вблизи или стреляет, дропает опыт/золото/предметы.

var game: Node
var config: Dictionary = {}
var max_hp := 20.0
var hp := 20.0
var speed := 60.0
var damage := 6.0
var xp_value := 4.0
var gold_value := 1
var radius := 15.0
var display_scale := 1.0
var ranged := false
var keep_distance := 220.0
var shot_cooldown := 2.2
var shot_speed := 240.0
var shot_damage := 8.0
var shot_color := Color(0.8, 1.0, 0.8)
var elite := false

var alive := true
var flash := 0.0
var touch_cd := 0.0
var shot_cd := 0.0
var bob_t := 0.0
var strafe_sign := 1.0

var sprite: Sprite2D
var collision: CollisionShape2D


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("targetable")
	sprite = $Sprite
	collision = $Collision


func setup(cfg: Dictionary, game_ref: Node) -> void:
	game = game_ref
	config = cfg.duplicate(true)
	max_hp = float(config.get("hp", 24.0))
	hp = max_hp
	speed = float(config.get("speed", 60.0))
	damage = float(config.get("damage", 6.0))
	xp_value = float(config.get("xp", 4.0))
	gold_value = int(config.get("gold", 1))
	radius = float(config.get("radius", 15.0))
	display_scale = float(config.get("scale", 1.0))
	ranged = bool(config.get("ranged", false))
	keep_distance = float(config.get("keep_distance", 220.0))
	shot_cooldown = float(config.get("shot_cooldown", 2.2))
	shot_speed = float(config.get("shot_speed", 240.0))
	shot_damage = float(config.get("shot_damage", 8.0))
	shot_color = config.get("shot_color", Color(0.8, 1.0, 0.8))
	elite = bool(config.get("elite", false))
	strafe_sign = 1.0 if randf() < 0.5 else -1.0
	shot_cd = randf_range(0.4, 1.6)
	touch_cd = randf_range(0.1, 0.5)

	var tex_path := str(config.get("sprite", "res://art/enemy_slime.svg"))
	if ResourceLoader.exists(tex_path):
		sprite.texture = load(tex_path)
	sprite.scale = Vector2(display_scale, display_scale)
	if config.has("tint"):
		sprite.modulate = config["tint"]
	var circle := CircleShape2D.new()
	circle.radius = radius
	collision.shape = circle
	$Bar.radius = radius
	$Bar.elite = elite
	$Bar.queue_redraw()

	sprite.scale = Vector2(display_scale * 0.2, display_scale * 0.2)
	var tween := create_tween()
	tween.tween_property(sprite, "scale", Vector2(display_scale, display_scale), 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	queue_redraw()


func is_targetable() -> bool:
	return alive


func _draw() -> void:
	draw_set_transform(Vector2(0, radius * 0.9), 0.0, Vector2(1.0, 0.42))
	draw_circle(Vector2.ZERO, radius + 4.0, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _physics_process(delta: float) -> void:
	if not alive or game == null:
		return
	var player = game.player
	if player == null or not is_instance_valid(player) or not player.alive:
		return

	flash = maxf(0.0, flash - delta)
	touch_cd = maxf(0.0, touch_cd - delta)
	bob_t += delta * 5.0

	var to_player: Vector2 = player.global_position - global_position
	var dist := to_player.length()
	var dir := to_player.normalized() if dist > 1.0 else Vector2.RIGHT
	var move_dir := dir

	if ranged:
		if dist < keep_distance * 0.8:
			move_dir = -dir
		elif dist < keep_distance:
			move_dir = dir.rotated(PI * 0.5) * strafe_sign * 0.55
		shot_cd -= delta
		if shot_cd <= 0.0 and dist < 520.0:
			_shoot(player, dir)
	else:
		if dist < radius + 30.0:
			move_dir = dir.rotated(PI * 0.5) * strafe_sign * 0.4
			if touch_cd <= 0.0:
				player.take_damage(damage)
				touch_cd = 0.9

	velocity = move_dir * speed
	move_and_slide()

	if game.has_method("clamp_to_level"):
		global_position = game.clamp_to_level(global_position, maxf(8.0, radius * 0.35))
	else:
		var arena := Rect2(Vector2(40, 40), game.arena_size - Vector2(80, 80))
		global_position = global_position.clamp(arena.position, arena.end)

	if absf(dir.x) > 0.1:
		sprite.flip_h = dir.x < 0.0
	sprite.position.y = sin(bob_t) * 2.0
	if flash > 0.0:
		sprite.modulate = Color(2.2, 2.2, 2.2)
	else:
		sprite.modulate = Color(1, 1, 1)
	$Bar.queue_redraw()


func _shoot(_player: Node2D, dir: Vector2) -> void:
	shot_cd = shot_cooldown * randf_range(0.85, 1.25)
	if game == null:
		return
	game.spawn_projectile({
		"pos": global_position + dir * (radius + 8.0),
		"dir": dir,
		"team": "enemy",
		"damage": shot_damage,
		"crit": false,
		"speed": shot_speed,
		"radius": 9.0,
		"pierce": 0,
		"texture": "res://art/proj_bolt.svg",
		"color": shot_color,
		"ttl": 2.6,
	})
	Audio.sfx("shoot", -16.0, 0.7, 0.08)


func take_damage(amount: float, crit: bool = false, _dir: Vector2 = Vector2.ZERO) -> void:
	if not alive:
		return
	hp -= amount
	GameState.total_damage += amount
	flash = 0.09
	if game != null:
		var offset := Vector2(randf_range(-8, 8), -radius - 16.0 + randf_range(-4, 4))
		var color := Color(1.0, 0.9, 0.4) if crit else Color(1.0, 0.95, 0.9)
		game.spawn_damage_number(global_position + offset, "%d" % int(round(amount)), color, 22 if crit else 16, crit)
		Audio.sfx("hit", -13.0, randf_range(0.9, 1.15), 0.03)
		var player = game.player
		if player != null and is_instance_valid(player):
			var lifesteal := float(player.stats.get("lifesteal", 0.0))
			if lifesteal > 0.0:
				player.heal(lifesteal)
	$Bar.queue_redraw()
	if hp <= 0.0:
		_die()


func _die() -> void:
	if not alive:
		return
	alive = false
	if game != null:
		game.on_enemy_killed(self)
		_drop_loot()
		game.spawn_death_fx(global_position, radius, elite)
	queue_free()


func _drop_loot() -> void:
	if game == null:
		return
	game.spawn_pickup({
		"type": "xp",
		"pos": global_position + Vector2(randf_range(-8, 8), randf_range(-8, 8)),
		"value": xp_value,
	})
	if randf() < 0.55:
		game.spawn_pickup({
			"type": "gold",
			"pos": global_position + Vector2(randf_range(-14, 14), randf_range(-14, 14)),
			"value": gold_value,
		})
	if randf() < 0.05:
		game.spawn_pickup({"type": "heal", "pos": global_position, "value": 14.0})

	if elite and game.needs_sigils():
		game.spawn_pickup({"type": "sigil", "pos": global_position + Vector2(0, -20)})

	if GameState.character_allows_enemy_drops():
		var chance := float(GameState.stats.get("loot_chance", 0.05))
		if elite:
			chance = 1.0
		if randf() < chance:
			var rarity := DB.roll_rarity(GameState.rng)
			if elite:
				rarity = maxi(rarity, 1)
			game.spawn_pickup({
				"type": "item",
				"pos": global_position + Vector2(randf_range(-10, 10), -26),
				"item_id": DB.random_item_id(GameState.rng),
				"rarity": rarity,
				"source": "drop",
			})

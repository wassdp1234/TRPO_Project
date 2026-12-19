extends CharacterBody2D
## Враг: преследует игрока, бьёт вблизи или стреляет, дропает опыт/золото/предметы.
## Особые повадки: Бегун делает рывки, Скелет-лучник — веер из трёх стрел,
## Громила и Клятвоносец — площадную волну, Бомбист взрывается при смерти,
## а Слизень при гибели распадается на двух малых.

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

## Повадки
var dash_every := 0.0
var dash_range := 360.0
var dash_speed_mult := 3.0
var dash_cd := 0.0
var dash_windup := 0.0
var dash_time := 0.0
var dash_dir := Vector2.RIGHT
var slam_every := 0.0
var slam_radius := 0.0
var slam_damage := 0.0
var slam_cd := 0.0
var slam_windup := 0.0
var fan_every := 0
var fan_count := 3
var fan_spread := 0.26
var shot_index := 0
var explode_radius := 0.0
var explode_damage := 0.0
var split_count := 0
var split_type := "slimelet"
var no_split := false
## Элитный модификатор ("shield", "venom", "necro", "volatile"), владелец волны алтаря
## и флаг стража врат.
var elite_mod := ""
var altar_owner := 0
var gatekeeper := false

var sprite: Sprite2D
var collision: CollisionShape2D
var squash_tween: Tween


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
	dash_every = float(config.get("dash_every", 0.0))
	dash_range = float(config.get("dash_range", 360.0))
	dash_speed_mult = float(config.get("dash_speed_mult", 3.0))
	slam_every = float(config.get("slam_every", 0.0))
	slam_radius = float(config.get("slam_radius", 96.0))
	slam_damage = float(config.get("slam_damage", 14.0))
	fan_every = int(config.get("fan_every", 0))
	fan_count = int(config.get("fan_count", 3))
	fan_spread = float(config.get("fan_spread", 0.26))
	explode_radius = float(config.get("explode_radius", 0.0))
	explode_damage = float(config.get("explode_damage", 16.0))
	split_count = int(config.get("split", 0))
	split_type = str(config.get("split_type", "slimelet"))
	no_split = bool(config.get("no_split", false))
	elite_mod = str(config.get("elite_mod", ""))
	altar_owner = int(config.get("altar_owner", 0))
	gatekeeper = bool(config.get("gatekeeper", false))

	# Элитные модификаторы (встречаются у лидеров отрядов).
	if elite_mod != "" and DB.ELITE_MODS.has(elite_mod):
		var mod_cfg: Dictionary = DB.ELITE_MODS[elite_mod]
		max_hp *= float(mod_cfg.get("hp_mult", 1.0))
		hp = max_hp
		damage *= float(mod_cfg.get("damage_mult", 1.0))
		config["tint"] = mod_cfg.get("tint", Color(1, 1, 1))
		elite = true
		if elite_mod == "necro" and split_count <= 0:
			split_count = 2
			split_type = "slimelet"
		elif elite_mod == "volatile" and explode_radius <= 0.0:
			explode_radius = 110.0
			explode_damage = 14.0

	strafe_sign = 1.0 if randf() < 0.5 else -1.0
	shot_cd = randf_range(0.4, 1.6)
	touch_cd = randf_range(0.1, 0.5)
	dash_cd = dash_every * randf_range(0.35, 0.8) if dash_every > 0.0 else 0.0
	slam_cd = slam_every * randf_range(0.3, 0.75) if slam_every > 0.0 else 0.0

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
	if float(game.get("freeze_t")) > 0.0:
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

	# --- Рывок Бегуна ---
	if dash_windup > 0.0:
		dash_windup -= delta
		if dash_windup <= 0.0:
			dash_dir = dir
			dash_time = 0.3
	elif dash_time > 0.0:
		dash_time -= delta
		velocity = dash_dir * speed * dash_speed_mult
		move_and_slide()
		_clamp_and_visual(dir)
		return
	elif dash_every > 0.0 and dist < dash_range and dist > 70.0:
		dash_cd -= delta
		if dash_cd <= 0.0:
			dash_cd = dash_every
			dash_windup = 0.34
			velocity = Vector2.ZERO
			move_and_slide()
			_clamp_and_visual(dir)
			return

	# --- Площадной удар Громилы / Клятвоносца ---
	if slam_windup > 0.0:
		slam_windup -= delta
		velocity = Vector2.ZERO
		move_and_slide()
		_clamp_and_visual(dir)
		return
	if slam_every > 0.0 and dist < 175.0:
		slam_cd -= delta
		if slam_cd <= 0.0:
			slam_cd = slam_every
			slam_windup = 0.72
			game.spawn_telegraph(global_position, slam_radius, slam_damage, 0.72, Color(1.0, 0.5, 0.3))
			velocity = Vector2.ZERO
			move_and_slide()
			_clamp_and_visual(dir)
			return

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
	_clamp_and_visual(dir)


func _clamp_and_visual(dir: Vector2) -> void:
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
	elif dash_windup > 0.0 or slam_windup > 0.0:
		var pulse := 0.6 + 0.4 * sin(bob_t * 5.0)
		sprite.modulate = Color(1.0 + 0.7 * pulse, 0.85, 0.75)
	else:
		sprite.modulate = config.get("tint", Color(1, 1, 1)) if config.has("tint") else Color(1, 1, 1)
	$Bar.queue_redraw()


func _shoot(_player: Node2D, dir: Vector2) -> void:
	shot_cd = shot_cooldown * randf_range(0.85, 1.25)
	if game == null:
		return
	shot_index += 1
	if fan_every > 0 and shot_index % fan_every == 0:
		for i in fan_count:
			var off := (float(i) - float(fan_count - 1) * 0.5) * fan_spread
			_spawn_arrow(dir.rotated(off), shot_damage * 0.85, 1.05)
		Audio.sfx("shoot", -15.0, 0.62, 0.09)
	else:
		_spawn_arrow(dir, shot_damage, 1.2)


func _spawn_arrow(dir: Vector2, dmg: float, scale_r: float) -> void:
	game.spawn_projectile({
		"pos": global_position + dir * (radius + 8.0),
		"dir": dir,
		"team": "enemy",
		"damage": dmg,
		"crit": false,
		"speed": shot_speed,
		"radius": 9.0 * scale_r,
		"pierce": 0,
		"texture": "res://art/proj_bolt.svg",
		"color": shot_color,
		"ttl": 2.6,
	})


func _play_squash(strength: float) -> void:
	if sprite == null:
		return
	if squash_tween != null and squash_tween.is_valid():
		squash_tween.kill()
	sprite.scale = Vector2(display_scale * (1.0 + strength), display_scale * (1.0 - strength * 0.75))
	squash_tween = create_tween()
	squash_tween.tween_property(sprite, "scale", Vector2(display_scale, display_scale), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func take_damage(amount: float, crit: bool = false, _dir: Vector2 = Vector2.ZERO) -> void:
	if not alive:
		return
	hp -= amount
	GameState.total_damage += amount
	flash = 0.09
	_play_squash(0.22 if crit else 0.13)
	if game != null:
		var offset := Vector2(randf_range(-8, 8), -radius - 16.0 + randf_range(-4, 4))
		var color := Color(1.0, 0.9, 0.4) if crit else Color(1.0, 0.95, 0.9)
		game.spawn_damage_number(global_position + offset, "%d" % int(round(amount)), color, 22 if crit else 16, crit)
		game.spawn_burst(global_position, Color(1.0, 0.82, 0.38) if crit else Color(1.0, 0.9, 0.75), 5 if crit else 3, 150.0, 0.55, 0.28, Vector2(0, 140))
		game.hitstop(0.04 if crit else 0.016)
		if crit:
			game.camera_kick(0.014)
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
		var tint: Color = config.get("tint", Color(1, 1, 1))
		var body_col := Color(0.86, 0.62, 0.42).lerp(tint, 0.55)
		game.spawn_burst(global_position, body_col, 14 if (elite or gatekeeper) else 8, 240.0 if (elite or gatekeeper) else 180.0, 1.1 if (elite or gatekeeper) else 0.72, 0.5)
		if elite or gatekeeper:
			game.hitstop(0.05)
			game.camera_kick(0.02)
		# Бомбист взрывается при гибели.
		if explode_radius > 0.0:
			game.spawn_blast(global_position, explode_radius, Color(1.0, 0.55, 0.2), 0.38)
			game.spawn_burst(global_position, Color(1.0, 0.55, 0.2), 22, 300.0, 1.25, 0.55, Vector2(0, 120))
			game.spawn_burst(global_position, Color(0.4, 0.36, 0.34, 0.7), 10, 110.0, 1.7, 0.85, Vector2(0, -50))
			game.shake(6.0)
			game.camera_kick(0.03)
			game.hitstop(0.04)
			Audio.sfx("explosion", -9.0, 0.95, 0.04)
			var player = game.player
			if player != null and is_instance_valid(player) and player.alive:
				if player.global_position.distance_to(global_position) <= explode_radius + 14.0:
					player.take_damage(explode_damage)
		# Слизень распадается на малых.
		if split_count > 0 and not no_split and game.has_method("spawn_enemy"):
			for i in split_count:
				var ang := TAU * float(i) / float(split_count) + randf_range(-0.3, 0.3)
				game.spawn_enemy(split_type, global_position + Vector2.RIGHT.rotated(ang) * 26.0, {"no_split": true})
	queue_free()


func _drop_loot() -> void:
	if game == null:
		return
	game.spawn_pickup({
		"type": "xp",
		"pos": global_position + Vector2(randf_range(-8, 8), randf_range(-8, 8)),
		"value": xp_value,
	})
	if gold_value > 0 and randf() < 0.55:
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

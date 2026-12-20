extends CharacterBody2D
## Караван Мародёра: идёт по маршруту, отстреливается и рассыпает товар при уничтожении.

var game: Node
var route := PackedVector2Array()
var route_index := 1
var speed := 76.0
var max_hp := 200.0
var hp := 200.0
var radius := 30.0
var damage := 8.0
var shot_cooldown := 2.7
var shot_cd := 1.2
var fire_range := 660.0
var alive := true
var flash := 0.0
var bleed_t := 0.0
var bleed_dps := 0.0
var marked_t := 0.0
var muzzle_t := 0.0
var bob_t := 0.0
var aim_dir := Vector2.LEFT

var sprite: Sprite2D
var collision: CollisionShape2D
var bar: Node2D
var tag: Label


func _ready() -> void:
	add_to_group("caravans")
	add_to_group("targetable")
	sprite = $Sprite
	collision = $Collision
	bar = $Bar
	tag = Label.new()
	tag.text = "КАРАВАН"
	tag.size = Vector2(160, 18)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.add_theme_font_size_override("font_size", 11)
	tag.add_theme_color_override("font_color", Color(1.0, 0.84, 0.42))
	tag.add_theme_constant_override("outline_size", 4)
	tag.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.z_index = 1
	add_child(tag)


func setup(cfg: Dictionary, game_ref: Node) -> void:
	game = game_ref
	route = cfg.get("route", PackedVector2Array())
	if route.size() > 0:
		global_position = route[0]
	if route.size() < 2:
		route = PackedVector2Array([global_position, global_position + Vector2(400, 0)])
	route_index = 1
	speed = float(cfg.get("speed", 76.0))
	max_hp = float(cfg.get("hp", 200.0))
	hp = max_hp
	damage = float(cfg.get("damage", 8.0))
	shot_cooldown = float(cfg.get("shot_cooldown", 2.7))
	shot_cd = randf_range(0.9, 1.7)
	fire_range = float(cfg.get("range", 660.0))
	radius = float(cfg.get("radius", 30.0))

	var tex_path := "res://art/caravan.svg"
	if ResourceLoader.exists(tex_path):
		sprite.texture = load(tex_path)
	sprite.scale = Vector2(1.05, 1.05)

	var circle := CircleShape2D.new()
	circle.radius = radius
	collision.shape = circle
	bar.radius = radius
	bar.queue_redraw()
	tag.position = Vector2(-80, -radius - 62)
	queue_redraw()


func is_targetable() -> bool:
	return alive


func _physics_process(delta: float) -> void:
	if not alive or game == null:
		return
	if marked_t > 0.0:
		marked_t = maxf(0.0, marked_t - delta)
	if bleed_t > 0.0:
		var tick := minf(delta, bleed_t)
		bleed_t -= delta
		hp -= bleed_dps * tick
		GameState.total_damage += bleed_dps * tick
		if hp <= 0.0:
			_die()
			return
	if float(game.get("freeze_t")) > 0.0:
		return

	flash = maxf(0.0, flash - delta)
	muzzle_t = maxf(0.0, muzzle_t - delta)
	bob_t += delta * 4.0
	_follow_route(delta)

	var player = game.player
	if player != null and is_instance_valid(player) and player.alive:
		var to_player: Vector2 = player.global_position - global_position
		if to_player.length() > 1.0:
			aim_dir = to_player.normalized()
		if to_player.length() <= fire_range:
			shot_cd -= delta
			if shot_cd <= 0.0:
				_fire_volley(player)

	if absf(aim_dir.x) > 0.08:
		sprite.flip_h = aim_dir.x < 0.0
	sprite.position.y = sin(bob_t) * 1.2
	if flash > 0.0:
		sprite.modulate = Color(2.2, 2.2, 2.2)
	else:
		sprite.modulate = Color(1, 1, 1)
	bar.queue_redraw()
	queue_redraw()


func _follow_route(delta: float) -> void:
	if route.size() < 2:
		return
	var target := route[route_index % route.size()]
	var step := speed * delta
	if global_position.distance_to(target) <= maxf(step, 2.0):
		global_position = target
		route_index = (route_index + 1) % route.size()
	else:
		global_position = global_position.move_toward(target, step)


func _fire_volley(player: Node2D) -> void:
	shot_cd = shot_cooldown * randf_range(0.9, 1.15)
	if game == null:
		return
	var base_dir: Vector2 = (player.global_position - global_position).normalized()
	var count := 3
	for i in count:
		var offset := (float(i) - float(count - 1) * 0.5) * 0.1
		var dir := base_dir.rotated(offset)
		game.spawn_projectile({
			"pos": global_position + dir * (radius + 8.0),
			"dir": dir,
			"team": "enemy",
			"damage": damage,
			"crit": false,
			"speed": 270.0,
			"radius": 8.0,
			"pierce": 0,
			"texture": "res://art/proj_bolt.svg",
			"color": Color(1.0, 0.82, 0.4),
			"ttl": 3.1,
			"spin": 4.0,
		})
	game.spawn_muzzle(global_position + base_dir * (radius + 12.0), Color(1.0, 0.82, 0.4))
	Audio.sfx("shoot", -14.0, 0.78, 0.05)
	muzzle_t = 0.12


func take_damage(amount: float, crit: bool = false, _dir: Vector2 = Vector2.ZERO) -> void:
	if not alive:
		return
	var final_amount := amount
	if marked_t > 0.0:
		final_amount *= 1.25
	if GameState.has_legendary("fang"):
		bleed_dps = maxf(bleed_dps, 6.0)
		bleed_t = maxf(bleed_t, 3.0)
	hp -= final_amount
	GameState.total_damage += final_amount
	flash = 0.09
	if crit and hp > 0.0 and GameState.has_legendary("eye"):
		marked_t = 4.0
	if game != null:
		game.spawn_burst(global_position, Color(1.0, 0.85, 0.5), 4, 150.0, 0.6, 0.28, Vector2(0, 120))
		game.hitstop(0.015)
		var offset := Vector2(randf_range(-10, 10), -radius - 30.0 + randf_range(-4, 4))
		var color := Color(1.0, 0.85, 0.35) if crit else Color(1.0, 0.95, 0.9)
		game.spawn_damage_number(global_position + offset, "%d" % int(round(amount)), color, 22 if crit else 16, crit)
		Audio.sfx("hit", -13.0, randf_range(0.8, 1.0), 0.03)
		var player = game.player
		if player != null and is_instance_valid(player):
			var lifesteal := float(player.stats.get("lifesteal", 0.0))
			if lifesteal > 0.0:
				player.drain_health(lifesteal)
	bar.queue_redraw()
	if hp <= 0.0:
		_die()


func _die() -> void:
	if not alive:
		return
	alive = false
	if game != null:
		game.on_caravan_destroyed(self)
		game.spawn_burst(global_position, Color(1.0, 0.75, 0.35), 22, 300.0, 1.2, 0.6, Vector2(0, 140))
		game.camera_kick(0.03)
		game.hitstop(0.04)
		_drop_loot()
		game.spawn_death_fx(global_position, radius, false)
		game.spawn_blast(global_position, radius * 2.6, Color(1.0, 0.78, 0.32), 0.45)
		game.shake(9.0)
	Audio.sfx("explosion", -8.0, 0.85, 0.04)
	queue_free()


func _drop_loot() -> void:
	if game == null:
		return
	var count := int(DB.CARAVAN.get("reward_items", 2))
	for i in count:
		var rarity := DB.roll_rarity(GameState.rng)
		if i == 0:
			rarity = maxi(rarity, 1)
		game.spawn_pickup({
			"type": "item",
			"pos": global_position + Vector2(randf_range(-26, 26), randf_range(-18, 18)),
			"item_id": DB.random_item_id(GameState.rng),
			"rarity": rarity,
			"source": "caravan",
		})
	for i in 2:
		game.spawn_pickup({
			"type": "gold",
			"pos": global_position + Vector2(randf_range(-30, 30), randf_range(-20, 20)),
			"value": GameState.rng.randi_range(int(DB.CARAVAN.get("gold_min", 8)), int(DB.CARAVAN.get("gold_max", 15))),
		})
	for i in 2:
		game.spawn_pickup({
			"type": "xp",
			"pos": global_position + Vector2(randf_range(-24, 24), randf_range(-16, 16)),
			"value": 8.0,
		})
	if GameState.rng.randf() < 0.35:
		game.spawn_pickup({
			"type": "heal",
			"pos": global_position + Vector2(0, 20),
			"value": 18.0,
		})


func _draw() -> void:
	draw_set_transform(Vector2(0, radius * 0.9), 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, radius + 10.0, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var mount := Vector2(0, -10)
	var tip := mount + aim_dir * 34.0
	draw_line(mount, tip, Color(0.18, 0.14, 0.12), 7.0)
	draw_line(mount, tip, Color(0.75, 0.62, 0.42), 3.5)
	draw_circle(tip, 5.0, Color(0.95, 0.72, 0.3))
	draw_circle(tip, 2.2, Color(1.0, 0.95, 0.7))
	if muzzle_t > 0.0:
		var a := clampf(muzzle_t / 0.12, 0.0, 1.0)
		draw_circle(tip + aim_dir * 6.0, 10.0 * a, Color(1.0, 0.8, 0.35, 0.7 * a))

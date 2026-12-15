extends CharacterBody2D
## Босс локации. Три уникальные атаки: веер снарядов, слэм по площади и призыв свиты.

var game: Node
var config: Dictionary = {}
var max_hp := 1000.0
var hp := 1000.0
var speed := 50.0
var radius := 46.0
var display_scale := 1.6
var color := Color(1, 0.5, 0.2)

var alive := true
var intro_t := 1.3
var attack_cd := 2.6
var attack_index := 0
var contact_cd := 0.0
var flash := 0.0
var phase := 1
var bob_t := 0.0

var sprite: Sprite2D
var collision: CollisionShape2D


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("boss")
	add_to_group("targetable")
	sprite = $Sprite
	collision = $Collision


func setup(cfg: Dictionary, game_ref: Node) -> void:
	game = game_ref
	config = cfg.duplicate(true)
	max_hp = float(config.get("hp", 1000.0))
	hp = max_hp
	speed = float(config.get("speed", 50.0))
	radius = float(config.get("radius", 46.0))
	display_scale = float(config.get("scale", 1.6))
	color = config.get("color", Color(1, 0.5, 0.2))
	var tex := str(config.get("sprite", "res://art/boss_colossus.svg"))
	if ResourceLoader.exists(tex):
		sprite.texture = load(tex)
	sprite.scale = Vector2(display_scale * 0.25, display_scale * 0.25)
	sprite.modulate = config.get("tint", Color.WHITE)
	var circle := CircleShape2D.new()
	circle.radius = radius
	collision.shape = circle
	var tween := create_tween()
	tween.tween_property(sprite, "scale", Vector2(display_scale, display_scale), 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	queue_redraw()


func is_targetable() -> bool:
	return alive


func _physics_process(delta: float) -> void:
	if not alive or game == null:
		return
	flash = maxf(0.0, flash - delta)
	contact_cd = maxf(0.0, contact_cd - delta)
	bob_t += delta * 1.2
	if intro_t > 0.0:
		intro_t -= delta
		sprite.position.y = sin(bob_t * 2.0) * 2.0
		return

	var player = game.player
	if player == null or not is_instance_valid(player) or not player.alive:
		return
	var to_player: Vector2 = player.global_position - global_position
	var dist := to_player.length()
	var dir := to_player.normalized() if dist > 1.0 else Vector2.RIGHT

	var desired := dir
	if dist < 150.0:
		desired = dir.rotated(PI * 0.5) * 0.4
	velocity = desired * speed
	move_and_slide()
	if game.has_method("clamp_to_level"):
		global_position = game.clamp_to_level(global_position, radius * 0.5)
	else:
		var arena := Rect2(Vector2(80, 80), game.arena_size - Vector2(160, 160))
		global_position = global_position.clamp(arena.position, arena.end)

	if absf(dir.x) > 0.1:
		sprite.flip_h = dir.x < 0.0
	sprite.position.y = sin(bob_t * 2.2) * 4.0 - 4.0
	if flash > 0.0:
		sprite.modulate = Color(2.4, 2.4, 2.4)
	else:
		sprite.modulate = config.get("tint", Color.WHITE)

	if dist < radius + 34.0 and contact_cd <= 0.0:
		player.take_damage(18.0 + 4.0 * (phase - 1))
		contact_cd = 1.0

	attack_cd -= delta
	if attack_cd <= 0.0:
		_perform_attack(attack_index)
		attack_index = (attack_index + 1) % 3
		var cycle := float(config.get("cycle", 3.0))
		attack_cd = cycle * (0.74 if phase == 2 else 1.0)
	queue_redraw()


func _perform_attack(index: int) -> void:
	match index:
		0:
			_attack_radial()
		1:
			_attack_slam()
		_:
			_attack_summon()


func _attack_radial() -> void:
	var count := int(config.get("radial_count", 12)) + (6 if phase == 2 else 0)
	var speed_p := float(config.get("radial_speed", 200.0))
	var dmg := float(config.get("radial_damage", 10.0))
	var offset := randf() * TAU
	for i in count:
		var angle := offset + TAU * float(i) / float(count)
		var dir := Vector2.RIGHT.rotated(angle)
		game.spawn_projectile({
			"pos": global_position + dir * (radius + 12.0),
			"dir": dir,
			"team": "enemy",
			"damage": dmg,
			"speed": speed_p,
			"radius": 12.0,
			"texture": "res://art/proj_orb.svg",
			"color": color,
			"ttl": 4.0,
		})
	Audio.sfx("boss_shot", -7.0, 0.7, 0.03)
	game.spawn_muzzle(global_position, color)
	game.shake(5.0)
	flash = 0.12


func _attack_slam() -> void:
	var player = game.player
	if player == null or not is_instance_valid(player):
		return
	var count := int(config.get("slam_count", 2)) + (1 if phase == 2 else 0)
	var radius_p := float(config.get("slam_radius", 95.0))
	var dmg := float(config.get("slam_damage", 22.0))
	var center: Vector2 = player.global_position
	for i in count:
		var offset := Vector2.ZERO
		if i > 0:
			offset = Vector2.RIGHT.rotated(randf() * TAU) * randf_range(70.0, 170.0)
		game.spawn_telegraph(center + offset, radius_p, dmg, 0.85 + i * 0.16, color)
	flash = 0.15
	game.shake(4.0)
	Audio.sfx("roar", -12.0, 1.2, 0.04)


func _attack_summon() -> void:
	var count := int(config.get("summon_count", 3))
	var types: Array = config.get("summon_types", ["runner"])
	for i in count:
		var angle := TAU * float(i) / float(maxi(1, count)) + randf() * 0.4
		var pos := global_position + Vector2.RIGHT.rotated(angle) * randf_range(110.0, 190.0)
		if game.has_method("clamp_to_level"):
			pos = game.clamp_to_level(pos, 44.0)
		else:
			pos = pos.clamp(Vector2(90, 90), game.arena_size - Vector2(90, 90))
		game.spawn_enemy(str(types[i % types.size()]), pos, {"summoned": true})
	Audio.sfx("gate", -10.0, 0.8, 0.02)
	var player = game.player
	if player != null and is_instance_valid(player):
		for i in 2 + (2 if phase == 2 else 0):
			var offset := Vector2.RIGHT.rotated(randf() * TAU) * randf_range(30.0, 160.0)
			game.spawn_telegraph(player.global_position + offset, 78.0, 16.0 + 4.0 * (phase - 1), 1.1, color)
	flash = 0.12
	game.shake(3.0)


func take_damage(amount: float, crit: bool = false, _dir: Vector2 = Vector2.ZERO) -> void:
	if not alive:
		return
	hp -= amount
	GameState.total_damage += amount
	flash = 0.09
	if game != null:
		var offset := Vector2(randf_range(-22, 22), randf_range(-50, -20))
		var dcolor := Color(1.0, 0.85, 0.3) if crit else Color(1.0, 0.95, 0.9)
		game.spawn_damage_number(global_position + offset, "%d" % int(round(amount)), dcolor, 26 if crit else 20, crit)
		game.update_boss_hp(maxf(0.0, hp), max_hp)
		var player = game.player
		if player != null and is_instance_valid(player):
			var lifesteal := float(player.stats.get("lifesteal", 0.0))
			if lifesteal > 0.0:
				player.heal(lifesteal)
		Audio.sfx("hit", -10.0, 0.7, 0.05)
	if phase == 1 and hp > 0.0 and hp <= max_hp * 0.5:
		_enter_phase_two()
	if hp <= 0.0:
		_die()


func _enter_phase_two() -> void:
	phase = 2
	attack_cd = 0.9
	if game != null:
		game.on_boss_phase_two()
	Audio.sfx("roar", -4.0, 0.75, 0.02)
	game.shake(16.0)


func _die() -> void:
	if not alive:
		return
	alive = false
	if game != null:
		game.on_boss_defeated(self)
		for i in 5:
			var offset := Vector2.RIGHT.rotated(randf() * TAU) * randf_range(20.0, 90.0)
			game.spawn_blast(global_position + offset, randf_range(50.0, 130.0), color)
		game.shake(20.0)
	queue_free()


func _draw() -> void:
	var pulse := 0.5 + 0.5 * sin(bob_t * 2.0)
	draw_set_transform(Vector2(0, radius + 8.0), 0.0, Vector2(1.0, 0.34))
	draw_circle(Vector2.ZERO, radius * 1.5, Color(0, 0, 0, 0.4))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_arc(Vector2.ZERO, radius + 26.0 + pulse * 8.0, 0.0, TAU, 48, Color(color.r, color.g, color.b, 0.12 + pulse * 0.12), 2.0)
	var ratio := clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)
	draw_arc(Vector2.ZERO, radius + 34.0, -PI * 0.5, -PI * 0.5 + TAU * ratio, 48, Color(color.r, color.g, color.b, 0.5), 3.0)

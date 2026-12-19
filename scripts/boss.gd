extends CharacterBody2D
## Босс локации. Набор атак задаётся в конфиге (`attacks`): веер снарядов,
## слэм по площади, призыв свиты, рывок-таран, спиральный обстрел и крестовой залп.
## На половине HP босс входит во вторую фазу: атаки чаще и плотнее.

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
var dash_windup := 0.0
var dash_time := 0.0
var dash_dir := Vector2.RIGHT
var bleed_t := 0.0
var bleed_dps := 0.0
var marked_t := 0.0
## «Эхо Хранителя»: следующая атака — повтор предыдущей.
var echo_skip := false

var sprite: Sprite2D
var collision: CollisionShape2D
var squash_tween: Tween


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


func _attack_list() -> Array:
	var list: Array = config.get("attacks", ["radial", "slam", "summon"])
	return list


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
		if game != null:
			game.update_boss_hp(maxf(0.0, hp), max_hp)
		if hp <= 0.0:
			_die()
			return
	if float(game.get("freeze_t")) > 0.0:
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

	# --- Рывок-таран ---
	if dash_windup > 0.0:
		dash_windup -= delta
		velocity = Vector2.ZERO
		move_and_slide()
		_clamp_boss()
		_update_visual(dir)
		if dash_windup <= 0.0:
			dash_dir = dir
			dash_time = 0.55
		return
	if dash_time > 0.0:
		dash_time -= delta
		velocity = dash_dir * float(config.get("charge_speed", 600.0))
		move_and_slide()
		_clamp_boss()
		_update_visual(dir)
		if dist < radius + 46.0 and contact_cd <= 0.0:
			player.take_damage(float(config.get("charge_damage", 24.0)) + 4.0 * float(phase - 1))
			contact_cd = 1.0
		return

	var desired := dir
	if dist < 150.0:
		desired = dir.rotated(PI * 0.5) * 0.4
	velocity = desired * speed
	move_and_slide()
	_clamp_boss()

	if dist < radius + 34.0 and contact_cd <= 0.0:
		player.take_damage(18.0 + 4.0 * float(phase - 1))
		contact_cd = 1.0

	attack_cd -= delta
	if attack_cd <= 0.0:
		_do_next_attack()
	_update_visual(dir)


## Выполнить следующую атаку по циклу. При погоде «Эхо Хранителя» каждая атака
## повторяется дважды: удар, короткая пауза, затем его эхо.
func _do_next_attack() -> void:
	var attacks := _attack_list()
	var idx := clampi(attack_index, 0, maxi(0, attacks.size() - 1))
	_perform_attack(idx)
	var cycle := float(config.get("cycle", 3.0))
	var echo: bool = game != null and game.has_method("has_weather") and game.has_weather("keeper_echo")
	if echo and not echo_skip:
		echo_skip = true
		var bcol: Color = config.get("color", Color(1.0, 0.6, 0.3))
		if game != null and game.has_method("spawn_blast"):
			game.spawn_blast(global_position, radius * 2.2, bcol, 0.35)
		attack_cd = cycle * 0.38 * (0.74 if phase == 2 else 1.0)
		return
	echo_skip = false
	attack_index = (attack_index + 1) % maxi(1, attacks.size())
	attack_cd = cycle * (0.74 if phase == 2 else 1.0)


func _update_visual(dir: Vector2) -> void:
	if absf(dir.x) > 0.1:
		sprite.flip_h = dir.x < 0.0
	sprite.position.y = sin(bob_t * 2.2) * 4.0 - 4.0
	if flash > 0.0 or dash_windup > 0.0:
		sprite.modulate = Color(2.4, 2.4, 2.4)
	else:
		sprite.modulate = config.get("tint", Color.WHITE)
	queue_redraw()


func _clamp_boss() -> void:
	if game.has_method("clamp_to_level"):
		global_position = game.clamp_to_level(global_position, radius * 0.5)
	else:
		var arena := Rect2(Vector2(80, 80), game.arena_size - Vector2(160, 160))
		global_position = global_position.clamp(arena.position, arena.end)


func _perform_attack(index: int) -> void:
	var attacks := _attack_list()
	if attacks.is_empty():
		return
	match str(attacks[clampi(index, 0, attacks.size() - 1)]):
		"radial":
			_attack_radial()
		"slam":
			_attack_slam()
		"summon":
			_attack_summon()
		"charge":
			_attack_charge()
		"spiral":
			_attack_spiral()
		"cross":
			_attack_cross()
		_:
			_attack_radial()


func _fire_ring(count: int, speed_p: float, dmg: float, offset: float, radius_p: float = 12.0) -> void:
	for i in count:
		var angle := offset + TAU * float(i) / float(maxi(1, count))
		var dir := Vector2.RIGHT.rotated(angle)
		game.spawn_projectile({
			"pos": global_position + dir * (radius + 12.0),
			"dir": dir,
			"team": "enemy",
			"damage": dmg,
			"speed": speed_p,
			"radius": radius_p,
			"texture": "res://art/proj_orb.svg",
			"color": color,
			"ttl": 4.4,
		})


func _attack_radial() -> void:
	var count := int(config.get("radial_count", 12)) + (6 if phase == 2 else 0)
	var speed_p := float(config.get("radial_speed", 200.0))
	var dmg := float(config.get("radial_damage", 10.0))
	_fire_ring(count, speed_p, dmg, randf() * TAU)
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
			game.spawn_telegraph(player.global_position + offset, 78.0, 16.0 + 4.0 * float(phase - 1), 1.1, color)
	flash = 0.12
	game.shake(3.0)


## Рывок-таран: короткая замах-вспышка, затем стремительный бросок на игрока.
func _attack_charge() -> void:
	dash_windup = 0.52 if phase == 1 else 0.38
	dash_time = 0.0
	flash = 0.3
	game.spawn_blast(global_position, radius * 2.4, color, 0.35)
	game.shake(6.0)
	Audio.sfx("roar", -9.0, 1.3, 0.04)


## Спиральный обстрел: несколько колец снарядов с поворотом между кольцами.
func _attack_spiral() -> void:
	var rings := int(config.get("spiral_rings", 3)) + (1 if phase == 2 else 0)
	var count := int(config.get("spiral_count", 8))
	var speed_p := float(config.get("spiral_speed", 200.0))
	var dmg := float(config.get("spiral_damage", 10.0))
	var offset := randf() * TAU
	flash = 0.15
	for r in rings:
		if not alive or game == null or not is_instance_valid(game):
			return
		_fire_ring(count, speed_p, dmg, offset, 10.0)
		offset += PI / float(maxi(1, count))
		game.spawn_muzzle(global_position, color)
		Audio.sfx("shoot", -13.0, 0.6, 0.06)
		if r < rings - 1:
			await get_tree().create_timer(0.24).timeout


## Крестовой залп: волны снарядов по восьми направлениям со смещением.
func _attack_cross() -> void:
	var waves := 2 + (1 if phase == 2 else 0)
	var dirs := 8
	var speed_p := float(config.get("cross_speed", 300.0))
	var dmg := float(config.get("radial_damage", 10.0)) * 0.9
	var base_angle := 0.0
	var player = game.player
	if player != null and is_instance_valid(player):
		base_angle = (player.global_position - global_position).angle()
	for w in waves:
		if not alive or game == null or not is_instance_valid(game):
			return
		for i in dirs:
			var a := base_angle + TAU * float(i) / float(dirs) + float(w) * (TAU / float(dirs) / float(waves))
			var dir := Vector2.RIGHT.rotated(a)
			game.spawn_projectile({
				"pos": global_position + dir * (radius + 14.0),
				"dir": dir,
				"team": "enemy",
				"damage": dmg,
				"speed": speed_p,
				"radius": 10.0,
				"texture": "res://art/proj_bolt.svg",
				"color": color,
				"ttl": 4.2,
				"spin": 5.0,
			})
		game.shake(3.5)
		Audio.sfx("boss_shot", -9.0, 1.1, 0.04)
		if w < waves - 1:
			await get_tree().create_timer(0.28).timeout


func _play_squash(strength: float) -> void:
	if sprite == null:
		return
	if squash_tween != null and squash_tween.is_valid():
		squash_tween.kill()
	sprite.scale = Vector2(display_scale * (1.0 + strength), display_scale * (1.0 - strength * 0.7))
	squash_tween = create_tween()
	squash_tween.tween_property(sprite, "scale", Vector2(display_scale, display_scale), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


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
	_play_squash(0.07 if crit else 0.035)
	if game != null:
		var offset := Vector2(randf_range(-22, 22), randf_range(-50, -20))
		var dcolor := Color(1.0, 0.85, 0.3) if crit else Color(1.0, 0.95, 0.9)
		game.spawn_damage_number(global_position + offset, "%d" % int(round(final_amount)), dcolor, 26 if crit else 20, crit)
		game.spawn_burst(global_position + Vector2(randf_range(-18, 18), randf_range(-24, 10)), Color(1.0, 0.82, 0.38) if crit else color, 6 if crit else 4, 190.0, 0.75, 0.32, Vector2(0, 120))
		game.hitstop(0.03 if crit else 0.012)
		if crit:
			game.camera_kick(0.012)
		game.update_boss_hp(maxf(0.0, hp), max_hp)
		var player = game.player
		if player != null and is_instance_valid(player):
			var lifesteal := float(player.stats.get("lifesteal", 0.0))
			if lifesteal > 0.0:
				player.heal(lifesteal)
		Audio.sfx("hit", -10.0, 0.7, 0.05)
	if crit and hp > 0.0 and GameState.has_legendary("eye"):
		marked_t = 4.0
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
	if marked_t > 0.0:
		var mp := 0.5 + 0.5 * sin(bob_t * 6.0)
		draw_arc(Vector2.ZERO, radius + 50.0 + mp * 4.0, 0.0, TAU, 48, Color(1.0, 0.32, 0.32, 0.7), 2.5, true)

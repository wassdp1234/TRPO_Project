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
var attack_cd := 1.45
# The seal absorbs sustained bursts. Its reserve is shared by all projectiles.
var seal := preload("res://scripts/guardian_seal.gd").new()
var attacks_cast := 0
var opening_delay := 0.0
var attack_index := 0
var contact_cd := 0.0
var flash := 0.0
var phase := 1
var bob_t := 0.0
var dash_windup := 0.0
var dash_time := 0.0
var dash_dir := Vector2.RIGHT
## Зафиксированное направление рывка (телеграф-дорожка и бросок идут по нему).
var dash_aim := Vector2.RIGHT
var bleed_t := 0.0
var bleed_dps := 0.0
var marked_t := 0.0
## «Эхо Хранителя»: следующая атака — повтор предыдущей.
var echo_skip := false
## Анимация «чтения» атаки и реакция на попадание.
var cast_anim_t := 0.0
var cast_anim_total := 0.2
var cast_dir := Vector2.ZERO
var hit_squash_t := 0.0
var hit_squash_strength := 0.0
var aura_emit_cd := 0.1

var sprite: Sprite2D
var paper := preload("res://scripts/paper_foe.gd").new()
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
	paper.build(sprite, paper.design_id(config, true), true)
	sprite.scale = Vector2(display_scale * 0.25, display_scale * 0.25)
	sprite.modulate = config.get("tint", Color.WHITE)
	var circle := CircleShape2D.new()
	circle.radius = radius
	collision.shape = circle
	var tween := create_tween()
	tween.tween_property(sprite, "scale", Vector2(display_scale, display_scale), 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	queue_redraw()


func is_targetable() -> bool:
	return alive and intro_t <= 0.0


func _attack_list() -> Array:
	var list: Array = config.get("attacks", ["radial", "slam", "summon"])
	return list


func _physics_process(delta: float) -> void:
	if not alive or game == null:
		return
	if intro_t <= 0.0 and game.freeze_t <= 0.0:
		seal.advance(delta)
		if opening_delay > 0.0:
			opening_delay = maxf(0.0,opening_delay-delta)
			if opening_delay <= 0.0:
				seal.open()
		if game.hud != null:
			game.hud.show_seal(seal.window > 0.0, seal.exposed > 0.0, attacks_cast % 2 == 1, opening_delay > 0.0)
	if marked_t > 0.0:
		marked_t = maxf(0.0, marked_t - delta)
	if bleed_t > 0.0:
		var tick := minf(delta, bleed_t)
		bleed_t -= delta
		var loss := seal.absorb(bleed_dps * tick, max_hp)
		hp -= loss
		GameState.total_damage += loss
		if phase == 1 and hp > 0.0 and hp <= max_hp*.5:
			_enter_phase_two()
		if game != null:
			game.update_boss_hp(maxf(0.0, hp), max_hp)
		if hp <= 0.0:
			_die()
			return
	if float(game.get("freeze_t")) > 0.0:
		return
	flash = maxf(0.0, flash - delta)
	contact_cd = maxf(0.0, contact_cd - delta)
	cast_anim_t = maxf(0.0, cast_anim_t - delta)
	hit_squash_t = maxf(0.0, hit_squash_t - delta)
	bob_t += delta * 1.2
	if intro_t > 0.0:
		intro_t -= delta
		sprite.position.y = sin(bob_t * 2.0) * 2.0
		return

	# Вторая фаза: багровая аура и тлеющие угли вокруг Хранителя.
	if phase == 2:
		aura_emit_cd -= delta
		if aura_emit_cd <= 0.0:
			aura_emit_cd = 0.42
			if game.has_method("spawn_burst"):
				game.spawn_burst(
					global_position + Vector2(randf_range(-radius, radius), randf_range(-radius * 0.4, radius * 0.4)),
					_aura_color(), 3, 95.0, 0.95, 0.75, Vector2(0, -85))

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
		_update_visual(dash_aim)
		if dash_windup <= 0.0:
			dash_dir = dash_aim
			dash_time = 0.55
		return
	if dash_time > 0.0:
		dash_time -= delta
		velocity = dash_dir * float(config.get("charge_speed", 600.0))
		move_and_slide()
		_clamp_boss()
		_update_visual(dash_aim)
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
	attacks_cast += 1
	if attacks_cast % 2 == 0:
		opening_delay = dash_windup + .56 if dash_windup > 0.0 else .38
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


func _aura_color() -> Color:
	return color.lerp(Color(1.0, 0.3, 0.2), 0.55)


func _vis_color() -> Color:
	return _aura_color() if phase == 2 else color


## Начать короткую анимацию «чтения» атаки (раздувание и наклон в сторону цели).
func _play_cast(dir: Vector2, duration: float) -> void:
	cast_dir = dir
	cast_anim_total = maxf(0.05, duration)
	cast_anim_t = cast_anim_total


func _update_visual(dir: Vector2) -> void:
	var face_dir := dir
	if dash_windup > 0.0 or dash_time > 0.0:
		face_dir = dash_aim
	if absf(face_dir.x) > 0.1:
		sprite.flip_h = face_dir.x < 0.0
	var off := Vector2(0, sin(bob_t * 2.2) * 1.2 - 4.0)
	var sx := 1.0
	var sy := 1.0
	var rot := 0.0
	# Зарядка атаки: раздувание и лёгкий наклон.
	if cast_anim_t > 0.0:
		var ck := 1.0 - clampf(cast_anim_t / maxf(0.01, cast_anim_total), 0.0, 1.0)
		var cp := sin(ck * PI)
		sx += 0.09 * cp
		sy += 0.09 * cp
		off += cast_dir * (9.0 * cp)
		if absf(cast_dir.x) > 0.1:
			rot += 0.07 * cp * (1.0 if cast_dir.x >= 0.0 else -1.0)
	# Замах рывка: приседание, дрожь и наклон назад.
	if dash_windup > 0.0:
		var windup_total := 0.52 if phase == 1 else 0.38
		var wk := clampf(1.0 - dash_windup / maxf(0.05, windup_total), 0.0, 1.0)
		sx *= 0.90 - 0.05 * wk
		sy *= 1.08 + 0.06 * wk
		off += Vector2(sin(bob_t * 12.0) * 0.9 * wk, 2.0)
		rot += 0.05 * wk * (-1.0 if face_dir.x >= 0.0 else 1.0)
	elif dash_time > 0.0:
		sx *= 1.13
		sy *= 0.9
		rot += 0.14 * (1.0 if dash_aim.x >= 0.0 else -1.0)
		off -= dash_aim * 6.0
	# Реакция на попадание (squash-and-stretch).
	if hit_squash_t > 0.0:
		var hk := hit_squash_t / 0.18
		var hs := sin(hk * PI) * hit_squash_strength * 1.6
		sx *= 1.0 + hs
		sy *= 1.0 - hs * 0.75
	paper.animate(get_physics_process_delta_time(),velocity,sprite.flip_h,cast_anim_t/maxf(.01,cast_anim_total),(1.0-clampf(dash_windup/(.52 if phase==1 else .38),0,1)) if dash_windup>0 else 0.0,dash_time>0)
	sprite.position = sprite.position.lerp(off,1.0-exp(-get_physics_process_delta_time()*16.0))
	sprite.scale = Vector2(display_scale * sx, display_scale * sy)
	sprite.rotation = lerpf(sprite.rotation, rot, 1.0-exp(-get_physics_process_delta_time()*12.0))
	var base_tint: Color = config.get("tint", Color.WHITE)
	if phase == 2:
		base_tint = Color(minf(1.45, base_tint.r * 1.1 + 0.07), base_tint.g * 0.84, base_tint.b * 0.84)
	if flash > 0.0 or dash_windup > 0.0:
		sprite.modulate = Color(2.4, 2.4, 2.4)
	else:
		sprite.modulate = base_tint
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
		"fault", "pistons", "cage":
			_attack_pattern(str(attacks[clampi(index, 0, attacks.size() - 1)]))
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
		"pillars":
			_attack_pillars()
		_:
			_attack_radial()


# Snapshot the target before the first warning. Moving after the cast is safe.
func _attack_pattern(pattern: String) -> void:
	if not is_instance_valid(game.player):
		return
	var target: Vector2 = game.player.global_position
	var axis := global_position.direction_to(target)
	if axis.is_zero_approx():
		axis = Vector2.RIGHT
	var side := axis.orthogonal()
	var damage := float(config.get("slam_damage", 20.0))
	_play_cast(axis, 0.3)
	Audio.sfx("roar", -12.0, 1.1, 0.04)
	match pattern:
		"fault":
			var count := 9 if phase == 2 else 7
			for i in count:
				var pos := global_position + axis * (radius + 40 + i * 87)
				game.spawn_telegraph(pos, 68.0, damage, 0.64 + i * 0.085, _vis_color(), "boss")
		"pistons":
			var extent := 2 if phase == 2 else 1
			for sign_x in [-1, 1]:
				for i in range(-extent, extent + 1):
					var pos: Vector2 = target + side * (sign_x * 135.0) + axis * (i * 112.0)
					game.spawn_telegraph(pos, 76.0, damage, 0.8 if sign_x < 0 else 1.12, _vis_color(), "boss")
		"cage":
			var count := 10 if phase == 2 else 8
			for i in range(1, count):
				var pos := target + axis.rotated(TAU * i / count) * 158.0
				game.spawn_telegraph(pos, 64.0, damage, 1.05, _vis_color(), "boss")
			game.spawn_telegraph(target, 78.0, damage, 1.12, _vis_color(), "boss")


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
	_play_cast(Vector2.ZERO, 0.2)
	if game.has_method("spawn_cast_sigil"):
		game.spawn_cast_sigil(global_position, radius * 2.6, _vis_color(), 0.36, "ring", 12 + (4 if phase == 2 else 0))
	_fire_ring(count, speed_p, dmg, randf() * TAU)
	Audio.sfx("boss_shot", -7.0, 0.7, 0.03)
	game.spawn_muzzle(global_position, _vis_color())
	game.shake(5.0)
	flash = 0.12


func _attack_slam() -> void:
	var player = game.player
	if player == null or not is_instance_valid(player):
		return
	_play_cast(Vector2.ZERO, 0.22)
	var count := int(config.get("slam_count", 2)) + (1 if phase == 2 else 0)
	var radius_p := float(config.get("slam_radius", 95.0))
	var dmg := float(config.get("slam_damage", 22.0))
	var center: Vector2 = player.global_position
	for i in count:
		var offset := Vector2.ZERO
		if i > 0:
			offset = Vector2.RIGHT.rotated(randf() * TAU) * randf_range(70.0, 170.0)
		game.spawn_telegraph(center + offset, radius_p, dmg, 0.85 + i * 0.16, _vis_color(), "boss")
	if game.has_method("spawn_cast_sigil"):
		game.spawn_cast_sigil(global_position, radius * 2.0, _vis_color(), 0.4, "ring", 8)
	flash = 0.15
	game.shake(4.0)
	Audio.sfx("roar", -12.0, 1.2, 0.04)


func _attack_summon() -> void:
	var count := int(config.get("summon_count", 3))
	var types: Array = config.get("summon_types", ["runner"])
	_play_cast(Vector2.ZERO, 0.24)
	if game.has_method("spawn_cast_sigil"):
		game.spawn_cast_sigil(global_position, radius * 2.8, _vis_color(), 0.55, "summon", 5)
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
			game.spawn_telegraph(player.global_position + offset, 78.0, 16.0 + 4.0 * float(phase - 1), 1.1, _vis_color(), "boss")
	flash = 0.12
	game.shake(3.0)


## Рывок-таран: замах с телеграфом-дорожкой (направление фиксируется), затем бросок.
func _attack_charge() -> void:
	var windup := 0.52 if phase == 1 else 0.38
	dash_windup = windup
	dash_time = 0.0
	flash = 0.3
	var player = game.player
	if player != null and is_instance_valid(player):
		var to_p: Vector2 = player.global_position - global_position
		if to_p.length() > 1.0:
			dash_aim = to_p.normalized()
	if game.has_method("spawn_line_telegraph"):
		var desired := float(config.get("charge_speed", 600.0)) * 0.55 + radius
		var lane_len := desired
		if game.has_method("clamp_dash_lane"):
			lane_len = float(game.clamp_dash_lane(global_position, dash_aim, desired))
		game.spawn_line_telegraph(global_position, dash_aim, lane_len, radius * 1.7, windup, Color(1.0, 0.42, 0.25))
	if game.has_method("spawn_cast_sigil"):
		game.spawn_cast_sigil(global_position, radius * 2.2, _vis_color(), windup, "ring", 8)
	game.spawn_blast(global_position, radius * 2.4, _vis_color(), 0.35)
	game.shake(6.0)
	Audio.sfx("roar", -9.0, 1.3, 0.04)


## Спиральный обстрел: несколько колец снарядов с поворотом между кольцами.
func _attack_spiral() -> void:
	var rings := int(config.get("spiral_rings", 3)) + (1 if phase == 2 else 0)
	var count := int(config.get("spiral_count", 8))
	var speed_p := float(config.get("spiral_speed", 200.0))
	var dmg := float(config.get("spiral_damage", 10.0))
	var offset := randf() * TAU
	_play_cast(Vector2.ZERO, 0.22)
	if game.has_method("spawn_cast_sigil"):
		game.spawn_cast_sigil(global_position, radius * 2.4, _vis_color(), 0.45, "spiral", 10)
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
	_play_cast(Vector2.ZERO, 0.22)
	if game.has_method("spawn_cast_sigil"):
		game.spawn_cast_sigil(global_position, radius * 2.4, _vis_color(), 0.45, "cross", 4)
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


## «Столбы обета» (финальный Архитектор): рунные круги вокруг героя, у босса и по арене.
func _attack_pillars() -> void:
	if game == null:
		return
	_play_cast(Vector2.ZERO, 0.24)
	var count := int(config.get("pillar_count", 6)) + (2 if phase == 2 else 0)
	var r := float(config.get("pillar_radius", 96.0))
	var dmg := float(config.get("pillar_damage", 26.0))
	if game.has_method("spawn_cast_sigil"):
		game.spawn_cast_sigil(global_position, radius * 2.9, _vis_color(), 0.55, "summon", 6)
	var player = game.player
	var center: Vector2 = player.global_position if player != null and is_instance_valid(player) else global_position
	for i in count:
		var pos: Vector2
		if i < 3:
			# Тройка кругов вокруг героя — нужно двигаться, не останавливаясь.
			var ang := TAU * float(i) / 3.0 + randf() * 0.3
			pos = center + Vector2.RIGHT.rotated(ang) * (118.0 + 34.0 * float(i))
		elif i < 5:
			# Круги у самого Архитектора, чтобы не дать стоять вплотную.
			pos = global_position + Vector2.RIGHT.rotated(randf() * TAU) * (radius * 2.4 + 42.0 * float(i - 3))
		else:
			pos = center + Vector2.RIGHT.rotated(randf() * TAU) * randf_range(220.0, 340.0)
		if game.has_method("clamp_to_level"):
			pos = game.clamp_to_level(pos, 46.0)
		game.spawn_telegraph(pos, r, dmg, 1.0 + 0.12 * float(i % 3), _vis_color(), "boss")
	flash = 0.15
	game.shake(5.0)
	Audio.sfx("roar", -11.0, 1.15, 0.04)


func _play_squash(strength: float) -> void:
	hit_squash_t = 0.18
	hit_squash_strength = clampf(strength, 0.0, 0.3)


func take_damage(amount: float, crit: bool = false, _dir: Vector2 = Vector2.ZERO) -> void:
	if not is_targetable():
		return
	var final_amount := amount
	if marked_t > 0.0:
		final_amount *= 1.25
	if GameState.has_legendary("fang"):
		bleed_dps = maxf(bleed_dps, 6.0)
		bleed_t = maxf(bleed_t, 3.0)
	final_amount = seal.absorb(final_amount, max_hp)
	hp -= final_amount
	GameState.total_damage += final_amount
	flash = 0.09
	_play_squash(0.07 if crit else 0.035)
	if game != null:
		var offset := Vector2(randf_range(-22, 22), randf_range(-50, -20))
		var dcolor := Color(1.0, 0.85, 0.3) if crit else Color(1.0, 0.95, 0.9)
		var text := "%.1f" % final_amount if final_amount < 1.0 else "%d" % roundi(final_amount)
		game.spawn_damage_number(global_position + offset, text, dcolor, 26 if crit else 20, crit)
		game.spawn_burst(global_position + Vector2(randf_range(-18, 18), randf_range(-24, 10)), Color(1.0, 0.82, 0.38) if crit else color, 6 if crit else 4, 190.0, 0.75, 0.32, Vector2(0, 120))
		game.hitstop(0.03 if crit else 0.012)
		if crit:
			game.camera_kick(0.012)
		game.update_boss_hp(maxf(0.0, hp), max_hp)
		var player = game.player
		if player != null and is_instance_valid(player):
			var lifesteal := float(player.stats.get("lifesteal", 0.0))
			if lifesteal > 0.0:
				player.drain_health(lifesteal)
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
	aura_emit_cd = 0.15
	_play_cast(Vector2.ZERO, 0.42)
	if game != null:
		game.on_boss_phase_two()
		if game.has_method("spawn_cast_sigil"):
			game.spawn_cast_sigil(global_position, radius * 3.1, _aura_color(), 0.6, "spiral", 14)
		if game.has_method("spawn_blast"):
			game.spawn_blast(global_position, radius * 3.4, _aura_color(), 0.55)
		if game.has_method("spawn_burst"):
			game.spawn_burst(global_position, _aura_color(), 26, 280.0, 1.15, 0.7, Vector2(0, -70))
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
	if paper.is_inside_tree():
		paper.fall(get_parent())
	queue_free()


func _draw() -> void:
	var pulse := 0.5 + 0.5 * sin(bob_t * 2.0)
	var vis := _vis_color()
	var aura := _aura_color()
	draw_set_transform(Vector2(0, radius + 8.0), 0.0, Vector2(1.0, 0.34))
	draw_circle(Vector2.ZERO, radius * 1.5, Color(0, 0, 0, 0.4))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if seal.exposed > 0.0:
		for i in 4:
			var a := i*PI*.5 + bob_t
			draw_arc(Vector2.ZERO,radius*1.72,a,a+1.12,18,Color(1,.83,.44,.9),3,true)
	# Вторая фаза: багровая аура, вращающиеся рунные кольца и огненная корона.
	if phase == 2:
		var p2 := 0.5 + 0.5 * sin(bob_t * 3.2)
		draw_circle(Vector2.ZERO, radius + 68.0 + p2 * 12.0, Color(aura.r, aura.g, aura.b, 0.055 + 0.045 * p2))
		draw_arc(Vector2.ZERO, radius + 62.0 + p2 * 9.0, 0.0, TAU, 56, Color(aura.r, aura.g, aura.b, 0.24 + 0.16 * p2), 2.2, true)
		for i in 3:
			var dir_sign := 1.0 if i % 2 == 0 else -1.0
			var base_a := bob_t * (0.75 + 0.28 * float(i)) * dir_sign + TAU * float(i) / 3.0
			var rr := radius + 44.0 + float(i) * 9.0
			draw_arc(Vector2.ZERO, rr, base_a, base_a + 1.28, 14, Color(aura.r, aura.g, aura.b, 0.58), 3.0, true)
			var tip := Vector2.RIGHT.rotated(base_a + 1.28) * rr
			draw_circle(tip, 3.4, Color(1.0, 0.86, 0.64, 0.9))
		# Языки пламени-короны над Хранителем.
		for i in 5:
			var ca := -PI * 0.5 + (float(i) - 2.0) * 0.36
			var base_v := Vector2.RIGHT.rotated(ca) * (radius * 0.92)
			var flame_h := (radius * 0.68 + float(2 - absi(i - 2)) * 18.0) * (0.8 + 0.2 * sin(bob_t * 4.2 + float(i)))
			var tip_v := Vector2.RIGHT.rotated(ca) * (radius + flame_h)
			var side := Vector2.RIGHT.rotated(ca + PI * 0.5) * 7.0
			draw_colored_polygon(PackedVector2Array([base_v - side, tip_v, base_v + side]), Color(1.0, 0.42 + 0.12 * float(i % 2), 0.22, 0.86))
			draw_colored_polygon(PackedVector2Array([base_v - side * 0.45, tip_v.lerp(base_v, 0.36), base_v + side * 0.45]), Color(1.0, 0.86, 0.55, 0.9))
		# Трещины-искры у основания.
		for i in 6:
			var sa := bob_t * 0.5 + TAU * float(i) / 6.0
			var sp := Vector2(cos(sa), sin(sa) * 0.45) * (radius + 30.0 + 10.0 * p2)
			draw_circle(sp, 2.2, Color(1.0, 0.7, 0.36, 0.75))
	draw_arc(Vector2.ZERO, radius + 26.0 + pulse * 8.0, 0.0, TAU, 48, Color(vis.r, vis.g, vis.b, 0.12 + pulse * 0.12), 2.0)
	var ratio := clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)
	draw_arc(Vector2.ZERO, radius + 34.0, -PI * 0.5, -PI * 0.5 + TAU * ratio, 48, Color(vis.r, vis.g, vis.b, 0.5), 3.0)
	if marked_t > 0.0:
		var mp := 0.5 + 0.5 * sin(bob_t * 6.0)
		draw_arc(Vector2.ZERO, radius + 50.0 + mp * 4.0, 0.0, TAU, 48, Color(1.0, 0.32, 0.32, 0.7), 2.5, true)

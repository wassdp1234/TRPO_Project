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
## Зафиксированное направление рывка (для телеграфа-дорожки и броска).
var dash_aim := Vector2.RIGHT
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
## «Метка охотника»: элитный преследователь с наградой за голову.
var hunter := false
var bounty := false
## Особые роли: щит Фалангита, лечение Шамана, миномёт Мортирщика; статусы от легендарок.
var shield_arc_deg := 0.0
var shield_chip := 0.2
var facing := Vector2.LEFT
var heal_every := 0.0
var heal_radius := 240.0
var heal_amount := 22.0
var heal_cd := 0.0
var mortar := false
var mortar_every := 3.4
var mortar_radius := 78.0
var mortar_damage := 16.0
var mortar_range := 540.0
var mortar_cd := 0.0
## Гибридный мини-босс: веер снарядов на дистанции, не прерывая ближний бой.
var hybrid_every := 0.0
var hybrid_cd := 0.0
var hybrid_count := 3
## Кольцевой залп мини-босса Башни («Хранитель порога»).
var burst_every := 0.0
var burst_cd := 0.0
var burst_count := 8
var burst_damage := 10.0
var burst_speed := 205.0
var burst_color := Color(1.0, 0.76, 0.4)
var bleed_t := 0.0
var bleed_dps := 0.0
var marked_t := 0.0
## Процедурная анимация: появление, замах/рывок/слэм, выпад/отдача, squash от удара.
var spawn_pop_t := 0.0
var anim_t := 0.0
var anim_total := 0.16
var anim_dir := Vector2.RIGHT
var anim_push := 10.0
var anim_spin := 0.0
var anim_squash := 0.0
var hit_squash_t := 0.0
var hit_squash_strength := 0.0

var sprite: Sprite2D
var paper := preload("res://scripts/paper_foe.gd").new()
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
	hunter = bool(config.get("hunter", false))
	bounty = bool(config.get("bounty", false))
	shield_arc_deg = float(config.get("shield_arc_deg", 0.0))
	shield_chip = float(config.get("shield_chip", 0.2))
	heal_every = float(config.get("heal_every", 0.0))
	heal_radius = float(config.get("heal_radius", 240.0))
	heal_amount = float(config.get("heal_amount", 22.0))
	mortar = bool(config.get("mortar", false))
	mortar_every = float(config.get("mortar_every", 3.4))
	mortar_radius = float(config.get("mortar_radius", 78.0))
	mortar_damage = float(config.get("mortar_damage", 16.0))
	mortar_range = float(config.get("mortar_range", 540.0))
	hybrid_every = float(config.get("hybrid_every", 0.0))
	hybrid_count = int(config.get("hybrid_count", 3))
	burst_every = float(config.get("burst_every", 0.0))
	burst_count = int(config.get("burst_count", 8))
	burst_damage = float(config.get("burst_damage", 10.0))
	burst_speed = float(config.get("burst_speed", 205.0))
	burst_color = config.get("burst_color", Color(1.0, 0.76, 0.4))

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
	# Охотник «Метки охотника» быстрее и живучее обычного Клятвоносца.
	if hunter:
		speed *= 1.22
		max_hp *= 1.12
		hp = max_hp
		elite = true
		bounty = true
		if not config.has("tint"):
			config["tint"] = Color(1.0, 0.64, 0.5)

	strafe_sign = 1.0 if randf() < 0.5 else -1.0
	shot_cd = randf_range(0.4, 1.6)
	touch_cd = randf_range(0.1, 0.5)
	dash_cd = dash_every * randf_range(0.35, 0.8) if dash_every > 0.0 else 0.0
	slam_cd = slam_every * randf_range(0.3, 0.75) if slam_every > 0.0 else 0.0
	heal_cd = heal_every * randf_range(0.5, 0.9) if heal_every > 0.0 else 0.0
	mortar_cd = mortar_every * randf_range(0.4, 0.8) if mortar else 0.0
	hybrid_cd = hybrid_every * randf_range(0.35, 0.7) if hybrid_every > 0.0 else 0.0
	burst_cd = burst_every * randf_range(0.45, 0.85) if burst_every > 0.0 else 0.0

	var design := str(config.get("type","slime"))
	if design=="gatekeeper":
		design = str(config.get("sprite","")).get_file().get_basename().trim_prefix("miniboss_")
	paper.build(sprite,design)
	sprite.scale = Vector2(display_scale, display_scale)
	if config.has("tint"):
		sprite.modulate = config["tint"]
	var circle := CircleShape2D.new()
	circle.radius = radius
	collision.shape = circle
	$Bar.radius = radius
	$Bar.elite = elite
	$Bar.queue_redraw()

	# Появление с пружинкой анимируется процедурно в _clamp_and_visual.
	sprite.scale = Vector2(display_scale * 0.2, display_scale * 0.2)
	spawn_pop_t = 0.24
	anim_t = 0.0
	hit_squash_t = 0.0
	queue_redraw()


func is_targetable() -> bool:
	return alive


func _draw() -> void:
	draw_set_transform(Vector2(0, radius * 0.9), 0.0, Vector2(1.0, 0.42))
	draw_circle(Vector2.ZERO, radius + 4.0, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Щит Фалангита: стальная дуга со стороны взгляда.
	if shield_arc_deg > 0.0:
		var half := deg_to_rad(shield_arc_deg) * 0.5
		var a0 := facing.angle() - half
		var a1 := facing.angle() + half
		var sh_pulse := 0.5 + 0.5 * sin(bob_t * 4.0)
		# Сектор прикрытия: подсказывает, откуда удар будет заблокирован.
		var sector := PackedVector2Array([Vector2.ZERO])
		for si in 13:
			var sa := lerpf(a0, a1, float(si) / 12.0)
			sector.append(Vector2.RIGHT.rotated(sa) * (radius + 13.0))
		draw_colored_polygon(sector, Color(0.55, 0.75, 1.0, 0.07 + 0.04 * sh_pulse))
		draw_arc(Vector2.ZERO, radius + 13.0, a0, a1, 20, Color(0.1, 0.14, 0.2, 0.85), 8.0, true)
		draw_arc(Vector2.ZERO, radius + 13.0, a0, a1, 20, Color(0.72, 0.84, 1.0, 0.9), 4.0, true)
		draw_arc(Vector2.ZERO, radius + 13.0, a0 + 0.12, a1 - 0.12, 14, Color(1, 1, 1, 0.5), 1.6, true)
		draw_arc(Vector2.ZERO, radius + 20.0 + sh_pulse * 2.5, a0, a1, 20, Color(0.72, 0.86, 1.0, 0.22 + 0.2 * sh_pulse), 2.0, true)
		# Гребень щита по центру взгляда.
		var fa := facing.angle()
		draw_colored_polygon(PackedVector2Array([
			Vector2.RIGHT.rotated(fa - 0.16) * (radius + 5.0),
			Vector2.RIGHT.rotated(fa) * (radius + 18.0),
			Vector2.RIGHT.rotated(fa + 0.16) * (radius + 5.0),
		]), Color(0.82, 0.93, 1.0, 0.8))
	if marked_t > 0.0:
		var pulse := 0.5 + 0.5 * sin(bob_t * 6.0)
		draw_arc(Vector2.ZERO, radius + 21.0 + pulse * 3.0, -PI * 0.5, PI * 1.5, 28, Color(1.0, 0.32, 0.32, 0.75), 2.5, true)
		draw_line(Vector2(0, -radius - 21.0), Vector2(0, -radius - 13.0), Color(1.0, 0.4, 0.36, 0.9), 3.0, true)
	if bleed_t > 0.0:
		draw_circle(Vector2(radius * 0.4, radius * 0.6), 3.0, Color(0.85, 0.12, 0.16, 0.8))
	if hunter:
		var hpulse := 0.5 + 0.5 * sin(bob_t * 3.0)
		draw_arc(Vector2.ZERO, radius + 20.0 + hpulse * 3.0, 0.0, TAU, 32, Color(1.0, 0.34, 0.28, 0.55 + hpulse * 0.25), 2.5, true)
		draw_colored_polygon(PackedVector2Array([
			Vector2(0, -radius - 36.0), Vector2(8, -radius - 24.0), Vector2(-8, -radius - 24.0),
		]), Color(1.0, 0.4, 0.32, 0.9))


func _physics_process(delta: float) -> void:
	if not alive or game == null:
		return
	# Кровотечение (легендарный «Клык») и таймер метки смерти.
	if marked_t > 0.0:
		marked_t = maxf(0.0, marked_t - delta)
	if bleed_t > 0.0:
		var tick := minf(delta, bleed_t)
		bleed_t -= delta
		var dot := bleed_dps * tick
		hp -= dot
		GameState.total_damage += dot
		if hp <= 0.0:
			_die()
			return
	if float(game.get("freeze_t")) > 0.0:
		return
	var player = game.player
	if player == null or not is_instance_valid(player) or not player.alive:
		return

	flash = maxf(0.0, flash - delta)
	touch_cd = maxf(0.0, touch_cd - delta)
	spawn_pop_t = maxf(0.0, spawn_pop_t - delta)
	anim_t = maxf(0.0, anim_t - delta)
	hit_squash_t = maxf(0.0, hit_squash_t - delta)
	bob_t += delta * 5.0

	# Кольцевой залп мини-босса (Хранитель порога).
	if burst_every > 0.0 and dash_windup <= 0.0 and dash_time <= 0.0 and slam_windup <= 0.0:
		burst_cd -= delta
		if burst_cd <= 0.0:
			burst_cd = burst_every
			_fire_burst()

	# Шаман лечит раненых союзников рядом.
	if heal_every > 0.0:
		heal_cd -= delta
		if heal_cd <= 0.0:
			if _heal_allies():
				heal_cd = heal_every
			else:
				heal_cd = 0.5

	var to_player: Vector2 = player.global_position - global_position
	var dist := to_player.length()
	var dir := to_player.normalized() if dist > 1.0 else Vector2.RIGHT

	# --- Рывок Бегуна / Стражника врат ---
	if dash_windup > 0.0:
		dash_windup -= delta
		if dash_windup <= 0.0:
			dash_dir = dash_aim
			dash_time = 0.3
	elif dash_time > 0.0:
		dash_time -= delta
		velocity = dash_dir * speed * dash_speed_mult
		move_and_slide()
		_clamp_and_visual(dir, delta)
		return
	elif dash_every > 0.0 and dist < dash_range and dist > 70.0:
		dash_cd -= delta
		if dash_cd <= 0.0:
			dash_cd = dash_every
			dash_windup = 0.34
			dash_aim = dir
			# Телеграф-дорожка: показывает, куда именно пойдёт рывок.
			if game.has_method("spawn_line_telegraph"):
				var lane := clampf(speed * dash_speed_mult * 0.30 + radius * 2.0, 90.0, 300.0)
				game.spawn_line_telegraph(global_position, dash_aim, lane, radius * 2.2 + 10.0, 0.34, Color(1.0, 0.52, 0.32))
			velocity = Vector2.ZERO
			move_and_slide()
			_clamp_and_visual(dir, delta)
			return

	# --- Площадной удар Громилы / Клятвоносца ---
	if slam_windup > 0.0:
		slam_windup -= delta
		velocity = Vector2.ZERO
		move_and_slide()
		_clamp_and_visual(dir, delta)
		return
	if slam_every > 0.0 and dist < 175.0:
		slam_cd -= delta
		if slam_cd <= 0.0:
			slam_cd = slam_every
			slam_windup = 0.72
			game.spawn_telegraph(global_position, slam_radius, slam_damage, 0.72, Color(1.0, 0.5, 0.3), "slam")
			_play_attack_anim(Vector2.ZERO, 0.0, 0.0, 0.08, 0.2)
			velocity = Vector2.ZERO
			move_and_slide()
			_clamp_and_visual(dir, delta)
			return

	var move_dir := dir
	if ranged:
		if dist < keep_distance * 0.8:
			move_dir = -dir
		elif dist < keep_distance:
			move_dir = dir.rotated(PI * 0.5) * strafe_sign * 0.55
		if mortar:
			# Мортирщик не стреляет прямой наводкой — накрывает героя телеграфом-миной.
			mortar_cd -= delta
			if mortar_cd <= 0.0 and dist < mortar_range:
				mortar_cd = mortar_every
				var lead := Vector2.ZERO
				if player is CharacterBody2D:
					lead = player.velocity * 0.22
				var target_pos: Vector2 = player.global_position + lead + Vector2(randf_range(-24.0, 24.0), randf_range(-24.0, 24.0))
				game.spawn_telegraph(target_pos, mortar_radius, mortar_damage, 0.95, Color(1.0, 0.55, 0.25), "mine")
				_play_attack_anim(-dir, 5.0, 0.0, 0.06, 0.2)
				Audio.sfx("whistle", -9.0, 1.0, 0.04)
		else:
			shot_cd -= delta
			if shot_cd <= 0.0 and dist < 520.0:
				_shoot(player, dir)
	else:
		# Гибридный мини-босс (Палач обетов): веер снарядов на дистанции.
		if hybrid_every > 0.0:
			hybrid_cd -= delta
			if hybrid_cd <= 0.0 and dist < 540.0 and dist > 45.0:
				hybrid_cd = hybrid_every
				_fire_hybrid_fan(dir)
		if dist < radius + 30.0:
			move_dir = dir.rotated(PI * 0.5) * strafe_sign * 0.4
			if touch_cd <= 0.0:
				player.take_damage(damage)
				touch_cd = 0.9
				_play_attack_anim(dir, 11.0, 0.0, 0.05, 0.16)

	velocity = move_dir * speed
	move_and_slide()
	_clamp_and_visual(dir, delta)


func _clamp_and_visual(dir: Vector2, delta: float = 0.016) -> void:
	# Фалангит медленно поворачивает щит к игроку — его можно обойти или обстрелять с фланга.
	if shield_arc_deg > 0.0:
		var ang := facing.angle_to(dir)
		facing = facing.rotated(clampf(ang, -1.5 * delta, 1.5 * delta))
	else:
		facing = dir
	if game.has_method("clamp_to_level"):
		global_position = game.clamp_to_level(global_position, maxf(8.0, radius * 0.35))
	else:
		var arena := Rect2(Vector2(40, 40), game.arena_size - Vector2(80, 80))
		global_position = global_position.clamp(arena.position, arena.end)

	var face_dir := dir
	if dash_windup > 0.0 or dash_time > 0.0:
		face_dir = dash_aim
	if absf(face_dir.x) > 0.1:
		sprite.flip_h = face_dir.x < 0.0
	# Базовые параметры процедурной анимации.
	var off := Vector2(0, sin(bob_t) * 0.6)
	var sx := 1.0
	var sy := 1.0
	var rot := 0.0
	# Атака: выпад вперёд или отдача назад.
	if anim_t > 0.0:
		var ak := 1.0 - clampf(anim_t / maxf(0.01, anim_total), 0.0, 1.0)
		var lunge := sin(ak * PI)
		off += anim_dir * (anim_push * lunge * 0.65)
		if absf(anim_squash) > 0.001:
			sx *= 1.0 + anim_squash * lunge
			sy *= 1.0 - anim_squash * 0.7 * lunge
		if absf(anim_spin) > 0.001:
			rot += anim_spin * lunge * (1.0 if anim_dir.x >= 0.0 else -1.0)
	# Замах рывка: поджаться, дрожать и смотреть в зафиксированном направлении.
	if dash_windup > 0.0:
		var wk := clampf(1.0 - dash_windup / 0.34, 0.0, 1.0)
		sx *= 0.86 - 0.04 * wk
		sy *= 1.10 + 0.05 * wk
		off += Vector2(sin(bob_t * 7.0) * 0.7 * wk, 1.5)
	# Сам рывок: вытянуться вдоль направления.
	elif dash_time > 0.0:
		sx *= 1.2
		sy *= 0.86
		rot += 0.12 * (1.0 if dash_aim.x >= 0.0 else -1.0)
		off -= dash_aim * 5.0
	# Замах площадного удара: приседание и дрожь, нарастающие к удару.
	elif slam_windup > 0.0:
		var sk := clampf(1.0 - slam_windup / 0.72, 0.0, 1.0)
		sx *= 1.0 - 0.1 * sk
		sy *= 1.0 + 0.12 * sk
		off += Vector2(sin(bob_t * 8.0) * 0.7 * sk, 2.0 * sk)
	# Реакция на попадание (squash-and-stretch).
	if hit_squash_t > 0.0:
		var hk := hit_squash_t / 0.16
		var hs := sin(hk * PI) * hit_squash_strength * 1.7
		sx *= 1.0 + hs
		sy *= 1.0 - hs * 0.75
	# Появление с пружинкой (ease out back).
	var pop_mult := 1.0
	if spawn_pop_t > 0.0:
		var pk := 1.0 - clampf(spawn_pop_t / 0.24, 0.0, 1.0)
		var c1 := 1.70158
		var c3 := c1 + 1.0
		var ease_back := 1.0 + c3 * pow(pk - 1.0, 3.0) + c1 * pow(pk - 1.0, 2.0)
		pop_mult = 0.2 + 0.8 * ease_back
	var prep := (1.0-clampf(dash_windup/.34,0,1)) if dash_windup>0 else ((1.0-clampf(slam_windup/.72,0,1)) if slam_windup>0 else 0.0)
	paper.animate(delta,velocity,sprite.flip_h,anim_t/maxf(.01,anim_total),prep,dash_time>0)
	sprite.position = sprite.position.lerp(off,1.0-exp(-delta*18.0))
	sprite.scale = Vector2(display_scale * sx * pop_mult, display_scale * sy * pop_mult)
	sprite.rotation = lerpf(sprite.rotation, rot, 1.0-exp(-delta*14.0))
	if flash > 0.0:
		sprite.modulate = Color(2.2, 2.2, 2.2)
	elif dash_windup > 0.0 or slam_windup > 0.0:
		var pulse := 0.6 + 0.4 * sin(bob_t * 5.0)
		sprite.modulate = Color(1.0 + 0.7 * pulse, 0.85, 0.75)
	else:
		sprite.modulate = config.get("tint", Color(1, 1, 1)) if config.has("tint") else Color(1, 1, 1)
	$Bar.queue_redraw()


func apply_bleed(dps: float, duration: float) -> void:
	bleed_dps = maxf(bleed_dps, dps)
	bleed_t = maxf(bleed_t, duration)


func apply_mark(duration: float) -> void:
	marked_t = maxf(marked_t, duration)


func _is_blocked_from(dir: Vector2) -> bool:
	if shield_arc_deg <= 0.0 or dir.length_squared() < 0.01 or facing.length_squared() < 0.01:
		return false
	var half := deg_to_rad(shield_arc_deg) * 0.5
	return dir.normalized().dot(facing) < -cos(half)


func _heal_allies() -> bool:
	var healed_any := false
	for node in get_tree().get_nodes_in_group("enemies"):
		if node == self or not is_instance_valid(node):
			continue
		if node.is_in_group("boss") or bool(node.get("alive") == false):
			continue
		if not ("hp" in node) or not ("max_hp" in node):
			continue
		if float(node.hp) >= float(node.max_hp) - 0.01:
			continue
		if global_position.distance_to(node.global_position) > heal_radius:
			continue
		node.hp = minf(float(node.max_hp), float(node.hp) + heal_amount)
		if game != null and is_instance_valid(game) and game.has_method("spawn_burst"):
			game.spawn_burst(node.global_position, Color(0.5, 1.0, 0.65), 8, 150.0, 0.8, 0.45, Vector2(0, -80))
			game.spawn_damage_number(node.global_position + Vector2(0, -radius - 24.0), "+%d" % int(round(heal_amount)), Color(0.55, 1.0, 0.65), 14)
		healed_any = true
	if healed_any:
		if game != null and is_instance_valid(game) and game.has_method("spawn_burst"):
			game.spawn_burst(global_position, Color(0.55, 1.0, 0.7), 10, 140.0, 0.8, 0.5, Vector2(0, -70))
		Audio.sfx("heal", -10.0, 1.05, 0.04)
		_play_attack_anim(Vector2.ZERO, 0.0, 0.0, 0.07, 0.26)
	return healed_any


## Веер энергетических клинков гибридного мини-босса (Палач обетов).
func _fire_hybrid_fan(dir: Vector2) -> void:
	if game == null:
		return
	_play_attack_anim(-dir, 4.0, 0.0, 0.04, 0.16)
	for i in hybrid_count:
		var off := (float(i) - float(hybrid_count - 1) * 0.5) * fan_spread
		_spawn_arrow(dir.rotated(off), shot_damage, 1.05)
	Audio.sfx("shoot", -14.0, 0.72, 0.08)


## Кольцевой залп мини-босса Башни: рунная печать и веер снарядов по кругу.
func _fire_burst() -> void:
	if game == null:
		return
	_play_attack_anim(Vector2.ZERO, 0.0, 0.0, 0.08, 0.24)
	if game.has_method("spawn_cast_sigil"):
		game.spawn_cast_sigil(global_position, radius * 2.3, burst_color, 0.32, "ring", 8)
	var offset := randf() * TAU
	for i in burst_count:
		var ang := offset + TAU * float(i) / float(maxi(1, burst_count))
		var d := Vector2.RIGHT.rotated(ang)
		game.spawn_projectile({
			"pos": global_position + d * (radius + 8.0),
			"dir": d, "team": "enemy", "damage": burst_damage, "crit": false,
			"speed": burst_speed, "radius": 9.0, "pierce": 0,
			"texture": "res://art/proj_orb.svg", "color": burst_color, "ttl": 3.2,
		})
	Audio.sfx("boss_shot", -11.0, 1.35, 0.04)


func _play_attack_anim(dir: Vector2, push: float, spin: float = 0.0, squash: float = 0.0, duration: float = 0.16) -> void:
	anim_dir = dir.normalized() if dir.length() > 0.001 else Vector2.RIGHT
	anim_push = push
	anim_spin = spin
	anim_squash = squash
	anim_total = maxf(0.05, duration)
	anim_t = anim_total


func _shoot(_player: Node2D, dir: Vector2) -> void:
	shot_cd = shot_cooldown * randf_range(0.85, 1.25)
	if game == null:
		return
	# Отдача от выстрела: существо покачивается назад от направления стрельбы.
	_play_attack_anim(-dir, 5.0, 0.0, 0.04, 0.14)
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
	hit_squash_t = 0.16
	hit_squash_strength = clampf(strength, 0.0, 0.35)


func take_damage(amount: float, crit: bool = false, dir: Vector2 = Vector2.ZERO) -> void:
	if not alive:
		return
	var final_amount := amount
	var final_crit := crit
	# Метка смерти (легендарный «Глаз ястреба»): помеченная цель получает +25% урона.
	if marked_t > 0.0:
		final_amount *= 1.25
	# Щит Фалангита: удар спереди почти гасится, с фланга и тыла проходит полностью.
	if _is_blocked_from(dir):
		final_amount *= shield_chip
		final_crit = false
		if game != null and is_instance_valid(game):
			game.spawn_damage_number(global_position + Vector2(randf_range(-8.0, 8.0), -radius - 20.0), "БЛОК", Color(0.62, 0.86, 1.0), 14)
			game.spawn_burst(global_position + facing * (radius + 8.0), Color(0.65, 0.85, 1.0), 5, 180.0, 0.55, 0.25, Vector2(0, 120))
			Audio.sfx("block", -8.0, randf_range(0.95, 1.08), 0.04)
	else:
		# Кровопийца (легендарный «Клык»): атаки вызывают кровотечение.
		if GameState.has_legendary("fang"):
			apply_bleed(6.0, 3.0)
	hp -= final_amount
	GameState.total_damage += final_amount
	flash = 0.09
	_play_squash(0.22 if final_crit else 0.13)
	if game != null:
		var offset := Vector2(randf_range(-8, 8), -radius - 16.0 + randf_range(-4, 4))
		var color := Color(1.0, 0.9, 0.4) if final_crit else Color(1.0, 0.95, 0.9)
		game.spawn_damage_number(global_position + offset, "%d" % int(round(final_amount)), color, 22 if final_crit else 16, final_crit)
		game.spawn_burst(global_position, Color(1.0, 0.82, 0.38) if final_crit else Color(1.0, 0.9, 0.75), 5 if final_crit else 3, 150.0, 0.55, 0.28, Vector2(0, 140))
		game.hitstop(0.04 if final_crit else 0.016)
		if final_crit:
			game.camera_kick(0.014)
		Audio.sfx("hit", -13.0, randf_range(0.9, 1.15), 0.03)
		var player = game.player
		if player != null and is_instance_valid(player):
			var lifesteal := float(player.stats.get("lifesteal", 0.0))
			if lifesteal > 0.0:
				player.drain_health(lifesteal)
	# Криты «Глаза ястреба» метят выжившую цель.
	if final_crit and hp > 0.0 and GameState.has_legendary("eye"):
		apply_mark(4.0)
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
		if hunter:
			game.toast("Охотник повержен! Награда получена")
			game.spawn_blast(global_position, 130.0, Color(1.0, 0.55, 0.35), 0.5)
			Audio.sfx("victory", -11.0, 1.05, 0.03)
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
		if split_count > 0 and not no_split and game.has_method("spawn_split"):
			for i in split_count:
				var ang := TAU * float(i) / float(split_count) + randf_range(-0.3, 0.3)
				game.spawn_split.call_deferred(split_type, global_position + Vector2.RIGHT.rotated(ang) * 26.0, bool(config.get("summoned",false)))
	if paper.is_inside_tree():
		paper.fall(get_parent())
	queue_free()


func _drop_loot() -> void:
	if game == null or bool(config.get("summoned",false)):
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
	if randf() < 0.025:
		game.spawn_pickup({"type": "heal", "pos": global_position, "value": 10.0})

	if elite and game.needs_sigils():
		game.spawn_pickup({"type": "sigil", "pos": global_position + Vector2(0, -20)})

	if GameState.character_allows_enemy_drops():
		var chance := float(GameState.stats.get("loot_chance", 0.018))
		if gatekeeper:
			chance = 1.0
		elif elite:
			chance = maxf(chance, .25)
		var rolled := randf() < chance
		if rolled and not gatekeeper and not game.claim_random_item():
			game.spawn_pickup({"type":"gold", "pos":global_position, "value":4})
		elif rolled:
			var rarity := DB.roll_rarity(GameState.rng)
			if gatekeeper:
				rarity = maxi(rarity, 1)
			elif GameState.location_index == 0:
				rarity = mini(rarity, 1)
			game.spawn_pickup({
				"type": "item",
				"pos": global_position + Vector2(randf_range(-10, 10), -26),
				"item_id": DB.random_item_id(GameState.rng),
				"rarity": rarity,
				"source": "drop",
			})
	# Награда за голову охотника («Метка охотника»): золото, предмет и лечение.
	if bounty:
		for i in 4:
			game.spawn_pickup({
				"type": "gold",
				"pos": global_position + Vector2(randf_range(-46, 46), randf_range(-16, 40)),
				"value": randf_range(8.0, 12.0),
			})
		if GameState.character_allows_world_loot():
			game.spawn_pickup({
				"type": "item",
				"pos": global_position + Vector2(0, -34),
				"item_id": DB.random_item_id(GameState.rng),
				"rarity": maxi(1, DB.roll_rarity(GameState.rng)),
				"source": "world",
			})
		else:
			game.spawn_pickup({"type": "xp", "pos": global_position + Vector2(0, -24), "value": 24.0})
		game.spawn_pickup({"type": "heal", "pos": global_position + Vector2(24, 20), "value": 18.0})

extends CharacterBody2D
## Игрок: движение, рывок и ручные атаки (без автострельбы).
## У каждого персонажа свой характер атаки: конусный взмах с круговой казнью,
## веер стрел с усиленным залпом, рикошетящий нож или взрывающаяся искра.

signal health_changed(current: float, maximum: float)
signal died

var game: Node
var stats: Dictionary = {}
var weapon: Dictionary = {}
var max_hp := 100.0
var hp := 100.0

var attack_cd := 0.0
var dash_cd := 0.0
var dash_time := 0.0
var dash_dir := Vector2.RIGHT
var invuln := 0.0
var flash := 0.0
## Таймер процедурной анимации атаки (выпад, отдача, замах).
var attack_anim := 0.0
var alive := true
var aim_dir := Vector2.RIGHT
var aim_stick := Vector2.ZERO
var using_stick := false
var moving := false
var move_input := Vector2.ZERO
var bob_t := 0.0
var muzzle_t := 0.0
var regen_emit := 0.0
var drain_recovery := 0.0
var wounded := 0.0
var blade_guard := 0.0
## Счётчики комбо: для Стража — круговая казнь каждый N-й удар,
## для Следопыта — усиленный залп каждый N-й выстрел.
var attack_combo := 0
var salvo_counter := 0
var bell_counter := 0
## Отладочный/тестовый флаг: позволяет выполнить атаку без зажатой кнопки.
var force_attack := false
## Второе умение персонажа (ПКМ / RB) и окно идеального рывка.
var skill: Dictionary = {}
var skill_cd := 0.0
var skill_cd_max := 9.0
var perfect_t := 0.0
var perfect_flash := 0.0
## Легендарные предметы: серия «Перчатки», щит «Амулета», второе сердце, чёрная дыра.
var rage_counter := 0
var shield := 0.0
var second_wind_ready := true
var vacuum_cd := 6.0

var sprite: Sprite2D
var rig := preload("res://scripts/paper_rig.gd").new()
var step_phase := 0.0
var gait := 0.0
var grave_rise := 0.0
var turn := 1.0
var facing_target := 1.0
var stride_direction := 1.0
var stride_width := 0.0
var camera: Camera2D


func _ready() -> void:
	add_to_group("player")
	sprite = $Sprite
	camera = $Camera
	GameState.stats_changed.connect(_on_stats_changed)


func setup(game_ref: Node) -> void:
	game = game_ref
	weapon = GameState.get_weapon().duplicate(true)
	skill = GameState.get_skill().duplicate(true)
	skill_cd_max = maxf(1.0, float(skill.get("cooldown", 9.0)))
	skill_cd = 0.0
	rage_counter = 0
	shield = 0.0
	second_wind_ready = true
	vacuum_cd = 6.0
	if not rig.get_parent():
		add_child(rig)
	rig.build(GameState.character_id,GameState.appearance,sprite)
	sprite.texture = rig.get_texture()
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sprite.scale = Vector2.ONE * 0.26
	max_hp = float(GameState.stats.get("max_hp", 100.0))
	stats = GameState.stats.duplicate(true)
	hp = max_hp
	var world: Vector2 = game.world_size if "world_size" in game else game.arena_size
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = int(world.x)
	camera.limit_bottom = int(world.y)
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 8.0
	health_changed.emit(hp, max_hp)
	queue_redraw()


func _physics_process(delta: float) -> void:
	if not alive:
		return
	if game != null and is_instance_valid(game) and float(game.get("freeze_t")) > 0.0:
		return
	attack_cd = maxf(0.0, attack_cd - delta)
	dash_cd = maxf(0.0, dash_cd - delta)
	dash_time = maxf(0.0, dash_time - delta)
	invuln = maxf(0.0, invuln - delta)
	flash = maxf(0.0, flash - delta)
	muzzle_t = maxf(0.0, muzzle_t - delta)
	skill_cd = maxf(0.0, skill_cd - delta)
	perfect_t = maxf(0.0, perfect_t - delta)
	perfect_flash = maxf(0.0, perfect_flash - delta)
	# «Чёрная дыра» (легендарный магнит): раз в 6 с втягивает все пикапы в радиусе 650.
	if GameState.has_legendary("magnet") and game != null and game.has_method("vacuum_pickups"):
		vacuum_cd -= delta
		if vacuum_cd <= 0.0:
			var pulled: int = game.vacuum_pickups(global_position, 650.0)
			vacuum_cd = 6.0 if pulled > 0 else 1.0

	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	move_input = input
	moving = input.length() > 0.12
	aim_stick = Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down", 0.24)
	using_stick = aim_stick.length() > 0.24
	if using_stick:
		aim_stick = aim_stick.normalized()

	if Input.is_action_just_pressed("dash") and dash_cd <= 0.0:
		var has_boots := GameState.has_legendary("boots")
		dash_dir = input.normalized() if moving else aim_dir
		dash_time = 0.2 if has_boots else 0.16
		dash_cd = (1.5 / maxf(0.35, float(stats.get("dash_haste", 1.0)))) * (0.75 if has_boots else 1.0)
		invuln = maxf(invuln, 0.5 if has_boots else 0.28)
		Audio.sfx("dash", -7.0)
		if game != null:
			game.spawn_ghost(sprite.texture, global_position, sprite.scale, sprite.modulate)
			game.spawn_burst(global_position, Color(0.85, 0.8, 0.72, 0.75), 6, 90.0, 0.8, 0.3, Vector2.ZERO)
		_check_perfect_dodge()
		_legendary_dash_burst()

	blade_guard = maxf(0.0, blade_guard - delta)
	wounded = maxf(0.0, wounded - delta)
	drain_recovery = maxf(0.0, drain_recovery - delta)
	var regen := float(stats.get("regen", 0.0))
	if regen > 0.0 and hp < max_hp:
		hp = minf(max_hp, hp + regen * delta * (.25 if wounded > 0.0 else 1.0))
		regen_emit = maxf(0.0, regen_emit - delta)
		if regen_emit <= 0.0:
			regen_emit = 0.25
			health_changed.emit(hp, max_hp)

	var speed := float(stats.get("speed", 230.0))
	if dash_time > 0.0:
		velocity = dash_dir * speed * (3.5 if GameState.has_legendary("boots") else 3.1)
	else:
		velocity = input * speed * (0.44 if Input.is_key_pressed(KEY_CTRL) else 1.0)
	move_and_slide()

	if game != null:
		if game.has_method("clamp_to_level"):
			global_position = game.clamp_to_level(global_position, 30.0)
		else:
			var arena := Rect2(Vector2(50, 50), game.arena_size - Vector2(100, 100))
			global_position = global_position.clamp(arena.position, arena.end)

	_update_aim()
	_attack()
	if Input.is_action_just_pressed("skill") and skill_cd <= 0.0 and not skill.is_empty():
		_use_skill()
	_update_visual(delta)


func _damage_bonus() -> float:
	return 1.3 if perfect_t > 0.0 else 1.0


func _update_aim() -> void:
	if using_stick:
		aim_dir = aim_stick
		return
	var mouse := get_global_mouse_position()
	var to_mouse := mouse - global_position
	if to_mouse.length() > 6.0:
		aim_dir = to_mouse.normalized()
	elif moving:
		aim_dir = move_input.normalized()


## Ручная атака: срабатывает только при зажатой кнопке (ЛКМ / RT / стик прицела).
func _attack() -> void:
	if attack_cd > 0.0:
		return
	var cfg: Dictionary = weapon
	var manual := force_attack or using_stick or Input.is_action_pressed("attack") or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if bool(cfg.get("melee", false)):
		if manual:
			_melee_attack()
		return
	if not manual:
		return
	_ranged_attack(cfg)


func _ranged_attack(cfg: Dictionary) -> void:
	var kind := str(cfg.get("attack_kind", "shot"))
	var extra := int(stats.get("multishot", 0))
	# Эволюция приёма (2 легендарных + побеждённый Стражник врат; Аскету — 3 дара).
	var evolved := GameState.has_evolution()
	# «Серия» (легендарная перчатка): каждая 4-я атака — гарантированный крит с +35% урона.
	var rage_crit := false
	var rage_mult := 1.0
	if GameState.has_legendary("glove"):
		rage_counter += 1
		if rage_counter % 4 == 0:
			rage_crit = true
			rage_mult = 1.35
	if kind == "volley":
		salvo_counter += 1
		var salvo_every := int(cfg.get("salvo_every", 0))
		# «Буря стрел» (эволюция Следопыта): усиленный залп вдвое чаще.
		if evolved and salvo_every > 1:
			salvo_every = maxi(2, int(ceil(float(salvo_every) * 0.5)))
		var is_salvo := salvo_every > 0 and salvo_counter % salvo_every == 0
		var shots := int(cfg.get("salvo_shots", 5)) if is_salvo else int(cfg.get("shots", 3))
		shots += extra
		if evolved:
			shots += 2
		var spread := float(cfg.get("spread", 0.2)) * (1.25 if is_salvo else 1.0)
		var bonus_pierce := int(cfg.get("salvo_pierce", 0)) if is_salvo else 0
		if evolved:
			bonus_pierce += 1
		_fire_fan(shots, spread, bonus_pierce, is_salvo, rage_crit, rage_mult)
		return
	if kind == "bell":
		bell_counter += 1
		var ring_every := int(cfg.get("ring_every", 3))
		# «Погребальный набат» (эволюция Звонаря): кольцо звучит каждый 2-й удар.
		if evolved and ring_every > 2:
			ring_every -= 1
		if ring_every > 0 and bell_counter % ring_every == 0:
			_fire_bell_ring(int(cfg.get("ring_shots", 8)), float(cfg.get("ring_damage_mult", 0.62)), rage_crit, rage_mult)
		else:
			var bell_spread := 0.075 * float(maxi(0, extra))
			_fire_fan(1 + extra, bell_spread, 0, false, rage_crit, rage_mult)
		return
	var shots := 1 + extra
	var total_spread := 0.075 * float(maxi(0, shots - 1))
	_fire_fan(shots, total_spread, 0, false, rage_crit, rage_mult)


func _shot_damage(cfg: Dictionary) -> float:
	var extra := int(stats.get("multishot", 0))
	return float(stats.get("damage", 10.0)) * float(cfg.get("damage", 1.0)) / (1.0 + 0.6 * float(extra)) * _damage_bonus()


func _fire_fan(count: int, spread_total: float, bonus_pierce: int, empowered: bool, force_crit: bool = false, rage_mult: float = 1.0) -> void:
	var cfg: Dictionary = weapon
	var damage := _shot_damage(cfg) * rage_mult
	for i in count:
		var offset := 0.0
		if count > 1:
			offset = lerpf(-spread_total * 0.5, spread_total * 0.5, float(i) / float(count - 1))
		var dir := aim_dir.rotated(offset + randf_range(-0.022, 0.022))
		_spawn_shot(cfg, dir, damage, bonus_pierce, empowered, force_crit)
	attack_cd = maxf(0.08, float(cfg.get("cooldown", 0.5)) / maxf(0.2, float(stats.get("attack_speed", 1.0))))
	muzzle_t = 0.08
	attack_anim = 0.18
	Audio.sfx("shoot", -11.0, float(cfg.get("sfx_pitch", 1.0)), 0.05)
	if force_crit:
		Audio.sfx("crit", -9.0, 1.05, 0.03)
	game.spawn_muzzle(global_position + aim_dir * 26.0, cfg.get("color", Color.WHITE))


## Кольцевой звон Звонаря: N разрядов по кругу с пониженным уроном.
func _fire_bell_ring(count: int, mult: float, force_crit: bool = false, rage_mult: float = 1.0) -> void:
	var cfg: Dictionary = weapon
	var damage := _shot_damage(cfg) * mult * rage_mult
	var n := maxi(4, count)
	for i in n:
		var dir := Vector2.RIGHT.rotated(TAU * float(i) / float(n) + aim_dir.angle())
		_spawn_shot(cfg, dir, damage * (2.2 if i == 0 else 1.0), 0, false, force_crit)
	attack_cd = maxf(0.08, float(cfg.get("cooldown", 0.5)) / maxf(0.2, float(stats.get("attack_speed", 1.0))))
	muzzle_t = 0.08
	attack_anim = 0.18
	var col: Color = cfg.get("color", Color.WHITE)
	Audio.sfx("shoot", -12.0, float(cfg.get("sfx_pitch", 1.0)) * 0.9, 0.05)
	if force_crit:
		Audio.sfx("crit", -9.0, 1.05, 0.03)
	game.spawn_muzzle(global_position, col)
	game.spawn_blast(global_position, 64.0, col, 0.26)


func _spawn_shot(cfg: Dictionary, dir: Vector2, damage: float, bonus_pierce: int = 0, empowered: bool = false, force_crit: bool = false) -> void:
	var crit_chance := float(stats.get("crit", 0.05))
	var crit_mult := float(stats.get("crit_mult", 1.8))
	var crit := force_crit or randf() < crit_chance
	var total := damage * (crit_mult if crit else 1.0)
	if empowered:
		total *= 1.2
	if force_crit:
		game.spawn_burst(global_position + dir * 26.0, Color(1.0, 0.72, 0.3), 5, 170.0, 0.6, 0.28, Vector2.ZERO)
	var texture_name := str(cfg.get("texture", "orb"))
	var texture_path := "res://art/proj_%s.svg" % texture_name
	var speed := float(cfg.get("speed", 500.0))
	var proj_range := float(cfg.get("range", 520.0))
	var evolved := GameState.has_evolution()
	var pierce := int(cfg.get("pierce", 0)) + int(stats.get("pierce", 0)) + bonus_pierce
	# «Бумеранг» (эволюция Мародёра): нож пробивает цель и рикошетит дальше.
	if evolved and int(cfg.get("bounces", 0)) > 0:
		pierce += 1
	var out := {
		"pos": global_position + dir * 24.0,
		"dir": dir,
		"team": "player",
		"damage": total,
		"crit": crit,
		"speed": speed,
		"radius": float(cfg.get("radius", 9.0)) * (1.15 if empowered else 1.0),
		"pierce": pierce,
		"texture": texture_path,
		"color": cfg.get("color", Color.WHITE),
		"ttl": proj_range / maxf(1.0, speed) + 0.05,
		"spin": 7.0 if texture_name == "slash" else (12.0 if texture_name == "knife" else 0.0),
	}
	if int(cfg.get("bounces", 0)) > 0:
		var bmult := float(cfg.get("bounce_mult", 0.85))
		if evolved:
			bmult = maxf(bmult, 0.95)
		out["bounces"] = int(cfg.get("bounces", 0)) + (2 if evolved else 0)
		out["bounce_range"] = float(cfg.get("bounce_range", 280.0)) + (80.0 if evolved else 0.0)
		out["bounce_mult"] = bmult
		out["bounce_damage"] = total * bmult
	if float(cfg.get("splash_radius", 0.0)) > 0.0:
		var splash_mult := float(cfg.get("splash_mult", 0.6)) + (0.25 if evolved else 0.0)
		# «Цепная молния» (эволюция Аскета): шире, сильнее и с разрядом на 2 соседей.
		out["splash_radius"] = float(cfg.get("splash_radius", 0.0)) * (1.35 if evolved else 1.0)
		out["splash_mult"] = splash_mult
		out["splash_damage"] = total * splash_mult
		# Встроенная цепь (Звонарь): каждый разряд перескакивает на соседей;
		# эволюция «Погребальный набат» добавляет +2 прыжка и расширяет взрыв.
		var chain_count := int(cfg.get("chain", 0))
		if chain_count > 0:
			if evolved:
				chain_count += 2
				out["splash_radius"] = float(out["splash_radius"]) * 1.2
			out["chain"] = chain_count
		if evolved and str(cfg.get("attack_kind", "")) == "orb":
			out["chain"] = maxi(chain_count, 2)
	game.spawn_projectile(out)


func _melee_attack() -> void:
	var cfg: Dictionary = weapon
	var evolved := GameState.has_evolution()
	var radius := float(cfg.get("melee_radius", 135.0)) * (1.0 + float(stats.get("melee_radius_pct", 0.0)) / 100.0)
	if evolved:
		radius *= 1.2
	attack_combo += 1
	var combo_every := int(cfg.get("combo_every", 3))
	var spin := combo_every > 0 and attack_combo % combo_every == 0
	var arc_deg := 360.0 if spin else float(cfg.get("arc_deg", 120.0))
	var targets := _targets_in_arc(radius, arc_deg)
	var base_damage := float(stats.get("damage", 10.0)) * float(cfg.get("damage", 1.0)) * _damage_bonus()
	base_damage *= 1.0 + float(stats.get("melee_damage_pct", 0.0)) / 100.0
	if spin:
		if not targets.is_empty():
			blade_guard = 1.0
		base_damage *= float(cfg.get("combo_mult", 1.25))
	# «Серия» (легендарная перчатка): каждая 4-я атака — гарантированный крит с +35% урона.
	var rage_crit := false
	if GameState.has_legendary("glove"):
		rage_counter += 1
		if rage_counter % 4 == 0:
			rage_crit = true
			base_damage *= 1.35
	var crit_chance := float(stats.get("crit", 0.05))
	var crit_mult := float(stats.get("crit_mult", 1.8))
	for enemy in targets:
		var crit := rage_crit or randf() < crit_chance
		var damage := base_damage * (crit_mult if crit else 1.0)
		var dir: Vector2 = (enemy.global_position - global_position).normalized()
		enemy.take_damage(damage, crit, dir)
		# «Раскол» (легендарная призма): крит задевает врагов рядом с целью.
		if crit and GameState.has_legendary("prism") and game != null and game.has_method("damage_enemies_in_radius"):
			game.damage_enemies_in_radius(enemy.global_position, 90.0, damage * 0.35, enemy.get_instance_id())
	attack_cd = maxf(0.12, float(cfg.get("cooldown", 0.62)) / maxf(0.2, float(stats.get("attack_speed", 1.0))))
	muzzle_t = 0.08
	attack_anim = 0.18
	var color: Color = cfg.get("color", Color.WHITE)
	game.spawn_melee_arc(global_position, radius, color, 0.24, aim_dir.angle(), arc_deg)
	Audio.sfx("shoot", -14.0 if not spin else -11.0, float(cfg.get("sfx_pitch", 0.8)), 0.04)
	if rage_crit:
		Audio.sfx("crit", -9.0, 1.0, 0.03)
	if not targets.is_empty():
		game.shake(3.8 if spin else 1.8)
	if spin:
		game.spawn_blast(global_position, radius * 0.9, color, 0.3)
	# «Клинок-вихрь» (эволюция Стража): каждый взмах выпускает огненную волну.
	if evolved and str(cfg.get("attack_kind", "slash")) == "slash":
		_launch_evolution_wave(base_damage)


func _launch_evolution_wave(base_damage: float) -> void:
	if game == null:
		return
	var wave_dir := aim_dir
	var dmg := base_damage * 0.75
	var tex := "res://art/proj_slash.svg" if ResourceLoader.exists("res://art/proj_slash.svg") else "res://art/proj_orb.svg"
	game.spawn_projectile({
		"pos": global_position + wave_dir * 34.0,
		"dir": wave_dir, "team": "player", "damage": dmg, "crit": false,
		"speed": 640.0, "radius": 20.0, "pierce": 99,
		"texture": tex, "color": Color(1.0, 0.55, 0.25), "ttl": 0.85, "spin": 8.0,
		"splash_radius": 72.0, "splash_mult": 0.45, "splash_damage": dmg * 0.45,
	})


## Второе умение персонажа (ПКМ / RB): у каждого героя свой эффект.
func _use_skill() -> bool:
	if skill.is_empty() or skill_cd > 0.0 or not alive:
		return false
	# «Оберег» (легендарный): перезарядка умения −25%.
	skill_cd = skill_cd_max * (0.75 if GameState.has_legendary("charm") else 1.0)
	attack_anim = 0.18
	var kind := str(skill.get("kind", "quake"))
	var eff := float(stats.get("damage", 10.0)) * 0.1 * _damage_bonus()
	var color: Color = skill.get("color", Color(1.0, 0.85, 0.5))
	match kind:
		"quake":
			var radius := float(skill.get("radius", 230.0))
			var dmg := eff * float(skill.get("damage", 3.6))
			if game != null:
				game.spawn_blast(global_position, radius, color, 0.45)
				game.spawn_blast(global_position, radius * 0.6, Color(1, 0.95, 0.8), 0.3)
				game.spawn_burst(global_position, color, 26, 320.0, 1.25, 0.55, Vector2(0, 120))
				game.spawn_burst(global_position, Color(0.6, 0.52, 0.45, 0.8), 12, 150.0, 1.6, 0.8, Vector2(0, -40))
				game.damage_enemies_in_radius(global_position, radius, dmg, 0)
				game.shake(10.0)
				game.camera_kick(0.035)
				game.hitstop(0.05)
			Audio.sfx("explosion", -8.0, 0.8, 0.04)
		"rain":
			var count := int(skill.get("arrows", 12))
			var base := float(skill.get("damage", 1.15)) * eff / (1.0 + 0.6 * float(int(stats.get("multishot", 0))))
			var crit_chance := float(stats.get("crit", 0.05))
			var crit_mult := float(stats.get("crit_mult", 1.8))
			for i in count:
				var a := TAU * float(i) / float(count) + aim_dir.angle()
				var dir := Vector2.RIGHT.rotated(a)
				var crit := randf() < crit_chance
				game.spawn_projectile({
					"pos": global_position + dir * 24.0, "dir": dir, "team": "player",
					"damage": base * (crit_mult if crit else 1.0), "crit": crit,
					"speed": float(skill.get("speed", 760.0)), "radius": 8.0, "pierce": 1,
					"texture": "res://art/proj_arrow.svg", "color": color, "ttl": 0.85, "spin": 0.0,
				})
			if game != null:
				game.spawn_blast(global_position, 70.0, color, 0.3)
				game.spawn_burst(global_position, color, 12, 220.0, 0.8, 0.4, Vector2.ZERO)
				game.shake(4.0)
			Audio.sfx("shoot", -9.0, 1.1, 0.05)
		"knives":
			var count2 := int(skill.get("count", 8))
			var base2 := float(skill.get("damage", 0.95)) * eff / (1.0 + 0.6 * float(int(stats.get("multishot", 0))))
			for i in count2:
				var a2 := TAU * float(i) / float(count2) + aim_dir.angle()
				var dir2 := Vector2.RIGHT.rotated(a2)
				game.spawn_projectile({
					"pos": global_position + dir2 * 24.0, "dir": dir2, "team": "player",
					"damage": base2, "crit": false, "speed": 620.0, "radius": 9.0, "pierce": 0,
					"texture": "res://art/proj_knife.svg", "color": color, "ttl": 0.95, "spin": 12.0,
					"bounces": int(skill.get("bounces", 2)) + int(stats.get("pierce", 0)),
					"bounce_range": 260.0, "bounce_mult": 0.85, "bounce_damage": base2 * 0.85,
				})
			if game != null:
				game.spawn_blast(global_position, 80.0, color, 0.3)
				game.spawn_burst(global_position, color, 12, 220.0, 0.8, 0.4, Vector2.ZERO)
				game.shake(4.0)
			Audio.sfx("shoot", -9.0, 1.35, 0.05)
		"nova":
			var radius2 := float(skill.get("radius", 280.0))
			var dmg2 := eff * float(skill.get("damage", 3.2))
			if game != null:
				game.spawn_blast(global_position, radius2, color, 0.5)
				game.spawn_blast(global_position, radius2 * 0.55, Color(1, 1, 0.9), 0.32)
				game.spawn_burst(global_position, color, 30, 340.0, 1.25, 0.6, Vector2.ZERO)
				game.damage_enemies_in_radius(global_position, radius2, dmg2, 0)
				game.shake(9.0)
				game.camera_kick(0.035)
				game.hitstop(0.05)
			heal(float(skill.get("heal", 14.0)))
			Audio.sfx("gate", -6.0, 1.2, 0.04)
		"bell":
			var radius3 := float(skill.get("radius", 250.0))
			var dmg3 := eff * float(skill.get("damage", 2.7))
			if game != null:
				game.spawn_cast_sigil(global_position, radius3 * 0.9, color, 0.45, "ring", 12)
				game.spawn_blast(global_position, radius3, color, 0.55)
				game.spawn_blast(global_position, radius3 * 0.6, Color(1.0, 0.96, 0.85), 0.36)
				game.spawn_burst(global_position, color, 26, 320.0, 1.15, 0.55, Vector2.ZERO)
				game.damage_enemies_in_radius(global_position, radius3, dmg3, 0)
				game.chain_lightning(global_position, 0, dmg3 * 0.55, int(skill.get("chain", 4)), radius3 * 1.5)
				game.shake(9.0)
				game.camera_kick(0.035)
				game.hitstop(0.05)
			heal(float(skill.get("heal", 12.0)))
			Audio.sfx("gate", -6.0, 1.0, 0.04)
	if game != null and game.has_method("on_skill_used"):
		game.on_skill_used(kind)
	return true


## Идеальный рывок: если в момент рывка рядом был вражеский снаряд —
## +30% урона на 3 секунды, лечение и ускорение перезарядки умения.
func _check_perfect_dodge() -> void:
	var p0 := global_position
	var p1 := global_position + dash_dir * 90.0
	var found := false
	for node in get_tree().get_nodes_in_group("enemy_projectiles"):
		if not is_instance_valid(node):
			continue
		if _dist_point_segment_sq(node.global_position, p0, p1) <= 46.0 * 46.0:
			found = true
			break
	if not found:
		return
	perfect_t = 3.0
	perfect_flash = 0.6
	skill_cd = maxf(0.0, skill_cd - 2.0)
	heal(max_hp * 0.03)
	if game != null and game.has_method("on_perfect_dodge"):
		game.on_perfect_dodge(global_position)


## «Порыв» (легендарное перо): рывок оставляет взрывную волну вокруг старта.
func _legendary_dash_burst() -> void:
	if not GameState.has_legendary("feather") or game == null:
		return
	game.damage_enemies_in_radius(global_position, 130.0, 26.0, 0)
	game.spawn_blast(global_position, 130.0, Color(0.55, 0.9, 1.0), 0.32)
	game.spawn_burst(global_position, Color(0.7, 0.95, 1.0), 12, 230.0, 0.8, 0.4, Vector2.ZERO)


func _dist_point_segment_sq(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var len2 := ab.length_squared()
	if len2 <= 0.0001:
		return p.distance_squared_to(a)
	var t := clampf((p - a).dot(ab) / len2, 0.0, 1.0)
	return p.distance_squared_to(a + ab * t)


## Цели в конусе (или круге, если arc_deg >= 360) в направлении прицела.
func _targets_in_arc(radius: float, arc_deg: float) -> Array:
	var result: Array = []
	var half := deg_to_rad(arc_deg) * 0.5
	for node in get_tree().get_nodes_in_group("targetable"):
		if not is_instance_valid(node):
			continue
		if node.has_method("is_targetable") and not node.is_targetable():
			continue
		var enemy_radius := 0.0
		if "radius" in node:
			enemy_radius = float(node.get("radius"))
		var to_enemy: Vector2 = node.global_position - global_position
		var dist := to_enemy.length()
		if dist > radius + enemy_radius:
			continue
		if arc_deg < 359.0 and dist > 1.0:
			var angle_off := absf(aim_dir.angle_to(to_enemy))
			if angle_off > half + atan2(enemy_radius, maxf(1.0, dist)):
				continue
		result.append(node)
	return result


func _update_visual(delta: float) -> void:
	bob_t += delta * (10.0 if moving else 4.0)
	attack_anim = maxf(0.0, attack_anim - delta)
	var distance := get_position_delta().length()
	var pace := clampf(distance / maxf(0.001,delta * float(stats.get("speed",230.0))),0,1)
	gait = lerpf(gait,pace,1.0-exp(-delta*11.0))
	var off := Vector2(0,-2)
	var sx := 0.26
	var sy := sx
	var target_rot := 0.0
	if grave_rise > 0.0:
		grave_rise = maxf(0.0,grave_rise-delta*(3.6 if moving else .85))
		var rise := smoothstep(0.0,1.0,1.0-grave_rise)
		off.y += (1.0-rise)*18.0
		sy *= .20+.80*rise
		sx *= .75+.25*rise
	if gait > .01:
		var stride := lerpf(52,88,smoothstep(.45,1,gait))
		var direction := -1.0 if move_input.x < -.15 else 1.0
		stride_direction = lerpf(stride_direction, direction, 1.0 - exp(-delta * 23.0))
		var travel := lerpf(minf(distance, delta * 320), delta * float(stats.get("speed", 230.0)) * gait, .2)
		step_phase = fposmod(step_phase + stride_direction * travel / stride, 1.0)
	var facing := move_input.x
	if dash_time > 0.0:
		facing = dash_dir.x
	elif attack_anim > 0.0 or using_stick or not moving:
		facing = aim_dir.x
	if absf(facing) > 0.18:
		facing_target = signf(facing)
	turn = lerpf(turn, facing_target, 1.0 - exp(-delta * 16.0))
	stride_width = lerpf(stride_width, absf(move_input.x), 1.0 - exp(-delta * 15.0))
	rig.pose(step_phase * TAU, gait, attack_anim / .18, clampf(flash * 10, 0, 1), clampf(dash_time / .16, 0, 1), turn, stride_width)
	# Анимация атаки: выпад/отдача/замах в зависимости от приёма.
	if attack_anim > 0.0:
		var ak := 1.0 - clampf(attack_anim / 0.18, 0.0, 1.0)
		var lunge := sin(ak * PI)
		var kind := str(weapon.get("attack_kind", "slash"))
		match kind:
			"volley":
				off -= aim_dir * (4.5 * lunge)
				sx *= 1.0 + 0.035 * lunge
				sy *= 1.0 - 0.02 * lunge
			"orb":
				off += aim_dir * (5.0 * lunge)
				sx *= 1.0 + 0.065 * lunge
				sy *= 1.0 - 0.05 * lunge
			"ricochet":
				off += aim_dir * (10.0 * lunge)
				target_rot += 0.2 * lunge * (1.0 if aim_dir.x >= 0.0 else -1.0)
				sx *= 1.0 + 0.04 * lunge
			_:
				off += aim_dir * (6.0 * lunge)
				sx *= 1.0 - 0.06 * lunge
				sy *= 1.0 + 0.055 * lunge
				target_rot += 0.1 * lunge * (1.0 if aim_dir.x >= 0.0 else -1.0)
	# Рывок: вытянуться вдоль направления.
	if dash_time > 0.0:
		var dk := clampf(dash_time / 0.16, 0.0, 1.0)
		off -= dash_dir * (6.0 * dk)
		sx *= 1.0 + 0.14 * dk
		sy *= 1.0 - 0.10 * dk
	sprite.position = sprite.position.lerp(off, 1.0-exp(-delta*18.0))
	sprite.scale = Vector2(sx, sy)
	sprite.rotation = lerpf(sprite.rotation, target_rot, 1.0-exp(-delta*14.0))
	if flash > 0.0:
		sprite.modulate = Color(1.0, 0.55, 0.55)
	elif invuln > 0.0:
		var a := 0.55 + 0.45 * absf(sin(Time.get_ticks_msec() * 0.02))
		sprite.modulate = Color(1, 1, 1, a)
	elif perfect_t > 0.0:
		sprite.modulate = Color(1.18, 1.08, 0.82)
	else:
		sprite.modulate = Color(1, 1, 1, 1)
	if grave_rise>0.0:
		sprite.modulate.a *= smoothstep(.20,.64,1.0-grave_rise)
	queue_redraw()


func _on_stats_changed() -> void:
	var old_max := max_hp
	stats = GameState.stats.duplicate(true)
	max_hp = float(stats.get("max_hp", 100.0))
	var diff := max_hp - old_max
	if diff > 0.0:
		hp += diff
	hp = clampf(hp, 0.0, max_hp)
	health_changed.emit(hp, max_hp)


func take_damage(amount: float) -> void:
	if not alive or invuln > 0.0:
		return
	if blade_guard > 0.0:
		amount *= .60
		blade_guard = 0.0
	var dmg := maxf(maxf(1.0, amount * .35), amount - float(stats.get("armor", 0.0)))
	# «Щит крови» (легендарный амулет): урон сначала поглощает щит.
	if shield > 0.0:
		var absorbed := minf(shield, dmg)
		shield -= absorbed
		dmg -= absorbed
		if game != null and absorbed > 0.0:
			game.spawn_burst(global_position, Color(0.55, 0.78, 1.0), 6, 170.0, 0.65, 0.3, Vector2.ZERO)
			game.spawn_damage_number(global_position + Vector2(0, -38), "щит -%d" % int(round(absorbed)), Color(0.6, 0.82, 1.0), 14)
		if dmg <= 0.001:
			invuln = 0.3
			flash = 0.08
			Audio.sfx("hit", -11.0, 1.3, 0.03)
			health_changed.emit(hp, max_hp)
			return
	wounded = 3.0
	hp -= dmg
	GameState.note_stat("damage_taken", dmg)
	invuln = 0.5
	flash = 0.12
	if game != null:
		game.shake(7.0)
		game.spawn_damage_number(global_position + Vector2(0, -38), "-%d" % int(round(dmg)), Color(1.0, 0.35, 0.35), 20)
		game.on_player_hurt(dmg)
		game.spawn_burst(global_position, Color(1.0, 0.32, 0.32), 8, 170.0, 0.7, 0.35, Vector2(0, 120))
		game.camera_kick(0.035)
		game.hitstop(0.035)
	Audio.sfx("hurt", -6.0)
	if hp <= 0.0:
		# «Второе сердце» (легендарное): раз в локацию смертельный удар оставляет 50% HP.
		if GameState.has_legendary("heart") and second_wind_ready:
			second_wind_ready = false
			hp = max_hp * 0.5
			invuln = 1.5
			if game != null:
				game.toast("Второе сердце: смертельный удар пережит!")
				game.spawn_blast(global_position, 150.0, Color(0.55, 1.0, 0.7), 0.5)
				game.spawn_burst(global_position, Color(0.6, 1.0, 0.75), 22, 280.0, 1.1, 0.6, Vector2(0, -60))
				game.camera_kick(0.04)
				Audio.sfx("levelup", -6.0, 1.2, 0.03)
			health_changed.emit(hp, max_hp)
			return
		health_changed.emit(hp, max_hp)
		_die()
		return
	health_changed.emit(hp, max_hp)
	# «Отражение» (легендарный панцирь): удар по герою испускает волну по врагам вокруг.
	if GameState.has_legendary("shell") and game != null and game.has_method("damage_enemies_in_radius"):
		game.damage_enemies_in_radius(global_position, 150.0, 40.0, 0)
		game.spawn_blast(global_position, 150.0, Color(0.7, 0.85, 1.0), 0.35)
		game.spawn_burst(global_position, Color(0.75, 0.88, 1.0), 14, 260.0, 0.9, 0.4, Vector2.ZERO)
		Audio.sfx("explosion", -11.0, 1.25, 0.03)


# Limit simultaneous hits from explosions, piercing shots and area attacks.
func drain_health(amount: float) -> void:
	if drain_recovery <= 0.0 and amount > 0.0:
		drain_recovery = .65
		heal(minf(amount, 4.0) * (.25 if wounded > 0.0 else .65))


func heal(amount: float) -> void:
	if not alive or amount <= 0.0:
		return
	# «Оберег» (легендарный): всё лечение +25%.
	if GameState.has_legendary("charm"):
		amount *= 1.25
	var before := hp
	hp = minf(max_hp, hp + amount)
	# «Щит крови» (легендарный амулет): избыток лечения превращается в щит (до 40% макс. HP).
	if GameState.has_legendary("amulet"):
		var excess := before + amount - max_hp
		if excess > 0.01:
			shield = minf(max_hp * 0.4, shield + excess)
			if game != null:
				game.spawn_burst(global_position, Color(0.55, 0.78, 1.0), 6, 150.0, 0.65, 0.35, Vector2.ZERO)
	if hp > before + 0.05 and game != null:
		game.spawn_damage_number(global_position + Vector2(0, -42), "+%d" % int(round(hp - before)), Color(0.45, 1.0, 0.55), 16)
	health_changed.emit(hp, max_hp)


func _die() -> void:
	alive = false
	velocity = Vector2.ZERO
	sprite.modulate = Color(0.5, 0.5, 0.55, 0.8)
	health_changed.emit(0.0, max_hp)
	died.emit()


func _draw() -> void:
	draw_set_transform(Vector2(0, 25), 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 25.0, Color(0, 0, 0, 0.33))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_arc(Vector2.ZERO, 26.0, 0.0, TAU, 32, Color(1, 1, 1, 0.05), 1.5)
	if perfect_t > 0.0 or perfect_flash > 0.0:
		var pulse := 0.5 + 0.5 * sin(bob_t * 4.0)
		draw_arc(Vector2.ZERO, 34.0 + pulse * 4.0, 0.0, TAU, 32, Color(1.0, 0.85, 0.4, 0.55 + pulse * 0.25), 2.5)
	if blade_guard > 0.0:
		draw_arc(Vector2.ZERO, 32, -PI*.5, -PI*.5 + TAU*blade_guard, 40, Color("ffd686"), 2.5, true)
	if shield > 0.0 and max_hp > 0.0:
		var sratio := clampf(shield / (max_hp * 0.4), 0.0, 1.0)
		draw_arc(Vector2.ZERO, 30.0, -PI * 0.5, -PI * 0.5 + TAU * sratio, 32, Color(0.55, 0.78, 1.0, 0.8), 3.0, true)
	# Эволюция приёма: цветное кольцо вокруг героя.
	if GameState.has_evolution():
		var evo_col: Color = DB.evolution(GameState.character_id).get("color", Color(1.0, 0.7, 0.3))
		draw_arc(Vector2.ZERO, 38.0 + sin(bob_t * 2.0) * 2.0, 0.0, TAU, 32, Color(evo_col.r, evo_col.g, evo_col.b, 0.26), 2.2, true)
	if bool(weapon.get("melee", false)):
		var radius := float(weapon.get("melee_radius", 135.0)) * (1.0 + float(stats.get("melee_radius_pct", 0.0)) / 100.0)
		var arc_deg := float(weapon.get("arc_deg", 120.0))
		if int(weapon.get("combo_every", 0)) > 0:
			var next_spin := attack_combo + 1
			if next_spin % int(weapon.get("combo_every", 3)) == 0:
				draw_arc(Vector2.ZERO, radius, 0.0, TAU, 72, Color(1.0, 0.85, 0.5, 0.09 + 0.05 * sin(bob_t * 3.0)), 2.0)
			else:
				var half := deg_to_rad(arc_deg) * 0.5
				draw_arc(Vector2.ZERO, radius, aim_dir.angle() - half, aim_dir.angle() + half, 24, Color(1.0, 0.82, 0.5, 0.09), 1.8)

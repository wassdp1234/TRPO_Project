extends CharacterBody2D
## Игрок: движение, рывок, авто-атака ближайшей цели и стрельба по курсору.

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
var alive := true
var aim_dir := Vector2.RIGHT
var aim_stick := Vector2.ZERO
var using_stick := false
var moving := false
var bob_t := 0.0
var muzzle_t := 0.0
var regen_emit := 0.0

var sprite: Sprite2D
var camera: Camera2D


func _ready() -> void:
	add_to_group("player")
	sprite = $Sprite
	camera = $Camera
	GameState.stats_changed.connect(_on_stats_changed)


func setup(game_ref: Node) -> void:
	game = game_ref
	weapon = GameState.get_weapon().duplicate(true)
	var char_cfg := GameState.get_character()
	sprite.texture = load(char_cfg.get("sprite", "res://art/char_knight.svg"))
	sprite.scale = Vector2(1.18, 1.18)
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
	attack_cd = maxf(0.0, attack_cd - delta)
	dash_cd = maxf(0.0, dash_cd - delta)
	dash_time = maxf(0.0, dash_time - delta)
	invuln = maxf(0.0, invuln - delta)
	flash = maxf(0.0, flash - delta)
	muzzle_t = maxf(0.0, muzzle_t - delta)

	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	moving = input.length() > 0.12
	aim_stick = Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down", 0.24)
	using_stick = aim_stick.length() > 0.24
	if using_stick:
		aim_stick = aim_stick.normalized()
	if moving and not Input.is_action_pressed("attack") and not using_stick:
		aim_dir = input.normalized()

	if Input.is_action_just_pressed("dash") and dash_cd <= 0.0:
		dash_dir = input.normalized() if moving else aim_dir
		dash_time = 0.16
		dash_cd = 1.5 / maxf(0.35, float(stats.get("dash_haste", 1.0)))
		invuln = maxf(invuln, 0.28)
		Audio.sfx("dash", -7.0)
		if game != null:
			game.spawn_ghost(sprite.texture, global_position, sprite.scale, sprite.modulate)

	var regen := float(stats.get("regen", 0.0))
	if regen > 0.0 and hp < max_hp:
		hp = minf(max_hp, hp + regen * delta)
		regen_emit = maxf(0.0, regen_emit - delta)
		if regen_emit <= 0.0:
			regen_emit = 0.25
			health_changed.emit(hp, max_hp)

	var speed := float(stats.get("speed", 230.0))
	if dash_time > 0.0:
		velocity = dash_dir * speed * 3.1
	else:
		velocity = input * speed
	move_and_slide()

	if game.has_method("clamp_to_level"):
		global_position = game.clamp_to_level(global_position, 30.0)
	else:
		var arena := Rect2(Vector2(50, 50), game.arena_size - Vector2(100, 100))
		global_position = global_position.clamp(arena.position, arena.end)

	_update_aim()
	_attack()
	_update_visual(delta)


func _update_aim() -> void:
	if using_stick:
		aim_dir = aim_stick
		return
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		var mouse := get_global_mouse_position()
		var to_mouse := mouse - global_position
		if to_mouse.length() > 4.0:
			aim_dir = to_mouse.normalized()
		return
	var target := _nearest_enemy(560.0)
	if target != null:
		var to_target: Vector2 = target.global_position - global_position
		if to_target.length() > 4.0:
			aim_dir = to_target.normalized()


func _attack() -> void:
	if attack_cd > 0.0:
		return
	var cfg: Dictionary = weapon
	if bool(cfg.get("melee", false)):
		_melee_attack()
		return
	var manual := using_stick or Input.is_action_pressed("attack") or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	var target := _nearest_enemy(560.0)
	if not manual and target == null:
		return
	if not manual and target != null:
		var to_target: Vector2 = target.global_position - global_position
		if to_target.length() > 580.0:
			return

	var base_damage := float(stats.get("damage", 10.0)) * float(cfg.get("damage", 1.0))
	var crit_chance := float(stats.get("crit", 0.05))
	var crit_mult := float(stats.get("crit_mult", 1.8))
	var extra := int(stats.get("multishot", 0))
	var shots := 1 + extra
	var damage_scale := 1.0 / (1.0 + 0.6 * float(extra))
	var texture_name := str(cfg.get("texture", "orb"))
	var texture_path := "res://art/proj_%s.svg" % texture_name
	var speed := float(cfg.get("speed", 500.0))
	var proj_range := float(cfg.get("range", 520.0))
	var pierce := int(cfg.get("pierce", 0)) + int(stats.get("pierce", 0))
	for i in shots:
		var offset := (float(i) - float(extra) * 0.5) * 0.075
		var dir := aim_dir.rotated(offset + randf_range(-0.022, 0.022))
		var crit := randf() < crit_chance
		var damage := base_damage * damage_scale
		if crit:
			damage *= crit_mult
		game.spawn_projectile({
			"pos": global_position + dir * 22.0,
			"dir": dir,
			"team": "player",
			"damage": damage,
			"crit": crit,
			"speed": speed,
			"radius": float(cfg.get("radius", 9.0)),
			"pierce": pierce,
			"texture": texture_path,
			"color": cfg.get("color", Color.WHITE),
			"ttl": proj_range / maxf(1.0, speed) + 0.05,
			"spin": 7.0 if texture_name == "slash" else 0.0,
		})
	attack_cd = maxf(0.08, float(cfg.get("cooldown", 0.5)) / maxf(0.2, float(stats.get("attack_speed", 1.0))))
	muzzle_t = 0.08
	Audio.sfx("shoot", -11.0, float(cfg.get("sfx_pitch", 1.0)), 0.05)
	game.spawn_muzzle(global_position + aim_dir * 26.0, cfg.get("color", Color.WHITE))


func _melee_attack() -> void:
	var cfg: Dictionary = weapon
	var radius := float(cfg.get("melee_radius", 120.0)) * (1.0 + float(stats.get("melee_radius_pct", 0.0)) / 100.0)
	var manual := Input.is_action_pressed("attack") or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	var targets := _enemies_in_radius(radius)
	if not manual and targets.is_empty():
		return
	var base_damage := float(stats.get("damage", 10.0)) * float(cfg.get("damage", 1.0))
	base_damage *= 1.0 + float(stats.get("melee_damage_pct", 0.0)) / 100.0
	var crit_chance := float(stats.get("crit", 0.05))
	var crit_mult := float(stats.get("crit_mult", 1.8))
	for enemy in targets:
		var crit := randf() < crit_chance
		var damage := base_damage * (crit_mult if crit else 1.0)
		var dir: Vector2 = (enemy.global_position - global_position).normalized()
		enemy.take_damage(damage, crit, dir)
	attack_cd = maxf(0.12, float(cfg.get("cooldown", 0.65)) / maxf(0.2, float(stats.get("attack_speed", 1.0))))
	muzzle_t = 0.08
	var color: Color = cfg.get("color", Color.WHITE)
	game.spawn_melee_arc(global_position, radius, color, 0.24, aim_dir.angle())
	Audio.sfx("shoot", -14.0, float(cfg.get("sfx_pitch", 0.8)), 0.04)
	if not targets.is_empty():
		game.shake(1.8)


func _enemies_in_radius(radius: float) -> Array:
	var result: Array = []
	for node in get_tree().get_nodes_in_group("targetable"):
		if not is_instance_valid(node):
			continue
		if node.has_method("is_targetable") and not node.is_targetable():
			continue
		var enemy_radius := 0.0
		if "radius" in node:
			enemy_radius = float(node.get("radius"))
		if global_position.distance_to(node.global_position) <= radius + enemy_radius:
			result.append(node)
	return result


func _nearest_enemy(max_range: float) -> Node2D:
	var best: Node2D = null
	var best_dist := max_range * max_range
	for node in get_tree().get_nodes_in_group("targetable"):
		if not is_instance_valid(node):
			continue
		if node.has_method("is_targetable") and not node.is_targetable():
			continue
		var d: float = global_position.distance_squared_to(node.global_position)
		if d < best_dist:
			best_dist = d
			best = node
	return best


func _update_visual(delta: float) -> void:
	bob_t += delta * (10.0 if moving else 4.0)
	var amp := 2.4 if moving else 1.1
	sprite.position = Vector2(0, -2.0 + sin(bob_t) * amp)
	if absf(aim_dir.x) > 0.12:
		sprite.flip_h = aim_dir.x < 0.0
	var target_rot := clampf(velocity.x / maxf(1.0, float(stats.get("speed", 230.0))) * 0.07, -0.08, 0.08)
	sprite.rotation = lerpf(sprite.rotation, target_rot, 12.0 * delta)
	if flash > 0.0:
		sprite.modulate = Color(1.0, 0.55, 0.55)
	elif invuln > 0.0:
		var a := 0.55 + 0.45 * absf(sin(Time.get_ticks_msec() * 0.02))
		sprite.modulate = Color(1, 1, 1, a)
	else:
		sprite.modulate = Color(1, 1, 1, 1)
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
	var dmg := maxf(1.0, amount - float(stats.get("armor", 0.0)))
	hp -= dmg
	invuln = 0.5
	flash = 0.12
	if game != null:
		game.shake(7.0)
		game.spawn_damage_number(global_position + Vector2(0, -38), "-%d" % int(round(dmg)), Color(1.0, 0.35, 0.35), 20)
		game.on_player_hurt()
	Audio.sfx("hurt", -6.0)
	health_changed.emit(hp, max_hp)
	if hp <= 0.0:
		_die()


func heal(amount: float) -> void:
	if not alive or amount <= 0.0:
		return
	var before := hp
	hp = minf(max_hp, hp + amount)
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
	if bool(weapon.get("melee", false)):
		var radius := float(weapon.get("melee_radius", 125.0)) * (1.0 + float(stats.get("melee_radius_pct", 0.0)) / 100.0)
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 72, Color(1.0, 0.82, 0.5, 0.06), 1.5)

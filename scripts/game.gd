extends Node2D
## Контроллер локации: арена, спавн врагов, цель, босс, награды и переходы.

const PLAYER_SCENE := preload("res://scenes/player.tscn")
const ENEMY_SCENE := preload("res://scenes/enemy.tscn")
const CARAVAN_SCENE := preload("res://scenes/caravan.tscn")
const BOSS_SCENE := preload("res://scenes/boss.tscn")
const PROJECTILE_SCENE := preload("res://scenes/projectile.tscn")
const PICKUP_SCENE := preload("res://scenes/pickup.tscn")
const TELEGRAPH_SCENE := preload("res://scenes/telegraph.tscn")
const BLAST_SCENE := preload("res://scenes/blast.tscn")
const SHOP_SCENE := preload("res://scenes/shop.tscn")
const HUD_SCENE := preload("res://scenes/hud.tscn")
const MELEE_ARC_SCRIPT := preload("res://scripts/melee_arc.gd")

const ARENA_SIZE := Vector2(2400, 1600)

var arena_size := ARENA_SIZE
var location: Dictionary = {}
var player: CharacterBody2D
var hud: CanvasLayer
var shop: Node2D
var boss: Node2D

var enemies_root: Node2D
var caravans_root: Node2D
var pickups_root: Node2D
var projectiles_root: Node2D
var props_root: Node2D
var fx_root: Node2D
var floor_node: Node2D

var caravan_route := PackedVector2Array()
var caravan_line: Line2D
var caravan_cd := 7.0
var active_caravan: Node2D

var elapsed := 0.0
var kills := 0
var sigils := 0
var goal_done := false
var boss_active := false
var boss_finished := false
var game_over := false
var spawn_cd := 1.4
var elite_cd := 9.0
var shake_amount := 0.0
var rng := RandomNumberGenerator.new()

var boss_cfg: Dictionary = {}


func _ready() -> void:
	add_to_group("game")
	rng.randomize()
	if not GameState.run_active:
		GameState.start_run("knight")
	GameState.start_location(GameState.location_index)
	location = GameState.get_location()
	arena_size = ARENA_SIZE

	enemies_root = $Enemies
	caravans_root = $Caravans
	pickups_root = $Pickups
	projectiles_root = $Projectiles
	props_root = $Props
	fx_root = $FX
	floor_node = $Floor

	_build_background()
	floor_node.setup(arena_size, location.get("palette", {}), hash(str(location.get("id", "loc"))))
	_build_props()
	_spawn_player()
	_spawn_shop()
	_spawn_world_loot()
	_setup_caravans()
	_spawn_ash()

	hud = HUD_SCENE.instantiate()
	add_child(hud)
	hud.setup(self)
	hud.update_objective(_objective_text(), _objective_ratio())

	Audio.play_music(str(location.get("music", "wastes")), 0.9)
	var accent: Color = location.get("palette", {}).get("accent", UIKit.ACCENT)
	hud.banner(str(location.get("name", "ЛОКАЦИЯ")), str(location.get("modifier_text", "")), accent)
	if not GameState.character_allows_shop():
		await get_tree().create_timer(1.4).timeout
		if is_inside_tree():
			hud.toast(str(GameState.get_character().get("passive", "")))


func _process(delta: float) -> void:
	if game_over:
		return
	if player == null or not is_instance_valid(player):
		return

	if not boss_active and not goal_done:
		elapsed += delta
		_update_spawner(delta)
		_update_elite_spawner(delta)
		_update_caravan_spawner(delta)
		_check_goal()

	if not boss_active and not goal_done:
		hud.update_objective(_objective_text(), _objective_ratio())
	_update_camera_shake(delta)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") and shop != null and is_instance_valid(shop):
		if shop.interact():
			get_viewport().set_input_as_handled()


## ---------------------------------------------------------------------------
## ПОСТРОЙКА МИРА
## ---------------------------------------------------------------------------

func _build_background() -> void:
	var palette: Dictionary = location.get("palette", {})
	var top: Color = palette.get("sky_top", Color(0.1, 0.08, 0.1))
	var bottom: Color = palette.get("sky_bottom", Color(0.3, 0.2, 0.15))
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	grad.colors = PackedColorArray([top, top.lerp(bottom, 0.55), bottom])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 32
	tex.height = 256
	tex.fill_from = Vector2(0.0, 0.0)
	tex.fill_to = Vector2(0.0, 1.0)
	var bg: Sprite2D = $Background
	bg.texture = tex
	bg.centered = false
	bg.position = Vector2.ZERO
	bg.scale = Vector2(arena_size.x / 32.0, arena_size.y / 256.0)


func _build_props() -> void:
	var palette: Dictionary = location.get("palette", {})
	var accent: Color = palette.get("accent", UIKit.ACCENT)
	var prop_names: Array = location.get("props", ["rock", "tree"])
	var prop_rng := RandomNumberGenerator.new()
	prop_rng.seed = hash(str(location.get("id", "loc"))) + 77
	var positions: Array[Vector2] = []
	var spawn_clear := arena_size * 0.5
	var shop_clear := spawn_clear + Vector2(220, 170)
	var attempts := 0
	while positions.size() < 30 and attempts < 600:
		attempts += 1
		var pos := Vector2(prop_rng.randf_range(170.0, arena_size.x - 170.0), prop_rng.randf_range(170.0, arena_size.y - 170.0))
		if pos.distance_to(spawn_clear) < 300.0:
			continue
		if pos.distance_to(shop_clear) < 150.0:
			continue
		var ok := true
		for other in positions:
			if pos.distance_to(other) < 120.0:
				ok = false
				break
		if not ok:
			continue
		positions.append(pos)

		var prop_name: String = str(prop_names[positions.size() % prop_names.size()])
		var path := "res://art/prop_%s.svg" % prop_name
		if not ResourceLoader.exists(path):
			continue
		var tex: Texture2D = load(path)
		var scale_value := 1.0
		match prop_name:
			"tree":
				scale_value = prop_rng.randf_range(1.35, 1.9)
			"ruin":
				scale_value = prop_rng.randf_range(1.1, 1.5)
			"crystal":
				scale_value = prop_rng.randf_range(0.9, 1.5)
			"bones":
				scale_value = prop_rng.randf_range(0.6, 0.95)
			_:
				scale_value = prop_rng.randf_range(0.8, 1.4)

		var shadow := Sprite2D.new()
		shadow.texture = tex
		shadow.position = pos + Vector2(0, 10)
		shadow.scale = Vector2(scale_value, scale_value * 0.38)
		shadow.rotation = prop_rng.randf_range(0.0, TAU) if prop_name in ["rock", "bones"] else 0.0
		shadow.modulate = Color(0, 0, 0, 0.3)
		props_root.add_child(shadow)

		var sprite := Sprite2D.new()
		sprite.texture = tex
		sprite.position = pos
		sprite.scale = Vector2(scale_value, scale_value)
		if prop_name in ["rock", "bones"]:
			sprite.rotation = prop_rng.randf_range(0.0, TAU)
		elif prop_name == "crystal":
			sprite.rotation = prop_rng.randf_range(-0.12, 0.12)
			sprite.modulate = accent.lerp(Color.WHITE, 0.55)
		elif prop_name == "ruin":
			sprite.modulate = Color(1, 1, 1).lerp(accent, 0.12)
		props_root.add_child(sprite)

		if prop_name in ["rock", "crystal", "ruin"]:
			var body := StaticBody2D.new()
			body.position = pos
			body.collision_layer = 8
			body.collision_mask = 0
			var shape := CollisionShape2D.new()
			var circle := CircleShape2D.new()
			circle.radius = 24.0 * scale_value
			shape.shape = circle
			body.add_child(shape)
			props_root.add_child(body)


func _spawn_player() -> void:
	player = PLAYER_SCENE.instantiate()
	player.position = arena_size * 0.5
	add_child(player)
	player.setup(self)
	player.died.connect(_on_player_died)


func _spawn_shop() -> void:
	shop = SHOP_SCENE.instantiate()
	shop.position = arena_size * 0.5 + Vector2(230, 170)
	add_child(shop)
	var offers: Array[Dictionary] = []
	for i in 2:
		var item_id := DB.random_item_id(rng)
		var rarity := DB.roll_rarity(rng)
		var price: int = [30, 55, 90][rarity]
		offers.append({"item_id": item_id, "rarity": rarity, "price": price, "bought": false})
	shop.setup(self, offers, GameState.character_allows_shop())


func _spawn_world_loot() -> void:
	if not GameState.character_allows_world_loot():
		return
	for i in 4:
		var rarity := DB.roll_rarity(rng)
		spawn_pickup({
			"type": "item",
			"pos": _ground_position(320.0, 980.0),
			"item_id": DB.random_item_id(rng),
			"rarity": rarity,
			"source": "world",
		})
	for i in 2:
		spawn_pickup({"type": "heal", "pos": _ground_position(220.0, 700.0), "value": 18.0})
	for i in 7:
		spawn_pickup({"type": "gold", "pos": _ground_position(180.0, 800.0), "value": 4.0})


func _is_marauder() -> bool:
	return GameState.character_id == "scavenger"


## Караваны — особая добыча Мародёра. Маршрут фиксирован для локации,
## но стартовая точка каждого каравана выбирается случайно.
func _setup_caravans() -> void:
	if not _is_marauder():
		return
	caravan_route = _build_caravan_route()
	_draw_caravan_route()
	caravan_cd = 7.0


func _build_caravan_route() -> PackedVector2Array:
	var center := arena_size * 0.5
	var offsets := [
		Vector2(-0.24, -0.16),
		Vector2(0.02, -0.26),
		Vector2(0.26, -0.12),
		Vector2(0.24, 0.18),
		Vector2(-0.10, 0.24),
		Vector2(-0.26, 0.06),
	]
	var angle := float(GameState.location_index) * 0.5
	var points := PackedVector2Array()
	var margin := Vector2(170, 170)
	for offset in offsets:
		var point: Vector2 = center + (Vector2(offset) * arena_size).rotated(angle)
		points.append(point.clamp(margin, arena_size - margin))
	return points


func _draw_caravan_route() -> void:
	if caravan_line != null and is_instance_valid(caravan_line):
		caravan_line.queue_free()
	caravan_line = Line2D.new()
	caravan_line.points = caravan_route
	caravan_line.closed = true
	caravan_line.width = 2.5
	caravan_line.antialiased = true
	var accent: Color = location.get("palette", {}).get("accent", UIKit.ACCENT)
	caravan_line.default_color = Color(accent.r, accent.g, accent.b, 0.16)
	caravan_line.z_index = -6
	add_child(caravan_line)


func _spawn_ash() -> void:
	var palette: Dictionary = location.get("palette", {})
	var accent: Color = palette.get("accent", UIKit.ACCENT)
	var ash := CPUParticles2D.new()
	ash.amount = 42
	ash.lifetime = 7.0
	ash.preprocess = 7.0
	ash.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	ash.emission_rect_extents = Vector2(760, 460)
	ash.direction = Vector2(-0.3, 1.0)
	ash.spread = 40.0
	ash.gravity = Vector2(-6.0, 9.0)
	ash.initial_velocity_min = 4.0
	ash.initial_velocity_max = 22.0
	ash.scale_amount_min = 1.2
	ash.scale_amount_max = 3.4
	ash.color = Color(accent.r, accent.g, accent.b, 0.22)
	ash.texture = load("res://art/particle.svg")
	ash.z_index = -1
	player.add_child(ash)
	player.move_child(ash, 0)


func _ground_position(min_dist: float, max_dist: float) -> Vector2:
	var angle := rng.randf() * TAU
	var dist := rng.randf_range(min_dist, max_dist)
	return (player.global_position + Vector2.RIGHT.rotated(angle) * dist).clamp(Vector2(90, 90), arena_size - Vector2(90, 90))


## ---------------------------------------------------------------------------
## СПАВН
## ---------------------------------------------------------------------------

func _update_spawner(delta: float) -> void:
	spawn_cd -= delta
	if spawn_cd > 0.0:
		return
	var alive := _enemy_count()
	if alive >= 42:
		spawn_cd = 0.35
		return
	var count := 1 + int(elapsed / 38.0)
	count = mini(count, 3)
	var pool: Array = location.get("enemy_pool", [])
	if pool.is_empty():
		pool = [{"type": "slime", "after": 0.0, "weight": 1.0}]
	for i in count:
		var type_id := _pick_weighted_enemy(pool)
		spawn_enemy(type_id, _spawn_position(), {})
	spawn_cd = maxf(0.48, 1.75 - elapsed * 0.013)


func _update_elite_spawner(delta: float) -> void:
	if str(location.get("goal_type", "")) != "sigils":
		return
	if not needs_sigils():
		return
	elite_cd -= delta
	if elite_cd > 0.0:
		return
	elite_cd = 15.0
	var active_elites := 0
	for node in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(node) and bool(node.get("elite")):
			active_elites += 1
	if active_elites >= 2:
		return
	var pos := _spawn_position()
	spawn_enemy("elite", pos, {})
	hud.toast("Клятвоносец вышел на охоту")


func _update_caravan_spawner(delta: float) -> void:
	if not _is_marauder():
		return
	if active_caravan != null and is_instance_valid(active_caravan) and bool(active_caravan.get("alive")):
		return
	active_caravan = null
	caravan_cd -= delta
	if caravan_cd > 0.0:
		return
	spawn_caravan()
	caravan_cd = rng.randf_range(18.0, 24.0)


## Создаёт караван на маршруте. Используется и игрой, и dev-снимками.
func spawn_caravan() -> Node2D:
	if caravan_route.is_empty():
		caravan_route = _build_caravan_route()
		if _is_marauder():
			_draw_caravan_route()
	var cfg: Dictionary = DB.CARAVAN
	var index := GameState.location_index
	var lm: Dictionary = location.get("mods", {})
	var hp := float(cfg.get("hp", 200.0)) + float(index) * float(cfg.get("hp_per_location", 80.0))
	hp *= float(lm.get("enemy_hp_mult", 1.0))
	var speed := float(cfg.get("speed", 76.0)) * float(lm.get("enemy_speed_mult", 1.0))
	var damage := float(cfg.get("damage", 8.0)) * (1.0 + float(index) * 0.15)
	damage *= float(lm.get("enemy_damage_mult", 1.0))

	var caravan: Node2D = CARAVAN_SCENE.instantiate()
	caravans_root.add_child(caravan)
	caravan.setup({
		"route": _rotated_caravan_route(),
		"hp": hp,
		"speed": speed,
		"damage": damage,
		"shot_cooldown": float(cfg.get("shot_cooldown", 2.7)),
		"range": float(cfg.get("range", 660.0)),
		"radius": float(cfg.get("radius", 30.0)),
	}, self)
	active_caravan = caravan
	if hud != null:
		hud.show_caravan_tracker()
		hud.toast("Караван вышел на маршрут — уничтожьте его и заберите товар")
	return caravan


func _rotated_caravan_route() -> PackedVector2Array:
	var result := PackedVector2Array()
	var count := caravan_route.size()
	if count == 0:
		return result
	var start := rng.randi_range(0, count - 1)
	for i in count:
		result.append(caravan_route[(start + i) % count])
	return result


func on_caravan_destroyed(caravan: Node) -> void:
	if caravan == active_caravan:
		active_caravan = null
	caravan_cd = rng.randf_range(17.0, 23.0)
	if hud != null:
		hud.hide_caravan_tracker()
		hud.toast("Караван разграблен — подберите товар")


func _clear_caravans() -> void:
	for node in get_tree().get_nodes_in_group("caravans"):
		if is_instance_valid(node):
			node.queue_free()
	active_caravan = null
	if hud != null:
		hud.hide_caravan_tracker()
	if caravan_line != null and is_instance_valid(caravan_line):
		caravan_line.queue_free()
		caravan_line = null


func _pick_weighted_enemy(pool: Array) -> String:
	var options: Array = []
	var total := 0.0
	for entry in pool:
		if elapsed >= float(entry.get("after", 0.0)):
			options.append(entry)
			total += float(entry.get("weight", 1.0))
	if options.is_empty():
		return str(pool[0].get("type", "slime"))
	var roll := rng.randf() * total
	for entry in options:
		roll -= float(entry.get("weight", 1.0))
		if roll <= 0.0:
			return str(entry.get("type", "slime"))
	return str(options[options.size() - 1].get("type", "slime"))


func _spawn_position() -> Vector2:
	var angle := rng.randf() * TAU
	var dist := rng.randf_range(470.0, 660.0)
	return (player.global_position + Vector2.RIGHT.rotated(angle) * dist).clamp(Vector2(80, 80), arena_size - Vector2(80, 80))


func spawn_enemy(type_id: String, pos: Vector2, opts: Dictionary = {}) -> Node2D:
	var base := DB.enemy(type_id).duplicate(true)
	var lm: Dictionary = location.get("mods", {})
	var time_scale := 1.0 + minf(elapsed, 140.0) / 160.0
	base["hp"] = float(base.get("hp", 20.0)) * time_scale * float(lm.get("enemy_hp_mult", 1.0))
	base["damage"] = float(base.get("damage", 5.0)) * (1.0 + minf(elapsed, 160.0) / 260.0) * float(lm.get("enemy_damage_mult", 1.0))
	base["speed"] = float(base.get("speed", 60.0)) * float(lm.get("enemy_speed_mult", 1.0))
	for key in opts.keys():
		base[key] = opts[key]
	var enemy := ENEMY_SCENE.instantiate()
	enemy.position = pos
	enemies_root.add_child(enemy)
	enemy.setup(base, self)
	return enemy


func _enemy_count() -> int:
	var count := 0
	for node in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(node) and not bool(node.get("alive") == false):
			count += 1
	return count


## ---------------------------------------------------------------------------
## ЦЕЛЬ И БОСС
## ---------------------------------------------------------------------------

func _objective_text() -> String:
	match str(location.get("goal_type", "timer")):
		"timer":
			var remaining := maxf(0.0, float(location.get("goal_value", 75.0)) - elapsed)
			return "ВРАТА ЧЕРЕЗ %02d:%02d" % [int(remaining) / 60, int(remaining) % 60]
		"kills":
			return "ВРАГИ: %d / %d" % [kills, int(location.get("goal_value", 26.0))]
		"sigils":
			return "ПЕЧАТИ: %d / %d" % [sigils, int(location.get("goal_value", 3.0))]
	return ""


func _objective_ratio() -> float:
	match str(location.get("goal_type", "timer")):
		"timer":
			return clampf(elapsed / maxf(1.0, float(location.get("goal_value", 75.0))), 0.0, 1.0)
		"kills":
			return clampf(float(kills) / maxf(1.0, float(location.get("goal_value", 26.0))), 0.0, 1.0)
		"sigils":
			return clampf(float(sigils) / maxf(1.0, float(location.get("goal_value", 3.0))), 0.0, 1.0)
	return 0.0


func _check_goal() -> void:
	if goal_done:
		return
	var done := false
	match str(location.get("goal_type", "timer")):
		"timer":
			done = elapsed >= float(location.get("goal_value", 75.0))
		"kills":
			done = kills >= int(location.get("goal_value", 26.0))
		"sigils":
			done = sigils >= int(location.get("goal_value", 3.0))
	if done:
		_complete_goal()


func _complete_goal() -> void:
	if goal_done:
		return
	goal_done = true
	Audio.sfx("gate", -5.0)
	var accent: Color = location.get("palette", {}).get("accent", UIKit.ACCENT)
	hud.update_objective("ВРАТА ОТКРЫТЫ", 1.0)
	hud.banner("ВРАТА ОТКРЫТЫ", "Хранитель проснулся. Приготовься.", accent)
	hud.toast("Передышка: здоровье частично восстановлено")
	if player != null and is_instance_valid(player):
		player.heal(player.max_hp * 0.3)
	_clear_caravans()
	_clear_enemies()
	await get_tree().create_timer(3.4).timeout
	if not is_inside_tree() or game_over:
		return
	_start_boss()


func _start_boss() -> void:
	if boss_active:
		return
	boss_active = true
	boss_cfg = DB.boss(str(location.get("boss", "colossus")))
	hud.boss_intro(boss_cfg)
	Audio.play_music("boss", 0.7)
	hud.hide_objective()
	var spawn_dir := Vector2(0.86, 0.51).normalized()
	var boss_pos := (player.global_position + spawn_dir * 250.0).clamp(Vector2(140, 140), arena_size - Vector2(140, 140))
	boss = BOSS_SCENE.instantiate()
	boss.position = boss_pos
	add_child(boss)
	boss.setup(boss_cfg, self)
	hud.show_boss_bar(boss_cfg.name, boss_cfg.hp, boss_cfg.subtitle)
	Audio.sfx("roar", -3.0)
	shake(14.0)


func update_boss_hp(hp: float, max_hp: float) -> void:
	if hud != null:
		hud.update_boss_hp(hp, max_hp)


func on_boss_phase_two() -> void:
	if hud != null:
		hud.toast("Хранитель в ярости! Атаки учащаются")
		hud.banner("ВТОРАЯ ФАЗА", "Хранитель больше не сдерживается", Color(1.0, 0.35, 0.3))


func on_boss_defeated(dead_boss: Node2D) -> void:
	if boss_finished:
		return
	boss_finished = true
	boss_active = false
	game_over = true
	var pos := dead_boss.global_position if is_instance_valid(dead_boss) else arena_size * 0.5
	var index := GameState.location_index
	var is_last := index >= DB.LOCATIONS.size() - 1
	var ash_reward := 20 + index * 20 + (100 if is_last else 0)
	Meta.earn(ash_reward)
	var raw_gold := 90 + index * 55
	var raw_xp := 55.0 + index * 25.0
	var gold_before := GameState.gold
	var xp_before := GameState.total_xp
	GameState.add_gold(raw_gold)
	GameState.add_xp(raw_xp)
	var gained_gold := GameState.gold - gold_before
	var gained_xp := GameState.total_xp - xp_before
	var gained_items: Array[String] = []
	for i in 2:
		var item_id := DB.random_item_id(rng)
		var rarity := maxi(1, DB.roll_rarity(rng))
		var code := GameState.add_item(item_id, rarity, "boss")
		if code == 1:
			gained_items.append(DB.item_name(item_id, rarity))
	if player != null and is_instance_valid(player):
		player.heal(9999.0)
	Audio.stop_music(1.2)
	Audio.sfx("victory", -3.0)
	_clear_enemies()
	_clear_projectiles()
	for i in 4:
		spawn_blast(pos + Vector2.RIGHT.rotated(randf() * TAU) * rng.randf_range(20, 110), rng.randf_range(50, 120), boss_cfg.get("color", Color(1, 0.6, 0.2)), 0.7)
	shake(20.0)
	hud.hide_boss_bar()
	await get_tree().create_timer(1.2).timeout
	if not is_inside_tree():
		return
	hud.show_victory(location, boss_cfg, gained_gold, gained_xp, gained_items, is_last, ash_reward)
	get_tree().paused = true


## ---------------------------------------------------------------------------
## БОЙ / СОБЫТИЯ
## ---------------------------------------------------------------------------

func needs_sigils() -> bool:
	return str(location.get("goal_type", "")) == "sigils" and not goal_done and sigils < int(location.get("goal_value", 3))


func on_enemy_killed(_enemy: Node) -> void:
	kills += 1
	GameState.total_kills += 1
	if str(location.get("goal_type", "")) == "kills" and not goal_done:
		if kills >= int(location.get("goal_value", 26)):
			_complete_goal()


func on_player_hurt() -> void:
	if hud != null:
		hud.flash_damage()


func player_died() -> void:
	if game_over:
		return
	game_over = true
	Audio.sfx("death", -3.0)
	Audio.stop_music(1.4)
	get_tree().paused = true
	if hud != null:
		hud.show_death(location)


func _on_player_died() -> void:
	player_died()


func collect_pickup(pickup: Node) -> void:
	if pickup == null:
		return
	match str(pickup.kind):
		"xp":
			GameState.add_xp(float(pickup.value))
			Audio.sfx("pickup", -12.0, 1.0, 0.1)
		"gold":
			GameState.add_gold(float(pickup.value))
			Audio.sfx("coin", -9.0)
		"heal":
			if player != null and is_instance_valid(player):
				player.heal(float(pickup.value))
			Audio.sfx("pickup", -7.0, 1.4, 0.03)
		"item":
			var code := GameState.add_item(str(pickup.item_id), int(pickup.rarity), str(pickup.source))
			if code == 1:
				hud.toast("%s — %s" % [DB.item_name(pickup.item_id, pickup.rarity), DB.item_description(pickup.item_id, pickup.rarity)])
				Audio.sfx("item", -5.0)
			else:
				Audio.sfx("pickup", -8.0, 0.8)
		"sigil":
			sigils += 1
			Audio.sfx("gate", -6.0)
			hud.toast("Печать обета: %d / %d" % [sigils, int(location.get("goal_value", 3.0))])
			_check_goal()
	spawn_impact(pickup.global_position, pickup.color)
	if pickup.kind == "sigil":
		spawn_blast(pickup.global_position, 90.0, pickup.color, 0.6)


func _clear_enemies() -> void:
	for node in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(node) and not node.is_in_group("boss"):
			if node.has_method("is_targetable"):
				spawn_blast(node.global_position, 32.0, Color(0.8, 0.7, 0.6, 0.5), 0.25)
			node.queue_free()


func _clear_projectiles() -> void:
	for node in projectiles_root.get_children():
		node.queue_free()


## ---------------------------------------------------------------------------
## ЭФФЕКТЫ
## ---------------------------------------------------------------------------

func shake(amount: float) -> void:
	if not Settings.screen_shake:
		return
	shake_amount = clampf(maxf(shake_amount, amount), 0.0, 22.0)


func _update_camera_shake(delta: float) -> void:
	if player == null or not is_instance_valid(player) or player.camera == null:
		return
	if shake_amount > 0.3:
		shake_amount = lerpf(shake_amount, 0.0, delta * 8.0)
		var a := shake_amount
		player.camera.offset = Vector2(randf_range(-a, a), randf_range(-a, a))
	else:
		shake_amount = 0.0
		player.camera.offset = Vector2.ZERO


func spawn_projectile(cfg: Dictionary) -> void:
	if projectiles_root == null:
		return
	var proj := PROJECTILE_SCENE.instantiate()
	projectiles_root.add_child(proj)
	proj.setup(cfg)


func spawn_pickup(cfg: Dictionary) -> void:
	if pickups_root == null:
		return
	call_deferred("_spawn_pickup_now", cfg)


func _spawn_pickup_now(cfg: Dictionary) -> void:
	if pickups_root == null or not is_inside_tree():
		return
	var pickup := PICKUP_SCENE.instantiate()
	pickups_root.add_child(pickup)
	pickup.setup(cfg)


func spawn_telegraph(pos: Vector2, radius: float, damage: float, delay: float, color: Color) -> void:
	var tel := TELEGRAPH_SCENE.instantiate()
	fx_root.add_child(tel)
	tel.setup(self, pos, radius, damage, delay, color)


func spawn_blast(pos: Vector2, radius: float, color: Color, duration: float = 0.38) -> void:
	var blast := BLAST_SCENE.instantiate()
	fx_root.add_child(blast)
	blast.setup(pos, radius, color, duration)


func spawn_impact(pos: Vector2, color: Color) -> void:
	spawn_blast(pos, randf_range(14.0, 24.0), color, 0.2)


func spawn_melee_arc(pos: Vector2, radius: float, color: Color, duration: float = 0.24, angle: float = 0.0) -> void:
	var arc: Node2D = MELEE_ARC_SCRIPT.new()
	fx_root.add_child(arc)
	arc.call("setup", pos, radius, color, duration, angle)


func spawn_muzzle(pos: Vector2, color: Color) -> void:
	spawn_blast(pos, 16.0, color, 0.12)


func spawn_death_fx(pos: Vector2, radius: float, elite: bool) -> void:
	var color := Color(0.9, 0.75, 1.0) if elite else Color(0.8, 0.55, 0.35)
	spawn_blast(pos, radius * 2.4, color, 0.34)
	spawn_blast(pos, radius * 1.4, Color(1.0, 0.9, 0.75), 0.22)
	if elite:
		shake(4.0)


func spawn_damage_number(pos: Vector2, text: String, color: Color, size: int = 18, crit: bool = false) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size + (8 if crit else 0))
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("outline_size", 5)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size = Vector2(90, 32)
	l.position = pos - Vector2(45, 16)
	fx_root.add_child(l)
	var tween := l.create_tween()
	tween.set_parallel(true)
	tween.tween_property(l, "position:y", l.position.y - (34.0 if crit else 26.0), 0.7).set_ease(Tween.EASE_OUT)
	tween.tween_property(l, "modulate:a", 0.0, 0.7).set_delay(0.15)
	tween.finished.connect(l.queue_free)


func spawn_ghost(texture: Texture2D, pos: Vector2, scale_value: Vector2, modulate_color: Color) -> void:
	var s := Sprite2D.new()
	s.texture = texture
	s.global_position = pos
	s.scale = scale_value
	s.modulate = Color(modulate_color.r, modulate_color.g, modulate_color.b, 0.35)
	fx_root.add_child(s)
	var tween := s.create_tween()
	tween.set_parallel(true)
	tween.tween_property(s, "modulate:a", 0.0, 0.3)
	tween.tween_property(s, "scale", scale_value * 0.8, 0.3)
	tween.finished.connect(s.queue_free)


func toast(text: String) -> void:
	if hud != null:
		hud.toast(text)


## ---------------------------------------------------------------------------
## ПЕРЕХОДЫ
## ---------------------------------------------------------------------------

func retry_location() -> void:
	get_tree().paused = false
	GameState.restore_checkpoint()
	get_tree().reload_current_scene()


func go_to_menu() -> void:
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	GameState.abandon_run()
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


## Выйти в меню, сохранив забег. Прогресс внутри локации откатится к её началу.
func to_menu_keep_run() -> void:
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func continue_after_boss() -> void:
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	if GameState.location_index >= DB.LOCATIONS.size() - 1:
		GameState.clear_saved_run()
		get_tree().change_scene_to_file("res://scenes/ending.tscn")
	else:
		GameState.location_index += 1
		GameState.recalc_stats()
		GameState.save_run()
		get_tree().change_scene_to_file("res://scenes/location_select.tscn")


func _exit_tree() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

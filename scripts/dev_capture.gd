extends Node
## Dev-инструмент: последовательно открывает сцены и сохраняет скриншоты.
## Запуск: godot --path . res://scenes/dev_capture.tscn
## Скриншоты кладутся в <project>/screenshots.

const OUT_DIR := "C:/Users/Lenovo/Documents/trpo-project/screenshots"

var _current: Node


func _ready() -> void:
	GameState.persist_enabled = false
	Meta.persist_enabled = false
	Meta.ash = 0
	Meta.ranks = {}
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	await get_tree().process_frame
	await _capture_scene("res://scenes/main_menu.tscn", "01_main_menu.png", 0.8)
	await _capture_ui_panels()
	_prepare_run()
	await _capture_scene("res://scenes/character_select.tscn", "02_character_select.png", 0.6)
	await _capture_scene("res://scenes/location_select.tscn", "03_location_select.png", 0.6)
	await _capture_game()
	await _capture_extra()
	await _capture_caravan()
	await _capture_camp()
	await _capture_ending()
	print("Скриншоты сохранены в ", OUT_DIR)
	get_tree().quit()


func _prepare_run() -> void:
	GameState.start_run("knight")
	GameState.add_gold(140.0)
	GameState.add_item("fang", 0, "drop")
	GameState.add_item("heart", 0, "drop")
	GameState.add_item("eye", 1, "drop")
	GameState.add_item("crystal", 0, "drop")
	GameState.start_location(0)


func _capture_ui_panels() -> void:
	_free_current()
	var menu: Node = load("res://scenes/main_menu.tscn").instantiate()
	_current = menu
	get_tree().root.add_child(menu)
	await get_tree().create_timer(0.4).timeout
	menu.call("_on_settings")
	await get_tree().create_timer(0.25).timeout
	await _shot("13_settings.png")
	var settings_panel: Node = menu.get("_settings_panel")
	if settings_panel != null:
		settings_panel.call("close_panel")
	Meta.ash = 120
	menu.call("_on_meta")
	await get_tree().create_timer(0.25).timeout
	await _shot("14_ash_memory.png")
	menu.call("_close_meta")
	_free_current()
	await get_tree().process_frame


func _capture_scene(path: String, file_name: String, wait: float) -> void:
	_free_current()
	var packed: PackedScene = load(path)
	_current = packed.instantiate()
	get_tree().root.add_child(_current)
	await get_tree().create_timer(wait).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%s" % [OUT_DIR, file_name])
	print("saved ", file_name)


func _capture_game() -> void:
	_free_current()
	GameState.start_run("knight")
	GameState.add_gold(140.0)
	GameState.add_item("fang", 0, "drop")
	GameState.add_item("heart", 0, "drop")
	GameState.add_item("eye", 1, "drop")
	GameState.add_item("crystal", 0, "drop")
	GameState.start_location(0)

	var game: Node = load("res://scenes/game.tscn").instantiate()
	_current = game
	get_tree().root.add_child(game)
	await get_tree().create_timer(1.3).timeout
	# Точка появления и начало маршрута.
	await _shot("04_gameplay.png")

	# Ждём, пока баннер локации погаснет, и идём вперёд: срабатывает первый отряд.
	await get_tree().create_timer(2.2).timeout
	if is_instance_valid(game) and game.player != null:
		game.player.global_position = game.route_point_at(game.route_length * 0.075)
		await get_tree().create_timer(1.5).timeout
		await _shot("19_route_combat.png")

	# Ближний бой Стража: кольцо удара вокруг героя.
	if is_instance_valid(game) and game.player != null:
		var hero = game.player
		for node in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(node):
				node.queue_free()
		var victim_a: Node = game.spawn_enemy("slime", hero.global_position + Vector2(78, -18), {})
		var victim_b: Node = game.spawn_enemy("runner", hero.global_position + Vector2(-62, 46), {})
		await get_tree().create_timer(0.25).timeout
		hero.attack_cd = 0.0
		hero._attack()
		await get_tree().create_timer(0.05).timeout
		await _shot("15_knight_melee.png")
		if is_instance_valid(victim_a):
			victim_a.queue_free()
		if is_instance_valid(victim_b):
			victim_b.queue_free()

	# Уровень и выбор улучшений
	GameState.add_xp(24.0)
	await get_tree().create_timer(1.0).timeout
	await _shot("05_levelup.png")
	var hud = game.hud
	if hud != null and is_instance_valid(hud):
		while GameState.pending_levelups > 0 and hud._levelup_open:
			hud._choose_upgrade(0)
			await get_tree().create_timer(0.25).timeout
		await get_tree().create_timer(0.3).timeout
		hud._open_pause()
		await get_tree().create_timer(0.4).timeout
		await _shot("06_pause_inventory.png")
		hud._close_pause()

	# Босс в конце маршрута, на своей арене.
	if is_instance_valid(game):
		game.player.global_position = game.boss_point + Vector2(-220, 0)
		game.player.invuln = 0.0
		game.player.hp = game.player.max_hp
		game._start_boss()
		await get_tree().create_timer(3.4).timeout
		await _shot("07_boss.png")
		await get_tree().create_timer(4.2).timeout
		await _shot("08_boss_attacks.png")
		if is_instance_valid(game) and game.boss != null and is_instance_valid(game.boss):
			game.boss.take_damage(999999.0)
			await get_tree().create_timer(3.0).timeout
			await _shot("09_victory.png")
	get_tree().paused = false
	_free_current()
	await _capture_death()


func _capture_death() -> void:
	GameState.start_run("knight")
	GameState.start_location(0)
	var game: Node = load("res://scenes/game.tscn").instantiate()
	_current = game
	get_tree().root.add_child(game)
	await get_tree().create_timer(1.6).timeout
	if is_instance_valid(game) and game.player != null and is_instance_valid(game.player):
		game.player.invuln = 0.0
		game.player.hp = 1.0
		game.player.take_damage(50.0)
		await get_tree().create_timer(0.8).timeout
		await _shot("10_death.png")
	get_tree().paused = false
	_free_current()
	await get_tree().process_frame


func _capture_ending() -> void:
	get_tree().paused = false
	GameState.location_index = 2
	await _capture_scene("res://scenes/ending.tscn", "11_ending.png", 0.6)


func _capture_extra() -> void:
	_free_current()
	GameState.start_run("ascetic")
	GameState.location_index = 2
	GameState.add_gold(260.0)
	GameState.add_item("prism", 1, "drop")
	GameState.start_location(2)
	var game: Node = load("res://scenes/game.tscn").instantiate()
	_current = game
	get_tree().root.add_child(game)
	await get_tree().create_timer(1.2).timeout
	if is_instance_valid(game) and game.player != null:
		# Подходим к первому святилищу: Клятвоносец охраняет Печать.
		game.player.global_position = game.route_point_at(game.route_length * 0.22)
		game.player.hp = game.player.max_hp
		await get_tree().create_timer(1.1).timeout
	var hud = game.hud
	var guard := 0
	while hud != null and is_instance_valid(hud) and GameState.pending_levelups > 0 and guard < 8:
		guard += 1
		if hud._levelup_open:
			hud._choose_upgrade(0)
		await get_tree().create_timer(0.25).timeout
	await get_tree().create_timer(0.4).timeout
	await _shot("12_location3_ascetic.png")
	get_tree().paused = false
	_free_current()
	await get_tree().process_frame


func _capture_caravan() -> void:
	_free_current()
	GameState.start_run("scavenger")
	GameState.start_location(0)
	var game: Node = load("res://scenes/game.tscn").instantiate()
	_current = game
	get_tree().root.add_child(game)
	await get_tree().create_timer(1.4).timeout
	var caravan: Node = game.spawn_caravan()
	await get_tree().create_timer(0.8).timeout
	if caravan != null and is_instance_valid(caravan) and game.player != null and is_instance_valid(game.player):
		game.player.global_position = game.clamp_to_level(caravan.global_position + Vector2(-280, 70), 44.0)
		await get_tree().create_timer(1.1).timeout
		caravan.shot_cd = 0.0
		await get_tree().create_timer(0.22).timeout
		await _shot("16_caravan.png")
		caravan.take_damage(999999.0)
		await get_tree().create_timer(0.8).timeout
		await _shot("17_caravan_loot.png")
	get_tree().paused = false
	_free_current()
	await get_tree().process_frame


func _capture_camp() -> void:
	_free_current()
	GameState.start_run("knight")
	GameState.start_location(0)
	var game: Node = load("res://scenes/game.tscn").instantiate()
	_current = game
	get_tree().root.add_child(game)
	await get_tree().create_timer(1.2).timeout
	if is_instance_valid(game) and game.player != null:
		var normal: Vector2 = game.route_normal_at(game.camp_s)
		game.player.global_position = game.clamp_to_level(game.camp_point + normal * 96.0, 40.0)
		game.player.hp = game.player.max_hp
		await get_tree().create_timer(2.4).timeout
		await _shot("18_route_camp.png")
	get_tree().paused = false
	_free_current()
	await get_tree().process_frame


func _shot(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%s" % [OUT_DIR, file_name])
	print("saved ", file_name)


func _free_current() -> void:
	if _current != null and is_instance_valid(_current):
		_current.queue_free()
		_current = null

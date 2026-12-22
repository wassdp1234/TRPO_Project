extends Node
## Dev-инструмент: последовательно открывает сцены и сохраняет скриншоты.
## Запуск: godot --path . res://scenes/dev_capture.tscn
## Скриншоты кладутся в <project>/screenshots.

const OUT_DIR := "C:/Users/Lenovo/Documents/trpo-project/screenshots"

var _current: Node


func _ready() -> void:
	GameState.persist_enabled = false
	Meta.persist_enabled = false
	Records.persist_enabled = false
	Records.reset_memory()
	Achievements.persist_enabled = false
	Achievements.reset_memory()
	Meta.reset_memory()
	GameState.set_active_slot(1)
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	await get_tree().process_frame
	await _capture_scene("res://scenes/main_menu.tscn", "01_main_menu.png", 0.8)
	await _capture_ui_panels()
	await _capture_codex()
	await _capture_profile()
	await _capture_weekly()
	_prepare_run()
	await _capture_scene("res://scenes/character_select.tscn", "02_character_select.png", 0.6)
	await _capture_scene("res://scenes/location_select.tscn", "03_location_select.png", 0.6)
	await _capture_game()
	await _capture_extra()
	await _capture_caravan()
	await _capture_camp()
	await _capture_poi()
	await _capture_features()
	await _capture_new_systems()
	await _capture_bellringer()
	await _capture_tower()
	await _capture_shop()
	await _capture_barrel()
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
	# Демонстрационные достижения и наследие для экранов мета-прогрессии.
	_demo_achievements()
	Meta.ash = 120
	menu.call("_on_meta")
	await get_tree().create_timer(0.25).timeout
	await _shot("14_ash_memory.png")
	menu.call("_switch_meta_tab", "unlocks")
	await get_tree().create_timer(0.25).timeout
	await _shot("42_meta_legacy.png")
	menu.call("_close_meta")
	menu.call("_on_slots")
	await get_tree().create_timer(0.25).timeout
	await _shot("43_save_slots.png")
	menu.call("_close_slots")
	_free_current()
	await get_tree().process_frame


## Демо-прогресс для скриншотов профиля, достижений и наследия (в памяти, без записи на диск).
func _demo_achievements() -> void:
	Achievements.reset_memory()
	for i in 100:
		Achievements.event_kill(i % 5 == 0)
	for i in 10:
		Achievements.event_perfect_dodge()
	for i in 10:
		Achievements.event_altar()
	for i in 5:
		Achievements.event_story()
	for i in 5:
		Achievements.event_contract()
	Achievements.event_evolution()
	Achievements.event_evolution()
	Achievements.event_endless(4)
	Records.reset_memory()
	var demo_daily := GameState.daily_date_string()
	var demo_week := GameState.current_weekly_key()
	Records.submit_run({"gold": 180, "kills": 60, "time": 195.0, "ascension": 2, "stats": {"items_bought": 0.0}, "daily": false, "weekly": false, "endless": false}, true)
	Records.submit_run({"gold": 70, "kills": 20, "time": 130.0, "stats": {"items_bought": 1.0}, "daily": true, "daily_date": demo_daily, "weekly": false, "endless": false}, true)
	Records.submit_run({"gold": 60, "kills": 15, "time": 150.0, "ascension": 0, "stats": {}, "weekly": true, "weekly_key": demo_week, "daily": false, "endless": false}, true)
	Records.submit_run({"gold": 30, "kills": 10, "time": 100.0, "ascension": 0, "stats": {}, "daily": false, "weekly": false, "endless": false}, false)
	Achievements.event_run({"character": "knight", "gold": 180, "ascension": 2, "stats": {"items_bought": 0.0}, "daily": false, "weekly": false, "endless": false}, true)
	Achievements.event_run({"character": "ranger", "gold": 70, "stats": {"items_bought": 1.0}, "daily": true, "daily_date": demo_daily, "endless": false}, true)
	Achievements.event_run({"character": "ascetic", "gold": 60, "weekly": true, "weekly_key": demo_week, "endless": false, "stats": {}}, true)
	Achievements.event_run({"character": "scavenger", "gold": 30, "stats": {}, "endless": false}, false)
	Achievements.claim("events_5")
	Achievements.claim("daily_win")
	Meta.unlocks = {"relic_ember": true}
	Meta.active_slot = 1
	Meta.ash = 120


func _capture_profile() -> void:
	_free_current()
	var profile: Node = load("res://scenes/profile.tscn").instantiate()
	_current = profile
	get_tree().root.add_child(profile)
	await get_tree().create_timer(0.5).timeout
	await _shot("41_profile_hunter.png")
	profile.call("_select_tab", "achievements")
	await get_tree().create_timer(0.3).timeout
	await _shot("41b_profile_achievements.png")
	profile.call("_select_tab", "records")
	await get_tree().create_timer(0.3).timeout
	await _shot("41c_profile_records.png")
	_free_current()
	await get_tree().process_frame


func _capture_weekly() -> void:
	_free_current()
	GameState.next_run_mode = "weekly"
	GameState.start_run(GameState.weekly_character_id())
	await _capture_scene("res://scenes/location_select.tscn", "44_weekly_challenge.png", 0.7)
	_free_current()
	GameState.next_run_mode = "normal"
	GameState.abandon_run()
	await get_tree().process_frame


func _capture_codex() -> void:
	_free_current()
	var codex: Node = load("res://scenes/codex.tscn").instantiate()
	_current = codex
	get_tree().root.add_child(codex)
	await get_tree().create_timer(0.5).timeout
	await _shot("29_codex.png")
	codex.call("_select_tab", "items")
	await get_tree().create_timer(0.3).timeout
	await _shot("29b_codex_items.png")
	codex.call("_select_tab", "enemies")
	await get_tree().create_timer(0.3).timeout
	await _shot("29c_codex_enemies.png")
	var scroll: ScrollContainer = codex.get("_scroll")
	if scroll != null:
		scroll.scroll_vertical = 100000
		await get_tree().create_timer(0.3).timeout
		await _shot("29f_codex_minibosses.png")
	codex.call("_select_tab", "bosses")
	await get_tree().create_timer(0.3).timeout
	await _shot("29e_codex_bosses.png")
	codex.call("_select_tab", "achievements")
	await get_tree().create_timer(0.3).timeout
	await _shot("29d_codex_achievements.png")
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
	GameState.select_relic(GameState.relic_choices[0])

	var game: Node = load("res://scenes/game.tscn").instantiate()
	_current = game
	get_tree().root.add_child(game)
	await get_tree().create_timer(1.3).timeout
	# Точка появления и начало маршрута.
	await _shot("04_gameplay.png")

	# Ждём, пока баннер локации погаснет, и идём вперёд: срабатывает первый отряд.
	await get_tree().create_timer(2.2).timeout
	if is_instance_valid(game) and game.player != null:
		game.player.global_position = game.route_point_at(game.route_length * 0.112)
		await get_tree().create_timer(1.5).timeout
		await _shot("19_route_combat.png")

	# Ближний бой Стража: рассекающий взмах в сторону прицела.
	if is_instance_valid(game) and game.player != null:
		var hero = game.player
		for node in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(node):
				node.queue_free()
		for node in get_tree().get_nodes_in_group("crates"):
			if is_instance_valid(node):
				node.queue_free()
		var victim_a: Node = game.spawn_enemy("slime", hero.global_position + Vector2(92, -22), {})
		var victim_b: Node = game.spawn_enemy("runner", hero.global_position + Vector2(82, 38), {})
		await get_tree().create_timer(0.2).timeout
		hero.aim_dir = Vector2(1.0, 0.16).normalized()
		hero.attack_cd = 0.0
		hero.force_attack = true
		hero._attack()
		hero.force_attack = false
		await get_tree().create_timer(0.045).timeout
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
		if is_instance_valid(game) and game.boss != null and is_instance_valid(game.boss):
			game.boss._attack_spiral()
		await get_tree().create_timer(0.56).timeout
		await _shot("08_boss_attacks.png")
		if is_instance_valid(game) and game.boss != null and is_instance_valid(game.boss):
			game.boss._attack_cross()
		await get_tree().create_timer(0.3).timeout
		await _shot("08b_boss_cross.png")
		if is_instance_valid(game) and game.boss != null and is_instance_valid(game.boss):
			# Вторая фаза: багровая аура, огненная корона и баннер.
			game.boss.attack_cd = 999.0
			game.boss.take_damage(game.boss.max_hp * 0.56, false, Vector2.RIGHT)
			await get_tree().create_timer(0.72).timeout
			await _shot("36_boss_phase2_aura.png")
			# Рывок Хранителя: замах с телеграфом-дорожкой и рунной печатью.
			if is_instance_valid(game) and game.boss != null and is_instance_valid(game.boss):
				game.boss.dash_windup = 0.0
				game.boss._attack_charge()
				await get_tree().create_timer(0.18).timeout
				await _shot("37_charge_telegraph.png")
		if is_instance_valid(game) and game.boss != null and is_instance_valid(game.boss):
			game.boss.take_damage(999999.0)
			await get_tree().create_timer(3.0).timeout
			await _shot("09_victory.png")
			if is_instance_valid(game) and game.hud != null:
				game.hud.call("show_run_summary", GameState.build_summary(true), game.get("last_record_flags"))
				await get_tree().create_timer(0.3).timeout
				await _shot("31_run_summary.png")
				game.hud.call("_close_summary")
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
		var shrine_pos := Vector2.ZERO
		for entry in game.plan:
			if str(entry.get("kind", "")) == "shrine":
				shrine_pos = entry.get("pos", Vector2.ZERO)
				break
		if shrine_pos != Vector2.ZERO:
			game.player.global_position = game.clamp_to_level(shrine_pos + Vector2(-215, 76), 44.0)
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
		game.player.global_position = game.clamp_to_level(game.camp_point + normal * 44.0, 40.0)
		game.player.hp = game.player.max_hp
		await get_tree().create_timer(2.4).timeout
		await _shot("18_route_camp.png")
	get_tree().paused = false
	_free_current()
	await get_tree().process_frame


func _capture_poi() -> void:
	_free_current()
	GameState.start_run("knight")
	GameState.start_location(0)
	var game: Node = load("res://scenes/game.tscn").instantiate()
	_current = game
	get_tree().root.add_child(game)
	await get_tree().create_timer(1.4).timeout
	var obelisk: Node = null
	for node in get_tree().get_nodes_in_group("pois"):
		if is_instance_valid(node) and str(node.get("kind")) == "obelisk":
			obelisk = node
			break
	if is_instance_valid(game) and game.player != null and obelisk != null:
		game.player.global_position = game.clamp_to_level(obelisk.global_position + Vector2(-90, 46), 40.0)
		game.player.hp = game.player.max_hp
		await get_tree().create_timer(2.1).timeout
		await _shot("20_route_poi.png")
		if obelisk.can_interact():
			obelisk.interact()
		await get_tree().create_timer(0.28).timeout
		await _shot("21_route_poi_buff.png")
	get_tree().paused = false
	_free_current()
	await get_tree().process_frame


func _clear_enemies_near(pos: Vector2, dist: float = 520.0) -> void:
	for node in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(node) and not node.is_in_group("boss") and node.global_position.distance_to(pos) < dist:
			node.queue_free()


func _capture_features() -> void:
	_free_current()
	GameState.start_run("knight")
	GameState.add_gold(180.0)
	GameState.add_item("fang", 0, "drop")
	GameState.add_item("heart", 1, "drop")
	GameState.start_location(0)
	var game: Node = load("res://scenes/game.tscn").instantiate()
	_current = game
	get_tree().root.add_child(game)
	await get_tree().create_timer(1.4).timeout
	var hud = game.hud
	var obelisk: Node = null
	var fork_poi: Node = null
	var altar_poi: Node = null
	for node in get_tree().get_nodes_in_group("pois"):
		if not is_instance_valid(node):
			continue
		match str(node.get("kind")):
			"obelisk":
				if obelisk == null:
					obelisk = node
			"fork":
				if fork_poi == null:
					fork_poi = node
			"altar":
				if altar_poi == null:
					altar_poi = node

	# 1) Обелиск: выбор из трёх даров (Hades-стиль)
	if obelisk != null and game.player != null:
		game.player.global_position = game.clamp_to_level(obelisk.global_position + Vector2(-84, 42), 36.0)
		game.player.hp = game.player.max_hp
		await get_tree().create_timer(2.0).timeout
		if obelisk.can_interact():
			obelisk.interact()
		await get_tree().create_timer(0.4).timeout
		await _shot("24_blessing_choice.png")
		if bool(hud.get("_choice_open")):
			hud.call("_choose_choice", 0)
		await get_tree().create_timer(0.5).timeout

	# 2) Привал: отдохнуть / заточить / помолиться (Slay the Spire-стиль)
	if game.campfire != null and is_instance_valid(game.campfire):
		game.player.global_position = game.clamp_to_level(game.campfire.global_position + Vector2(-76, 40), 36.0)
		game.player.hp = game.player.max_hp
		_clear_enemies_near(game.player.global_position)
		await get_tree().create_timer(0.4).timeout
		if game.campfire.can_interact():
			game.campfire.interact()
		await get_tree().create_timer(0.4).timeout
		await _shot("25_campfire_choice.png")
		if bool(hud.get("_choice_open")):
			hud.call("_choose_choice", 1)
		await get_tree().create_timer(0.4).timeout

	# 3) Развилка пути: тропа битвы или тихая тропа
	if fork_poi != null and is_instance_valid(fork_poi):
		game.player.global_position = game.clamp_to_level(fork_poi.global_position + Vector2(-84, 42), 36.0)
		game.player.hp = game.player.max_hp
		_clear_enemies_near(game.player.global_position)
		await get_tree().create_timer(0.4).timeout
		if fork_poi.can_interact():
			fork_poi.interact()
		await get_tree().create_timer(0.4).timeout
		await _shot("26_fork_choice.png")
		if bool(hud.get("_choice_open")):
			hud.call("_choose_choice", 1)
		await get_tree().create_timer(0.3).timeout

	# 4) Алтарь риска: волна врагов вокруг пылающего алтаря
	if altar_poi != null and is_instance_valid(altar_poi):
		game.player.global_position = game.clamp_to_level(altar_poi.global_position + Vector2(-96, 48), 36.0)
		game.player.max_hp = maxf(165.0, float(GameState.stats.get("max_hp", 165.0)))
		game.player.hp = game.player.max_hp
		_clear_enemies_near(game.player.global_position, 700.0)
		await get_tree().create_timer(0.4).timeout
		if altar_poi.can_interact():
			altar_poi.interact()
		await get_tree().create_timer(1.0).timeout
		await _shot("27_altar_wave.png")

	# 5) Умение Стража «Землетрясение»
	if game.player != null and is_instance_valid(game.player) and game.player.alive:
		var hero = game.player
		_clear_enemies_near(hero.global_position, 900.0)
		hero.max_hp = maxf(165.0, float(GameState.stats.get("max_hp", 165.0)))
		hero.hp = hero.max_hp
		game.spawn_enemy("brute", hero.global_position + Vector2(130, -40), {})
		game.spawn_enemy("slime", hero.global_position + Vector2(-140, 30), {})
		game.spawn_enemy("slime", hero.global_position + Vector2(40, 150), {})
		await get_tree().create_timer(0.15).timeout
		hero.skill_cd = 0.0
		hero._use_skill()
		await get_tree().create_timer(0.08).timeout
		await _shot("28_knight_skill.png")
	get_tree().paused = false
	if hud != null and is_instance_valid(hud) and bool(hud.get("_choice_open")):
		hud.call("_close_choice")
	_free_current()
	await get_tree().process_frame


func _capture_new_systems() -> void:
	# 1) Событие-выбор на маршруте: сцена у повозки и окно выбора.
	_free_current()
	GameState.start_run("knight")
	GameState.start_location(0)
	GameState.select_relic(GameState.relic_choices[0])
	GameState.event_id = "cursed_idol"
	var game: Node = load("res://scenes/game.tscn").instantiate()
	_current = game
	get_tree().root.add_child(game)
	await get_tree().create_timer(1.3).timeout
	var event_poi: Node = null
	for node in get_tree().get_nodes_in_group("pois"):
		if is_instance_valid(node) and str(node.get("kind")) == "event":
			event_poi = node
			break
	if is_instance_valid(game) and game.player != null and event_poi != null:
		_clear_enemies_near(event_poi.global_position, 620.0)
		game.player.global_position = game.clamp_to_level(event_poi.global_position + Vector2(-84, 42), 40.0)
		game.player.hp = game.player.max_hp
		await get_tree().create_timer(2.7).timeout
		_clear_enemies_near(event_poi.global_position, 420.0)
		await _shot("32_event_scene.png")
		if event_poi.can_interact():
			event_poi.interact()
		await get_tree().create_timer(0.35).timeout
		if bool(game.hud.get("_choice_open")):
			await _shot("33_event_choice.png")
			game.hud.call("_choose_choice", 0)
			await get_tree().create_timer(0.25).timeout
	get_tree().paused = false
	if is_instance_valid(game) and game.hud != null and bool(game.hud.get("_choice_open")):
		game.hud.call("_close_choice")
	_free_current()
	await get_tree().process_frame

	# 2) Сет-бонусы + эволюция приёма: баннер «Клинок-вихрь» и огненная волна.
	_free_current()
	GameState.start_run("knight")
	GameState.start_location(0)
	GameState.select_relic(GameState.relic_choices[2])
	game = load("res://scenes/game.tscn").instantiate()
	_current = game
	get_tree().root.add_child(game)
	await get_tree().create_timer(1.3).timeout
	if is_instance_valid(game) and game.player != null:
		_clear_enemies_near(game.player.global_position, 800.0)
		GameState.add_item("fang", 3, "drop")
		GameState.add_item("amulet", 3, "drop")
		GameState.add_item("fang2", 0, "drop")
		GameState.add_item("eye", 3, "drop")
		GameState.add_item("glove", 3, "drop")
		GameState.add_item("prism", 0, "drop")
		await get_tree().create_timer(2.2).timeout
		var hero = game.player
		hero.hp = hero.max_hp
		hero.aim_dir = Vector2.RIGHT
		game.spawn_enemy("brute", hero.global_position + Vector2(132, -26), {})
		game.spawn_enemy("brute", hero.global_position + Vector2(170, 46), {})
		game.spawn_enemy("runner", hero.global_position + Vector2(220, 10), {})
		await get_tree().create_timer(0.12).timeout
		# Условие эволюции: побеждённый Стражник врат (2+ легендарных уже в инвентаре).
		GameState.note_stat("gatekeepers", 1.0)
		await get_tree().create_timer(0.22).timeout
		hero.aim_dir = Vector2.RIGHT
		hero.attack_cd = 0.0
		hero.force_attack = true
		hero._attack()
		hero.force_attack = false
		await get_tree().create_timer(0.07).timeout
		await _shot("34_evolution_wave.png")
		# Пауза: активные сеты, relic, эволюция и прогресс в панели.
		await get_tree().create_timer(0.25).timeout
		if game.hud != null and bool(game.hud.get("_levelup_open")):
			game.hud.call("_choose_upgrade", 0)
			await get_tree().create_timer(0.15).timeout
		game.hud.call("_open_pause")
		await get_tree().create_timer(0.3).timeout
		await _shot("35_pause_sets_evolution.png")
		game.hud.call("_close_pause")
	get_tree().paused = false
	_free_current()
	await get_tree().process_frame


func _capture_tower() -> void:
	# Четвёртая локация «Башня Обета», уникальный мини-босс врат и финальный Архитектор.
	_free_current()
	get_tree().paused = false
	GameState.start_run("knight")
	GameState.location_index = 3
	GameState.start_location(3)
	GameState.select_relic(GameState.relic_choices[0])
	var game: Node = load("res://scenes/game.tscn").instantiate()
	_current = game
	get_tree().root.add_child(game)
	await get_tree().create_timer(3.2).timeout
	await _shot("38_tower_location.png")
	if is_instance_valid(game) and game.player != null:
		var hero = game.player
		hero.hp = hero.max_hp
		_clear_enemies_near(hero.global_position, 760.0)
		# Мини-босс врат Башни — Хранитель порога; запускаем кольцевой залп для наглядности.
		game._spawn_miniboss({"pos": hero.global_position + Vector2(185, -8)})
		var warden: Node = null
		for node in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(node) and bool(node.get("gatekeeper")) and str((node.get("config") as Dictionary).get("name", "")) == "Хранитель порога":
				warden = node
				break
		await get_tree().create_timer(0.28).timeout
		if warden != null and is_instance_valid(warden):
			warden.set("burst_cd", 0.0)
		await get_tree().create_timer(0.22).timeout
		await _shot("40_tower_warden.png")
		# Финал: Архитектор Обета на арене Башни и его «Столбы обета».
		get_tree().paused = false
		_clear_enemies_near(hero.global_position, 1600.0)
		hero.global_position = game.boss_point + Vector2(-230, 0)
		hero.invuln = 0.0
		hero.hp = hero.max_hp
		game._start_boss()
		await get_tree().create_timer(3.6).timeout
		await _shot("39_architect_boss.png")
		if is_instance_valid(game) and game.boss != null and is_instance_valid(game.boss):
			game.boss.set("intro_t", 0.0)
			game.boss.set("attack_cd", 999.0)
			game.boss.global_position = game.boss_point + Vector2(170, 0)
			await get_tree().create_timer(0.12).timeout
			game.boss._attack_pillars()
			await get_tree().create_timer(0.52).timeout
			await _shot("39b_architect_pillars.png")
	get_tree().paused = false
	if is_instance_valid(game) and game.hud != null and bool(game.hud.get("_intro_open")):
		game.hud.call("_finish_intro")
	_free_current()
	await get_tree().process_frame


func _capture_shop() -> void:
	_free_current()
	GameState.start_run("knight")
	GameState.add_gold(160.0)
	GameState.add_item("fang", 0, "drop")
	GameState.add_item("heart", 1, "drop")
	GameState.add_item("eye", 2, "drop")
	GameState.start_location(0)
	var game: Node = load("res://scenes/game.tscn").instantiate()
	_current = game
	get_tree().root.add_child(game)
	await get_tree().create_timer(1.2).timeout
	if is_instance_valid(game) and game.shop != null and is_instance_valid(game.shop):
		# Для наглядного снимка гарантируем легендарный товар на витрине.
		if game.shop.offers.size() > 0:
			game.shop.offers[0] = {"item_id": "amulet", "rarity": 3, "price": 150, "bought": false}
		game.open_shop(game.shop)
		await get_tree().create_timer(0.45).timeout
		await _shot("22_route_shop.png")
		if game.hud != null and is_instance_valid(game.hud):
			game.hud.call("_close_shop")
	get_tree().paused = false
	_free_current()
	await get_tree().process_frame


func _capture_barrel() -> void:
	_free_current()
	GameState.start_run("ranger")
	GameState.start_location(0)
	var game: Node = load("res://scenes/game.tscn").instantiate()
	_current = game
	get_tree().root.add_child(game)
	await get_tree().create_timer(1.2).timeout
	var barrel: Node = null
	for node in get_tree().get_nodes_in_group("crates"):
		if is_instance_valid(node) and str(node.get("kind")) == "barrel":
			barrel = node
			break
	if is_instance_valid(game) and game.player != null and barrel != null:
		game.player.global_position = game.clamp_to_level(barrel.global_position + Vector2(-230, 40), 40.0)
		game.player.hp = game.player.max_hp
		game.spawn_enemy("slime", barrel.global_position + Vector2(66, -20), {})
		game.spawn_enemy("runner", barrel.global_position + Vector2(54, 50), {})
		game.spawn_enemy("runner", barrel.global_position + Vector2(-52, 64), {})
		await get_tree().create_timer(1.9).timeout
		game.player.aim_dir = Vector2.RIGHT
		barrel.take_damage(9999.0)
		await get_tree().create_timer(0.14).timeout
		await _shot("23_barrel_explosion.png")
	get_tree().paused = false
	_free_current()
	await get_tree().process_frame


## Пятый герой — Звонарь: кольцо звона каждым 3-м ударом и умение «Погребальный набат».
func _capture_bellringer() -> void:
	_free_current()
	GameState.start_run("bellringer")
	GameState.start_location(0)
	if not GameState.relic_choices.is_empty():
		GameState.select_relic(GameState.relic_choices[0])
	var game: Node = load("res://scenes/game.tscn").instantiate()
	_current = game
	get_tree().root.add_child(game)
	await get_tree().create_timer(1.3).timeout
	if not is_instance_valid(game) or game.player == null:
		return
	var hero = game.player
	_clear_enemies_near(hero.global_position, 720.0)
	hero.hp = hero.max_hp
	for off in [Vector2(124, 0), Vector2(68, -92), Vector2(68, 92), Vector2(-116, 44), Vector2(-98, -74)]:
		game.spawn_enemy("brute", hero.global_position + off, {})
	await get_tree().create_timer(0.15).timeout
	hero.aim_dir = Vector2.RIGHT
	hero.force_attack = true
	for i in 3:
		hero.attack_cd = 0.0
		hero._attack()
	hero.force_attack = false
	await get_tree().create_timer(0.14).timeout
	await _shot("45_bellringer_ring.png")
	for node in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(node):
			node.queue_free()
	await get_tree().create_timer(0.1).timeout
	for off2 in [Vector2(150, -30), Vector2(-140, 50), Vector2(40, 150), Vector2(-40, -150)]:
		game.spawn_enemy("brute", hero.global_position + off2, {})
	hero.hp = hero.max_hp * 0.55
	hero.aim_dir = Vector2.RIGHT
	await get_tree().create_timer(0.15).timeout
	hero.skill_cd = 0.0
	hero._use_skill()
	await get_tree().create_timer(0.09).timeout
	await _shot("45b_bellringer_nabat.png")
	_free_current()
	await get_tree().process_frame
	GameState.abandon_run()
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

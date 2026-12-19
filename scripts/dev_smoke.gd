extends Node
## Smoke-тест: проверяет цели всех локаций, три атаки босса, победу и правила персонажей.
## Запуск: godot --headless --path . res://scenes/dev_smoke.tscn

var failures: Array[String] = []


func _ready() -> void:
	await get_tree().process_frame
	GameState.persist_enabled = false
	Meta.persist_enabled = false
	Meta.ash = 0
	Meta.ranks = {}
	GameState.recalc_stats()
	_test_characters()
	_test_upgrades()
	_test_upgrade_filters()
	await _test_attacks()
	await _test_caravan()
	await _test_shop()
	_test_meta()
	_test_persistence()
	_test_settings_and_controls()
	for index in DB.LOCATIONS.size():
		await _test_location(index)
	await _test_ui()
	print("")
	if failures.is_empty():
		print("SMOKE OK: все проверки пройдены")
	else:
		print("SMOKE FAILED (%d):" % failures.size())
		for f in failures:
			print("  - ", f)
	get_tree().quit(0 if failures.is_empty() else 1)


func _check(condition: bool, message: String) -> void:
	if condition:
		print("  [ok] ", message)
	else:
		failures.append(message)
		print("  [FAIL] ", message)


func _test_characters() -> void:
	print("-- Персонажи и предметы --")
	GameState.start_run("scavenger")
	_check(GameState.add_item("fang", 0, "world") == 0, "Мародёр не берёт находки")
	_check(GameState.add_item("fang", 0, "drop") == 0, "Мародёр не получает предметы с врагов")
	_check(not GameState.character_allows_enemy_drops(), "Дроп предметов с врагов отключён")
	_check(GameState.add_item("fang", 0, "caravan") == 1, "Мародёр берёт товар из каравана")
	_check(not GameState.character_allows_shop(), "Мародёру закрыта лавка")

	GameState.start_run("ascetic")
	_check(GameState.add_item("fang", 0, "drop") == 2, "Аскет обращает предмет в опыт")
	_check(not GameState.character_allows_items(), "Аскету закрыты предметы")
	_check(not GameState.character_allows_shop(), "Аскету закрыта лавка")

	GameState.start_run("knight")
	GameState.add_item("fang", 0, "drop")
	GameState.add_item("heart", 0, "drop")
	var crafted := GameState.craft_item()
	_check(not crafted.is_empty(), "Крафт двух обычных предметов работает")
	_check(not GameState.items.is_empty() and int(GameState.items[0]["rarity"]) == 1, "Крафт даёт редкий предмет")

	GameState.start_run("ranger")
	_check(GameState.character_allows_shop(), "Следопыт может торговать")
	GameState.abandon_run()


func _test_upgrades() -> void:
	print("-- Новые улучшения --")
	GameState.start_run("knight")
	GameState.apply_upgrade({"name": "тест", "stats": {"multishot": 1.0, "pierce": 1.0, "dash_haste_pct": 10.0, "regen": 0.4, "melee_radius_pct": 10.0, "melee_damage_pct": 10.0}})
	_check(int(GameState.stats.get("multishot", 0)) == 1, "Улучшение добавляет снаряд")
	_check(int(GameState.stats.get("pierce", 0)) == 1, "Улучшение добавляет пробитие")
	_check(float(GameState.stats.get("dash_haste", 1.0)) > 1.0, "Улучшение ускоряет рывок")
	_check(float(GameState.stats.get("regen", 0.0)) > 0.0, "Улучшение добавляет регенерацию")
	_check(float(GameState.stats.get("melee_radius_pct", 0.0)) > 0.0, "Улучшение расширяет удар")
	_check(float(GameState.stats.get("melee_damage_pct", 0.0)) > 0.0, "Улучшение усиливает удар")
	GameState.abandon_run()


func _test_upgrade_filters() -> void:
	print("-- Пул улучшений --")
	var melee_pool := DB.random_upgrades(GameState.rng, 99, true)
	var melee_bad := 0
	for upg in melee_pool:
		if bool(upg.get("ranged_only", false)):
			melee_bad += 1
	_check(melee_bad == 0, "Стражу не выпадают улучшения для снарядов")
	var ranged_pool := DB.random_upgrades(GameState.rng, 99, false)
	var ranged_bad := 0
	for upg in ranged_pool:
		if bool(upg.get("melee_only", false)):
			ranged_bad += 1
	_check(ranged_bad == 0, "Стрелкам не выпадают улучшения ближнего боя")
	_check(melee_pool.size() == ranged_pool.size(), "Оба пула содержат одинаковое число улучшений")


func _count_projectiles(game: Node, team: String) -> int:
	var count := 0
	for node in game.projectiles_root.get_children():
		if is_instance_valid(node) and str(node.get("team")) == team:
			count += 1
	return count


func _test_attacks() -> void:
	print("-- Ручные атаки и приёмы персонажей --")
	# 1. Страж: автоатаки нет; взмах — конус в сторону прицела; 3-й удар — круговая казнь.
	GameState.start_run("knight")
	GameState.start_location(0)
	var game: Node = load("res://scenes/game.tscn").instantiate()
	add_child(game)
	await get_tree().create_timer(0.8).timeout
	var hero = game.player
	_check(bool(hero.weapon.get("melee", false)) and str(hero.weapon.get("attack_kind", "")) == "slash", "Страж использует конусный взмах")
	var front: Node = game.spawn_enemy("brute", hero.global_position + Vector2(88, 0), {})
	var behind: Node = game.spawn_enemy("brute", hero.global_position + Vector2(-88, 0), {})
	var far: Node = game.spawn_enemy("slime", hero.global_position + Vector2(470, 0), {})
	await get_tree().create_timer(0.45).timeout
	_check(float(front.hp) >= float(front.max_hp) and float(behind.hp) >= float(behind.max_hp), "Без нажатия атаки персонаж не атакует сам")
	hero.aim_dir = Vector2.RIGHT
	hero.attack_cd = 0.0
	hero.force_attack = true
	hero._attack()
	_check(bool(not front.alive) or float(front.hp) < float(front.max_hp), "Взмах задевает врага в конусе перед собой")
	_check(float(behind.hp) >= float(behind.max_hp), "Взмах не задевает врага за спиной")
	_check(float(far.hp) >= float(far.max_hp), "Взмах не достаёт дальнего врага")
	_check(game.projectiles_root.get_child_count() == 0, "Ближний бой не создаёт снаряды")
	hero.attack_cd = 0.0
	hero._attack()
	hero.attack_cd = 0.0
	hero._attack()
	_check(bool(not behind.alive) or float(behind.hp) < float(behind.max_hp), "Третий удар Стража бьёт по кругу")
	hero.force_attack = false
	game.queue_free()
	GameState.abandon_run()
	await get_tree().process_frame

	# 2. Следопыт: веер из трёх стрел, каждый 4-й залп — усиленный (5 стрел с пробитием).
	GameState.start_run("ranger")
	GameState.start_location(0)
	game = load("res://scenes/game.tscn").instantiate()
	add_child(game)
	await get_tree().create_timer(0.8).timeout
	hero = game.player
	_check(str(hero.weapon.get("attack_kind", "")) == "volley", "Следопыт стреляет веером стрел")
	hero.aim_dir = Vector2.RIGHT
	hero.force_attack = true
	hero.attack_cd = 0.0
	hero._attack()
	await get_tree().process_frame
	var volley_count := _count_projectiles(game, "player")
	_check(volley_count == 3, "Залп Следопыта выпускает 3 стрелы (снарядов: %d)" % volley_count)
	hero.attack_cd = 0.0
	hero._attack()
	hero.attack_cd = 0.0
	hero._attack()
	hero.attack_cd = 0.0
	hero._attack()
	await get_tree().process_frame
	var all_shots := _count_projectiles(game, "player")
	_check(all_shots >= 14, "Каждый 4-й залп Следопыта усилен — 5 стрел (всего снарядов: %d)" % all_shots)
	hero.force_attack = false
	game.queue_free()
	GameState.abandon_run()
	await get_tree().process_frame

	# 3. Мародёр: нож рикошетит на второго врага.
	GameState.start_run("scavenger")
	GameState.start_location(0)
	game = load("res://scenes/game.tscn").instantiate()
	add_child(game)
	await get_tree().create_timer(0.8).timeout
	hero = game.player
	_check(int(hero.weapon.get("bounces", 0)) >= 3, "Нож Мародёра умеет рикошетить")
	var target_a: Node = game.spawn_enemy("brute", hero.global_position + Vector2(150, 0), {})
	var target_b: Node = game.spawn_enemy("brute", target_a.global_position + Vector2(60, 86), {})
	await get_tree().create_timer(0.05).timeout
	hero.aim_dir = Vector2.RIGHT
	hero.attack_cd = 0.0
	hero.force_attack = true
	hero._attack()
	hero.force_attack = false
	await get_tree().create_timer(0.85).timeout
	_check(float(target_a.hp) < float(target_a.max_hp) or not bool(target_a.alive), "Нож Мародёра попадает в первую цель")
	_check(float(target_b.hp) < float(target_b.max_hp) or not bool(target_b.alive), "Нож Мародёра рикошетит во вторую цель")
	game.queue_free()
	GameState.abandon_run()
	await get_tree().process_frame

	# 4. Аскет: искра взрывается и задевает соседнего врага.
	GameState.start_run("ascetic")
	GameState.start_location(0)
	game = load("res://scenes/game.tscn").instantiate()
	add_child(game)
	await get_tree().create_timer(0.8).timeout
	hero = game.player
	_check(float(hero.weapon.get("splash_radius", 0.0)) > 0.0, "Искра Аскета взрывается по площади")
	var orb_target: Node = game.spawn_enemy("brute", hero.global_position + Vector2(150, 0), {})
	var orb_neighbor: Node = game.spawn_enemy("brute", orb_target.global_position + Vector2(0, 82), {})
	await get_tree().create_timer(0.05).timeout
	hero.aim_dir = Vector2.RIGHT
	hero.attack_cd = 0.0
	hero.force_attack = true
	hero._attack()
	hero.force_attack = false
	await get_tree().create_timer(0.8).timeout
	_check(float(orb_target.hp) < float(orb_target.max_hp) or not bool(orb_target.alive), "Искра Аскета попадает в цель")
	_check(float(orb_neighbor.hp) < float(orb_neighbor.max_hp) or not bool(orb_neighbor.alive), "Взрыв искры задевает соседнего врага")
	game.queue_free()
	GameState.abandon_run()
	await get_tree().process_frame
	await get_tree().process_frame


func _test_shop() -> void:
	print("-- Лавка и прокачка в духе Brotato --")
	GameState.start_run("knight")
	GameState.start_location(0)
	var game: Node = load("res://scenes/game.tscn").instantiate()
	add_child(game)
	await get_tree().create_timer(0.8).timeout
	var shop = game.shop
	_check(shop != null and is_instance_valid(shop), "Лавка создана на привале")
	_check(shop.offers.size() == 4, "В лавке 4 товара (как в Brotato)")
	_check(int(shop.offers[0].get("price", 0)) >= 30, "У товара есть цена в золоте")
	GameState.add_gold(400.0)
	var gold_before: int = GameState.gold
	var bought_code: int = shop.buy_offer(0)
	_check(bought_code == 1 and bool(shop.offers[0].get("bought", false)), "Товар покупается за золото")
	_check(GameState.gold < gold_before, "Покупка списывает золото")
	_check(GameState.items.size() == 1, "Купленный предмет попадает в инвентарь")
	_check(int(shop.buy_offer(0)) == 5, "Повторно купить тот же товар нельзя")
	gold_before = GameState.gold
	var reroll_code: int = shop.reroll()
	_check(reroll_code == 1 and GameState.gold == gold_before - DB.REROLL_COST, "Обновление ассортимента стоит %d золота" % DB.REROLL_COST)
	_check(shop.offers.size() == 4 and not bool(shop.offers[0].get("bought", false)), "После обновления витрина заполнена заново")
	game.open_shop(shop)
	await get_tree().process_frame
	_check(bool(game.hud.get("_shop_open")) and get_tree().paused, "Панель лавки открывается и ставит игру на паузу")
	game.hud.call("_shop_buy", 1)
	await get_tree().process_frame
	_check(bool(game.hud.get("_shop_open")), "Покупка из панели не закрывает лавку")
	game.hud.call("_close_shop")
	await get_tree().process_frame
	_check(not bool(game.hud.get("_shop_open")) and not get_tree().paused, "Лавка закрывается и снимает паузу")
	GameState.add_xp(25.0)
	await get_tree().create_timer(0.4).timeout
	_check(GameState.pending_levelups >= 1, "Опыт даёт повышение уровня")
	await get_tree().create_timer(0.5).timeout
	var cards: Array = game.hud.get("_levelup_options")
	_check(cards.size() == 4, "На новом уровне предлагается 4 усиления (как в Brotato)")
	if bool(game.hud.get("_levelup_open")):
		game.hud.call("_choose_upgrade", 0)
	await get_tree().create_timer(0.2).timeout
	get_tree().paused = false
	game.queue_free()
	GameState.abandon_run()
	await get_tree().process_frame
	await get_tree().process_frame


func _test_caravan() -> void:
	print("-- Караваны Мародёра --")
	GameState.start_run("scavenger")
	GameState.start_location(0)
	var game: Node = load("res://scenes/game.tscn").instantiate()
	add_child(game)
	await get_tree().create_timer(1.0).timeout
	_check(game.caravans_root != null, "Узел караванов создан")
	_check(game.caravan_route.size() >= 6, "Караван патрулирует маршрут локации (%d точек)" % game.caravan_route.size())

	var caravan: Node = game.spawn_caravan()
	_check(caravan != null and is_instance_valid(caravan), "Караван появился")
	if caravan == null or not is_instance_valid(caravan):
		game.queue_free()
		GameState.abandon_run()
		return
	_check(bool(game.hud.get("_caravan_label").visible), "HUD показывает караван")
	var start_pos: Vector2 = caravan.global_position
	await get_tree().create_timer(1.5).timeout
	_check(caravan.global_position.distance_to(start_pos) > 20.0, "Караван движется по маршруту")

	var hp_before := float(caravan.hp)
	caravan.global_position = game.player.global_position + Vector2(130, 0)
	game.spawn_projectile({
		"pos": game.player.global_position + Vector2(24, 0),
		"dir": Vector2.RIGHT,
		"team": "player",
		"damage": 25.0,
		"speed": 720.0,
		"radius": 8.0,
		"ttl": 2.0,
	})
	await get_tree().create_timer(0.35).timeout
	_check(float(caravan.hp) < hp_before, "Снаряд игрока попадает в караван")

	caravan.global_position = game.player.global_position + Vector2(300, 0)
	caravan.shot_cd = 0.0
	await get_tree().create_timer(0.4).timeout
	var shots := 0
	for node in game.projectiles_root.get_children():
		if str(node.get("team")) == "enemy":
			shots += 1
	_check(shots >= 3, "Караван стреляет веером (снарядов: %d)" % shots)

	var before := _caravan_item_count(game)
	caravan.take_damage(99999.0)
	await get_tree().create_timer(0.7).timeout
	var after := _caravan_item_count(game)
	_check(after - before >= 2, "Караван высыпает предметы (найдено: %d)" % (after - before))
	_check(not bool(game.hud.get("_caravan_label").visible), "HUD скрывает трекер после грабежа")

	game.queue_free()
	GameState.abandon_run()
	await get_tree().process_frame
	await get_tree().process_frame


func _caravan_item_count(game: Node) -> int:
	var count := 0
	for node in game.pickups_root.get_children():
		if str(node.get("kind")) == "item" and str(node.get("source")) == "caravan":
			count += 1
	return count


func _test_meta() -> void:
	print("-- Пепел памяти --")
	var path := "user://test_meta.cfg"
	Meta.ash = 100
	Meta.ranks = {}
	GameState.start_run("knight")
	var base_hp := float(GameState.stats.get("max_hp", 0.0))
	_check(Meta.buy("vitality"), "Покупка вечного улучшения проходит")
	_check(Meta.get_rank("vitality") == 1, "Ранг вечного улучшения растёт")
	_check(Meta.ash == 80, "Пепел списывается")
	GameState.recalc_stats()
	_check(float(GameState.stats.get("max_hp", 0.0)) > base_hp, "Вечное улучшение влияет на статы")
	_check(Meta.save_data(path), "Пепел сохраняется в файл")
	Meta.ash = 0
	Meta.ranks = {}
	_check(Meta.load_data(path), "Пепел загружается из файла")
	_check(Meta.ash == 80 and Meta.get_rank("vitality") == 1, "Данные пепла восстановлены")
	Meta.clear_data(path)
	Meta.ash = 0
	Meta.ranks = {}
	GameState.abandon_run()
	_check(not FileAccess.file_exists(path), "Тестовый файл пепла удалён")


func _test_persistence() -> void:
	print("-- Сохранение забега --")
	var path := "user://test_run.cfg"
	GameState.start_run("ranger")
	GameState.add_gold(70.0)
	GameState.add_xp(30.0)
	GameState.add_item("fang", 0, "drop")
	GameState.location_index = 1
	GameState.recalc_stats()
	var saved_level := GameState.level
	var saved_gold := GameState.gold
	var saved_items := GameState.items.size()
	_check(GameState.save_run(path), "Забег сохраняется в файл")

	GameState.start_run("knight")
	_check(GameState.load_run(path), "Сохранение загружается")
	_check(GameState.character_id == "ranger", "Персонаж восстановлен")
	_check(GameState.level == saved_level, "Уровень восстановлен")
	_check(GameState.gold == saved_gold, "Золото восстановлено")
	_check(GameState.items.size() == saved_items, "Предметы восстановлены")
	_check(GameState.location_index == 1, "Локация восстановлена")

	GameState.clear_saved_run(path)
	_check(not GameState.has_saved_run(path), "Файл сохранения удаляется")
	GameState.abandon_run()


func _test_settings_and_controls() -> void:
	print("-- Настройки и ввод --")
	_check(AudioServer.get_bus_index("Music") != -1, "Аудиошина музыки создана")
	_check(AudioServer.get_bus_index("SFX") != -1, "Аудиошина звуков создана")
	for action in ["move_left", "dash", "attack", "aim_left", "pause", "interact"]:
		_check(InputMap.has_action(action), "Действие %s зарегистрировано" % action)
	_check(_has_joypad_event("dash"), "У рывка есть кнопка геймпада")
	_check(_has_joypad_event("aim_left"), "У прицела есть ось геймпада")
	_check(_has_joypad_event("pause"), "У паузы есть кнопка геймпада")


func _has_joypad_event(action: String) -> bool:
	for event in InputMap.action_get_events(action):
		if event is InputEventJoypadButton or event is InputEventJoypadMotion:
			return true
	return false


func _test_ui() -> void:
	print("-- Интерфейс --")
	var menu: Node = load("res://scenes/main_menu.tscn").instantiate()
	add_child(menu)
	await get_tree().process_frame
	var menu_settings: Node = menu.get("_settings_panel")
	_check(menu_settings != null, "Главное меню создаёт панель настроек")
	if menu_settings != null:
		menu.call("_on_settings")
		await get_tree().process_frame
		_check(bool(menu_settings.get("visible")), "Настройки открываются из меню")
		menu_settings.call("close_panel")
		_check(not bool(menu_settings.get("visible")), "Настройки закрываются")
	var menu_meta: Node = menu.get("_meta_layer")
	_check(menu_meta != null, "Главное меню создаёт экран пепла")
	if menu_meta != null:
		menu.call("_on_meta")
		await get_tree().process_frame
		_check(bool(menu_meta.get("visible")), "Экран пепла открывается")
		menu.call("_close_meta")
	menu.queue_free()
	await get_tree().process_frame

	GameState.start_run("knight")
	var character_scene: Node = load("res://scenes/character_select.tscn").instantiate()
	add_child(character_scene)
	await get_tree().process_frame
	_check(character_scene.get_child_count() > 0, "Экран выбора персонажа строится")
	character_scene.queue_free()
	await get_tree().process_frame

	var location_scene: Node = load("res://scenes/location_select.tscn").instantiate()
	add_child(location_scene)
	await get_tree().process_frame
	_check(location_scene.get_child_count() > 0, "Экран выбора локации строится")
	location_scene.queue_free()
	await get_tree().process_frame

	GameState.start_run("knight")
	GameState.start_location(0)
	var game: Node = load("res://scenes/game.tscn").instantiate()
	add_child(game)
	await get_tree().create_timer(1.0).timeout
	game.hud.call("_open_pause")
	_check(bool(game.hud.get("_pause_open")), "Пауза открывается")
	game.hud.call("_open_settings")
	await get_tree().process_frame
	var pause_settings: Node = game.hud.get("_settings_panel")
	_check(pause_settings != null and bool(pause_settings.get("visible")), "Настройки открываются из паузы")
	if pause_settings != null:
		pause_settings.call("close_panel")
	_check(not bool(game.hud.get("_settings_open")), "Настройки закрываются в паузе")
	_check(bool(game.hud.get("_pause_open")), "Пауза остаётся открытой")
	game.hud.call("_close_pause")
	_check(not bool(get_tree().paused), "Игра снимается с паузы")
	game.queue_free()
	GameState.abandon_run()
	await get_tree().process_frame


func _dismiss_levelups(game: Node) -> void:
	var guard := 0
	while guard < 30:
		guard += 1
		var hud = game.hud
		if hud == null or not is_instance_valid(hud):
			break
		if bool(hud.get("_levelup_open")):
			hud.call("_choose_upgrade", 0)
			await get_tree().create_timer(0.15).timeout
		elif GameState.pending_levelups > 0:
			await get_tree().create_timer(0.15).timeout
		else:
			break
	var hero = game.player
	if hero != null and is_instance_valid(hero):
		hero.max_hp = 99999.0
		hero.hp = 99999.0
	await get_tree().process_frame


func _test_location(index: int) -> void:
	var loc := DB.location(index)
	print("-- Локация %d: %s --" % [index + 1, str(loc.get("name", ""))])
	GameState.start_run("knight")
	GameState.location_index = index
	GameState.recalc_stats()

	var game: Node = load("res://scenes/game.tscn").instantiate()
	add_child(game)
	await get_tree().create_timer(0.9).timeout

	_check(game.location.get("id", "") == loc.get("id", ""), "Загружена нужная локация")
	_check(game.player != null and game.player.alive, "Игрок появился")
	if game.player != null:
		game.player.max_hp = 99999.0
		game.player.hp = 99999.0
	await get_tree().process_frame

	_check(game.route.size() >= 3 and game.route_length > 5000.0, "У локации есть маршрут (%d точек, %d px)" % [game.route.size(), int(game.route_length)])
	_check(float(game.corridor_half) >= 500.0, "Долина широкая, а не узкий коридор (ширина: %d px)" % int(game.corridor_half * 2.0))
	_check(game.clearings.size() >= 6, "На маршруте есть поляны и места интереса (полян: %d)" % game.clearings.size())
	_check(game.player.global_position.distance_to(game.spawn_point) < 80.0, "Игрок появился в стартовой точке")
	# Проходимость: можно отойти далеко в сторону от оси маршрута.
	var side_point: Vector2 = game._route_side_point(game.route_length * 0.3, game.corridor_half * 0.75)
	_check(game.clamp_to_level(side_point, 30.0).distance_to(side_point) < 2.0, "По долине можно свободно уходить в сторону от дороги")
	_check(game.camp_point != Vector2.ZERO and game.campfire != null and is_instance_valid(game.campfire), "На маршруте есть привал с костром")
	_check(game.shop != null and is_instance_valid(game.shop) and game.shop.global_position.distance_to(game.camp_point) < 280.0, "Лавка стоит на привале")
	_check(game.floor_node != null and game.floor_node.route.size() == game.route.size() and game.floor_node.clearings.size() == game.clearings.size(), "Пол отрисован по маршруту и полянам")
	_check(game.plan.size() >= 10, "Маршрут наполнен контентом (точек плана: %d)" % game.plan.size())
	_check(game.poi_nodes.size() >= 5, "На маршруте есть места интереса (%d)" % game.poi_nodes.size())
	_check(game.boss_point.distance_to(game.spawn_point) > 5000.0, "Логово Хранителя в конце маршрута")

	# Разрушаемое окружение: ящики с добычей и взрывные бочки.
	var crate_nodes := get_tree().get_nodes_in_group("crates")
	_check(crate_nodes.size() >= 6, "На местности есть разрушаемые ящики и бочки (%d)" % crate_nodes.size())
	var crate_obj: Node = null
	var barrel_obj: Node = null
	for node in crate_nodes:
		if not is_instance_valid(node):
			continue
		if str(node.get("kind")) == "crate" and crate_obj == null:
			crate_obj = node
		elif str(node.get("kind")) == "barrel" and barrel_obj == null:
			barrel_obj = node
	_check(crate_obj != null and barrel_obj != null, "Встречаются и ящики, и взрывные бочки")
	if crate_obj != null:
		var gold_before_crate: int = GameState.gold
		var pickups_before_crate: int = game.pickups_root.get_child_count()
		crate_obj.take_damage(9999.0)
		_check(not bool(crate_obj.get("alive")), "Ящик разбивается от атаки")
		await get_tree().create_timer(0.4).timeout
		_check(game.pickups_root.get_child_count() > pickups_before_crate or GameState.gold > gold_before_crate, "Из разбитого ящика выпадает добыча")
	if barrel_obj != null:
		var barrel_victim: Node = game.spawn_enemy("brute", barrel_obj.global_position + Vector2(70, 0), {})
		await get_tree().create_timer(0.05).timeout
		barrel_obj.take_damage(9999.0)
		_check(not bool(barrel_obj.get("alive")), "Бочка взрывается")
		await get_tree().create_timer(0.15).timeout
		_check(float(barrel_victim.hp) < float(barrel_victim.max_hp) or not bool(barrel_victim.alive), "Взрыв бочки бьёт врагов вокруг")

	# Идём по маршруту: отряды, святилища, лагеря и привал срабатывают по мере продвижения.
	var probe := 0.04
	while probe <= 0.97:
		game.player.global_position = game.route_point_at(game.route_length * probe)
		await get_tree().create_timer(0.1).timeout
		probe += 0.03
	await _dismiss_levelups(game)
	_check(_enemy_total() > 8, "Отряды, стражи и охрана лагерей появляются по пути (врагов: %d)" % _enemy_total())
	_check(int(game._packs_triggered()) == int(game._total_packs()), "Все отряды маршрута сработали (%d / %d)" % [game._packs_triggered(), game._total_packs()])

	# Места интереса: обелиск даёт бонус, сундук открывается, лагерь охраняется.
	var obelisk: Node = null
	var chest: Node = null
	var camp_poi: Node = null
	for node in get_tree().get_nodes_in_group("pois"):
		if not is_instance_valid(node):
			continue
		match str(node.get("kind")):
			"obelisk":
				if obelisk == null:
					obelisk = node
			"chest":
				if chest == null:
					chest = node
			"camp":
				if camp_poi == null:
					camp_poi = node
	_check(obelisk != null, "На маршруте есть обелиск")
	_check(chest != null, "На маршруте есть сундук")
	_check(camp_poi != null, "На маршруте есть лагерь с добычей")
	if obelisk != null:
		game.player.global_position = game.clamp_to_level(obelisk.global_position + Vector2(72, 34), 30.0)
		await get_tree().create_timer(0.15).timeout
		var bonus_before := GameState.loc_bonuses.size()
		var stat_ok: bool = obelisk.can_interact() and obelisk.interact()
		_check(stat_ok and bool(obelisk.get("used")), "Обелиск активируется взаимодействием")
		_check(GameState.loc_bonuses.size() > bonus_before, "Обелиск даёт бонус до конца локации (%s)" % str(GameState.loc_bonuses))
	if chest != null:
		game.player.global_position = game.clamp_to_level(chest.global_position + Vector2(70, 34), 30.0)
		await get_tree().create_timer(0.15).timeout
		var pickups_before: int = game.pickups_root.get_child_count()
		var gold_before: int = GameState.gold
		var opened: bool = chest.can_interact() and chest.interact()
		await get_tree().create_timer(0.35).timeout
		_check(opened and bool(chest.get("used")), "Сундук открывается взаимодействием")
		_check(game.pickups_root.get_child_count() > pickups_before or GameState.gold > gold_before, "Из сундука выпадает добыча")
	if camp_poi != null:
		# Ставим свежего охранника рядом с лагерем, чтобы проверка не зависела от пути отрядов.
		game.spawn_enemy("slime", camp_poi.global_position + Vector2(64, 0), {})
		game.player.global_position = game.clamp_to_level(camp_poi.global_position + Vector2(70, 34), 30.0)
		await get_tree().create_timer(0.15).timeout
		var blocked_try: bool = camp_poi.can_interact() and camp_poi.interact()
		_check(blocked_try and not bool(camp_poi.get("used")), "Охраняемый лагерь не открывается, пока жива охрана")

	# Снимаем оставшихся врагов (слизни делятся на малых — проходим в несколько заходов).
	for pass_i in 3:
		for node in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(node) and not node.is_in_group("boss"):
				node.take_damage(999999.0)
		await get_tree().create_timer(0.2).timeout
	await get_tree().create_timer(0.5).timeout
	await _dismiss_levelups(game)

	if camp_poi != null:
		game.player.global_position = game.clamp_to_level(camp_poi.global_position + Vector2(70, 34), 30.0)
		await get_tree().create_timer(0.2).timeout
		var looted: bool = camp_poi.can_interact() and camp_poi.interact()
		_check(looted and bool(camp_poi.get("used")), "После зачистки охраны лагерь открывается")

	# Печати летят к игроку с любого конца маршрута — подходим к ним вплотную.
	for i in 5:
		var sigil_node: Node = null
		for node in game.pickups_root.get_children():
			if is_instance_valid(node) and str(node.get("kind")) == "sigil":
				sigil_node = node
				break
		if sigil_node == null:
			break
		game.player.global_position = game.clamp_to_level(sigil_node.global_position, 30.0)
		await get_tree().create_timer(0.2).timeout
	await get_tree().create_timer(0.3).timeout
	await _dismiss_levelups(game)

	match str(loc.get("goal_type", "route")):
		"kills":
			_check(int(game.kills) >= int(loc.get("goal_value", 20.0)), "Убийства зарядили врата (%d / %d)" % [int(game.kills), int(loc.get("goal_value", 20.0))])
		"sigils":
			_check(int(game.sigils) >= int(loc.get("goal_value", 3.0)), "Печати собраны с Клятвоносцев (%d / %d)" % [int(game.sigils), int(loc.get("goal_value", 3.0))])
	_check(game._gate_unlocked(), "Врата открыты для прохода к Хранителю")

	# Подходим к вратам в конце маршрута.
	game.player.global_position = game.boss_point + Vector2(-180, 0)
	await get_tree().create_timer(0.45).timeout
	_check(game.goal_done, "У врат срабатывает открытие пути к боссу")

	# Ждём открытие врат и появление босса.
	await get_tree().create_timer(4.4).timeout
	_check(game.boss != null and is_instance_valid(game.boss) and game.boss.alive, "Босс появился на арене в конце маршрута")
	if game.boss != null and is_instance_valid(game.boss):
		_check(game.boss.global_position.distance_to(game.boss_point) < game.arena_radius, "Босс находится на своей арене")
	_check(game.clamp_to_level(game.boss_point + Vector2(0, -1500), 30.0).distance_to(game.boss_point) <= game.arena_radius, "Во время боя арена запечатана")

	# Ждём завершение интро и проверяем три атаки.
	await get_tree().create_timer(2.4).timeout
	if game.boss != null and is_instance_valid(game.boss):
		game.boss._attack_radial()
		game.boss._attack_slam()
		game.boss._attack_summon()
		await get_tree().create_timer(0.2).timeout
		_check(game.projectiles_root.get_child_count() > 0, "Веер снарядов создаёт снаряды")
		_check(game.fx_root.get_child_count() > 0, "Слэм создаёт телеграфы")
		var enemies := get_tree().get_nodes_in_group("enemies").size()
		_check(enemies > 1, "Призыв создаёт свиту (врагов: %d)" % enemies)
		var shots_before: int = game.projectiles_root.get_child_count()
		game.boss._attack_charge()
		_check(float(game.boss.get("dash_windup")) > 0.0, "Таран босса готовится к рывку")
		game.boss._attack_cross()
		await get_tree().create_timer(0.12).timeout
		var after_cross: int = game.projectiles_root.get_child_count()
		_check(after_cross >= shots_before + 8, "Крестовой залп создаёт снаряды (+%d)" % (after_cross - shots_before))
		game.boss._attack_spiral()
		await get_tree().create_timer(0.1).timeout
		var after_spiral: int = game.projectiles_root.get_child_count()
		_check(after_spiral >= after_cross + 6, "Спиральный обстрел создаёт кольца снарядов (+%d)" % (after_spiral - after_cross))
		game.boss.take_damage(99999.0)
	else:
		failures.append("Босс исчез до проверки атак")

	await get_tree().create_timer(1.8).timeout
	_check(game.boss_finished, "Босс побеждён")
	_check(game.hud != null and game.hud._victory_open, "Экран победы открыт")

	get_tree().paused = false
	game.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


func _enemy_total() -> int:
	var count := 0
	for node in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(node):
			count += 1
	return count

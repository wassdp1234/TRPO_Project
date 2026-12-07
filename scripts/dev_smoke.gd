extends Node
## Smoke-тест: проверяет цели всех локаций, три атаки босса, победу и правила персонажей.
## Запуск: godot --headless --path . res://scenes/dev_smoke.tscn

var failures: Array[String] = []


func _ready() -> void:
	await get_tree().process_frame
	_test_characters()
	for index in DB.LOCATIONS.size():
		await _test_location(index)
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
	_check(GameState.add_item("fang", 0, "drop") == 1, "Мародёр берёт лут с врагов")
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


func _test_location(index: int) -> void:
	var loc := DB.location(index)
	print("-- Локация %d: %s --" % [index + 1, str(loc.get("name", ""))])
	GameState.start_run("knight")
	GameState.location_index = index
	GameState.recalc_stats()

	var game: Node = load("res://scenes/game.tscn").instantiate()
	add_child(game)
	await get_tree().create_timer(1.6).timeout

	_check(game.location.get("id", "") == loc.get("id", ""), "Загружена нужная локация")
	_check(game.player != null and game.player.alive, "Игрок появился")

	# Принудительно выполняем цель локации.
	match str(loc.get("goal_type", "timer")):
		"timer":
			game.elapsed = float(loc.get("goal_value", 75.0))
		"kills":
			game.kills = int(loc.get("goal_value", 26))
		"sigils":
			game.sigils = int(loc.get("goal_value", 3))
	game._check_goal()
	_check(game.goal_done, "Цель локации засчитана")

	# Ждём открытие врат и появление босса.
	await get_tree().create_timer(4.6).timeout
	_check(game.boss != null and is_instance_valid(game.boss) and game.boss.alive, "Босс появился")

	# Ждём завершение интро и проверяем три атаки.
	await get_tree().create_timer(2.6).timeout
	if game.boss != null and is_instance_valid(game.boss):
		game.boss._attack_radial()
		game.boss._attack_slam()
		game.boss._attack_summon()
		await get_tree().create_timer(0.2).timeout
		_check(game.projectiles_root.get_child_count() > 0, "Веер снарядов создаёт снаряды")
		_check(game.fx_root.get_child_count() > 0, "Слэм создаёт телеграфы")
		var enemies := get_tree().get_nodes_in_group("enemies").size()
		_check(enemies > 1, "Призыв создаёт свиту (врагов: %d)" % enemies)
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

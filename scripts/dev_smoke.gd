extends Node
## Smoke-тест: проверяет цели всех локаций, три атаки босса, победу и правила персонажей.
## Запуск: godot --headless --path . res://scenes/dev_smoke.tscn

var failures: Array[String] = []


func _ready() -> void:
	await get_tree().process_frame
	GameState.persist_enabled = false
	Meta.persist_enabled = false
	Records.persist_enabled = false
	Records.reset_memory()
	Achievements.persist_enabled = false
	Achievements.reset_memory()
	Meta.reset_memory()
	GameState.set_active_slot(1)
	GameState.recalc_stats()
	_test_characters()
	_test_upgrades()
	_test_upgrade_filters()
	await _test_attacks()
	await _test_legendaries_and_roles()
	await _test_caravan()
	await _test_shop()
	_test_meta()
	_test_persistence()
	_test_settings_and_controls()
	await _test_modes_codex_summary()
	await _test_meta_progression()
	await _test_new_systems()
	await _test_polish()
	await _test_tower_and_minibosses()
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


func _loc_bonus_sum() -> float:
	var total := 0.0
	for key in GameState.loc_bonuses.keys():
		total += float(GameState.loc_bonuses[key])
	return total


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
	_check(hero.blade_guard > 0, "Попадание круговой атакой готовит блок")
	hero.invuln = 0.0
	var hp_before_block := float(hero.hp)
	hero.take_damage(10.0)
	_check(hero.blade_guard == 0 and absf(hp_before_block - hero.hp - 6.0) < .01, "Блок действует на один удар и снижает урон на 40%")
	hero.drain_health(2.0)
	hero.drain_health(2.0)
	_check(absf(hp_before_block - hero.hp - 5.5) < .01, "Ранение и перезарядка ограничивают вампиризм")
	game.random_item_drops = 0
	_check(game.claim_random_item() and game.claim_random_item() and game.claim_random_item() and not game.claim_random_item(), "Первая локация даёт до трёх случайных предметов с отрядов")
	# Умение Стража: «Землетрясение» бьёт по площади вокруг и уходит на перезарядку.
	var quake_target: Node = game.spawn_enemy("brute", hero.global_position + Vector2(165, 0), {})
	await get_tree().create_timer(0.05).timeout
	hero.skill_cd = 0.0
	var hp_before_quake := float(quake_target.hp)
	var quake_used: bool = hero._use_skill()
	var quake_damage := float(hero.stats.damage) * .1 * float(hero.skill.damage)
	_check(absf(hp_before_quake - quake_target.hp - quake_damage) < .01, "Бонус урона учитывается в умении один раз")
	_check(quake_used and float(hero.skill_cd) > 0.0, "Умение Стража «Землетрясение» срабатывает и уходит на перезарядку")
	_check(float(quake_target.hp) < float(quake_target.max_hp) or not bool(quake_target.alive), "«Землетрясение» бьёт врагов вокруг героя")
	_check(not hero._use_skill(), "Умение нельзя применить во время перезарядки")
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
	# Умение Следопыта: «Град стрел» — 12 стрел по кругу.
	var before_rain := _count_projectiles(game, "player")
	hero.skill_cd = 0.0
	hero._use_skill()
	await get_tree().process_frame
	_check(_count_projectiles(game, "player") >= before_rain + 12, "Умение Следопыта «Град стрел» выпускает 12 стрел")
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
	# Умение Мародёра: «Веер ножей» — 8 рикошетящих ножей по кругу.
	var before_knives := _count_projectiles(game, "player")
	hero.skill_cd = 0.0
	hero._use_skill()
	await get_tree().process_frame
	_check(_count_projectiles(game, "player") >= before_knives + 8, "Умение Мародёра «Веер ножей» выпускает 8 ножей")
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
	# Умение Аскета: «Нова обета» — площадь вокруг героя и лечение.
	var nova_target: Node = game.spawn_enemy("brute", hero.global_position + Vector2(190, 0), {})
	hero.hp = hero.max_hp * 0.5
	await get_tree().create_timer(0.05).timeout
	var hp_before_nova: float = float(hero.hp)
	hero.skill_cd = 0.0
	hero._use_skill()
	_check(float(nova_target.hp) < float(nova_target.max_hp) or not bool(nova_target.alive), "Умение Аскета «Нова обета» бьёт по площади")
	_check(float(hero.hp) > hp_before_nova, "«Нова обета» лечит героя")
	game.queue_free()
	GameState.abandon_run()
	await get_tree().process_frame

	# 5. Звонарь: цепной звон, каждый 3-й удар — кольцо из 8 разрядов, умение лечит.
	GameState.start_run("bellringer")
	GameState.start_location(0)
	game = load("res://scenes/game.tscn").instantiate()
	add_child(game)
	await get_tree().create_timer(0.8).timeout
	hero = game.player
	_check(str(hero.weapon.get("attack_kind", "")) == "bell", "Звонарь бьёт пепельным звоном")
	hero.aim_dir = Vector2.RIGHT
	hero.force_attack = true
	var before_bell := _count_projectiles(game, "player")
	for i in 3:
		hero.attack_cd = 0.0
		hero._attack()
	hero.force_attack = false
	await get_tree().process_frame
	_check(_count_projectiles(game, "player") - before_bell == 10, "Третий удар Звонаря выпускает кольцо из 8 разрядов (всего +1+1+8)")
	var bell_proj: Node = null
	if game.projectiles_root.get_child_count() > 0:
		bell_proj = game.projectiles_root.get_child(game.projectiles_root.get_child_count() - 1)
	_check(bell_proj != null and int(bell_proj.get("chain")) >= 1 and float(bell_proj.get("splash_radius")) > 0.0, "Разряд Звонаря взрывается и цепляет соседа")
	var bell_target: Node = game.spawn_enemy("brute", hero.global_position + Vector2(165, 0), {})
	hero.hp = hero.max_hp * 0.5
	var hp_before_bell: float = float(hero.hp)
	hero.skill_cd = 0.0
	hero._use_skill()
	_check(float(bell_target.hp) < float(bell_target.max_hp) or not bool(bell_target.alive), "Умение Звонаря «Погребальный набат» бьёт по площади")
	_check(float(hero.hp) > hp_before_bell, "«Погребальный набат» лечит Звонаря")
	game.queue_free()
	GameState.abandon_run()
	await get_tree().process_frame

	# 6. Идеальный рывок: рывок сквозь вражеский снаряд даёт +30% урона.
	GameState.start_run("knight")
	GameState.start_location(0)
	game = load("res://scenes/game.tscn").instantiate()
	add_child(game)
	await get_tree().create_timer(0.8).timeout
	hero = game.player
	hero.skill_cd = 3.0
	hero.hp = hero.max_hp * 0.6
	var hp_before_dodge: float = float(hero.hp)
	game.spawn_projectile({
		"pos": hero.global_position + Vector2(30, 0), "dir": Vector2.LEFT, "team": "enemy",
		"damage": 5.0, "speed": 260.0, "radius": 8.0, "ttl": 1.0,
	})
	hero.dash_dir = Vector2.RIGHT
	hero._check_perfect_dodge()
	_check(float(hero.get("perfect_t")) > 0.0, "Рывок сквозь вражеский снаряд включает идеальный рывок")
	_check(float(hero.hp) > hp_before_dodge and float(hero.skill_cd) < 3.0, "Идеальный рывок лечит и ускоряет перезарядку умения")
	game.queue_free()
	GameState.abandon_run()
	await get_tree().process_frame
	await get_tree().process_frame


func _set_items(arr: Array) -> void:
	GameState.items.clear()
	for it in arr:
		GameState.items.append({"id": str(it[0]), "rarity": int(it[1])})
	GameState.recalc_stats()


func _test_legendaries_and_roles() -> void:
	print("-- Легендарные предметы и новые роли врагов --")
	# --- Сердце, Панцирь, Клык хищника ---
	GameState.start_run("knight")
	GameState.start_location(0)
	_set_items([["heart", 3], ["shell", 3], ["fang2", 3]])
	var game: Node = load("res://scenes/game.tscn").instantiate()
	add_child(game)
	await get_tree().create_timer(0.8).timeout
	var hero = game.player
	var near_brute: Node = game.spawn_enemy("brute", hero.global_position + Vector2(100, 0), {})
	await get_tree().create_timer(0.05).timeout
	hero.invuln = 0.0
	hero.take_damage(20.0)
	_check(float(near_brute.hp) < float(near_brute.max_hp) or not bool(near_brute.alive), "Легендарный «Панцирь» отражает урон по врагам вокруг")
	hero.hp = 1.0
	hero.invuln = 0.0
	hero.take_damage(999.0)
	_check(float(hero.hp) > float(hero.max_hp) * 0.45 and hero.alive, "Легендарное «Второе сердце» спасает от смертельного удара")
	_check(not bool(hero.get("second_wind_ready")), "Второе сердце срабатывает один раз за локацию")
	hero.hp = hero.max_hp * 0.5
	hero.skill_cd = 5.0
	var weak_slime: Node = game.spawn_enemy("slime", hero.global_position + Vector2(60, 0), {})
	await get_tree().create_timer(0.05).timeout
	var hp_before_kill: float = float(hero.hp)
	weak_slime.take_damage(9999.0)
	_check(float(hero.hp) > hp_before_kill and float(hero.skill_cd) < 5.0, "Легендарный «Клык хищника» лечит и ускоряет умение за убийство")
	game.queue_free()
	GameState.abandon_run()
	await get_tree().process_frame
	await get_tree().process_frame

	# --- Глаз ястреба и Клык (метка + кровотечение) ---
	GameState.start_run("ranger")
	GameState.start_location(0)
	_set_items([["eye", 3], ["fang", 3]])
	game = load("res://scenes/game.tscn").instantiate()
	add_child(game)
	await get_tree().create_timer(0.8).timeout
	hero = game.player
	var dummy: Node = game.spawn_enemy("brute", hero.global_position + Vector2(130, 0), {})
	await get_tree().create_timer(0.05).timeout
	dummy.take_damage(10.0, true, Vector2.RIGHT)
	_check(float(dummy.get("marked_t")) > 0.0, "Легендарный «Глаз ястреба» метит цель критом")
	_check(float(dummy.get("bleed_t")) > 0.0, "Легендарный «Клык» вызывает кровотечение")
	var hp1: float = float(dummy.hp)
	dummy.take_damage(10.0, false, Vector2.RIGHT)
	_check(hp1 - float(dummy.hp) >= 12.0, "Метка смерти усиливает последующий урон (%.1f)" % (hp1 - float(dummy.hp)))
	await get_tree().create_timer(0.35).timeout
	_check(float(dummy.hp) < hp1 - 13.0, "Кровотечение продолжает наносить урон во времени")
	game.queue_free()
	GameState.abandon_run()
	await get_tree().process_frame
	await get_tree().process_frame

	# --- Призма, Золотой телец, Перо ветра, Чёрная дыра ---
	GameState.start_run("knight")
	GameState.start_location(0)
	_set_items([["prism", 3], ["idol", 3], ["feather", 3], ["magnet", 3]])
	game = load("res://scenes/game.tscn").instantiate()
	add_child(game)
	await get_tree().create_timer(0.8).timeout
	hero = game.player
	var p_a: Node = game.spawn_enemy("brute", hero.global_position + Vector2(150, 0), {})
	var p_b: Node = game.spawn_enemy("brute", p_a.global_position + Vector2(0, 70), {})
	await get_tree().create_timer(0.05).timeout
	game.spawn_projectile({"pos": hero.global_position + Vector2(60, 0), "dir": Vector2.RIGHT, "team": "player", "damage": 20.0, "crit": true, "speed": 800.0, "radius": 8.0, "pierce": 0, "ttl": 0.6})
	await get_tree().create_timer(0.35).timeout
	_check(float(p_b.hp) < float(p_b.max_hp) or not bool(p_b.alive), "Легендарная «Призма»: крит задевает соседнего врага")
	var xp_before_idol: int = GameState.total_xp
	game.spawn_pickup({"type": "gold", "pos": hero.global_position, "value": 6.0})
	await get_tree().create_timer(0.35).timeout
	_check(GameState.total_xp >= xp_before_idol + 6, "Легендарный «Золотой телец» превращает золото в опыт")
	var dash_brute: Node = game.spawn_enemy("brute", hero.global_position + Vector2(70, 0), {})
	await get_tree().create_timer(0.05).timeout
	hero._legendary_dash_burst()
	await get_tree().create_timer(0.05).timeout
	_check(float(dash_brute.hp) < float(dash_brute.max_hp) or not bool(dash_brute.alive), "Легендарное «Перо ветра»: рывок бьёт врагов вокруг")
	game.spawn_pickup({"type": "gold", "pos": hero.global_position + Vector2(430, 0), "value": 5.0})
	await get_tree().create_timer(0.1).timeout
	var far_pickup: Node = null
	if game.pickups_root.get_child_count() > 0:
		far_pickup = game.pickups_root.get_child(game.pickups_root.get_child_count() - 1)
	var pulled: int = game.vacuum_pickups(hero.global_position, 650.0)
	_check(pulled >= 1 and far_pickup != null and bool(far_pickup.get("vacuum")), "Легендарный магнит «Чёрная дыра» притягивает пикапы с расстояния")
	game.queue_free()
	GameState.abandon_run()
	await get_tree().process_frame
	await get_tree().process_frame

	# --- Амулет крови, Оберег, Перчатка ярости ---
	GameState.start_run("ranger")
	GameState.start_location(0)
	_set_items([["amulet", 3], ["charm", 3], ["glove", 3]])
	game = load("res://scenes/game.tscn").instantiate()
	add_child(game)
	await get_tree().create_timer(0.8).timeout
	hero = game.player
	hero.hp = hero.max_hp - 5.0
	hero.heal(60.0)
	var expected_shield := minf(hero.max_hp * 0.4, 55.0)
	_check(float(hero.get("shield")) >= expected_shield - 0.5, "Легендарный «Щит крови»: избыток лечения становится щитом (%.1f)" % float(hero.get("shield")))
	var hp_before_shield: float = float(hero.hp)
	hero.invuln = 0.0
	hero.take_damage(20.0)
	_check(absf(float(hero.hp) - hp_before_shield) < 0.01 and float(hero.get("shield")) < expected_shield, "Щит крови поглощает урон вместо здоровья")
	hero.skill_cd = 0.0
	hero._use_skill()
	_check(float(hero.skill_cd) <= float(hero.get("skill_cd_max")) * 0.75 + 0.01, "Легендарный «Оберег» сокращает перезарядку умения на 25%")
	hero.force_attack = true
	for i in 4:
		hero.attack_cd = 0.0
		hero._attack()
	hero.force_attack = false
	await get_tree().process_frame
	var crit_shots := 0
	for node in game.projectiles_root.get_children():
		if is_instance_valid(node) and str(node.get("team")) == "player" and bool(node.get("crit")):
			crit_shots += 1
	_check(crit_shots >= 3, "Легендарная «Перчатка ярости»: 4-я атака — гарантированные криты (%d)" % crit_shots)
	game.queue_free()
	GameState.abandon_run()
	await get_tree().process_frame
	await get_tree().process_frame

	# --- Новые роли врагов: Фалангит, Шаман, Мортирщик ---
	GameState.start_run("knight")
	GameState.start_location(0)
	_set_items([])
	game = load("res://scenes/game.tscn").instantiate()
	add_child(game)
	await get_tree().create_timer(0.8).timeout
	hero = game.player
	_check(DB.ENEMIES.has("bulwark") and DB.ENEMIES.has("shaman") and DB.ENEMIES.has("mortar"), "В базе есть новые враги: Фалангит, Шаман и Мортирщик")
	var bulwark: Node = game.spawn_enemy("bulwark", hero.global_position + Vector2(150, 0), {})
	await get_tree().create_timer(0.15).timeout
	var hp_start: float = float(bulwark.hp)
	bulwark.take_damage(50.0, false, Vector2.RIGHT)
	var front_loss := hp_start - float(bulwark.hp)
	hp_start = float(bulwark.hp)
	bulwark.take_damage(50.0, false, Vector2.UP)
	var flank_loss := hp_start - float(bulwark.hp)
	_check(front_loss < flank_loss * 0.5 and flank_loss >= 40.0, "Фалангит блокирует удар спереди, но уязвим с фланга (%.0f против %.0f)" % [front_loss, flank_loss])
	var ally: Node = game.spawn_enemy("brute", hero.global_position + Vector2(260, 60), {})
	ally.take_damage(40.0, false, Vector2.ZERO)
	var ally_hp_before: float = float(ally.hp)
	var shaman: Node = game.spawn_enemy("shaman", ally.global_position + Vector2(60, 0), {})
	shaman.set("heal_cd", 0.0)
	await get_tree().create_timer(0.25).timeout
	_check(float(ally.hp) > ally_hp_before, "Шаман лечит раненого союзника")
	var fx_before: int = game.fx_root.get_child_count()
	var mortar: Node = game.spawn_enemy("mortar", hero.global_position + Vector2(300, 0), {})
	mortar.set("mortar_cd", 0.0)
	await get_tree().create_timer(0.25).timeout
	_check(game.fx_root.get_child_count() > fx_before, "Мортирщик создаёт телеграф-мину под героем")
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
	GameState.set_ascension(4)
	_check(GameState.ascension_price_mult() > 1.0 and GameState.ascension_reroll_cost() > DB.REROLL_COST, "Договор сложности 4 удорожает лавку и обновление")
	GameState.set_ascension(0)
	_check(GameState.ascension_price_mult() == 1.0, "Договор сложности можно вернуть к базовому уровню")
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
	_check(AudioServer.get_bus_index("Ambient") != -1, "Аудиошина эмбиента создана")
	for action in ["move_left", "dash", "attack", "aim_left", "pause", "interact"]:
		_check(InputMap.has_action(action), "Действие %s зарегистрировано" % action)
	_check(_has_joypad_event("dash"), "У рывка есть кнопка геймпада")
	_check(_has_joypad_event("aim_left"), "У прицела есть ось геймпада")
	_check(_has_joypad_event("pause"), "У паузы есть кнопка геймпада")


func _test_modes_codex_summary() -> void:
	print("-- Режимы, звук, кодекс и итоги забега --")
	Records.persist_enabled = false
	Records.reset_memory()
	# Новые звуки, адаптивная музыка и эмбиент.
	for key in ["gift", "altar", "block", "heal", "crit", "whistle", "campfire", "fork", "legendary", "dodge"]:
		_check(Audio.SFX_PATHS.has(key), "Новый звук %s зарегистрирован" % key)
	_check(Audio.MUSIC.has("boss_rage"), "Адаптивная музыка ярости босса зарегистрирована")
	_check(Audio.AMBIENT.has("wastes") and Audio.AMBIENT.has("mines") and Audio.AMBIENT.has("vow"), "Эмбиент всех трёх локаций зарегистрирован")
	_check(ResourceLoader.exists("res://audio/sfx_gift.wav") and ResourceLoader.exists("res://audio/music_boss_rage.wav") and ResourceLoader.exists("res://audio/amb_wastes.wav"), "Новые аудиофайлы существуют")
	# Ежедневный забег.
	GameState.next_run_mode = "daily"
	GameState.start_run("knight")
	_check(GameState.daily_run and GameState.run_seed == GameState.daily_seed(), "Ежедневный забег стартует с сидом от даты")
	_check(GameState.ascension == 0, "Ежедневный забег фиксирует договор 0")
	GameState.start_run("knight")
	_check(not GameState.daily_run and GameState.run_seed == 0, "Обычный забег после ежедневного снова без сида")
	# Кодекс.
	var codex: Node = load("res://scenes/codex.tscn").instantiate()
	add_child(codex)
	await get_tree().process_frame
	_check(codex.get_child_count() > 0, "Кодекс строится")
	for tab in ["characters", "items", "enemies", "bosses", "places", "records", "achievements"]:
		codex.call("_select_tab", tab)
		await get_tree().process_frame
	_check(codex.get_child_count() > 1, "Вкладки кодекса переключаются без ошибок")
	codex.call("_select_tab", "characters")
	await get_tree().process_frame
	var codex_heroes := get_tree().get_nodes_in_group("codex_hero_model")
	var codex_heroes_ok := codex_heroes.size() == DB.CHARACTER_ORDER.size()
	for model in codex_heroes:
		if not (model is TextureRect) or not (model.texture is ViewportTexture):
			codex_heroes_ok = false
	_check(codex_heroes_ok, "Кодекс показывает бумажные модели всех героев (%d)" % codex_heroes.size())
	codex.call("_select_tab", "enemies")
	await get_tree().process_frame
	var codex_enemies := get_tree().get_nodes_in_group("codex_foe_model")
	var codex_enemy_ids := {}
	var codex_enemies_ok := codex_enemies.size() == 14
	for model in codex_enemies:
		if not (model is TextureRect) or not (model.texture is ViewportTexture):
			codex_enemies_ok = false
		codex_enemy_ids[str(model.get_meta("model_id", ""))] = true
	_check(codex_enemies_ok and codex_enemy_ids.has("slime") and codex_enemy_ids.has("gear") and codex_enemy_ids.has("enemy_elite"), "Кодекс показывает бумажных врагов и мини-боссов врат (%d)" % codex_enemies.size())
	codex.call("_select_tab", "bosses")
	await get_tree().process_frame
	var codex_bosses := get_tree().get_nodes_in_group("codex_foe_model")
	var codex_boss_ids := {}
	var codex_bosses_ok := codex_bosses.size() == DB.BOSSES.size()
	for model in codex_bosses:
		if not (model is TextureRect) or not (model.texture is ViewportTexture):
			codex_bosses_ok = false
		codex_boss_ids[str(model.get_meta("model_id", ""))] = true
	_check(codex_bosses_ok and codex_boss_ids.has("colossus") and codex_boss_ids.has("engine") and codex_boss_ids.has("keeper") and codex_boss_ids.has("architect"), "Кодекс показывает бумажные модели всех Хранителей (%d)" % codex_bosses.size())
	codex.queue_free()
	await get_tree().process_frame
	# Главное меню: новые кнопки.
	var menu: Node = load("res://scenes/main_menu.tscn").instantiate()
	add_child(menu)
	await get_tree().process_frame
	_check(menu.has_method("_on_daily") and menu.has_method("_on_codex") and menu.has_method("_on_weekly") and menu.has_method("_on_profile") and menu.has_method("_on_slots"), "В главном меню есть ежедневный и недельный режимы, кодекс, профиль и слоты")
	menu.queue_free()
	await get_tree().process_frame
	# Экран итогов забега и рекорды.
	GameState.start_run("knight")
	GameState.start_location(0)
	var game: Node = load("res://scenes/game.tscn").instantiate()
	add_child(game)
	await get_tree().create_timer(0.8).timeout
	game.hud.call("show_run_summary", GameState.build_summary(false), ["Тестовый рекорд"])
	await get_tree().process_frame
	_check(bool(game.hud.get("_summary_open")), "Экран итогов забега открывается")
	var flags: Array = Records.submit_run({"gold": 77, "kills": 9, "time": 40.0, "ascension": 1}, false)
	_check(flags.size() >= 1 and int(Records.data.get("best_gold", 0)) >= 77, "Рекорды фиксируют результаты забега")
	game.hud.call("_close_summary")
	await get_tree().process_frame
	_check(not bool(game.hud.get("_summary_open")), "Экран итогов закрывается")
	game.queue_free()
	Records.reset_memory()
	GameState.abandon_run()
	await get_tree().process_frame
	await get_tree().process_frame


func _test_meta_progression() -> void:
	print("-- Мета-прогрессия: наследия, слоты, неделя, достижения, профиль --")
	# --- Еженедельный челлендж ---
	_check(GameState.iso_week_key({"year": 2026, "month": 1, "day": 1}) == "2026-W01", "ISO-неделя 1 января 2026 — 2026-W01")
	_check(GameState.iso_week_key({"year": 2025, "month": 12, "day": 29}) == "2026-W01", "29 декабря 2025 относится к 2026-W01")
	GameState.next_run_mode = "weekly"
	GameState.start_run(GameState.weekly_character_id())
	_check(GameState.weekly_run and GameState.run_seed == GameState.weekly_seed() and GameState.weekly_key == GameState.current_weekly_key(), "Челлендж недели стартует с сидом ISO-недели")
	_check(GameState.character_id == GameState.weekly_character_id() and GameState.ascension == 0, "В челлендже недели фиксированный герой и договор 0")
	_check(GameState.weekly_rules_text().contains("НЕДЕЛЯ") and GameState.weekly_rules_text().contains("ГЕРОЙ"), "Правила недели показывают неделю, сид и героя")
	GameState.start_location(0)
	var base_only := true
	for rid in GameState.relic_choices:
		if not DB.RELIC_ORDER.has(rid):
			base_only = false
	_check(GameState.relic_choices.size() == 3 and base_only, "В челлендже недели предлагаются 3 базовые реликвии")
	var loc_scene: Node = load("res://scenes/location_select.tscn").instantiate()
	add_child(loc_scene)
	await get_tree().process_frame
	var pact_label: Label = loc_scene.get("_pact_label")
	_check(pact_label != null and pact_label.text.contains("ЕЖЕНЕДЕЛЬНЫЙ ЧЕЛЛЕНДЖ") and pact_label.text.contains("ГЕРОЙ"), "Экран пути показывает правила челленджа недели")
	loc_scene.queue_free()
	await get_tree().process_frame
	var wsummary := GameState.build_summary(true)
	_check(bool(wsummary.get("weekly", false)) and str(wsummary.get("weekly_key", "")) == GameState.weekly_key, "Сводка забега помечает недельный режим")
	var wrec_flags := Records.submit_run({"gold": 55, "kills": 10, "time": 80.0, "weekly": true, "weekly_key": GameState.weekly_key, "ascension": 0}, true)
	_check(wrec_flags.size() >= 2 and int(Records.data.get("weekly_wins", 0)) == 1 and int(Records.data.get("weekly_best_gold", 0)) == 55, "Рекорды недели записываются отдельно")
	Records.reset_memory()
	GameState.next_run_mode = "normal"
	GameState.abandon_run()

	# --- Главное меню: наследия, слоты, кнопки ---
	Meta.ash = 100
	var menu: Node = load("res://scenes/main_menu.tscn").instantiate()
	add_child(menu)
	await get_tree().process_frame
	var slots_btn: Button = menu.get("_slots_button")
	_check(slots_btn != null and slots_btn.text == "СЛОТ 1", "Главное меню показывает активный слот сохранения")
	menu.call("_on_meta")
	await get_tree().process_frame
	menu.call("_switch_meta_tab", "unlocks")
	await get_tree().process_frame
	var meta_rows: VBoxContainer = menu.get("_meta_rows")
	_check(meta_rows != null and meta_rows.get_child_count() == Meta.UNLOCKS.size(), "Во вкладке «Наследие пепла» показаны все разблокировки")
	menu.call("_buy_unlock", "relic_ember")
	await get_tree().process_frame
	_check(Meta.has_unlock("relic_ember") and Meta.ash == 40, "Наследие «Тлеющая искра» покупается за 60 пепла")
	menu.call("_close_meta")
	menu.call("_on_slots")
	await get_tree().process_frame
	var slots_rows: VBoxContainer = menu.get("_slots_rows")
	var slots_layer: Control = menu.get("_slots_layer")
	_check(slots_layer != null and bool(slots_layer.visible) and slots_rows != null and slots_rows.get_child_count() == GameState.SAVE_SLOTS, "Окно сохранений показывает три слота")
	menu.call("_close_slots")
	_check(not bool(slots_layer.visible), "Окно сохранений закрывается")
	menu.queue_free()
	await get_tree().process_frame
	Meta.active_slot = 2
	GameState.set_active_slot(1)
	var menu2: Node = load("res://scenes/main_menu.tscn").instantiate()
	add_child(menu2)
	await get_tree().process_frame
	_check(GameState.active_slot == 2 and (menu2.get("_slots_button") as Button).text == "СЛОТ 2", "При входе в меню выбирается сохранённый активный слот")
	menu2.queue_free()
	await get_tree().process_frame
	Meta.active_slot = 1
	GameState.set_active_slot(1)
	Meta.ash = 0
	Meta.unlocks = {}
	_check(GameState.slot_path(1) != GameState.slot_path(2) and GameState.slot_path(2) != GameState.slot_path(3), "Три слота сохранений используют разные файлы")
	GameState.start_run("knight")
	_check(GameState.relic_pool().has("ember") == false, "Закрытая наследием реликвия не попадает в пул")
	Meta.ash = 100
	_check(Meta.buy_unlock("relic_ember") and Meta.ash == 40, "Наследие открывается за пепел")
	GameState.start_run("knight")
	var pool := GameState.relic_pool()
	_check(pool.has("ember") and pool.size() == DB.RELIC_ORDER.size() + 1, "Открытая реликвия добавляется в пул обычных забегов")
	GameState.abandon_run()
	Meta.reset_memory()
	GameState.set_active_slot(1)

	# --- Достижения: награды, профиль, кодекс ---
	Achievements.reset_memory()
	Meta.ash = 0
	for i in 100:
		Achievements.event_kill(i % 5 == 0)
	_check(Achievements.is_unlocked("kills_100") and Achievements.is_unlocked("elites_15"), "Убийства и элиты открывают первые достижения")
	_check(Achievements.unclaimed_count() >= 2 and Meta.ash == 0, "Награды не начисляются автоматически — их нужно забрать")
	var profile: Node = load("res://scenes/profile.tscn").instantiate()
	add_child(profile)
	await get_tree().process_frame
	_check(profile.get_child_count() > 0, "Экран профиля охотника строится")
	for tab in ["profile", "achievements", "records"]:
		profile.call("_select_tab", tab)
		await get_tree().process_frame
	_check(profile.get_child_count() > 1, "Вкладки профиля переключаются без ошибок")
	profile.call("_claim", "kills_100")
	await get_tree().process_frame
	_check(Achievements.is_claimed("kills_100") and Meta.ash == 30, "Награда достижения забирается в профиле и приносит пепел")
	profile.call("_claim_all")
	await get_tree().process_frame
	_check(Achievements.unclaimed_count() == 0 and Meta.ash == 65, "Кнопка «Забрать всё» начисляет пепел за все открытые достижения")
	profile.queue_free()
	await get_tree().process_frame
	# Кодекс: вкладка достижений и кнопка получения награды.
	Achievements.reset_memory()
	Achievements.event_story()
	for i in 4:
		Achievements.event_story()
	Meta.ash = 0
	var codex: Node = load("res://scenes/codex.tscn").instantiate()
	add_child(codex)
	await get_tree().process_frame
	codex.call("_select_tab", "achievements")
	await get_tree().process_frame
	_check(Achievements.is_unlocked("events_5"), "Пять событий открывают достижение «Странник дорог»")
	codex.call("_claim_achievement", "events_5")
	await get_tree().process_frame
	_check(Achievements.is_claimed("events_5") and Meta.ash == 25, "Награду достижения можно забрать и во вкладке кодекса")
	codex.queue_free()
	await get_tree().process_frame
	Meta.reset_memory()
	Achievements.reset_memory()
	Records.reset_memory()
	GameState.set_active_slot(1)
	GameState.next_run_mode = "normal"
	GameState.abandon_run()
	await get_tree().process_frame
	await get_tree().process_frame


func _set_contract_for_test(contract_id: String) -> void:
	GameState.contract_id = contract_id
	GameState.contract_done = false
	GameState.contract_failed = false
	GameState.contract_snapshot = {
		"damage": GameState.stat("damage_taken"),
		"altars": GameState.stat("altars"),
		"items_bought": GameState.stat("items_bought"),
	}


func _test_new_systems() -> void:
	print("-- Новые системы: сеты, эволюции, погода, контракты, события, реликвии --")
	await _test_sets_and_pause()
	await _test_evolutions()
	await _test_weathers()
	await _test_contracts()
	await _test_events()
	await _test_relic_ui()


func _test_sets_and_pause() -> void:
	GameState.start_run("knight")
	GameState.start_location(0)
	GameState.items = [{"id": "fang", "rarity": 0}, {"id": "amulet", "rarity": 0}]
	GameState.recalc_stats()
	var game: Node = load("res://scenes/game.tscn").instantiate()
	add_child(game)
	await get_tree().create_timer(0.8).timeout
	var hero = game.player
	GameState.items.append({"id": "fang2", "rarity": 0})
	GameState.recalc_stats()
	await get_tree().process_frame
	_check(GameState.active_sets().has("blood"), "Сет «Кровавый пир» активируется при 3 предметах темы")
	_check(float(GameState.stats.get("lifesteal", 0.0)) >= 2.0 and absf(float(hero.stats.get("lifesteal", 0.0)) - float(GameState.stats.get("lifesteal", 0.0))) < 0.01, "Бонус сета применяется к герою в реальном времени")
	GameState.items = [{"id": "eye", "rarity": 0}, {"id": "glove", "rarity": 0}, {"id": "prism", "rarity": 0}]
	GameState.recalc_stats()
	_check(GameState.active_sets().has("hunt") and absf(float(GameState.stats.get("crit_mult", 0.0)) - 2.1) < 0.01, "Сет «Тропа охоты» повышает множитель крита до 2.1")
	var hud = game.hud
	_check(hud.get("_contract_panel") != null and hud._contract_panel.visible, "HUD показывает панель погоды и контракта")
	_check(str(hud.get("_contract_weather_label").text).contains("ПОГОДА") and str(hud.get("_contract_contract_label").text).contains("КОНТРАКТ"), "В панели HUD есть строки погоды/реликвии и контракта")
	hud.call("_open_pause")
	await get_tree().process_frame
	var ptext := str(hud.get("_passive_label").text)
	_check(ptext.contains("СИНЕРГИИ") and ptext.contains("Тропа охоты"), "Пауза показывает прогресс сет-бонусов")
	_check(ptext.contains("ЭВОЛЮЦИЯ") and ptext.contains("РЕЛИКВИЯ"), "Пауза показывает эволюцию приёма и реликвию")
	hud.call("_close_pause")
	await get_tree().process_frame
	get_tree().paused = false
	game.queue_free()
	GameState.abandon_run()
	await get_tree().process_frame
	await get_tree().process_frame


func _test_evolutions() -> void:
	# --- Страж: «Клинок-вихрь» ---
	GameState.start_run("knight")
	GameState.start_location(0)
	GameState.items = [{"id": "fang", "rarity": 3}, {"id": "heart", "rarity": 3}]
	GameState.recalc_stats()
	var game: Node = load("res://scenes/game.tscn").instantiate()
	add_child(game)
	await get_tree().create_timer(0.8).timeout
	_check(not GameState.has_evolution(), "Без побеждённого Стражника врат эволюция не активна")
	GameState.note_stat("gatekeepers", 1.0)
	await get_tree().create_timer(0.15).timeout
	_check(GameState.has_evolution() and bool(game.get("evolution_announced_here")), "2 легендарных + Стражник врат объявляют эволюцию Стража")
	_check(GameState.stat("evolutions") >= 1.0, "Эволюция учитывается в статистике забега")
	var hero = game.player
	var shots_before := _count_projectiles(game, "player")
	hero.aim_dir = Vector2.RIGHT
	hero.attack_cd = 0.0
	hero.force_attack = true
	hero._attack()
	hero.force_attack = false
	await get_tree().process_frame
	_check(_count_projectiles(game, "player") >= shots_before + 1, "«Клинок-вихрь»: взмах Стража выпускает огненную волну")
	game.queue_free()
	GameState.abandon_run()
	await get_tree().process_frame
	await get_tree().process_frame

	# --- Следопыт: «Буря стрел» (5 стрел вместо 3 даже в обычном залпе) ---
	GameState.start_run("ranger")
	GameState.start_location(0)
	GameState.items = [{"id": "fang", "rarity": 3}, {"id": "heart", "rarity": 3}]
	GameState.note_stat("gatekeepers", 1.0)
	GameState.recalc_stats()
	game = load("res://scenes/game.tscn").instantiate()
	add_child(game)
	await get_tree().create_timer(0.8).timeout
	hero = game.player
	hero.aim_dir = Vector2.RIGHT
	hero.attack_cd = 0.0
	hero.force_attack = true
	hero._attack()
	hero.force_attack = false
	await get_tree().process_frame
	_check(_count_projectiles(game, "player") == 5, "«Буря стрел»: обычный залп Следопыта выпускает 5 стрел вместо 3")
	game.queue_free()
	GameState.abandon_run()
	await get_tree().process_frame
	await get_tree().process_frame

	# --- Мародёр: «Бумеранг» (+2 рикошета, +1 пробитие) ---
	GameState.start_run("scavenger")
	GameState.start_location(0)
	GameState.items = [{"id": "fang", "rarity": 3}, {"id": "heart", "rarity": 3}]
	GameState.note_stat("gatekeepers", 1.0)
	GameState.recalc_stats()
	game = load("res://scenes/game.tscn").instantiate()
	add_child(game)
	await get_tree().create_timer(0.8).timeout
	hero = game.player
	hero.aim_dir = Vector2.RIGHT
	hero.attack_cd = 0.0
	hero.force_attack = true
	hero._attack()
	hero.force_attack = false
	await get_tree().process_frame
	var knife: Node = null
	if game.projectiles_root.get_child_count() > 0:
		knife = game.projectiles_root.get_child(game.projectiles_root.get_child_count() - 1)
	_check(knife != null and int(knife.get("bounces")) >= 5 and int(knife.get("pierce")) >= 1, "«Бумеранг»: нож Мародёра получает +2 рикошета и пробитие")
	game.queue_free()
	GameState.abandon_run()
	await get_tree().process_frame
	await get_tree().process_frame

	# --- Аскет: «Цепная молния» (разряд перескакивает за пределы взрыва) ---
	GameState.start_run("ascetic")
	GameState.start_location(0)
	GameState.note_stat("gatekeepers", 1.0)
	GameState.note_stat("gifts", 3.0)
	game = load("res://scenes/game.tscn").instantiate()
	add_child(game)
	await get_tree().create_timer(0.8).timeout
	hero = game.player
	_check(GameState.has_evolution(), "Аскет открывает эволюцию 3 дарами и Стражником врат")
	var orb_target: Node = game.spawn_enemy("brute", hero.global_position + Vector2(150, 0), {})
	var chain_target: Node = game.spawn_enemy("brute", orb_target.global_position + Vector2(0, 200), {})
	await get_tree().create_timer(0.05).timeout
	hero.aim_dir = Vector2.RIGHT
	hero.attack_cd = 0.0
	hero.force_attack = true
	hero._attack()
	hero.force_attack = false
	await get_tree().create_timer(0.65).timeout
	_check(float(orb_target.hp) < float(orb_target.max_hp) or not bool(orb_target.alive), "Искра Аскета попадает в цель")
	_check(float(chain_target.hp) < float(chain_target.max_hp) or not bool(chain_target.alive), "«Цепная молния»: разряд бьёт врага за пределами радиуса взрыва")
	game.queue_free()
	GameState.abandon_run()
	await get_tree().process_frame
	await get_tree().process_frame

	# --- Звонарь: «Погребальный набат» (кольцо каждый 2-й удар, +2 прыжка цепи) ---
	GameState.start_run("bellringer")
	GameState.start_location(0)
	GameState.items = [{"id": "fang", "rarity": 3}, {"id": "heart", "rarity": 3}]
	GameState.note_stat("gatekeepers", 1.0)
	GameState.recalc_stats()
	game = load("res://scenes/game.tscn").instantiate()
	add_child(game)
	await get_tree().create_timer(0.8).timeout
	hero = game.player
	_check(GameState.has_evolution(), "Звонарь открывает эволюцию 2 легендарными и Стражником врат")
	var bells_before := _count_projectiles(game, "player")
	hero.aim_dir = Vector2.RIGHT
	hero.force_attack = true
	for i in 2:
		hero.attack_cd = 0.0
		hero._attack()
	hero.force_attack = false
	await get_tree().process_frame
	_check(_count_projectiles(game, "player") - bells_before == 9, "«Погребальный набат»: кольцо звона звучит каждый 2-й удар (+1+8)")
	var bell_evo: Node = null
	if game.projectiles_root.get_child_count() > 0:
		bell_evo = game.projectiles_root.get_child(game.projectiles_root.get_child_count() - 1)
	_check(bell_evo != null and int(bell_evo.get("chain")) >= 3, "«Погребальный набат»: разряд цепляет на 2 врага больше (цепь %d)" % (int(bell_evo.get("chain")) if bell_evo != null else 0))
	game.queue_free()
	GameState.abandon_run()
	await get_tree().process_frame
	await get_tree().process_frame


func _test_weathers() -> void:
	# --- Туман: плотнее туман и +1 враг в отряде ---
	GameState.start_run("knight")
	GameState.start_location(0)
	GameState.weather_id = "fog"
	var game: Node = load("res://scenes/game.tscn").instantiate()
	add_child(game)
	await get_tree().create_timer(0.7).timeout
	_check(game.has_weather("fog") and game.weather_pack_bonus() == 1, "Погода «Пепельный туман» даёт +1 врага в отряд")
	var fog_layer: Node = game.get_node_or_null("FogLayer")
	var fog_blobs := 0
	if fog_layer != null and fog_layer.get_child_count() > 0:
		fog_blobs = (fog_layer.get_child(0).get("blobs") as Array).size()
	_check(fog_blobs > 20, "Туман уплотняет слой туманных пятен (%d пятен)" % fog_blobs)
	var enemies_before := _enemy_total()
	game._spawn_pack({"s": game.route_length * 0.1, "offset": 40.0, "size": 4, "index": 0})
	await get_tree().create_timer(0.05).timeout
	_check(_enemy_total() - enemies_before == 5, "Отряд из 4 врагов в тумане превращается в 5 врагов")
	var fog_crates := int(game.crates_total)
	game.queue_free()
	GameState.abandon_run()
	await get_tree().process_frame
	await get_tree().process_frame

	# --- Ржавый дождь: больше бочек/ящиков и мощнее взрывы ---
	GameState.start_run("knight")
	GameState.start_location(0)
	GameState.weather_id = "rust_rain"
	game = load("res://scenes/game.tscn").instantiate()
	add_child(game)
	await get_tree().create_timer(0.7).timeout
	_check(absf(float(game.barrel_power_mult()) - 1.3) < 0.001, "«Ржавый дождь» усиливает взрывы бочек на 30%")
	_check(int(game.crates_total) > fog_crates, "«Ржавый дождь» добавляет ящики и бочки на маршрут (%d против %d)" % [int(game.crates_total), fog_crates])
	game.queue_free()
	GameState.abandon_run()
	await get_tree().process_frame
	await get_tree().process_frame

	# --- Кровавая луна: враги лечатся от урона героя ---
	GameState.start_run("knight")
	GameState.start_location(0)
	GameState.weather_id = "blood_moon"
	game = load("res://scenes/game.tscn").instantiate()
	add_child(game)
	await get_tree().create_timer(0.7).timeout
	var hero = game.player
	var brute: Node = game.spawn_enemy("brute", hero.global_position + Vector2(120, 0), {})
	await get_tree().create_timer(0.05).timeout
	brute.take_damage(40.0, false, Vector2.RIGHT)
	var brute_hp_before: float = float(brute.hp)
	hero.invuln = 0.0
	hero.take_damage(20.0)
	await get_tree().process_frame
	_check(float(brute.hp) > brute_hp_before + 1.0, "«Кровавая луна»: раненый враг рядом лечится от урона героя (%.1f → %.1f)" % [brute_hp_before, float(brute.hp)])
	game.queue_free()
	GameState.abandon_run()
	await get_tree().process_frame
	await get_tree().process_frame

	# --- Метка охотника: элитный охотник с наградой ---
	GameState.start_run("knight")
	GameState.start_location(0)
	GameState.weather_id = "hunter_mark"
	game = load("res://scenes/game.tscn").instantiate()
	add_child(game)
	await get_tree().create_timer(0.7).timeout
	var hunter = game._spawn_hunter()
	_check(hunter != null and bool(hunter.get("hunter")) and bool(hunter.get("bounty")), "«Метка охотника»: появляется элитный Клятвоносец-охотник с наградой")
	_check(game._spawn_hunter() == null, "Охотник появляется только один раз")
	# --- Эхо Хранителя: каждая атака повторяется дважды ---
	GameState.weather_id = "keeper_echo"
	var boss: Node = load("res://scenes/boss.tscn").instantiate()
	game.add_child(boss)
	boss.setup(DB.boss("colossus").duplicate(true), game)
	boss.intro_t = 999.0
	boss.attack_index = 0
	boss.echo_skip = false
	boss._do_next_attack()
	var idx_after_first: int = int(boss.attack_index)
	var skip_after_first: bool = bool(boss.echo_skip)
	boss._do_next_attack()
	_check(idx_after_first == 0 and skip_after_first and int(boss.attack_index) == 1 and not bool(boss.echo_skip), "«Эхо Хранителя»: атака повторяется, затем цикл идёт дальше")
	game.queue_free()
	GameState.abandon_run()
	await get_tree().process_frame
	await get_tree().process_frame


func _test_contracts() -> void:
	GameState.start_run("knight")
	GameState.start_location(0)
	_set_contract_for_test("clean_start")
	var game: Node = load("res://scenes/game.tscn").instantiate()
	add_child(game)
	await get_tree().create_timer(0.8).timeout
	var hero = game.player
	hero.max_hp = 9999.0
	hero.hp = 9999.0
	# Успех: 45 секунд без урона (ускоряем таймер локации).
	var gold_before := GameState.gold
	game.loc_time = 46.0
	await get_tree().create_timer(0.1).timeout
	_check(GameState.contract_done, "Контракт «Невредимый» выполняется через 45 секунд без урона")
	_check(GameState.gold > gold_before and GameState.stat("contracts") >= 1.0, "За выполненный контракт начисляются золото и статистика")
	# Провал: получить урон в первые 45 секунд.
	_set_contract_for_test("clean_start")
	game.loc_time = 1.0
	hero.invuln = 0.0
	hero.take_damage(8.0)
	await get_tree().create_timer(0.1).timeout
	_check(GameState.contract_failed, "Контракт «Невредимый» проваливается при уроне в первые 45 секунд")
	# --- Разрушитель: разбить все ящики и бочки ---
	_set_contract_for_test("destroyer")
	await get_tree().process_frame
	_check(int(game.crates_total) >= 10, "На маршруте достаточно ящиков и бочек для контракта «Разрушитель» (%d)" % int(game.crates_total))
	var crate_nodes := get_tree().get_nodes_in_group("crates").duplicate()
	for node in crate_nodes:
		if is_instance_valid(node):
			node.take_damage(999999.0)
	await get_tree().create_timer(0.25).timeout
	_check(int(game.crates_broken) >= int(game.crates_total) and GameState.contract_done, "Контракт «Разрушитель» выполняется после уничтожения всех ящиков и бочек (%d/%d)" % [int(game.crates_broken), int(game.crates_total)])
	# --- Аскеза: покупка в лавке проваливает контракт ---
	_set_contract_for_test("no_shop")
	GameState.add_gold(200.0)
	var bought: int = game.shop.buy_offer(0)
	await get_tree().create_timer(0.1).timeout
	_check(bought == 1 and GameState.contract_failed, "Контракт «Аскеза» проваливается при покупке в лавке")
	# --- Жажда риска: зачистка алтаря ---
	_set_contract_for_test("altar")
	game._reward_altar(hero.global_position)
	await get_tree().create_timer(0.1).timeout
	_check(GameState.contract_done, "Контракт «Жажда риска» выполняется после зачистки алтаря")
	# --- Скороход: победа над Хранителем быстрее 4:30 ---
	_set_contract_for_test("swift")
	game.loc_time = 100.0
	game._resolve_contract_victory()
	_check(GameState.contract_done, "Контракт «Скороход» выполняется при победе быстрее 4:30")
	_set_contract_for_test("swift")
	game.loc_time = 400.0
	game._resolve_contract_victory()
	_check(GameState.contract_failed, "Контракт «Скороход» проваливается при победе после 4:30")
	# --- Перед ареной незавершённый маршрутный контракт проваливается ---
	_set_contract_for_test("destroyer")
	game._finalize_contract_before_boss()
	_check(GameState.contract_failed, "Незавершённый маршрутный контракт проваливается перед ареной Хранителя")
	game.queue_free()
	GameState.abandon_run()
	await get_tree().process_frame
	await get_tree().process_frame


func _test_events() -> void:
	GameState.start_run("knight")
	GameState.start_location(0)
	GameState.event_id = "cursed_idol"
	var game: Node = load("res://scenes/game.tscn").instantiate()
	add_child(game)
	await get_tree().create_timer(0.8).timeout
	var hero = game.player
	hero.max_hp = 9999.0
	hero.hp = 9999.0
	var event_poi: Node = null
	for node in get_tree().get_nodes_in_group("pois"):
		if is_instance_valid(node) and str(node.get("kind")) == "event":
			event_poi = node
			break
	_check(event_poi != null, "На маршруте есть POI-событие")
	if event_poi == null:
		game.queue_free()
		GameState.abandon_run()
		return
	game.player.global_position = game.clamp_to_level(event_poi.global_position + Vector2(72, 34), 30.0)
	await get_tree().create_timer(0.15).timeout
	_check(str(event_poi.title_label.text).contains("ИДОЛ"), "У события своё название («Проклятый идол»)")
	var dmg_before := float(GameState.loc_bonuses.get("damage_pct", 0.0))
	var hp_bonus_before := float(GameState.loc_bonuses.get("max_hp", 0.0))
	var opened: bool = event_poi.can_interact() and event_poi.interact()
	await get_tree().process_frame
	_check(opened and bool(game.hud.get("_choice_open")), "Событие открывает окно выбора")
	_check((game.hud.get("_choice_options") as Array).size() == 3, "У события 3 варианта исхода")
	game.hud.call("_choose_choice", 0)
	await get_tree().process_frame
	_check(bool(event_poi.get("used")), "После выбора вариант события применяется, событие завершено")
	_check(absf(float(GameState.loc_bonuses.get("damage_pct", 0.0)) - dmg_before - 20.0) < 0.01, "«Принять силу» даёт +20% урона до конца локации")
	_check(absf(float(GameState.loc_bonuses.get("max_hp", 0.0)) - hp_bonus_before + 15.0) < 0.01, "«Принять силу» снижает макс. HP на 15 до конца локации")
	_check(GameState.stat("events") >= 1.0, "Пройденное событие учитывается в статистике")

	# Боевой исход: «Забытый склад» → взломать силой (волна с элитой).
	GameState.event_id = "forgotten_warehouse"
	event_poi.set("used", false)
	event_poi.set("active", false)
	await get_tree().process_frame
	_check(event_poi.can_interact() and event_poi.interact(), "Следующее событие тоже открывается")
	await get_tree().process_frame
	game.hud.call("_choose_choice", 1)
	await get_tree().create_timer(0.15).timeout
	var oid: int = event_poi.get_instance_id()
	_check(bool(event_poi.get("active")) and game.wave_events.has(oid), "Боевой исход события запускает волну врагов")
	var wave_count := 0
	for node in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(node) and int(node.get("altar_owner")) == oid and bool(node.get("alive")):
			wave_count += 1
	_check(wave_count >= 4, "Волна события включает элиту и врагов (%d)" % wave_count)
	for pass_i in 3:
		for node in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(node) and int(node.get("altar_owner")) == oid:
				node.take_damage(999999.0)
		await get_tree().create_timer(0.15).timeout
	await get_tree().create_timer(0.25).timeout
	_check(not game.wave_events.has(oid) and bool(event_poi.get("used")), "После зачистки волны боевое событие завершается и выдаёт награду")
	# Убираем осколков, оставшихся после волны, чтобы они не мешали проверке выбора.
	for node in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(node) and not node.is_in_group("boss"):
			node.queue_free()
	await get_tree().process_frame
	await _dismiss_levelups(game)
	# Недоступный вариант: помощь путнику при HP ≤ 25.
	hero.hp = 20.0
	hero.invuln = 5.0
	GameState.event_id = "wounded_traveler"
	event_poi.set("used", false)
	event_poi.set("active", false)
	await get_tree().process_frame
	event_poi.interact()
	await get_tree().process_frame
	var opts: Array = game.hud.get("_choice_options")
	_check(bool(game.hud.get("_choice_open")) and opts.size() == 3 and not bool(opts[0].get("enabled", true)), "При низком HP вариант «Перевязать раны» недоступен")
	game.hud.call("_close_choice")
	await get_tree().process_frame
	get_tree().paused = false
	game.queue_free()
	GameState.abandon_run()
	await get_tree().process_frame
	await get_tree().process_frame


func _test_relic_ui() -> void:
	GameState.start_run("knight")
	var ls: Node = load("res://scenes/location_select.tscn").instantiate()
	add_child(ls)
	await get_tree().process_frame
	_check(GameState.location_prepared and GameState.relic_choices.size() == 3, "Экран пути разыгрывает локацию и предлагает 3 реликвии")
	_check(GameState.relic_id == GameState.relic_choices[0], "На экране пути первая реликвия выбрана по умолчанию")
	var cond_label = ls.get("_cond_label")
	_check(cond_label != null and str(cond_label.text).contains("ПОГОДА") and str(cond_label.text).contains("КОНТРАКТ"), "Экран пути показывает погоду и контракт локации")
	var chosen := str(GameState.relic_choices[2])
	ls.call("_on_relic_pressed", chosen)
	await get_tree().process_frame
	_check(GameState.relic_id == chosen, "Кнопка реликвии на экране пути меняет выбор")
	var rl = ls.get("_relic_row")
	_check(rl != null and rl.get_child_count() == 3, "На экране пути три кнопки реликвий")
	ls.queue_free()
	await get_tree().process_frame
	GameState.abandon_run()
	await get_tree().process_frame


func _test_polish() -> void:
	print("-- Полировка: иконка КД, мини-карта, телеграфы, анимации, аура 2 фазы --")
	GameState.start_run("knight")
	GameState.start_location(0)
	var game: Node = load("res://scenes/game.tscn").instantiate()
	add_child(game)
	await get_tree().create_timer(0.8).timeout
	var hero = game.player
	var hud = game.hud

	# 1) Иконка умения с радиальным кулдауном.
	var icon = hud.get("_skill_icon")
	_check(icon != null and bool(icon.visible), "HUD создаёт иконку умения с радиальным кулдауном")
	hero.skill_cd = 4.0
	await get_tree().create_timer(0.1).timeout
	_check(not bool(icon.get("skill_ready")) and absf(float(icon.get("cd_left")) - float(hero.skill_cd)) < 0.35, "Иконка умения показывает оставшуюся перезарядку (%.1f с)" % float(icon.get("cd_left")))
	hero.skill_cd = 0.0
	hero.perfect_t = 2.0
	await get_tree().create_timer(0.1).timeout
	_check(bool(icon.get("skill_ready")) and bool(icon.get("perfect")), "Иконка умения становится готовой и подсвечивает идеальный рывок")
	hero.perfect_t = 0.0

	# 2) Мини-карта маршрута.
	var mm = hud.get("_minimap")
	_check(mm != null and bool(mm.visible) and mm.size.x >= 185.0 and mm.size.y >= 135.0, "В HUD есть мини-карта маршрута (%d×%d)" % [int(mm.size.x), int(mm.size.y)])
	_check(mm != null and mm.get("game") == game, "Мини-карта привязана к текущей локации")
	await get_tree().process_frame
	_check(mm != null and mm.is_inside_tree(), "Мини-карта отрисовывается без ошибок")

	# 3) Телеграфы: направленная дорожка, рунная печать, стиль мины.
	var lane = game.spawn_line_telegraph(hero.global_position, Vector2.RIGHT, 240.0, 46.0, 0.25, Color(1.0, 0.5, 0.3))
	_check(lane != null and absf(float(lane.get("length")) - 240.0) < 0.01 and get_tree().get_nodes_in_group("line_telegraphs").size() >= 1, "Направленный телеграф-дорожка создаётся")
	await get_tree().create_timer(0.55).timeout
	_check(not is_instance_valid(lane), "Телеграф-дорожка исчезает после броска")
	var sigil = game.spawn_cast_sigil(hero.global_position, 150.0, Color(0.8, 0.5, 1.0), 0.3, "cross", 4)
	_check(sigil != null and str(sigil.get("style")) == "cross" and get_tree().get_nodes_in_group("cast_sigils").size() >= 1, "Рунная печать атаки босса создаётся")
	var tel = game.spawn_telegraph(hero.global_position + Vector2(400, 0), 70.0, 0.0, 0.2, Color(1.0, 0.5, 0.2), "mine")
	_check(tel != null and str(tel.get("style")) == "mine", "Круглый телеграф поддерживает стиль мины")
	await get_tree().create_timer(0.35).timeout

	# 4) Процедурные анимации героя и врага.
	hero.aim_dir = Vector2.RIGHT
	hero.attack_cd = 0.0
	hero.force_attack = true
	hero._attack()
	hero.force_attack = false
	await get_tree().process_frame
	_check(float(hero.get("attack_anim")) > 0.0, "Анимация атаки героя запускается (выпад/отдача)")
	await get_tree().create_timer(0.3).timeout
	_check(float(hero.get("attack_anim")) <= 0.0, "Анимация атаки героя завершается")
	var dummy: Node = game.spawn_enemy("brute", hero.global_position + Vector2(220, 0), {})
	_check(float(dummy.get("spawn_pop_t")) > 0.0, "Враг появляется с анимацией-пружинкой")
	dummy._play_attack_anim(Vector2.LEFT, 12.0, 0.0, 0.05, 0.2)
	_check(float(dummy.get("anim_t")) > 0.0 and float(dummy.get("anim_push")) > 0.0, "У врага есть анимация выпада/отдачи")
	dummy.queue_free()
	await get_tree().process_frame

	# 5) Анимация появления панели паузы.
	hud.call("_open_pause")
	await get_tree().process_frame
	var pause_layer: Control = hud.get("_pause_layer")
	var pause_center: Control = null
	for child in pause_layer.get_children():
		if child is CenterContainer:
			pause_center = child
			break
	_check(pause_center != null and pause_center.has_meta("open_tween"), "Панель паузы появляется с анимацией")
	hud.call("_close_pause")
	await get_tree().process_frame

	# 6) Хранитель: зафиксированный рывок с телеграфом и аура второй фазы.
	var boss: Node = load("res://scenes/boss.tscn").instantiate()
	game.add_child(boss)
	boss.setup(DB.boss("colossus").duplicate(true), game)
	boss.intro_t = 999.0
	boss.global_position = hero.global_position + Vector2(120, 0)
	boss.attack_cd = 999.0
	var lanes_before := get_tree().get_nodes_in_group("line_telegraphs").size()
	boss._attack_charge()
	_check(float(boss.get("dash_windup")) > 0.0 and (boss.get("dash_aim") as Vector2).length() > 0.9, "Рывок Хранителя фиксирует направление и запускает замах")
	_check(get_tree().get_nodes_in_group("line_telegraphs").size() > lanes_before, "Рывок Хранителя показывает телеграф-дорожку")
	boss.phase = 1
	boss.take_damage(boss.max_hp)
	_check(boss.hp == boss.max_hp, "Появляющийся Хранитель защищён от урона")
	boss.intro_t = 0.0
	boss.hp = boss.max_hp * 0.56
	boss.take_damage(0.12 * boss.max_hp, false, Vector2.RIGHT)
	_check(int(boss.get("phase")) == 2, "На половине HP Хранитель переходит во вторую фазу")
	_check(boss._aura_color() != boss.color, "Вторая фаза включает багровую ауру Хранителя")
	boss._update_visual(Vector2.RIGHT)
	_check(bool(boss.alive) and float(boss.get("cast_anim_t")) > 0.0, "Переход во вторую фазу запускает анимацию «чтения» и ауру")
	game.queue_free()
	GameState.abandon_run()
	await get_tree().process_frame
	await get_tree().process_frame


func _count_fx_with_style(game: Node, style: String) -> int:
	var count := 0
	for child in game.fx_root.get_children():
		if is_instance_valid(child) and child.get("style") != null and str(child.get("style")) == style:
			count += 1
	return count


func _test_tower_and_minibosses() -> void:
	print("-- Четвёртая локация, уникальные мини-боссы и Архитектор --")
	_check(DB.LOCATIONS.size() == 4, "В игре четыре локации")
	var loc4: Dictionary = DB.location(3)
	_check(str(loc4.get("id", "")) == "oath_tower" and str(loc4.get("boss", "")) == "architect", "Четвёртая локация — Башня Обета с боссом Архитектором")
	_check(str(loc4.get("goal_type", "")) == "kills" and int(loc4.get("goal_value", 0)) == 36, "Цель врат Башни Обета — убить 36 служителей")
	_check(Audio.MUSIC.has("tower") and Audio.AMBIENT.has("tower") and ResourceLoader.exists("res://audio/music_tower.wav") and ResourceLoader.exists("res://audio/amb_tower.wav"), "У Башни Обета своя музыка и эмбиент")
	_check(ResourceLoader.exists(DB.boss("architect").get("sprite", "")), "Спрайт Архитектора существует")
	var mb_names := {}
	for loc in DB.LOCATIONS:
		var mb: Dictionary = DB.miniboss(str(loc.get("id", "")))
		mb_names[str(mb.get("name", ""))] = true
		_check(bool(mb.get("gatekeeper", false)) and ResourceLoader.exists(str(mb.get("sprite", ""))), "Мини-босс «%s» назначен локации %s" % [str(mb.get("name", "")), str(loc.get("name", ""))])
	_check(mb_names.size() == 4, "У четырёх локаций четыре разных мини-босса")

	GameState.start_run("knight")
	GameState.start_location(0)
	var game: Node = load("res://scenes/game.tscn").instantiate()
	add_child(game)
	await get_tree().create_timer(0.8).timeout
	var hero = game.player
	hero.max_hp = 9999.0
	hero.hp = 9999.0
	hero.invuln = 0.0

	# --- Мастер шестерён (Шахты): дистанционный мини-босс с минами ---
	var gear: Node = game.spawn_enemy("slime", hero.global_position + Vector2(330, 0), DB.miniboss("rust_mines").duplicate(true))
	_check(bool(gear.get("ranged")) and bool(gear.get("mortar")) and bool(gear.get("gatekeeper")), "Мастер шестерён — дистанционный мини-босс с минами")
	gear.set("mortar_cd", 0.0)
	await get_tree().create_timer(0.22).timeout
	_check(_count_fx_with_style(game, "mine") >= 1, "Мастер шестерён создаёт мину со стилем «прицел-крест»")
	gear.queue_free()
	await get_tree().process_frame

	# --- Палач обетов (Пустошь Обетов): гибридный ближний бой + веер ---
	var exec_enemy: Node = game.spawn_enemy("slime", hero.global_position + Vector2(300, 0), DB.miniboss("vow_waste").duplicate(true))
	_check(float(exec_enemy.get("hybrid_every")) > 0.0 and float(exec_enemy.get("slam_every")) > 0.0, "Палач обетов сочетает слэм и дистанционный веер")
	var proj_before := _count_projectiles(game, "enemy")
	exec_enemy.set("hybrid_cd", 0.0)
	await get_tree().create_timer(0.2).timeout
	_check(_count_projectiles(game, "enemy") >= proj_before + 3, "Палач обетов выпускает веер из трёх клинков на дистанции")
	exec_enemy.queue_free()
	await get_tree().process_frame

	# --- Хранитель порога (Башня Обета): кольцевой залп ---
	for node in get_tree().get_nodes_in_group("enemy_projectiles"):
		if is_instance_valid(node):
			node.queue_free()
	await get_tree().process_frame
	var warden: Node = game.spawn_enemy("slime", hero.global_position + Vector2(310, 0), DB.miniboss("oath_tower").duplicate(true))
	_check(int(warden.get("burst_count")) >= 8 and float(warden.get("burst_every")) > 0.0, "Хранитель порога вооружён кольцевым залпом")
	var proj_before_burst := _count_projectiles(game, "enemy")
	warden.set("burst_cd", 0.0)
	await get_tree().create_timer(0.2).timeout
	_check(_count_projectiles(game, "enemy") >= proj_before_burst + 8, "Хранитель порога даёт кольцевой залп из 8 снарядов")
	warden.queue_free()
	for node in get_tree().get_nodes_in_group("enemy_projectiles"):
		if is_instance_valid(node):
			node.queue_free()
	await get_tree().process_frame

	# --- Архитектор Обета: «Столбы обета» в первой и второй фазе ---
	var boss: Node = load("res://scenes/boss.tscn").instantiate()
	game.add_child(boss)
	boss.setup(DB.boss("architect").duplicate(true), game)
	boss.intro_t = 999.0
	boss.attack_cd = 999.0
	boss.global_position = hero.global_position + Vector2(170, 0)
	_check((boss._attack_list() as Array).has("pillars"), "В списке атак Архитектора есть «Столбы обета»")
	var boss_tel_before := _count_fx_with_style(game, "boss")
	boss._attack_pillars()
	await get_tree().create_timer(0.1).timeout
	var phase1_tel := _count_fx_with_style(game, "boss") - boss_tel_before
	_check(phase1_tel >= 6, "Архитектор создаёт 6 рунных столбов-телеграфов в первой фазе (создано: %d)" % phase1_tel)
	_check(get_tree().get_nodes_in_group("cast_sigils").size() >= 1, "Атака Архитектора сопровождается рунной печатью призыва")
	boss.phase = 2
	var before_phase2 := _count_fx_with_style(game, "boss")
	boss._attack_pillars()
	await get_tree().create_timer(0.1).timeout
	var phase2_tel := _count_fx_with_style(game, "boss") - before_phase2
	_check(phase2_tel >= 8, "Во второй фазе Архитектор создаёт 8 столбов обета (создано: %d)" % phase2_tel)
	game.queue_free()
	GameState.abandon_run()
	await get_tree().process_frame
	await get_tree().process_frame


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
		var barrel_damaged: bool = not is_instance_valid(barrel_victim)
		if not barrel_damaged:
			barrel_damaged = not bool(barrel_victim.alive) or float(barrel_victim.hp) < float(barrel_victim.max_hp)
		_check(barrel_damaged, "Взрыв бочки бьёт врагов вокруг")

	# Идём по маршруту: отряды, святилища, лагеря и привал срабатывают по мере продвижения.
	var probe := 0.04
	while probe <= 0.97:
		game.player.global_position = game.route_point_at(game.route_length * probe)
		await get_tree().create_timer(0.1).timeout
		probe += 0.03
	await _dismiss_levelups(game)
	_check(_enemy_total() > 8, "Отряды, стражи и охрана лагерей появляются по пути (врагов: %d)" % _enemy_total())
	_check(int(game._packs_triggered()) == int(game._total_packs()), "Все отряды маршрута сработали (%d / %d)" % [game._packs_triggered(), game._total_packs()])

	# Элитные модификаторы врагов (детерминированная проверка).
	var mod_pos: Vector2 = game.route_point_at(game.route_length * 0.97)
	var mod_enemy: Node = game.spawn_enemy("slime", mod_pos + Vector2(90, 50), {"elite_mod": "shield"})
	_check(str(mod_enemy.get("elite_mod")) == "shield" and float(mod_enemy.max_hp) > 24.0, "Элитный модификатор «Щитоносец» усиливает врага")

	# Мини-босс-стражник перед вратами.
	var keeper_alive := false
	for node in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(node) and bool(node.get("gatekeeper")) and bool(node.get("alive")):
			keeper_alive = true
			break
	_check(keeper_alive, "Перед вратами появился мини-босс Стражник врат")
	if keeper_alive:
		_check(not game._gate_unlocked(), "Живой Стражник врат не пускает к вратам")

	# Места интереса: обелиск (выбор дара), сундук, лагерь, развилка и алтарь риска.
	var obelisk: Node = null
	var chest: Node = null
	var camp_poi: Node = null
	var fork_poi: Node = null
	var altar_poi: Node = null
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
			"fork":
				if fork_poi == null:
					fork_poi = node
			"altar":
				if altar_poi == null:
					altar_poi = node
	_check(obelisk != null, "На маршруте есть обелиск")
	_check(chest != null, "На маршруте есть сундук")
	_check(camp_poi != null, "На маршруте есть лагерь с добычей")
	_check(fork_poi != null, "На маршруте есть развилка пути")
	_check(altar_poi != null, "На маршруте есть алтарь риска")
	if obelisk != null:
		game.player.global_position = game.clamp_to_level(obelisk.global_position + Vector2(72, 34), 30.0)
		await get_tree().create_timer(0.15).timeout
		var bonus_before := GameState.loc_bonuses.size()
		var opened_bless: bool = obelisk.can_interact() and obelisk.interact()
		await get_tree().process_frame
		_check(opened_bless and bool(game.hud.get("_choice_open")), "Обелиск открывает выбор даров")
		var bless_options: Array = game.hud.get("_choice_options")
		_check(bless_options.size() == 3, "Обелиск предлагает 3 благословения на выбор")
		game.hud.call("_choose_choice", 0)
		await get_tree().process_frame
		_check(bool(obelisk.get("used")) and GameState.blessings.size() == 1, "Выбранный дар принят, обелиск использован")
		_check(GameState.loc_bonuses.size() > bonus_before, "Дар обелиска даёт бонус до конца локации")
	if game.campfire != null and is_instance_valid(game.campfire):
		game.player.global_position = game.clamp_to_level(game.campfire.global_position + Vector2(46, 22), 30.0)
		await get_tree().create_timer(0.15).timeout
		var bonus_before_fire := _loc_bonus_sum()
		var opened_fire: bool = game.campfire.can_interact() and game.campfire.interact()
		await get_tree().process_frame
		_check(opened_fire and bool(game.hud.get("_choice_open")), "Костёр привала открывает выбор действия")
		var fire_options: Array = game.hud.get("_choice_options")
		_check(fire_options.size() == 3, "На привале 3 варианта: отдохнуть, заточить, помолиться")
		game.hud.call("_choose_choice", 2)
		await get_tree().process_frame
		_check(bool(game.campfire.get("used")) and absf(_loc_bonus_sum() - bonus_before_fire) > 0.001, "Молитва у костра даёт дар, костёр использован")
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
	if fork_poi != null:
		game.player.global_position = game.clamp_to_level(fork_poi.global_position + Vector2(70, 34), 30.0)
		await get_tree().create_timer(0.15).timeout
		var opened_fork: bool = fork_poi.can_interact() and fork_poi.interact()
		await get_tree().process_frame
		_check(opened_fork and bool(game.hud.get("_choice_open")), "Развилка пути предлагает выбор тропы")
		game.hud.call("_choose_choice", 1)
		await get_tree().process_frame
		_check(bool(fork_poi.get("used")), "Тихая тропа сразу даёт передышку")
	if altar_poi != null:
		GameState.add_gold(60.0)
		game.player.global_position = game.clamp_to_level(altar_poi.global_position + Vector2(70, 34), 30.0)
		await get_tree().create_timer(0.15).timeout
		var gold_before_altar: int = GameState.gold
		var altar_started: bool = altar_poi.can_interact() and altar_poi.interact()
		await get_tree().create_timer(0.25).timeout
		_check(altar_started and bool(altar_poi.get("active")) and GameState.gold == gold_before_altar - 20, "Алтарь риска берёт 20 золота и запускает волну")
		var wave_found := 0
		for node in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(node) and int(node.get("altar_owner")) == int(altar_poi.get_instance_id()) and bool(node.get("alive")):
				wave_found += 1
		_check(wave_found >= 5, "Волна алтаря риска появляется у алтаря (врагов: %d)" % wave_found)

	# Снимаем оставшихся врагов (слизни делятся на малых — проходим в несколько заходов).
	for pass_i in 3:
		for node in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(node) and not node.is_in_group("boss"):
				node.take_damage(999999.0)
		await get_tree().create_timer(0.2).timeout
	await get_tree().create_timer(0.5).timeout
	await _dismiss_levelups(game)

	if altar_poi != null and is_instance_valid(altar_poi):
		_check(bool(altar_poi.get("used")), "После зачистки волны алтарь риска выдаёт награду")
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
		# Walk through multiple bursts rather than bypassing the seal with one hit.
		for burst in 16:
			if game.boss_finished:
				break
			game.boss.seal.advance(6.0)
			game.boss.take_damage(game.boss.max_hp * .1)
			if burst == 0:
				_check(game.boss.hp > 0.0, "Печать выдерживает первый залп")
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

extends Node
## Юнит-тесты игровой логики: база контента, пепел памяти и состояние забега.
## Запуск: godot --headless --path . res://tests/test_runner.tscn

var checks := 0
var failures := 0
var tests_run := 0


func _ready() -> void:
	await get_tree().process_frame
	GameState.persist_enabled = false
	Meta.persist_enabled = false
	Records.persist_enabled = false
	Records.reset_memory()
	_run_all()
	print("")
	if failures == 0:
		print("TESTS OK: %d тестов, %d проверок" % [tests_run, checks])
	else:
		print("TESTS FAILED: %d тестов, %d неудачных проверок" % [tests_run, failures])
	get_tree().quit(0 if failures == 0 else 1)


func _run_all() -> void:
	_run("DB: фолбэк персонажа, врага и босса", test_db_content_fallbacks)
	_run("DB: ограничение индекса локации", test_db_location_clamp)
	_run("DB: масштабирование статов предмета по редкости", test_db_item_stats_scaling)
	_run("DB: ограничение редкости предмета", test_db_item_stats_clamped)
	_run("DB: русские формы множественного числа", test_db_plural_rules)
	_run("DB: название предмета по роду и редкости", test_db_item_name_gender)
	_run("DB: формат строки стата", test_db_stat_line_formats)
	_run("DB: фильтрация пула улучшений", test_db_random_upgrades_pool_filters)
	_run("Мета: цена улучшения по рангу", test_meta_cost_for)
	_run("Мета: покупка без достатка пепла", test_meta_buy_insufficient_ash)
	_run("Мета: покупка ранга и бонусы", test_meta_buy_applies_rank_and_bonuses)
	_run("Мета: начисление пепла", test_meta_earn_ignores_nonpositive)
	_run("Мета: санитизация загруженных рангов", test_meta_load_sanitizes_ranks)
	_run("Мета: сохранение, загрузка и очистка", test_meta_save_clear_roundtrip)
	_run("Забег: опыт и повышение уровня", test_game_state_xp_leveling)
	_run("Забег: золото и траты", test_game_state_gold_spend)
	_run("Забег: лимит инвентаря и компенсация", test_game_state_inventory_limit_bonus)
	_run("Забег: крафт двух предметов", test_game_state_craft_merges_commons)
	_run("Забег: правила предметов у персонажей", test_game_state_character_item_rules)
	_run("Забег: сохранение и загрузка", test_game_state_save_load_roundtrip)
	_run("Режимы и рекорды: ежедневный сид, бесконечность, итоги", test_records_and_modes)
	_run("Глубина билдов: сеты, реликвии, эволюции, погода, контракты, события", test_build_depth_content)


## ---------------------------------------------------------------------------
## Хелперы
## ---------------------------------------------------------------------------

func _run(label: String, method: Callable) -> void:
	tests_run += 1
	print("-- %d. %s --" % [tests_run, label])
	_reset_state()
	method.call()
	_reset_state()


func _reset_state() -> void:
	GameState.persist_enabled = false
	Meta.persist_enabled = false
	Records.persist_enabled = false
	GameState.next_run_mode = "normal"
	GameState.abandon_run()
	Meta.ash = 0
	Meta.ranks = {}
	GameState.recalc_stats()


func _ok(condition: bool, message: String) -> void:
	checks += 1
	if condition:
		print("  [ok] ", message)
	else:
		failures += 1
		print("  [FAIL] ", message)


func _eq(actual: Variant, expected: Variant, message: String) -> void:
	checks += 1
	if actual == expected:
		print("  [ok] ", message)
	else:
		failures += 1
		print("  [FAIL] %s: ожидалось %s, получено %s" % [message, str(expected), str(actual)])


func _approx(actual: float, expected: float, message: String, eps: float = 0.001) -> void:
	checks += 1
	if absf(actual - expected) <= eps:
		print("  [ok] ", message)
	else:
		failures += 1
		print("  [FAIL] %s: ожидалось %f, получено %f" % [message, expected, actual])


## ---------------------------------------------------------------------------
## 1-8. База контента
## ---------------------------------------------------------------------------

func test_db_content_fallbacks() -> void:
	_eq(DB.character("ghost").get("id"), "knight", "Неизвестный персонаж заменяется Стражем")
	_eq(DB.character("ranger").get("id"), "ranger", "Известный персонаж находится по id")
	_eq(DB.enemy("ghost").get("type"), "slime", "Неизвестный враг заменяется слизнем")
	_eq(DB.boss("ghost").get("name"), DB.BOSSES["colossus"]["name"], "Неизвестный босс заменяется Колоссом")


func test_db_location_clamp() -> void:
	_eq(DB.location(-3).get("id"), "ashen_wastes", "Отрицательный индекс даёт первую локацию")
	_eq(DB.location(1).get("id"), "rust_mines", "Индекс 1 даёт вторую локацию")
	_eq(DB.location(2).get("id"), "vow_waste", "Индекс 2 даёт третью локацию")
	_eq(DB.location(3).get("id"), "oath_tower", "Индекс 3 даёт Башню Обета")
	_eq(DB.location(99).get("id"), "oath_tower", "Слишком большой индекс даёт последнюю локацию — Башню Обета")


func test_db_item_stats_scaling() -> void:
	_approx(float(DB.item_stats("heart", 0)["max_hp"]), 16.0, "Обычное Сердце даёт 16 HP")
	_approx(float(DB.item_stats("heart", 1)["max_hp"]), 28.8, "Редкое Сердце даёт 28.8 HP")
	_approx(float(DB.item_stats("heart", 2)["max_hp"]), 48.0, "Эпическое Сердце даёт 48 HP")


func test_db_item_stats_clamped() -> void:
	_approx(float(DB.item_stats("fang", -1)["damage"]), 3.0, "Отрицательная редкость считается обычной")
	_approx(float(DB.item_stats("fang", 7)["damage"]), 13.8, "Слишком большая редкость считается легендарной")
	_approx(float(DB.item_stats("unknown", 0)["damage"]), 3.0, "Неизвестный предмет заменяется Клыком")


func test_db_plural_rules() -> void:
	_eq(DB.plural(1, "предмет", "предмета", "предметов"), "предмет", "1 предмет")
	_eq(DB.plural(2, "предмет", "предмета", "предметов"), "предмета", "2 предмета")
	_eq(DB.plural(4, "предмет", "предмета", "предметов"), "предмета", "4 предмета")
	_eq(DB.plural(5, "предмет", "предмета", "предметов"), "предметов", "5 предметов")
	_eq(DB.plural(11, "предмет", "предмета", "предметов"), "предметов", "11 предметов")
	_eq(DB.plural(21, "предмет", "предмета", "предметов"), "предмет", "21 предмет")
	_eq(DB.plural(104, "предмет", "предмета", "предметов"), "предмета", "104 предмета")
	_eq(DB.plural(-2, "предмет", "предмета", "предметов"), "предмета", "Отрицательное число склоняется по модулю")


func test_db_item_name_gender() -> void:
	_eq(DB.item_name("glove", 1), "Редкая Перчатка ярости", "Женский род и редкая редкость")
	_eq(DB.item_name("heart", 0), "Обычное Сердце голема", "Средний род и обычная редкость")
	_eq(DB.item_name("boots", 2), "Эпические Сапоги охотника", "Множественное число и эпическая редкость")
	_eq(DB.item_name("fang", 9), "Легендарный Клык", "Редкость названия ограничивается легендарной")
	_ok(DB.item_description("heart", 3).contains("Второе сердце"), "Легендарное описание содержит особый эффект")
	_ok(not DB.item_description("heart", 2).contains("Второе сердце"), "Обычное описание без легендарного эффекта")
	_eq(DB.item_icon_path("heart"), "res://art/item_heart.svg", "У предмета есть собственная иконка")


func test_db_stat_line_formats() -> void:
	_eq(DB.stat_line("crit", 0.05), "+5.0% крита", "Крит выводится в процентах")
	_eq(DB.stat_line("max_hp", 12.4), "+12 макс. HP", "HP выводится целым числом")
	_eq(DB.stat_line("multishot", 2.0), "+2 снарядов", "Снаряды выводятся целым числом")
	_eq(DB.stat_line("armor", 1.5), "+1.5 брони", "Броня выводится с одним знаком")
	_eq(DB.stat_line("loot_bonus", 0.35), "+35% шанса лута", "Шанс лута переводится в проценты")
	_eq(DB.stat_line("speed_pct", 6.0), "+6% скорости", "Скорость выводится в процентах")


func test_db_random_upgrades_pool_filters() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1337
	var melee_pool := DB.random_upgrades(rng, 99, true)
	var ranged_pool := DB.random_upgrades(rng, 99, false)
	_eq(melee_pool.size(), 15, "Ближний бой получает пул без дальнобойных улучшений")
	_eq(ranged_pool.size(), 15, "Стрелки получают пул без ближних улучшений")
	var melee_bad := 0
	for upg in melee_pool:
		if bool(upg.get("ranged_only", false)):
			melee_bad += 1
	_eq(melee_bad, 0, "В ближнем пуле нет ranged_only")
	var ranged_bad := 0
	for upg in ranged_pool:
		if bool(upg.get("melee_only", false)):
			ranged_bad += 1
	_eq(ranged_bad, 0, "В дальнем пуле нет melee_only")
	var seen := {}
	for upg in melee_pool:
		seen[str(upg["id"])] = true
	_eq(seen.size(), melee_pool.size(), "Пул не содержит повторов")
	_eq(DB.random_upgrades(rng, 3, false).size(), 3, "Запрос трёх улучшений возвращает три")


## ---------------------------------------------------------------------------
## 9-14. Пепел памяти
## ---------------------------------------------------------------------------

func test_meta_cost_for() -> void:
	_eq(Meta.cost_for("vitality"), 20, "Первый ранг стоит 20 пепла")
	_eq(Meta.cost_for("ghost"), -1, "Неизвестное улучшение не имеет цены")
	Meta.ranks = {"vitality": 3}
	_eq(Meta.cost_for("vitality"), 80, "Четвёртый ранг стоит 80 пепла")
	Meta.ranks = {"vitality": 5}
	_eq(Meta.cost_for("vitality"), -1, "Максимальный ранг не покупается")


func test_meta_buy_insufficient_ash() -> void:
	Meta.ash = 10
	_ok(not Meta.buy("vitality"), "Покупка без достатка пепла не проходит")
	_eq(Meta.ash, 10, "Пепел не списывается при отказе")
	_eq(Meta.get_rank("vitality"), 0, "Ранг не растёт при отказе")


func test_meta_buy_applies_rank_and_bonuses() -> void:
	Meta.ash = 100
	_ok(Meta.buy("vitality"), "Покупка первого ранга проходит")
	_eq(Meta.get_rank("vitality"), 1, "Ранг Живучести равен 1")
	_eq(Meta.ash, 80, "За покупку списано 20 пепла")
	_ok(Meta.buy("might"), "Покупка Мощи проходит")
	_eq(Meta.ash, 60, "За вторую покупку списано ещё 20 пепла")
	var bonus := Meta.bonuses()
	_approx(float(bonus.get("max_hp", 0.0)), 8.0, "Живучесть даёт +8 HP")
	_approx(float(bonus.get("damage_pct", 0.0)), 4.0, "Мощь даёт +4% урона")


func test_meta_earn_ignores_nonpositive() -> void:
	Meta.ash = 5
	Meta.earn(0)
	Meta.earn(-4)
	_eq(Meta.ash, 5, "Нулевое и отрицательное начисление игнорируются")
	Meta.earn(7)
	_eq(Meta.ash, 12, "Положительное начисление прибавляется")


func test_meta_load_sanitizes_ranks() -> void:
	var path := "user://test_meta_sanitize.cfg"
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "ash", -50)
	cfg.set_value("meta", "ranks", {"vitality": 99, "might": -3, "fortune": 4, "ghost": 2})
	_ok(cfg.save(path) == OK, "Тестовый файл пепла записан")
	_ok(Meta.load_data(path), "Файл пепла загружен")
	_eq(Meta.ash, 0, "Отрицательный пепел обнуляется")
	_eq(Meta.get_rank("vitality"), 5, "Ранг выше максимума обрезается")
	_eq(Meta.get_rank("might"), 0, "Отрицательный ранг обнуляется")
	_eq(Meta.get_rank("fortune"), 4, "Корректный ранг сохраняется")
	_ok(not Meta.ranks.has("ghost"), "Неизвестное улучшение отбрасывается")
	Meta.clear_data(path)


func test_meta_save_clear_roundtrip() -> void:
	var path := "user://test_meta_roundtrip.cfg"
	Meta.ash = 42
	Meta.ranks = {"vitality": 2, "fortune": 1}
	_ok(Meta.save_data(path), "Пепел сохранён в файл")
	_ok(FileAccess.file_exists(path), "Файл пепла существует")
	Meta.ash = 0
	Meta.ranks = {}
	_ok(Meta.load_data(path), "Пепел загружен из файла")
	_eq(Meta.ash, 42, "Пепел восстановлен")
	_eq(Meta.get_rank("vitality"), 2, "Ранг Живучести восстановлен")
	_eq(Meta.get_rank("fortune"), 1, "Ранг Удачи восстановлен")
	var bonus := Meta.bonuses()
	_approx(float(bonus.get("max_hp", 0.0)), 16.0, "Бонус Живучести пересчитан")
	_approx(float(bonus.get("gold_pct", 0.0)), 5.0, "Бонус Удачи пересчитан")
	Meta.clear_data(path)
	_ok(not FileAccess.file_exists(path), "Файл пепла удалён")
	Meta.clear_data(path)
	_ok(true, "Повторная очистка отсутствующего файла безопасна")


## ---------------------------------------------------------------------------
## 15-20. Состояние забега
## ---------------------------------------------------------------------------

func test_game_state_xp_leveling() -> void:
	GameState.start_run("knight")
	_eq(GameState.level, 1, "Забег начинается с первого уровня")
	_eq(GameState.xp_need(), 10, "Первый уровень требует 10 опыта")
	GameState.add_xp(10.0)
	_eq(GameState.level, 2, "Опыт повышает уровень")
	_eq(GameState.xp, 0, "Остаток опыта обнуляется")
	_eq(GameState.pending_levelups, 1, "Накоплен один выбор улучшения")
	_eq(GameState.total_xp, 10, "Суммарный опыт учтён")
	_eq(GameState.xp_need(), 18, "Второй уровень требует 18 опыта")
	GameState.add_xp(18.0)
	_eq(GameState.level, 3, "Второе повышение уровня срабатывает")
	GameState.add_xp(60.0)
	_eq(GameState.level, 5, "Один вызов опыта может поднять несколько уровней")
	_eq(GameState.xp, 0, "Опыт точно израсходован")
	_eq(GameState.pending_levelups, 4, "Все повышения уровня накоплены")
	_eq(GameState.total_xp, 88, "Суммарный опыт равен 88")
	GameState.add_xp(0.0)
	GameState.add_xp(-3.0)
	_eq(GameState.total_xp, 88, "Нулевой и отрицательный опыт игнорируются")


func test_game_state_gold_spend() -> void:
	GameState.start_run("knight")
	GameState.start_location(1)
	_eq(GameState.gold, 0, "Забег начинается без золота")
	GameState.add_gold(-5.0)
	_eq(GameState.gold, 0, "Отрицательное золото игнорируется")
	GameState.add_gold(50.4)
	_eq(GameState.gold, 50, "Дробное золото округляется")
	_eq(GameState.total_earned_gold, 50, "Заработанное золото учтено")
	_ok(not GameState.spend_gold(60), "Нельзя потратить больше, чем есть")
	_eq(GameState.gold, 50, "Неудачная трата не меняет баланс")
	_ok(GameState.spend_gold(50), "Точная трата проходит")
	_eq(GameState.gold, 0, "Баланс после траты равен нулю")
	_eq(GameState.total_earned_gold, 50, "Трата не уменьшает счётчик заработанного")


func test_game_state_inventory_limit_bonus() -> void:
	GameState.start_run("knight")
	GameState.start_location(1)
	_eq(GameState.add_item("fang", 7, "drop"), 1, "Предмет добавляется в инвентарь")
	_eq(int(GameState.items[0]["rarity"]), 3, "Редкость предмета ограничивается легендарной")
	for i in range(9):
		GameState.add_item("heart", 0, "drop")
	_eq(GameState.items.size(), 10, "Инвентарь заполнен до лимита")
	var gold_before := GameState.gold
	_eq(GameState.add_item("fang", 0, "drop"), 3, "Переполнение возвращает код компенсации")
	_eq(GameState.items.size(), 10, "Лимит инвентаря не превышается")
	_eq(GameState.gold, gold_before + 20, "За переполнение начисляется 20 золота")


func test_game_state_craft_merges_commons() -> void:
	GameState.start_run("knight")
	_eq(GameState.craft_item(), {}, "Без двух предметов одной редкости крафт недоступен")
	GameState.add_item("fang", 0, "drop")
	GameState.add_item("heart", 0, "drop")
	var result := GameState.craft_item()
	_ok(not result.is_empty(), "Крафт двух обычных предметов проходит")
	_eq(int(result.get("rarity", -1)), 1, "Крафт выдаёт редкий предмет")
	_eq(GameState.items.size(), 1, "Два предмета заменяются одним")
	_eq(int(GameState.items[0]["rarity"]), 1, "Оставшийся предмет редкий")
	_ok(not str(result.get("name", "")).is_empty(), "У результата крафта есть название")
	_eq(GameState.craft_item(), {}, "После крафта пары больше нет")


func test_game_state_character_item_rules() -> void:
	GameState.start_run("scavenger")
	_eq(GameState.add_item("fang", 0, "world"), 0, "Мародёр не берёт находки из мира")
	_eq(GameState.add_item("fang", 0, "shop"), 0, "Мародёр не берёт предметы из лавки")
	_eq(GameState.items.size(), 0, "У Мародёра инвентарь пуст")
	_eq(GameState.add_item("fang", 0, "drop"), 0, "Мародёр не получает предметы с врагов")
	_eq(GameState.items.size(), 0, "Дроп с врагов не попал в инвентарь Мародёра")
	_ok(not GameState.character_allows_enemy_drops(), "Дроп предметов с врагов отключён")
	_eq(GameState.add_item("fang", 0, "caravan"), 1, "Мародёр берёт товар из каравана")
	_eq(GameState.items.size(), 1, "Товар каравана попал в инвентарь Мародёра")
	_ok(not GameState.character_allows_shop(), "Мародёру закрыта лавка")
	_ok(not GameState.character_allows_world_loot(), "Мародёру закрыт мировой лут")

	GameState.start_run("ascetic")
	_eq(GameState.add_item("fang", 0, "drop"), 2, "Аскет обращает предмет в опыт")
	_eq(GameState.items.size(), 0, "У Аскета инвентарь пуст")
	_eq(GameState.level, 2, "Опыт за предмет повышает уровень Аскета")
	_ok(not GameState.character_allows_items(), "Аскету закрыты предметы")

	GameState.start_run("knight")
	_ok(GameState.character_allows_items(), "Стражу доступны предметы")
	_ok(GameState.character_allows_shop(), "Стражу доступна лавка")
	_ok(GameState.character_allows_world_loot(), "Стражу доступен мировой лут")
	GameState.items = [{"id": "fang", "rarity": 2}, {"id": "heart", "rarity": 2}]
	var legend := GameState.craft_item()
	_eq(int(legend.get("rarity", -1)), 3, "Два эпических предмета крафтятся в легендарный")
	GameState.gold = 0
	GameState.items = [{"id": "fang", "rarity": 3}]
	_eq(GameState.sell_item(0), 100, "Продажа легендарного предмета даёт 80 золота с бонусом локации")
	_eq(GameState.items.size(), 0, "Проданный предмет исчезает из инвентаря")
	GameState.items = [{"id": "fang", "rarity": 2}]
	_ok(not GameState.has_legendary("fang"), "Эпический предмет не даёт легендарного эффекта")
	GameState.items = [{"id": "fang", "rarity": 3}, {"id": "heart", "rarity": 3}]
	_ok(GameState.has_legendary("fang") and GameState.has_legendary("heart") and not GameState.has_legendary("eye"), "Легендарные предметы определяются по id и рангу")
	var base_pct := float(GameState.stats.get("damage_pct", 0.0))
	GameState.add_location_bonus("damage_pct", 12.0)
	_approx(float(GameState.stats.get("damage_pct", 0.0)), base_pct + 12.0, "Бонус обелиска усиливает статы локации")
	GameState.start_location(0)
	_approx(float(GameState.stats.get("damage_pct", 0.0)), base_pct, "Новая локация сбрасывает временные бонусы")
	var b1 := GameState.add_blessing("war", 0)
	var b2 := GameState.add_blessing("swift", 0)
	_ok(not b1.is_empty() and not b2.is_empty(), "Обелиск выдаёт благословение")
	_eq(GameState.blessings.size(), 2, "Оба благословения записаны")
	_ok(not (b2.get("duo", {}) as Dictionary).is_empty() and GameState.duos.has("war+swift"), "Война и Ветер складываются в дуо «Натиск»")
	_approx(float(GameState.stats.get("damage_pct", 0.0)), base_pct + 8.0 + 10.0, "Дуо «Натиск» добавляет бонусы к статам")
	GameState.items = [{"id": "fang", "rarity": 0}]
	var sharp := GameState.sharpen_item()
	_ok(not sharp.is_empty() and int(GameState.items[0]["rarity"]) == 1, "Заточка повышает ранг предмета на привале")
	GameState.items = [{"id": "fang", "rarity": 3}]
	_eq(GameState.sharpen_candidate(), -1, "Легендарный предмет больше не заточить")
	GameState.set_ascension(4)
	_ok(GameState.ascension_price_mult() > 1.0 and GameState.ascension_reroll_cost() > DB.REROLL_COST, "Договор сложности 4 удорожает лавку")
	GameState.set_ascension(0)


func test_game_state_save_load_roundtrip() -> void:
	var path := "user://test_run_unit.cfg"
	GameState.start_run("ranger")
	GameState.start_location(1)
	GameState.add_gold(70.0)
	GameState.add_item("heart", 1, "drop")
	var saved_level := GameState.level
	_ok(GameState.save_run(path), "Забег сохранён в файл")
	var peek := GameState.peek_run(path)
	_eq(peek.get("character_id"), "ranger", "peek_run возвращает персонажа")
	_eq(int(peek.get("gold", 0)), 70, "peek_run возвращает золото")
	_eq(int(peek.get("location_index", -1)), 1, "peek_run возвращает локацию")
	_ok(GameState.has_saved_run(path), "Сохранение обнаружено")

	GameState.start_run("knight")
	_ok(GameState.load_run(path), "Сохранение загружается")
	_eq(GameState.character_id, "ranger", "Персонаж восстановлен")
	_eq(GameState.level, saved_level, "Уровень восстановлен")
	_eq(GameState.gold, 70, "Золото восстановлено")
	_eq(GameState.items.size(), 1, "Инвентарь восстановлен")
	_eq(int(GameState.items[0]["rarity"]), 1, "Редкость предмета восстановлена")
	_eq(GameState.location_index, 1, "Локация восстановлена")
	_ok(GameState.run_active, "Загруженный забег активен")

	var bad_path := "user://test_run_bad.cfg"
	var bad := ConfigFile.new()
	bad.set_value("run", "version", 1)
	bad.set_value("run", "character_id", "ghost")
	bad.save(bad_path)
	_ok(not GameState.load_run(bad_path), "Сохранение с неизвестным персонажем отклоняется")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(bad_path))

	GameState.clear_saved_run(path)
	_ok(not GameState.has_saved_run(path), "Сохранение удаляется")


func test_records_and_modes() -> void:
	# Ежедневный забег: сид от даты, договор 0, детерминированный rng.
	_eq(GameState.daily_seed(), int(GameState.daily_date_string().replace("-", "")), "Сид дня строится из даты")
	GameState.next_run_mode = "daily"
	GameState.ascension = 3
	GameState.start_run("knight")
	_ok(GameState.daily_run, "Режим daily включает ежедневный забег")
	_eq(GameState.run_seed, GameState.daily_seed(), "Ежедневный забег получает сид дня")
	_eq(GameState.ascension, 0, "В ежедневном забеге договор фиксирован на 0")
	_eq(GameState.next_run_mode, "normal", "Режим сбрасывается после старта")
	var roll_a := GameState.rng.randi()
	GameState.next_run_mode = "daily"
	GameState.start_run("knight")
	_eq(GameState.rng.randi(), roll_a, "Одинаковый сид даёт одинаковые случайные числа")
	_ok(GameState.run_stats.has("gold") and GameState.run_stats.has("time"), "Статистика забега создаётся при старте")
	GameState.add_gold(50.0)
	_ok(GameState.stat("gold") >= 50.0, "Золото учитывается в статистике забега")
	GameState.start_run("knight")
	_ok(not GameState.daily_run and GameState.run_seed == 0, "Обычный забег идёт без фиксированного сида")

	# Бесконечный режим и статистика сохраняются в сохранении забега.
	GameState.start_location(0)
	GameState.endless_mode = true
	GameState.endless_cycle = 2
	GameState.endless_depth = 4
	GameState.note_stat("gifts", 3.0)
	var endless_path := "user://test_run_endless.cfg"
	_ok(GameState.save_run(endless_path), "Забег с бесконечностью сохраняется")
	GameState.start_run("ranger")
	_ok(GameState.load_run(endless_path), "Забег с бесконечностью загружается")
	_ok(GameState.endless_mode and GameState.endless_cycle == 2 and GameState.endless_depth == 4, "Параметры бесконечности восстановлены")
	_approx(GameState.stat("gifts"), 3.0, "Статистика забега восстановлена")
	GameState.clear_saved_run(endless_path)

	# Рекорды: обычный забег, ежедневный, бесконечность.
	Records.reset_memory()
	var summary := {"gold": 120, "kills": 30, "time": 95.0, "ascension": 2, "daily": false, "endless": false}
	var flags := Records.submit_run(summary, true)
	_ok(flags.size() >= 4, "Первая победа ставит несколько рекордов")
	_eq(int(Records.data.get("wins", 0)), 1, "Победа засчитана")
	_eq(int(Records.data.get("best_gold", 0)), 120, "Лучшее золото записано")
	_approx(float(Records.data.get("fastest_win", 0.0)), 95.0, "Быстрейшее прохождение записано")
	_eq(int(Records.data.get("highest_ascension_win", -1)), 2, "Договор победы записан")
	var flags2 := Records.submit_run({"gold": 80, "kills": 10, "time": 130.0, "ascension": 1}, true)
	_ok(flags2.is_empty() and int(Records.data.get("wins", 0)) == 2, "Слабый забег не перебивает рекорды, но считается победой")
	var daily_flags := Records.submit_run({"gold": 60, "kills": 12, "time": 70.0, "ascension": 0, "daily": true, "daily_date": "2026-12-19"}, true)
	_ok(daily_flags.size() >= 2 and int(Records.data.get("daily_wins", 0)) == 1, "Ежедневный забег ведёт отдельные рекорды дня")
	_ok(int(Records.data.get("daily_best_gold", 0)) == 60, "Рекорд дня по золоту записан")
	Records.submit_run({"gold": 40, "kills": 5, "time": 50.0, "ascension": 0, "daily": true, "daily_date": "2026-12-20"}, true)
	_eq(int(Records.data.get("daily_wins", 0)), 1, "Новый день сбрасывает рекорды дня")
	_ok(not Records.submit_endless(3).is_empty() and int(Records.data.get("best_endless", 0)) == 3, "Глубина бесконечности сохраняется как рекорд")
	_ok(Records.submit_endless(2).is_empty(), "Меньшая глубина не перебивает рекорд бесконечности")
	var rec_path := "user://test_records.cfg"
	_ok(Records.save_records(rec_path), "Рекорды сохраняются в файл")
	Records.reset_memory()
	_ok(Records.load_records(rec_path) and int(Records.data.get("best_gold", 0)) == 120, "Рекорды загружаются из файла")
	Records.clear_data(rec_path)
	_ok(not FileAccess.file_exists(rec_path), "Тестовый файл рекордов удалён")
	var full := GameState.build_summary(false)
	_ok(full.has("stats") and full.has("character_name") and full.has("endless"), "Сводка забега содержит статистику и режим")


func test_build_depth_content() -> void:
	# --- Контент: сеты, погода, контракты, реликвии, события ---
	_eq(DB.SET_ORDER.size(), 5, "Определено 5 сетов предметов")
	var covered := {}
	for set_id in DB.SET_ORDER:
		var cfg: Dictionary = DB.SETS[set_id]
		var items: Array = cfg.get("items", [])
		_eq(items.size(), 3, "Сет «%s» состоит из 3 предметов" % str(cfg.get("name", set_id)))
		var all_exist := true
		for item_id in items:
			if not DB.ITEMS.has(str(item_id)):
				all_exist = false
			covered[str(item_id)] = true
		_ok(all_exist and not (cfg.get("stats", {}) as Dictionary).is_empty(), "Сет «%s» ссылается на существующие предметы и даёт бонусы" % str(cfg.get("name", set_id)))
	_ok(covered.size() == DB.ITEMS.size(), "Все %d предметов входят хотя бы в один сет" % DB.ITEMS.size())
	_ok(DB.item_set_ids("charm").size() == 2, "Оберег входит в два сета (Удача и Стойкость)")
	_eq(DB.EVOLUTIONS.size(), DB.CHARACTER_ORDER.size(), "У каждого героя есть эволюция приёма")
	_eq(DB.WEATHER_ORDER.size(), 5, "Определено 5 погодных модификаторов")
	for wid in DB.WEATHER_ORDER:
		_ok(DB.WEATHERS.has(wid) and not str(DB.WEATHERS[wid].get("desc", "")).is_empty(), "Погода %s описана" % wid)
	_eq(DB.CONTRACT_ORDER.size(), 5, "Определено 5 контрактов локации")
	for cid in DB.CONTRACT_ORDER:
		var ccfg: Dictionary = DB.CONTRACTS.get(cid, {})
		_ok(int(ccfg.get("gold", 0)) > 0 and int(ccfg.get("ash", 0)) > 0, "Контракт %s даёт золото и пепел" % cid)
	_eq(DB.RELIC_ORDER.size(), 6, "Определено 6 стартовых реликвий")
	_eq(DB.LOCATIONS.size(), 4, "В игре четыре локации")
	var loc4: Dictionary = DB.location(3)
	_eq(str(loc4.get("id", "")), "oath_tower", "Четвёртая локация — Башня Обета")
	_eq(str(loc4.get("boss", "")), "architect", "Финальный босс Башни Обета — Архитектор")
	_ok(str(loc4.get("goal_type", "")) == "kills" and int(loc4.get("goal_value", 0)) == 36, "Цель врат Башни Обета — 36 убийств")
	var architect: Dictionary = DB.boss("architect")
	_ok((architect.get("attacks", []) as Array).has("pillars") and float(architect.get("hp", 0.0)) > 3500.0, "Архитектор — самый крепкий босс с атакой «Столбы обета»")
	_ok(ResourceLoader.exists(str(architect.get("sprite", ""))), "Спрайт Архитектора импортирован")
	var mb_names := {}
	for loc in DB.LOCATIONS:
		var mb: Dictionary = DB.miniboss(str(loc.get("id", "")))
		mb_names[str(mb.get("name", ""))] = true
		_ok(bool(mb.get("gatekeeper", false)) and ResourceLoader.exists(str(mb.get("sprite", ""))), "У локации %s свой мини-босс с импортированным спрайтом" % str(loc.get("id", "")))
	_eq(mb_names.size(), 4, "У четырёх локаций четыре разных мини-босса")
	_eq(DB.miniboss("rust_mines").get("name", ""), "Мастер шестерён", "Мини-босс Шахт — Мастер шестерён")
	_eq(DB.miniboss("vow_waste").get("name", ""), "Палач обетов", "Мини-босс Пустоши Обетов — Палач обетов")
	_eq(DB.miniboss("oath_tower").get("name", ""), "Хранитель порога", "Мини-босс Башни — Хранитель порога")
	_ok(Audio.MUSIC.has("tower") and Audio.AMBIENT.has("tower"), "У Башни Обета есть музыка и эмбиент")
	_ok(ResourceLoader.exists("res://audio/music_tower.wav") and ResourceLoader.exists("res://audio/amb_tower.wav"), "Аудио Башни Обета импортировано")
	_eq(DB.EVENT_ORDER.size(), 4, "Определено 4 события-выбора")
	for eid in DB.EVENT_ORDER:
		var ev: Dictionary = DB.EVENTS.get(eid, {})
		var opts: Array = ev.get("options", [])
		var opts_ok := opts.size() >= 2 and opts.size() <= 4
		for opt in opts:
			if not (opt is Dictionary) or str(opt.get("action", "")) == "" or str(opt.get("title", "")) == "":
				opts_ok = false
		_ok(opts_ok, "Событие %s содержит 2–4 корректных варианта выбора" % eid)
		_ok(not bool((DB.LOCATIONS[0].get("pois", []) as Array).filter(func(p): return str(p.get("kind", "")) == "event").is_empty()), "В первой локации есть POI-событие")
		break

	# --- Сет-бонусы: 2 предмета не активируют сет, 3-й включает ---
	GameState.start_run("knight")
	GameState.start_location(0)
	GameState.items = [{"id": "fang", "rarity": 0}, {"id": "amulet", "rarity": 0}]
	GameState.recalc_stats()
	var blood_before_ok := GameState.active_sets().is_empty()
	var ls_two := float(GameState.stats.get("lifesteal", 0.0))
	var dp_two := float(GameState.stats.get("damage_pct", 0.0))
	GameState.items.append({"id": "fang2", "rarity": 0})
	GameState.recalc_stats()
	_ok(blood_before_ok and GameState.active_sets().has("blood"), "Третий предмет темы «Кровь» активирует сет «Кровавый пир»")
	_approx(float(GameState.stats.get("lifesteal", 0.0)) - ls_two, 2.0, "Сет «Кровавый пир» даёт +2 вампиризма")
	_approx(float(GameState.stats.get("damage_pct", 0.0)) - dp_two, 17.0, "Сет «Кровавый пир» даёт +10% урона (и +7% от третьего предмета)")
	var progress := GameState.set_progress()
	var blood_entry := {}
	for entry in progress:
		if str(entry.get("id", "")) == "blood":
			blood_entry = entry
	_ok(int(blood_entry.get("count", 0)) == 3 and bool(blood_entry.get("active", false)), "Прогресс сета показывает 3/3 и активность")

	# «Тропа охоты» повышает множитель крита; Оберег сразу собирает два сета.
	GameState.items = [{"id": "eye", "rarity": 0}, {"id": "glove", "rarity": 0}, {"id": "prism", "rarity": 0}]
	GameState.recalc_stats()
	_ok(GameState.active_sets().has("hunt"), "Сет «Тропа охоты» активируется")
	_approx(float(GameState.stats.get("crit_mult", 0.0)), 2.1, "Сет «Тропа охоты» повышает множитель крита до 2.1")
	GameState.items = [
		{"id": "charm", "rarity": 0}, {"id": "shell", "rarity": 0}, {"id": "heart", "rarity": 0},
		{"id": "idol", "rarity": 0}, {"id": "crystal", "rarity": 0},
	]
	GameState.recalc_stats()
	var sets_multi := GameState.active_sets()
	_ok(sets_multi.has("fortitude") and sets_multi.has("luck"), "Оберег одновременно собирает сеты «Нерушимая стена» и «Улыбка судьбы»")

	# --- Реликвии: 3 варианта, выбор применяет статы, неверный id отклоняется ---
	GameState.start_run("ranger")
	GameState.start_location(0)
	_eq(GameState.relic_choices.size(), 3, "На локацию предлагаются 3 стартовые реликвии")
	_eq(GameState.relic_id, "", "До выбора реликвия не активна")
	var distinct_relics := {}
	for rid in GameState.relic_choices:
		distinct_relics[rid] = true
	_eq(distinct_relics.size(), 3, "Все предложенные реликвии различны")
	_ok(not GameState.select_relic("not_a_relic"), "Нельзя выбрать реликвию не из предложенных")
	var chosen_relic := str(GameState.relic_choices[1])
	var stats_before_relic := GameState.stats.duplicate(true)
	_ok(GameState.select_relic(chosen_relic) and GameState.relic_id == chosen_relic, "Реликвия выбирается из предложенных")
	var changed_stats := 0
	for key in stats_before_relic.keys():
		if key != "loot_chance" and absf(float(stats_before_relic[key]) - float(GameState.stats.get(key, 0.0))) > 0.0001:
			changed_stats += 1
	_ok(changed_stats >= 1 and not GameState.relic_stats().is_empty(), "Выбранная реликвия меняет характеристики героя")

	# --- Эволюции: условия для обычных героев и Аскета ---
	GameState.start_run("knight")
	GameState.start_location(0)
	GameState.items = [{"id": "fang", "rarity": 3}, {"id": "heart", "rarity": 3}]
	GameState.recalc_stats()
	_ok(not GameState.has_evolution(), "Без побеждённого Стражника врат эволюция не активна")
	GameState.note_stat("gatekeepers", 1.0)
	_ok(GameState.has_evolution(), "2 легендарных предмета + Стражник врат открывают эволюцию Стража")
	_ok(GameState.evolution_progress_text().contains("Клинок-вихрь"), "Текст прогресса называет эволюцию Стража")
	GameState.items = [{"id": "fang", "rarity": 3}, {"id": "heart", "rarity": 2}]
	GameState.recalc_stats()
	_ok(not GameState.has_evolution(), "Одного легендарного предмета недостаточно для эволюции")
	GameState.start_run("ascetic")
	GameState.start_location(0)
	GameState.note_stat("gatekeepers", 1.0)
	GameState.note_stat("gifts", 2.0)
	_ok(not GameState.has_evolution(), "Аскету двух даров для эволюции недостаточно")
	GameState.note_stat("gifts", 1.0)
	_ok(GameState.has_evolution(), "Аскету 3 дара обелисков + Стражник врат открывают «Цепную молнию»")

	# --- Ежедневный забег: погода/контракт/событие/реликвии одинаковы при одном сиде ---
	GameState.next_run_mode = "daily"
	GameState.start_run("knight")
	GameState.start_location(1)
	var daily_w := GameState.weather_id
	var daily_c := GameState.contract_id
	var daily_e := GameState.event_id
	var daily_r := GameState.relic_choices.duplicate()
	_ok(DB.WEATHERS.has(daily_w) and DB.CONTRACTS.has(daily_c) and DB.EVENTS.has(daily_e), "Для локации разыграны погода, контракт и событие")
	GameState.next_run_mode = "daily"
	GameState.start_run("knight")
	GameState.start_location(1)
	_ok(GameState.weather_id == daily_w and GameState.contract_id == daily_c and GameState.event_id == daily_e, "Ежедневный забег повторяет погоду, контракт и событие")
	_eq(GameState.relic_choices, daily_r, "Ежедневный забег повторяет набор реликвий")

	# --- Сохранение/загрузка новых полей локации ---
	var path := "user://test_run_depth.cfg"
	GameState.start_run("ranger")
	GameState.start_location(2)
	GameState.add_gold(100.0)
	var gold_before_contract := GameState.gold
	var ash_before_contract := Meta.ash
	_ok(GameState.complete_contract(), "Контракт выполняется и выдаёт награду")
	_eq(GameState.gold, gold_before_contract + int(GameState.contract_cfg().get("gold", 0)), "За контракт начисляется золото")
	_eq(Meta.ash, ash_before_contract + int(GameState.contract_cfg().get("ash", 0)), "За контракт начисляется пепел")
	_approx(GameState.stat("contracts"), 1.0, "Выполненный контракт учитывается в статистике")
	_ok(not GameState.complete_contract(), "Повторно выполнить контракт нельзя")
	GameState.select_relic(GameState.relic_choices[2])
	GameState.note_stat("events", 2.0)
	var saved_weather := GameState.weather_id
	var saved_contract := GameState.contract_id
	var saved_event := GameState.event_id
	var saved_relic := GameState.relic_id
	var saved_relics := GameState.relic_choices.duplicate()
	_ok(GameState.save_run(path), "Забег с модификаторами локации сохраняется")
	GameState.start_run("knight")
	_ok(GameState.load_run(path), "Забег с модификаторами локации загружается")
	_ok(GameState.weather_id == saved_weather and GameState.contract_id == saved_contract and GameState.event_id == saved_event, "Погода, контракт и событие восстановлены")
	_ok(GameState.relic_id == saved_relic and GameState.relic_choices == saved_relics and GameState.contract_done, "Реликвия, выбор и статус контракта восстановлены")
	_ok(GameState.location_prepared, "Подготовленность локации восстановлена")
	_approx(GameState.stat("events"), 2.0, "Статистика событий восстановлена")
	GameState.clear_saved_run(path)
	_eq(DB.format_clock(270.0), "4:30", "Формат времени контракта: 4:30")

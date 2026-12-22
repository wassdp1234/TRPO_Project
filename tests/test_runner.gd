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
	Achievements.persist_enabled = false
	Achievements.reset_memory()
	_run_all()
	print("")
	if failures == 0:
		print("TESTS OK: %d тестов, %d проверок" % [tests_run, checks])
	else:
		print("TESTS FAILED: %d тестов, %d неудачных проверок" % [tests_run, failures])
	get_tree().quit(0 if failures == 0 else 1)


func _run_all() -> void:
	_run("Баланс забега", test_run_balance)
	_run("Печать и добыча", test_seal_and_loot)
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
	_run("Мета-прогрессия: наследия, слоты, неделя, достижения", test_meta_progression_block)
	_run("DB: целостность контента, спрайтов, аудио и ссылок", test_db_content_integrity)
	_run("Кодекс: бумажные модели героев и противников", test_codex_paper_models)
	_run("DB: цены, цвета и легендарные эффекты предметов", test_db_item_prices_and_legendary_effects)
	_run("DB: благословения обелисков и дуо-синергии", test_db_blessings_and_duos)
	_run("Рекорды: формат времени и правила дневного/недельного режимов", test_records_format_and_mode_rules)
	_run("Забег: модификаторы локации для золота, опыта и HP", test_game_state_location_stat_modifiers)
	_run("Забег: повторы даров, неизвестные темы и однократность дуо", test_game_state_blessings_duplicates_and_duo_once)
	_run("Забег: приоритет заточки предметов", test_game_state_sharpen_priority)
	_run("Забег: уровни договора сложности и множители", test_game_state_ascension_scaling)
	_run("Забег: сохранение легендарного ранга и очистка повреждённой загрузки", test_game_state_save_keeps_legendary_and_sanitizes_load)
	_run("Достижения: границы порогов, прогресс и победа в бесконечности", test_achievements_progress_and_boundaries)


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
	Achievements.persist_enabled = false
	GameState.next_run_mode = "normal"
	GameState.set_active_slot(1)
	GameState.abandon_run()
	Meta.ash = 0
	Meta.ranks = {}
	Meta.unlocks = {}
	Meta.active_slot = 1
	Records.reset_memory()
	Achievements.reset_memory()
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
	_eq(GameState.sell_item(0), 100, "Продажа легендарного предмета даёт 100 золота (80 × 1.25 бонус Кладбища)")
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
	_eq(DB.CHARACTER_ORDER.size(), 5, "Определено 5 героев")
	var bell_cfg: Dictionary = DB.character("bellringer")
	var bell_weapon: Dictionary = bell_cfg.get("weapon", {})
	var bell_skill: Dictionary = bell_cfg.get("skill", {})
	_ok(str(bell_weapon.get("attack_kind", "")) == "bell" and int(bell_weapon.get("chain", 0)) >= 1, "Звонарь бьёт цепным звоном со взрывом")
	_ok(str(bell_skill.get("kind", "")) == "bell" and float(bell_skill.get("heal", 0.0)) > 0.0, "Умение Звонаря «Погребальный набат» бьёт по площади и лечит")
	_ok(DB.EVOLUTIONS.has("bellringer") and str(DB.EVOLUTIONS["bellringer"].get("name", "")) == "Погребальный набат", "У Звонаря есть эволюция приёма «Погребальный набат»")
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
	for loc in DB.LOCATIONS:
		_ok(not (loc.get("pois", []) as Array).filter(func(p): return str(p.get("kind", "")) == "event").is_empty(), "В локации %s есть POI-событие" % str(loc.get("id", "")))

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


func test_meta_progression_block() -> void:
	# --- Наследие пепла: разблокировки за пепел ---
	Meta.reset_memory()
	GameState.start_run("knight")
	var base_pool := GameState.relic_pool()
	_ok(base_pool.size() == DB.RELIC_ORDER.size() and not base_pool.has("ember"), "Стартовый пул реликвий содержит только 6 базовых")
	_eq(Meta.unlock_cost("relic_ember"), 60, "Наследие «Тлеющая искра» стоит 60 пепла")
	Meta.ash = 50
	_ok(not Meta.buy_unlock("relic_ember"), "Наследие не покупается без достатка пепла")
	_eq(Meta.ash, 50, "Пепел не списан при отказе")
	Meta.ash = 200
	_ok(Meta.buy_unlock("relic_ember") and Meta.has_unlock("relic_ember"), "Наследие открывается за пепел")
	_eq(Meta.ash, 140, "Стоимость наследия списана")
	_ok(Meta.is_relic_unlocked("ember") and not Meta.is_relic_unlocked("aegis"), "Открытая реликвия доступна, закрытая — нет")
	_ok(Meta.unlocked_relic_ids().has("ember") and not Meta.unlocked_relic_ids().has("aegis"), "unlocked_relic_ids возвращает только открытые")
	_eq(Meta.unlock_cost("relic_ember"), -1, "Повторно наследие не покупается")
	GameState.start_run("knight")
	_ok(GameState.relic_pool().has("ember") and GameState.relic_pool().size() == DB.RELIC_ORDER.size() + 1, "Открытая реликвия входит в пул обычного забега")
	GameState.next_run_mode = "daily"
	GameState.start_run("knight")
	_ok(not GameState.relic_pool().has("ember") and GameState.relic_pool().size() == DB.RELIC_ORDER.size(), "В ежедневном забеге пул реликвий только базовый")
	GameState.next_run_mode = "weekly"
	GameState.start_run(GameState.weekly_character_id())
	_ok(not GameState.relic_pool().has("ember"), "В еженедельном челлендже пул реликвий только базовый")

	# --- Слоты сохранений ---
	_ok(GameState.slot_path(1) == GameState.SAVE_PATH and GameState.slot_path(2) != GameState.slot_path(1) and GameState.slot_path(3) != GameState.slot_path(2), "Три слота сохранений имеют разные пути")
	_eq(GameState.slot_path(99), GameState.slot_path(3), "Номер слота ограничивается тремя")
	GameState.set_active_slot(2)
	_eq(GameState.run_save_path(), GameState.slot_path(2), "Активный слот определяет путь сохранения")
	Meta.active_slot = 1
	var meta_path := "user://test_meta_unlocks.cfg"
	Meta.ash = 77
	Meta.unlocks = {"relic_ember": true}
	Meta.active_slot = 2
	_ok(Meta.save_data(meta_path), "Пепел, наследия и слот сохраняются")
	Meta.reset_memory()
	_ok(Meta.load_data(meta_path) and Meta.ash == 77 and Meta.has_unlock("relic_ember") and Meta.active_slot == 2, "Наследия и активный слот загружаются")
	_ok(not Meta.has_unlock("relic_fate"), "Неоткрытые наследия не восстанавливаются")
	var meta_rt := ConfigFile.new()
	meta_rt.load(meta_path)
	meta_rt.set_value("meta", "unlocks", {"relic_ember": true, "ghost_unlock": true})
	meta_rt.save(meta_path)
	Meta.load_data(meta_path)
	_ok(Meta.has_unlock("relic_ember") and not Meta.unlocks.has("ghost_unlock"), "Неизвестные наследия отбрасываются при загрузке")
	Meta.clear_data(meta_path)
	_ok(not FileAccess.file_exists(meta_path), "Тестовый файл мета-прогресса удалён")

	# --- Еженедельный челлендж ---
	_eq(GameState.iso_week_key({"year": 2026, "month": 1, "day": 1}), "2026-W01", "ISO-неделя для 1 января 2026 — W01")
	_eq(GameState.iso_week_key({"year": 2025, "month": 12, "day": 29}), "2026-W01", "ISO-неделя для 29 декабря 2025 — 2026-W01")
	_eq(GameState.iso_week_key({"year": 2026, "month": 12, "day": 31}), "2026-W53", "ISO-неделя для 31 декабря 2026 — W53")
	var wkey := GameState.current_weekly_key()
	_ok(wkey.length() == 8 and wkey.contains("-W"), "Текущая ISO-неделя имеет формат ГГГГ-Www")
	_eq(GameState.weekly_seed(), int(wkey.replace("-W", "")), "Сид недели строится из ISO-недели")
	_ok(DB.CHARACTER_ORDER.has(GameState.weekly_character_id()), "Герой недели выбран из пяти персонажей")
	GameState.next_run_mode = "weekly"
	GameState.start_run(GameState.weekly_character_id())
	_ok(GameState.weekly_run and GameState.weekly_key == wkey and GameState.run_seed == GameState.weekly_seed(), "Еженедельный челлендж стартует с сидом и ключом недели")
	_eq(GameState.character_id, GameState.weekly_character_id(), "В еженедельном челлендже фиксированный герой")
	_eq(GameState.ascension, 0, "В еженедельном челлендже договор 0")
	_ok(not GameState.daily_run and GameState.next_run_mode == "normal", "Режим weekly не смешивается с daily и сбрасывается после старта")
	var wsummary := GameState.build_summary(false)
	_ok(bool(wsummary.get("weekly", false)) and str(wsummary.get("weekly_key", "")) == wkey, "Сводка забега содержит признаки недели")
	GameState.start_location(0)
	GameState.select_relic(GameState.relic_choices[0])
	var weekly_path := "user://test_run_weekly.cfg"
	_ok(GameState.save_run(weekly_path), "Недельный забег сохраняется")
	GameState.start_run("knight")
	_ok(GameState.load_run(weekly_path) and GameState.weekly_run and GameState.weekly_key == wkey, "Недельный забег загружается с флагом недели")
	GameState.clear_saved_run(weekly_path)

	# --- Рекорды недели ---
	Records.reset_memory()
	Records.submit_run({"gold": 75, "kills": 12, "time": 90.0, "ascension": 0, "weekly": true, "weekly_key": "2026-W02"}, true)
	_eq(int(Records.data.get("weekly_wins", 0)), 1, "Победа в челлендже недели учитывается отдельно")
	_eq(int(Records.data.get("weekly_best_gold", 0)), 75, "Рекорд недели по золоту записан")
	_approx(float(Records.data.get("weekly_fastest", 0.0)), 90.0, "Лучшее время недели записано")
	_eq(int(Records.data.get("wins", 0)), 0, "Победа в челлендже не смешивается с обычными победами")
	Records.submit_run({"gold": 50, "kills": 5, "time": 60.0, "weekly": true, "weekly_key": "2026-W03"}, true)
	_eq(int(Records.data.get("weekly_wins", 0)), 1, "Новая неделя сбрасывает рекорды челленджа")
	_eq(int(Records.data.get("weekly_best_gold", 0)), 50, "Золото новой недели записано отдельно")

	# --- Достижения и награды ---
	Achievements.reset_memory()
	Meta.ash = 0
	_eq(Achievements.LIST.size(), 14, "В списке достижений 14 записей")
	_eq(Achievements.unlocked_count(), 0, "У нового охотника нет открытых достижений")
	for i in 100:
		Achievements.event_kill(i % 5 == 0)
	_ok(Achievements.is_unlocked("kills_100"), "100 убийств открывают достижение «Пепельный жнец»")
	_ok(Achievements.is_unlocked("elites_15"), "Элитные убийства открывают «Охоту на элиту» (элит: %d)" % Achievements.get_stat("elites"))
	_ok(not Achievements.is_unlocked("altars_10"), "Непройденные условия не открывают достижение")
	_ok(not Achievements.is_claimed("kills_100") and Achievements.unclaimed_count() >= 2, "Награда ждёт получения")
	var ash_before := Meta.ash
	_eq(Achievements.claim("kills_100"), 30, "Получение награды возвращает 30 пепла")
	_eq(Meta.ash, ash_before + 30, "Пепел за достижение начислен")
	_eq(Achievements.claim("kills_100"), 0, "Повторно награда не выдаётся")
	Achievements.event_evolution()
	Achievements.event_evolution()
	_ok(Achievements.is_unlocked("evolution_any"), "Эволюция приёма открывает «Новую форму»")
	for i in 10:
		Achievements.event_perfect_dodge()
	_ok(Achievements.is_unlocked("perfect_10"), "10 идеальных рывков открывают «Танец с пеплом»")
	for i in 10:
		Achievements.event_altar()
	_ok(Achievements.is_unlocked("altars_10"), "10 алтарей открывают «Жажду риска»")
	for i in 5:
		Achievements.event_story()
	_ok(Achievements.is_unlocked("events_5"), "5 событий открывают «Странника дорог»")
	for i in 5:
		Achievements.event_contract()
	_ok(Achievements.is_unlocked("contracts_5"), "5 контрактов открывают «Исполнителя обетов»")
	Achievements.event_endless(10)
	_ok(Achievements.is_unlocked("endless_10"), "10-я глубина открывает «В бесконечность»")
	Achievements.event_run({"character": "knight", "gold": 320, "ascension": 5, "stats": {"items_bought": 0.0}, "daily": false, "weekly": false, "endless": false}, true)
	_ok(Achievements.is_unlocked("first_win") and Achievements.is_unlocked("no_shop_win") and Achievements.is_unlocked("ascension_5") and Achievements.is_unlocked("rich_300"), "Победа без покупок на договоре 5 с 300+ золота открывает четыре достижения")
	_eq(Achievements.get_stat("runs_knight"), 1, "Статистика забегов по герою ведётся")
	Achievements.event_run({"character": "ranger", "gold": 10, "stats": {"items_bought": 2.0}, "daily": true, "daily_date": "2026-12-19", "endless": false}, true)
	_ok(Achievements.is_unlocked("daily_win") and not Achievements.is_claimed("daily_win"), "Победа в ежедневном забеге открывает «Героя дня»")
	Achievements.event_run({"character": "ascetic", "gold": 10, "weekly": true, "weekly_key": "2026-W02", "endless": false, "stats": {}}, true)
	_ok(Achievements.is_unlocked("weekly_win"), "Победа в челлендже недели открывает «Волю недели»")
	var ach_path := "user://test_achievements.cfg"
	_ok(Achievements.save_data(ach_path), "Достижения сохраняются в файл")
	var unclaimed_before := Achievements.unclaimed_count()
	Achievements.reset_memory()
	_ok(Achievements.load_data(ach_path) and Achievements.is_unlocked("kills_100") and Achievements.is_claimed("kills_100") and Achievements.unclaimed_count() == unclaimed_before, "Достижения и статистика загружаются из файла")
	Meta.ash = 0
	var claimed_total := Achievements.claim_all()
	_ok(claimed_total > 0 and Meta.ash == claimed_total and Achievements.unclaimed_count() == 0, "«Забрать всё» начисляет пепел за все открытые достижения")
	Achievements.clear_data(ach_path)
	_ok(not FileAccess.file_exists(ach_path), "Тестовый файл достижений удалён")

func test_run_balance() -> void:
	const CurveRules := preload("res://scripts/run_balance.gd")
	_approx(CurveRules.power(0,0,0),1.0,"Начальная группа без усиления")
	_eq(CurveRules.reinforcements(0,89),0,"У первой группы нет подкрепления")
	_eq(CurveRules.reinforcements(0,90),1,"Первый порог")
	_eq(CurveRules.reinforcements(3,180),3,"Второй порог и поздняя локация")
	_approx(CurveRules.power(3,1,240),CurveRules.power(3,1,900),"Усиление ограничено")
	var base := DB.boss("architect")
	var hp := float(base.hp)
	var hard := CurveRules.guardian(base,3,200)
	_ok(hard.hp > hp and hard.cycle < base.cycle,"Поздний босс чаще атакует")
	_approx(base.hp,hp,"Исходный босс не меняется")
	GameState.start_run("knight")
	GameState.add_xp(2500)
	_ok(GameState.level < 25 and GameState.level > 16,"При 2500 опыта рост уровня замедляется")
	GameState.start_run("ascetic")
	var gift := {"stats":{"damage":3.0}}
	var values := GameState.upgrade_values(gift)
	_approx(values.damage,4.5,"Бонус мага учитывается в карточке")
	GameState.apply_upgrade(gift)
	_approx(GameState.bonuses.damage,values.damage,"Показанный бонус совпадает с полученным")
	_approx(gift.stats.damage,3,"Исходная карточка не меняется")

func test_seal_and_loot() -> void:
	var seal := preload("res://scripts/guardian_seal.gd").new()
	var first := seal.absorb(200,1000)
	_ok(first > 80 and first < 90, "Печать пропускает часть урона сверх запаса")
	var following := seal.absorb(40,1000)
	_ok(following > 0 and following < 4, "Последующие стрелы делят один запас")
	seal.open()
	_approx(seal.absorb(40,1000),40,"Контратака наносит полный урон")
	seal.advance(2)
	_eq(seal.exposed,0.0,"Уязвимость не копится между окнами")
	seal.advance(60)
	_approx(seal.absorb(200,1000),first,"После передышки запас восстанавливается")
	GameState.start_run("knight")
	GameState.start_location(0)
	var base := float(GameState.stats.loot_chance)
	_approx(base,.018,"Шанс предмета с обычного врага")
	GameState.start_location(1)
	_approx(GameState.stats.loot_chance,base*1.35,"Шахты усиливают шанс относительно базового")


func test_db_content_integrity() -> void:
	for cid in DB.CHARACTER_ORDER:
		var ch: Dictionary = DB.CHARACTERS.get(cid, {})
		_ok(not ch.is_empty() and str(ch.get("id", "")) == cid, "Персонаж %s описан и имеет совпадающий id" % cid)
		_ok(ResourceLoader.exists(str(ch.get("sprite", ""))), "Спрайт персонажа %s импортирован" % cid)
		_ok(not (ch.get("weapon", {}) as Dictionary).is_empty() and not (ch.get("skill", {}) as Dictionary).is_empty(), "У персонажа %s есть оружие и умение" % cid)
		_ok(not DB.evolution(cid).is_empty(), "У персонажа %s описана эволюция приёма" % cid)
	for bid in DB.BOSSES:
		var boss_cfg: Dictionary = DB.BOSSES[bid]
		_ok(float(boss_cfg.get("hp", 0.0)) > 0.0 and float(boss_cfg.get("cycle", 0.0)) > 0.0 and not (boss_cfg.get("attacks", []) as Array).is_empty(), "Босс %s имеет HP, цикл атак и список атак" % bid)
		_ok(ResourceLoader.exists(str(boss_cfg.get("sprite", ""))), "Спрайт босса %s импортирован" % bid)
		for summon_type in boss_cfg.get("summon_types", []):
			_ok(DB.ENEMIES.has(str(summon_type)), "Босс %s призывает существующего врага %s" % [bid, str(summon_type)])
	for type_id in DB.ENEMIES:
		var enemy_cfg: Dictionary = DB.ENEMIES[type_id]
		_ok(str(enemy_cfg.get("type", "")) == type_id and float(enemy_cfg.get("hp", 0.0)) > 0.0 and ResourceLoader.exists(str(enemy_cfg.get("sprite", ""))), "Враг %s описан и его спрайт импортирован" % type_id)
	var poi_kinds := ["obelisk", "fork", "chest", "camp", "altar", "spring", "event"]
	for loc in DB.LOCATIONS:
		var loc_id := str(loc.get("id", ""))
		_ok(DB.BOSSES.has(str(loc.get("boss", ""))), "У локации %s существует босс" % loc_id)
		_ok(Audio.MUSIC.has(str(loc.get("music", ""))), "У локации %s есть трек в Audio.MUSIC" % loc_id)
		_ok(ResourceLoader.exists(str(DB.miniboss(loc_id).get("sprite", ""))) and bool(DB.miniboss(loc_id).get("gatekeeper", false)), "Мини-босс врат локации %s готов" % loc_id)
		for entry in loc.get("enemy_pool", []):
			_ok(DB.ENEMIES.has(str(entry.get("type", ""))), "Пул врагов локации %s ссылается на существующего врага %s" % [loc_id, str(entry.get("type", ""))])
		for poi in loc.get("pois", []):
			_ok(poi_kinds.has(str(poi.get("kind", ""))), "POI локации %s имеет известный тип %s" % [loc_id, str(poi.get("kind", ""))])
	for item_id in DB.ITEMS:
		var item_cfg: Dictionary = DB.ITEMS[item_id]
		_ok(DB.RARITY_FORMS.has(str(item_cfg.get("gender", ""))), "Предмет %s имеет корректный род" % item_id)
		_ok(not (item_cfg.get("stats", {}) as Dictionary).is_empty() and not DB.legendary_effect(item_id).is_empty(), "У предмета %s есть статы и легендарный эффект" % item_id)
		_ok(ResourceLoader.exists(DB.item_icon_path(item_id)), "Иконка предмета %s импортирована" % item_id)
	for rid in DB.RELIC_UNLOCK_ORDER:
		_ok(DB.RELICS.has(rid) and not DB.RELIC_ORDER.has(rid), "Наследуемая реликвия %s существует и не входит в базовый пул" % rid)
	_ok(DB.RELIC_ORDER.size() == 6 and DB.RELIC_UNLOCK_ORDER.size() == 4, "Базовых реликвий 6, наследуемых 4")
	_ok(DB.RARITY_NAMES.size() == DB.RARITY_MULT.size() and DB.RARITY_NAMES.size() == DB.RARITY_PRICE.size() and DB.RARITY_NAMES.size() == DB.RARITY_SELL.size(), "Таблицы редкостей согласованы по размеру")


func test_codex_paper_models() -> void:
	const FOE_REGIONS := preload("res://scripts/paper_foe_atlas.gd").REGIONS
	for design in ["slime", "slimelet", "runner", "skeleton", "bomber", "brute", "shaman", "bulwark", "mortar", "elite", "gear", "executioner", "warden", "enemy_elite", "colossus", "engine", "keeper", "architect"]:
		_ok(FOE_REGIONS.has(design), "В атласе PaperFoe есть детали модели «%s»" % design)
	var codex: Node = load("res://scenes/codex.tscn").instantiate()
	add_child(codex)
	var hero_models := get_tree().get_nodes_in_group("codex_hero_model")
	var heroes_ok := hero_models.size() == DB.CHARACTER_ORDER.size()
	for model in hero_models:
		if not (model is TextureRect) or not (model.texture is ViewportTexture) or not DB.CHARACTERS.has(str(model.get_meta("model_id", ""))):
			heroes_ok = false
	_ok(heroes_ok, "Вкладка персонажей собирает бумажные модели всех %d героев через PaperRig" % DB.CHARACTER_ORDER.size())
	for bid in DB.BOSSES:
		var design := str(codex.call("_foe_design", str(DB.BOSSES[bid].get("sprite", ""))))
		_ok(FOE_REGIONS.has(design), "Босс %s в кодексе рисуется моделью PaperFoe «%s»" % [bid, design])
	codex.call("_select_tab", "enemies")
	var enemy_models := get_tree().get_nodes_in_group("codex_foe_model")
	var enemy_ids := {}
	var enemies_ok := enemy_models.size() == 14
	for model in enemy_models:
		if not (model is TextureRect) or not (model.texture is ViewportTexture):
			enemies_ok = false
		enemy_ids[str(model.get_meta("model_id", ""))] = true
	_ok(enemies_ok and enemy_ids.has("slime") and enemy_ids.has("elite") and enemy_ids.has("gear") and enemy_ids.has("executioner") and enemy_ids.has("warden") and enemy_ids.has("enemy_elite"), "Вкладка врагов показывает 10 бумажных врагов и 4 уникальных мини-боссов")
	codex.call("_select_tab", "bosses")
	var boss_models := get_tree().get_nodes_in_group("codex_foe_model")
	var boss_ids := {}
	var bosses_ok := boss_models.size() == DB.BOSSES.size()
	for model in boss_models:
		if not (model is TextureRect) or not (model.texture is ViewportTexture):
			bosses_ok = false
		boss_ids[str(model.get_meta("model_id", ""))] = true
	_ok(bosses_ok and boss_ids.has("colossus") and boss_ids.has("engine") and boss_ids.has("keeper") and boss_ids.has("architect"), "Вкладка боссов показывает бумажные модели всех %d Хранителей" % DB.BOSSES.size())
	remove_child(codex)
	codex.free()


func test_db_item_prices_and_legendary_effects() -> void:
	_eq(DB.item_price(-5), 30, "Отрицательная редкость цены считается обычной")
	_eq(DB.item_price(0), 30, "Обычный предмет стоит 30")
	_eq(DB.item_price(1), 55, "Редкий предмет стоит 55")
	_eq(DB.item_price(2), 90, "Эпический предмет стоит 90")
	_eq(DB.item_price(3), 150, "Легендарный предмет стоит 150")
	_eq(DB.item_price(99), 150, "Слишком высокая редкость цены ограничивается легендарной")
	_eq(DB.item_sell_price(-2), 12, "Отрицательная редкость продажи считается обычной")
	_eq(DB.item_sell_price(0), 12, "Обычный предмет продаётся за 12")
	_eq(DB.item_sell_price(1), 25, "Редкий предмет продаётся за 25")
	_eq(DB.item_sell_price(2), 45, "Эпический предмет продаётся за 45")
	_eq(DB.item_sell_price(3), 80, "Легендарный предмет продаётся за 80")
	_eq(DB.item_sell_price(99), 80, "Слишком высокая редкость продажи ограничивается легендарной")
	var base_color: Color = DB.ITEMS["fang"]["color"]
	var epic_expected := base_color.lerp(DB.RARITY_COLORS[2], 0.35)
	_ok(DB.item_color("fang", 2).is_equal_approx(epic_expected), "Цвет предмета смешивается с цветом редкости")
	_ok(DB.item_color("fang", 99).is_equal_approx(DB.item_color("fang", 3)), "Цвет редкости ограничивается легендарным")
	_ok(DB.item_color("fang", -4).is_equal_approx(DB.item_color("fang", 0)), "Цвет редкости ограничивается обычным")
	_eq(DB.legendary_effect("heart").get("name", ""), "Второе сердце", "Легендарный эффект Сердца найден")
	_ok(DB.item_description("fang", 3).contains("Кровопийца"), "Легендарное описание содержит имя эффекта")
	_ok(not DB.item_description("fang", 2).contains("Кровопийца"), "Эпическое описание не содержит легендарный эффект")
	_eq(DB.item("ghost").get("id"), "fang", "Неизвестный предмет заменяется Клыком")
	_eq(DB.item_icon_path("ghost"), "res://art/pickup_item.svg", "Неизвестный предмет получает запасную иконку")


func test_db_blessings_and_duos() -> void:
	_eq(DB.BLESSING_ORDER.size(), 5, "Определено 5 тем благословений")
	for theme in DB.BLESSING_ORDER:
		var cfg: Dictionary = DB.BLESSINGS.get(theme, {})
		var values: Array = cfg.get("values", [])
		_ok(not cfg.is_empty() and values.size() == 3, "Благословение %s имеет три ранга" % theme)
		var base_stat := DB.blessing_stat(theme, 0)
		_eq(DB.blessing_stat(theme, -3), base_stat, "Отрицательная редкость дара считается обычной")
		_eq(DB.blessing_stat(theme, 9), DB.blessing_stat(theme, 2), "Слишком высокая редкость дара считается эпической")
		_ok(base_stat.size() == 1 and is_equal_approx(float(base_stat.get(str(cfg.get("stat", "")), 0.0)), float(values[0])), "Характеристика дара %s соответствует обычному рангу" % theme)
		_ok(not DB.blessing_stat_text(theme, 1).is_empty(), "Текст дара %s формируется" % theme)
	_eq(DB.blessing_stat("ghost", 0), {}, "Неизвестная тема дара возвращает пустые статы")
	_eq(DB.blessing_stat_text("war", 0), "+8% урона", "Текст Войны обычного ранга")
	_eq(DB.blessing_stat_text("focus", 0), "+3.5% крита", "Точность переводит крит в проценты")
	_eq(DB.blessing_stat_text("vigor", 0), "+14 макс. HP", "Стойкость выводит целое HP")
	_eq(DB.blessing_stat_text("blood", 0), "+0.8 вампиризма", "Кровь выводит вампиризм с одним знаком")
	_eq(DB.duo_id("ghost", "war"), "war+ghost", "Неизвестная тема не ломает сортировку duo_id")
	_eq(DB.duo_id("swift", "war"), DB.duo_id("war", "swift"), "duo_id не зависит от порядка тем")
	var pairs := 0
	for i in DB.BLESSING_ORDER.size():
		for j in range(i + 1, DB.BLESSING_ORDER.size()):
			var a := str(DB.BLESSING_ORDER[i])
			var b := str(DB.BLESSING_ORDER[j])
			var pair_id: String = DB.duo_id(a, b)
			pairs += 1
			_ok(DB.DUOS.has(pair_id) and not str(DB.DUOS.get(pair_id, {}).get("desc", "")).is_empty(), "Дуо для пары %s+%s описано" % [a, b])
			_ok(not (DB.DUOS.get(pair_id, {}).get("stats", {}) as Dictionary).is_empty(), "Дуо %s даёт бонусы к статам" % pair_id)
	_eq(pairs, 10, "Пять тем образуют 10 уникальных пар")
	_eq(DB.DUOS.size(), 10, "В таблице ровно 10 дуо-синергий")


func test_records_format_and_mode_rules() -> void:
	_eq(Records.format_time(-5.0), "00:00", "Отрицательное время форматируется как 00:00")
	_eq(Records.format_time(0.0), "00:00", "Нулевое время форматируется как 00:00")
	_eq(Records.format_time(59.6), "01:00", "Секунды округляются при форматировании")
	_eq(Records.format_time(95.0), "01:35", "Время 95 секунд — 01:35")
	_eq(Records.format_time(3599.4), "59:59", "Полный час без округления — 59:59")
	Records.reset_memory()
	var loss_flags := Records.submit_run({"gold": 30, "kills": 5, "time": 25.0, "ascension": 0, "daily": true, "daily_date": "2026-12-21"}, false)
	_ok(loss_flags.has("Лучшее золото: 30") and loss_flags.has("Рекорд дня по золоту: 30"), "Поражение в ежедневном забеге обновляет рекорд золота")
	_eq(int(Records.data.get("daily_wins", -1)), 0, "Поражение не увеличивает победы дня")
	_eq(int(Records.data.get("wins", -1)), 0, "Ежедневный забег не смешивается с обычными победами")
	_approx(float(Records.data.get("daily_fastest", -1.0)), 0.0, "Поражение не записывает время победы дня")
	var win_flags := Records.submit_run({"gold": 20, "kills": 2, "time": 50.0, "ascension": 0, "daily": true, "daily_date": "2026-12-21"}, true)
	_ok(win_flags.has("Лучшее время дня: 00:50"), "Победа дня записывает лучшее время")
	_eq(int(Records.data.get("daily_wins", 0)), 1, "Победа дня увеличивает счётчик побед дня")
	_approx(float(Records.data.get("daily_fastest", 0.0)), 50.0, "Время победы дня сохранено")
	_eq(int(Records.data.get("wins", -1)), 0, "Победа дня не увеличивает обычные победы")
	Records.reset_memory()
	var weekly_loss := Records.submit_run({"gold": 45, "kills": 3, "time": 20.0, "weekly": true, "weekly_key": "2026-W51"}, false)
	_eq(int(Records.data.get("weekly_best_gold", 0)), 45, "Недельный рекорд золота пишется и при поражении")
	_eq(int(Records.data.get("weekly_wins", -1)), 0, "Поражение не увеличивает победы недели")
	_eq(str(Records.data.get("weekly_key", "")), "2026-W51", "Ключ недели сохранён")
	_ok(not weekly_loss.has("Лучшее время недели: 00:20"), "Поражение не ставит рекорд времени недели")
	Records.submit_run({"gold": 10, "kills": 1, "time": 40.0, "weekly": true, "weekly_key": "2026-W51"}, true)
	_eq(int(Records.data.get("weekly_wins", 0)), 1, "Победа в недельном челлендже считается отдельно")
	_approx(float(Records.data.get("weekly_fastest", 0.0)), 40.0, "Время победы недели записано")
	_eq(int(Records.data.get("wins", -1)), 0, "Недельная победа не смешивается с обычными победами")


func test_game_state_location_stat_modifiers() -> void:
	GameState.start_run("knight")
	GameState.start_location(0)
	_approx(float(GameState.stats.get("max_hp", 0.0)), 145.0, "Рыцарь на старте имеет 145 максимального HP")
	_approx(float(GameState.stats.get("gold_mult", 0.0)), 1.25, "Кладбище усиливает золото на 25%")
	GameState.add_gold(100.0)
	_eq(GameState.gold, 125, "Множитель золота Кладбища применяется к начислению")
	_eq(GameState.total_earned_gold, 125, "Заработанное золото учитывает множитель")
	GameState.start_location(1)
	_approx(float(GameState.stats.get("max_hp", 0.0)), 123.0, "Ржавые шахты снижают максимальное HP на 15%")
	_ok(not is_equal_approx(float(GameState.stats.get("max_hp", 0.0)), 145.0), "Модификатор шахт действительно меняет HP")
	GameState.start_location(2)
	_approx(float(GameState.stats.get("xp_mult", 0.0)), 1.3, "Пустошь Обетов усиливает опыт на 30%")
	GameState.add_xp(100.0)
	_eq(GameState.total_xp, 130, "Множитель опыта применяется к начислению")
	_eq(GameState.level, 6, "130 опыта с множителем поднимают Рыцаря до 6 уровня")
	_eq(GameState.pending_levelups, 5, "Пять повышений уровня накоплены")
	GameState.start_location(3)
	_approx(float(GameState.stats.get("xp_mult", 0.0)), 1.45, "Башня Обета усиливает опыт на 45%")


func test_game_state_blessings_duplicates_and_duo_once() -> void:
	GameState.start_run("knight")
	GameState.start_location(0)
	var base_damage := float(GameState.stats.get("damage_pct", 0.0))
	var base_crit := float(GameState.stats.get("crit", 0.0))
	_ok(GameState.add_blessing("ghost", 0).is_empty(), "Неизвестная тема дара отклоняется")
	_eq(GameState.blessings.size(), 0, "Неизвестный дар не попадает в список")
	_approx(GameState.stat("gifts"), 0.0, "Неизвестный дар не учитывается в статистике")
	_ok(not GameState.add_blessing("war", 0).is_empty(), "Первый дар Войны выдаётся")
	var second := GameState.add_blessing("war", 0)
	_ok((second.get("duo", {}) as Dictionary).is_empty(), "Повтор темы не создаёт дуо с самой собой")
	_eq(GameState.blessings.size(), 2, "Оба дара Войны записаны")
	_eq(GameState.duos.size(), 0, "Дуо после повтора темы не появилось")
	_approx(float(GameState.stats.get("damage_pct", 0.0)), base_damage + 16.0, "Два дара Войны складывают по +8% урона")
	_approx(GameState.stat("gifts"), 2.0, "Каждый дар учитывается в статистике")
	var third := GameState.add_blessing("focus", 2)
	_eq(str((third.get("duo", {}) as Dictionary).get("id", "")), "war+focus", "Война и Точность образуют дуо «Казнь»")
	_eq(GameState.duos.size(), 1, "Дуо «Казнь» записано один раз")
	_approx(float(GameState.stats.get("damage_pct", 0.0)), base_damage + 24.0, "Эпическая Точность с дуо добавляют +8% урона")
	_approx(float(GameState.stats.get("crit", 0.0)), base_crit + 0.085 + 0.05, "Эпическая Точность и дуо добавляют крит")
	_approx(GameState.stat("duos"), 1.0, "Сработавшее дуо учитывается в статистике")
	var fourth := GameState.add_blessing("war", 0)
	_ok((fourth.get("duo", {}) as Dictionary).is_empty(), "Уже открытое дуо не срабатывает повторно")
	_eq(GameState.duos.size(), 1, "Повторное дуо не дублируется")
	_approx(float(GameState.stats.get("damage_pct", 0.0)), base_damage + 32.0, "Новый дар Войны добавляет только свой бонус")
	_approx(GameState.stat("gifts"), 4.0, "Все четыре дара учтены")


func test_game_state_sharpen_priority() -> void:
	GameState.start_run("knight")
	GameState.items = [
		{"id": "fang", "rarity": 0},
		{"id": "heart", "rarity": 1},
		{"id": "glove", "rarity": 2},
		{"id": "eye", "rarity": 3},
	]
	GameState.recalc_stats()
	_eq(GameState.sharpen_candidate(), 2, "Заточка выбирает самый редкий улучшаемый предмет — эпическую перчатку")
	var sharp := GameState.sharpen_item()
	_ok(not sharp.is_empty(), "Заточка эпического предмета проходит")
	_eq(int(sharp.get("rarity", -1)), 3, "Результат заточки имеет легендарный ранг")
	_eq(str(sharp.get("name", "")), "Легендарная Перчатка ярости", "Название результата согласовано по роду")
	_eq(int(GameState.items[2].get("rarity", -1)), 3, "Ранг перчатки повышен до легендарного")
	_eq(GameState.items.size(), 4, "Заточка не меняет число предметов")
	_eq(GameState.sharpen_candidate(), 1, "Следующей выбирается редкая Сердце голема")
	var second := GameState.sharpen_item()
	_eq(int(second.get("rarity", -1)), 2, "Второе сердечко становится эпическим")
	_eq(int(GameState.items[1].get("rarity", -1)), 2, "Ранг сердца повышен до эпического")
	GameState.items = [{"id": "fang", "rarity": 3}, {"id": "heart", "rarity": 3}]
	GameState.recalc_stats()
	_eq(GameState.sharpen_candidate(), -1, "Легендарные предметы больше не затачиваются")
	_eq(GameState.sharpen_item(), {}, "Без кандидатов заточка возвращает пустую запись")


func test_game_state_ascension_scaling() -> void:
	GameState.start_run("knight")
	_eq(GameState.ascension_level(), 0, "Забег начинается с нулевым договором")
	_approx(GameState.ascension_price_mult(), 1.0, "На договоре 0 цены базовые")
	_eq(GameState.ascension_reroll_cost(), DB.REROLL_COST, "На договоре 0 обновление базовое")
	_approx(GameState.ascension_reward_mult(), 1.0, "На договоре 0 награда базовая")
	GameState.set_ascension(3)
	_eq(GameState.ascension, 3, "Договор 3 устанавливается")
	_approx(GameState.ascension_price_mult(), 1.0, "До договора 4 цены не растут")
	_eq(GameState.ascension_reroll_cost(), DB.REROLL_COST, "До договора 4 обновление не дорожает")
	_approx(GameState.ascension_reward_mult(), 1.9, "Договор 3 даёт +90% награды")
	GameState.set_ascension(4)
	_approx(GameState.ascension_price_mult(), 1.25, "Договор 4 повышает цены на 25%")
	_eq(GameState.ascension_reroll_cost(), DB.REROLL_COST + 4, "Договор 4 удорожает обновление на 4")
	_approx(GameState.ascension_reward_mult(), 2.2, "Договор 4 даёт +120% награды")
	GameState.set_ascension(99)
	_eq(GameState.ascension, DB.ASCENSION_MAX, "Договор ограничивается максимумом")
	_approx(GameState.ascension_reward_mult(), 2.5, "Договор 5 даёт +150% награды")
	GameState.set_ascension(-7)
	_eq(GameState.ascension, 0, "Отрицательный договор сбрасывается в 0")
	GameState.set_ascension(5)
	_eq(int(GameState.build_summary(false).get("ascension", -1)), 5, "Сводка забега содержит уровень договора")


func test_game_state_save_keeps_legendary_and_sanitizes_load() -> void:
	var path := "user://test_run_legendary.cfg"
	GameState.start_run("knight")
	GameState.start_location(0)
	_eq(GameState.add_item("fang", 3, "drop"), 1, "Легендарный Клык добавлен в инвентарь")
	_eq(GameState.add_item("heart", 3, "craft"), 1, "Легендарное Сердце добавлено в инвентарь")
	GameState.note_stat("gatekeepers", 1.0)
	_ok(GameState.has_evolution(), "До сохранения два легендарных предмета и Стражник врат открывают эволюцию")
	_ok(GameState.save_run(path), "Забег с легендарными предметами сохраняется")
	GameState.start_run("ranger")
	_ok(GameState.load_run(path), "Забег с легендарными предметами загружается")
	_eq(GameState.character_id, "knight", "Персонаж восстановлен")
	_eq(GameState.items.size(), 2, "Оба предмета восстановлены")
	_eq(int(GameState.items[0].get("rarity", -1)), 3, "Легендарный ранг Клыка сохраняется после загрузки")
	_eq(int(GameState.items[1].get("rarity", -1)), 3, "Легендарный ранг Сердца сохраняется после загрузки")
	_ok(GameState.has_legendary("fang") and GameState.has_legendary("heart"), "Легендарные эффекты не теряются после загрузки")
	_ok(GameState.has_evolution(), "Эволюция остаётся доступной после загрузки")
	GameState.clear_saved_run(path)
	_ok(not FileAccess.file_exists(path), "Файл легендарного сохранения удалён")

	var bad_path := "user://test_run_sanitize.cfg"
	var cfg := ConfigFile.new()
	cfg.set_value("run", "version", 1)
	cfg.set_value("run", "character_id", "knight")
	cfg.set_value("run", "level", -3)
	cfg.set_value("run", "gold", -50)
	cfg.set_value("run", "location_index", 99)
	cfg.set_value("run", "ascension", 99)
	cfg.set_value("run", "run_seed", -4)
	cfg.set_value("run", "event_id", "ghost_event")
	cfg.set_value("run", "weather_id", "ghost_weather")
	cfg.set_value("run", "contract_id", "ghost_contract")
	var raw_items: Array = [
		{"id": "ghost_item", "rarity": 0},
		{"id": "fang", "rarity": 9},
		{"id": "heart", "rarity": -2},
	]
	for i in 12:
		raw_items.append({"id": "heart", "rarity": 0})
	cfg.set_value("run", "items", raw_items)
	cfg.set_value("run", "relic_choices", ["ghost_relic", "oath_blade", "oath_blade", "ember"])
	cfg.set_value("run", "relic_id", "ghost_relic")
	cfg.set_value("run", "endless_cycle", -2)
	cfg.set_value("run", "endless_depth", -5)
	cfg.set_value("run", "pending_levelups", -1)
	cfg.set_value("run", "total_kills", -10)
	cfg.set_value("run", "total_damage", -5.0)
	_ok(cfg.save(bad_path) == OK, "Файл повреждённого сохранения записан")
	_ok(GameState.load_run(bad_path), "Повреждённое сохранение с валидным героем загружается")
	_eq(GameState.character_id, "knight", "Персонаж повреждённого сохранения прочитан")
	_eq(GameState.level, 1, "Отрицательный уровень поднимается до первого")
	_eq(GameState.gold, 0, "Отрицательное золото обнуляется")
	_eq(GameState.location_index, DB.LOCATIONS.size() - 1, "Индекс локации ограничивается последней")
	_eq(GameState.ascension, DB.ASCENSION_MAX, "Договор ограничивается максимумом")
	_eq(GameState.run_seed, 0, "Отрицательный сид обнуляется")
	_eq(GameState.event_id, "", "Неизвестное событие отбрасывается")
	_eq(GameState.weather_id, "", "Неизвестная погода отбрасывается")
	_eq(GameState.contract_id, "", "Неизвестный контракт отбрасывается")
	_eq(GameState.items.size(), GameState.MAX_ITEMS, "Список предметов обрезается до лимита инвентаря")
	_eq(str(GameState.items[0].get("id", "")), "fang", "Неизвестный предмет пропускается, первый валидный остаётся")
	_eq(int(GameState.items[0].get("rarity", -1)), 3, "Слишком высокая редкость ограничивается легендарной")
	_eq(int(GameState.items[1].get("rarity", -1)), 0, "Отрицательная редкость ограничивается обычной")
	_ok(GameState.relic_choices.size() == 2 and GameState.relic_choices.has("oath_blade") and GameState.relic_choices.has("ember") and not GameState.relic_choices.has("ghost_relic"), "В выборе реликвий остаются только валидные уникальные")
	_eq(GameState.relic_id, "", "Реликвия вне списка выбора сбрасывается")
	_eq(GameState.endless_cycle, 0, "Отрицательный цикл бесконечности обнуляется")
	_eq(GameState.endless_depth, 0, "Отрицательная глубина бесконечности обнуляется")
	_eq(GameState.pending_levelups, 0, "Отрицательные накопленные повышения обнуляются")
	_eq(GameState.total_kills, 0, "Отрицательные убийства обнуляются")
	_approx(GameState.total_damage, 0.0, "Отрицательный суммарный урон обнуляется")
	GameState.clear_saved_run(bad_path)
	_ok(not FileAccess.file_exists(bad_path), "Файл повреждённого сохранения удалён")


func test_achievements_progress_and_boundaries() -> void:
	Achievements.reset_memory()
	Meta.ash = 0
	_eq(Achievements.get_def("ghost"), {}, "Неизвестное достижение не имеет определения")
	_approx(Achievements.progress("ghost"), 0.0, "Прогресс неизвестного достижения равен нулю")
	_eq(Achievements.claim("kills_100"), 0, "Награду неоткрытого достижения забрать нельзя")
	_eq(Achievements.claim("ghost"), 0, "Неизвестное достижение не выдаёт награду")
	for i in 99:
		Achievements.event_kill(false)
	_ok(not Achievements.is_unlocked("kills_100") and Achievements.get_stat("kills") == 99, "На 99 убийствах достижение ещё закрыто")
	_approx(Achievements.progress("kills_100"), 0.99, "Прогресс достижения равен 99/100")
	var unlocked_ids := Achievements.event_kill(false)
	_ok(unlocked_ids.has("kills_100"), "Сотое убийство возвращает id открытого достижения")
	_eq(Achievements.get_stat("kills"), 100, "Счётчик убийств достиг 100")
	_ok(Achievements.is_unlocked("kills_100"), "Достижение «Пепельный жнец» открыто на 100 убийствах")
	_approx(Achievements.progress("kills_100"), 1.0, "Прогресс достижения ограничен единицей")
	_eq(Achievements.unclaimed_count(), 1, "Открытая награда ждёт получения")
	_eq(Achievements.claim("kills_100"), 30, "Награда за 100 убийств равна 30 пепла")
	_eq(Meta.ash, 30, "Пепел начислен при получении награды")
	_eq(Achievements.unclaimed_count(), 0, "После получения наград не осталось")
	_eq(Achievements.claim("kills_100"), 0, "Повторно награда не выдаётся")
	for i in 14:
		Achievements.event_kill(true)
	_ok(not Achievements.is_unlocked("elites_15"), "На 14 элитных врагах достижение ещё закрыто")
	var elite_ids := Achievements.event_kill(true)
	_ok(elite_ids.has("elites_15"), "15-й элитный враг открывает «Охоту на элиту»")
	_approx(Achievements.progress("elites_15"), 1.0, "Прогресс элитной охоты достигает единицы")
	Achievements.reset_memory()
	Meta.ash = 0
	var endless_ids := Achievements.event_run({"character": "bellringer", "gold": 350, "ascension": 5, "stats": {"items_bought": 1.0}, "endless": true}, true)
	_ok(not Achievements.is_unlocked("first_win") and not Achievements.is_unlocked("ascension_5"), "Победа в бесконечности не открывает обычные победы и договор 5")
	_ok(Achievements.is_unlocked("rich_300") and endless_ids.has("rich_300"), "350 золота в бесконечности открывают «Золотую жилу»")
	_eq(Achievements.get_stat("runs_bellringer"), 1, "Забег за Хранителя склепа учтён")
	_eq(Achievements.get_stat("wins_bellringer"), 0, "Победа в бесконечности не увеличивает счётчик побед героя")
	_eq(Achievements.unclaimed_count(), 1, "Награда за «Золотую жилу» ждёт получения")

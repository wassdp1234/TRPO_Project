extends Node
## Глобальное состояние забега: персонаж, уровень, опыт, золото, предметы,
## модификаторы локации и чекпоинт для повторной попытки.

signal leveled_up(new_level: int)
signal xp_changed(current: int, need: int)
signal gold_changed(current: int)
signal items_changed
signal stats_changed
signal message(text: String)

const MAX_ITEMS := 10
const BASE_SPEED := 230.0
## Слот 1 использует прежний путь (совместимость со старыми сохранениями).
const SAVE_PATH := "user://run_save.cfg"
const SAVE_SLOTS := 3
const SAVE_VERSION := 1

var character_id := "knight"
var appearance: Dictionary = {}
var level := 1
var xp := 0
var gold := 0
var items: Array[Dictionary] = []
var bonuses := {}
## Временные бонусы до конца текущей локации (обе­лиски, источники и т.п.).
var loc_bonuses := {}
## Выбранные благословения обелисков и активные дуо-синергии (Hades-стиль).
var blessings: Array[String] = []
var duos: Array[String] = []
## Уровень договора сложности (0–5, выбирается на экране локации).
var ascension := 0
## Режимы забега: обычный, ежедневный (сид от даты), еженедельный челлендж и
## бесконечный (циклы локаций).
var run_seed := 0
var daily_run := false
var daily_date := ""
## Еженедельный челлендж: фиксированный герой, сид ISO-недели, договор 0, свои рекорды.
var weekly_run := false
var weekly_key := ""
var endless_mode := false
var endless_cycle := 0
var endless_depth := 0
## Активный слот сохранения (1–3); путь слота — slot_path(active_slot).
var active_slot := 1
## Следующий режим для start_run ("normal" / "daily" / "weekly"), выставляется из меню.
var next_run_mode := "normal"
## Модификаторы текущей локации: погода, контракт, событие и стартовая реликвия.
var event_id := ""
var weather_id := ""
var contract_id := ""
var contract_done := false
var contract_failed := false
var contract_snapshot := {}
var relic_choices: Array[String] = []
var relic_id := ""
## true, когда погода/контракт/реликвии уже разыграны для location_index.
var location_prepared := false
## Статистика текущего забега для экрана итогов.
var run_stats := {}
var location_index := 0
var run_active := false

## Выключается dev-инструментами, чтобы тесты не перезаписывали сохранение игрока.
var persist_enabled := true

var pending_levelups := 0
var stats := {}
var snapshot := {}

var total_kills := 0
var total_earned_gold := 0
var total_xp := 0
var total_damage := 0.0

var rng := RandomNumberGenerator.new()


func _ready() -> void:
	rng.randomize()
	_setup_input()
	recalc_stats()


## ---------------------------------------------------------------------------
## ЗАПУСК / ЧЕКПОИНТЫ
## ---------------------------------------------------------------------------

func daily_date_string() -> String:
	return Time.get_date_string_from_system(false)


func daily_seed() -> int:
	return int(daily_date_string().replace("-", ""))


## ISO-неделя даты в формате "ГГГГ-Www" (неделя начинается с понедельника).
func iso_week_key(date: Dictionary) -> String:
	var year := int(date.get("year", 2026))
	var month := int(date.get("month", 1))
	var day := int(date.get("day", 1))
	var unix := int(Time.get_unix_time_from_datetime_dict({"year": year, "month": month, "day": day, "hour": 12, "minute": 0, "second": 0}))
	var days := int(floor(float(unix) / 86400.0))
	var dow := posmod(days + 3, 7)
	var thu_days := days + (3 - dow)
	var thu_date := Time.get_date_dict_from_unix_time(thu_days * 86400 + 43200)
	var iso_year := int(thu_date.get("year", year))
	var jan1 := int(Time.get_unix_time_from_datetime_dict({"year": iso_year, "month": 1, "day": 1, "hour": 12, "minute": 0, "second": 0}))
	var jan1_days := int(floor(float(jan1) / 86400.0))
	var jan1_dow := posmod(jan1_days + 3, 7)
	var first_thu := jan1_days + posmod(3 - jan1_dow, 7)
	var week := int((thu_days - first_thu) / 7) + 1
	return "%d-W%02d" % [iso_year, week]


func current_weekly_key() -> String:
	return iso_week_key(Time.get_date_dict_from_system())


func weekly_seed() -> int:
	return int(current_weekly_key().replace("-W", ""))


## Фиксированный герой недели (одинаков для всех игроков).
func weekly_character_id() -> String:
	return str(DB.CHARACTER_ORDER[posmod(weekly_seed(), DB.CHARACTER_ORDER.size())])


## Короткое описание правил еженедельного челленджа для экранов.
func weekly_rules_text() -> String:
	var hero: Dictionary = DB.character(weekly_character_id())
	return "НЕДЕЛЯ %s  ·  СИД %d  ·  ГЕРОЙ: %s  ·  договор 0" % [
		current_weekly_key(), weekly_seed(), str(hero.get("name", ""))]


## Путь файла сохранения для слота 1–3 (слот 1 — прежний user://run_save.cfg).
func slot_path(slot: int) -> String:
	var s := clampi(slot, 1, SAVE_SLOTS)
	if s <= 1:
		return SAVE_PATH
	return "user://run_save_%d.cfg" % s


func _is_slot_path(path: String) -> bool:
	for i in range(1, SAVE_SLOTS + 1):
		if path == slot_path(i):
			return true
	return false


func run_save_path() -> String:
	return slot_path(active_slot)


func set_active_slot(slot: int) -> int:
	active_slot = clampi(slot, 1, SAVE_SLOTS)
	return active_slot


## Доступные стартовые реликвии: 6 базовых + открытые наследия (в daily/weekly — только базовые).
func relic_pool() -> Array[String]:
	var pool: Array[String] = []
	for relic_id in DB.RELIC_ORDER:
		pool.append(str(relic_id))
	if not daily_run and not weekly_run:
		for relic_id2 in Meta.unlocked_relic_ids():
			if not pool.has(relic_id2) and DB.RELICS.has(relic_id2):
				pool.append(relic_id2)
	return pool


func default_run_stats() -> Dictionary:
	return {
		"time": 0.0, "kills": 0.0, "gold": 0.0, "damage_taken": 0.0, "items_bought": 0.0,
		"sold": 0.0, "rerolls": 0.0, "gifts": 0.0, "duos": 0.0, "altars": 0.0,
		"perfect_dodges": 0.0, "legendaries": 0.0, "bosses": 0.0, "levelups": 0.0,
		"contracts": 0.0, "events": 0.0, "gatekeepers": 0.0, "evolutions": 0.0,
	}


func note_stat(key: String, amount: float = 1.0) -> void:
	run_stats[key] = float(run_stats.get(key, 0.0)) + amount


func stat(key: String) -> float:
	return float(run_stats.get(key, 0.0))


func build_summary(victory: bool) -> Dictionary:
	return {
		"character": character_id,
		"character_name": str(get_character().get("name", "")),
		"level": level,
		"gold": gold,
		"kills": total_kills,
		"time": stat("time"),
		"ascension": ascension_level(),
		"daily": daily_run,
		"daily_date": daily_date,
		"weekly": weekly_run,
		"weekly_key": weekly_key,
		"endless": endless_mode,
		"endless_depth": endless_depth,
		"endless_cycle": endless_cycle,
		"victory": victory,
		"weather_id": weather_id,
		"contract_id": contract_id,
		"contract_done": contract_done,
		"relic_id": relic_id,
		"stats": run_stats.duplicate(),
		"total_damage": total_damage,
	}


func start_run(new_character_id: String, new_appearance: Dictionary = {}) -> void:
	character_id = new_character_id
	appearance = new_appearance.duplicate()
	level = 1
	xp = 0
	gold = 0
	items.clear()
	bonuses.clear()
	loc_bonuses.clear()
	blessings.clear()
	duos.clear()
	ascension = 0
	pending_levelups = 0
	total_kills = 0
	total_earned_gold = 0
	total_xp = 0
	total_damage = 0.0
	location_index = 0
	run_active = true
	snapshot.clear()
	# Режим забега: обычный, ежедневный (сид от даты) или еженедельный челлендж.
	var mode := next_run_mode
	next_run_mode = "normal"
	daily_run = mode == "daily"
	daily_date = daily_date_string() if daily_run else ""
	weekly_run = mode == "weekly"
	weekly_key = current_weekly_key() if weekly_run else ""
	if weekly_run:
		run_seed = weekly_seed()
	elif daily_run:
		run_seed = daily_seed()
	else:
		run_seed = 0
	endless_mode = false
	endless_cycle = 0
	endless_depth = 0
	event_id = ""
	weather_id = ""
	contract_id = ""
	contract_done = false
	contract_failed = false
	contract_snapshot.clear()
	relic_choices.clear()
	relic_id = ""
	location_prepared = false
	run_stats = default_run_stats()
	if daily_run or weekly_run:
		ascension = 0
	if run_seed != 0:
		rng.seed = run_seed
	else:
		rng.randomize()
	recalc_stats()
	_emit_all()
	save_checkpoint()
	save_run()


func start_location(index: int) -> void:
	location_index = clampi(index, 0, DB.LOCATIONS.size() - 1)
	run_active = true
	loc_bonuses.clear()
	blessings.clear()
	duos.clear()
	if run_seed != 0:
		rng.seed = run_seed + (location_index + 1) * 7919 + endless_cycle * 104729
	else:
		rng.randomize()
	_roll_location_modifiers()
	location_prepared = true
	recalc_stats()
	_emit_all()
	save_checkpoint()
	save_run()


## Разыграть погоду, контракт, событие и 3 стартовые реликвии для локации.
## Для ежедневного забега rng уже засеян от даты — набор одинаков для всех.
func _roll_location_modifiers() -> void:
	weather_id = str(DB.WEATHER_ORDER[rng.randi_range(0, DB.WEATHER_ORDER.size() - 1)])
	contract_id = str(DB.CONTRACT_ORDER[rng.randi_range(0, DB.CONTRACT_ORDER.size() - 1)])
	event_id = str(DB.EVENT_ORDER[rng.randi_range(0, DB.EVENT_ORDER.size() - 1)])
	var pool: Array = relic_pool()
	relic_choices.clear()
	for i in 3:
		if pool.is_empty():
			break
		var j := rng.randi_range(0, pool.size() - 1)
		relic_choices.append(str(pool[j]))
		pool.remove_at(j)
	relic_id = ""
	contract_done = false
	contract_failed = false
	contract_snapshot = {
		"damage": stat("damage_taken"),
		"altars": stat("altars"),
		"items_bought": stat("items_bought"),
		"kills": float(total_kills),
	}


## Выбрать стартовую реликвию из предложенных трёх (действует до конца локации).
func select_relic(choice: String) -> bool:
	if not relic_choices.has(choice) or not DB.RELICS.has(choice):
		return false
	if relic_id == choice:
		return true
	relic_id = choice
	recalc_stats()
	if run_active:
		save_checkpoint()
		save_run()
	return true


func relic_stats() -> Dictionary:
	if relic_id == "" or not DB.RELICS.has(relic_id):
		return {}
	return DB.RELICS[relic_id].get("stats", {})


## Прогресс по сет-бонусам предметов: [{id, name, desc, color, count, need, active, items}].
func set_progress() -> Array[Dictionary]:
	var counts := {}
	for it in items:
		var item_id := str(it.get("id", ""))
		for set_id in DB.SET_ORDER:
			var set_items: Array = DB.SETS[set_id].get("items", [])
			if set_items.has(item_id):
				counts[set_id] = int(counts.get(set_id, 0)) + 1
	var out: Array[Dictionary] = []
	for set_id in DB.SET_ORDER:
		var cfg: Dictionary = DB.SETS[set_id]
		var set_items2: Array = cfg.get("items", [])
		var need := set_items2.size()
		var count := int(counts.get(set_id, 0))
		out.append({
			"id": set_id,
			"name": str(cfg.get("name", set_id)),
			"desc": str(cfg.get("desc", "")),
			"color": cfg.get("color", Color.WHITE),
			"count": count,
			"need": need,
			"active": need > 0 and count >= need,
			"items": set_items2.duplicate(),
		})
	return out


func active_sets() -> Array[String]:
	var out: Array[String] = []
	for entry in set_progress():
		if bool(entry.get("active", false)):
			out.append(str(entry.get("id", "")))
	return out


func legendary_count() -> int:
	var top := DB.RARITY_NAMES.size() - 1
	var count := 0
	for it in items:
		if int(it.get("rarity", 0)) >= top:
			count += 1
	return count


## Условие эволюции приёма: побеждённый Стражник врат + 2 легендарных предмета
## (для Кровавого мага, который не носит предметы, — 3 дара обелисков за забег).
func evolution_condition_met() -> bool:
	if stat("gatekeepers") < 1.0:
		return false
	if character_id == "ascetic":
		return stat("gifts") >= 3.0
	return legendary_count() >= 2


func has_evolution() -> bool:
	return evolution_condition_met()


func evolution_progress_text() -> String:
	var evo: Dictionary = DB.evolution(character_id)
	if evo.is_empty():
		return ""
	var name_text := str(evo.get("name", ""))
	if evolution_condition_met():
		return "%s — АКТИВНА: %s" % [name_text, str(evo.get("desc", ""))]
	var gate := "мини-босс врат побеждён" if stat("gatekeepers") >= 1.0 else "мини-босс врат ещё не побеждён"
	if character_id == "ascetic":
		return "%s — не открыта (%s, дары обелисков %d/3)" % [name_text, gate, mini(3, int(stat("gifts")))]
	return "%s — не открыта (%s, легендарных предметов %d/2)" % [name_text, gate, mini(2, legendary_count())]


func contract_cfg() -> Dictionary:
	return DB.contract(contract_id)


## Выполнить текущий контракт локации: награда золотом и пеплом, запись в статистику.
func complete_contract() -> bool:
	if contract_id == "" or contract_done or contract_failed:
		return false
	var cfg: Dictionary = DB.contract(contract_id)
	if cfg.is_empty():
		return false
	contract_done = true
	note_stat("contracts", 1.0)
	add_gold(float(cfg.get("gold", 0)))
	var ash_reward := int(cfg.get("ash", 0))
	if ash_reward > 0:
		Meta.earn(ash_reward)
	if run_active:
		save_checkpoint()
		save_run()
	return true


func fail_contract() -> bool:
	if contract_id == "" or contract_done or contract_failed:
		return false
	contract_failed = true
	if run_active:
		save_checkpoint()
		save_run()
	return true


func save_checkpoint() -> void:
	snapshot = {
		"level": level,
		"xp": xp,
		"gold": gold,
		"items": items.duplicate(true),
		"bonuses": bonuses.duplicate(true),
		"loc_bonuses": loc_bonuses.duplicate(true),
		"blessings": blessings.duplicate(),
		"duos": duos.duplicate(),
		"ascension": ascension,
		"run_seed": run_seed,
		"daily_run": daily_run,
		"daily_date": daily_date,
		"weekly_run": weekly_run,
		"weekly_key": weekly_key,
		"endless_mode": endless_mode,
		"endless_cycle": endless_cycle,
		"endless_depth": endless_depth,
		"event_id": event_id,
		"weather_id": weather_id,
		"contract_id": contract_id,
		"contract_done": contract_done,
		"contract_failed": contract_failed,
		"contract_snapshot": contract_snapshot.duplicate(true),
		"relic_id": relic_id,
		"relic_choices": relic_choices.duplicate(),
		"location_prepared": location_prepared,
		"run_stats": run_stats.duplicate(true),
		"location_index": location_index,
		"total_kills": total_kills,
		"total_earned_gold": total_earned_gold,
		"total_xp": total_xp,
		"total_damage": total_damage,
	}


func restore_checkpoint() -> void:
	if snapshot.is_empty():
		return
	run_active = true
	level = int(snapshot.get("level", 1))
	xp = int(snapshot.get("xp", 0))
	gold = int(snapshot.get("gold", 0))
	items.clear()
	for it in snapshot.get("items", []):
		items.append(it.duplicate(true))
	bonuses = snapshot.get("bonuses", {}).duplicate(true)
	loc_bonuses.clear()
	var saved_loc: Variant = snapshot.get("loc_bonuses", {})
	if saved_loc is Dictionary:
		for key in saved_loc.keys():
			loc_bonuses[str(key)] = float(saved_loc[key])
	blessings.clear()
	for b in snapshot.get("blessings", []):
		blessings.append(str(b))
	duos.clear()
	for d in snapshot.get("duos", []):
		duos.append(str(d))
	ascension = clampi(int(snapshot.get("ascension", ascension)), 0, DB.ASCENSION_MAX)
	run_seed = int(snapshot.get("run_seed", 0))
	daily_run = bool(snapshot.get("daily_run", false))
	daily_date = str(snapshot.get("daily_date", ""))
	weekly_run = bool(snapshot.get("weekly_run", false))
	weekly_key = str(snapshot.get("weekly_key", ""))
	endless_mode = bool(snapshot.get("endless_mode", false))
	endless_cycle = int(snapshot.get("endless_cycle", 0))
	endless_depth = int(snapshot.get("endless_depth", 0))
	event_id = str(snapshot.get("event_id", ""))
	weather_id = str(snapshot.get("weather_id", ""))
	contract_id = str(snapshot.get("contract_id", ""))
	contract_done = bool(snapshot.get("contract_done", false))
	contract_failed = bool(snapshot.get("contract_failed", false))
	contract_snapshot = {}
	var saved_csnap: Variant = snapshot.get("contract_snapshot", {})
	if saved_csnap is Dictionary:
		for key in saved_csnap.keys():
			contract_snapshot[str(key)] = float(saved_csnap[key])
	relic_choices.clear()
	for r in snapshot.get("relic_choices", []):
		relic_choices.append(str(r))
	relic_id = str(snapshot.get("relic_id", ""))
	if relic_id != "" and not relic_choices.has(relic_id):
		relic_id = ""
	location_prepared = bool(snapshot.get("location_prepared", false))
	run_stats = default_run_stats()
	var saved_stats: Variant = snapshot.get("run_stats", {})
	if saved_stats is Dictionary:
		for key in saved_stats.keys():
			run_stats[str(key)] = float(saved_stats[key])
	location_index = int(snapshot.get("location_index", location_index))
	total_kills = int(snapshot.get("total_kills", total_kills))
	total_earned_gold = int(snapshot.get("total_earned_gold", total_earned_gold))
	total_xp = int(snapshot.get("total_xp", total_xp))
	total_damage = float(snapshot.get("total_damage", total_damage))
	pending_levelups = 0
	recalc_stats()
	_emit_all()


## ---------------------------------------------------------------------------
## СОХРАНЕНИЕ ЗАБЕГА МЕЖДУ ЗАПУСКАМИ
## ---------------------------------------------------------------------------

func save_run(path: String = "") -> bool:
	var target := path if path != "" else run_save_path()
	if not run_active:
		return false
	if _is_slot_path(target) and not persist_enabled:
		return false
	var cfg := ConfigFile.new()
	cfg.set_value("run", "version", SAVE_VERSION)
	cfg.set_value("run", "character_id", character_id)
	cfg.set_value("run", "appearance", appearance)
	cfg.set_value("run", "level", level)
	cfg.set_value("run", "xp", xp)
	cfg.set_value("run", "gold", gold)
	cfg.set_value("run", "items", items.duplicate(true))
	cfg.set_value("run", "bonuses", bonuses.duplicate(true))
	cfg.set_value("run", "location_index", location_index)
	cfg.set_value("run", "ascension", ascension)
	cfg.set_value("run", "run_seed", run_seed)
	cfg.set_value("run", "daily_run", daily_run)
	cfg.set_value("run", "daily_date", daily_date)
	cfg.set_value("run", "weekly_run", weekly_run)
	cfg.set_value("run", "weekly_key", weekly_key)
	cfg.set_value("run", "endless_mode", endless_mode)
	cfg.set_value("run", "endless_cycle", endless_cycle)
	cfg.set_value("run", "endless_depth", endless_depth)
	cfg.set_value("run", "event_id", event_id)
	cfg.set_value("run", "weather_id", weather_id)
	cfg.set_value("run", "contract_id", contract_id)
	cfg.set_value("run", "contract_done", contract_done)
	cfg.set_value("run", "contract_failed", contract_failed)
	cfg.set_value("run", "contract_snapshot", contract_snapshot.duplicate(true))
	cfg.set_value("run", "relic_id", relic_id)
	cfg.set_value("run", "relic_choices", relic_choices.duplicate())
	cfg.set_value("run", "location_prepared", location_prepared)
	cfg.set_value("run", "run_stats", run_stats.duplicate(true))
	cfg.set_value("run", "pending_levelups", pending_levelups)
	cfg.set_value("run", "total_kills", total_kills)
	cfg.set_value("run", "total_earned_gold", total_earned_gold)
	cfg.set_value("run", "total_xp", total_xp)
	cfg.set_value("run", "total_damage", total_damage)
	cfg.set_value("run", "saved_at", int(Time.get_unix_time_from_system()))
	var err := cfg.save(target)
	if err != OK:
		push_warning("Не удалось сохранить забег: %s" % error_string(err))
		return false
	return true


func load_run(path: String = "") -> bool:
	var target := path if path != "" else run_save_path()
	if _is_slot_path(target) and not persist_enabled:
		return false
	var cfg := ConfigFile.new()
	if cfg.load(target) != OK:
		return false
	if int(cfg.get_value("run", "version", 0)) > SAVE_VERSION:
		return false
	var saved_character := str(cfg.get_value("run", "character_id", ""))
	if not DB.CHARACTERS.has(saved_character):
		return false
	character_id = saved_character
	var saved_appearance: Variant = cfg.get_value("run", "appearance", {})
	appearance = saved_appearance if saved_appearance is Dictionary else {}
	level = maxi(1, int(cfg.get_value("run", "level", 1)))
	xp = maxi(0, int(cfg.get_value("run", "xp", 0)))

	items.clear()
	var raw_items: Variant = cfg.get_value("run", "items", [])
	if raw_items is Array:
		for entry in raw_items:
			if not (entry is Dictionary):
				continue
			var item_id := str(entry.get("id", ""))
			if not DB.ITEMS.has(item_id):
				continue
			items.append({"id": item_id, "rarity": clampi(int(entry.get("rarity", 0)), 0, DB.RARITY_NAMES.size() - 1)})
			if items.size() >= MAX_ITEMS:
				break

	bonuses.clear()
	var raw_bonuses: Variant = cfg.get_value("run", "bonuses", {})
	if raw_bonuses is Dictionary:
		for key in raw_bonuses.keys():
			bonuses[str(key)] = float(raw_bonuses[key])

	gold = maxi(0, int(cfg.get_value("run", "gold", 0)))
	location_index = clampi(int(cfg.get_value("run", "location_index", 0)), 0, DB.LOCATIONS.size() - 1)
	ascension = clampi(int(cfg.get_value("run", "ascension", 0)), 0, DB.ASCENSION_MAX)
	run_seed = maxi(0, int(cfg.get_value("run", "run_seed", 0)))
	daily_run = bool(cfg.get_value("run", "daily_run", false))
	daily_date = str(cfg.get_value("run", "daily_date", ""))
	weekly_run = bool(cfg.get_value("run", "weekly_run", false))
	weekly_key = str(cfg.get_value("run", "weekly_key", ""))
	endless_mode = bool(cfg.get_value("run", "endless_mode", false))
	endless_cycle = maxi(0, int(cfg.get_value("run", "endless_cycle", 0)))
	endless_depth = maxi(0, int(cfg.get_value("run", "endless_depth", 0)))
	event_id = str(cfg.get_value("run", "event_id", ""))
	if not DB.EVENTS.has(event_id):
		event_id = ""
	weather_id = str(cfg.get_value("run", "weather_id", ""))
	if not DB.WEATHERS.has(weather_id):
		weather_id = ""
	contract_id = str(cfg.get_value("run", "contract_id", ""))
	if not DB.CONTRACTS.has(contract_id):
		contract_id = ""
	contract_done = bool(cfg.get_value("run", "contract_done", false))
	contract_failed = bool(cfg.get_value("run", "contract_failed", false))
	contract_snapshot = {}
	var raw_csnap: Variant = cfg.get_value("run", "contract_snapshot", {})
	if raw_csnap is Dictionary:
		for key in raw_csnap.keys():
			contract_snapshot[str(key)] = float(raw_csnap[key])
	relic_choices.clear()
	var raw_relics: Variant = cfg.get_value("run", "relic_choices", [])
	if raw_relics is Array:
		for r in raw_relics:
			if DB.RELICS.has(str(r)) and not relic_choices.has(str(r)):
				relic_choices.append(str(r))
	relic_id = str(cfg.get_value("run", "relic_id", ""))
	if relic_id != "" and not relic_choices.has(relic_id):
		relic_id = ""
	location_prepared = bool(cfg.get_value("run", "location_prepared", false))
	run_stats = default_run_stats()
	var raw_stats: Variant = cfg.get_value("run", "run_stats", {})
	if raw_stats is Dictionary:
		for key in raw_stats.keys():
			run_stats[str(key)] = float(raw_stats[key])
	if run_seed != 0:
		rng.seed = run_seed
	pending_levelups = maxi(0, int(cfg.get_value("run", "pending_levelups", 0)))
	total_kills = maxi(0, int(cfg.get_value("run", "total_kills", 0)))
	total_earned_gold = maxi(0, int(cfg.get_value("run", "total_earned_gold", 0)))
	total_xp = maxi(0, int(cfg.get_value("run", "total_xp", 0)))
	total_damage = maxf(0.0, float(cfg.get_value("run", "total_damage", 0.0)))
	loc_bonuses.clear()
	blessings.clear()
	duos.clear()
	run_active = true
	snapshot.clear()
	recalc_stats()
	_emit_all()
	return true


## Краткая информация о сохранении для главного меню и экрана слотов.
func peek_run(path: String = "") -> Dictionary:
	var target := path if path != "" else run_save_path()
	if _is_slot_path(target) and not persist_enabled:
		return {}
	var cfg := ConfigFile.new()
	if cfg.load(target) != OK:
		return {}
	var saved_character := str(cfg.get_value("run", "character_id", ""))
	if not DB.CHARACTERS.has(saved_character):
		return {}
	return {
		"character_id": saved_character,
		"level": maxi(1, int(cfg.get_value("run", "level", 1))),
		"gold": maxi(0, int(cfg.get_value("run", "gold", 0))),
		"location_index": clampi(int(cfg.get_value("run", "location_index", 0)), 0, DB.LOCATIONS.size() - 1),
		"saved_at": int(cfg.get_value("run", "saved_at", 0)),
		"daily_run": bool(cfg.get_value("run", "daily_run", false)),
		"weekly_run": bool(cfg.get_value("run", "weekly_run", false)),
		"endless_mode": bool(cfg.get_value("run", "endless_mode", false)),
	}


func has_saved_run(path: String = "") -> bool:
	return not peek_run(path).is_empty()


func clear_saved_run(path: String = "") -> void:
	var target := path if path != "" else run_save_path()
	if _is_slot_path(target) and not persist_enabled:
		return
	if not FileAccess.file_exists(target):
		return
	var err := DirAccess.remove_absolute(ProjectSettings.globalize_path(target))
	if err != OK:
		push_warning("Не удалось удалить сохранение: %s" % error_string(err))


func abandon_run() -> void:
	level = 1
	xp = 0
	gold = 0
	items.clear()
	bonuses.clear()
	loc_bonuses.clear()
	blessings.clear()
	duos.clear()
	ascension = 0
	run_seed = 0
	daily_run = false
	daily_date = ""
	weekly_run = false
	weekly_key = ""
	endless_mode = false
	endless_cycle = 0
	endless_depth = 0
	event_id = ""
	weather_id = ""
	contract_id = ""
	contract_done = false
	contract_failed = false
	contract_snapshot.clear()
	relic_choices.clear()
	relic_id = ""
	location_prepared = false
	run_stats = default_run_stats()
	pending_levelups = 0
	total_kills = 0
	total_earned_gold = 0
	total_xp = 0
	total_damage = 0.0
	location_index = 0
	run_active = false
	snapshot.clear()
	clear_saved_run()
	recalc_stats()


func _emit_all() -> void:
	xp_changed.emit(xp, xp_need())
	gold_changed.emit(gold)
	items_changed.emit()
	stats_changed.emit()


## ---------------------------------------------------------------------------
## ПРОКАЧКА
## ---------------------------------------------------------------------------

func xp_need() -> int:
	var late := maxi(0, level - 4)
	return 10 + (level - 1) * 8 + roundi(0.32 * late * late)


func add_xp(raw_amount: float) -> void:
	if raw_amount <= 0.0:
		return
	var amount := int(round(raw_amount * float(stats.get("xp_mult", 1.0))))
	if amount <= 0:
		return
	xp += amount
	total_xp += amount
	var leveled := false
	var gained_levels := 0
	while xp >= xp_need():
		xp -= xp_need()
		level += 1
		pending_levelups += 1
		gained_levels += 1
		leveled = true
	if gained_levels > 0:
		note_stat("levelups", float(gained_levels))
	if leveled:
		recalc_stats()
		if character_allows_items() and has_legendary("crystal"):
			add_gold(30.0)
			message.emit("Озарение: +30 золота за новый уровень")
	xp_changed.emit(xp, xp_need())
	if leveled:
		leveled_up.emit(level)


## Есть ли в инвентаре легендарный (максимального ранга) предмет с данным id.
func has_legendary(item_id: String) -> bool:
	var top := DB.RARITY_NAMES.size() - 1
	for it in items:
		if str(it.get("id", "")) == item_id and int(it.get("rarity", 0)) >= top:
			return true
	return false


func upgrade_values(upgrade: Dictionary) -> Dictionary:
	var mult := float(get_character().get("mods", {}).get("upgrade_mult", 1.0))
	var values: Dictionary = upgrade.get("stats", {}).duplicate()
	for key in values:
		values[key] = float(values[key]) * mult
	return values


func apply_upgrade(upgrade: Dictionary) -> void:
	var values := upgrade_values(upgrade)
	for key in values:
		bonuses[key] = float(bonuses.get(key, 0.0)) + float(values[key])
	pending_levelups = maxi(0, pending_levelups - 1)
	recalc_stats()
	message.emit("Улучшение: %s" % upgrade.get("name", "?"))


func get_level_options() -> Array[Dictionary]:
	var melee := bool(get_weapon().get("melee", false))
	return DB.random_upgrades(rng, 4, melee)


## ---------------------------------------------------------------------------
## ЗОЛОТО И ПРЕДМЕТЫ
## ---------------------------------------------------------------------------

func add_gold(raw_amount: float) -> void:
	var amount := int(round(raw_amount * float(stats.get("gold_mult", 1.0))))
	if amount <= 0:
		return
	gold += amount
	total_earned_gold += amount
	note_stat("gold", float(amount))
	gold_changed.emit(gold)


func spend_gold(amount: int) -> bool:
	if gold < amount:
		return false
	gold -= amount
	gold_changed.emit(gold)
	return true


## Возвращает: 0 — нельзя взять, 1 — добавлено, 2 — обращено в опыт, 3 — обращено в золото.
func add_item(item_id: String, rarity: int, source: String) -> int:
	if character_id == "ascetic":
		add_xp(8.0 + rarity * 10.0)
		message.emit("Кровавый маг обращает предмет в опыт")
		return 2
	if character_id == "scavenger" and (source == "world" or source == "shop" or source == "drop"):
		return 0
	if items.size() >= MAX_ITEMS:
		add_gold(20.0)
		message.emit("Инвентарь полон: предмет обращён в золото")
		return 3
	var clamped_rarity := clampi(rarity, 0, DB.RARITY_NAMES.size() - 1)
	items.append({"id": item_id, "rarity": clamped_rarity})
	if clamped_rarity >= DB.RARITY_NAMES.size() - 1:
		note_stat("legendaries", 1.0)
	recalc_stats()
	items_changed.emit()
	return 1


## Продажа предмета из инвентаря (как в Brotato): возвращает полученное золото.
func sell_item(index: int) -> int:
	if index < 0 or index >= items.size():
		return 0
	var rarity := int(items[index].get("rarity", 0))
	items.remove_at(index)
	recalc_stats()
	items_changed.emit()
	note_stat("sold", 1.0)
	var before := gold
	add_gold(float(DB.item_sell_price(rarity)))
	return gold - before


## Крафт: два предмета одной редкости → один предмет следующей редкости (до легендарного).
func craft_item() -> Dictionary:
	var chosen_rarity := -1
	for rarity in [0, 1, 2]:
		if rarity >= DB.RARITY_NAMES.size() - 1:
			break
		var count := 0
		for it in items:
			if int(it["rarity"]) == rarity:
				count += 1
		if count >= 2:
			chosen_rarity = rarity
			break
	if chosen_rarity < 0:
		return {}
	var removed := 0
	for i in range(items.size() - 1, -1, -1):
		if int(items[i]["rarity"]) == chosen_rarity and removed < 2:
			items.remove_at(i)
			removed += 1
	recalc_stats()
	items_changed.emit()
	var new_id := DB.random_item_id(rng)
	var new_rarity := chosen_rarity + 1
	var code := add_item(new_id, new_rarity, "craft")
	if code != 1:
		return {}
	return {
		"ok": true,
		"id": new_id,
		"rarity": new_rarity,
		"name": DB.item_name(new_id, new_rarity),
		"desc": DB.item_description(new_id, new_rarity),
	}


func character_allows_items() -> bool:
	return character_id != "ascetic"


func character_allows_shop() -> bool:
	return character_id != "ascetic" and character_id != "scavenger"


func character_allows_world_loot() -> bool:
	return character_id != "ascetic" and character_id != "scavenger"


## Теневой убийца не выбивает предметы из обычных врагов: его добыча — караваны.
func character_allows_enemy_drops() -> bool:
	return character_id != "scavenger"


## ---------------------------------------------------------------------------
## ХАРАКТЕРИСТИКИ
## ---------------------------------------------------------------------------

func recalc_stats() -> void:
	var s := {
		"max_hp": 100.0 + 4.0 * float(level - 1),
		"damage": 10.0 + 0.85 * float(level - 1),
		"damage_pct": 0.0,
		"speed_pct": 0.0,
		"attack_speed_pct": 0.0,
		"crit": 0.05,
		"lifesteal": 0.0,
		"magnet": 80.0,
		"xp_pct": 0.0,
		"gold_pct": 0.0,
		"armor": 0.0,
		"loot_bonus": 0.0,
		"upgrade_mult": 1.0,
		"multishot": 0.0,
		"pierce": 0.0,
		"dash_haste_pct": 0.0,
		"regen": 0.0,
		"melee_radius_pct": 0.0,
		"melee_damage_pct": 0.0,
		"crit_mult": 0.0,
	}

	var char_cfg := DB.character(character_id)
	_merge_stats(s, char_cfg.get("mods", {}))
	_merge_stats(s, Meta.bonuses())
	# Стартовая реликвия локации (выбирается на экране пути).
	_merge_stats(s, relic_stats())
	for it in items:
		_merge_stats(s, DB.item_stats(str(it["id"]), int(it["rarity"])))
	# Сет-бонусы: 3 предмета одной темы включают эффект сета.
	for set_id in active_sets():
		_merge_stats(s, DB.SETS[set_id].get("stats", {}))
	_merge_stats(s, bonuses)
	_merge_stats(s, loc_bonuses)

	var loc := DB.location(location_index)
	var lm: Dictionary = loc.get("mods", {})
	s.max_hp *= float(lm.get("player_hp_mult", 1.0))
	s.damage *= float(lm.get("player_damage_mult", 1.0))
	s.speed_pct += (float(lm.get("player_speed_mult", 1.0)) - 1.0) * 100.0
	s.xp_pct += (float(lm.get("xp_mult", 1.0)) - 1.0) * 100.0
	s.gold_pct += (float(lm.get("gold_mult", 1.0)) - 1.0) * 100.0
	var loot_multiplier := 1.0 + float(lm.get("loot_bonus", 0.0))

	var out := s.duplicate()
	out["max_hp"] = maxf(20.0, round(float(s["max_hp"])))
	out["damage"] = maxf(1.0, float(s["damage"]) * (1.0 + float(s["damage_pct"]) / 100.0))
	out["speed"] = BASE_SPEED * (1.0 + float(s["speed_pct"]) / 100.0)
	out["attack_speed"] = clampf(1.0 + float(s["attack_speed_pct"]) / 100.0, 0.25, 6.0)
	out["crit"] = clampf(float(s["crit"]), 0.0, 0.9)
	out["crit_mult"] = 1.8 + float(s["crit_mult"])
	out["xp_mult"] = 1.0 + float(s["xp_pct"]) / 100.0
	out["gold_mult"] = 1.0 + float(s["gold_pct"]) / 100.0
	out["loot_chance"] = clampf((0.018 + float(s["loot_bonus"])) * loot_multiplier, 0.0, 0.8)
	out["multishot"] = maxi(0, int(round(float(s["multishot"]))))
	out["pierce"] = maxi(0, int(round(float(s["pierce"]))))
	out["dash_haste"] = clampf(1.0 + float(s["dash_haste_pct"]) / 100.0, 0.35, 4.0)
	out["regen"] = maxf(0.0, float(s["regen"]))
	stats = out
	stats_changed.emit()


## Бонус от места интереса (обе­лиска) — действует только в текущей локации.
func add_location_bonus(key: String, value: float) -> void:
	loc_bonuses[key] = float(loc_bonuses.get(key, 0.0)) + value
	recalc_stats()


## Дар обелиска (Hades-стиль): тема + редкость 0–2. Если с прошлыми темами
## складывается дуо-пара, срабатывает дуо-синергия. Возвращает описание дара.
func add_blessing(theme: String, rarity: int) -> Dictionary:
	if not DB.BLESSINGS.has(theme):
		return {}
	var r := clampi(rarity, 0, DB.BLESSING_RARITY_NAMES.size() - 1)
	var stats: Dictionary = DB.blessing_stat(theme, r)
	for key in stats.keys():
		add_location_bonus(str(key), float(stats[key]))
	blessings.append(theme)
	note_stat("gifts", 1.0)
	var out := {
		"theme": theme,
		"rarity": r,
		"name": str(DB.BLESSINGS[theme].get("name", theme)),
		"text": DB.blessing_stat_text(theme, r),
		"duo": {},
	}
	for other in blessings:
		if other == theme:
			continue
		var pair_id: String = DB.duo_id(other, theme)
		if DB.DUOS.has(pair_id) and not duos.has(pair_id):
			var duo_cfg: Dictionary = DB.DUOS[pair_id]
			var duo_stats: Dictionary = duo_cfg.get("stats", {})
			for key in duo_stats.keys():
				add_location_bonus(str(key), float(duo_stats[key]))
			duos.append(pair_id)
			note_stat("duos", 1.0)
			out["duo"] = {"id": pair_id, "name": str(duo_cfg.get("name", "")), "desc": str(duo_cfg.get("desc", ""))}
			break
	return out


## Заточка предмета на привале: самый редкий из улучшаемых предметов получает ранг +1.
func sharpen_candidate() -> int:
	var best_index := -1
	var best_rarity := -1
	for i in items.size():
		var rarity := int(items[i].get("rarity", 0))
		if rarity >= DB.RARITY_NAMES.size() - 1:
			continue
		if rarity > best_rarity:
			best_rarity = rarity
			best_index = i
	return best_index


func sharpen_item() -> Dictionary:
	var index := sharpen_candidate()
	if index < 0:
		return {}
	var it: Dictionary = items[index]
	var new_rarity := int(it.get("rarity", 0)) + 1
	it["rarity"] = new_rarity
	recalc_stats()
	items_changed.emit()
	return {
		"name": DB.item_name(str(it["id"]), new_rarity),
		"desc": DB.item_description(str(it["id"]), new_rarity),
		"rarity": new_rarity,
	}


func ascension_level() -> int:
	return clampi(ascension, 0, DB.ASCENSION_MAX)


func ascension_price_mult() -> float:
	return 1.25 if ascension_level() >= 4 else 1.0


func ascension_reroll_cost() -> int:
	return DB.REROLL_COST + (4 if ascension_level() >= 4 else 0)


func ascension_reward_mult() -> float:
	return 1.0 + float(ascension_level()) * 0.30


func set_ascension(level: int) -> void:
	ascension = clampi(level, 0, DB.ASCENSION_MAX)
	if run_active:
		save_run()


func get_skill() -> Dictionary:
	return get_character().get("skill", {})


func _merge_stats(target: Dictionary, source: Dictionary) -> void:
	for key in source.keys():
		target[key] = float(target.get(key, 0.0)) + float(source[key])


func get_character() -> Dictionary:
	return DB.character(character_id)


func get_location() -> Dictionary:
	return DB.location(location_index)


func get_weapon() -> Dictionary:
	return get_character().get("weapon", {})


func dps_estimate() -> float:
	var weapon := get_weapon()
	var cooldown := maxf(0.1, float(weapon.get("cooldown", 0.5)) / float(stats.get("attack_speed", 1.0)))
	var dmg := float(stats.get("damage", 1.0)) * float(weapon.get("damage", 1.0))
	var crit := float(stats.get("crit", 0.0))
	var crit_mult := float(stats.get("crit_mult", 1.8))
	var crit_avg := 1.0 + crit * (crit_mult - 1.0)
	if bool(weapon.get("melee", false)):
		var melee_dmg := dmg * (1.0 + float(stats.get("melee_damage_pct", 0.0)) / 100.0)
		return melee_dmg * crit_avg / cooldown
	var extra := float(stats.get("multishot", 0))
	var per_shot := 1.0 / (1.0 + 0.6 * extra)
	var shots := 1.0 + extra
	return dmg * per_shot * shots * crit_avg / cooldown


func inventory_views() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for it in items:
		var rarity := int(it["rarity"])
		out.append({
			"id": it["id"],
			"rarity": rarity,
			"name": DB.item_name(str(it["id"]), rarity),
			"desc": DB.item_description(str(it["id"]), rarity),
			"color": DB.item_color(str(it["id"]), rarity),
		})
	return out


## ---------------------------------------------------------------------------
## ВВОД (регистрируем в коде, чтобы не зависеть от сериализации project.godot)
## ---------------------------------------------------------------------------

func _setup_input() -> void:
	_bind_keys("move_left", [KEY_A, KEY_LEFT])
	_bind_keys("move_right", [KEY_D, KEY_RIGHT])
	_bind_keys("move_up", [KEY_W, KEY_UP])
	_bind_keys("move_down", [KEY_S, KEY_DOWN])
	_bind_keys("dash", [KEY_SPACE, KEY_SHIFT])
	_bind_keys("interact", [KEY_E])
	_bind_keys("inventory", [KEY_TAB, KEY_I])
	_bind_keys("pause", [KEY_ESCAPE])
	_bind_keys("upgrade_1", [KEY_1, KEY_KP_1])
	_bind_keys("upgrade_2", [KEY_2, KEY_KP_2])
	_bind_keys("upgrade_3", [KEY_3, KEY_KP_3])
	_bind_keys("upgrade_4", [KEY_4, KEY_KP_4])
	_bind_mouse("attack", MOUSE_BUTTON_LEFT)
	_bind_mouse("skill", MOUSE_BUTTON_RIGHT)
	_bind_joy_button("dash", JOY_BUTTON_A)
	_bind_joy_button("skill", JOY_BUTTON_RIGHT_SHOULDER)
	_bind_joy_button("interact", JOY_BUTTON_X)
	_bind_joy_button("inventory", JOY_BUTTON_BACK)
	_bind_joy_button("pause", JOY_BUTTON_START)
	_bind_joy_axis("attack", JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_bind_joy_axis("move_left", JOY_AXIS_LEFT_X, -1.0)
	_bind_joy_axis("move_right", JOY_AXIS_LEFT_X, 1.0)
	_bind_joy_axis("move_up", JOY_AXIS_LEFT_Y, -1.0)
	_bind_joy_axis("move_down", JOY_AXIS_LEFT_Y, 1.0)
	_bind_joy_axis("aim_left", JOY_AXIS_RIGHT_X, -1.0)
	_bind_joy_axis("aim_right", JOY_AXIS_RIGHT_X, 1.0)
	_bind_joy_axis("aim_up", JOY_AXIS_RIGHT_Y, -1.0)
	_bind_joy_axis("aim_down", JOY_AXIS_RIGHT_Y, 1.0)
	for action in ["move_left", "move_right", "move_up", "move_down", "aim_left", "aim_right", "aim_up", "aim_down", "attack"]:
		InputMap.action_set_deadzone(action, 0.22)


func _bind_keys(action: String, keycodes: Array) -> void:
	if InputMap.has_action(action):
		InputMap.erase_action(action)
	InputMap.add_action(action)
	for code in keycodes:
		var ev := InputEventKey.new()
		ev.physical_keycode = int(code)
		InputMap.action_add_event(action, ev)


func _bind_joy_button(action: String, button: int) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	InputMap.action_add_event(action, ev)


func _bind_joy_axis(action: String, axis: int, value: float) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	InputMap.action_add_event(action, ev)


func _bind_mouse(action: String, button: int) -> void:
	if InputMap.has_action(action):
		InputMap.erase_action(action)
	InputMap.add_action(action)
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	InputMap.action_add_event(action, ev)

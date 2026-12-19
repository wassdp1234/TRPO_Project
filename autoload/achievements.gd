extends Node
## Достижения охотника: накопительная статистика профиля, условия открытия
## и награды пеплом (забираются вручную в профиле или кодексе).

signal changed

const PATH := "user://achievements.cfg"

## stat — ключ накопительной статистики, target — порог открытия.
const LIST := [
	{"id": "first_win", "name": "Первая печать", "desc": "Победить Архитектора Обета в обычном забеге.", "reward": 30, "stat": "wins", "target": 1},
	{"id": "no_shop_win", "name": "Аскеза", "desc": "Победить Архитектора, ни разу не купив предмет в лавке за забег.", "reward": 40, "stat": "no_shop_wins", "target": 1},
	{"id": "ascension_5", "name": "Договор крови", "desc": "Победить Архитектора на договоре сложности 5.", "reward": 80, "stat": "ascension5_wins", "target": 1},
	{"id": "daily_win", "name": "Герой дня", "desc": "Победить Архитектора в ежедневном забеге.", "reward": 35, "stat": "daily_wins", "target": 1},
	{"id": "weekly_win", "name": "Воля недели", "desc": "Победить Архитектора в еженедельном челлендже.", "reward": 50, "stat": "weekly_wins", "target": 1},
	{"id": "endless_10", "name": "В бесконечность", "desc": "Дойти до 10-й глубины Бесконечной пустоши.", "reward": 40, "stat": "best_endless", "target": 10},
	{"id": "kills_100", "name": "Пепельный жнец", "desc": "Убить 100 врагов (всего за все забеги).", "reward": 30, "stat": "kills", "target": 100},
	{"id": "elites_15", "name": "Охота на элиту", "desc": "Одолеть 15 элитных врагов и мини-боссов.", "reward": 35, "stat": "elites", "target": 15},
	{"id": "evolution_any", "name": "Новая форма", "desc": "Впервые активировать эволюцию приёма героя.", "reward": 25, "stat": "evolutions", "target": 1},
	{"id": "altars_10", "name": "Жажда риска", "desc": "Зачистить 10 алтарей риска.", "reward": 30, "stat": "altars", "target": 10},
	{"id": "perfect_10", "name": "Танец с пеплом", "desc": "Совершить 10 идеальных рывков.", "reward": 25, "stat": "dodges", "target": 10},
	{"id": "events_5", "name": "Странник дорог", "desc": "Пережить 5 событий-выборов на маршрутах.", "reward": 25, "stat": "events", "target": 5},
	{"id": "contracts_5", "name": "Исполнитель обетов", "desc": "Выполнить 5 контрактов локаций.", "reward": 30, "stat": "contracts", "target": 5},
	{"id": "rich_300", "name": "Золотая жила", "desc": "Закончить забег с 300+ золота в кошельке.", "reward": 30, "stat": "rich_runs", "target": 1},
]

var persist_enabled := true
var unlocked := {}
var claimed := {}
var stats := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	stats = default_stats()
	load_data()


func default_stats() -> Dictionary:
	return {
		"kills": 0, "elites": 0, "altars": 0, "dodges": 0, "events": 0, "contracts": 0,
		"evolutions": 0, "wins": 0, "no_shop_wins": 0, "ascension5_wins": 0,
		"daily_wins": 0, "weekly_wins": 0, "best_endless": 0, "rich_runs": 0,
		"runs_total": 0,
	}


func reset_memory() -> void:
	unlocked = {}
	claimed = {}
	stats = default_stats()
	changed.emit()


func get_def(id: String) -> Dictionary:
	for def in LIST:
		if str(def.get("id", "")) == id:
			return def
	return {}


func get_stat(key: String) -> int:
	return maxi(0, int(stats.get(key, 0)))


func progress(id: String) -> float:
	var def := get_def(id)
	if def.is_empty():
		return 0.0
	return clampf(float(get_stat(str(def.get("stat", "")))) / maxf(1.0, float(def.get("target", 1))), 0.0, 1.0)


func is_unlocked(id: String) -> bool:
	return bool(unlocked.get(id, false))


func is_claimed(id: String) -> bool:
	return bool(claimed.get(id, false))


func unlocked_count() -> int:
	var count := 0
	for def in LIST:
		if is_unlocked(str(def.get("id", ""))):
			count += 1
	return count


func unclaimed_count() -> int:
	var count := 0
	for def in LIST:
		var id := str(def.get("id", ""))
		if is_unlocked(id) and not is_claimed(id):
			count += 1
	return count


func claim(id: String) -> int:
	var def := get_def(id)
	if def.is_empty() or not is_unlocked(id) or is_claimed(id):
		return 0
	claimed[id] = true
	var reward := int(def.get("reward", 0))
	if reward > 0:
		Meta.earn(reward)
	save_data()
	changed.emit()
	return reward


func claim_all() -> int:
	var total := 0
	var changed_any := false
	for def in LIST:
		var id := str(def.get("id", ""))
		if not is_unlocked(id) or is_claimed(id):
			continue
		claimed[id] = true
		total += int(def.get("reward", 0))
		changed_any = true
	if total > 0:
		Meta.earn(total)
	if changed_any:
		save_data()
		changed.emit()
	return total


func _check_keys(keys: Array) -> Array[String]:
	var new_ids: Array[String] = []
	for key in keys:
		var skey := str(key)
		for def in LIST:
			var id := str(def.get("id", ""))
			if is_unlocked(id) or str(def.get("stat", "")) != skey:
				continue
			if float(get_stat(skey)) >= float(def.get("target", 1)):
				unlocked[id] = true
				new_ids.append(id)
	if not new_ids.is_empty():
		save_data()
		changed.emit()
	return new_ids


func _bump(key: String, amount: int = 1) -> void:
	stats[key] = int(stats.get(key, 0)) + amount


## Убийство врага; is_elite — элитный враг или мини-босс.
func event_kill(is_elite: bool = false) -> Array[String]:
	_bump("kills")
	if is_elite:
		_bump("elites")
	return _check_keys(["kills", "elites"])


func event_evolution() -> Array[String]:
	_bump("evolutions")
	return _check_keys(["evolutions"])


func event_altar() -> Array[String]:
	_bump("altars")
	return _check_keys(["altars"])


func event_perfect_dodge() -> Array[String]:
	_bump("dodges")
	return _check_keys(["dodges"])


func event_story() -> Array[String]:
	_bump("events")
	return _check_keys(["events"])


func event_contract() -> Array[String]:
	_bump("contracts")
	return _check_keys(["contracts"])


func event_endless(depth: int) -> Array[String]:
	if depth > get_stat("best_endless"):
		stats["best_endless"] = depth
	var ids := _check_keys(["best_endless"])
	save_data()
	changed.emit()
	return ids


## Итог завершённого забега (смерть, финал обычного/ежедневного/еженедельного забега).
func event_run(summary: Dictionary, victory: bool) -> Array[String]:
	_bump("runs_total")
	var char_id := str(summary.get("character", "knight"))
	_bump("runs_" + char_id)
	var daily := bool(summary.get("daily", false))
	var weekly := bool(summary.get("weekly", false))
	var endless := bool(summary.get("endless", false))
	var st: Variant = summary.get("stats", {})
	var items_bought := 0.0
	if st is Dictionary:
		items_bought = float((st as Dictionary).get("items_bought", 0.0))
	if victory and not endless:
		_bump("wins_" + char_id)
		if not daily and not weekly:
			_bump("wins")
			if items_bought <= 0.001:
				_bump("no_shop_wins")
			if int(summary.get("ascension", 0)) >= 5:
				_bump("ascension5_wins")
		elif daily:
			_bump("daily_wins")
		elif weekly:
			_bump("weekly_wins")
	if int(summary.get("gold", 0)) >= 300:
		stats["rich_runs"] = 1
	var ids := _check_keys(["wins", "no_shop_wins", "ascension5_wins", "daily_wins", "weekly_wins", "rich_runs"])
	save_data()
	changed.emit()
	return ids


func save_data(path: String = PATH) -> bool:
	if path == PATH and not persist_enabled:
		return false
	var cfg := ConfigFile.new()
	cfg.set_value("achievements", "unlocked", unlocked.duplicate(true))
	cfg.set_value("achievements", "claimed", claimed.duplicate(true))
	cfg.set_value("achievements", "stats", stats.duplicate(true))
	var err := cfg.save(path)
	if err != OK:
		push_warning("Не удалось сохранить достижения: %s" % error_string(err))
		return false
	return true


func load_data(path: String = PATH) -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return false
	unlocked = {}
	claimed = {}
	stats = default_stats()
	var raw_unlocked: Variant = cfg.get_value("achievements", "unlocked", {})
	if raw_unlocked is Dictionary:
		for key in raw_unlocked.keys():
			var id := str(key)
			if not get_def(id).is_empty():
				unlocked[id] = bool(raw_unlocked[key])
	var raw_claimed: Variant = cfg.get_value("achievements", "claimed", {})
	if raw_claimed is Dictionary:
		for key in raw_claimed.keys():
			var id2 := str(key)
			if unlocked.has(id2) and bool(raw_claimed[key]):
				claimed[id2] = true
	var raw_stats: Variant = cfg.get_value("achievements", "stats", {})
	if raw_stats is Dictionary:
		for key in raw_stats.keys():
			stats[str(key)] = maxi(0, int(raw_stats[key]))
	changed.emit()
	return true


func clear_data(path: String = PATH) -> void:
	if path == PATH and not persist_enabled:
		return
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

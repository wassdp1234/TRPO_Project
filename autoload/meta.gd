extends Node
## Постоянная прогрессия между забегами: «Пепел памяти» и вечные улучшения.
## Хранится отдельно от сохранения забега в user://meta.cfg.

signal changed

const CONFIG_PATH := "user://meta.cfg"

const UPGRADES := [
	{
		"id": "vitality",
		"name": "Живучесть",
		"desc": "+8 к максимальному здоровью",
		"stat": "max_hp",
		"per_rank": 8.0,
		"max_rank": 5,
		"costs": [20, 35, 55, 80, 110],
	},
	{
		"id": "might",
		"name": "Мощь",
		"desc": "+4% к урону",
		"stat": "damage_pct",
		"per_rank": 4.0,
		"max_rank": 5,
		"costs": [20, 35, 55, 80, 110],
	},
	{
		"id": "fortune",
		"name": "Фортуна",
		"desc": "+5% к золоту",
		"stat": "gold_pct",
		"per_rank": 5.0,
		"max_rank": 5,
		"costs": [20, 35, 55, 80, 110],
	},
]

## Наследие пепла: открываемые навсегда стартовые реликвии (добавляются в пул обычных забегов).
const SLOT_COUNT := 3
const UNLOCKS := [
	{"id": "relic_ember", "name": "Тлеющая искра", "relic_id": "ember", "cost": 60, "desc": "Новая стартовая реликвия: +25% опыта, +30 радиуса подбора."},
	{"id": "relic_aegis", "name": "Каменный панцирь", "relic_id": "aegis", "cost": 80, "desc": "Новая стартовая реликвия: +30 макс. HP, +2 брони."},
	{"id": "relic_fury", "name": "Ярость берсерка", "relic_id": "fury", "cost": 100, "desc": "Новая стартовая реликвия: +18% урона, +12% скорости атаки."},
	{"id": "relic_fate", "name": "Кости судьбы", "relic_id": "fate", "cost": 90, "desc": "Новая стартовая реликвия: +30% золота, +8% крита."},
]

var ash := 0
var ranks := {}
## Купленные навсегда наследия (id -> true) и выбранный слот сохранения (1–3).
var unlocks := {}
var active_slot := 1
## Выключается тестами, чтобы не трогать реальный прогресс игрока.
var persist_enabled := true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_data()


func get_upgrade(id: String) -> Dictionary:
	for upgrade in UPGRADES:
		if str(upgrade.get("id", "")) == id:
			return upgrade
	return {}


func get_rank(id: String) -> int:
	return maxi(0, int(ranks.get(id, 0)))


func max_rank(id: String) -> int:
	return int(get_upgrade(id).get("max_rank", 0))


## Стоимость следующего ранга или -1, если ранг максимальный.
func cost_for(id: String) -> int:
	var upgrade := get_upgrade(id)
	if upgrade.is_empty():
		return -1
	var rank := get_rank(id)
	var costs: Array = upgrade.get("costs", [])
	if rank >= int(upgrade.get("max_rank", 0)) or rank >= costs.size():
		return -1
	return int(costs[rank])


func bonuses() -> Dictionary:
	var out := {}
	for upgrade in UPGRADES:
		var rank := get_rank(str(upgrade.get("id", "")))
		if rank <= 0:
			continue
		var stat := str(upgrade.get("stat", ""))
		if stat.is_empty():
			continue
		out[stat] = float(out.get(stat, 0.0)) + float(upgrade.get("per_rank", 0.0)) * float(rank)
	return out


func get_unlock(id: String) -> Dictionary:
	for entry in UNLOCKS:
		if str(entry.get("id", "")) == id:
			return entry
	return {}


func has_unlock(id: String) -> bool:
	return bool(unlocks.get(id, false))


func unlock_cost(id: String) -> int:
	var entry := get_unlock(id)
	if entry.is_empty() or has_unlock(id):
		return -1
	return int(entry.get("cost", 0))


func buy_unlock(id: String) -> bool:
	var cost := unlock_cost(id)
	if cost < 0 or ash < cost:
		return false
	ash -= cost
	unlocks[id] = true
	save_data()
	changed.emit()
	return true


## Открытые стартовые реликвии из наследия (в порядке DB.RELIC_UNLOCK_ORDER).
func unlocked_relic_ids() -> Array[String]:
	var out: Array[String] = []
	for relic_id in DB.RELIC_UNLOCK_ORDER:
		if is_relic_unlocked(relic_id):
			out.append(relic_id)
	return out


func is_relic_unlocked(relic_id: String) -> bool:
	if not DB.RELIC_UNLOCK_ORDER.has(relic_id):
		return true
	for entry in UNLOCKS:
		if str(entry.get("relic_id", "")) == relic_id:
			return has_unlock(str(entry.get("id", "")))
	return false


func select_slot(slot: int) -> int:
	active_slot = clampi(slot, 1, SLOT_COUNT)
	save_data()
	changed.emit()
	return active_slot


func reset_memory() -> void:
	ash = 0
	ranks = {}
	unlocks = {}
	active_slot = 1


func earn(amount: int, path: String = CONFIG_PATH) -> void:
	if amount <= 0:
		return
	ash += amount
	save_data(path)
	changed.emit()


func buy(id: String) -> bool:
	var cost := cost_for(id)
	if cost < 0 or ash < cost:
		return false
	ash -= cost
	ranks[id] = get_rank(id) + 1
	save_data()
	changed.emit()
	return true


func save_data(path: String = CONFIG_PATH) -> bool:
	if path == CONFIG_PATH and not persist_enabled:
		return false
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "ash", ash)
	cfg.set_value("meta", "ranks", ranks.duplicate(true))
	cfg.set_value("meta", "unlocks", unlocks.duplicate(true))
	cfg.set_value("meta", "active_slot", active_slot)
	var err := cfg.save(path)
	if err != OK:
		push_warning("Не удалось сохранить пепел памяти: %s" % error_string(err))
		return false
	return true


func load_data(path: String = CONFIG_PATH) -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return false
	ash = maxi(0, int(cfg.get_value("meta", "ash", 0)))
	ranks.clear()
	var raw: Variant = cfg.get_value("meta", "ranks", {})
	if raw is Dictionary:
		for key in raw.keys():
			var id := str(key)
			if get_upgrade(id).is_empty():
				continue
			ranks[id] = clampi(int(raw[key]), 0, max_rank(id))
	unlocks = {}
	var raw_unlocks: Variant = cfg.get_value("meta", "unlocks", {})
	if raw_unlocks is Dictionary:
		for key2 in raw_unlocks.keys():
			var uid := str(key2)
			if get_unlock(uid).is_empty():
				continue
			if bool(raw_unlocks[key2]):
				unlocks[uid] = true
	active_slot = clampi(int(cfg.get_value("meta", "active_slot", 1)), 1, SLOT_COUNT)
	changed.emit()
	return true


func clear_data(path: String = CONFIG_PATH) -> void:
	if path == CONFIG_PATH and not persist_enabled:
		return
	if not FileAccess.file_exists(path):
		return
	var err := DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if err != OK:
		push_warning("Не удалось удалить пепел памяти: %s" % error_string(err))

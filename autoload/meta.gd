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

var ash := 0
var ranks := {}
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

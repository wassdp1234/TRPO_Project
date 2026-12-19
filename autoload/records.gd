extends Node
## Рекорды забегов, ежедневного режима и бесконечной пустоши (user://records.cfg).

const PATH := "user://records.cfg"

var persist_enabled := true
var data := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	data = default_data()
	load_records()


func default_data() -> Dictionary:
	return {
		"runs": 0, "wins": 0, "best_gold": 0, "best_kills": 0, "fastest_win": 0.0,
		"highest_ascension_win": -1, "best_endless": 0,
		"daily_date": "", "daily_best_gold": 0, "daily_fastest": 0.0, "daily_wins": 0,
		"weekly_key": "", "weekly_best_gold": 0, "weekly_fastest": 0.0, "weekly_wins": 0,
	}


func reset_memory() -> void:
	data = default_data()


func load_records(path: String = PATH) -> bool:
	if path == PATH and not persist_enabled:
		return false
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return false
	var defaults := default_data()
	for key in defaults.keys():
		if key in ["daily_date", "weekly_key"]:
			data[key] = str(cfg.get_value("records", key, ""))
		elif key in ["fastest_win", "daily_fastest", "weekly_fastest"]:
			data[key] = maxf(0.0, float(cfg.get_value("records", key, 0.0)))
		else:
			data[key] = int(cfg.get_value("records", key, defaults[key]))
	data["highest_ascension_win"] = maxi(-1, int(data.get("highest_ascension_win", -1)))
	return true


func save_records(path: String = PATH) -> bool:
	if path == PATH and not persist_enabled:
		return false
	var cfg := ConfigFile.new()
	for key in data.keys():
		cfg.set_value("records", key, data[key])
	var err := cfg.save(path)
	if err != OK:
		push_warning("Не удалось сохранить рекорды: %s" % error_string(err))
		return false
	return true


func clear_data(path: String = PATH) -> void:
	if path == PATH and not persist_enabled:
		return
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## Отправка завершённого или прерванного забега. Возвращает список новых рекордов.
func submit_run(summary: Dictionary, victory: bool) -> Array[String]:
	var flags: Array[String] = []
	if data.is_empty():
		data = default_data()
	var gold := int(summary.get("gold", 0))
	var kills := int(summary.get("kills", 0))
	var time_s := float(summary.get("time", 0.0))
	var asc := int(summary.get("ascension", 0))
	var daily := bool(summary.get("daily", false))
	var weekly := bool(summary.get("weekly", false))
	var is_endless := bool(summary.get("endless", false))
	data["runs"] = int(data.get("runs", 0)) + 1
	if gold > int(data.get("best_gold", 0)):
		data["best_gold"] = gold
		flags.append("Лучшее золото: %d" % gold)
	if kills > int(data.get("best_kills", 0)):
		data["best_kills"] = kills
		flags.append("Больше всех убийств: %d" % kills)
	if victory and not daily and not weekly and not is_endless:
		data["wins"] = int(data.get("wins", 0)) + 1
		if time_s > 0.0 and (float(data.get("fastest_win", 0.0)) <= 0.0 or time_s < float(data.get("fastest_win", 0.0))):
			data["fastest_win"] = time_s
			flags.append("Самое быстрое прохождение: %s" % format_time(time_s))
		if asc > int(data.get("highest_ascension_win", -1)):
			data["highest_ascension_win"] = asc
			flags.append("Победа на договоре сложности %d" % asc)
	if daily:
		var date_text := str(summary.get("daily_date", ""))
		if str(data.get("daily_date", "")) != date_text:
			data["daily_date"] = date_text
			data["daily_best_gold"] = 0
			data["daily_fastest"] = 0.0
			data["daily_wins"] = 0
		if gold > int(data.get("daily_best_gold", 0)):
			data["daily_best_gold"] = gold
			flags.append("Рекорд дня по золоту: %d" % gold)
		if victory and time_s > 0.0 and (float(data.get("daily_fastest", 0.0)) <= 0.0 or time_s < float(data.get("daily_fastest", 0.0))):
			data["daily_fastest"] = time_s
			flags.append("Лучшее время дня: %s" % format_time(time_s))
		if victory:
			data["daily_wins"] = int(data.get("daily_wins", 0)) + 1
	if weekly:
		var wkey := str(summary.get("weekly_key", ""))
		if str(data.get("weekly_key", "")) != wkey:
			data["weekly_key"] = wkey
			data["weekly_best_gold"] = 0
			data["weekly_fastest"] = 0.0
			data["weekly_wins"] = 0
		if gold > int(data.get("weekly_best_gold", 0)):
			data["weekly_best_gold"] = gold
			flags.append("Лучшее золото недели: %d" % gold)
		if victory and time_s > 0.0 and (float(data.get("weekly_fastest", 0.0)) <= 0.0 or time_s < float(data.get("weekly_fastest", 0.0))):
			data["weekly_fastest"] = time_s
			flags.append("Лучшее время недели: %s" % format_time(time_s))
		if victory:
			data["weekly_wins"] = int(data.get("weekly_wins", 0)) + 1
	save_records()
	return flags


## Обновление рекорда глубины бесконечной пустоши.
func submit_endless(depth: int) -> Array[String]:
	var flags: Array[String] = []
	if data.is_empty():
		data = default_data()
	if depth > int(data.get("best_endless", 0)):
		data["best_endless"] = depth
		flags.append("Рекорд бесконечности: глубина %d" % depth)
		save_records()
	return flags


func format_time(seconds: float) -> String:
	var total := int(round(maxf(0.0, seconds)))
	return "%02d:%02d" % [total / 60, total % 60]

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

var character_id := "knight"
var level := 1
var xp := 0
var gold := 0
var items: Array[Dictionary] = []
var bonuses := {}
var location_index := 0
var run_active := false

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

func start_run(new_character_id: String) -> void:
	character_id = new_character_id
	level = 1
	xp = 0
	gold = 0
	items.clear()
	bonuses.clear()
	pending_levelups = 0
	total_kills = 0
	total_earned_gold = 0
	total_xp = 0
	total_damage = 0.0
	location_index = 0
	run_active = true
	snapshot.clear()
	recalc_stats()
	_emit_all()
	save_checkpoint()


func start_location(index: int) -> void:
	location_index = clampi(index, 0, DB.LOCATIONS.size() - 1)
	run_active = true
	recalc_stats()
	_emit_all()
	save_checkpoint()


func save_checkpoint() -> void:
	snapshot = {
		"level": level,
		"xp": xp,
		"gold": gold,
		"items": items.duplicate(true),
		"bonuses": bonuses.duplicate(true),
		"location_index": location_index,
		"total_kills": total_kills,
		"total_earned_gold": total_earned_gold,
		"total_xp": total_xp,
		"total_damage": total_damage,
	}


func restore_checkpoint() -> void:
	if snapshot.is_empty():
		return
	level = int(snapshot.get("level", 1))
	xp = int(snapshot.get("xp", 0))
	gold = int(snapshot.get("gold", 0))
	items.clear()
	for it in snapshot.get("items", []):
		items.append(it.duplicate(true))
	bonuses = snapshot.get("bonuses", {}).duplicate(true)
	location_index = int(snapshot.get("location_index", location_index))
	total_kills = int(snapshot.get("total_kills", total_kills))
	total_earned_gold = int(snapshot.get("total_earned_gold", total_earned_gold))
	total_xp = int(snapshot.get("total_xp", total_xp))
	total_damage = float(snapshot.get("total_damage", total_damage))
	pending_levelups = 0
	recalc_stats()
	_emit_all()


func abandon_run() -> void:
	level = 1
	xp = 0
	gold = 0
	items.clear()
	bonuses.clear()
	pending_levelups = 0
	total_kills = 0
	total_earned_gold = 0
	total_xp = 0
	total_damage = 0.0
	location_index = 0
	run_active = false
	snapshot.clear()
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
	return 10 + (level - 1) * 8


func add_xp(raw_amount: float) -> void:
	if raw_amount <= 0.0:
		return
	var amount := int(round(raw_amount * float(stats.get("xp_mult", 1.0))))
	if amount <= 0:
		return
	xp += amount
	total_xp += amount
	var leveled := false
	while xp >= xp_need():
		xp -= xp_need()
		level += 1
		pending_levelups += 1
		leveled = true
	if leveled:
		recalc_stats()
	xp_changed.emit(xp, xp_need())
	if leveled:
		leveled_up.emit(level)


func apply_upgrade(upgrade: Dictionary) -> void:
	var char_cfg := DB.character(character_id)
	var mult := float(char_cfg.get("mods", {}).get("upgrade_mult", 1.0))
	for key in upgrade.get("stats", {}).keys():
		var value := float(upgrade["stats"][key]) * mult
		bonuses[key] = float(bonuses.get(key, 0.0)) + value
	pending_levelups = maxi(0, pending_levelups - 1)
	recalc_stats()
	message.emit("Улучшение: %s" % upgrade.get("name", "?"))


func get_level_options() -> Array[Dictionary]:
	return DB.random_upgrades(rng, 3)


## ---------------------------------------------------------------------------
## ЗОЛОТО И ПРЕДМЕТЫ
## ---------------------------------------------------------------------------

func add_gold(raw_amount: float) -> void:
	var amount := int(round(raw_amount * float(stats.get("gold_mult", 1.0))))
	if amount <= 0:
		return
	gold += amount
	total_earned_gold += amount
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
		message.emit("Аскет обращает предмет в опыт")
		return 2
	if character_id == "scavenger" and (source == "world" or source == "shop"):
		return 0
	if items.size() >= MAX_ITEMS:
		add_gold(20.0)
		message.emit("Инвентарь полон: предмет обращён в золото")
		return 3
	items.append({"id": item_id, "rarity": clampi(rarity, 0, 2)})
	recalc_stats()
	items_changed.emit()
	return 1


## Крафт: два предмета одной редкости → один предмет следующей редкости.
func craft_item() -> Dictionary:
	var chosen_rarity := -1
	for rarity in [0, 1]:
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


## ---------------------------------------------------------------------------
## ХАРАКТЕРИСТИКИ
## ---------------------------------------------------------------------------

func recalc_stats() -> void:
	var s := {
		"max_hp": 100.0 + 6.0 * float(level - 1),
		"damage": 10.0 + 1.2 * float(level - 1),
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
	}

	var char_cfg := DB.character(character_id)
	_merge_stats(s, char_cfg.get("mods", {}))
	for it in items:
		_merge_stats(s, DB.item_stats(str(it["id"]), int(it["rarity"])))
	_merge_stats(s, bonuses)

	var loc := DB.location(location_index)
	var lm: Dictionary = loc.get("mods", {})
	s.max_hp *= float(lm.get("player_hp_mult", 1.0))
	s.damage *= float(lm.get("player_damage_mult", 1.0))
	s.speed_pct += (float(lm.get("player_speed_mult", 1.0)) - 1.0) * 100.0
	s.xp_pct += (float(lm.get("xp_mult", 1.0)) - 1.0) * 100.0
	s.gold_pct += (float(lm.get("gold_mult", 1.0)) - 1.0) * 100.0
	s.loot_bonus += float(lm.get("loot_bonus", 0.0))

	var out := s.duplicate()
	out["max_hp"] = maxf(20.0, round(float(s["max_hp"])))
	out["damage"] = maxf(1.0, float(s["damage"]) * (1.0 + float(s["damage_pct"]) / 100.0))
	out["speed"] = BASE_SPEED * (1.0 + float(s["speed_pct"]) / 100.0)
	out["attack_speed"] = clampf(1.0 + float(s["attack_speed_pct"]) / 100.0, 0.25, 6.0)
	out["crit"] = clampf(float(s["crit"]), 0.0, 0.9)
	out["crit_mult"] = 1.8
	out["xp_mult"] = 1.0 + float(s["xp_pct"]) / 100.0
	out["gold_mult"] = 1.0 + float(s["gold_pct"]) / 100.0
	out["loot_chance"] = clampf(0.05 + float(s["loot_bonus"]), 0.0, 0.8)
	stats = out
	stats_changed.emit()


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
	return dmg * (1.0 + crit * (crit_mult - 1.0)) / cooldown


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
	_bind_mouse("attack", MOUSE_BUTTON_LEFT)


func _bind_keys(action: String, keycodes: Array) -> void:
	if InputMap.has_action(action):
		InputMap.erase_action(action)
	InputMap.add_action(action)
	for code in keycodes:
		var ev := InputEventKey.new()
		ev.physical_keycode = int(code)
		InputMap.action_add_event(action, ev)


func _bind_mouse(action: String, button: int) -> void:
	if InputMap.has_action(action):
		InputMap.erase_action(action)
	InputMap.add_action(action)
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	InputMap.action_add_event(action, ev)

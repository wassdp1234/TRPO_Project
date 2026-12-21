extends Control
## Финал: четыре печати сняты, итоги забега.

func _ready() -> void:
	Audio.play_music("menu", 1.2)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_build()


func _build() -> void:
	PaperUI.backdrop(self)

	var center := CenterContainer.new()
	UIKit.set_full_rect(center)
	add_child(center)

	var panel := PaperUI.frame(24)
	panel.custom_minimum_size = Vector2(880, 0)
	center.add_child(panel)

	var v := UIKit.vbox(8)
	panel.add_child(v)
	var title := UIKit.title("ВОРОТА ОТКРЫТЫ", 42, UIKit.ACCENT)
	PaperUI.title(title)
	v.add_child(title)
	v.add_child(PaperUI.crest(26))
	v.add_child(UIKit.label(
		"Последняя печать падает на плиты. Эхо ещё гуляет по лестнице,\nа внизу, за воротами, уже звонит кладбищенский колокол.",
		17, UIKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UIKit.spacer(6))

	var char_cfg := GameState.get_character()
	var rows := [
		["Персонаж", str(char_cfg.get("name", ""))],
		["Уровень", str(GameState.level)],
		["Убито врагов", str(GameState.total_kills)],
		["Золото добыто", str(GameState.total_earned_gold)],
		["Опыт получен", str(GameState.total_xp)],
		["Урон нанесён", str(int(round(GameState.total_damage)))],
		["Предметов в инвентаре", "%d / %d" % [GameState.items.size(), GameState.MAX_ITEMS]],
	]
	var grid := GridContainer.new()
	grid.columns = 2
	grid.custom_minimum_size = Vector2(460, 0)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 40)
	grid.add_theme_constant_override("v_separation", 4)
	v.add_child(grid)
	for row in rows:
		grid.add_child(UIKit.label(str(row[0]), 14, UIKit.MUTED))
		var value := UIKit.label(str(row[1]), 14, UIKit.TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
		value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(value)

	if not GameState.items.is_empty():
		v.add_child(UIKit.spacer(4))
		var names: Array[String] = []
		for view in GameState.inventory_views():
			names.append(str(view["name"]))
		var items_label := UIKit.label("С собой: %s" % ", ".join(names), 12, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		items_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(items_label)

	v.add_child(UIKit.spacer(8))
	var row := UIKit.hbox(12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	var again := UIKit.button("НОВЫЙ ЗАБЕГ", 17, UIKit.ACCENT, Vector2(300, 50))
	again.pressed.connect(_restart)
	PaperUI.button(again, true)
	row.add_child(again)
	var menu := UIKit.button("В ГЛАВНОЕ МЕНЮ", 15, UIKit.MUTED, Vector2(260, 50))
	menu.pressed.connect(_menu)
	PaperUI.button(menu)
	row.add_child(menu)


func _restart() -> void:
	Audio.click()
	GameState.abandon_run()
	get_tree().change_scene_to_file("res://scenes/character_select.tscn")


func _menu() -> void:
	Audio.click()
	GameState.abandon_run()
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")

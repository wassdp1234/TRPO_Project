extends Control
## Финал: четыре печати сняты, итоги забега.

func _ready() -> void:
	Audio.play_music("menu", 1.2)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_build()


func _build() -> void:
	_add_gradient()
	var backdrop := Control.new()
	backdrop.set_script(load("res://scripts/menu_backdrop.gd"))
	UIKit.set_full_rect(backdrop)
	backdrop.modulate = Color(1.0, 0.85, 0.7, 0.8)
	add_child(backdrop)

	var center := CenterContainer.new()
	UIKit.set_full_rect(center)
	add_child(center)

	var panel := UIKit.panel(Color(0.08, 0.07, 0.055, 0.96), Color(0.72, 0.56, 0.26), 12, 2)
	panel.custom_minimum_size = Vector2(880, 0)
	center.add_child(panel)

	var v := UIKit.vbox(8)
	panel.add_child(v)
	v.add_child(UIKit.label("ЧЕТЫРЕ ПЕЧАТИ · ОДИН ОБЕТ", 12, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UIKit.title("БАШНЯ ОТВЕЧАЕТ", 50, UIKit.ACCENT))
	v.add_child(UIKit.label(
		"Ты собрал четыре печати и снял четыре клятвы. Архитектор Обета повержен, и Башня открылась — но за дверью нет ни трона, ни награды.\n" +
		"Только пепел, который снова начинает шевелиться.\n\n" +
		"Путь окончен. Следующий начнётся с другого имени.",
		14, UIKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER))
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
	row.add_child(again)
	var menu := UIKit.button("В ГЛАВНОЕ МЕНЮ", 15, UIKit.MUTED, Vector2(260, 50))
	menu.pressed.connect(_menu)
	row.add_child(menu)


func _restart() -> void:
	Audio.click()
	GameState.abandon_run()
	get_tree().change_scene_to_file("res://scenes/character_select.tscn")


func _menu() -> void:
	Audio.click()
	GameState.abandon_run()
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func _add_gradient() -> void:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	grad.colors = PackedColorArray([Color(0.03, 0.025, 0.04), Color(0.10, 0.07, 0.06), Color(0.30, 0.16, 0.07)])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 16
	tex.height = 256
	tex.fill_from = Vector2(0, 0)
	tex.fill_to = Vector2(0, 1)
	var rect := TextureRect.new()
	rect.texture = tex
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	UIKit.set_full_rect(rect)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rect)

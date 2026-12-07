extends Control
## Главное меню.

var _howto_layer: Control


func _ready() -> void:
	Audio.play_music("menu", 1.0)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_build()


func _build() -> void:
	var gradient := _make_gradient()
	add_child(gradient)

	var backdrop := Control.new()
	backdrop.set_script(load("res://scripts/menu_backdrop.gd"))
	UIKit.set_full_rect(backdrop)
	add_child(backdrop)

	var center := CenterContainer.new()
	UIKit.set_full_rect(center)
	add_child(center)

	var v := UIKit.vbox(8)
	v.custom_minimum_size = Vector2(780, 0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(v)

	var tag := UIKit.label("2D ROGUELITE · ПРОТОТИП", 12, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(tag)
	var title := UIKit.title("ПЕПЕЛЬНЫЙ ОБЕТ", 64, UIKit.ACCENT)
	v.add_child(title)
	v.add_child(UIKit.label("Три печати. Три хранителя. Один путь.", 18, UIKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UIKit.spacer(10))

	var lore_panel := UIKit.panel(Color(0.055, 0.045, 0.075, 0.86), Color(0.3, 0.24, 0.36), 8)
	v.add_child(lore_panel)
	var lore := UIKit.label(
		"Мир сгорел. Пепел стёр имена, но не память.\n" +
		"Ты идёшь к Башне Обета: три локации, три хранителя, три печати.\n" +
		"Убей достаточно врагов, найди свой лут — или стань опытом для следующего.",
		14, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	lore_panel.add_child(lore)

	v.add_child(UIKit.spacer(8))
	var buttons := UIKit.vbox(8)
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(buttons)

	var start := UIKit.button("НАЧАТЬ ПУТЬ", 20, UIKit.ACCENT, Vector2(340, 54))
	start.pressed.connect(_on_start)
	buttons.add_child(start)

	var howto := UIKit.button("КАК ИГРАТЬ", 16, UIKit.MUTED, Vector2(340, 44))
	howto.pressed.connect(_on_howto)
	buttons.add_child(howto)

	var quit := UIKit.button("ВЫЙТИ", 14, UIKit.MUTED, Vector2(340, 38))
	quit.pressed.connect(func(): get_tree().quit())
	buttons.add_child(quit)

	v.add_child(UIKit.spacer(6))
	v.add_child(UIKit.label("4 персонажа · 3 локации · 3 босса · предметы, крафт, лавка", 12, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER))

	_build_howto()


func _make_gradient() -> TextureRect:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	grad.colors = PackedColorArray([Color(0.035, 0.03, 0.055), Color(0.09, 0.055, 0.10), Color(0.22, 0.10, 0.08)])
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
	return rect


func _on_start() -> void:
	Audio.click()
	GameState.abandon_run()
	Audio.play_music("menu", 0.4)
	get_tree().change_scene_to_file("res://scenes/character_select.tscn")


func _build_howto() -> void:
	_howto_layer = Control.new()
	UIKit.set_full_rect(_howto_layer)
	_howto_layer.visible = false
	_howto_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_howto_layer)
	_howto_layer.add_child(UIKit.dimmer(0.85))

	var center := CenterContainer.new()
	UIKit.set_full_rect(center)
	_howto_layer.add_child(center)
	var panel := UIKit.panel(UIKit.PANEL, UIKit.BORDER, 10, 2)
	panel.custom_minimum_size = Vector2(820, 0)
	center.add_child(panel)
	var v := UIKit.vbox(8)
	panel.add_child(v)
	v.add_child(UIKit.title("КАК ИГРАТЬ", 32, UIKit.ACCENT))
	var text := UIKit.label(
		"WASD — движение · ЛКМ — огонь в сторону курсора\n" +
		"Без ЛКМ персонаж сам стреляет в ближайшего врага.\n" +
		"SPACE — рывок с неуязвимостью · E — купить в лавке · TAB/ESC — инвентарь и пауза.\n\n" +
		"ЦЕЛЬ ЛОКАЦИИ\n" +
		"• Продержись по таймеру\n" +
		"• Уничтожь нужное число врагов\n" +
		"• Собери Печати с элитных Клятвоносцев\n" +
		"После выполнения цели открываются врата к боссу.\n\n" +
		"РОСТ\n" +
		"Опыт с врагов и предметов повышает уровень. Каждый уровень — выбор из трёх усилений.\n" +
		"Предметы: находки в локации, дроп с врагов, лавка за золото. Два предмета одной редкости можно скрафтить в один лучший.\n\n" +
		"ПЕРСОНАЖИ\n" +
		"Страж — танк с тяжёлым клинком. Следопыт — быстрые стрелы.\n" +
		"Мародёр — не подбирает найденное и не покупает, только выбивает лут из врагов.\n" +
		"Аскет — не использует предметы, но получает x2 опыта и x2 эффекта улучшений.",
		14, UIKit.TEXT)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(text)
	v.add_child(UIKit.spacer(4))
	var close := UIKit.button("ПОНЯТНО", 15, UIKit.ACCENT, Vector2(220, 44))
	close.pressed.connect(func(): _howto_layer.visible = false)
	var row := UIKit.hbox(0)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(close)
	v.add_child(row)


func _on_howto() -> void:
	Audio.click()
	_howto_layer.visible = true

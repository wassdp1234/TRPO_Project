extends Control

var appearance := {"hair": 0, "hair_color": 0, "color": 0, "eyes": 0}
var class_id := "knight"
var portrait: TextureRect
var rig := preload("res://scripts/paper_rig.gd").new()
var gear: Label
var description: Label
var heading: Label

func _ready() -> void:
	Audio.play_music("menu", 0.6)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	PaperUI.backdrop(self)
	var center := CenterContainer.new()
	UIKit.set_full_rect(center)
	add_child(center)
	var panel := PaperUI.frame(36)
	center.add_child(panel)
	var root := UIKit.vbox(9)
	panel.add_child(root)
	var top := UIKit.hbox(16)
	root.add_child(top)
	var back := PaperUI.menu_button(_back)
	top.add_child(back)
	var title := UIKit.title("Пробуждение вампира", 40, Color("f2ddaf"))
	title.add_theme_color_override("font_color", UIKit.GOLD)
	title.add_theme_constant_override("outline_size",3)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	top.add_child(UIKit.spacer(0, 130))
	root.add_child(PaperUI.crest())
	var row := UIKit.hbox(28)
	root.add_child(row)
	var left := UIKit.vbox(8)
	left.custom_minimum_size.x = 280
	row.add_child(left)
	left.add_child(PaperUI.caption("Причёска"))
	_add_choice(left, HeroAppearance.HAIRSTYLES, "hair")
	left.add_child(PaperUI.caption("Цвет волос"))
	_add_choice(left, HeroAppearance.HAIR_NAMES, "hair_color")
	left.add_child(PaperUI.caption("Оттенок кожи"))
	var swatches := UIKit.hbox(4)
	left.add_child(swatches)
	var skin_group := ButtonGroup.new()
	for i in HeroAppearance.COLORS.size():
		var swatch := Button.new()
		swatch.add_theme_color_override("font_color", PaperUI.INK)
		swatch.add_theme_color_override("font_pressed_color", PaperUI.INK)
		swatch.add_theme_color_override("font_hover_pressed_color", PaperUI.INK)
		swatch.add_theme_color_override("font_focus_color", PaperUI.INK)
		swatch.toggled.connect(func(active: bool): swatch.text = "✓" if active else "")
		swatch.custom_minimum_size = Vector2(42, 40)
		swatch.toggle_mode = true
		swatch.button_group = skin_group
		swatch.button_pressed = i == int(appearance.color)
		swatch.add_theme_stylebox_override("pressed", UIKit.stylebox(Color(HeroAppearance.COLORS[i]), Color("f5dfb8"), 20, 3))
		swatch.add_theme_stylebox_override("normal", UIKit.stylebox(Color(HeroAppearance.COLORS[i]), Color("241a1e"), 20, 2))
		swatch.tooltip_text = "Цвет %d" % (i + 1)
		swatch.pressed.connect(_set_choice.bind("color", i))
		swatches.add_child(swatch)
	left.add_child(PaperUI.caption("Глаза"))
	_add_choice(left, HeroAppearance.EYES, "eyes")
	var middle := UIKit.vbox(8)
	middle.custom_minimum_size.x = 320
	row.add_child(middle)
	heading = UIKit.title("", 24, Color("f3d9a8"))
	PaperUI.label(heading)
	middle.add_child(heading)
	add_child(rig)
	portrait = TextureRect.new()
	portrait.custom_minimum_size = Vector2(300, 330)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

	var stage := Control.new()
	stage.custom_minimum_size = Vector2(300, 330)
	middle.add_child(stage)
	var circle := TextureRect.new()
	circle.texture = preload("res://art/paper_vampire_stage.svg")
	circle.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	circle.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	UIKit.set_full_rect(circle)
	circle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(circle)
	UIKit.set_full_rect(portrait)
	stage.add_child(portrait)

	var right := UIKit.vbox(10)
	right.custom_minimum_size.x = 320
	row.add_child(right)
	right.add_child(PaperUI.caption("Класс"))
	var classes := UIKit.option(Vector2(320, 42))
	for id in DB.CHARACTER_ORDER:
		classes.add_item(str(DB.character(id).name))
	_style_choice(classes)
	classes.item_selected.connect(func(index: int): class_id = DB.CHARACTER_ORDER[index]; _refresh())
	right.add_child(classes)
	gear = PaperUI.caption("", 18)
	gear.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(gear)
	right.add_child(UIKit.spacer(8))
	right.add_child(PaperUI.caption("Особенность класса"))
	description = UIKit.label("", 15, UIKit.TEXT)
	description.custom_minimum_size.x = 320
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(description)
	var start := PaperUI.campaign_button("Пробудиться", 20, true, 52)
	start.pressed.connect(func(): GameState.start_run(class_id, appearance); get_tree().change_scene_to_file("res://scenes/location_select.tscn"))
	start.custom_minimum_size.x = 320
	start.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	root.add_child(start)
	_refresh()

func _style_choice(choice: OptionButton) -> void:
	choice.add_theme_font_override("font", PaperUI.font())
	choice.add_theme_font_size_override("font_size", 17)
	choice.add_theme_stylebox_override("normal", UIKit.button_style(Color("302432"), Color("846052"), 2))
	choice.add_theme_stylebox_override("hover", UIKit.button_style(Color("542839"), UIKit.GOLD, 2))
	var popup := choice.get_popup()
	popup.add_theme_stylebox_override("panel", UIKit.stylebox(UIKit.PANEL, UIKit.ACCENT, 2))
	popup.add_theme_stylebox_override("hover", UIKit.stylebox(PaperUI.RED, UIKit.ACCENT, 2))
	popup.add_theme_font_override("font", PaperUI.font())
	popup.add_theme_font_size_override("font_size", 17)


func _add_choice(parent: Control, options: Array, key: String) -> void:
	var choice := UIKit.option(Vector2(280, 42))
	for text in options:
		choice.add_item(str(text))
	_style_choice(choice)
	choice.item_selected.connect(func(index: int): _set_choice(key, index))
	parent.add_child(choice)

func _set_choice(key: String, index: int) -> void:
	Audio.click()
	appearance[key] = index
	_refresh()

func _refresh() -> void:
	rig.build(class_id,appearance,portrait,true)
	portrait.texture = rig.get_texture()
	heading.text = str(DB.character(class_id).name)
	var info: Array = HeroAppearance.ARMOR[class_id]
	gear.text = "Броня   ·   %s\nОружие   ·   %s" % [info[0], info[1]]
	description.text = str(DB.character(class_id).passive)

func _back() -> void:
	Audio.click()
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_back()

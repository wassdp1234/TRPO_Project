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
	var bg := TextureRect.new()
	bg.texture = preload("res://art/menu/graveyard.svg")
	bg.material = preload("res://art/menu/paper_background.tres")
	bg.modulate = Color(.55,.55,.65)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	UIKit.set_full_rect(bg)
	add_child(bg)
	var center := CenterContainer.new()
	UIKit.set_full_rect(center)
	add_child(center)
	var panel := PaperUI.campaign_panel(Color("222431"), Color("ad9290"),18)
	center.add_child(panel)
	var root := UIKit.vbox(14)
	panel.add_child(root)
	var top := UIKit.hbox(16)
	root.add_child(top)
	var back := PaperUI.campaign_button("← Назад", 15, false, 42)
	back.custom_minimum_size.x=150
	back.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	back.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/main_menu.tscn"))
	top.add_child(back)
	var title := UIKit.title("ПРОБУЖДЕНИЕ ВАМПИРА", 36, Color("f2ddaf"))
	PaperUI.title(title)
	title.add_theme_constant_override("outline_size",3)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var row := UIKit.hbox(24)
	root.add_child(row)
	var left := UIKit.vbox(10)
	left.custom_minimum_size.x = 280
	row.add_child(left)
	left.add_child(UIKit.label("ПРИЧЁСКА", 15, UIKit.GOLD))
	_add_choice(left, HeroAppearance.HAIRSTYLES, "hair")
	left.add_child(UIKit.label("ЦВЕТ ВОЛОС", 15, UIKit.GOLD))
	_add_choice(left, HeroAppearance.HAIR_NAMES, "hair_color")
	left.add_child(UIKit.label("ОТТЕНОК КОЖИ", 15, UIKit.GOLD))
	var swatches := UIKit.hbox(4)
	left.add_child(swatches)
	var skin_group := ButtonGroup.new()
	for i in HeroAppearance.COLORS.size():
		var swatch := Button.new()
		swatch.custom_minimum_size = Vector2(34, 36)
		swatch.toggle_mode = true
		swatch.button_group = skin_group
		swatch.button_pressed = i == int(appearance.color)
		swatch.add_theme_stylebox_override("pressed", UIKit.stylebox(Color(HeroAppearance.COLORS[i]), Color("f5dfb8"), 4, 3))
		swatch.add_theme_stylebox_override("normal", UIKit.stylebox(Color(HeroAppearance.COLORS[i]), Color("241a1e"), 4, 2))
		swatch.tooltip_text = "Цвет %d" % (i + 1)
		swatch.pressed.connect(_set_choice.bind("color", i))
		swatches.add_child(swatch)
	left.add_child(UIKit.label("ГЛАЗА", 15, UIKit.GOLD))
	_add_choice(left, HeroAppearance.EYES, "eyes")
	var middle := UIKit.vbox(8)
	middle.custom_minimum_size.x = 320
	row.add_child(middle)
	heading = UIKit.title("", 24, Color("f3d9a8"))
	PaperUI.title(heading)
	middle.add_child(heading)
	add_child(rig)
	portrait = TextureRect.new()
	portrait.custom_minimum_size = Vector2(300, 330)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var pedestal := PanelContainer.new()
	pedestal.add_theme_stylebox_override("panel", PaperUI.card(Color("34303e"), Color("89646d")))
	var stage := Control.new()
	stage.custom_minimum_size = Vector2(300, 330)
	pedestal.add_child(stage)
	var circle := TextureRect.new()
	circle.texture = preload("res://art/paper_vampire_stage.svg")
	circle.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	circle.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	UIKit.set_full_rect(circle)
	circle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(circle)
	UIKit.set_full_rect(portrait)
	stage.add_child(portrait)
	middle.add_child(pedestal)
	var right := UIKit.vbox(10)
	right.custom_minimum_size.x = 320
	row.add_child(right)
	right.add_child(UIKit.label("КЛАСС", 15, UIKit.GOLD))
	var classes := UIKit.option(Vector2(320, 42))
	for id in DB.CHARACTER_ORDER:
		classes.add_item(str(DB.character(id).name))
	PaperUI.button(classes)
	classes.item_selected.connect(func(index: int): class_id = DB.CHARACTER_ORDER[index]; _refresh())
	right.add_child(classes)
	gear = UIKit.label("", 17, Color("f3d9a8"))
	right.add_child(gear)
	description = UIKit.label("", 15, UIKit.TEXT)
	description.custom_minimum_size.x = 320
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(description)
	var start := PaperUI.campaign_button("ПРОБУДИТЬСЯ  →", 20, true, 52)
	start.pressed.connect(func(): GameState.start_run(class_id, appearance); get_tree().change_scene_to_file("res://scenes/location_select.tscn"))
	root.add_child(start)
	_refresh()

func _add_choice(parent: Control, options: Array, key: String) -> void:
	var choice := UIKit.option(Vector2(280, 42))
	for text in options:
		choice.add_item(str(text))
	PaperUI.button(choice)
	choice.item_selected.connect(func(index: int): _set_choice(key, index))
	parent.add_child(choice)

func _set_choice(key: String, index: int) -> void:
	Audio.click()
	appearance[key] = index
	_refresh()

func _refresh() -> void:
	rig.build(class_id,appearance,portrait,true)
	portrait.texture = rig.get_texture()
	heading.text = "ВАМПИР"
	var info: Array = HeroAppearance.ARMOR[class_id]
	gear.text = "БРОНЯ\n%s\n\nОРУЖИЕ\n%s" % [info[0], info[1]]
	description.text = str(DB.character(class_id).passive)

extends Control
## Выбор персонажа и старт забега.


func _ready() -> void:
	Audio.play_music("menu", 0.6)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_build()


func _build() -> void:
	_add_gradient()
	var backdrop := Control.new()
	backdrop.set_script(load("res://scripts/menu_backdrop.gd"))
	UIKit.set_full_rect(backdrop)
	backdrop.modulate = Color(0.8, 0.8, 0.9, 0.55)
	add_child(backdrop)

	var margin := MarginContainer.new()
	UIKit.set_full_rect(margin)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	add_child(margin)

	var v := UIKit.vbox(6)
	margin.add_child(v)

	var top := UIKit.hbox(10)
	v.add_child(top)
	var back := UIKit.button("← НАЗАД", 13, UIKit.MUTED, Vector2(150, 38))
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(_back)
	top.add_child(back)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	var meta := UIKit.label("ВЫБОР ПЕРСОНАЖА", 12, UIKit.MUTED)
	meta.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	meta.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(meta)

	v.add_child(UIKit.title("ВЫБЕРИ ПЕРСОНАЖА", 38, UIKit.ACCENT))
	if GameState.next_run_mode == "daily":
		v.add_child(UIKit.label("ЕЖЕДНЕВНЫЙ ЗАБЕГ  ·  СИД %d  ·  договор 0  ·  рекорды дня — в кодексе" % GameState.daily_seed(), 14, UIKit.ACCENT_2, HORIZONTAL_ALIGNMENT_CENTER))
	else:
		v.add_child(UIKit.label("Каждый идёт своим путём: модификаторы меняют и бой, и доступ к предметам.", 13, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER))

	var row := UIKit.hbox(12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(row)
	for id in DB.CHARACTER_ORDER:
		var cfg: Dictionary = DB.character(str(id))
		row.add_child(_make_card(cfg))
	if not Input.get_connected_joypads().is_empty() and row.get_child_count() > 0:
		var first: Control = row.get_child(0)
		first.grab_focus()

	v.add_child(UIKit.label("Выбор необратим до конца забега · предметы и золото переносятся между локациями", 11, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER))


func _make_card(cfg: Dictionary) -> Control:
	var accent: Color = cfg.get("color", UIKit.ACCENT)
	var card := Button.new()
	card.custom_minimum_size = Vector2(232, 456)
	card.focus_mode = Control.FOCUS_NONE
	card.add_theme_stylebox_override("normal", UIKit.stylebox(Color(0.09, 0.075, 0.12, 0.95), Color(0.26, 0.22, 0.34), 8, 1))
	card.add_theme_stylebox_override("hover", UIKit.stylebox(Color(0.13, 0.10, 0.17, 0.98), accent, 8, 2))
	card.add_theme_stylebox_override("pressed", UIKit.stylebox(Color(0.07, 0.06, 0.10, 0.98), accent, 8, 2))
	card.add_theme_stylebox_override("focus", UIKit.stylebox(Color(0, 0, 0, 0), accent, 8, 1))
	card.pressed.connect(_choose.bind(str(cfg["id"])))
	card.mouse_entered.connect(func(): Audio.sfx("click", -22.0, 1.6, 0.02))

	var content := UIKit.vbox(6)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.set_anchors_preset(Control.PRESET_FULL_RECT)
	content.offset_left = 14
	content.offset_right = -14
	content.offset_top = 12
	content.offset_bottom = -12
	card.add_child(content)

	var strip := ColorRect.new()
	strip.color = accent
	strip.custom_minimum_size = Vector2(0, 3)
	content.add_child(strip)

	var portrait := TextureRect.new()
	portrait.texture = load(str(cfg.get("sprite", "")))
	portrait.custom_minimum_size = Vector2(0, 94)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(portrait)

	content.add_child(UIKit.label(str(cfg.get("name", "")), 25, accent, HORIZONTAL_ALIGNMENT_CENTER))
	content.add_child(UIKit.label(str(cfg.get("role", "")), 12, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER))

	var mods := UIKit.label(_mods_text(cfg.get("mods", {})), 12, UIKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	mods.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(mods)

	var desc := UIKit.label(str(cfg.get("desc", "")), 12, UIKit.MUTED)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(desc)

	# Растяжка прижимает пассивку и кнопку к низу карточки, чтобы они
	# стояли на одной линии независимо от длины описания.
	var grow := Control.new()
	grow.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(grow)

	var passive_panel := UIKit.panel(Color(0.05, 0.04, 0.07, 0.75), accent.darkened(0.45), 5)
	content.add_child(passive_panel)
	var passive := UIKit.label(str(cfg.get("passive", "")), 11, accent)
	passive.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	passive_panel.add_child(passive)

	content.add_child(UIKit.label("[ ВЫБРАТЬ ]", 12, accent, HORIZONTAL_ALIGNMENT_CENTER))
	return card


func _mods_text(mods: Dictionary) -> String:
	var parts: Array[String] = []
	var order := ["max_hp", "damage_pct", "speed_pct", "attack_speed_pct", "crit", "regen", "magnet", "loot_bonus", "gold_pct", "xp_pct", "upgrade_mult"]
	for key in order:
		if not mods.has(key):
			continue
		var value := float(mods[key])
		match key:
			"max_hp":
				parts.append("%+d HP" % int(value))
			"crit":
				parts.append("%+.0f%% крит" % (value * 100.0))
			"loot_bonus":
				parts.append("%+.0f%% лут" % (value * 100.0))
			"gold_pct":
				parts.append("%+.0f%% золота" % value)
			"xp_pct":
				parts.append("%+.0f%% опыт" % value)
			"upgrade_mult":
				parts.append("×%.0f улучшения" % value)
			"damage_pct":
				parts.append("%+.0f%% урона" % value)
			"speed_pct":
				parts.append("%+.0f%% скорости" % value)
			"attack_speed_pct":
				parts.append("%+.0f%% скорости атаки" % value)
			"regen":
				parts.append("%+.1f HP/с" % value)
			"magnet":
				parts.append("%+.0f подбор" % value)
	return " · ".join(parts)


func _choose(id: String) -> void:
	Audio.click()
	GameState.start_run(id)
	get_tree().change_scene_to_file("res://scenes/location_select.tscn")


func _back() -> void:
	Audio.click()
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func _add_gradient() -> void:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	grad.colors = PackedColorArray([Color(0.035, 0.03, 0.05), Color(0.075, 0.05, 0.09), Color(0.16, 0.07, 0.08)])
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

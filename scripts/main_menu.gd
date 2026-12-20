extends Control
## Главное меню: продолжить забег, новый забег, настройки и справка.

var _howto_layer: Control
var _confirm_layer: Control
var _settings_panel: Control
var _first_button: Button
var _meta_layer: Control
var _meta_ash_label: Label
var _meta_rows: VBoxContainer
var _meta_button: Button
var _meta_close_button: Button
var _meta_tab := "upgrades"
var _meta_tab_buttons := {}
var _meta_about_label: Label
var _confirm_cancel: Button
var _howto_close: Button
var _help_tabs: Array[Button] = []
var _help_pages: Array[ScrollContainer] = []
## Модальное окно слотов сохранений и кнопка текущего слота.
var _slots_layer: Control
var _slots_rows: VBoxContainer

var _slots_close_button: Button
var _slots_button: Button
var _navigation: VBoxContainer
var _trials: VBoxContainer
var _trials_button: Button
var _daily_button: Button
var _pending_action: Callable
var _confirm_title: Label
var _confirm_text: Label
var _confirm_action: Button
var _last_entry: Button


func _ready() -> void:
	Audio.play_music("menu", 1.0)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	GameState.set_active_slot(Meta.active_slot)
	_build()
	_build_howto()
	_build_meta()
	_build_slots()
	_build_confirm()
	_settings_panel = preload("res://scripts/settings_panel.gd").new()
	add_child(_settings_panel)
	_settings_panel.connect("closed", _restore_focus)
	if _first_button != null and is_instance_valid(_first_button):
		_first_button.grab_focus()


func _build() -> void:
	var backdrop := TextureRect.new()
	backdrop.texture = preload("res://art/menu/chapel.png")
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.set_full_rect(backdrop)
	add_child(backdrop)
	var atmosphere := preload("res://scripts/paper_menu_atmosphere.gd").new()
	UIKit.set_full_rect(atmosphere)
	add_child(atmosphere)

	var shade := TextureRect.new()
	shade.texture = _fade(Color("100f1afc"), [0.0, 0.26, 0.54, 0.76], [0.18, 0.28, 0.0, 0.0])
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.set_full_rect(shade)
	add_child(shade)

	var frame := CenterContainer.new()
	UIKit.set_full_rect(frame)
	frame.anchor_right = 0.45
	add_child(frame)
	var column := UIKit.vbox(0)
	column.custom_minimum_size.x = 436
	frame.add_child(column)
	var saved := GameState.peek_run()
	var logo := UIKit.vbox(-18)
	column.add_child(logo)
	var title := UIKit.label("ПЕПЕЛЬНЫЙ", 61, PaperUI.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
	PaperUI.title(title)
	logo.add_child(title)
	var vow := UIKit.label("ОБЕТ", 77, PaperUI.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
	PaperUI.title(vow)
	vow.add_theme_color_override("font_color", Color("ffdb9f"))
	logo.add_child(vow)
	logo.add_child(PaperUI.crest(54))
	column.add_child(UIKit.spacer(8))

	_navigation = UIKit.vbox(2)
	column.add_child(_navigation)
	if not saved.is_empty():
		_first_button = _entry(_navigation, "Продолжить", _on_continue)
		var info := UIKit.label(_save_caption(saved), 13, UIKit.ACCENT, HORIZONTAL_ALIGNMENT_CENTER)
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_navigation.add_child(info)
	var start := _entry(_navigation, "Начать игру" if saved.is_empty() else "Новая игра", _on_start)
	if saved.is_empty():
		_first_button = start
	_trials_button = _entry(_navigation, "Испытания", _toggle_trials)
	_meta_button = _entry(_navigation, "Пепел памяти · %d" % Meta.ash, _on_meta)
	_entry(_navigation, "Профиль", _on_profile)
	_entry(_navigation, "Кодекс", _on_codex)
	_entry(_navigation, "Как играть", _on_howto)
	_entry(_navigation, "Настройки", _on_settings)
	_entry(_navigation, "Выйти", get_tree().quit)
	column.add_child(UIKit.spacer(18))
	_slots_button = _entry(column, "СЛОТ %d" % GameState.active_slot, _on_slots, 16)
	_slots_button.tooltip_text = "Выбрать слот сохранения"

	_trials = UIKit.vbox(8)
	_trials.visible = false
	_trials.custom_minimum_size.y = _navigation.get_combined_minimum_size().y + _slots_button.get_combined_minimum_size().y
	_trials.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(_trials)
	_trials.add_child(UIKit.label("ИСПЫТАНИЯ", 15, UIKit.ACCENT, HORIZONTAL_ALIGNMENT_CENTER))
	_daily_button = _entry(_trials, "Ежедневный забег", _on_daily)
	_trials.add_child(UIKit.label("Один маршрут для всех игроков на сегодня", 14, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	_trials.add_child(UIKit.spacer(12))
	_entry(_trials, "Испытание недели", _on_weekly)
	_trials.add_child(UIKit.label("Общий герой и маршрут на всю неделю", 14, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	_trials.add_child(UIKit.spacer(18))
	_entry(_trials, "Назад", _toggle_trials)


func _toggle_trials() -> void:
	Audio.click()
	_trials.visible = not _trials.visible
	_navigation.visible = not _trials.visible
	_slots_button.visible = not _trials.visible
	(_daily_button if _trials.visible else _trials_button).grab_focus()


func _fade(tint: Color, stops: Array, opacity: Array) -> GradientTexture2D:
	var texture := GradientTexture2D.new()
	var gradient := Gradient.new()
	var colors := PackedColorArray()
	for alpha in opacity:
		colors.append(Color(tint, tint.a * alpha))
	gradient.offsets = PackedFloat32Array(stops)
	gradient.colors = colors
	texture.gradient = gradient
	texture.width = 512
	texture.height = 1
	texture.fill_to = Vector2.RIGHT
	return texture


func _entry(parent: VBoxContainer, caption: String, action: Callable, points := 25) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 42
	button.add_theme_font_override("font", PaperUI.font())
	button.add_theme_font_size_override("font_size", points)
	button.add_theme_color_override("font_color", UIKit.ACCENT if points < 20 else PaperUI.PAPER)
	var ribbon := StyleBoxTexture.new()
	ribbon.texture = _fade(Color("a02e40"), [0.0, 0.32, 0.68, 1.0], [0.0, 0.94, 0.94, 0.0])
	for state in ["normal", "hover", "pressed", "focus"]:
		button.add_theme_stylebox_override(state, ribbon if state == "focus" else StyleBoxEmpty.new())
		if state != "normal":
			button.add_theme_color_override("font_" + state + "_color", Color("fff0cb"))
	button.mouse_entered.connect(func():
		if not _modal_open():
			button.grab_focus()
	)
	button.pressed.connect(func():
		if _modal_open():
			return
		_last_entry = button
		action.call()
	)
	parent.add_child(button)
	return button


func _modal_open() -> bool:
	return _slots_layer.visible or _howto_layer.visible or _confirm_layer.visible or _meta_layer.visible or _settings_panel.visible


func _save_caption(saved: Dictionary) -> String:
	var char_cfg := DB.character(str(saved.get("character_id", "knight")))
	var loc := DB.location(int(saved.get("location_index", 0)))
	return "%s · УР. %d · %s" % [
		str(char_cfg.get("name", "")),
		int(saved.get("level", 1)),
		str(loc.get("name", "")),
	]


func _on_start() -> void:
	_request_start(_start_new_run)


func _request_start(start: Callable) -> void:
	Audio.click()
	if GameState.has_saved_run():
		_confirm("Новый забег?", "Текущий забег в слоте %d будет заменён." % GameState.active_slot, "Начать заново", start)
		return
	start.call()


func _start_new_run() -> void:
	GameState.abandon_run()
	GameState.next_run_mode = "normal"
	Audio.play_music("menu", 0.4)
	get_tree().change_scene_to_file("res://scenes/character_select.tscn")


## Ежедневный забег: сид от текущей даты, договор 0, отдельные рекорды дня.
func _on_daily() -> void:
	_request_start(_start_daily)


func _start_daily() -> void:
	GameState.abandon_run()
	GameState.next_run_mode = "daily"
	Audio.play_music("menu", 0.4)
	get_tree().change_scene_to_file("res://scenes/character_select.tscn")


## Еженедельный челлендж: фиксированный герой и сид ISO-недели, договор 0.
func _on_weekly() -> void:
	_request_start(_start_weekly)


func _start_weekly() -> void:
	GameState.abandon_run()
	GameState.next_run_mode = "weekly"
	GameState.start_run(GameState.weekly_character_id())
	Audio.play_music("menu", 0.4)
	get_tree().change_scene_to_file("res://scenes/location_select.tscn")


func _on_codex() -> void:
	Audio.click()
	get_tree().change_scene_to_file("res://scenes/codex.tscn")


func _on_profile() -> void:
	Audio.click()
	get_tree().change_scene_to_file("res://scenes/profile.tscn")


func _on_slots() -> void:
	Audio.click()
	_refresh_slots()
	_slots_layer.visible = true
	_slots_layer.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_slots_layer, "modulate:a", 1.0, 0.15)
	if _slots_close_button != null:
		_slots_close_button.grab_focus()


func _close_slots() -> void:
	Audio.click()
	_slots_layer.visible = false
	_restore_focus()


func _build_slots() -> void:
	_slots_layer = Control.new()
	UIKit.set_full_rect(_slots_layer)
	_slots_layer.visible = false
	_slots_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_slots_layer)
	PaperUI.backdrop(_slots_layer)
	var center := CenterContainer.new()
	UIKit.set_full_rect(center)
	_slots_layer.add_child(center)
	var panel := PaperUI.frame()
	panel.custom_minimum_size = Vector2(900, 0)
	center.add_child(panel)
	var v := UIKit.vbox(9)
	panel.add_child(v)
	v.add_child(UIKit.title("Сохранения", 38, UIKit.GOLD))
	v.add_child(PaperUI.crest())
	_slots_rows = UIKit.vbox(6)
	v.add_child(_slots_rows)
	var row := UIKit.hbox(0)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	_slots_close_button = PaperUI.menu_button(_close_slots)
	row.add_child(_slots_close_button)


func _slot_mode_suffix(saved: Dictionary) -> String:
	if bool(saved.get("daily_run", false)):
		return "  ·  ежедневный"
	if bool(saved.get("weekly_run", false)):
		return "  ·  челлендж недели"
	if bool(saved.get("endless_mode", false)):
		return "  ·  бесконечность"
	return ""


func _refresh_slots() -> void:
	if _slots_rows == null:
		return

	for child in _slots_rows.get_children():
		_slots_rows.remove_child(child)
		child.queue_free()
	for slot in range(1, GameState.SAVE_SLOTS + 1):
		var saved: Dictionary = GameState.peek_run(GameState.slot_path(slot))
		var active := slot == GameState.active_slot
		var border := UIKit.ACCENT if active else Color(0.27, 0.23, 0.33)
		var row_panel := UIKit.panel(UIKit.PANEL_2 if active else Color(0.07, 0.06, 0.095, 0.92), border, 6, 2 if active else 1)
		_slots_rows.add_child(row_panel)
		var row := UIKit.hbox(10)
		row_panel.add_child(row)
		var texts := UIKit.vbox(1)
		texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(texts)
		texts.add_child(PaperUI.caption("Слот %d%s" % [slot, "  ·  выбран" if active else ""]))
		var info_text := "Пустой слот"
		if not saved.is_empty():
			info_text = "%s%s" % [_save_caption(saved), _slot_mode_suffix(saved)]
		texts.add_child(UIKit.label(info_text, 14, UIKit.TEXT if not saved.is_empty() else UIKit.MUTED))
		if not active:
			var select := PaperUI.tab("Выбрать", 130)
			select.pressed.connect(_select_slot.bind(slot))
			row.add_child(select)
		if not saved.is_empty():
			var remove := PaperUI.tab("Удалить", 126)
			remove.add_theme_color_override("font_color", UIKit.ACCENT_2)
			remove.pressed.connect(_confirm.bind("Удалить забег?", "Слот %d  ·  %s" % [slot, info_text], "Удалить", _delete_slot.bind(slot)))
			row.add_child(remove)


func _select_slot(slot: int) -> void:
	Audio.click()
	Meta.select_slot(slot)
	GameState.set_active_slot(slot)
	Audio.play_music("menu", 0.4)
	get_tree().reload_current_scene()


func _delete_slot(slot: int) -> void:
	Audio.click()
	GameState.clear_saved_run(GameState.slot_path(slot))
	if slot == GameState.active_slot:
		get_tree().reload_current_scene()
	else:
		_refresh_slots()
		_slots_close_button.grab_focus()


func _on_continue() -> void:
	Audio.click()
	if GameState.load_run():
		Audio.play_music("menu", 0.4)
		get_tree().change_scene_to_file("res://scenes/location_select.tscn")
	else:
		GameState.clear_saved_run()
		get_tree().reload_current_scene()


func _on_settings() -> void:
	Audio.click()
	_settings_panel.call("open")


func _build_meta() -> void:
	_meta_layer = Control.new()
	UIKit.set_full_rect(_meta_layer)
	_meta_layer.visible = false
	_meta_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_meta_layer)
	PaperUI.backdrop(_meta_layer)

	var center := CenterContainer.new()
	UIKit.set_full_rect(center)
	_meta_layer.add_child(center)
	var panel := PaperUI.frame()
	panel.custom_minimum_size = Vector2(900, 0)
	center.add_child(panel)
	var v := UIKit.vbox(9)
	panel.add_child(v)

	v.add_child(UIKit.title("Пепел памяти", 40, UIKit.GOLD))
	v.add_child(PaperUI.crest())
	_meta_ash_label = UIKit.label("", 18, UIKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(_meta_ash_label)
	_meta_tab_buttons.clear()
	var tabs_row := UIKit.hbox(8)
	tabs_row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(tabs_row)
	for tab_def in [{"id": "upgrades", "name": "Улучшения"}, {"id": "unlocks", "name": "Наследия пепла"}]:
		var tab_btn := PaperUI.tab(tab_def.name, 240)
		tab_btn.pressed.connect(_switch_meta_tab.bind(str(tab_def["id"])))
		tabs_row.add_child(tab_btn)
		_meta_tab_buttons[str(tab_def["id"])] = tab_btn
	_meta_about_label = UIKit.label("", 14, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_meta_about_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_meta_about_label)
	v.add_child(UIKit.spacer(2))

	_meta_rows = UIKit.vbox(6)
	v.add_child(_meta_rows)
	v.add_child(UIKit.spacer(4))

	var row := UIKit.hbox(0)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	_meta_close_button = PaperUI.campaign_button("В меню", 19, true, 44)
	_meta_close_button.custom_minimum_size.x = 230
	_meta_close_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_meta_close_button.pressed.connect(_close_meta)
	row.add_child(_meta_close_button)

	_refresh_meta()


func _on_meta() -> void:
	Audio.click()
	_refresh_meta()
	_meta_layer.visible = true
	_meta_layer.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_meta_layer, "modulate:a", 1.0, 0.15)
	if _meta_close_button != null:
		_meta_close_button.grab_focus()


func _close_meta() -> void:
	Audio.click()
	_meta_layer.visible = false
	_restore_focus()


func _restore_focus() -> void:
	if is_instance_valid(_last_entry) and _last_entry.is_visible_in_tree():
		_last_entry.grab_focus()
	else:
		_first_button.grab_focus()


func _switch_meta_tab(tab_id: String) -> void:
	Audio.click()
	_meta_tab = tab_id
	_refresh_meta()


func _refresh_meta() -> void:
	if _meta_ash_label == null:
		return
	_meta_ash_label.text = "Пепел в костре · %d" % Meta.ash
	if _meta_button != null:
		_meta_button.text = "Пепел памяти · %d" % Meta.ash
	if _meta_about_label != null:
		if _meta_tab == "unlocks":
			_meta_about_label.text = "Откройте новые стартовые реликвии для обычных и бесконечных забегов."
		else:
			_meta_about_label.text = "Побеждайте хранителей, чтобы получить пепел. Улучшения действуют во всех будущих забегах."
	for tab_id in _meta_tab_buttons.keys():
		var tab_btn: Button = _meta_tab_buttons[tab_id]
		PaperUI.select_tab(tab_btn, tab_id == _meta_tab)
	if _meta_rows == null:
		return
	for child in _meta_rows.get_children():
		_meta_rows.remove_child(child)
		child.queue_free()

	if _meta_tab == "unlocks":
		for entry in Meta.UNLOCKS:
			var uid := str(entry.get("id", ""))
			var owned := Meta.has_unlock(uid)
			var cost_u := Meta.unlock_cost(uid)
			var row_panel_u := PaperUI.campaign_panel(Color("302432"), Color("624650"), 10)
			_meta_rows.add_child(row_panel_u)
			var row_u := UIKit.hbox(12)
			row_panel_u.add_child(row_u)
			row_u.add_child(_meta_icon(uid))
			var texts_u := UIKit.vbox(1)
			texts_u.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row_u.add_child(texts_u)
			texts_u.add_child(PaperUI.caption(entry.name))
			var desc_u := UIKit.label(str(entry.desc).trim_prefix("Новая стартовая реликвия: "), 14, UIKit.TEXT)
			desc_u.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			texts_u.add_child(desc_u)
			if owned:
				row_u.add_child(PaperUI.caption("Открыто", 16))
			else:
				var affordable_u := Meta.ash >= cost_u
				var buy_u := _price_button(cost_u, affordable_u)
				buy_u.disabled = not affordable_u
				if affordable_u:
					buy_u.pressed.connect(_buy_unlock.bind(uid))
				row_u.add_child(buy_u)
		return

	for upgrade in Meta.UPGRADES:
		var id := str(upgrade.get("id", ""))
		var rank := Meta.get_rank(id)
		var max_r := int(upgrade.get("max_rank", 0))
		var cost := Meta.cost_for(id)
		var stat := str(upgrade.get("stat", ""))
		var total := float(upgrade.get("per_rank", 0.0)) * float(rank)
		var desc_text := str(upgrade.get("desc", ""))
		if rank > 0:
			desc_text += " · сейчас %s" % _meta_bonus_text(stat, total)

		var row_panel := PaperUI.campaign_panel(Color("302432"), Color("624650"), 10)
		_meta_rows.add_child(row_panel)
		var row := UIKit.hbox(12)
		row_panel.add_child(row)
		row.add_child(_meta_icon(id))
		var texts := UIKit.vbox(1)
		texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(texts)
		texts.add_child(PaperUI.caption("%s  ·  %d/%d" % [upgrade.name, rank, max_r]))
		var desc := UIKit.label(desc_text, 14, UIKit.TEXT)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		texts.add_child(desc)

		if cost < 0:
			row.add_child(PaperUI.caption("Максимум", 16))
		else:
			var affordable := Meta.ash >= cost
			var buy_button := _price_button(cost, affordable)
			buy_button.disabled = not affordable
			if affordable:
				buy_button.pressed.connect(_buy_meta.bind(id))
			row.add_child(buy_button)


func _meta_icon(id: String) -> TextureRect:
	const ICONS := {
		"vitality": preload("res://art/item_heart.svg"),
		"might": preload("res://art/item_fang.svg"),
		"fortune": preload("res://art/pickup_gold.svg"),
		"relic_ember": preload("res://art/item_crystal.svg"),
		"relic_aegis": preload("res://art/item_shell.svg"),
		"relic_fury": preload("res://art/item_glove.svg"),
		"relic_fate": preload("res://art/item_charm.svg"),
	}
	var icon := TextureRect.new()
	icon.texture = ICONS.get(id)
	icon.custom_minimum_size = Vector2(46, 46)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return icon


func _price_button(cost: int, affordable: bool) -> Button:
	var btn := PaperUI.campaign_button("%d пепла" % cost, 17, affordable, 40)
	btn.custom_minimum_size.x = 150
	btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return btn


func _buy_meta(id: String) -> void:
	if Meta.buy(id):
		Audio.sfx("craft", -5.0)
		_refresh_meta()
	else:
		Audio.click()


func _buy_unlock(id: String) -> void:
	if Meta.buy_unlock(id):
		Audio.sfx("legendary", -8.0, 1.15, 0.03)
		_refresh_meta()
	else:
		Audio.click()


func _meta_bonus_text(stat: String, value: float) -> String:
	match stat:
		"max_hp":
			return "+%.0f HP" % value
		_:
			return "+%.0f%%" % value


func _build_howto() -> void:
	_howto_layer = Control.new()
	UIKit.set_full_rect(_howto_layer)
	_howto_layer.visible = false
	_howto_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_howto_layer)
	_howto_close = PaperUI.menu_button(_close_howto)
	var hint := UIKit.label("Esc  ·  В меню", 14, UIKit.MUTED)
	var column := PaperUI.page(_howto_layer, "Как играть", hint, _howto_close)
	var tabs := UIKit.hbox(8)
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(tabs)
	for caption in ["Управление", "Герои", "Путь и сражения", "Улучшения"]:
		var button := PaperUI.tab(caption, 210)
		button.pressed.connect(_show_help_page.bind(_help_tabs.size()))
		tabs.add_child(button)
		_help_tabs.append(button)
		var scroll := PaperUI.entries()
		column.add_child(scroll)
		_help_pages.append(scroll)

	var controls := UIKit.vbox(5)
	controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_help_pages[0].add_child(controls)
	for binding in [
		["Действие", "Клавиатура и мышь", "Геймпад"],
		["Движение", "WASD или стрелки", "Левый стик"],
		["Прицел", "Мышь", "Правый стик"],
		["Атака", "Левая кнопка мыши", "RT"],
		["Умение", "Правая кнопка мыши", "RB"],
		["Рывок", "Пробел или Shift", "A"],
		["Взаимодействие", "E", "X"],
		["Инвентарь", "Tab или I", "Back"],
		["Пауза", "Esc", "Start"],
	]:
		var header := controls.get_child_count() == 0
		var strip := PaperUI.campaign_panel(Color("63273a") if header else Color("302432"), Color("624650"), 11)
		controls.add_child(strip)
		var row := UIKit.hbox(8)
		strip.add_child(row)
		for index in binding.size():
			var cell := UIKit.label(binding[index], 16, UIKit.GOLD if header or index == 0 else UIKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(cell)

	for id in DB.CHARACTER_ORDER:
		var hero := DB.character(id)
		_help_entry(1, hero.name, "%s  ·  %s\n%s" % [hero.role, hero.skill.name, hero.passive])
	_help_entry(2, "От пробуждения до врат", "Идите по стрелке к цели и победите стража у врат. Печать Хранителя сдерживает шквал ударов. После каждой второй атаки она слабеет. Золотое кольцо подскажет, когда ударить в ответ.")
	_help_entry(2, "Бой", "Цельтесь и удерживайте кнопку атаки. Во время рывка герой неуязвим. Пройдите рывком сквозь снаряд, чтобы на 3 секунды увеличить урон на 30%.")
	_help_entry(2, "По дороге", "У обелиска выберите один из трёх даров. На привале можно восстановить здоровье, усилить предмет или получить дар. На развилке выбирайте между боем за награду и тихой тропой с припасами.")
	_help_entry(2, "Сохранения и испытания", "Игра сохраняет забег между локациями. Слот можно сменить в главном меню. В ежедневном испытании у всех один маршрут, а в недельном ещё и общий герой. После финала можно продолжить путь в бесконечном режиме.")
	_help_entry(3, "Уровни и лавка", "При повышении уровня выберите одно из четырёх усилений. В лавке клавиши 1–4 покупают предметы, R обновляет ассортимент за золото. Продать предмет можно в инвентаре.")
	_help_entry(3, "Предметы и наборы", "Объедините два предмета одной редкости, чтобы получить предмет рангом выше. Три предмета одной темы дают бонус набора. Свойства предметов и наборов перечислены в кодексе.")
	_help_entry(3, "Эволюция атаки", "Победите Стражника врат и соберите два легендарных предмета. Кровавому магу для эволюции нужны три дара обелисков.")
	_help_entry(3, "Пепел памяти", "За победы над хранителями и за достижения вы получаете пепел. Заберите награды в профиле или кодексе. В главном меню потратьте пепел на постоянные улучшения и новые реликвии.")


func _help_entry(page: int, heading: String, description: String) -> void:
	var scroll := _help_pages[page]
	if scroll.get_child_count(false) == 0:
		var list := UIKit.vbox(7)
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(list)
	var panel := PaperUI.campaign_panel(Color("302432"), Color("624650"), 5 if page == 1 else 10)
	scroll.get_child(0).add_child(panel)
	var content := UIKit.vbox(2)
	panel.add_child(content)
	content.add_child(PaperUI.caption(heading))
	var body := UIKit.label(description, 15, UIKit.TEXT)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(body)


func _show_help_page(index: int) -> void:
	for i in _help_tabs.size():
		PaperUI.select_tab(_help_tabs[i], i == index)
		_help_pages[i].visible = i == index
	_help_pages[index].scroll_vertical = 0


func _build_confirm() -> void:
	_confirm_layer = Control.new()
	UIKit.set_full_rect(_confirm_layer)
	_confirm_layer.visible = false
	_confirm_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_confirm_layer)
	_confirm_layer.add_child(UIKit.dimmer(0.88))

	var center := CenterContainer.new()
	UIKit.set_full_rect(center)
	_confirm_layer.add_child(center)
	var panel := PaperUI.frame()
	panel.custom_minimum_size = Vector2(720, 0)
	center.add_child(panel)
	var v := UIKit.vbox(10)
	panel.add_child(v)
	_confirm_title = UIKit.title("", 36, UIKit.GOLD)
	v.add_child(_confirm_title)
	v.add_child(PaperUI.crest())
	_confirm_text = UIKit.label("", 16, UIKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_confirm_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_confirm_text)
	v.add_child(UIKit.spacer(6))
	var row := UIKit.hbox(12)
	v.add_child(row)
	_confirm_cancel = PaperUI.campaign_button("Отмена", 18)
	_confirm_cancel.pressed.connect(_cancel_confirm)
	row.add_child(_confirm_cancel)
	_confirm_action = PaperUI.campaign_button("", 18, true)
	_confirm_action.pressed.connect(func():
		Audio.click()
		_confirm_layer.visible = false
		_pending_action.call()
	)
	row.add_child(_confirm_action)


func _confirm(heading: String, message: String, action_label: String, action: Callable) -> void:
	_confirm_title.text = heading
	_confirm_text.text = message
	_confirm_action.text = action_label
	_pending_action = action
	_confirm_layer.visible = true
	_confirm_cancel.grab_focus()


func _on_howto() -> void:
	Audio.click()
	_howto_layer.visible = true
	_show_help_page(0)
	_howto_close.grab_focus()


func _close_howto() -> void:
	Audio.click()
	_howto_layer.visible = false
	_restore_focus()


func _cancel_confirm() -> void:
	Audio.click()
	_confirm_layer.visible = false
	if _slots_layer.visible:
		_slots_close_button.grab_focus()
	else:
		_restore_focus()


func _unhandled_input(event: InputEvent) -> void:
	if not (event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")):
		return
	if _confirm_layer.visible:
		_cancel_confirm()
	elif _slots_layer.visible:
		_close_slots()
	elif _meta_layer.visible:
		_close_meta()
	elif _howto_layer.visible:
		_close_howto()
	elif _trials.visible and not _settings_panel.visible:
		_toggle_trials()
	else:
		return
	get_viewport().set_input_as_handled()

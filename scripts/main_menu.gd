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
## Модальное окно слотов сохранений и кнопка текущего слота.
var _slots_layer: Control
var _slots_rows: VBoxContainer
var _slots_active_label: Label
var _slots_close_button: Button
var _slots_button: Button


func _ready() -> void:
	Audio.play_music("menu", 1.0)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	GameState.set_active_slot(Meta.active_slot)
	_build()
	_build_howto()
	_build_confirm()
	_build_meta()
	_build_slots()
	_settings_panel = preload("res://scripts/settings_panel.gd").new()
	add_child(_settings_panel)
	_settings_panel.connect("closed", _restore_focus)
	if _first_button != null and is_instance_valid(_first_button):
		_first_button.grab_focus()


func _build() -> void:
	var backdrop := TextureRect.new()
	backdrop.texture = preload("res://art/menu/graveyard.svg")
	backdrop.material = preload("res://art/menu/paper_background.tres")
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.set_full_rect(backdrop)
	add_child(backdrop)
	var atmosphere := preload("res://scripts/paper_menu_atmosphere.gd").new()
	UIKit.set_full_rect(atmosphere)
	add_child(atmosphere)

	# One persistent navigation panel, with gameplay first and utilities below.
	var frame := MarginContainer.new()
	UIKit.set_full_rect(frame)
	frame.anchor_right=.43
	frame.offset_left=34
	frame.offset_right=-12
	frame.offset_top=23
	frame.offset_bottom=-23
	add_child(frame)
	var panel := PaperUI.campaign_panel(Color(0.11,0.105,0.16,0.96),Color("ad9290"),20)
	frame.add_child(panel)
	var v := UIKit.vbox(9)
	panel.add_child(v)
	var top := UIKit.hbox(10)
	v.add_child(top)
	var edition := UIKit.label("ПУТЬ ВАМПИРА",12,Color("d4b68f"))
	PaperUI.label(edition)
	edition.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	edition.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	top.add_child(edition)
	_slots_button=PaperUI.campaign_button("СЛОТ %d" % GameState.active_slot,13,false,33)
	_slots_button.size_flags_horizontal=Control.SIZE_SHRINK_END
	_slots_button.custom_minimum_size.x=96
	_slots_button.tooltip_text="Выбрать слот сохранения"
	_slots_button.pressed.connect(_on_slots)
	top.add_child(_slots_button)

	var title := UIKit.label("ПЕПЕЛЬНЫЙ\nОБЕТ",44,PaperUI.PAPER)
	PaperUI.title(title)
	title.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
	title.add_theme_constant_override("outline_size",3)
	title.add_theme_constant_override("line_spacing",-3)
	v.add_child(title)
	var subtitle := UIKit.label("Кровь помнит. Ночь ждёт.",15,Color("c9b9b1"))
	PaperUI.label(subtitle)
	v.add_child(subtitle)
	v.add_child(UIKit.spacer(8))
	var saved := GameState.peek_run()
	if not saved.is_empty():
		var continue_button:=PaperUI.campaign_button("ПРОДОЛЖИТЬ ПУТЬ  →",20,true,53)
		continue_button.pressed.connect(_on_continue)
		v.add_child(continue_button)
		_first_button=continue_button
		var info:=UIKit.label(_save_caption(saved),12,Color("bfb4ab"))
		info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		v.add_child(info)
	var start:=PaperUI.campaign_button("ИГРАТЬ  →" if saved.is_empty() else "НОВАЯ ИГРА",20 if saved.is_empty() else 16,saved.is_empty(),53 if saved.is_empty() else 39)
	start.pressed.connect(_on_start)
	v.add_child(start)
	if _first_button==null:
		_first_button=start

	v.add_child(UIKit.spacer(5))
	var modes:=UIKit.label("РЕЖИМЫ",12,Color("c7ab8b"))
	PaperUI.label(modes)
	v.add_child(modes)
	var mode_row:=UIKit.hbox(8)
	v.add_child(mode_row)
	var daily:=PaperUI.campaign_button("Ежедневный забег",15,false,43)
	daily.tooltip_text="Общий сид дня, отдельные рекорды"
	daily.pressed.connect(_on_daily)
	mode_row.add_child(daily)
	var weekly:=PaperUI.campaign_button("Челлендж недели",15,false,43)
	weekly.tooltip_text="Фиксированный герой и общий сид недели"
	weekly.pressed.connect(_on_weekly)
	mode_row.add_child(weekly)
	v.add_child(UIKit.spacer(4))
	var options:=UIKit.label("ПОДГОТОВКА И СПРАВКА",12,Color("c7ab8b"))
	PaperUI.label(options)
	v.add_child(options)
	var grid:=GridContainer.new()
	grid.columns=2
	grid.add_theme_constant_override("h_separation",8)
	grid.add_theme_constant_override("v_separation",7)
	v.add_child(grid)
	var profile:=PaperUI.campaign_button("Профиль",15,false,42)
	profile.pressed.connect(_on_profile)
	grid.add_child(profile)
	var codex:=PaperUI.campaign_button("Кодекс",15,false,42)
	codex.pressed.connect(_on_codex)
	grid.add_child(codex)
	_meta_button=PaperUI.campaign_button("Пепел памяти · %d" % Meta.ash,14,false,42)
	_meta_button.pressed.connect(_on_meta)
	grid.add_child(_meta_button)
	var howto:=PaperUI.campaign_button("Как играть",15,false,42)
	howto.pressed.connect(_on_howto)
	grid.add_child(howto)
	var flexible:=Control.new()
	flexible.size_flags_vertical=Control.SIZE_EXPAND_FILL
	v.add_child(flexible)
	var separator:=ColorRect.new()
	separator.color=Color("645b6d")
	separator.custom_minimum_size.y=1
	v.add_child(separator)
	var footer:=UIKit.hbox(8)
	v.add_child(footer)
	var settings:=PaperUI.campaign_button("Настройки",15,false,42)
	settings.pressed.connect(_on_settings)
	footer.add_child(settings)
	var exit:=PaperUI.campaign_button("Выйти",15,false,42)
	exit.pressed.connect(func():get_tree().quit())
	footer.add_child(exit)

	# Descriptive caption belongs to the illustration, outside navigation.
	var caption_frame:=MarginContainer.new()
	caption_frame.anchor_left=.46
	caption_frame.anchor_right=1
	caption_frame.anchor_top=1
	caption_frame.anchor_bottom=1
	caption_frame.offset_left=25
	caption_frame.offset_right=-32
	caption_frame.offset_top=-100
	caption_frame.offset_bottom=-23
	caption_frame.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(caption_frame)
	var caption:=PaperUI.campaign_panel(Color(0.10,0.11,0.16,.85),Color("a69790"),10)
	caption.mouse_filter=Control.MOUSE_FILTER_IGNORE
	caption_frame.add_child(caption)
	var text:=UIKit.vbox(4)
	caption.add_child(text)
	var place:=UIKit.label("КЛАДБИЩЕ ТИХОЙ НОЧИ",21,PaperUI.PAPER,HORIZONTAL_ALIGNMENT_CENTER)
	PaperUI.label(place)
	text.add_child(place)
	text.add_child(UIKit.label("Первая локация · пробуждение вампира",12,Color("c0b4a9"),HORIZONTAL_ALIGNMENT_CENTER))

func _save_caption(saved: Dictionary) -> String:
	var char_cfg := DB.character(str(saved.get("character_id", "knight")))
	var loc := DB.location(int(saved.get("location_index", 0)))
	return "%s · УР. %d · %s" % [
		str(char_cfg.get("name", "")),
		int(saved.get("level", 1)),
		str(loc.get("name", "")),
	]


func _on_start() -> void:
	Audio.click()
	if GameState.has_saved_run():
		_confirm_layer.visible = true
		if not Input.get_connected_joypads().is_empty() and _confirm_cancel != null:
			_confirm_cancel.grab_focus()
		return
	_start_new_run()


func _start_new_run() -> void:
	GameState.abandon_run()
	GameState.next_run_mode = "normal"
	Audio.play_music("menu", 0.4)
	get_tree().change_scene_to_file("res://scenes/character_select.tscn")


## Ежедневный забег: сид от текущей даты, договор 0, отдельные рекорды дня.
func _on_daily() -> void:
	Audio.click()
	GameState.abandon_run()
	GameState.next_run_mode = "daily"
	Audio.play_music("menu", 0.4)
	get_tree().change_scene_to_file("res://scenes/character_select.tscn")


## Еженедельный челлендж: фиксированный герой и сид ISO-недели, договор 0.
func _on_weekly() -> void:
	Audio.click()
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
	_slots_layer.add_child(UIKit.dimmer(0.9))
	var center := CenterContainer.new()
	UIKit.set_full_rect(center)
	_slots_layer.add_child(center)
	var panel := UIKit.panel(UIKit.PANEL, UIKit.ACCENT_2, 10, 2)
	panel.custom_minimum_size = Vector2(800, 0)
	center.add_child(panel)
	var v := UIKit.vbox(9)
	panel.add_child(v)
	v.add_child(UIKit.title("СОХРАНЕНИЯ", 32, UIKit.ACCENT_2))
	_slots_active_label = UIKit.label("", 14, UIKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(_slots_active_label)
	var about := UIKit.label("Три независимых слота забегов. Выберите слот, чтобы продолжить путь или начать новый забег в нём.", 12, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(about)
	_slots_rows = UIKit.vbox(6)
	v.add_child(_slots_rows)
	var row := UIKit.hbox(0)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	_slots_close_button = UIKit.button("ЗАКРЫТЬ", 15, UIKit.ACCENT, Vector2(220, 42))
	_slots_close_button.pressed.connect(_close_slots)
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
	_slots_active_label.text = "АКТИВНЫЙ СЛОТ: %d из %d  ·  выбранный слот используется для «Продолжить путь» и «Новый забег»" % [GameState.active_slot, GameState.SAVE_SLOTS]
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
		texts.add_child(UIKit.label("СЛОТ %d%s" % [slot, "  ·  АКТИВЕН" if active else ""], 14, UIKit.ACCENT if active else UIKit.TEXT))
		var info_text := "Пустой слот — можно начать новый забег"
		if not saved.is_empty():
			info_text = "%s%s" % [_save_caption(saved), _slot_mode_suffix(saved)]
		texts.add_child(UIKit.label(info_text, 12, UIKit.TEXT if not saved.is_empty() else UIKit.MUTED))
		var select_btn := UIKit.button("АКТИВЕН" if active else "ВЫБРАТЬ", 12, UIKit.MUTED if active else UIKit.ACCENT, Vector2(128, 36))
		select_btn.disabled = active
		if not active:
			select_btn.pressed.connect(_select_slot.bind(slot))
		row.add_child(select_btn)
		var delete_btn := UIKit.button("УДАЛИТЬ", 12, UIKit.DANGER if not saved.is_empty() else UIKit.MUTED, Vector2(118, 36))
		delete_btn.disabled = saved.is_empty()
		if not saved.is_empty():
			delete_btn.pressed.connect(_delete_slot.bind(slot))
		row.add_child(delete_btn)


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
	_meta_layer.add_child(UIKit.dimmer(0.9))

	var center := CenterContainer.new()
	UIKit.set_full_rect(center)
	_meta_layer.add_child(center)
	var panel := UIKit.panel(UIKit.PANEL, UIKit.ACCENT_2, 10, 2)
	panel.custom_minimum_size = Vector2(900, 0)
	center.add_child(panel)
	var v := UIKit.vbox(9)
	panel.add_child(v)

	v.add_child(UIKit.title("ПЕПЕЛ ПАМЯТИ", 34, UIKit.ACCENT_2))
	_meta_ash_label = UIKit.label("", 18, UIKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(_meta_ash_label)
	_meta_tab_buttons.clear()
	var tabs_row := UIKit.hbox(8)
	tabs_row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(tabs_row)
	for tab_def in [{"id": "upgrades", "name": "УЛУЧШЕНИЯ"}, {"id": "unlocks", "name": "НАСЛЕДИЯ ПЕПЛА"}]:
		var tab_btn := UIKit.button(str(tab_def["name"]), 12, UIKit.MUTED, Vector2(220, 36))
		tab_btn.pressed.connect(_switch_meta_tab.bind(str(tab_def["id"])))
		tabs_row.add_child(tab_btn)
		_meta_tab_buttons[str(tab_def["id"])] = tab_btn
	_meta_about_label = UIKit.label("", 12, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_meta_about_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_meta_about_label)
	v.add_child(UIKit.spacer(2))

	_meta_rows = UIKit.vbox(6)
	v.add_child(_meta_rows)
	v.add_child(UIKit.spacer(4))

	var row := UIKit.hbox(0)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	_meta_close_button = UIKit.button("ЗАКРЫТЬ", 15, UIKit.ACCENT, Vector2(220, 44))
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
	if _first_button != null and is_instance_valid(_first_button):
		_first_button.grab_focus()


func _switch_meta_tab(tab_id: String) -> void:
	Audio.click()
	_meta_tab = tab_id
	_refresh_meta()


func _refresh_meta() -> void:
	if _meta_ash_label == null:
		return
	_meta_ash_label.text = "В КОСТРЕ:  %d пепла" % Meta.ash
	if _meta_button != null:
		_meta_button.text = "Пепел памяти · %d" % Meta.ash
	if _meta_about_label != null:
		if _meta_tab == "unlocks":
			_meta_about_label.text = "Наследия открываются навсегда: новые стартовые реликвии добавляются\nв пул обычных и бесконечных забегов (в ежедневных и недельных — только базовые)."
		else:
			_meta_about_label.text = "Пепел остаётся после побед над хранителями. Вечные улучшения действуют\nво всех следующих забегах и сохраняются отдельно от текущего забега."
	for tab_id in _meta_tab_buttons.keys():
		var tab_btn: Button = _meta_tab_buttons[tab_id]
		tab_btn.add_theme_color_override("font_color", UIKit.ACCENT if str(tab_id) == _meta_tab else UIKit.MUTED)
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
			var row_panel_u := UIKit.panel(UIKit.PANEL_2, Color(0.27, 0.23, 0.33), 6)
			_meta_rows.add_child(row_panel_u)
			var row_u := UIKit.hbox(12)
			row_panel_u.add_child(row_u)
			var texts_u := UIKit.vbox(1)
			texts_u.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row_u.add_child(texts_u)
			texts_u.add_child(UIKit.label("%s  ·  %s" % [str(entry.get("name", "")), ("ОТКРЫТО" if owned else "наследие")], 15, UIKit.GOLD if owned else UIKit.ACCENT_2))
			var desc_u := UIKit.label(str(entry.get("desc", "")), 12, UIKit.MUTED)
			desc_u.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			texts_u.add_child(desc_u)
			texts_u.add_child(UIKit.label("Реликвия: %s — %s" % [str(DB.relic(str(entry.get("relic_id", ""))).get("name", "")), str(DB.relic(str(entry.get("relic_id", ""))).get("desc", ""))], 11, UIKit.GOLD))
			if owned:
				var owned_btn := UIKit.button("ОТКРЫТО", 13, UIKit.GOLD, Vector2(150, 38))
				owned_btn.disabled = true
				row_u.add_child(owned_btn)
			else:
				var affordable_u := Meta.ash >= cost_u
				var buy_u := UIKit.button("%d пепла" % cost_u, 13, UIKit.ACCENT_2 if affordable_u else UIKit.MUTED, Vector2(150, 38))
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

		var row_panel := UIKit.panel(UIKit.PANEL_2, Color(0.27, 0.23, 0.33), 6)
		_meta_rows.add_child(row_panel)
		var row := UIKit.hbox(12)
		row_panel.add_child(row)
		var texts := UIKit.vbox(1)
		texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(texts)
		texts.add_child(UIKit.label("%s  ·  ранг %d/%d" % [str(upgrade.get("name", "")), rank, max_r], 15, UIKit.ACCENT))
		var desc := UIKit.label(desc_text, 12, UIKit.MUTED)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		texts.add_child(desc)

		if cost < 0:
			var maxed := UIKit.button("МАКС", 13, UIKit.MUTED, Vector2(150, 38))
			maxed.disabled = true
			row.add_child(maxed)
		else:
			var affordable := Meta.ash >= cost
			var buy_button := UIKit.button("%d пепла" % cost, 13, UIKit.ACCENT_2 if affordable else UIKit.MUTED, Vector2(150, 38))
			buy_button.disabled = not affordable
			if affordable:
				buy_button.pressed.connect(_buy_meta.bind(id))
			row.add_child(buy_button)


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
	_howto_layer.add_child(UIKit.dimmer(0.85))

	var center := CenterContainer.new()
	UIKit.set_full_rect(center)
	_howto_layer.add_child(center)
	var panel := UIKit.panel(UIKit.PANEL, UIKit.BORDER, 10, 2)
	panel.custom_minimum_size = Vector2(960, 0)
	center.add_child(panel)
	var v := UIKit.vbox(9)
	panel.add_child(v)
	v.add_child(UIKit.title("КАК ИГРАТЬ", 32, UIKit.ACCENT))
	var text := UIKit.label(
		"WASD — движение · ЛКМ / RT — атака в сторону курсора или стика прицела (автострельбы нет!) · ПКМ / RB — умение.\n" +
		"SPACE / A — рывок с неуязвимостью (идеальный рывок сквозь снаряд даёт +30% урона на 3 с) · E / X — взаимодействие · TAB / ESC — пауза.\n" +
		"Геймпад: левый стик — движение, правый стик — прицел, RT — атака, RB — умение, A — рывок, X — взаимодействие.\n\n" +
		"ПЕРСОНАЖИ (у каждого своя атака и второе умение)\n" +
		"• Алый рыцарь — конусный взмах, каждый 3-й удар по кругу; умение «Алая волна» бьёт по площади вокруг.\n" +
		"• Ночной охотник — веер из 3 стрел, каждый 4-й залп усилен; умение «Лунный град» — 12 стрел по кругу.\n" +
		"• Теневой убийца — нож рикошетит до 3 врагов; умение «Теневой вихрь» — 8 рикошетящих ножей; добыча — только караваны.\n" +
		"• Кровавый маг — сгусток крови взрывается по площади; умение «Кровавая нова» бьёт вокруг и лечит; предметы не работают, но ×2 опыта и улучшений.\n\n" +
		"ЛАВКА И ПРОКАЧКА (в духе Brotato)\n" +
		"• Каждый уровень — выбор одного из четырёх усилений. Редкости: обычный → редкий → эпический → легендарный.\n" +
		"• Лавка на привале: 4 товара, покупка клавишами 1–4, обновление ассортимента (R) за золото, продажа предметов в инвентаре (TAB).\n" +
		"• Два предмета одной редкости крафтятся в ранг выше (до легендарного). На экране локации — договор сложности 0–5 за больший пепел.\n" +
		"• У каждого предмета своя иконка, а легендарный даёт особый эффект (щит крови, второе сердце, рикошет, кровотечение, метка смерти и др.).\n" +
		"• Сет-бонусы: 3 предмета одной темы (Кровь, Охота, Ветер, Удача, Стойкость) включают эффект сета — прогресс виден в паузе и кодексе.\n" +
		"• Хранитель склепа — цепной звон и кольцо разрядов, умение «Погребальный набат» лечит героя.\n" +
		"• Эволюция приёма: 2 легендарных предмета + побеждённый Стражник врат (Кровавому магу — 3 дара обелисков) усиливают атаку героя (Клинок-вихрь, Буря стрел, Бумеранг, Цепная молния).\n\n" +
		"ЛОКАЦИИ И МЕСТА ИНТЕРЕСА\n" +
		"• Каждая локация — большая долина с маршрутом от точки появления до арены Хранителя; стрелка у края экрана ведёт к цели.\n" +
		"• Обелиски (Hades-стиль): выбор из 3 даров с редкостью; дары разных тем складываются в дуо-синергии (например, Война + Ветер = «Натиск»).\n" +
		"• Привал (Slay the Spire-стиль): выбор — отдохнуть (+25% HP), заточить предмет (ранг +1) или помолиться (случайный дар).\n" +
		"• Развилка пути: тропа битвы (элитная засада и награда) или тихая тропа (лечение и припасы). Алтарь риска: 20 золота → волна → сундук с добычей.\n" +
		"• События-выборы: раненый путник, проклятый идол, забытый склад и костровище — 2–3 исхода с наградой, риском или засадой.\n" +
		"• На экране пути видны погода локации (Кровавая луна, Туман, Ржавый дождь, Эхо Хранителя, Метка охотника), контракт с наградой золотом и пеплом и выбор 1 из 3 стартовых реликвий.\n" +
		"• Сундуки открываются сразу, лагерь — после зачистки охраны; источники лечат 40%. Ящики и бочки разбиваются: бочки взрываются и бьют врагов вокруг.\n" +
		"• Враги: Бегуны делают рывки, Скелеты стреляют веером, Громилы бьют по площади, Бомбисты взрываются, Слизни делятся, Шаманы лечат союзников, Мортирщики бьют минами, Фалангиты прикрываются щитом (обходите с фланга); лидеры отрядов получают элитные модули.\n" +
		"• Перед вратами каждой локации стоит свой мини-босс: Стражник врат, Мастер шестерён, Палач обетов и Хранитель порога. Врата: Пустошь — дойти, Шахты — убить 28 врагов, Пустошь Обетов — снять 3 Печати, Башня Обета — убить 36 служителей.\n" +
		"• Боссы используют веер, слэмы, призыв, таран, спиральный обстрел, крестовой залп и «Столбы обета» (финальный Архитектор); на половине HP — вторая фаза и багровая аура.\n\n" +
		"ЗАБЕГ СОХРАНЯЕТСЯ между локациями в одном из трёх слотов (кнопка «СЛОТ N»). В меню — «Ежедневный забег» (сид от даты), «Челлендж недели» (фиксированный герой и сид ISO-недели), «Кодекс» (предметы, враги, боссы, рекорды, достижения), «Профиль» (статистика и награды) и «Пепел памяти» (вечные улучшения и наследия-реликвии).\n" +
		"Достижения открываются в игре и приносят пепел после получения в профиле или кодексе. После финала доступен режим «Бесконечная пустошь»: локации идут по кругу, враги и награды растут. На экранах победы и поражения — «Итоги забега».",
		12, UIKit.TEXT)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(text)
	v.add_child(UIKit.spacer(4))
	var close := UIKit.button("ПОНЯТНО", 15, UIKit.ACCENT, Vector2(220, 44))
	close.pressed.connect(_close_howto)
	_howto_close = close
	var row := UIKit.hbox(0)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(close)
	v.add_child(row)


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
	var panel := UIKit.panel(UIKit.PANEL, UIKit.DANGER, 10, 2)
	panel.custom_minimum_size = Vector2(720, 0)
	center.add_child(panel)
	var v := UIKit.vbox(10)
	panel.add_child(v)
	v.add_child(UIKit.title("НОВЫЙ ЗАБЕГ?", 32, UIKit.ACCENT))
	var text := UIKit.label(
		"Текущий забег будет удалён: персонаж, уровень, золото и предметы.\n" +
		"Начать новую историю?",
		14, UIKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(text)
	v.add_child(UIKit.spacer(4))
	var row := UIKit.hbox(12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	var erase := UIKit.button("НАЧАТЬ ЗАНОВО", 15, UIKit.DANGER, Vector2(260, 46))
	erase.pressed.connect(func():
		Audio.click()
		_confirm_layer.visible = false
		_start_new_run()
	)
	row.add_child(erase)
	var cancel := UIKit.button("ОТМЕНА", 15, UIKit.MUTED, Vector2(220, 46))
	cancel.pressed.connect(_cancel_confirm)
	_confirm_cancel = cancel
	row.add_child(cancel)


func _on_howto() -> void:
	Audio.click()
	_howto_layer.visible = true
	if not Input.get_connected_joypads().is_empty() and _howto_close != null:
		_howto_close.grab_focus()


func _close_howto() -> void:
	Audio.click()
	_howto_layer.visible = false
	_restore_focus()


func _cancel_confirm() -> void:
	Audio.click()
	_confirm_layer.visible = false
	_restore_focus()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("pause"):
		return
	if _slots_layer != null and _slots_layer.visible:
		_close_slots()
		get_viewport().set_input_as_handled()
	elif _meta_layer.visible:
		_meta_layer.visible = false
		_restore_focus()
		get_viewport().set_input_as_handled()
	elif _confirm_layer.visible:
		_confirm_layer.visible = false
		_restore_focus()
		get_viewport().set_input_as_handled()
	elif _howto_layer.visible:
		_howto_layer.visible = false
		_restore_focus()
		get_viewport().set_input_as_handled()

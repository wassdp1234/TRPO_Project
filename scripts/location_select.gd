extends Control
## Экран выбора локации: путь из трёх локаций, текущая цель, договор сложности,
## погода и контракт локации, выбор стартовой реликвии (1 из 3).

var _pact_label: Label
var _cond_label: Label
var _relic_row: HBoxContainer


func _ready() -> void:
	Audio.play_music("menu", 0.6)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	if not GameState.run_active:
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
		return
	# Погода/контракт/событие/реликвии разыгрываются один раз для локации.
	if not GameState.location_prepared:
		GameState.start_location(GameState.location_index)
	# По умолчанию предлагаем первую реликвию — игрок может выбрать любую из трёх.
	if GameState.relic_id == "" and not GameState.relic_choices.is_empty():
		GameState.select_relic(GameState.relic_choices[0])
	_build()


func _compact_panel(bg: Color, border: Color, mx: int = 12, my: int = 6) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := UIKit.stylebox(bg, border, 6, 1)
	sb.content_margin_left = mx
	sb.content_margin_right = mx
	sb.content_margin_top = my
	sb.content_margin_bottom = my
	p.add_theme_stylebox_override("panel", sb)
	return p


func _build() -> void:
	_add_gradient()
	var backdrop := Control.new()
	backdrop.set_script(load("res://scripts/menu_backdrop.gd"))
	UIKit.set_full_rect(backdrop)
	backdrop.modulate = Color(0.7, 0.7, 0.85, 0.5)
	add_child(backdrop)

	var margin := MarginContainer.new()
	UIKit.set_full_rect(margin)
	margin.add_theme_constant_override("margin_left", 30)
	margin.add_theme_constant_override("margin_right", 30)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 8)
	add_child(margin)

	var v := UIKit.vbox(6)
	margin.add_child(v)

	var top := UIKit.hbox(10)
	v.add_child(top)
	var back := UIKit.button("← В МЕНЮ", 13, UIKit.MUTED, Vector2(150, 34))
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(_back)
	top.add_child(back)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	var char_cfg := GameState.get_character()
	var meta := UIKit.label("%s  ·  УР. %d  ·  ЗОЛОТО %d  ·  ПРЕДМЕТЫ %d/%d" % [
		str(char_cfg.get("name", "")), GameState.level, GameState.gold,
		GameState.items.size(), GameState.MAX_ITEMS], 12, UIKit.MUTED)
	meta.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	meta.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(meta)

	v.add_child(UIKit.title("ПУТЬ К БАШНЕ", 32, UIKit.ACCENT))
	v.add_child(UIKit.label("Четыре локации, четыре хранителя. Каждая следующая — злее предыдущей.", 12, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER))

	# Договор сложности (в духе Pact of Punishment из Hades).
	var pact_panel := UIKit.panel(Color(0.07, 0.06, 0.1, 0.9), Color(0.3, 0.26, 0.38), 6, 1)
	var psb := UIKit.stylebox(Color(0.07, 0.06, 0.1, 0.9), Color(0.3, 0.26, 0.38), 6, 1)
	psb.content_margin_top = 4
	psb.content_margin_bottom = 4
	pact_panel.add_theme_stylebox_override("panel", psb)
	v.add_child(pact_panel)
	var pact_row := UIKit.hbox(10)
	pact_panel.add_child(pact_row)
	var minus := UIKit.button("−", 18, UIKit.MUTED, Vector2(44, 30))
	minus.pressed.connect(func(): _change_ascension(-1))
	pact_row.add_child(minus)
	_pact_label = UIKit.label("", 13, UIKit.ACCENT, HORIZONTAL_ALIGNMENT_CENTER)
	_pact_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pact_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pact_row.add_child(_pact_label)
	var plus := UIKit.button("+", 18, UIKit.MUTED, Vector2(44, 30))
	plus.pressed.connect(func(): _change_ascension(1))
	pact_row.add_child(plus)
	_refresh_pact()

	# Погода и контракт текущей локации.
	var wcfg := DB.weather(GameState.weather_id)
	var ccfg := DB.contract(GameState.contract_id)
	var cond_parts: Array[String] = []
	if not wcfg.is_empty():
		cond_parts.append("ПОГОДА: %s — %s" % [str(wcfg.get("name", "")), str(wcfg.get("short", ""))])
	if not ccfg.is_empty():
		cond_parts.append("КОНТРАКТ: %s — %s (награда %d ◈ + %d пепла)" % [
			str(ccfg.get("name", "")), str(ccfg.get("short", "")), int(ccfg.get("gold", 0)), int(ccfg.get("ash", 0))])
	_cond_label = UIKit.label("     ·     ".join(cond_parts), 11, UIKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_cond_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_cond_label)

	var loc_count := DB.LOCATIONS.size()
	var row := UIKit.hbox(12 if loc_count > 3 else 16)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(row)
	var card_w := 286.0 if loc_count > 3 else 360.0
	for i in loc_count:
		row.add_child(_make_card(i, card_w))

	# Стартовая реликвия локации: выбор 1 из 3 (Hades-стиль).
	var relic_panel := _compact_panel(Color(0.07, 0.06, 0.1, 0.92), Color(0.3, 0.26, 0.38), 12, 5)
	v.add_child(relic_panel)
	var relic_outer := UIKit.hbox(12)
	relic_panel.add_child(relic_outer)
	var relic_title_box := UIKit.vbox(0)
	relic_title_box.custom_minimum_size = Vector2(190, 0)
	relic_title_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	relic_outer.add_child(relic_title_box)
	relic_title_box.add_child(UIKit.label("СТАРТОВАЯ РЕЛИКВИЯ", 12, UIKit.ACCENT))
	var relic_sub := UIKit.label("одна на локацию · выбери до входа", 10, UIKit.MUTED)
	relic_title_box.add_child(relic_sub)
	_relic_row = UIKit.hbox(8)
	_relic_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	relic_outer.add_child(_relic_row)
	_refresh_relics()

	var current: Dictionary = GameState.get_location()
	var start := UIKit.button("ВОЙТИ: %s" % str(current.get("name", "")), 16, UIKit.ACCENT, Vector2(430, 46))
	start.pressed.connect(_start)
	var start_row := UIKit.hbox(0)
	start_row.alignment = BoxContainer.ALIGNMENT_CENTER
	start_row.add_child(start)
	v.add_child(start_row)
	v.add_child(UIKit.label("Цель: %s" % str(current.get("goal_text", "")), 11, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	if not Input.get_connected_joypads().is_empty():
		start.grab_focus()


func _on_relic_pressed(relic_id: String) -> void:
	if GameState.select_relic(relic_id):
		Audio.sfx("gift", -10.0, 1.15, 0.04)
		_refresh_relics()


func _refresh_relics() -> void:
	if _relic_row == null:
		return
	for child in _relic_row.get_children():
		_relic_row.remove_child(child)
		child.queue_free()
	for raw_id in GameState.relic_choices:
		var relic_id := str(raw_id)
		var cfg: Dictionary = DB.relic(relic_id)
		var chosen := GameState.relic_id == relic_id
		var col: Color = cfg.get("color", UIKit.ACCENT)
		var btn := UIKit.button("%s — %s" % [str(cfg.get("name", relic_id)), str(cfg.get("desc", ""))], 11, col, Vector2(0, 38))
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.focus_mode = Control.FOCUS_NONE
		btn.clip_text = true
		btn.tooltip_text = "%s: %s" % [str(cfg.get("name", "")), str(cfg.get("desc", ""))]
		var sb := UIKit.stylebox(Color(0.16, 0.12, 0.2, 0.98) if chosen else Color(0.09, 0.08, 0.12, 0.95), col if chosen else Color(0.25, 0.22, 0.31), 6, 2 if chosen else 1)
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		sb.content_margin_top = 4
		sb.content_margin_bottom = 4
		btn.add_theme_stylebox_override("normal", sb)
		btn.add_theme_stylebox_override("hover", UIKit.stylebox(Color(0.16, 0.12, 0.2, 0.98), col, 6, 2))
		btn.add_theme_stylebox_override("pressed", UIKit.stylebox(Color(0.12, 0.09, 0.16, 0.98), col, 6, 2))
		btn.add_theme_color_override("font_color", UIKit.TEXT if chosen else UIKit.MUTED)
		btn.pressed.connect(_on_relic_pressed.bind(relic_id))
		_relic_row.add_child(btn)


func _make_card(index: int, card_w: float = 360.0) -> Control:
	var compact := card_w < 330.0
	var loc := DB.location(index)
	var current_index := GameState.location_index
	var state := "current"
	if GameState.endless_mode:
		state = "current" if index == current_index else "locked"
	elif index < current_index:
		state = "done"
	elif index > current_index:
		state = "locked"

	var accent: Color = loc.get("palette", {}).get("accent", UIKit.ACCENT) if state != "locked" else Color(0.35, 0.33, 0.4)
	var bg := Color(0.08, 0.07, 0.11, 0.95) if state != "locked" else Color(0.055, 0.05, 0.07, 0.9)

	var card := PanelContainer.new()
	var csb := UIKit.stylebox(bg, accent if state != "locked" else Color(0.2, 0.19, 0.24), 8, 2 if state == "current" else 1)
	csb.content_margin_left = 12
	csb.content_margin_right = 12
	csb.content_margin_top = 8
	csb.content_margin_bottom = 8
	card.add_theme_stylebox_override("panel", csb)
	card.custom_minimum_size = Vector2(card_w, 318)
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var content := UIKit.vbox(4 if compact else 5)
	card.add_child(content)

	var strip := ColorRect.new()
	strip.color = accent
	strip.custom_minimum_size = Vector2(0, 3)
	content.add_child(strip)

	var tag_text := str(loc.get("tag", ""))
	if state == "done":
		tag_text += "  ·  ПЕЧАТЬ СНЯТА"
	elif state == "locked":
		tag_text += "  ·  ЗАКРЫТО"
	elif state == "current":
		tag_text += "  ·  ТЕКУЩАЯ"
	content.add_child(UIKit.label(tag_text, 10 if compact else 11, accent, HORIZONTAL_ALIGNMENT_CENTER))
	content.add_child(UIKit.label(str(loc.get("name", "")), 20 if compact else 24, accent, HORIZONTAL_ALIGNMENT_CENTER))

	var mini := _make_location_preview(loc, state != "locked", 60.0 if compact else 68.0)
	content.add_child(mini)

	var story := UIKit.label(str(loc.get("story", "")), 10 if compact else 11, UIKit.TEXT)
	story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(story)

	var mod_text := "%s%s" % ["МОД.: " if compact else "МОДИФИКАТОР: ", str(loc.get("modifier_text", ""))]
	var mod_label := UIKit.label(mod_text, 10 if compact else 11, UIKit.ACCENT if state != "locked" else UIKit.MUTED)
	mod_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(mod_label)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(spacer)

	var boss_cfg := DB.boss(str(loc.get("boss", "colossus")))
	var boss_row := UIKit.hbox(6 if compact else 8)
	content.add_child(boss_row)
	var boss_tex := TextureRect.new()
	if ResourceLoader.exists(str(boss_cfg.get("sprite", ""))):
		boss_tex.texture = load(str(boss_cfg.get("sprite", "")))
	boss_tex.custom_minimum_size = Vector2(40, 40) if compact else Vector2(46, 46)
	boss_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	boss_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	boss_tex.modulate = Color(1, 1, 1, 1) if state != "locked" else Color(0.4, 0.4, 0.45, 0.8)
	boss_row.add_child(boss_tex)
	var boss_v := UIKit.vbox(0 if compact else 1)
	boss_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boss_row.add_child(boss_v)
	boss_v.add_child(UIKit.label("ХРАНИТЕЛЬ", 9 if compact else 10, UIKit.MUTED))
	var boss_l := UIKit.label(str(boss_cfg.get("name", "")), 11 if compact else 13, boss_cfg.get("color", UIKit.ACCENT))
	boss_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	boss_v.add_child(boss_l)

	var goal_panel := UIKit.panel(Color(0.05, 0.045, 0.07, 0.8), Color(0.24, 0.21, 0.3), 5)
	var gsb := UIKit.stylebox(Color(0.05, 0.045, 0.07, 0.8), Color(0.24, 0.21, 0.3), 5, 1)
	gsb.content_margin_left = 8 if compact else 10
	gsb.content_margin_right = 8 if compact else 10
	gsb.content_margin_top = 4 if compact else 5
	gsb.content_margin_bottom = 4 if compact else 5
	goal_panel.add_theme_stylebox_override("panel", gsb)
	content.add_child(goal_panel)
	var goal_text := UIKit.label("ЦЕЛЬ: %s" % str(loc.get("goal_text", "")), 9 if compact else 10, UIKit.MUTED)
	goal_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	goal_panel.add_child(goal_text)
	return card


func _make_location_preview(loc: Dictionary, active: bool, height: float = 68.0) -> Control:
	var rect := Control.new()
	rect.custom_minimum_size = Vector2(0, height)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var painter := Control.new()
	painter.set_script(load("res://scripts/location_preview.gd"))
	UIKit.set_full_rect(painter)
	painter.set("palette", loc.get("palette", {}))
	painter.set("props", loc.get("props", []))
	painter.set("seed_value", hash(str(loc.get("id", "loc"))))
	painter.modulate = Color(1, 1, 1, 1) if active else Color(0.5, 0.5, 0.55, 1)
	rect.add_child(painter)
	return rect


func _change_ascension(delta: int) -> void:
	if GameState.daily_run or GameState.weekly_run:
		return
	Audio.click()
	GameState.set_ascension(GameState.ascension_level() + delta)
	_refresh_pact()


func _refresh_pact() -> void:
	if _pact_label == null:
		return
	if GameState.daily_run:
		_pact_label.text = "ЕЖЕДНЕВНЫЙ ЗАБЕГ  ·  СИД %d  ·  договор 0  ·  одинаковые враги, лавка и награды для всех" % GameState.run_seed
		_pact_label.add_theme_color_override("font_color", UIKit.ACCENT_2)
		return
	if GameState.weekly_run:
		_pact_label.text = "ЕЖЕНЕДЕЛЬНЫЙ ЧЕЛЛЕНДЖ  ·  %s  ·  одинаковые враги, лавка и награды для всех" % GameState.weekly_rules_text()
		_pact_label.add_theme_color_override("font_color", UIKit.GOLD)
		return
	var lvl := GameState.ascension_level()
	var info: Dictionary = DB.ASCENSION_INFO[lvl]
	var prefix := "БЕСКОНЕЧНАЯ ПУСТОШЬ · ГЛУБИНА %d · КРУГ %d  ·  " % [GameState.endless_depth + 1, GameState.endless_cycle] if GameState.endless_mode else ""
	_pact_label.text = "%sДОГОВОР СЛОЖНОСТИ  %d / %d — %s: %s  ·  пепел ×%.1f" % [
		prefix, lvl, DB.ASCENSION_MAX, str(info.get("name", "")), str(info.get("desc", "")),
		GameState.ascension_reward_mult(),
	]
	_pact_label.add_theme_color_override("font_color", UIKit.ACCENT_2 if (lvl > 0 or GameState.endless_mode) else UIKit.MUTED)


func _start() -> void:
	Audio.click()
	get_tree().change_scene_to_file("res://scenes/game.tscn")


func _back() -> void:
	Audio.click()
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func _add_gradient() -> void:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	grad.colors = PackedColorArray([Color(0.03, 0.027, 0.045), Color(0.07, 0.05, 0.09), Color(0.15, 0.07, 0.07)])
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

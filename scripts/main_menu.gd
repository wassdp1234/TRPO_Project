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
var _confirm_cancel: Button
var _howto_close: Button


func _ready() -> void:
	Audio.play_music("menu", 1.0)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_build()
	_build_howto()
	_build_confirm()
	_build_meta()
	_settings_panel = preload("res://scripts/settings_panel.gd").new()
	add_child(_settings_panel)
	_settings_panel.connect("closed", _restore_focus)
	if _first_button != null and is_instance_valid(_first_button):
		_first_button.grab_focus()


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
	v.add_child(UIKit.label("Четыре печати. Четыре хранителя. Один путь.", 18, UIKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UIKit.spacer(10))

	var lore_panel := UIKit.panel(Color(0.055, 0.045, 0.075, 0.86), Color(0.3, 0.24, 0.36), 8)
	v.add_child(lore_panel)
	var lore := UIKit.label(
		"Мир сгорел. Пепел стёр имена, но не память.\n" +
		"Ты идёшь к Башне Обета: четыре локации, четыре хранителя, четыре печати.\n" +
		"Убей достаточно врагов, найди свой лут — или стань опытом для следующего.",
		14, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	lore_panel.add_child(lore)

	v.add_child(UIKit.spacer(8))
	var buttons := UIKit.vbox(8)
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(buttons)

	var saved := GameState.peek_run()
	if not saved.is_empty():
		var cont := UIKit.button("ПРОДОЛЖИТЬ ПУТЬ", 20, UIKit.ACCENT, Vector2(360, 54))
		cont.pressed.connect(_on_continue)
		buttons.add_child(cont)
		_first_button = cont
		var info := UIKit.label(_save_caption(saved), 12, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		buttons.add_child(info)

	var start := UIKit.button("НОВЫЙ ЗАБЕГ" if not saved.is_empty() else "НАЧАТЬ ПУТЬ", 16 if not saved.is_empty() else 20, UIKit.MUTED if not saved.is_empty() else UIKit.ACCENT, Vector2(360, 44 if not saved.is_empty() else 54))
	start.pressed.connect(_on_start)
	buttons.add_child(start)
	if _first_button == null:
		_first_button = start

	var mode_row := UIKit.hbox(8)
	mode_row.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_child(mode_row)
	var daily := UIKit.button("ЕЖЕДНЕВНЫЙ ЗАБЕГ", 13, UIKit.ACCENT_2, Vector2(176, 40))
	daily.pressed.connect(_on_daily)
	mode_row.add_child(daily)
	var codex := UIKit.button("КОДЕКС", 13, UIKit.MUTED, Vector2(156, 40))
	codex.pressed.connect(_on_codex)
	mode_row.add_child(codex)

	var settings := UIKit.button("НАСТРОЙКИ", 16, UIKit.MUTED, Vector2(340, 44))
	settings.pressed.connect(_on_settings)
	buttons.add_child(settings)

	_meta_button = UIKit.button("ПЕПЕЛ ПАМЯТИ · %d" % Meta.ash, 16, UIKit.MUTED, Vector2(340, 44))
	_meta_button.pressed.connect(_on_meta)
	buttons.add_child(_meta_button)

	var howto := UIKit.button("КАК ИГРАТЬ", 16, UIKit.MUTED, Vector2(340, 44))
	howto.pressed.connect(_on_howto)
	buttons.add_child(howto)

	var quit := UIKit.button("ВЫЙТИ", 14, UIKit.MUTED, Vector2(340, 38))
	quit.pressed.connect(func(): get_tree().quit())
	buttons.add_child(quit)

	v.add_child(UIKit.spacer(6))
	v.add_child(UIKit.label("4 персонажа · 4 локации · 4 босса · сохранение забега", 12, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER))


func _save_caption(saved: Dictionary) -> String:
	var char_cfg := DB.character(str(saved.get("character_id", "knight")))
	var loc := DB.location(int(saved.get("location_index", 0)))
	return "%s · УР. %d · %s" % [
		str(char_cfg.get("name", "")),
		int(saved.get("level", 1)),
		str(loc.get("name", "")),
	]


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


func _on_codex() -> void:
	Audio.click()
	get_tree().change_scene_to_file("res://scenes/codex.tscn")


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
	var v := UIKit.vbox(8)
	panel.add_child(v)

	v.add_child(UIKit.title("ПЕПЕЛ ПАМЯТИ", 34, UIKit.ACCENT_2))
	_meta_ash_label = UIKit.label("", 18, UIKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(_meta_ash_label)
	var about := UIKit.label(
		"Пепел остаётся после побед над хранителями. Вечные улучшения действуют\n" +
		"во всех следующих забегах и сохраняются отдельно от текущего забега.",
		12, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(about)
	v.add_child(UIKit.spacer(4))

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


func _refresh_meta() -> void:
	if _meta_ash_label == null:
		return
	_meta_ash_label.text = "В КОСТРЕ:  %d пепла" % Meta.ash
	if _meta_button != null:
		_meta_button.text = "ПЕПЕЛ ПАМЯТИ · %d" % Meta.ash
	if _meta_rows == null:
		return
	for child in _meta_rows.get_children():
		_meta_rows.remove_child(child)
		child.queue_free()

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
	var v := UIKit.vbox(8)
	panel.add_child(v)
	v.add_child(UIKit.title("КАК ИГРАТЬ", 32, UIKit.ACCENT))
	var text := UIKit.label(
		"WASD — движение · ЛКМ / RT — атака в сторону курсора или стика прицела (автострельбы нет!) · ПКМ / RB — умение.\n" +
		"SPACE / A — рывок с неуязвимостью (идеальный рывок сквозь снаряд даёт +30% урона на 3 с) · E / X — взаимодействие · TAB / ESC — пауза.\n" +
		"Геймпад: левый стик — движение, правый стик — прицел, RT — атака, RB — умение, A — рывок, X — взаимодействие.\n\n" +
		"ПЕРСОНАЖИ (у каждого своя атака и второе умение)\n" +
		"• Страж — конусный взмах, каждый 3-й удар по кругу; умение «Землетрясение» бьёт по площади вокруг.\n" +
		"• Следопыт — веер из 3 стрел, каждый 4-й залп усилен; умение «Град стрел» — 12 стрел по кругу.\n" +
		"• Мародёр — нож рикошетит до 3 врагов; умение «Веер ножей» — 8 рикошетящих ножей; добыча — только караваны.\n" +
		"• Аскет — искра взрывается по площади; умение «Нова обета» бьёт вокруг и лечит; предметы не работают, но ×2 опыта и улучшений.\n\n" +
		"ЛАВКА И ПРОКАЧКА (в духе Brotato)\n" +
		"• Каждый уровень — выбор одного из четырёх усилений. Редкости: обычный → редкий → эпический → легендарный.\n" +
		"• Лавка на привале: 4 товара, покупка клавишами 1–4, обновление ассортимента (R) за золото, продажа предметов в инвентаре (TAB).\n" +
		"• Два предмета одной редкости крафтятся в ранг выше (до легендарного). На экране локации — договор сложности 0–5 за больший пепел.\n" +
		"• У каждого предмета своя иконка, а легендарный даёт особый эффект (щит крови, второе сердце, рикошет, кровотечение, метка смерти и др.).\n" +
		"• Сет-бонусы: 3 предмета одной темы (Кровь, Охота, Ветер, Удача, Стойкость) включают эффект сета — прогресс виден в паузе и кодексе.\n" +
		"• Эволюция приёма: 2 легендарных предмета + побеждённый Стражник врат (Аскету — 3 дара обелисков) усиливают атаку героя (Клинок-вихрь, Буря стрел, Бумеранг, Цепная молния).\n\n" +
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
		"ЗАБЕГ СОХРАНЯЕТСЯ между локациями. В меню — «Ежедневный забег» (сид от даты), «Кодекс» (предметы, враги, боссы, рекорды) и настройки.\n" +
		"После финала доступен режим «Бесконечная пустошь»: локации идут по кругу, враги и награды растут. На экранах победы и поражения — «Итоги забега».",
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
	if _meta_layer.visible:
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

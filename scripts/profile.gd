extends Control
## Профиль охотника: общая статистика, достижения с наградами пеплом,
## рекорды обычных/ежедневных/еженедельных забегов и слоты сохранений.

const TABS := [
	{"id": "profile", "name": "Профиль"},
	{"id": "achievements", "name": "Достижения"},
	{"id": "records", "name": "Рекорды"},
]

var _tab := "profile"
var _tab_buttons := {}
var _content: VBoxContainer
var _scroll: ScrollContainer
var _ash_label: Label


func _ready() -> void:
	Audio.play_music("menu", 0.6)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_build()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		_back()


func _build() -> void:
	_add_gradient()
	var backdrop := Control.new()
	backdrop.set_script(load("res://scripts/menu_backdrop.gd"))
	UIKit.set_full_rect(backdrop)
	backdrop.modulate = Color(0.72, 0.7, 0.86, 0.45)
	add_child(backdrop)

	var margin := MarginContainer.new()
	UIKit.set_full_rect(margin)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	add_child(margin)

	var v := UIKit.vbox(8)
	margin.add_child(v)

	var top := UIKit.hbox(10)
	v.add_child(top)
	var back := UIKit.button("← В МЕНЮ", 13, UIKit.MUTED, Vector2(150, 36))
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(_back)
	top.add_child(back)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	_ash_label = UIKit.label("", 13, UIKit.GOLD)
	_ash_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_ash_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_ash_label)

	v.add_child(UIKit.title("ПРОФИЛЬ ОХОТНИКА", 34, UIKit.ACCENT))

	var tabs_row := UIKit.hbox(8)
	tabs_row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(tabs_row)
	for tab in TABS:
		var btn := UIKit.button(str(tab["name"]), 13, UIKit.MUTED, Vector2(190, 38))
		btn.pressed.connect(_select_tab.bind(str(tab["id"])))
		tabs_row.add_child(btn)
		_tab_buttons[str(tab["id"])] = btn

	var panel := UIKit.panel(Color(0.07, 0.06, 0.095, 0.94), Color(0.27, 0.23, 0.34), 8, 1)
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(panel)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(_scroll)
	_content = UIKit.vbox(8)
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_content)

	v.add_child(UIKit.label("ESC — назад · Награды достижений забираются здесь и во вкладке «Достижения» кодекса", 11, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	_refresh_ash()
	_select_tab(_tab)


func _refresh_ash() -> void:
	if _ash_label != null:
		_ash_label.text = "ПЕПЕЛ В КОСТРЕ: %d  ·  СЛОТ %d" % [Meta.ash, GameState.active_slot]


func _select_tab(tab_id: String) -> void:
	_tab = tab_id
	Audio.click()
	for id in _tab_buttons.keys():
		var btn: Button = _tab_buttons[id]
		btn.add_theme_color_override("font_color", UIKit.ACCENT if id == tab_id else UIKit.MUTED)
	_clear(_content)
	match tab_id:
		"achievements":
			_build_achievements()
		"records":
			_build_records()
		_:
			_build_profile()
	_scroll.scroll_vertical = 0
	_refresh_ash()


func _clear(container: Node) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()


func _text_label(text: String, font_size: int, color: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := UIKit.label(text, font_size, color, align)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


func _section_title(text: String) -> void:
	var l := UIKit.label(text, 15, UIKit.ACCENT_2, HORIZONTAL_ALIGNMENT_CENTER)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(l)


func _row_panel(border: Color = Color(0.24, 0.21, 0.3), bg: Color = Color(0.1, 0.09, 0.135, 0.9)) -> PanelContainer:
	var p := UIKit.panel(bg, border, 6, 1)
	_content.add_child(p)
	return p


func _stat_grid(rows: Array, columns: int = 4) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 7)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for row_data in rows:
		var k := UIKit.label(str(row_data[0]), 13, UIKit.MUTED)
		k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var val := UIKit.label(str(row_data[1]), 14, UIKit.TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
		val.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(k)
		grid.add_child(val)
	return grid


func _wrap_grid(rows: Array, border: Color = Color(0.24, 0.21, 0.3)) -> void:
	var p := _row_panel(border)
	var h := UIKit.hbox(12)
	p.add_child(h)
	h.add_child(_stat_grid(rows))


func _build_profile() -> void:
	var d: Dictionary = Records.data
	var a := Achievements
	_section_title("ОБЩАЯ СТАТИСТИКА")
	var fastest := float(d.get("fastest_win", 0.0))
	var asc := int(d.get("highest_ascension_win", -1))
	var rows := [
		["Забегов завершено", str(a.get_stat("runs_total"))],
		["Побед (обычные забеги)", str(int(d.get("wins", 0)))],
		["Побед в ежедневных", str(int(d.get("daily_wins", 0)))],
		["Побед в челлендже недели", str(int(d.get("weekly_wins", 0)))],
		["Лучшее золото", str(int(d.get("best_gold", 0)))],
		["Больше всего убийств за забег", str(int(d.get("best_kills", 0)))],
		["Быстрейшее прохождение", (Records.format_time(fastest) if fastest > 0.0 else "—")],
		["Победа на договоре", (str(asc) if asc >= 0 else "—")],
		["Глубина бесконечности", str(int(d.get("best_endless", 0)))],
		["Убито врагов всего", str(a.get_stat("kills"))],
		["Элит и мини-боссов", str(a.get_stat("elites"))],
		["Алтарей зачищено", str(a.get_stat("altars"))],
		["Идеальных рывков", str(a.get_stat("dodges"))],
		["Событий пережито", str(a.get_stat("events"))],
		["Контрактов выполнено", str(a.get_stat("contracts"))],
		["Эволюций открыто", str(a.get_stat("evolutions"))],
		["Достижений открыто", "%d / %d" % [Achievements.unlocked_count(), Achievements.LIST.size()]],
		["Пепел в костре", str(Meta.ash)],
	]
	_wrap_grid(rows)

	_section_title("ГЕРОИ")
	var hero_rows: Array = []
	for cid in DB.CHARACTER_ORDER:
		var cfg: Dictionary = DB.character(str(cid))
		hero_rows.append([str(cfg.get("name", cid)), "забегов %d  ·  побед %d" % [a.get_stat("runs_" + str(cid)), a.get_stat("wins_" + str(cid))]])
	_wrap_grid(hero_rows, Color(0.3, 0.26, 0.38))

	_section_title("ЕЖЕНЕДЕЛЬНЫЙ ЧЕЛЛЕНДЖ")
	var week_panel := _row_panel(Color(0.42, 0.34, 0.2), Color(0.1, 0.085, 0.08, 0.92))
	var wv := UIKit.vbox(3)
	week_panel.add_child(wv)
	wv.add_child(UIKit.label(GameState.weekly_rules_text(), 14, UIKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	var wfast := float(d.get("weekly_fastest", 0.0))
	wv.add_child(UIKit.label("Рекорд недели: золото %d  ·  время %s  ·  побед %d" % [
		int(d.get("weekly_best_gold", 0)), (Records.format_time(wfast) if wfast > 0.0 else "—"), int(d.get("weekly_wins", 0))], 12, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	wv.add_child(UIKit.label("Правила: фиксированный герой, сид недели, договор 0, только базовые реликвии. Одинаковые враги, лавка, погода, контракты и награды для всех.", 11, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER))

	_section_title("СЛОТЫ СОХРАНЕНИЙ")
	var slot_lines: Array = []
	for slot in range(1, GameState.SAVE_SLOTS + 1):
		var saved: Dictionary = GameState.peek_run(GameState.slot_path(slot))
		var text := "пусто"
		if not saved.is_empty():
			var char_cfg := DB.character(str(saved.get("character_id", "knight")))
			var loc := DB.location(int(saved.get("location_index", 0)))
			text = "%s · УР. %d · %s" % [str(char_cfg.get("name", "")), int(saved.get("level", 1)), str(loc.get("name", ""))]
		slot_lines.append(["Слот %d%s" % [slot, " (активен)" if slot == GameState.active_slot else ""], text])
	_wrap_grid(slot_lines, Color(0.3, 0.26, 0.38))


func _build_achievements() -> void:
	_unclaimed_total()
	var head_panel := _row_panel(Color(0.34, 0.28, 0.2), Color(0.085, 0.075, 0.07, 0.9))
	var head_row := UIKit.hbox(12)
	head_panel.add_child(head_row)
	var head_box := UIKit.vbox(2)
	head_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_row.add_child(head_box)
	head_box.add_child(UIKit.label("ОТКРЫТО: %d / %d  ·  НЕЗАБРАННЫХ НАГРАД: %d" % [
		Achievements.unlocked_count(), Achievements.LIST.size(), Achievements.unclaimed_count()], 15, UIKit.GOLD))
	head_box.add_child(UIKit.label("Нажмите «ЗАБРАТЬ», чтобы получить пепел за достижение. Награды не сгорают и не зависят от текущего забега.", 11, UIKit.MUTED))
	var claim_all_btn := UIKit.button("ЗАБРАТЬ ВСЁ", 13, UIKit.ACCENT, Vector2(170, 38))
	claim_all_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	claim_all_btn.disabled = Achievements.unclaimed_count() <= 0
	if not claim_all_btn.disabled:
		claim_all_btn.pressed.connect(_claim_all)
	head_row.add_child(claim_all_btn)

	for def in Achievements.LIST:
		var id := str(def.get("id", ""))
		var unlocked := Achievements.is_unlocked(id)
		var claimed := Achievements.is_claimed(id)
		var border := Color(0.24, 0.21, 0.3)
		var bg := Color(0.085, 0.075, 0.11, 0.9)
		var name_col := UIKit.MUTED
		if unlocked and not claimed:
			border = UIKit.GOLD
			bg = Color(0.12, 0.1, 0.085, 0.94)
			name_col = UIKit.GOLD
		elif unlocked and claimed:
			border = Color(0.32, 0.55, 0.36)
			name_col = Color(0.62, 0.92, 0.64)
		var p := _row_panel(border, bg)
		var row := UIKit.hbox(12)
		p.add_child(row)
		var texts := UIKit.vbox(2)
		texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(texts)
		texts.add_child(UIKit.label("%s  ·  награда %d пепла" % [str(def.get("name", "")), int(def.get("reward", 0))], 15, name_col))
		texts.add_child(_text_label(str(def.get("desc", "")), 12, UIKit.TEXT if unlocked else UIKit.MUTED))
		var cur := mini(Achievements.get_stat(str(def.get("stat", ""))), int(def.get("target", 1)))
		var progress_text := "Выполнено" if unlocked else "Прогресс: %d / %d" % [cur, int(def.get("target", 1))]
		texts.add_child(UIKit.label(progress_text, 11, UIKit.GOLD if unlocked else UIKit.MUTED))
		if unlocked and not claimed:
			var claim_btn := UIKit.button("ЗАБРАТЬ +%d" % int(def.get("reward", 0)), 13, UIKit.GOLD, Vector2(150, 38))
			claim_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			claim_btn.pressed.connect(_claim.bind(id))
			row.add_child(claim_btn)
		elif unlocked and claimed:
			var got_btn := UIKit.button("ПОЛУЧЕНО", 12, Color(0.55, 0.8, 0.58), Vector2(150, 38))
			got_btn.disabled = true
			got_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(got_btn)
		else:
			var wait_btn := UIKit.button("В ПРОЦЕССЕ", 12, UIKit.MUTED, Vector2(150, 38))
			wait_btn.disabled = true
			wait_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(wait_btn)


func _unclaimed_total() -> int:
	return Achievements.unclaimed_count()


func _claim(id: String) -> void:
	var reward := Achievements.claim(id)
	if reward > 0:
		Audio.sfx("legendary", -8.0, 1.15, 0.03)
	else:
		Audio.click()
	_select_tab("achievements")


func _claim_all() -> void:
	var total := Achievements.claim_all()
	if total > 0:
		Audio.sfx("craft", -5.0)
	select_tab_no_sound()


func select_tab_no_sound() -> void:
	# Перерисовать вкладку без повторного клика (после получения награды).
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	_build_achievements()
	_scroll.scroll_vertical = 0
	_refresh_ash()


func _build_records() -> void:
	var d: Dictionary = Records.data
	_section_title("ОБЫЧНЫЕ ЗАБЕГИ")
	var fastest := float(d.get("fastest_win", 0.0))
	var asc := int(d.get("highest_ascension_win", -1))
	_wrap_grid([
		["Всего забегов", str(int(d.get("runs", 0)))],
		["Побед", str(int(d.get("wins", 0)))],
		["Лучшее золото", str(int(d.get("best_gold", 0)))],
		["Больше всего убийств", str(int(d.get("best_kills", 0)))],
		["Быстрейшее прохождение", (Records.format_time(fastest) if fastest > 0.0 else "—")],
		["Победа на договоре сложности", (str(asc) if asc >= 0 else "—")],
		["Бесконечная пустошь — глубина", str(int(d.get("best_endless", 0)))],
		["Открыто достижений", "%d / %d" % [Achievements.unlocked_count(), Achievements.LIST.size()]],
	])

	_section_title("ЕЖЕДНЕВНЫЙ ЗАБЕГ")
	var daily_fast := float(d.get("daily_fastest", 0.0))
	var daily_date := str(d.get("daily_date", ""))
	_wrap_grid([
		["Дата рекорда", (daily_date if daily_date != "" else "—")],
		["Рекорд дня по золоту", str(int(d.get("daily_best_gold", 0)))],
		["Лучшее время дня", (Records.format_time(daily_fast) if daily_fast > 0.0 else "—")],
		["Побед в ежедневном забеге", str(int(d.get("daily_wins", 0)))],
	], Color(0.3, 0.26, 0.38))

	_section_title("ЕЖЕНЕДЕЛЬНЫЙ ЧЕЛЛЕНДЖ")
	var weekly_fast := float(d.get("weekly_fastest", 0.0))
	var weekly_key := str(d.get("weekly_key", ""))
	_wrap_grid([
		["Неделя рекорда", (weekly_key if weekly_key != "" else "—")],
		["Рекорд недели по золоту", str(int(d.get("weekly_best_gold", 0)))],
		["Лучшее время недели", (Records.format_time(weekly_fast) if weekly_fast > 0.0 else "—")],
		["Побед в челлендже недели", str(int(d.get("weekly_wins", 0)))],
	], Color(0.42, 0.34, 0.2))
	_content.add_child(_text_label("Текущая неделя: %s. Рекорды хранятся в user://records.cfg; достижения — в user://achievements.cfg." % GameState.weekly_rules_text(), 11, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER))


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

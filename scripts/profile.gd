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
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		_back()


func _build() -> void:
	_ash_label = UIKit.label("", 14, UIKit.GOLD)
	var v := PaperUI.page(self, "Профиль охотника", _ash_label, PaperUI.menu_button(_back))
	var width := 212
	var tabs := UIKit.hbox(6)
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(tabs)
	for tab in TABS:
		var btn := PaperUI.tab(tab.name, width)
		btn.pressed.connect(_select_tab.bind(tab.id))
		tabs.add_child(btn)
		_tab_buttons[tab.id] = btn
	v.add_child(UIKit.spacer(4))
	_scroll = PaperUI.entries()
	v.add_child(_scroll)
	_content = UIKit.vbox(8)
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_content)
	_select_tab(_tab)


func _refresh_ash() -> void:
	if _ash_label != null:
		_ash_label.text = "Пепел %d  ·  Слот %d" % [Meta.ash, GameState.active_slot]


func _select_tab(tab_id: String) -> void:
	_tab = tab_id
	Audio.click()
	for id in _tab_buttons.keys():
		var btn: Button = _tab_buttons[id]
		PaperUI.select_tab(btn, id == tab_id)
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
	var l := UIKit.label(text, maxi(13, font_size), color, align)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


func _section_title(text: String) -> void:
	var l := PaperUI.caption(text, 18)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(l)


func _row_panel(border: Color = Color("583e47"), bg: Color = Color("2b222e")) -> PanelContainer:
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
		var k := UIKit.label(str(row_data[0]), 14, UIKit.TEXT)
		k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var val := UIKit.label(str(row_data[1]), 15, UIKit.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
		val.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(k)
		grid.add_child(val)
	return grid


func _wrap_grid(rows: Array, border: Color = Color("583e47")) -> void:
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
	_row_panel().add_child(_stat_grid(slot_lines, 2))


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
	head_box.add_child(UIKit.label("Награды сохраняются между забегами.", 11, UIKit.MUTED))
	var claim_all_btn := PaperUI.tab("Забрать всё", 170)
	claim_all_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	claim_all_btn.visible = Achievements.unclaimed_count() > 1
	if claim_all_btn.visible:
		claim_all_btn.pressed.connect(_claim_all)
	head_row.add_child(claim_all_btn)

	for def in Achievements.LIST:
		var id := str(def.get("id", ""))
		var unlocked := Achievements.is_unlocked(id)
		var claimed := Achievements.is_claimed(id)
		var border := Color("583e47")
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
		var progress_text := "Награда получена" if claimed else "Выполнено" if unlocked else "Прогресс: %d / %d" % [cur, int(def.get("target", 1))]
		texts.add_child(UIKit.label(progress_text, 11, UIKit.GOLD if unlocked else UIKit.MUTED))
		if unlocked and not claimed:
			var claim_btn := PaperUI.tab("Забрать", 150)
			claim_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			claim_btn.pressed.connect(_claim.bind(id))
			row.add_child(claim_btn)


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
	_content.add_child(_text_label("Текущая неделя · %s" % GameState.weekly_rules_text(), 11, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER))


func _back() -> void:
	Audio.click()
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")

extends Control
## Кодекс: персонажи, предметы (с легендарными эффектами), враги, боссы,
## места интереса и рекорды забегов. Открывается из главного меню.

const TABS := [
	{"id": "characters", "name": "Персонажи"},
	{"id": "items", "name": "Предметы"},
	{"id": "enemies", "name": "Враги"},
	{"id": "bosses", "name": "Боссы"},
	{"id": "places", "name": "Места и события"},
	{"id": "records", "name": "Рекорды"},
	{"id": "achievements", "name": "Достижения"},
]

const ATTACK_NAMES := {
	"radial": "Веер снарядов",
	"slam": "Слэм по площади",
	"summon": "Призыв свиты",
	"charge": "Таран-рывок",
	"spiral": "Спиральный обстрел",
	"cross": "Крестовой залп",
	"pillars": "Столбы обета",
}

var _tab := "characters"
var _tab_buttons := {}
var _content: VBoxContainer
var _scroll: ScrollContainer
var _back_button: Button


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
	backdrop.modulate = Color(0.7, 0.7, 0.85, 0.45)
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
	_back_button = UIKit.button("← В МЕНЮ", 13, UIKit.MUTED, Vector2(150, 36))
	_back_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_back_button.pressed.connect(_back)
	top.add_child(_back_button)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	var records_label := UIKit.label("РЕКОРДЫ · ЗАБЕГОВ: %d · ПОБЕД: %d" % [int(Records.data.get("runs", 0)), int(Records.data.get("wins", 0))], 12, UIKit.MUTED)
	records_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	records_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(records_label)

	v.add_child(UIKit.title("КОДЕКС ПЕПЕЛЬНОГО ОБЕТА", 34, UIKit.ACCENT))

	var tabs_row := UIKit.hbox(8)
	tabs_row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(tabs_row)
	for tab in TABS:
		var btn := UIKit.button(str(tab["name"]), 12, UIKit.MUTED, Vector2(148, 38))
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

	v.add_child(UIKit.label("ESC — назад · Рекорды и справка доступны из главного меню и кодекса", 11, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	_select_tab(_tab)


func _select_tab(tab_id: String) -> void:
	_tab = tab_id
	Audio.click()
	for id in _tab_buttons.keys():
		var btn: Button = _tab_buttons[id]
		btn.add_theme_color_override("font_color", UIKit.ACCENT if id == tab_id else UIKit.MUTED)
	_clear(_content)
	match tab_id:
		"characters":
			_build_characters()
		"items":
			_build_items()
		"enemies":
			_build_enemies()
		"bosses":
			_build_bosses()
		"places":
			_build_places()
		"records":
			_build_records()
		"achievements":
			_build_achievements()
	_scroll.scroll_vertical = 0


func _clear(container: Node) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()


func _text_label(text: String, font_size: int, color: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := UIKit.label(text, font_size, color, align)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


func _row_panel() -> Array:
	var p := UIKit.panel(Color(0.1, 0.09, 0.135, 0.9), Color(0.24, 0.21, 0.3), 6, 1)
	_content.add_child(p)
	var h := UIKit.hbox(12)
	p.add_child(h)
	return [p, h]


func _icon(path: String, size: int, modulate: Color = Color.WHITE) -> TextureRect:
	var tex := TextureRect.new()
	if ResourceLoader.exists(path):
		tex.texture = load(path)
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tex.custom_minimum_size = Vector2(size, size)
	tex.modulate = modulate
	tex.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return tex


func _section_title(text: String) -> void:
	var l := UIKit.label(text, 16, UIKit.ACCENT_2, HORIZONTAL_ALIGNMENT_CENTER)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(l)


func _build_characters() -> void:
	for id in DB.CHARACTER_ORDER:
		var cfg: Dictionary = DB.character(str(id))
		var accent: Color = cfg.get("color", UIKit.ACCENT)
		var parts := _row_panel()
		var h: HBoxContainer = parts[1]
		h.add_child(_icon(str(cfg.get("sprite", "")), 78))
		var box := UIKit.vbox(3)
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(box)
		box.add_child(UIKit.label("%s  ·  %s" % [str(cfg.get("name", "")), str(cfg.get("role", ""))], 20, accent))
		box.add_child(_text_label(str(cfg.get("desc", "")), 13, UIKit.TEXT))
		box.add_child(_text_label("Пассивно: %s" % str(cfg.get("passive", "")), 12, UIKit.MUTED))
		var weapon: Dictionary = cfg.get("weapon", {})
		var skill: Dictionary = cfg.get("skill", {})
		box.add_child(_text_label("Атака: %s  ·  Умение (ПКМ / RB): %s (перезарядка %.0f с)" % [str(weapon.get("name", "")), str(skill.get("name", "")), float(skill.get("cooldown", 9.0))], 12, UIKit.GOLD))
		var evo := DB.evolution(str(id))
		if not evo.is_empty():
			var evo_cond := "3 дара обелисков за забег" if str(id) == "ascetic" else "2 легендарных предмета"
			box.add_child(_text_label("Эволюция приёма «%s»: %s  Условие: побеждённый Стражник врат + %s." % [str(evo.get("name", "")), str(evo.get("desc", "")), evo_cond], 12, UIKit.ACCENT_2))


func _build_items() -> void:
	_section_title("ПРЕДМЕТЫ · 4 РЕДКОСТИ · ×1 / ×1.8 / ×3 / ×4.6 К СТАТАМ")
	for set_id in DB.SET_ORDER:
		var set_cfg: Dictionary = DB.SETS[set_id]
		var names: Array[String] = []
		for item_id in set_cfg.get("items", []):
			names.append(str(DB.item(str(item_id)).get("name", item_id)))
		var set_l := _text_label("Сет «%s» (%s): %s" % [str(set_cfg.get("name", "")), ", ".join(names), str(set_cfg.get("desc", ""))], 11, set_cfg.get("color", UIKit.ACCENT_2))
		_content.add_child(set_l)
	for id in DB.ITEMS.keys():
		var cfg: Dictionary = DB.item(str(id))
		var parts := _row_panel()
		var h: HBoxContainer = parts[1]
		h.add_child(_icon(DB.item_icon_path(str(id)), 54))
		var box := UIKit.vbox(2)
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(box)
		box.add_child(UIKit.label(str(cfg.get("name", str(id))), 16, UIKit.ACCENT))
		box.add_child(_text_label("Обычный: %s  ·  Легендарный: %s" % [
			DB.stats_description(DB.item_stats(str(id), 0)),
			DB.stats_description(DB.item_stats(str(id), 3))], 12, UIKit.MUTED))
		var leg := DB.legendary_effect(str(id))
		if not leg.is_empty():
			box.add_child(_text_label("«%s»: %s" % [str(leg.get("name", "")), str(leg.get("desc", ""))], 12, UIKit.GOLD))


func _build_enemies() -> void:
	var order := ["slime", "slimelet", "runner", "skeleton", "bomber", "brute", "shaman", "bulwark", "mortar", "elite"]
	for type_id in order:
		if not DB.ENEMIES.has(type_id):
			continue
		var cfg: Dictionary = DB.ENEMIES[type_id]
		var parts := _row_panel()
		var h: HBoxContainer = parts[1]
		h.add_child(_icon(str(cfg.get("sprite", "")), 58))
		var box := UIKit.vbox(2)
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(box)
		box.add_child(UIKit.label(str(cfg.get("name", type_id)), 15, UIKit.TEXT))
		box.add_child(_text_label(str(cfg.get("desc", "")), 12, UIKit.MUTED))
		box.add_child(_text_label("HP %d · урон %d · опыт %d · золото %d" % [int(cfg.get("hp", 0)), int(cfg.get("damage", 0)), int(cfg.get("xp", 0)), int(cfg.get("gold", 0))], 11, UIKit.MUTED))

	_section_title("ЭЛИТНЫЕ МОДИФИКАТОРЫ ЛИДЕРОВ ОТРЯДОВ")
	var mod_desc := {
		"shield": "Двойной запас здоровья; выглядит крупнее и светлее.",
		"venom": "Сильнее бьёт; зеленоватый оттенок.",
		"necro": "После смерти призывает двух малых слизней.",
		"volatile": "Взрывается при гибели, задевая героя рядом.",
	}
	for mod_id in DB.ELITE_MOD_ORDER:
		var mod_cfg: Dictionary = DB.ELITE_MODS.get(mod_id, {})
		var parts := _row_panel()
		var h: HBoxContainer = parts[1]
		var box := UIKit.vbox(2)
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(box)
		box.add_child(UIKit.label(str(mod_cfg.get("name", mod_id)), 14, Color(mod_cfg.get("tint", UIKit.ACCENT))))
		box.add_child(_text_label(str(mod_desc.get(mod_id, "")), 12, UIKit.MUTED))

	_section_title("МИНИ-БОССЫ ВРАТ · У КАЖДОЙ ЛОКАЦИИ СВОЙ")
	for loc in DB.LOCATIONS:
		var gk: Dictionary = DB.miniboss(str(loc.get("id", "")))
		var gk_parts := _row_panel()
		var gk_h: HBoxContainer = gk_parts[1]
		gk_h.add_child(_icon(str(gk.get("sprite", "")), 64, gk.get("tint", Color.WHITE)))
		var gk_box := UIKit.vbox(2)
		gk_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gk_h.add_child(gk_box)
		gk_box.add_child(UIKit.label("%s  ·  %s" % [str(gk.get("name", "Мини-босс")), str(loc.get("name", ""))], 16, gk.get("color", Color(1.0, 0.72, 0.45))))
		gk_box.add_child(_text_label(str(gk.get("desc", "Мини-босс перед ареной Хранителя: пока он жив, врата не открываются. Даёт много опыта, золота и предмет.")), 12, UIKit.MUTED))
		gk_box.add_child(_text_label("HP %d · урон %d · опыт %d · золото %d" % [int(gk.get("hp", 0)), int(gk.get("damage", 0)), int(gk.get("xp", 0)), int(gk.get("gold", 0))], 11, UIKit.MUTED))


func _build_bosses() -> void:
	for id in DB.BOSSES.keys():
		var cfg: Dictionary = DB.BOSSES[id]
		var parts := _row_panel()
		var h: HBoxContainer = parts[1]
		h.add_child(_icon(str(cfg.get("sprite", "")), 86))
		var box := UIKit.vbox(3)
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(box)
		box.add_child(UIKit.label(str(cfg.get("name", id)), 20, cfg.get("color", UIKit.ACCENT)))
		box.add_child(UIKit.label(str(cfg.get("subtitle", "")), 12, UIKit.MUTED))
		box.add_child(_text_label(str(cfg.get("lore", "")), 13, UIKit.TEXT))
		var attack_names: Array[String] = []
		for attack_id in cfg.get("attacks", []):
			attack_names.append(str(ATTACK_NAMES.get(str(attack_id), str(attack_id))))
		box.add_child(_text_label("Атаки: %s" % ", ".join(attack_names), 12, UIKit.GOLD))
		box.add_child(_text_label("HP %d · на половине здоровья входит во вторую фазу: атаки чаще и плотнее." % int(cfg.get("hp", 0)), 11, UIKit.MUTED))


func _build_places() -> void:
	_section_title("ЛОКАЦИИ ПУТИ И ИХ ХРАНИТЕЛИ")
	for loc in DB.LOCATIONS:
		var loc_cfg: Dictionary = loc
		var boss_cfg: Dictionary = DB.boss(str(loc_cfg.get("boss", "colossus")))
		var loc_parts := _row_panel()
		var loc_box := UIKit.vbox(2)
		loc_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		loc_parts[1].add_child(loc_box)
		var loc_col: Color = loc_cfg.get("palette", {}).get("accent", UIKit.ACCENT)
		loc_box.add_child(UIKit.label("%s  ·  %s" % [str(loc_cfg.get("tag", "")), str(loc_cfg.get("name", ""))], 16, loc_col))
		loc_box.add_child(_text_label(str(loc_cfg.get("story", "")), 12, UIKit.TEXT))
		loc_box.add_child(_text_label("Модификатор: %s  ·  Цель врат: %s  ·  Хранитель: %s." % [str(loc_cfg.get("modifier_text", "")), str(loc_cfg.get("goal_text", "")), str(boss_cfg.get("name", ""))], 11, UIKit.MUTED))

	_section_title("СОБЫТИЯ-ВЫБОРЫ НА МАРШРУТЕ")
	for event_id in DB.EVENT_ORDER:
		var ev: Dictionary = DB.EVENTS[event_id]
		var ev_parts := _row_panel()
		var ev_box := UIKit.vbox(2)
		ev_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ev_parts[1].add_child(ev_box)
		ev_box.add_child(UIKit.label(str(ev.get("name", event_id)), 15, ev.get("color", UIKit.ACCENT)))
		ev_box.add_child(_text_label(str(ev.get("subtitle", "")), 12, UIKit.TEXT))
		var opt_lines: Array[String] = []
		for opt in ev.get("options", []):
			opt_lines.append("• %s (%s)" % [str(opt.get("title", "")), str(opt.get("subtitle", ""))])
		ev_box.add_child(_text_label("\n".join(opt_lines), 12, UIKit.MUTED))

	_section_title("ПОГОДНЫЕ МОДИФИКАТОРЫ ЛОКАЦИИ")
	for weather_id in DB.WEATHER_ORDER:
		var wcfg: Dictionary = DB.WEATHERS[weather_id]
		var wparts := _row_panel()
		var wbox := UIKit.vbox(2)
		wbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wparts[1].add_child(wbox)
		wbox.add_child(UIKit.label(str(wcfg.get("name", weather_id)), 14, wcfg.get("color", UIKit.ACCENT)))
		wbox.add_child(_text_label(str(wcfg.get("desc", "")), 12, UIKit.MUTED))

	_section_title("КОНТРАКТЫ ЛОКАЦИИ · НАГРАДА ЗОЛОТОМ И ПЕПЛОМ")
	for contract_id in DB.CONTRACT_ORDER:
		var ccfg: Dictionary = DB.CONTRACTS[contract_id]
		var cparts := _row_panel()
		var cbox := UIKit.vbox(2)
		cbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cparts[1].add_child(cbox)
		cbox.add_child(UIKit.label("%s  ·  +%d золота, +%d пепла" % [str(ccfg.get("name", contract_id)), int(ccfg.get("gold", 0)), int(ccfg.get("ash", 0))], 14, ccfg.get("color", UIKit.GOLD)))
		cbox.add_child(_text_label(str(ccfg.get("desc", "")), 12, UIKit.MUTED))

	_section_title("СТАРТОВЫЕ РЕЛИКВИИ · ВЫБОР 1 ИЗ 3 ПЕРЕД ЛОКАЦИЕЙ")
	for relic_id_v in DB.RELIC_ORDER + DB.RELIC_UNLOCK_ORDER:
		var relic_id := str(relic_id_v)
		var rcfg: Dictionary = DB.RELICS[relic_id]
		var rparts := _row_panel()
		var rbox := UIKit.vbox(2)
		rbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rparts[1].add_child(rbox)
		var unlocked_relic := Meta.is_relic_unlocked(relic_id)
		var lock_note := ""
		if DB.RELIC_UNLOCK_ORDER.has(relic_id):
			lock_note = "  ·  открыто" if unlocked_relic else "  ·  открывается за пепел в «Наследии пепла» (в ежедневных и недельных забегах недоступно)"
		rbox.add_child(UIKit.label("%s — %s%s" % [str(rcfg.get("name", relic_id)), str(rcfg.get("desc", "")), lock_note], 13, rcfg.get("color", UIKit.ACCENT) if unlocked_relic else UIKit.MUTED))
	_section_title("МЕСТА ИНТЕРЕСА И МЕХАНИКИ")

	var entries := [
		["Точка появления", "Круг с руной в начале маршрута. Отсюда начинается дорога с пунктиром и стрелками; экранная стрелка ведёт к вратам или Печати."],
		["Обелиск (Hades-стиль)", "Выбор из трёх даров с редкостью: Война (+урон), Ветер (+скорость), Стойкость (+макс. HP), Кровь (+вампиризм), Точность (+крит). Дары разных тем складываются в дуо-синергии (10 пар)."],
		["Привал (Slay the Spire-стиль)", "Костёр даёт один выбор: отдохнуть (+25% HP), заточить предмет (ранг +1) или помолиться (случайный дар до конца локации)."],
		["Алтарь риска (Risk of Rain 2-стиль)", "20 золота запускают волну из 6 врагов с элитным лидером и Клятвоносцем. После зачистки — золото, лечение и 1–2 предмета не ниже редкого."],
		["Развилка пути", "Выбор тропы: Тропа битвы (засада с элитным лидером и Клятвоносцем, награда — золото, предмет, лечение) или Тихая тропа (+20% HP и золото)."],
		["Сундук", "Открывается по E: золото и предмет не ниже редкого (или опыт для тех, кому предметы не выпадают)."],
		["Лагерь", "Два шатра и сундук с добычей. Сундук откроется только после того, как перебита охрана рядом."],
		["Источник", "Одноразово восстанавливает 40% здоровья."],
		["Ящики и бочки", "Ящики разбиваются и роняют золото, лечение, иногда предмет или опыт. Взрывные бочки детонируют по площади 155 px (48 урона врагам, 16 герою вблизи) и цепляют соседние бочки."],
		["Караван смертных", "Патрулирует дорогу туда-обратно и стреляет веером. Уничтожение даёт 2 предмета, золото, опыт и шанс лечения. Доступен только Теневому убийце."],
		["Мини-боссы врат", "Перед ареной Хранителя стоит уникальный мини-босс локации: Стражник врат, Мастер шестерён, Палач обетов или Хранитель порога. Пока он жив, врата закрыты. Условия врат: Пустошь — дойти, Шахты — убить 28 врагов, Пустошь Обетов — снять 3 Печати с Клятвоносцев, Башня Обета — убить 36 служителей."],
		["Ежедневный забег и бесконечность", "Ежедневный забег использует сид от даты: враги, лавка и награды одинаковы для всех. После финала можно уйти в Бесконечную пустошь — локации идут по кругу, враги и награды растут."],
	]
	for entry in entries:
		var parts := _row_panel()
		var h: HBoxContainer = parts[1]
		var box := UIKit.vbox(2)
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(box)
		box.add_child(UIKit.label(str(entry[0]), 15, UIKit.ACCENT))
		box.add_child(_text_label(str(entry[1]), 12, UIKit.TEXT))


func _build_records() -> void:
	var d: Dictionary = Records.data
	_section_title("РЕКОРДЫ ЗАБЕГОВ")
	var fastest := float(d.get("fastest_win", 0.0))
	var asc := int(d.get("highest_ascension_win", -1))
	var rows := [
		["Всего забегов", str(int(d.get("runs", 0)))],
		["Побед (финал обычного забега)", str(int(d.get("wins", 0)))],
		["Лучшее золото", str(int(d.get("best_gold", 0)))],
		["Больше всего убийств", str(int(d.get("best_kills", 0)))],
		["Быстрейшее прохождение", (Records.format_time(fastest) if fastest > 0.0 else "—")],
		["Победа на договоре сложности", (str(asc) if asc >= 0 else "—")],
		["Бесконечная пустошь — глубина", str(int(d.get("best_endless", 0)))],
	]
	var parts := _row_panel()
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 8)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parts[1].add_child(grid)
	for row_data in rows:
		var k := UIKit.label(str(row_data[0]), 13, UIKit.MUTED)
		k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var val := UIKit.label(str(row_data[1]), 14, UIKit.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
		val.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(k)
		grid.add_child(val)

	_section_title("ЕЖЕДНЕВНЫЙ ЗАБЕГ")
	var daily_fast := float(d.get("daily_fastest", 0.0))
	var daily_date := str(d.get("daily_date", ""))
	var daily_rows := [
		["Дата рекорда", (daily_date if daily_date != "" else "—")],
		["Рекорд дня по золоту", str(int(d.get("daily_best_gold", 0)))],
		["Лучшее время дня", (Records.format_time(daily_fast) if daily_fast > 0.0 else "—")],
		["Побед в ежедневном забеге", str(int(d.get("daily_wins", 0)))],
	]
	var dparts := _row_panel()
	var dgrid := GridContainer.new()
	dgrid.columns = 4
	dgrid.add_theme_constant_override("h_separation", 26)
	dgrid.add_theme_constant_override("v_separation", 8)
	dgrid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dparts[1].add_child(dgrid)
	for row_data in daily_rows:
		var k := UIKit.label(str(row_data[0]), 13, UIKit.MUTED)
		k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var val := UIKit.label(str(row_data[1]), 14, UIKit.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
		val.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dgrid.add_child(k)
		dgrid.add_child(val)

	_section_title("ЕЖЕНЕДЕЛЬНЫЙ ЧЕЛЛЕНДЖ")
	var weekly_fast := float(d.get("weekly_fastest", 0.0))
	var weekly_key := str(d.get("weekly_key", ""))
	var weekly_rows := [
		["Неделя рекорда", (weekly_key if weekly_key != "" else "—")],
		["Рекорд недели по золоту", str(int(d.get("weekly_best_gold", 0)))],
		["Лучшее время недели", (Records.format_time(weekly_fast) if weekly_fast > 0.0 else "—")],
		["Побед в челлендже недели", str(int(d.get("weekly_wins", 0)))],
	]
	var wparts := _row_panel()
	var wgrid := GridContainer.new()
	wgrid.columns = 4
	wgrid.add_theme_constant_override("h_separation", 26)
	wgrid.add_theme_constant_override("v_separation", 8)
	wgrid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wparts[1].add_child(wgrid)
	for row_data in weekly_rows:
		var wk := UIKit.label(str(row_data[0]), 13, UIKit.MUTED)
		wk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var wval := UIKit.label(str(row_data[1]), 14, UIKit.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
		wval.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wgrid.add_child(wk)
		wgrid.add_child(wval)
	_content.add_child(_text_label("Сейчас идёт %s. Рекорды сохраняются в user://records.cfg и не сбрасываются при смерти; экран итогов доступен с экранов победы и поражения." % GameState.weekly_rules_text(), 12, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER))


func _build_achievements() -> void:
	_section_title("ДОСТИЖЕНИЯ ОХОТНИКА  ·  ОТКРЫТО %d / %d  ·  НЕЗАБРАННЫХ НАГРАД: %d" % [
		Achievements.unlocked_count(), Achievements.LIST.size(), Achievements.unclaimed_count()])
	var head_parts := _row_panel()
	var head_box := UIKit.vbox(2)
	head_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_parts[1].add_child(head_box)
	head_box.add_child(_text_label("Награды пеплом за достижения можно забрать здесь или в «Профиле охотника». Пепел тратится на вечные улучшения и наследия в «Пепле памяти».", 12, UIKit.MUTED))
	for def in Achievements.LIST:
		var id := str(def.get("id", ""))
		var unlocked_a := Achievements.is_unlocked(id)
		var claimed_a := Achievements.is_claimed(id)
		var parts := _row_panel()
		var row: HBoxContainer = parts[1]
		var box := UIKit.vbox(2)
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(box)
		var name_col := UIKit.MUTED
		if unlocked_a and not claimed_a:
			name_col = UIKit.GOLD
		elif unlocked_a and claimed_a:
			name_col = Color(0.62, 0.92, 0.64)
		box.add_child(UIKit.label("%s  ·  награда %d пепла" % [str(def.get("name", "")), int(def.get("reward", 0))], 15, name_col))
		box.add_child(_text_label(str(def.get("desc", "")), 12, UIKit.TEXT if unlocked_a else UIKit.MUTED))
		var cur := mini(Achievements.get_stat(str(def.get("stat", ""))), int(def.get("target", 1)))
		box.add_child(UIKit.label(("Выполнено" if unlocked_a else "Прогресс: %d / %d" % [cur, int(def.get("target", 1))]), 11, UIKit.GOLD if unlocked_a else UIKit.MUTED))
		if unlocked_a and not claimed_a:
			var btn := UIKit.button("ЗАБРАТЬ +%d" % int(def.get("reward", 0)), 13, UIKit.GOLD, Vector2(150, 36))
			btn.pressed.connect(_claim_achievement.bind(id))
			row.add_child(btn)
		elif unlocked_a and claimed_a:
			var got := UIKit.button("ПОЛУЧЕНО", 12, Color(0.55, 0.8, 0.58), Vector2(150, 36))
			got.disabled = true
			row.add_child(got)
		else:
			var wait := UIKit.button("В ПРОЦЕССЕ", 12, UIKit.MUTED, Vector2(150, 36))
			wait.disabled = true
			row.add_child(wait)
	_content.add_child(_text_label("Достижения и статистика профиля хранятся в user://achievements.cfg.", 11, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER))


func _claim_achievement(id: String) -> void:
	var reward := Achievements.claim(id)
	if reward > 0:
		Audio.sfx("legendary", -8.0, 1.15, 0.03)
	_clear(_content)
	_build_achievements()
	_scroll.scroll_vertical = 0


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

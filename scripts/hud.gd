extends CanvasLayer
## Боевой HUD, экраны паузы/инвентаря, выбора улучшений, смерти и победы.

const CROSSHAIR_SCRIPT := preload("res://scripts/crosshair.gd")
const SKILL_ICON_SCRIPT := preload("res://scripts/skill_icon.gd")
const MINIMAP_SCRIPT := preload("res://scripts/minimap.gd")
const SCREEN_FX_SHADER := """
shader_type canvas_item;
uniform float vignette : hint_range(0.0, 1.0) = 0.5;
uniform float grain : hint_range(0.0, 0.2) = 0.018;
uniform float hurt : hint_range(0.0, 1.0) = 0.0;
uniform float low_hp : hint_range(0.0, 1.0) = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
vec4 over(vec4 dst, vec4 src) {
	float a = src.a + dst.a * (1.0 - src.a);
	vec3 rgb = (src.rgb * src.a + dst.rgb * dst.a * (1.0 - src.a)) / max(a, 0.0001);
	return vec4(rgb, a);
}
void fragment() {
	vec2 c = UV - 0.5;
	float d = length(c * vec2(1.18, 1.0));
	vec4 acc = vec4(0.0);
	acc = over(acc, vec4(0.015, 0.01, 0.045, smoothstep(0.42, 1.02, d) * vignette));
	acc = over(acc, vec4(0.05, 0.04, 0.15, smoothstep(0.32, 0.0, UV.y) * 0.22));
	acc = over(acc, vec4(0.14, 0.06, 0.03, smoothstep(0.62, 1.0, UV.y) * 0.15));
	float red = clamp(hurt * 0.62 + low_hp * 0.42, 0.0, 1.0) * smoothstep(0.26, 0.86, d);
	acc = over(acc, vec4(0.82, 0.06, 0.08, clamp(red, 0.0, 0.86)));
	float n = hash(floor(UV * vec2(960.0, 540.0)) + floor(TIME * 22.0));
	acc = over(acc, vec4(vec3(step(0.5, n)), abs(n - 0.5) * 2.0 * grain));
	COLOR = acc;
}
"""

var game: Node

var _root: Control
var _crosshair: Control
var _vignette: ColorRect
var _screen_fx: ColorRect
var _screen_mat: ShaderMaterial
var _hurt_tween: Tween

var _combat: Control
var _char_label: Label
var _hp_label: Label
var _hp_bar: ProgressBar
var _xp_label: Label
var _xp_bar: ProgressBar
var _objective_label: Label
var _objective_bar: ProgressBar
var _objective_panel: PanelContainer
var _caravan_label: Label
var _guide: Control
var _guide_script: Script = preload("res://scripts/nav_arrow.gd")
var _location_label: Label
var _gold_label: Label
var _items_label: Label
var _items_row: HBoxContainer

var _toast_panel: PanelContainer
var _toast_label: Label
var _toast_tween: Tween
var _banner_box: VBoxContainer
var _banner_title: Label
var _banner_sub: Label
var _banner_tween: Tween

var _boss_box: PanelContainer
var _boss_name: Label
var _boss_sub: Label
var _boss_bar: ProgressBar

var _levelup_layer: Control
var _level_heading: Label
var _levelup_cards: HBoxContainer
var _levelup_options: Array = []
var _levelup_open := false

var _pause_layer: Control
var _pause_open := false
var _stats_grid: GridContainer
var _items_box: VBoxContainer
var _items_title: Label
var _craft_button: Button
var _restriction_label: Label
var _pause_char_label: Label
var _passive_label: Label
var _resume_button: Button

var _intro_layer: Control
var _intro_name: Label
var _intro_sub: Label
var _intro_lore: Label
var _intro_open := false

var _death_layer: Control
var _death_open := false
var _victory_layer: Control
var _victory_open := false

var _settings_panel: Control
var _settings_open := false

## Лавка в духе Brotato: витрина товаров, покупка и обновление ассортимента.
var _shop_layer: Control
var _shop_open := false
var _shop_ref: Node
var _shop_offers_box: HBoxContainer
var _shop_gold_label: Label
var _shop_reroll_btn: Button

## Универсальное модальное окно выбора (привал, обелиск, развилка).
var _choice_layer: Control
var _choice_title: Label
var _choice_sub: Label
var _choice_cards: HBoxContainer
var _choice_open := false
var _choice_options: Array = []
var _choice_callback: Callable = Callable()
var _skill_label: Label
## Экран итогов забега (открывается с экранов победы/смерти).
var _summary_layer: Control
var _summary_open := false
var _summary_close_button: Button
## Панель погоды/реликвии/контракта под целью (обновляется каждый кадр).
var _contract_panel: PanelContainer
var _contract_weather_label: Label
var _contract_contract_label: Label
## Иконка умения с радиальным кулдауном и мини-карта маршрута.
var _skill_icon: Control
var _minimap: Control


func setup(game_ref: Node) -> void:
	game = game_ref
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10
	_build_main()
	_build_levelup()
	_build_pause()
	_build_shop()
	_build_choice()
	_build_boss_intro()

	GameState.xp_changed.connect(_on_xp_changed)
	GameState.gold_changed.connect(_on_gold_changed)
	GameState.items_changed.connect(_on_items_changed)
	GameState.leveled_up.connect(_on_leveled_up)
	GameState.message.connect(_on_message)
	if game.player != null:
		game.player.health_changed.connect(_on_health_changed)
		update_hp(game.player.hp, game.player.max_hp)

	_on_xp_changed(GameState.xp, GameState.xp_need())
	_on_gold_changed(GameState.gold)
	_refresh_top_items()
	var loc_text := str(game.location.get("name", ""))
	if GameState.daily_run:
		loc_text += "  ·  ЕЖЕДНЕВНЫЙ ЗАБЕГ"
	elif GameState.weekly_run:
		loc_text += "  ·  ЧЕЛЛЕНДЖ НЕДЕЛИ"
	elif GameState.endless_mode:
		loc_text += "  ·  БЕСКОНЕЧНОСТЬ · ГЛУБИНА %d" % (GameState.endless_depth + 1)
	_location_label.text = loc_text

	Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)
	_crosshair.visible = true

	if GameState.pending_levelups > 0:
		await get_tree().create_timer(0.6).timeout
		if is_inside_tree():
			_show_levelup()


## ---------------------------------------------------------------------------
## ПОСТРОЕНИЕ
## ---------------------------------------------------------------------------

func _build_main() -> void:
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.set_full_rect(_root)
	add_child(_root)

	# --- Экранный эффект: виньетка, зерно плёнки, красные края при ранении ---
	var fx_shader := Shader.new()
	fx_shader.code = SCREEN_FX_SHADER
	_screen_mat = ShaderMaterial.new()
	_screen_mat.shader = fx_shader
	_screen_fx = ColorRect.new()
	_screen_fx.color = Color.WHITE
	_screen_fx.material = _screen_mat
	_screen_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.set_full_rect(_screen_fx)
	_root.add_child(_screen_fx)

	_combat = Control.new()
	_combat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.set_full_rect(_combat)
	_root.add_child(_combat)

	var left := PaperUI.campaign_panel(Color("191420df"), Color("926957"), 9)
	_place(left, 0, 0, 0, 0, 16, 14, 304, 90)
	_combat.add_child(left)
	var lv := UIKit.vbox(3)
	left.add_child(lv)
	var health := UIKit.hbox(6)
	lv.add_child(health)
	_char_label = PaperUI.caption("", 15)
	_char_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	health.add_child(_char_label)
	_hp_label = UIKit.label("", 14, UIKit.TEXT)
	_hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	health.add_child(_hp_label)
	_hp_bar = UIKit.bar(UIKit.HP, 12)
	lv.add_child(_hp_bar)
	var experience := UIKit.hbox(8)
	lv.add_child(experience)
	_xp_bar = UIKit.bar(UIKit.XP, 5)
	_xp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_xp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	experience.add_child(_xp_bar)
	_xp_label = UIKit.label("", 11, UIKit.MUTED)
	experience.add_child(_xp_label)

	# --- Под левым верхом: иконка умения с радиальным КД, подпись и идеальный рывок ---
	_skill_icon = SKILL_ICON_SCRIPT.new()
	_skill_icon.position = Vector2(18, 97)
	_skill_icon.size = Vector2(44, 44)
	_skill_icon.visible = false
	_combat.add_child(_skill_icon)
	_skill_label = UIKit.label("", 12, UIKit.GOLD)
	_skill_label.add_theme_constant_override("outline_size", 4)
	_skill_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_skill_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_skill_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_place(_skill_label, 0, 0, 0, 0, 70, 97, 305, 141)
	_combat.add_child(_skill_label)

	# --- Центр сверху: цель ---
	var obj := PaperUI.campaign_panel(Color("191420df"), Color("926957"), 7)
	_place(obj, 0.5, 0, 0.5, 0, -210, 14, 210, 60)
	_combat.add_child(obj)
	_objective_panel = obj
	var ov := UIKit.vbox(4)
	obj.add_child(ov)
	_objective_label = UIKit.label("", 15, UIKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	ov.add_child(_objective_label)
	_objective_bar = UIKit.bar(UIKit.ACCENT, 5.0)
	ov.add_child(_objective_bar)

	# Под целью остаётся только прогресс контракта.
	_contract_panel = PanelContainer.new()
	var csb := UIKit.stylebox(Color("191420c2"), Color.TRANSPARENT, 2, 0)
	csb.content_margin_left = 10
	csb.content_margin_right = 10
	csb.content_margin_top = 5
	csb.content_margin_bottom = 5
	_contract_panel.add_theme_stylebox_override("panel", csb)
	_contract_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_contract_panel, 0.5, 0, 0.5, 0, -210, 64, 210, 92)
	_combat.add_child(_contract_panel)
	var cv := UIKit.vbox(1)
	_contract_panel.add_child(cv)
	_contract_weather_label = UIKit.label("", 13, UIKit.GOLD)
	var weather := DB.weather(GameState.weather_id)
	var contract := DB.contract(GameState.contract_id)
	var notes := PackedStringArray()
	if not weather.is_empty():
		notes.append("ПОГОДА · %s — %s" % [weather.name, weather.short])
	if not contract.is_empty():
		notes.append("Контракт «%s» · %s · +%d золота, +%d пепла" % [contract.name, contract.short, contract.gold, contract.ash])
	_contract_weather_label.text = "\n".join(notes)
	_contract_weather_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_contract_weather_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_contract_contract_label = UIKit.label("", 12, UIKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_contract_contract_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_contract_contract_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cv.add_child(_contract_contract_label)

	_caravan_label = UIKit.label("КАРАВАН НА МАРШРУТЕ", 11, UIKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_caravan_label.add_theme_constant_override("outline_size", 4)
	_caravan_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_place(_caravan_label, 0.5, 0, 0.5, 0, -220, 96, 220, 117)
	_caravan_label.visible = false
	_combat.add_child(_caravan_label)

	# --- Указатель цели за краем экрана ---
	_guide = _guide_script.new()
	_guide.visible = false
	_combat.add_child(_guide)

	# --- Правый верх: локация, золото, предметы ---
	var right := PaperUI.campaign_panel(Color("191420df"), Color("926957"), 9)
	_place(right, 1, 0, 1, 0, -294, 14, -16, 14)
	_combat.add_child(right)
	var rv := UIKit.vbox(5)
	right.add_child(rv)
	var loot := UIKit.hbox(8)
	rv.add_child(loot)
	_gold_label = PaperUI.caption("", 16)
	_gold_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	loot.add_child(_gold_label)
	_items_label = UIKit.label("", 13, UIKit.TEXT)
	_items_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	loot.add_child(_items_label)
	_items_row = UIKit.hbox(3)
	_items_row.alignment = BoxContainer.ALIGNMENT_END
	rv.add_child(_items_row)

	# --- В правом нижнем углу: мини-карта маршрута ---
	_minimap = MINIMAP_SCRIPT.new()
	_minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_minimap, 1, 1, 1, 1, -204, -152, -16, -16)
	_combat.add_child(_minimap)
	_minimap.setup(game)

	# --- Тост ---
	_toast_panel = UIKit.panel(Color(0.06, 0.05, 0.09, 0.92), UIKit.BORDER, 8)
	_place(_toast_panel, 0.5, 1, 0.5, 1, -360, -80, 360, -24)
	_toast_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_toast_panel.visible = false
	_combat.add_child(_toast_panel)
	_toast_label = UIKit.label("", 14, UIKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_panel.add_child(_toast_label)

	# --- Баннер локации ---
	_banner_box = UIKit.vbox(2)
	_place(_banner_box, 0.5, 0, 0.5, 0, -460, 124, 460, 214)
	_combat.add_child(_banner_box)
	_banner_title = UIKit.title("", 32, UIKit.TEXT)
	_banner_box.add_child(_banner_title)
	_banner_sub = UIKit.label("", 16, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_banner_sub.add_theme_constant_override("outline_size", 4)
	_banner_sub.add_theme_color_override("font_outline_color", UIKit.BG)
	_banner_box.add_child(_banner_sub)
	_banner_box.visible = false

	# --- Полоса босса ---
	_boss_box = UIKit.panel(Color(0.1, 0.05, 0.08, 0.92), Color(0.65, 0.25, 0.2), 8)
	_place(_boss_box, 0.5, 0, 0.5, 0, -250, 16, 250, 98)
	_boss_box.visible = false
	_combat.add_child(_boss_box)
	var bv := UIKit.vbox(3)
	_boss_box.add_child(bv)
	_boss_name = UIKit.label("", 18, Color(1.0, 0.55, 0.4), HORIZONTAL_ALIGNMENT_CENTER)
	bv.add_child(_boss_name)
	_boss_sub = UIKit.label("", 11, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	bv.add_child(_boss_sub)
	_boss_bar = UIKit.bar(Color(0.85, 0.25, 0.2), 14.0)
	bv.add_child(_boss_bar)

	# --- Вспышка урона ---
	_vignette = ColorRect.new()
	_vignette.color = Color(0.7, 0.05, 0.08, 0.0)
	UIKit.set_full_rect(_vignette)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_vignette)

	# --- Прицел ---
	_crosshair = Control.new()
	_crosshair.set_script(CROSSHAIR_SCRIPT)
	UIKit.set_full_rect(_crosshair)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_crosshair)


func _build_levelup() -> void:
	_levelup_layer = _make_overlay(0.8)
	_levelup_layer.visible = false
	_root.add_child(_levelup_layer)
	var center := CenterContainer.new()
	UIKit.set_full_rect(center)
	_levelup_layer.add_child(center)
	var panel := PaperUI.frame(28)
	panel.custom_minimum_size = Vector2(1080, 0)
	center.add_child(panel)
	var v := UIKit.vbox(12)
	panel.add_child(v)
	v.add_child(PaperUI.crest(26))
	_level_heading = UIKit.title("", 34, PaperUI.PAPER)
	PaperUI.title(_level_heading)
	v.add_child(_level_heading)
	_levelup_cards = UIKit.hbox(10)
	_levelup_cards.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(_levelup_cards)
	v.add_child(UIKit.label("Выбери одно усиление мышью или клавишами 1–4", 14, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER))


func _build_pause() -> void:
	_pause_layer = _make_overlay(0.64)
	_pause_layer.visible = false
	_root.add_child(_pause_layer)
	var center := CenterContainer.new()
	UIKit.set_full_rect(center)
	_pause_layer.add_child(center)
	var panel := PaperUI.frame(30)
	panel.custom_minimum_size.x = 1160
	center.add_child(panel)
	var v := UIKit.vbox(9)
	panel.add_child(v)
	v.add_child(UIKit.title("Пауза", 38, UIKit.GOLD))
	v.add_child(PaperUI.crest())
	var head := UIKit.hbox(12)
	v.add_child(head)
	_pause_char_label = PaperUI.caption("", 17)
	_pause_char_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_pause_char_label)
	_location_label = UIKit.label("", 13, UIKit.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	_location_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(_location_label)

	var content := UIKit.hbox(24)
	v.add_child(content)

	var left := UIKit.vbox(6)
	left.custom_minimum_size = Vector2(560, 0)
	content.add_child(left)
	left.add_child(PaperUI.caption("Характеристики"))
	_stats_grid = GridContainer.new()
	_stats_grid.columns = 4
	_stats_grid.add_theme_constant_override("h_separation", 20)
	_stats_grid.add_theme_constant_override("v_separation", 2)
	left.add_child(_stats_grid)
	left.add_child(UIKit.spacer(3))
	var passive_panel := PaperUI.campaign_panel(Color("302432"), Color("624650"), 10)
	passive_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(passive_panel)
	var passive_scroll := PaperUI.entries()
	passive_scroll.custom_minimum_size = Vector2(0, 128)
	passive_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	passive_panel.add_child(passive_scroll)
	_passive_label = UIKit.label("", 13, UIKit.TEXT)
	_passive_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_passive_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var notes := UIKit.vbox(4)
	notes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	passive_scroll.add_child(notes)
	notes.add_child(_contract_weather_label)
	notes.add_child(_passive_label)

	var right := UIKit.vbox(6)
	right.custom_minimum_size = Vector2(510, 0)
	content.add_child(right)
	var item_head := UIKit.hbox(0)
	right.add_child(item_head)
	_items_title = PaperUI.caption("Предметы")
	_items_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item_head.add_child(_items_title)
	var scroll := PaperUI.entries()
	scroll.custom_minimum_size = Vector2(510, 286)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(scroll)
	_items_box = UIKit.vbox(4)
	_items_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_items_box)

	var craft_row := UIKit.hbox(10)
	right.add_child(craft_row)
	_craft_button = PaperUI.tab("Объединить", 154)
	_craft_button.pressed.connect(_on_craft_pressed)
	craft_row.add_child(_craft_button)
	_restriction_label = UIKit.label("", 13, UIKit.MUTED)
	_restriction_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_restriction_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	craft_row.add_child(_restriction_label)

	var footer := UIKit.hbox(10)
	v.add_child(footer)
	var abandon := PaperUI.tab("Сдаться", 142)
	abandon.add_theme_color_override("font_color", UIKit.ACCENT_2)
	abandon.tooltip_text = "Завершить забег и удалить его сохранение"
	abandon.pressed.connect(func(): game.go_to_menu())
	footer.add_child(abandon)
	var to_menu := PaperUI.menu_button(game.to_menu_keep_run)
	to_menu.tooltip_text = "Продолжить позже с начала локации"
	footer.add_child(to_menu)
	var settings := PaperUI.tab("Настройки", 154)
	settings.pressed.connect(_open_settings)
	footer.add_child(settings)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(spacer)
	var resume := PaperUI.campaign_button("Продолжить", 19, true, 44)
	resume.custom_minimum_size.x = 236
	resume.size_flags_horizontal = Control.SIZE_SHRINK_END
	resume.pressed.connect(_close_pause)
	footer.add_child(resume)
	_resume_button = resume


func _build_shop() -> void:
	_shop_layer = _make_overlay(0.8)
	_shop_layer.visible = false
	_root.add_child(_shop_layer)
	var center := CenterContainer.new()
	UIKit.set_full_rect(center)
	_shop_layer.add_child(center)
	var panel := PaperUI.frame(28)
	panel.custom_minimum_size = Vector2(1080, 0)
	center.add_child(panel)
	var v := UIKit.vbox(10)
	panel.add_child(v)

	var head := UIKit.hbox(10)
	v.add_child(head)
	var title := UIKit.title("ЛАВКА", 32, PaperUI.PAPER)
	PaperUI.title(title)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_shop_gold_label = UIKit.label("ЗОЛОТО 0", 18, UIKit.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_shop_gold_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(_shop_gold_label)

	v.add_child(UIKit.label("Выбери товар мышью или клавишами 1–4", 13, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	_shop_offers_box = UIKit.hbox(12)
	_shop_offers_box.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(_shop_offers_box)

	var footer := UIKit.hbox(10)
	v.add_child(footer)
	_shop_reroll_btn = UIKit.button("ОБНОВИТЬ — %d ◈  [R]" % DB.REROLL_COST, 14, UIKit.ACCENT_2, Vector2(260, 44))
	PaperUI.button(_shop_reroll_btn)
	_shop_reroll_btn.pressed.connect(_shop_reroll)
	footer.add_child(_shop_reroll_btn)
	var note := UIKit.label("В паузе объедини два предмета одной редкости, чтобы повысить ранг.", 11, UIKit.MUTED)
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer.add_child(note)
	var close := UIKit.button("УЙТИ  [ESC]", 14, UIKit.ACCENT, Vector2(170, 44))
	PaperUI.button(close)
	close.pressed.connect(_close_shop)
	footer.add_child(close)


func open_shop(shop_node: Node) -> void:
	if _shop_open or _levelup_open or _death_open or _victory_open or _intro_open or _pause_open or _settings_open:
		return
	_shop_open = true
	_shop_ref = shop_node
	_shop_layer.visible = true
	get_tree().paused = true
	_set_os_cursor(true)
	_crosshair.visible = false
	_refresh_shop()
	_animate_layer_open(_shop_layer)


func _close_shop() -> void:
	if not _shop_open:
		return
	_shop_open = false
	_shop_layer.visible = false
	_resume_if_possible()


func _refresh_shop() -> void:
	if _shop_ref == null or not is_instance_valid(_shop_ref) or _shop_offers_box == null:
		return
	var offers: Array = _shop_ref.get("offers")
	if offers.size() <= 0:
		return
	_shop_gold_label.text = "ЗОЛОТО  %d ◈" % GameState.gold
	if _shop_reroll_btn != null:
		var rc: int = GameState.ascension_reroll_cost()
		_shop_reroll_btn.text = "ОБНОВИТЬ — %d ◈  [R]" % rc
		_shop_reroll_btn.disabled = GameState.gold < rc
	_clear(_shop_offers_box)
	for i in offers.size():
		var offer: Dictionary = offers[i]
		var item_id := str(offer.get("item_id", "fang"))
		var rarity := int(offer.get("rarity", 0))
		var price := int(offer.get("price", 30))
		var bought := bool(offer.get("bought", false))
		var rarity_color: Color = DB.RARITY_COLORS[clampi(rarity, 0, DB.RARITY_COLORS.size() - 1)]
		var card := Button.new()
		card.custom_minimum_size = Vector2(240, 268)
		card.focus_mode = Control.FOCUS_ALL
		card.disabled = bought or GameState.gold < price
		_paper_offer(card, rarity_color)
		card.pressed.connect(_shop_buy.bind(i))
		_shop_offers_box.add_child(card)

		var box := UIKit.vbox(5)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.set_anchors_preset(Control.PRESET_FULL_RECT)
		box.offset_left = 12
		box.offset_right = -12
		box.offset_top = 8
		box.offset_bottom = -8
		card.add_child(box)
		var rarity_word: String = DB.RARITY_NAMES[clampi(rarity, 0, DB.RARITY_NAMES.size() - 1)]
		var top := UIKit.label("%s  ·  [%d]" % [rarity_word, i + 1], 11, rarity_color, HORIZONTAL_ALIGNMENT_CENTER)
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(top)
		var icon := TextureRect.new()
		icon.texture = load(DB.item_icon_path(item_id))
		if bought:
			icon.modulate = Color(0.4, 0.4, 0.45, 0.5)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(44, 44)
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(icon)
		var name_l := UIKit.label(DB.item_name(item_id, rarity), 15, UIKit.MUTED if bought else rarity_color, HORIZONTAL_ALIGNMENT_CENTER)
		name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(name_l)
		var desc_l := UIKit.label(DB.item_description(item_id, rarity), 12, UIKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
		desc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_l.size_flags_vertical = Control.SIZE_EXPAND_FILL
		desc_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(desc_l)
		var footer_l: Label
		if bought:
			footer_l = UIKit.label("КУПЛЕНО", 13, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		elif GameState.gold >= price:
			footer_l = UIKit.label("КУПИТЬ — %d ◈" % price, 14, UIKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
		else:
			footer_l = UIKit.label("НУЖНО %d ◈" % price, 14, Color(0.85, 0.35, 0.3), HORIZONTAL_ALIGNMENT_CENTER)
		footer_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(footer_l)
	_stagger_cards(_shop_offers_box)


func _shop_buy(index: int) -> void:
	if not _shop_open or _shop_ref == null or not is_instance_valid(_shop_ref):
		return
	_shop_ref.buy_offer(index)
	_refresh_shop()
	_refresh_top_items()


func _shop_reroll() -> void:
	if not _shop_open or _shop_ref == null or not is_instance_valid(_shop_ref):
		return
	if _shop_ref.reroll() == 1:
		_refresh_shop()


func _build_choice() -> void:
	_choice_layer = _make_overlay(0.78)
	_choice_layer.visible = false
	_root.add_child(_choice_layer)
	var center := CenterContainer.new()
	UIKit.set_full_rect(center)
	_choice_layer.add_child(center)
	var panel := PaperUI.frame(28)
	panel.custom_minimum_size = Vector2(1080, 0)
	center.add_child(panel)
	var v := UIKit.vbox(10)
	panel.add_child(v)
	_choice_title = UIKit.title("", 32, UIKit.ACCENT)
	v.add_child(PaperUI.crest(26))
	PaperUI.title(_choice_title)
	v.add_child(_choice_title)
	_choice_sub = UIKit.label("", 14, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_choice_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_choice_sub)
	_choice_cards = UIKit.hbox(12)
	_choice_cards.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(_choice_cards)
	var leave := PaperUI.campaign_button("Решить позже  [Esc]", 16, false, 40)
	leave.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	leave.custom_minimum_size.x = 240
	leave.pressed.connect(_close_choice)
	v.add_child(leave)


## Открыть модальное окно выбора. options: [{title, subtitle, desc, color, enabled, footer}].
## on_choose(index) вызывается после выбора и закрытия окна.
func open_choice(title_text: String, subtitle: String, options: Array, on_choose: Callable) -> bool:
	if _choice_open or _levelup_open or _pause_open or _death_open or _victory_open or _intro_open or _settings_open or _shop_open:
		return false
	if options.is_empty():
		return false
	_choice_open = true
	_choice_options = options.duplicate(true)
	_choice_callback = on_choose
	_choice_title.text = title_text
	_choice_title.add_theme_color_override("font_color", PaperUI.PAPER)
	_choice_sub.text = subtitle
	_choice_layer.visible = true
	get_tree().paused = true
	_set_os_cursor(true)
	_crosshair.visible = false
	_rebuild_choice_cards()
	_animate_layer_open(_choice_layer)
	return true


func _rebuild_choice_cards() -> void:
	if _choice_cards == null:
		return
	_clear(_choice_cards)
	var count := _choice_options.size()
	var card_w := 244.0 if count >= 4 else 300.0
	for i in count:
		var opt: Dictionary = _choice_options[i]
		var enabled := bool(opt.get("enabled", true))
		var color: Color = opt.get("color", UIKit.ACCENT)
		var card := Button.new()
		card.custom_minimum_size = Vector2(card_w, 260)
		card.focus_mode = Control.FOCUS_ALL
		card.disabled = not enabled
		_paper_offer(card, color)
		card.pressed.connect(_choose_choice.bind(i))
		_choice_cards.add_child(card)

		var box := UIKit.vbox(8)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.set_anchors_preset(Control.PRESET_FULL_RECT)
		box.offset_left = 14
		box.offset_right = -14
		box.offset_top = 12
		box.offset_bottom = -12
		card.add_child(box)
		var top := UIKit.label("—  %d  —" % (i + 1), 15, PaperUI.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(top)
		var title_l := UIKit.label(str(opt.get("title", "?")), 22, color if enabled else UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		PaperUI.label(title_l)
		title_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(title_l)
		var sub_text := str(opt.get("subtitle", ""))
		if sub_text != "":
			var sub_l := UIKit.label(sub_text, 12, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
			sub_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			sub_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			box.add_child(sub_l)
		var desc_l := UIKit.label(str(opt.get("desc", "")), 14, UIKit.TEXT if enabled else UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		desc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_l.size_flags_vertical = Control.SIZE_EXPAND_FILL
		desc_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(desc_l)
		var footer_text := str(opt.get("footer", ""))
		if not enabled:
			footer_text = "Недоступно"
		if footer_text != "" and not footer_text.contains("["):
			var footer_l := UIKit.label(footer_text, 13, color if enabled else UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
			footer_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			footer_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			box.add_child(footer_l)
	_stagger_cards(_choice_cards)
	if not _choice_cards.get_children().is_empty() and not Input.get_connected_joypads().is_empty():
		for child in _choice_cards.get_children():
			if child is Button and not child.disabled:
				child.grab_focus()
				break


func _choose_choice(index: int) -> void:
	if not _choice_open or index < 0 or index >= _choice_options.size():
		return
	var opt: Dictionary = _choice_options[index]
	if not bool(opt.get("enabled", true)):
		return
	var cb := _choice_callback
	_choice_open = false
	_choice_layer.visible = false
	_choice_options = []
	_choice_callback = Callable()
	_resume_if_possible()
	if cb.is_valid():
		cb.call(index)


func _close_choice() -> void:
	if not _choice_open:
		return
	_choice_open = false
	_choice_layer.visible = false
	_choice_options = []
	_choice_callback = Callable()
	_resume_if_possible()


func _build_boss_intro() -> void:
	_intro_layer = _make_overlay(0.68)
	_intro_layer.visible = false
	_root.add_child(_intro_layer)
	var center := CenterContainer.new()
	UIKit.set_full_rect(center)
	_intro_layer.add_child(center)
	var v := UIKit.vbox(6)
	v.custom_minimum_size = Vector2(900, 0)
	center.add_child(v)
	v.add_child(PaperUI.crest(26))
	var top := UIKit.label("ХРАНИТЕЛЬ ЛОКАЦИИ", 14, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(top)
	_intro_name = UIKit.title("", 54, Color(1.0, 0.6, 0.35))
	PaperUI.title(_intro_name)
	v.add_child(_intro_name)
	_intro_sub = UIKit.label("", 18, UIKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(_intro_sub)
	v.add_child(UIKit.spacer(6))
	_intro_lore = UIKit.label("", 15, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_intro_lore.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_intro_lore)


func _make_overlay(dim_alpha: float) -> Control:
	var layer := Control.new()
	UIKit.set_full_rect(layer)
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(UIKit.dimmer(dim_alpha))
	return layer


## Плавное появление оверлея: контент всплывает из центра с лёгким масштабом.
func _animate_layer_open(layer: Control) -> void:
	if layer == null or not is_instance_valid(layer):
		return
	var content: Control = null
	for child in layer.get_children():
		if child is CenterContainer:
			content = child
			break
	if content == null:
		return
	if content.has_meta("open_tween"):
		var old = content.get_meta("open_tween")
		if old != null and old is Tween and old.is_valid():
			old.kill()
	# CenterContainer занимает весь экран, поэтому его центр — центр экрана.
	var center_pivot := _root.size * 0.5 if _root != null and _root.size.x > 10.0 else Vector2(640, 360)
	content.pivot_offset = center_pivot
	content.scale = Vector2(0.94, 0.94)
	content.modulate.a = 0.0
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_parallel(true)
	tw.tween_property(content, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(content, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	content.set_meta("open_tween", tw)


## Каскадное появление карточек (уровни, выбор, лавка): лёгкий fade со сдвигом по времени.
func _stagger_cards(container: Node) -> void:
	if container == null or not is_instance_valid(container):
		return
	var idx := 0
	for child in container.get_children():
		if not (child is Control):
			continue
		var card: Control = child
		if card.has_meta("open_tween"):
			var old = card.get_meta("open_tween")
			if old != null and old is Tween and old.is_valid():
				old.kill()
		card.modulate.a = 0.0
		var tw := card.create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		if idx > 0:
			tw.tween_interval(0.035 * float(idx))
		tw.tween_property(card, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		card.set_meta("open_tween", tw)
		idx += 1


func _place(c: Control, al: float, at: float, ar: float, ab: float, x1: float, y1: float, x2: float, y2: float) -> void:
	c.anchor_left = al
	c.anchor_top = at
	c.anchor_right = ar
	c.anchor_bottom = ab
	c.offset_left = x1
	c.offset_top = y1
	c.offset_right = x2
	c.offset_bottom = y2


## ---------------------------------------------------------------------------
## ОБНОВЛЕНИЕ HUD
## ---------------------------------------------------------------------------

func update_hp(current: float, maximum: float) -> void:
	_hp_label.text = "%d / %d" % [int(ceil(current)), int(maximum)]
	_hp_bar.max_value = maxf(1.0, maximum)
	_hp_bar.value = maxf(0.0, current)
	UIKit.set_bar_color(_hp_bar, UIKit.HP if current > maximum * 0.3 else Color(0.85, 0.2, 0.18))


func _on_health_changed(current: float, maximum: float) -> void:
	update_hp(current, maximum)


## Ведёт игрока к вратам или Печати, когда цель за пределами экрана.
func _update_skill_label() -> void:
	if _skill_label == null:
		return
	var hero = null
	if game != null and is_instance_valid(game):
		hero = game.player
	if hero == null or not is_instance_valid(hero) or not hero.alive:
		_skill_label.text = ""
		if _skill_icon != null:
			_skill_icon.visible = false
		return
	var sk: Dictionary = hero.get("skill") if hero.get("skill") != null else {}
	if sk.is_empty():
		_skill_label.text = ""
		if _skill_icon != null:
			_skill_icon.visible = false
		return
	var cd := float(hero.get("skill_cd"))
	var perfect := float(hero.get("perfect_t"))
	if _skill_icon != null:
		_skill_icon.visible = true
		_skill_icon.set("kind", str(sk.get("kind", "quake")))
		_skill_icon.set("color", sk.get("color", UIKit.GOLD))
		_skill_icon.set("cd_left", cd)
		_skill_icon.set("cd_max", maxf(1.0, float(hero.get("skill_cd_max"))))
		_skill_icon.set("skill_ready", cd <= 0.0)
		_skill_icon.set("perfect", perfect > 0.0)
	var text := str(sk.get("name", "Умение"))
	if perfect > 0.0:
		text += "\n+30%% урона  ·  %.1f с" % perfect
		_skill_label.add_theme_color_override("font_color", UIKit.ACCENT_2)
	elif cd <= 0.0:
		_skill_label.add_theme_color_override("font_color", UIKit.GOLD)
	else:
		_skill_label.add_theme_color_override("font_color", UIKit.MUTED)
	_skill_label.text = text


func _process(_delta: float) -> void:
	_update_skill_label()
	_update_contract_panel()
	_update_screen_fx()
	var overlay_open := _pause_open or _levelup_open or _shop_open or _choice_open or _settings_open or _intro_open or _death_open or _victory_open or _summary_open
	# Приглушаем музыку, пока открыт любой оверлей (пауза, лавка, выбор, итоги).
	Audio.set_overlay_duck(overlay_open)
	if _minimap != null:
		_minimap.visible = not overlay_open
	if _guide == null:
		return
	if game == null or not is_instance_valid(game) or _levelup_open or _pause_open or _death_open or _victory_open or _intro_open or _settings_open or _shop_open or _choice_open or _summary_open:
		_guide.visible = false
		return
	if bool(game.get("game_over")) or bool(game.get("boss_active")) or bool(game.get("goal_done")):
		_guide.visible = false
		return
	if not game.has_method("navigation_target"):
		_guide.visible = false
		return
	var target: Dictionary = game.navigation_target()
	var hero = game.get("player")
	if target.is_empty() or hero == null or not is_instance_valid(hero) or not hero.alive:
		_guide.visible = false
		return
	var vp := _root.size
	if vp.x < 20.0 or vp.y < 20.0:
		_guide.visible = false
		return
	var world_pos: Vector2 = target.get("pos", Vector2.ZERO)
	var canvas_xf: Transform2D = game.get_viewport().get_canvas_transform()
	var screen: Vector2 = canvas_xf * world_pos
	var margin_x := 120.0
	var margin_y := 120.0
	if screen.x > margin_x and screen.x < vp.x - margin_x and screen.y > margin_y and screen.y < vp.y - margin_y:
		_guide.visible = false
		return
	var center := vp * 0.5
	var dir := screen - center
	dir = dir.normalized() if dir.length() > 1.0 else Vector2.RIGHT
	var radii := center - Vector2(104.0, 128.0)
	var tx := radii.x / maxf(0.001, absf(dir.x)) if absf(dir.x) > 0.001 else INF
	var ty := radii.y / maxf(0.001, absf(dir.y)) if absf(dir.y) > 0.001 else INF
	var edge_pos := center + dir * minf(tx, ty)
	# Не заводим указатель в правый нижний угол, где расположена мини-карта.
	if edge_pos.x > vp.x - 300.0 and edge_pos.y > vp.y - 270.0:
		edge_pos.y = vp.y - 270.0
	_guide.visible = true
	_guide.position = edge_pos - _guide.size * 0.5
	_guide.set("angle", dir.angle())
	_guide.set("label", str(target.get("label", "ЦЕЛЬ")))
	_guide.set("distance", hero.global_position.distance_to(world_pos) / 24.0)
	_guide.queue_redraw()


func _on_xp_changed(current: int, need: int) -> void:
	_char_label.text = "%s  ·  УР. %d" % [str(GameState.get_character().get("name", "")), GameState.level]
	_xp_label.text = "Опыт  %d / %d" % [current, need]
	_xp_bar.max_value = maxf(1.0, float(need))
	_xp_bar.value = float(current)


func _on_gold_changed(amount: int) -> void:
	_gold_label.text = "Золото  %d" % amount
	if _shop_open:
		_refresh_shop()


func _on_items_changed() -> void:
	_refresh_top_items()
	if _pause_open:
		_refresh_pause()
	if _shop_open:
		_refresh_shop()


func _refresh_top_items() -> void:
	if _items_row == null:
		return
	_clear(_items_row)
	var views := GameState.inventory_views()
	_items_row.visible = not views.is_empty()
	for i in views.size():
		var slot := PanelContainer.new()
		slot.custom_minimum_size = Vector2(22, 22)
		var view: Dictionary = views[i]
		var sb := UIKit.stylebox(Color("191721e6"), DB.RARITY_COLORS[int(view["rarity"])], 3, 1)
		sb.content_margin_left = 1
		sb.content_margin_right = 1
		sb.content_margin_top = 1
		sb.content_margin_bottom = 1
		var icon := TextureRect.new()
		icon.texture = load(DB.item_icon_path(str(view["id"])))
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(icon)
		slot.tooltip_text = "%s\n%s" % [view["name"], view["desc"]]
		slot.add_theme_stylebox_override("panel", sb)
		_items_row.add_child(slot)
	if _items_label != null:
		_items_label.visible = GameState.character_allows_items()
		_items_label.text = "Предметы  %d / %d" % [views.size(), GameState.MAX_ITEMS]


func update_objective(text: String, ratio: float) -> void:
	_objective_label.text = text
	_objective_bar.value = clampf(ratio, 0.0, 1.0) * 100.0


func hide_objective() -> void:
	if _objective_panel != null:
		_objective_panel.visible = false
	if _contract_panel != null:
		_contract_panel.visible = false


func show_objective() -> void:
	if _objective_panel != null:
		_objective_panel.visible = true
	if _contract_panel != null:
		_contract_panel.visible = not DB.contract(GameState.contract_id).is_empty()


## Ход контракта под основной целью.
func _update_contract_panel() -> void:
	if _contract_panel == null or _contract_contract_label == null:
		return
	if game == null or not is_instance_valid(game):
		_contract_panel.visible = false
		return
	var ccfg: Dictionary = DB.contract(GameState.contract_id)
	if ccfg.is_empty():
		_contract_panel.visible = false
		return
	var state_color := UIKit.GOLD
	var status := str(ccfg.get("short", ""))
	if GameState.contract_done:
		status = "ВЫПОЛНЕН"
		state_color = Color(0.58, 0.95, 0.62)
	elif GameState.contract_failed:
		status = "ПРОВАЛЕН"
		state_color = Color(0.95, 0.45, 0.42)
	else:
		if game.has_method("contract_progress_text"):
			status = str(game.contract_progress_text())

	_contract_contract_label.text = "КОНТРАКТ: %s — %s" % [str(ccfg.get("name", "")), status]
	_contract_contract_label.add_theme_color_override("font_color", state_color)


func show_caravan_tracker() -> void:
	if _caravan_label != null:
		_caravan_label.visible = true


func hide_caravan_tracker() -> void:
	if _caravan_label != null:
		_caravan_label.visible = false


func banner(title_text: String, subtitle: String, color: Color = UIKit.ACCENT) -> void:
	_banner_title.text = title_text
	_banner_title.add_theme_color_override("font_color", color)
	_banner_sub.text = subtitle
	_banner_box.visible = true
	_banner_box.modulate.a = 0.0
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	_banner_tween = create_tween()
	_banner_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_banner_tween.tween_property(_banner_box, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_banner_tween.tween_interval(2.3)
	_banner_tween.tween_property(_banner_box, "modulate:a", 0.0, 0.6)
	_banner_tween.tween_callback(func(): _banner_box.visible = false)


func toast(text: String) -> void:
	if text.strip_edges().is_empty():
		return
	_toast_label.text = text
	_toast_panel.visible = true
	_toast_panel.modulate.a = 0.0
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 1.0, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_toast_tween.tween_interval(2.15)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.45)
	_toast_tween.tween_callback(func(): _toast_panel.visible = false)


func _update_screen_fx() -> void:
	if _screen_mat == null:
		return
	var low := 0.0
	var hero = null
	if game != null and is_instance_valid(game):
		hero = game.player
	if hero != null and is_instance_valid(hero) and hero.alive and float(hero.max_hp) > 0.0:
		var ratio := float(hero.hp) / float(hero.max_hp)
		if ratio < 0.35 and not _death_open and not _victory_open and not _intro_open:
			var pulse := 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.006)
			low = lerpf(0.25, 0.85, pulse) * (1.0 - ratio / 0.35 * 0.5)
	_screen_mat.set_shader_parameter("low_hp", clampf(low, 0.0, 1.0))


func flash_damage() -> void:
	_vignette.color.a = 0.14
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(_vignette, "color:a", 0.0, 0.45)
	if _screen_mat != null:
		_screen_mat.set_shader_parameter("hurt", 1.0)
		if _hurt_tween != null and _hurt_tween.is_valid():
			_hurt_tween.kill()
		_hurt_tween = create_tween()
		_hurt_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_hurt_tween.tween_method(func(v: float): _screen_mat.set_shader_parameter("hurt", v), 1.0, 0.0, 0.5).set_ease(Tween.EASE_OUT)


func show_boss_bar(name_text: String, max_hp: float, subtitle: String = "") -> void:
	_boss_name.text = str(name_text)
	_boss_sub.text = str(subtitle).to_upper()
	_boss_sub.add_theme_color_override("font_color",UIKit.MUTED)
	_boss_bar.max_value = maxf(1.0, max_hp)
	_boss_bar.value = max_hp
	_boss_box.visible = true


func show_seal(open: bool, vulnerable: bool, one_left: bool, winding_up: bool) -> void:
	var hint := "ПЕЧАТЬ  ·  ДО ОСЛАБЛЕНИЯ ДВЕ АТАКИ"
	if winding_up:
		hint = "ПЕЧАТЬ ТРЕСКАЕТСЯ"
	elif vulnerable:
		hint = "ПЕЧАТЬ ОСЛАБЛЕНА  ·  АТАКУЙ"
	elif open:
		hint = "ПЕЧАТЬ ПРОБИТА"
	elif one_left:
		hint = "ПЕЧАТЬ  ·  ОСТАЛАСЬ ОДНА АТАКА"
	if _boss_sub.text != hint:
		_boss_sub.text = hint
		_boss_sub.add_theme_color_override("font_color",UIKit.GOLD if open else UIKit.MUTED)


func update_boss_hp(current: float, maximum: float) -> void:
	_boss_bar.max_value = maxf(1.0, maximum)
	_boss_bar.value = maxf(0.0, current)


func hide_boss_bar() -> void:
	_boss_box.visible = false


func boss_intro(cfg: Dictionary) -> void:
	_intro_open = true
	get_tree().paused = true
	_set_os_cursor(true)
	_crosshair.visible = false
	_intro_name.text = str(cfg.get("name", "ХРАНИТЕЛЬ"))
	_intro_name.add_theme_color_override("font_color", cfg.get("color", Color(1, 0.6, 0.35)))
	_intro_sub.text = str(cfg.get("subtitle", ""))
	_intro_lore.text = str(cfg.get("lore", ""))
	_intro_layer.visible = true
	_intro_layer.modulate.a = 0.0
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(_intro_layer, "modulate:a", 1.0, 0.35)
	tw.tween_interval(1.5)
	tw.tween_property(_intro_layer, "modulate:a", 0.0, 0.5)
	tw.tween_callback(_finish_intro)


func _finish_intro() -> void:
	_intro_layer.visible = false
	_intro_open = false
	_resume_if_possible()


## ---------------------------------------------------------------------------
## УЛУЧШЕНИЯ
## ---------------------------------------------------------------------------

func _on_leveled_up(_new_level: int) -> void:
	if game != null and (game.game_over or game.boss_finished):
		return
	if _levelup_open:
		return
	call_deferred("_show_levelup")


func _show_levelup() -> void:
	if _levelup_open or GameState.pending_levelups <= 0:
		return
	if _death_open or _victory_open:
		return
	_levelup_open = true
	_levelup_layer.visible = true
	get_tree().paused = true
	_set_os_cursor(true)
	_crosshair.visible = false
	Audio.sfx("levelup", -4.0)
	_rebuild_levelup_cards()
	_animate_layer_open(_levelup_layer)


const OFFER_ICONS := {
	"harden":"heart", "sharpen":"fang", "fury":"glove", "swift":"boots",
	"precision":"eye", "vamp":"amulet", "magnet":"magnet", "greed":"idol",
	"wisdom":"crystal", "plating":"shell", "power":"fang2", "volley":"prism",
	"pierce":"feather", "wide":"feather", "crush":"glove", "dash":"boots", "renew":"charm"
}

func _paper_offer(card: Button, color: Color) -> void:
	PaperUI.button(card)
	var fill := Color("292330").lerp(color, .065)
	card.add_theme_stylebox_override("normal", PaperUI.card(fill, color.lerp(PaperUI.GOLD,.52)))
	card.add_theme_stylebox_override("hover", PaperUI.card(Color("653245"),Color("ffdc9b")))
	card.add_theme_stylebox_override("disabled", PaperUI.card(Color("211f2a"),Color("504350")))


func _rebuild_levelup_cards() -> void:
	_clear(_levelup_cards)
	_levelup_options = GameState.get_level_options()
	_level_heading.text = "УРОВЕНЬ %d" % (GameState.level - GameState.pending_levelups + 1)
	for i in _levelup_options.size():
		var upg: Dictionary = _levelup_options[i]
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(244, 232)
		btn.focus_mode = Control.FOCUS_ALL
		_paper_offer(btn, upg.get("color", UIKit.ACCENT))
		btn.pressed.connect(_choose_upgrade.bind(i))
		_levelup_cards.add_child(btn)

		var box := UIKit.vbox(10)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.set_anchors_preset(Control.PRESET_FULL_RECT)
		box.offset_left = 18
		box.offset_right = -18
		box.offset_top = 18
		box.offset_bottom = -18
		btn.add_child(box)

		var icon := TextureRect.new()
		icon.texture = load(DB.item_icon_path(OFFER_ICONS.get(upg.id,"charm")))
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(52,52)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(icon)
		var values := GameState.upgrade_values(upg)
		for key in ["pierce","multishot"]:
			if values.has(key):
				var existing := float(GameState.bonuses.get(key,0.0))
				values[key] = roundi(existing + float(values[key])) - roundi(existing)
		var stat_text := DB.stats_description(values)
		var hue: Color = upg.get("color", UIKit.ACCENT)
		var name_label := UIKit.label(str(upg.get("name", "?")), 21, hue.lerp(PaperUI.PAPER,.26), HORIZONTAL_ALIGNMENT_CENTER)
		PaperUI.label(name_label)
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(name_label)
		var desc := UIKit.label(stat_text, 16, UIKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		box.add_child(desc)
		var hint := UIKit.label("—  %d  —" % (i + 1), 14, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(hint)
	_stagger_cards(_levelup_cards)
	if not _levelup_cards.get_children().is_empty() and not Input.get_connected_joypads().is_empty():
		var first: Control = _levelup_cards.get_child(0)
		first.grab_focus()


func _choose_upgrade(index: int) -> void:
	if not _levelup_open or index < 0 or index >= _levelup_options.size():
		return
	GameState.apply_upgrade(_levelup_options[index])
	Audio.sfx("levelup", -6.0, 1.12, 0.02)
	_levelup_open = false
	_levelup_layer.visible = false
	if GameState.pending_levelups > 0:
		_show_levelup()
	else:
		_resume_if_possible()


func _input(event: InputEvent) -> void:
	if _settings_open:
		return
	if _summary_open:
		if event is InputEventKey:
			if event.pressed and not event.echo and (event.physical_keycode == KEY_ESCAPE or event.physical_keycode == KEY_ENTER or event.physical_keycode == KEY_E or event.physical_keycode == KEY_TAB):
				_close_summary()
			get_viewport().set_input_as_handled()
		elif event is InputEventJoypadButton:
			if event.pressed:
				_close_summary()
			get_viewport().set_input_as_handled()
		return
	if _choice_open:
		if event is InputEventKey:
			if event.pressed and not event.echo:
				var idx := -1
				match event.physical_keycode:
					KEY_1, KEY_KP_1:
						idx = 0
					KEY_2, KEY_KP_2:
						idx = 1
					KEY_3, KEY_KP_3:
						idx = 2
					KEY_4, KEY_KP_4:
						idx = 3
					KEY_ESCAPE, KEY_E, KEY_TAB:
						_close_choice()
				if idx >= 0:
					_choose_choice(idx)
			get_viewport().set_input_as_handled()
		elif event is InputEventJoypadButton:
			if event.pressed and (event.is_action_pressed("pause") or event.is_action_pressed("interact") or event.is_action_pressed("inventory")):
				_close_choice()
			get_viewport().set_input_as_handled()
		return
	if _shop_open:
		if event is InputEventKey:
			if event.pressed and not event.echo:
				match event.physical_keycode:
					KEY_1, KEY_KP_1:
						_shop_buy(0)
					KEY_2, KEY_KP_2:
						_shop_buy(1)
					KEY_3, KEY_KP_3:
						_shop_buy(2)
					KEY_4, KEY_KP_4:
						_shop_buy(3)
					KEY_R:
						_shop_reroll()
					KEY_ESCAPE, KEY_E, KEY_TAB:
						_close_shop()
			get_viewport().set_input_as_handled()
		elif event is InputEventJoypadButton:
			if event.pressed and (event.is_action_pressed("pause") or event.is_action_pressed("interact") or event.is_action_pressed("inventory")):
				_close_shop()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey:
		if not event.pressed or event.echo:
			return
		if _levelup_open:
			match event.physical_keycode:
				KEY_1, KEY_KP_1:
					_choose_upgrade(0)
				KEY_2, KEY_KP_2:
					_choose_upgrade(1)
				KEY_3, KEY_KP_3:
					_choose_upgrade(2)
				KEY_4, KEY_KP_4:
					_choose_upgrade(3)
			get_viewport().set_input_as_handled()
			return
	elif not (event is InputEventJoypadButton):
		return
	if _levelup_open:
		return
	if _death_open or _victory_open or _intro_open:
		return
	if event.is_action_pressed("pause") or event.is_action_pressed("inventory"):
		if _pause_open:
			_close_pause()
		else:
			_open_pause()
		get_viewport().set_input_as_handled()


## ---------------------------------------------------------------------------
## ПАУЗА
## ---------------------------------------------------------------------------

func _open_pause() -> void:
	if _levelup_open or _death_open or _victory_open or _intro_open or _shop_open or _choice_open or _summary_open:
		return
	_pause_open = true
	_combat.hide()
	get_tree().paused = true
	_set_os_cursor(true)
	_crosshair.visible = false
	_refresh_pause()
	_pause_layer.visible = true
	_animate_layer_open(_pause_layer)
	_resume_button.grab_focus()


func _close_pause() -> void:
	_pause_open = false
	_combat.show()
	_pause_layer.visible = false
	_resume_if_possible()


func _open_settings() -> void:
	if _settings_open:
		return
	if _settings_panel == null:
		_settings_panel = preload("res://scripts/settings_panel.gd").new()
		_root.add_child(_settings_panel)
		_settings_panel.connect("closed", _on_settings_closed)
	_settings_open = true
	_crosshair.visible = false
	_set_os_cursor(true)
	_settings_panel.call("open")


func _on_settings_closed() -> void:
	_settings_open = false
	if _pause_open or _death_open or _victory_open or _intro_open or _levelup_open:
		_set_os_cursor(true)
		_crosshair.visible = false
	else:
		_resume_if_possible()


func _refresh_pause() -> void:
	_pause_char_label.text = "%s  ·  УР. %d  ·  %s" % [
		str(GameState.get_character().get("name", "")),
		GameState.level,
		str(GameState.get_weapon().get("name", "")),
	]
	var st := GameState.stats
	var weapon := GameState.get_weapon()
	var melee := bool(weapon.get("melee", false))
	var atk_rate := float(st.get("attack_speed", 1.0)) / maxf(0.1, float(weapon.get("cooldown", 0.5)))
	var multishot_extra := int(st.get("multishot", 0))
	var per_projectile := float(st.get("damage", 0.0)) * float(weapon.get("damage", 1.0)) / (1.0 + 0.6 * float(multishot_extra))
	var rows := [
		["Здоровье", "%d / %d" % [int(game.player.hp), int(game.player.max_hp)]],
		["Примерный DPS", "%.0f" % GameState.dps_estimate()],
		["Скорость", "%.0f" % float(st.get("speed", 0.0))],
	]
	if melee:
		var hit_damage := float(st.get("damage", 0.0)) * float(weapon.get("damage", 1.0)) * (1.0 + float(st.get("melee_damage_pct", 0.0)) / 100.0)
		var hit_radius := float(weapon.get("melee_radius", 120.0)) * (1.0 + float(st.get("melee_radius_pct", 0.0)) / 100.0)
		rows.append(["Урон удара", "%.1f" % hit_damage])
		rows.append(["Радиус удара", "%.0f" % hit_radius])
		rows.append(["Атак в секунду", "%.2f" % atk_rate])
	else:
		rows.append(["Урон снаряда", "%.1f" % per_projectile])
		rows.append(["Выстрелов в секунду", "%.2f" % atk_rate])
		rows.append(["Снарядов за выстрел", "%d" % (1 + multishot_extra)])
		rows.append(["Пробитие", "%d" % (int(weapon.get("pierce", 0)) + int(st.get("pierce", 0)))])
	rows.append(["Регенерация", "%.1f HP/с" % float(st.get("regen", 0.0))])
	rows.append(["Перезарядка рывка", "%.2f с" % (1.5 / maxf(0.35, float(st.get("dash_haste", 1.0))))])
	rows.append(["Шанс крита", "%.0f%% (×%.1f)" % [float(st.get("crit", 0.0)) * 100.0, float(st.get("crit_mult", 1.8))]])
	rows.append(["Вампиризм", "%.1f" % float(st.get("lifesteal", 0.0))])
	rows.append(["Броня", "%.1f" % float(st.get("armor", 0.0))])
	rows.append(["Бонус опыта", "+%.0f%%" % float(st.get("xp_pct", 0.0))])
	rows.append(["Бонус золота", "+%.0f%%" % float(st.get("gold_pct", 0.0))])
	if GameState.character_id == "scavenger":
		rows.append(["Добыча", "караваны"])
	else:
		rows.append(["Шанс лута", "%.1f%%" % (float(st.get("loot_chance", 0.0)) * 100.0)])
	rows.append(["Радиус подбора", "%.0f" % float(st.get("magnet", 0.0))])
	rows.append(["Умение (ПКМ / RB)", str(GameState.get_skill().get("name", "—"))])
	_clear(_stats_grid)
	for row in rows:
		var k := UIKit.label(str(row[0]), 13, UIKit.MUTED)
		var v := UIKit.label(str(row[1]), 13, UIKit.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_stats_grid.add_child(k)
		_stats_grid.add_child(v)

	_passive_label.text = "ПАССИВНО: %s" % str(GameState.get_character().get("passive", ""))
	var relic_cfg: Dictionary = DB.relic(GameState.relic_id)
	if not relic_cfg.is_empty():
		_passive_label.text += "\nРЕЛИКВИЯ: %s — %s" % [str(relic_cfg.get("name", "")), str(relic_cfg.get("desc", ""))]
	else:
		_passive_label.text += "\nРЕЛИКВИЯ: не выбрана"
	var blessing_text := _blessing_summary()
	if blessing_text != "":
		_passive_label.text += "\nДАРЫ ОБЕЛИСКОВ: %s" % blessing_text
	if is_instance_valid(game) and not game.boss_active:
		var seconds := float(game.elapsed)
		var extra := preload("res://scripts/run_balance.gd").reinforcements(GameState.location_index,seconds)
		_passive_label.text += "\nУГРОЗА · %s на локации" % DB.format_clock(seconds)
		if extra > 0:
			_passive_label.text += " · +%d к численности отрядов" % extra
		if seconds < 180:
			_passive_label.text += " · подкрепление через %d с" % ceili((90.0 if seconds<90 else 180.0)-seconds)
	if float(st.get("lifesteal",0)) > 0.0:
		_passive_label.text += "\nВампиризм срабатывает раз в 0,65 с. За удар восстанавливается 65% от показателя до 4 ед."
	if float(st.get("lifesteal",0)) > 0.0 or float(st.get("regen",0)) > 0.0:
		_passive_label.text += "\nПосле ранения вампиризм и регенерация слабеют на 3 с."
	if float(st.get("armor",0)) > 0.0:
		_passive_label.text += "\nБроня поглощает до 65% урона."
	_passive_label.text += "\nЭВОЛЮЦИЯ: %s" % GameState.evolution_progress_text()
	var set_parts: Array[String] = []
	for sp in GameState.set_progress():
		set_parts.append("%s %d/%d%s" % [
			str(sp.get("name", "")), int(sp.get("count", 0)), int(sp.get("need", 0)),
			" [АКТИВЕН]" if bool(sp.get("active", false)) else ""])
	if not set_parts.is_empty():
		_passive_label.text += "\nСИНЕРГИИ: %s" % "  ·  ".join(set_parts)

	_clear(_items_box)
	var views := GameState.inventory_views()
	_items_title.text = "Предметы  %d / %d" % [views.size(), GameState.MAX_ITEMS]
	if views.is_empty():
		var empty_text := "Инвентарь пуст.\nПредметы выпадают из врагов, лежат в локации и продаются в лавке."
		match GameState.character_id:
			"scavenger":
				empty_text = "Инвентарь пуст.\nУничтожайте караваны — их груз станет вашими предметами."
			"ascetic":
				empty_text = "Инвентарь недоступен.\nКровавый маг обращает найденные предметы в опыт."
		var empty := UIKit.label(empty_text, 13, UIKit.MUTED)
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_items_box.add_child(empty)
	for idx in views.size():
		var view: Dictionary = views[idx]
		var row_panel := PaperUI.campaign_panel(Color("302432"), Color("624650"), 8)
		_items_box.add_child(row_panel)
		var row := UIKit.hbox(10)
		row_panel.add_child(row)
		var item_icon := TextureRect.new()
		item_icon.texture = load(DB.item_icon_path(str(view["id"])))
		item_icon.custom_minimum_size = Vector2(28, 28)
		item_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		item_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		item_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(item_icon)
		var texts := UIKit.vbox(1)
		texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(texts)
		texts.add_child(UIKit.label(str(view["name"]), 13, DB.RARITY_COLORS[int(view["rarity"])]))
		var row_desc := UIKit.label(str(view["desc"]), 13, UIKit.MUTED)
		row_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		texts.add_child(row_desc)
		var sell_price := DB.item_sell_price(int(view["rarity"]))
		var sell_btn := PaperUI.tab("Продать +%d" % sell_price, 128)
		sell_btn.add_theme_font_size_override("font_size", 15)
		sell_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sell_btn.pressed.connect(_on_sell_pressed.bind(idx))
		row.add_child(sell_btn)

	var can_craft := GameState.character_allows_items() and _has_craft_pair()
	_craft_button.disabled = not can_craft
	_craft_button.get_parent().visible = GameState.character_allows_items() and not views.is_empty()
	if not GameState.character_allows_items():
		_restriction_label.text = "Кровавый маг не использует предметы — они обращаются в опыт."
	elif GameState.character_id == "scavenger":
		_restriction_label.text = "Теневой убийца не покупает и не подбирает найденное: его товар — груз караванов."
	else:
		_restriction_label.text = "Два предмета одной редкости дают один рангом выше."


func _blessing_summary() -> String:
	var parts: Array[String] = []
	for b in GameState.blessings:
		parts.append(str(DB.BLESSINGS.get(b, {}).get("name", b)))
	var text := ", ".join(parts)
	if not GameState.duos.is_empty():
		var duo_names: Array[String] = []
		for d in GameState.duos:
			duo_names.append("«%s»" % str(DB.DUOS.get(d, {}).get("name", d)))
		if text != "":
			text += "  ·  ДУО: " + ", ".join(duo_names)
		else:
			text = "ДУО: " + ", ".join(duo_names)
	return text


func _has_craft_pair() -> bool:
	var counts := {}
	for it in GameState.items:
		var rarity := int(it["rarity"])
		counts[rarity] = int(counts.get(rarity, 0)) + 1
	for rarity in counts.keys():
		if int(rarity) < DB.RARITY_NAMES.size() - 1 and int(counts[rarity]) >= 2:
			return true
	return false


func _on_sell_pressed(index: int) -> void:
	var gained := GameState.sell_item(index)
	if gained > 0:
		toast("Продано за %d золота" % gained)
		Audio.sfx("coin", -8.0)
		_refresh_pause()
		_refresh_top_items()


func _on_craft_pressed() -> void:
	var result := GameState.craft_item()
	if result.is_empty():
		toast("Нужны два предмета одной редкости")
		Audio.sfx("click", -10.0, 0.85)
		return
	toast("Создано: %s — %s" % [result["name"], result["desc"]])
	Audio.sfx("craft", -5.0)
	_refresh_pause()
	_refresh_top_items()


## ---------------------------------------------------------------------------
## СМЕРТЬ / ПОБЕДА
## ---------------------------------------------------------------------------

func _close_summary() -> void:
	if not _summary_open:
		return
	_summary_open = false
	if _summary_layer != null and is_instance_valid(_summary_layer):
		_summary_layer.visible = false


func _on_summary_pressed(victory: bool) -> void:
	Audio.click()
	var flags: Array = []
	if game != null and is_instance_valid(game) and "last_record_flags" in game:
		flags = game.last_record_flags
	show_run_summary(GameState.build_summary(victory), flags)


## Экран итогов забега: статистика, рекорды и новые достижения.
func show_run_summary(summary: Dictionary, record_flags: Array = []) -> void:
	_set_os_cursor(true)
	_crosshair.visible = false
	if _summary_layer != null and is_instance_valid(_summary_layer):
		_summary_layer.queue_free()
	_summary_open = true
	_summary_layer = _make_overlay(0.88)
	_root.add_child(_summary_layer)
	var center := CenterContainer.new()
	UIKit.set_full_rect(center)
	_summary_layer.add_child(center)
	_animate_layer_open(_summary_layer)
	var panel := PaperUI.frame(22)
	panel.custom_minimum_size = Vector2(880, 0)
	center.add_child(panel)
	var v := UIKit.vbox(8)
	panel.add_child(v)
	v.add_child(UIKit.title("ИТОГИ ЗАБЕГА", 36, UIKit.ACCENT))
	var mode_text := "ОБЫЧНЫЙ ЗАБЕГ"
	if bool(summary.get("daily", false)):
		mode_text = "ЕЖЕДНЕВНЫЙ ЗАБЕГ  ·  %s" % str(summary.get("daily_date", ""))
	elif bool(summary.get("weekly", false)):
		mode_text = "ЕЖЕНЕДЕЛЬНЫЙ ЧЕЛЛЕНДЖ  ·  %s" % str(summary.get("weekly_key", ""))
	elif bool(summary.get("endless", false)):
		mode_text = "БЕСКОНЕЧНАЯ ПУСТОШЬ  ·  ГЛУБИНА %d  ·  КРУГ %d" % [int(summary.get("endless_depth", 0)) + 1, int(summary.get("endless_cycle", 0))]
	var result_text := "ПОБЕДА" if bool(summary.get("victory", false)) else "ПОРАЖЕНИЕ"
	v.add_child(UIKit.label("%s  ·  %s  ·  %s  ·  договор %d" % [str(summary.get("character_name", "")), mode_text, result_text, int(summary.get("ascension", 0))], 13, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UIKit.label("", 2, UIKit.BORDER))
	var st: Dictionary = summary.get("stats", {})
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 6)
	v.add_child(grid)
	var rows := [
		["Время в пути", Records.format_time(float(summary.get("time", 0.0)))],
		["Уровень", str(int(summary.get("level", 1)))],
		["Золото", str(int(summary.get("gold", 0)))],
		["Убито врагов", str(int(summary.get("kills", 0)))],
		["Нанесено урона", str(int(round(float(summary.get("total_damage", 0.0)))))],
		["Получено урона", str(int(round(float(st.get("damage_taken", 0.0)))))],
		["Куплено предметов", str(int(round(float(st.get("items_bought", 0.0)))))],
		["Продано предметов", str(int(round(float(st.get("sold", 0.0)))))],
		["Обновлений лавки", str(int(round(float(st.get("rerolls", 0.0)))))],
		["Даров обелисков", str(int(round(float(st.get("gifts", 0.0)))))],
		["Дуо-синергий", str(int(round(float(st.get("duos", 0.0)))))],
		["Алтарей зачищено", str(int(round(float(st.get("altars", 0.0)))))],
		["Идеальных рывков", str(int(round(float(st.get("perfect_dodges", 0.0)))))],
		["Легендарных предметов", str(int(round(float(st.get("legendaries", 0.0)))))],
		["Контрактов выполнено", str(int(round(float(st.get("contracts", 0.0)))))],
		["Событий пройдено", str(int(round(float(st.get("events", 0.0)))))],
		["Боссов побеждено", str(int(round(float(st.get("bosses", 0.0)))))],
		["Новых уровней", str(int(round(float(st.get("levelups", 0.0)))))],
	]
	for row_data in rows:
		var k := UIKit.label(str(row_data[0]), 13, UIKit.MUTED)
		k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var val := UIKit.label(str(row_data[1]), 13, UIKit.TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
		val.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(k)
		grid.add_child(val)
	v.add_child(UIKit.spacer(2))
	if not record_flags.is_empty():
		var rec := UIKit.label("НОВЫЕ РЕКОРДЫ: %s" % ", ".join(record_flags), 14, UIKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
		rec.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(rec)
	else:
		v.add_child(UIKit.label("Новых рекордов нет — но пепел и опыт остаются с тобой.", 12, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	var rec_data: Dictionary = Records.data
	var fastest := float(rec_data.get("fastest_win", 0.0))
	var best_asc := int(rec_data.get("highest_ascension_win", -1))
	var best_line := "РЕКОРДЫ:  золото %d  ·  убийства %d  ·  быстрейшая победа %s  ·  договор %s  ·  бесконечность %d  ·  забегов %d" % [
		int(rec_data.get("best_gold", 0)), int(rec_data.get("best_kills", 0)),
		(Records.format_time(fastest) if fastest > 0.0 else "—"),
		(str(best_asc) if best_asc >= 0 else "—"),
		int(rec_data.get("best_endless", 0)), int(rec_data.get("runs", 0)),
	]
	var best_label := UIKit.label(best_line, 12, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	best_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(best_label)
	var btn_row := UIKit.hbox(0)
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(btn_row)
	_summary_close_button = UIKit.button("ЗАКРЫТЬ  [ESC]", 15, UIKit.ACCENT, Vector2(240, 44))
	_summary_close_button.pressed.connect(_close_summary)
	btn_row.add_child(_summary_close_button)
	if not Input.get_connected_joypads().is_empty():
		_summary_close_button.grab_focus()


func show_death(location: Dictionary) -> void:
	if _death_open:
		return
	_death_open = true
	_set_os_cursor(true)
	_crosshair.visible = false
	get_tree().paused = true
	if _death_layer != null:
		_death_layer.queue_free()
	_death_layer = _make_overlay(0.86)
	_root.add_child(_death_layer)
	var center := CenterContainer.new()
	UIKit.set_full_rect(center)
	_death_layer.add_child(center)
	_animate_layer_open(_death_layer)
	var panel := PaperUI.frame(22)
	panel.custom_minimum_size = Vector2(720, 0)
	center.add_child(panel)
	var v := UIKit.vbox(10)
	panel.add_child(v)
	v.add_child(UIKit.title("ТЫ ПАЛ", 54, Color(0.92, 0.35, 0.32)))
	v.add_child(UIKit.label("%s  ·  %s" % [str(location.get("name", "")), str(location.get("tag", ""))], 15, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UIKit.label(
		"Пепел не отпускает просто так.\nУровень %d · золото %d · убито врагов %d" % [
			GameState.level, GameState.gold, GameState.total_kills],
		15, UIKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UIKit.label("Прогресс внутри локации откатится к её началу. Персонаж и предметы сохранятся.", 12, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	var row := UIKit.hbox(12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	var retry := UIKit.button("ПОВТОРИТЬ ЛОКАЦИЮ", 15, UIKit.ACCENT, Vector2(240, 46))
	retry.pressed.connect(func(): game.retry_location())
	row.add_child(retry)
	var summary_btn := UIKit.button("ИТОГИ ЗАБЕГА", 14, UIKit.GOLD, Vector2(180, 46))
	summary_btn.pressed.connect(func(): _on_summary_pressed(false))
	row.add_child(summary_btn)
	var menu := UIKit.button("В ГЛАВНОЕ МЕНЮ", 14, UIKit.MUTED, Vector2(200, 46))
	menu.pressed.connect(func(): game.to_menu_keep_run())
	row.add_child(menu)
	if not Input.get_connected_joypads().is_empty():
		retry.grab_focus()


func show_victory(location: Dictionary, boss_cfg: Dictionary, gold: int, xp: int, items: Array, is_last: bool, ash_reward: int = 0, record_flags: Array = []) -> void:
	_victory_open = true
	_set_os_cursor(true)
	_crosshair.visible = false
	get_tree().paused = true
	if _victory_layer != null:
		_victory_layer.queue_free()
	_victory_layer = _make_overlay(0.84)
	_root.add_child(_victory_layer)
	var center := CenterContainer.new()
	UIKit.set_full_rect(center)
	_victory_layer.add_child(center)
	_animate_layer_open(_victory_layer)
	var panel := PaperUI.frame(22)
	panel.custom_minimum_size = Vector2(900, 0)
	center.add_child(panel)
	var v := UIKit.vbox(8)
	panel.add_child(v)

	v.add_child(UIKit.title("ПЕЧАТЬ СНЯТА", 44, UIKit.ACCENT))
	v.add_child(UIKit.label("%s  ·  %s" % [str(location.get("name", "")), str(location.get("tag", ""))], 13, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UIKit.spacer(2))
	v.add_child(UIKit.label(str(boss_cfg.get("name", "")), 24, boss_cfg.get("color", UIKit.ACCENT), HORIZONTAL_ALIGNMENT_CENTER))
	var lore := UIKit.label(str(boss_cfg.get("lore", "")), 14, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	lore.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(lore)
	v.add_child(UIKit.spacer(4))
	v.add_child(UIKit.label("НАГРАДА:  +%d золота   ·   +%d опыта   ·   +%d %s" % [
		gold, xp, items.size(), DB.plural(items.size(), "предмет", "предмета", "предметов")], 17, UIKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	if ash_reward > 0:
		v.add_child(UIKit.label("ПЕПЕЛ ПАМЯТИ:  +%d" % ash_reward, 14, UIKit.ACCENT_2, HORIZONTAL_ALIGNMENT_CENTER))
	if not items.is_empty():
		var names := ", ".join(items)
		var item_label := UIKit.label("Добыча: %s" % names, 13, UIKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
		item_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(item_label)
	if GameState.endless_mode:
		v.add_child(UIKit.label("БЕСКОНЕЧНАЯ ПУСТОШЬ  ·  ГЛУБИНА %d  ·  КРУГ %d" % [GameState.endless_depth + 1, GameState.endless_cycle], 15, UIKit.ACCENT_2, HORIZONTAL_ALIGNMENT_CENTER))
		var next_endless := DB.location((GameState.location_index + 1) % DB.LOCATIONS.size())
		v.add_child(UIKit.label("Дальше: %s" % str(next_endless.get("name", "")), 14, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	elif is_last:
		v.add_child(UIKit.label("Четыре печати сняты. Башня Обета ждёт ответа.", 15, UIKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	else:
		var next_loc := DB.location(GameState.location_index + 1)
		v.add_child(UIKit.label("Дальше: %s — %s" % [str(next_loc.get("name", "")), str(next_loc.get("modifier_text", ""))], 14, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	if not record_flags.is_empty():
		var rec_label := UIKit.label("НОВЫЕ РЕКОРДЫ: %s" % ", ".join(record_flags), 13, UIKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
		rec_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(rec_label)
	v.add_child(UIKit.spacer(6))
	var row := UIKit.hbox(10)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	var go: Button
	if GameState.endless_mode:
		go = UIKit.button("ПРОДОЛЖИТЬ БЕСКОНЕЧНОСТЬ", 15, UIKit.ACCENT, Vector2(300, 48))
		go.pressed.connect(func(): game.continue_after_boss())
		row.add_child(go)
	elif is_last:
		go = UIKit.button("К ФИНАЛУ", 15, UIKit.ACCENT, Vector2(210, 48))
		go.pressed.connect(func(): game.continue_after_boss())
		row.add_child(go)
		var endless_btn := UIKit.button("БЕСКОНЕЧНЫЙ РЕЖИМ", 14, UIKit.ACCENT_2, Vector2(240, 48))
		endless_btn.pressed.connect(func(): game.continue_endless())
		row.add_child(endless_btn)
	else:
		go = UIKit.button("ПРОДОЛЖИТЬ ПУТЬ", 16, UIKit.ACCENT, Vector2(280, 48))
		go.pressed.connect(func(): game.continue_after_boss())
		row.add_child(go)
	var summary_btn := UIKit.button("ИТОГИ ЗАБЕГА", 13, UIKit.GOLD, Vector2(170, 48))
	summary_btn.pressed.connect(func(): _on_summary_pressed(true))
	row.add_child(summary_btn)
	if not Input.get_connected_joypads().is_empty():
		go.grab_focus()


func _on_message(text: String) -> void:
	toast(text)


## ---------------------------------------------------------------------------
## СЛУЖЕБНОЕ
## ---------------------------------------------------------------------------

func _clear(container: Node) -> void:
	if container == null:
		return
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()


func _set_os_cursor(visible_mode: bool) -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if visible_mode else Input.MOUSE_MODE_HIDDEN)


func _resume_if_possible() -> void:
	if _levelup_open or _pause_open or _death_open or _victory_open or _intro_open or _settings_open or _shop_open or _choice_open or _summary_open:
		return
	get_tree().paused = false
	_crosshair.visible = true
	_set_os_cursor(false)

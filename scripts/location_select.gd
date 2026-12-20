extends Control
## Экран маршрута из четырёх локаций, текущая цель, договор сложности,
## погода и контракт локации, выбор стартовой реликвии (1 из 3).

var _pact_label: Label
var _pact_minus: Button
var _pact_plus: Button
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


func _build() -> void:
	var background:=TextureRect.new()
	background.texture=preload("res://art/menu/graveyard.svg")
	background.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.modulate=Color(.31,.32,.40)
	background.mouse_filter=Control.MOUSE_FILTER_IGNORE
	UIKit.set_full_rect(background)
	add_child(background)
	var margin:=MarginContainer.new()
	UIKit.set_full_rect(margin)
	for edge in ["left","right"]:
		margin.add_theme_constant_override("margin_"+edge,30)
	margin.add_theme_constant_override("margin_top",14)
	margin.add_theme_constant_override("margin_bottom",14)
	add_child(margin)
	var v:=UIKit.vbox(9)
	margin.add_child(v)

	var top:=UIKit.hbox(12)
	v.add_child(top)
	var back:=PaperUI.campaign_button("← В меню",14,false,36)
	back.custom_minimum_size.x=142
	back.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	back.pressed.connect(_back)
	top.add_child(back)
	var heading:=UIKit.label("ПУТЬ К БАШНЕ",28,PaperUI.PAPER)
	PaperUI.title(heading)
	heading.add_theme_constant_override("outline_size",3)
	heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	heading.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(heading)
	var char_cfg:=GameState.get_character()
	var meta:=UIKit.label("%s · ур. %d · золото %d" % [str(char_cfg.get("name","")),GameState.level,GameState.gold],13,Color("d2c2b6"),HORIZONTAL_ALIGNMENT_RIGHT)
	meta.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	top.add_child(meta)

	var row:=UIKit.hbox(10)
	v.add_child(row)
	for i in DB.LOCATIONS.size():
		row.add_child(_make_card(i))

	var current:Dictionary=GameState.get_location()
	var boss_cfg:=DB.boss(str(current.get("boss","colossus")))
	var details:=UIKit.hbox(10)
	details.size_flags_vertical=Control.SIZE_EXPAND_FILL
	v.add_child(details)
	var mission:=PaperUI.campaign_panel(Color(.13,.135,.19,.98),Color("b29b8c"),12)
	mission.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	mission.size_flags_stretch_ratio=1.0
	details.add_child(mission)
	var mission_v:=UIKit.vbox(8)
	mission.add_child(mission_v)
	var title:=UIKit.label("ТЕКУЩАЯ ЛОКАЦИЯ",12,Color("d6b890"))
	PaperUI.label(title)
	mission_v.add_child(title)
	var name:=UIKit.label(str(current.get("name","")),22,PaperUI.PAPER)
	PaperUI.label(name)
	name.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	mission_v.add_child(name)
	var narrative:=UIKit.label(str(current.get("story","")),15,Color("ddd0c2"))
	narrative.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	mission_v.add_child(narrative)
	var goal:=UIKit.label("Цель · %s"%str(current.get("goal_text","")),14,Color("e1bb91"))
	goal.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	mission_v.add_child(goal)
	var boss_row:=UIKit.hbox(12)
	boss_row.size_flags_vertical=Control.SIZE_EXPAND_FILL
	boss_row.alignment=BoxContainer.ALIGNMENT_CENTER
	mission_v.add_child(boss_row)
	var boss_info:=UIKit.vbox(4)
	boss_info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	boss_info.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	boss_row.add_child(boss_info)
	var guardian:=UIKit.label("ХРАНИТЕЛЬ",12,Color("d4b68f"))
	PaperUI.label(guardian)
	boss_info.add_child(guardian)
	var boss:=UIKit.label(str(boss_cfg.get("name","")),18,PaperUI.PAPER)
	PaperUI.label(boss)
	boss.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	boss_info.add_child(boss)
	var modifier:=UIKit.label(str(current.get("modifier_text","")),13,Color("bfb4ab"))
	modifier.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	boss_info.add_child(modifier)
	boss_row.add_child(_guardian_portrait(str(current.get("boss","colossus"))))

	var conditions:=PaperUI.campaign_panel(Color(.13,.135,.19,.98),Color("797986"),12)
	conditions.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	details.add_child(conditions)
	var conditions_v:=UIKit.vbox(9)
	conditions.add_child(conditions_v)
	var cond_title:=UIKit.label("УСЛОВИЯ ПОХОДА",12,Color("d6b890"))
	PaperUI.label(cond_title)
	conditions_v.add_child(cond_title)
	var wcfg:=DB.weather(GameState.weather_id)
	var ccfg:=DB.contract(GameState.contract_id)
	var cond_parts:Array[String]=[]
	if not wcfg.is_empty():
		cond_parts.append("ПОГОДА  ·  %s\n%s"%[str(wcfg.get("name","")),str(wcfg.get("short",""))])
	if not ccfg.is_empty():
		cond_parts.append("КОНТРАКТ  ·  %s\n%s  ·  +%d золота, +%d пепла"%[str(ccfg.get("name","")),str(ccfg.get("short","")),int(ccfg.get("gold",0)),int(ccfg.get("ash",0))])
	_cond_label=UIKit.label("\n".join(cond_parts),14,Color("e2d4c7"))
	_cond_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	conditions_v.add_child(_cond_label)
	var gap:=Control.new()
	gap.size_flags_vertical=Control.SIZE_EXPAND_FILL
	conditions_v.add_child(gap)
	var separator:=ColorRect.new()
	separator.color=Color("615c70")
	separator.custom_minimum_size.y=1
	conditions_v.add_child(separator)
	var pact_row:=UIKit.hbox(7)
	conditions_v.add_child(pact_row)
	var minus:=PaperUI.campaign_button("−",19,false,36)
	minus.custom_minimum_size.x=40
	minus.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	minus.disabled=GameState.daily_run or GameState.weekly_run
	_pact_minus=minus
	minus.pressed.connect(func():_change_ascension(-1))
	pact_row.add_child(minus)
	_pact_label=UIKit.label("",13,UIKit.TEXT,HORIZONTAL_ALIGNMENT_CENTER)
	_pact_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_pact_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_pact_label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	pact_row.add_child(_pact_label)
	var plus:=PaperUI.campaign_button("+",19,false,36)
	plus.custom_minimum_size.x=40
	plus.size_flags_horizontal=Control.SIZE_SHRINK_END
	plus.disabled=minus.disabled
	_pact_plus=plus
	plus.pressed.connect(func():_change_ascension(1))
	pact_row.add_child(plus)
	_refresh_pact()

	var relic_panel:=PaperUI.campaign_panel(Color(.11,.12,.17,.98),Color("8a7b86"),10)
	v.add_child(relic_panel)
	var relic_v:=UIKit.vbox(7)
	relic_panel.add_child(relic_v)
	var relic_label:=UIKit.label("СТАРТОВАЯ РЕЛИКВИЯ · выбери одну перед входом",13,Color("d6b890"))
	PaperUI.label(relic_label)
	relic_v.add_child(relic_label)
	_relic_row=UIKit.hbox(8)
	relic_v.add_child(_relic_row)
	_refresh_relics()

	var footer:=UIKit.hbox(14)
	v.add_child(footer)
	var footer_info:=UIKit.label("Предметы %d/%d · Прогресс %d/%d"%[GameState.items.size(),GameState.MAX_ITEMS,GameState.location_index+1,DB.LOCATIONS.size()],13,Color("bbaeaa"))
	footer_info.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	footer_info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	footer.add_child(footer_info)
	var start:=PaperUI.campaign_button("ВОЙТИ  →",20,true,49)
	start.custom_minimum_size.x=280
	start.size_flags_horizontal=Control.SIZE_SHRINK_END
	start.tooltip_text=str(current.get("name",""))
	start.pressed.connect(_start)
	footer.add_child(start)
	if not Input.get_connected_joypads().is_empty():
		start.grab_focus()

func _guardian_portrait(id:String)->TextureRect:
	var portrait:=TextureRect.new()
	portrait.custom_minimum_size=Vector2(116,102)
	portrait.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var view:=SubViewport.new()
	view.size=Vector2i(180,150)
	view.transparent_bg=true
	view.disable_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_ONCE
	portrait.add_child(view)
	var pivot:=Sprite2D.new()
	pivot.position=Vector2(88,78)
	pivot.scale=Vector2.ONE*1.10
	view.add_child(pivot)
	var paper:=preload("res://scripts/paper_foe.gd").new()
	paper.build(pivot,id,true)
	portrait.texture=view.get_texture()
	return portrait

func _on_relic_pressed(relic_id: String) -> void:
	if GameState.select_relic(relic_id):
		Audio.sfx("gift", -10.0, 1.15, 0.04)
		_refresh_relics()


func _refresh_relics() -> void:
	if _relic_row==null:
		return
	var restore_focus:=false
	for child in _relic_row.get_children():
		if child is Button and child.has_focus():
			restore_focus=true
		_relic_row.remove_child(child)
		child.queue_free()
	for raw_id in GameState.relic_choices:
		var relic_id:=str(raw_id)
		var cfg:Dictionary=DB.relic(relic_id)
		var chosen:=GameState.relic_id==relic_id
		var name:=str(cfg.get("name",relic_id))
		var description:=str(cfg.get("desc",""))
		var btn:=PaperUI.campaign_button(("%s  %s\n%s"%["✓" if chosen else "○",name,description]),14,chosen,65)
		btn.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
		btn.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		btn.tooltip_text="%s — %s"%[name,description]
		btn.pressed.connect(_on_relic_pressed.bind(relic_id))
		_relic_row.add_child(btn)
		if chosen and restore_focus:
			btn.grab_focus()


func _make_card(index: int) -> Control:
	var loc:=DB.location(index)
	var current:=index==GameState.location_index
	var completed:=not GameState.endless_mode and index<GameState.location_index
	var locked:=not current and not completed
	var edge:=Color("d6b58c") if current else (Color("849a8d") if completed else Color("706c7e"))
	var card:=PaperUI.campaign_panel(Color(.12,.13,.18,.97),edge,8)
	card.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	card.custom_minimum_size.x=210
	var content:=UIKit.vbox(5)
	card.add_child(content)
	var status:=UIKit.label("%s  ·  %s"%[["I","II","III","IV"][index],"ТЕКУЩАЯ" if current else ("ПРОЙДЕНА" if completed else "ЗАКРЫТА")],12,edge,HORIZONTAL_ALIGNMENT_CENTER)
	PaperUI.label(status)
	content.add_child(status)
	var images: Array[Texture2D]=[preload("res://art/menu/cemetery_card.svg"),preload("res://art/menu/mines.svg"),preload("res://art/menu/wastes.svg"),preload("res://art/menu/tower.svg")]
	var mini:=TextureRect.new()
	mini.texture=images[index]
	mini.custom_minimum_size.y=112
	mini.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	mini.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	mini.mouse_filter=Control.MOUSE_FILTER_IGNORE
	mini.modulate=Color(.76,.76,.81) if locked else Color.WHITE
	content.add_child(mini)
	var title:=UIKit.label(str(loc.get("name","")),16,PaperUI.PAPER if current else Color("c2babb"),HORIZONTAL_ALIGNMENT_CENTER)
	PaperUI.label(title)
	title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	title.custom_minimum_size.y=42
	title.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	content.add_child(title)
	return card

func _change_ascension(delta: int) -> void:
	if GameState.daily_run or GameState.weekly_run:
		return
	Audio.click()
	GameState.set_ascension(GameState.ascension_level() + delta)
	_refresh_pact()


func _refresh_pact() -> void:
	if _pact_label == null:
		return
	var locked_difficulty:=GameState.daily_run or GameState.weekly_run
	var current_difficulty:=GameState.ascension_level()
	_pact_minus.disabled=locked_difficulty or current_difficulty<=0
	_pact_plus.disabled=locked_difficulty or current_difficulty>=DB.ASCENSION_MAX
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

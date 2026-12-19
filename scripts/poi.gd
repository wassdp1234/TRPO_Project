extends Node2D
## Место интереса: обелиск (бонус до конца локации), сундук, источник или
## лагерь с охраняемой добычей. Взаимодействие — клавиша E рядом с объектом.

const CLEARING_RADII := {"obelisk": 440.0, "chest": 400.0, "spring": 420.0, "camp": 530.0, "altar": 440.0, "fork": 460.0, "event": 450.0}
const LABEL_Y := {"obelisk": -168.0, "chest": -82.0, "spring": -92.0, "camp": -128.0, "altar": -124.0, "fork": -138.0, "event": -152.0}
const BUFF_COLORS := {
	"war": Color(1.0, 0.45, 0.3),
	"swift": Color(0.45, 0.9, 0.95),
	"vigor": Color(0.55, 0.95, 0.6),
}

var game: Node
var kind := "obelisk"
var buff := "war"
var used := false
var active := false
var guarded := false
var near := false
var t := 0.0
var accent := Color(1.0, 0.84, 0.42)
var glow := Color(1.0, 0.6, 0.3)
var title_label: Label
var hint_label: Label
var light_node: PointLight2D
var light_base_energy := 0.6


func _ready() -> void:
	add_to_group("pois")
	add_to_group("interactables")
	t = randf_range(0.0, 5.0)


func setup(cfg: Dictionary, game_ref: Node) -> void:
	game = game_ref
	kind = str(cfg.get("kind", "obelisk"))
	buff = str(cfg.get("buff", "war"))
	guarded = kind == "camp" or kind == "altar"
	var palette: Dictionary = {}
	if game != null and "location" in game:
		palette = game.location.get("palette", {})
	accent = palette.get("accent", Color(1.0, 0.84, 0.42))
	glow = BUFF_COLORS.get(buff, accent)
	t = randf_range(0.0, 5.0)

	var label_y: float = float(LABEL_Y.get(kind, -120.0))
	title_label = _make_label(_title_text(), 12, accent)
	title_label.position = Vector2(-110, label_y)
	title_label.size = Vector2(220, 20)
	add_child(title_label)
	hint_label = _make_label("", 14, Color(1.0, 0.86, 0.5))
	hint_label.position = Vector2(-150, label_y - 26.0)
	hint_label.size = Vector2(300, 22)
	hint_label.visible = false
	add_child(hint_label)

	# Мягкий цветной свет вокруг места интереса.
	if game != null and is_instance_valid(game) and game.has_method("make_light"):
		var light_col := accent
		var light_energy := 0.55
		var light_radius := 330.0
		var light_flicker := 0.08
		match kind:
			"chest":
				light_col = accent.lerp(Color(1.0, 0.82, 0.45), 0.5)
				light_radius = 290.0
				light_flicker = 0.1
			"spring":
				light_col = Color(0.4, 0.85, 1.0)
				light_radius = 350.0
				light_flicker = 0.07
			"camp":
				light_col = Color(1.0, 0.62, 0.32)
				light_radius = 390.0
				light_flicker = 0.12
			"altar":
				light_col = Color(1.0, 0.35, 0.45)
				light_radius = 400.0
				light_energy = 0.7
				light_flicker = 0.22
			"fork":
				light_col = accent.lerp(Color(1.0, 0.85, 0.55), 0.4)
				light_radius = 320.0
				light_flicker = 0.06
			"event":
				var ev_cfg: Dictionary = DB.story_event(GameState.event_id)
				light_col = ev_cfg.get("color", accent.lerp(Color(1.0, 0.75, 0.45), 0.5))
				light_radius = 360.0
				light_energy = 0.66
				light_flicker = 0.1
			_:
				light_col = glow
				light_energy = 0.68
		light_base_energy = light_energy
		light_node = game.make_light(self, Vector2(0, -34), light_col, light_energy, light_radius, light_flicker, 5.0 if kind == "altar" else 3.0)
	queue_redraw()


func _make_label(text: String, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("outline_size", 4)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func clearing_radius() -> float:
	return float(CLEARING_RADII.get(kind, 420.0))


func _title_text() -> String:
	match kind:
		"obelisk":
			match buff:
				"war":
					return "ОБЕЛИСК ВОЙНЫ"
				"swift":
					return "ОБЕЛИСК ВЕТРА"
				"vigor":
					return "ОБЕЛИСК СТОЙКОСТИ"
			return "ОБЕЛИСК"
		"chest":
			return "СУНДУК"
		"spring":
			return "ИСТОЧНИК"
		"camp":
			return "ЛАГЕРЬ"
		"altar":
			return "АЛТАРЬ РИСКА"
		"fork":
			return "РАЗВИЛКА ПУТИ"
		"event":
			var ev: Dictionary = DB.story_event(GameState.event_id)
			return str(ev.get("name", "СОБЫТИЕ"))
	return "МЕСТО"


func _prompt_text() -> String:
	match kind:
		"obelisk":
			return "E — принять дар"
		"chest":
			return "E — открыть сундук"
		"spring":
			return "E — испить из источника"
		"camp":
			return "E — обыскать лагерь"
		"altar":
			return "E — бросить вызов (20 ◈)"
		"fork":
			return "E — выбрать тропу"
		"event":
			return "E — подойти и решить"
	return "E — взаимодействовать"


func _blocked() -> bool:
	if not guarded or game == null or not is_instance_valid(game):
		return false
	if kind == "altar":
		return active and game.has_method("has_live_enemies_near") and game.has_live_enemies_near(global_position, 950.0)
	return game.has_method("has_live_enemies_near") and game.has_live_enemies_near(global_position, 640.0)


func can_interact() -> bool:
	return near and not used


func _process(delta: float) -> void:
	t += delta
	var player = null
	if game != null and is_instance_valid(game):
		player = game.player
	near = player != null and is_instance_valid(player) and global_position.distance_to(player.global_position) < 122.0
	if hint_label != null:
		hint_label.visible = near and not used and not active
		if hint_label.visible:
			if _blocked():
				hint_label.text = "ОХРАНЯЕТСЯ — перебейте отряд"
				hint_label.add_theme_color_override("font_color", Color(1.0, 0.5, 0.42))
			else:
				hint_label.text = _prompt_text()
				hint_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.5))
	if title_label != null:
		title_label.modulate.a = 0.45 if used else 1.0
	if light_node != null:
		var k := 0.15 if used else (1.5 if active else (1.15 if kind == "altar" else 1.0))
		light_node.base_energy = light_base_energy * k
	queue_redraw()


func interact() -> bool:
	if not near or used:
		return false
	if kind == "obelisk":
		if game != null and is_instance_valid(game) and game.has_method("open_blessings"):
			game.open_blessings(self)
			return true
		return false
	if kind == "altar":
		if active:
			if game != null and is_instance_valid(game):
				game.toast("Алтарь ещё полыхает — добейте врагов волны")
			Audio.sfx("click", -11.0, 0.8)
			return true
		if game != null and is_instance_valid(game) and game.has_method("activate_altar"):
			return game.activate_altar(self)
		return false
	if kind == "fork":
		if game != null and is_instance_valid(game) and game.has_method("open_fork"):
			game.open_fork(self)
			return true
		return false
	if kind == "event":
		if active:
			if game != null and is_instance_valid(game):
				game.toast("Событие ещё не завершено — перебейте врагов")
			return true
		if game != null and is_instance_valid(game) and game.has_method("open_event"):
			return game.open_event(self)
		return false
	if _blocked():
		if game != null and is_instance_valid(game):
			game.toast("Лагерь ещё охраняется — перебейте отряд")
		Audio.sfx("click", -11.0, 0.8)
		return true
	used = true
	if hint_label != null:
		hint_label.visible = false
	if game != null and is_instance_valid(game):
		game.use_poi(self)
	return true


## Обелиск использован после выбора благословения.
func mark_used() -> void:
	used = true
	active = false
	if hint_label != null:
		hint_label.visible = false


## Волна алтаря/развилки зачищена — награда выдана.
func complete_wave() -> void:
	used = true
	active = false
	if hint_label != null:
		hint_label.visible = false


func _draw() -> void:
	match kind:
		"chest":
			_draw_chest()
		"spring":
			_draw_spring()
		"camp":
			_draw_camp()
		"altar":
			_draw_altar()
		"fork":
			_draw_fork()
		"event":
			_draw_event()
		_:
			_draw_obelisk()


func _ground_shadow(radius: float) -> void:
	draw_set_transform(Vector2(0, 14), 0.0, Vector2(1.0, 0.42))
	draw_circle(Vector2.ZERO, radius, Color(0, 0, 0, 0.34))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_obelisk() -> void:
	_ground_shadow(60.0)
	var stone := Color(0.36, 0.34, 0.4).lerp(accent, 0.1)
	if used:
		stone = stone.darkened(0.3)
	var light := stone.lightened(0.18)
	var dark := stone.darkened(0.35)

	# Постамент
	draw_colored_polygon(PackedVector2Array([Vector2(-48, 34), Vector2(-38, 16), Vector2(38, 16), Vector2(48, 34)]), dark)
	draw_colored_polygon(PackedVector2Array([Vector2(-38, 16), Vector2(-34, 8), Vector2(34, 8), Vector2(38, 16)]), light)

	# Стела
	var pillar := PackedVector2Array([
		Vector2(-28, 10), Vector2(-24, -96), Vector2(0, -136), Vector2(24, -96), Vector2(28, 10),
	])
	draw_colored_polygon(pillar, stone)
	draw_polyline(PackedVector2Array([Vector2(-28, 10), Vector2(-24, -96), Vector2(0, -136), Vector2(24, -96), Vector2(28, 10), Vector2(-28, 10)]), Color(0.07, 0.05, 0.09, 0.9), 2.5, true)
	draw_line(Vector2(-19, -92), Vector2(-22, 6), light, 4.0, true)
	draw_line(Vector2(16, -84), Vector2(19, 4), dark, 3.0, true)
	draw_line(Vector2(-6, -128), Vector2(8, -104), dark, 2.0, true)
	draw_line(Vector2(-12, -12), Vector2(-4, -22), dark, 2.0, true)
	draw_line(Vector2(8, 0), Vector2(16, -12), dark, 2.0, true)

	# Руна
	var rune_pos := Vector2(0, -58)
	if not used:
		var pulse := 0.5 + 0.5 * sin(t * 2.6)
		draw_circle(rune_pos, 46.0 + pulse * 6.0, Color(glow.r, glow.g, glow.b, 0.07 + pulse * 0.04))
		draw_arc(rune_pos, 30.0 + pulse * 3.0, 0.0, TAU, 36, Color(glow.r, glow.g, glow.b, 0.35 + pulse * 0.2), 2.0)
	draw_circle(rune_pos, 18.0, Color(0.08, 0.06, 0.1, 0.9))
	draw_arc(rune_pos, 18.0, 0.0, TAU, 28, Color(glow.r, glow.g, glow.b, 0.9 if not used else 0.25), 2.5)
	if not used:
		draw_colored_polygon(PackedVector2Array([
			rune_pos + Vector2(0, -11), rune_pos + Vector2(8, 0), rune_pos + Vector2(0, 11), rune_pos + Vector2(-8, 0),
		]), Color(glow.r, glow.g, glow.b, 0.95))
		draw_circle(rune_pos, 3.5, Color(1, 1, 1, 0.9))
	else:
		draw_line(rune_pos + Vector2(-7, -7), rune_pos + Vector2(7, 7), Color(0.5, 0.5, 0.55, 0.5), 2.0)
		draw_line(rune_pos + Vector2(7, -7), rune_pos + Vector2(-7, 7), Color(0.5, 0.5, 0.55, 0.5), 2.0)


func _draw_chest() -> void:
	var wood := Color(0.48, 0.31, 0.18)
	var wood_dark := Color(0.31, 0.19, 0.11)
	var metal := accent.lerp(Color(1.0, 0.82, 0.4), 0.35)
	if used:
		wood = wood.darkened(0.2)
	if not used:
		var pulse := 0.5 + 0.5 * sin(t * 3.0)
		draw_circle(Vector2(0, -22), 56.0 + pulse * 4.0, Color(accent.r, accent.g, accent.b, 0.08 + pulse * 0.04))
		draw_set_transform(Vector2(0, 18), 0.0, Vector2(1.0, 0.42))
		draw_circle(Vector2.ZERO, 46.0, Color(0, 0, 0, 0.3))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Корпус
	draw_rect(Rect2(-38, -28, 76, 44), wood)
	draw_rect(Rect2(-38, -28, 76, 44), Color(0.08, 0.05, 0.04, 0.9), false, 2.5)
	for x in [-30.0, -10.0, 10.0, 30.0]:
		draw_line(Vector2(x, -26), Vector2(x, 14), wood_dark, 2.0)
	draw_rect(Rect2(-40, -30, 80, 7), metal.darkened(0.25))

	if used:
		# Открытая крышка и тёмное нутро
		draw_rect(Rect2(-34, -26, 68, 8), Color(0.04, 0.03, 0.05, 0.9))
		draw_colored_polygon(PackedVector2Array([
			Vector2(-38, -28), Vector2(-32, -66), Vector2(18, -74), Vector2(38, -30),
		]), wood_dark)
		draw_polyline(PackedVector2Array([
			Vector2(-38, -28), Vector2(-32, -66), Vector2(18, -74), Vector2(38, -30),
		]), Color(0.08, 0.05, 0.04, 0.9), 2.5, true)
		draw_line(Vector2(-30, -34), Vector2(-26, -62), metal.darkened(0.3), 4.0, true)
		draw_line(Vector2(28, -34), Vector2(18, -66), metal.darkened(0.3), 4.0, true)
	else:
		# Закрытая крышка
		draw_colored_polygon(PackedVector2Array([
			Vector2(-38, -28), Vector2(-34, -46), Vector2(-20, -56), Vector2(20, -56), Vector2(34, -46), Vector2(38, -28),
		]), wood.lightened(0.08))
		draw_polyline(PackedVector2Array([
			Vector2(-38, -28), Vector2(-34, -46), Vector2(-20, -56), Vector2(20, -56), Vector2(34, -46), Vector2(38, -28),
		]), Color(0.08, 0.05, 0.04, 0.9), 2.5, true)
		draw_line(Vector2(-20, -54), Vector2(-20, -30), metal.darkened(0.2), 5.0)
		draw_line(Vector2(20, -54), Vector2(20, -30), metal.darkened(0.2), 5.0)
		draw_rect(Rect2(-40, -31, 80, 6), metal)
		draw_circle(Vector2(0, -26), 8.0, metal)
		draw_circle(Vector2(0, -26), 3.5, Color(0.15, 0.1, 0.06))


func _draw_spring() -> void:
	_ground_shadow(62.0)
	var stone := Color(0.4, 0.38, 0.42).lerp(accent, 0.12)
	var water := Color(0.3, 0.78, 0.95)
	if used:
		water = Color(0.3, 0.4, 0.48, 0.7)
		stone = stone.darkened(0.25)

	# Чаша (эллипсы через масштаб)
	draw_set_transform(Vector2(0, 6), 0.0, Vector2(1.0, 0.56))
	draw_circle(Vector2.ZERO, 58.0, stone.darkened(0.35))
	draw_circle(Vector2.ZERO, 52.0, stone)
	draw_circle(Vector2.ZERO, 42.0, stone.darkened(0.3))
	draw_circle(Vector2.ZERO, 36.0, water.darkened(0.35))
	draw_circle(Vector2.ZERO, 31.0, water)
	# Блики на воде
	if not used:
		var r1 := 10.0 + fmod(t * 10.0, 16.0)
		var a1 := 1.0 - fmod(t * 10.0, 16.0) / 16.0
		draw_arc(Vector2.ZERO, r1, 0.0, TAU, 24, Color(1, 1, 1, 0.35 * a1), 2.0)
		var r2 := 6.0 + fmod(t * 10.0 + 8.0, 16.0)
		var a2 := 1.0 - fmod(t * 10.0 + 8.0, 16.0) / 16.0
		draw_arc(Vector2.ZERO, r2, 0.0, TAU, 20, Color(1, 1, 1, 0.28 * a2), 2.0)
		draw_circle(Vector2(-8, -6), 6.0, Color(1, 1, 1, 0.35))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Камни по краю чаши
	for i in 7:
		var a := TAU * float(i) / 7.0 + 0.4
		var sp := Vector2(cos(a) * 50.0, sin(a) * 28.0 + 8.0)
		draw_circle(sp, 9.0, stone.darkened(0.25))
		draw_circle(sp + Vector2(-2, -3), 6.0, stone.lightened(0.12))

	if not used:
		# Струи пара
		for i in 3:
			var k := fmod(t * 0.55 + float(i) * 0.33, 1.0)
			var sx := sin(t * 2.0 + float(i) * 2.1) * 10.0
			draw_circle(Vector2(sx, -12.0 - 44.0 * k), 6.0 + 6.0 * k, Color(0.75, 0.95, 1.0, 0.26 * (1.0 - k)))


func _draw_camp() -> void:
	_ground_shadow(130.0)
	var cloth := Color(0.42, 0.3, 0.28).lerp(accent, 0.18)
	var cloth_dark := cloth.darkened(0.38)
	var cloth_light := cloth.lightened(0.14)

	# Левый большой шатёр
	draw_colored_polygon(PackedVector2Array([Vector2(-118, 16), Vector2(-76, -86), Vector2(-34, 16)]), cloth_dark)
	draw_colored_polygon(PackedVector2Array([Vector2(-76, -86), Vector2(-34, 16), Vector2(-52, 16)]), cloth)
	draw_colored_polygon(PackedVector2Array([Vector2(-88, 16), Vector2(-76, -30), Vector2(-62, 16)]), Color(0.06, 0.045, 0.07, 0.92))
	draw_line(Vector2(-76, -86), Vector2(-76, -108), Color(0.25, 0.18, 0.14), 3.0, true)
	draw_colored_polygon(PackedVector2Array([Vector2(-76, -108), Vector2(-56, -102), Vector2(-76, -96)]), accent.darkened(0.15))

	# Правый малый шатёр
	draw_colored_polygon(PackedVector2Array([Vector2(34, 16), Vector2(66, -62), Vector2(102, 16)]), cloth_dark)
	draw_colored_polygon(PackedVector2Array([Vector2(66, -62), Vector2(102, 16), Vector2(84, 16)]), cloth_light)
	draw_colored_polygon(PackedVector2Array([Vector2(56, 16), Vector2(66, -18), Vector2(78, 16)]), Color(0.06, 0.045, 0.07, 0.92))
	draw_line(Vector2(66, -62), Vector2(66, -82), Color(0.25, 0.18, 0.14), 3.0, true)

	# Колья и верёвка
	draw_line(Vector2(-146, 20), Vector2(-146, -10), Color(0.28, 0.2, 0.15), 4.0, true)
	draw_line(Vector2(128, 20), Vector2(128, -12), Color(0.28, 0.2, 0.15), 4.0, true)
	draw_line(Vector2(-146, -8), Vector2(-118, 12), Color(0.5, 0.4, 0.3, 0.7), 2.0, true)
	draw_line(Vector2(128, -10), Vector2(102, 12), Color(0.5, 0.4, 0.3, 0.7), 2.0, true)

	# Сундук в центре лагеря (добыча)
	var chest_y := 4.0
	var pulse := 0.5 + 0.5 * sin(t * 3.0)
	if not used:
		draw_circle(Vector2(0, chest_y - 12), 46.0 + pulse * 4.0, Color(accent.r, accent.g, accent.b, 0.08 + pulse * 0.04))
	draw_set_transform(Vector2(0, chest_y), 0.0, Vector2(0.9, 0.9))
	_draw_chest_local(used)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_chest_local(is_open: bool) -> void:
	var wood := Color(0.48, 0.31, 0.18)
	var metal := accent.lerp(Color(1.0, 0.82, 0.4), 0.35)
	if is_open:
		wood = wood.darkened(0.2)
	draw_rect(Rect2(-30, -22, 60, 34), wood)
	draw_rect(Rect2(-30, -22, 60, 34), Color(0.08, 0.05, 0.04, 0.9), false, 2.0)
	if is_open:
		draw_rect(Rect2(-26, -20, 52, 7), Color(0.04, 0.03, 0.05, 0.9))
		draw_colored_polygon(PackedVector2Array([
			Vector2(-30, -22), Vector2(-26, -52), Vector2(14, -58), Vector2(30, -24),
		]), wood.darkened(0.15))
		draw_polyline(PackedVector2Array([
			Vector2(-30, -22), Vector2(-26, -52), Vector2(14, -58), Vector2(30, -24),
		]), Color(0.08, 0.05, 0.04, 0.9), 2.0, true)
	else:
		draw_colored_polygon(PackedVector2Array([
			Vector2(-30, -22), Vector2(-26, -38), Vector2(-14, -46), Vector2(14, -46), Vector2(26, -38), Vector2(30, -22),
		]), wood.lightened(0.08))
		draw_polyline(PackedVector2Array([
			Vector2(-30, -22), Vector2(-26, -38), Vector2(-14, -46), Vector2(14, -46), Vector2(26, -38), Vector2(30, -22),
		]), Color(0.08, 0.05, 0.04, 0.9), 2.0, true)
		draw_rect(Rect2(-32, -25, 64, 5), metal)
		draw_circle(Vector2(0, -21), 6.5, metal)
		draw_circle(Vector2(0, -21), 2.8, Color(0.15, 0.1, 0.06))


func _draw_altar() -> void:
	var stone := Color(0.38, 0.36, 0.44).lerp(accent, 0.1)
	var fire := Color(1.0, 0.32, 0.42)
	if used:
		stone = stone.darkened(0.25)

	# Круглая каменная площадка с рунным кольцом
	draw_set_transform(Vector2(0, 14), 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 68.0, stone.darkened(0.4))
	draw_circle(Vector2.ZERO, 58.0, stone.darkened(0.15))
	if not used:
		var ring := fire
		ring.a = (0.7 if active else 0.4) + 0.15 * sin(t * 3.0)
		draw_arc(Vector2.ZERO, 48.0, 0.0, TAU, 40, ring, 3.0)
		for i in 8:
			var a := TAU * float(i) / 8.0 + t * (0.3 if active else 0.06)
			draw_circle(Vector2(cos(a), sin(a)) * 48.0, 2.6, ring)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Пьедестал-жертвенник
	draw_colored_polygon(PackedVector2Array([Vector2(-30, 14), Vector2(-22, -34), Vector2(22, -34), Vector2(30, 14)]), stone.darkened(0.18))
	draw_colored_polygon(PackedVector2Array([Vector2(-22, -34), Vector2(-16, -44), Vector2(16, -44), Vector2(22, -34)]), stone.lightened(0.12))
	draw_polyline(PackedVector2Array([Vector2(-30, 14), Vector2(-22, -34), Vector2(22, -34), Vector2(30, 14), Vector2(-30, 14)]), Color(0.07, 0.05, 0.09, 0.9), 2.5, true)
	draw_line(Vector2(-14, -28), Vector2(-18, 8), stone.lightened(0.15), 3.0, true)
	draw_line(Vector2(12, -26), Vector2(16, 6), stone.darkened(0.3), 2.5, true)

	# Чаша на вершине
	draw_set_transform(Vector2(0, -44), 0.0, Vector2(1.0, 0.42))
	draw_circle(Vector2.ZERO, 22.0, stone.lightened(0.08))
	draw_circle(Vector2.ZERO, 16.0, Color(0.06, 0.04, 0.08))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if used:
		return
	var intensity := 1.0 if active else 0.62
	var pulse := 0.5 + 0.5 * sin(t * (7.0 if active else 3.0))
	var glow_a := (0.18 if active else 0.1) + pulse * 0.08
	draw_circle(Vector2(0, -66), (44.0 if active else 30.0) + pulse * 5.0, Color(fire.r, fire.g, fire.b, glow_a))
	var h1 := (44.0 if active else 28.0) + sin(t * 8.0) * 4.0
	var h2 := (26.0 if active else 15.0) + sin(t * 11.0 + 1.0) * 3.0
	draw_colored_polygon(PackedVector2Array([
		Vector2(-15, -46), Vector2(-10 + sin(t * 6.0) * 3.0, -46.0 - h1 * 0.55),
		Vector2(0, -46.0 - h1), Vector2(10, -46.0 - h1 * 0.6), Vector2(15, -46),
	]), Color(fire.r, fire.g, fire.b, 0.85 * intensity))
	draw_colored_polygon(PackedVector2Array([
		Vector2(-8, -46), Vector2(-3, -46.0 - h2 * 0.7),
		Vector2(2, -46.0 - h2), Vector2(8, -46),
	]), Color(1.0, 0.82, 0.55, 0.9 * intensity))
	for i in 4:
		var k := fmod(t * (0.9 if active else 0.6) + float(i) * 0.27, 1.0)
		draw_circle(Vector2(sin(t * 5.0 + float(i) * 2.0) * (16.0 if active else 9.0) * k, -56.0 - 58.0 * k), 2.4 * (1.0 - k), Color(1.0, 0.55, 0.4, 1.0 - k))


func _draw_fork() -> void:
	_ground_shadow(48.0)
	var wood := Color(0.42, 0.3, 0.2)
	var wood_dark := Color(0.26, 0.18, 0.12)
	var dim := 0.35 if used else 0.0
	# Каменное основание и столб
	draw_set_transform(Vector2(0, 18), 0.0, Vector2(1.0, 0.42))
	draw_circle(Vector2.ZERO, 34.0, Color(0.36, 0.33, 0.4).lerp(accent, 0.12).darkened(dim + 0.2))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_line(Vector2(0, 18), Vector2(0, -98), wood_dark.lerp(Color(0.2, 0.2, 0.22), dim), 11.0, true)
	draw_line(Vector2(-1.5, 16), Vector2(-1.5, -96), wood.lerp(Color(0.25, 0.25, 0.28), dim), 6.0, true)

	# Левая табличка — тропа битвы (красная, скрещённые клинки)
	var red := Color(0.86, 0.36, 0.3).lerp(Color(0.36, 0.33, 0.38), dim)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-8, -90), Vector2(-80, -90), Vector2(-102, -76), Vector2(-80, -62), Vector2(-8, -62),
	]), red)
	draw_polyline(PackedVector2Array([
		Vector2(-8, -90), Vector2(-80, -90), Vector2(-102, -76), Vector2(-80, -62), Vector2(-8, -62), Vector2(-8, -90),
	]), Color(0.08, 0.05, 0.05, 0.9), 2.2, true)
	var mark := Color(1.0, 0.94, 0.85, 0.9)
	draw_line(Vector2(-64, -84), Vector2(-44, -68), mark, 3.2, true)
	draw_line(Vector2(-44, -84), Vector2(-64, -68), mark, 3.2, true)

	# Правая табличка — тихая тропа (зелёная, лист/сердце)
	var green := Color(0.42, 0.8, 0.52).lerp(Color(0.36, 0.33, 0.38), dim)
	draw_colored_polygon(PackedVector2Array([
		Vector2(8, -64), Vector2(72, -64), Vector2(94, -51), Vector2(72, -38), Vector2(8, -38),
	]), green)
	draw_polyline(PackedVector2Array([
		Vector2(8, -64), Vector2(72, -64), Vector2(94, -51), Vector2(72, -38), Vector2(8, -38), Vector2(8, -64),
	]), Color(0.05, 0.07, 0.05, 0.9), 2.2, true)
	draw_circle(Vector2(48, -51), 7.5, Color(1.0, 0.96, 0.85, 0.9))
	draw_circle(Vector2(48, -51), 3.2, green.darkened(0.25))


func _draw_event() -> void:
	var ev: Dictionary = DB.story_event(GameState.event_id)
	var col: Color = ev.get("color", accent)
	var dim := 0.5 if used else 0.0
	var grey := Color(0.34, 0.32, 0.38)
	var wood := Color(0.44, 0.31, 0.2).lerp(grey, dim)
	var wood_dark := Color(0.27, 0.19, 0.12).lerp(grey.darkened(0.2), dim)
	var cloth_bright := col.lightened(0.12).lerp(grey, dim)
	var cloth_plain := Color(0.82, 0.76, 0.66).lerp(grey, dim)
	_ground_shadow(104.0)

	# --- Дорожная повозка с полосатым навесом ---
	# Кузов
	draw_colored_polygon(PackedVector2Array([
		Vector2(-60, -22), Vector2(-50, 12), Vector2(46, 12), Vector2(56, -22),
	]), wood.darkened(0.15))
	draw_polyline(PackedVector2Array([
		Vector2(-60, -22), Vector2(-50, 12), Vector2(46, 12), Vector2(56, -22), Vector2(-60, -22),
	]), Color(0.07, 0.05, 0.05, 0.9), 2.4, true)
	for x in [-34.0, -10.0, 14.0, 34.0]:
		draw_line(Vector2(x, -20), Vector2(x * 0.86, 10), wood_dark, 2.0, true)
	draw_rect(Rect2(-58, -8, 112, 5), Color(0.62, 0.5, 0.34).lerp(grey, dim))

	# Колёса (два видимых)
	for wx in [-30.0, 34.0]:
		draw_circle(Vector2(wx, 22), 17.0, wood_dark)
		draw_arc(Vector2(wx, 22), 17.0, 0.0, TAU, 24, Color(0.09, 0.06, 0.05, 0.95), 3.0, true)
		draw_circle(Vector2(wx, 22), 6.0, Color(0.56, 0.44, 0.3).lerp(grey, dim))
		for k in 4:
			var a := TAU * float(k) / 4.0 + 0.4
			draw_line(Vector2(wx, 22), Vector2(wx, 22) + Vector2(cos(a), sin(a)) * 15.0, wood_dark, 2.0, true)

	# Навес: трапеция из чередующихся цветных полос
	var top_y := -96.0
	var bot_y := -50.0
	var bot_half := 52.0
	var top_half := 26.0
	for i in 4:
		var f0 := float(i) / 4.0
		var f1 := float(i + 1) / 4.0
		var stripe := cloth_bright if i % 2 == 0 else cloth_plain
		draw_colored_polygon(PackedVector2Array([
			Vector2(lerpf(-bot_half, bot_half, f0) + 2.0, bot_y),
			Vector2(lerpf(-bot_half, bot_half, f1) + 2.0, bot_y),
			Vector2(lerpf(-top_half, top_half, f1) + 2.0, top_y),
			Vector2(lerpf(-top_half, top_half, f0) + 2.0, top_y),
		]), Color(stripe.r, stripe.g, stripe.b, 0.95))
	draw_polyline(PackedVector2Array([
		Vector2(-bot_half + 2.0, bot_y), Vector2(-top_half + 2.0, top_y), Vector2(top_half + 2.0, top_y),
		Vector2(bot_half + 2.0, bot_y), Vector2(-bot_half + 2.0, bot_y),
	]), Color(0.07, 0.05, 0.05, 0.9), 2.4, true)
	# Стойки навеса
	draw_line(Vector2(-44, -50), Vector2(-44, -20), wood_dark, 4.0, true)
	draw_line(Vector2(40, -50), Vector2(40, -20), wood_dark, 4.0, true)
	# Фонарь под навесом
	if not used:
		var lamp := 0.65 + 0.35 * sin(t * 4.0)
		draw_circle(Vector2(0, -34), 16.0 + lamp * 4.0, Color(col.r, col.g, col.b, 0.14))
		draw_circle(Vector2(0, -34), 6.5, Color(1.0, 0.86, 0.56, 0.9))
		draw_circle(Vector2(0, -34), 3.0, Color(1.0, 0.97, 0.85))

	# --- Указатель справа ---
	var post_x := 88.0
	draw_line(Vector2(post_x, 26), Vector2(post_x, -78), wood_dark, 8.0, true)
	draw_line(Vector2(post_x - 1.5, 24), Vector2(post_x - 1.5, -76), wood, 4.0, true)
	var board_col := col.lerp(Color(0.36, 0.32, 0.38), dim)
	draw_colored_polygon(PackedVector2Array([
		Vector2(post_x - 34, -70), Vector2(post_x + 30, -70), Vector2(post_x + 48, -56), Vector2(post_x + 30, -42), Vector2(post_x - 34, -42),
	]), board_col.darkened(0.12))
	draw_polyline(PackedVector2Array([
		Vector2(post_x - 34, -70), Vector2(post_x + 30, -70), Vector2(post_x + 48, -56), Vector2(post_x + 30, -42), Vector2(post_x - 34, -42), Vector2(post_x - 34, -70),
	]), Color(0.07, 0.05, 0.08, 0.9), 2.2, true)
	# Руна на указателе: ромб с точкой
	var mark := Color(1.0, 0.95, 0.86, 0.92)
	draw_colored_polygon(PackedVector2Array([
		Vector2(post_x + 4, -67), Vector2(post_x + 15, -56), Vector2(post_x + 4, -45), Vector2(post_x - 7, -56),
	]), mark)
	draw_circle(Vector2(post_x + 4, -56), 3.6, board_col.darkened(0.45))

	# --- Парящий знак события над повозкой ---
	if not used:
		var bob := sin(t * 2.2) * 5.0
		var center := Vector2(2.0, -128.0 + bob)
		var pulse := 0.5 + 0.5 * sin(t * 3.0)
		draw_circle(center, 30.0 + pulse * 6.0, Color(col.r, col.g, col.b, 0.12 + pulse * 0.06))
		draw_arc(center, 19.0 + pulse * 3.0, 0.0, TAU, 24, Color(col.r, col.g, col.b, 0.55), 2.0, true)
		draw_colored_polygon(PackedVector2Array([
			center + Vector2(0, -11), center + Vector2(9, 0), center + Vector2(0, 11), center + Vector2(-9, 0),
		]), Color(col.r, col.g, col.b, 0.95))
		draw_circle(center, 3.4, Color(1, 1, 1, 0.92))
		# Искры вокруг знака
		for i in 3:
			var k := fmod(t * 0.6 + float(i) * 0.33, 1.0)
			var sp := center + Vector2(cos(t * 1.7 + float(i) * 2.1) * 26.0, -18.0 - 30.0 * k)
			draw_circle(sp, 2.2 * (1.0 - k), Color(col.r, col.g, col.b, 1.0 - k))

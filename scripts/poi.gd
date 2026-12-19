extends Node2D
## Место интереса: обелиск (бонус до конца локации), сундук, источник или
## лагерь с охраняемой добычей. Взаимодействие — клавиша E рядом с объектом.

const CLEARING_RADII := {"obelisk": 440.0, "chest": 400.0, "spring": 420.0, "camp": 530.0}
const LABEL_Y := {"obelisk": -168.0, "chest": -82.0, "spring": -92.0, "camp": -128.0}
const BUFF_COLORS := {
	"war": Color(1.0, 0.45, 0.3),
	"swift": Color(0.45, 0.9, 0.95),
	"vigor": Color(0.55, 0.95, 0.6),
}

var game: Node
var kind := "obelisk"
var buff := "war"
var used := false
var guarded := false
var near := false
var t := 0.0
var accent := Color(1.0, 0.84, 0.42)
var glow := Color(1.0, 0.6, 0.3)
var title_label: Label
var hint_label: Label


func _ready() -> void:
	add_to_group("pois")
	add_to_group("interactables")
	t = randf_range(0.0, 5.0)


func setup(cfg: Dictionary, game_ref: Node) -> void:
	game = game_ref
	kind = str(cfg.get("kind", "obelisk"))
	buff = str(cfg.get("buff", "war"))
	guarded = kind == "camp"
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
	return "E — взаимодействовать"


func _blocked() -> bool:
	if not guarded or game == null or not is_instance_valid(game):
		return false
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
		hint_label.visible = near and not used
		if hint_label.visible:
			if _blocked():
				hint_label.text = "ОХРАНЯЕТСЯ — перебейте отряд"
				hint_label.add_theme_color_override("font_color", Color(1.0, 0.5, 0.42))
			else:
				hint_label.text = _prompt_text()
				hint_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.5))
	if title_label != null:
		title_label.modulate.a = 0.45 if used else 1.0
	queue_redraw()


func interact() -> bool:
	if not near or used:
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


func _draw() -> void:
	match kind:
		"chest":
			_draw_chest()
		"spring":
			_draw_spring()
		"camp":
			_draw_camp()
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

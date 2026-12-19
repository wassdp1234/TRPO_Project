extends Control
## Иконка второго умения с радиальным кулдауном: круг, глиф умения,
## затемняющий сектор оставшейся перезарядки, дуга готовности и цифры секунд.

var kind := "quake"
var color := Color(1.0, 0.68, 0.35)
var cd_left := 0.0
var cd_max := 9.0
var skill_ready := true
var perfect := false
var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(54, 54)
	set_process(true)


func _process(delta: float) -> void:
	_t += delta
	if is_visible_in_tree():
		queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var base_r := minf(size.x, size.y) * 0.5 - 3.0
	# Фон и лёгкая цветная подложка.
	draw_circle(c, base_r, Color(0.055, 0.045, 0.08, 0.94))
	draw_circle(c, base_r - 3.0, Color(color.r, color.g, color.b, 0.16 if skill_ready else 0.06))
	if perfect and skill_ready:
		var pp := 0.5 + 0.5 * sin(_t * 6.0)
		draw_arc(c, base_r + 3.0 + pp * 2.0, 0.0, TAU, 36, Color(1.0, 0.86, 0.42, 0.35 + 0.35 * pp), 2.0, true)
	if skill_ready:
		var pulse := 0.5 + 0.5 * sin(_t * 4.0)
		draw_arc(c, base_r, 0.0, TAU, 36, color, 2.6, true)
		draw_arc(c, base_r + 1.5 + pulse * 1.2, 0.0, TAU, 36, Color(color.r, color.g, color.b, 0.25 + 0.3 * pulse), 1.8, true)
	else:
		draw_arc(c, base_r, 0.0, TAU, 36, Color(0.30, 0.27, 0.36), 2.4, true)
		var ratio := clampf(cd_left / maxf(0.01, cd_max), 0.0, 1.0)
		# Тёмный сектор оставшейся перезарядки (по часовой стрелке от верха).
		var a0 := -PI * 0.5
		var a1 := a0 + TAU * ratio
		var pts := PackedVector2Array([c])
		var steps := 36
		for i in steps + 1:
			var a := lerpf(a0, a1, float(i) / float(steps))
			pts.append(c + Vector2(cos(a), sin(a)) * (base_r - 1.0))
		draw_colored_polygon(pts, Color(0.02, 0.015, 0.04, 0.66))
		# Яркая дуга уже прошедшей перезарядки.
		if ratio < 0.999:
			draw_arc(c, base_r - 1.2, a1, a0 + TAU, 40, Color(color.r, color.g, color.b, 0.92), 3.0, true)
	_draw_glyph(c, color if skill_ready else color.lerp(Color(0.46, 0.43, 0.52), 0.55), base_r)
	if not skill_ready:
		var font := ThemeDB.fallback_font
		var txt := "%.1f" % maxf(0.0, cd_left)
		draw_string(font, c + Vector2(-30, 6), txt, HORIZONTAL_ALIGNMENT_CENTER, 60, 16, Color(0, 0, 0, 0.88))
		draw_string(font, c + Vector2(-30, 4), txt, HORIZONTAL_ALIGNMENT_CENTER, 60, 16, Color(1.0, 1.0, 1.0, 0.96))


func _draw_glyph(c: Vector2, col: Color, r: float) -> void:
	match kind:
		"quake":
			# Концентрические ударные дуги и молния-трещина.
			for i in 3:
				var rr := r * (0.26 + float(i) * 0.19)
				draw_arc(c + Vector2(0, r * 0.3), rr, PI * 1.08, PI * 1.92, 16, Color(col.r, col.g, col.b, 0.95 - 0.2 * float(i)), 2.6, true)
			draw_polyline(PackedVector2Array([
				c + Vector2(-r * 0.12, -r * 0.58), c + Vector2(r * 0.04, -r * 0.16), c + Vector2(-r * 0.08, -r * 0.02), c + Vector2(r * 0.28, r * 0.2),
			]), col, 2.6, true)
		"rain":
			# Веер стрел, летящих вниз.
			for i in 5:
				var ang := lerpf(-0.68, 0.68, float(i) / 4.0)
				var d := Vector2(sin(ang), cos(ang))
				var start := c + Vector2(0.0, -r * 0.48) + Vector2(sin(ang), 0.0) * r * 0.12
				var tip := start + d * r * (0.72 - absf(ang) * 0.12)
				draw_line(start, tip, col, 2.5, true)
				var perp := Vector2(-d.y, d.x) * 3.6
				draw_colored_polygon(PackedVector2Array([tip + perp, tip + d * r * 0.22, tip - perp]), col)
		"knives":
			# Три метательных ножа веером.
			for i in 3:
				var ang2 := (float(i) - 1.0) * 0.56 - 0.15
				var d2 := Vector2(cos(ang2), sin(ang2))
				var origin := c + Vector2(-r * 0.38, float(i - 1) * r * 0.26)
				draw_line(origin, origin + d2 * r * 0.78, col, 2.8, true)
				var tip2 := origin + d2 * r * 0.78
				var perp2 := Vector2(-d2.y, d2.x) * 4.0
				draw_colored_polygon(PackedVector2Array([tip2 + perp2, tip2 + d2 * r * 0.24, tip2 - perp2]), col)
				draw_line(origin - d2 * r * 0.12, origin, Color(col.r, col.g, col.b, 0.7), 2.2, true)
		"nova":
			# Вспышка-звезда с вращающимися лучами.
			draw_circle(c, r * 0.2, col)
			draw_arc(c, r * 0.44, 0.0, TAU, 24, Color(col.r, col.g, col.b, 0.85), 2.4, true)
			for i in 8:
				var a := TAU * float(i) / 8.0 + _t * 0.6
				var dd := Vector2(cos(a), sin(a))
				draw_line(c + dd * r * 0.56, c + dd * (r * 0.86 if i % 2 == 0 else r * 0.72), col, 2.4, true)
		_:
			draw_circle(c, r * 0.4, col)

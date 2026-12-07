extends Control
## Мини-превью локации для экрана выбора: горизонт, силуэты и свечение.

var palette: Dictionary = {}
var props: Array = []
var seed_value := 0
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	rng.seed = seed_value + 991
	queue_redraw()


func _draw() -> void:
	var s := size
	if s.x < 2.0:
		s = Vector2(320, 104)
	var top: Color = palette.get("sky_top", Color(0.1, 0.08, 0.12))
	var bottom: Color = palette.get("sky_bottom", Color(0.35, 0.2, 0.14))
	var accent: Color = palette.get("accent", Color(1, 0.6, 0.25))
	var floor_color: Color = palette.get("floor", Color(0.2, 0.15, 0.13))

	# небо полосами
	var steps := 26
	for i in steps:
		var k := float(i) / float(steps)
		var c := top.lerp(bottom, k)
		draw_rect(Rect2(0, s.y * k, s.x, s.y / float(steps) + 1.0), c)

	# свечение
	draw_circle(Vector2(s.x * 0.72, s.y * 0.42), s.y * 0.42, Color(accent.r, accent.g, accent.b, 0.12))

	# дальние силуэты
	for i in 5:
		var x := rng.randf_range(0.0, s.x)
		var w := rng.randf_range(s.x * 0.06, s.x * 0.2)
		var h := rng.randf_range(s.y * 0.16, s.y * 0.5)
		var shade := Color(0.02, 0.02, 0.04, 0.75)
		draw_polygon(PackedVector2Array([
			Vector2(x - w * 0.5, s.y * 0.72),
			Vector2(x - w * 0.15, s.y * 0.72 - h),
			Vector2(x + w * 0.1, s.y * 0.72 - h * 0.7),
			Vector2(x + w * 0.5, s.y * 0.72),
		]), PackedColorArray([shade]))

	# земля
	draw_rect(Rect2(0, s.y * 0.72, s.x, s.y * 0.28), floor_color)
	draw_line(Vector2(0, s.y * 0.72), Vector2(s.x, s.y * 0.72), Color(accent.r, accent.g, accent.b, 0.35), 1.5)

	# силуэты пропов
	var count := mini(props.size(), 6)
	for i in count:
		var x := s.x * (0.08 + 0.84 * float(i) / maxf(1.0, float(count - 1)))
		var h := rng.randf_range(10.0, 26.0)
		var col := Color(0.03, 0.03, 0.05, 0.9)
		if str(props[i]) == "tree":
			draw_line(Vector2(x, s.y * 0.72), Vector2(x, s.y * 0.72 - h), col, 3.0)
			draw_circle(Vector2(x, s.y * 0.72 - h), h * 0.34, col)
		elif str(props[i]) == "crystal":
			draw_polygon(PackedVector2Array([
				Vector2(x, s.y * 0.72 - h), Vector2(x + 5, s.y * 0.72 - h * 0.5),
				Vector2(x + 3, s.y * 0.72), Vector2(x - 3, s.y * 0.72),
				Vector2(x - 5, s.y * 0.72 - h * 0.5),
			]), PackedColorArray([Color(accent.r, accent.g, accent.b, 0.75)]))
		else:
			draw_rect(Rect2(x - 4, s.y * 0.72 - h * 0.5, 8, h * 0.5), col)

	# виньетка
	draw_rect(Rect2(0, 0, s.x, s.y), Color(0, 0, 0, 0.12))
	draw_rect(Rect2(0, 0, s.x, s.y), Color(accent.r, accent.g, accent.b, 0.28), false, 1.0)

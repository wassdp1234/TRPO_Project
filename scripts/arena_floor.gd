extends Node2D
## Процедурный пол арены: сетка, пятна, границы и центральный орнамент.

var arena_size := Vector2(2400, 1600)
var palette: Dictionary = {}
var patches: Array[Dictionary] = []
var motes: Array[Vector3] = []


func setup(size: Vector2, palette_in: Dictionary, seed_value: int) -> void:
	arena_size = size
	palette = palette_in
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in 46:
		patches.append({
			"pos": Vector2(rng.randf_range(0.0, arena_size.x), rng.randf_range(0.0, arena_size.y)),
			"radius": rng.randf_range(30.0, 160.0),
			"alpha": rng.randf_range(0.05, 0.14),
			"light": rng.randf() < 0.5,
		})
	for i in 90:
		motes.append(Vector3(rng.randf_range(0.0, arena_size.x), rng.randf_range(0.0, arena_size.y), rng.randf_range(1.0, 2.5)))
	queue_redraw()


func _draw() -> void:
	var floor_color: Color = palette.get("floor", Color(0.2, 0.16, 0.14))
	var alt: Color = palette.get("floor_alt", Color(0.26, 0.2, 0.16))
	var grid: Color = palette.get("grid", Color(0.5, 0.4, 0.3, 0.1))
	var accent: Color = palette.get("accent", Color(1, 0.6, 0.2))
	draw_rect(Rect2(Vector2.ZERO, arena_size), floor_color)

	for patch in patches:
		var c := alt if bool(patch["light"]) else floor_color.darkened(0.35)
		c.a = float(patch["alpha"])
		draw_circle(patch["pos"], float(patch["radius"]), c)

	var step := 160.0
	var x := 0.0
	while x <= arena_size.x:
		draw_line(Vector2(x, 0), Vector2(x, arena_size.y), grid, 1.0)
		x += step
	var y := 0.0
	while y <= arena_size.y:
		draw_line(Vector2(0, y), Vector2(arena_size.x, y), grid, 1.0)
		y += step

	for m in motes:
		draw_circle(Vector2(m.x, m.y), m.z, Color(accent.r, accent.g, accent.b, 0.12))

	var border := accent
	border.a = 0.35
	draw_rect(Rect2(Vector2(8, 8), arena_size - Vector2(16, 16)), border, false, 6.0)
	var inner := accent
	inner.a = 0.12
	draw_rect(Rect2(Vector2(34, 34), arena_size - Vector2(68, 68)), inner, false, 2.0)

	var center := arena_size * 0.5
	var ring := accent
	ring.a = 0.16
	draw_arc(center, 260.0, 0.0, TAU, 96, ring, 2.0)
	draw_arc(center, 300.0, 0.0, TAU, 96, ring, 1.0)
	for i in 8:
		var a := TAU * float(i) / 8.0
		draw_line(center + Vector2.RIGHT.rotated(a) * 260.0, center + Vector2.RIGHT.rotated(a) * 300.0, ring, 2.0)

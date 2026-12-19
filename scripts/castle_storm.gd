extends Control
## Animated overlay for the castle backdrop. Coordinates stay normalized
## so that rain and lightning follow the viewport when it is resized.

const DROP_COUNT := 150
var rng := RandomNumberGenerator.new()
var drops: Array[Vector4] = []
var bolt := PackedVector2Array()
var strike_in := 2.8
var strike_age := 10.0
var ambient_time := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	rng.randomize()
	for i in DROP_COUNT:
		drops.append(Vector4(rng.randf(), rng.randf(), rng.randf_range(0.65, 1.65), rng.randf_range(0.009, 0.03)))

func _process(delta: float) -> void:
	ambient_time += delta
	for i in drops.size():
		var drop := drops[i]
		drop.x = fposmod(drop.x - delta * 0.16 * drop.z, 1.08)
		drop.y = fposmod(drop.y + delta * 0.78 * drop.z, 1.05)
		drops[i] = drop
	strike_in -= delta
	strike_age += delta
	if strike_in <= 0.0:
		_start_strike()
	queue_redraw()

func _start_strike() -> void:
	strike_in = rng.randf_range(5.5, 9.0)
	strike_age = 0.0
	bolt.clear()
	var point := Vector2(rng.randf_range(0.54, 0.80), 0.0)
	bolt.append(point)
	for i in 8:
		point += Vector2(rng.randf_range(-0.045, 0.045), rng.randf_range(0.045, 0.075))
		bolt.append(point)

func _draw() -> void:
	if size.x <= 0 or size.y <= 0:
		return
	# Broad, translucent banks of drifting fog.
	for i in 4:
		var offset := sin(ambient_time * 0.13 + i * 1.8) * size.x * 0.12
		var fog_center := Vector2(size.x * (0.25 + float(i) * 0.22) + offset, size.y * (0.84 + 0.025 * i))
		for band in 4:
			var width := size.x * (0.31 + band * 0.06)
			var height := size.y * (0.035 + band * 0.012)
			draw_set_transform(fog_center, 0.0, Vector2(width, height))
			draw_circle(Vector2.ZERO, 1.0, Color(0.53, 0.56, 0.68, 0.014), true, -1.0, true)
	draw_set_transform(Vector2.ZERO)
	if strike_age < 0.6:
		var flash := exp(-strike_age * 8.0) * 0.18
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.75, 0.79, 1.0, flash))
		if strike_age < 0.38:
			var points := PackedVector2Array()
			for point in bolt:
				points.append(point * size)
			if points.size() > 1:
				var intensity := 1.0 - strike_age / 0.38
				draw_polyline(points, Color(0.68, 0.74, 1.0, intensity * 0.28), 10.0, true)
				draw_polyline(points, Color(0.9, 0.93, 1.0, intensity * 0.95), 2.8, true)
				var fork_start := points[2]
				var branch := PackedVector2Array([fork_start, fork_start + Vector2(-size.x * 0.03, size.y * 0.04), fork_start + Vector2(-size.x * 0.055, size.y * 0.10)])
				draw_polyline(branch, Color(0.8, 0.85, 1.0, intensity * 0.6), 1.0, true)
	for drop in drops:
		var p := Vector2(drop.x * size.x, drop.y * size.y)
		var tail := Vector2(size.x * 0.007 * drop.z, -size.y * drop.w)
		draw_line(p, p + tail, Color(0.68, 0.73, 0.85, 0.12 + drop.z * 0.065), maxf(0.6, drop.z * 0.7), true)

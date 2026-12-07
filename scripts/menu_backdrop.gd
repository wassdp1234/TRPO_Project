extends Control
## Живой фон меню: силуэт башни, пепел и холодное свечение.

var embers: Array[Dictionary] = []
var t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8128
	for i in 70:
		embers.append({
			"x": rng.randf(),
			"y": rng.randf(),
			"speed": rng.randf_range(0.008, 0.045),
			"size": rng.randf_range(0.8, 2.8),
			"alpha": rng.randf_range(0.15, 0.6),
			"drift": rng.randf_range(-0.01, 0.01),
		})


func _process(delta: float) -> void:
	t += delta
	for e in embers:
		e["y"] = float(e["y"]) - float(e["speed"]) * delta
		e["x"] = float(e["x"]) + sin(t * 0.4 + float(e["y"]) * 12.0) * 0.0006 + float(e["drift"]) * delta
		if float(e["y"]) < -0.02:
			e["y"] = 1.02
			e["x"] = randf()
	queue_redraw()


func _draw() -> void:
	var s := size
	if s.x <= 1.0 or s.y <= 1.0:
		return
	var cx := s.x * 0.5
	# свечение за башней
	draw_circle(Vector2(cx, s.y * 0.58), s.y * 0.5, Color(0.95, 0.45, 0.18, 0.055))
	draw_circle(Vector2(cx, s.y * 0.66), s.y * 0.28, Color(0.55, 0.3, 0.7, 0.06))
	# дальние скалы
	var far := Color(0.05, 0.04, 0.08, 0.85)
	draw_polygon(PackedVector2Array([
		Vector2(0, s.y * 0.78), Vector2(s.x * 0.16, s.y * 0.6), Vector2(s.x * 0.28, s.y * 0.7),
		Vector2(s.x * 0.36, s.y * 0.64), Vector2(s.x * 0.5, s.y * 0.76), Vector2(s.x * 0.64, s.y * 0.66),
		Vector2(s.x * 0.78, s.y * 0.74), Vector2(s.x * 0.9, s.y * 0.62), Vector2(s.x, s.y * 0.78),
		Vector2(s.x, s.y), Vector2(0, s.y),
	]), PackedColorArray([far]))
	# башня
	var tower := Color(0.035, 0.028, 0.055, 0.98)
	var base_y := s.y * 0.9
	var top_y := s.y * 0.2
	var w := s.x * 0.075
	draw_polygon(PackedVector2Array([
		Vector2(cx - w * 1.1, base_y), Vector2(cx - w * 0.55, s.y * 0.4),
		Vector2(cx - w * 0.4, top_y), Vector2(cx, top_y - s.y * 0.06),
		Vector2(cx + w * 0.32, top_y + s.y * 0.01), Vector2(cx + w * 0.55, s.y * 0.43),
		Vector2(cx + w * 1.15, base_y),
	]), PackedColorArray([tower]))
	# обломанные шпили
	draw_polygon(PackedVector2Array([
		Vector2(cx - w * 0.4, top_y + s.y * 0.01), Vector2(cx - w * 1.5, s.y * 0.5),
		Vector2(cx - w * 1.15, s.y * 0.56), Vector2(cx - w * 0.3, s.y * 0.4),
	]), PackedColorArray([tower]))
	draw_polygon(PackedVector2Array([
		Vector2(cx + w * 0.32, top_y + s.y * 0.012), Vector2(cx + w * 1.7, s.y * 0.46),
		Vector2(cx + w * 1.3, s.y * 0.54), Vector2(cx + w * 0.25, s.y * 0.39),
	]), PackedColorArray([tower]))
	# огни
	var pulse := 0.6 + 0.4 * sin(t * 1.6)
	for i in 7:
		var fx := cx + sin(i * 2.3) * w * 0.45
		var fy := s.y * 0.34 + i * s.y * 0.07
		draw_circle(Vector2(fx, fy), 1.8 + pulse * 0.8, Color(1.0, 0.62, 0.28, 0.6))
	# пепел
	for e in embers:
		var px := float(e["x"]) * s.x
		var py := float(e["y"]) * s.y
		draw_circle(Vector2(px, py), float(e["size"]), Color(1.0, 0.72, 0.42, float(e["alpha"]) * 0.8))

extends Node2D
## Кратковременная рунная печать под боссом в момент начала атаки.
## Урон не наносит — визуально показывает, что Хранитель «читает» заклинание.

var radius := 130.0
var color := Color(1.0, 0.6, 0.3)
var duration := 0.4
var style := "ring"
var spikes := 8
var t := 0.0


func _ready() -> void:
	add_to_group("cast_sigils")
	z_index = 1


func setup(pos: Vector2, radius_value: float, color_value: Color, duration_value: float = 0.4, style_value: String = "ring", spikes_value: int = 8) -> void:
	global_position = pos
	radius = maxf(20.0, radius_value)
	color = color_value
	duration = maxf(0.05, duration_value)
	style = style_value
	spikes = maxi(1, spikes_value)
	t = 0.0
	queue_redraw()


func _process(delta: float) -> void:
	t += delta
	queue_redraw()
	if t >= duration:
		queue_free()


func _draw() -> void:
	var k := clampf(t / maxf(0.01, duration), 0.0, 1.0)
	var alpha := 1.0 - k
	var eased := 1.0 - pow(1.0 - k, 2.0)
	var r := radius * (0.55 + 0.45 * eased)
	var base := Color(color.r, color.g, color.b, 0.55 * alpha)
	var white := Color(1.0, 0.92, 0.82, 0.35 * alpha)
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 56, base, 2.5 * alpha + 1.0, true)
	draw_arc(Vector2.ZERO, r * 0.72, 0.0, TAU, 44, white, 1.8, true)
	match style:
		"spiral":
			for i in 3:
				var a0 := t * 4.0 * (1.0 if i % 2 == 0 else -1.0) + TAU * float(i) / 3.0
				draw_arc(Vector2.ZERO, r * (0.86 - float(i) * 0.12), a0, a0 + 1.9, 18, Color(color.r, color.g, color.b, (0.7 - 0.15 * float(i)) * alpha), 3.0, true)
		"cross":
			for i in 4:
				var d := Vector2.RIGHT.rotated(TAU * float(i) / 4.0 + PI * 0.25)
				draw_line(d * r * 0.25, d * r * 1.18, Color(color.r, color.g, color.b, 0.65 * alpha), 3.5, true)
				draw_line(d * r * 1.05, d * r * 1.22, Color(1.0, 0.92, 0.82, 0.7 * alpha), 2.0, true)
			for i in 4:
				var d2 := Vector2.RIGHT.rotated(TAU * float(i) / 4.0)
				draw_line(d2 * r * 0.55, d2 * r * 0.95, white, 2.0, true)
		"summon":
			var pts := PackedVector2Array()
			for i in spikes * 2:
				var ang := -PI * 0.5 + TAU * float(i) / float(spikes * 2)
				var rr := r * (0.55 if i % 2 == 0 else 0.26)
				pts.append(Vector2(cos(ang), sin(ang)) * rr)
			pts.append(pts[0])
			draw_polyline(pts, Color(color.r, color.g, color.b, 0.75 * alpha), 2.6, true)
			draw_arc(Vector2.ZERO, r * 0.14, 0.0, TAU, 16, white, 2.0, true)
		_:
			for i in spikes:
				var ang2 := TAU * float(i) / float(spikes) + t * 1.2
				var d3 := Vector2(cos(ang2), sin(ang2))
				draw_line(d3 * r * 0.82, d3 * r * 1.08, Color(color.r, color.g, color.b, 0.6 * alpha), 3.0, true)
				draw_circle(d3 * r * 0.8, 2.6, Color(1.0, 0.92, 0.82, 0.7 * alpha))

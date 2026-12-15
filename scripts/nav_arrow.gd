extends Control
## Указатель направления к цели, когда она за пределами экрана.

var angle := 0.0
var label := "ЦЕЛЬ"
var distance := 0.0
var color := Color(1.0, 0.84, 0.42)


func _ready() -> void:
	size = Vector2(150, 150)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var c := size * 0.5
	draw_set_transform(c, angle, Vector2.ONE)
	var arrow := PackedVector2Array([
		Vector2(34, 0), Vector2(-8, -16), Vector2(-1, 0), Vector2(-8, 16), Vector2(34, 0),
	])
	draw_colored_polygon(PackedVector2Array([Vector2(34, 0), Vector2(-8, -16), Vector2(-1, 0), Vector2(-8, 16)]), color)
	draw_polyline(arrow, Color(0.08, 0.05, 0.03, 0.9), 2.5, true)
	draw_set_transform(c, 0.0, Vector2.ONE)

	var font := ThemeDB.fallback_font
	var text := "%d м" % int(round(distance))
	var shadow := Color(0, 0, 0, 0.8)
	draw_string(font, Vector2(-74, -50) + Vector2(1, 1), label, HORIZONTAL_ALIGNMENT_CENTER, 150, 12, shadow)
	draw_string(font, Vector2(-74, -50), label, HORIZONTAL_ALIGNMENT_CENTER, 150, 12, color)
	draw_string(font, Vector2(-74, 66) + Vector2(1, 1), text, HORIZONTAL_ALIGNMENT_CENTER, 150, 12, shadow)
	draw_string(font, Vector2(-74, 66), text, HORIZONTAL_ALIGNMENT_CENTER, 150, 12, Color(1, 1, 1, 0.88))

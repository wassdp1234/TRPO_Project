extends Node2D
## Полоска здоровья каравана (рисуется в мировых координатах).

var radius := 30.0


func _draw() -> void:
	var parent := get_parent()
	if parent == null or not ("hp" in parent) or not ("max_hp" in parent):
		return
	var ratio := clampf(float(parent.hp) / maxf(1.0, float(parent.max_hp)), 0.0, 1.0)
	var w := 76.0
	var y := -radius - 26.0
	draw_rect(Rect2(-w * 0.5 - 1.0, y - 1.0, w + 2.0, 8.0), Color(0.08, 0.06, 0.05, 0.9))
	draw_rect(Rect2(-w * 0.5, y, w, 6.0), Color(0.04, 0.03, 0.04, 0.85))
	var fill := Color(0.95, 0.72, 0.3).lerp(Color(0.9, 0.28, 0.2), 1.0 - ratio)
	draw_rect(Rect2(-w * 0.5, y, w * ratio, 6.0), fill)
	draw_rect(Rect2(-w * 0.5, y, w, 6.0), Color(0.85, 0.66, 0.32, 0.5), false, 1.0)

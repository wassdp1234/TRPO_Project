extends Node2D
## Полоска здоровья над врагом (рисуется в мировых координатах).

var radius := 15.0
var elite := false


func _draw() -> void:
	var parent := get_parent()
	if parent == null or not ("hp" in parent) or not ("max_hp" in parent):
		return
	var ratio := clampf(float(parent.hp) / maxf(1.0, float(parent.max_hp)), 0.0, 1.0)
	var w := 42.0 if elite else 30.0
	var y := -radius - 20.0
	draw_rect(Rect2(-w * 0.5, y, w, 5.0), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(-w * 0.5 + 1.0, y + 1.0, (w - 2.0) * ratio, 3.0), Color(0.9, 0.28, 0.24))
	if elite:
		draw_arc(Vector2.ZERO, radius + 8.0, 0.0, TAU, 32, Color(0.7, 0.45, 1.0, 0.45), 2.0)
		draw_arc(Vector2.ZERO, radius + 8.0, -PI * 0.5, -PI * 0.5 + TAU * ratio, 32, Color(0.9, 0.75, 1.0, 0.7), 2.0)

extends Node2D
# Separate canvas items let Godot cull distant stretches of paving.
var tiles: Array[Dictionary] = []

func _draw() -> void:
	for tile in tiles:
		var points: PackedVector2Array=tile.points
		var shadow := PackedVector2Array()
		for p in points:
			shadow.append(p+Vector2(1.5,3.0))
		draw_colored_polygon(shadow,Color("44414e"))
		draw_colored_polygon(points,tile.color)
		draw_polyline(PackedVector2Array([points[7],points[0],points[1],points[2]]),tile.color.lightened(.12),1.2,true)

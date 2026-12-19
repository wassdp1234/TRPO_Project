extends Control
## Мини-карта маршрута: долина, POI, святилища, лагерь, врата Хранителя,
## прямоугольник обзора камеры и стрелка героя. Рисуется процедурно в HUD.

const POI_COLORS := {
	"obelisk": Color(1.0, 0.82, 0.42),
	"chest": Color(0.96, 0.64, 0.32),
	"spring": Color(0.4, 0.85, 1.0),
	"camp": Color(0.86, 0.72, 0.55),
	"altar": Color(1.0, 0.36, 0.42),
	"fork": Color(0.5, 0.85, 0.55),
	"event": Color(0.86, 0.6, 1.0),
	"shrine": Color(0.78, 0.56, 1.0),
}

var game: Node
var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	set_process(true)


func setup(game_ref: Node) -> void:
	game = game_ref
	_t = 0.0
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	if is_visible_in_tree():
		queue_redraw()


func _to_map(p: Vector2, min_p: Vector2, sc: float, offs: Vector2) -> Vector2:
	return offs + (p - min_p) * sc


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 20.0 or h < 20.0:
		return
	# Фон-панель в стиле HUD.
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.055, 0.045, 0.078, 0.9), true)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.29, 0.25, 0.36, 0.95), false, 1.5)
	draw_rect(Rect2(Vector2(3, 3), size - Vector2(6, 6)), Color(0.36, 0.31, 0.46, 0.22), false, 1.0)
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(8, 14), "КАРТА МАРШРУТА", HORIZONTAL_ALIGNMENT_LEFT, w - 16, 10, Color(0.86, 0.8, 0.68, 0.82))
	if game == null or not is_instance_valid(game):
		return
	var route_v: Variant = game.get("route")
	if not (route_v is PackedVector2Array) or (route_v as PackedVector2Array).size() < 2:
		return
	var route: PackedVector2Array = route_v

	# Мировые границы по маршруту с запасом под долину и поляны.
	var min_p: Vector2 = route[0]
	var max_p: Vector2 = route[0]
	for p in route:
		min_p.x = minf(min_p.x, p.x)
		min_p.y = minf(min_p.y, p.y)
		max_p.x = maxf(max_p.x, p.x)
		max_p.y = maxf(max_p.y, p.y)
	var world_span := max_p - min_p
	var pad_w := maxf(float(game.get("corridor_half")), 420.0) + 160.0
	min_p -= Vector2(pad_w, pad_w)
	max_p += Vector2(pad_w, pad_w)
	world_span = max_p - min_p
	var area := Rect2(Vector2(8, 20), Vector2(maxf(10.0, w - 16.0), maxf(10.0, h - 28.0)))
	var sc := minf(area.size.x / maxf(1.0, world_span.x), area.size.y / maxf(1.0, world_span.y))
	var offs := area.position + (area.size - world_span * sc) * 0.5

	# Долина: широкая полупрозрачная лента вдоль маршрута + осевая линия.
	var mapped := PackedVector2Array()
	for p in route:
		mapped.append(_to_map(p, min_p, sc, offs))
	var corridor_world := float(game.get("corridor_half")) * 2.0 * sc
	var valley_col := Color(0.21, 0.17, 0.29, 0.95)
	draw_polyline(mapped, valley_col, maxf(5.0, corridor_world), true)
	draw_polyline(mapped, Color(0.62, 0.48, 0.34, 0.55), 1.6, true)
	# Пунктир по маршруту (редкие штрихи).
	for i in range(0, mapped.size() - 1):
		var a: Vector2 = mapped[i]
		var b: Vector2 = mapped[i + 1]
		for j in 2:
			var t0 := 0.2 + float(j) * 0.5
			var t1 := t0 + 0.16
			draw_line(a.lerp(b, t0), a.lerp(b, t1), Color(0.82, 0.68, 0.46, 0.35), 1.4, true)

	# Святилища Клятвоносцев (из плана локации).
	var plan_v: Variant = game.get("plan")
	if plan_v is Array:
		for entry in plan_v:
			if entry is Dictionary and str(entry.get("kind", "")) == "shrine" and entry.has("pos"):
				var sp := _to_map(entry["pos"], min_p, sc, offs)
				_draw_diamond(sp, 3.2, POI_COLORS["shrine"])

	# Лагерь с костром и лавкой.
	var camp_v: Variant = game.get("camp_point")
	if camp_v is Vector2 and camp_v != Vector2.ZERO:
		var cp := _to_map(camp_v, min_p, sc, offs)
		draw_circle(cp, 4.2, Color(0.06, 0.05, 0.08, 0.9))
		draw_circle(cp, 2.6, Color(1.0, 0.66, 0.32))

	# Места интереса.
	for node in get_tree().get_nodes_in_group("pois"):
		if not is_instance_valid(node):
			continue
		var kind := str(node.get("kind"))
		if not POI_COLORS.has(kind):
			continue
		var p: Vector2 = node.global_position
		if p == Vector2.ZERO:
			continue
		var mp := _to_map(p, min_p, sc, offs)
		var col: Color = POI_COLORS[kind]
		if kind == "event":
			var ev_cfg: Dictionary = DB.story_event(GameState.event_id)
			col = ev_cfg.get("color", col)
		var used := bool(node.get("used"))
		if used:
			col = Color(0.42, 0.4, 0.46, 0.6)
		draw_circle(mp, 3.4, Color(0.04, 0.035, 0.06, 0.92))
		draw_circle(mp, 2.2, col)

	# Врата и арена Хранителя.
	var boss_v: Variant = game.get("boss_point")
	if boss_v is Vector2:
		var bp := _to_map(boss_v, min_p, sc, offs)
		var arena_r := float(game.get("arena_radius")) * sc
		var pulse := 0.5 + 0.5 * sin(_t * 3.2)
		draw_arc(bp, maxf(4.0, arena_r), 0.0, TAU, 28, Color(1.0, 0.62, 0.28, 0.28 + 0.25 * pulse), 1.6, true)
		var finished := bool(game.get("boss_finished"))
		var gate_col := Color(0.45, 0.42, 0.48, 0.6) if finished else Color(1.0, 0.7, 0.32)
		_draw_diamond(bp, 4.6 + pulse * 0.8, gate_col)
		draw_circle(bp, 1.6, Color(1.0, 0.95, 0.82, 0.9))

	# Прямоугольник обзора камеры и стрелка героя.
	var hero_v: Variant = game.get("player")
	if hero_v != null and is_instance_valid(hero_v) and "global_position" in hero_v:
		var cam_center: Vector2 = hero_v.global_position
		var cam_zoom := 1.0
		if "camera" in hero_v and hero_v.camera != null:
			cam_center = hero_v.camera.get_screen_center_position()
			cam_zoom = maxf(0.3, float(hero_v.camera.zoom.x))
		var viewport_size := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(1280, 720)
		var view_world := viewport_size / cam_zoom
		var view_size := view_world * sc
		var view_center := _to_map(cam_center, min_p, sc, offs)
		var view_rect := Rect2(view_center - view_size * 0.5, view_size)
		draw_rect(view_rect, Color(1.0, 0.96, 0.86, 0.07), true)
		draw_rect(view_rect, Color(1.0, 0.96, 0.86, 0.24), false, 1.0)
		var pp := _to_map(hero_v.global_position, min_p, sc, offs)
		var facing: Vector2 = hero_v.aim_dir if ("aim_dir" in hero_v and hero_v.aim_dir.length() > 0.1) else Vector2.RIGHT
		if "velocity" in hero_v and hero_v.velocity.length() > 12.0:
			facing = hero_v.velocity.normalized()
		var col_player := Color(1.0, 0.94, 0.74)
		if "perfect_t" in hero_v and float(hero_v.get("perfect_t")) > 0.0:
			col_player = Color(1.0, 0.84, 0.36)
		draw_circle(pp, 5.4, Color(0.05, 0.04, 0.07, 0.85))
		var tri := PackedVector2Array([
			pp + facing * 5.8,
			pp + facing.rotated(2.45) * 4.4,
			pp + facing.rotated(-2.45) * 4.4,
		])
		draw_colored_polygon(tri, col_player)
		draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), Color(0.08, 0.06, 0.05, 0.85), 1.2, true)


func _draw_diamond(pos: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array([
		pos + Vector2(0, -r), pos + Vector2(r, 0), pos + Vector2(0, r), pos + Vector2(-r, 0),
	])
	draw_colored_polygon(pts, col)
	draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(0.07, 0.05, 0.08, 0.9), 1.2, true)

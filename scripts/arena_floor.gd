extends Node2D
## Процедурный пол локации: дикая местность, широкая долина-маршрут с полянами
## у мест интереса, площадка появления и арена Хранителя в конце пути.

var world_size := Vector2(10000, 3800)
var palette: Dictionary = {}
var route := PackedVector2Array()
var corridor_half := 560.0
var arena_radius := 540.0
var clearings: Array = []
var route_cum := PackedFloat32Array()
var route_length := 0.0
var patches: Array[Dictionary] = []
var motes: Array[Vector3] = []

## Шейдер поверхности земли: органичный шум, пятна и тонкие трещины поверх долины.
const TERRAIN_SHADER := """
shader_type canvas_item;
uniform vec2 world_size = vec2(10000.0, 3800.0);
uniform float strength : hint_range(0.0, 0.4) = 0.2;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p = p * 2.03 + 11.7;
		a *= 0.5;
	}
	return v;
}
void fragment() {
	vec2 wp = UV * world_size;
	float n1 = fbm(wp * 0.0045);
	float n2 = fbm(wp * 0.018 + 7.0);
	float n3 = fbm(wp * 0.075 + 31.0);
	float shade = (n1 - 0.5) * 1.1 + (n2 - 0.5) * 0.7 + (n3 - 0.5) * 0.35;
	vec3 col = mix(vec3(0.03, 0.02, 0.025), vec3(1.0, 0.95, 0.86), smoothstep(-0.05, 0.25, shade));
	float crack = abs(n2 - 0.5);
	float crack_line = smoothstep(0.012, 0.0, crack) * smoothstep(0.45, 0.7, n1);
	col = mix(col, vec3(0.02, 0.015, 0.02), crack_line * 0.8);
	float alpha = abs(shade) * strength + crack_line * 0.16;
	COLOR = vec4(col, clamp(alpha, 0.0, 0.4));
}
"""


func setup(
		size: Vector2,
		palette_in: Dictionary,
		seed_value: int,
		route_in: PackedVector2Array = PackedVector2Array(),
		corridor_in: float = 560.0,
		arena_in: float = 540.0,
		clearings_in: Array = []) -> void:
	world_size = size
	palette = palette_in
	route = route_in
	corridor_half = corridor_in
	arena_radius = arena_in
	clearings = clearings_in
	_prepare_route()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in 110:
		patches.append({
			"pos": Vector2(rng.randf_range(0.0, world_size.x), rng.randf_range(0.0, world_size.y)),
			"radius": rng.randf_range(50.0, 260.0),
			"alpha": rng.randf_range(0.04, 0.11),
			"light": rng.randf() < 0.5,
		})
	for i in 240:
		motes.append(Vector3(rng.randf_range(0.0, world_size.x), rng.randf_range(0.0, world_size.y), rng.randf_range(1.0, 2.6)))
	_ensure_terrain_overlay()
	queue_redraw()


func _ensure_terrain_overlay() -> void:
	if has_node("TerrainOverlay"):
		return
	var rect := ColorRect.new()
	rect.name = "TerrainOverlay"
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.position = Vector2.ZERO
	rect.size = world_size
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = TERRAIN_SHADER
	mat.shader = sh
	mat.set_shader_parameter("world_size", world_size)
	rect.material = mat
	add_child(rect)


func _prepare_route() -> void:
	route_cum = PackedFloat32Array()
	route_length = 0.0
	if route.is_empty():
		return
	route_cum.append(0.0)
	for i in range(1, route.size()):
		route_length += route[i - 1].distance_to(route[i])
		route_cum.append(route_length)


func _route_point_at(s: float) -> Vector2:
	if route.is_empty():
		return Vector2.ZERO
	if route.size() == 1 or s <= 0.0:
		return route[0]
	if s >= route_length:
		return route[route.size() - 1]
	for i in range(1, route.size()):
		if s <= route_cum[i]:
			var seg := route_cum[i] - route_cum[i - 1]
			var t := (s - route_cum[i - 1]) / maxf(0.001, seg)
			return route[i - 1].lerp(route[i], t)
	return route[route.size() - 1]


func _draw() -> void:
	var floor_color: Color = palette.get("floor", Color(0.2, 0.16, 0.14))
	var alt: Color = palette.get("floor_alt", Color(0.26, 0.2, 0.16))
	var grid: Color = palette.get("grid", Color(0.5, 0.4, 0.3, 0.1))
	var accent: Color = palette.get("accent", Color(1, 0.6, 0.2))
	var wild := floor_color.darkened(0.5)
	draw_rect(Rect2(Vector2.ZERO, world_size), wild)

	for patch in patches:
		var c := alt.darkened(0.25) if bool(patch["light"]) else wild.darkened(0.4)
		c.a = float(patch["alpha"])
		draw_circle(patch["pos"], float(patch["radius"]), c)

	var step := 220.0
	var x := 0.0
	while x <= world_size.x:
		draw_line(Vector2(x, 0), Vector2(x, world_size.y), grid, 1.0)
		x += step
	var y := 0.0
	while y <= world_size.y:
		draw_line(Vector2(0, y), Vector2(world_size.x, y), grid, 1.0)
		y += step

	for m in motes:
		draw_circle(Vector2(m.x, m.y), m.z, Color(accent.r, accent.g, accent.b, 0.12))

	if route.size() >= 2:
		_draw_valley(floor_color, alt, accent)
		_draw_arena(floor_color, alt, accent)
		_draw_spawn(alt, accent)

	var border := accent
	border.a = 0.3
	draw_rect(Rect2(Vector2(8, 8), world_size - Vector2(16, 16)), border, false, 6.0)
	var inner := accent
	inner.a = 0.1
	draw_rect(Rect2(Vector2(34, 34), world_size - Vector2(68, 68)), inner, false, 2.0)


func _stroke_route(color: Color, width: float) -> void:
	if route.size() < 2:
		return
	draw_polyline(route, color, width, true)
	var r := width * 0.5
	for p in route:
		draw_circle(p, r, color)


func _draw_valley(floor_color: Color, alt: Color, accent: Color) -> void:
	# Слои непрозрачные: стыки дороги и поляны сливаются в единую область.
	var wild := floor_color.darkened(0.5)
	var rim := wild.lerp(accent, 0.09)
	var edge := wild.lerp(accent, 0.34)
	var road_fill := floor_color.lightened(0.06)
	var lane := road_fill.lerp(alt, 0.2)
	var inner := road_fill.lightened(0.035)

	_stroke_route(rim, corridor_half * 2.0 + 70.0)
	for c in clearings:
		draw_circle(c["pos"], float(c["radius"]) + 35.0, rim)

	_stroke_route(edge, corridor_half * 2.0 + 12.0)
	for c in clearings:
		draw_circle(c["pos"], float(c["radius"]) + 6.0, edge)

	_stroke_route(road_fill, corridor_half * 2.0)
	for c in clearings:
		draw_circle(c["pos"], float(c["radius"]), road_fill)

	_stroke_route(lane, corridor_half * 1.28)
	for c in clearings:
		draw_circle(c["pos"], float(c["radius"]) * 0.6, lane)

	_stroke_route(inner, corridor_half * 0.62)
	for c in clearings:
		draw_circle(c["pos"], float(c["radius"]) * 0.3, inner)

	# Пунктир по оси маршрута — помогает не потерять дорогу.
	var dash_color := accent
	dash_color.a = 0.26
	var dash_len := 38.0
	var gap := 66.0
	var d := 100.0
	while d + dash_len < route_length - arena_radius * 0.7:
		draw_line(_route_point_at(d), _route_point_at(d + dash_len), dash_color, 4.0, true)
		d += dash_len + gap

	# Стрелки-указатели направления.
	var arrow_color := accent
	arrow_color.a = 0.32
	var s := 380.0
	while s < route_length - arena_radius:
		var p := _route_point_at(s)
		var dir := (_route_point_at(s + 12.0) - p).normalized()
		if dir.length() > 0.1:
			var n := Vector2(-dir.y, dir.x)
			draw_polyline(PackedVector2Array([
				p - dir * 13.0 + n * 12.0,
				p + dir * 11.0,
				p - dir * 13.0 - n * 12.0,
			]), arrow_color, 4.5, true)
		s += 760.0


func _draw_arena(floor_color: Color, alt: Color, accent: Color) -> void:
	var c := route[route.size() - 1]
	var outer := floor_color.lightened(0.07)
	draw_circle(c, arena_radius, outer)
	var inner_disc := outer.lerp(alt, 0.4)
	draw_circle(c, arena_radius * 0.62, inner_disc)

	var ring := accent
	ring.a = 0.55
	draw_arc(c, arena_radius, 0.0, TAU, 128, ring, 6.0)
	ring.a = 0.2
	draw_arc(c, arena_radius - 48.0, 0.0, TAU, 128, ring, 2.0)
	draw_arc(c, 160.0, 0.0, TAU, 64, ring, 2.0)
	ring.a = 0.14
	for i in 12:
		var a := TAU * float(i) / 12.0
		var dir := Vector2.RIGHT.rotated(a)
		draw_line(c + dir * 160.0, c + dir * (arena_radius - 48.0), ring, 2.0, true)
	ring.a = 0.4
	draw_arc(c, 48.0, 0.0, TAU, 32, ring, 2.0)
	draw_arc(c, 14.0, 0.0, TAU, 16, ring, 2.0)


func _draw_spawn(alt: Color, accent: Color) -> void:
	var p := route[0]
	draw_circle(p, 116.0, alt.lightened(0.05))
	draw_circle(p, 90.0, alt.lerp(accent, 0.14))
	var ring := accent
	ring.a = 0.6
	draw_arc(p, 116.0, 0.0, TAU, 72, ring, 4.0)
	ring.a = 0.26
	draw_arc(p, 80.0, 0.0, TAU, 48, ring, 2.0)
	for i in 4:
		var a := TAU * float(i) / 4.0 + PI * 0.25
		var dir := Vector2.RIGHT.rotated(a)
		draw_line(p + dir * 32.0, p + dir * 74.0, ring, 3.0, true)
	ring.a = 0.45
	draw_circle(p, 13.0, ring)

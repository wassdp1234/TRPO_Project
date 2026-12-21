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
var grave_tiles: Array[Dictionary] = []

## Шейдер поверхности земли: органичный шум, пятна и тонкие трещины поверх долины.
const TERRAIN_SHADER := """
shader_type canvas_item;
uniform vec2 world_size = vec2(10000.0, 3800.0);
uniform float strength : hint_range(0.0, 0.4) = 0.2;
uniform float crack_strength = 0.16;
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
	float alpha = abs(shade) * strength + crack_line * crack_strength;
	COLOR = vec4(col, clamp(alpha, 0.0, 0.4));
}
"""

const GRAVE_PAPER_SHADER := """
shader_type canvas_item;
uniform vec2 world_size;
uniform sampler2D grain_texture : repeat_enable, filter_linear;
void fragment() {
	vec3 paper = texture(grain_texture, UV * world_size / 210.0).rgb;
	float grain = (paper.r-.5)*.8 + (paper.g-.5)*.2;
	vec3 ink = mix(vec3(.16,.19,.24),vec3(.87,.83,.72),step(0.0,grain));
	COLOR=vec4(ink,abs(grain)*.105);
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
	if bool(palette.get("graveyard",false)):
		_prepare_grave_tiles(rng)
		_build_grave_chunks()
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
	sh.code = GRAVE_PAPER_SHADER if bool(palette.get("graveyard",false)) else TERRAIN_SHADER
	mat.shader = sh
	mat.set_shader_parameter("world_size", world_size)
	if bool(palette.get("graveyard",false)):
		mat.set_shader_parameter("grain_texture",preload("res://art/paper_fibers.png"))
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
	if bool(palette.get("graveyard",false)):
		_draw_graveyard()
		return
	var floor_color: Color = palette.get("floor", Color(0.2, 0.16, 0.14))
	var alt: Color = palette.get("floor_alt", Color(0.26, 0.2, 0.16))
	var grid: Color = palette.get("grid", Color(0.5, 0.4, 0.3, 0.1))
	var accent: Color = palette.get("accent", Color(1, 0.6, 0.2))
	if palette.get("tower", false):
		_draw_tower(floor_color, alt, accent)
		return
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


# Stone paving and a woven runner follow the playable route, without colliders.
func _draw_tower(stone: Color, tile: Color, gold: Color) -> void:
	draw_rect(Rect2(Vector2.ZERO, world_size), stone.darkened(0.42))
	if route.size() < 2:
		return
	_stroke_route(stone, corridor_half * 2.0)
	for c in clearings:
		draw_circle(c.pos, c.radius, stone)
	var grout := stone.darkened(0.3)
	for y in range(0, int(world_size.y), 100):
		draw_line(Vector2(0, y), Vector2(world_size.x, y), grout, 3.0)
		for x in range(80 if y % 200 else 0, int(world_size.x), 160):
			draw_line(Vector2(x, y), Vector2(x, y + 100), grout, 3.0)
			draw_line(Vector2(x+3, y+3), Vector2(x+157, y+3), Color(tile, 0.45), 2.0)
	var trim := gold.darkened(0.36)
	_stroke_route(grout, 258.0)
	_stroke_route(trim, 239.0)
	_stroke_route(Color("521f35"), 231.0)
	_stroke_route(trim, 202.0)
	_stroke_route(Color("70293d"), 196.0)
	for d in range(210, int(route_length - arena_radius), 225):
		var mid := _route_point_at(d)
		var along := mid.direction_to(_route_point_at(d + 8))
		var across := along.orthogonal()
		for sign_x in [-1, 1]:
			var foot: Vector2 = mid + across * (sign_x * 86.0)
			draw_polyline(PackedVector2Array([foot-along*16,foot+across*sign_x*7,foot+along*16,foot-across*sign_x*7,foot-along*16]), trim, 2.0, true)
		draw_polyline(PackedVector2Array([mid-along*15+across*23,mid+along*12,mid-along*15-across*23]), Color(gold,0.42),3.0,true)
	_draw_spawn(tile, gold)
	_draw_arena(stone, tile, gold)
	var center := route[route.size()-1]
	for i in 12:
		var angle := TAU*i/12.0
		draw_arc(center, arena_radius-24, angle+0.02, angle+TAU/12-0.02, 16, trim, 6.0, true)
		draw_circle(center+Vector2.RIGHT.rotated(angle)*(arena_radius-24), 6, gold)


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

func _prepare_grave_tiles(rng: RandomNumberGenerator) -> void:
	grave_tiles.clear()
	var s := 100.0
	var row := 0
	while s < route_length - arena_radius*.73:
		var center := _route_point_at(s)
		var tangent := (_route_point_at(s+12.0)-center).normalized()
		var normal := Vector2(-tangent.y,tangent.x)
		for lane in range(-2,3):
			var offset := lane*43.0+(19.0 if row%2 else 0.0)+rng.randf_range(-4.0,4.0)
			var pos := center + normal*offset + tangent*rng.randf_range(-5,5)
			if pos.distance_to(route[0])<110:
				continue
			var w := rng.randf_range(32,43)
			var h := rng.randf_range(26,38)
			var points := PackedVector2Array([
				Vector2(-w*.5+6,-h*.5),Vector2(w*.5-5,-h*.5+1),
				Vector2(w*.5,-h*.5+6),Vector2(w*.5-2,h*.5-4),
				Vector2(w*.5-8,h*.5),Vector2(-w*.5+3,h*.5-1),
				Vector2(-w*.5,h*.5-6),Vector2(-w*.5+1,-h*.5+5)])
			for i in points.size():
				points[i]=pos+tangent*points[i].y+normal*points[i].x
			var tint := Color("666674").lerp(Color("9a9392"),rng.randf_range(.08,.74))
			if rng.randf()<.12:
				tint=tint.lerp(Color("657b68"),.38)
			grave_tiles.append({"points":points,"color":tint})
		s+=36
		row+=1


func _build_grave_chunks() -> void:
	var chunks: Dictionary={}
	for tile in grave_tiles:
		var points: PackedVector2Array=tile.points
		var cell:=Vector2i((points[0]/Vector2(640,640)).floor())
		if not chunks.has(cell):
			var chunk:=preload("res://scripts/graveyard_road_chunk.gd").new()
			chunk.position=Vector2(cell)*640.0
			add_child(chunk)
			chunks[cell]=chunk
		var chunk:Node2D=chunks[cell]
		var local:=PackedVector2Array()
		for point in points:
			local.append(point-chunk.position)
		chunk.tiles.append({"points":local,"color":tile.color})
	for chunk in chunks.values():
		chunk.queue_redraw()


func _draw_graveyard() -> void:
	var ground := Color("394b4b")
	var moss := Color("55716a")
	draw_rect(Rect2(Vector2.ZERO,world_size),Color("293541"))
	_stroke_route(Color("34434a"),corridor_half*2+125)
	_stroke_route(ground,corridor_half*2+35)
	for c in clearings:
		draw_circle(c.pos,c.radius+24,Color("374c4d"))
		draw_circle(c.pos,c.radius,ground)
	# Irregular moss patches soften the wide walkable field.
	for patch in patches:
		var color := moss if bool(patch.light) else Color("313e4b")
		color.a=.19+float(patch.alpha)
		draw_circle(patch.pos,patch.radius*.9,color)
	# Dirt shoulders under a hand-laid slate road.
	_stroke_route(Color("35343e"),305)
	_stroke_route(Color("554f59"),290)
	_stroke_route(Color("5e5a65"),254)
	# A raised circular stone court surrounds the open grave.
	var start := route[0]
	draw_circle(start+Vector2(0,7),136,Color("332d3d"))
	draw_circle(start,134,Color("76727a"))
	draw_circle(start,121,Color("64616b"))
	for i in 16:
		var a:=TAU*i/16.0
		var p1:=start+Vector2.RIGHT.rotated(a)*121
		var p2:=start+Vector2.RIGHT.rotated(a)*134
		draw_line(p1,p2,Color("403d4c"),3.0,true)
	draw_arc(start,118,0,TAU,92,Color("a09591"),1.8,true)
	# Detritus and tiny inset moss seams, stable in world space.
	for m in motes:
		var pos:=Vector2(m.x,m.y)
		if pos.distance_to(start)<85:
			continue
		draw_circle(pos,m.z*1.35,Color(.54,.62,.49,.30))
		draw_line(pos+Vector2(-4,2),pos+Vector2(2,-2),Color(.66,.65,.52,.24),1.8,true)
	var cover_rng := RandomNumberGenerator.new()
	cover_rng.seed=7164
	var cover_distance:=90.0
	while cover_distance<route_length-arena_radius:
		var center:=_route_point_at(cover_distance)
		var normal:=(_route_point_at(cover_distance+10)-center).normalized().orthogonal()
		for side in [-1.0,1.0]:
			var p:Vector2=center+normal*side*cover_rng.randf_range(146,240)
			var color:=Color("62796b")
			color.a=.48
			draw_colored_polygon(PackedVector2Array([p+Vector2(-7,1),p+Vector2(0,-5),p+Vector2(8,-1),p+Vector2(2,4)]),color)
			draw_line(p+Vector2(-2,3),p+Vector2(5,-2),Color(.71,.70,.56,.27),1.1,true)
		cover_distance+=39.0
	var end:=route[route.size()-1]
	draw_circle(end+Vector2(0,10),arena_radius+10,Color("302e40"))
	draw_circle(end,arena_radius,Color("66616d"))
	draw_circle(end,arena_radius-22,Color("4e505f"))
	draw_arc(end,arena_radius-8,0,TAU,128,Color("a59b98"),4,true)
	draw_arc(end,arena_radius*.74,0,TAU,128,Color("77727f"),3,true)
	draw_arc(end,arena_radius*.42,0,TAU,96,Color("8c8085"),3,true)
	for i in 16:
		var a:=TAU*i/16.0
		var d:=Vector2.RIGHT.rotated(a)
		draw_line(end+d*arena_radius*.74,end+d*(arena_radius-24),Color("85808d"),2,true)
	for i in 8:
		var a:=TAU*i/8.0
		var d:=Vector2.RIGHT.rotated(a)
		var n:=d.orthogonal()
		var center:=end+d*arena_radius*.42
		draw_colored_polygon(PackedVector2Array([center+d*17,center+n*9,center-d*17,center-n*9]),Color("b1a08a"))
	draw_arc(end,68,0,TAU,48,Color("ac9b89"),3,true)

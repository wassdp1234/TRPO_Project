extends Node2D
## Контроллер локации: маршрут от точки появления до логова Хранителя,
## наполнение маршрута (отряды, привал, тайники, печати), босс и переходы.

const PLAYER_SCENE := preload("res://scenes/player.tscn")
const ENEMY_SCENE := preload("res://scenes/enemy.tscn")
const CARAVAN_SCENE := preload("res://scenes/caravan.tscn")
const BOSS_SCENE := preload("res://scenes/boss.tscn")
const PROJECTILE_SCENE := preload("res://scenes/projectile.tscn")
const PICKUP_SCENE := preload("res://scenes/pickup.tscn")
const TELEGRAPH_SCENE := preload("res://scenes/telegraph.tscn")
const LINE_TELEGRAPH_SCRIPT := preload("res://scripts/telegraph_line.gd")
const CAST_SIGIL_SCRIPT := preload("res://scripts/cast_sigil.gd")
const BLAST_SCENE := preload("res://scenes/blast.tscn")
const SHOP_SCENE := preload("res://scenes/shop.tscn")
const HUD_SCENE := preload("res://scenes/hud.tscn")
const MELEE_ARC_SCRIPT := preload("res://scripts/melee_arc.gd")
const CAMPFIRE_SCRIPT := preload("res://scripts/campfire.gd")
const POI_SCRIPT := preload("res://scripts/poi.gd")
const CRATE_SCRIPT := preload("res://scripts/crate.gd")
const LIGHT_SCRIPT := preload("res://scripts/light_flicker.gd")
const FOG_SCRIPT := preload("res://scripts/fog_layer.gd")

const DEFAULT_WORLD := Vector2(10000, 3800)
const DEFAULT_CORRIDOR := 560.0
const DEFAULT_ARENA_RADIUS := 540.0
const ENCOUNTER_TRIGGER := 430.0
const GATE_TRIGGER_FRAC := 0.62
const CAMP_CLEARING_RADIUS := 640.0
const SHRINE_CLEARING_RADIUS := 470.0
const PACK_FRACTIONS := [0.07, 0.125, 0.185, 0.25, 0.32, 0.39, 0.55, 0.62, 0.69, 0.75, 0.82, 0.88, 0.94]

var world_size := DEFAULT_WORLD
var arena_size := DEFAULT_WORLD
var location: Dictionary = {}
var player: CharacterBody2D
var hud: CanvasLayer
var shop: Node2D
var campfire: Node2D
var boss: Node2D

var enemies_root: Node2D
var caravans_root: Node2D
var pickups_root: Node2D
var projectiles_root: Node2D
var props_root: Node2D
var fx_root: Node2D
var floor_node: Node2D

## Маршрут локации: ломаная от точки появления до центра арены Хранителя.
var route := PackedVector2Array()
var route_cum := PackedFloat32Array()
var route_length := 0.0
var corridor_half := DEFAULT_CORRIDOR
var arena_radius := DEFAULT_ARENA_RADIUS
var spawn_point := Vector2.ZERO
var boss_point := Vector2.ZERO
var camp_s := 0.0
var camp_point := Vector2.ZERO
## План наполнения маршрута: привал, отряды, святилища Клятвоносцев, лагеря.
var plan: Array[Dictionary] = []
## Поляны (круги) вокруг привала, святилищ и мест интереса — они расширяют
## проходимую долину и рисуются на полу.
var clearings: Array[Dictionary] = []
var poi_defs: Array[Dictionary] = []
var poi_nodes: Array[Node] = []
## Активные волны событий (алтарь риска, тропа битвы): owner_id -> {poi, remaining, kind}.
var wave_events := {}
var gate_hint_cd := 0.0

var caravan_route := PackedVector2Array()
var caravan_cd := 6.0
var active_caravan: Node2D

## Визуальный «сок»: мягкая остановка кадров при ударах и импульс зума камеры.
var freeze_t := 0.0
var hitstop_lock := 0.0
var kick_zoom := 0.0
var glow_tex: GradientTexture2D
var ambient_mod: CanvasModulate

var elapsed := 0.0
var kills := 0
var random_item_drops := 0
var sigils := 0
var goal_done := false
var boss_active := false
var boss_finished := false
var game_over := false
var shake_amount := 0.0
var rng := RandomNumberGenerator.new()

var boss_cfg: Dictionary = {}
## Новые рекорды последнего завершённого боя/забега (для экрана итогов).
var last_record_flags: Array[String] = []
## Время, проведённое в локации (включая бой с Хранителем) — для контрактов.
var loc_time := 0.0
## Погода «Метка охотника»: элитный преследователь и признак его появления.
var hunter_spawned := false
var hunter_node: Node = null
## Разрушаемое окружение для контракта «Разрушитель».
var crates_total := 0
var crates_broken := 0
## Эволюция приёма: была ли уже активна на старте и объявлена ли в этой локации.
var evolution_was_active := false
var evolution_announced_here := false


func _ready() -> void:
	add_to_group("game")
	if not GameState.run_active:
		GameState.start_run("knight")
	# Погода/контракт/реликвии уже разыграны на экране пути — не переигрываем их.
	if not GameState.location_prepared:
		GameState.start_location(GameState.location_index)
	if GameState.run_seed != 0:
		rng.seed = GameState.run_seed + (GameState.location_index + 1) * 7919 + GameState.endless_cycle * 104729
	else:
		rng.randomize()
	location = GameState.get_location()
	evolution_was_active = GameState.has_evolution()
	_build_route()

	enemies_root = $Enemies
	caravans_root = $Caravans
	pickups_root = $Pickups
	projectiles_root = $Projectiles
	props_root = $Props
	fx_root = $FX
	floor_node = $Floor

	_build_glow_texture()
	_setup_lighting()
	_build_level_plan()
	_build_background()
	floor_node.setup(world_size, location.get("palette", {}), hash(str(location.get("id", "loc"))), route, corridor_half, arena_radius, clearings)
	_build_props()
	_spawn_camp()
	_spawn_pois()
	_spawn_crates()
	_spawn_world_loot()
	_spawn_player()
	_setup_caravans()
	_spawn_ash()
	_build_fog_layer()

	hud = HUD_SCENE.instantiate()
	add_child(hud)
	hud.setup(self)
	hud.update_objective(_objective_text(), _objective_ratio())

	Audio.play_music(str(location.get("music", "wastes")), 0.9)
	Audio.play_ambient(str(location.get("music", "wastes")), 1.4)
	var accent: Color = location.get("palette", {}).get("accent", UIKit.ACCENT)
	var wcfg: Dictionary = DB.weather(GameState.weather_id)
	var sub_text := str(location.get("modifier_text", ""))
	if not wcfg.is_empty():
		sub_text += "  ·  Погода: %s" % str(wcfg.get("name", ""))
	hud.banner(str(location.get("name", "ЛОКАЦИЯ")), sub_text, accent)


func _process(delta: float) -> void:
	hitstop_lock = maxf(0.0, hitstop_lock - delta)
	if freeze_t > 0.0:
		freeze_t = maxf(0.0, freeze_t - delta)
	if game_over:
		_update_camera_shake(delta)
		return
	if player == null or not is_instance_valid(player):
		return

	GameState.note_stat("time", delta)
	loc_time += delta
	if not boss_active and not goal_done:
		elapsed += delta
		_update_plan()
		_update_caravan_spawner(delta)
		_update_gate(delta)
		if has_weather("hunter_mark") and not hunter_spawned and elapsed >= 5.0:
			_spawn_hunter()
		hud.update_objective(_objective_text(), _objective_ratio())
	_update_contract()
	_check_evolution()
	_update_camera_shake(delta)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact"):
		return
	if player == null or not is_instance_valid(player):
		return
	var best: Node = null
	var best_dist := INF
	for node in get_tree().get_nodes_in_group("interactables"):
		if not is_instance_valid(node):
			continue
		if node.has_method("can_interact") and not node.can_interact():
			continue
		var d: float = player.global_position.distance_squared_to(node.global_position)
		if d < best_dist:
			best_dist = d
			best = node
	if best != null and best.has_method("interact") and best.interact():
		get_viewport().set_input_as_handled()


## ---------------------------------------------------------------------------
## МАРШРУТ ЛОКАЦИИ
## ---------------------------------------------------------------------------

func _build_route() -> void:
	world_size = location.get("world", DEFAULT_WORLD)
	arena_size = world_size
	corridor_half = float(location.get("corridor", DEFAULT_CORRIDOR))
	arena_radius = float(location.get("arena_radius", DEFAULT_ARENA_RADIUS))
	route = PackedVector2Array()
	var raw: Variant = location.get("route", [])
	if raw is PackedVector2Array or raw is Array:
		for p in raw:
			route.append(Vector2(p))
	if route.size() < 2:
		route = PackedVector2Array([
			Vector2(420, world_size.y * 0.5),
			Vector2(world_size.x - 900, world_size.y * 0.5),
		])
	spawn_point = route[0]
	boss_point = route[route.size() - 1]
	route_cum = PackedFloat32Array()
	route_cum.append(0.0)
	route_length = 0.0
	for i in range(1, route.size()):
		route_length += route[i - 1].distance_to(route[i])
		route_cum.append(route_length)


func route_point_at(s: float) -> Vector2:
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


func route_tangent_at(s: float) -> Vector2:
	if route.size() < 2:
		return Vector2.RIGHT
	var clamped := clampf(s, 0.0, route_length - 0.01)
	for i in range(1, route.size()):
		if clamped <= route_cum[i]:
			return (route[i] - route[i - 1]).normalized()
	return (route[route.size() - 1] - route[route.size() - 2]).normalized()


func route_normal_at(s: float) -> Vector2:
	var tangent := route_tangent_at(s)
	return Vector2(-tangent.y, tangent.x)


## Ближайшая точка маршрута: возвращает s (пройденное расстояние), closest и dist.
func route_project(pos: Vector2) -> Dictionary:
	var best_dist := INF
	var best_point := Vector2.ZERO
	var best_s := 0.0
	if route.is_empty():
		return {"s": 0.0, "closest": pos, "dist": INF}
	best_point = route[0]
	for i in range(1, route.size()):
		var a := route[i - 1]
		var b := route[i]
		var ab := b - a
		var len2 := maxf(0.0001, ab.length_squared())
		var t := clampf((pos - a).dot(ab) / len2, 0.0, 1.0)
		var p := a + ab * t
		var d := pos.distance_squared_to(p)
		if d < best_dist:
			best_dist = d
			best_point = p
			best_s = route_cum[i - 1] + sqrt(len2) * t
	return {"s": best_s, "closest": best_point, "dist": sqrt(best_dist)}


func route_progress_at(pos: Vector2) -> float:
	if route_length <= 0.0:
		return 0.0
	return clampf(float(route_project(pos)["s"]) / route_length, 0.0, 1.0)


func route_distance_at(pos: Vector2) -> float:
	if route.is_empty():
		return INF
	return float(route_project(pos)["dist"])


func _path_progress() -> float:
	if player == null or not is_instance_valid(player):
		return 0.0
	return route_progress_at(player.global_position)


func _route_side_point(s: float, lateral: float) -> Vector2:
	var cs := clampf(s, 0.0, route_length)
	return route_point_at(cs) + route_normal_at(cs) * lateral


func _clamp_disc(pos: Vector2, center: Vector2, radius: float) -> Vector2:
	var offset := pos - center
	var d := offset.length()
	if d <= radius:
		return pos
	var dir := offset.normalized() if d > 0.001 else Vector2.RIGHT
	return center + dir * radius


## Держит объект в проходимой области: широкая долина вокруг маршрута,
## поляны у мест интереса и арена Хранителя. Во время боя с боссом — только арена.
func clamp_to_level(pos: Vector2, margin: float = 18.0) -> Vector2:
	if route.is_empty():
		return pos
	var arena_limit := maxf(60.0, arena_radius - margin)
	if boss_active or boss_finished or goal_done:
		return _clamp_disc(pos, boss_point, arena_limit)

	var best := pos
	var inside := pos.distance_to(boss_point) <= arena_limit
	if not inside:
		for c in clearings:
			if pos.distance_to(c["pos"]) <= maxf(40.0, float(c["radius"]) - margin):
				inside = true
				break
	if inside:
		return pos

	var proj := route_project(pos)
	var closest: Vector2 = proj["closest"]
	var lateral := pos - closest
	var limit := maxf(24.0, corridor_half - margin)
	var best_dist := INF
	if lateral.length() <= limit:
		return pos
	best = closest + (lateral.normalized() if lateral.length() > 0.001 else Vector2.RIGHT) * limit
	best_dist = best.distance_squared_to(pos)

	for c in clearings:
		var cand := _clamp_disc(pos, c["pos"], maxf(40.0, float(c["radius"]) - margin))
		var d := cand.distance_squared_to(pos)
		if d < best_dist:
			best_dist = d
			best = cand
	var arena_cand := _clamp_disc(pos, boss_point, arena_limit)
	if arena_cand.distance_squared_to(pos) < best_dist:
		best = arena_cand
	return best


## ---------------------------------------------------------------------------
## ПОСТРОЙКА МИРА
## ---------------------------------------------------------------------------

## Мягкая круглая текстура свечения для всех 2D-источников света.
func _build_glow_texture() -> void:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
	grad.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.72), Color(1, 1, 1, 0.26), Color(1, 1, 1, 0)])
	glow_tex = GradientTexture2D.new()
	glow_tex.gradient = grad
	glow_tex.width = 256
	glow_tex.height = 256
	glow_tex.fill = GradientTexture2D.FILL_RADIAL
	glow_tex.fill_from = Vector2(0.5, 0.5)
	glow_tex.fill_to = Vector2(1.0, 0.5)


func has_weather(id: String) -> bool:
	return id != "" and GameState.weather_id == id


func weather_cfg() -> Dictionary:
	return DB.weather(GameState.weather_id)


## +1 враг в каждом отряде во время «Пепельного тумана».
func weather_pack_bonus() -> int:
	return 1 if has_weather("fog") else 0


## Множитель мощности взрывных бочек («Ржавый дождь» — 1.3).
func barrel_power_mult() -> float:
	return 1.3 if has_weather("rust_rain") else 1.0


func _setup_lighting() -> void:
	ambient_mod = CanvasModulate.new()
	var palette: Dictionary = location.get("palette", {})
	ambient_mod.color = palette.get("ambient", Color(0.8, 0.74, 0.78))
	var wcfg := weather_cfg()
	if not wcfg.is_empty():
		var tint: Color = wcfg.get("tint", Color.WHITE)
		ambient_mod.color = Color(ambient_mod.color.r * tint.r, ambient_mod.color.g * tint.g, ambient_mod.color.b * tint.b)
	add_child(ambient_mod)


## Создать источник света (дочерний к parent_node). radius — радиус в мировых пикселях.
func make_light(parent_node: Node, pos: Vector2, color: Color, energy: float, radius: float, flicker: float = 0.0, speed: float = 6.0) -> PointLight2D:
	if parent_node == null or glow_tex == null:
		return null
	var light: PointLight2D = LIGHT_SCRIPT.new()
	light.texture = glow_tex
	light.position = pos
	light.color = color
	light.energy = energy
	light.base_energy = energy
	light.flicker_amount = flicker
	light.flicker_speed = speed
	light.texture_scale = maxf(0.1, radius * 2.0 / 256.0)
	parent_node.add_child(light)
	return light


## Короткая «заморозка» существ при попадании (hit-stop).
func hitstop(duration: float = 0.03) -> void:
	if hitstop_lock > 0.0 or duration <= 0.0:
		return
	freeze_t = maxf(freeze_t, minf(duration, 0.08))
	hitstop_lock = 0.07


## Импульс приближения камеры (camera kick).
func camera_kick(amount: float = 0.025) -> void:
	kick_zoom = clampf(maxf(kick_zoom, amount), 0.0, 0.06)


func _build_background() -> void:
	var palette: Dictionary = location.get("palette", {})
	var top: Color = palette.get("sky_top", Color(0.1, 0.08, 0.1))
	var bottom: Color = palette.get("sky_bottom", Color(0.3, 0.2, 0.15))
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	grad.colors = PackedColorArray([top, top.lerp(bottom, 0.55), bottom])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 32
	tex.height = 256
	tex.fill_from = Vector2(0.0, 0.0)
	tex.fill_to = Vector2(0.0, 1.0)
	var bg: Sprite2D = $Background
	bg.texture = tex
	bg.centered = false
	bg.position = Vector2.ZERO
	bg.scale = Vector2(world_size.x / 32.0, world_size.y / 256.0)


func _in_clearing(pos: Vector2, extra: float = 0.0) -> bool:
	for c in clearings:
		if pos.distance_to(c["pos"]) < float(c["radius"]) + extra:
			return true
	return false


func _near_poi(pos: Vector2, dist: float) -> bool:
	for def in poi_defs:
		if pos.distance_to(def["pos"]) < dist:
			return true
	return false


func _clamp_point_to_world(pos: Vector2, radius: float) -> Vector2:
	var m := radius + 70.0
	if world_size.x <= m * 2.0 or world_size.y <= m * 2.0:
		return pos.clamp(Vector2(100, 100), world_size - Vector2(100, 100))
	return pos.clamp(Vector2(m, m), world_size - Vector2(m, m))


func _poi_clearing_radius(kind: String) -> float:
	match kind:
		"obelisk":
			return 440.0
		"chest":
			return 400.0
		"spring":
			return 420.0
		"camp":
			return 530.0
		"altar":
			return 440.0
		"fork":
			return 460.0
	return 420.0


func _build_props() -> void:
	if bool(location.get("palette", {}).get("graveyard",false)):
		var cemetery := preload("res://scripts/graveyard_decor.gd").new()
		props_root.add_child(cemetery)
		cemetery.build(self)
		return
	var palette: Dictionary = location.get("palette", {})
	var accent: Color = palette.get("accent", UIKit.ACCENT)
	var prop_names: Array = location.get("props", ["rock", "tree"])
	var prop_rng := RandomNumberGenerator.new()
	prop_rng.seed = hash(str(location.get("id", "loc"))) + 77

	# 1. Дикая местность за пределами долины и полян.
	var positions: Array[Vector2] = []
	var attempts := 0
	while positions.size() < 84 and attempts < 7000:
		attempts += 1
		var pos := Vector2(prop_rng.randf_range(130.0, world_size.x - 130.0), prop_rng.randf_range(130.0, world_size.y - 130.0))
		if pos.distance_to(spawn_point) < corridor_half + 150.0:
			continue
		if pos.distance_to(boss_point) < arena_radius + 90.0:
			continue
		if route_distance_at(pos) < corridor_half + 86.0:
			continue
		if _in_clearing(pos, 70.0):
			continue
		var ok := true
		for other in positions:
			if pos.distance_to(other) < 105.0:
				ok = false
				break
		if not ok:
			continue
		positions.append(pos)
		var prop_name := str(prop_names[positions.size() % prop_names.size()])
		_add_prop(prop_name, pos, prop_rng, accent, prop_name in ["rock", "crystal", "ruin"])

	# 2. Украшения вдоль обочин долины — без коллайдеров, чтобы не мешать движению.
	var d := 260.0
	var idx := 0
	while d < route_length - 160.0:
		var kind := str(prop_names[(idx + 2) % prop_names.size()])
		if kind in ["tree", "bones", "crystal", "rock"]:
			var side := -1.0 if idx % 2 == 0 else 1.0
			var s := d + prop_rng.randf_range(-40.0, 40.0)
			var lateral := side * (corridor_half - prop_rng.randf_range(40.0, 84.0))
			var p := _route_side_point(s, lateral)
			if p.distance_to(boss_point) > arena_radius + 40.0 and p.distance_to(spawn_point) > 210.0 and p.distance_to(camp_point) > 230.0 and not _in_clearing(p, 30.0):
				var decor := kind
				if kind == "rock":
					decor = "bones" if idx % 2 == 0 else "tree"
				_add_prop(decor, p, prop_rng, accent, false, 0.74)
		d += 290.0
		idx += 1

	# 3. Камни и кристаллы по краям полян (без коллайдеров).
	for c in clearings:
		var center: Vector2 = c["pos"]
		var radius: float = c["radius"]
		for i in 3:
			var a := prop_rng.randf_range(0.0, TAU)
			var p2 := center + Vector2.RIGHT.rotated(a) * (radius - prop_rng.randf_range(80.0, 140.0))
			if p2.distance_to(spawn_point) < 170.0 or p2.distance_to(camp_point) < 200.0 or p2.distance_to(boss_point) < arena_radius + 30.0:
				continue
			if _near_poi(p2, 120.0):
				continue
			_add_prop("rock" if i % 2 == 0 else "crystal", p2, prop_rng, accent, false, 0.62)


func _add_prop(prop_name: String, pos: Vector2, prop_rng: RandomNumberGenerator, accent: Color, collider: bool, scale_mult: float = 1.0) -> void:
	var path := "res://art/prop_%s.svg" % prop_name
	if not ResourceLoader.exists(path):
		return
	var tex: Texture2D = load(path)
	var scale_value := 1.0
	match prop_name:
		"tree":
			scale_value = prop_rng.randf_range(1.35, 1.9)
		"ruin":
			scale_value = prop_rng.randf_range(1.1, 1.5)
		"crystal":
			scale_value = prop_rng.randf_range(0.9, 1.5)
		"bones":
			scale_value = prop_rng.randf_range(0.6, 0.95)
		_:
			scale_value = prop_rng.randf_range(0.8, 1.4)
	scale_value *= scale_mult

	var shadow := Sprite2D.new()
	shadow.texture = tex
	shadow.position = pos + Vector2(0, 10)
	shadow.scale = Vector2(scale_value, scale_value * 0.38)
	shadow.rotation = prop_rng.randf_range(0.0, TAU) if prop_name in ["rock", "bones"] else 0.0
	shadow.modulate = Color(0, 0, 0, 0.3)
	props_root.add_child(shadow)

	var sprite := Sprite2D.new()
	sprite.texture = tex
	preload("res://scripts/paper_surface.gd").apply_to(sprite)
	sprite.position = pos
	sprite.scale = Vector2(scale_value, scale_value)
	if prop_name in ["rock", "bones"]:
		sprite.rotation = prop_rng.randf_range(0.0, TAU)
	elif prop_name == "crystal":
		sprite.rotation = prop_rng.randf_range(-0.12, 0.12)
		sprite.modulate = accent.lerp(Color.WHITE, 0.55)
	elif prop_name == "ruin":
		sprite.modulate = Color(1, 1, 1).lerp(accent, 0.12)
	props_root.add_child(sprite)

	if collider and prop_name in ["rock", "crystal", "ruin"]:
		var body := StaticBody2D.new()
		body.position = pos
		body.collision_layer = 8
		body.collision_mask = 0
		var shape := CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = 24.0 * scale_value
		shape.shape = circle
		body.add_child(shape)
		props_root.add_child(body)


func _build_level_plan() -> void:
	plan.clear()
	clearings.clear()
	poi_defs.clear()
	if route.is_empty():
		return
	var length := route_length
	var goal_type := str(location.get("goal_type", "route"))

	# Главный привал с лавкой и костром — на круглой поляне.
	camp_s = length * 0.47
	camp_point = _route_side_point(camp_s, 0.0)
	clearings.append({"pos": camp_point, "radius": CAMP_CLEARING_RADIUS})
	plan.append({"kind": "camp", "s": camp_s, "offset": 0.0, "done": false})

	# Святилища Клятвоносцев (локация с Печатями) — в бухтах-полянах у края долины.
	if goal_type == "sigils":
		var shrine_fracs := [0.27, 0.57, 0.80]
		var shrine_sides := [-1.0, 1.0, -1.0]
		for i in shrine_fracs.size():
			var s := length * float(shrine_fracs[i])
			var side: float = float(shrine_sides[i])
			var pos := _clamp_point_to_world(_route_side_point(s, side * (corridor_half - 40.0)), SHRINE_CLEARING_RADIUS)
			clearings.append({"pos": pos, "radius": SHRINE_CLEARING_RADIUS})
			plan.append({
				"kind": "shrine",
				"s": s,
				"pos": pos,
				"side": side,
				"index": i,
				"done": false,
			})

	# Места интереса из базы локации: обелиски, сундуки, источники, лагеря.
	var raw_pois: Array = location.get("pois", [])
	for i in raw_pois.size():
		var spec: Dictionary = raw_pois[i]
		var kind := str(spec.get("kind", "chest"))
		var frac := float(spec.get("at", 0.2))
		var side := float(spec.get("side", 1.0))
		var radius := _poi_clearing_radius(kind)
		var s := length * frac
		var pos := _clamp_point_to_world(_route_side_point(s, side * (corridor_half - 30.0)), radius)
		poi_defs.append({
			"kind": kind,
			"buff": str(spec.get("buff", "war")),
			"pos": pos,
			"at": frac,
			"side": side,
			"s": s,
			"radius": radius,
			"index": i,
		})
		clearings.append({"pos": pos, "radius": radius})
		if kind == "camp":
			plan.append({
				"kind": "camp_guard",
				"s": s,
				"pos": pos,
				"size": 4,
				"index": i,
				"done": false,
			})

	# Отряды вдоль долины.
	for i in PACK_FRACTIONS.size():
		var frac := float(PACK_FRACTIONS[i])
		if goal_type == "sigils" and (absf(frac - 0.27) < 0.03 or absf(frac - 0.57) < 0.035 or absf(frac - 0.80) < 0.035):
			continue
		var side := -1.0 if i % 2 == 0 else 1.0
		plan.append({
			"kind": "pack",
			"s": length * frac,
			"offset": side * rng.randf_range(40.0, 110.0),
			"size": 4 + (1 if i >= 6 else 0),
			"index": i,
			"done": false,
		})

	# Мини-босс-стражник перед ареной Хранителя.
	var keeper_s := maxf(length * 0.6, length - arena_radius - 70.0)
	plan.append({
		"kind": "miniboss",
		"s": keeper_s,
		"pos": _route_side_point(keeper_s, 0.0),
		"done": false,
	})

	plan.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["s"]) < float(b["s"]))


func _spawn_player() -> void:
	player = PLAYER_SCENE.instantiate()
	player.position = spawn_point
	add_child(player)
	player.setup(self)
	if bool(location.get("palette", {}).get("graveyard",false)):
		player.grave_rise = 1.0
		player.sprite.scale=Vector2(.195,.052)
		player.sprite.position=Vector2(0,16)
		player.sprite.modulate.a=0.0
	player.died.connect(_on_player_died)
	make_light(player, Vector2(0, -8), Color(1.0, 0.9, 0.78), 0.5, 560.0, 0.04, 2.5)


func _spawn_camp() -> void:
	if route.is_empty():
		return
	shop = SHOP_SCENE.instantiate()
	shop.position = _route_side_point(camp_s, 152.0)
	add_child(shop)
	shop.setup(self, [], GameState.character_allows_shop())

	campfire = CAMPFIRE_SCRIPT.new()
	campfire.position = _route_side_point(camp_s, -150.0)
	add_child(campfire)
	campfire.setup(self)


func _spawn_pois() -> void:
	poi_nodes.clear()
	for def in poi_defs:
		var poi: Node2D = POI_SCRIPT.new()
		poi.position = def["pos"]
		add_child(poi)
		poi.setup({"kind": def["kind"], "buff": def["buff"]}, self)
		poi_nodes.append(poi)


## Ящики с припасами и взрывные бочки у лагерей, полян и отрядов.
func _spawn_crates() -> void:
	if route.is_empty():
		return
	crates_total = 0
	crates_broken = 0
	var crate_rng := RandomNumberGenerator.new()
	crate_rng.seed = hash(str(location.get("id", "loc"))) + 911
	# «Ржавый дождь»: на маршруте больше ящиков и взрывных бочек.
	var weather_extra := 4 if has_weather("rust_rain") else 0
	var crate_cap_poi := 9 + weather_extra
	var crate_cap_extra := 11 + weather_extra
	var barrel_cap := 7 + weather_extra
	var crate_count := 0
	var barrel_count := 0
	for def in poi_defs:
		var center: Vector2 = def["pos"]
		var radius: float = def["radius"]
		if crate_count < crate_cap_poi:
			var a := crate_rng.randf_range(0.0, TAU)
			var cp := clamp_to_level(center + Vector2.RIGHT.rotated(a) * radius * crate_rng.randf_range(0.5, 0.72), 36.0)
			_add_crate("crate", cp)
			crate_count += 1
		if str(def["kind"]) == "camp" and barrel_count < barrel_cap:
			for i in 2:
				var a2 := crate_rng.randf_range(0.0, TAU)
				var bp := clamp_to_level(center + Vector2.RIGHT.rotated(a2) * crate_rng.randf_range(130.0, 185.0), 36.0)
				if bp.distance_to(spawn_point) > 320.0 and bp.distance_to(camp_point) > 330.0:
					_add_crate("barrel", bp)
					barrel_count += 1
	for entry in plan:
		if str(entry.get("kind", "")) != "pack":
			continue
		if int(entry.get("index", 0)) % 3 != 1:
			continue
		if barrel_count >= barrel_cap:
			break
		var s := float(entry.get("s", 0.0))
		var side := 1.0 if crate_rng.randf() < 0.5 else -1.0
		var p := clamp_to_level(_route_side_point(s + crate_rng.randf_range(-90.0, 90.0), side * crate_rng.randf_range(120.0, 210.0)), 36.0)
		if p.distance_to(camp_point) > 300.0 and p.distance_to(boss_point) > arena_radius + 60.0:
			_add_crate("barrel", p)
			barrel_count += 1
	var extra_fracs := [0.11, 0.33, 0.52, 0.77, 0.90, 0.18, 0.43, 0.64, 0.84]
	for i in extra_fracs.size():
		if crate_count >= crate_cap_extra:
			break
		var s2 := route_length * float(extra_fracs[i])
		var side2 := -1.0 if i % 2 == 0 else 1.0
		var p2 := clamp_to_level(_route_side_point(s2, side2 * rng.randf_range(corridor_half * 0.35, corridor_half * 0.62)), 36.0)
		if p2.distance_to(spawn_point) > 260.0 and p2.distance_to(camp_point) > 280.0:
			_add_crate("crate", p2)
			crate_count += 1


func _add_crate(kind: String, pos: Vector2) -> void:
	var crate: StaticBody2D = CRATE_SCRIPT.new()
	crate.position = pos
	add_child(crate)
	crate.setup({"kind": kind}, self)
	crates_total += 1


## Вызывается из crate.gd при разрушении ящика или бочки.
func on_crate_destroyed(_kind: String) -> void:
	crates_broken += 1


## Добыча из разбитого ящика.
func spawn_crate_loot(pos: Vector2) -> void:
	for i in rng.randi_range(1, 2):
		spawn_pickup({
			"type": "gold",
			"pos": pos + Vector2(rng.randf_range(-24.0, 24.0), rng.randf_range(-14.0, 18.0)),
			"value": rng.randf_range(4.0, 7.0),
		})
	if rng.randf() < 0.35:
		spawn_pickup({"type": "heal", "pos": pos + Vector2(rng.randf_range(-14.0, 14.0), 14.0), "value": 10.0})
	if GameState.character_allows_world_loot():
		if rng.randf() < 0.09:
			spawn_pickup({
				"type": "item",
				"pos": pos + Vector2(0, 16),
				"item_id": DB.random_item_id(rng),
				"rarity": DB.roll_rarity(rng),
				"source": "world",
			})
	elif rng.randf() < 0.5:
		spawn_pickup({"type": "xp", "pos": pos + Vector2(0, 14), "value": 6.0})


## Урон всем целям в радиусе (взрыв бочки, площадь искры Аскета).
func damage_enemies_in_radius(pos: Vector2, radius: float, damage: float, exclude_id: int = 0) -> void:
	if radius <= 0.0 or damage <= 0.0:
		return
	for node in get_tree().get_nodes_in_group("targetable"):
		if not is_instance_valid(node):
			continue
		if node.get_instance_id() == exclude_id:
			continue
		if node.has_method("is_targetable") and not node.is_targetable():
			continue
		if not node.has_method("take_damage"):
			continue
		var enemy_radius := 0.0
		if "radius" in node:
			enemy_radius = float(node.get("radius"))
		if pos.distance_to(node.global_position) > radius + enemy_radius:
			continue
		var dir: Vector2 = (node.global_position - pos).normalized()
		node.take_damage(damage, false, dir)


## «Цепная молния» (эволюция Аскета): разряд перескакивает на ближайших врагов.
func chain_lightning(pos: Vector2, exclude_id: int, damage: float, jumps: int = 2, radius: float = 260.0) -> int:
	if damage <= 0.0 or jumps <= 0:
		return 0
	var hit := {exclude_id: true}
	var origin := pos
	var count := 0
	for i in jumps:
		var best: Node = null
		var best_dist := radius
		for node in get_tree().get_nodes_in_group("targetable"):
			if not is_instance_valid(node) or hit.has(node.get_instance_id()):
				continue
			if not node.has_method("take_damage"):
				continue
			if node.has_method("is_targetable") and not node.is_targetable():
				continue
			var d: float = origin.distance_to(node.global_position)
			if d < best_dist:
				best_dist = d
				best = node
		if best == null:
			break
		hit[best.get_instance_id()] = true
		var col := Color(0.72, 0.88, 1.0)
		var dir: Vector2 = (best.global_position - origin).normalized()
		spawn_impact(best.global_position, col)
		spawn_burst(best.global_position, col, 7, 200.0, 0.7, 0.3, Vector2.ZERO)
		best.take_damage(damage, false, dir)
		origin = best.global_position
		count += 1
	return count


## Открыть панель лавки (вызывается из shop.gd при взаимодействии).
func open_shop(shop_node: Node) -> void:
	if hud != null and hud.has_method("open_shop"):
		hud.open_shop(shop_node)


func _spawn_world_loot() -> void:
	if route.is_empty():
		return
	var spread := corridor_half * 0.8
	# Предметы-находки на обочинах — только для тех, кто их подбирает.
	if GameState.character_allows_world_loot():
		var item_fracs := [0.16, 0.52, 0.82]
		for i in item_fracs.size():
			var side := -1.0 if i % 2 == 0 else 1.0
			spawn_pickup({
				"type": "item",
				"pos": _route_side_point(route_length * float(item_fracs[i]), side * rng.randf_range(spread * 0.6, spread)),
				"item_id": DB.random_item_id(rng),
				"rarity": DB.roll_rarity(rng),
				"source": "world",
			})
	# Лечебные искры и золото лежат вдоль маршрута для всех.
	var heal_fracs := [0.19, 0.58, 0.84]
	for i in heal_fracs.size():
		var side := 1.0 if i % 2 == 0 else -1.0
		spawn_pickup({"type": "heal", "pos": _route_side_point(route_length * float(heal_fracs[i]), side * rng.randf_range(spread * 0.4, spread * 0.75)), "value": 18.0})
	var gold_fracs := [0.05, 0.09, 0.16, 0.23, 0.30, 0.37, 0.43, 0.52, 0.60, 0.67, 0.73, 0.85]
	for i in gold_fracs.size():
		var side := -1.0 if i % 2 == 0 else 1.0
		spawn_pickup({
			"type": "gold",
			"pos": _route_side_point(route_length * float(gold_fracs[i]), side * rng.randf_range(spread * 0.3, spread * 0.85)),
			"value": 4.0,
		})


func _is_marauder() -> bool:
	return GameState.character_id == "scavenger"


## Караваны — особая добыча Мародёра: патрулируют дорогу туда-обратно.
func _setup_caravans() -> void:
	if not _is_marauder():
		return
	caravan_route = _build_caravan_route()
	caravan_cd = 6.0


func _build_caravan_route() -> PackedVector2Array:
	var points := PackedVector2Array()
	if route.size() < 2:
		return points
	var s0 := route_length * 0.14
	var s1 := route_length * 0.90
	var count := maxi(4, int((s1 - s0) / 300.0))
	var forward := PackedVector2Array()
	for i in count + 1:
		var s := lerpf(s0, s1, float(i) / float(count))
		forward.append(route_point_at(s))
	for p in forward:
		points.append(p)
	for i in range(forward.size() - 2, 0, -1):
		points.append(forward[i])
	return points


## Слой туманных и теневых пятен с параллаксом (рисуется поверх мира, под HUD).
func _build_fog_layer() -> void:
	var layer := CanvasLayer.new()
	layer.name = "FogLayer"
	layer.layer = 1
	add_child(layer)
	var fog: Control = FOG_SCRIPT.new()
	layer.add_child(fog)
	var wcfg := weather_cfg()
	var density := float(wcfg.get("fog", 1.0)) if not wcfg.is_empty() else 1.0
	var tint: Color = wcfg.get("tint_fog", Color.WHITE) if not wcfg.is_empty() else Color.WHITE
	fog.setup(self, location.get("palette", {}), density, tint)


func _make_weather(amount: int, lifetime: float, dir: Vector2, spread: float, gravity: Vector2, vmin: float, vmax: float, smin: float, smax: float, color: Color, extents: Vector2) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.amount = amount
	p.lifetime = lifetime
	p.preprocess = lifetime
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = extents
	p.direction = dir
	p.spread = spread
	p.gravity = gravity
	p.initial_velocity_min = vmin
	p.initial_velocity_max = vmax
	p.scale_amount_min = smin
	p.scale_amount_max = smax
	p.color = color
	p.texture = load("res://art/particle.svg")
	p.z_index = -1
	return p


func _spawn_ash() -> void:
	var palette: Dictionary = location.get("palette", {})
	var accent: Color = palette.get("accent", UIKit.ACCENT)
	var extents := Vector2(990, 590)
	# Основной слой пепла/пыли, летящий вокруг камеры.
	var ash := _make_weather(58, 7.0, Vector2(-0.3, 1.0), 40.0, Vector2(-6.0, 9.0), 4.0, 24.0, 1.2, 3.4, Color(accent.r, accent.g, accent.b, 0.22), extents)
	if bool(palette.get("graveyard",false)):
		ash.texture=preload("res://art/graveyard/leaf.svg")
		ash.amount=28
		ash.scale_amount_min=.40
		ash.scale_amount_max=.85
		ash.angle_min=-180
		ash.angle_max=180
		ash.angular_velocity_min=-20
		ash.angular_velocity_max=25
		ash.color=Color(.74,.78,.62,.48)
	player.add_child(ash)
	player.move_child(ash, 0)
	# Второй слой — атмосфера конкретной локации.
	var idx := GameState.location_index
	var extra: CPUParticles2D
	if idx == 1:
		# Ржавые шахты: падающие бирюзовые искры-капли.
		extra = _make_weather(36, 3.2, Vector2(0.05, 1.0), 8.0, Vector2(0.0, 70.0), 110.0, 200.0, 0.9, 2.2, Color(0.45, 0.95, 0.9, 0.5), extents)
	elif idx == 2:
		# Пустошь Обетов: парящие фиолетовые огоньки.
		extra = _make_weather(30, 5.5, Vector2(0.0, -1.0), 180.0, Vector2(3.0, -6.0), 10.0, 30.0, 1.4, 3.2, Color(0.85, 0.65, 1.0, 0.5), extents)
	elif idx == 3:
		# Башня Обета: золотые искры-огоньки, поднимающиеся вверх.
		extra = _make_weather(30, 5.0, Vector2(0.0, -1.0), 160.0, Vector2(2.0, -9.0), 10.0, 28.0, 1.2, 2.8, Color(1.0, 0.78, 0.4, 0.55), extents)
	else:
		# Кладбище: редкие холодные блуждающие огоньки.
		extra = _make_weather(23, 5.5, Vector2(0.15, -1.0), 65.0, Vector2(0.0, -8.0), 7.0, 21.0, 1.0, 2.1, Color(0.65, 0.86, 0.78, 0.40), extents)
	player.add_child(extra)
	player.move_child(extra, 0)
	# «Ржавый дождь»: косые тёплые струи поверх пепла.
	if has_weather("rust_rain"):
		var rain := _make_weather(95, 0.85, Vector2(0.14, 1.0), 5.0, Vector2(0.0, 420.0), 300.0, 460.0, 1.1, 2.4, Color(0.95, 0.58, 0.34, 0.42), extents)
		rain.z_index = 4
		player.add_child(rain)


## ---------------------------------------------------------------------------
## НАПОЛНЕНИЕ МАРШРУТА
## ---------------------------------------------------------------------------

func _update_plan() -> void:
	if plan.is_empty() or player == null or not is_instance_valid(player):
		return
	var player_s: float = float(route_project(player.global_position)["s"])
	for entry in plan:
		if bool(entry.get("done", false)):
			continue
		if player_s < float(entry.get("s", 0.0)) - ENCOUNTER_TRIGGER:
			continue
		entry["done"] = true
		_trigger_entry(entry)


func _trigger_entry(entry: Dictionary) -> void:
	match str(entry.get("kind", "")):
		"camp":
			if hud != null:
				hud.toast("Привал: костёр даёт выбор, в лавке — товар")
		"pack", "camp_guard":
			_spawn_pack(entry)
		"shrine":
			_spawn_shrine(entry)
		"miniboss":
			_spawn_miniboss(entry)


## ---------------------------------------------------------------------------
## МЕСТА ИНТЕРЕСА
## ---------------------------------------------------------------------------

func has_live_enemies_near(pos: Vector2, radius: float) -> bool:
	for node in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(node):
			continue
		if bool(node.get("alive") == false):
			continue
		if node.global_position.distance_to(pos) <= radius:
			return true
	return false


func use_poi(poi: Node) -> void:
	if poi == null or not is_instance_valid(poi):
		return
	var pos: Vector2 = poi.global_position
	var accent: Color = location.get("palette", {}).get("accent", UIKit.ACCENT)
	match str(poi.get("kind")):
		"obelisk":
			var buff := str(poi.get("buff"))
			var glow: Color = poi.get("glow") if poi.get("glow") is Color else accent
			match buff:
				"war":
					GameState.add_location_bonus("damage_pct", 12.0)
					toast("Обелиск войны: +12% урона до конца локации")
				"swift":
					GameState.add_location_bonus("speed_pct", 10.0)
					toast("Обелиск ветра: +10% скорости до конца локации")
				"vigor":
					GameState.add_location_bonus("max_hp", 30.0)
					if player != null and is_instance_valid(player):
						player.heal(20.0)
					toast("Обелиск стойкости: +30 макс. HP до конца локации")
			spawn_blast(pos, 120.0, glow, 0.55)
			Audio.sfx("gate", -7.0, 1.25, 0.03)
		"spring":
			if player != null and is_instance_valid(player):
				player.heal(player.max_hp * 0.4)
			toast("Источник обета: здоровье восстановлено на 40%")
			spawn_blast(pos, 130.0, Color(0.4, 0.85, 1.0), 0.6)
			Audio.sfx("pickup", -6.0, 1.25, 0.04)
		"chest":
			_spawn_poi_loot(pos, 2, 0, 1)
			toast("Сундук открыт")
			spawn_blast(pos, 90.0, accent, 0.4)
			Audio.sfx("item", -6.0)
		"camp":
			_spawn_poi_loot(pos, 3, 1, 2)
			toast("Лагерь разграблен")
			spawn_blast(pos, 110.0, accent, 0.45)
			Audio.sfx("item", -5.0, 1.1, 0.03)


func _spawn_poi_loot(pos: Vector2, gold_count: int, heal_count: int, fallback_xp: int) -> void:
	for i in gold_count:
		spawn_pickup({
			"type": "gold",
			"pos": pos + Vector2(rng.randf_range(-42.0, 42.0), rng.randf_range(-24.0, 36.0)),
			"value": rng.randf_range(7.0, 11.0),
		})
	if GameState.character_allows_world_loot():
		spawn_pickup({
			"type": "item",
			"pos": pos + Vector2(rng.randf_range(-18.0, 18.0), 18.0),
			"item_id": DB.random_item_id(rng),
			"rarity": DB.roll_rarity(rng),
			"source": "world",
		})
	else:
		for i in fallback_xp:
			spawn_pickup({
				"type": "xp",
				"pos": pos + Vector2(rng.randf_range(-34.0, 34.0), rng.randf_range(-16.0, 26.0)),
				"value": 12.0,
			})
	for i in heal_count:
		spawn_pickup({
			"type": "heal",
			"pos": pos + Vector2(rng.randf_range(-30.0, 30.0), rng.randf_range(6.0, 28.0)),
			"value": 16.0,
		})


func _pick_pool_enemy(pool: Array, progress: float, used: Dictionary, prefer_new: bool = false) -> String:
	var options: Array = []
	var total := 0.0
	for entry in pool:
		if progress * 90.0 >= float(entry.get("after", 0.0)):
			var type_id := str(entry.get("type", "slime"))
			var weight := float(entry.get("weight", 1.0))
			if prefer_new and int(used.get(type_id, 0)) == 0:
				weight *= 2.5
			options.append([type_id, weight])
			total += weight
	if options.is_empty():
		return str(pool[0].get("type", "slime"))
	var roll := rng.randf() * total
	for option in options:
		roll -= float(option[1])
		if roll <= 0.0:
			return str(option[0])
	return str(options[options.size() - 1][0])


func _spawn_pack(entry: Dictionary) -> void:
	var s := float(entry.get("s", 0.0))
	var center: Vector2 = entry.get("pos", _route_side_point(s, float(entry.get("offset", 0.0))))
	var pool: Array = location.get("enemy_pool", [])
	if pool.is_empty():
		pool = [{"type": "slime", "after": 0.0, "weight": 1.0}]
	var count := int(entry.get("size", 4)) + weather_pack_bonus()
	count += preload("res://scripts/run_balance.gd").reinforcements(GameState.location_index, elapsed)
	var progress := s / maxf(1.0, route_length)
	var used := {}
	# Лидер отряда иногда получает элитный модификатор (щит, яд, некромантия, взрыв).
	var elite_chance := 0.22 + 0.06 * float(_asc()) + ascension_elite_bonus()
	var leader_mod := ""
	if rng.randf() < elite_chance:
		leader_mod = str(DB.ELITE_MOD_ORDER[rng.randi_range(0, DB.ELITE_MOD_ORDER.size() - 1)])
	for i in count:
		var type_id := _pick_pool_enemy(pool, progress, used, i == 0)
		used[type_id] = int(used.get(type_id, 0)) + 1
		var ang := TAU * float(i) / float(count) + rng.randf_range(-0.3, 0.3)
		var pos := clamp_to_level(center + Vector2.RIGHT.rotated(ang) * rng.randf_range(56.0, 132.0), 34.0)
		var opts := {}
		if i == 0 and leader_mod != "":
			opts["elite_mod"] = leader_mod
		spawn_enemy(type_id, pos, opts)
	var accent: Color = location.get("palette", {}).get("accent", UIKit.ACCENT)
	spawn_blast(center, 78.0, Color(accent.r, accent.g, accent.b, 0.55), 0.4)


func _spawn_shrine(entry: Dictionary) -> void:
	var s := float(entry.get("s", 0.0))
	var center: Vector2 = entry.get("pos", _route_side_point(s, float(entry.get("offset", 0.0))))
	spawn_enemy("elite", clamp_to_level(center, 36.0), {})
	var pool: Array = location.get("enemy_pool", [])
	for i in 3:
		var ang := rng.randf() * TAU
		var pos := clamp_to_level(center + Vector2.RIGHT.rotated(ang) * rng.randf_range(70.0, 140.0), 34.0)
		spawn_enemy(_pick_pool_enemy(pool, s / maxf(1.0, route_length), {}, false), pos, {})
	spawn_blast(center, 96.0, Color(0.85, 0.7, 1.0), 0.5)
	if hud != null:
		hud.toast("Клятвоносец охраняет Печать обета")


## ---------------------------------------------------------------------------
## ДОГОВОР СЛОЖНОСТИ, СТРАЖНИК ВРАТ, ВЫБОРЫ И СОБЫТИЯ
## ---------------------------------------------------------------------------

func _asc() -> int:
	return GameState.ascension_level()


func ascension_enemy_hp_mult() -> float:
	return 1.12 if _asc() >= 1 else 1.0


func ascension_enemy_damage_mult() -> float:
	return 1.12 if _asc() >= 2 else 1.0


func ascension_enemy_speed_mult() -> float:
	return 1.1 if _asc() >= 3 else 1.0


func ascension_elite_bonus() -> float:
	return 0.2 if _asc() >= 3 else 0.0


func _spawn_miniboss(entry: Dictionary) -> void:
	var center: Vector2 = entry.get("pos", Vector2.ZERO)
	# У каждой локации свой мини-босс врат (Стражник, Мастер шестерён, Палач, Хранитель порога).
	var base: Dictionary = DB.miniboss(str(location.get("id", ""))).duplicate(true)
	var lm: Dictionary = location.get("mods", {})
	var power := _enemy_power()
	base["hp"] = float(base.get("hp", 520.0)) * power * ascension_enemy_hp_mult() * _endless_hp_mult() * float(lm.get("enemy_hp_mult", 1.0))
	base["damage"] = float(base.get("damage", 18.0)) * (0.8 + 0.3 * power) * ascension_enemy_damage_mult() * _endless_dmg_mult() * float(lm.get("enemy_damage_mult", 1.0))
	base["speed"] = float(base.get("speed", 66.0)) * ascension_enemy_speed_mult() * float(lm.get("enemy_speed_mult", 1.0)) * (1.0 + minf(.18, .09 * (power - 1.0)))
	var enemy := ENEMY_SCENE.instantiate()
	enemy.position = clamp_to_level(center, 60.0)
	enemies_root.add_child(enemy)
	enemy.setup(base, self)
	var pool: Array = location.get("enemy_pool", [])
	for i in 2:
		var ang := rng.randf() * TAU
		var pos := clamp_to_level(center + Vector2.RIGHT.rotated(ang) * rng.randf_range(110.0, 170.0), 40.0)
		spawn_enemy(_pick_pool_enemy(pool, 0.9, {}, false), pos, {})
	var mb_color: Color = base.get("color", Color(1.0, 0.7, 0.4))
	spawn_blast(center, 140.0, mb_color, 0.55)
	if fx_root != null:
		spawn_cast_sigil(center, 150.0, mb_color, 0.5, "ring", 10)
	shake(8.0)
	Audio.sfx("roar", -6.0, 0.9, 0.04)
	if hud != null:
		hud.toast("%s преграждает путь — одолейте его, чтобы открыть врата" % str(base.get("name", "Мини-босс врат")))


func _gatekeeper_alive() -> bool:
	for node in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(node) and bool(node.get("gatekeeper")) and bool(node.get("alive")) and not node.is_in_group("boss"):
			return true
	return false


func on_perfect_dodge(pos: Vector2) -> void:
	GameState.note_stat("perfect_dodges", 1.0)
	_notify_achievements(Achievements.event_perfect_dodge())
	toast("Идеальный рывок! +30% урона на 3 секунды")
	spawn_blast(pos, 96.0, Color(1.0, 0.88, 0.45), 0.4)
	spawn_burst(pos, Color(1.0, 0.88, 0.45), 14, 230.0, 0.8, 0.4, Vector2.ZERO)
	shake(2.5)
	Audio.sfx("dodge", -5.0, 1.05, 0.03)


func on_skill_used(_kind: String) -> void:
	if player != null and is_instance_valid(player):
		spawn_ghost(player.sprite.texture, player.global_position, player.sprite.scale, Color(1.0, 0.9, 0.6))


## --- Привал: отдохнуть / заточить / помолиться (Slay the Spire-стиль) ---
func open_campfire(fire: Node) -> void:
	if hud == null or fire == null or not is_instance_valid(fire):
		return
	var candidate_idx: int = GameState.sharpen_candidate()
	var sharpen_enabled := candidate_idx >= 0
	var sharpen_desc := "Нет подходящего предмета: нужен не легендарный."
	if not GameState.character_allows_items():
		sharpen_enabled = false
		sharpen_desc = "Предметы недоступны."
	elif sharpen_enabled:
		var it: Dictionary = GameState.items[candidate_idx]
		var cur := int(it.get("rarity", 0))
		sharpen_desc = "%s  →  %s" % [DB.item_name(str(it["id"]), cur), DB.item_description(str(it["id"]), cur + 1)]
	var options := [
		{"title": "Отдохнуть", "subtitle": "+25% здоровья", "desc": "Восстановить четверть здоровья у костра.", "color": Color(0.55, 0.95, 0.6), "enabled": true, "footer": "Выбрать [1]"},
		{"title": "Заточить", "subtitle": "Ранг предмета +1", "desc": sharpen_desc, "color": Color(1.0, 0.62, 0.3), "enabled": sharpen_enabled, "footer": "Выбрать [2]"},
		{"title": "Помолиться", "subtitle": "Случайный дар", "desc": "Случайный бонус до конца локации: урон, скорость, крит, броня, вампиризм, HP и другое.", "color": Color(0.75, 0.6, 1.0), "enabled": true, "footer": "Выбрать [3]"},
	]
	Audio.sfx("campfire", -8.0, 1.0, 0.05)
	hud.open_choice("ПРИВАЛ", "Костёр даёт один выбор. Что ты сделаешь перед дорогой?", options, func(idx: int): _campfire_choose(fire, idx))


func _campfire_choose(fire: Node, idx: int) -> void:
	if fire == null or not is_instance_valid(fire):
		return
	match idx:
		0:
			if player != null and is_instance_valid(player):
				player.heal(player.max_hp * 0.25)
			toast("Привал: здоровье восстановлено на 25%")
			spawn_blast(fire.global_position, 110.0, Color(0.6, 0.95, 0.6), 0.5)
			Audio.sfx("heal", -6.0, 1.05, 0.04)
		1:
			var res := GameState.sharpen_item()
			if res.is_empty():
				toast("Нечего затачивать")
			else:
				toast("Заточено: %s — %s" % [str(res["name"]), str(res["desc"])])
				spawn_blast(fire.global_position, 100.0, Color(1.0, 0.62, 0.3), 0.5)
				Audio.sfx("craft", -5.0)
		2:
			var gifts := [
				["damage_pct", 10.0, "+10% урона"], ["speed_pct", 8.0, "+8% скорости"], ["crit", 0.04, "+4% крита"],
				["attack_speed_pct", 8.0, "+8% скорости атаки"], ["armor", 1.5, "+1.5 брони"], ["lifesteal", 0.8, "+0.8 вампиризма"],
				["max_hp", 20.0, "+20 макс. HP"], ["regen", 0.5, "+0.5 HP/с"], ["magnet", 60.0, "+60 радиуса подбора"],
			]
			var pick: Array = gifts[rng.randi_range(0, gifts.size() - 1)]
			GameState.add_location_bonus(str(pick[0]), float(pick[1]))
			toast("Молитва услышана: %s до конца локации" % str(pick[2]))
			spawn_blast(fire.global_position, 120.0, Color(0.78, 0.62, 1.0), 0.55)
			Audio.sfx("gift", -6.0, 1.0, 0.04)
	fire.mark_used()


## --- Обелиск: выбор из трёх даров с редкостью + дуо-синергии (Hades-стиль) ---
func open_blessings(poi: Node) -> void:
	if hud == null or poi == null or not is_instance_valid(poi):
		return
	var themes: Array = DB.BLESSING_ORDER.duplicate()
	for i in range(themes.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = themes[i]
		themes[i] = themes[j]
		themes[j] = tmp
	var options: Array = []
	for i in 3:
		var theme := str(themes[i])
		var rarity := mini(DB.roll_shop_rarity(rng, GameState.location_index), 2)
		var col: Color = DB.BLESSINGS[theme].get("color", Color(1.0, 0.8, 0.4))
		options.append({
			"title": "Дар: %s" % str(DB.BLESSINGS[theme].get("name", theme)),
			"subtitle": str(DB.BLESSING_RARITY_NAMES[rarity]),
			"desc": DB.blessing_stat_text(theme, rarity) + " до конца локации",
			"color": col,
			"enabled": true,
			"footer": "Принять [%d]" % (i + 1),
			"theme": theme,
			"rarity": rarity,
		})
	hud.open_choice("ОБЕЛИСК", "Выбери один дар. Дары разных тем складываются в дуо-синергии.", options, func(idx: int): _blessing_choose(poi, options, idx))


func _blessing_choose(poi: Node, options: Array, idx: int) -> void:
	if poi == null or not is_instance_valid(poi) or idx < 0 or idx >= options.size():
		return
	var opt: Dictionary = options[idx]
	var res := GameState.add_blessing(str(opt.get("theme", "war")), int(opt.get("rarity", 0)))
	if res.is_empty():
		return
	poi.mark_used()
	var msg := "Дар обелиска: %s — %s" % [str(res["name"]), str(res["text"])]
	var duo: Dictionary = res.get("duo", {})
	if not duo.is_empty():
		msg += "  ·  ДУО «%s»: %s" % [str(duo.get("name", "")), str(duo.get("desc", ""))]
	toast(msg)
	spawn_blast(poi.global_position, 125.0, opt.get("color", Color(1.0, 0.8, 0.4)), 0.55)
	Audio.sfx("gift", -5.0, 1.0, 0.04)
	if not duo.is_empty():
		Audio.sfx("legendary", -11.0, 1.15, 0.03)


## --- Алтарь риска (Risk of Rain 2-стиль): плата, волна, награда ---
func activate_altar(poi: Node) -> bool:
	if poi == null or not is_instance_valid(poi) or bool(poi.get("used")) or bool(poi.get("active")):
		return false
	if not GameState.spend_gold(20):
		toast("Алтарь требует 20 золота")
		Audio.sfx("click", -12.0, 0.8)
		return true
	var oid: int = poi.get_instance_id()
	poi.set("active", true)
	spawn_blast(poi.global_position, 140.0, Color(1.0, 0.35, 0.45), 0.5)
	shake(6.0)
	Audio.sfx("altar", -5.0, 1.0, 0.03)
	var count := _spawn_event_wave(poi, oid, 5, true)
	wave_events[oid] = {"poi": poi, "remaining": count, "kind": "altar"}
	toast("Алтарь риска: испытание началось — зачистите волну (%d врагов)" % count)
	return true


## --- Развилка пути (Slay the Spire-стиль): тропа битвы или тихая тропа ---
func open_fork(poi: Node) -> void:
	if hud == null or poi == null or not is_instance_valid(poi):
		return
	var options := [
		{"title": "Тропа битвы", "subtitle": "Элитный отряд и награда", "desc": "Пробудить засаду: 4 врага (лидер с элитным модулем) и Клятвоносец. За победу — золото, предмет и лечение.", "color": Color(0.86, 0.4, 0.34), "enabled": true, "footer": "Выбрать [1]"},
		{"title": "Тихая тропа", "subtitle": "Передышка без боя", "desc": "Восстановить 20% здоровья и забрать припасы с обочины (золото).", "color": Color(0.42, 0.8, 0.52), "enabled": true, "footer": "Выбрать [2]"},
	]
	Audio.sfx("fork", -7.0, 1.0, 0.04)
	hud.open_choice("РАЗВИЛКА ПУТИ", "Две тропы — две награды. Выбор один.", options, func(idx: int): _fork_choose(poi, idx))


func _fork_choose(poi: Node, idx: int) -> void:
	if poi == null or not is_instance_valid(poi):
		return
	if idx == 0:
		var oid: int = poi.get_instance_id()
		poi.set("active", true)
		spawn_blast(poi.global_position, 130.0, Color(1.0, 0.45, 0.35), 0.5)
		Audio.sfx("roar", -8.0, 1.0, 0.04)
		var count := _spawn_event_wave(poi, oid, 3, true)
		wave_events[oid] = {"poi": poi, "remaining": count, "kind": "fork"}
		toast("Тропа битвы: зачистите засаду (%d врагов)" % count)
	else:
		poi.complete_wave()
		if player != null and is_instance_valid(player):
			player.heal(player.max_hp * 0.2)
		for i in 3:
			spawn_pickup({"type": "gold", "pos": poi.global_position + Vector2(rng.randf_range(-50, 50), rng.randf_range(10, 50)), "value": rng.randf_range(5.0, 8.0)})
		toast("Тихая тропа: передышка и припасы")
		spawn_blast(poi.global_position, 110.0, Color(0.45, 0.85, 0.55), 0.5)
		Audio.sfx("pickup", -6.0, 1.2, 0.04)


func _spawn_event_wave(poi: Node, owner_id: int, count: int, guaranteed_elite: bool) -> int:
	var center: Vector2 = poi.global_position
	var pool: Array = location.get("enemy_pool", [])
	if pool.is_empty():
		pool = [{"type": "slime", "after": 0.0, "weight": 1.0}]
	var progress := route_progress_at(center)
	var used := {}
	var spawned := 0
	for i in count:
		var type_id := _pick_pool_enemy(pool, progress, used, i == 0)
		used[type_id] = int(used.get(type_id, 0)) + 1
		var ang := TAU * float(i) / float(count) + rng.randf_range(-0.25, 0.25)
		var pos := clamp_to_level(center + Vector2.RIGHT.rotated(ang) * rng.randf_range(150.0, 215.0), 40.0)
		var opts := {"altar_owner": owner_id}
		if i == 0:
			opts["elite_mod"] = str(DB.ELITE_MOD_ORDER[rng.randi_range(0, DB.ELITE_MOD_ORDER.size() - 1)])
		spawn_enemy(type_id, pos, opts)
		spawned += 1
	if guaranteed_elite:
		var ang2 := rng.randf() * TAU
		var pos2 := clamp_to_level(center + Vector2.RIGHT.rotated(ang2) * 185.0, 44.0)
		spawn_enemy("elite", pos2, {"altar_owner": owner_id})
		spawned += 1
	return spawned


func _on_wave_enemy_killed(owner_id: int) -> void:
	if not wave_events.has(owner_id):
		return
	var ev: Dictionary = wave_events[owner_id]
	ev["remaining"] = int(ev.get("remaining", 1)) - 1
	if int(ev["remaining"]) > 0:
		return
	wave_events.erase(owner_id)
	var poi = ev.get("poi")
	var pos: Vector2 = Vector2.ZERO
	if poi != null and is_instance_valid(poi):
		pos = poi.global_position
		if poi.has_method("complete_wave"):
			poi.complete_wave()
	elif player != null and is_instance_valid(player):
		pos = player.global_position
	var ev_kind := str(ev.get("kind", "altar"))
	if ev_kind == "fork":
		_reward_fork_battle(pos)
	elif ev_kind == "event_battle":
		_reward_event_battle(pos, int(ev.get("tier", 1)))
	else:
		_reward_altar(pos)


func _reward_altar(pos: Vector2) -> void:
	GameState.note_stat("altars", 1.0)
	_notify_achievements(Achievements.event_altar())
	toast("Алтарь риска: награда зачищена!")
	spawn_blast(pos, 150.0, Color(1.0, 0.8, 0.4), 0.55)
	Audio.sfx("victory", -10.0, 0.9, 0.03)
	for i in 5:
		spawn_pickup({"type": "gold", "pos": pos + Vector2(rng.randf_range(-60, 60), rng.randf_range(-40, 50)), "value": rng.randf_range(8.0, 12.0)})
	if GameState.character_allows_world_loot():
		spawn_pickup({"type": "item", "pos": pos + Vector2(-18, 26), "item_id": DB.random_item_id(rng), "rarity": maxi(1, DB.roll_rarity(rng)), "source": "world"})
		if rng.randf() < 0.5:
			spawn_pickup({"type": "item", "pos": pos + Vector2(20, 26), "item_id": DB.random_item_id(rng), "rarity": maxi(1, DB.roll_rarity(rng)), "source": "world"})
	else:
		for i in 3:
			spawn_pickup({"type": "xp", "pos": pos + Vector2(rng.randf_range(-40, 40), rng.randf_range(0, 40)), "value": 14.0})
	spawn_pickup({"type": "heal", "pos": pos + Vector2(0, 40), "value": 20.0})


func _reward_fork_battle(pos: Vector2) -> void:
	toast("Тропа битвы пройдена — награда!")
	spawn_blast(pos, 130.0, Color(1.0, 0.78, 0.4), 0.5)
	Audio.sfx("victory", -10.0, 1.0, 0.03)
	for i in 3:
		spawn_pickup({"type": "gold", "pos": pos + Vector2(rng.randf_range(-50, 50), rng.randf_range(-30, 40)), "value": rng.randf_range(7.0, 10.0)})
	if GameState.character_allows_world_loot():
		spawn_pickup({"type": "item", "pos": pos + Vector2(0, 24), "item_id": DB.random_item_id(rng), "rarity": DB.roll_rarity(rng), "source": "world"})
	else:
		for i in 2:
			spawn_pickup({"type": "xp", "pos": pos + Vector2(rng.randf_range(-30, 30), 20), "value": 12.0})
	spawn_pickup({"type": "heal", "pos": pos + Vector2(24, 30), "value": 12.0})


## ---------------------------------------------------------------------------
## СОБЫТИЯ-ВЫБОРЫ (Slay the Spire-стиль): раненый путник, идол, склад, костровище
## ---------------------------------------------------------------------------

func _event_option_enabled(action: String) -> bool:
	match action:
		"traveler_help":
			return player != null and is_instance_valid(player) and float(player.hp) > 25.0
		"bonfire_offer":
			return GameState.gold >= 25
	return true


func open_event(poi: Node) -> bool:
	if hud == null or poi == null or not is_instance_valid(poi):
		return false
	var ev: Dictionary = DB.story_event(GameState.event_id)
	if ev.is_empty():
		return false
	var options: Array = []
	for raw_opt in ev.get("options", []):
		var opt: Dictionary = raw_opt.duplicate(true)
		var enabled := _event_option_enabled(str(opt.get("action", "")))
		opt["enabled"] = enabled
		opt["footer"] = ("Выбрать [%d]" % (options.size() + 1)) if enabled else "Недоступно"
		options.append(opt)
	Audio.sfx("fork", -7.0, 0.94, 0.04)
	return hud.open_choice(str(ev.get("name", "СОБЫТИЕ")), str(ev.get("subtitle", "")), options, func(idx: int): _event_choose(poi, options, idx))


## Наложение награды-предмета из события (или опыта/золота, если предметы недоступны).
func _event_spawn_item(pos: Vector2, min_rarity: int) -> void:
	if GameState.character_allows_world_loot():
		spawn_pickup({
			"type": "item",
			"pos": clamp_to_level(pos + Vector2(rng.randf_range(-42.0, 42.0), rng.randf_range(12.0, 46.0)), 30.0),
			"item_id": DB.random_item_id(rng),
			"rarity": maxi(min_rarity, DB.roll_rarity(rng)),
			"source": "world",
		})
	else:
		spawn_pickup({
			"type": "xp",
			"pos": clamp_to_level(pos + Vector2(rng.randf_range(-36.0, 36.0), rng.randf_range(12.0, 40.0)), 30.0),
			"value": 18.0 + float(min_rarity) * 12.0,
		})


func _event_spawn_gold(pos: Vector2, count: int, vmin: float, vmax: float) -> void:
	for i in count:
		spawn_pickup({
			"type": "gold",
			"pos": clamp_to_level(pos + Vector2(rng.randf_range(-58.0, 58.0), rng.randf_range(12.0, 56.0)), 30.0),
			"value": rng.randf_range(vmin, vmax),
		})


func _event_spawn_xp(pos: Vector2, count: int, value: float) -> void:
	for i in count:
		spawn_pickup({
			"type": "xp",
			"pos": clamp_to_level(pos + Vector2(rng.randf_range(-48.0, 48.0), rng.randf_range(10.0, 46.0)), 30.0),
			"value": value,
		})


func _start_event_battle(poi: Node, count: int, guaranteed_elite: bool, tier: int, message: String) -> void:
	if poi == null or not is_instance_valid(poi):
		return
	var oid: int = poi.get_instance_id()
	poi.set("active", true)
	spawn_blast(poi.global_position, 135.0, Color(1.0, 0.48, 0.36), 0.5)
	Audio.sfx("roar", -8.0, 1.0, 0.04)
	var spawned := _spawn_event_wave(poi, oid, count, guaranteed_elite)
	wave_events[oid] = {"poi": poi, "remaining": spawned, "kind": "event_battle", "tier": tier}
	toast("%s (%d врагов)" % [message, spawned])


func _event_choose(poi: Node, options: Array, idx: int) -> void:
	if poi == null or not is_instance_valid(poi) or idx < 0 or idx >= options.size():
		return
	var action := str(options[idx].get("action", ""))
	var pos: Vector2 = poi.global_position
	var resolved := true
	GameState.note_stat("events", 1.0)
	_notify_achievements(Achievements.event_story())
	match action:
		"traveler_help":
			if player == null or not is_instance_valid(player) or float(player.hp) <= 25.0:
				return
			player.invuln = 0.0
			player.take_damage(12.0)
			_event_spawn_item(pos, 1)
			_event_spawn_gold(pos, 3, 8.0, 12.0)
			_event_spawn_xp(pos, 2, 12.0)
			toast("Путник перевязан: редкий предмет и тайник с золотом")
			spawn_blast(pos, 120.0, Color(0.6, 0.95, 0.65), 0.5)
			Audio.sfx("gift", -6.0, 1.05, 0.04)
		"traveler_search":
			if rng.randf() < 0.45:
				_start_event_battle(poi, 3, true, 1, "Засада! «Путник» оказался приманкой")
				resolved = false
			else:
				_event_spawn_item(pos, 0)
				_event_spawn_item(pos, 0)
				_event_spawn_gold(pos, 3, 7.0, 12.0)
				_event_spawn_xp(pos, 2, 10.0)
				toast("Повозка обыскана: 2 предмета и золото")
				spawn_blast(pos, 110.0, Color(0.85, 0.75, 0.5), 0.5)
				Audio.sfx("item", -6.0)
		"traveler_ignore":
			toast("Ты прошёл мимо путника")
		"idol_power":
			GameState.add_location_bonus("damage_pct", 20.0)
			GameState.add_location_bonus("max_hp", -15.0)
			toast("Шёпот идола: +20% урона, −15 макс. HP до конца локации")
			spawn_blast(pos, 135.0, Color(0.9, 0.35, 0.82), 0.55)
			Audio.sfx("gift", -5.0, 0.85, 0.05)
		"idol_smash":
			_start_event_battle(poi, 3, true, 1, "Стражи идола пробудились!")
			resolved = false
		"idol_leave":
			toast("Идол остался шептать в пустоту")
		"warehouse_careful":
			_event_spawn_gold(pos, 4, 7.0, 11.0)
			spawn_pickup({"type": "heal", "pos": clamp_to_level(pos + Vector2(0, 44), 30.0), "value": 18.0})
			_event_spawn_xp(pos, 3, 12.0)
			toast("Склад обыскан: золото, лечение и опыт")
			spawn_blast(pos, 115.0, Color(0.85, 0.68, 0.4), 0.5)
			Audio.sfx("item", -6.0, 1.05, 0.03)
		"warehouse_force":
			_start_event_battle(poi, 3, true, 2, "Погреб взломан — на шум сбежались враги!")
			resolved = false
		"warehouse_leave":
			toast("Ты не стал трогать склад")
		"bonfire_warm":
			if player != null and is_instance_valid(player):
				player.heal(float(player.max_hp) * 0.3)
			GameState.add_location_bonus("max_hp", 20.0)
			toast("Костровище: +30% HP и +20 макс. HP до конца локации")
			spawn_blast(pos, 120.0, Color(1.0, 0.65, 0.35), 0.5)
			Audio.sfx("campfire", -6.0, 1.05, 0.05)
		"bonfire_offer":
			if not GameState.spend_gold(25):
				return
			var theme := str(DB.BLESSING_ORDER[rng.randi_range(0, DB.BLESSING_ORDER.size() - 1)])
			var res := GameState.add_blessing(theme, 1)
			if not res.is_empty():
				var msg := "Знамение: дар «%s» — %s" % [str(res.get("name", "")), str(res.get("text", ""))]
				var duo: Dictionary = res.get("duo", {})
				if not duo.is_empty():
					msg += "  ·  ДУО «%s»: %s" % [str(duo.get("name", "")), str(duo.get("desc", ""))]
				toast(msg)
			spawn_blast(pos, 125.0, Color(0.78, 0.62, 1.0), 0.55)
			Audio.sfx("gift", -5.0, 1.0, 0.04)
		"bonfire_leave":
			toast("Костровище осталось позади")
		_:
			toast("Событие завершено")
	if resolved:
		poi.mark_used()


func _reward_event_battle(pos: Vector2, tier: int) -> void:
	toast("Событие: враги повержены — награда получена!")
	spawn_blast(pos, 140.0, Color(1.0, 0.8, 0.45), 0.55)
	Audio.sfx("victory", -10.0, 1.0, 0.03)
	_event_spawn_gold(pos, 4 if tier >= 2 else 3, 8.0, 12.0)
	_event_spawn_item(pos, 1 if tier >= 2 else 0)
	if tier >= 2:
		_event_spawn_item(pos, 1)
	_event_spawn_xp(pos, 3, 14.0)
	spawn_pickup({"type": "heal", "pos": clamp_to_level(pos + Vector2(0, 44), 30.0), "value": 18.0})


const PACK_KINDS := ["pack", "shrine", "camp_guard", "miniboss"]


func _packs_triggered() -> int:
	var count := 0
	for entry in plan:
		if str(entry.get("kind", "")) in PACK_KINDS and bool(entry.get("done", false)):
			count += 1
	return count


func _total_packs() -> int:
	var count := 0
	for entry in plan:
		if str(entry.get("kind", "")) in PACK_KINDS:
			count += 1
	return count


## ---------------------------------------------------------------------------
## КАРАВАНЫ
## ---------------------------------------------------------------------------

func _update_caravan_spawner(delta: float) -> void:
	if not _is_marauder():
		return
	if active_caravan != null and is_instance_valid(active_caravan) and bool(active_caravan.get("alive")):
		return
	active_caravan = null
	caravan_cd -= delta
	if caravan_cd > 0.0:
		return
	spawn_caravan()
	caravan_cd = rng.randf_range(18.0, 24.0)


## Создаёт караван на маршруте. Используется и игрой, и dev-снимками.
func spawn_caravan() -> Node2D:
	if route.is_empty():
		return null
	if caravan_route.is_empty():
		caravan_route = _build_caravan_route()
	var cfg: Dictionary = DB.CARAVAN
	var index := GameState.location_index
	var lm: Dictionary = location.get("mods", {})
	var hp := float(cfg.get("hp", 200.0)) + float(index) * float(cfg.get("hp_per_location", 80.0))
	hp *= float(lm.get("enemy_hp_mult", 1.0)) * _endless_hp_mult()
	var speed := float(cfg.get("speed", 76.0)) * float(lm.get("enemy_speed_mult", 1.0))
	var damage := float(cfg.get("damage", 8.0)) * (1.0 + float(index) * 0.15)
	damage *= float(lm.get("enemy_damage_mult", 1.0)) * _endless_dmg_mult()

	var caravan: Node2D = CARAVAN_SCENE.instantiate()
	caravans_root.add_child(caravan)
	caravan.setup({
		"route": _rotated_caravan_route(),
		"hp": hp,
		"speed": speed,
		"damage": damage,
		"shot_cooldown": float(cfg.get("shot_cooldown", 2.7)),
		"range": float(cfg.get("range", 660.0)),
		"radius": float(cfg.get("radius", 30.0)),
	}, self)
	active_caravan = caravan
	make_light(caravan, Vector2(0, -16), Color(1.0, 0.78, 0.45), 0.6, 300.0, 0.14, 5.0)
	if hud != null:
		hud.show_caravan_tracker()
		hud.toast("Караван вышел на маршрут — уничтожьте его и заберите товар")
	return caravan


func _rotated_caravan_route() -> PackedVector2Array:
	var result := PackedVector2Array()
	var count := caravan_route.size()
	if count == 0 or route.is_empty():
		return result
	var player_s := 0.0
	if player != null and is_instance_valid(player):
		player_s = float(route_project(player.global_position)["s"])
	var ahead_s := clampf(player_s + 560.0, route_length * 0.14, route_length * 0.90)
	var target := route_point_at(ahead_s)
	var best_i := 0
	var best_d := INF
	for i in count:
		var d := caravan_route[i].distance_squared_to(target)
		if d < best_d:
			best_d = d
			best_i = i
	for i in count:
		result.append(caravan_route[(best_i + i) % count])
	return result


func on_caravan_destroyed(caravan: Node) -> void:
	if caravan == active_caravan:
		active_caravan = null
	caravan_cd = rng.randf_range(17.0, 23.0)
	if hud != null:
		hud.hide_caravan_tracker()
		hud.toast("Караван разграблен — подберите товар")


func _clear_caravans() -> void:
	for node in get_tree().get_nodes_in_group("caravans"):
		if is_instance_valid(node):
			node.queue_free()
	active_caravan = null
	if hud != null:
		hud.hide_caravan_tracker()


func _endless_hp_mult() -> float:
	if not GameState.endless_mode or GameState.endless_cycle <= 1:
		return 1.0
	return 1.0 + 0.35 * float(GameState.endless_cycle - 1)


func _endless_dmg_mult() -> float:
	if not GameState.endless_mode or GameState.endless_cycle <= 1:
		return 1.0
	return 1.0 + 0.15 * float(GameState.endless_cycle - 1)


## ---------------------------------------------------------------------------
## КОНТРАКТЫ ЛОКАЦИИ, ЭВОЛЮЦИЯ ПРИЁМА, ПОГОДА-ОХОТНИК
## ---------------------------------------------------------------------------

## Текущий прогресс контракта для HUD (без статусов «выполнен/провален»).
func contract_progress_text() -> String:
	var cfg: Dictionary = GameState.contract_cfg()
	if cfg.is_empty():
		return ""
	var snap: Dictionary = GameState.contract_snapshot
	match GameState.contract_id:
		"clean_start":
			var left := maxf(0.0, float(cfg.get("seconds", 45.0)) - loc_time)
			return "без урона ещё %.0f с" % ceilf(left)
		"destroyer":
			return "разбито %d / %d" % [mini(crates_broken, crates_total), crates_total]
		"no_shop":
			var bought := GameState.stat("items_bought") - float(snap.get("items_bought", 0.0))
			return "покупок в лавке: %d" % maxi(0, int(round(bought)))
		"swift":
			return "время %s из %s" % [DB.format_clock(loc_time), DB.format_clock(float(cfg.get("seconds", 270.0)))]
		"altar":
			var delta := GameState.stat("altars") - float(snap.get("altars", 0.0))
			return "алтарь зачищен" if delta > 0.5 else "алтарь ещё не зачищен"
	return str(cfg.get("short", ""))


func _update_contract() -> void:
	var id := GameState.contract_id
	if id == "" or GameState.contract_done or GameState.contract_failed or game_over:
		return
	var snap: Dictionary = GameState.contract_snapshot
	match id:
		"clean_start":
			var dmg := GameState.stat("damage_taken") - float(snap.get("damage", 0.0))
			if dmg > 0.01:
				_fail_contract_now()
			elif loc_time >= float(DB.CONTRACTS[id].get("seconds", 45.0)):
				_complete_contract_now()
		"destroyer":
			if crates_total > 0 and crates_broken >= crates_total:
				_complete_contract_now()
		"no_shop":
			var bought := GameState.stat("items_bought") - float(snap.get("items_bought", 0.0))
			if bought > 0.01:
				_fail_contract_now()
		"altar":
			var delta := GameState.stat("altars") - float(snap.get("altars", 0.0))
			if delta > 0.5:
				_complete_contract_now()


## Перед ареной Хранителя незавершённые «маршрутные» контракты проваливаются.
func _finalize_contract_before_boss() -> void:
	var id := GameState.contract_id
	if id == "" or GameState.contract_done or GameState.contract_failed:
		return
	if id == "no_shop" or id == "swift":
		return
	_fail_contract_now()


## Победа над Хранителем: контракты «Аскеза» и «Скороход» проверяются здесь.
func _resolve_contract_victory() -> void:
	var id := GameState.contract_id
	if id == "" or GameState.contract_done or GameState.contract_failed:
		return
	var snap: Dictionary = GameState.contract_snapshot
	var ok := false
	match id:
		"no_shop":
			ok = GameState.stat("items_bought") - float(snap.get("items_bought", 0.0)) <= 0.01
		"swift":
			ok = loc_time <= float(DB.CONTRACTS[id].get("seconds", 270.0))
	if ok:
		_complete_contract_now()
	else:
		_fail_contract_now()


func _complete_contract_now() -> void:
	var cfg: Dictionary = GameState.contract_cfg()
	if not GameState.complete_contract():
		return
	if cfg.is_empty():
		return
	_notify_achievements(Achievements.event_contract())
	if hud != null:
		hud.toast("Контракт выполнен: «%s»! Награда: +%d золота, +%d пепла" % [
			str(cfg.get("name", "")), int(cfg.get("gold", 0)), int(cfg.get("ash", 0))])
	Audio.sfx("legendary", -9.0, 1.15, 0.03)
	if player != null and is_instance_valid(player):
		spawn_blast(player.global_position, 130.0, Color(1.0, 0.82, 0.42), 0.5)
		spawn_burst(player.global_position, Color(1.0, 0.86, 0.5), 16, 230.0, 0.85, 0.45, Vector2.ZERO)


func _fail_contract_now() -> void:
	var cfg: Dictionary = GameState.contract_cfg()
	if not GameState.fail_contract():
		return
	if hud != null and not cfg.is_empty():
		hud.toast("Контракт провален: «%s»" % str(cfg.get("name", "")))
	Audio.sfx("click", -10.0, 0.75, 0.03)


## Эволюция приёма: как только условия выполнены, приём героя усиливается.
func _check_evolution() -> void:
	var active := GameState.has_evolution()
	if active and not evolution_was_active and not evolution_announced_here:
		evolution_announced_here = true
		GameState.note_stat("evolutions", 1.0)
		_notify_achievements(Achievements.event_evolution())
		var evo: Dictionary = DB.evolution(GameState.character_id)
		var col: Color = evo.get("color", UIKit.ACCENT)
		if hud != null:
			hud.toast("ЭВОЛЮЦИЯ ПРИЁМА: «%s» — %s" % [str(evo.get("name", "")), str(evo.get("desc", ""))])
			hud.banner("ЭВОЛЮЦИЯ: %s" % str(evo.get("name", "")).to_upper(), str(evo.get("desc", "")), col)
		Audio.sfx("legendary", -6.0, 1.1, 0.03)
		if player != null and is_instance_valid(player):
			spawn_blast(player.global_position, 160.0, col, 0.55)
			spawn_burst(player.global_position, col, 22, 290.0, 1.05, 0.55, Vector2.ZERO)
	evolution_was_active = active


## «Метка охотника»: элитный Клятвоносец-охотник выходит на след впереди по маршруту.
func _spawn_hunter() -> Node2D:
	if hunter_spawned or player == null or not is_instance_valid(player):
		return null
	hunter_spawned = true
	var progress := float(route_project(player.global_position)["s"]) / maxf(1.0, route_length)
	var s := clampf(progress + 0.07, 0.06, 0.88)
	var pos := clamp_to_level(_route_side_point(route_length * s, 150.0), 52.0)
	if pos.distance_to(player.global_position) < 420.0:
		pos = clamp_to_level(_route_side_point(route_length * minf(0.92, s + 0.08), -140.0), 52.0)
	var hunter := spawn_enemy("elite", pos, {"hunter": true, "bounty": true})
	hunter_node = hunter
	spawn_blast(pos, 125.0, Color(1.0, 0.45, 0.3), 0.5)
	spawn_burst(pos, Color(1.0, 0.5, 0.32), 16, 250.0, 0.9, 0.45, Vector2(0, 90))
	Audio.sfx("roar", -8.0, 1.05, 0.04)
	if hud != null:
		hud.toast("Метка охотника: элитный Клятвоносец идёт по следу!")
	return hunter


func _enemy_power() -> float:
	var progress := 1.0 if boss_active else _path_progress()
	return preload("res://scripts/run_balance.gd").power(GameState.location_index, progress, elapsed)


# Keep guaranteed rewards separate from the random drops of large packs.
func claim_random_item() -> bool:
	var budget := 3 + mini(2, GameState.location_index)
	if random_item_drops >= budget:
		return false
	random_item_drops += 1
	return true


func spawn_split(type_id: String, pos: Vector2, summoned: bool) -> void:
	if game_over or (goal_done and not boss_active):
		return
	spawn_enemy(type_id, pos, {"no_split": true, "summoned": summoned})


func spawn_enemy(type_id: String, pos: Vector2, opts: Dictionary = {}) -> Node2D:
	var base := DB.enemy(type_id).duplicate(true)
	var lm: Dictionary = location.get("mods", {})
	var power := _enemy_power()
	base["hp"] = float(base.get("hp", 20.0)) * power * ascension_enemy_hp_mult() * _endless_hp_mult() * float(lm.get("enemy_hp_mult", 1.0))
	base["damage"] = float(base.get("damage", 5.0)) * (0.8 + 0.3 * power) * ascension_enemy_damage_mult() * _endless_dmg_mult() * float(lm.get("enemy_damage_mult", 1.0))
	base["speed"] = float(base.get("speed", 60.0)) * ascension_enemy_speed_mult() * float(lm.get("enemy_speed_mult", 1.0)) * (1.0 + minf(.18, .09 * (power - 1.0)))
	for key in opts.keys():
		base[key] = opts[key]
	var enemy := ENEMY_SCENE.instantiate()
	enemy.position = pos
	enemies_root.add_child(enemy)
	enemy.setup(base, self)
	return enemy


func _enemy_count() -> int:
	var count := 0
	for node in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(node) and not bool(node.get("alive") == false):
			count += 1
	return count


## ---------------------------------------------------------------------------
## ЦЕЛЬ, ВРАТА И БОСС
## ---------------------------------------------------------------------------

func _objective_text() -> String:
	var progress := int(round(_path_progress() * 100.0))
	match str(location.get("goal_type", "route")):
		"kills":
			var need_kills := int(location.get("goal_value", 20.0))
			return "ПУТЬ %d%%  ·  ВРАТА: %d / %d" % [progress, mini(kills, need_kills), need_kills]
		"sigils":
			return "ПУТЬ %d%%  ·  ПЕЧАТИ: %d / %d" % [progress, mini(sigils, int(location.get("goal_value", 3.0))), int(location.get("goal_value", 3.0))]
	return "ПУТЬ К ВРАТАМ: %d%%" % progress


func _objective_ratio() -> float:
	return clampf(_path_progress(), 0.0, 1.0)


func _gate_unlocked() -> bool:
	if _gatekeeper_alive():
		return false
	match str(location.get("goal_type", "route")):
		"kills":
			if kills >= int(location.get("goal_value", 20.0)):
				return true
			return _packs_triggered() >= _total_packs() and _enemy_count() == 0
		"sigils":
			return sigils >= int(location.get("goal_value", 3.0))
	return true


func _update_gate(delta: float) -> void:
	gate_hint_cd = maxf(0.0, gate_hint_cd - delta)
	if goal_done or boss_active or game_over or player == null or not is_instance_valid(player):
		return
	if player.global_position.distance_to(boss_point) > arena_radius * GATE_TRIGGER_FRAC:
		return
	if _gate_unlocked():
		_complete_goal()
		return
	if gate_hint_cd > 0.0:
		return
	gate_hint_cd = 2.6
	if _gatekeeper_alive():
		if hud != null:
			hud.toast("Стражник врат ещё жив — врата не откроются")
		return
	match str(location.get("goal_type", "route")):
		"kills":
			if hud != null:
				hud.toast("Врата заряжаются: убито %d из %d" % [kills, int(location.get("goal_value", 20.0))])
		"sigils":
			if hud != null:
				hud.toast("Врата скованы печатями: собрано %d из %d" % [sigils, int(location.get("goal_value", 3.0))])


## Служебная проверка цели (используется подбором печатей и тестами).
func _check_goal() -> void:
	if hud != null and not goal_done and not boss_active:
		hud.update_objective(_objective_text(), _objective_ratio())


func _complete_goal() -> void:
	if goal_done:
		return
	goal_done = true
	Audio.sfx("gate", -5.0)
	var accent: Color = location.get("palette", {}).get("accent", UIKit.ACCENT)
	hud.update_objective("ВРАТА ОТКРЫТЫ", 1.0)
	hud.banner("ВРАТА ОТКРЫТЫ", "Хранитель пробудился. Приготовься.", accent)
	hud.toast("Передышка: здоровье частично восстановлено")
	if player != null and is_instance_valid(player):
		player.heal(player.max_hp * 0.18)
	_clear_caravans()
	_clear_enemies()
	_clear_projectiles()
	await get_tree().create_timer(2.2).timeout
	if not is_inside_tree() or game_over:
		return
	_start_boss()


func _start_boss() -> void:
	if boss_active:
		return
	_finalize_contract_before_boss()
	boss_active = true
	boss_cfg = preload("res://scripts/run_balance.gd").guardian(DB.boss(str(location.get("boss", "colossus"))), GameState.location_index, elapsed)
	hud.boss_intro(boss_cfg)
	Audio.play_music("boss", 0.7)
	hud.hide_objective()
	var away := boss_point - player.global_position
	var dir := away.normalized() if away.length() > 1.0 else Vector2.RIGHT
	var boss_pos := clamp_to_level(boss_point + dir * 240.0, 96.0)
	boss = BOSS_SCENE.instantiate()
	boss.position = boss_pos
	add_child(boss)
	boss.setup(boss_cfg, self)
	# Договор сложности 5: Хранитель сразу во второй фазе.
	if _asc() >= 5:
		boss.phase = 2
	make_light(boss, Vector2(0, -10), boss_cfg.get("color", Color(1, 0.6, 0.2)), 0.85, 440.0, 0.16, 4.0)
	hud.show_boss_bar(boss_cfg.name, boss_cfg.hp, boss_cfg.subtitle)
	Audio.sfx("roar", -3.0)
	shake(14.0)


## Точка, к которой ведёт экранный указатель: печать, Клятвоносец или врата.
func navigation_target() -> Dictionary:
	if boss_active or goal_done or game_over or route.is_empty():
		return {}
	if str(location.get("goal_type", "")) == "sigils" and sigils < int(location.get("goal_value", 3.0)):
		var best_pos := Vector2.ZERO
		var best_dist := INF
		var found := false
		if player != null and is_instance_valid(player):
			for node in get_tree().get_nodes_in_group("enemies"):
				if is_instance_valid(node) and bool(node.get("elite")) and not node.is_in_group("boss"):
					var d: float = player.global_position.distance_squared_to(node.global_position)
					if d < best_dist:
						best_dist = d
						best_pos = node.global_position
						found = true
			if pickups_root != null:
				for node in pickups_root.get_children():
					if is_instance_valid(node) and str(node.get("kind")) == "sigil":
						var d2: float = player.global_position.distance_squared_to(node.global_position)
						if d2 < best_dist:
							best_dist = d2
							best_pos = node.global_position
							found = true
		if found:
			return {"pos": best_pos, "label": "ПЕЧАТЬ"}
	return {"pos": boss_point, "label": "ВРАТА"}


func update_boss_hp(hp: float, max_hp: float) -> void:
	if hud != null:
		hud.update_boss_hp(hp, max_hp)


func on_boss_phase_two() -> void:
	if hud != null:
		hud.toast("Хранитель в ярости! Атаки учащаются")
		hud.banner("ВТОРАЯ ФАЗА", "Хранитель больше не сдерживается", Color(1.0, 0.35, 0.3))
	# Адаптивная музыка: вторая фаза Хранителя звучит агрессивнее.
	Audio.play_music("boss_rage", 0.5)
	if boss != null and is_instance_valid(boss):
		var bcol: Color = boss_cfg.get("color", Color(1.0, 0.5, 0.2))
		spawn_burst(boss.global_position, bcol, 28, 320.0, 1.2, 0.6, Vector2.ZERO)
		camera_kick(0.045)
		hitstop(0.06)


func on_boss_defeated(dead_boss: Node2D) -> void:
	if boss_finished:
		return
	boss_finished = true
	boss_active = false
	game_over = true
	_resolve_contract_victory()
	var pos := dead_boss.global_position if is_instance_valid(dead_boss) else boss_point
	var index := GameState.location_index
	var is_last := index >= DB.LOCATIONS.size() - 1 and not GameState.endless_mode
	var cycle_bonus := 1.0 + 0.15 * float(maxi(0, GameState.endless_cycle - 1))
	var base_ash := 20 + index * 20 + (100 if is_last else 0)
	var ash_reward := int(round(float(base_ash) * GameState.ascension_reward_mult() * cycle_bonus))
	Meta.earn(ash_reward)
	var raw_gold := int(round(float(110 + index * 65) * (1.0 + 0.08 * float(_asc())) * cycle_bonus))
	var raw_xp := (60.0 + index * 28.0) * (1.0 + 0.1 * float(maxi(0, GameState.endless_cycle - 1)))
	GameState.note_stat("bosses", 1.0)
	var gold_before := GameState.gold
	var xp_before := GameState.total_xp
	GameState.add_gold(raw_gold)
	GameState.add_xp(raw_xp)
	var gained_gold := GameState.gold - gold_before
	var gained_xp := GameState.total_xp - xp_before
	var gained_items: Array[String] = []
	var item_id := DB.random_item_id(rng)
	var rarity := maxi(1, DB.roll_rarity(rng))
	if GameState.add_item(item_id, rarity, "boss") == 1:
		gained_items.append(DB.item_name(item_id, rarity))
	if player != null and is_instance_valid(player):
		player.heal(9999.0)
	Audio.stop_music(1.2)
	Audio.sfx("victory", -3.0)
	spawn_burst(pos, boss_cfg.get("color", Color(1.0, 0.6, 0.2)), 44, 420.0, 1.6, 0.9, Vector2(0, 90))
	camera_kick(0.05)
	_clear_enemies()
	_clear_projectiles()
	for i in 4:
		spawn_blast(pos + Vector2.RIGHT.rotated(randf() * TAU) * rng.randf_range(20, 110), rng.randf_range(50, 120), boss_cfg.get("color", Color(1, 0.6, 0.2)), 0.7)
	shake(20.0)
	hud.hide_boss_bar()
	# Рекорды: финал обычного забега или глубина бесконечной пустоши.
	last_record_flags = []
	if GameState.endless_mode:
		var depth := GameState.endless_depth + 1
		last_record_flags = Records.submit_endless(depth)
		_notify_achievements(Achievements.event_endless(depth))
	elif is_last:
		var final_summary := GameState.build_summary(true)
		last_record_flags = Records.submit_run(final_summary, true)
		_notify_achievements(Achievements.event_run(final_summary, true))
	await get_tree().create_timer(1.2).timeout
	if not is_inside_tree():
		return
	hud.show_victory(location, boss_cfg, gained_gold, gained_xp, gained_items, is_last, ash_reward, last_record_flags)
	get_tree().paused = true


## ---------------------------------------------------------------------------
## БОЙ / СОБЫТИЯ
## ---------------------------------------------------------------------------

func needs_sigils() -> bool:
	return str(location.get("goal_type", "")) == "sigils" and not goal_done and sigils < int(location.get("goal_value", 3))


func on_enemy_killed(enemy: Node) -> void:
	kills += 1
	GameState.total_kills += 1
	var was_elite := false
	if enemy != null and is_instance_valid(enemy):
		was_elite = bool(enemy.get("elite")) or bool(enemy.get("gatekeeper"))
		if bool(enemy.get("gatekeeper")):
			GameState.note_stat("gatekeepers", 1.0)
			var mb_cfg: Variant = enemy.get("config")
			var mb_name := str((mb_cfg as Dictionary).get("name", "Мини-босс врат")) if mb_cfg is Dictionary else "Мини-босс врат"
			if hud != null:
				hud.toast("%s повержен! Врата открыты" % mb_name)
		var owner_id := int(enemy.get("altar_owner"))
		if owner_id != 0:
			_on_wave_enemy_killed(owner_id)
	_notify_achievements(Achievements.event_kill(was_elite))
	# «Жажда охоты» (легендарный «Клык хищника»): убийство лечит и ускоряет умение.
	if GameState.has_legendary("fang2") and player != null and is_instance_valid(player) and player.alive:
		player.heal(player.max_hp * 0.015)
		player.skill_cd = maxf(0.0, float(player.skill_cd) - 1.0)


## «Чёрная дыра» (легендарный магнит): притягивает все пикапы в радиусе к герою.
func vacuum_pickups(center: Vector2, radius: float) -> int:
	if pickups_root == null or player == null or not is_instance_valid(player):
		return 0
	var count := 0
	for node in pickups_root.get_children():
		if not is_instance_valid(node) or bool(node.get("collected")):
			continue
		if node.global_position.distance_to(center) <= radius and node.has_method("vacuum_to"):
			node.vacuum_to(player)
			count += 1
	if count > 0:
		spawn_blast(center, 110.0, Color(0.55, 0.72, 1.0), 0.4)
		spawn_burst(center, Color(0.6, 0.78, 1.0), 12, 210.0, 0.8, 0.45, Vector2.ZERO)
		Audio.sfx("coin", -12.0, 0.9, 0.05)
	return count


func on_player_hurt(dmg: float = 0.0) -> void:
	if hud != null:
		hud.flash_damage()
	# «Кровавая луна»: враги рядом с героем лечатся от полученного им урона.
	if dmg > 0.0 and has_weather("blood_moon") and player != null and is_instance_valid(player):
		var heal := dmg * 0.35
		var healed_any := false
		for node in get_tree().get_nodes_in_group("enemies"):
			if not is_instance_valid(node) or bool(node.get("alive") == false):
				continue
			if not ("hp" in node) or not ("max_hp" in node):
				continue
			if player.global_position.distance_to(node.global_position) > 620.0:
				continue
			var before := float(node.hp)
			if before >= float(node.max_hp) - 0.01:
				continue
			node.set("hp", minf(float(node.max_hp), before + heal))
			if node.is_in_group("boss"):
				update_boss_hp(float(node.hp), float(node.max_hp))
			spawn_damage_number(node.global_position + Vector2(0, -46.0), "+%d" % int(round(float(node.hp) - before)), Color(1.0, 0.45, 0.5), 13)
			healed_any = true
		if healed_any:
			spawn_burst(player.global_position, Color(0.95, 0.3, 0.35), 8, 160.0, 0.8, 0.35, Vector2.ZERO)


func player_died() -> void:
	if game_over:
		return
	game_over = true
	if GameState.contract_id != "" and not GameState.contract_done and not GameState.contract_failed:
		GameState.fail_contract()
	Audio.sfx("death", -3.0)
	Audio.stop_music(1.4)
	var dead_summary := GameState.build_summary(false)
	last_record_flags = Records.submit_run(dead_summary, false)
	_notify_achievements(Achievements.event_run(dead_summary, false))
	get_tree().paused = true
	if hud != null:
		hud.show_death(location)


func _on_player_died() -> void:
	player_died()


func collect_pickup(pickup: Node) -> void:
	if pickup == null:
		return
	match str(pickup.kind):
		"xp":
			GameState.add_xp(float(pickup.value))
			Audio.sfx("pickup", -12.0, 1.0, 0.1)
		"gold":
			GameState.add_gold(float(pickup.value))
			# «Золотой телец» (легендарный идол): золото дополнительно даёт столько же опыта.
			if GameState.has_legendary("idol"):
				GameState.add_xp(float(pickup.value))
			Audio.sfx("coin", -9.0)
		"heal":
			if player != null and is_instance_valid(player):
				player.heal(float(pickup.value))
			Audio.sfx("pickup", -7.0, 1.4, 0.03)
		"item":
			var code := GameState.add_item(str(pickup.item_id), int(pickup.rarity), str(pickup.source))
			if code == 1:
				hud.toast("%s — %s" % [DB.item_name(pickup.item_id, pickup.rarity), DB.item_description(pickup.item_id, pickup.rarity)])
				if int(pickup.rarity) >= DB.RARITY_NAMES.size() - 1:
					Audio.sfx("legendary", -5.0, 1.0, 0.02)
				else:
					Audio.sfx("item", -5.0)
			else:
				Audio.sfx("pickup", -8.0, 0.8)
		"sigil":
			sigils += 1
			Audio.sfx("gate", -6.0)
			hud.toast("Печать обета: %d / %d" % [sigils, int(location.get("goal_value", 3.0))])
			_check_goal()
	spawn_impact(pickup.global_position, pickup.color)
	if pickup.kind == "sigil":
		spawn_blast(pickup.global_position, 90.0, pickup.color, 0.6)


func _clear_enemies() -> void:
	for node in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(node) and not node.is_in_group("boss"):
			if node.has_method("is_targetable"):
				spawn_blast(node.global_position, 32.0, Color(0.8, 0.7, 0.6, 0.5), 0.25)
			node.queue_free()


func _clear_projectiles() -> void:
	for node in projectiles_root.get_children():
		node.queue_free()


## ---------------------------------------------------------------------------
## ЭФФЕКТЫ
## ---------------------------------------------------------------------------

func shake(amount: float) -> void:
	if not Settings.screen_shake:
		return
	shake_amount = clampf(maxf(shake_amount, amount), 0.0, 22.0)


func _update_camera_shake(delta: float) -> void:
	if player == null or not is_instance_valid(player) or player.camera == null:
		return
	if shake_amount > 0.3:
		shake_amount = lerpf(shake_amount, 0.0, delta * 8.0)
		var a := shake_amount
		player.camera.offset = Vector2(randf_range(-a, a), randf_range(-a, a))
	else:
		shake_amount = 0.0
		player.camera.offset = Vector2.ZERO
	# Импульс зума: камера на миг приближается и плавно возвращается.
	kick_zoom = lerpf(kick_zoom, 0.0, clampf(delta * 9.0, 0.0, 1.0))
	if kick_zoom < 0.0004:
		kick_zoom = 0.0
	var target_zoom := Vector2(1.0 + kick_zoom, 1.0 + kick_zoom)
	player.camera.zoom = player.camera.zoom.lerp(target_zoom, clampf(delta * 24.0, 0.0, 1.0))


func spawn_projectile(cfg: Dictionary) -> void:
	if projectiles_root == null:
		return
	var proj := PROJECTILE_SCENE.instantiate()
	projectiles_root.add_child(proj)
	proj.setup(cfg)


func spawn_pickup(cfg: Dictionary) -> void:
	if pickups_root == null:
		return
	call_deferred("_spawn_pickup_now", cfg)


func _spawn_pickup_now(cfg: Dictionary) -> void:
	if pickups_root == null or not is_inside_tree():
		return
	var pickup := PICKUP_SCENE.instantiate()
	pickups_root.add_child(pickup)
	pickup.setup(cfg)


func spawn_telegraph(pos: Vector2, radius: float, damage: float, delay: float, color: Color, style: String = "slam") -> Node2D:
	var tel: Node2D = TELEGRAPH_SCENE.instantiate()
	fx_root.add_child(tel)
	tel.setup(self, pos, radius, damage, delay, color, style)
	return tel


## Направленный телеграф рывка (Бегун, Стражник врат, Хранитель).
func spawn_line_telegraph(origin: Vector2, dir: Vector2, length: float, width: float, delay: float, color: Color) -> Node2D:
	var lane: Node2D = LINE_TELEGRAPH_SCRIPT.new()
	fx_root.add_child(lane)
	lane.setup(origin, dir, length, width, delay, color)
	return lane


## Рунная печать под боссом в начале атаки (не наносит урон).
func spawn_cast_sigil(pos: Vector2, radius: float, color: Color, duration: float = 0.4, style: String = "ring", spikes: int = 8) -> Node2D:
	var sigil: Node2D = CAST_SIGIL_SCRIPT.new()
	fx_root.add_child(sigil)
	sigil.setup(pos, radius, color, duration, style, spikes)
	return sigil


## Обрезает длину дорожки рывка Хранителя по границе арены.
func clamp_dash_lane(origin: Vector2, dir: Vector2, desired: float) -> float:
	if not boss_active or dir.length() < 0.001:
		return desired
	var center := boss_point
	var r := maxf(90.0, arena_radius - 48.0)
	var oc := origin - center
	var d := dir.normalized()
	var b := oc.dot(d)
	var c := oc.length_squared() - r * r
	var disc := b * b - c
	if disc <= 0.0:
		return minf(desired, 160.0)
	var t_exit := -b + sqrt(disc)
	return clampf(t_exit - 24.0, 130.0, desired)


func spawn_blast(pos: Vector2, radius: float, color: Color, duration: float = 0.38) -> void:
	var blast := BLAST_SCENE.instantiate()
	fx_root.add_child(blast)
	blast.setup(pos, radius, color, duration)
	# Крупные вспышки (взрывы, умения, смерть босса) на миг подсвечивают окружение.
	if radius >= 55.0:
		make_light(blast, Vector2.ZERO, color, 0.85, radius * 2.6, 0.0)


## Всплеск частиц (искры удара, осколки, пыль, дым). Живёт сам и удаляется.
func spawn_burst(pos: Vector2, color: Color, count: int = 10, speed: float = 190.0, size: float = 1.0, lifetime: float = 0.45, gravity: Vector2 = Vector2(0, 180)) -> void:
	if fx_root == null or not is_inside_tree():
		return
	var p := CPUParticles2D.new()
	p.position = pos
	p.amount = maxi(1, count)
	p.lifetime = maxf(0.1, lifetime)
	p.one_shot = true
	p.explosiveness = 0.95
	p.randomness = 0.6
	p.texture = load("res://art/particle.svg")
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 6.0
	p.direction = Vector2(0, -1)
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.35
	p.initial_velocity_max = speed
	p.gravity = gravity
	p.scale_amount_min = 0.6 * size
	p.scale_amount_max = 1.6 * size
	p.color = color
	p.damping_min = 60.0
	p.damping_max = 120.0
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	ramp.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.85), Color(1, 1, 1, 0)])
	p.color_ramp = ramp
	p.z_index = 1
	fx_root.add_child(p)
	p.emitting = true
	_free_burst_later(p, float(p.lifetime) + 0.5)


func _free_burst_later(node: Node, delay: float) -> void:
	await get_tree().create_timer(delay).timeout
	if is_instance_valid(node):
		node.queue_free()


func spawn_impact(pos: Vector2, color: Color) -> void:
	spawn_blast(pos, randf_range(14.0, 24.0), color, 0.2)
	spawn_burst(pos, color, 4, 130.0, 0.55, 0.28, Vector2.ZERO)


func spawn_melee_arc(pos: Vector2, radius: float, color: Color, duration: float = 0.24, angle: float = 0.0, arc_deg: float = 360.0) -> void:
	var arc: Node2D = MELEE_ARC_SCRIPT.new()
	fx_root.add_child(arc)
	arc.call("setup", pos, radius, color, duration, angle, arc_deg)


func spawn_muzzle(pos: Vector2, color: Color) -> void:
	spawn_blast(pos, 16.0, color, 0.12)


func spawn_death_fx(pos: Vector2, radius: float, elite: bool) -> void:
	var color := Color(0.9, 0.75, 1.0) if elite else Color(0.8, 0.55, 0.35)
	spawn_blast(pos, radius * 2.4, color, 0.34)
	spawn_blast(pos, radius * 1.4, Color(1.0, 0.9, 0.75), 0.22)
	if elite:
		shake(4.0)


func spawn_damage_number(pos: Vector2, text: String, color: Color, size: int = 18, crit: bool = false) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size + (8 if crit else 0))
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("outline_size", 5)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size = Vector2(90, 32)
	l.position = pos - Vector2(45, 16)
	fx_root.add_child(l)
	# Число урона «выпрыгивает» с лёгким наклоном; криты — крупнее и заметнее.
	l.pivot_offset = Vector2(45, 16)
	l.scale = Vector2(0.55, 0.55) if crit else Vector2(0.75, 0.75)
	l.rotation = deg_to_rad(randf_range(-7.0, 7.0) if crit else randf_range(-3.0, 3.0))
	var tween := l.create_tween()
	tween.set_parallel(true)
	tween.tween_property(l, "scale", Vector2(1.0, 1.0), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(l, "position:y", l.position.y - (40.0 if crit else 28.0), 0.7).set_ease(Tween.EASE_OUT)
	tween.tween_property(l, "modulate:a", 0.0, 0.7).set_delay(0.15)
	tween.finished.connect(l.queue_free)


func spawn_ghost(texture: Texture2D, pos: Vector2, scale_value: Vector2, modulate_color: Color) -> void:
	var s := Sprite2D.new()
	s.texture = texture
	s.global_position = pos
	s.scale = scale_value
	s.modulate = Color(modulate_color.r, modulate_color.g, modulate_color.b, 0.35)
	fx_root.add_child(s)
	var tween := s.create_tween()
	tween.set_parallel(true)
	tween.tween_property(s, "modulate:a", 0.0, 0.3)
	tween.tween_property(s, "scale", scale_value * 0.8, 0.3)
	tween.finished.connect(s.queue_free)


func toast(text: String) -> void:
	if hud != null:
		hud.toast(text)


## Оповестить об открытых достижениях (награды пеплом забираются в профиле/кодексе).
func _notify_achievements(ids: Array) -> void:
	if ids.is_empty():
		return
	var names: Array[String] = []
	var reward_sum := 0
	for raw_id in ids:
		var def: Dictionary = Achievements.get_def(str(raw_id))
		if def.is_empty():
			continue
		names.append("«%s»" % str(def.get("name", "")))
		reward_sum += int(def.get("reward", 0))
	if names.is_empty():
		return
	Audio.sfx("legendary", -8.0, 1.18, 0.03)
	if hud != null:
		if names.size() == 1:
			hud.toast("Достижение %s! Награда %d пепла ждёт в профиле" % [names[0], reward_sum])
		else:
			hud.toast("Достижения: %s! Награды в профиле (+%d пепла)" % [", ".join(names), reward_sum])


## ---------------------------------------------------------------------------
## ПЕРЕХОДЫ
## ---------------------------------------------------------------------------

func retry_location() -> void:
	get_tree().paused = false
	GameState.restore_checkpoint()
	get_tree().reload_current_scene()


func go_to_menu() -> void:
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	GameState.abandon_run()
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


## Выйти в меню, сохранив забег. Прогресс внутри локации откатится к её началу.
func to_menu_keep_run() -> void:
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func continue_after_boss() -> void:
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	if GameState.endless_mode:
		# Бесконечная пустошь: локации идут по кругу, каждый круг усиливает врагов и награды.
		GameState.endless_depth += 1
		var next_index := GameState.location_index + 1
		if next_index >= DB.LOCATIONS.size():
			next_index = 0
			GameState.endless_cycle += 1
		GameState.location_index = next_index
		GameState.location_prepared = false
		GameState.recalc_stats()
		GameState.save_run()
		get_tree().change_scene_to_file("res://scenes/location_select.tscn")
		return
	if GameState.location_index >= DB.LOCATIONS.size() - 1:
		GameState.clear_saved_run()
		get_tree().change_scene_to_file("res://scenes/ending.tscn")
	else:
		GameState.location_index += 1
		GameState.location_prepared = false
		GameState.recalc_stats()
		GameState.save_run()
		get_tree().change_scene_to_file("res://scenes/location_select.tscn")


## Переход в бесконечный режим с финального экрана победы.
func continue_endless() -> void:
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	GameState.endless_mode = true
	GameState.endless_depth = 0
	GameState.endless_cycle = 1
	GameState.location_index = 0
	GameState.location_prepared = false
	GameState.recalc_stats()
	GameState.save_run()
	get_tree().change_scene_to_file("res://scenes/location_select.tscn")


func _exit_tree() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

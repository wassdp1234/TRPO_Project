extends Area2D
## Снаряд игрока или врага. Умеет рикошетить (нож Мародёра) и взрываться
## по площади при попадании (искра Аскета).

var game: Node
var vel := Vector2.ZERO
var damage := 0.0
var crit := false
var team := "enemy"
var pierce := 0
var ttl := 2.0
var radius := 8.0
var color := Color.WHITE
var spin := 0.0
var hit_ids := {}
var dead := false
## Рикошет: сколько ещё целей облетит снаряд и куда прыгать.
var bounces := 0
var bounce_range := 280.0
var bounce_damage := 0.0
var bounce_mult := 0.85
## Взрыв по площади при попадании.
var splash_radius := 0.0
var splash_damage := 0.0
## «Цепная молния» (эволюция Аскета): сколько соседей задевает разряд после взрыва.
var chain := 0

var sprite: Sprite2D
var collision: CollisionShape2D


func _ready() -> void:
	sprite = $Sprite
	collision = $Collision
	body_entered.connect(_on_body_entered)
	game = get_tree().get_first_node_in_group("game")


func setup(cfg: Dictionary) -> void:
	position = cfg.get("pos", Vector2.ZERO)
	team = str(cfg.get("team", "enemy"))
	damage = float(cfg.get("damage", 5.0))
	crit = bool(cfg.get("crit", false))
	pierce = int(cfg.get("pierce", 0))
	ttl = float(cfg.get("ttl", 2.0))
	radius = float(cfg.get("radius", 8.0))
	color = cfg.get("color", Color.WHITE)
	spin = float(cfg.get("spin", 0.0))
	bounces = int(cfg.get("bounces", 0))
	bounce_range = float(cfg.get("bounce_range", 280.0))
	bounce_damage = float(cfg.get("bounce_damage", 0.0))
	bounce_mult = float(cfg.get("bounce_mult", 0.85))
	splash_radius = float(cfg.get("splash_radius", 0.0))
	splash_damage = float(cfg.get("splash_damage", 0.0))
	chain = int(cfg.get("chain", 0))
	var dir: Vector2 = cfg.get("dir", Vector2.RIGHT)
	vel = dir.normalized() * float(cfg.get("speed", 500.0))
	rotation = dir.angle()
	if team == "enemy":
		add_to_group("enemy_projectiles")
	else:
		add_to_group("player_projectiles")

	collision_mask = 2 if team == "player" else 1
	var circle := CircleShape2D.new()
	circle.radius = radius
	collision.shape = circle

	var tex_path := str(cfg.get("texture", "res://art/proj_orb.svg"))
	if ResourceLoader.exists(tex_path):
		sprite.texture = load(tex_path)
	sprite.modulate = color
	var s := clampf(radius / 9.0, 0.7, 1.6)
	sprite.scale = Vector2(s, s)
	queue_redraw()


func _physics_process(delta: float) -> void:
	global_position += vel * delta
	ttl -= delta
	sprite.rotation += spin * delta
	if ttl <= 0.0:
		queue_free()


func _on_body_entered(body: Node) -> void:
	if dead or not is_instance_valid(body):
		return
	var id := body.get_instance_id()
	if hit_ids.has(id):
		return
	if team == "player":
		if not body.is_in_group("targetable") or not body.has_method("take_damage"):
			return
		hit_ids[id] = true
		body.take_damage(damage, crit, vel.normalized())
		if game != null and is_instance_valid(game):
			game.spawn_impact(global_position, color)
			# «Раскол» (легендарная призма): крит задевает врагов рядом с целью.
			if crit and GameState.has_legendary("prism") and game.has_method("damage_enemies_in_radius"):
				game.damage_enemies_in_radius(global_position, 90.0, damage * 0.35, id)
				game.spawn_burst(global_position, color, 6, 190.0, 0.7, 0.3, Vector2.ZERO)
			if splash_radius > 0.0:
				game.spawn_blast(global_position, splash_radius, color, 0.32)
				if game.has_method("damage_enemies_in_radius"):
					game.damage_enemies_in_radius(global_position, splash_radius, splash_damage, id)
				# «Цепная молния»: после взрыва разряд перескакивает на соседних врагов.
				if chain > 0 and game.has_method("chain_lightning"):
					game.chain_lightning(global_position, id, splash_damage * 1.15, chain, 270.0)
				dead = true
				queue_free()
				return
		if bounces > 0 and _try_bounce(id):
			return
		pierce -= 1
		if pierce < 0:
			dead = true
			queue_free()
	else:
		if not body.is_in_group("player") or not body.has_method("take_damage"):
			return
		body.take_damage(damage)
		if game != null and is_instance_valid(game):
			game.spawn_impact(global_position, color)
		dead = true
		queue_free()


## Ищет ближайшую новую цель в радиусе рикошета и перенаправляет нож.
func _try_bounce(from_id: int) -> bool:
	if game == null or not is_instance_valid(game):
		return false
	var best: Node2D = null
	var best_dist := bounce_range * bounce_range
	for node in get_tree().get_nodes_in_group("targetable"):
		if not is_instance_valid(node):
			continue
		var nid: int = node.get_instance_id()
		if nid == from_id or hit_ids.has(nid):
			continue
		if node.has_method("is_targetable") and not node.is_targetable():
			continue
		var d: float = global_position.distance_squared_to(node.global_position)
		if d < best_dist:
			best_dist = d
			best = node
	if best == null:
		return false
	var dir := (best.global_position - global_position).normalized()
	var speed := vel.length()
	vel = dir * speed
	rotation = dir.angle()
	bounces -= 1
	if bounce_damage > 0.0:
		damage = bounce_damage
		bounce_damage *= bounce_mult
	ttl = maxf(ttl, 0.9)
	game.spawn_impact(global_position, color)
	return true


func _draw() -> void:
	draw_circle(Vector2.ZERO, radius + 4.0, Color(color.r, color.g, color.b, 0.12))

extends Area2D
## Снаряд игрока или врага.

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
	var dir: Vector2 = cfg.get("dir", Vector2.RIGHT)
	vel = dir.normalized() * float(cfg.get("speed", 500.0))
	rotation = dir.angle()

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
	if not is_instance_valid(body):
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
		pierce -= 1
		if pierce < 0:
			queue_free()
	else:
		if not body.is_in_group("player") or not body.has_method("take_damage"):
			return
		body.take_damage(damage)
		if game != null and is_instance_valid(game):
			game.spawn_impact(global_position, color)
		queue_free()


func _draw() -> void:
	draw_circle(Vector2.ZERO, radius + 4.0, Color(color.r, color.g, color.b, 0.12))

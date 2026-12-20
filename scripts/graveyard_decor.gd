extends Node2D
## Hand-composed starting cemetery and repeated, seeded family plots.
## All positions are ground contact points, so tall paper scenery has stable feet.
const ATLAS_DATA := preload("res://scripts/graveyard_atlas.gd")
const ATLAS := preload("res://art/graveyard/atlas.png")
const SHADOW := preload("res://art/graveyard/shadow.svg")
const TOMBS := ["headstone", "tablet", "cross", "obelisk", "broken_stone"]
const TREES := ["oak", "dead_tree", "cypress"]
var game: Node
var random := RandomNumberGenerator.new()
var depth_items: Array[Dictionary] = []
var textures: Dictionary = {}
var elapsed := 0.0
var ambient_clock := 0.0
var moving_trees: Array[Dictionary] = []
var moving_lights: Array[Dictionary] = []
var glow_material := CanvasItemMaterial.new()


func build(owner_game: Node) -> void:
	game = owner_game
	random.seed = 19027
	glow_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_build_awakening_court()
	_build_route_plots()
	_build_final_gate()
	depth_items.sort_custom(func(a:Dictionary,b:Dictionary)->bool: return a.anchor.y<b.anchor.y)
	for item in depth_items:
		move_child(item.sprite,-1)


func _prop(id: String, at: Vector2, factor := 1.0, rotation_angle := 0.0, ground := false, collides := false) -> Sprite2D:
	var region: Array=ATLAS_DATA.REGIONS[id]
	if not textures.has(id):
		var cutout:=AtlasTexture.new()
		cutout.atlas=ATLAS
		cutout.region=Rect2(float(region[0]),float(region[1]),float(region[2]),float(region[3]))
		cutout.filter_clip=true
		textures[id]=cutout
	var tex: Texture2D = textures[id]
	var original_size:=Vector2(float(region[4]),float(region[5]))
	var extent := original_size * factor
	var shadow := Sprite2D.new()
	shadow.texture = SHADOW
	shadow.position = at + Vector2(0, 3)
	shadow.scale = Vector2(maxf(.18,extent.x / 110.0), maxf(.18,minf(.85,extent.y / 220.0)))
	shadow.z_as_relative = false
	shadow.z_index = -7
	add_child(shadow)
	var sprite := Sprite2D.new()
	sprite.texture = tex
	sprite.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	sprite.position = at
	sprite.offset = Vector2(0,0) if ground else Vector2(0,-original_size.y*.5+4)
	sprite.scale = Vector2.ONE * factor
	sprite.rotation = rotation_angle
	sprite.z_as_relative = false
	sprite.z_index = -6 if ground else -4
	add_child(sprite)
	if id in ["lantern","ghostlight"]:
		var glow := Sprite2D.new()
		glow.texture = game.glow_tex
		glow.position = at-Vector2(0,original_size.y*.68*factor)
		glow.scale = Vector2.ONE*(.64*factor)
		glow.material = glow_material
		glow.modulate = Color(.39,.73,.60,.23) if id=="ghostlight" else Color(.96,.62,.27,.25)
		glow.z_as_relative = false
		glow.z_index = -3
		add_child(glow)
		moving_lights.append({"sprite":glow,"at":at,"alpha":glow.modulate.a,"phase":random.randf_range(0,TAU)})
	if id in TREES:
		moving_trees.append({"sprite":sprite,"at":at,"angle":rotation_angle,"phase":random.randf_range(0,TAU)})
	if not ground:
		depth_items.append({"sprite":sprite,"anchor":at,"extent":extent})
	if collides or (id in ["fence","pillar"] and game.route_distance_at(at)>170):
		var body := StaticBody2D.new()
		body.position=at-Vector2(0,7)
		body.collision_layer=8
		body.collision_mask=0
		var shape := CollisionShape2D.new()
		if id=="fence":
			var rail:=RectangleShape2D.new()
			rail.size=Vector2(extent.x-8,14)
			shape.shape=rail
		else:
			var circle := CircleShape2D.new()
			circle.radius=clampf(extent.x*.16,12,37)
			shape.shape=circle
		body.add_child(shape)
		add_child(body)
	return sprite


func _moss(at: Vector2, factor: float, angle: float) -> void:
	var patch := Sprite2D.new()
	patch.texture = preload("res://art/graveyard/moss_patch.svg")
	patch.position = at
	patch.scale = Vector2.ONE*factor
	patch.rotation = angle
	patch.modulate.a = .58
	patch.z_as_relative = false
	patch.z_index = -8
	add_child(patch)


func _at(id: String, offset: Vector2, factor := 1.0, angle := 0.0, flat := false) -> Sprite2D:
	return _prop(id,game.spawn_point+offset,factor,angle,flat)


func _build_awakening_court() -> void:
	# Player emerges in an open burial plot. Leave a broad path to the east.
	_at("open_grave",Vector2(0,13),.94,0,true)
	_at("headstone",Vector2(0,-42),.82)
	var lid := _at("coffin_lid",Vector2(0,13),.77,0.0,true)
	lid.z_index = -5
	var opening := create_tween().set_parallel()
	opening.tween_property(lid,"position",game.spawn_point+Vector2(-91,20),.68).set_delay(.08).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	opening.tween_property(lid,"rotation",-.32,.68).set_delay(.08).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_at("flowers",Vector2(-50,-45),.70)
	_at("flowers",Vector2(56,-37),.68)
	_at("crypt",Vector2(-330,-95),1.04)
	_at("statue",Vector2(-203,-110),.94)
	_at("bench",Vector2(-340,69),.93)
	_at("dead_tree",Vector2(-486,56),1.18)
	_at("oak",Vector2(455,-55),1.10)
	_at("cypress",Vector2(-112,-142),.91)
	_at("cypress",Vector2(124,-150),.87)
	_at("cypress",Vector2(370,268),1.03)
	_at("oak",Vector2(-430,304),1.13)
	_at("ghostlight",Vector2(-122,76),.88)
	_at("ghostlight",Vector2(119,77),.88)
	_at("lantern",Vector2(315,-127),.80)
	_at("lantern",Vector2(315,142),.80)
	_at("bench",Vector2(298,207),.85)
	# Fences surround the plot but the right-hand gate and approach stay open.
	for x in [-420,-260,-100,60,220]:
		_at("fence",Vector2(x,285),1.0)
	for x in [295,455]:
		_at("fence",Vector2(x,-220),1.0)
	for x in [-500,-340,-180,-20,140,300]:
		_at("pillar",Vector2(x,287),.91)
	for offset in [Vector2(-375,130),Vector2(-246,162),Vector2(-90,181),Vector2(92,184),Vector2(238,164),Vector2(-236,-88),Vector2(440,170),Vector2(-390,-32)]:
		_moss(game.spawn_point+offset,random.randf_range(.62,1.08),random.randf_range(-.18,.18))
	# Smaller burial rows leave the central open area clear for combat.
	var stones := [Vector2(-230,154),Vector2(-130,162),Vector2(-27,169),
		Vector2(84,166),Vector2(182,153),Vector2(-335,142),
		Vector2(236,-130),Vector2(146,-112),Vector2(517,148),Vector2(472,190)]
	for i in stones.size():
		var id: String = TOMBS[i%TOMBS.size()]
		_at(id,stones[i],random.randf_range(.66,.88),random.randf_range(-.035,.035))
		_at("flowers",stones[i]+Vector2(21,8),random.randf_range(.45,.65))
	for i in 24:
		var offset := Vector2(random.randf_range(-520,560),random.randf_range(-290,310))
		if absf(offset.y)<92 and offset.x>-135:
			continue
		_at("grass" if i%3 else "rubble",offset,random.randf_range(.42,.82),random.randf_range(-.1,.1))


func _valid_plot(at: Vector2, margin: float) -> bool:
	return at.distance_to(game.spawn_point)>570 and at.distance_to(game.boss_point)>game.arena_radius+55 		and at.distance_to(game.camp_point)>260 and not game._near_poi(at,margin) 		and at.x>110 and at.x<game.world_size.x-110 and at.y>140 and at.y<game.world_size.y-100


func _build_route_plots() -> void:
	var s := 680.0
	var index := 0
	while s<game.route_length-game.arena_radius-250:
		# Two small plots per segment, each with a front row of stones.
		for side in [-1.0,1.0]:
			var center: Vector2=game._route_side_point(s,side*random.randf_range(255,370))
			if not _valid_plot(center,145):
				continue
			_moss(center,random.randf_range(.72,1.18),random.randf_range(-.3,.3))
			var tangent: Vector2=game.route_tangent_at(s)
			var normal: Vector2=game.route_normal_at(s)
			for j in 3:
				var pos := center+tangent*(j-1)*90
				if _valid_plot(pos,90):
					_prop(TOMBS[(index+j)%TOMBS.size()],pos,random.randf_range(.67,.93),random.randf_range(-.05,.05))
					_prop("flowers" if j%2==0 else "grass",pos+Vector2(29,9),random.randf_range(.4,.65))
			var tree_at: Vector2 = center+normal*side*135+tangent*104
			if _valid_plot(tree_at,160):
				_prop(TREES[(index+int(side+1))%TREES.size()],tree_at,random.randf_range(.88,1.16),0,false,true)
			if index%3==0:
				_prop("fence",center+normal*side*75,.94)
				_prop("pillar",center+normal*side*75+Vector2(73,0),.75)
			if index%4==0:
				_prop("ghostlight",center-tangent*145,.80)
			elif index%4==1:
				_prop("statue",center-tangent*132,.84)
			elif index%4==2:
				_prop("bench",center-tangent*143,.9)
			if index%5==2:
				var crypt_at: Vector2 = center+normal*side*172-tangent*105
				if _valid_plot(crypt_at,220):
					_prop("crypt",crypt_at,.94,0,false,true)
		for j in 5:
			var pos: Vector2=game._route_side_point(s+random.randf_range(-180,180),random.randf_range(-520,520))
			if _valid_plot(pos,70) and game.route_distance_at(pos)>145:
				_prop(["grass","flowers","rubble"][j%3],pos,random.randf_range(.5,.85),random.randf_range(-.12,.12))
		s+=360
		index+=1


func _build_final_gate() -> void:
	var p: Vector2=game.boss_point
	_prop("gate",p+Vector2(-game.arena_radius+25,-25),1.10)
	for side in [-1.0,1.0]:
		_prop("crypt",p+Vector2(130,side*(game.arena_radius-25)),1.0)
		_prop("obelisk",p+Vector2(-170,side*(game.arena_radius-95)),1.17)
		_prop("ghostlight",p+Vector2(-230,side*165),.88)
		_prop("cypress",p+Vector2(320,side*325),1.10)
		for i in 4:
			_prop("headstone",p+Vector2(-80+i*105,side*(game.arena_radius-40)),.87)


func _process(delta: float) -> void:
	ambient_clock+=delta
	if not is_instance_valid(game) or not is_instance_valid(game.player):
		return
	var feet: Vector2=game.player.global_position+Vector2(0,23)
	for tree in moving_trees:
		if tree.at.distance_squared_to(feet)<1050.0*1050.0:
			tree.sprite.rotation=tree.angle+sin(ambient_clock*1.35+tree.phase)*.008
	for light in moving_lights:
		if light.at.distance_squared_to(feet)<1000.0*1000.0:
			light.sprite.modulate.a=light.alpha*(.92+.08*sin(ambient_clock*2.7+light.phase))
	elapsed+=delta
	if elapsed<.055:
		return
	elapsed=0.0
	for item in depth_items:
		var sprite: Sprite2D=item.sprite
		var at: Vector2=item.anchor
		var extent: Vector2=item.extent
		if absf(at.x-feet.x)>1000 or absf(at.y-feet.y)>800:
			continue
		sprite.z_index=3 if at.y>feet.y+8 and extent.y>50 else -4
		var covers := at.y>feet.y and at.y-feet.y<extent.y and absf(at.x-feet.x)<extent.x*.43
		sprite.modulate.a=lerpf(sprite.modulate.a,(.46 if extent.y>150 else .70) if covers else 1.0,.38)

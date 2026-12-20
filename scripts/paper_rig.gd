extends SubViewport

# Each joint has a local origin. Artwork coordinates are in design pixels.
var joints := {}
var limbs: Array[Line2D] = []
var hero := ""
var clock := 0.0
var preview := false
var art: Dictionary
var root_joint: Node2D
var preview_target: Control
var preview_facing := 0.0
var preview_side := 1.0
var preview_parts: Array[Dictionary] = []
var preview_mouse := Vector2.ZERO

func build(id: String, look: Dictionary, target: CanvasItem, showcase := false) -> void:
	preview = showcase
	if preview and target is Control:
		preview_target = target
		if not preview_target.gui_input.is_connected(_preview_input):
			preview_target.gui_input.connect(_preview_input)
	preview_parts.clear()
	preview_facing = 0.0
	hero = id
	transparent_bg = true
	disable_3d = true
	render_target_update_mode = UPDATE_ALWAYS
	size = Vector2i.ONE * (672 if preview else 448)
	if root_joint:
		root_joint.free()
	joints.clear()
	limbs.clear()
	root_joint = Node2D.new()
	add_child(root_joint)
	root_joint.scale = Vector2.ONE * (3.55 if preview else 2.0)
	root_joint.position = Vector2(size) * 0.5 - Vector2(58, 76) * root_joint.scale if preview else Vector2(108, 72)
	art = HeroAppearance.layers(id,look)
	var upper := joint("upper",root_joint,Vector2(58,100))
	var head := joint("head",upper,Vector2(0,-32))
	layer("cape",upper,Vector2(56,73),Vector2(58,100),-6)
	if art.has("back"):
		layer("back",head,Vector2(58,34),Vector2(58,68),-2)
	layer("ears",head,Vector2(58,53),Vector2(58,68),1)
	for i in 2:
		var arm := Line2D.new()
		arm.width = 8
		arm.default_color = Color("5b2036")
		arm.z_index = -1
		arm.begin_cap_mode = Line2D.LINE_CAP_ROUND
		arm.end_cap_mode = Line2D.LINE_CAP_ROUND
		arm.joint_mode = Line2D.LINE_JOINT_ROUND
		arm.antialiased = true
		upper.add_child(arm)
		joints["arm"+str(i)] = arm
		var line := Line2D.new()
		line.width = 10.5
		line.antialiased = true
		line.joint_mode = Line2D.LINE_JOINT_ROUND
		line.default_color = Color("3b3550")
		line.z_index = -4
		line.begin_cap_mode = Line2D.LINE_CAP_ROUND
		line.end_cap_mode = Line2D.LINE_CAP_ROUND
		root_joint.add_child(line)
		limbs.append(line)
		layer("boot",root_joint,Vector2.ZERO,Vector2.ZERO,-3+i,"boot"+str(i))
		layer("shoulder",upper,Vector2.ZERO,Vector2.ZERO,2,"shoulder"+str(i))
		layer("grip" if i == 0 else "glove",upper,Vector2.ZERO,Vector2.ZERO,3,"hand"+str(i))
	layer("body",upper,Vector2(58,100),Vector2(58,100),0)
	layer("belt",upper,Vector2(58,104),Vector2(58,100),0)
	layer("collar",upper,Vector2(58,73),Vector2(58,100),0)
	layer("face",head,Vector2(58,58),Vector2(58,68),1)
	layer("hair",head,Vector2(58,38),Vector2(58,68),1)
	layer("brows",head,Vector2(58,54),Vector2(58,68),1)
	layer("eyes",head,Vector2(58,62),Vector2(58,68),1)
	layer("mouth",head,Vector2(58,73),Vector2(58,68),1)
	layer("weapon",joints.hand0,Vector2.ZERO,Vector2.ZERO,-1)
	target.material = preload("res://art/paper_hero_composite.tres")
	pose(0,0,0,0,0)

func joint(key: String, parent: Node2D, pos: Vector2) -> Node2D:
	var node := Node2D.new()
	node.name = key
	parent.add_child(node)
	node.position = pos
	joints[key] = node
	return node

func layer(key: String, parent: Node2D, pivot: Vector2, origin: Vector2, depth: int, alias := "") -> void:
	var node := joint(key if alias.is_empty() else alias,parent,pivot-origin)
	node.z_index = depth
	var img := Image.new()
	var source := '<svg xmlns="http://www.w3.org/2000/svg" width="800" height="800" viewBox="%f %f 200 200"><g stroke="#191324" stroke-width="1.15" stroke-linejoin="round" stroke-linecap="round">%s</g></svg>' % [pivot.x-100,pivot.y-100,art[key]]
	img.load_svg_from_string(source)
	var bounds := img.get_used_rect().grow(28)
	var cropped := img.get_region(bounds)
	cropped.generate_mipmaps()
	var part := Sprite2D.new()
	part.texture = ImageTexture.create_from_image(cropped)
	part.position = (Vector2(bounds.position)+Vector2(bounds.size)*0.5-Vector2.ONE*400)/4
	part.scale = Vector2.ONE/4
	part.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if key in ["cape", "back", "body", "face", "hair", "ears", "boot", "glove", "grip", "shoulder", "weapon"]:
		part.material = preload("res://art/paper_hero_layer.tres")
	elif key in ["eyes", "mouth", "brows", "belt", "collar"]:
		part.material = preload("res://art/paper_detail.tres")
	node.add_child(part)
	if preview:
		var separation := 0.3
		if key == "cape":
			separation = 0.1
		elif key in ["face", "ears", "hair", "back", "brows", "eyes", "mouth"]:
			separation = 0.65
		elif key in ["weapon", "grip", "glove"]:
			separation = 0.6
		preview_parts.append({"sprite": part, "origin": part.position, "separation": separation})

func _preview_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		preview_side *= -1.0

func _process(delta: float) -> void:
	clock += delta
	if preview:
		# Continuous animation, including a gradual transition into and out of steps.
		var t := fmod(clock, 8.0)
		var pace := smoothstep(2.0,2.4,t)*(1-smoothstep(5.2,5.6,t))
		var strike := clampf(1.0 - (t - 6.1) * 2.1, 0, 1) if t > 6.1 else 0.0
		if is_instance_valid(preview_target):
			var cursor := preview_target.get_local_mouse_position()
			var rect := Rect2(Vector2.ZERO, preview_target.size)
			var direction := cursor / preview_target.size * 2.0 - Vector2.ONE if rect.has_point(cursor) else Vector2.ZERO
			preview_mouse = preview_mouse.lerp(direction, 1.0 - exp(-delta * 9.0))
			for entry in preview_parts:
				entry.sprite.position = entry.origin - preview_mouse * entry.separation
		var look := clampf(preview_mouse.x * .8 + preview_side * .35, -1.0, 1.0)
		preview_facing = lerpf(preview_facing, look, 1.0 - exp(-delta * 10.0))
		pose(clock * 10.0, pace, strike, 0, 0, preview_facing, preview_facing)


func pose(p: float, speed: float, attack: float, hurt: float, dash: float, look := 0.0, travel := 0.0) -> void:
	var run := smoothstep(.45,1.0,speed)
	var amount := smoothstep(0,.52,speed)
	var swing := sin(p)*amount
	var breath := sin(clock*3.1)
	var bounce := cos(2*p)*amount
	var strike := pow(sin(PI * clampf(attack, 0.0, 1.0)), 1.35)
	var lift := bounce*(1.1+run*1.1)-run*1.25+breath*(1-amount)*0.85
	var lean := look * (run * .045 + dash * .10 + strike * .06 - hurt * .08)
	joints.upper.position = Vector2(58 + look * 1.4, 100 + lift)
	joints.upper.rotation = lean
	joints.head.rotation = -.6*lean + swing*.023 + .018*sin(clock*2.4)*(1-amount)
	joints.head.position = Vector2(look * 1.6, -32 - .4 * bounce)
	joints.eyes.position.x = look * 4.0
	joints.brows.position.x = look * 3.1
	joints.mouth.position.x = look * 2.6
	joints.collar.position.x = look * 1.8
	joints.belt.position.x = look * .8
	# Hair and face now share the head transform; the hairline cannot pull apart.
	joints.cape.rotation = look * (.23 * speed + .13 * dash) + .032 * sin(clock * 3.4) + .05 * sin(2 * p - .9) * amount
	joints.cape.scale.y = .96+.018*sin(clock*3.5)-.12*speed
	var blink := smoothstep(.0,.11,absf(fmod(clock+1.1,3.8)-1.9))
	joints.eyes.scale.y = maxf(.08,minf(blink,1-hurt*.9-strike*.22))
	joints.brows.position.y = -14+strike*1.5+hurt
	joints.mouth.scale.y = 1+strike*.20-hurt*.30
	joints.mouth.position.y = 5
	for i in 2:
		var side := 1.0 if i==0 else -1.0
		var cycle := fposmod(p/TAU+.25+i*.5,1.0)
		# Eased contact and recovery have zero velocity at the ends of each stride.
		var air := maxf(0,(cycle-.5)*2)
		var reach := cos(cycle * TAU) * lerpf(.34, 1.0, absf(travel))
		var foot := Vector2(58+side*lerpf(10.0,5.0,amount)+amount*reach*(8+run*5),123-amount*pow(sin(air*PI),2.0)*(8+run*6))
		var boot: Node2D = joints["boot"+str(i)]
		boot.position = foot
		boot.scale = Vector2(1.09 if i==0 else -1.09, 1.04)
		boot.rotation = amount*(-reach*.24+sin(air*PI)*.12) + side*.025
		var hip := Vector2(58+side*8,103+lift)
		limbs[i].points = PackedVector2Array([hip,hip.lerp(foot,.5)+Vector2(2+sin(air*PI)*2,0),foot])
		var hand: Node2D = joints["hand"+str(i)]
		hand.position = Vector2(30+strike*3,-10-absf(swing)*3) if i==0 else Vector2(-22-swing*9-strike*4,1-absf(swing)*5)
		hand.position.x += look * (2.5 + strike * 3.0)
		hand.rotation = .05 * swing * side + look * .055

	joints.weapon.rotation = .10+swing*.05+strike*.70 if hero in ["knight","scavenger"] else -.12*strike
	joints.weapon.scale.y = 1.0-.12*strike if hero=="knight" else 1.0
	if hero=="ranger":
		joints.hand0.position.x += strike*7
		joints.hand1.position.x += strike*20
	elif hero=="bellringer":
		joints.weapon.rotation += .65*strike
	if hero=="ascetic":
		joints.weapon.position = Vector2(13,-6+sin(clock*4)*3)
	for i in 2:
		var shoulder := Vector2((19.0 if i == 0 else -19.0) + look * 1.6, -13)
		joints["shoulder"+str(i)].position = shoulder
		joints["arm"+str(i)].points = PackedVector2Array([shoulder,joints["hand"+str(i)].position])

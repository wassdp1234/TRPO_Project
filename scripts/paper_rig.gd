extends SubViewport

# Each joint has a local origin. Artwork coordinates are in design pixels.
var joints := {}
var limbs: Array[Line2D] = []
var hero := ""
var clock := 0.0
var preview := false
var art: Dictionary
var root_joint: Node2D

func build(id: String, look: Dictionary, target: CanvasItem, showcase := false) -> void:
	preview = showcase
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
	root_joint.scale = Vector2.ONE * (3 if preview else 2)
	root_joint.position = Vector2(54,36)*root_joint.scale
	art = HeroAppearance.layers(id,look)
	var upper := joint("upper",root_joint,Vector2(58,100))
	var head := joint("head",upper,Vector2(0,-32))
	layer("cape",upper,Vector2(56,73),Vector2(58,100),-6)
	if int(look.get("hair",0)) == 1:
		layer("back",head,Vector2(58,34),Vector2(58,68),-5)
	for i in 2:
		var arm := Line2D.new()
		arm.width = 14
		arm.default_color = Color("281c33")
		arm.z_index = -1
		upper.add_child(arm)
		joints["arm"+str(i)] = arm
		var line := Line2D.new()
		line.width = 15
		line.default_color = Color("201628")
		line.z_index = -4
		line.begin_cap_mode = Line2D.LINE_CAP_ROUND
		line.end_cap_mode = Line2D.LINE_CAP_ROUND
		root_joint.add_child(line)
		limbs.append(line)
		layer("boot",root_joint,Vector2.ZERO,Vector2.ZERO,-3+i,"boot"+str(i))
		layer("glove",upper,Vector2.ZERO,Vector2.ZERO,2,"hand"+str(i))
	layer("body",upper,Vector2(58,100),Vector2(58,100),0)
	for key in ["face","mouth","eyes","brows","hair"]:
		var anchor := Vector2(58,32) if key == "hair" else Vector2(65,51)
		layer(key,head,anchor,Vector2(58,68),1)
	layer("weapon",joints.hand0,Vector2.ZERO,Vector2.ZERO,0)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://art/paper_edge.gdshader")
	target.material = mat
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
	var source := '<svg xmlns="http://www.w3.org/2000/svg" width="600" height="600" viewBox="%f %f 200 200"><g stroke="#191324" stroke-width="4" stroke-linejoin="round" stroke-linecap="round">%s</g></svg>' % [pivot.x-100,pivot.y-100,art[key]]
	img.load_svg_from_string(source)
	var bounds := img.get_used_rect()
	var part := Sprite2D.new()
	part.texture = ImageTexture.create_from_image(img.get_region(bounds))
	part.position = (Vector2(bounds.position)+Vector2(bounds.size)*0.5-Vector2.ONE*300)/3
	part.scale = Vector2.ONE/3
	part.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	node.add_child(part)

func _process(delta: float) -> void:
	clock += delta
	if preview:
		var t := fmod(clock,8.0)
		var pace := smoothstep(2.0,2.4,t)*(1-smoothstep(5.2,5.6,t))
		pose(t*15,pace,clampf(1-(t-6.1)*3,0,1) if t>6.1 else 0,0,0)

func pose(p: float, speed: float, attack: float, hurt: float, dash: float) -> void:
	var run := smoothstep(.45,1.0,speed)
	var amount := smoothstep(0,.52,speed)
	var swing := sin(p)*amount
	var breath := sin(clock*3.1)
	var bounce := cos(2*p)*amount
	var strike := sin(PI*attack)
	var lift := bounce*(1.7+run*1.6)-run*2+breath*(1-amount)*1.6
	var lean := run*.088 + dash*.22 + strike*.11 - hurt*.18
	joints.upper.position = Vector2(58,100+lift)
	joints.upper.rotation = lean
	joints.head.rotation = -.48*lean + swing*.038 + .032*sin(clock*2.4)*(1-amount)
	joints.head.position.y = -32-.8*bounce
	joints.hair.rotation = -.05*sin(2*p-.6)*amount-.085*dash
	joints.hair.position.y = -36+1.5*amount*sin(2*p-.7)
	joints.cape.rotation = .44*speed+.26*dash+.08*sin(clock*4)+.12*sin(2*p-.9)*amount
	joints.cape.scale.y = .92+.035*sin(clock*5)-.22*speed
	var blink := smoothstep(.0,.075,absf(fmod(clock+1.1,3.8)-1.9))
	joints.eyes.scale.y = maxf(.08,minf(blink,1-hurt*.9-strike*.22))
	joints.brows.position.y = -17+strike*3+hurt*2
	joints.mouth.scale.y = 1+strike*.35-hurt*.55
	joints.mouth.position.y = -17-(joints.mouth.scale.y-1)*12
	for i in 2:
		var side := 1.0 if i==0 else -1.0
		var cycle := fposmod(p/TAU+.25+i*.5,1.0)
		# Constant backwards travel during contact, eased recovery in the air.
		var air := maxf(0,(cycle-.5)*2)
		var reach := 1-4*cycle if cycle<.5 else -cos(air*PI)
		var foot := Vector2(58+side*11*(1-amount)+amount*reach*(13+run*9),128-amount*sin(air*PI)*(11+run*8)-run*maxf(0,absf(reach)-.75)*12)
		var boot: Node2D = joints["boot"+str(i)]
		boot.position = foot
		boot.rotation = amount*(-reach*.38+sin(air*PI)*.22)
		var hip := Vector2(58+side*8,103+lift)
		limbs[i].points = PackedVector2Array([hip,hip.lerp(foot,.5)+Vector2(4+sin(air*PI)*3,0),foot])
		var hand: Node2D = joints["hand"+str(i)]
		hand.position = Vector2(35+strike*3,-6-absf(swing)*5) if i==0 else Vector2(-30-swing*18-strike*7,-2-absf(swing)*10)
		hand.rotation = .1*swing*side

	joints.weapon.rotation = .3+swing*.08+strike*.83 if hero in ["knight","scavenger"] else -.12*strike
	joints.weapon.scale.y = 1.0-.25*strike if hero=="knight" else 1.0
	if hero=="ranger":
		joints.hand0.position.x += strike*7
		joints.hand1.position.x += strike*20
	elif hero=="bellringer":
		joints.weapon.rotation += .65*strike
	if hero=="ascetic":
		joints.weapon.position = Vector2(13,-6+sin(clock*4)*3)
	for i in 2:
		var shoulder := Vector2(17 if i==0 else -17,-20)
		joints["arm"+str(i)].points = PackedVector2Array([shoulder,joints["hand"+str(i)].position])

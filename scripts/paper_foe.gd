extends Node2D

# Each drawing is centred at its own pivot. Textures are shared by all
# instances, including the paper rims behind the articulated pieces.
static var sheets := {}
const INK := "201528"
const BONE := "ffe9bd"
const GOLD := "ffbf52"
const COATS := {
	"runner":"bf2651", "skeleton":"368783", "bomber":"ac4129",
	"brute":"ad5333", "bulwark":"3f689c", "mortar":"82538e",
	"shaman":"357762", "elite":"922150", "colossus":"8b302f",
	"engine":"a55133", "keeper":"53479c", "architect":"206073"
}
var kind: String
var boss := false
var goo := false
var parts := {}
var phase := 0.0
var pace := 0.0
var time := 0.0
var facing := 1.0

static func path(d: String, color: String, width := 1.6) -> String:
	return '<path fill="#%s" stroke="#201528" stroke-width="%s" d="%s"/>' % [color,width,d]

static func dot(x: float,y: float,r: float,c: String) -> String:
	return '<circle cx="%s" cy="%s" r="%s" fill="#%s"/>' % [x,y,r,c]

static func drawing(id: String) -> Dictionary:
	if id in ["gear","executioner","warden","enemy_elite"]:
		var base: Dictionary = drawing({"gear":"mortar","executioner":"brute","warden":"keeper","enemy_elite":"bulwark"}[id])
		match id:
			"gear":
				base.head+=path("M-12 -17 L-13 -23 L-7 -22 L-5 -28 H2 L4 -23 L10 -25 L13 -18Z",GOLD)+dot(0,-20,5,INK)+dot(0,-20,3,"66eaff")
				base.back+=path("M-13 8 L-23 6 L-22 0 L-29 -2 L-27 -9 L-21 -10 L-22 -16 L-14 -18 L-11 -12 L-5 -9Z","de8746")
			"executioner":
				base.gear=path("M-2 12 V-24 H2 V12Z","bc7b52")+path("M-3 -21 Q9 -17 13 -25 Q19 -14 12 -5 Q6 -13 -3 -12Z","cfb9ed")+path("M12 -19 Q15 -15 12 -10 L10 -13Z","ffffff",0)
				base.head+=path("M-16 -12 L0 -27 L15 -12 L2 -15 L-2 -10 L-6 -15Z","95204b")
			"warden":
				base.gear=path("M-2 15 V-24 H2 V15Z",GOLD)+path("M-8 -16 L-5 -24 L1 -30 L8 -23 L9 -16 L0 -9Z","872459")+dot(1,-20,4,"fff5a2")
			"enemy_elite":
				base.head+=path("M-16 -23 L-6 -17 L0 -27 L7 -18 L15 -23 L12 -12 H-12Z",GOLD)
				base.gear+=path("M-6 0 L0 -8 L6 0 L0 7Z","ff453a")
		return base
	var coat: String = COATS.get(id,"8053af")
	var eyes := "ff6347"
	var trim := GOLD
	var hood := "M-16 0 Q-21 -12 -10 -19 Q-3 -25 9 -20 Q19 -15 17 0 L12 6 H-11Z"
	var mask := path("M-11 -7 Q3 -14 14 -8 L13 1 Q4 8 -10 1Z",INK)
	var hat := ""
	var gear := ""
	var back := path("M-11 -1 L9 1 L15 21 L2 17 L-6 22 L-22 19Z",coat)+path("M-9 5 L-17 16 L-7 14Z","531c3b",0)
	var body := path("M-10 0 L10 0 L14 16 Q1 21 -13 16Z",coat)+path("M-10 9 L11 10 L11 14 L-11 13Z","402338")+path("M-1 9 H5 V15 H-1Z",GOLD,1)
	var foot := path("M-5 -5 H4 L5 -2 Q11 -2 9 4 H-5Z","45293d",1.9)+path("M-3 -3 H3 L3 -1 H-3Z","dc9157",0)
	var fist := path("M-5 -2 Q-4 -7 2 -5 Q7 -4 5 3 Q2 7 -4 4Z","704057")+path("M-3 -2 L1 -4 L3 -2 L-2 0Z","e29b73",0)
	match id:
		"slime","slimelet":
			var jelly := "M-20 1 Q-22 -4 -17 -7 Q-13 -23 2 -21 Q17 -20 18 -6 Q25 2 17 5 Q11 9 5 6 Q-2 10 -8 6 Q-18 10 -20 1Z"
			var blob := path(jelly,"714497" if id=="slime" else "37618e",2.0)
			blob += path("M-17 0 Q-14 -20 2 -19 Q14 -17 15 -7 Q11 2 -2 1 Q-8 4 -17 0Z","bf80e4" if id=="slime" else "61c4d6",0)
			blob += path("M-13 -8 Q-12 -17 -3 -16 Q-9 -13 -9 -9Z","ffdeed",0)+dot(-4,-13,1.3,"fffcec")
			blob += path("M-5 -4 L6 -2 L9 -4 Q4 6 -5 -4Z",INK,1)+path("M0 -3 L3 -3 L2 0Z",BONE,0)
			return {"head":blob,"eyes":dot(-4,-7,2.4,INK)+dot(8,-7,2.4,INK)+dot(-3,-8,.9,BONE)+dot(9,-8,.9,BONE)}
		"runner":
			hood="M-14 3 L-21 -8 L-15 -9 L-24 -24 L-7 -18 Q0 -21 8 -17 L17 -25 L16 -12 L19 -8 L14 3 L3 7Z"
			hat=path("M-18 -19 L-10 -15 L-13 -12Z M11 -15 L15 -20 L14 -13Z","ff8879",0)
			mask+=path("M-4 0 L9 0 L7 5 L5 1 L1 5Z",BONE,1)
			gear=path("M-4 -2 L4 -13 L3 -4 L10 -11 L7 0Z",BONE,1.2)
			back=path("M-6 1 Q-17 5 -28 -1 L-22 6 L-31 10 Q-14 14 0 6Z","e33243")
		"skeleton":
			eyes="76ffbd"
			hood="M-15 -4 Q-20 -21 0 -21 Q17 -21 16 -7 L13 -1 L10 0 L10 6 H-5 L-6 1Z"
			coat=BONE
			mask=dot(-4,-7,5,INK)+dot(9,-7,4.6,INK)+path("M1 0 L3 -4 L5 0Z M0 6 V3 M5 6 V3",INK,1)
			hat=path("M-16 -12 Q-20 -23 -5 -24 Q10 -27 17 -16 L15 -12 Q5 -20 -16 -12Z","2fa29a")+path("M-10 -18 L-6 -23 L-5 -18 L-1 -16 L-7 -16Z",GOLD,0)
			gear=path("M-4 -16 Q17 1 -4 16 L-1 11 Q9 0 -4 -12Z","ee9f50")+path("M-4 -14 V14 M-9 0 H10 L6 -3 L12 0 L6 3",BONE,1.1)
		"bomber":
			hood="M-15 1 Q-24 -20 0 -21 Q21 -19 16 0 L10 5 H-10Z"
			coat="463047"
			hat=path("M-6 -19 L-6 -24 H5 V-19Z",GOLD)+path("M0 -24 Q3 -31 10 -27 L9 -25 Q4 -28 2 -23Z","e0a466",1)
			gear=dot(0,0,9,INK)+dot(0,0,7,"504058")+dot(-2,-3,2,BONE)+path("M-3 -7 L-2 -11 L3 -10 L4 -7Z",GOLD)
		"shaman":
			eyes="9aff97"
			hood="M-17 3 L-13 -15 L1 -26 L15 -13 L19 5 L6 2 L1 7Z"
			hat=path("M-12 -13 L-21 -19 L-20 -27 L-17 -21 L-12 -20 L-13 -26 L-8 -17Z M11 -13 L19 -23 L19 -17 L24 -21 L21 -15 L14 -10Z",BONE)
			gear=path("M-2 12 L-1 -12 H2 L2 12Z","c6824a")+path("M-7 -16 L0 -24 L7 -16 L0 -8Z","69fecd")+path("M-3 -16 L0 -21 L1 -16Z",BONE,0)
		"brute","colossus":
			hood="M-19 0 L-17 -15 L-9 -21 H9 L18 -14 L19 -1 L7 7 H-9Z"
			hat=path("M-15 -10 Q-25 -14 -21 -24 L-17 -18 L-10 -16Z M14 -10 L11 -17 L20 -23 Q22 -15 14 -10Z",BONE)
			mask+=path("M-11 0 L-7 -4 L-6 2 L6 3 L12 -5 L13 3 L4 7 H-7Z","dfa258")
			gear=path("M-2 10 L-3 -14 L2 -15 L2 10Z","a86043")+path("M-10 -17 L-7 -23 L8 -20 L10 -11 L-8 -10Z","89748a")+path("M-7 -19 L7 -17 L6 -14 L-7 -15Z",GOLD,0)
			body+=path("M-14 0 L-22 6 L-16 11 L-6 8 L-3 2Z","bd7044")
			if id=="colossus":
				hat+=path("M-10 -16 L-6 -28 L0 -22 L6 -28 L10 -16 L1 -11Z",GOLD)
		"bulwark","elite","keeper":
			eyes="77ecff" if id!="elite" else "ff4472"
			hat=path("M-16 -11 Q-6 -17 0 -13 L7 -22 L13 -13 L17 -11 L4 -8 L1 -1 L-3 -9Z",GOLD)
			hat+=path("M-12 -15 Q-16 -28 3 -25 L-2 -29 Q16 -28 8 -18 L0 -21Z","ee304d" if id!="keeper" else "aaabff")
			mask+=path("M-12 -2 L2 0 L14 -3 L10 4 L1 8 L-8 4Z","716589")
			gear=path("M-11 -10 L1 -14 L11 -10 L10 4 L0 14 L-10 5Z",GOLD)+path("M-8 -7 L0 -10 L8 -7 L7 3 L0 10 L-7 3Z",coat)+path("M0 -7 L4 0 L0 6 L-4 0Z",BONE,0)
			if id!="bulwark":
				gear=path("M-3 -4 L-3 -20 L1 -29 L5 -20 L3 -4Z","ecdaff")+path("M-8 -8 L0 -5 L8 -8 L6 -2 L1 0 L-6 -2Z",GOLD)
				hat+=path("M-20 -22 L-10 -18 L-11 -24 L0 -17 L11 -25 L10 -19 L19 -24 L13 -13 L0 -10 L-13 -13Z",GOLD)
		"mortar","engine":
			hat=path("M-17 -10 L-17 -16 L-10 -17 L-9 -23 H6 L7 -18 L16 -15 L18 -10Z","d78542")
			mask=dot(-5,-6,6,INK)+dot(9,-6,6,INK)+dot(-5,-6,4,GOLD)+dot(9,-6,4,GOLD)
			gear=path("M-6 4 L-7 -7 L8 -17 L15 -7 L3 5Z","594558")+path("M4 -16 L10 -20 L19 -8 L13 -4Z",GOLD)+path("M-5 -3 L3 -10 L6 -6 L-1 0Z","907b93",0)
			back=path("M-17 17 L-22 -11 H-13 L-11 1 L8 0 V19Z","996146")
			if id=="engine":
				back+=path("M-23 -12 L-25 -26 H-13 V-12Z M10 -14 V-25 H21 L19 -11Z","ba7542")
				hat+=dot(0,-17,6,INK)+dot(0,-17,4,"ff5522")
		"architect":
			eyes="75fff5"
			hood="M-16 0 L-13 -23 L-5 -17 L2 -31 L10 -17 L17 -22 L16 1 L2 8Z"
			hat=path("M-11 -17 L1 -13 L12 -18 L1 -8Z M-2 -19 L2 -26 L5 -19 L2 -15Z",GOLD)
			gear=path("M-7 -4 L1 -18 L9 -4 L1 8Z","65fcfc")+path("M1 -13 L5 -4 L1 2 L-3 -4Z","413d6d")
	var face := path(hood,coat,2.0)+path("M-13 -10 Q-9 -19 2 -18 Q-8 -15 -10 -9Z","fbd7ae",0)+mask+hat
	var gaze := path("M-9 -10 L-1 -7 Q-3 0 -8 -5Z M6 -7 L13 -10 L12 -5 Q8 -1 6 -7Z",eyes,0)
	gaze+=dot(-5,-6,1,BONE)+dot(10,-6,1,BONE)
	if id=="bomber":
		gaze+=path("M10 -32 L12 -28 L17 -27 L12 -25 L10 -21 L8 -26 L4 -28 L9 -29Z",GOLD,0)
	return {"back":back,"body":body,"boot":foot,"head":face,"eyes":gaze,"fist":fist,"gear":gear,"arm":path("M0 -3 H15 V3 H0Z",coat,1.3)}

static func bake(id: String) -> Dictionary:
	if sheets.has(id):
		return sheets[id]
	var sources := drawing(id)
	var output := {}
	for key in sources:
		var pixels := Image.new()
		pixels.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="320" height="320" viewBox="-40 -40 80 80"><g stroke-linejoin="round" stroke-linecap="round">'+sources[key]+'</g></svg>')
		var bounds := pixels.get_used_rect().grow(6)
		var pic := pixels.get_region(bounds)
		pic.generate_mipmaps()
		output[key] = [ImageTexture.create_from_image(pic),(Vector2(bounds.position)+Vector2(bounds.size)*.5-Vector2.ONE*160)/4]
	sheets[id] = output
	return output

func piece(key: String, alias := "") -> void:
	var pair: Array = sheets[kind][key]
	var item := Sprite2D.new()
	item.texture = pair[0]
	item.offset = pair[1]*4
	item.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	item.scale = Vector2.ONE*.25
	add_child(item)
	parts[alias if alias else key] = item
	if key!="eyes":
		var rim := item.duplicate() as Sprite2D
		rim.material = preload("res://art/foe_rim.tres")
		add_child(rim)
		move_child(rim,0)
		item.set_meta("rim",rim)

func build(parent_sprite: Sprite2D, id: String, large := false) -> void:
	kind=id
	boss=large
	goo=id in ["slime","slimelet"]
	parent_sprite.add_child(self)
	time = float(get_instance_id()%100)/17.0
	bake(id)
	if not goo:
		for key in ["back","boot","arm","body","head","eyes","fist","gear","fist"]:
			piece(key,"grip" if key=="fist" and parts.has("fist") else "")
			if key=="boot":
				piece("boot","front")
	else:
		piece("head")
		piece("eyes")
	animate(0,Vector2.ZERO,false,0,0,false)

func animate(dt: float, movement: Vector2, left: bool, attack: float, wind: float, rush: bool) -> void:
	time+=dt
	var size_factor := 2.0 if boss else 1.0
	facing = move_toward(facing,-1.0 if left else 1.0,dt*19)
	scale = Vector2((-1 if facing<0 else 1)*maxf(.14,absf(facing)),1)*size_factor
	pace = move_toward(pace,clampf(movement.length()/40,0,1),dt*10)
	var backwards := movement.x*scale.x < -5
	phase = fposmod(phase+dt*minf(20,movement.length()/(5.7*size_factor))*(-1 if backwards else 1),TAU)
	var swing := sin(phase)*pace
	var hop := cos(phase*2)*pace
	var breath := sin(time*3.4)
	var hit := sin(clampf(attack,0,1)*PI)
	var tilt := hit*.18-wind*.16+(.24 if rush else 0.0)
	var head: Sprite2D = parts.head
	if goo:
		var jump := maxf(0,sin(phase))*pace
		var squash := .13*pace*cos(phase*2)+.04*breath-.19*hit
		head.position=Vector2(4*hit,13-jump*11+squash*5)
		head.scale=Vector2(1+squash,1-squash)*.25
		head.rotation=tilt
	else:
		var bob := 1.3*hop+breath*.7+2*wind
		for i in 2:
			var foot: Sprite2D = parts.boot if i==0 else parts.front
			var side := 1 if i==0 else -1
			var up := maxf(0,cos(phase)*side)*pace
			foot.position=Vector2(side*(6*(1-pace)+swing*9),21-up*7)
			foot.rotation=-side*swing*.36
		parts.body.position=Vector2(0,bob)
		parts.body.rotation=tilt
		parts.back.position=Vector2(-1,bob-1)
		parts.back.rotation=.2*pace+.08*sin(time*6)+tilt
		head.position=Vector2(tilt*15,-2+bob+.55*sin(phase*2-.5)*pace)
		head.rotation=.06*swing+.6*tilt
		parts.fist.position=Vector2(-13+swing*5,10+bob-absf(swing)*3)
		parts.gear.position=Vector2(14+5*hit,10+bob-2*swing)
		parts.gear.rotation=.13+.09*swing
		match kind:
			"skeleton":
				parts.fist.position.x+=hit*17
				parts.gear.position.x-=hit*8
			"mortar","engine","gear":
				parts.gear.position+=Vector2(-5,3)*hit
				parts.gear.rotation-=hit*.4
			"shaman","architect":
				parts.gear.position.x+=4
				parts.gear.position.y+=2*breath-hit*11
				parts.gear.rotation+=hit*.45
			"bulwark","bomber","enemy_elite":
				parts.gear.position.y-=hit*5
			_:
				if kind in ["brute","colossus","keeper","elite","executioner","warden"]:
					parts.gear.position.x+=5+5*wind
					parts.gear.rotation+=.26
				parts.gear.rotation+=1.2*hit-.45*wind
				parts.gear.position.y-=wind*9
		var shoulder := Vector2(6,7+bob)
		var reach: Vector2 = parts.gear.position-shoulder
		parts.arm.position=shoulder
		parts.arm.rotation=reach.angle()
		parts.arm.scale.x=reach.length()/60.0
		parts.grip.position=parts.gear.position
		parts.grip.scale=Vector2.ONE*.20
		parts.grip.visible=kind not in ["bulwark","enemy_elite","bomber","architect","mortar","engine","gear"]
		parts.grip.get_meta("rim").visible=parts.grip.visible
	var blink := smoothstep(.0,.08,absf(fmod(time,3.55)-1.75))
	parts.eyes.transform=head.transform
	parts.eyes.scale.y*=.22+.78*blink
	parts.eyes.position+=Vector2(0,-5*(1-blink))
	for key in parts:
		var item: Sprite2D = parts[key]
		if item.has_meta("rim"):
			item.get_meta("rim").transform=item.transform

# Transfer only the artwork. The actor can immediately leave combat.
func fall(container: Node) -> void:
	reparent(container,true)
	var duration := .78 if boss else .46
	var tween := create_tween().set_parallel()
	tween.tween_property(self,"modulate:a",0.0,duration*.55).set_delay(duration*.45)
	var i := 0
	for key in parts:
		var part: Sprite2D = parts[key]
		if key=="eyes":
			part.hide()
			continue
		var drift := Vector2(-14+float(i%4)*10,-18-i%3*6)
		if goo:
			drift=Vector2(0,-7)
		var origin := part.position
		var start := part.rotation
		tween.tween_method(_tumble.bind(part,origin,drift,start),0.0,1.0,duration)
		i+=1
	tween.chain().tween_callback(queue_free)

func _tumble(t: float, part: Sprite2D, origin: Vector2, drift: Vector2, start: float) -> void:
	part.position = origin+drift*t+Vector2.DOWN*(12 if goo else 52)*t*t
	part.rotation=start+drift.x*.11*t
	part.scale=Vector2(1+sin(t*PI)*.5 if goo else 1,1-t*t)*.25
	part.get_meta("rim").transform=part.transform

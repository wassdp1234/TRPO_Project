extends Control
# A few drifting paper leaves and low mist ribbons. UI stays on top.
const LEAF := preload("res://art/graveyard/leaf.svg")
var clock := 0.0
var accumulator := 0.0
var glow: GradientTexture2D

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gradient := Gradient.new()
	gradient.offsets=PackedFloat32Array([0.0,.48,1.0])
	gradient.colors=PackedColorArray([Color.WHITE,Color(1,1,1,.28),Color(1,1,1,0)])
	glow=GradientTexture2D.new()
	glow.gradient=gradient
	glow.width=128
	glow.height=128
	glow.fill=GradientTexture2D.FILL_RADIAL
	glow.fill_from=Vector2(.5,.5)
	glow.fill_to=Vector2(1,.5)

func _process(delta: float) -> void:
	clock += delta
	accumulator += delta
	if accumulator > .045:
		accumulator = 0.0
		queue_redraw()

func _draw() -> void:
	if glow!=null:
		var factor:=maxf(size.x/1672.0,size.y/941.0)
		var origin:=(size-Vector2(1672,941)*factor)*.5
		for i in 2:
			var center:=origin+(Vector2(886,470) if i == 0 else Vector2(1046,453))*factor
			var radius:=76.0*factor
			var glow_color:=Color(1.0, .66, .22, .32)
			glow_color.a *= .8+.20*sin(clock*2.4+i)
			draw_texture_rect(glow,Rect2(center-Vector2.ONE*radius,Vector2.ONE*radius*2.0),false,glow_color)
	for i in 16:
		var x := fposmod(float(i)*151.7-clock*(11.0+float(i%3)*3.0),size.x+90)-45
		var y := size.y*(.25+float(i%7)*.10)+sin(clock*.65+i)*24.0
		if x < size.x*.35:
			continue
		var angle := sin(clock*.7+i)*.6
		draw_set_transform(Vector2(x,y),angle,Vector2.ONE*(.45+float(i%3)*.10))
		draw_texture(LEAF,-Vector2(9,6),Color(.98,.42,.26,.48))
	draw_set_transform(Vector2.ZERO)

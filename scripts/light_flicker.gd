extends PointLight2D
## Мягкий источник света с лёгким мерцанием (костры, обелиски, босс, фонари каравана).

var base_energy := 0.6
var flicker_amount := 0.0
var flicker_speed := 6.0
var t := 0.0


func _ready() -> void:
	t = randf() * 6.0


func _process(delta: float) -> void:
	t += delta
	if flicker_amount > 0.0:
		var k := 1.0 + sin(t * flicker_speed) * flicker_amount + sin(t * flicker_speed * 2.3 + 1.7) * flicker_amount * 0.5
		energy = base_energy * k
	else:
		energy = base_energy

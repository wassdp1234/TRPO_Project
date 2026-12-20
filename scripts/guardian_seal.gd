extends RefCounted

# Fractions of max HP. A brief opening after a pair of attacks rewards
# saving skills and aiming through a pattern. No damage is fully blocked.
const RESERVE := .08
const RECOVERY := .014
const OPENING := .042
const BREAKTHROUGH := .032
var reserve := RESERVE
var window := 0.0
var exposed := 0.0

func advance(delta: float) -> void:
	reserve = minf(RESERVE, reserve + RECOVERY * delta)
	window = maxf(0.0, window - delta)
	if window <= 0.0:
		exposed = 0.0

func open() -> void:
	window = 1.65
	exposed = OPENING

func absorb(raw: float, maximum: float) -> float:
	var incoming := maxf(raw,0.0) / maximum
	var bonus := minf(incoming, exposed)
	exposed -= bonus
	var direct := minf(incoming - bonus, reserve)
	reserve -= direct
	return maximum * (bonus + direct + maxf(0.0,incoming - direct - bonus)*BREAKTHROUGH)

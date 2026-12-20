extends RefCounted

# Time on the current map only. Shopping and modal choices pause this clock.
static func pressure(seconds: float) -> float:
	return clampf((seconds - 45.0) / 195.0, 0.0, 1.0)

static func power(stage: int, progress: float, seconds: float) -> float:
	var base := 1.0 + .38 * clampi(stage, 0, 3)
	return base * (1.0 + .48 * clampf(progress, 0, 1) + .42 * pressure(seconds))

static func reinforcements(stage: int, seconds: float) -> int:
	return int(stage >= 2) + int(seconds >= 90) + int(seconds >= 180)

static func guardian(base: Dictionary, stage: int, seconds: float) -> Dictionary:
	var cfg := base.duplicate(true)
	var depth := clampi(stage, 0, 3)
	var heat := pressure(seconds)
	cfg.hp = roundf(float(cfg.hp) * (1.10 + .06 * depth + .12 * heat))
	cfg.cycle = float(cfg.get("cycle", 3.0)) * (1.0 - .025 * depth - .08 * heat)
	return cfg

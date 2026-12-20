extends Control
## Экранный слой туманных и теневых пятен с параллаксом: лёгкая дымка летит
## медленнее мира и создаёт глубину. Рисуется поверх мира, но под HUD.

var game: Node
var blobs: Array[Dictionary] = []
var tex: GradientTexture2D
var t := 0.0
var fog_color := Color(0.85, 0.8, 0.9)


func setup(game_ref: Node, palette: Dictionary, density: float = 1.0, tint_color: Color = Color.WHITE) -> void:
	game = game_ref
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 0
	var accent: Color = palette.get("accent", Color(0.8, 0.7, 0.8))
	var sky: Color = palette.get("sky_bottom", Color(0.3, 0.2, 0.25))
	fog_color = sky.lerp(accent, 0.35).lerp(Color(0.8, 0.78, 0.86), 0.42)
	# Погодный оттенок тумана (кровавая луна, ржавый дождь, эхо и т.п.).
	if tint_color != Color.WHITE:
		fog_color = fog_color.lerp(tint_color, 0.55)

	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	grad.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0)])
	tex = GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 128
	tex.height = 128
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)

	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(game.location.get("id", "loc"))) + 555 if game != null and "location" in game else 555
	var count := clampi(int(round(16.0 * maxf(0.5, density))), 6, 48)
	var alpha_boost := clampf(0.8 + 0.2 * density, 1.0, 1.45)
	if bool(palette.get("graveyard",false)):
		# Keep weather density and gameplay feedback, but allow the cutouts to read clearly.
		alpha_boost *= .57
	for i in count:
		var light := i % 3 != 0
		var base_alpha := rng.randf_range(0.05, 0.09) if light else rng.randf_range(0.055, 0.105)
		blobs.append({
			"ax": rng.randf_range(0.0, 1.0),
			"ay": rng.randf_range(0.0, 1.0),
			"factor": rng.randf_range(0.18, 0.5),
			"radius": rng.randf_range(260.0, 620.0),
			"alpha": base_alpha * alpha_boost,
			"drift": rng.randf_range(-10.0, 10.0),
			"light": light,
		})
	# Растягиваем Control на весь экран (родитель — CanvasLayer).
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_process(true)


func _process(delta: float) -> void:
	t += delta
	visible = game != null and is_instance_valid(game)
	if visible:
		queue_redraw()


func _draw() -> void:
	if game == null or not is_instance_valid(game) or tex == null:
		return
	var cam := Vector2.ZERO
	var hero = game.get("player")
	if hero != null and is_instance_valid(hero) and "camera" in hero and hero.camera != null:
		cam = hero.camera.get_screen_center_position()
	var span := size
	if span.x < 10.0 or span.y < 10.0:
		return
	var margin := 400.0
	for b in blobs:
		var r: float = float(b["radius"])
		var f: float = float(b["factor"])
		var sx := fposmod(float(b["ax"]) * (span.x + margin * 2.0) - cam.x * f + t * float(b["drift"]), span.x + margin * 2.0) - margin
		var sy := fposmod(float(b["ay"]) * (span.y + margin * 2.0) - cam.y * f + t * float(b["drift"]) * 0.35, span.y + margin * 2.0) - margin
		var col: Color
		if bool(b["light"]):
			col = Color(fog_color.r, fog_color.g, fog_color.b, float(b["alpha"]))
		else:
			col = Color(0.02, 0.015, 0.04, float(b["alpha"]))
		draw_texture_rect(tex, Rect2(Vector2(sx - r, sy - r), Vector2(r * 2.0, r * 2.0)), false, col)

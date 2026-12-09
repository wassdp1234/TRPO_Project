extends Node
## Пользовательские настройки: громкость музыки/эффектов, режим экрана,
## разрешение окна и тряска камеры. Хранятся в user://settings.cfg.

signal changed

const CONFIG_PATH := "user://settings.cfg"
const MUSIC_BUS := "Music"
const SFX_BUS := "SFX"

const DEFAULT_MUSIC := 0.8
const DEFAULT_SFX := 1.0
const DEFAULT_WINDOW_SIZE := Vector2i(1280, 720)
const MIN_WINDOW_SIZE := Vector2i(1024, 576)

## Основные 16:9 и 16:10 разрешения. Список фильтруется по размеру монитора,
## поэтому заведомо недоступные варианты в настройках не показываются.
const COMMON_RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1280, 720),
	Vector2i(1366, 768),
	Vector2i(1440, 900),
	Vector2i(1600, 900),
	Vector2i(1920, 1080),
	Vector2i(1920, 1200),
	Vector2i(2560, 1440),
	Vector2i(2560, 1600),
	Vector2i(3840, 2160),
]

var music_volume := DEFAULT_MUSIC
var sfx_volume := DEFAULT_SFX
var fullscreen := false
var screen_shake := true
var window_size := DEFAULT_WINDOW_SIZE


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_bus(MUSIC_BUS)
	_ensure_bus(SFX_BUS)
	load_settings()
	apply_all()


## Создаёт аудиошину, если её ещё нет, и возвращает индекс.
func _ensure_bus(bus_name: String) -> int:
	var index := AudioServer.get_bus_index(bus_name)
	if index != -1:
		return index
	AudioServer.add_bus()
	index = AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, bus_name)
	AudioServer.set_bus_send(index, "Master")
	return index


func _apply_bus(bus_name: String, linear: float) -> void:
	var index := _ensure_bus(bus_name)
	var value := clampf(linear, 0.0, 1.0)
	AudioServer.set_bus_mute(index, value <= 0.001)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(value, 0.001)))


func apply_all() -> void:
	_apply_bus(MUSIC_BUS, music_volume)
	_apply_bus(SFX_BUS, sfx_volume)
	_apply_window_mode()


## Применяет полноэкранный режим или оконный размер. При переходе в окно
## возвращает выбранное игроком разрешение, а не последний размер фуллскрина.
func _apply_window_mode() -> void:
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_min_size(MIN_WINDOW_SIZE)
	if fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_FULLSCREEN:
			# Некоторые драйверы игнорируют borderless-фуллскрин.
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	var size := _safe_window_size(window_size)
	window_size = size
	DisplayServer.window_set_size(size)
	_center_window(size)


func _screen() -> int:
	return DisplayServer.window_get_current_screen()


func _safe_window_size(size: Vector2i) -> Vector2i:
	var usable := DisplayServer.screen_get_usable_rect(_screen()).size
	var max_size := Vector2i(
		maxi(MIN_WINDOW_SIZE.x, usable.x),
		maxi(MIN_WINDOW_SIZE.y, usable.y))
	return Vector2i(
		clampi(size.x, MIN_WINDOW_SIZE.x, max_size.x),
		clampi(size.y, MIN_WINDOW_SIZE.y, max_size.y))


func _center_window(size: Vector2i) -> void:
	var usable := DisplayServer.screen_get_usable_rect(_screen())
	var pos := usable.position + (usable.size - size) / 2
	DisplayServer.window_set_position(pos)


## Список разрешений, помещающихся на текущий монитор, плюс текущее.
func available_resolutions() -> Array[Vector2i]:
	var usable := DisplayServer.screen_get_usable_rect(_screen()).size
	var result: Array[Vector2i] = []
	for res in COMMON_RESOLUTIONS:
		if res.x <= usable.x and res.y <= usable.y:
			result.append(res)
	if result.is_empty():
		result.append(_safe_window_size(DEFAULT_WINDOW_SIZE))
	if not result.has(window_size):
		result.append(window_size)
	result.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		if a.x == b.x:
			return a.y < b.y
		return a.x < b.x)
	return result


func set_music_volume(value: float) -> void:
	music_volume = clampf(value, 0.0, 1.0)
	_apply_bus(MUSIC_BUS, music_volume)
	changed.emit()
	save_settings()


func set_sfx_volume(value: float) -> void:
	sfx_volume = clampf(value, 0.0, 1.0)
	_apply_bus(SFX_BUS, sfx_volume)
	changed.emit()
	save_settings()


func set_fullscreen(value: bool) -> void:
	if fullscreen == value:
		return
	fullscreen = value
	_apply_window_mode()
	changed.emit()
	save_settings()


func toggle_fullscreen() -> void:
	set_fullscreen(not fullscreen)


func set_resolution(size: Vector2i) -> void:
	var safe := _safe_window_size(size)
	if window_size == safe:
		return
	window_size = safe
	if not fullscreen:
		_apply_window_mode()
	changed.emit()
	save_settings()


func set_screen_shake(value: bool) -> void:
	if screen_shake == value:
		return
	screen_shake = value
	changed.emit()
	save_settings()


func reset_defaults() -> void:
	music_volume = DEFAULT_MUSIC
	sfx_volume = DEFAULT_SFX
	fullscreen = false
	screen_shake = true
	window_size = DEFAULT_WINDOW_SIZE
	apply_all()
	changed.emit()
	save_settings()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key := event as InputEventKey
	var code := key.keycode if key.keycode != 0 else key.physical_keycode
	if code == KEY_F11 or (code == KEY_ENTER and key.alt_pressed):
		toggle_fullscreen()
		get_viewport().set_input_as_handled()


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "music_volume", music_volume)
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.set_value("video", "fullscreen", fullscreen)
	cfg.set_value("video", "window_width", window_size.x)
	cfg.set_value("video", "window_height", window_size.y)
	cfg.set_value("gameplay", "screen_shake", screen_shake)
	var err := cfg.save(CONFIG_PATH)
	if err != OK:
		push_warning("Не удалось сохранить настройки: %s" % error_string(err))


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(CONFIG_PATH) != OK:
		return
	music_volume = clampf(float(cfg.get_value("audio", "music_volume", DEFAULT_MUSIC)), 0.0, 1.0)
	sfx_volume = clampf(float(cfg.get_value("audio", "sfx_volume", DEFAULT_SFX)), 0.0, 1.0)
	fullscreen = bool(cfg.get_value("video", "fullscreen", false))
	window_size = Vector2i(
		int(cfg.get_value("video", "window_width", DEFAULT_WINDOW_SIZE.x)),
		int(cfg.get_value("video", "window_height", DEFAULT_WINDOW_SIZE.y)))
	screen_shake = bool(cfg.get_value("gameplay", "screen_shake", true))

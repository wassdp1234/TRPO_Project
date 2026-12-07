extends Node
## Пользовательские настройки: громкость музыки/эффектов, полный экран и
## тряска камеры. Хранятся в user://settings.cfg и применяются при запуске.

signal changed

const CONFIG_PATH := "user://settings.cfg"
const MUSIC_BUS := "Music"
const SFX_BUS := "SFX"

const DEFAULT_MUSIC := 0.8
const DEFAULT_SFX := 1.0

var music_volume := DEFAULT_MUSIC
var sfx_volume := DEFAULT_SFX
var fullscreen := false
var screen_shake := true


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


func _apply_window_mode() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	DisplayServer.window_set_mode(mode)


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
	apply_all()
	changed.emit()
	save_settings()


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "music_volume", music_volume)
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.set_value("video", "fullscreen", fullscreen)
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
	screen_shake = bool(cfg.get_value("gameplay", "screen_shake", true))

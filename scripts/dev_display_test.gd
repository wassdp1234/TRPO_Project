extends Node
## Проверка режимов экрана и разрешений. Запускать без --headless:
## godot --path . res://scenes/dev_display_test.tscn

var failures: Array[String] = []


func _ready() -> void:
	print("На старте: fullscreen=%s, mode=%d, окно %s" % [
		Settings.fullscreen, DisplayServer.window_get_mode(), str(DisplayServer.window_get_size())])
	await get_tree().create_timer(0.4).timeout
	Settings.reset_defaults()
	await get_tree().create_timer(0.3).timeout
	_check(DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED, "Сброс даёт оконный режим")
	_check_size(Vector2i(1280, 720), "Сброс даёт 1280×720")

	Settings.set_resolution(Vector2i(1600, 900))
	await get_tree().create_timer(0.4).timeout
	_check(!Settings.fullscreen, "После смены разрешения режим оконный")
	_check_size(Vector2i(1600, 900), "Разрешение 1600×900 применено")
	_check(Settings.available_resolutions().has(Vector2i(1600, 900)), "1600×900 есть в списке")

	Settings.set_resolution(Vector2i(1920, 1080))
	await get_tree().create_timer(0.4).timeout
	_check_size(Vector2i(1920, 1080), "Разрешение 1920×1080 применено")

	Settings.set_fullscreen(true)
	await get_tree().create_timer(0.6).timeout
	var mode := DisplayServer.window_get_mode()
	_check(mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN, "Фуллскрин включён")
	_check_size(DisplayServer.screen_get_size(DisplayServer.window_get_current_screen()), "Фуллскрин занимает монитор")

	Settings.set_resolution(Vector2i(1280, 720))
	await get_tree().create_timer(0.3).timeout
	_check(DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN or DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN, "Смена разрешения не выбивает из фуллскрина")

	Settings.set_fullscreen(false)
	await get_tree().create_timer(0.5).timeout
	_check(DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED, "Фуллскрин выключается")
	_check_size(Vector2i(1280, 720), "В окно возвращается выбранное разрешение")

	var f11 := InputEventKey.new()
	f11.keycode = KEY_F11
	f11.physical_keycode = KEY_F11
	f11.pressed = true
	Input.parse_input_event(f11)
	await get_tree().create_timer(0.5).timeout
	_check(Settings.fullscreen, "F11 включает фуллскрин")
	var f11_up := InputEventKey.new()
	f11_up.keycode = KEY_F11
	f11_up.physical_keycode = KEY_F11
	f11_up.pressed = false
	Input.parse_input_event(f11_up)
	await get_tree().process_frame
	Input.parse_input_event(f11)
	await get_tree().create_timer(0.5).timeout
	_check(not Settings.fullscreen, "F11 выключает фуллскрин")

	Settings.set_music_volume(0.42)
	Settings.set_resolution(Vector2i(1600, 900))
	Settings.save_settings()
	Settings.music_volume = 1.0
	Settings.window_size = Vector2i(1, 1)
	Settings.load_settings()
	_check(is_equal_approx(Settings.music_volume, 0.42), "Громкость сохраняется и загружается")
	_check(Settings.window_size == Vector2i(1600, 900), "Разрешение сохраняется и загружается")

	Settings.reset_defaults()
	await get_tree().create_timer(0.4).timeout
	_report()

	if failures.is_empty():
		print("DISPLAY OK: все проверки пройдены")
	else:
		print("DISPLAY FAILED (%d):" % failures.size())
		for f in failures:
			print("  - ", f)
	get_tree().quit(0 if failures.is_empty() else 1)


func _check(condition: bool, message: String) -> void:
	if condition:
		print("  [ok] ", message)
	else:
		failures.append(message)
		print("  [FAIL] ", message)


func _check_size(expected: Vector2i, message: String) -> void:
	var actual := DisplayServer.window_get_size()
	var ok := absi(actual.x - expected.x) <= 2 and absi(actual.y - expected.y) <= 2
	_check(ok, "%s (получено %d×%d)" % [message, actual.x, actual.y])


func _report() -> void:
	var screen := DisplayServer.window_get_current_screen()
	print("Режим: %d, окно %s, монитор %s, доступные: %s" % [
		DisplayServer.window_get_mode(),
		str(DisplayServer.window_get_size()),
		str(DisplayServer.screen_get_size(screen)),
		str(Settings.available_resolutions()),
	])

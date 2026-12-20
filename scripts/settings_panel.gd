extends Control
## Переиспользуемая панель настроек: музыка, звуки, режим экрана, разрешение,
## тряска камеры. Открывается из главного меню и из паузы.

signal closed

var _music_slider: HSlider
var _sfx_slider: HSlider
var _music_value: Label
var _sfx_value: Label
var _fullscreen_check: CheckButton
var _resolution_option: OptionButton
var _resolution_hint: Label
var _shake_check: CheckButton
var _close_button: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	UIKit.set_full_rect(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 90
	visible = false
	PaperUI.backdrop(self)
	_build()
	Settings.changed.connect(_refresh_values)


func open() -> void:
	_populate_resolutions()
	_refresh_values()
	visible = true
	modulate.a = 0.0
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(self, "modulate:a", 1.0, 0.15)
	if _close_button != null:
		_close_button.grab_focus()


func close_panel() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("pause") or event.is_action_pressed("inventory"):
		close_panel()
		get_viewport().set_input_as_handled()


func _build() -> void:
	var center := CenterContainer.new()
	UIKit.set_full_rect(center)
	add_child(center)
	var panel := PaperUI.frame(42)
	panel.custom_minimum_size = Vector2(780, 0)
	center.add_child(panel)
	var v := UIKit.vbox(9)
	panel.add_child(v)
	v.add_child(UIKit.title("Настройки", 40, UIKit.GOLD))
	v.add_child(PaperUI.crest())
	v.add_child(UIKit.spacer(4))

	var music := _slider_row(v, "Музыка", Settings.music_volume, Settings.set_music_volume)
	_music_slider = music[0]
	_music_value = music[1]
	var sfx := _slider_row(v, "Звуки", Settings.sfx_volume, Settings.set_sfx_volume)
	_sfx_slider = sfx[0]
	_sfx_value = sfx[1]

	_fullscreen_check = _check_row(v, "Полный экран   ·   F11", Settings.fullscreen, Settings.set_fullscreen)
	_resolution_option = _resolution_row(v)
	_resolution_hint = UIKit.label("", 13, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_resolution_hint.custom_minimum_size = Vector2(0, 16)
	v.add_child(_resolution_hint)
	_shake_check = _check_row(v, "Тряска камеры", Settings.screen_shake, Settings.set_screen_shake)

	v.add_child(UIKit.spacer(2))
	var hint := UIKit.label(
		"Изменения сохраняются автоматически.",
		14, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(hint)
	v.add_child(UIKit.spacer(2))

	var row := UIKit.hbox(12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	var reset := PaperUI.campaign_button("Сбросить", 18, false, 46)
	reset.pressed.connect(_on_reset)
	row.add_child(reset)
	_close_button = PaperUI.campaign_button("Готово", 18, true, 46)
	_close_button.pressed.connect(close_panel)
	row.add_child(_close_button)


func _slider_row(parent: Control, title: String, value: float, callback: Callable) -> Array:
	var row := UIKit.hbox(12)
	parent.add_child(row)
	var label := PaperUI.caption(title, 20)
	label.custom_minimum_size = Vector2(300, 0)
	row.add_child(label)
	var slider := HSlider.new()
	var track := StyleBoxFlat.new()
	track.bg_color = Color("493345")
	track.content_margin_top = 4
	track.content_margin_bottom = 4
	track.set_corner_radius_all(3)
	slider.add_theme_stylebox_override("slider", track)
	var progress := track.duplicate() as StyleBoxFlat
	progress.bg_color = UIKit.ACCENT
	slider.add_theme_stylebox_override("grabber_area", progress)
	slider.add_theme_stylebox_override("grabber_area_highlight", progress)
	slider.min_value = 0.0
	slider.max_value = 100.0
	slider.step = 1.0
	slider.value = clampf(value, 0.0, 1.0) * 100.0
	slider.custom_minimum_size = Vector2(0, 28)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(slider)
	var value_label := UIKit.label("%d%%" % int(round(slider.value)), 13, UIKit.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	value_label.custom_minimum_size = Vector2(56, 0)
	row.add_child(value_label)
	slider.value_changed.connect(func(x: float) -> void:
		value_label.text = "%d%%" % int(round(x))
		callback.call(x / 100.0)
	)
	return [slider, value_label]


func _check_row(parent: Control, title: String, value: bool, callback: Callable) -> CheckButton:
	var row := UIKit.hbox(12)
	parent.add_child(row)
	var label := PaperUI.caption(title, 20)
	label.custom_minimum_size = Vector2(300, 0)
	row.add_child(label)
	var check := CheckButton.new()
	check.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	check.button_pressed = value
	check.text = "ВКЛ" if value else "ВЫКЛ"
	check.add_theme_color_override("font_color", UIKit.MUTED)
	check.add_theme_font_size_override("font_size", 14)
	var focus_sb := UIKit.stylebox(Color(0, 0, 0, 0), UIKit.ACCENT, 4, 1)
	focus_sb.content_margin_left = 6
	focus_sb.content_margin_right = 6
	focus_sb.content_margin_top = 2
	focus_sb.content_margin_bottom = 2
	check.add_theme_stylebox_override("focus", focus_sb)
	row.add_child(check)
	check.toggled.connect(func(on: bool) -> void:
		check.text = "ВКЛ" if on else "ВЫКЛ"
		callback.call(on)
	)
	return check


func _resolution_row(parent: Control) -> OptionButton:
	var row := UIKit.hbox(12)
	parent.add_child(row)
	var label := PaperUI.caption("Размер окна", 20)
	label.custom_minimum_size = Vector2(300, 0)
	row.add_child(label)
	var option := UIKit.option(Vector2(0, 40))
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	option.fit_to_longest_item = false
	row.add_child(option)
	_resolution_option = option

	var popup := option.get_popup()
	popup.add_theme_stylebox_override("panel", UIKit.stylebox(Color(0.08, 0.07, 0.11, 0.99), UIKit.BORDER, 6))
	popup.add_theme_stylebox_override("hover", UIKit.stylebox(Color(0.19, 0.15, 0.26, 1.0), UIKit.ACCENT, 4, 0))
	popup.add_theme_color_override("font_color", UIKit.TEXT)
	popup.add_theme_color_override("font_hover_color", Color.WHITE)
	popup.add_theme_color_override("font_disabled_color", UIKit.MUTED)
	popup.add_theme_font_size_override("font_size", 14)

	_populate_resolutions()
	option.item_selected.connect(func(index: int) -> void:
		var res: Vector2i = option.get_item_metadata(index)
		Settings.set_resolution(res)
		Audio.click()
	)
	return option


## Перестраивает список при открытии: пользователь мог перенести окно
## на другой монитор с иным набором доступных разрешений.
func _populate_resolutions() -> void:
	if _resolution_option == null:
		return
	_resolution_option.clear()
	for res in Settings.available_resolutions():
		_resolution_option.add_item("%d × %d" % [res.x, res.y])
		_resolution_option.set_item_metadata(_resolution_option.item_count - 1, res)


func _refresh_values() -> void:
	if _music_slider != null:
		_music_slider.set_value_no_signal(Settings.music_volume * 100.0)
		_music_value.text = "%d%%" % int(round(Settings.music_volume * 100.0))
	if _sfx_slider != null:
		_sfx_slider.set_value_no_signal(Settings.sfx_volume * 100.0)
		_sfx_value.text = "%d%%" % int(round(Settings.sfx_volume * 100.0))
	if _fullscreen_check != null:
		_fullscreen_check.set_pressed_no_signal(Settings.fullscreen)
		_fullscreen_check.text = "ВКЛ" if Settings.fullscreen else "ВЫКЛ"
	if _resolution_option != null:
		for i in _resolution_option.item_count:
			if Vector2i(_resolution_option.get_item_metadata(i)) == Settings.window_size:
				_resolution_option.select(i)
				break
	if _resolution_hint != null:
		if Settings.fullscreen:
			var screen := DisplayServer.window_get_current_screen()
			var screen_size := DisplayServer.screen_get_size(screen)
			_resolution_hint.text = "Полный экран: %d × %d (монитор)" % [screen_size.x, screen_size.y]
		else:
			_resolution_hint.text = "Оконный режим: %d × %d" % [Settings.window_size.x, Settings.window_size.y]
	if _shake_check != null:
		_shake_check.set_pressed_no_signal(Settings.screen_shake)
		_shake_check.text = "ВКЛ" if Settings.screen_shake else "ВЫКЛ"


func _on_reset() -> void:
	Settings.reset_defaults()
	_refresh_values()
	Audio.click()

extends Control
## Переиспользуемая панель настроек: музыка, звуки, полный экран, тряска камеры.
## Открывается из главного меню и из паузы.

signal closed

var _music_slider: HSlider
var _sfx_slider: HSlider
var _music_value: Label
var _sfx_value: Label
var _fullscreen_check: CheckButton
var _shake_check: CheckButton


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	UIKit.set_full_rect(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 90
	visible = false
	add_child(UIKit.dimmer(0.8))
	_build()


func open() -> void:
	_refresh_values()
	visible = true
	modulate.a = 0.0
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(self, "modulate:a", 1.0, 0.15)
	if _music_slider != null:
		_music_slider.grab_focus()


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
	var panel := UIKit.panel(UIKit.PANEL, UIKit.ACCENT, 12, 2)
	panel.custom_minimum_size = Vector2(760, 0)
	center.add_child(panel)
	var v := UIKit.vbox(10)
	panel.add_child(v)
	v.add_child(UIKit.title("НАСТРОЙКИ", 34, UIKit.ACCENT))
	v.add_child(UIKit.label("Изменения сохраняются автоматически", 12, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UIKit.spacer(6))

	var music := _slider_row(v, "МУЗЫКА", Settings.music_volume, Settings.set_music_volume)
	_music_slider = music[0]
	_music_value = music[1]
	var sfx := _slider_row(v, "ЗВУКИ", Settings.sfx_volume, Settings.set_sfx_volume)
	_sfx_slider = sfx[0]
	_sfx_value = sfx[1]

	_fullscreen_check = _check_row(v, "ПОЛНЫЙ ЭКРАН", Settings.fullscreen, Settings.set_fullscreen)
	_shake_check = _check_row(v, "ТРЯСКА КАМЕРЫ", Settings.screen_shake, Settings.set_screen_shake)

	v.add_child(UIKit.spacer(4))
	var hint := UIKit.label(
		"Геймпад: левый стик — движение, A — рывок, RT — атака, правый стик — прицел, X — лавка.",
		11, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(hint)
	v.add_child(UIKit.spacer(4))

	var row := UIKit.hbox(12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	var reset := UIKit.button("СБРОСИТЬ", 14, UIKit.MUTED, Vector2(210, 42))
	reset.pressed.connect(_on_reset)
	row.add_child(reset)
	var close := UIKit.button("ЗАКРЫТЬ", 15, UIKit.ACCENT, Vector2(240, 42))
	close.pressed.connect(close_panel)
	row.add_child(close)


func _slider_row(parent: Control, title: String, value: float, callback: Callable) -> Array:
	var row := UIKit.hbox(12)
	parent.add_child(row)
	var label := UIKit.label(title, 14, UIKit.TEXT)
	label.custom_minimum_size = Vector2(300, 0)
	row.add_child(label)
	var slider := HSlider.new()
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
	var label := UIKit.label(title, 14, UIKit.TEXT)
	label.custom_minimum_size = Vector2(300, 0)
	row.add_child(label)
	var check := CheckButton.new()
	check.button_pressed = value
	check.text = "ВКЛ" if value else "ВЫКЛ"
	check.add_theme_color_override("font_color", UIKit.MUTED)
	row.add_child(check)
	check.toggled.connect(func(on: bool) -> void:
		check.text = "ВКЛ" if on else "ВЫКЛ"
		callback.call(on)
	)
	return check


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
	if _shake_check != null:
		_shake_check.set_pressed_no_signal(Settings.screen_shake)
		_shake_check.text = "ВКЛ" if Settings.screen_shake else "ВЫКЛ"


func _on_reset() -> void:
	Settings.reset_defaults()
	_refresh_values()
	Audio.click()

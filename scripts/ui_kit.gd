class_name UIKit
extends RefCounted
## Небольшой набор фабрик для единообразного "технического" UI без внешних тем.

const BG := Color("0b0a10")
const PANEL := Color("191824")
const PANEL_2 := Color("302938")
const BORDER := Color("79606a")
const TEXT := Color("e8e2d4")
const MUTED := Color("c4b5ac")
const ACCENT := Color("e4bc88")
const ACCENT_2 := Color("e89892")
const DANGER := Color("d9534f")
const HP := Color("c7495c")
const XP := Color("79a6c4")
const GOLD := Color("f1cb8e")


static func stylebox(bg: Color = PANEL, border: Color = BORDER, radius: int = 8, border_width: int = 1) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_width)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	return sb


static func panel(bg: Color = PANEL, border: Color = BORDER, radius: int = 8, border_width: int = 1) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", stylebox(bg, border, mini(radius, 3), border_width))
	return p


static func label(text_value: String, size: int = 18, color: Color = TEXT, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text_value
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	return l


static func title(text_value: String, size: int = 44, color: Color = TEXT) -> Label:
	var l := label(text_value, size, color, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_font_override("font", PaperUI.DISPLAY if size >= 28 else PaperUI.font())
	l.add_theme_constant_override("outline_size", 3)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	return l


static func button(text_value: String, size: int = 18, accent: Color = ACCENT, min_size: Vector2 = Vector2(0, 46)) -> Button:
	var b := Button.new()
	b.text = text_value
	if size >= 14:
		b.add_theme_font_override("font", PaperUI.font())
	b.custom_minimum_size = min_size
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", TEXT)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", accent)
	b.add_theme_color_override("font_focus_color", TEXT)
	b.add_theme_stylebox_override("normal", button_style(PANEL_2, BORDER, 6))
	b.add_theme_stylebox_override("hover", button_style(Color("663246"), accent, 6))
	b.add_theme_stylebox_override("pressed", button_style(PANEL, accent, 6))
	b.add_theme_stylebox_override("focus", button_style(Color(0, 0, 0, 0), accent, 6))
	b.add_theme_stylebox_override("disabled", button_style(Color(0.09, 0.08, 0.11, 0.65), Color(0.22, 0.2, 0.26), 6))
	return b


static func button_style(bg: Color, border: Color, radius: int) -> StyleBoxFlat:
	var sb := stylebox(bg, border, mini(radius, 2), 1)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb


static func option(min_size: Vector2 = Vector2(0, 40)) -> OptionButton:
	var o := OptionButton.new()
	o.custom_minimum_size = min_size
	o.add_theme_font_size_override("font_size", 14)
	o.add_theme_color_override("font_color", TEXT)
	o.add_theme_color_override("font_hover_color", Color.WHITE)
	o.add_theme_color_override("font_pressed_color", ACCENT)
	o.add_theme_stylebox_override("normal", button_style(PANEL_2, BORDER, 6))
	o.add_theme_stylebox_override("hover", button_style(Color("663246"), ACCENT, 6))
	o.add_theme_stylebox_override("pressed", button_style(PANEL, ACCENT, 6))
	o.add_theme_stylebox_override("focus", button_style(Color(0, 0, 0, 0), ACCENT, 6))
	o.add_theme_stylebox_override("disabled", button_style(Color(0.09, 0.08, 0.11, 0.65), Color(0.22, 0.2, 0.26), 6))
	return o


static func bar(fill_color: Color, height: float = 16.0, bg_color: Color = Color(0.06, 0.05, 0.08, 0.9)) -> ProgressBar:
	var p := ProgressBar.new()
	p.show_percentage = false
	p.custom_minimum_size = Vector2(0, height)
	p.max_value = 100.0
	p.value = 100.0
	var bg := StyleBoxFlat.new()
	bg.bg_color = bg_color
	bg.set_corner_radius_all(2)
	bg.border_color = Color(0, 0, 0, 0.6)
	bg.set_border_width_all(1)
	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_color
	fill.set_corner_radius_all(2)
	p.add_theme_stylebox_override("background", bg)
	p.add_theme_stylebox_override("fill", fill)
	return p


static func set_bar_color(p: ProgressBar, color: Color) -> void:
	var fill: StyleBoxFlat = p.get_theme_stylebox("fill")
	if fill != null:
		fill.bg_color = color


static func spacer(height: float = 10.0, width: float = 0.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(width, height)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func vbox(separation: int = 10) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", separation)
	return v


static func hbox(separation: int = 10) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", separation)
	return h


static func set_full_rect(c: Control) -> void:
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.offset_left = 0
	c.offset_top = 0
	c.offset_right = 0
	c.offset_bottom = 0


static func dimmer(alpha: float = 0.72) -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(0.02, 0.015, 0.03, alpha)
	set_full_rect(r)
	r.mouse_filter = Control.MOUSE_FILTER_STOP
	return r

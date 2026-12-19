class_name PaperUI
extends RefCounted

const INK := Color("261c24")
const PAPER := Color("e9d8c8")
const RED := Color("8f3046")
const GOLD := Color("8a7378")

static func font() -> Font:
	var result := SystemFont.new()
	result.font_names = PackedStringArray(["Georgia", "DejaVu Serif", "Liberation Serif"])
	result.font_weight = 700
	return result

static func title(label: Label) -> void:
	label.add_theme_font_override("font", font())
	label.add_theme_color_override("font_color", PAPER)
	label.add_theme_color_override("font_outline_color", INK)
	label.add_theme_constant_override("outline_size", 12)
	label.add_theme_color_override("font_shadow_color", Color("160f16"))
	label.add_theme_constant_override("shadow_offset_x", 3)
	label.add_theme_constant_override("shadow_offset_y", 6)

static func card(fill: Color, edge: Color = PAPER) -> StyleBoxFlat:
	var style := UIKit.stylebox(fill, INK, 5, 4)
	style.shadow_color = Color(0.06, 0.035, 0.05, 0.8)
	style.shadow_size = 6
	style.shadow_offset = Vector2(3, 5)
	style.skew = Vector2(-0.012, 0.0)
	style.border_color = edge
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	return style

static func button(control: BaseButton, prominent: bool = false) -> void:
	control.add_theme_font_override("font", font())
	control.add_theme_color_override("font_color", PAPER)
	control.add_theme_color_override("font_hover_color", Color.WHITE)
	control.add_theme_stylebox_override("normal", card(RED if prominent else Color("2b2534"), GOLD))
	control.add_theme_stylebox_override("hover", card(Color("693347"), PAPER))
	control.add_theme_stylebox_override("pressed", card(Color("382331"), GOLD))
	control.add_theme_stylebox_override("focus", UIKit.stylebox(Color.TRANSPARENT, PAPER, 5, 2))

static func label(control: Label) -> void:
	control.add_theme_font_override("font", font())

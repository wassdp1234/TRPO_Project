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

# Shared styling for the campaign screens. Straight paper panels remain readable
# at small window sizes and clear focus borders work with keyboard and gamepad.
static func campaign_panel(fill: Color = Color("252a39"), edge: Color = Color("877e85"), padding: int = 14) -> PanelContainer:
	var panel := PanelContainer.new()
	var box := UIKit.stylebox(fill, edge, 6, 2)
	box.shadow_color = Color(.05,.04,.08,.56)
	box.shadow_size = 6
	box.shadow_offset = Vector2(3,5)
	box.content_margin_left = padding
	box.content_margin_right = padding
	box.content_margin_top = padding
	box.content_margin_bottom = padding
	panel.add_theme_stylebox_override("panel",box)
	return panel

static func campaign_button(text_value: String, point_size: int = 16, prominent := false, height := 42.0) -> Button:
	var btn := UIKit.button(text_value,point_size,PAPER,Vector2(0,height))
	btn.add_theme_font_override("font",font())
	var normal := Color("983c50") if prominent else Color("343344")
	var border := Color("ddbd94") if prominent else Color("827481")
	for state in ["normal","hover","pressed","disabled"]:
		var fill := normal
		match state:
			"hover": fill=normal.lightened(.11)
			"pressed": fill=normal.darkened(.16)
			"disabled": fill=Color("2b2c37")
		var style := UIKit.stylebox(fill,border if state!="disabled" else Color("565664"),5,2)
		style.content_margin_top=7
		style.content_margin_bottom=7
		style.content_margin_left=12
		style.content_margin_right=12
		btn.add_theme_stylebox_override(state,style)
	btn.add_theme_stylebox_override("focus",UIKit.stylebox(Color.TRANSPARENT,Color("f1d59d"),5,2))
	btn.add_theme_color_override("font_color",PAPER)
	btn.add_theme_color_override("font_disabled_color",Color("8c8991"))
	btn.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	return btn
